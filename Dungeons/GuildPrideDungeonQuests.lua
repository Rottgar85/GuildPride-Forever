-- GuildPride: Quests je Dungeon mit Vorquest-Reihe und Startpunkt (Reiter „Dungeons“ → „Quests“)
-- Daten: GuildPrideDungeonQuestData.lua (Wowhead Forever). Questnamen kommen in deiner Sprache vom
-- Spiel, solange es sie kennt; NPC-Namen stehen nur englisch in den Daten.
local _, ns = ...
local L = ns.L

local Q = {}
ns.DungeonQuests = Q

local function Data()
    local d = ns.DungeonQuestData
    return type(d) == "table" and d or { inst = {}, q = {} }
end

function Q.Get(id) return Data().q[tonumber(id) or 0] end

-- Name des Gebiets (Kartennummer der Weltkarte) in deiner Sprache
function Q.ZoneName(map)
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    if type(info) == "table" and type(info.name) == "string" then return info.name end
    return "?"
end

---------------------------------------------------------------------
-- Namen und Stand der Quests
---------------------------------------------------------------------
local asked = {}
function Q.Title(id)
    local q = Q.Get(id)
    local api = C_QuestLog and C_QuestLog.GetTitleForQuestID
    local title = api and api(id)
    if type(title) == "string" and title ~= "" and not ns.IsSecret(title) then return title end
    if not asked[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        asked[id] = true
        pcall(C_QuestLog.RequestLoadQuestByID, id)
    end
    return q and q[1] or ("#" .. tostring(id))
end

-- "done" (abgeschlossen), "log" (im Questlog) oder nil
function Q.State(id)
    if ns.QuestBook and ns.QuestBook.TurnedIn(id) then return "done" end
    local api = C_QuestLog
    if api and api.IsQuestFlaggedCompleted and api.IsQuestFlaggedCompleted(id) == true then return "done" end
    if IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(id) == true then return "done" end
    local idx = api and api.GetLogIndexForQuestID and api.GetLogIndexForQuestID(id)
    if type(idx) == "number" and idx > 0 then return "log" end
    return nil
end

---------------------------------------------------------------------
-- Wer darf die Quest machen?
---------------------------------------------------------------------
local function MyFaction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "A" or (f == "Horde" and "H" or nil)
end

local function MyClass()
    if not UnitClass then return nil end
    local token = select(2, UnitClass("player"))
    return type(token) == "string" and token or nil
end

-- side: "A", "H" oder nil (beide); cls: Klassen-Kürzel durch Komma getrennt oder nil
function Q.Allowed(q, faction, class)
    if type(q) ~= "table" then return false end
    faction = faction or MyFaction()
    class = class or MyClass()
    if q.side and faction and q.side ~= faction then return false end
    if q.cls and class and not (("," .. q.cls .. ","):find("," .. class .. ",", 1, true)) then return false end
    return true
end

---------------------------------------------------------------------
-- Vorquest-Reihe: alle Vorquests vor dieser Quest, die erste zuerst
---------------------------------------------------------------------
-- q.pre = { IDs } (alle nötig) oder mit q.one = true: eine davon (die erste, die du machen darfst)
function Q.Chain(id, faction, class)
    local out, seen = {}, {}
    local function Walk(qid, depth)
        if seen[qid] or depth > 25 then return end
        seen[qid] = true
        local q = Q.Get(qid)
        if q and q.pre then
            if q.one then
                local pick
                for _, p in ipairs(q.pre) do
                    local pq = Q.Get(p)
                    if pq and Q.Allowed(pq, faction, class) then pick = p; break end
                end
                if pick then Walk(pick, depth + 1) end
            else
                for _, p in ipairs(q.pre) do
                    local pq = Q.Get(p)
                    if not pq or Q.Allowed(pq, faction, class) then Walk(p, depth + 1) end
                end
            end
        end
        out[#out + 1] = qid
    end
    Walk(tonumber(id), 0)
    return out
end

-- Quests eines Dungeons, die du machen darfst, nach Stufe sortiert
function Q.ForDungeon(d, faction, class)
    local out = {}
    for _, id in ipairs(d and Data().inst[d.key] or {}) do
        local q = Q.Get(id)
        if q and Q.Allowed(q, faction, class) then out[#out + 1] = id end
    end
    table.sort(out, function(a, b)
        local qa, qb = Q.Get(a), Q.Get(b)
        if (qa[2] or 0) ~= (qb[2] or 0) then return (qa[2] or 0) < (qb[2] or 0) end
        return a < b
    end)
    return out
end

-- Startpunkt als Text: „Gryan Stoutmantle – Westfall 56.2, 47.5“
-- q.s = { NPC oder Objekt, Karte, x, y } (Karte 0: Ort unbekannt); q.item = Gegenstand, mit dem sie beginnt
function Q.StartText(id)
    local q = Q.Get(id)
    local s = q and q.s
    if not s then
        if q and q.item then return "|cff999999" .. (L["Beginnt mit dem Gegenstand „%s“"]):format(q.item) .. "|r" end
        return "|cff999999" .. L["Start unbekannt"] .. "|r"
    end
    if not (s[2] and s[2] > 0) then return s[1] end
    local where = Q.ZoneName(s[2])
    if s[3] then where = ("%s %.1f, %.1f"):format(where, s[3], s[4]) end
    return ("%s – %s"):format(s[1], where)
end

-- Wegpunkt zum Start setzen und die Karte dort öffnen; true, wenn es geklappt hat
function Q.ShowStart(id)
    local q = Q.Get(id)
    local s = q and q.s
    local map = s and s[3] and s[2] and s[2] > 0 and s[2]
    local title = Q.Title(id)
    if not map then
        ns.Print((L["%s: Den Startpunkt kann GuildPride nicht auf der Karte zeigen (%s)."]):format(title, Q.StartText(id)))
        return false
    end
    local N = ns.CraftNPC
    if N and N.Waypoint then N.Waypoint(map, s[3] / 100, s[4] / 100, s[1] .. ": " .. title) end
    if N and N.OpenMap then N.OpenMap(map) end
    ns.Print((L["Wegpunkt: %s – %s"]):format(title, Q.StartText(id)))
    return true
end
