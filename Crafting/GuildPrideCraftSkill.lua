-- GuildPride Handwerk: Skill-Stufen der Rezepte
--   Ab welcher Fertigkeit man ein Rezept lernt und wann es orange, gelb, grün und grau ist.
--   Daten: Crafting/GuildPrideCraftSkillData.lua (Wowhead Forever).
--   Angezeigt im Tooltip jedes Rezepts (Zauber und Chat-Links), im Tooltip von Bauplänen und in den
--   Listen: Rezepte eines Mitglieds, Rezept-Lücken, Guide-Schritte, Rezeptkarte, Tracker, Dungeon-Beute.
-- Schalter: craftTips (wie die übrigen Handwerk-Tooltips)
local ADDON, ns = ...
local L = ns.L

local K = {}
ns.RecipeSkill = K

local function Data()
    local d = ns.RecipeSkillData
    return type(d) == "table" and d or { spells = {}, items = {} }
end

local COLORS = { "ff8040", "ffff00", "40c040", "808080" }   -- orange, gelb, grün, grau

local function Entry(id)
    id = tonumber(id)
    local s = id and Data().spells[id]
    return type(s) == "table" and s or nil
end

-- Fertigkeit, ab der man das Rezept lernt (nil = unbekannt)
function K.Learn(id)
    local s = Entry(id)
    return s and s[1] or nil
end

-- Verlangte Fertigkeit eines Rezept-Gegenstands (Bauplan, Muster …)
function K.Item(id)
    id = tonumber(id)
    local n = id and Data().items[id]
    return type(n) == "number" and n or nil
end

-- „300 325 337 350“ in den Farben; Farben, die es nicht gibt (0), fallen weg
function K.Colors(id)
    local s = Entry(id)
    if not s then return nil end
    local parts = {}
    for i = 1, 4 do
        local v = s[i + 1]
        if v and v > 0 then parts[#parts + 1] = "|cff" .. COLORS[i] .. v .. "|r" end
    end
    return #parts > 0 and table.concat(parts, " ") or nil
end

-- Ganze Zeile für Tooltips: „Fertigkeit 300:  300 325 337 350“
function K.Line(id)
    local learn = K.Learn(id)
    if not learn then return nil end
    local c = K.Colors(id)
    return (L["Fertigkeit %d:"]):format(learn) .. (c and ("  " .. c) or "")
end

-- Kurze Marke hinter einem Namen in Listen: „ (300)“
function K.Tag(spellID, itemID)
    local n = (spellID and K.Learn(spellID)) or (itemID and K.Item(itemID))
    return n and (" |cff888888(" .. n .. ")|r") or ""
end

local function Opt() return not (type(GuildPrideDB) == "table" and GuildPrideDB.craftTips == false) end

-- Zeile an einen Tooltip hängen, je Rezept nur einmal (Hooks können doppelt feuern)
function K.AddToTooltip(tip, id)
    if not (tip and tip.AddLine) or ns.IsSecret(id) or not Opt() then return end
    id = tonumber(id)
    if not id or rawget(tip, "gpSkillID") == id then return end
    local line = K.Line(id)
    if not line then return end
    tip.gpSkillID = id
    tip:AddLine(line, 1, 0.82, 0)
    if tip.Show then tip:Show() end
end

---------------------------------------------------------------------
-- Tooltips des Spiels: Rezept-Zauber und Rezept-Links (enchant:/spell:)
---------------------------------------------------------------------
local hooked = {}
local function Hook(tip)
    if not tip or hooked[tip] or not hooksecurefunc then return end
    hooked[tip] = true
    if tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.gpSkillID = nil end) end
    if tip.SetSpellByID then
        hooksecurefunc(tip, "SetSpellByID", function(self, id) K.AddToTooltip(self, id) end)
    end
    if tip.SetHyperlink then
        hooksecurefunc(tip, "SetHyperlink", function(self, link)
            if type(link) ~= "string" or ns.IsSecret(link) then return end
            local id = link:match("^enchant:(%d+)") or link:match("^spell:(%d+)")
                or link:match("|Henchant:(%d+)") or link:match("|Hspell:(%d+)")
            if id then K.AddToTooltip(self, id) end
        end)
    end
end
Hook(GameTooltip)
Hook(ItemRefTooltip)
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
    and Enum.TooltipDataType.Spell then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tip, data)
        if type(data) == "table" and not ns.IsSecret(data.id) then K.AddToTooltip(tip, data.id) end
    end)
end
