-- GuildPride: Questbuch – Questketten je Gebiet als To-Do-Liste zum Abhaken
-- Daten: GuildPrideQuestData.lua (aus BtWQuestsClassic von Breen, nur Questnummern, Namen, Stufen, Ketten).
-- Fenster: Quests/GuildPrideQuestBookUI.lua (Reiter „Questbuch“, /gp questbuch).
-- Was das Spiel als erledigt kennt, ist von selbst abgehakt; zusätzlich kannst du Quests von Hand
-- abhaken und Quests oder ganze Ketten auf die eigene Liste setzen. Nichts davon wird gesendet.
-- Gespeichert: GuildPrideDB.questBook[Charakter] = { done = { [id] = true }, pinQ = { [id] = true }, pinC = { [Kettenschlüssel] = true } }
--              GuildPrideDB.questBookView = { hideDone = bool, level = bool, only = nil|"open"|"dungeon", sort = nil|"xp"|"name" }
--              GuildPrideDB.questLearned[id] = { Name, Karte, x, y, Nummer [, "o"] }: Questgeber, die du selbst gefunden hast (nur lokal)
local _, ns = ...
local L = ns.L

local B = {}
ns.QuestBook = B

local function Data()
    local d = ns.QuestData
    return type(d) == "table" and d or { zones = {}, q = {} }
end

---------------------------------------------------------------------
-- Wer bin ich? (für die Filter; in Tests übergeben)
---------------------------------------------------------------------
function B.Me()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local _, race, class
    if UnitRace then _, race = UnitRace("player") end
    if UnitClass then _, class = UnitClass("player") end
    return {
        faction = faction == "Alliance" and "A" or (faction == "Horde" and "H" or nil),
        race = type(race) == "string" and race or nil,
        class = type(class) == "string" and class:upper() or nil,
        level = tonumber(UnitLevel and UnitLevel("player")) or 1,
    }
end

-- Einschränkung einer Quest oder Kette: nil = alle; sonst "A", "H", "rVolk", "cKLASSE" (mehrere: "rHuman/Dwarf", "cMAGE/PRIEST"), mit „+“ verbunden (alles muss passen)
function B.Allowed(tag, me)
    if not tag or tag == false then return true end
    me = me or B.Me()
    for part in tostring(tag):gmatch("[^+]+") do
        local kind, what = part:sub(1, 1), part:sub(2)
        if part == "A" or part == "H" then
            if me.faction and me.faction ~= part then return false end
        elseif kind == "r" then
            if me.race and not (("/" .. what .. "/"):find("/" .. me.race .. "/", 1, true)) then return false end
        elseif kind == "c" then
            if me.class and not (("/" .. what .. "/"):find("/" .. me.class .. "/", 1, true)) then return false end
        end
    end
    return true
end

---------------------------------------------------------------------
-- Gespeicherte Haken
---------------------------------------------------------------------
local function Mine()
    if type(GuildPrideDB) ~= "table" then return { done = {}, pinQ = {}, pinC = {} } end
    if type(GuildPrideDB.questBook) ~= "table" then GuildPrideDB.questBook = {} end
    local me = ns.Me()
    local e = GuildPrideDB.questBook[me]
    if type(e) ~= "table" then e = {}; GuildPrideDB.questBook[me] = e end
    for _, k in ipairs({ "done", "pinQ", "pinC" }) do
        if type(e[k]) ~= "table" then e[k] = {} end
    end
    return e
end
B.Mine = Mine

function B.View()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.questBookView) ~= "table" then GuildPrideDB.questBookView = {} end
    return GuildPrideDB.questBookView
end

-- Was das Spiel als erledigt kennt (kurz gemerkt, bis B.Invalidate())
local gameCache = {}
function B.Invalidate() gameCache = {} end
-- In dieser Sitzung abgegeben: Beim Ereignis führt das Spiel die Quest manchmal noch als offen,
-- und dieses „offen“ würde sonst gemerkt bleiben
local turnedIn = {}
function B.TurnedIn(id) return turnedIn[id] == true end
do
    local f = CreateFrame("Frame")
    ns.RegisterEvents(f, "QUEST_TURNED_IN", "QUEST_ACCEPTED")
    f:SetScript("OnEvent", function(_, event, a, b)
        local id = event == "QUEST_ACCEPTED" and (b or a) or a   -- Classic: Platz im Log, dann Nummer
        if ns.IsSecret(id) or type(id) ~= "number" then return end
        turnedIn[id] = event == "QUEST_TURNED_IN" or nil
    end)
end
function B.GameDone(id)
    if turnedIn[id] then return true end
    local c = gameCache[id]
    if c ~= nil then return c end
    local done = false
    local api = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if api and api(id) == true then done = true
    elseif IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(id) == true then done = true end
    gameCache[id] = done
    return done
end

function B.InLog(id)
    local idx = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
    return type(idx) == "number" and idx > 0
end

function B.Done(id) return B.GameDone(id) or Mine().done[id] == true end

-- Von Hand abhaken oder zurücknehmen (was das Spiel weiß, bleibt abgehakt)
function B.SetDone(id, on)
    Mine().done[id] = on and true or nil
end
function B.Toggle(id)
    if B.GameDone(id) then return end
    B.SetDone(id, not Mine().done[id])
end

function B.Pinned(kind, key) return Mine()[kind == "chain" and "pinC" or "pinQ"][key] == true end
function B.TogglePin(kind, key)
    local t = Mine()[kind == "chain" and "pinC" or "pinQ"]
    if t[key] then t[key] = nil else t[key] = true end
    if ns.QuestHelp and ns.QuestHelp.Forget then ns.QuestHelp.Forget() end
end

---------------------------------------------------------------------
-- Namen
---------------------------------------------------------------------
local asked = {}
function B.Name(id)
    local api = C_QuestLog and C_QuestLog.GetTitleForQuestID
    local title = api and api(id)
    if not ns.IsSecret(title) and type(title) == "string" and title ~= "" then return title end
    if not asked[id] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        asked[id] = true
        pcall(C_QuestLog.RequestLoadQuestByID, id)
    end
    local names = ns.QuestNames
    local own = type(names) == "table" and type(names.q) == "table" and names.q[id]
    if type(own) == "string" and own ~= "" then return own end
    local q = Data().q[id]
    return q and q[1] ~= "?" and q[1] or ("#" .. tostring(id))
end

local function Humanize(file)
    return (tostring(file):gsub("(%l)(%u)", "%1 %2"))
end
function B.ZoneName(z)
    local info = z[2] and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(z[2])
    if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then return info.name end
    return Humanize(z[1])
end

---------------------------------------------------------------------
-- Dungeonquests: aus den Quests je Dungeon (GuildPrideDungeonQuestData.lua), sonst so, wie das Spiel sie kennzeichnet
---------------------------------------------------------------------
local TAG_DUNGEON = 81          -- Enum.QuestTag.Dungeon
local dungeonKeys, dungeonFor   -- Quest -> { Dungeon-Schlüssel }
local function DungeonKeys(id)
    local d = ns.DungeonQuestData
    if not dungeonKeys or dungeonFor ~= d then
        dungeonKeys, dungeonFor = {}, d
        for key, ids in pairs(type(d) == "table" and type(d.inst) == "table" and d.inst or {}) do
            for _, qid in ipairs(ids) do
                local list = dungeonKeys[qid]
                if not list then list = {}; dungeonKeys[qid] = list end
                list[#list + 1] = key
            end
        end
        for _, list in pairs(dungeonKeys) do table.sort(list) end
    end
    return dungeonKeys[id]
end

-- Namen der Dungeons einer Quest; Flügel derselben Instanz zählen als einer
function B.Dungeons(id)
    local out, at = {}, {}
    local D = ns.Dungeons
    for _, key in ipairs(DungeonKeys(id) or {}) do
        local d = D and D.Get and D.Get(key)
        local name = d and D.Name and D.Name(d) or key
        local map = d and d.map or key
        if not at[map] then
            out[#out + 1] = name
            at[map] = #out
        else
            local zone = type(map) == "number" and GetRealZoneText and GetRealZoneText(map)
            out[at[map]] = type(zone) == "string" and zone ~= "" and zone or out[at[map]]:gsub(":.*$", "")
        end
    end
    return out
end

function B.IsDungeon(id)
    if DungeonKeys(id) then return true end
    local fn = C_QuestLog and C_QuestLog.GetQuestTagInfo
    if not fn then return false end
    local ok, info = pcall(fn, id)
    local tag = ok and type(info) == "table" and info.tagID
    return not ns.IsSecret(tag) and tag == TAG_DUNGEON
end

-- Name für die Zeile: der Dungeon, „mehrere Dungeons“ oder nil (nur vom Spiel gekennzeichnet)
function B.DungeonText(id)
    local names = B.Dungeons(id)
    if #names > 1 then return L["mehrere Dungeons"] end
    return names[1]
end

-- Kennzeichen „[D] Dungeonname“ zum Anhängen, "" bei anderen Quests; short: nur [D], plain: ohne Farbe
function B.DungeonTag(id, short, plain)
    if not B.IsDungeon(id) then return "" end
    local name = not short and B.DungeonText(id)
    local text = "[D]" .. (name and (" " .. name) or "")
    return plain and ("  " .. text) or ("  |cffff9933" .. text .. "|r")
end

function B.ChainDungeon(c)
    for _, id in ipairs(c.ids) do if B.IsDungeon(id) then return true end end
    return false
end

---------------------------------------------------------------------
-- Gebiete und Ketten für mich
---------------------------------------------------------------------
-- Kette = { key, zone (Gebietsname), file, name (Quest-ID), lvl, ids = { erlaubte Quests in Reihenfolge } }
local function Chains(zone, me)
    local out, D = {}, Data()
    for _, c in ipairs(zone[3]) do
        if B.Allowed(c[3], me) then
            local ids = {}
            for _, id in ipairs(c[4]) do
                local q = D.q[id]
                if B.Allowed(q and q[4], me) then ids[#ids + 1] = id end
            end
            if #ids > 0 then
                out[#out + 1] = { key = zone[1] .. ":" .. c[4][1], file = zone[1], map = zone[2], name = c[1], lvl = c[2], ids = ids }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.lvl ~= b.lvl then return a.lvl < b.lvl end
        return a.ids[1] < b.ids[1]
    end)
    -- dieselbe Quest steht in einem Gebiet nur einmal: in der ersten Kette, in der sie vorkommt
    local seen, unique = {}, {}
    for _, c in ipairs(out) do
        local ids = {}
        for _, id in ipairs(c.ids) do
            if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        end
        if #ids > 0 then c.ids = ids; unique[#unique + 1] = c end
    end
    return unique
end

-- Gemerkte Ketten, die es unter ihrem alten Schlüssel nicht mehr gibt (Gebiet berichtigt, Doppeltes entfernt), neu zuordnen
function B.FixPins()
    local mine = Mine()
    local keys, home = {}, {}
    for _, z in ipairs(Data().zones) do
        for _, c in ipairs(z[3]) do
            local key = z[1] .. ":" .. c[4][1]
            keys[key] = true
            for _, id in ipairs(c[4]) do home[id] = home[id] or key end
        end
    end
    local old = {}
    for key in pairs(mine.pinC) do if not keys[key] then old[#old + 1] = key end end
    for _, key in ipairs(old) do
        local new = home[tonumber(tostring(key):match(":(%d+)$") or "") or 0]
        mine.pinC[key] = nil
        if new then mine.pinC[new] = true end
    end
end

-- Alle Gebiete mit mindestens einer Kette für mich, nach dem Namen
-- Die Ketten hängen nur an Daten, Fraktion, Volk und Klasse: einmal berechnen (sonst rund 4000 Quests
-- je Aufruf). Die Ketten gehören allen Aufrufern gemeinsam: nur lesen, nicht ändern.
local chainsOf, chainsKey, chainsData
function B.Zones(me)
    me = me or B.Me()
    local out, D = {}, Data()
    local key = tostring(me.faction) .. "|" .. tostring(me.race) .. "|" .. tostring(me.class)
    if chainsData ~= D or chainsKey ~= key then chainsOf, chainsKey, chainsData = {}, key, D end
    for _, z in ipairs(D.zones) do
        local chains = chainsOf[z]
        if not chains then chains = Chains(z, me); chainsOf[z] = chains end
        if #chains > 0 then out[#out + 1] = { file = z[1], map = z[2], name = B.ZoneName(z), chains = chains } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Zahl erledigter Quests in einer Kettenliste: erledigt, gesamt
function B.Count(chains)
    local done, total = 0, 0
    for _, c in ipairs(chains) do
        for _, id in ipairs(c.ids) do
            total = total + 1
            if B.Done(id) then done = done + 1 end
        end
    end
    return done, total
end

function B.ChainDone(c)
    for _, id in ipairs(c.ids) do if not B.Done(id) then return false end end
    return true
end

-- Ganze Kette abhaken (alles Offene) oder – wenn schon alles erledigt – von Hand Abgehaktes zurücknehmen
function B.ToggleChain(c)
    if B.ChainDone(c) then
        for _, id in ipairs(c.ids) do Mine().done[id] = nil end
    else
        for _, id in ipairs(c.ids) do if not B.GameDone(id) then Mine().done[id] = true end end
    end
end

-- Zu hohe oder längst graue Ketten ausblenden: Kette ab Stufe lvl, Quests mit Stufe level
function B.LevelFits(c, me)
    local lvl = me.level or 1
    if (c.lvl or 1) > lvl + 3 then return false end
    local top = 0
    for _, id in ipairs(c.ids) do
        local q = Data().q[id]
        if q and q[2] and q[2] > top then top = q[2] end
    end
    return top == 0 or top >= lvl - 8
end

---------------------------------------------------------------------
-- Zeilen für die Liste
-- view: Gebietsdatei (z. B. "Westfall") oder "todo"; opts: hideDone, level; folded[Kettenschlüssel] = true
-- Zeilen: { t = "chain", c, done, total, folded, pinned } | { t = "quest", id, c, done, game, pinned } | { t = "head", text }
---------------------------------------------------------------------
local function AddChain(rows, c, opts, me, folded)
    local done, total = B.Count({ c })
    if opts.hideDone and done == total then return false end
    if opts.level and not B.LevelFits(c, me) and done < total then return false end
    local isFolded = folded and folded[c.key] == true
    rows[#rows + 1] = { t = "chain", c = c, done = done, total = total, folded = isFolded, pinned = B.Pinned("chain", c.key) }
    if not isFolded then
        for _, id in ipairs(c.ids) do
            rows[#rows + 1] = { t = "quest", id = id, c = c, done = B.Done(id), game = B.GameDone(id), pinned = B.Pinned("quest", id) }
        end
    end
    return true
end

function B.Rows(view, opts, me, folded)
    opts, me = opts or {}, me or B.Me()
    local zones = B.Zones(me)
    local rows = {}
    if view == "todo" then
        local mine = Mine()
        local seen = {}
        for _, z in ipairs(zones) do
            for _, c in ipairs(z.chains) do
                if mine.pinC[c.key] then
                    if AddChain(rows, c, opts, me, folded) then seen[c.key] = true end
                end
            end
        end
        -- einzelne Quests (nicht schon über eine gemerkte Kette sichtbar)
        local singles = {}
        for id in pairs(mine.pinQ) do
            if not (opts.hideDone and B.Done(id)) then
                for _, z in ipairs(zones) do
                    for _, c in ipairs(z.chains) do
                        if not seen[c.key] then
                            for _, qid in ipairs(c.ids) do
                                if qid == id then singles[#singles + 1] = { id = id, c = c, zone = z.name } end
                            end
                        end
                    end
                end
            end
        end
        table.sort(singles, function(a, b)
            local qa, qb = Data().q[a.id], Data().q[b.id]
            local la, lb = qa and qa[2] or 0, qb and qb[2] or 0
            if la ~= lb then return la < lb end
            return a.id < b.id
        end)
        if #singles > 0 then
            rows[#rows + 1] = { t = "head", text = L["Einzelne Quests"] }
            local shown = {}
            for _, s in ipairs(singles) do
                if not shown[s.id] then
                    shown[s.id] = true
                    rows[#rows + 1] = { t = "quest", id = s.id, c = s.c, zone = s.zone, done = B.Done(s.id), game = B.GameDone(s.id), pinned = true }
                end
            end
        end
        return rows
    end
    for _, z in ipairs(zones) do
        if z.file == view then
            for _, c in ipairs(z.chains) do AddChain(rows, c, opts, me, folded) end
            break
        end
    end
    return rows
end

---------------------------------------------------------------------
-- Kacheln (Anzeige rechts im Reiter): jede Kette eine Kachel, einzelne Quests direkt als Quest-Kachel
---------------------------------------------------------------------
local ALL_FOLDED = setmetatable({}, { __index = function() return true end })

-- Name ohne Anfrage an das Spiel (fürs Suchen und Sortieren vieler Quests)
function B.PlainName(id)
    local names = type(ns.QuestNames) == "table" and ns.QuestNames.q
    local q = Data().q[id]
    return type(names) == "table" and names[id] or (q and q[1]) or ""
end

local function IdsOf(it) return it.t == "chain" and it.c.ids or { it.id } end

-- Erfahrung, die eine Kachel noch bringt (Kette: alle offenen Quests; unbekannt = 0)
function B.TileXP(it, me)
    local sum = 0
    for _, id in ipairs(IdsOf(it)) do
        if not B.Done(id) then sum = sum + (B.Reward(id, me and me.level or 1)) end
    end
    return sum
end

-- Passt eine Kachel zum Filter? only: "open" = etwas annehmbar, "dungeon" = Dungeonquest dabei
function B.TileFits(it, only, me)
    if not only then return true end
    for _, id in ipairs(IdsOf(it)) do
        if only == "open" and B.Available(id, me) or only == "dungeon" and B.IsDungeon(id) then return true end
    end
    return false
end

-- Filtern und sortieren; Überschriften bleiben stehen, sortiert wird nur dazwischen
local function Arrange(items, opts, me)
    local out, part = {}, {}
    local function flush()
        if opts.sort then
            for i, p in ipairs(part) do
                p.at = i
                p.key = opts.sort == "xp" and -B.TileXP(p.it, me) or B.Lower(B.PlainName(p.it.t == "chain" and p.it.c.name or p.it.id))
            end
            table.sort(part, function(a, b)
                if a.key ~= b.key then return a.key < b.key end
                return a.at < b.at
            end)
        end
        for _, p in ipairs(part) do out[#out + 1] = p.it end
        part = {}
    end
    for _, it in ipairs(items) do
        if it.t == "head" then
            flush()
            out[#out + 1] = it
        elseif B.TileFits(it, opts.only, me) then
            if opts.sort == "xp" then it.xp = B.TileXP(it, me) end
            part[#part + 1] = { it = it }
        end
    end
    flush()
    -- Überschrift ohne Kacheln darunter: weg
    for i = #out, 1, -1 do
        if out[i].t == "head" and (not out[i + 1] or out[i + 1].t == "head") then table.remove(out, i) end
    end
    return out
end

-- Bei wem man die Quest abgibt (nur bei Quests, deren Kette mehrere gleichen Namens hat)
function B.Finish(id)
    local q = Data().q[id]
    local e = q and q.e
    if type(e) ~= "table" then return nil end
    local names = ns.QuestNames
    local list = type(names) == "table" and (e[3] == "o" and names.o or names.n)
    local own = type(list) == "table" and list[e[2]]
    return type(own) == "string" and own ~= "" and own or e[1]
end

-- Mitglieder der Gilde, die eine Quest der Kachel gerade offen haben (je einmal). byQuest: ns.GuildQuests.ByQuest()
function B.TileGuild(it, byQuest)
    local out, seen = {}, {}
    if it.t ~= "quest" and it.t ~= "chain" then return out end
    for _, id in ipairs(IdsOf(it)) do
        for _, w in ipairs(byQuest and byQuest[id] or {}) do
            if not seen[w.name] then seen[w.name] = true; out[#out + 1] = w end
        end
    end
    return out
end

function B.Tiles(view, opts, me)
    opts, me = opts or {}, me or B.Me()
    local out = {}
    for _, r in ipairs(B.Rows(view, opts, me, ALL_FOLDED)) do
        if r.t == "chain" and #r.c.ids == 1 then
            local id = r.c.ids[1]
            out[#out + 1] = { t = "quest", id = id, c = r.c, single = true, done = B.Done(id), game = B.GameDone(id),
                pinned = r.pinned or B.Pinned("quest", id) }
        else
            out[#out + 1] = r
        end
    end
    if opts.only or opts.sort then return Arrange(out, opts, me) end
    return out
end

-- Alle Quests einer Kette (Schlüssel) als Kacheln; nil, wenn es die Kette für mich nicht (mehr) gibt
function B.ChainTiles(key, me)
    for _, z in ipairs(B.Zones(me)) do
        for _, c in ipairs(z.chains) do
            if c.key == key then
                local out = {}
                for i, id in ipairs(c.ids) do
                    out[i] = { t = "quest", id = id, c = c, nr = i, done = B.Done(id), game = B.GameDone(id), pinned = B.Pinned("quest", id) }
                end
                return out, c
            end
        end
    end
end

-- Kacheln auf Reihen verteilen: Überschriften bekommen eine eigene Reihe
function B.TileLines(items, cols)
    local lines, cur = {}, nil
    for _, it in ipairs(items) do
        if it.t == "head" then
            lines[#lines + 1] = { head = it }
            cur = nil
        else
            if not cur or #cur >= cols then cur = {}; lines[#lines + 1] = cur end
            cur[#cur + 1] = it
        end
    end
    return lines
end

-- Nächste offene Quest einer Kette; kleinste und größte Queststufe
function B.ChainNext(c)
    for _, id in ipairs(c.ids) do if not B.Done(id) then return id end end
end
function B.ChainLevels(c)
    local lo, hi
    for _, id in ipairs(c.ids) do
        local q = Data().q[id]
        local l = q and q[2] or 0
        if l > 0 then lo, hi = math.min(lo or l, l), math.max(hi or l, l) end
    end
    return lo or c.lvl, hi or c.lvl
end

-- Zustand einer Quest für die Farbe der Kachel: "done", "log", "open" (annehmbar) oder "wait"
function B.State(id, me)
    if B.Done(id) then return "done" end
    if B.InLog(id) then return "log" end
    return B.Available(id, me) and "open" or "wait"
end

-- Kleinschreibung auch für Umlaute, Akzente und Kyrillisch (string.lower kennt nur A–Z)
local function Add32(lead) return function(c) return lead .. string.char(c:byte() + 32) end end
function B.Lower(s)
    s = tostring(s or ""):lower()
    s = s:gsub("\195([\128-\150\152-\158])", Add32("\195"))
    s = s:gsub("\208([\144-\159])", Add32("\208"))
    s = s:gsub("\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)
    return (s:gsub("\208\129", "\209\145"))
end

-- Suche über alle Gebiete: Questname, Questgeber oder Dungeon; jedes Wort muss vorkommen.
-- Fragt das Spiel nicht nach Namen (das wären tausende Anfragen).
B.MAX_HITS = 80
local low, lowFor, lowNames = {}, nil, nil   -- Quest -> Name klein geschrieben (deutsch und englisch), einmal je Sitzung
local function LowName(id, q)
    local names = type(ns.QuestNames) == "table" and ns.QuestNames.q
    if lowFor ~= ns.QuestData or lowNames ~= names then low, lowFor, lowNames = {}, ns.QuestData, names end
    local t = low[id]
    if not t then
        t = B.Lower((type(names) == "table" and names[id] or "") .. " " .. q[1])
        low[id] = t
    end
    return t
end
function B.Search(text, me)
    local words = {}
    for w in B.Lower(text):gmatch("%S+") do words[#words + 1] = w end
    local first, rest, seen = {}, {}, {}
    if #words == 0 then return first end
    local function all(hay)
        for _, w in ipairs(words) do if not hay:find(w, 1, true) then return false end end
        return true
    end
    for _, z in ipairs(B.Zones(me)) do
        for _, c in ipairs(z.chains) do
            for _, id in ipairs(c.ids) do
                local q = not seen[id] and Data().q[id]
                if q then
                    local title = LowName(id, q)
                    local inName = all(title)
                    local start = not inName and B.Start(id)
                    if inName or all(title .. " " .. B.Lower((start and start.name or "") .. " " .. table.concat(B.Dungeons(id), " "))) then
                        seen[id] = true
                        local list = inName and first or rest
                        list[#list + 1] = { t = "quest", id = id, c = c, zone = z.name, hit = true, done = B.Done(id), game = B.GameDone(id), pinned = B.Pinned("quest", id) }
                    end
                end
            end
        end
    end
    for _, it in ipairs(rest) do first[#first + 1] = it end
    local total = #first
    for i = total, B.MAX_HITS + 1, -1 do first[i] = nil end
    return first, total
end

-- Belohnungen einer Kachel: höchstens max { id, up }, Verbesserungen zuerst; bei Ketten aus den offenen Quests.
-- upgrade(Gegenstand) -> Treffer oder nil (Dungeons/GuildPrideUpgrades.lua)
function B.TileItems(it, upgrade, max)
    local list, seen = {}, {}
    local function add(id, open)
        local fixed, choice = B.Items(id)
        for _, group in ipairs({ choice, fixed }) do
            for _, item in ipairs(group) do
                if not seen[item] then
                    seen[item] = true
                    list[#list + 1] = { id = item, n = #list, up = open and upgrade and upgrade(item) or nil }
                end
            end
        end
    end
    if it.t == "quest" then add(it.id, not it.done)
    elseif it.t == "chain" then
        for _, id in ipairs(it.c.ids) do if not B.Done(id) then add(id, true) end end
    end
    table.sort(list, function(a, b)
        if (a.up ~= nil) ~= (b.up ~= nil) then return a.up ~= nil end
        return a.n < b.n
    end)
    for i = #list, (max or 4) + 1, -1 do list[i] = nil end
    return list
end

-- Merken einer Kachel umschalten (einzelne Quest: war ihre Kette gemerkt, gilt das als gemerkt)
function B.TogglePinTile(it)
    if it.t == "chain" then B.TogglePin("chain", it.c.key)
    elseif it.single and B.Pinned("chain", it.c.key) then B.TogglePin("chain", it.c.key)
    else B.TogglePin("quest", it.id) end
end

-- Zahlen für die linke Spalte: Gebiet → erledigt, gesamt; dazu die Zahl der gemerkten Einträge
function B.Summary(me)
    me = me or B.Me()
    local zones = B.Zones(me)
    local list = {}
    for _, z in ipairs(zones) do
        local done, total = B.Count(z.chains)
        list[#list + 1] = { file = z.file, name = z.name, done = done, total = total }
    end
    local mine, n = Mine(), 0
    for _ in pairs(mine.pinC) do n = n + 1 end
    for _ in pairs(mine.pinQ) do n = n + 1 end
    return list, n
end

---------------------------------------------------------------------
-- Belohnung und Startpunkt
---------------------------------------------------------------------
local parsed = { xp = {}, gold = {} }
local function Pool(kind, idx)
    local c = parsed[kind][idx]
    if c then return c end
    local list = Data()[kind == "xp" and "xpPool" or "goldPool"]
    local text = list and list[idx]
    if type(text) ~= "string" then return nil end
    local vals = {}
    for n in text:gmatch("[^,]+") do vals[#vals + 1] = tonumber(n) end
    c = { min = table.remove(vals, 1) or 1, vals = vals }
    parsed[kind][idx] = c
    return c
end

-- Wert für eine Stufe: Erfahrung fällt über der letzten Stufe auf 0, Gold bleibt beim letzten Wert
local function PoolValue(kind, idx, level)
    local c = idx and Pool(kind, idx)
    if not c then return 0 end
    local i = (tonumber(level) or 1) - c.min + 1
    if i < 1 then i = 1 end
    if i > #c.vals then return kind == "gold" and c.vals[#c.vals] or 0 end
    return c.vals[i] or 0
end

-- Belohnungen, die du im Spiel gesehen hast, wo die Daten nichts wissen:
-- GuildPrideDB.questRewards[id] = { xp, full = volle Erfahrung gesehen, money, it = { Gegenstände }, ch = { zur Wahl } }
-- Teilen mit allen (nur nach Zustimmung): Quests/GuildPrideQuestShare.lua
local function Rewards()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.questRewards) ~= "table" then GuildPrideDB.questRewards = {} end
    return GuildPrideDB.questRewards
end
B.OwnRewards = Rewards
function B.OwnReward(id)
    local e = Rewards()[id]
    return type(e) == "table" and e or nil
end
-- Selbst gesehen, sonst von anderen geteilt: { xp, money, it, ch }
local function Learnt(id)
    local own = B.OwnReward(id) or {}
    local other = ns.QuestShare and ns.QuestShare.Get(id)
    if not other then return own end
    local items = (own.it or own.ch) and own or other
    local xp = own.xp
    if not own.full and other.xp then xp = math.max(own.xp or 0, other.xp) end
    return { xp = xp, money = own.money or other.money, it = items.it, ch = items.ch }
end
-- r = { xp, full (volle Erfahrung: Quest nicht weit unter deiner Stufe), money, it, ch }; true, wenn etwas Neues gemerkt wurde
function B.LearnReward(id, r)
    local q = Data().q[id]
    if not q then return false end
    local all, new = Rewards(), false
    local e = type(all[id]) == "table" and all[id] or {}
    -- unter deiner Stufe gibt es weniger: der höchste gesehene Wert zählt
    if not q.xp and (r.xp or 0) > 0 then
        if r.full and (not e.full or e.xp ~= r.xp) then e.xp, e.full = r.xp, true; new = true
        elseif not r.full and not e.full and r.xp > (e.xp or 0) then e.xp = r.xp; new = true end
    end
    if not q.g and (r.money or 0) > (e.money or 0) then e.money = r.money; new = true end
    if not q.it and not q.ch then
        for _, k in ipairs({ "it", "ch" }) do
            if not e[k] and r[k] and #r[k] > 0 then e[k] = r[k]; new = true end
        end
    end
    if new then
        all[id] = e
        if ns.QuestShare then ns.QuestShare.Own(id) end
    end
    return new
end

-- Erfahrung, Kupfer und Rufliste { { Fraktion, Wert }, … } für eine Stufe
function B.Reward(id, level)
    local q = Data().q[id]
    if not q then return 0, 0, {} end
    local reps = {}
    for i = 1, #(q.rep or {}), 2 do reps[#reps + 1] = { q.rep[i], q.rep[i + 1] } end
    local own = Learnt(id)
    return q.xp and PoolValue("xp", q.xp, level) or own.xp or 0, q.g and PoolValue("gold", q.g, level) or own.money or 0, reps
end

-- Gegenstände: feste Belohnung und Auswahl { Gegenstandsnummern }
function B.Items(id)
    local q = Data().q[id]
    if not q then return {}, {} end
    if not (q.it or q.ch) then
        local own = Learnt(id)
        return own.it or {}, own.ch or {}
    end
    return q.it or {}, q.ch or {}
end

-- Gegenstand als farbiger Name (der Client kennt ihn in deiner Sprache; sonst wird er angefragt)
function B.ItemText(itemId)
    local name, _, quality
    if ns.ItemInfo then name, _, quality = ns.ItemInfo(itemId) end
    if type(name) ~= "string" then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemId) end
        return (L["Item %d (lädt …)"]):format(itemId), false
    end
    local color = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[tonumber(quality) or -1]
    local hex = type(color) == "table" and type(color.hex) == "string" and color.hex
    return hex and (hex .. name .. "|r") or name, true
end

function B.FactionName(id)
    local name
    if GetFactionInfoByID then name = GetFactionInfoByID(id) end
    if not ns.IsSecret(name) and type(name) == "string" and name ~= "" then return name end
    return L["Ruf"] .. " " .. tostring(id)
end

-- Questgeber, die du selbst gesehen hast (nur Quests, deren Ort die Daten nicht kennen)
local function Learned()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.questLearned) ~= "table" then GuildPrideDB.questLearned = {} end
    return GuildPrideDB.questLearned
end
local indexFor   -- Daten, zu denen der Karten-Index gehört (nil = neu bauen)

-- guid: wer die Quest anbietet; here: { map, x, y (0…1) }. true, wenn etwas Neues gemerkt wurde
function B.LearnStart(id, name, guid, here)
    local q = Data().q[id]
    if not q or q.si or (q.s and q.s[2] and q.s[2] > 0) then return false end
    if type(name) ~= "string" or name == "" or type(guid) ~= "string" then return false end
    if type(here) ~= "table" or not (here.map and here.x and here.y) then return false end
    local kind = guid:match("^(%a+)%-")
    if kind ~= "Creature" and kind ~= "GameObject" and kind ~= "Vehicle" then return false end
    local npc = tonumber((select(6, strsplit("-", guid)))) or 0
    Learned()[id] = { name, here.map, math.floor(here.x * 1000 + 0.5) / 10, math.floor(here.y * 1000 + 0.5) / 10, npc, kind == "GameObject" and "o" or nil }
    indexFor = nil
    return true
end

-- Beim Anzeigen einer Quest merken, wer sie wo vergibt
do
    local f = CreateFrame("Frame")
    ns.RegisterEvents(f, "QUEST_DETAIL", "PLAYER_LOGIN")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGIN" then ns.Try(B.FixPins); return end
        ns.Try(function()
            local id = GetQuestID and GetQuestID()
            local q = type(id) == "number" and Data().q[id]
            if not q or (q.s and q.s[2] and q.s[2] > 0) then return end
            local unit = UnitExists and UnitExists("questnpc") and "questnpc" or "npc"
            local name, guid = UnitName(unit), UnitGUID(unit)
            if ns.IsSecret(name) or ns.IsSecret(guid) then return end
            local R = ns.LevelRoute
            B.LearnStart(id, name, guid, R and R.Here and R.Here())
        end)
    end)
end

-- Ort aus den Daten { Name, Karte, x, y, Nummer [, "o"] } → { name, map, x, y, id, object }; Name in deiner Sprache, wenn bekannt
local function Place(s)
    local names, name = ns.QuestNames, s[1]
    if type(names) == "table" and s[5] then
        local list = s[6] == "o" and names.o or names.n
        local own = type(list) == "table" and list[s[5]]
        if type(own) == "string" and own ~= "" then name = own end
    end
    return { name = name, map = s[2] and s[2] > 0 and s[2] or nil, x = s[3], y = s[4], id = s[5], object = s[6] == "o" }
end
-- Abgabe der Quest (wie B.Start) oder nil
function B.End(id)
    local D = Data()
    local q = D.q[id]
    local e = q and q.f and D.ends and D.ends[q.f]
    return e and Place(e) or nil
end

-- Start der Quest: { name, map, x, y, object } oder nil
function B.Start(id)
    local q = Data().q[id]
    local s = q and q.s
    if q and not (s and s[2] and s[2] > 0) then
        local own = Learned()[id]
        if type(own) == "table" then s = own end
    end
    if type(s) ~= "table" then return nil end
    return Place(s)
end

function B.MapName(map)
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return type(info) == "table" and type(info.name) == "string" and info.name ~= "" and info.name or nil
end

-- Gegenstand, mit dem die Quest beginnt (wenn sie keinen Questgeber hat)
function B.StartItem(id)
    local q = Data().q[id]
    return q and q.si or nil
end

function B.StartText(id)
    local s = B.Start(id)
    if not s then
        local item = B.StartItem(id)
        return item and (L["Gegenstand %s"]):format((B.ItemText(item))) or nil
    end
    if not s.map then return s.name end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(s.map)
    local zone = type(info) == "table" and type(info.name) == "string" and info.name or "?"
    return ("%s – %s %.1f, %.1f"):format(s.name, zone, s.x, s.y)
end

-- Wegpunkt zum Start setzen und die Karte öffnen; true, wenn die Karte einen Punkt hat
function B.ShowStart(id)
    local s = B.Start(id)
    local title = B.Name(id)
    if not (s and s.map) then
        ns.Print((L["%s: Den Startpunkt kann GuildPride nicht auf der Karte zeigen (%s)."]):format(title, B.StartText(id) or L["Start unbekannt"]))
        return false
    end
    local N = ns.CraftNPC
    if N and N.Waypoint then N.Waypoint(s.map, s.x / 100, s.y / 100, s.name .. ": " .. title) end
    if N and N.OpenMap then N.OpenMap(s.map) end
    ns.Print((L["Wegpunkt: %s – %s"]):format(title, B.StartText(id)))
    return true
end

---------------------------------------------------------------------
-- Übersicht je Charakter
-- GuildPrideDB.questBookSum[Charakter] = { class, level, faction, t, zones = { [Gebietsdatei] = { erledigt, gesamt } },
--                                          ch = { [Kettenschlüssel] = erledigte Quests } (nur angefangene Ketten) }
---------------------------------------------------------------------
B.MAX_CHAIN_MARKS = 1500
function B.Save(me)
    if type(GuildPrideDB) ~= "table" then return end
    if type(GuildPrideDB.questBookSum) ~= "table" then GuildPrideDB.questBookSum = {} end
    me = me or B.Me()
    local zones, ch, n = {}, {}, 0
    for _, z in ipairs(B.Zones(me)) do
        local done, total = 0, 0
        for _, c in ipairs(z.chains) do
            local d = 0
            for _, id in ipairs(c.ids) do if B.Done(id) then d = d + 1 end end
            done, total = done + d, total + #c.ids
            if d > 0 and n < B.MAX_CHAIN_MARKS then ch[c.key] = d; n = n + 1 end
        end
        zones[z.file] = { done, total }
    end
    GuildPrideDB.questBookSum[ns.Me()] = { class = me.class, level = me.level, faction = me.faction, t = time(), zones = zones, ch = ch }
end

-- Stand einer Kette bei deinen anderen Charakteren: { { name, done, level } } (nur gemerkte, ohne den eingeloggten)
function B.ChainByChars(key)
    local out, me = {}, ns.Me()
    for _, c in ipairs(B.Characters()) do
        local d = c.key ~= me and type(c.sum.ch) == "table" and tonumber(c.sum.ch[key])
        if d then out[#out + 1] = { name = c.key, done = d, level = c.sum.level } end
    end
    return out
end

-- Charaktere mit gemerktem Stand, der eigene zuerst
function B.Characters()
    local out, mine = {}, ns.Me()
    local sums = type(GuildPrideDB) == "table" and GuildPrideDB.questBookSum
    if type(sums) == "table" then
        for name, sum in pairs(sums) do
            if type(sum) == "table" and type(sum.zones) == "table" then out[#out + 1] = { key = name, sum = sum } end
        end
    end
    table.sort(out, function(a, b)
        if (a.key == mine) ~= (b.key == mine) then return a.key == mine end
        return a.key < b.key
    end)
    return out
end

-- Zeilen der Übersicht: alle Gebiete mit Stand des gewählten Charakters
function B.OverviewRows(key)
    local sums = type(GuildPrideDB) == "table" and GuildPrideDB.questBookSum
    local sum = type(sums) == "table" and sums[key]
    local rows = {}
    if type(sum) ~= "table" or type(sum.zones) ~= "table" then return rows, 0, 0 end
    local done, total = 0, 0
    for _, z in ipairs(Data().zones) do
        local e = sum.zones[z[1]]
        if e then
            rows[#rows + 1] = { t = "zone", file = z[1], name = B.ZoneName(z), done = e[1], total = e[2] }
            done, total = done + e[1], total + e[2]
        end
    end
    table.sort(rows, function(a, b) return a.name < b.name end)
    return rows, done, total
end

---------------------------------------------------------------------
-- Questgeber auf der Karte
---------------------------------------------------------------------
-- Index: Karte -> Geber ("npc:123" / "obj:45") -> { name, x, y, quests }; dazu Vorgänger je Quest (aus den Ketten)
local giverIndex, prevOf
local function BuildIndex()
    giverIndex, prevOf = {}, {}
    local D = Data()
    indexFor = D
    for _, z in ipairs(D.zones) do
        for _, c in ipairs(z[3]) do
            local ids = c[4]
            for i, id in ipairs(ids) do
                local list = prevOf[id]
                if not list then list = {}; prevOf[id] = list end
                list[#list + 1] = { prev = ids[i - 1], tag = c[3] }
            end
        end
    end
    local own = Learned()
    for id, q in pairs(D.q) do
        local s = q.s
        if not (s and s[2] and s[2] > 0) then s = own[id] or s end
        if type(s) == "table" and s[2] and s[2] > 0 and s[3] and s[4] then
            local m = giverIndex[s[2]]
            if not m then m = {}; giverIndex[s[2]] = m end
            local key = (s[6] == "o" and "obj:" or "npc:") .. tostring(s[5] or s[1])
            local g = m[key]
            if not g then g = { npc = s[5], object = s[6] == "o", x = s[3] / 100, y = s[4] / 100, quests = {} }; m[key] = g end
            g.quests[#g.quests + 1] = id
        end
    end
    for _, m in pairs(giverIndex) do
        for _, g in pairs(m) do table.sort(g.quests) end
    end
end

-- Kann ich diese Quest jetzt annehmen? (erlaubt, nicht erledigt, nicht im Log, Stufe passt, Vorgänger erledigt)
function B.Available(id, me)
    if not giverIndex or indexFor ~= Data() then BuildIndex() end
    local q = Data().q[id]
    if not q or B.Done(id) or B.InLog(id) then return false end
    me = me or B.Me()
    if not B.Allowed(q[4] and type(q[4]) == "string" and q[4] or nil, me) then return false end
    local req, lvl = q[3] or 0, q[2] or 0
    if req > (me.level or 1) then return false end
    if lvl > 0 and lvl < (me.level or 1) - 8 then return false end   -- weit darunter (grau)
    local list = prevOf and prevOf[id]
    if list then
        local ok = false
        for _, e in ipairs(list) do
            if B.Allowed(e.tag, me) and (not e.prev or B.Done(e.prev)) then ok = true; break end
        end
        if not ok then return false end
    end
    if q.p then   -- eine dieser Vorquests
        local ok = false
        for _, pid in ipairs(q.p) do if B.Done(pid) then ok = true; break end end
        if not ok then return false end
    end
    for _, pid in ipairs(q.pa or {}) do if not B.Done(pid) then return false end end   -- alle diese Vorquests
    return true
end

-- Geber auf einer Karte mit den Quests, die ich annehmen kann: { { name, x, y (0…1), object, quests = { ids } } }
function B.MapGivers(mapID, me)
    if not giverIndex or indexFor ~= Data() then BuildIndex() end
    local m = giverIndex[mapID]
    local out = {}
    if not m then return out end
    me = me or B.Me()
    for _, g in pairs(m) do
        local open = {}
        for _, id in ipairs(g.quests) do
            if B.Available(id, me) then open[#open + 1] = id end
        end
        if #open > 0 then
            local start = B.Start(open[1])
            out[#out + 1] = { name = start and start.name or "?", x = g.x, y = g.y, object = g.object, quests = open }
        end
    end
    table.sort(out, function(a, b) return a.x < b.x or (a.x == b.x and a.y < b.y) end)
    return out
end

function B.MapPinsOn()
    return type(GuildPrideDB) ~= "table" or GuildPrideDB.questMap ~= false
end
function B.SetMapPins(on)
    if type(GuildPrideDB) == "table" then GuildPrideDB.questMap = on and true or false end
end
