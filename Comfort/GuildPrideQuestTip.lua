-- GuildPride: Questfortschritt im Tooltip von Gegnern („Beherrschen der Pantherjagd  3/10“)
-- Nur Ziele vom Typ „töten“: welcher Gegner einen Questgegenstand fallen lässt, verrät das Spiel nicht.
-- Steht der Fortschritt schon im Tooltip (vom Spiel selbst), kommt nichts dazu. Schalter: questTip
local ADDON, ns = ...
local L = ns.L

local T = {}
ns.QuestTip = T

-- „%s getötet: %d/%d“ (Blizzards Text in der Spielsprache) → Suchmuster mit dem Namen als Treffer
function T.Pattern(fmt)
    if type(fmt) ~= "string" or not fmt:find("%%[%d$]*s") then return nil end
    local s = fmt:gsub("%%%d%$", "%%"):gsub("%%s", "\1"):gsub("%%d", "\2")
    s = s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    return "^" .. s:gsub("\1", "(.+)"):gsub("\2", "%%d+") .. "$"
end

-- Ziel → Name des Gegners, oder nil und der Text ohne Zähler (dann zählt der Anfang des Textes)
function T.Name(text, pattern)
    local name = pattern and text:match(pattern)
    if name then return name end
    return nil, (text:gsub("^%d+/%d+%s+", ""):gsub("%s*:?%s*%d+/%d+$", ""))
end

-- quests = { { title, objectives = { { text, type, finished, numFulfilled, numRequired } } } }
-- → { names = { [Gegner] = { Einträge } }, loose = { { text, Eintrag } } }
function T.Index(quests, pattern)
    local out = { names = {}, loose = {} }
    for _, q in ipairs(quests) do
        for _, o in ipairs(q.objectives) do
            if type(o) == "table" and not ns.IsSecret(o.text) and type(o.text) == "string" and o.text ~= ""
               and not o.finished and (o.type == nil or o.type == "monster") then
                local have, need = tonumber(o.numFulfilled), tonumber(o.numRequired)
                if not (have and need) then
                    local a, b = o.text:match("(%d+)/(%d+)")
                    have, need = tonumber(a), tonumber(b)
                end
                if have and need and need > 0 then
                    local e = { title = q.title, text = o.text, have = have, need = need }
                    local name, rest = T.Name(o.text, pattern)
                    if name then
                        out.names[name] = out.names[name] or {}
                        table.insert(out.names[name], e)
                    elseif rest ~= "" then out.loose[#out.loose + 1] = { rest, e } end
                end
            end
        end
    end
    return out
end

function T.Find(index, name)
    local out = {}
    for _, e in ipairs(index.names[name] or {}) do out[#out + 1] = e end
    for _, l in ipairs(index.loose) do
        if l[1] == name or l[1]:sub(1, #name + 1) == name .. " " then out[#out + 1] = l[2] end
    end
    return out
end

---------------------------------------------------------------------
-- Spiel
---------------------------------------------------------------------
local index   -- nil = Questlog hat sich geändert, beim nächsten Tooltip neu lesen
local function Read()
    local C, quests = C_QuestLog, {}
    if not (C and C.GetNumQuestLogEntries and C.GetInfo and C.GetQuestObjectives) then return quests end
    for i = 1, C.GetNumQuestLogEntries() or 0 do
        local q = C.GetInfo(i)
        if type(q) == "table" and not q.isHeader and q.questID and not ns.IsSecret(q.title) then
            quests[#quests + 1] = { title = q.title or "?", objectives = C.GetQuestObjectives(q.questID) or {} }
        end
    end
    return quests
end
function T.Forget() index = nil end

-- Steht der Text schon im Tooltip? Geschützte Zeile: nicht zu beurteilen, also wie ja
local function Shown(tip, text)
    local name = tip:GetName()
    for i = 2, name and tip:NumLines() or 0 do
        local fs = _G[name .. "TextLeft" .. i]
        local line = fs and fs:GetText()
        if ns.IsSecret(line) then return true end
        if type(line) == "string" and line:find(text, 1, true) then return true end
    end
    return false
end

function T.Draw(tip, name)
    index = index or T.Index(Read(), T.Pattern(QUEST_MONSTERS_KILLED))
    for _, e in ipairs(T.Find(index, name)) do
        if not Shown(tip, e.text) then
            tip:AddDoubleLine(e.title, ("%d/%d"):format(e.have, e.need), 1, 0.82, 0, 1, 1, 1)
        end
    end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip)
        if tip ~= GameTooltip or type(GuildPrideDB) ~= "table" or GuildPrideDB.questTip == false then return end
        if ns.TierAllows and not ns.TierAllows("solo") then return end
        -- in Instanzen ist die Einheit geschützt: schon die Abfrage damit wirft einen Fehler
        local ok, _, unit = pcall(tip.GetUnit, tip)
        if not ok or ns.IsSecret(unit) or not unit then return end
        local okP, player = pcall(UnitIsPlayer, unit)
        if not okP or ns.IsSecret(player) or player then return end
        local name = UnitName(unit)
        if ns.IsSecret(name) or type(name) ~= "string" or name == "" then return end
        ns.Try(T.Draw, tip, name)
    end)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED")
ev:SetScript("OnEvent", T.Forget)
