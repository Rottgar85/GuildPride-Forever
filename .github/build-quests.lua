-- Erzeugt Quests/GuildPrideQuestData.lua aus den Questdaten von BtWQuestsClassic (Breen).
-- Aufruf (aus dem GuildPrideForever-Ordner):
--   lua5.1 .github/build-quests.lua ../BtWQuestsClassic > Quests/GuildPrideQuestData.lua
-- Es werden nur Tatsachen uebernommen: Questnummer, englischer Name, Level, Fraktion/Volk/Klasse,
-- Gebiet (Kartennummer) und die Reihenfolge der Questketten. Keine Texte, keine Belohnungen.
local dir = arg[1] or "../BtWQuestsClassic"

local function readfile(p)
    local f = assert(io.open(p, "rb"))
    local s = f:read("*a"); f:close()
    return s
end

local any
any = setmetatable({}, { __index = function() return any end, __call = function() return any end })

local function autotable()
    return setmetatable({}, { __index = function(t, k) local v = {} rawset(t, k, v) return v end })
end

local chains, quests, npcs, objects = {}, {}, {}, {}
local curLoc = "enUS"
local LOCALES = { "deDE", "frFR", "esES", "esMX", "ruRU" }
local locQ, locN, locO = {}, {}, {}
for _, l in ipairs(LOCALES) do locQ[l], locN[l], locO[l] = {}, {}, {} end
local Database = {}
function Database:AddExpansion() end
function Database:AddExpansionItem() end
function Database:AddExpansionItems() end
function Database:AddCategoryItems() end
function Database:AddCategory() end
function Database:AddChain(id, t) chains[id] = t end
function Database:AddQuestsTable(t) for id, q in pairs(t) do quests[id] = q end end
local function names(into, t) for id, e in pairs(t) do if type(e) == "table" and e.name then into[curLoc][id] = e.name end end end
function Database:UpdateQuestsTable(t) names(locQ, t) end
function Database:UpdateNPCsTable(t) names(locN, t) end
function Database:UpdateObjectsTable(t) names(locO, t) end
function Database:AddNPCsTable(t) for id, n in pairs(t) do npcs[id] = n end end
function Database:AddObjectsTable(t) for id, n in pairs(t) do objects[id] = n end end

setmetatable(Database, { __index = function() return function() end end })

local BtW = {
    Constant = {
        Expansions = { Classic = 0 }, Category = { Classic = {} }, Chain = { Classic = autotable() },
        Race = setmetatable({}, { __index = function(_, k) return k end }),
        Class = setmetatable({}, { __index = function(_, k) return k end }),
        Faction = { Alliance = "Alliance", Horde = "Horde" },
        Restrictions = { Alliance = { type = "faction", id = "Alliance" }, Horde = { type = "faction", id = "Horde" } },
        QuestTag = any,
    },
    L = setmetatable({}, { __index = function(_, k) return k end }),
    Database = Database,
}
BtW.GetMapName = function(id) return { type = "map", id = id } end
local env = setmetatable({ BtWQuests = BtW, BtWQuests_GetAreaName = function(id) return { type = "area", id = id } end, BtWQuestsDatabase = Database, LE_EXPANSION_CLASSIC = 0,
    Enum = any, GetLocale = function() return curLoc end }, { __index = _G })
env.loadstring = function(code, name) local f = assert(loadstring(code, name)); setfenv(f, env); return f end

local function run(path)
    local fn = assert(loadstring(readfile(path), "@" .. path))
    setfenv(fn, env)
    fn()
end

run(dir .. "/Defines.lua")
run(dir .. "/Database/Quests.lua")
run(dir .. "/Database/NPCs.lua")
run(dir .. "/Database/Objects.lua")
for _, l in ipairs(LOCALES) do
    curLoc = l
    run(dir .. "/Database/Quests." .. l .. ".lua")
    run(dir .. "/Database/NPCs." .. l .. ".lua")
    run(dir .. "/Database/Objects." .. l .. ".lua")
end
curLoc = "enUS"

-- aktive Gebietsdateien aus der .toc (auskommentierte sind unfertig)
local zones = {}
for line in readfile(dir .. "/BtWQuestsClassic.toc"):gmatch("[^\r\n]+") do
    local f = line:match("^(%w+)%.lua%s*$")
    if f and f ~= "Defines" and f ~= "Localization" then zones[#zones + 1] = f end
end

local function tagOf(r)
    if type(r) ~= "table" then return nil end
    if r.type == "faction" then return r.id == "Alliance" and "A" or "H" end
    if r.type == "race" then return "r" .. tostring(r.id) end
    if r.type == "class" then return "c" .. tostring(r.id):upper() end
    if r.type == nil and r[1] ~= nil then   -- Liste: alles muss zutreffen
        local parts = {}
        for _, sub in ipairs(r) do parts[#parts + 1] = tagOf(sub) end
        return #parts > 0 and table.concat(parts, "+") or nil
    end
    return nil
end

local qtags = {}
local function addQuest(it, list, seen)
    if it.type == "quest" and it.id and not seen[it.id] then
        seen[it.id] = true
        list[#list + 1] = it.id
        local tag = tagOf(it.restrictions)
        if tag and not qtags[it.id] then qtags[it.id] = tag end
    end
end
local function collect(chain, list, seen, depth)
    if depth > 6 then return end
    for _, it in ipairs(chain.items or {}) do
        if it.type == "quest" then
            addQuest(it, list, seen)
        elseif it.type == "chain" and it.embed and it.id and chains[it.id] then
            collect(chains[it.id], list, seen, depth + 1)
        elseif it.variations then
            for _, v in ipairs(it.variations) do
                if v.type == "quest" then addQuest(v, list, seen) end
            end
        end
    end
end

local zoneList, qUsed, qMap = {}, {}, {}
for _, zf in ipairs(zones) do
    local before = {}
    for k in pairs(chains) do before[k] = true end
    local src = readfile(dir .. "/" .. zf .. ".lua")
    local mapId = tonumber(src:match("local MAP_ID = (%d+)"))
    run(dir .. "/" .. zf .. ".lua")
    local keys = {}
    for k in pairs(chains) do if not before[k] then keys[#keys + 1] = k end end
    table.sort(keys)
    local embedded = {}
    for _, k in ipairs(keys) do
        for _, it in ipairs(chains[k].items or {}) do
            if it.type == "chain" and it.embed and it.id then embedded[it.id] = true end
        end
    end
    local z = { file = zf, map = mapId, chains = {} }
    for _, k in ipairs(keys) do
        if not embedded[k] then
            local ch = chains[k]
            local list = {}
            collect(ch, list, {}, 0)
            -- Fehler in der Quelle: die Zwergen-Krieger bekommen in Dun Morogh „Simple Rune“, nicht den Brief der Menschen
            if zf == "DunMorogh" then for i, id in ipairs(list) do if id == 3100 then
                list[i], qtags[3106], qtags[3100] = 3106, qtags[3100], nil
                quests[3106] = quests[3106] or { level = 1, requiredLevel = 1 }
                quests[3106].name = quests[3106].name or "Simple Rune"
            end end end
            if #list > 0 then
                local lvl = ch.prerequisites and ch.prerequisites.type == "level" and ch.prerequisites.level or 1
                local nameId = ch.name and ch.name.type == "quest" and ch.name.id or list[1]
                z.chains[#z.chains + 1] = { name = nameId, lvl = lvl, fac = tagOf(ch.restrictions), q = list }
                for _, id in ipairs(list) do qUsed[id] = true; if not qMap[id] then qMap[id] = mapId end end
            end
        end
    end
    zoneList[#zoneList + 1] = z
end

-- Neue Forever-Quests (Nummer ab 80000) aus Polestar_QuestDB (pfQuest, MIT): arg[3] = Ordner. Nur Tatsachen: Stufe, Rasse, Start-NPC.
local extra = {}
local RACE = { [1] = "Human", [2] = "Orc", [4] = "Dwarf", [8] = "NightElf", [16] = "Scourge", [32] = "Tauren", [64] = "Gnome", [128] = "Troll" }
local CLASS = { [1] = "WARRIOR", [2] = "PALADIN", [4] = "HUNTER", [8] = "ROGUE", [16] = "PRIEST", [64] = "SHAMAN", [128] = "MAGE", [256] = "WARLOCK", [1024] = "DRUID" }
-- Was es in Forever wirklich gibt: .github/quest-available.lua (Wowhead). Dazu fliegen Quests ohne Namen raus
-- und aus Polestar die Nummern unter 86500: Reste der „Saison der Entdeckungen“, für Forever nicht belegt.
local available = dofile(".github/quest-available.lua")
local function badName(n) return not n or n == "" or n == "?" or n == "REUSEME" or n:find("UNUSED", 1, true) ~= nil end
local function exists(id)
    return available[id] ~= nil
end
local dropped = 0
local polFinish, polEnd = function() end, function() end
local polGiver, polFields = function() end, function() end   -- (Quest, Karte) -> Geber; Quest -> Felder aus Polestar
local classic = dofile(".github/quest-classic.lua")   -- alte Quests der Gebiete ohne BtWQuests-Datei
-- Bitmaske -> "A/B" (nil = keine oder alle)
local function maskTag(mask, names)
    local parts, bit, all = {}, 1, 0
    for _ in pairs(names) do all = all + 1 end
    while bit <= 1024 do
        if names[bit] and math.floor(mask / bit) % 2 == 1 then parts[#parts + 1] = names[bit] end
        bit = bit * 2
    end
    if #parts == 0 or #parts == all then return nil end
    return table.concat(parts, "/")
end
if arg[3] then
    local function lines(path)
        local t = {}
        for line in readfile(path):gmatch("[^\r\n]+") do
            local id, rest = line:match("^(%d+)\t'(.*)$")
            if id then t[tonumber(id)] = rest end
        end
        return t
    end
    local function split(str)
        local f = {}
        for v in (str .. ";"):gmatch("([^;]*);") do f[#f + 1] = v end
        return f
    end
    local function unesc(x) return (x:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
    local pq, pn = lines(arg[3] .. "/Quests.lua"), lines(arg[3] .. "/Npcs.lua")
    local po = lines(arg[3] .. "/Objects.lua")
    local byMap = {}
    for _, z in ipairs(zoneList) do if z.map then byMap[z.map] = z end end
    local fieldCache = {}
    polFields = function(id)
        if fieldCache[id] == nil then fieldCache[id] = pq[id] and split(pq[id]) or false end
        return fieldCache[id] or nil
    end
    -- Geber: Nummer eines NPCs, negativ = Objekt (Aushang), „{1,2“ = mehrere; der erste mit Ort auf der gewünschten Karte zählt
    polFinish = function(id)
        local f = polFields(id)
        local npc = f and tonumber((f[8] or ""):match("-?%d+") or "")
        local rec = npc and (npc < 0 and po[-npc] or pn[npc])
        if rec then return { id = math.abs(npc), name = unesc(split(rec)[1]), obj = npc < 0 } end
    end
    local function place(id, map, field)
        local f, best = polFields(id), nil
        for num in (f and f[field] or ""):gmatch("-?%d+") do
            local npc = tonumber(num)
            local rec = npc < 0 and po[-npc] or pn[npc]
            if rec and not (best and best.map == map) then
                local nf = split(rec)
                local i, e = 2, { id = math.abs(npc), name = unesc(nf[1]), map = 0, x = 0, y = 0, obj = npc < 0 }
                while nf[i] do
                    local m, cnt = tonumber(nf[i]), tonumber(nf[i + 2]) or 0
                    if m and m > 0 and cnt > 0 and (m == map or e.map == 0) then
                        e.map, e.x, e.y = m, tonumber(nf[i + 3]) or 0, tonumber(nf[i + 4]) or 0
                        if m == map then break end
                    end
                    i = i + 3 + cnt * 3
                end
                if not best or (best.map == 0 and e.map > 0) or e.map == map then best = e end
            end
        end
        return best
    end
    polGiver = function(id, map) return place(id, map, 7) end
    polEnd = function(id, map) return place(id, map, 8) end
    local ids = {}
    for id in pairs(pq) do if (id >= 86500 or classic[id]) and not qUsed[id] and exists(id) then ids[#ids + 1] = id end end
    table.sort(ids)
    local groups = {}
    for _, id in ipairs(ids) do
        local f = split(pq[id])
        local map = tonumber(f[13])
        local z = map and byMap[map]
        if map and not z and map >= 1400 then   -- Gebiet ohne BtWQuests-Datei: eigener Eintrag, Name kommt im Spiel von der Karte
            z = { file = "Map" .. map, map = map, chains = {}, extra = true }
            byMap[map] = z
            zoneList[#zoneList + 1] = z
        end
        if z then
            local tags = {}
            local fac = tonumber(f[6])
            if fac == 1 then tags[#tags + 1] = "A" elseif fac == 2 then tags[#tags + 1] = "H" end
            local rm, cm = tonumber(f[4]) or 0, tonumber(f[5]) or 0
            if #tags == 0 and rm == 77 then fac = 1 elseif #tags == 0 and rm == 178 then fac = 2 end
            if #tags == 0 and (fac == 1 or classic[id] == "A") then tags[1] = "A" elseif #tags == 0 and (fac == 2 or classic[id] == "H") then tags[1] = "H" end
            local races = rm ~= 77 and rm ~= 178 and maskTag(rm, RACE)
            if races then tags[#tags + 1] = "r" .. races end
            local classes = available[id] == "" and maskTag(cm, CLASS)
            if classes then tags[#tags + 1] = "c" .. classes end
            local e = { name = unesc(f[1]), lvl = tonumber(f[2]) or 0, req = tonumber(f[3]) or 0,
                tag = #tags > 0 and table.concat(tags, "+") or nil, map = map }
            -- Geber: Nummer eines NPCs, negativ = Objekt (Aushang), „{1,2“ = mehrere; der erste mit Ort auf der Karte des Gebiets zählt
            for num in (f[7] or ""):gmatch("-?%d+") do
            local npc = tonumber(num)
            local isObj = npc < 0
            local rec = isObj and po[-npc] or pn[npc]
            npc = math.abs(npc)
            if rec and not (e.npc and e.npc.map > 0) then
                local nf = split(rec)
                local x, y
                local i = 2
                while nf[i] do
                    local m, cnt = tonumber(nf[i]), tonumber(nf[i + 2]) or 0
                    if m == map and cnt > 0 then x, y = tonumber(nf[i + 3]), tonumber(nf[i + 4]) break end
                    i = i + 3 + cnt * 3
                end
                e.npc = { id = npc, name = unesc(nf[1]), map = x and map or 0, x = x or 0, y = y or 0, obj = isObj }
                if not x then   -- Geber steht in einem Nachbargebiet
                    local m, cnt = tonumber(nf[2]), tonumber(nf[4]) or 0
                    if m and m > 0 and cnt > 0 then
                        e.npc.map, e.npc.x, e.npc.y = m, tonumber(nf[5]) or 0, tonumber(nf[6]) or 0
                    end
                end
            end
            end
            -- ohne bekannten Questgeber und ohne Gegenstand, der sie startet, kann man sie nicht annehmen
            if badName(e.name) or not (e.npc or (f[9] or "") ~= "") then
                dropped = dropped + 1
            else
            extra[id] = e
            qUsed[id] = true
            qMap[id] = map
            if classic[id] then
                -- Vorquests: eine davon (Feld 10) oder alle (Feld 17); nur was es in Forever gibt
                local function pres(v)
                    local t = {}
                    for num in (v or ""):gmatch("%d+") do if exists(tonumber(num)) and tonumber(num) ~= id then t[#t + 1] = tonumber(num) end end
                    return #t > 0 and t or nil
                end
                e.pre, e.preAll, e.zone = pres(f[10]), pres(f[17]), z
            else
            local key = map .. "|" .. e.name
            if not groups[key] then
                groups[key] = { z = z, name = id, lvl = e.lvl, tag = e.tag, q = {} }
                z.chains[#z.chains + 1] = groups[key]
            end
            local g = groups[key]
            g.q[#g.q + 1] = id
            if e.lvl < g.lvl then g.lvl = e.lvl end
            if g.tag ~= e.tag then g.tag = false end
            end
            end
        end
    end
    -- alte Quests: Ketten aus den Vorquests. Nur eine Vorquest am Ende ihrer Kette -> anhängen, sonst neue Kette.
    local chainOf, busy = {}, {}
    local function place(id)
        local e = extra[id]
        if not e or not e.zone or chainOf[id] or busy[id] then return end
        busy[id] = true
        local all = e.preAll and #e.preAll == 1 and not e.pre and e.preAll[1]
        local one = all or (e.pre and #e.pre == 1 and not e.preAll and e.pre[1]) or nil
        if one then place(one) end
        local ch = one and chainOf[one]
        if ch and ch.z == e.zone and ch.q[#ch.q] == one then
            e.pre, e.preAll = nil, nil
            ch.q[#ch.q + 1] = id
            if e.lvl < ch.lvl then ch.lvl = e.lvl end
            if ch.tag ~= e.tag then ch.tag = false end
        else
            ch = { z = e.zone, name = id, lvl = e.lvl, tag = e.tag, q = { id } }
            groups["alt" .. id] = ch
            e.zone.chains[#e.zone.chains + 1] = ch
        end
        chainOf[id] = ch
    end
    for _, id in ipairs(ids) do place(id) end
    for _, g in pairs(groups) do g.fac = g.tag or nil; g.z = nil end
end

-- Namen in den Sprachen aus Polestar_<Sprache> (Questie/pfQuest/Client-Tabellen), nur wo BtWQuests keinen hat: arg[4] = AddOns-Ordner
local polQ, polN, polO = {}, {}, {}
for _, l in ipairs(LOCALES) do polQ[l], polN[l], polO[l] = {}, {}, {} end
if arg[4] then
    local function utf8ok(x) return not x:gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", ""):find("[\128-\255]") end
    local function latin1(x) return (x:gsub("[\128-\255]", function(c) local b = c:byte() return string.char(0xC0 + math.floor(b / 64), 0x80 + b % 64) end)) end
    for _, l in ipairs(LOCALES) do
        local kind
        for line in readfile(arg[4] .. "/Polestar_" .. l .. "/Names.lua"):gmatch("[^\r\n]+") do
            local k = line:match('^R%("(%w+)"')
            if k then kind = k
            elseif kind == "quest" or kind == "npc" or kind == "object" then
                local id, nm = line:match("^(%d+)\t(.*)$")
                if id then
                    nm = nm:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
                    if not utf8ok(nm) then nm = latin1(nm) end
                    (kind == "quest" and polQ or kind == "npc" and polN or polO)[l][tonumber(id)] = nm
                end
            end
        end
    end
end

-- Klassen aus der Liste der verfügbaren Quests; nicht vorhandene und namenlose Quests aus den Ketten nehmen
local whAll = {}
do local f = io.open(".github/quest-wowhead.lua", "rb"); if f then f:close(); whAll = dofile(".github/quest-wowhead.lua") end end
for id in pairs(qUsed) do
    local name = extra[id] and extra[id].name or (quests[id] and quests[id].name) or ""
    if name == "" or name == "?" then name = whAll[id] and whAll[id].name end
    if not exists(id) or badName(name) then qUsed[id] = nil; dropped = dropped + 1 end
end
for id in pairs(qUsed) do
    local cls = available[id]
    if cls ~= "" then
        local x = extra[id]
        local tag, keep = x and x.tag or qtags[id], {}
        for part in (tag or ""):gmatch("[^+]+") do if part:sub(1, 1) ~= "c" then keep[#keep + 1] = part end end
        keep[#keep + 1] = "c" .. cls
        qtags[id] = table.concat(keep, "+")
        if x then x.tag = qtags[id] end
    end
end
for i = #zoneList, 1, -1 do
    local z = zoneList[i]
    for k = #z.chains, 1, -1 do
        local ch, list = z.chains[k], {}
        for _, id in ipairs(ch.q) do if qUsed[id] then list[#list + 1] = id end end
        ch.q = list
        if #list == 0 then table.remove(z.chains, k)
        elseif not qUsed[ch.name] then ch.name = list[1] end
    end
    if #z.chains == 0 then table.remove(zoneList, i) end
end
local function pickLocation(src, wantMap)
    local locs = src.locations
    if not locs then
        local rec = (src.type == "npc" and npcs or objects)[src.id]
        locs = rec and rec.locations
    end
    if not locs then return nil end
    local best
    local maps = {}
    for m in pairs(locs) do maps[#maps + 1] = m end
    table.sort(maps)
    for _, m in ipairs(maps) do
        if m == wantMap or (not best and not locs[wantMap]) then
            local l = locs[m][1]
            if l and l.x and l.y then best = { m, l.x, l.y } end
            if m == wantMap then break end
        end
    end
    return best
end


-- Fraktion aus Polestar, wo BtWQuests keine kennt
local sided = 0
local function side(id)
    local f = polFields(id)
    local fac, rm = f and tonumber(f[6]), f and tonumber(f[4])
    if fac == 1 or (not fac and rm == 77) then return "A" elseif fac == 2 or (not fac and rm == 178) then return "H" end
end
for id in pairs(qUsed) do
    local x = extra[id]
    local tag = x and x.tag or qtags[id]
    local want = not x and side(id)
    if want and not ("+" .. (tag or "") .. "+"):find("+[AH]%+") then
        qtags[id] = want .. (tag and ("+" .. tag) or "")
        sided = sided + 1
    end
end

-- Start je Quest: BtWQuests, sonst Polestar -> { name, map, x, y, id, obj }
local function startOf(id)
    local x = extra[id]
    if x then return x.npc end
    local out
    local src = quests[id] and quests[id].source
    if type(src) == "table" and (src.type == "npc" or src.type == "object") and src.id then
        local rec = (src.type == "npc" and npcs or objects)[src.id]
        local loc = pickLocation(src, qMap[id])
        out = { name = rec and rec.name or "?", map = loc and loc[1] or 0, x = loc and loc[2] * 100 or 0, y = loc and loc[3] * 100 or 0,
            id = src.id, obj = src.type == "object" }
    end
    if not out or out.map == 0 then out = polGiver(id, qMap[id]) or out end
    return out
end

-- Steht jede Kette im richtigen Gebiet? Zwei Angaben je Quest: Karte des Questgebers und Gebiet laut Polestar.
-- Passt eine davon zum Gebiet der Kette, zählt die Quest dafür; umgezogen wird nur, wenn mehr als die Hälfte der Quests
-- einer Kette klar in dasselbe andere Gebiet gehört. Einzelne Schritte einer Kette bleiben bei ihrer Kette.
do
    local byMap, moves = {}, {}
    for _, z in ipairs(zoneList) do if z.map then byMap[z.map] = z end end
    for _, z in ipairs(zoneList) do
        for k = #z.chains, 1, -1 do
            local ch, votes = z.chains[k], {}
            for _, id in ipairs(ch.q) do
                local s, f = startOf(id), polFields(id)
                local a, b = s and byMap[s.map], f and byMap[tonumber(f[13]) or 0]
                local home = (a == z or b == z) and z or a or b
                if home then votes[home] = (votes[home] or 0) + 1 end
            end
            for home, n in pairs(votes) do
                if home ~= z and n * 2 > #ch.q then moves[#moves + 1] = { ch, z, home }; table.remove(z.chains, k) end
            end
        end
    end
    for _, m in ipairs(moves) do
        table.insert(m[3].chains, m[1])
        io.stderr:write(("Gebiet berichtigt: Kette %d (%s) %s -> %s\n"):format(m[1].name, quests[m[1].name] and quests[m[1].name].name or "", m[2].file, m[3].file))
    end
end

-- Doppelte Ketten: steht jede Quest einer Kette auch in einer anderen, fällt die kleinere weg. Hängen die Quests der großen
-- laut Polestar gar nicht voneinander ab (keine Vorquest), fällt stattdessen die große weg, wenn alle auch einzeln da sind.
do
    local all = {}
    for _, z in ipairs(zoneList) do for _, ch in ipairs(z.chains) do all[#all + 1] = { z = z, ch = ch } end end
    local function has(ch, id) for _, x in ipairs(ch.q) do if x == id then return true end end return false end
    local function inside(a, b)
        if b.fac and a.fac ~= b.fac then return false end
        for _, id in ipairs(a.q) do if not has(b, id) then return false end end
        return true
    end
    local function loose(ch)   -- nur unabhängige Quests, jede auch als eigene Kachel
        if #ch.q < 2 then return false end
        for _, id in ipairs(ch.q) do
            local f, single = polFields(id), false
            if not f or (f[10] or "") ~= "" or (f[17] or "") ~= "" then return false end
            for _, o in ipairs(all) do if #o.ch.q == 1 and o.ch.q[1] == id then single = true end end
            if not single then return false end
        end
        return true
    end
    for _, o in ipairs(all) do o.gone = loose(o.ch) end
    for i, a in ipairs(all) do
        for j, b in ipairs(all) do
            if i ~= j and not a.gone and not b.gone and inside(a.ch, b.ch) and (#a.ch.q < #b.ch.q or i > j or not inside(b.ch, a.ch)) then a.gone = true end
        end
    end
    for _, o in ipairs(all) do
        if o.gone then
            for k = #o.z.chains, 1, -1 do if o.z.chains[k] == o.ch then table.remove(o.z.chains, k) end end
            io.stderr:write(("Doppelt, entfernt: Kette %d in %s\n"):format(o.ch.name, o.z.file))
        end
    end
    for i = #zoneList, 1, -1 do if #zoneList[i].chains == 0 then table.remove(zoneList, i) end end
end
io.stderr:write("Fraktion ergänzt: " .. sided .. "\n")
io.stderr:write("Nicht in Forever belegt, ausgelassen: " .. dropped .. "\n")

local function esc(s) return (tostring(s):gsub("\\", "\\\\"):gsub('"', '\\"')) end

local out = {
    "-- AUTO GENERATED (.github/build-quests.lua) - nicht von Hand ändern.",
    "-- Quelle: BtWQuestsClassic von Breen (Questketten, Level, Fraktionen). Nur Tatsachen, keine Texte.",
    "-- zones[i] = { file, Kartennummer, chains = { { Questnummer des Namens, Level, Fraktion|false, { Questnummern in Reihenfolge } } } }",
    "local _, ns = ...",
    "ns.QuestData = {",
    "zones = {",
}
for _, z in ipairs(zoneList) do
    out[#out + 1] = string.format("  { %q, %s, {", z.file, tostring(z.map or "nil"))
    for _, ch in ipairs(z.chains) do
        local ids = {}
        for i, id in ipairs(ch.q) do ids[i] = tostring(id) end
        out[#out + 1] = string.format("    { %d, %d, %s, {%s} },", ch.name, ch.lvl,
            ch.fac and ('"' .. ch.fac .. '"') or "false", table.concat(ids, ","))
    end
    out[#out + 1] = "  } },"
end
out[#out + 1] = "},"
-- Erfahrung und Gold hängen von deiner Stufe ab: gleiche Reihen nur einmal speichern (Pool)
local pools = { xp = {}, gold = {} }
local poolIndex = { xp = {}, gold = {} }
local function pool(kind, minLevel, amounts)
    local parts = { tostring(minLevel) }
    for i, v in ipairs(amounts) do parts[i + 1] = tostring(v) end
    local key = table.concat(parts, ",")
    local idx = poolIndex[kind][key]
    if not idx then
        idx = #pools[kind] + 1
        pools[kind][idx] = key
        poolIndex[kind][key] = idx
    end
    return idx
end

-- Wowhead (Forever): .github/quest-wowhead.lua = { [Quest] = { lv, req, xp, g, rep = { Fraktion, Wert, … }, it = { Gegenstände }, ch = { zur Wahl }, name } }
-- Stufe, nötige Stufe und Gegenstände kommen von dort, wenn vorhanden; Positionen und Stufen-Reihen von BtWQuests.
local wh = {}
do
    local f = io.open(".github/quest-wowhead.lua", "rb")
    if f then f:close(); wh = dofile(".github/quest-wowhead.lua") end
end
-- Ausrüstung als Belohnung aus Polestar_ItemDB (nur Nummern), wo Wowhead nichts hat
if arg[4] then
    local f = io.open(arg[4] .. "/Polestar_ItemDB/Forever.lua", "rb")
    if f then
        for line in f:lines() do
            local id, ch, it = line:match('^%[(%d+)%]="[%d %-]+|([%d,]*)|([%d,]*)|')
            id = tonumber(id)
            local w = id and wh[id]
            if id and not (w and (w.it or w.ch)) then
                w = w or {}
                wh[id] = w
                local function nums(t) local o = {} for n in t:gmatch("%d+") do o[#o + 1] = tonumber(n) end return #o > 0 and o or nil end
                w.it, w.ch = nums(it), nums(ch)
            end
        end
        f:close()
    end
end
-- Quests, deren Kette eine gleichnamige enthält: dort hilft nur, bei wem man sie abgibt
local sameName = {}
for _, z in ipairs(zoneList) do
    for _, ch in ipairs(z.chains) do
        local by = {}
        for _, id in ipairs(ch.q) do
            local n = extra[id] and extra[id].name or (quests[id] and quests[id].name) or ""
            if by[n] then sameName[id], sameName[by[n]] = true, true end
            by[n] = id
        end
    end
end
local diff = { level = 0, req = 0, items = 0 }
local qLines = {}
local ends, endIndex = {}, {}   -- Abgabeorte, jeder nur einmal
local usedNpc = { npc = {}, object = {} }
local ids = {}
for id in pairs(qUsed) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do
    local q = quests[id] or {}
    local x = extra[id]
    if x then q = { name = x.name, level = x.lvl, requiredLevel = x.req } end
    local w = wh[id]
    local level, req = q.level or 0, q.requiredLevel or 0
    if w and w.lv and w.lv > 0 then
        if level ~= w.lv then diff.level = diff.level + 1 end
        level = w.lv
    end
    if w and w.req and w.req > 0 then
        if req ~= w.req then diff.req = diff.req + 1 end
        req = w.req
    end
    local name = q.name
    if (not name or name == "") and w and w.name then name = w.name end
    local parts = { string.format('"%s", %d, %d', esc(name or "?"), level, req) }
    if x and x.tag then qtags[id] = x.tag end
    if qtags[id] then parts[#parts + 1] = '"' .. qtags[id] .. '"' end
    if id >= 80000 then parts[#parts + 1] = "fv = 1" end   -- neu in WoW Forever
    if x and x.pre then parts[#parts + 1] = "p = { " .. table.concat(x.pre, ",") .. " }" end
    if x and x.preAll then parts[#parts + 1] = "pa = { " .. table.concat(x.preAll, ",") .. " }" end
    local fin = sameName[id] and polFinish(id)
    if fin then
        parts[#parts + 1] = string.format('e = { "%s", %d%s }', esc(fin.name), fin.id, fin.obj and ', "o"' or "")
        usedNpc[fin.obj and "object" or "npc"][fin.id] = true
    end
    local last = polEnd(id, qMap[id])
    if last and last.map > 0 then
        local line = string.format('  { "%s", %d, %.1f, %.1f, %d%s },', esc(last.name), last.map, last.x, last.y, last.id, last.obj and ', "o"' or "")
        if not endIndex[line] then ends[#ends + 1] = line; endIndex[line] = #ends end
        parts[#parts + 1] = "f = " .. endIndex[line]
        usedNpc[last.obj and "object" or "npc"][last.id] = true
    end
    local st = startOf(id)
    if st then
        parts[#parts + 1] = string.format('s = { "%s", %d, %.1f, %.1f, %d%s }', esc(st.name), st.map, st.x, st.y, st.id, st.obj and ', "o"' or "")
        usedNpc[st.obj and "object" or "npc"][st.id] = true
    else   -- kein Questgeber: Gegenstand, der die Quest startet
        local f = polFields(id)
        local item = f and tonumber(f[9])
        if item and item > 0 then parts[#parts + 1] = "si = " .. item end
    end
    for _, r in ipairs(q.rewards or {}) do
        if r.type == "experience" and r.amounts and r.minLevel then
            parts[#parts + 1] = "xp = " .. pool("xp", r.minLevel, r.amounts)
        elseif r.type == "money" and r.amounts and r.minLevel then
            parts[#parts + 1] = "g = " .. pool("gold", r.minLevel, r.amounts)
        end
    end
    if w and w.it and #w.it > 0 then parts[#parts + 1] = "it = { " .. table.concat(w.it, ",") .. " }"; diff.items = diff.items + 1 end
    if w and w.ch and #w.ch > 0 then parts[#parts + 1] = "ch = { " .. table.concat(w.ch, ",") .. " }" end
    local reps = {}
    for _, r in ipairs(q.rewards or {}) do
        if r.type == "reputation" and r.id and r.amount then reps[#reps + 1] = r.id .. "," .. r.amount end
    end
    if #reps > 0 then parts[#parts + 1] = "rep = { " .. table.concat(reps, ", ") .. " }" end
    qLines[#qLines + 1] = string.format("  [%d] = { %s },", id, table.concat(parts, ", "))
end

out[#out + 1] = "-- q[Questnummer] = { englischer Name, Level, nötiges Level, [Einschränkung A/H/rVolk/cKLASSE], s = { Start-NPC, Karte, x, y [, \"o\" = Objekt] },"
out[#out + 1] = "--   e = { Abgabe-NPC, Nummer [, \"o\"] } (nur bei gleichnamigen Quests einer Kette), si = Gegenstand, der die Quest startet (ohne Questgeber), p = Vorquests (eine davon), pa = Vorquests (alle),"
out[#out + 1] = "--   xp = Nr. in xpPool, g = Nr. in goldPool (beide: \"ab Stufe,Wert für diese Stufe,Wert für die nächste …\"), rep = { Fraktion, Wert, … } }"
io.stderr:write(string.format("Wowhead: %d Stufen, %d nötige Stufen abweichend; %d Quests mit Gegenständen\n", diff.level, diff.req, diff.items))
out[#out + 1] = "q = {"
for _, l in ipairs(qLines) do out[#out + 1] = l end
out[#out + 1] = "},"
out[#out + 1] = "-- ends[Nr.] = Abgabeort wie s; q.f = Nr."
out[#out + 1] = "ends = {"
for _, l in ipairs(ends) do out[#out + 1] = l end
out[#out + 1] = "},"
out[#out + 1] = "xpPool = {"
for _, k in ipairs(pools.xp) do out[#out + 1] = '  "' .. k .. '",' end
out[#out + 1] = "},"
out[#out + 1] = "goldPool = {"
for _, k in ipairs(pools.gold) do out[#out + 1] = '  "' .. k .. '",' end
out[#out + 1] = "},"
out[#out + 1] = "}"
io.write(table.concat(out, "\n"), "\n")

-- Namen in den Sprachen des Addons: eine Datei je Sprache, wird nur auf dem passenden Client gelesen
local outDir = arg[2]
if outDir then
    local function sorted(t) local k = {} for id in pairs(t) do k[#k + 1] = id end table.sort(k) return k end
    for _, l in ipairs(LOCALES) do
        local lines = {
            "-- AUTO GENERATED (.github/build-quests.lua) - nicht von Hand ändern.",
            "-- Namen von Quests und Start-NPCs auf " .. l .. " (Quelle: BtWQuestsClassic von Breen, Polestar_<Sprache>). Fehlt ein Name, bleibt es beim englischen.",
            "local _, ns = ...",
            'if GetLocale() ~= "' .. l .. '" then return end',
            "ns.QuestNames = {",
            "q = {",
        }
        for _, id in ipairs(sorted(qUsed)) do
            local n, en = locQ[l][id] or polQ[l][id], quests[id] and quests[id].name
            if n and n ~= en then lines[#lines + 1] = string.format('  [%d] = "%s",', id, esc(n)) end
        end
        lines[#lines + 1] = "},"
        lines[#lines + 1] = "n = {"
        for _, id in ipairs(sorted(usedNpc.npc)) do
            local n, en = locN[l][id] or polN[l][id], npcs[id] and npcs[id].name
            if n and n ~= en then lines[#lines + 1] = string.format('  [%d] = "%s",', id, esc(n)) end
        end
        lines[#lines + 1] = "},"
        lines[#lines + 1] = "o = {"
        for _, id in ipairs(sorted(usedNpc.object)) do
            local n, en = locO[l][id] or polO[l][id], objects[id] and objects[id].name
            if n and n ~= en then lines[#lines + 1] = string.format('  [%d] = "%s",', id, esc(n)) end
        end
        lines[#lines + 1] = "},"
        lines[#lines + 1] = "}"
        local f = assert(io.open(outDir .. "/GuildPrideQuestNames_" .. l .. ".lua", "wb"))
        f:write(table.concat(lines, "\r\n"), "\r\n")
        f:close()
    end
end
