-- GuildPride: Jahresrückblick der Gilde (/gp rueckblick, Knopf im Reiter „Ziele“)
-- Eine reine Statistik aus Daten, die GuildPride ohnehin speichert – hier wird nur gelesen:
--   Verlauf (GuildTable "log", höchstens 500 Einträge): Meilensteine, Stufe 60, Raid-Erstkills, Beitritte
--   Mitglieds-Verlauf ("history"): Beitritte und Austritte
--   Gildenalbum ("album"): erste Bosskills je Instanz
--   Anwesenheit ("attendance") und Events ("events"): Events, wer am häufigsten da war, geplante Instanzen
--   Wochenziele ("weeklyArchive", "weekly", GuildPrideDB.weeklyRuns): Dungeonläufe, Bosse, Ehrentitel
-- Zeitraum: ein Kalenderjahr oder alles. Wo Daten fehlen, steht es dabei („Aufzeichnung erst seit …“).
-- Schalter: yearReview.
local ADDON, ns = ...
local L = ns.L

local R = {}
ns.Review = R
local LOG_MAX = 500

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function R.Wanted() return Opt("yearReview") end

local function YearOf(t) return type(t) == "number" and t > 0 and date("*t", t).year or nil end
-- year = nil: alles
local function In(t, year)
    if type(t) ~= "number" or t <= 0 then return false end
    return year == nil or YearOf(t) == year
end

local function Inc(map, key, n) if key ~= nil then map[key] = (map[key] or 0) + (n or 1) end end
-- Größter Eintrag einer Zählung: name, Anzahl (bei Gleichstand alphabetisch)
local function Best(map)
    local bn, bv
    for k, v in pairs(map) do
        if not bv or v > bv or (v == bv and tostring(k) < tostring(bn)) then bn, bv = k, v end
    end
    return bn, bv or 0
end
R.Best = Best
local function Sorted(map, max)
    local list = {}
    for k, v in pairs(map) do list[#list + 1] = { key = k, n = v } end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return tostring(a.key) < tostring(b.key)
    end)
    for i = #list, (max or 3) + 1, -1 do list[i] = nil end
    return list
end

local function Table(name)
    local t = ns.GuildTable(name)
    return type(t) == "table" and t or {}
end

---------------------------------------------------------------------
-- Auswertung
---------------------------------------------------------------------
-- year: Kalenderjahr oder nil (alles). Alle Zählungen nur aus vorhandenen Daten.
function R.Compute(year)
    local s = { year = year, since = nil, milestones = 0, level60 = 0, levels = 0, raidBosses = 0, achievements = 0, mounts = 0,
                joined = 0, left = 0, albumBosses = 0, events = 0, eventsHeld = 0, goals = 0, weeklyGoals = 0,
                dungeons = 0, bosses = 0, weeks = 0, honors = {}, byMember = {}, present = {}, insts = {}, albumInsts = {},
                runs = {}, logFull = false, logOldest = nil, any = false }
    local function Seen(t) if type(t) == "number" and t > 0 and (not s.since or t < s.since) then s.since = t end end

    -- Verlauf
    local log = Table("log")
    for _, e in ipairs(log) do
        if type(e) == "table" then
            Seen(e.t)
            if not s.logOldest or (e.t or 0) < s.logOldest then s.logOldest = e.t end
            if In(e.t, year) then
                local k = e.kind
                if k == "LEVEL" then
                    s.levels = s.levels + 1
                    if tonumber(e.value) == 60 then s.level60 = s.level60 + 1 end
                elseif k == "BOSS" then s.raidBosses = s.raidBosses + 1
                elseif k == "ACH" then s.achievements = s.achievements + 1
                elseif k == "MOUNT" then s.mounts = s.mounts + 1
                elseif k == "WGOAL" then s.weeklyGoals = s.weeklyGoals + 1 end
                if k == "LEVEL" or k == "BOSS" or k == "ACH" or k == "MOUNT" or k == "MPLUS" then
                    s.milestones = s.milestones + 1
                    if type(e.who) == "string" then Inc(s.byMember, e.who) end
                end
            end
        end
    end
    s.logFull = #log >= LOG_MAX

    -- Beitritte und Austritte (Mitglieds-Verlauf), je Name höchstens einmal
    for name, e in pairs(Table("history")) do
        if type(e) == "table" and type(name) == "string" then
            local joined, left = false, false
            for _, t in ipairs(type(e.joins) == "table" and e.joins or {}) do Seen(t); if In(t, year) then joined = true end end
            for _, t in ipairs(type(e.leaves) == "table" and e.leaves or {}) do Seen(t); if In(t, year) then left = true end end
            if joined then s.joined = s.joined + 1 end
            if left then s.left = s.left + 1 end
        end
    end

    -- Gildenalbum: erste Bosskills
    for _, e in ipairs(Table("album")) do
        if type(e) == "table" then
            Seen(e.t)
            if In(e.t, year) then
                s.albumBosses = s.albumBosses + 1
                if type(e.inst) == "string" and e.inst ~= "" then Inc(s.albumInsts, e.inst) end
            end
        end
    end

    -- Anwesenheit: gehaltene Events, wer am häufigsten da war
    for _, rec in pairs(Table("attendance")) do
        if type(rec) == "table" and type(rec.t) == "number" then
            Seen(rec.t)
            if In(rec.t, year) then
                s.eventsHeld = s.eventsHeld + 1
                for _, n in ipairs(type(rec.present) == "table" and rec.present or {}) do Inc(s.present, n) end
            end
        end
    end

    -- Events: geplant, je Instanz
    local Inst = ns.Instances
    for _, e in pairs(Table("events")) do
        if type(e) == "table" and not e.deleted and e.title and type(e.t) == "number" then
            Seen(e.t)
            if In(e.t, year) then
                s.events = s.events + 1
                local x = Inst and type(e.kind) == "string" and e.kind ~= "" and Inst.Find(e.kind, e.inst)
                if x then Inc(s.insts, x.name) end
            end
        end
    end

    -- Gildenziele (erreicht) und Ehrentitel der Wochenziele
    for _, g in pairs(Table("goals")) do
        if type(g) == "table" and not g.deleted and g.title then
            if In(g.doneAt, year) and not (ns.Goals and ns.Goals.IsWeekly(g)) then s.goals = s.goals + 1 end
            for _, h in ipairs(type(g.honors) == "table" and g.honors or {}) do
                if In(h.week, year) and type(h.name) == "string" then Inc(s.honors, h.name) end
            end
        end
    end
    local def = Table("goalDefault")
    for _, h in ipairs(type(def.honors) == "table" and def.honors or {}) do
        if In(h.week, year) and type(h.name) == "string" then Inc(s.honors, h.name) end
    end

    -- Wochenziele: vergangene Wochen (Archiv) und die laufende
    local best
    for week, a in pairs(Table("weeklyArchive")) do
        if type(week) == "number" and type(a) == "table" then
            Seen(week)
            if In(week, year) then
                s.weeks = s.weeks + 1
                s.dungeons, s.bosses = s.dungeons + (tonumber(a.d) or 0), s.bosses + (tonumber(a.b) or 0)
                if not best or (tonumber(a.d) or 0) > best.d then best = { week = week, d = tonumber(a.d) or 0, b = tonumber(a.b) or 0 } end
            end
        end
    end
    local W = ns.Weekly
    if W and W.Wanted() then
        local week = W.WeekId()
        local d, b = W.Total("d"), W.Total("b")
        if (d > 0 or b > 0) and In(week, year) then
            Seen(week)
            s.weeks = s.weeks + 1
            s.dungeons, s.bosses = s.dungeons + d, s.bosses + b
            if not best or d > best.d then best = { week = week, d = d, b = b, current = true } end
        end
    end
    s.bestWeek = best

    -- eigene Dungeonläufe je Dungeon (alle Charaktere dieses Accounts)
    local runs = type(GuildPrideDB) == "table" and type(GuildPrideDB.weeklyRuns) == "table" and GuildPrideDB.weeklyRuns or {}
    for y, list in pairs(runs) do
        if type(list) == "table" and (year == nil or y == year) then
            for key, n in pairs(list) do Inc(s.runs, key, tonumber(n) or 0) end
        end
    end

    s.any = s.milestones + s.joined + s.left + s.albumBosses + s.events + s.eventsHeld + s.dungeons + s.bosses + s.goals > 0
    return s
end

---------------------------------------------------------------------
-- Text
---------------------------------------------------------------------
local function Who(name) return type(name) == "string" and Ambiguate(name, "guild") or "?" end
local function DungeonName(key)
    local D = ns.Dungeons
    local d = D and D.Get and D.Get(key)
    return d and (D.Name and D.Name(d) or d.name) or tostring(key)
end
local function Day(t) return date("%d.%m.%Y", t) end

function R.Lines(s)
    local lines = {}
    local function Add(t) lines[#lines + 1] = t end
    local function Head(t) Add("|cffffd100" .. t .. "|r") end
    local function Row(label, value) Add(("   %s: |cffffffff%s|r"):format(label, tostring(value))) end
    local function Missing(label) Add(("   %s: |cff888888%s|r"):format(label, L["keine Daten"])) end

    -- Datenlage zuerst
    if not s.since then
        Add("|cff888888" .. L["Noch keine Daten. GuildPride sammelt sie ab jetzt – Meilensteine, Events, Bosse und Wochenziele."] .. "|r")
        return lines
    end
    local since = (L["Aufzeichnung auf diesem PC seit %s."]):format(Day(s.since))
    if s.year and YearOf(s.since) == s.year then
        local d = date("*t", s.since)
        if d.month > 1 or d.day > 1 then since = since .. " " .. L["Frühere Monate des Jahres fehlen."] end
    elseif s.year and YearOf(s.since) > s.year then
        since = since .. " " .. L["Für dieses Jahr gibt es keine Daten."]
    end
    Add("|cff8cc8ff" .. since .. "|r")
    if s.logFull and s.logOldest then
        Add("|cff888888" .. (L["Der Verlauf hält nur die letzten %d Einträge (ältester: %s)."]):format(LOG_MAX, Day(s.logOldest)) .. "|r")
    end
    if not s.any then
        Add("|cff888888" .. L["In diesem Zeitraum wurde nichts aufgezeichnet."] .. "|r")
        return lines
    end

    Head(L["Gilde"])
    Row(L["Neue Mitglieder"], s.joined)
    Row(L["Gegangene Mitglieder"], s.left)
    Row(L["Events geplant"], s.events)
    if s.eventsHeld > 0 then Row(L["Events mit erfasster Anwesenheit"], s.eventsHeld) else Missing(L["Events mit erfasster Anwesenheit"]) end
    Row(L["Gildenziele erreicht"], s.goals)
    Row(L["Wochenziele geschafft"], s.weeklyGoals)

    Head(L["Dungeons und Bosse"])
    if s.weeks > 0 then
        Row(L["Dungeonläufe (Wochenziele)"], s.dungeons)
        Row(L["Besiegte Bosse (Wochenziele)"], s.bosses)
        if s.bestWeek then
            Row(L["Stärkste Woche"], (L["%s: %d Dungeonläufe, %d Bosse"]):format(Day(s.bestWeek.week), s.bestWeek.d, s.bestWeek.b))
        end
    else
        Missing(L["Dungeonläufe und Bosse"])
    end
    Row(L["Erste Bosskills (Gildenalbum)"], s.albumBosses)
    Row(L["Raid-Erstkills (Meilensteine)"], s.raidBosses)

    Head(L["Meilensteine"])
    Row(L["Meilensteine insgesamt"], s.milestones)
    Row(L["Stufenaufstiege (alle 10 Stufen)"], s.levels)
    Row(L["Davon Stufe 60"], s.level60)
    Row(L["Erfolge und Reittiere"], s.achievements + s.mounts)

    Head(L["Aktivste Mitglieder"])
    local name, n = Best(s.byMember)
    if n > 0 then Row(L["Meiste Meilensteine"], ("%s (%d)"):format(Who(name), n)) else Missing(L["Meiste Meilensteine"]) end
    name, n = Best(s.present)
    if n > 0 then Row(L["Am häufigsten bei Events"], ("%s (%d)"):format(Who(name), n)) else Missing(L["Am häufigsten bei Events"]) end
    name, n = Best(s.honors)
    if n > 0 then Row(L["Am häufigsten mit Ehrentitel"], ("%s (%d×)"):format(Who(name), n)) else Missing(L["Am häufigsten mit Ehrentitel"]) end

    Head(L["Meistgenutzte Instanzen"])
    local planned = Sorted(s.insts, 3)
    if #planned > 0 then
        local parts = {}
        for _, x in ipairs(planned) do parts[#parts + 1] = ("%s (%d)"):format(x.key, x.n) end
        Row(L["Am häufigsten geplant (Events)"], table.concat(parts, ", "))
    else Missing(L["Am häufigsten geplant (Events)"]) end
    local album = Sorted(s.albumInsts, 3)
    if #album > 0 then
        local parts = {}
        for _, x in ipairs(album) do parts[#parts + 1] = ("%s (%d)"):format(x.key, x.n) end
        Row(L["Meiste erste Bosskills"], table.concat(parts, ", "))
    else Missing(L["Meiste erste Bosskills"]) end
    local runs = Sorted(s.runs, 3)
    if #runs > 0 then
        local parts = {}
        for _, x in ipairs(runs) do parts[#parts + 1] = ("%s (%d)"):format(DungeonName(x.key), x.n) end
        Row(L["Deine meistgelaufenen Dungeons"], table.concat(parts, ", "))
    else Missing(L["Deine meistgelaufenen Dungeons"]) end
    Add("|cff888888" .. L["Gezählt wird, was GuildPride auf diesem PC gesehen hat; Dungeonläufe und Bosse nur von Mitgliedern mit GuildPride."] .. "|r")
    return lines
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win, year
local function Title()
    return year and (L["Jahresrückblick %d"]):format(year) or L["Rückblick: alles"]
end

function R.Refresh()
    if not (win and win:IsShown()) then return end
    win.title:SetText(Title())
    win:SetLines(R.Lines(R.Compute(year)))
    win.prev:SetEnabled(year ~= nil)
    win.next:SetEnabled(year ~= nil and year < date("*t", GetServerTime()).year)
    win.all:SetText(year and L["Gesamt"] or L["Dieses Jahr"])
end

-- which: Jahr (Zahl), "all" oder nil (laufendes Jahr)
function R.Open(which)
    if not R.Wanted() then ns.Print(L["Der Jahresrückblick ist aus (Einstellungen › Gilde)."]); return end
    if which == "all" then year = nil
    elseif type(which) == "number" then year = which
    else year = date("*t", GetServerTime()).year end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideReview", title = Title(), rows = 20, width = 560, extra = 44,
            sub = L["Statistik aus den Daten, die GuildPride schon speichert. Mausrad blättert."],
            empty = L["Noch keine Daten."] })
        local function B(label, w, anchor, x)
            local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
            b:SetSize(w, 22); b:SetText(label)
            if anchor then b:SetPoint("LEFT", anchor, "RIGHT", x or 6, 0) else b:SetPoint("TOPLEFT", 14, win.bottomY) end
            if ns.SkinButton then ns.Try(ns.SkinButton, b) end
            return b
        end
        win.prev = B("<", 32)
        win.next = B(">", 32, win.prev)
        win.all = B(L["Gesamt"], 110, win.next, 12)
        win.prev:SetScript("OnClick", function() if year then year = year - 1; win.offset = 0; R.Refresh() end end)
        win.next:SetScript("OnClick", function() if year then year = year + 1; win.offset = 0; R.Refresh() end end)
        win.all:SetScript("OnClick", function()
            year = (not year) and date("*t", GetServerTime()).year or nil
            win.offset = 0
            R.Refresh()
        end)
    end
    win.offset = 0
    win:Show()
    R.Refresh()
end
R.Window = function() return win end

ns.Command({ "rueckblick", "rückblick", "jahresrueckblick", "jahresrückblick", "review", "jahr" }, function(rest)
    local w = strtrim(rest or ""):lower()
    if w == "gesamt" or w == "alles" or w == "all" then return R.Open("all") end
    local y = tonumber(w)
    if y and y >= 2004 and y <= 2100 then return R.Open(y) end
    if win and win:IsShown() and w == "" then win:Hide(); return end
    R.Open()
end)
