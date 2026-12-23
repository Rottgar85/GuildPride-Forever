-- GuildPride: Levelroute im Questbuch (/gp route, Eintrag „Levelroute“ links im Questbuch; Schalter levelRoute)
-- Schlägt je Charakterstufe vor, wo es weitergeht: die Gebiete mit den meisten Quests, die du gerade
-- annehmen kannst und die zu deiner Stufe passen, darin die Questgeber in kurzer Reihenfolge
-- (immer zum nächstgelegenen, im eigenen Gebiet ab deiner Position).
-- Alles kommt aus den Questbuch-Daten (Quests/GuildPrideQuestData.lua) und ns.QuestBook:
--   Fraktion, Volk, Klasse (B.Allowed über B.Zones), Erledigtes (Spiel und eigene Haken), Vorgänger
--   (B.Available), Startpunkte (B.Start). Das Stufenfenster eines Gebiets ist aus den Queststufen
--   seiner Ketten gerechnet (15.–85. Perzentil), kein fester Tabellenwert.
-- Nichts wird gespeichert oder gesendet. Der Tagesplaner (Comfort/GuildPridePlanner.lua) zeigt die
-- nächsten Schritte der Levelroute statt der Ketten im Gebiet.
local ADDON, ns = ...
local L = ns.L

local R = {}
ns.LevelRoute = R

local MAX_ZONES = 5        -- so viele Gebiete zeigt die Route
local MAX_STEPS = 12       -- je Gebiet so viele Questgeber
local BELOW, ABOVE = 5, 3  -- Quest passt: Queststufe von Stufe-5 bis Stufe+3 (orange zählt, rot nicht)
local CAP = 60             -- Höchststufe

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function R.Wanted() return Opt("levelRoute") end
-- von Hand übersprungene Quests (GuildPrideRouteGuide.lua)
function R.Skipped(id) return ns.RouteGuide ~= nil and ns.RouteGuide.IsSkipped(id) end

local function Book() return ns.QuestBook end
local function Data()
    local d = ns.QuestData
    return type(d) == "table" and type(d.q) == "table" and d or { zones = {}, q = {} }
end
local function QLevel(id)
    local q = Data().q[id]
    return q and tonumber(q[2]) or 0
end

---------------------------------------------------------------------
-- Rechnen (rein, getestet)
---------------------------------------------------------------------
function R.Fits(questLevel, level)
    questLevel, level = tonumber(questLevel) or 0, tonumber(level) or 1
    return questLevel > 0 and questLevel >= level - BELOW and questLevel <= level + ABOVE
end

-- Stufenfenster eines Gebiets (Eintrag aus B.Zones): unteres und oberes Perzentil der Queststufen
function R.Window(z)
    local lv = {}
    for _, c in ipairs(type(z) == "table" and z.chains or {}) do
        for _, id in ipairs(c.ids or {}) do
            local l = QLevel(id)
            if l > 0 then lv[#lv + 1] = l end
        end
    end
    if #lv == 0 then return nil end
    table.sort(lv)
    -- Forever hat in vielen Gebieten Ketten für die Höchststufe: die verzerren das Fenster der Leveler
    if lv[1] < CAP and lv[#lv] >= CAP then
        local low = {}
        for _, l in ipairs(lv) do if l < CAP then low[#low + 1] = l end end
        lv = low
    end
    local function At(p) return lv[math.max(1, math.min(#lv, math.floor(p * (#lv - 1) + 1.5)))] end
    return At(0.15), At(0.85)
end

-- Nächste Schritte in einem Gebiet: je Kette die erste offene Quest, wenn du sie jetzt annehmen kannst
-- (oder sie schon im Log ist) und sie zur Stufe passt. extra = passende spätere Teile der Ketten.
function R.ZoneSteps(z, me)
    local B = Book()
    local steps, seen, extra = {}, {}, 0
    if not (B and B.Done and B.Available) then return steps, extra end
    for _, c in ipairs(z.chains or {}) do
        local first = true
        for _, id in ipairs(c.ids or {}) do
            if not B.Done(id) then
                local ql = QLevel(id)
                if first then
                    first = false
                    local inLog = B.InLog and B.InLog(id) or false
                    if not seen[id] and not R.Skipped(id) and R.Fits(ql, me.level) and (inLog or B.Available(id, me)) then
                        seen[id] = true
                        local s = B.Start and B.Start(id)
                        steps[#steps + 1] = { id = id, c = c, lvl = ql, inLog = inLog, giver = s and s.name,
                            map = s and s.map, x = s and s.map and s.x and s.x / 100, y = s and s.map and s.y and s.y / 100 }
                    end
                elseif R.Fits(ql, (me.level or 1) + 2) then
                    extra = extra + 1
                end
            end
        end
    end
    return steps, extra
end

-- Reihenfolge: auf der Karte des Gebiets immer zum nächsten Geber (ab sx, sy oder ab der niedrigsten
-- Quest); Geber auf anderen Karten oder ohne Ort danach, nach Stufe
function R.Order(steps, map, sx, sy)
    local on, off, out = {}, {}, {}
    for _, s in ipairs(steps) do
        if s.map == map and s.x and s.y then on[#on + 1] = s else off[#off + 1] = s end
    end
    local function ByLevel(a, b)
        if a.lvl ~= b.lvl then return a.lvl < b.lvl end
        return a.id < b.id
    end
    table.sort(on, ByLevel)
    table.sort(off, ByLevel)
    if not (sx and sy) and on[1] then sx, sy = on[1].x, on[1].y end
    while #on > 0 do
        local bi, bd = 1, nil
        for i, s in ipairs(on) do
            local d = (s.x - sx) ^ 2 + (s.y - sy) ^ 2
            if not bd or d < bd - 1e-12 then bi, bd = i, d end
        end
        local s = table.remove(on, bi)
        out[#out + 1] = s
        sx, sy = s.x, s.y
    end
    for _, s in ipairs(off) do out[#out + 1] = s end
    return out
end

-- Route: { { file, map, name, lo, hi, here, score, extra, steps } } – das passendste Gebiet zuerst.
-- here = { map, x, y } (x, y 0–1); ohne Angabe gilt der eigene Standort
function R.Plan(me, here)
    local B = Book()
    if not (B and B.Zones) then return {} end
    me = me or (B.Me and B.Me()) or { level = 1 }
    if here == nil then here = R.Here() end
    local lvl = me.level or 1
    local out = {}
    for _, z in ipairs(B.Zones(me) or {}) do
        local steps, extra = R.ZoneSteps(z, me)
        if #steps > 0 then
            local lo, hi = R.Window(z)
            local isHere = here ~= nil and here.map ~= nil and here.map == z.map
            -- offene Quests nah an der Stufe zählen doppelt, deutlich niedrigere und schon angenommene einfach
            local open, score = 0, 0
            for _, s in ipairs(steps) do
                if not s.inLog then open = open + 1 end
                score = score + ((not s.inLog and s.lvl >= lvl - 2 and s.lvl <= lvl + 2) and 2 or 1)
            end
            score = score + math.min(extra, 20) * 0.5
            if isHere then score = score + 3 end                                   -- kein Weg dorthin
            if lo and (lvl < lo - 2 or lvl > hi + 2) then score = score - 4 end     -- Gebiet passt nicht zur Stufe
            if hi and lvl > hi then score = score - 2 * (lvl - hi) end              -- Gebiet läuft aus
            out[#out + 1] = { file = z.file, map = z.map, name = z.name, lo = lo, hi = hi, here = isHere, score = score,
                extra = extra, open = open,
                steps = R.Order(steps, z.map, isHere and here.x or nil, isHere and here.y or nil) }
        end
    end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        local da = a.lo and math.abs((a.lo + a.hi) / 2 - lvl) or 99
        local db = b.lo and math.abs((b.lo + b.hi) / 2 - lvl) or 99
        if da ~= db then return da < db end
        return tostring(a.name) < tostring(b.name)
    end)
    while #out > MAX_ZONES do table.remove(out) end
    return out
end

-- Die nächsten n Questgeber der Route (ohne Quests, die schon im Log sind): { { id, lvl, giver, zone, map, x, y } }
function R.Next(me, here, n)
    n = n or 1
    local list = {}
    if here == nil then here = R.Here() end
    for _, z in ipairs(R.Plan(me, here)) do
        for _, s in ipairs(z.steps) do
            if #list >= n then return list end
            if not s.inLog then
                list[#list + 1] = { id = s.id, lvl = s.lvl, giver = s.giver, zone = z.name, map = s.map, x = s.x, y = s.y, c = s.c }
            end
        end
    end
    return list
end

-- Zeilen für die rechte Spalte des Questbuchs (Form wie B.Rows): Überschrift je Gebiet, dann die Quests
function R.Rows(me, here)
    local B = Book()
    local rows = {}
    for i, z in ipairs(R.Plan(me, here)) do
        local text = (i == 1 and "> " or "") .. z.name
        if z.lo then text = text .. "  ·  " .. (L["Quests Stufe %d–%d"]):format(z.lo, z.hi) end
        text = text .. "  ·  " .. (L["%d jetzt, %d danach"]):format(#z.steps, z.extra)
        if z.here then text = text .. "  ·  " .. L["hier"] end
        rows[#rows + 1] = { t = "head", text = text }
        for k, s in ipairs(z.steps) do
            if k > MAX_STEPS then break end
            rows[#rows + 1] = { t = "quest", id = s.id, c = s.c, zone = z.name, done = false, game = false, route = true,
                pinned = B and B.Pinned and B.Pinned("quest", s.id) or false }
        end
    end
    return rows
end

---------------------------------------------------------------------
-- Spiel
---------------------------------------------------------------------
-- Gebietskarte und Position (0–1) des Spielers; Stadtteile und Höhlen zählen zu ihrem Gebiet
local ZONE = 3
function R.Here()
    local M = C_Map
    if not (M and M.GetBestMapForUnit) then return nil end
    local ok, id = pcall(M.GetBestMapForUnit, "player")
    if not ok or type(id) ~= "number" or (ns.IsSecret and ns.IsSecret(id)) then return nil end
    for _ = 1, 5 do
        local info = M.GetMapInfo and M.GetMapInfo(id)
        if type(info) ~= "table" or not info.mapType or info.mapType <= ZONE or not info.parentMapID or info.parentMapID == 0 then break end
        id = info.parentMapID
    end
    local here = { map = id }
    if M.GetPlayerMapPosition then
        local ok2, pos = pcall(M.GetPlayerMapPosition, id, "player")
        if ok2 and not ns.IsSecret(pos) and type(pos) == "table" and pos.GetXY then
            local ok3, x, y = pcall(pos.GetXY, pos)
            if ok3 and not ns.AnySecret(x, y) and type(x) == "number" and type(y) == "number" and x > 0 and y > 0 then here.x, here.y = x, y end
        end
    end
    return here
end

-- Wegpunkt zum nächsten Questgeber der Route
function R.ShowNext()
    local B = Book()
    local s = R.Next(nil, nil, 1)[1]
    if not (s and B and B.ShowStart) then
        ns.Print(L["Levelroute: gerade keine passende Quest – schau ins Questbuch (/gp questbuch)."])
        return false
    end
    return B.ShowStart(s.id)
end

function R.Open()
    local B = Book()
    if ns.RouteStep and ns.RouteStep.Open then ns.RouteStep.Open(true)   -- Schrittansicht (GuildPrideRouteStep.lua)
    elseif ns.RouteUI and ns.RouteUI.Open then ns.RouteUI.Open(true)   -- Pfad-Fenster (GuildPrideRouteUI.lua)
    elseif B and B.ShowView then B.ShowView("route") else R.ShowNext() end
end

ns.Command({ "route", "levelroute", "lvlroute" }, function(rest)
    if not R.Wanted() then
        ns.Print(L["Die Levelroute ist aus (Einstellungen › Komfort)."])
        return
    end
    rest = strtrim(rest or ""):lower()
    if rest == "weiter" or rest == "next" or rest == "wegpunkt" then R.ShowNext()
    elseif (rest == "pfeil" or rest == "arrow") and ns.RouteUI and ns.RouteUI.ToggleArrow then ns.RouteUI.ToggleArrow()
    elseif (rest == "pfad" or rest == "übersicht" or rest == "uebersicht") and ns.RouteUI then ns.RouteUI.Open(true)
    elseif ns.RouteStep and ns.RouteStep.Command and ns.RouteStep.Command(rest) then   -- größe, breite, deckkraft, transparent, …
    else R.Open() end
end)
