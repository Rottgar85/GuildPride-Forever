-- GuildPride: Reiter „Dungeons“. Alle Dungeons und Raids mit ihren Bossen und deren Loot
-- (Daten: GuildPrideDungeonData.lua) und mit der Dungeon-Karte. Bist du in einer Instanz, geht
-- die Karte genau dieser Instanz von selbst auf (abschaltbar: dungeonMapAuto), und der Reiter
-- zeigt zuerst diese Instanz.
--   /gp dungeons             Reiter öffnen
--   /gp dungeonkarte [id]    Karte der aktuellen Instanz; "id" zeigt die Karten-ID (zum Eintragen)
local ADDON, ns = ...
local L = ns.L
local Inst = ns.Instances

local D = {}
ns.Dungeons = D

local function Key(inst) return (inst.kind == "raid" and "r:" or "") .. inst.key end
D.Key = Key

local function Find(key)
    if type(key) ~= "string" then return nil end
    local raid = key:match("^r:(.+)$")
    if raid then return Inst.Find("raid", raid) end
    return Inst.Find("dungeon", key)
end
D.Find = Find

-- Alle Instanzen: Dungeons nach Stufe (Reihenfolge der Liste), danach die Raids
function D.All()
    local out = {}
    for _, kind in ipairs({ "dungeon", "raid" }) do
        for _, x in ipairs(Inst.list[kind]) do out[#out + 1] = x end
    end
    return out
end

-- Daten zu einer Instanz (nie nil): { map = n, bosses = { … } }
function D.Data(key)
    local e = ns.DungeonData and ns.DungeonData[key]
    return type(e) == "table" and e or {}
end
function D.Bosses(key)
    local list = D.Data(key).bosses
    return type(list) == "table" and list or {}
end
function D.BossName(boss)
    if not ns.IS_GERMAN then return boss.name or boss.de or "?" end
    return boss.de or boss.name or "?"
end

-- Instanz, in der du gerade bist (Schlüssel) oder nil
function D.Here()
    if not (IsInInstance and GetInstanceInfo) then return nil end
    local inInst = IsInInstance()
    if not inInst then return nil end
    local name, kind = GetInstanceInfo()
    if issecretvalue and (issecretvalue(name) or issecretvalue(kind)) then return nil end
    if kind ~= "party" and kind ~= "raid" then return nil end
    local inst = Inst.ByZone(name)
    return inst and Key(inst) or nil
end

---------------------------------------------------------------------
-- Karte
---------------------------------------------------------------------
local function Learned()
    if type(GuildPrideDB) ~= "table" then return {} end
    GuildPrideDB.dungeonMaps = type(GuildPrideDB.dungeonMaps) == "table" and GuildPrideDB.dungeonMaps or {}
    return GuildPrideDB.dungeonMaps
end

local function PlayerMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and type(id) == "number" and id > 0 then return id end
end
D.PlayerMap = PlayerMap

-- Karten-ID: aus den Daten, sonst bei einem früheren Besuch gemerkt, sonst (nur in der Instanz) die aktuelle
function D.MapID(key)
    local id = D.Data(key).map or Learned()[key]
    if id then return id end
    if key and D.Here() == key then return PlayerMap() end
end

-- In der Instanz die Karte merken, damit der Knopf später auch von draußen geht
local function Learn()
    local key = D.Here()
    if not key or D.Data(key).map then return end
    local id = PlayerMap()
    if id and not Learned()[key] then Learned()[key] = id end
end

-- Weltkarte öffnen und auf die Karte der Instanz stellen
function D.OpenMap(key)
    local id = D.MapID(key)
    if not id then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    if not WorldMapFrame then return false end
    if not WorldMapFrame:IsShown() then
        if OpenWorldMap then pcall(OpenWorldMap, id)
        elseif ToggleWorldMap then ToggleWorldMap() end
    end
    if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, id) end
    return true
end

local function AutoOn() return type(GuildPrideDB) == "table" and GuildPrideDB.dungeonMapAuto ~= false end

-- Beim Betreten einer Instanz einmal die Karte öffnen; beim Verlassen wieder scharf machen
local opened
local function OnZone()
    local key = D.Here()
    if not key then opened = nil; return end
    Learn()
    if opened == key or not AutoOn() then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if D.OpenMap(key) then opened = key end
    if D.Refresh then D.Refresh(key) end
end
D.OnZone = OnZone

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function() C_Timer.After(2, function() ns.Try(OnZone) end) end)

ns.Command({ "dungeonkarte", "dungeonmap", "dkarte" }, function(arg)
    if strtrim(arg or ""):lower() == "id" then
        local key, id = D.Here(), PlayerMap()
        ns.Print(("Dungeon: %s · Karten-ID: %s"):format(tostring(key or "–"), tostring(id or "–")))
        return
    end
    local key = D.Here()
    if not key then ns.Print(L["Du bist in keinem Dungeon oder Raid."]); return end
    if not D.OpenMap(key) then ns.Print(L["Für diese Instanz ist noch keine Karte bekannt."]) end
end)

---------------------------------------------------------------------
-- Seite
---------------------------------------------------------------------
if not ns.AddTab then return end
local page = ns.AddTab(L["Dungeons"], 56)
ns.DungeonsPage = page

local LIST_W, ROW = 214, 22
local selected

local leftHolder = CreateFrame("Frame", nil, page)
leftHolder:SetPoint("TOPLEFT", 0, 0); leftHolder:SetPoint("BOTTOMLEFT")
leftHolder:SetWidth(LIST_W + 26)
local list = ns.CreateList(leftHolder, ROW, LIST_W)

local rightHolder = CreateFrame("Frame", nil, page)
rightHolder:SetPoint("TOPLEFT", LIST_W + 40, 0); rightHolder:SetPoint("BOTTOMRIGHT")

local title = rightHolder:CreateFontString(nil, "OVERLAY", "GPFont_Large")
title:SetPoint("TOPLEFT", 4, -4); title:SetJustifyH("LEFT"); title:SetWordWrap(false)
if ns.Paint then ns.Paint(title, "heading") end
local sub = rightHolder:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
sub:SetPoint("TOPLEFT", 4, -28); sub:SetJustifyH("LEFT")

local mapBtn = CreateFrame("Button", nil, rightHolder, "UIPanelButtonTemplate")
mapBtn:SetSize(120, 22); mapBtn:SetPoint("TOPRIGHT", -4, -4)
mapBtn:SetText(L["Dungeon-Karte"])
if ns.SkinButton then ns.Try(ns.SkinButton, mapBtn) end
title:SetPoint("RIGHT", mapBtn, "LEFT", -8, 0)
mapBtn:SetScript("OnClick", function()
    if not selected then return end
    if not D.OpenMap(selected) then ns.Print(L["Für diese Instanz ist noch keine Karte bekannt."]) end
end)
mapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    if D.MapID(selected) then GameTooltip:SetText(L["Öffnet die Weltkarte dieser Instanz"], 1, 1, 1)
    else
        GameTooltip:SetText(L["Karte noch unbekannt"], 1, 0.5, 0.3)
        GameTooltip:AddLine(L["Sie wird beim ersten Besuch gemerkt."], 0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
end)
mapBtn:SetScript("OnLeave", GameTooltip_Hide)

local empty = rightHolder:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
empty:SetPoint("TOP", 0, -90); empty:SetWidth(380)
empty:SetText(L["Noch keine Daten zu Bossen und Loot dieser Instanz."])

local bossHolder = CreateFrame("Frame", nil, rightHolder)
bossHolder:SetPoint("TOPLEFT", 0, -52); bossHolder:SetPoint("BOTTOMRIGHT")
local bossList = ns.CreateList(bossHolder, 22, 400)

-- Zeilen der rechten Seite: Boss-Überschriften und Loot
local function Lines(key)
    local out = {}
    for _, boss in ipairs(D.Bosses(key)) do
        out[#out + 1] = { boss = boss }
        if boss.note and boss.note ~= "" then out[#out + 1] = { note = boss.note } end
        for _, id in ipairs(type(boss.loot) == "table" and boss.loot or {}) do out[#out + 1] = { item = id } end
    end
    return out
end

local function ItemText(id)
    local name, link, _, _, _, _, _, _, _, icon = ns.ItemInfo(id)
    -- Das Symbol gibt es sofort, auch wenn der Name noch lädt (in Forever nur über C_Item)
    if not icon and C_Item and C_Item.GetItemInfoInstant then icon = select(5, C_Item.GetItemInfoInstant(id)) end
    if C_Item and C_Item.RequestLoadItemDataByID and not name then pcall(C_Item.RequestLoadItemDataByID, id) end
    return link or ("|cff999999" .. (L["Item %d"]):format(id) .. "|r"), link, icon
end

local function SetIcon(row, icon)
    if not row.icon then
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", 22, 0)
    end
    row.icon:SetShown(icon ~= nil)
    if icon then row.icon:SetTexture(icon); row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
end

local function FillDetail(key)
    local inst = Find(key)
    if not inst then return end
    title:SetText(inst.name)
    local here = D.Here() == key
    sub:SetText(("%s · %s %s · %s"):format(inst.kind == "raid" and L["Raid"] or L["Dungeon"],
        L["Stufe"], tostring(inst.level or "?"), (L["%d Spieler"]):format(inst.size or 5))
        .. (here and ("  |cff40ff40" .. L["– du bist hier"] .. "|r") or ""))
    local lines = Lines(key)
    empty:SetShown(#lines == 0)
    for i, ln in ipairs(lines) do
        local row = bossList:GetRow(i)
        row:EnableMouse(true)
        row.left:ClearAllPoints(); row.left:SetPoint("LEFT", 8, 0); row.left:SetJustifyH("LEFT")
        row.mid:SetText(""); row.right:SetText("")
        row:SetScript("OnEnter", nil); row:SetScript("OnLeave", nil); row:SetScript("OnMouseUp", nil)
        if ln.boss then
            SetIcon(row, nil)
            row.left:SetText("|cffffd100" .. D.BossName(ln.boss) .. "|r")
            row.right:SetText(("%d"):format(type(ln.boss.loot) == "table" and #ln.boss.loot or 0) .. " " .. L["Beute"])
        elseif ln.note then
            SetIcon(row, nil)
            row.left:SetText("|cffaaaaaa" .. ln.note .. "|r")
        else
            local text, link, icon = ItemText(ln.item)
            SetIcon(row, icon)
            row.left:ClearAllPoints(); row.left:SetPoint("LEFT", 46, 0)
            row.left:SetText(text)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. ln.item)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", GameTooltip_Hide)
            row:SetScript("OnMouseUp", function()
                if link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            end)
        end
    end
    bossList:Finish(#lines)
end

local function Select(key)
    selected = key
    page:Refresh()
end

function page:Refresh()
    local all = D.All()
    local here = D.Here()
    if not selected or not Find(selected) then selected = here or Key(all[1]) end
    for i, inst in ipairs(all) do
        local k = Key(inst)
        local row = list:GetRow(i)
        local hasData = #D.Bosses(k) > 0
        row.left:SetText((k == selected and "|cffffd100" or (hasData and "" or "|cff999999")) .. inst.name .. "|r")
        row.left:SetWidth(LIST_W - 70); row.left:SetJustifyH("LEFT"); row.left:SetWordWrap(false)
        row.mid:SetText("")
        row.right:SetText(k == here and ("|cff40ff40" .. L["hier"] .. "|r") or ("|cff999999" .. tostring(inst.level or "") .. "|r"))
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function() Select(k) end)
    end
    list:Finish(#all)
    FillDetail(selected)
end

-- Beim Öffnen die Instanz zeigen, in der du bist
local explicit
page:SetScript("OnShow", function()
    local here = D.Here()
    if here and not explicit then selected = here end
    explicit = nil
end)

-- Von OnZone: wer drin ist, sieht die Seite gleich richtig
function D.Refresh(key)
    if key then selected = key end
    if page:IsVisible() then page:Refresh() end
end

-- Item-Namen kommen oft erst nach dem Laden
local loadEv, pending = CreateFrame("Frame"), false
loadEv:RegisterEvent("GET_ITEM_INFO_RECEIVED")
loadEv:SetScript("OnEvent", function()
    if pending or not page:IsVisible() then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; if page:IsVisible() then page:Refresh() end end)
end)

ns.Command({ "dungeons", "dungeon", "verlies" }, function(arg)
    local want = strtrim(arg or ""):lower()
    if want ~= "" then
        local inst = Inst.ByZone(want)
        if inst then selected = Key(inst); explicit = true end
    end
    if ns.OpenTab then ns.OpenTab(page) end
end)
