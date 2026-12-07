-- GuildPride: Dungeons – in welchem bin ich, Bossnamen, Kartenbilder und das Öffnen der Karte
-- beim Betreten (abschaltbar: dungeonMapAuto). Daten: GuildPrideDungeonData.lua, Fenster: GuildPrideDungeonUI.lua.
local _, ns = ...
local L = ns.L

local D = {}
ns.Dungeons = D

local byKey, byMap = {}, {}
for _, d in ipairs(ns.DungeonData or {}) do
    byKey[d.key] = d
    byMap[d.map] = byMap[d.map] or {}
    table.insert(byMap[d.map], d)
end

function D.Get(key) return byKey[key or ""] end

function D.Name(d)
    local inst = ns.Instances and ns.Instances.Find("dungeon", d.key)
    if d.de and GetLocale() == "deDE" then return d.de end
    return inst and inst.name or d.name
end

local function PlayerMap()
    return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
end

-- Hat das Spiel zu dieser Karte Bilder?
local function GameArt(id)
    if not (id and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
    local ok, layers = pcall(C_Map.GetMapArtLayers, id)
    if not ok or type(layers) ~= "table" or not layers[1] then return nil end
    local ok2, textures = pcall(C_Map.GetMapArtLayerTextures, id, 1)
    if not ok2 or type(textures) ~= "table" or #textures == 0 then return nil end
    return layers[1], textures
end

-- Dungeon und Ebene, in der man gerade steht (nil draußen und in unbekannten Instanzen).
-- Flügel mit gemeinsamer Instanz (Kloster, Düsterbruch …) unterscheidet die Karte des Spielers.
function D.Here()
    if not GetInstanceInfo then return nil end
    local id = select(8, GetInstanceInfo())
    local list = byMap[id or 0]
    if not list then return nil end
    local here = PlayerMap()
    for _, d in ipairs(list) do
        for i, f in ipairs(d.floors) do
            if f[1] == here then return d, i end
        end
    end
    return list[1], 1
end

-- Ebenen mit Karte. Für die neuen Dungeons kennen die Daten keine: Hat das Spiel eine
-- Dungeonkarte, wird sie beim ersten Besuch gemerkt.
function D.Floors(d)
    if #d.floors > 0 then return d.floors end
    local db = type(GuildPrideDB) == "table" and GuildPrideDB or {}
    local current = D.Here()
    if current == d then
        local id = PlayerMap()
        local info = id and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        if info and info.mapType == 4 and GameArt(id) then
            db.dungeonArt = db.dungeonArt or {}
            db.dungeonArt[d.key] = id
        end
    end
    local known = db.dungeonArt and db.dungeonArt[d.key]
    return known and { { known } } or {}
end

function D.FloorName(floor, i)
    local info = C_Map and C_Map.GetMapInfo and floor[1] and C_Map.GetMapInfo(floor[1])
    return info and info.name or (L["Ebene %d"]):format(i)
end

-- Kartenbild in holder zeichnen (tiles wird wiederverwendet). false, wenn es keins gibt.
function D.Draw(holder, tiles, floor, width, height)
    for _, t in ipairs(tiles) do t:Hide() end
    if not floor then return false end
    local layer, textures = GameArt(floor[1])
    local layerW, layerH, tileW, tileH = 1002, 668, 256, 256
    if layer then
        layerW, layerH = tonumber(layer.layerWidth) or layerW, tonumber(layer.layerHeight) or layerH
        tileW, tileH = tonumber(layer.tileWidth) or tileW, tonumber(layer.tileHeight) or tileH
    elseif not floor[2] then
        return false
    end
    local cols = math.ceil(layerW / tileW)
    local count = textures and #textures or cols * math.ceil(layerH / tileH)
    local sx, sy = width / layerW, height / layerH
    local drawn = false
    for i = 1, count do
        local t = tiles[i]
        if not t then t = holder:CreateTexture(nil, "ARTWORK"); tiles[i] = t end
        local x, y = ((i - 1) % cols) * tileW, math.floor((i - 1) / cols) * tileH
        -- die letzte Spalte und Zeile ragen über das Bild hinaus: abschneiden
        local w, h = math.min(tileW, layerW - x), math.min(tileH, layerH - y)
        if w > 0 and h > 0 then
            local ok = t:SetTexture(textures and textures[i] or ("Interface\\WorldMap\\" .. floor[2] .. i))
            if ok == false and floor[2] then ok = t:SetTexture("Interface\\WorldMap\\" .. floor[2] .. i) end
            t:SetTexCoord(0, w / tileW, 0, h / tileH)
            t:SetSize(w * sx, h * sy)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", holder, "TOPLEFT", x * sx, -y * sy)
            t:Show()
            drawn = drawn or ok ~= false
        end
    end
    return drawn
end

-- Bossname in der Sprache des Spiels; die Daten kennen nur den englischen
local names = {}
function D.BossName(npc, fallback)
    if names[npc] then return names[npc] end
    if npc and npc > 0 and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, ("unit:Creature-0-0-0-0-%d-0000000000"):format(npc))
        local line = ok and type(data) == "table" and data.lines and data.lines[1]
        local text = line and line.leftText
        if text and not (ns.IsSecret and ns.IsSecret(text)) and type(text) == "string" and text ~= "" then
            names[npc] = text
            return text
        end
    end
    return fallback or L["Seltener Gegner"]
end

---------------------------------------------------------------------
-- Beute und Filter
---------------------------------------------------------------------
-- global = Name des Platzes in der Sprache des Spiels, locs = passende Ausrüstungsplätze
D.SLOTS = {
    { key = "head",     global = "INVTYPE_HEAD",     locs = { "HEAD" } },
    { key = "neck",     global = "INVTYPE_NECK",     locs = { "NECK" } },
    { key = "shoulder", global = "INVTYPE_SHOULDER", locs = { "SHOULDER" } },
    { key = "back",     global = "INVTYPE_CLOAK",    locs = { "CLOAK" } },
    { key = "chest",    global = "INVTYPE_CHEST",    locs = { "CHEST", "ROBE" } },
    { key = "wrist",    global = "INVTYPE_WRIST",    locs = { "WRIST" } },
    { key = "hands",    global = "INVTYPE_HAND",     locs = { "HAND" } },
    { key = "waist",    global = "INVTYPE_WAIST",    locs = { "WAIST" } },
    { key = "legs",     global = "INVTYPE_LEGS",     locs = { "LEGS" } },
    { key = "feet",     global = "INVTYPE_FEET",     locs = { "FEET" } },
    { key = "finger",   global = "INVTYPE_FINGER",   locs = { "FINGER" } },
    { key = "trinket",  global = "INVTYPE_TRINKET",  locs = { "TRINKET" } },
    { key = "onehand",  global = "INVTYPE_WEAPON",   locs = { "WEAPON", "WEAPONMAINHAND" } },
    { key = "twohand",  global = "INVTYPE_2HWEAPON", locs = { "2HWEAPON" } },
    { key = "offhand",  global = "INVTYPE_WEAPONOFFHAND", locs = { "WEAPONOFFHAND", "SHIELD", "HOLDABLE" } },
    { key = "ranged",   global = "INVTYPE_RANGED",   locs = { "RANGED", "RANGEDRIGHT", "THROWN", "RELIC" } },
}
local slotOf = {}
for _, s in ipairs(D.SLOTS) do
    for _, loc in ipairs(s.locs) do slotOf["INVTYPE_" .. loc] = s.key end
end

function D.SlotName(s)
    local name = _G[s.global]
    return type(name) == "string" and name or s.key
end

-- Passt ein Item zu Klasse (z. B. "MAGE") und Platz? Mit Filter zählt nur Ausrüstung.
function D.Matches(id, class, slot)
    if not (class or slot) then return true end
    local instant = C_Item and C_Item.GetItemInfoInstant
    if not instant then return false end
    local _, _, _, equipLoc, _, classID, subID = instant(id)
    local own = slotOf[equipLoc or ""]
    if not own or (slot and own ~= slot) then return false end
    if class then
        local armor = ns.Scales and ns.Scales.Armor
        return armor ~= nil and armor.ClassCanUse(class, equipLoc, classID, subID)
    end
    return true
end

-- Wo etwas fällt: Bosse, seltene Gegner und die gewöhnlichen Gegner eines Dungeons
function D.Entries(d)
    local out = {}
    for _, b in ipairs(d.bosses) do out[#out + 1] = { npc = b[1], name = b[2], loot = b[3] } end
    for _, r in ipairs(d.rares) do out[#out + 1] = { npc = r[1], rare = true, loot = r[2] } end
    if #d.trash > 0 then out[#out + 1] = { trash = true, loot = d.trash } end
    return out
end

function D.EntryName(e)
    if e.trash then return L["Gewöhnliche Gegner"] end
    return D.BossName(e.npc, e.name)
end

-- Alle passenden Drops, niedrige Dungeons zuerst; key beschränkt auf einen Dungeon
function D.Search(class, slot, key)
    local order = {}
    for i, d in ipairs(ns.DungeonData) do
        if not key or d.key == key then order[#order + 1] = { d = d, i = i } end
    end
    table.sort(order, function(a, b)
        if a.d.min ~= b.d.min then return a.d.min < b.d.min end
        return a.i < b.i
    end)
    local out = {}
    for _, o in ipairs(order) do
        for n, e in ipairs(D.Entries(o.d)) do
            for _, id in ipairs(e.loot) do
                if D.Matches(id, class, slot) then out[#out + 1] = { id = id, dungeon = o.d, entry = n, source = e } end
            end
        end
    end
    return out
end

---------------------------------------------------------------------
-- Karte beim Betreten
---------------------------------------------------------------------
local inside, lastFloor   -- Schlüssel des betretenen Dungeons und zuletzt gezeigte Ebene

function D.Left() inside, lastFloor = nil, nil end

function D.Check()
    local d, floor = D.Here()
    if not d then
        if inside then
            D.Left()
            if D.HideMap then D.HideMap() end
        end
        return
    end
    if inside ~= d.key then
        inside, lastFloor = d.key, floor   -- auch eine von Hand geöffnete Karte folgt
        if not (type(GuildPrideDB) == "table" and GuildPrideDB.dungeonMapAuto) then return end
        if #D.Floors(d) == 0 then
            ns.Print((L["Für %s hat das Spiel keine Karte – Bosse und Beute zeigt /gp dungeons."]):format(D.Name(d)))
            return
        end
        D.ShowMap(d, floor)
    elseif D.mapOpen and lastFloor and lastFloor ~= floor then
        -- offene Karte folgt der Ebene; wer sie geschlossen hat, bekommt sie nicht zurück
        lastFloor = floor
        D.ShowMap(d, floor)
    end
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function()
    -- die Karte des Spielers steht erst kurz nach dem Ladebildschirm fest
    if ns.Debounce then ns.Debounce("dungeonMap", 1, D.Check) else D.Check() end
end)
ns.RegisterEvents(watcher, "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED")
