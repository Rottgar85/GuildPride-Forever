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

-- Alle Dungeons derselben Instanz (Kloster, Düsterbruch, Stratholme, Schwarzfelsspitze)
function D.Wings(d) return byMap[d.map] end

-- Der Forever-Client hat keine Dungeonkarten (UiMap): Ebene und Flügel lassen sich nicht
-- erkennen. Darum merkt sich GuildPride den zuletzt gewählten Flügel je Instanz.
function D.SetWing(d)
    if type(GuildPrideDB) ~= "table" then return end
    GuildPrideDB.dungeonWing = GuildPrideDB.dungeonWing or {}
    GuildPrideDB.dungeonWing[d.map] = d.key
end

-- Dungeon, in dem man gerade steht (nil draußen und in unbekannten Instanzen)
function D.Here()
    if not GetInstanceInfo then return nil end
    local id = select(8, GetInstanceInfo())
    local list = byMap[id or 0]
    if not list then return nil end
    local db = type(GuildPrideDB) == "table" and GuildPrideDB.dungeonWing
    local wing = db and byKey[db[id] or ""]
    return wing and wing.map == id and wing or list[1]
end

-- Kartenbild in holder zeichnen (textures wird wiederverwendet). floor.tiles ist ein Gitter aus
-- quadratischen Spieltexturen mit floor.cols Spalten (0 = keine), floor.view der Ausschnitt daraus
-- { x, y, Breite } in Kacheln; die Höhe ist immer 2/3 der Breite.
function D.Draw(holder, textures, floor, width, height)
    for _, t in ipairs(textures) do t:Hide() end
    if not floor then return false end
    local vx, vy, vw = floor.view[1], floor.view[2], floor.view[3]
    local vh = vw * 2 / 3
    local sx, sy = width / vw, height / vh
    local used = 0
    for i, id in ipairs(floor.tiles) do
        local col, row = (i - 1) % floor.cols, math.floor((i - 1) / floor.cols)
        -- Teil der Kachel, der im Ausschnitt liegt
        local left, right = math.max(col, vx), math.min(col + 1, vx + vw)
        local top, bottom = math.max(row, vy), math.min(row + 1, vy + vh)
        if id > 0 and right > left and bottom > top then
            used = used + 1
            local t = textures[used]
            if not t then t = holder:CreateTexture(nil, "ARTWORK"); textures[used] = t end
            t:SetTexture(id)
            t:SetTexCoord(left - col, right - col, top - row, bottom - row)
            t:SetSize((right - left) * sx, (bottom - top) * sy)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", holder, "TOPLEFT", (left - vx) * sx, -(top - vy) * sy)
            t:Show()
        end
    end
    return used > 0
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
local inside   -- Instanznummer des betretenen Dungeons

function D.Left() inside = nil end

function D.Check()
    local d = D.Here()
    if not d then
        if inside then
            D.Left()
            if D.HideMap then D.HideMap() end
        end
        return
    end
    -- einmal je Betreten: wer die Karte schließt, bekommt sie nicht zurück
    if inside == d.map then return end
    inside = d.map
    if type(GuildPrideDB) == "table" and GuildPrideDB.dungeonMapAuto then D.ShowMap(d) end
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent", function()
    -- die Instanz steht erst kurz nach dem Ladebildschirm fest
    if ns.Debounce then ns.Debounce("dungeonMap", 1, D.Check) else D.Check() end
end)
ns.RegisterEvents(watcher, "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA")
