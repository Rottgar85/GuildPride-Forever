-- GuildPride: Karten in Spalten (Übersicht, Mitteilungen, Statistiken)
--   local grid = ns.CardColumns(child, { { x = 0, w = 404 }, … }, top)   child = Inhalt eines Scrollfensters
--   local c = grid:Card(spalte, titel, { Linktext, Klick })
--   c:SetBody(text)   oder   c:SetRows(liste, text wenn leer)
--   grid:Layout()     stellt die Karten untereinander; ausgeblendete lassen keine Lücke
-- Zeilen: { text =, sub =, pill = { Text, Zustand }, click = Funktion, right = Funktion (Rechtsklick), tip = { Zeilen } }.
-- Der Baukasten selbst: GuildPrideKit.lua
local ADDON, ns = ...
local HEAD = 34   -- Platz für die Überschrift einer Karte

local function SetBody(c, text)
    for _, r in ipairs(c.rows) do r:Hide() end
    c.body:SetText(ns.ColorSafe and ns.ColorSafe(text) or text)
    c.body:Show()
    c:SetHeight(HEAD + math.max(14, tonumber(c.body:GetStringHeight()) or 14) + 12)
end

local function NewRow(c)
    local r = CreateFrame("Button", nil, c)
    local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); ns.Paint(hl, "glow", 0.10)
    r.text = r:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
    r.sub = r:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
    r.sub:SetPoint("BOTTOMLEFT", 4, 4)
    r.line = r:CreateTexture(nil, "BORDER")
    r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT"); r.line:SetHeight(1)
    ns.Paint(r.line, "edge", 0.5)
    if r.RegisterForClicks then r:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    return r
end

local function SetRows(c, list, emptyText)
    if #list == 0 then return SetBody(c, "|cff888888" .. emptyText .. "|r") end
    c.body:Hide()
    local y = HEAD - 4
    for i, item in ipairs(list) do
        local r = c.rows[i]
        if not r then r = NewRow(c); c.rows[i] = r end
        local h, right = item.sub and 38 or 24, 4
        if item.pill then
            if not r.pill then r.pill = ns.Kit.Pill(r); r.pill:SetPoint("RIGHT", -2, 0) end
            r.pill:Set(item.pill[1], item.pill[2])
            right = (tonumber(r.pill:GetWidth()) or 80) + 10
        end
        if r.pill then r.pill:SetShown(item.pill ~= nil) end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 8, -y); r:SetSize(c.w - 16, h)
        r.text:ClearAllPoints()
        if item.sub then r.text:SetPoint("TOPLEFT", 4, -5) else r.text:SetPoint("LEFT", 4, 0) end
        r.text:SetWidth(c.w - 20 - right)
        r.text:SetText(item.text)
        r.sub:SetWidth(c.w - 20 - right)
        r.sub:SetText(item.sub or "")
        r.line:SetShown(i < #list)
        local click, right, tip = item.click, item.right, item.tip
        r:SetScript("OnClick", (click or right) and function(self, button)
            if button == "RightButton" then if right then right(self) end
            elseif click then click(self, button) end
        end or nil)
        r:SetScript("OnEnter", tip and function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            for n, line in ipairs(tip) do
                if n == 1 then GameTooltip:SetText(line, 1, 1, 1, 1, true) else GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
            end
            GameTooltip:Show()
        end or nil)
        r:SetScript("OnLeave", tip and function() GameTooltip:Hide() end or nil)
        r:EnableMouse(click ~= nil or right ~= nil or tip ~= nil)
        r:Show()
        y = y + h
    end
    for i = #list + 1, #c.rows do c.rows[i]:Hide() end
    c:SetHeight(y + 8)
end

function ns.CardColumns(child, columns, top)
    local grid = {}
    for _, col in ipairs(columns) do col.cards = {} end

    function grid:Card(index, title, more)
        local col = columns[index]
        local c = ns.Kit.Card(child, title)
        c:SetWidth(col.w)
        c.body = c:CreateFontString(nil, "OVERLAY", "GPFont_Text")
        c.body:SetPoint("TOPLEFT", 12, -HEAD); c.body:SetWidth(col.w - 24)
        c.body:SetJustifyH("LEFT"); c.body:SetSpacing(4)
        c.rows, c.w, c.SetBody, c.SetRows = {}, col.w, SetBody, SetRows
        if more then
            local b = CreateFrame("Button", nil, c)
            b:SetSize(140, 18); b:SetPoint("TOPRIGHT", -12, -9)
            b.text = b:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
            b.text:SetPoint("RIGHT"); b.text:SetText(more[1] .. " ›")
            ns.Paint(b.text, "gold")
            b:SetScript("OnEnter", function() b.text:SetTextColor(unpack(ns.Palette.goldLight)) end)
            b:SetScript("OnLeave", function() b.text:SetTextColor(unpack(ns.Palette.gold)) end)
            b:SetScript("OnClick", more[2])
            c.more = b
        end
        col.cards[#col.cards + 1] = c
        return c
    end

    function grid:Layout()
        local gap, deepest = ns.Space.gap, 10
        for _, col in ipairs(columns) do
            local y = top or 0
            for _, c in ipairs(col.cards) do
                if c:IsShown() then
                    c:ClearAllPoints()
                    c:SetPoint("TOPLEFT", col.x, -y)
                    y = y + c:GetHeight() + gap
                end
            end
            deepest = math.max(deepest, y)
        end
        child:SetHeight(deepest)
    end
    return grid
end
