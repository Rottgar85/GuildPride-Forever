-- GuildPride: Beiträge zu den Gilden-Wochenzielen (Guild/GuildPrideGoals.lua, Arten "wdungeons" und "wbosses")
-- Jeder zählt nur sich selbst und teilt seine Summe der laufenden Woche:
--   Boss  = Blizzards ENCOUNTER_END mit Erfolg in einem Dungeon oder Raid
--   Dungeonlauf = der erste besiegte Boss in einem Dungeon (Instanz „party“); dieselbe Instanz zählt
--                 höchstens einmal in 90 Minuten (Wiederbetreten nach einem Tod ist kein neuer Lauf)
-- Nachrichten (nur eigene Werte, nie weitergeleitet, siehe NO_RELAY/ASKS in Core/GuildPride.lua):
--   GWC  Woche · Version · Dungeonläufe · Bosse
--   GWQ  Woche   (Anfrage nach dem Einloggen; wer etwas hat, antwortet gebündelt)
-- Gespeichert: GuildPrideDB.weeklyMine[Charakter] (eigene Zähler), GuildPrideDB.weeklyRuns[Jahr][Dungeon]
-- (eigene Läufe je Dungeon und Jahr), GuildTable("weekly") (Summen der Mitglieder, nur laufende Woche)
-- und GuildTable("weeklyArchive")[Woche] (Gildensummen vergangener Wochen, höchstens zwei Jahre).
-- Schalter: weeklyGoals (zählen, teilen und anzeigen).
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP or "\031"

local W = {}
ns.Weekly = W
local WEEK = 7 * 86400
local MAX_D, MAX_B = 100, 500    -- Obergrenze je Spieler und Woche (fremde Meldungen)
local MAX_M = 50000              -- Materialien je Spieler und Woche (von Hand gemeldete Einzahlungen)
local MAX_NAMES = 1000
local ARCHIVE_MAX = 104
local RUN_GAP = 90 * 60

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function W.Wanted() return Opt("weeklyGoals") end
-- Teilen der Materialzahl: nur mit eigenem Schalter (Standard aus)
function W.Shares() return type(GuildPrideDB) == "table" and GuildPrideDB.matGoals == true end

-- Beginn der laufenden Woche als gemeinsame Kennung: Blizzards Wochenreset, auf die volle Stunde
-- gerundet (alle rechnen so dasselbe); ohne Reset-Uhr Montag 0 Uhr (UTC)
local MONDAY = 4 * 86400   -- 5.1.1970 war ein Montag
function W.WeekId()
    local now = GetServerTime()
    local f = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
    local left = f and f()
    if type(left) == "number" and not ns.IsSecret(left) and left > 0 and left <= WEEK then
        return math.floor((now + left - WEEK + 1800) / 3600) * 3600
    end
    return math.floor((now - MONDAY) / WEEK) * WEEK + MONDAY
end
function W.SameWeek(t) return type(t) == "number" and t >= W.WeekId() and t < W.WeekId() + WEEK end
function W.DaysLeft() return math.max(0, math.ceil((W.WeekId() + WEEK - GetServerTime()) / 86400)) end

local function DB() return ns.GuildTable("weekly") end
local function Archive() return ns.GuildTable("weeklyArchive") end
W.Archive = Archive

---------------------------------------------------------------------
-- Wochenwechsel: Summen vergangener Wochen ins Archiv, Einzelwerte weg
---------------------------------------------------------------------
local rolledFor
function W.Rollover(force)
    local week = W.WeekId()
    if rolledFor == week and not force then return end
    rolledFor = week
    local db, sums = DB(), {}
    for name, e in pairs(db) do
        if type(e) ~= "table" or type(e.week) ~= "number" then
            db[name] = nil
        elseif e.week < week then
            local s = sums[e.week] or { d = 0, b = 0, m = 0, n = 0, score = -1 }
            local d, b = tonumber(e.d) or 0, tonumber(e.b) or 0
            s.d, s.b, s.n = s.d + d, s.b + b, s.n + 1
            s.m = s.m + (tonumber(e.m) or 0)
            local score = d * 1000 + b
            if score > s.score or (score == s.score and s.top and name < s.top) then s.top, s.score = name, score end
            sums[e.week] = s
            db[name] = nil
        end
    end
    local arch = Archive()
    for wk, s in pairs(sums) do
        local old = arch[wk]
        -- wer mehr Beiträge gesehen hat, hat die vollständigere Summe
        if type(old) ~= "table" or (old.d or 0) + (old.b or 0) <= s.d + s.b then
            arch[wk] = { d = s.d, b = s.b, m = s.m, n = s.n, top = s.score > 0 and s.top or nil }
        end
    end
    local weeks = {}
    for wk in pairs(arch) do weeks[#weeks + 1] = wk end
    table.sort(weeks)
    for i = 1, #weeks - ARCHIVE_MAX do arch[weeks[i]] = nil end
end

-- Stand eines Mitglieds übernehmen (neuere Version gewinnt)
local function Store(name, ver, d, b, m)
    W.Rollover()
    local db, week = DB(), W.WeekId()
    local old = db[name]
    if type(old) == "table" and old.week == week and (old.ver or 0) >= ver then return false end
    if type(old) ~= "table" then
        local n = 0
        for _ in pairs(db) do n = n + 1 end
        if n >= MAX_NAMES then return false end
    end
    db[name] = { week = week, ver = ver, d = d, b = b, m = m or 0 }
    return true
end
W.Store = Store   -- für Tests

-- Eigene Zähler dieses Charakters (laufende Woche)
local function Mine()
    GuildPrideDB.weeklyMine = type(GuildPrideDB.weeklyMine) == "table" and GuildPrideDB.weeklyMine or {}
    local all, me, week = GuildPrideDB.weeklyMine, ns.Me(), W.WeekId()
    local m = all[me]
    if type(m) ~= "table" or m.week ~= week then
        m = { week = week, ver = 0, d = 0, b = 0, m = 0 }
        all[me] = m
        for name, x in pairs(all) do
            if type(x) ~= "table" or (tonumber(x.week) or 0) < week - 2 * WEEK then all[name] = nil end
        end
    end
    return m
end
W.Mine = Mine

---------------------------------------------------------------------
-- Summen der laufenden Woche
---------------------------------------------------------------------
function W.Entries()
    W.Rollover()
    local out, week = {}, W.WeekId()
    for name, e in pairs(DB()) do
        if type(e) == "table" and e.week == week and (name == ns.Me() or ns.IsGuildMember(name)) then
            out[#out + 1] = { name = name, d = tonumber(e.d) or 0, b = tonumber(e.b) or 0, m = tonumber(e.m) or 0 }
        end
    end
    return out
end

-- field: "d" (Dungeonläufe) oder "b" (Bosse)
function W.Total(field)
    if not W.Wanted() then return 0 end
    local n = 0
    for _, e in ipairs(W.Entries()) do n = n + (e[field] or 0) end
    return n
end

-- Die fleißigsten Mitglieder der Woche: { { name, value } }, höchstens max
function W.Top(field, max)
    local list = {}
    for _, e in ipairs(W.Entries()) do
        if (e[field] or 0) > 0 then list[#list + 1] = { name = e.name, value = e[field] } end
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)
    for i = #list, (max or 3) + 1, -1 do list[i] = nil end
    return list
end

-- Gold, das diese Woche in die Gildenbank eingezahlt wurde (aus dem gelesenen Protokoll, ganze Gold)
function W.BankGold()
    local B = ns.Bank
    if not (B and B.Available and B.Available() and B.Entries) then return nil end
    local week, copper = W.WeekId(), 0
    for _, e in ipairs(B.Entries() or {}) do
        if e.amount and e.kind == "deposit" and (e.t or 0) >= week then copper = copper + (tonumber(e.amount) or 0) end
    end
    return math.floor(copper / 10000)
end

---------------------------------------------------------------------
-- Senden und Empfangen
---------------------------------------------------------------------
local function Send(target)
    if not W.Wanted() or not IsInGuild() then return end
    local m = Mine()
    if m.ver == 0 then return end
    ns.Queue("GWC", target, m.week, m.ver, m.d, m.b, W.Shares() and (m.m or 0) or 0)
end
W.Send = Send

local function Changed()
    if ns.Goals and ns.Goals.CheckDone then ns.Try(ns.Goals.CheckDone) end
    if ns.RefreshUI then ns.Debounce("weeklyUI", 2, ns.RefreshUI) end
end

ns.On("GWC", function(payload, sender)
    -- nur der eigene Stand, direkt vom Mitglied (weitergeleitet ist er nie belegt)
    if sender == ns.Me() or ns.Forwarded or not W.Wanted() or not ns.IsGuildMember(sender) then return end
    local a = { strsplit(SEP, payload or "") }
    local week, ver = ns.Stamp(a[1]), ns.Stamp(a[2])
    if week == 0 or ver == 0 or math.abs(week - W.WeekId()) > 7200 or ver < W.WeekId() - 7200 then return end
    local d, b = ns.Num(a[3], 0, MAX_D), ns.Num(a[4], 0, MAX_B)
    local mats = ns.Num(a[5], 0, MAX_M) or 0   -- alte Versionen schicken kein Feld
    if not d or not b then return end
    if d > b then d = b end   -- jeder Dungeonlauf hat mindestens einen Boss
    if Store(sender, ver, d, b, mats) then Changed() end
end)

ns.On("GWQ", function(_, sender)
    if sender == ns.Me() or not W.Wanted() then return end
    if Mine().ver == 0 then return end
    ns.AnswerSoon("GWC", function() Send() end)
end)

-- Eigene Einzahlungen für Materialziele, von Hand gemeldet (n Stück je Eingabe)
function W.Donate(n)
    if type(n) ~= "number" or n < 1 then return false end
    n = math.min(10000, math.floor(n))
    if not W.Wanted() or not IsInGuild() then return false end
    local m = Mine()
    m.m = math.min(MAX_M, (m.m or 0) + n)
    m.ver = math.max(GetServerTime(), m.ver + 1)
    Store(ns.Me(), m.ver, m.d, m.b, m.m)
    Send()
    Changed()
    return true
end

---------------------------------------------------------------------
-- Eigene Bosse und Dungeonläufe zählen
---------------------------------------------------------------------
local lastBoss, lastRun = {}, {}
-- Rückgabe: zählte als Boss, zählte als neuer Dungeonlauf
function W.OnEncounter(encounterID, name, success)
    if success ~= 1 and success ~= true then return false, false end
    if not W.Wanted() or not IsInGuild() or ns.AnySecret(encounterID, name) then return false, false end
    local inside, kind = IsInInstance()
    if ns.AnySecret(inside, kind) or not inside or (kind ~= "party" and kind ~= "raid") then return false, false end
    local now = GetServerTime()
    local key = tostring(encounterID or name or "?")
    if lastBoss[key] and now - lastBoss[key] < 600 then return false, false end   -- doppelt gemeldet
    lastBoss[key] = now
    local m = Mine()
    m.b = math.min(MAX_B, m.b + 1)
    local run = false
    if kind == "party" then
        local instName, _, _, _, _, _, _, instID = GetInstanceInfo()
        if ns.AnySecret(instName, instID) then instName, instID = nil, nil end
        local inst = tostring(instID or instName or "?")
        if not lastRun[inst] or now - lastRun[inst] >= RUN_GAP then
            run = true
            m.d = math.min(MAX_D, m.d + 1)
            -- eigene Läufe je Dungeon und Jahr
            local d = ns.Dungeons and ns.Dungeons.Here and ns.Dungeons.Here()
            local dkey = d and d.key or (type(instName) == "string" and ns.Clean(instName, 40)) or nil
            if dkey then
                local year = date("*t", now).year
                GuildPrideDB.weeklyRuns = type(GuildPrideDB.weeklyRuns) == "table" and GuildPrideDB.weeklyRuns or {}
                local runs = GuildPrideDB.weeklyRuns
                runs[year] = type(runs[year]) == "table" and runs[year] or {}
                local n = 0
                for _ in pairs(runs[year]) do n = n + 1 end
                if runs[year][dkey] or n < 80 then runs[year][dkey] = (runs[year][dkey] or 0) + 1 end
                for y in pairs(runs) do if type(y) ~= "number" or y < year - 2 then runs[y] = nil end end
            end
        end
        lastRun[inst] = now
    end
    m.ver = math.max(now, m.ver + 1)
    Store(ns.Me(), m.ver, m.d, m.b, m.m)
    ns.Debounce("weeklySend", 20, function() Send() end)
    Changed()
    return true, run
end
-- für Tests
function W.ResetSession() wipe(lastBoss); wipe(lastRun); rolledFor = nil end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "ENCOUNTER_END", "PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, ...)
    if not GuildPrideDB then return end
    if event == "ENCOUNTER_END" then
        local id, name, _, _, success = ...
        W.OnEncounter(id, name, success)
    else
        C_Timer.After(40, function()
            if not IsInGuild() or not W.Wanted() then return end
            local m = Mine()
            if m.ver > 0 then Store(ns.Me(), m.ver, m.d, m.b, m.m); Send() end
            ns.Queue("GWQ", nil, W.WeekId())
        end)
    end
end)

-- Zeile „Dein Beitrag“ für den Reiter Ziele
function W.MineText()
    local m = Mine()
    return (L["Diese Woche (noch %d Tage): dein Beitrag %d Dungeonläufe, %d Bosse"]):format(W.DaysLeft(), m.d, m.b)
end
