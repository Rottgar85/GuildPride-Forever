-- GuildPride: Fenster „Gildenaufträge“ – derselbe Inhalt wie der Reiter „Aufträge“ im Auktionshaus-Fenster,
-- aber überall erreichbar (Hauptfenster › Handel › Aufträge). Daten und Abgleich: GuildPrideAHOrders.lua,
-- Zeilen und Knöpfe: GuildPrideAHModernTabs.lua (vorher geladen).
local ADDON, GP = ...
local AH = GP.AH
local L = GP.L
local U = AH.modernUI
local Window = {}
AH.OrdersWindow = Window

local ROWS, ROW_H = 14, 24
local WIDTH, TOP = 820, -124
local win

local function Say(text) if win then win.status:SetText(text or "") end end

function Window.Refresh()
    if not win or not win:IsShown() then return end
    local list = AH.Orders()
    win.offset = math.max(0, math.min(win.offset, #list - ROWS))
    win.empty:SetText(#list == 0 and L["Noch keine Aufträge in der Gilde. Stell oben einen ein – Hersteller sehen ihn hier."] or "")
    for i, row in ipairs(win.rows) do U.FillOrder(row, list[win.offset + i]) end
end

local function Add() U.AddOrder(win, Say); Window.Refresh() end

local function MakeRow(i)
    local row = CreateFrame("Button", nil, win)
    row:SetSize(WIDTH - 36, ROW_H)
    row:SetPoint("TOPLEFT", 18, TOP - 24 - (i - 1) * ROW_H)
    U.Hover(row, i)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 4, ROW_H - 4); row.icon:SetPoint("LEFT", 2, 0)
    local function Col(x, width, font)
        local fs = U.Label(row, "", font or "GPFont_TextSmall")
        fs:SetPoint("LEFT", x, 0); fs:SetWidth(width); fs:SetWordWrap(false)
        return fs
    end
    row.name = Col(30, 240)
    row.qty = Col(276, 44)
    row.owner = Col(326, 120)
    row.age = Col(452, 86, "GPFont_MutedSmall")
    row.status = Col(544, 136)
    row.action = U.Button(row, L["Annehmen"], 90); row.action:SetPoint("RIGHT", -2, 0)
    row.action:SetScript("OnClick", function() U.OrderAction(row.order, Say); Window.Refresh() end)
    row:SetScript("OnEnter", function()
        if not row.order then return end
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(row.order.item); GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:Hide()
    return row
end

local function Build()
    win = GP.Kit.Window({ name = "GuildPrideOrders", title = L["Gildenaufträge"], width = WIDTH, height = -TOP + 24 + ROWS * ROW_H + 24,
        sub = L["Die Gilde sieht ihn hier, Hersteller können ihn annehmen. Umschalt+Klick auf ein Item trägt es ein."] })
    win.offset = 0
    local nl = U.Label(win, L["Neuer Auftrag – Item-ID:"], "GPFont_Text"); nl:SetPoint("TOPLEFT", 20, -66)
    win.itemBox = U.Edit(win, 150); win.itemBox:SetPoint("LEFT", nl, "RIGHT", 10, 0)
    local ql = U.Label(win, L["Menge:"], "GPFont_Text"); ql:SetPoint("LEFT", win.itemBox, "RIGHT", 14, 0)
    win.qtyBox = U.Edit(win, 50, true); win.qtyBox:SetPoint("LEFT", ql, "RIGHT", 10, 0); win.qtyBox:SetText("1")
    win.addBtn = U.Button(win, L["Auftrag einstellen"], 150); win.addBtn:SetPoint("LEFT", win.qtyBox, "RIGHT", 12, 0)
    win.addBtn:SetScript("OnClick", Add)
    win.itemBox:SetScript("OnEnterPressed", Add)
    win.status = U.Label(win, "", "GPFont_TextSmall")
    win.status:SetPoint("TOPLEFT", 20, -94); win.status:SetPoint("RIGHT", -20, 0)

    -- Liste auf dunkler Fläche mit Spaltenköpfen
    local box = GP.Kit.Card(win)
    box:SetPoint("TOPLEFT", 14, TOP + 4); box:SetPoint("BOTTOMRIGHT", -14, 14)
    GP.Paint(box.bg, "steel", 0.85)
    for _, c in ipairs({ { L["Item"], 48 }, { L["Menge"], 294 }, { L["Auftraggeber"], 344 }, { L["Alter"], 470 }, { L["Status"], 562 } }) do
        local h = U.Label(box, c[1], "GPFont_TextBold"); h:SetPoint("TOPLEFT", win, "TOPLEFT", c[2], TOP - 4)
    end
    win.empty = U.Label(box, "", "GPFont_Muted"); win.empty:SetPoint("TOPLEFT", 10, -36)
    win.rows = {}
    for i = 1, ROWS do
        win.rows[i] = MakeRow(i)
        win.rows[i]:SetFrameLevel((tonumber(box:GetFrameLevel()) or 1) + 2)
    end
    win:EnableMouseWheel(true)
    win:SetScript("OnMouseWheel", function(self, d) self.offset = self.offset - d * 3; Window.Refresh() end)
    win:SetScript("OnShow", function() Say(""); AH.RequestOrders(); Window.Refresh() end)
    if hooksecurefunc and ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", function(link)
            local id = type(link) == "string" and link:match("item:(%d+)")
            if id and win:IsShown() and win.itemBox:HasFocus() then win.itemBox:SetText(id) end
        end)
    end
end

function Window.Toggle()
    if not win then Build() end
    win:SetShown(not win:IsShown())
end

function Window._Window() return win end   -- für Tests

-- Neue Aufträge aus der Gilde zeigen Reiter und Fenster sofort
local tabChanged = AH.OrdersChanged
AH.OrdersChanged = function()
    if tabChanged then tabChanged() end
    Window.Refresh()
end
AH.Listen("GET_ITEM_INFO_RECEIVED", function() Window.Refresh() end)
