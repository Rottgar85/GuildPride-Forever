-- GuildPride Talentplaner: Talentdaten aus dem Client (WoW Forever 1.60.1: C_Traits)
-- Forever zeigt die klassischen drei Talentbäume über C_Traits an (Blizzard_PlayerSpells, Camelot-Fassung):
-- ein Trait-Baum je Klasse, jeder Talentbaum ist eine Knotengruppe, Voraussetzungen sind Kanten. Die Reihen-Sperre
-- (5 Punkte je Reihe) folgt aus der Reihe.
-- Es gibt KEINE mitgelieferte Talentdatenbank: gelesen wird, was der Client des Spielers zeigt. Daten einer Klasse
-- entstehen, sobald ein Charakter dieser Klasse eingeloggt ist, und bleiben für die Planung gespeichert.
-- Fehlt etwas oder ist etwas unklar, wird das vermerkt (data.problems) und der Planer markiert nichts Falsches.
--   D.Read()            liest den Baum der eigenen Klasse, speichert ihn, gibt die Daten zurück (oder nil, Grund)
--   D.For(class)        gespeicherte Daten einer Klasse (mit Index: trees, nodes, rows) oder nil
--   D.Current()         aktuelle Verteilung des Spielers { ranks = { [Knoten] = Rang }, spent = { je Baum }, free, config }
-- Gespeichert: GuildPrideDB.talentData = { v = 1, classes = { [KLASSE] = { tree, hash, build, t, trees = { { id, name, icon } },
--              nodes = { [Knoten] = { tree, x, y, max, cost, spell, entry, name, icon, pre = { { Knoten, Art } }, choice } },
--              obs = { level, pts }, problems = { Text } } } }
local ADDON, ns = ...
local L = ns.L

local TP = ns.TalentPlan or {}
ns.TalentPlan = TP
local D = {}
TP.Data = D

-- Kantenarten (Enum.TraitEdgeType): 2 = eine Quelle reicht, 3 = Quelle nötig; 0/1 nur Optik
local EDGE_SUFFICIENT, EDGE_REQUIRED = 2, 3

local function Num(v)
    if ns.IsSecret(v) or type(v) ~= "number" or v ~= v then return nil end
    return v
end
local function Str(v)
    if ns.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end
local function Call(tbl, name, ...)
    local fn = type(tbl) == "table" and tbl[name]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok and not ns.IsSecret(v) then return v end
    return nil
end
D.Num, D.Call = Num, Call

---------------------------------------------------------------------
-- Speicher
---------------------------------------------------------------------
local function ValidNode(n)
    return type(n) == "table" and Num(n.tree) and Num(n.x) and Num(n.y) and Num(n.max) and n.max >= 1 and n.max <= 10
end
function D.Migrate(t)
    if type(t.classes) ~= "table" then t.classes = {} end
    for class, c in pairs(t.classes) do
        local ok = type(class) == "string" and type(c) == "table" and type(c.trees) == "table" and type(c.nodes) == "table" and #c.trees > 0
        if ok then
            for id, n in pairs(c.nodes) do
                if type(id) ~= "number" or not ValidNode(n) or n.tree > #c.trees then c.nodes[id] = nil
                else
                    if type(n.pre) ~= "table" then n.pre = {} end
                    for i = #n.pre, 1, -1 do
                        local p = n.pre[i]
                        if type(p) ~= "table" or type(p[1]) ~= "number" then table.remove(n.pre, i) end
                    end
                    n.req = Num(n.req) or 0
                    n.cost = Num(n.cost) or 1
                    if type(n.name) ~= "string" then n.name = nil end
                end
            end
            if next(c.nodes) == nil then ok = false end
        end
        if not ok then t.classes[class] = nil
        elseif type(c.problems) ~= "table" then c.problems = {} end
    end
end
function D.DB() return ns.Store("talentData", 1, D.Migrate) end

---------------------------------------------------------------------
-- Index: Reihen und Spalten aus den Positionen, Knoten je Baum
---------------------------------------------------------------------
local indexed = setmetatable({}, { __mode = "k" })
-- Raster des Talentfensters: Knoten sitzen teils leicht versetzt (2120 statt 2130), das ist dieselbe Reihe
local TOLERANCE = 50
local COLS = 4                  -- Spalten je Talentbaum, auch wenn eine leer ist
local POINTS_PER_ROW = 5        -- klassische Regel: je Reihe 5 Punkte mehr im selben Baum
local function Positions(list)
    table.sort(list)
    local out, last = {}, nil
    for _, v in ipairs(list) do
        if not last or v - last > TOLERANCE then out[#out + 1] = v end
        last = v
    end
    return out
end
local function Slot(sorted, v)
    local best, dist = 1, math.huge
    for i, s in ipairs(sorted) do
        local d = math.abs(s - v)
        if d < dist then best, dist = i, d end
    end
    return best
end
function D.Index(c)
    if indexed[c] then return c end
    c.byTree, c.rows, c.cols = {}, {}, {}
    for i = 1, #c.trees do c.byTree[i] = {} end
    -- Reihen über alle Bäume gemeinsam: Ein Baum ohne Talent in einer Reihe darf nicht zusammenrutschen
    local allY, xs = {}, {}
    for id, n in pairs(c.nodes) do
        local list = c.byTree[n.tree]
        if list then
            list[#list + 1] = id
            allY[#allY + 1] = n.y
            xs[n.tree] = xs[n.tree] or {}
            xs[n.tree][#xs[n.tree] + 1] = n.x
        end
    end
    local rows = Positions(allY)
    -- Spaltenabstand: der kleinste Abstand zweier Spalten in irgendeinem Baum
    local cols, step = {}, math.huge
    for t = 1, #c.trees do
        cols[t] = Positions(xs[t] or {})
        for i = 2, #cols[t] do step = math.min(step, cols[t][i] - cols[t][i - 1]) end
    end
    for t = 1, #c.trees do
        c.rows[t], c.cols[t] = 0, COLS
        for _, id in ipairs(c.byTree[t]) do
            local n = c.nodes[id]
            n.row = Slot(rows, n.y)
            n.col = step < math.huge and math.floor((n.x - cols[t][1]) / step + 0.5) + 1 or 1
            -- Der Client nennt an der Sperre nur die noch fehlenden Punkte (0, sobald erfüllt), darum aus der Reihe
            n.req = (n.row - 1) * POINTS_PER_ROW
            c.rows[t], c.cols[t] = math.max(c.rows[t], n.row), math.max(c.cols[t], n.col)
        end
        table.sort(c.byTree[t], function(a, b)
            local na, nb = c.nodes[a], c.nodes[b]
            if na.row ~= nb.row then return na.row < nb.row end
            if na.col ~= nb.col then return na.col < nb.col end
            return a < b
        end)
    end
    -- Wer hängt von wem ab (für das Zurücknehmen)
    c.needs = {}
    for id, n in pairs(c.nodes) do
        for _, p in ipairs(n.pre) do
            c.needs[p[1]] = c.needs[p[1]] or {}
            table.insert(c.needs[p[1]], id)
        end
    end
    indexed[c] = true
    return c
end
function D.Reindex(c) if c then indexed[c] = nil; return D.Index(c) end end

function D.For(class)
    if type(class) ~= "string" then return nil end
    local c = D.DB().classes[class]
    if type(c) ~= "table" then return nil end
    return D.Index(c)
end

-- Anzeigename eines Knotens
function D.Name(c, id)
    local n = c and c.nodes[id]
    if not n then return (L["Unbekanntes Talent %s"]):format(tostring(id)) end
    return n.name or (L["Talent %d"]):format(id)
end
function D.TreeName(c, i)
    local t = c and c.trees[i]
    return t and t.name or (L["Baum %d"]):format(tonumber(i) or 0)
end
-- Höchstzahl der Punkte: Stufe 60, 1 Punkt je Stufe ab 10. maxQuantity vom Client taugt nicht:
-- Es nennt nur die bisher verdienten Punkte (Stufe 34: 25)
TP.MAX_LEVEL = 60
function TP.PointsAtLevel(level)
    level = tonumber(level) or 0
    return math.max(0, math.min(level, TP.MAX_LEVEL) - 9)
end
function D.MaxPoints() return TP.PointsAtLevel(TP.MAX_LEVEL) end

---------------------------------------------------------------------
-- Lesen aus dem Client
---------------------------------------------------------------------
local function SpellName(id)
    if not id then return nil end
    local S = rawget(_G, "C_Spell")
    local name = Str(Call(S, "GetSpellName", id))
    if not name and type(rawget(_G, "GetSpellInfo")) == "function" then
        local ok, n = pcall(GetSpellInfo, id)
        name = ok and Str(n) or nil
    end
    return name
end
local function SpellIcon(id)
    if not id then return nil end
    local S = rawget(_G, "C_Spell")
    local icon = Call(S, "GetSpellTexture", id)
    if Num(icon) or Str(icon) then return icon end
    return nil
end

-- Liest den Baum zu einem Talentsatz. Gibt (Daten) oder (nil, Grund) zurück.
function D.ReadConfig(config)
    local T = rawget(_G, "C_Traits")
    if type(T) ~= "table" then return nil, L["Der Client kennt C_Traits nicht."] end
    if not Num(config) then return nil, L["Kein aktiver Talentsatz (noch nicht geladen oder Stufe unter 10)."] end
    local info = Call(T, "GetConfigInfo", config)
    local tree = type(info) == "table" and type(info.treeIDs) == "table" and Num(info.treeIDs[1])
    if not tree then return nil, L["Talentbaum nicht lesbar."] end
    local groups = Call(T, "GetGroupDisplayInfoByTreeID", tree)
    if type(groups) ~= "table" or #groups == 0 then return nil, L["Talentbäume (Gruppen) nicht lesbar."] end
    local list = {}
    for i, g in ipairs(groups) do
        if type(g) == "table" and Num(g.groupID) then
            list[#list + 1] = { id = g.groupID, name = Str(g.displayName), icon = Num(g.icon), order = Num(g.orderIndex) or i, pos = i }
        end
    end
    table.sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.pos < b.pos end)
    local trees, groupIndex = {}, {}
    for i, g in ipairs(list) do trees[i] = { id = g.id, name = g.name, icon = g.icon }; groupIndex[g.id] = i end
    local ids = Call(T, "GetTreeNodes", tree)
    if type(ids) ~= "table" or #ids == 0 then return nil, L["Talentknoten nicht lesbar."] end

    local c = { tree = tree, trees = trees, nodes = {}, problems = {}, t = time() }
    local edges, edgeKinds, noTree, choice = {}, {}, 0, 0
    for _, nid in ipairs(ids) do
        local ni = Num(nid) and Call(T, "GetNodeInfo", config, nid)
        if type(ni) == "table" and Num(ni.ID) and ni.ID ~= 0 and ni.isVisible ~= false then
            local ti
            for _, gid in ipairs(type(ni.groupIDs) == "table" and ni.groupIDs or {}) do ti = ti or groupIndex[gid] end
            local max = Num(ni.maxRanks)
            if not ti then noTree = noTree + 1
            elseif max and max >= 1 and max <= 10 then
                local n = { tree = ti, x = Num(ni.posX) or 0, y = Num(ni.posY) or 0, max = max, cost = 1, pre = {} }
                local entries = type(ni.entryIDs) == "table" and ni.entryIDs or {}
                if #entries > 1 or ni.type == 2 or ni.type == 3 then n.choice = true; choice = choice + 1 end
                n.entry = Num(entries[1])
                local ei = n.entry and Call(T, "GetEntryInfo", config, n.entry)
                if type(ei) == "table" then
                    local def = Num(ei.definitionID) and Call(T, "GetDefinitionInfo", ei.definitionID)
                    if type(def) == "table" then
                        n.spell = Num(def.spellID) or Num(def.overriddenSpellID)
                        n.name = Str(def.overrideName) or SpellName(n.spell)
                        n.icon = Num(def.overrideIcon) or SpellIcon(n.spell)
                    end
                end
                local cost = Call(T, "GetNodeCost", config, nid)
                if type(cost) == "table" and type(cost[1]) == "table" and Num(cost[1].amount) and cost[1].amount > 0 then n.cost = cost[1].amount end
                c.nodes[nid] = n
                for _, e in ipairs(type(ni.visibleEdges) == "table" and ni.visibleEdges or {}) do
                    if type(e) == "table" and Num(e.targetNode) then
                        local kind = Num(e.type) or 0
                        edges[#edges + 1] = { from = nid, to = e.targetNode, kind = kind }
                        edgeKinds[kind] = (edgeKinds[kind] or 0) + 1
                    end
                end
            end
        end
    end
    if next(c.nodes) == nil then return nil, L["Keine Talente im Baum gefunden."] end
    -- Voraussetzungen: Kanten mit Bedeutung; hat der Baum nur Optik-Kanten (klassische Pfeile), zählen diese
    local meaningful = (edgeKinds[EDGE_SUFFICIENT] or 0) + (edgeKinds[EDGE_REQUIRED] or 0) > 0
    for _, e in ipairs(edges) do
        local target = c.nodes[e.to]
        local use = meaningful and (e.kind == EDGE_SUFFICIENT or e.kind == EDGE_REQUIRED) or (not meaningful and e.kind ~= 4)
        if target and c.nodes[e.from] and use then
            target.pre[#target.pre + 1] = { e.from, e.kind == EDGE_SUFFICIENT and "any" or "all" }
        end
    end
    if noTree > 0 then c.problems[#c.problems + 1] = (L["%d Talente ohne Baum übersprungen"]):format(noTree) end
    if choice > 0 then c.problems[#c.problems + 1] = (L["%d Auswahl-Talente: Planer kennt nur den Rang, nicht die Wahl"]):format(choice) end
    -- Punkte: verteilt + frei = jetzt verfügbar (für die Diagnose)
    local cur = Call(T, "GetTreeCurrencyInfo", config, tree, false)
    if type(cur) == "table" and type(cur[1]) == "table" then
        local q, s = Num(cur[1].quantity), Num(cur[1].spent)
        if q and s then c.obs = { level = Num(UnitLevel("player")), pts = q + s } end
    end
    local hash = Call(T, "GetTreeHash", tree)
    if type(hash) == "table" then
        local parts = {}
        for i, v in ipairs(hash) do if Num(v) then parts[i] = tostring(v) end end
        c.hash = table.concat(parts, ".")
    end
    local build = type(rawget(_G, "GetBuildInfo")) == "function" and select(2, pcall(GetBuildInfo)) or nil
    c.build = Str(build)
    return c
end

-- Eigene Klasse lesen und speichern. Der alte Stand bleibt, wenn das Lesen scheitert.
function D.Read()
    local _, class = UnitClass("player")
    if type(class) ~= "string" then return nil, L["Klasse unbekannt."] end
    local c, why = D.ReadConfig(ns.TalentConfigID and ns.TalentConfigID())
    D.lastProblem = why
    if not c then return D.For(class), why end
    c.class = class
    local db = D.DB()
    local old = db.classes[class]
    -- Namen behalten, die der Client diesmal (noch) nicht geliefert hat
    if type(old) == "table" and type(old.nodes) == "table" then
        for id, n in pairs(c.nodes) do
            local o = old.nodes[id]
            if not n.name and type(o) == "table" then n.name = o.name; n.icon = n.icon or o.icon end
        end
    end
    db.classes[class] = c
    if TP.OnData then ns.Try(TP.OnData, class) end
    return D.Index(c)
end

-- Aktuelle Verteilung des Spielers (aktiver Talentsatz); nil, wenn nicht lesbar
function D.Current(c, config)
    local T = rawget(_G, "C_Traits")
    config = config or (ns.TalentConfigID and ns.TalentConfigID())
    if type(T) ~= "table" or not Num(config) or not c then return nil end
    local ranks, spent, any = {}, {}, false
    for i = 1, #c.trees do spent[i] = 0 end
    for id, n in pairs(c.nodes) do
        local ni = Call(T, "GetNodeInfo", config, id)
        if type(ni) == "table" then
            local r = Num(ni.ranksPurchased) or Num(ni.activeRank)
            if r then
                any = true
                if r > 0 then ranks[id] = r; spent[n.tree] = spent[n.tree] + r * (n.cost or 1) end
            end
        end
    end
    if not any then return nil end
    local free
    local cur = Call(T, "GetTreeCurrencyInfo", config, c.tree, false)
    if type(cur) == "table" and type(cur[1]) == "table" then free = Num(cur[1].quantity) end
    return { ranks = ranks, spent = spent, free = free, config = config }
end

---------------------------------------------------------------------
-- Einlesen beim Einloggen (verzögert: Talente stehen nicht sofort bereit) und nach Talentänderungen
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        C_Timer.After(4, function() ns.Try(D.Read); if TP.Changed then ns.Try(TP.Changed, "login") end end)
        return
    end
    ns.Debounce("talentPlanRead", 2, function()
        if InCombatLockdown() then return end
        if event == "PLAYER_LEVEL_UP" or not D.For(select(2, UnitClass("player"))) then ns.Try(D.Read) end
        if TP.Changed then ns.Try(TP.Changed, event) end
    end)
end)
