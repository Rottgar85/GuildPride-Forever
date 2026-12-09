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
local CLASS = { [1] = "WARRIOR", [2] = "PALADIN", [4] = "HUNTER", [8] = "ROGUE", [16] = "PRIEST", [32] = "SHAMAN", [64] = "MAGE", [128] = "WARLOCK", [1024] = "DRUID" }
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
    local byMap = {}
    for _, z in ipairs(zoneList) do if z.map then byMap[z.map] = z end end
    local ids = {}
    for id in pairs(pq) do if id >= 80000 and not qUsed[id] then ids[#ids + 1] = id end end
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
            if RACE[rm] then tags[#tags + 1] = "r" .. RACE[rm] end
            if CLASS[cm] then tags[#tags + 1] = "c" .. CLASS[cm] end
            local e = { name = unesc(f[1]), lvl = tonumber(f[2]) or 0, req = tonumber(f[3]) or 0,
                tag = #tags > 0 and table.concat(tags, "+") or nil, map = map }
            local npc = tonumber(f[7])
            if npc and npc > 0 and pn[npc] then
                local nf = split(pn[npc])
                local x, y
                local i = 2
                while nf[i] do
                    local m, cnt = tonumber(nf[i]), tonumber(nf[i + 2]) or 0
                    if m == map and cnt > 0 then x, y = tonumber(nf[i + 3]), tonumber(nf[i + 4]) break end
                    i = i + 3 + cnt * 3
                end
                e.npc = { id = npc, name = unesc(nf[1]), map = x and map or 0, x = x or 0, y = y or 0 }
            end
            extra[id] = e
            qUsed[id] = true
            qMap[id] = map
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
    for _, g in pairs(groups) do g.fac = g.tag or nil; g.z = nil end
end

-- Namen in den Sprachen aus Polestar_<Sprache> (Questie/pfQuest/Client-Tabellen), nur wo BtWQuests keinen hat: arg[4] = AddOns-Ordner
local polQ, polN = {}, {}
for _, l in ipairs(LOCALES) do polQ[l], polN[l] = {}, {} end
if arg[4] then
    local function utf8ok(x) return not x:gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", ""):find("[\128-\255]") end
    local function latin1(x) return (x:gsub("[\128-\255]", function(c) local b = c:byte() return string.char(0xC0 + math.floor(b / 64), 0x80 + b % 64) end)) end
    for _, l in ipairs(LOCALES) do
        local kind
        for line in readfile(arg[4] .. "/Polestar_" .. l .. "/Names.lua"):gmatch("[^\r\n]+") do
            local k = line:match('^R%("(%w+)"')
            if k then kind = k
            elseif kind == "quest" or kind == "npc" then
                local id, nm = line:match("^(%d+)\t(.*)$")
                if id then
                    nm = nm:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
                    if not utf8ok(nm) then nm = latin1(nm) end
                    (kind == "quest" and polQ or polN)[l][tonumber(id)] = nm
                end
            end
        end
    end
end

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

-- Wowhead (Forever): .github/quest-wowhead.lua = { [Quest] = { lv, req, xp, g, rep = { Fraktion, Wert, … }, it = { Gegenstände }, ch = { zur Wahl }, name } }
-- Stufe, nötige Stufe und Gegenstände kommen von dort, wenn vorhanden; Positionen und Stufen-Reihen von BtWQuests.
local wh = {}
do
    local f = io.open(".github/quest-wowhead.lua", "rb")
    if f then f:close(); wh = dofile(".github/quest-wowhead.lua") end
end
local diff = { level = 0, req = 0, items = 0 }
local qLines = {}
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
    if x and x.npc then
        parts[#parts + 1] = string.format('s = { "%s", %d, %.1f, %.1f, %d }', esc(x.npc.name), x.npc.map, x.npc.x, x.npc.y, x.npc.id)
        usedNpc.npc[x.npc.id] = true
    end
    local src = q.source
    if type(src) == "table" and (src.type == "npc" or src.type == "object") and src.id then
        local rec = (src.type == "npc" and npcs or objects)[src.id]
        local loc = pickLocation(src, qMap[id])
        local nm = rec and rec.name and esc(rec.name) or "?"
        parts[#parts + 1] = string.format('s = { "%s", %d, %.1f, %.1f, %d%s }', nm, loc and loc[1] or 0,
            loc and loc[2] * 100 or 0, loc and loc[3] * 100 or 0, src.id, src.type == "object" and ', "o"' or "")
        usedNpc[src.type][src.id] = true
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
out[#out + 1] = "--   xp = Nr. in xpPool, g = Nr. in goldPool (beide: \"ab Stufe,Wert für diese Stufe,Wert für die nächste …\"), rep = { Fraktion, Wert, … } }"
io.stderr:write(string.format("Wowhead: %d Stufen, %d nötige Stufen abweichend; %d Quests mit Gegenständen\n", diff.level, diff.req, diff.items))
out[#out + 1] = "q = {"
for _, l in ipairs(qLines) do out[#out + 1] = l end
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
            local n, en = locO[l][id], objects[id] and objects[id].name
            if n and n ~= en then lines[#lines + 1] = string.format('  [%d] = "%s",', id, esc(n)) end
        end
        lines[#lines + 1] = "},"
        lines[#lines + 1] = "}"
        local f = assert(io.open(outDir .. "/GuildPrideQuestNames_" .. l .. ".lua", "wb"))
        f:write(table.concat(lines, "\r\n"), "\r\n")
        f:close()
    end
end
