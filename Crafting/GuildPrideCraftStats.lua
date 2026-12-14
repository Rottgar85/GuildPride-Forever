-- GuildPride Handwerk: Suche nach Attributen („Stärke“, „Ausdauer“, „Zaubermacht“ …)
-- Ein Rezept zählt als Treffer, wenn das hergestellte Item den Wert wirklich hat – gelesen aus den
-- Item-Werten des Spiels (GetItemStats). Nichts wird geraten: ist das Item noch nicht im Cache oder
-- verrät das Spiel das Ergebnis des Rezepts nicht, ist es „unbekannt“ und wird so gezählt und angezeigt.
-- Keine SavedVariables: Item-Werte werden nur für diese Sitzung gemerkt.
local _, ns = ...

local S = {}
ns.CraftStats = S

-- Suchwort (klein geschrieben) → { Anzeigename, Teile des Werte-Schlüssels von GetItemStats }
local STATS = {
    str = { "Stärke", { "STRENGTH" } },
    agi = { "Beweglichkeit", { "AGILITY" } },
    sta = { "Ausdauer", { "STAMINA" } },
    int = { "Intelligenz", { "INTELLECT" } },
    spi = { "Willenskraft", { "SPIRIT" } },
    armor = { "Rüstung", { "RESISTANCE0_NAME", "_ARMOR" } },
    ap = { "Angriffskraft", { "ATTACK_POWER" } },
    sp = { "Zaubermacht", { "SPELL_POWER", "SPELL_DAMAGE" } },
    crit = { "Kritische Trefferwertung", { "CRIT" } },
    hit = { "Trefferwertung", { "HIT_RATING", "HIT_" } },
    defense = { "Verteidigung", { "DEFENSE" } },
}
local ALIAS = {
    ["stärke"] = "str", ["staerke"] = "str", ["str"] = "str", ["strength"] = "str",
    ["beweglichkeit"] = "agi", ["bew"] = "agi", ["agi"] = "agi", ["agility"] = "agi",
    ["ausdauer"] = "sta", ["aus"] = "sta", ["sta"] = "sta", ["stamina"] = "sta",
    ["intelligenz"] = "int", ["int"] = "int", ["intellect"] = "int",
    ["willenskraft"] = "spi", ["will"] = "spi", ["spi"] = "spi", ["spirit"] = "spi",
    ["rüstung"] = "armor", ["ruestung"] = "armor", ["armor"] = "armor", ["armour"] = "armor",
    ["angriffskraft"] = "ap", ["ap"] = "ap", ["attack power"] = "ap",
    ["zaubermacht"] = "sp", ["zauberschaden"] = "sp", ["sp"] = "sp", ["spell power"] = "sp",
    ["kritisch"] = "crit", ["krit"] = "crit", ["crit"] = "crit", ["critical strike"] = "crit",
    ["trefferwertung"] = "hit", ["hit"] = "hit",
    ["verteidigung"] = "defense", ["defense"] = "defense",
}
-- Namen aus dem Spiel (SPELL_STAT1_NAME …) zusätzlich, damit auch die Sprache des Clients passt
local GAME_STAT = { SPELL_STAT1_NAME = "str", SPELL_STAT2_NAME = "agi", SPELL_STAT3_NAME = "sta",
                    SPELL_STAT4_NAME = "int", SPELL_STAT5_NAME = "spi" }

local function Norm(text)
    text = tostring(text or ""):gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü")
    return strtrim(text):lower()
end

-- Ist der Suchtext ein Attribut? → Schlüssel, Anzeigename; sonst nil. Nur das ganze Wort zählt,
-- damit normale Rezeptsuchen („Intensiv …“) nicht verfälscht werden.
function S.Query(text)
    local t = Norm(text)
    if t == "" then return nil end
    local key = ALIAS[t]
    if not key then
        for global, k in pairs(GAME_STAT) do
            local n = rawget(_G, global)
            if type(n) == "string" and Norm(n) == t then key = k end
        end
    end
    if key then return key, STATS[key][1] end
end

---------------------------------------------------------------------
-- Item-Werte (je Sitzung)
---------------------------------------------------------------------
local itemStats = {}      -- [itemID] = Werte-Tabelle oder false (Spiel liefert nichts)
local asked = {}          -- [itemID] = Zeit der letzten Nachfrage
local noOutput = {}       -- [Rezept] = Zeit, ab der erneut gefragt wird

local function GetStats(itemID)
    local cached = itemStats[itemID]
    if cached ~= nil then return cached or nil end
    local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
    local stats = fn and fn("item:" .. itemID)
    if type(stats) == "table" and next(stats) then
        itemStats[itemID] = stats
        return stats
    end
    -- geladenes Item ohne Werte (Trank, Barren …): es hat den Wert nicht, ist aber nicht unbekannt
    if C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(itemID) == true then
        itemStats[itemID] = {}
        return itemStats[itemID]
    end
    -- Item (noch) nicht im Cache: einmal nachladen lassen, dann später erneut fragen
    local now = GetTime and GetTime() or 0
    if not asked[itemID] or now - asked[itemID] > 20 then
        asked[itemID] = now
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    end
    return nil
end

local function KeyMatches(statKey, parts)
    for _, p in ipairs(parts) do if statKey:find(p, 1, true) then return true end end
    return false
end

---------------------------------------------------------------------
-- Essen, Elixiere … haben keine Item-Werte: der Wert steht in der „Benutzen:“-Zeile
---------------------------------------------------------------------
local function IsConsumable(itemID)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not fn then return false end
    local _, _, _, _, _, classID = fn(itemID)
    return classID == 0
end

local function TextHas(text, key)
    -- ganze Wörter (Umlaute gehören zum Wort)
    for word in text:gmatch("[%a\128-\255]+") do
        if #word >= 4 and S.Query(word) == key then return true end
    end
    return text:find("attack power", 1, true) ~= nil and key == "ap"
        or text:find("spell power", 1, true) ~= nil and key == "sp"
        or key == "crit" and (text:find("kritisch", 1, true) ~= nil or text:find("critical", 1, true) ~= nil)
end

local function UseHas(itemID, key)
    local lines = ns.Buffs and ns.Buffs.ItemTooltipLines and ns.Buffs.ItemTooltipLines(itemID)
    if type(lines) ~= "table" or #lines == 0 then return nil end   -- noch nicht geladen
    for _, line in ipairs(lines) do
        local t = type(line) == "string" and Norm((line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) or ""
        if t:find("^benutzen:") or t:find("^use:") then return TextHas(t, key) end
    end
    -- keine „Benutzen:“-Zeile: hat das Item einen Effekt, ist sie nur noch nicht da
    local spell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if spell and spell(itemID) then return nil end
    return false
end

-- Hat das Item den Wert? true / false, nil = unbekannt (Item nicht geladen)
function S.ItemHas(itemID, key)
    local def = STATS[key]
    if def and IsConsumable(itemID) then return UseHas(itemID, key) end
    local stats = def and GetStats(itemID)
    if not stats then return nil end
    for statKey, v in pairs(stats) do
        if type(statKey) == "string" and (tonumber(v) or 0) > 0 and KeyMatches(statKey, def[2]) then return true end
    end
    return false
end

---------------------------------------------------------------------
-- Verzauberungen haben kein Ergebnis-Item: hier sagt der Rezeptname den Wert („… - Stärke“)
---------------------------------------------------------------------
local function EnchantHas(recipeID, key)
    local name = ns.Crafts and ns.Crafts.RecipeName and ns.Crafts.RecipeName(recipeID)
    if not name then return nil end
    local t = Norm(name)
    if not (t:find("verzaubern", 1, true) or t:find("^enchant ")) then return nil end
    local suffix = t:gsub("–", "-"):match(".* %- (.+)$")
    if not suffix then return nil end
    if S.Query(suffix) == key then return true end
    for word in suffix:gmatch("%S+") do
        if #word >= 4 and S.Query(word) == key then return true end
    end
    return false
end

-- Hat das Ergebnis des Rezepts den Wert? true / false / nil (unbekannt), dazu itemID
function S.RecipeHas(recipeID, key)
    local Craft = ns.Craft
    if not (Craft and Craft.OutputItem) then return nil end
    local now = GetTime and GetTime() or 0
    if noOutput[recipeID] and now < noOutput[recipeID] then return EnchantHas(recipeID, key) end
    local ok, out = pcall(Craft.OutputItem, recipeID)
    if not ok or not out then
        noOutput[recipeID] = now + 30
        return EnchantHas(recipeID, key)
    end
    return S.ItemHas(out, key), out
end

-- Für Tests
function S.Reset() itemStats, asked, noOutput = {}, {}, {} end
