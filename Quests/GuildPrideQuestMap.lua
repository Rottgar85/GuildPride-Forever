-- GuildPride: Questgeber auf der Weltkarte und Gebietskarte (wie Questie)
-- Gelbes Ausrufezeichen = hier gibt es Quests, die du annehmen kannst. Tooltip: Quests des Gebers.
-- Daten und Auswahl: B.MapGivers (GuildPrideQuestBook.lua). Schalter: Kartenfilter oder /gp questkarte.
local _, ns = ...
local L = ns.L
local B = ns.QuestBook

local ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local MAX_LINES = 14

local function Color(q, level)
    -- rot: noch zu hoch, grau: weit darunter, sonst gelb
    local lvl, req = q and q[2] or 0, q and q[3] or 0
    if req > level then return 1, 0.38, 0.38 end
    if lvl > 0 and lvl < level - 8 then return 0.55, 0.55, 0.55 end
    return 1, 0.82, 0
end

local function Enter(pin)
    local g = pin.info and pin.info.giver
    if not g then return end
    local me = B.Me()
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:AddLine(g.name, 1, 1, 1)
    GameTooltip:AddLine(L["Quests zum Annehmen:"], 0.7, 0.7, 0.7)
    for i, id in ipairs(g.quests) do
        if i > MAX_LINES then
            GameTooltip:AddLine((L["… und %d weitere"]):format(#g.quests - MAX_LINES), 0.6, 0.6, 0.6)
            break
        end
        local q = ns.QuestData and ns.QuestData.q[id]
        local r, gr, b = Color(q, me.level or 1)
        GameTooltip:AddLine(("[%d] %s%s%s"):format(q and q[2] or 0, B.Name(id), B.DungeonTag(id), q and q.fv and "  |cff33ccff[F]|r" or ""), r, gr, b)
    end
    GameTooltip:Show()
end

local function Pins(mapID)
    if not B.MapPinsOn() then return {} end
    if ns.TierAllows and not ns.TierAllows("solo") then return {} end
    local list = {}
    for _, g in ipairs(B.MapGivers(mapID)) do
        list[#list + 1] = { x = g.x, y = g.y, tex = ICON, size = 16, ring = false, giver = g, enter = Enter }
    end
    return list
end
if ns.AddMapSource then ns.AddMapSource(Pins) end

-- Eintrag im Kartenfilter (Lupe oben rechts auf der Weltkarte)
local hooked = false
local function Hook()
    if hooked or not (Menu and Menu.ModifyMenu) then return end
    hooked = true
    Menu.ModifyMenu("MENU_WORLD_MAP_TRACKING", function(_, root)
        if ns.TierAllows and not ns.TierAllows("solo") then return end
        root:CreateDivider()
        root:CreateCheckbox(L["Questgeber (GuildPride)"], function() return B.MapPinsOn() end, function()
            B.SetMapPins(not B.MapPinsOn())
            if ns.RefreshMapPins then ns.RefreshMapPins(true) end
        end)
    end)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then Hook() return end
    if ns.RefreshMapPins then ns.Debounce("questmap", 1, function() ns.RefreshMapPins(true) end) end
end)

if ns.Command then ns.Command({ "questkarte", "qk" }, function()
    B.SetMapPins(not B.MapPinsOn())
    if ns.RefreshMapPins then ns.RefreshMapPins(true) end
    ns.Print(B.MapPinsOn() and L["Questgeber auf der Karte: |cff40ff40an|r"] or L["Questgeber auf der Karte: |cffff6060aus|r"])
end) end
