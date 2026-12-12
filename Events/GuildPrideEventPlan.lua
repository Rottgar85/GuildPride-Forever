-- GuildPride: Terminvorschläge für Gilden-Events (/gp termine; Schalter eventPlan, nur Offiziere)
-- Wertet nur Daten aus, die GuildPride schon hat: erfasste Anwesenheit (GuildTable("attendance"), Events/
-- GuildPrideEventStats.lua), Zusagen und Rollen der Events, den Rollenabgleich (GroupFinder/GuildPrideRoleCheck.lua)
-- und Abmeldungen (Guild/GuildPrideAbsence.lua). Je Wochentag und Stunde, an denen schon Events waren:
--   erwartete Teilnehmer = Summe der Teilnahme-Wahrscheinlichkeiten der aktiven Mitglieder; je Spieler die Quote an
--   diesem Termin, geglättet mit seiner Gesamtquote (wenige Daten → näher an der Gesamtquote),
--   Tanks und Heiler = dieselbe Rechnung nur für Spieler, die die Rolle können,
--   Sicherheit nach Zahl der Events am Termin (wenig / mittel / gut).
-- Alles sind SCHÄTZUNGEN aus der Vergangenheit und steht so in der Anzeige – keine Zusagen. Ein Klick öffnet nur
-- das Event-Fenster mit dem Termin vorausgefüllt; vorhandene Events werden nie verändert.
-- Überschneidungen: Events der nächsten 14 Tage im Abstand von höchstens 3 Stunden, Abmeldungen an dem Tag.
-- Nichts wird gespeichert oder gesendet; gerechnet wird beim Öffnen.
local ADDON, ns = ...
local L = ns.L

local EP = {}
ns.EventPlan = EP
EP.ACTIVE_DAYS = 90     -- wer in dieser Zeit dabei war, zählt als aktiv
EP.SMOOTH = 2           -- Glättung: so viele „gedachte“ Events mit der Gesamtquote
EP.CONFLICT = 3 * 3600  -- Abstand, ab dem sich Events nicht mehr überschneiden
EP.MAX_RECORDS = 500
EP.ENOUGH = 0.7         -- Anteil des Rollenbedarfs, ab dem ein Termin nicht als knapp gilt

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
local function Officer() return CanEditMOTD and CanEditMOTD() and true or false end
function EP.Wanted() return Opt("eventPlan") end

local function Valid(rec)
    return type(rec) == "table" and type(rec.t) == "number" and type(rec.present) == "table"
end

---------------------------------------------------------------------
-- Rechnen (rein: records, now, roles(name) → "THD")
---------------------------------------------------------------------
local function Slot(t)
    local d = date("*t", t)
    return d.wday * 100 + d.hour, d.wday, d.hour
end
EP.Slot = Slot

-- → { slots = { [slot] = { wday, hour, n, events = { rec } } }, players = { [name] = { here, total, bySlot = { [slot] = here } } }, events }
function EP.Collect(records, now)
    local slots, players, n = {}, {}, 0
    local since = now - EP.ACTIVE_DAYS * 86400
    local list = {}
    for _, rec in pairs(records or {}) do if Valid(rec) and rec.t <= now then list[#list + 1] = rec end end
    table.sort(list, function(a, b) return a.t > b.t end)
    while #list > EP.MAX_RECORDS do table.remove(list) end
    -- aktive Mitglieder: in den letzten 90 Tagen da oder zugesagt
    local active = {}
    for _, rec in ipairs(list) do
        if rec.t >= since then
            for _, name in ipairs(rec.present) do active[name] = true end
            for _, name in ipairs(type(rec.yes) == "table" and rec.yes or {}) do active[name] = true end
        end
    end
    for name in pairs(active) do players[name] = { here = 0, total = 0, bySlot = {}, seenSlot = {} } end
    for _, rec in ipairs(list) do
        n = n + 1
        local key, wday, hour = Slot(rec.t)
        local s = slots[key]
        if not s then s = { key = key, wday = wday, hour = hour, n = 0, present = 0 }; slots[key] = s end
        s.n = s.n + 1
        s.present = s.present + #rec.present
        local here = {}
        for _, name in ipairs(rec.present) do here[name] = true end
        for name, p in pairs(players) do
            p.total = p.total + 1
            p.seenSlot[key] = (p.seenSlot[key] or 0) + 1
            if here[name] then
                p.here = p.here + 1
                p.bySlot[key] = (p.bySlot[key] or 0) + 1
            end
        end
    end
    return { slots = slots, players = players, events = n }
end

-- Wahrscheinlichkeit, dass p an slot kommt (geglättet)
function EP.Chance(p, key)
    if p.total == 0 then return 0 end
    local global = p.here / p.total
    local seen, here = p.seenSlot[key] or 0, p.bySlot[key] or 0
    return (here + EP.SMOOTH * global) / (seen + EP.SMOOTH)
end

local function Confidence(n)
    if n >= 7 then return "high" elseif n >= 3 then return "mid" end
    return "low"
end

-- Nächster Zeitpunkt (Serverzeit) für Wochentag/Stunde ab now
function EP.NextAt(wday, hour, now)
    local d = date("*t", now)
    local add = (wday - d.wday) % 7
    local t = math.floor(now) - (d.hour * 3600 + d.min * 60 + d.sec) + add * 86400 + hour * 3600
    if t <= now then t = t + 7 * 86400 end
    return t
end

-- Bewertung aller Termine. opts = { roles = function(name) → "THD", need = { TANK, HEALER } }
-- → Liste { key, wday, hour, n, expect, tanks, heals, conf, avgPast, short = { tank, heal } } (bester zuerst)
function EP.Rank(data, opts)
    opts = opts or {}
    local roles = opts.roles or function() return "" end
    local out = {}
    for key, s in pairs(data.slots) do
        local e, tanks, heals = 0, 0, 0
        for name, p in pairs(data.players) do
            local c = EP.Chance(p, key)
            e = e + c
            local r = roles(name) or ""
            if r:find("T", 1, true) then tanks = tanks + c end
            if r:find("H", 1, true) then heals = heals + c end
        end
        local row = { key = key, wday = s.wday, hour = s.hour, n = s.n, expect = e, tanks = tanks, heals = heals,
                      conf = Confidence(s.n), avgPast = s.n > 0 and s.present / s.n or 0 }
        if opts.need then
            -- knapp: erwartete Zahl unter 70 % des Bedarfs (Wahrscheinlichkeiten erreichen selten genau 1)
            row.short = { tank = tanks < (opts.need.TANK or 0) * EP.ENOUGH, heal = heals < (opts.need.HEALER or 0) * EP.ENOUGH }
        end
        out[#out + 1] = row
    end
    table.sort(out, function(a, b)
        local sa = (a.short and (a.short.tank or a.short.heal)) and 1 or 0
        local sb = (b.short and (b.short.tank or b.short.heal)) and 1 or 0
        if sa ~= sb then return sa < sb end   -- genug Tanks und Heiler zuerst
        if math.abs(a.expect - b.expect) > 0.05 then return a.expect > b.expect end
        if a.n ~= b.n then return a.n > b.n end
        return a.key < b.key
    end)
    return out
end

-- Überschneidungen am nächsten Termin: { events = { e }, away = n }
function EP.Conflicts(at, events, absences)
    local out = { events = {}, away = 0 }
    for _, e in pairs(events or {}) do
        if type(e) == "table" and not e.deleted and type(e.t) == "number" and math.abs(e.t - at) < EP.CONFLICT then
            out.events[#out.events + 1] = e
        end
    end
    local day = tonumber(date("%Y%m%d", at))
    local seen = {}
    for _, a in ipairs(absences or {}) do
        if type(a) == "table" and type(a.who) == "string" and a.from and a.to and a.from <= day and a.to >= day and not seen[a.who] then
            seen[a.who] = true
            out.away = out.away + 1
        end
    end
    return out
end

---------------------------------------------------------------------
-- Spiel-Daten
---------------------------------------------------------------------
-- Rollen der Mitglieder: Rollenabgleich (geteilt oder aus Talenten), sonst was die Klasse kann
function EP.RoleLookup()
    local class = {}
    if GetNumGuildMembers and GetGuildRosterInfo then
        for i = 1, GetNumGuildMembers() or 0 do
            local name, _, _, _, _, _, _, _, _, _, file = GetGuildRosterInfo(i)
            if type(name) == "string" and not (ns.IsSecret and ns.IsSecret(name)) then
                class[ns.Normalize and ns.Normalize(name) or name] = file
            end
        end
    end
    local RC = ns.RoleCheck
    return function(name)
        local c = class[name]
        if RC and RC.Info and c then
            local ok, info = pcall(RC.Info, name, c)
            if ok and type(info) == "table" and type(info.roles) == "string" then return info.roles end
        end
        return RC and RC.ClassRoles and c and RC.ClassRoles(c) or ""
    end
end

function EP.Compute(size)
    local now = GetServerTime()
    local need = size and ns.Instances and ns.Instances.Need and ns.Instances.Need(size) or nil
    local data = EP.Collect(ns.GuildTable("attendance"), now)
    local rows = EP.Rank(data, { roles = EP.RoleLookup(), need = need })
    local absences = ns.Absence and ns.Absence.List and ns.Absence.List() or {}
    for _, r in ipairs(rows) do
        r.at = EP.NextAt(r.wday, r.hour, now)
        r.conflicts = EP.Conflicts(r.at, ns.GuildTable("events"), absences)
    end
    return rows, data
end

---------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------
local DAYS = { "Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag" }
local CONF = { high = "|cff40ff40gut|r", mid = "|cffffd100mittel|r", low = "|cffff9040wenig|r" }
local CONF_TEXT = { high = "gut", mid = "mittel", low = "wenig" }

function EP.SlotName(r) return ("%s %02d:00"):format(L[DAYS[r.wday]], r.hour) end

function EP.Lines(rows, data)
    local lines, list = {}, {}
    if data.events == 0 then
        return { L["Noch keine Anwesenheit erfasst. Das passiert 10 Min. nach Beginn eines Events von selbst."] }, {}
    end
    lines[1] = "|cffffd100" .. (L["Geschätzt aus %d erfassten Events – keine Zusagen."]):format(data.events) .. "|r"
    list[1] = {}
    for i, r in ipairs(rows) do
        local warn = {}
        if r.short and r.short.tank then warn[#warn + 1] = L["zu wenig Tanks"] end
        if r.short and r.short.heal then warn[#warn + 1] = L["zu wenig Heiler"] end
        if #r.conflicts.events > 0 then warn[#warn + 1] = (L["%d Events zur selben Zeit"]):format(#r.conflicts.events) end
        if r.conflicts.away > 0 then warn[#warn + 1] = (L["%d abgemeldet"]):format(r.conflicts.away) end
        lines[#lines + 1] = ("%s%d. |cfff0c88c%s|r  ~%.1f %s · %s ~%.1f · %s ~%.1f  |cff888888(%s %s, %s)|r%s"):format(
            i <= 3 and "|cff40ff40★|r " or "   ", i, EP.SlotName(r), r.expect, L["Spieler"], L["Tanks"], r.tanks, L["Heiler"], r.heals,
            (L["%d Events"]):format(r.n), L["Datenlage"], L[CONF_TEXT[r.conf]], #warn > 0 and ("  |cffff9040" .. table.concat(warn, ", ") .. "|r") or "")
        local row = r
        list[#list + 1] = { tip = EP.SlotName(r), tipMore = {
            (L["Nächster Termin: %s"]):format(ns.FormatDate(r.at, "long")),
            (L["Bisher im Schnitt %.1f Spieler da."]):format(r.avgPast),
            L["Schätzung aus der Vergangenheit, keine Zusage."], L["Klick: Event mit diesem Termin anlegen (nur Offiziere)"] },
            click = function() EP.CreateAt(row.at) end }
    end
    return lines, list
end
EP.CONF = CONF

function EP.CreateAt(at)
    if not ns.ShowCreateDialog then return end
    ns.ShowCreateDialog({ t = at })
end

local win
local state = { size = nil }
local SIZES = { nil, 10, 20, 40 }

function EP.Refresh()
    if not (win and win:IsShown()) then return end
    local rows, data = EP.Compute(state.size)
    local lines, list = EP.Lines(rows, data)
    win.list = list
    win:SetLines(lines)
    win.size:SetText(state.size and (L["Raid %d"]):format(state.size) or L["Ohne Rollenbedarf"])
end

function EP.Open(on)
    if not Officer() then ns.Print(L["Terminvorschläge sehen nur Offiziere."]); return end
    if not EP.Wanted() then ns.Print(L["Terminvorschläge sind aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideEventPlan", title = L["Terminvorschläge"], rows = 16, width = 680, extra = 44,
            sub = L["Geschätzt aus Anwesenheit, Zusagen und Rollen – keine Zusagen. Klick legt ein Event an, nichts wird geändert."] })
        win.size = ns.WinButton(win, L["Ohne Rollenbedarf"], 150)
        win.size:SetScript("OnClick", function()
            local idx = 1
            for i = 1, #SIZES + 1 do if SIZES[i] == state.size then idx = i end end
            state.size = SIZES[idx % 4 + 1]
            win.offset = 0; EP.Refresh()
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; EP.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then EP.Refresh() end
end
EP.Window = function() return win end
EP.State = state

-- Kurzer Vorschlag (Übersicht, Events-Seite): bester Termin
function EP.Best()
    if not (EP.Wanted() and Officer()) then return nil end
    local rows, data = EP.Compute(nil)
    if data.events < 3 or not rows[1] then return nil end
    return rows[1]
end

if ns.Widgets then
    ns.Widgets.Register({ key = "eventplan", order = 60, label = L["Gilden-Terminprognose"],
        wanted = function() return EP.Wanted() and Officer() end,
        row = function()
            local r = EP.Best()
            if not r then return nil end
            return { text = (L["Terminprognose: %s (~%.0f Spieler)"]):format(EP.SlotName(r), r.expect),
                     sub = L["geschätzt"] .. " · " .. L["Datenlage"] .. " " .. L[CONF_TEXT[r.conf]], click = function() EP.Open(true) end }
        end })
end

ns.Command({ "termine", "terminplanung", "schedule" }, function() EP.Open() end)
