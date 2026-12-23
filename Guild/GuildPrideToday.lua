-- GuildPride: „Heute“ auf der Übersicht – was gerade ansteht
-- Events der nächsten 24 Stunden, fertige Abklingzeiten, Post, eigene Auktionen, offene Aufträge;
-- für Offiziere offene Fragen und Bewerbungen. Nur Auswertung eigener Daten, nichts wird gesendet.
-- Gespeichert: GuildPrideDB.ahOwned[Charakter] = { ends = { [auctionID] = Ende }, sold = Anzahl }
local ADDON, ns = ...
local L = ns.L

local T = {}
ns.Today = T
-- Weitere Zeilen aus anderen Dateien (Leveln, Gold …): function(add, now)
T.EXTRA = {}
local DAY = 86400

---------------------------------------------------------------------
-- Eigene Auktionen merken
---------------------------------------------------------------------
local function Store()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.ahOwned) ~= "table" then GuildPrideDB.ahOwned = {} end
    return GuildPrideDB.ahOwned
end
local function Mine()
    local s, me = Store(), ns.Me()
    if type(s[me]) ~= "table" then s[me] = { ends = {}, sold = 0 } end
    return s[me]
end

-- Liste aus „Meine Auktionen“ (AH.OwnedAuctions)
function T.NoteOwned(list, now)
    local e = Mine()
    e.ends, e.sold = {}, 0
    for _, a in ipairs(list or {}) do
        if a.sold then e.sold = e.sold + 1
        elseif a.auctionID and type(a.timeLeft) == "number" then e.ends[a.auctionID] = math.floor(now + a.timeLeft) end
    end
end

function T.Sold(auctionID)
    local e = Mine()
    if auctionID then e.ends[auctionID] = nil end
    e.sold = (e.sold or 0) + 1
end

-- Am Briefkasten: Verkauftes und Abgelaufenes ist abgeholt
function T.MailOpened(now)
    local e = Mine()
    e.sold = 0
    for id, t in pairs(e.ends) do if t <= now then e.ends[id] = nil end end
end

-- Alle Charaktere zusammen: { soon (laufen in 24 Stunden ab), over (abgelaufen), sold }
function T.Auctions(now)
    local out = { soon = 0, over = 0, sold = 0 }
    for _, e in pairs(Store()) do
        if type(e) == "table" then
            out.sold = out.sold + (tonumber(e.sold) or 0)
            for _, t in pairs(type(e.ends) == "table" and e.ends or {}) do
                -- abgelaufene Post verfällt nach 30 Tagen
                if t <= now then if t > now - 30 * DAY then out.over = out.over + 1 end
                elseif t <= now + DAY then out.soon = out.soon + 1 end
            end
        end
    end
    return out
end

---------------------------------------------------------------------
-- Zeilen
---------------------------------------------------------------------
local ANSWER = { yes = "|cff40ff40" .. L["du bist dabei"] .. "|r", maybe = "|cffffd100" .. L["du hast „vielleicht“ gesagt"] .. "|r",
                 no = "|cff999999" .. L["du hast abgesagt"] .. "|r" }

-- Kommende Events (auch für den Tagesplaner): nach Zeit, span Sekunden ab jetzt
function T.Upcoming(now, span)
    if ns.RollEvents then ns.RollEvents() end
    local list = {}
    for _, e in pairs(ns.GuildTable("events")) do
        if type(e) == "table" and e.title and not e.deleted and e.t and e.t > now and e.t <= now + (span or DAY) then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    return list
end

-- Eigene Antwort als farbiger Text; zweiter Wert: schon geantwortet?
function T.AnswerText(e)
    local s = type(e) == "table" and type(e.signups) == "table" and e.signups[ns.Me()]
    if s and ANSWER[s.s] then return ANSWER[s.s], true end
    return "|cffff9040" .. L["noch keine Antwort von dir"] .. "|r", false
end

local function Events(add, now)
    for i, e in ipairs(T.Upcoming(now, DAY)) do
        if i > 3 then break end
        local day = date("%d.%m.", e.t) == date("%d.%m.", now) and L["heute"] or L["morgen"]
        add(("|cfff0c88c%s|r %s %s – %s"):format(ns.Clean(e.title, 60), day, date("%H:%M", e.t), (T.AnswerText(e))))
    end
end

-- Kurze Zeitangabe: „3 Tage“, „5 Std.“, „20 Min.“
function T.Short(sec)
    if sec >= DAY then return (L["%d Tage"]):format(math.floor(sec / DAY)) end
    if sec >= 3600 then return (L["%d Std."]):format(math.floor(sec / 3600)) end
    return (L["%d Min."]):format(math.max(1, math.ceil(sec / 60)))
end

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end

-- Ruf-Stand der verfolgten Fraktion. w = C_Reputation.GetWatchedFactionData(), label(n) = Rangname
function T.FactionLine(w, label)
    if type(w) ~= "table" or Secret(w.name) or type(w.name) ~= "string" or w.name == "" then return nil end
    local cur, base, nxt = tonumber(w.currentStanding), tonumber(w.currentReactionThreshold), tonumber(w.nextReactionThreshold)
    if not (cur and base and nxt) then return nil end
    local rank = label(w.reaction) or ""
    if nxt <= cur or nxt <= base then return (L["Ruf bei %s: %s · höchster Rang erreicht"]):format(w.name, rank) end
    return (L["Ruf bei %s: %s · noch %d bis %s"]):format(w.name, rank, nxt - cur, label((tonumber(w.reaction) or 0) + 1) or "")
end

-- Reset-Zeile aus den Sekunden bis zum täglichen und wöchentlichen Reset
function T.ResetLine(daily, weekly)
    if type(daily) ~= "number" or type(weekly) ~= "number" then return nil end
    return (L["Täglicher Reset in %s · Wochenreset in %s"]):format(T.Short(daily), T.Short(weekly))
end

local function Cooldowns(add, now)
    local M = ns.CraftMini
    if not (M and M.CooldownList) then return end
    local parts, running = {}, {}
    for _, c in ipairs(M.CooldownList()) do
        if c.ready and #parts < 4 then
            parts[#parts + 1] = ns.Craft and ns.Craft.Me and c.name == ns.Craft.Me() and c.what or ("%s (%s)"):format(c.what, Ambiguate(c.name, "guild"))
        elseif not c.ready and type(c.readyAt) == "number" and #running < 3 then
            local who = ns.Craft and ns.Craft.Me and c.name == ns.Craft.Me() and c.what or ("%s (%s)"):format(c.what, Ambiguate(c.name, "guild"))
            running[#running + 1] = ("%s: %s"):format(who, T.Short(math.max(0, c.readyAt - (now or 0))))
        end
    end
    if #parts > 0 then add(L["Wieder bereit: "] .. table.concat(parts, " · ")) end
    if #running > 0 then add(L["Laufen noch: "] .. table.concat(running, " · ")) end
end

local function Reset(add)
    if type(GuildPrideDB) == "table" and GuildPrideDB.resetInfo == false then return end
    local D = C_DateAndTime
    if not (D and D.GetSecondsUntilDailyReset and D.GetSecondsUntilWeeklyReset) then return end
    local d, w = D.GetSecondsUntilDailyReset(), D.GetSecondsUntilWeeklyReset()
    if Secret(d) or Secret(w) then return end
    local line = T.ResetLine(d, w)
    if line then add(line) end
end

-- Reittier-Sammlung: gesammelt und insgesamt aus der Reittierliste (Blizzard-Reihenfolge der Rückgabewerte:
-- Name, Zauber, Symbol, aktiv, nutzbar, Quelle, Favorit, Fraktion, Fraktion-Nr., ausblenden, gesammelt, Nummer)
function T.MountCount()
    local M = C_MountJournal
    if not (M and M.GetMountIDs and M.GetMountInfoByID) then return nil end
    local ids = M.GetMountIDs()
    if type(ids) ~= "table" then return nil end
    local got, total = 0, 0
    for _, id in ipairs(ids) do
        local r = { pcall(M.GetMountInfoByID, id) }
        local collected = r[12]
        if r[1] and type(collected) == "boolean" then
            total = total + 1
            if collected then got = got + 1 end
        end
    end
    return got, total
end

function T.MountLine(got, total)
    if type(got) ~= "number" or type(total) ~= "number" or total == 0 then return nil end
    return (L["Reittiere: %d von %d gesammelt"]):format(got, total)
end

local function Mounts(add)
    local line = T.MountLine(T.MountCount())
    if line then add(line) end
end

---------------------------------------------------------------------
-- Levelpartner: Stufen kennt GuildPride schon aus der Gildenliste (GuildTable("levels")), hier nur gelesen.
-- Helfer ab Stufe 50, Begleitete bis Stufe 40 (mindestens 10 Stufen Unterschied). Nichts wird gesendet.
---------------------------------------------------------------------
T.MENTOR_MIN, T.LEARNER_MAX, T.LEARNER_MIN = 50, 40, 10

-- levels: { [Name] = Stufe }; me: eigener Name. Liefert { mentors, learners, learner, mentor } oder nil
function T.Mentors(levels, me)
    local mentors, learners = {}, {}
    for name, lv in pairs(type(levels) == "table" and levels or {}) do
        if type(name) == "string" and type(lv) == "number" and not Secret(name) and not Secret(lv) then
            if lv >= T.MENTOR_MIN then mentors[#mentors + 1] = { name = name, lv = lv } end
            if lv >= T.LEARNER_MIN and lv <= T.LEARNER_MAX then learners[#learners + 1] = { name = name, lv = lv } end
        end
    end
    table.sort(mentors, function(a, b) return a.name < b.name end)
    table.sort(learners, function(a, b) return a.name < b.name end)
    local myLv = type(me) == "string" and levels and levels[me]
    if type(myLv) ~= "number" then return nil end
    if myLv >= T.MENTOR_MIN then
        -- ich bin Helfer: Begleitete ab 10 Stufen unter mir (nicht ich selbst)
        local found = {}
        for _, l in ipairs(learners) do if l.name ~= me and l.lv <= myLv - T.LEARNER_MIN then found[#found + 1] = l end end
        if #found > 0 then return { learners = #found, learner = found[1] } end
    elseif myLv >= T.LEARNER_MIN and myLv <= T.LEARNER_MAX then
        -- ich bin Begleiteter: erster Helfer mit 10 Stufen Vorsprung
        for _, m in ipairs(mentors) do
            if m.name ~= me and m.lv >= myLv + T.LEARNER_MIN then return { mentor = m } end
        end
    end
    return nil
end

local function Mentor(add)
    if type(GuildPrideDB) == "table" and GuildPrideDB.mentorInfo == false then return end
    local levels = ns.GuildTable("levels")
    local r = T.Mentors(levels, ns.Me())
    if not r then return end
    if r.learners then
        add((L["Levelpartner: %d Mitglieder bis Stufe 40 können Hilfe brauchen, z. B. %s (Stufe %d)"]):format(r.learners, Ambiguate(r.learner.name, "guild"), r.learner.lv))
    elseif r.mentor then
        add((L["Levelpartner: %s (Stufe %d) kann dir helfen"]):format(Ambiguate(r.mentor.name, "guild"), r.mentor.lv))
    end
end

local function Faction(add)
    local R = C_Reputation
    if not (R and R.GetWatchedFactionData) then return end
    local line = T.FactionLine(R.GetWatchedFactionData(), function(n) return n and _G["FACTION_STANDING_LABEL" .. n] or nil end)
    if line then add(line) end
end

local function Mail(add)
    if HasNewMail and HasNewMail() == true then add(L["Neue Post im Briefkasten"]) end
end

local function Auctions(add, now)
    local a, parts = T.Auctions(now), {}
    if a.sold > 0 then parts[#parts + 1] = "|cff40ff40" .. (L["%d verkauft"]):format(a.sold) .. "|r" end
    if a.soon > 0 then parts[#parts + 1] = (L["%d laufen in 24 Stunden ab"]):format(a.soon) end
    if a.over > 0 then parts[#parts + 1] = "|cffff9040" .. (L["%d abgelaufen"]):format(a.over) .. "|r" end
    if #parts > 0 then add(L["Deine Auktionen: "] .. table.concat(parts, " · ")) end
end

local function Orders(add)
    local n = 0
    for _, o in ipairs(ns.AH and ns.AH.Orders and ns.AH.Orders() or {}) do if not o.mine and not o.by then n = n + 1 end end
    if n > 0 then add((L["Offene Gildenaufträge: %d (Auktionshaus › Gildenaufträge)"]):format(n)) end
end

local function Officers(add)
    if not (ns.IsOfficer and ns.IsOfficer()) then return end
    local q = ns.Questions and ns.Questions.OpenCount and ns.Questions.OpenCount() or 0
    if q > 0 then add((L["Offene Fragen an die Offiziere: %d"]):format(q)) end
    local n = 0
    for _, app in pairs(ns.GuildTable("apps")) do if type(app) == "table" and app.status == "new" then n = n + 1 end end
    if n > 0 then add((L["Neue Bewerbungen: %d"]):format(n)) end
end

local function Probe(add)
    if ns.Feature and ns.Feature("probe") then add("|cff66ccff" .. L["Test: Du siehst neue Funktionen vor allen anderen (/gp tester)."] .. "|r") end
end

-- skip = { events = true, … }: diese Quellen weglassen (der Tagesplaner zeigt Events selbst)
local SOURCES = { { "events", Events }, { "auctions", Auctions }, { "mail", Mail }, { "cooldowns", Cooldowns },
                  { "orders", Orders }, { "officers", Officers }, { "reset", Reset }, { "faction", Faction }, { "mentor", Mentor }, { "mounts", Mounts }, { "probe", Probe } }
function T.Lines(skip)
    local out, now = {}, GetServerTime()
    local function add(text) out[#out + 1] = text end
    for _, s in ipairs(SOURCES) do
        if not (type(skip) == "table" and skip[s[1]]) then ns.Try(s[2], add, now) end
    end
    for _, fn in ipairs(T.EXTRA) do ns.Try(fn, add, now) end
    return out
end

---------------------------------------------------------------------
-- Verpasst: Gildenereignisse, die während deiner Abwesenheit stattfanden
-- (Zeitpunkt beim Abmelden gemerkt: GuildPrideDB.lastSeenAt; nur lokal, nichts wird gesendet)
---------------------------------------------------------------------
-- since/now: Sekunden; events: Tabelle der Gildenereignisse. Liste nach Zeit, höchstens 20
function T.Missed(since, now, events)
    local out = {}
    if type(since) ~= "number" or type(now) ~= "number" then return out end
    for _, e in pairs(type(events) == "table" and events or {}) do
        if type(e) == "table" and type(e.title) == "string" and not e.deleted and type(e.t) == "number"
            and e.t > since and e.t <= now then
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b) return a.t < b.t end)
    while #out > 20 do table.remove(out) end
    return out
end

local missedFrame = CreateFrame("Frame")
ns.RegisterEvents(missedFrame, "PLAYER_LOGIN", "PLAYER_LOGOUT")
missedFrame:SetScript("OnEvent", function(_, event)
    if type(GuildPrideDB) ~= "table" then return end
    if event == "PLAYER_LOGOUT" then
        GuildPrideDB.lastSeenAt = GetServerTime()
        return
    end
    if GuildPrideDB.missedOnLogin == false or type(GuildPrideDB.lastSeenAt) ~= "number" then return end
    local since = GuildPrideDB.lastSeenAt
    -- kurz warten, bis die Gildendaten nach dem Einloggen da sind
    if C_Timer and C_Timer.After then
        C_Timer.After(10, function() ns.Try(T.ShowMissed, since) end)
    end
end)

function T.ShowMissed(since)
    if ns.RollEvents then ns.RollEvents() end
    local list = T.Missed(since, GetServerTime(), ns.GuildTable("events"))
    if #list == 0 then return end
    ns.Print((L["Seit deinem letzten Besuch: %d verpasste Ereignisse"]):format(#list))
    for i, e in ipairs(list) do
        if i > 5 then break end
        ns.Print(("  %s · %s"):format(ns.Clean(e.title, 60), date("%d.%m. %H:%M", e.t)))
    end
end

function T.Text()
    local lines = T.Lines()
    if #lines == 0 then return "|cff888888" .. L["Heute steht nichts an."] .. "|r", 1 end
    while #lines > 6 do table.remove(lines) end   -- mehr passt nicht auf die Seite
    return table.concat(lines, "\n"), #lines
end

---------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "OWNED_AUCTIONS_UPDATED", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", "MAIL_SHOW", "UPDATE_PENDING_MAIL")
ev:SetScript("OnEvent", function(_, event, kind, _, auctionID)
    if type(GuildPrideDB) ~= "table" then return end
    if event == "OWNED_AUCTIONS_UPDATED" then
        if ns.AH and ns.AH.OwnedAuctions then
            local ok, list = ns.Try(ns.AH.OwnedAuctions)
            if ok then T.NoteOwned(list, GetServerTime()) end
        end
    elseif event == "MAIL_SHOW" then T.MailOpened(GetServerTime())
    elseif event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
        local N = Enum and Enum.AuctionHouseNotification
        if N and N.AuctionSold ~= nil and kind == N.AuctionSold then T.Sold(auctionID) end
    end
    if ns.RefreshUI then ns.RefreshUI() end
end)
