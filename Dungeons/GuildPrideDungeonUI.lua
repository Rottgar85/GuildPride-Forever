-- GuildPride: Reiter „Dungeons“ (Bosse, Beute, Karte) und das Kartenfenster für unterwegs (/gp dkarte)
local _, ns = ...
local L = ns.L
local D = ns.Dungeons
if not (ns.AddTab and D) then return end

local function Text(parent, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GPFont_TextSmall")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Button(parent, label, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(label)
    if ns.SkinButton then ns.SkinButton(b) end
    b:SetScript("OnClick", fn)
    return b
end

local function Back(frame, alpha)
    local t = frame:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    if ns.DarkBg then ns.DarkBg(t, alpha or 0.45) else t:SetColorTexture(0, 0, 0, alpha or 0.45) end
end

-- Liste mit Mausrad: paint(zeile, eintrag) füllt, click(eintrag) reagiert
local function List(parent, width, count, height, paint, click)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(width, count * height)
    Back(box)
    ns.Edge(box, "edge", 0.6)
    box.rows, box.items, box.offset = {}, {}, 0
    for i = 1, count do
        local r = CreateFrame("Button", nil, box)
        r:SetSize(width, height)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * height)
        r.mark = r:CreateTexture(nil, "BORDER")
        r.mark:SetAllPoints()
        if ns.Paint then ns.Paint(r.mark, "glow", 0.18) else r.mark:SetColorTexture(1, 0.8, 0.4, 0.18) end
        r.mark:Hide()
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if ns.Paint then ns.Paint(hl, "glow", 0.10) else hl:SetColorTexture(1, 0.8, 0.4, 0.1) end
        r.text = Text(r)
        r.text:SetPoint("LEFT", 6, 0)
        r.text:SetPoint("RIGHT", -4, 0)
        r:SetScript("OnClick", function(self) if self.item and click then click(self.item) end end)
        box.rows[i] = r
    end
    function box:Paint()
        self.offset = math.max(0, math.min(self.offset, #self.items - count))
        for i = 1, count do
            local r, item = self.rows[i], self.items[i + self.offset]
            r.item = item
            r:SetShown(item ~= nil)
            if item then paint(r, item) end
        end
    end
    function box:Set(items, keepPlace)
        self.items = items
        if not keepPlace then self.offset = 0 end
        self:Paint()
    end
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta * 3
        self:Paint()
    end)
    return box
end

local function Menu(owner, options)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        for _, o in ipairs(options) do root:CreateButton(o[1], o[2]) end
    end)
end

---------------------------------------------------------------------
-- Karte mit Ebenen-Knöpfen und Flügel-Wahl (im Reiter und im Fenster)
---------------------------------------------------------------------
-- chosen(d): ein anderer Flügel derselben Instanz wurde gewählt
local function MapView(parent, chosen)
    local view = CreateFrame("Frame", nil, parent)
    local holder = CreateFrame("Frame", nil, view)
    holder:SetPoint("TOPLEFT", 0, -26)
    Back(holder, 0.6)
    local textures, buttons = {}, {}
    local caption = Text(view, "GPFont_MutedSmall")
    local wing = Button(view, L["Flügel wählen"], 110, function(self)
        local options = {}
        for _, d in ipairs(D.Wings(view.dungeon)) do
            options[#options + 1] = { D.Name(d), function()
                D.SetWing(d)
                chosen(d)
            end }
        end
        Menu(self, options)
    end)
    wing:SetPoint("TOPRIGHT", 0, 0)

    function view:Resize(width)
        self.mapW, self.mapH = width, width * 2 / 3
        self:SetSize(width, self.mapH + 26)
        holder:SetSize(width, self.mapH)
    end

    function view:Load(d, floor)
        self.dungeon = d
        local floors = d.floors
        self.floor = math.max(1, math.min(floor or 1, #floors))
        for i = 1, math.max(#floors, #buttons) do
            local b = buttons[i]
            if not b then
                b = Button(view, tostring(i), 26, function() view:Load(view.dungeon, i) end)
                b:SetPoint("TOPLEFT", (i - 1) * 28, 0)
                buttons[i] = b
            end
            b:SetShown(#floors > 1 and i <= #floors)
            b:SetAlpha(i == self.floor and 1 or 0.55)
        end
        D.Draw(holder, textures, floors[self.floor], self.mapW, self.mapH)
        wing:SetShown(#D.Wings(d) > 1)
        caption:ClearAllPoints()
        caption:SetPoint("TOPLEFT", #floors * 28 + 6, -5)
        caption:SetText(#floors > 1 and (L["Ebene %d"]):format(self.floor) or "")
        if ns.DungeonPos then
            ns.DungeonPos.Paint(self)
            ns.DungeonPos.Wake()
        end
    end
    view.holder = holder
    if ns.DungeonPos then ns.DungeonPos.Attach(view) end
    return view
end

---------------------------------------------------------------------
-- Kartenfenster
---------------------------------------------------------------------
local win

local function BuildWindow()
    win = CreateFrame("Frame", "GuildPrideDungeonMap", UIParent, "BackdropTemplate")
    win:SetFrameStrata("MEDIUM")
    win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint()
        GuildPrideDB.dungeonMapPos = { point, x, y }
    end)
    if ns.SkinDialog then ns.SkinDialog(win) end
    local pos = type(GuildPrideDB) == "table" and GuildPrideDB.dungeonMapPos
    if type(pos) == "table" then win:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
    else win:SetPoint("RIGHT", -40, 80) end
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    if ns.SkinClose then ns.SkinClose(close) end
    close:SetScript("OnClick", function() win:Hide() end)
    win.title = Text(win, "GPFont_TextBold")
    win.title:SetPoint("TOPLEFT", 14, -12)
    win.title:SetPoint("RIGHT", -40, 0)
    if ns.Paint then ns.Paint(win.title, "heading") end
    ns.Kit.Band(win, 26)
    win.map = MapView(win, function(d) D.ShowMap(d) end)
    win.map:SetPoint("TOPLEFT", 12, -34)
    win.size = Button(win, "", 90, function()
        GuildPrideDB.dungeonMapBig = not GuildPrideDB.dungeonMapBig or nil
        win:Apply()
    end)
    win.size:SetPoint("BOTTOMRIGHT", -12, 10)
    win.loot = Button(win, L["Bosse & Beute"], 120, function() D.Open(win.map.dungeon.key) end)
    win.loot:SetPoint("BOTTOMLEFT", 12, 10)
    function win:Apply()
        local big = type(GuildPrideDB) == "table" and GuildPrideDB.dungeonMapBig
        local width = big and 660 or 390
        self.map:Resize(width)
        self:SetSize(width + 24, self.map.mapH + 26 + 76)
        self.size:SetText(big and L["Kleiner"] or L["Größer"])
        if self.map.dungeon then self.map:Load(self.map.dungeon, self.map.floor) end
    end
    win:SetScript("OnShow", function() D.mapOpen = true end)
    win:SetScript("OnHide", function() D.mapOpen = false end)
    win:Hide()
end

function D.ShowMap(d, floor)
    if not win then BuildWindow() end
    win.map.dungeon, win.map.floor = d, floor or 1
    win.title:SetText(D.Name(d))
    win:Apply()
    win:Show()
    D.mapOpen = true
end

function D.HideMap()
    if win then win:Hide() end
    D.mapOpen = false
end

---------------------------------------------------------------------
-- Reiter „Dungeons“
---------------------------------------------------------------------
local page = ns.AddTab(L["Dungeons"], 56)
local selected, entry, view = nil, nil, "loot"
-- Filter: Klasse (Kürzel wie "MAGE") und Platz; only = nur Treffer aus diesem Dungeon
local filterClass, filterSlot, only
-- upgrades = Ansicht „Upgrades für dich“ (Dungeons/GuildPrideUpgrades.lua), erste Zeile der Dungeonliste
local upgrades = false
local UPGRADE_ROW = { upgrades = true }
local function Upg() local U = ns.Upgrades; return U and U.Wanted() and U or nil end
-- Knopf „Reisezeit dorthin“: Rechner an, Stufe passt, Eingang belegt
local function TravelOK(d)
    local T = ns.Travel
    if not (d and T and T.Wanted and T.HasEntrance and T.OpenToDungeon) then return false end
    return T.Wanted() and T.HasEntrance(d.key) and (not ns.TierAllows or ns.TierAllows("solo"))
end
local hitList
local lastHere
local dungeonList, bossList, lootList, mapView

local title = Text(page, "GPFont_TextBold")
title:SetPoint("TOPLEFT", 208, -4)
title:SetWidth(218)   -- rechts daneben stehen die Knöpfe Quests, Beute, Karte
if ns.Paint then ns.Paint(title, "heading") end
local sub = Text(page, "GPFont_MutedSmall")
sub:SetPoint("TOPLEFT", 208, -22)

-- Name, Link, Qualität und Symbol; fehlt noch etwas, beim Spiel anfragen
local function Info(id)
    local name, link, quality, _, _, _, _, _, _, icon = ns.ItemInfo(id)
    if type(name) ~= "string" then
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        return { id = id, quality = -1 }
    end
    return { id = id, name = name, link = link, quality = tonumber(quality) or -1, icon = icon }
end

local function Colored(item)
    local color = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[item.quality]
    local name = item.name or (L["Item %d (lädt …)"]):format(item.id)
    -- Baupläne und Muster: verlangte Fertigkeit dahinter, z. B. „(225)“
    local tag = ns.RecipeSkill and ns.RecipeSkill.Tag(nil, item.id) or ""
    return (type(color) == "table" and type(color.hex) == "string" and (color.hex .. name .. "|r") or name) .. tag
end

local function ItemTooltip(r, hint)
    r:SetScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.item.id)
        if self.upgradeHint then GameTooltip:AddLine(self.upgradeHint, 0.4, 1, 0.4, true) end
        if hint then GameTooltip:AddLine(hint, 0.6, 0.8, 1) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Beute eines Eintrags als Liste, die seltensten zuerst
local function Items(ids)
    local out = {}
    for i, id in ipairs(ids or {}) do
        local item = Info(id)
        item.order = i
        out[#out + 1] = item
    end
    table.sort(out, function(a, b)
        if a.quality ~= b.quality then return a.quality > b.quality end
        return a.order < b.order
    end)
    return out
end

local function Entries(d)
    local out = D.Entries(d)
    local U = Upg()
    for i, e in ipairs(out) do
        local color = e.trash and "|cffaaaaaa" or e.rare and "|cff80c0ff"
        e.label = color and (color .. D.EntryName(e) .. "|r") or D.EntryName(e)
        -- Bosse stehen in D.Entries zuerst: Index = Nummer des Bosses
        local n = U and not (e.trash or e.rare) and U.BossCount(d.key, i) or 0
        if n > 0 then e.label = e.label .. " " .. U.ARROW end
    end
    return out
end

local function PaintLoot(keepPlace)
    local items = entry and Items(entry.loot) or {}
    lootList:Set(items, keepPlace)
    page.noLoot:SetShown(view == "loot" and #items == 0)
end

local function SelectEntry(e)
    entry = e
    bossList:Paint()
    PaintLoot()
end

local function Filtering() return filterClass ~= nil or filterSlot ~= nil end

local function ClassName(class)
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE
    local name = names and names[class]
    return type(name) == "string" and name or class
end

local function FilterLabels()
    page.classButton:SetText((L["Klasse: %s"]):format(filterClass and ClassName(filterClass) or L["Alle"]))
    local slot
    for _, s in ipairs(D.SLOTS) do if s.key == filterSlot then slot = D.SlotName(s) end end
    page.slotButton:SetText((L["Slot: %s"]):format(slot or L["Alle"]))
    page.reset:SetShown(Filtering())
end

-- Linke Spalte: ohne Filter alle Dungeons, mit Filter nur die mit Treffern (samt Anzahl)
local function PaintDungeons()
    if not Filtering() then
        local rows = {}
        if Upg() then rows[1] = UPGRADE_ROW else upgrades = false end
        for _, d in ipairs(ns.DungeonData) do rows[#rows + 1] = d end
        dungeonList:Set(rows, true)
        return
    end
    local count, rows = {}, {}
    local all = D.Search(filterClass, filterSlot)
    for _, h in ipairs(all) do
        local key = h.dungeon.key
        if not count[key] then rows[#rows + 1] = h.dungeon; count[key] = 0 end
        count[key] = count[key] + 1
    end
    if only and not count[only] then only = nil end
    table.insert(rows, 1, { all = true, total = #all })
    page.count = count
    dungeonList:Set(rows, true)
end

local function Show()
    if not selected then return end
    FilterLabels()
    local hits = Filtering()
    page.travel:SetShown(not hits and not upgrades and TravelOK(selected))
    hitList:SetShown(hits)
    page.lootTab:SetShown(not hits)
    page.mapTab:SetShown(not hits)
    page.questTab:SetShown(not hits)
    if upgrades and not hits then
        -- „Upgrades für dich“: dieselbe Trefferliste, je Ausrüstungsplatz die besten Boss-Drops
        local U = Upg()
        local res = U and U.Result()
        local found = U and U.Rows(res) or {}
        hitList:Show()
        page.lootTab:Hide(); page.mapTab:Hide(); page.questTab:Hide()
        title:SetText(L["Upgrades für dich"])
        sub:SetText(U and U.Summary(res) or "")
        bossList:Hide(); lootList:Hide(); mapView:Hide(); page.noLoot:Hide()
        page.questList:Hide(); page.noQuests:Hide()
        hitList:Set(found)
        page.noHits:SetText(U and U.EmptyText(res) or L["Nichts Passendes gefunden."])
        page.noHits:SetShown(#found == 0)
        return
    end
    if hits then
        local found = D.Search(filterClass, filterSlot, only)
        title:SetText(only and D.Name(D.Get(only)) or L["Alle Dungeons"])
        sub:SetText((L["%d Treffer · Klick zeigt den Boss"]):format(#found))
        bossList:Hide(); lootList:Hide(); mapView:Hide(); page.noLoot:Hide()
        page.questList:Hide(); page.noQuests:Hide()
        hitList:Set(found)
        page.noHits:SetText(L["Nichts Passendes gefunden."])
        page.noHits:SetShown(#found == 0)
        return
    end
    page.noHits:Hide()
    title:SetText(D.Name(selected))
    sub:SetText((L["Stufe %d–%d · %d Bosse"]):format(selected.min, selected.max, #selected.bosses))
    local loot, quests = view == "loot", view == "quests"
    bossList:SetShown(loot)
    lootList:SetShown(loot)
    mapView:SetShown(view == "map")
    page.questList:SetShown(quests)
    page.lootTab:SetAlpha(loot and 1 or 0.55)
    page.mapTab:SetAlpha(view == "map" and 1 or 0.55)
    page.questTab:SetAlpha(quests and 1 or 0.55)
    page.noQuests:Hide()
    if loot then
        local entries = Entries(selected)
        entry = entries[1]
        bossList:Set(entries)
        PaintLoot()
    elseif quests then
        page.noLoot:Hide()
        page.PaintQuests()
    else
        page.noLoot:Hide()
        mapView:Load(selected, mapView.dungeon == selected and mapView.floor or 1)
    end
end

local function Select(d)
    if Filtering() then
        only = not d.all and d.key or nil
    elseif d.upgrades then
        upgrades = true
    else
        upgrades = false
        selected = d
    end
    dungeonList:Paint()
    Show()
end

local function SetFilter(class, slot)
    filterClass, filterSlot, only = class, slot, nil
    upgrades = false
    dungeonList.offset = 0
    PaintDungeons()
    Show()
end

dungeonList = List(page, 200, 19, 22, function(r, d)
    if d.all then
        r.text:SetText(("%s  |cff888888(%d)|r"):format(L["Alle Dungeons"], d.total))
        r.mark:SetShown(only == nil)
        return
    end
    if d.upgrades then
        local U = Upg()
        local res = U and U.Result()
        local n = res and res.ready ~= false and res.count or nil
        r.text:SetText(((U and U.ARROW or "") .. " " .. L["Upgrades für dich"]) .. (n and (" |cff888888(" .. n .. ")|r") or ""))
        r.mark:SetShown(upgrades)
        return
    end
    local mark = D.Here() == d and "|cff40ff40» |r" or ""
    local count = Filtering() and page.count[d.key]
    r.text:SetText(("%s|cff888888%d|r  %s%s"):format(mark, d.min, D.Name(d), count and (" |cff888888(" .. count .. ")|r") or ""))
    if Filtering() then r.mark:SetShown(d.key == only) else r.mark:SetShown(not upgrades and d == selected) end
end, Select)
dungeonList:SetPoint("TOPLEFT", 0, -28)

page.mapTab = Button(page, L["Karte"], 70, function() view = "map"; Show() end)
page.mapTab:SetPoint("TOPRIGHT", -2, -4)
page.lootTab = Button(page, L["Beute"], 70, function() view = "loot"; Show() end)
page.lootTab:SetPoint("RIGHT", page.mapTab, "LEFT", -4, 0)
page.questTab = Button(page, L["Quests"], 70, function() view = "quests"; Show() end)
page.questTab:SetPoint("RIGHT", page.lootTab, "LEFT", -4, 0)

-- Reisezeit zum Eingang (Travel/GuildPrideTravelTime.lua; Eingänge mit Quellen in Travel/GuildPrideDungeonEntrances.lua)
page.travel = Button(page, L["Reisezeit dorthin"], 130, function()
    if selected and ns.Travel and ns.Travel.OpenToDungeon then ns.Travel.OpenToDungeon(selected.key) end
end)
page.travel:SetHeight(17)
page.travel:SetPoint("TOPRIGHT", -2, -27)
page.travel:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Reisezeit dorthin"], 1, 1, 1)
    GameTooltip:AddLine(L["Schnellster Weg zum Eingang: Flug, Schiff, Ruhestein oder zu Fuß (geschätzt)."], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end)
page.travel:SetScript("OnLeave", function() GameTooltip:Hide() end)
page.travel:Hide()

bossList = List(page, 170, 18, 22, function(r, e)
    r.text:SetText(e.label)
    r.mark:SetShown(e == entry)   -- nicht nach Namen: unbekannte Seltene heißen alle gleich
end, SelectEntry)
bossList:SetPoint("TOPLEFT", 208, -44)

-- Filterknöpfe über der Dungeonliste
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

page.classButton = Button(page, "", 100, function(self)
    local options = { { L["Alle Klassen"], function() SetFilter(nil, filterSlot) end } }
    local _, mine = UnitClass("player")
    if type(mine) == "string" then
        options[#options + 1] = { (L["Meine Klasse (%s)"]):format(ClassName(mine)), function() SetFilter(mine, filterSlot) end }
    end
    for _, class in ipairs(CLASSES) do
        options[#options + 1] = { ClassName(class), function() SetFilter(class, filterSlot) end }
    end
    Menu(self, options)
end)
page.classButton:SetPoint("TOPLEFT", 0, -2)
page.slotButton = Button(page, "", 98, function(self)
    local options = { { L["Alle Slots"], function() SetFilter(filterClass, nil) end } }
    for _, s in ipairs(D.SLOTS) do
        options[#options + 1] = { D.SlotName(s), function() SetFilter(filterClass, s.key) end }
    end
    Menu(self, options)
end)
page.slotButton:SetPoint("LEFT", page.classButton, "RIGHT", 2, 0)
page.reset = Button(page, "X", 24, function() SetFilter(nil, nil) end)
page.reset:SetPoint("TOPRIGHT", -2, -4)

-- Trefferliste: Item, darunter Dungeon und Boss
hitList = List(page, 444, 13, 30, function(r, hit)
    if not r.icon then
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(24, 24)
        r.icon:SetPoint("LEFT", 4, 0)
        r.text:ClearAllPoints()
        r.text:SetPoint("TOPLEFT", 34, -3)
        r.text:SetPoint("RIGHT", -4, 0)
        r.where = Text(r, "GPFont_MutedSmall")
        r.where:SetPoint("BOTTOMLEFT", 34, 3)
        r.where:SetPoint("RIGHT", -4, 0)
        ItemTooltip(r, L["Klick: zum Boss"])
    end
    local item = Info(hit.id)
    hit.link = item.link
    r.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.text:SetText((hit.upgrade and (ns.Upgrades.ARROW .. " ") or "") .. Colored(item))
    local where = ("%s (%d–%d) · %s"):format(D.Name(hit.dungeon), hit.dungeon.min, hit.dungeon.max, D.EntryName(hit.source))
    r.where:SetText(hit.note and ("|cff40ff40" .. hit.note .. "|r · " .. where) or where)
    r.upgradeHint = hit.upgrade and ns.Upgrades.TooltipText(hit.upgrade) or nil
end, function(hit)
    if hit.link and IsModifiedClick and IsModifiedClick() == true then
        HandleModifiedItemClick(hit.link)
        return
    end
    D.GoToHit(hit)
end)
hitList:SetPoint("TOPLEFT", 208, -44)
hitList:Hide()
page.noHits = Text(page, "GPFont_Muted")
page.noHits:SetPoint("TOPLEFT", hitList, "TOPLEFT", 8, -8)
page.noHits:SetWidth(428)
page.noHits:SetWordWrap(true)
page.noHits:SetText(L["Nichts Passendes gefunden."])
page.noHits:Hide()

-- Zu einem Treffer springen: Dungeon wählen, Boss markieren, Beute zeigen
function D.GoToHit(hit)
    if type(hit) ~= "table" or not hit.dungeon then return end
    filterClass, filterSlot, only = nil, nil, nil
    upgrades = false
    selected, view = hit.dungeon, "loot"
    for i, d in ipairs(ns.DungeonData) do if d == selected then dungeonList.offset = i - 2 end end
    PaintDungeons()
    Show()
    local entries = bossList.items
    bossList.offset = hit.entry - 3
    if entries[hit.entry] then SelectEntry(entries[hit.entry]) end
end

lootList = List(page, 270, 18, 22, function(r, item)
    if not r.icon then
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", 4, 0)
        r.text:SetPoint("LEFT", 28, 0)
        ItemTooltip(r)
    end
    r.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local U = Upg()
    local up = U and U.Hit(item.id)
    r.text:SetText((up and (U.ARROW .. " ") or "") .. Colored(item))
    r.upgradeHint = up and U.TooltipText(up) or nil
end, function(item)
    if item.link and HandleModifiedItemClick then HandleModifiedItemClick(item.link) end
end)
lootList:SetPoint("TOPLEFT", bossList, "TOPRIGHT", 4, 0)

page.noLoot = Text(page, "GPFont_Muted")
page.noLoot:SetPoint("TOPLEFT", lootList, "TOPLEFT", 8, -8)
page.noLoot:SetWidth(250)
page.noLoot:SetWordWrap(true)
page.noLoot:SetText(L["Hier ist noch keine Beute bekannt."])
page.noLoot:Hide()

mapView = MapView(page, function(d)
    selected = d
    dungeonList:Paint()
    Show()
end)
mapView:SetPoint("TOPLEFT", 208, -44)
mapView:Resize(444)
mapView:Hide()
page.popout = Button(mapView, L["Als Fenster"], 100, function() D.ShowMap(mapView.dungeon, mapView.floor) end)
page.popout:SetPoint("TOPRIGHT", mapView, "BOTTOMRIGHT", 0, -6)

---------------------------------------------------------------------
-- Quests: je Quest eine Zeile mit Start der Reihe; Klick klappt die Vorquests auf,
-- Klick auf einen Schritt setzt einen Wegpunkt zu seinem Start
---------------------------------------------------------------------
do
    local Q = ns.DungeonQuests
    local open = {}   -- [Quest-ID] = true: Reihe aufgeklappt

    local STATE = { done = "  |cff40ff40" .. L["(erledigt)"] .. "|r", log = "  |cffffd100" .. L["(im Questlog)"] .. "|r" }

    local function Level(q)
        local lvl = q and q[2]
        if not lvl then return "" end
        local c = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
        local hex = type(c) == "table" and c.r and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffffd100"
        return hex .. "[" .. lvl .. "]|r "
    end

    local function Rows()
        local out = {}
        if not (Q and selected) then return out end
        for _, id in ipairs(Q.ForDungeon(selected)) do
            local chain = Q.Chain(id)
            out[#out + 1] = { id = id, chain = chain }
            if open[id] and #chain > 1 then
                for n, step in ipairs(chain) do out[#out + 1] = { step = step, n = n, parent = id } end
            end
        end
        return out
    end

    local function Tooltip(self)
        local it = self.item
        if not (it and Q) then return end
        local id = it.step or it.id
        local q = Q.Get(id)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(Q.Title(id), 1, 0.82, 0)
        if q then
            GameTooltip:AddLine((L["Stufe %d, annehmbar ab %d"]):format(q[2] or 0, q[3] or 1), 1, 1, 1)
        end
        GameTooltip:AddLine((L["Start: %s"]):format(Q.StartText(id)), 0.6, 0.8, 1, true)
        local chain = it.chain or (it.step and Q.Chain(id))
        if chain and #chain > 1 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Vorquest-Reihe"], 1, 0.82, 0)
            for n, step in ipairs(chain) do
                GameTooltip:AddLine(("%d. %s%s"):format(n, Q.Title(step), STATE[Q.State(step)] or ""), 1, 1, 1)
            end
        end
        GameTooltip:AddLine(" ")
        if it.step or #(it.chain or {}) <= 1 then
            GameTooltip:AddLine(L["Klick: Wegpunkt zum Start und Karte öffnen"], 0.6, 0.6, 0.6, true)
        else
            GameTooltip:AddLine(L["Klick: Vorquests auf- und zuklappen · Klick auf einen Schritt: Wegpunkt zu seinem Start"], 0.6, 0.6, 0.6, true)
        end
        GameTooltip:Show()
    end

    page.questList = List(page, 444, 13, 30, function(r, it)
        if not r.where then
            r.text:ClearAllPoints()
            r.text:SetPoint("TOPLEFT", 6, -3)
            r.text:SetPoint("RIGHT", -4, 0)
            r.where = Text(r, "GPFont_MutedSmall")
            r.where:SetPoint("BOTTOMLEFT", 6, 3)
            r.where:SetPoint("RIGHT", -4, 0)
            r:SetScript("OnEnter", Tooltip)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        if it.step then
            r.text:SetPoint("TOPLEFT", 26, -3)
            r.where:SetPoint("BOTTOMLEFT", 26, 3)
            r.text:SetText(("|cff888888%d.|r %s%s%s"):format(it.n, Level(Q.Get(it.step)), Q.Title(it.step), STATE[Q.State(it.step)] or ""))
            r.where:SetText(Q.StartText(it.step))
            r.mark:Hide()
            return
        end
        r.text:SetPoint("TOPLEFT", 6, -3)
        r.where:SetPoint("BOTTOMLEFT", 6, 3)
        local q = Q.Get(it.id)
        local more = #it.chain > 1 and ("  |cff888888" .. (open[it.id] and "–" or "+")
            .. (#it.chain == 2 and L["1 Vorquest"] or (L["%d Vorquests"]):format(#it.chain - 1)) .. "|r") or ""
        r.text:SetText(Level(q) .. Q.Title(it.id) .. (STATE[Q.State(it.id)] or "") .. more)
        local first = it.chain[1]
        r.where:SetText(#it.chain > 1 and (L["Reihe beginnt: %s · %s"]):format(Q.Title(first), Q.StartText(first))
            or (L["Start: %s"]):format(Q.StartText(it.id)))
        r.mark:SetShown(open[it.id] == true)
    end, function(it)
        if it.step then Q.ShowStart(it.step); return end
        if #it.chain > 1 then
            open[it.id] = not open[it.id] or nil
            page.PaintQuests(true)
        else
            Q.ShowStart(it.id)
        end
    end)
    page.questList:SetPoint("TOPLEFT", 208, -44)
    page.questList:Hide()

    page.noQuests = Text(page, "GPFont_Muted")
    page.noQuests:SetPoint("TOPLEFT", page.questList, "TOPLEFT", 8, -8)
    page.noQuests:SetWidth(420)
    page.noQuests:SetWordWrap(true)
    page.noQuests:SetText(L["Für deine Fraktion und Klasse kennt GuildPride hier keine Quests."])
    page.noQuests:Hide()

    function page.PaintQuests(keepPlace)
        local rows = Rows()
        page.questList:Set(rows, keepPlace)
        page.noQuests:SetShown(#rows == 0)
    end

    -- Questnamen kommen vom Spiel erst nach der Anfrage; abgegebene Quests ändern den Stand
    local f = CreateFrame("Frame")
    f:SetScript("OnEvent", function()
        if not (page:IsVisible() and view == "quests" and not Filtering()) then return end
        if ns.Debounce then ns.Debounce("dungeonQuests", 0.3, function() page.questList:Paint() end)
        else page.questList:Paint() end
    end)
    ns.RegisterEvents(f, "QUEST_DATA_LOAD_RESULT", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED")
end

function page:Refresh()
    local here = D.Here()
    -- neu betreten: diesen Dungeon vorwählen und in die Liste holen
    if here and here ~= lastHere then
        selected, upgrades = here, false
        for i, d in ipairs(ns.DungeonData) do
            if d == here then dungeonList.offset = i - 3 end
        end
    end
    lastHere = here
    selected = selected or ns.DungeonData[1]
    PaintDungeons()
    Show()
end

-- Namen und Symbole kommen vom Spiel oft erst nach der Anfrage
local loader = CreateFrame("Frame")
loader:SetScript("OnEvent", function()
    if not (page:IsVisible() and (Filtering() or upgrades or view == "loot")) then return end
    local function Again()
        if Filtering() or upgrades then hitList:Paint() else PaintLoot(true) end
    end
    if ns.Debounce then ns.Debounce("dungeonLoot", 0.3, Again) else Again() end
end)
ns.RegisterEvents(loader, "GET_ITEM_INFO_RECEIVED")

function D.Open(key)
    local d = D.Get(key)
    if d then
        selected, view, lastHere = d, "loot", D.Here()
        filterClass, filterSlot, only = nil, nil, nil
        upgrades = false
    end
    ns.OpenTab(page)
    page:Refresh()
end

function D.Filter(class, slot) SetFilter(class, slot) end

-- /gp upgrades: Ansicht „Upgrades für dich“
function D.OpenUpgrades()
    filterClass, filterSlot, only = nil, nil, nil
    upgrades = Upg() ~= nil
    lastHere = D.Here()
    ns.OpenTab(page)
    page:Refresh()
end

-- Aus dem Tagesplaner: Dungeon öffnen und den Boss mit dem Upgrade zeigen
function D.ShowHit(hit)
    if type(hit) ~= "table" or not hit.dungeon then return end
    D.Open(hit.dungeon.key)
    D.GoToHit(hit)
end

-- Ergebnis neu berechnet (Ausrüstung, Stufe, Item-Daten): offene Seite neu zeichnen
if ns.Upgrades then
    ns.Upgrades.onChange = function()
        if not page:IsVisible() or Filtering() then return end
        dungeonList:Paint()
        if upgrades then Show(); return end
        if view ~= "loot" or not selected then return end
        -- Bossliste mit neuen Markierungen, gewählter Boss bleibt gewählt
        local at
        for i, e in ipairs(bossList.items or {}) do if e == entry then at = i end end
        local list = Entries(selected)
        entry = list[at or 1]
        bossList:Set(list, true)
        PaintLoot(true)
    end
end

-- /gp dkarte: Karte des Dungeons, in dem man steht, sonst des gewählten
function D.ToggleMap()
    if D.mapOpen then return D.HideMap() end
    D.ShowMap(D.Here() or selected or ns.DungeonData[1])
end

if ns.Command then
    ns.Command({ "dungeons", "ini" }, function() D.Open() end)
    ns.Command({ "dkarte", "dungeonkarte" }, D.ToggleMap)
end
