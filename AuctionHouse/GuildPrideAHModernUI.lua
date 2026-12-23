-- GuildPride Auktionshaus: eigenes Fenster „GuildPride – Auktionshaus“ für das neue
-- Auktionshaus (C_AuctionHouse, WoW Forever) mit Suchen/Kaufen, Verkaufen, Meine Auktionen und Scanner.
-- Es ersetzt Blizzards Auktionshaus-Fenster: Blizzards Fenster wird unsichtbar (nicht
-- geschlossen – das würde die Sitzung am Auktionator beenden). Knopf „Blizzard-Auktionshaus“
-- schaltet zurück, Knopf „GuildPride“ in Blizzards Fenster wieder hierher.
-- Gekauft wird in der eigenen Kaufansicht (Klick auf eine Zeile unter „Suchen“).
-- Reiter „Einkaufsliste“: Favoriten (Stern) und eigene, benannte Listen mit Item-IDs.
local ADDON, GP = ...
local AH = GP.AH
local L = GP.L or setmetatable({}, { __index = function(_, k) return k end })

local ROWS, ROW_H = 16, 22
local BAG_ROWS, BAG_H = 18, 20
local OFFER_ROWS, OFFER_H = 10, 18
local WIN_W, WIN_H = 1000, 580
local CAT_W, CAT_ROWS, CAT_H = 190, 22, 20
local DURATIONS = { { 1, "12" }, { 2, "24" }, { 3, "48" } }   -- Blizzard-Dauer-Index → Stunden

local button, panel, setupError
local mode = "search"            -- "search" | "list" | "sell" | "own" | "scan"
local rows, offset = {}, 0
local catSel, catExpanded, catOffset, catRows = nil, {}, 0, {}
local buy = {}                   -- entry, info, offers, selected, loaded, pending, confirm
local DETAIL_ROWS, DETAIL_H = 15, 20
local CloseDetail                -- weiter unten: Kaufansicht schließen
local bagItems, bagOffset = {}, 0
local sell = { duration = 2 }    -- info, manual, setting, pending
local ShowBlizzard               -- weiter unten: zu Blizzards Fenster wechseln
local ShowMode                   -- weiter unten: Reiter wechseln
-- Einkaufsliste: sel = gewählte Liste (Index in AH.Lists()), renaming/deleting = Liste im Dialog
local shop = { sel = 1, offset = 0, listOffset = 0, ROWS = 18, ROW_H = 22, LIST_ROWS = 14, LIST_H = 20 }
local searchNeed                 -- Item-Suche (Zutaten, Liste): { [itemID] = benötigte Menge }

local function Skin(b) if GP.SkinButton then GP.SkinButton(b) end return b end
local function EditSkin(e) if GP.SkinEditBox then GP.SkinEditBox(e) end return e end
local function Money(c) return AH.Money(c) end

local function Button(parent, text, w)
    local b = Skin(CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"))
    b:SetSize(w or 100, 22); b:SetText(text)
    -- Schrift immer mittig; ist der Text breiter als der Knopf, wird der Knopf breiter
    -- (sonst rutscht er bei der GuildPride-Schrift aus der Mitte)
    local fs = b.GetFontString and b:GetFontString()
    if type(fs) == "table" and fs.ClearAllPoints then
        fs:ClearAllPoints(); fs:SetPoint("CENTER", b, "CENTER", 0, 0)
        local tw = fs.GetStringWidth and fs:GetStringWidth()
        if type(tw) == "number" and tw + 20 > (w or 100) then b:SetWidth(math.ceil(tw + 20)) end
    end
    return b
end

local function Edit(parent, w, numeric)
    local e = EditSkin(CreateFrame("EditBox", nil, parent, "InputBoxTemplate"))
    e:SetSize(w, 20); e:SetAutoFocus(false)
    if numeric then e:SetNumeric(true) end
    e:SetScript("OnEscapePressed", e.ClearFocus)
    return e
end

local function Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GPFont_Normal")
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    -- Listenzeilen (Knöpfe) bleiben einzeilig: langer Text endet mit „…“ statt in die nächste Zeile zu laufen
    if parent:GetObjectType() == "Button" then fs:SetWordWrap(false) end
    return fs
end

-- Listenzeile: jede zweite leicht heller, Hervorhebung unter der Maus
local function Hover(b, i)
    if i % 2 == 0 then
        local t = b:CreateTexture(nil, "BACKGROUND", nil, -1)
        t:SetAllPoints(); GP.Paint(t, "glow", 0.04)
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); GP.Paint(hl, "glow", 0.12)
end

local function Status(text) if panel then panel.status:SetText(text or "") end end

-- Geld als einfacher Text (für Discord-Zeilen: dort gibt es keine Münz-Symbole)
local function PlainMoney(c)
    c = math.floor(tonumber(c) or 0)
    local g, sv, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "g" end
    if sv > 0 then parts[#parts + 1] = sv .. "s" end
    if cu > 0 or #parts == 0 then parts[#parts + 1] = cu .. "c" end
    return table.concat(parts, " ")
end

-- Zeile an Discord (GuildPrideDiscord.lua). quiet: ohne Hinweis, wenn die Anbindung aus ist
local function ToDiscord(line, quiet)
    if not (GP.Discord and GP.Discord.Post) or not (GuildPrideDB and GuildPrideDB.discordBridge) then
        if not quiet then Status(L["Die Discord-Anbindung ist aus (Einstellungen › Kommunikation)."]) end
        return false
    end
    GP.Discord.Post(line, true)
    return true
end

-- Bereich unter Titel und Umschalt-Knöpfen
local function Pane()
    local p = CreateFrame("Frame", nil, panel.content)
    p:SetPoint("TOPLEFT", 0, -30)
    p:SetPoint("BOTTOMRIGHT", 0, 0)
    return p
end

-- Optischer Abschnitt: Fläche in dunklem Stahl mit feinem Rand, optional eine
-- Kopfleiste (header = Höhe in Pixeln). Nur Texturen auf dem Bereich selbst, damit alle
-- Knöpfe, Zeilen und Texte darüber liegen. a, b = { Punkt, Bezugspunkt, x, y }.
local function Section(parent, a, b, header)
    local fill = parent:CreateTexture(nil, "BACKGROUND")
    GP.Paint(fill, "steel", 0.85)
    fill:SetPoint(a[1], parent, a[2], a[3], a[4])
    fill:SetPoint(b[1], parent, b[2], b[3], b[4])
    local function Line(p1, p2, w, h)
        local t = parent:CreateTexture(nil, "BORDER")
        GP.Paint(t, "edge", 0.8)
        t:SetPoint(p1, fill, p1); t:SetPoint(p2, fill, p2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    Line("TOPLEFT", "TOPRIGHT", nil, 1); Line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    Line("TOPLEFT", "BOTTOMLEFT", 1); Line("TOPRIGHT", "BOTTOMRIGHT", 1)
    if header then
        local strip = parent:CreateTexture(nil, "BORDER")
        GP.Paint(strip, "accent", 0.12)
        strip:SetPoint("TOPLEFT", fill, "TOPLEFT", 1, -1); strip:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -1, -1)
        strip:SetHeight(header)
    end
    return fill
end

-- Für die Reiter in GuildPrideAHModernTabs.lua (Aufträge, Scanner, Meine Auktionen)
local U = { Button = Button, Edit = Edit, Label = Label, Money = Money, Status = Status, ToDiscord = ToDiscord, Pane = Pane, Section = Section, Hover = Hover,
    Mode = function() return mode end }
AH.modernUI = U

---------------------------------------------------------------------
-- Favoriten-Stern: Blizzards Auktionshaus-Stern, sonst der Ruf-Stern (aus = grau und blass)
local FAV_ATLAS = "auctionhouse-icon-favorite"
local function SetStar(b, on)
    local t = b.tex
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(FAV_ATLAS) then
        t:SetAtlas(on and FAV_ATLAS or (FAV_ATLAS .. "-off"))
        t:SetAlpha(1)
    else
        t:SetTexture("Interface\\Common\\ReputationStar")
        t:SetTexCoord(0, 0.5, 0, 0.5)
        t:SetDesaturated(not on)
        t:SetAlpha(on and 1 or 0.45)
    end
    b.on = on and true or false
end

local function StarButton(parent, size, getID, after)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints()
    SetStar(b, false)
    b:SetScript("OnClick", function()
        local id = getID()
        if not id then return end
        SetStar(b, AH.ToggleFavorite(id))
        if after then after() end
    end)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(b.on and L["Favorit entfernen"] or L["Zu den Favoriten"])
        GameTooltip:AddLine(L["Favoriten findest du im Reiter „Einkaufsliste“."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

---------------------------------------------------------------------
-- Suchen
---------------------------------------------------------------------
local function RefreshList()
    local p = panel and panel.search
    if not p or not p:IsShown() then return end
    rows = AH.BrowseRows()
    offset = math.max(0, math.min(offset, #rows - ROWS))
    for i, row in ipairs(p.rows) do
        local e = rows[offset + i]
        row.entry = e
        if not e then row:Hide() else
            row:Show()
            row.icon:SetTexture(e.icon or AH.ItemIcon(e.itemKey.itemID))
            local color = e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality]
            row.name:SetText(e.name or ("#" .. e.itemKey.itemID))
            if color then row.name:SetTextColor(color.r, color.g, color.b) else row.name:SetTextColor(1, 1, 1) end
            row.price:SetText(e.min and Money(e.min) or "-")
            local info = (L["%d Stück"]):format(e.qty)
            local need = searchNeed and searchNeed[e.itemKey.itemID]
            if need then info = "|cffffd100" .. (L["benötigt %d"]):format(need) .. "|r · " .. info end
            local recipe = AH.RecipeText(e.itemKey.itemID)   -- Rezepte: Fertigkeit und Charakterstufe zuerst
            if recipe then info = recipe .. " · " .. info end
            if e.mine then info = info .. " · " .. L["eigenes Angebot"] end
            local p2, _, src = AH.PriceFor(e.key)
            if src == "srv" and p2 then info = info .. " · " .. L["Server"] .. " " .. Money(p2) end
            row.info:SetText(info)
            SetStar(row.fav, AH.IsFavorite(e.itemKey.itemID))
        end
    end
end

local levelBoxes = {}   -- Stufe von/bis neben dem Suchfeld (MakeSearchPane)
local function StartSearch(text)
    offset = 0
    searchNeed = nil
    if CloseDetail then CloseDetail() end
    local lo, hi = AH.LevelRange(levelBoxes.min and levelBoxes.min:GetText(), levelBoxes.max and levelBoxes.max:GetText())
    if AH.ModernBrowse(text, catSel and catSel.filters, lo, hi) then Status(L["Suche läuft …"]) end
end

-- Kategorien links wie bei Blizzard: Klick wählt und sucht, „+“ klappt Unterkategorien auf
local function RefreshCategories()
    local p = panel and panel.search
    if not p or not p.catButtons then return end
    catRows = AH.CategoryRows(catExpanded)
    table.insert(catRows, 1, { name = L["Alle Kategorien"], depth = 0 })
    catOffset = math.max(0, math.min(catOffset, #catRows - CAT_ROWS))
    for i, b in ipairs(p.catButtons) do
        local r = catRows[catOffset + i]
        b.row = r
        if not r then b:Hide() else
            b:Show()
            local mark = r.hasSub and (catExpanded[r.cat] and "– " or "+ ") or "   "
            b.text:SetText(mark .. r.name)
            b.text:SetPoint("LEFT", 8 + r.depth * 12, 0)
            local on = r.cat == catSel
            b.sel:SetShown(on)
            if r.depth == 0 then b.text:SetFontObject(on and "GPFont_Text" or "GPFont_TextBold")
            else b.text:SetFontObject(on and "GPFont_Text" or "GPFont_TextSmall") end
        end
    end
end

local function MakeCategoryList(p, box)
    local side = CreateFrame("Frame", nil, p)
    -- genau innerhalb des Rahmens (Abschnitt x 8..CAT_W+2, Rand 1 px), damit der Auswahlbalken bündig sitzt
    side:SetPoint("TOPLEFT", 9, -41); side:SetSize(CAT_W - 8, CAT_ROWS * CAT_H)
    p.catButtons = {}
    for i = 1, CAT_ROWS do
        local b = CreateFrame("Button", nil, side)
        b:SetSize(CAT_W - 8, CAT_H)
        b:SetPoint("TOPLEFT", 0, -(i - 1) * CAT_H)
        Hover(b, i)
        b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); GP.Paint(b.sel, "accent", 0.22); b.sel:Hide()
        b.text = b:CreateFontString(nil, "OVERLAY", "GPFont_Normal"); b.text:SetJustifyH("LEFT")
        b.text:SetPoint("RIGHT", -4, 0)
        b:SetScript("OnClick", function()
            local r = b.row
            if not r then return end
            if r.hasSub then catExpanded[r.cat] = not catExpanded[r.cat] or nil end
            catSel = r.cat
            RefreshCategories()
            StartSearch(box:GetText())
        end)
        p.catButtons[i] = b
    end
    side:EnableMouseWheel(true)
    side:SetScript("OnMouseWheel", function(_, d)
        catOffset = math.max(0, math.min(catOffset - d * 3, math.max(0, #catRows - CAT_ROWS)))
        RefreshCategories()
    end)
end

-- Zeile anklicken: Blizzards Kaufansicht für dieses Item öffnen.
-- Die gemerkte Wahl bleibt GuildPride; der Knopf „GuildPride“ führt zurück.
---------------------------------------------------------------------
-- Kaufansicht: Angebote eines Items, Menge wählen, kaufen
---------------------------------------------------------------------
StaticPopupDialogs["GUILDPRIDE_AH_MODERN_BUY"] = {   -- eigener Name: das alte Auktionshaus hat GUILDPRIDE_AH_BUY
    text = "%s",
    button1 = L["Kaufen"], button2 = CANCEL,
    OnAccept = function()
        local f = buy.confirm
        buy.confirm = nil
        if f then f() end
    end,
    OnCancel = function() buy.confirm, buy.pending = nil, nil end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function AskBuy(text, fn)
    buy.confirm = fn
    GP.Popup("GUILDPRIDE_AH_MODERN_BUY", text)
end

local function DetailQty()
    return tonumber(panel.search.qty:GetText()) or 0
end

-- Spalte neben dem Preis eines Angebots: eigenes, ungewöhnlich billig oder leer
-- (vor RefreshDetail, sonst wäre der Name dort ein leerer globaler Wert)
local function OfferTag(key, o)
    if o.mine then return L["eigenes"] end
    if not AH.OfferHint then return "" end
    local kind, pct = AH.OfferHint(key, o.unit)   -- ohne „and“ davor, das ließe nur den ersten Wert übrig
    return kind and AH.HintText(kind, pct) or ""
end

local function RefreshDetail()
    local p = panel and panel.search
    if not p or not p.detail:IsShown() or not buy.info then return end
    local info = buy.info
    buy.offers = AH.CurrentOffers(info)
    local list = buy.offers
    p.empty:SetText(#list == 0 and (buy.loaded and L["Keine Angebote im Auktionshaus."] or L["Angebote werden geladen …"]) or "")
    for i, row in ipairs(p.detailRows) do
        local o = list[i]
        row.offer = o
        if not o then row:Hide() else
            row:Show()
            row.price:SetText(Money(o.unit))
            row.qty:SetText((L["%d Stück"]):format(o.qty))
            row.mine:SetText(OfferTag(info.key, o))
            row.sel:SetShown(not info.commodity and buy.selected == o)
        end
    end
    p.more:SetText(#list > DETAIL_ROWS and (L["+%d weitere"]):format(#list - DETAIL_ROWS) or "")
    p.qtyRow:SetShown(info.commodity == true)
    if info.commodity then
        local total, have = AH.CommodityCost(list, DetailQty())
        p.total:SetText(have > 0 and (L["Gesamt: %s"]):format(Money(total))
            .. (have < DetailQty() and ("  " .. (L["(nur %d verfügbar)"]):format(have)) or "") or "")
        p.buyBtn:SetEnabled(have > 0 and DetailQty() > 0)
    else
        local o = buy.selected
        p.total:SetText(o and (L["Gesamt: %s"]):format(Money(o.buyout)) or L["Angebot in der Liste wählen."])
        p.buyBtn:SetEnabled(o ~= nil and not o.mine)
    end
end

local function RequestOffers()
    buy.loaded = nil
    if buy.info and buy.info.itemKey and AH.IsModern() then
        C_AuctionHouse.SendSearchQuery(buy.info.itemKey, {}, true)
    end
end

-- Preisverlauf der letzten 14 Kalendertage (GuildPrideAHHistory.lua): Balken = Tagestiefstpreis,
-- Strich = Tagesmedian der Angebote; Tage ohne Preis bleiben leer. Dazu, wer in der Gilde es herstellen kann.
local function DrawHistory(p, key)
    local c = AH.HistoryChart and AH.HistoryChart(key, nil, #p.histBars)
    local days = c and c.days or {}
    for i, bar in ipairs(p.histBars) do
        local x = days[i]
        local f = x and x.p and AH.ChartLevel(x.p, c.lo, c.hi)
        if f then
            bar:SetHeight(6 + f * 70); bar:Show()
            local fm = x.m and AH.ChartLevel(x.m, c.lo, c.hi)
            if fm then
                bar.median:ClearAllPoints()
                bar.median:SetPoint("BOTTOM", bar, "BOTTOM", 0, fm * 70 + 4)
                bar.median:Show()
            else bar.median:Hide() end
        else
            bar:Hide(); bar.median:Hide()
        end
    end
    if not c or c.n == 0 then
        p.histInfo:SetText(L["Noch kein Verlauf – er entsteht mit jeder Suche."])
        return
    end
    local text = (L["tiefster %s · höchster %s"]):format(Money(c.lo), Money(c.hi))
    local s = AH.HistoryStats and AH.HistoryStats(key)
    if s then text = text .. "\n" .. (L["üblich: %s (Tiefstpreis %s)"]):format(Money(s.median), Money(s.min)) end
    p.histInfo:SetText(text)
end

local function DrawCrafters(p, name)
    local who = AH.GuildCrafters and AH.GuildCrafters(name) or {}
    if #who == 0 then p.crafters:SetText(""); return end
    local shown = {}
    for i = 1, math.min(#who, 6) do shown[i] = who[i] end
    p.crafters:SetText((L["In der Gilde herstellbar von: %s"]):format(table.concat(shown, ", ") .. (#who > 6 and " …" or "")))
end

local function OpenDetail(row)
    local e = row.entry
    if not e then return end
    local p = panel.search
    local commodity = e.commodity
    if commodity == nil and C_AuctionHouse.GetItemKeyInfo then
        local ki = C_AuctionHouse.GetItemKeyInfo(e.itemKey)
        commodity = ki and ki.isCommodity
    end
    buy.entry, buy.selected = e, nil
    buy.info = { itemID = e.itemKey.itemID, itemKey = e.itemKey, key = e.key, commodity = commodity }
    p.dIcon:SetTexture(e.icon or AH.ItemIcon(e.itemKey.itemID))
    p.dName:SetText(e.name or ("#" .. e.itemKey.itemID))
    local color = e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality]
    if color then p.dName:SetTextColor(color.r, color.g, color.b) else p.dName:SetTextColor(1, 1, 1) end
    SetStar(p.dFav, AH.IsFavorite(e.itemKey.itemID))
    DrawHistory(p, e.key)
    DrawCrafters(p, e.name)
    p.qty:SetText("1")
    p.listFrame:Hide()
    p.detail:Show()
    RequestOffers()
    RefreshDetail()
end

CloseDetail = function()
    local p = panel and panel.search
    if not p or not p.detail then return end
    buy.info, buy.selected, buy.pending = nil, nil, nil
    shop.buyQueue = nil            -- „Zurück zur Liste“ beendet auch „Liste kaufen“
    if p.nextBtn then p.nextBtn:Hide() end
    p.detail:Hide()
    p.listFrame:Show()
end

local function Buy()
    local info = buy.info
    if not info then return end
    if info.commodity then
        local qty = DetailQty()
        if AH.BuyCommodity(info.itemID, qty) then
            buy.pending = { itemID = info.itemID, qty = qty }
            Status(L["Preis wird geprüft …"])
        end
    else
        local o = buy.selected
        if not o or o.mine then return end
        AskBuy((L["%s für %s kaufen?"]):format(o.link or panel.search.dName:GetText(), Money(o.buyout)), function()
            if AH.BuyItem(o) then
                buy.lastBuy = { id = info.itemID, qty = o.qty or 1 }   -- für die temporäre Liste
                Status(L["Kauf läuft …"])
            end
        end)
    end
end

-- Blizzard hat den genauen Preis der Ware ermittelt: jetzt nachfragen
local function OnCommodityPrice(unit, total)
    local p = buy.pending
    if not p then return end
    AskBuy((L["%d Stück für %s kaufen (%s je Stück)?"]):format(p.qty, Money(total), Money(unit)), function()
        buy.pending = nil
        if AH.ConfirmCommodity(p.itemID, p.qty) then
            buy.lastBuy = { id = p.itemID, qty = p.qty }   -- für die temporäre Liste
            Status(L["Kauf läuft …"])
        end
    end)
end

-- Kauf fertig. Blizzard meldet manchmal zwei Ereignisse: abgehakt wird nur einmal.
local function OnBought()
    Status(L["Gekauft."])
    local b = buy.lastBuy
    buy.lastBuy = nil
    if b then
        local changed, done = AH.Bought(b.id, b.qty)
        if done then
            Status(L["Gekauft – die temporäre Liste ist erledigt und wurde entfernt."])
            AH.Print(L["Auktionshaus: Alles von der temporären Liste gekauft – die Liste wurde entfernt."])
        elseif changed then
            Status(L["Gekauft und auf der temporären Liste abgehakt."])
        end
        -- „Liste kaufen“ läuft: gleich das nächste Item zeigen
        if shop.buyQueue and shop.BuyNext then shop.BuyNext(); return end
    end
    buy.selected = nil
    RequestOffers()
    RefreshDetail()
end

local function MakeDetail(p)
    local d = CreateFrame("Frame", nil, p)
    d:SetPoint("TOPLEFT", CAT_W + 10, -40); d:SetPoint("BOTTOMRIGHT", -12, 8)
    d:Hide()
    p.detail = d
    p.back = Button(d, L["‹ Zurück zur Liste"], 150); p.back:SetPoint("TOPLEFT", 6, 0)
    p.back:SetScript("OnClick", function() CloseDetail() end)
    p.dIcon = d:CreateTexture(nil, "ARTWORK"); p.dIcon:SetSize(32, 32); p.dIcon:SetPoint("TOPLEFT", 8, -30)
    p.dName = Label(d, "", "GPFont_Large"); p.dName:SetPoint("LEFT", p.dIcon, "RIGHT", 10, 0)
    p.dFav = StarButton(d, 22, function() return buy.info and buy.info.itemID end)
    p.dFav:SetPoint("LEFT", p.dName, "RIGHT", 10, 0)
    -- Preis an Discord (über die Discord-Anbindung der Gilde, nur auf Klick)
    p.discordBtn = Button(d, L["Preis an Discord"], 140); p.discordBtn:SetPoint("TOPRIGHT", -6, 0)
    p.discordBtn:SetScript("OnClick", function()
        local info = buy.info
        if not info then return end
        local o = buy.offers and buy.offers[1]
        local price = o and o.unit or AH.PriceFor(info.key)
        if not price then Status(L["Noch kein Preis bekannt."]); return end
        if ToDiscord(("Preis: %s – %s je Stück"):format(AH.ItemName(info.itemID) or ("#" .. info.itemID), PlainMoney(price))) then
            Status(L["Preis an Discord gemeldet."])
        end
    end)
    local hp = Label(d, L["Stückpreis"], "GPFont_TextBold"); hp:SetPoint("TOPLEFT", 60, -72)
    local hq = Label(d, L["Menge"], "GPFont_TextBold"); hq:SetPoint("TOPLEFT", 186, -72)
    p.empty = Label(d, "", "GPFont_MutedSmall"); p.empty:SetPoint("TOPLEFT", 12, -92)
    p.detailRows = {}
    for i = 1, DETAIL_ROWS do
        local row = CreateFrame("Button", nil, d)
        row:SetSize(420, DETAIL_H)
        row:SetPoint("TOPLEFT", 6, -88 - (i - 1) * DETAIL_H)
        Hover(row, i)
        row.sel = row:CreateTexture(nil, "BACKGROUND"); row.sel:SetAllPoints(); GP.Paint(row.sel, "accent", 0.22); row.sel:Hide()
        row.price = Label(row, "", "GPFont_TextSmall"); row.price:SetPoint("LEFT", 4, 0); row.price:SetWidth(150)
        row.price:SetJustifyH("RIGHT")
        row.qty = Label(row, "", "GPFont_TextSmall"); row.qty:SetPoint("LEFT", 180, 0); row.qty:SetWidth(110)
        row.mine = Label(row, "", "GPFont_MutedSmall"); row.mine:SetPoint("LEFT", 300, 0)
        row:SetScript("OnClick", function()
            local o = row.offer
            if not o or not buy.info then return end
            if buy.info.commodity then
                -- wie bei Blizzard: Menge bis einschließlich dieser Zeile
                local n = 0
                for j = 1, i do
                    local x = buy.offers[j]
                    if x and not x.mine then n = n + x.qty end
                end
                panel.search.qty:SetText(tostring(math.max(1, n)))
            else
                buy.selected = o
            end
            RefreshDetail()
        end)
        row:SetScript("OnEnter", function()
            local o = row.offer
            if not o or not o.link then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(o.link); GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        p.detailRows[i] = row
    end
    p.more = Label(d, "", "GPFont_MutedSmall"); p.more:SetPoint("TOPLEFT", 12, -92 - DETAIL_ROWS * DETAIL_H)

    -- rechts neben den Angeboten: Preisverlauf und Gilden-Hersteller
    local ht = Label(d, L["Preisverlauf (14 Tage)"], "GPFont_TextBold"); ht:SetPoint("TOPLEFT", 470, -72)
    local chart = CreateFrame("Frame", nil, d)
    chart:SetPoint("TOPLEFT", 470, -90); chart:SetSize(14 * 17, 80)
    chart:EnableMouse(true)
    chart:SetScript("OnEnter", function()
        GameTooltip:SetOwner(chart, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Preisverlauf (14 Tage)"])
        GameTooltip:AddLine(L["Balken: Tagestiefstpreis · weißer Strich: Median der Angebote · leer: kein Preis an dem Tag"], 1, 1, 1, true)
        GameTooltip:AddLine(L["Aus deinen Suchen und den Preisen, die andere GuildPride-Spieler teilen."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    chart:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local base = chart:CreateTexture(nil, "BORDER"); GP.Paint(base, "accent", 0.4)
    base:SetPoint("BOTTOMLEFT"); base:SetPoint("BOTTOMRIGHT"); base:SetHeight(1)
    p.histBars = {}
    for i = 1, 14 do
        local bar = chart:CreateTexture(nil, "ARTWORK")
        GP.Paint(bar, "accent", 0.75)
        bar:SetWidth(13); bar:SetPoint("BOTTOMLEFT", (i - 1) * 17 + 2, 1)
        bar:Hide()
        bar.median = chart:CreateTexture(nil, "OVERLAY")
        bar.median:SetColorTexture(1, 1, 1, 0.9); bar.median:SetSize(13, 2)
        bar.median:Hide()
        p.histBars[i] = bar
    end
    p.histInfo = Label(d, "", "GPFont_TextSmall"); p.histInfo:SetPoint("TOPLEFT", chart, "BOTTOMLEFT", 0, -6)
    p.crafters = Label(d, "", "GPFont_TextSmall"); p.crafters:SetPoint("TOPLEFT", p.histInfo, "BOTTOMLEFT", 0, -14)
    p.crafters:SetWidth(280); p.crafters:SetWordWrap(true)

    local y = -100 - DETAIL_ROWS * DETAIL_H - 14
    p.qtyRow = CreateFrame("Frame", nil, d)
    p.qtyRow:SetSize(200, 24); p.qtyRow:SetPoint("TOPLEFT", 8, y)
    local ql = Label(p.qtyRow, L["Menge"]); ql:SetPoint("LEFT")
    p.qty = Edit(p.qtyRow, 60, true); p.qty:SetPoint("LEFT", 70, 0)
    p.qty:SetScript("OnTextChanged", function() RefreshDetail() end)
    p.total = Label(d, "", "GPFont_Text"); p.total:SetPoint("TOPLEFT", 210, y - 5)
    p.buyBtn = Button(d, L["Kaufen"], 140); p.buyBtn:SetPoint("TOPLEFT", 8, y - 32)
    p.buyBtn:SetScript("OnClick", Buy)
    -- nur während „Liste kaufen“: dieses Item überspringen
    p.nextBtn = Button(d, L["Weiter ›"], 110); p.nextBtn:SetPoint("LEFT", p.buyBtn, "RIGHT", 10, 0)
    p.nextBtn:SetScript("OnClick", function() if shop.BuyNext then shop.BuyNext() end end)
    p.nextBtn:Hide()
end

local function MakeSearchPane()
    local p = Pane()
    Section(p, { "TOPLEFT", "TOPLEFT", 8, -6 }, { "BOTTOMRIGHT", "TOPRIGHT", -10, -36 })
    Section(p, { "TOPLEFT", "TOPLEFT", 8, -40 }, { "BOTTOMRIGHT", "BOTTOMLEFT", CAT_W + 2, 8 })
    Section(p, { "TOPLEFT", "TOPLEFT", CAT_W + 8, -40 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", -10, 8 }, 18)
    local box = Edit(p, 260)
    box:SetPoint("TOPLEFT", 20, -14)
    local go = Button(p, L["Suchen"], 100)
    go:SetPoint("LEFT", box, "RIGHT", 8, 0)
    go:SetScript("OnClick", function() box:ClearFocus(); StartSearch(box:GetText()) end)
    box:SetScript("OnEnterPressed", function() box:ClearFocus(); StartSearch(box:GetText()) end)
    -- Stufenbereich wie bei Blizzard: von – bis, leer = ohne Grenze
    local lvl = Label(p, L["Stufe"], "GPFont_TextBold")
    lvl:SetPoint("LEFT", go, "RIGHT", 14, 0)
    levelBoxes.min = Edit(p, 34, true); levelBoxes.min:SetMaxLetters(3)
    levelBoxes.min:SetPoint("LEFT", lvl, "RIGHT", 8, 0)
    local dash = Label(p, "–", "GPFont_TextSmall"); dash:SetPoint("LEFT", levelBoxes.min, "RIGHT", 4, 0)
    levelBoxes.max = Edit(p, 34, true); levelBoxes.max:SetMaxLetters(3)
    levelBoxes.max:SetPoint("LEFT", dash, "RIGHT", 6, 0)
    for _, e in ipairs({ levelBoxes.min, levelBoxes.max }) do
        e:SetScript("OnEnterPressed", function() e:ClearFocus(); StartSearch(box:GetText()) end)
        e:SetScript("OnTabPressed", function() if e == levelBoxes.min then levelBoxes.max:SetFocus() else box:SetFocus() end end)
    end
    local hint = Label(p, L["Klick auf eine Zeile zeigt die Angebote zum Kaufen. Der Stern merkt ein Item als Favorit."], "GPFont_MutedSmall")
    hint:SetPoint("LEFT", levelBoxes.max, "RIGHT", 12, 0)
    hint:SetPoint("RIGHT", p, "RIGHT", -16, 0); hint:SetWordWrap(true)

    MakeCategoryList(p, box)
    p.listFrame = CreateFrame("Frame", nil, p)
    p.listFrame:SetAllPoints()
    local head = Label(p.listFrame, L["Item"], "GPFont_TextBold"); head:SetPoint("TOPLEFT", CAT_W + 44, -42)
    local headP = Label(p.listFrame, L["Stückpreis"], "GPFont_TextBold"); headP:SetPoint("TOPLEFT", CAT_W + 334, -42)
    p.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, p.listFrame)
        row:SetHeight(ROW_H)
        row:SetPoint("TOPLEFT", CAT_W + 16, -58 - (i - 1) * ROW_H)
        row:SetPoint("RIGHT", p, "RIGHT", -16, 0)
        Hover(row, i)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(ROW_H - 2, ROW_H - 2); row.icon:SetPoint("LEFT")
        row.name = Label(row, "", "GPFont_TextSmall"); row.name:SetPoint("LEFT", 28, 0); row.name:SetWidth(260)
        row.price = Label(row, "", "GPFont_TextSmall"); row.price:SetPoint("LEFT", 290, 0); row.price:SetWidth(150)
        row.price:SetJustifyH("RIGHT")
        row.info = Label(row, "", "GPFont_MutedSmall"); row.info:SetPoint("LEFT", 460, 0); row.info:SetWidth(280)
        row.fav = StarButton(row, 16, function() return row.entry and row.entry.itemKey.itemID end)
        row.fav:SetPoint("RIGHT", -4, 0)
        row:SetScript("OnClick", OpenDetail)
        row:SetScript("OnEnter", function()
            local e = row.entry
            if not e then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            local k = e.itemKey
            if GameTooltip.SetItemKey then GameTooltip:SetItemKey(k.itemID, k.itemLevel or 0, k.itemSuffix or 0)
            else GameTooltip:SetItemByID(k.itemID) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p.rows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d)
        offset = math.max(0, math.min(offset - d * 3, math.max(0, #rows - ROWS)))
        RefreshList()
    end)
    MakeDetail(p)
    return p
end

---------------------------------------------------------------------
-- Einkaufsliste: links Favoriten und eigene Listen, rechts die Items der gewählten Liste
---------------------------------------------------------------------
local function CurrentList()
    local lists = AH.Lists()
    shop.sel = math.max(1, math.min(shop.sel, #lists))
    return lists[shop.sel], lists
end

local function RefreshShop()
    local p = panel and panel.lists
    if not p or not p:IsShown() then return end
    local list, lists = CurrentList()
    shop.listOffset = math.max(0, math.min(shop.listOffset, #lists - shop.LIST_ROWS))
    for i, b in ipairs(p.listRows) do
        local idx = shop.listOffset + i
        local l = lists[idx]
        b.index = idx
        if not l then b:Hide() else
            b:Show()
            b.text:SetText((l.temp and "|cff66ccff%s|r |cff999999(%d)|r" or "%s |cff999999(%d)|r"):format(l.name, #l.items))
            b.sel:SetShown(idx == shop.sel)
            b.text:SetFontObject(idx == shop.sel and "GPFont_Text" or "GPFont_TextBold")
        end
    end
    p.title:SetText(list.name)
    p.renameBtn:SetEnabled(not list.fav and not list.temp)
    p.deleteBtn:SetEnabled(not list.fav)
    local items = list.items
    shop.offset = math.max(0, math.min(shop.offset, #items - shop.ROWS))
    p.empty:SetText(#items == 0 and (list.fav and L["Noch keine Favoriten: Stern in der Suche anklicken oder oben Item-IDs eintragen."]
        or L["Noch leer: oben Item-IDs eintragen."]) or "")
    for i, row in ipairs(p.rows) do
        local id = items[shop.offset + i]
        row.itemID = id
        if not id then row:Hide() else
            row:Show()
            local name, _, quality = AH.ItemInfo(id)
            row.icon:SetTexture(AH.ItemIcon(id))
            row.name:SetText(name or L["Item wird geladen …"])
            local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if color then row.name:SetTextColor(color.r, color.g, color.b) else row.name:SetTextColor(1, 1, 1) end
            row.id:SetText(tostring(id))
            if not row.qtyBox:HasFocus() then row.qtyBox:SetText(tostring(AH.ItemQty(list, id) or "")) end
            -- Bestand: mit Menge „hast 5 · noch 7“, ohne Menge nur „hast 5“
            local have, left = AH.ItemCount(id), AH.Remaining(list, id)
            if left == 0 then row.have:SetText("|cff40ff40" .. (L["genug (%d)"]):format(have) .. "|r")
            elseif left then row.have:SetText((L["hast %d · noch %d"]):format(have, left))
            else row.have:SetText(have > 0 and (L["hast %d"]):format(have) or "") end
            row.alarm:SetText(AH.Alert(id) and ("|cffffd100" .. L["Alarm"] .. "|r") or L["Alarm"])
            -- Preis: für die noch fehlende Menge, sonst je Stück
            local price = AH.PriceFor(AH.Key(id))
            if price and left and left > 0 then row.price:SetText(Money(price * left))
            else row.price:SetText(price and Money(price) or "-") end
        end
    end
    local total, unknown = AH.ListCost(list)
    p.total:SetText(total > 0 and ((L["Noch zu kaufen, ungefähr: %s"]):format(Money(total))
        .. (unknown > 0 and ("  ·  " .. (L["%d ohne bekannten Preis"]):format(unknown)) or "")) or "")
end

-- Item aus der Liste suchen: direkt die Kaufansicht unter „Suchen“ öffnen
local function SearchItem(id)
    if not id then return end
    ShowMode("search")
    local _, _, quality = AH.ItemInfo(id)
    OpenDetail({ entry = { itemKey = { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        key = AH.Key(id), name = AH.ItemName(id), icon = AH.ItemIcon(id), quality = quality } })
end
U.SearchItem = SearchItem

-- Alle Items der gewählten Liste suchen: unter „Suchen“ stehen dann nur diese
local function SearchList()
    local list = CurrentList()
    if #list.items == 0 then Status(L["Die Liste ist leer."]); return end
    local need = {}
    for _, id in ipairs(list.items) do need[id] = AH.Remaining(list, id) end
    if not AH.ShowItemSearch(list.items, need, list.name) then Status(L["Auktionshaus: Erst das Auktionshaus öffnen."]) end
end

-- „Liste kaufen“: Items nacheinander in der Kaufansicht zeigen (Menge = was noch fehlt)
shop.BuyNext = function()
    local q = shop.buyQueue
    local id = q and table.remove(q, 1)
    if not id then
        shop.buyQueue = nil
        if panel.search.nextBtn then panel.search.nextBtn:Hide() end
        Status(L["Liste kaufen: fertig."])
        return
    end
    SearchItem(id)
    shop.buyQueue = q                -- SearchItem darf die Warteschlange nicht beenden
    local left = AH.Remaining(q.list, id)
    if left and left > 0 then panel.search.qty:SetText(tostring(left)) end
    panel.search.nextBtn:Show()
    Status((L["Liste kaufen: %s – Menge prüfen und „Kaufen“ klicken (noch %d danach)."]):format(AH.ItemName(id) or ("#" .. id), #q))
end

local function BuyList()
    local list = CurrentList()
    local q = { list = list }
    for _, id in ipairs(list.items) do
        local left = AH.Remaining(list, id)
        if left == nil or left > 0 then q[#q + 1] = id end
    end
    if #q == 0 then Status(L["Nichts mehr zu kaufen – du hast alles."]); return end
    if not AH.IsOpen() then Status(L["Auktionshaus: Erst das Auktionshaus öffnen."]); return end
    shop.buyQueue = q
    shop.BuyNext()
end

local function SaveQty(row)
    if not row.itemID then return end
    AH.SetItemQty(CurrentList(), row.itemID, tonumber(row.qtyBox:GetText()))
    row.qtyBox:ClearFocus()
    RefreshShop()
end

local function AddIDs()
    local p = panel.lists
    local list = CurrentList()
    local added, dup = AH.AddItems(list, p.idBox:GetText())
    if added == 0 and dup == 0 then Status(L["Keine gültige Item-ID gefunden."]); return end
    p.idBox:SetText(""); p.idBox:ClearFocus()
    Status((L["%d eingetragen"]):format(added) .. (dup > 0 and (" · " .. (L["%d schon in der Liste"]):format(dup)) or ""))
    RefreshShop()
end

local function ShopNameAccepted(text)
    local why
    if shop.renaming then
        why = select(2, AH.RenameList(shop.renaming, text))
    else
        local l
        l, why = AH.NewList(text)
        if l then shop.sel, shop.offset = #AH.Lists(), 0 end
    end
    shop.renaming = nil
    Status(why or "")
    RefreshShop()
end

StaticPopupDialogs["GUILDPRIDE_AH_LIST_NAME"] = {
    text = "%s",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true, maxLetters = 60,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox
        eb:SetText(shop.renaming and shop.renaming.name or ""); eb:SetFocus(); eb:HighlightText()
    end,
    OnAccept = function(self) ShopNameAccepted((self.editBox or self.EditBox):GetText()) end,
    OnCancel = function() shop.renaming = nil end,
    EditBoxOnEnterPressed = function(eb)
        local dlg = eb:GetParent()
        ShopNameAccepted(eb:GetText()); dlg:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local function AlertAccepted(text)
    local id = shop.alerting
    shop.alerting = nil
    if not id then return end
    local c = AH.ParseMoney(text)
    AH.SetAlert(id, c)
    Status(c and (L["Preisalarm: höchstens %s je Stück."]):format(Money(c)) or L["Preisalarm aus."])
    RefreshShop()
end
StaticPopupDialogs["GUILDPRIDE_AH_ALERT"] = {
    text = L["Preisalarm für %s:\nHinweis, wenn es je Stück höchstens so viel kostet (z. B. 1g 50s oder 1,5). Leer = aus."],
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true, maxLetters = 20,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox
        local a = shop.alerting and AH.Alert(shop.alerting)
        eb:SetText(a and (a % 10000 == 0 and tostring(a / 10000) or (math.floor(a / 10000) .. "g " .. math.floor(a / 100) % 100 .. "s " .. a % 100 .. "c")) or "")
        eb:SetFocus(); eb:HighlightText()
    end,
    OnAccept = function(self) AlertAccepted((self.editBox or self.EditBox):GetText()) end,
    OnCancel = function() shop.alerting = nil end,
    EditBoxOnEnterPressed = function(eb)
        local dlg = eb:GetParent()
        AlertAccepted(eb:GetText()); dlg:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local function ImportAccepted(text)
    local l, n, skipped = AH.ImportList(text)
    if not l then Status(L["Nichts erkannt – keine Items im Text."]); return end
    for i, x in ipairs(AH.Lists()) do if x == l then shop.sel = i end end
    shop.offset = 0
    Status((L["Liste „%s“ eingelesen: %d Items"]):format(l.name, n)
        .. ((skipped or 0) > 0 and (" · " .. (L["%d nicht erkannt"]):format(skipped)) or ""))
    RefreshShop()
end
StaticPopupDialogs["GUILDPRIDE_AH_LIST_IMPORT"] = {
    text = L["Einkaufsliste einfügen (Strg+V):\nGuildPride-Text, Auctionator-Liste oder Item-IDs"],
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true, maxLetters = 0, editBoxWidth = 320,
    OnShow = function(self) local eb = self.editBox or self.EditBox; eb:SetText(""); eb:SetFocus() end,
    OnAccept = function(self) ImportAccepted((self.editBox or self.EditBox):GetText()) end,
    EditBoxOnEnterPressed = function(eb)
        local dlg = eb:GetParent()
        ImportAccepted(eb:GetText()); dlg:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["GUILDPRIDE_AH_LIST_DELETE"] = {
    text = "%s",
    button1 = DELETE or OKAY, button2 = CANCEL,
    OnAccept = function()
        local l = shop.deleting
        shop.deleting = nil
        if AH.DeleteList(l) then shop.sel, shop.offset = 1, 0; Status(L["Liste gelöscht."]) end
        RefreshShop()
    end,
    OnCancel = function() shop.deleting = nil end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function MakeShopPane()
    local p = Pane()
    Section(p, { "TOPLEFT", "TOPLEFT", 8, -6 }, { "BOTTOMRIGHT", "TOPRIGHT", -10, -36 })
    Section(p, { "TOPLEFT", "TOPLEFT", 8, -40 }, { "BOTTOMRIGHT", "BOTTOMLEFT", CAT_W + 2, 8 }, 18)
    Section(p, { "TOPLEFT", "TOPLEFT", CAT_W + 8, -40 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", -10, 8 }, 18)
    p.title = Label(p, "", "GPFont_Large"); p.title:SetPoint("TOPLEFT", 20, -14); p.title:SetWidth(CAT_W - 20)
    p.title:SetWordWrap(false)
    local il = Label(p, L["Item-IDs:"]); il:SetPoint("TOPLEFT", CAT_W + 20, -16)
    p.idBox = Edit(p, 230); p.idBox:SetPoint("LEFT", il, "RIGHT", 8, 0)
    p.addBtn = Button(p, L["Eintragen"], 100); p.addBtn:SetPoint("LEFT", p.idBox, "RIGHT", 8, 0)
    p.addBtn:SetScript("OnClick", AddIDs)
    p.idBox:SetScript("OnEnterPressed", AddIDs)
    p.idBox:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["Item-IDs:"])
        GameTooltip:AddLine(L["Mehrere mit Komma trennen. Umschalt+Klick auf ein Item oder ein Wowhead-Link geht auch."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.idBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Teilen: Liste als Text zeigen (kopieren) oder Text einlesen (auch Auctionator-Listen)
    p.exportBtn = Button(p, L["Exportieren"], 100); p.exportBtn:SetPoint("LEFT", p.addBtn, "RIGHT", 24, 0)
    p.exportBtn:SetScript("OnClick", function()
        local list = CurrentList()
        if GP.ShowCopy then GP.ShowCopy((L["Einkaufsliste „%s“ – Text kopieren und teilen"]):format(list.name), AH.ExportList(list)) end
    end)
    p.importBtn = Button(p, L["Importieren"], 100); p.importBtn:SetPoint("LEFT", p.exportBtn, "RIGHT", 6, 0)
    p.importBtn:SetScript("OnClick", function() GP.Popup("GUILDPRIDE_AH_LIST_IMPORT") end)

    -- links: Listen
    local lh = Label(p, L["Listen"], "GPFont_TextBold"); lh:SetPoint("TOPLEFT", 16, -43)
    p.listRows = {}
    for i = 1, shop.LIST_ROWS do
        local b = CreateFrame("Button", nil, p)
        b:SetSize(CAT_W - 8, shop.LIST_H)
        b:SetPoint("TOPLEFT", 9, -60 - (i - 1) * shop.LIST_H)
        Hover(b, i)
        b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); GP.Paint(b.sel, "accent", 0.22); b.sel:Hide()
        b.text = b:CreateFontString(nil, "OVERLAY", "GPFont_Normal"); b.text:SetJustifyH("LEFT")
        b.text:SetPoint("LEFT", 8, 0); b.text:SetPoint("RIGHT", -4, 0); b.text:SetWordWrap(false)
        b:SetScript("OnClick", function()
            shop.sel, shop.offset = b.index, 0
            Status("")
            RefreshShop()
        end)
        p.listRows[i] = b
    end
    p.buyListBtn = Button(p, L["Liste kaufen"], CAT_W - 20); p.buyListBtn:SetPoint("BOTTOMLEFT", 14, 152)
    p.buyListBtn:SetScript("OnClick", BuyList)
    p.buyListBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Liste kaufen"])
        GameTooltip:AddLine(L["Zeigt die Items der Liste nacheinander zum Kaufen, mit der noch fehlenden Menge. Jeder Kauf wird wie gewohnt bestätigt, „Weiter ›“ überspringt ein Item."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.buyListBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.tempBtn = Button(p, L["Temporäre Liste"], CAT_W - 20); p.tempBtn:SetPoint("BOTTOMLEFT", 14, 126)
    p.tempBtn:SetScript("OnClick", function()
        local t = AH.TempList(true)
        for i, l in ipairs(AH.Lists()) do if l == t then shop.sel = i end end
        shop.offset = 0
        Status(L["Temporäre Liste: Käufe hier im Auktionshaus haken sie ab, ist alles gekauft, verschwindet sie."])
        RefreshShop()
    end)
    p.tempBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Temporäre Liste"])
        GameTooltip:AddLine(L["Für einen Einkauf: Jeder Kauf im GuildPride-Auktionshaus zieht die gekaufte Menge ab. Ist alles gekauft, verschwindet die Liste von selbst."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.tempBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.searchAllBtn = Button(p, L["Alle im AH suchen"], CAT_W - 20); p.searchAllBtn:SetPoint("BOTTOMLEFT", 14, 100)
    p.searchAllBtn:SetScript("OnClick", SearchList)
    p.searchAllBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Alle im AH suchen"])
        GameTooltip:AddLine(L["Sucht alle Items dieser Liste. Unter „Suchen“ stehen dann nur diese, mit der benötigten Menge."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.searchAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.newBtn = Button(p, L["Neue Liste"], CAT_W - 20); p.newBtn:SetPoint("BOTTOMLEFT", 14, 66)
    p.renameBtn = Button(p, L["Umbenennen"], CAT_W - 20); p.renameBtn:SetPoint("BOTTOMLEFT", 14, 40)
    p.deleteBtn = Button(p, L["Liste löschen"], CAT_W - 20); p.deleteBtn:SetPoint("BOTTOMLEFT", 14, 14)
    p.newBtn:SetScript("OnClick", function()
        shop.renaming = nil
        GP.Popup("GUILDPRIDE_AH_LIST_NAME", L["Name der neuen Einkaufsliste:"])
    end)
    p.renameBtn:SetScript("OnClick", function()
        local l = CurrentList()
        if l.fav or l.temp then return end
        shop.renaming = l
        GP.Popup("GUILDPRIDE_AH_LIST_NAME", L["Neuer Name der Liste:"])
    end)
    p.deleteBtn:SetScript("OnClick", function()
        local l = CurrentList()
        if l.fav then return end
        shop.deleting = l
        GP.Popup("GUILDPRIDE_AH_LIST_DELETE", (L["Liste „%s“ löschen?"]):format(l.name))
    end)

    -- rechts: Items der Liste
    local cols = { { L["Item"], CAT_W + 44 }, { L["Menge"], CAT_W + 296 }, { L["Item-ID"], CAT_W + 361 },
                   { L["Preis"], CAT_W + 494 }, { L["Bestand"], CAT_W + 542 } }
    p.total = Label(p, "", "GPFont_Text"); p.total:SetPoint("BOTTOMLEFT", CAT_W + 20, 16)
    for _, c in ipairs(cols) do
        local h = Label(p, c[1], "GPFont_TextBold"); h:SetPoint("TOPLEFT", c[2], -43)
    end
    p.empty = Label(p, "", "GPFont_MutedSmall"); p.empty:SetPoint("TOPLEFT", CAT_W + 20, -64)
    p.rows = {}
    for i = 1, shop.ROWS do
        local row = CreateFrame("Button", nil, p)
        row:SetHeight(shop.ROW_H)
        row:SetPoint("TOPLEFT", CAT_W + 16, -60 - (i - 1) * shop.ROW_H); row:SetPoint("RIGHT", p, "RIGHT", -16, 0)
        Hover(row, i)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(shop.ROW_H - 2, shop.ROW_H - 2); row.icon:SetPoint("LEFT")
        row.name = Label(row, "", "GPFont_TextSmall"); row.name:SetPoint("LEFT", 28, 0); row.name:SetWidth(240)
        row.qtyBox = Edit(row, 50, true); row.qtyBox:SetPoint("LEFT", 282, 0)
        row.qtyBox:SetScript("OnEnterPressed", function() SaveQty(row) end)
        row.qtyBox:SetScript("OnEditFocusLost", function() SaveQty(row) end)
        row.id = Label(row, "", "GPFont_MutedSmall"); row.id:SetPoint("LEFT", 345, 0); row.id:SetWidth(60)
        row.price = Label(row, "", "GPFont_TextSmall"); row.price:SetPoint("LEFT", 410, 0); row.price:SetWidth(110)
        row.have = Label(row, "", "GPFont_MutedSmall"); row.have:SetPoint("LEFT", 526, 0); row.have:SetWidth(90)
        row.price:SetJustifyH("RIGHT")
        row.remove = Button(row, "X", 26); row.remove:SetPoint("RIGHT", -2, 0)
        row.search = Button(row, L["Suchen"], 70); row.search:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
        row.search:SetScript("OnClick", function() SearchItem(row.itemID) end)
        row.alarm = Button(row, L["Alarm"], 54); row.alarm:SetPoint("RIGHT", row.search, "LEFT", -4, 0)
        row.alarm:SetScript("OnClick", function()
            if not row.itemID then return end
            shop.alerting = row.itemID
            GP.Popup("GUILDPRIDE_AH_ALERT", AH.ItemName(row.itemID) or ("#" .. row.itemID))
        end)
        row.alarm:SetScript("OnEnter", function(b)
            local a = row.itemID and AH.Alert(row.itemID)
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(L["Preisalarm"])
            GameTooltip:AddLine(a and (L["Hinweis, sobald es je Stück höchstens %s kostet."]):format(Money(a))
                or L["Klick: Wunschpreis eingeben. Taucht es so billig im Auktionshaus auf, gibt es einen Hinweis."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row.alarm:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.remove:SetScript("OnClick", function()
            if AH.RemoveItem(CurrentList(), row.itemID) then RefreshShop() end
        end)
        row:SetScript("OnClick", function() SearchItem(row.itemID) end)
        row:SetScript("OnEnter", function()
            if not row.itemID then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(row.itemID)
            GameTooltip:AddLine(L["Klick: im Auktionshaus suchen und kaufen"], 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        p.rows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d)
        local list = CurrentList()
        shop.offset = math.max(0, math.min(shop.offset - d * 3, math.max(0, #list.items - shop.ROWS)))
        RefreshShop()
    end)
    -- Umschalt+Klick auf ein Item trägt die ID ins Feld ein (wie in den Chat)
    GP.OnLink(function(link)
        local id = type(link) == "string" and link:match("item:(%d+)")
        if id and p:IsShown() and p.idBox:HasFocus() then p.idBox:Insert(id .. " ") end
    end)
    return p
end

---------------------------------------------------------------------
-- Verkaufen
---------------------------------------------------------------------
local function TagText(tag, key)
    if tag == "own" then return L["eigener Preis"] end
    if tag == "server" then return L["Serverpreis"] end
    if tag == "old" then
        local _, t = AH.PriceFor(key)
        local h = t and math.floor((GetServerTime() - t) / 3600) or 0
        return h >= 24 and (L["alt (vor %d Tagen)"]):format(math.floor(h / 24)) or (L["alt (vor %d Std.)"]):format(h)
    end
    if tag == "fresh" then return L["aktuell günstigstes Angebot −1 Kupfer"] end
    return L["kein Preis bekannt"]
end

-- Preis-Eingabe: eigene Felder Gold/Silber/Kupfer (Blizzards Geld-Eingabe fehlt in manchen Clients)
local function SetPrice(copper)
    local s = panel.sell
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    sell.setting = true
    s.gold:SetText(tostring(math.floor(copper / 10000)))
    s.silver:SetText(tostring(math.floor(copper / 100) % 100))
    s.copper:SetText(tostring(copper % 100))
    sell.setting = nil
end

local function GetPrice()
    local s = panel.sell
    local function N(e) return tonumber(e:GetText()) or 0 end
    return N(s.gold) * 10000 + N(s.silver) * 100 + N(s.copper)
end

local function Qty()
    local info = sell.info
    if not info or not info.commodity then return 1 end
    return tonumber(panel.sell.qty:GetText()) or 0
end

local function UpdateDeposit()
    local s = panel and panel.sell
    if not s then return end
    local dep = sell.info and AH.Deposit(sell.info, math.max(1, Qty()), sell.duration)
    s.deposit:SetText(dep and (L["Einzahlung: %s"]):format(Money(dep)) or "")
end

local RefreshOffers

-- Eigener Preis gegen den Verlauf (GuildPrideAHHistory.lua): ungewöhnlich hoch oder niedrig?
local function UpdatePriceHint()
    local s = panel and panel.sell
    if not (s and s.priceHint) then return end
    local kind, pct
    if sell.info and AH.PriceHint then kind, pct = AH.PriceHint(sell.info.key, GetPrice()) end
    s.priceHint:SetText(kind and AH.HintText(kind, pct) or "")
end
U.UpdatePriceHint = UpdatePriceHint

local function ApplySuggestion()
    if not sell.info then return end
    local key = sell.info.key
    -- immer zuerst der niedrigste Preis, der gerade im Auktionshaus steht
    local low = sell.loaded and AH.LowestSellPrice(AH.CurrentOffers(sell.info))
    local p, tag
    if low then p, tag = low, "fresh" else p, tag = AH.Suggest(key, nil, GetServerTime()) end
    if not sell.manual then SetPrice(p) end
    panel.sell.tag:SetText(TagText(p and tag, key))
    UpdatePriceHint()
end

local function ClearSell()
    sell.info, sell.manual, sell.pending = nil, nil, nil
    local s = panel.sell
    s.item.icon:SetTexture(nil)
    s.item.IconBorder:Hide()
    s.itemName:SetText(L["Item rechts aus „Deine Taschen“ wählen oder hierher ziehen"])
    s.itemName:SetTextColor(unpack(GP.Palette.goldLight))
    s.itemSub:SetText("")
    s.tag:SetText(""); s.deposit:SetText(""); s.single:SetText(""); s.qtyRow:Hide()
    SetPrice(0)
    UpdatePriceHint()
    if RefreshOffers then RefreshOffers() end
end

-- Item-Karte: großes Symbol mit Qualitätsrahmen, Name in Qualitätsfarbe, Menge, Stufe, Händlerpreis
local function ShowItemCard(info)
    local s = panel.sell
    s.item.icon:SetTexture(AH.ItemIcon(info.itemID))
    local name, _, quality, level, _, _, _, _, _, _, vendor = AH.ItemInfo(info.link or info.itemID)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    s.itemName:SetText(name or info.link or ("#" .. info.itemID))
    if color then
        s.itemName:SetTextColor(color.r, color.g, color.b)
        s.item.IconBorder:SetVertexColor(color.r, color.g, color.b); s.item.IconBorder:Show()
    else
        s.itemName:SetTextColor(1, 1, 1); s.item.IconBorder:Hide()
    end
    local have = 0
    for _, e in ipairs(AH.BagItems()) do if e.key == info.key then have = e.count end end
    local parts = { (L["In den Taschen: %d"]):format(have) }
    local recipe = AH.RecipeText(info.itemID)
    if recipe then parts[#parts + 1] = recipe
    elseif type(level) == "number" and level > 1 then parts[#parts + 1] = (L["Stufe %d"]):format(level) end
    if type(vendor) == "number" and vendor > 0 then parts[#parts + 1] = (L["Händler: %s"]):format(Money(vendor)) end
    s.itemSub:SetText(table.concat(parts, "  ·  "))
end

local function SelectItem(loc)
    local info = loc and AH.SellInfo(loc)
    if not info then return end
    local s = panel.sell
    sell.info, sell.manual, sell.loaded = info, nil, nil
    AH.lastSeen[info.key] = nil          -- nur frische Angebote zählen
    ShowItemCard(info)
    if info.commodity then
        s.qtyRow:Show()
        s.qty:SetText(tostring(info.max))
        s.max:SetText((L["Max. %d"]):format(info.max))
        s.single:SetText("")
    else
        s.qtyRow:Hide()
        s.single:SetText(L["Ausrüstung wird einzeln eingestellt."])
    end
    ApplySuggestion()
    UpdateDeposit()
    RefreshOffers()
    AH.RequestPrice(info)
end

local function DropItem()
    local loc = C_Cursor and C_Cursor.GetCursorItem and C_Cursor.GetCursorItem()
    ClearCursor()
    SelectItem(loc)
end

local function Post()
    local info = sell.info
    if not info then return end
    local unit, qty = GetPrice(), Qty()
    if not AH.PostModern(info, unit, qty, sell.duration) then
        AH.Print(L["Auktionshaus: Preis und Menge prüfen."])
        return
    end
    sell.pending = { info = info, unit = unit, qty = qty, duration = sell.duration }
end

-- Blizzard warnt (z. B. Preis weit unter Markt): wie im Blizzard-Fenster nachfragen
StaticPopupDialogs["GUILDPRIDE_AH_POST_WARNING"] = {
    text = L["Blizzard warnt bei diesem Angebot. Trotzdem einstellen?"],
    button1 = YES, button2 = NO,
    OnAccept = function()
        local p = sell.pending
        if not p then return end
        if p.info.commodity and C_AuctionHouse.ConfirmPostCommodity then
            C_AuctionHouse.ConfirmPostCommodity(p.info.loc, p.duration, p.qty, p.unit)
        elseif C_AuctionHouse.ConfirmPostItem then
            C_AuctionHouse.ConfirmPostItem(p.info.loc, p.duration, 1, nil, p.unit)
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Angebote, die gerade im Auktionshaus stehen: Klick übernimmt den Preis −1 Kupfer
RefreshOffers = function()
    local p = panel and panel.sell
    if not p or not p.offerRows then return end
    local list = sell.info and AH.CurrentOffers(sell.info) or {}
    if sell.info and #list == 0 then
        p.offerEmpty:SetText(sell.loaded and L["Keine Angebote im Auktionshaus."] or L["Noch keine Angebote geladen."])
    else
        p.offerEmpty:SetText("")
    end
    for i, row in ipairs(p.offerRows) do
        local o = list[i]
        row.offer = o
        if not o then row:Hide() else
            row:Show()
            row.price:SetText(Money(o.unit))
            row.qty:SetText((L["%d Stück"]):format(o.qty))
            row.mine:SetText(OfferTag(sell.info.key, o))
        end
    end
    p.offerMore:SetText(#list > OFFER_ROWS and (L["+%d weitere"]):format(#list - OFFER_ROWS) or "")
end

local function MakeOfferList(p, y)
    local title = Label(p, L["Gerade im Auktionshaus"], "GPFont_Normal"); title:SetPoint("TOPLEFT", 20, y)
    local hint = Label(p, L["Klick übernimmt den Preis −1 Kupfer."], "GPFont_MutedSmall")
    hint:SetPoint("LEFT", title, "RIGHT", 10, 0)
    p.offerEmpty = Label(p, "", "GPFont_MutedSmall"); p.offerEmpty:SetPoint("TOPLEFT", 24, y - 22)
    p.offerRows = {}
    for i = 1, OFFER_ROWS do
        local row = CreateFrame("Button", nil, p)
        row:SetSize(400, OFFER_H)
        row:SetPoint("TOPLEFT", 20, y - 20 - (i - 1) * OFFER_H)
        Hover(row, i)
        row.price = Label(row, "", "GPFont_TextSmall"); row.price:SetPoint("LEFT", 4, 0); row.price:SetWidth(150)
        row.price:SetJustifyH("RIGHT")
        row.qty = Label(row, "", "GPFont_TextSmall"); row.qty:SetPoint("LEFT", 180, 0); row.qty:SetWidth(110)
        row.mine = Label(row, "", "GPFont_MutedSmall"); row.mine:SetPoint("LEFT", 300, 0)
        row:SetScript("OnClick", function()
            local o = row.offer
            if not o or not sell.info then return end
            SetPrice(o.mine and o.unit or math.max(1, o.unit - 1))
            sell.manual = true
            UpdateDeposit()
            UpdatePriceHint()
        end)
        row:Hide()
        p.offerRows[i] = row
    end
    p.offerMore = Label(p, "", "GPFont_MutedSmall")
    p.offerMore:SetPoint("TOPLEFT", 24, y - 22 - OFFER_ROWS * OFFER_H)
end

-- Taschen-Liste rechts: alle handelbaren Items, Klick wählt das Item zum Verkaufen
local function RefreshBags()
    local p = panel and panel.sell
    if not p or not p:IsShown() then return end
    bagItems = AH.BagItems()
    bagOffset = math.max(0, math.min(bagOffset, #bagItems - BAG_ROWS))
    p.bagTitle:SetText((L["Deine Taschen (%d)"]):format(#bagItems))
    for i, row in ipairs(p.bagRows) do
        local e = bagItems[bagOffset + i]
        row.entry = e
        if not e then row:Hide() else
            row:Show()
            row.icon:SetTexture(e.icon or AH.ItemIcon(e.itemID))
            row.name:SetText(("%s |cffffffffx%d|r"):format(e.link or e.name or "?", e.count)
                .. (AH.WasPosted(e.key) and (" |cff66ccff" .. L["(zurück)"] .. "|r") or ""))
            local price = AH.PriceFor(e.key)
            row.price:SetText(price and Money(price) or "|cff808080–|r")
            row.selected:SetShown(sell.info ~= nil and sell.info.key == e.key)
        end
    end
end

-- Zurückgekommene Items nacheinander zum Einstellen wählen (mit aktuellem Preisvorschlag)
local function NextReturned()
    for _, e in ipairs(AH.BagItems()) do
        if e.loc and AH.WasPosted(e.key) then
            SelectItem(e.loc); RefreshBags()
            Status((L["Zurückgekommen: %s – Preis prüfen und „Einstellen“ klicken."]):format(e.name or "?"))
            return true
        end
    end
    sell.returning = nil
    Status(L["Keine zurückgekommenen Items in den Taschen."])
    return false
end

local function MakeBagList(p)
    p.bagTitle = Label(p, "", "GPFont_Normal")
    p.bagTitle:SetPoint("TOPLEFT", p, "TOP", 10, -16)
    p.returnBtn = Button(p, L["Zurückgekommene einstellen"], 190); p.returnBtn:SetPoint("TOPRIGHT", -16, -12)
    p.returnBtn:SetScript("OnClick", function() sell.returning = true; NextReturned() end)
    p.returnBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["Zurückgekommene einstellen"])
        GameTooltip:AddLine(L["Wählt nacheinander die Items, die du schon einmal eingestellt hattest und die wieder in den Taschen liegen (z. B. unverkauft per Post zurück). Klick auf eine Zeile wählt ein Item von Hand."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.returnBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.tipsBtn = Button(p, L["Tipps"], 60); p.tipsBtn:SetPoint("RIGHT", p.returnBtn, "LEFT", -6, 0)
    p.tipsBtn:SetScript("OnClick", function() ShowMode("tips") end)
    p.tipsBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["Gute Zeitpunkte zum Verkaufen"])
        GameTooltip:AddLine(L["Was in Taschen und Bank gerade mindestens 25 % über dem Schnitt der letzten Tage liegt."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p.tipsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.bagRows = {}
    for i = 1, BAG_ROWS do
        local row = CreateFrame("Button", nil, p)
        row:SetHeight(BAG_H)
        row:SetPoint("TOPLEFT", p, "TOP", 6, -38 - (i - 1) * BAG_H)
        row:SetPoint("RIGHT", p, "RIGHT", -16, 0)
        Hover(row, i)
        row.selected = row:CreateTexture(nil, "BACKGROUND")
        row.selected:SetAllPoints(); GP.Paint(row.selected, "accent", 0.22); row.selected:Hide()
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(BAG_H - 2, BAG_H - 2); row.icon:SetPoint("LEFT")
        row.name = Label(row, "", "GPFont_TextSmall")
        row.name:SetPoint("LEFT", 24, 0); row.name:SetPoint("RIGHT", -112, 0)
        row.price = Label(row, "", "GPFont_TextSmall"); row.price:SetPoint("RIGHT"); row.price:SetWidth(108)
        row.price:SetJustifyH("RIGHT")
        row:SetScript("OnClick", function()
            if row.entry then SelectItem(row.entry.loc); RefreshBags() end
        end)
        row:SetScript("OnEnter", function()
            if not row.entry then return end
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(row.entry.link); GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p.bagRows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d)
        bagOffset = math.max(0, math.min(bagOffset - d * 3, math.max(0, #bagItems - BAG_ROWS)))
        RefreshBags()
    end)
end

local function MakeSellPane()
    local p = Pane()
    Section(p, { "TOPLEFT", "TOPLEFT", 8, -4 }, { "BOTTOMRIGHT", "TOPLEFT", 490, -254 })
    Section(p, { "TOPLEFT", "TOPLEFT", 8, -258 }, { "BOTTOMRIGHT", "BOTTOMLEFT", 490, 8 }, 20)
    Section(p, { "TOPLEFT", "TOP", 0, -8 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", -10, 8 }, 24)
    local card = CreateFrame("Frame", nil, p, "BackdropTemplate")
    card:SetSize(410, 70); card:SetPoint("TOPLEFT", 14, -10)
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    local face, rim = GP.Palette.card, GP.Palette.edgeButton
    card:SetBackdropColor(face[1], face[2], face[3], 1); card:SetBackdropBorderColor(rim[1], rim[2], rim[3], 1)
    local item = CreateFrame("Button", nil, card)
    item:SetSize(52, 52); item:SetPoint("LEFT", 9, 0)
    local bg = item:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); GP.Paint(bg, "field")
    item.icon = item:CreateTexture(nil, "ARTWORK"); item.icon:SetAllPoints()
    item.IconBorder = item:CreateTexture(nil, "OVERLAY")
    item.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame"); item.IconBorder:SetAllPoints(); item.IconBorder:Hide()
    item:RegisterForDrag("LeftButton")
    item:SetScript("OnReceiveDrag", DropItem)
    item:SetScript("OnClick", function() if GetCursorInfo() then DropItem() end end)
    item:SetScript("OnEnter", function()
        if not sell.info or not sell.info.link then return end
        GameTooltip:SetOwner(item, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(sell.info.link); GameTooltip:Show()
    end)
    item:SetScript("OnLeave", function() GameTooltip:Hide() end)
    card:EnableMouse(true)
    card:SetScript("OnReceiveDrag", DropItem)
    card:SetScript("OnMouseUp", function() if GetCursorInfo() then DropItem() end end)
    p.item = item
    p.itemName = Label(card, "", "GPFont_Large"); p.itemName:SetPoint("TOPLEFT", item, "TOPRIGHT", 12, -2)
    p.itemName:SetWidth(330); p.itemName:SetWordWrap(false)
    p.itemSub = Label(card, "", "GPFont_TextSmall"); p.itemSub:SetPoint("TOPLEFT", p.itemName, "BOTTOMLEFT", 0, -4)
    p.tag = Label(card, "", "GPFont_MutedSmall"); p.tag:SetPoint("TOPLEFT", p.itemSub, "BOTTOMLEFT", 0, -3)

    local y = -94
    local function Row(text)
        local fs = Label(p, text); fs:SetPoint("TOPLEFT", 20, y); y = y - 34
        return fs
    end
    local priceLabel = Row(L["Stückpreis"])
    local function Coin(prev, icon)
        local e = Edit(p, prev and 34 or 56, true)
        if prev then e:SetPoint("LEFT", prev.icon, "RIGHT", 8, 0) else e:SetPoint("LEFT", priceLabel, "LEFT", 120, 0) end
        e.icon = p:CreateTexture(nil, "ARTWORK"); e.icon:SetSize(14, 14)
        e.icon:SetTexture("Interface\\MoneyFrame\\UI-" .. icon .. "Icon"); e.icon:SetPoint("LEFT", e, "RIGHT", 2, 0)
        e:SetScript("OnTextChanged", function()
            if not sell.setting then sell.manual = true; UpdatePriceHint() end
        end)
        return e
    end
    p.gold = Coin(nil, "Gold")
    p.silver = Coin(p.gold, "Silver")
    p.copper = Coin(p.silver, "Copper")
    -- Hinweis aus dem Preisverlauf: ungewöhnlich hoch oder niedrig
    p.priceHint = Label(p, "", "GPFont_TextBold")
    p.priceHint:SetPoint("LEFT", p.copper.icon, "RIGHT", 10, 0)
    p.priceHint:SetWidth(145); p.priceHint:SetWordWrap(true)

    p.qtyRow = CreateFrame("Frame", nil, p)
    p.qtyRow:SetSize(380, 24); p.qtyRow:SetPoint("TOPLEFT", 20, y + 6)
    local qtyLabel = Label(p.qtyRow, L["Menge"]); qtyLabel:SetPoint("LEFT")
    p.qty = Edit(p.qtyRow, 60, true); p.qty:SetPoint("LEFT", 126, 0)
    p.qty:SetScript("OnTextChanged", UpdateDeposit)
    p.max = Label(p.qtyRow, "", "GPFont_MutedSmall"); p.max:SetPoint("LEFT", p.qty, "RIGHT", 10, 0)
    p.qtyRow:Hide()
    p.single = Label(p, "", "GPFont_MutedSmall"); p.single:SetPoint("TOPLEFT", 20, y)
    y = y - 34

    local durLabel = Row(L["Dauer"])
    p.dur = {}
    for i, d in ipairs(DURATIONS) do
        local b = Button(p, (L["%s Std."]):format(d[2]), 70)
        b:SetPoint("LEFT", durLabel, "LEFT", 120 + (i - 1) * 76, 0)
        b:SetScript("OnClick", function()
            sell.duration = d[1]
            for j, o in ipairs(p.dur) do o:SetEnabled(j ~= i) end
            UpdateDeposit()
        end)
        b:SetEnabled(d[1] ~= sell.duration)
        p.dur[i] = b
    end
    p.deposit = Label(p, "", "GPFont_TextSmall"); p.deposit:SetPoint("TOPLEFT", 20, y)
    local post = Button(p, L["Einstellen"], 140)
    post:SetPoint("TOPLEFT", 20, y - 30)
    post:SetScript("OnClick", Post)
    MakeOfferList(p, y - 66)
    MakeBagList(p)
    return p
end

---------------------------------------------------------------------
-- Eigenes Fenster und Knopf neben dem X des Auktionshauses
---------------------------------------------------------------------
ShowMode = function(m)
    mode = m
    panel.search:SetShown(m == "search")
    panel.lists:SetShown(m == "list")
    panel.orders:SetShown(m == "orders")
    panel.modeOrders:SetEnabled(m ~= "orders")
    panel.modeList:SetEnabled(m ~= "list")
    panel.sell:SetShown(m == "sell")
    panel.scan:SetShown(m == "scan")
    panel.own:SetShown(m == "own")
    panel.tips:SetShown(m == "tips")
    panel.modeOwn:SetEnabled(m ~= "own")
    panel.modeSearch:SetEnabled(m ~= "search")
    panel.modeSell:SetEnabled(m ~= "sell")
    panel.modeScan:SetEnabled(m ~= "scan")
    -- der offene Reiter ist zwar gesperrt, soll aber golden aussehen statt grau
    for key, b in pairs({ search = panel.modeSearch, sell = panel.modeSell, own = panel.modeOwn, list = panel.modeList,
        orders = panel.modeOrders, scan = panel.modeScan }) do
        GP.Kit.SetActive(b, key == m)
        if key == m and b.gpBg then GP.PaintEnabled(b.gpBg, true) end
        b:SetDisabledFontObject(GPFont_ButtonActive)
    end
    Status("")
    if m == "search" then RefreshCategories(); RefreshList() elseif m == "scan" then U.RefreshScan() elseif m == "sell" then RefreshBags()
    elseif m == "list" then RefreshShop()
    elseif m == "tips" then U.RefreshTips()
    elseif m == "orders" then AH.RequestOrders(); U.RefreshOrders()
    elseif m == "own" then U.RefreshOwn(); if AH.QueryOwned() then Status(L["Lade deine Auktionen …"]) end end
end

U.ShowMode = ShowMode

-- Blizzards Fenster unsichtbar machen statt schließen (Schließen beendet die Sitzung)
local hidden, saved, switching = false, nil, false
local function HideBlizzard()
    if hidden or not AuctionHouseFrame then return end
    saved = { scale = AuctionHouseFrame:GetScale(), alpha = AuctionHouseFrame:GetAlpha() }
    hidden = true
    AuctionHouseFrame:SetAlpha(0)
    AuctionHouseFrame:SetScale(0.001)   -- winzig: nichts davon lässt sich mehr anklicken
end

local function RestoreBlizzard()
    if not hidden then return end
    hidden = false
    AuctionHouseFrame:SetScale(saved and saved.scale or 1)
    AuctionHouseFrame:SetAlpha(saved and saved.alpha or 1)
end

-- Standard ist Blizzards Auktionshaus; erst wer einmal auf „GuildPride“ klickt, bekommt
-- beim Öffnen das GuildPride-Fenster (ahGuildPride = true), bis er wieder Blizzard wählt.
local function Remember(blizzard)
    if type(GuildPrideDB) == "table" then GuildPrideDB.ahGuildPride = not blizzard end
end

-- remember = false: nur dieses Mal (z. B. Zutaten-Suche aus dem Berufsfenster), die Wahl bleibt
local function ShowGuildPride(remember)
    if remember ~= false then Remember(false) end
    HideBlizzard()
    if not panel.moved then
        panel:ClearAllPoints()
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
    panel:Show()
    ShowMode(mode)
end

-- remember = false: nur kurz (z. B. zum Kaufen), die Wahl bleibt GuildPride
ShowBlizzard = function(remember)
    if remember ~= false then Remember(true) end
    switching = true
    panel:Hide()
    switching = false
    RestoreBlizzard()
end

-- X oder ESC am GuildPride-Fenster: das ganze Auktionshaus schließen wie bei Blizzard
local function OnWindowHide()
    if switching or not hidden then return end
    RestoreBlizzard()
    if HideUIPanel then HideUIPanel(AuctionHouseFrame) end
end

local function MakeButton()
    local b = Skin(CreateFrame("Button", "GuildPrideAHOpenButton", AuctionHouseFrame, "UIPanelButtonTemplate"))
    b:SetSize(96, 20); b:SetText("GuildPride")
    local close = AuctionHouseFrame.CloseButton
    if close then b:SetPoint("RIGHT", close, "LEFT", -4, 0)
    else b:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -30, -2) end
    -- Über Blizzards Rahmen und Titelleiste legen, sonst verdecken die den Knopf
    b:SetFrameStrata("HIGH")
    b:SetFrameLevel(AuctionHouseFrame:GetFrameLevel() + 50)
    b:Show()
    b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        ShowGuildPride()
    end)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["GuildPride – Auktionshaus"])
        GameTooltip:AddLine(L["Zum GuildPride-Auktionshaus wechseln."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Ganz ausschalten: Einstellungen › Auktionshaus oder /gp ah aus."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function Build()
    panel = CreateFrame("Frame", "GuildPrideAHWindow", UIParent, "BackdropTemplate")
    U.panel = panel
    panel:SetSize(WIN_W, WIN_H)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    if GP.SkinDialog then GP.SkinDialog(panel) end   -- Goldrahmen wie das Gildenfenster
    GP.Kit.Band(panel, 48)
    panel:SetFrameStrata("HIGH")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    GP.Kit.KeepPosition(panel, "GuildPrideAHWindow")
    panel.moved = GP.Kit.SavedPosition("GuildPrideAHWindow") ~= nil   -- sonst rückt ShowGuildPride es in die Mitte
    panel:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing(); f.moved = true
        GP.Kit.SavePosition(f, "GuildPrideAHWindow")
    end)
    panel:SetScript("OnHide", OnWindowHide)
    panel:Hide()
    tinsert(UISpecialFrames, "GuildPrideAHWindow")   -- ESC schließt

    local title = Label(panel, L["GuildPride – Auktionshaus"], "GPFont_Large")
    title:SetPoint("TOPLEFT", 20, -16)
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    if GP.SkinClose then GP.SkinClose(close) end
    panel.blizzard = Button(panel, L["Blizzard-AH"], 110)
    panel.blizzard:SetPoint("RIGHT", close, "LEFT", -4, 0)
    panel.blizzard:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        ShowBlizzard()
    end)
    panel.blizzard:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["Blizzard-Auktionshaus"])
        GameTooltip:AddLine(L["Zurück zu Blizzards Auktionshaus. Der Knopf „GuildPride“ dort bringt dich wieder hierher."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Ganz ausschalten: Einstellungen › Auktionshaus oder /gp ah aus."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    panel.blizzard:SetScript("OnLeave", function() GameTooltip:Hide() end)

    panel.modeSearch = Button(panel, L["Suchen"], 76); panel.modeSearch:SetPoint("LEFT", title, "RIGHT", 14, 0)
    -- Reihenfolge: Suchen · Verkaufen · Meine Auktionen · Einkaufsliste · Aufträge · Scanner
    panel.modeSell = Button(panel, L["Verkaufen"], 82); panel.modeSell:SetPoint("LEFT", panel.modeSearch, "RIGHT", 5, 0)
    panel.modeOwn = Button(panel, L["Meine Auktionen"], 124); panel.modeOwn:SetPoint("LEFT", panel.modeSell, "RIGHT", 5, 0)
    panel.modeList = Button(panel, L["Einkaufsliste"], 100); panel.modeList:SetPoint("LEFT", panel.modeOwn, "RIGHT", 5, 0)
    panel.modeOrders = Button(panel, L["Aufträge"], 80); panel.modeOrders:SetPoint("LEFT", panel.modeList, "RIGHT", 5, 0)
    panel.modeScan = Button(panel, L["Scanner"], 74); panel.modeScan:SetPoint("LEFT", panel.modeOrders, "RIGHT", 5, 0)
    panel.modeOrders:SetScript("OnClick", function() ShowMode("orders") end)
    panel.modeList:SetScript("OnClick", function() ShowMode("list") end)
    panel.modeOwn:SetScript("OnClick", function() ShowMode("own") end)
    panel.modeSearch:SetScript("OnClick", function() ShowMode("search") end)
    panel.modeSell:SetScript("OnClick", function() ShowMode("sell") end)
    panel.modeScan:SetScript("OnClick", function() ShowMode("scan") end)
    panel.status = Label(panel, "", "GPFont_TextSmall")
    panel.status:SetPoint("TOPRIGHT", -20, -42); panel.status:SetJustifyH("RIGHT")   -- unter der Titelleiste, rechts

    -- Inhalt unter der Titelzeile
    panel.content = CreateFrame("Frame", nil, panel)
    panel.content:SetPoint("TOPLEFT", 0, -20); panel.content:SetPoint("BOTTOMRIGHT", 0, 8)
    panel.search = MakeSearchPane()
    panel.sell = MakeSellPane()
    panel.scan = U.MakeScanPane()
    panel.own = U.MakeOwnPane()
    panel.tips = U.MakeTipsPane()
    panel.lists = MakeShopPane()
    panel.orders = U.MakeOrdersPane()
    ClearSell()
    ShowMode(mode)
    panel:Hide()

    button = MakeButton()
end

local function Setup()
    if button or setupError or not AuctionHouseFrame or not AH.IsModern() or not AH.Opt("ahTab") then return end
    local ok, err = pcall(Build)
    if not ok then
        setupError = tostring(err)
        AH.Print((L["Auktionshaus: GuildPride-Fenster konnte nicht aufgebaut werden: %s"]):format(setupError))
    end
end

-- Zustand für /gp ah status
function AH.ModernTabState()
    if not AH.IsModern() then return nil end
    if setupError then return (L["Fehler: %s"]):format(setupError) end
    if not button then return AH.Opt("ahTab") and L["noch nicht aufgebaut (Auktionshaus öffnen)"] or L["aus"] end
    return panel and (panel:IsShown() and L["offen"] or L["bereit"]) or L["unvollständig"]
end

function AH._ModernTab() return button, panel end   -- für Tests und /gp ah status

-- /gp ah fenster: Fenster auch ohne Knopf öffnen
function AH.ToggleWindow()
    if not AH.IsModern() or not AH.Opt("ahTab") or not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return false end
    Setup()
    if not panel then return false end
    if panel:IsShown() then ShowBlizzard() else ShowGuildPride() end
    return true
end

-- Eigenes Fenster an/aus (Einstellungen, /gp ah an|aus) – wirkt sofort, auch bei offenem Auktionshaus.
-- Aus: Blizzards Auktionshaus ganz ohne GuildPride-Fenster und ohne Knopf. Preise im Tooltip,
-- Mitlesen und Teilen laufen weiter.
function AH.SetModernUI(on)
    if type(GuildPrideDB) == "table" then GuildPrideDB.ahTab = on and true or false end
    if on then
        Setup()
        if button then button:Show() end
    else
        if panel and (panel:IsShown() or hidden) then ShowBlizzard(false) end
        if button then button:Hide() end
    end
end

-- Beim Öffnen bleibt Blizzards Fenster; GuildPride ersetzt es nur, wenn der Spieler zuletzt
-- selbst GuildPride gewählt hat (Knopf „GuildPride“) und es nicht ausgeschaltet ist
local function OnAuctionHouseShow()
    Setup()
    if button then button:SetShown(AH.Opt("ahTab") and true or false) end
    if panel and AH.Opt("ahTab") and GuildPrideDB and GuildPrideDB.ahGuildPride == true then ShowGuildPride() end
end
AH.Listen("AUCTION_HOUSE_SHOW", function()
    if AuctionHouseFrame then OnAuctionHouseShow() else C_Timer.After(0, OnAuctionHouseShow) end
end)

-- Nur bestimmte Items suchen (Rezept-Zutaten, Einkaufsliste) und unter „Suchen“ zeigen.
-- need = { [itemID] = benötigte Menge } erscheint in der Zeile. Braucht das offene Auktionshaus.
function AH.ShowItemSearch(ids, need, title)
    if not AH.IsModern() or not AH.Opt("ahTab") or not AH.IsOpen() then return false end
    Setup()
    if not panel then return false end
    if not panel:IsShown() then ShowGuildPride(false) end
    ShowMode("search")
    CloseDetail()
    offset = 0
    if not AH.SearchItems(ids) then return false end
    searchNeed = need or {}
    shop.searchTitle = title
    RefreshList()
    return true
end

-- Fortschritt der Item-Suche im Status zeigen
AH.onMultiUpdate = function(st)
    if not (panel and panel:IsShown() and mode == "search" and st) then return end
    RefreshList()
    local title = shop.searchTitle and (shop.searchTitle .. ": ") or ""
    if not st.done then
        Status(title .. (L["suche %d von %d …"]):format(st.total - #st.queue, st.total))
        return
    end
    local names = {}
    for _, id in ipairs(st.missing) do names[#names + 1] = AH.ItemName(id) or ("#" .. id) end
    Status(title .. (#names == 0 and L["alles gefunden."]
        or (L["nicht im Auktionshaus: %s"]):format(table.concat(names, ", "))))
end

-- Einkaufslisten wurden von außen geändert (Berufsfenster)
function AH.ListsChanged()
    if panel and panel:IsShown() and mode == "list" then RefreshShop() end
end

local function OnBrowse()
    if panel and panel:IsShown() and mode == "search" then
        if not AH.MultiState() then Status(#AH.BrowseRows() == 0 and L["Nichts gefunden."] or "") end
        RefreshList()
    end
end
AH.Listen("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", OnBrowse)
AH.Listen("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", OnBrowse)
AH.Listen("ITEM_KEY_ITEM_INFO_RECEIVED", function() if panel and panel:IsShown() then RefreshList() end end)
AH.Listen("GET_ITEM_INFO_RECEIVED", function() if panel and panel:IsShown() and mode == "list" then RefreshShop() end end)

local function OnSellPrice()
    if panel and panel:IsShown() and mode == "sell" and sell.info then
        sell.loaded = true
        ApplySuggestion(); RefreshOffers(); RefreshBags()
    end
end
AH.Listen("COMMODITY_SEARCH_RESULTS_UPDATED", OnSellPrice)
AH.Listen("ITEM_SEARCH_RESULTS_UPDATED", OnSellPrice)

-- Kaufansicht: Ergebnisse zeigen; ob Ware oder Einzel-Item, verrät das Ereignis
AH.Listen("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
    if not buy.info or buy.info.itemID ~= itemID then return end
    buy.info.commodity, buy.loaded = true, true
    RefreshDetail()
end)
AH.Listen("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
    if not buy.info or type(itemKey) ~= "table" or itemKey.itemID ~= buy.info.itemID then return end
    buy.info.commodity, buy.loaded = false, true
    RefreshDetail()
end)
AH.Listen("COMMODITY_PRICE_UPDATED", OnCommodityPrice)
AH.Listen("COMMODITY_PRICE_UNAVAILABLE", function()
    if buy.pending then buy.pending = nil; Status(L["Preis nicht mehr verfügbar – bitte erneut versuchen."]) end
end)
AH.Listen("COMMODITY_PURCHASE_SUCCEEDED", OnBought)
AH.Listen("AUCTION_HOUSE_PURCHASE_COMPLETED", OnBought)
AH.Listen("COMMODITY_PURCHASE_FAILED", function()
    buy.lastBuy = nil   -- sonst hakte der nächste fremde Kauf dieses Item ab
    Status(L["Kauf fehlgeschlagen."])
end)
AH.Listen("OWNED_AUCTIONS_UPDATED", function()
    if panel and panel:IsShown() and mode == "own" then Status(""); U.RefreshOwn() end
end)
AH.Listen("AUCTION_CANCELED", function()
    if not panel or not panel:IsShown() or mode ~= "own" then return end
    Status(L["Auktion abgebrochen."])
    AH.QueryOwned()
end)
AH.Listen("BAG_UPDATE_DELAYED", function()
    if panel and panel:IsShown() and mode == "sell" then RefreshBags() end
    if panel and panel:IsShown() and mode == "tips" then U.RefreshTips() end
end)

AH.Listen("AUCTION_HOUSE_POST_WARNING", function()
    if sell.pending then GP.Popup("GUILDPRIDE_AH_POST_WARNING") end
end)
AH.Listen("AUCTION_HOUSE_AUCTION_CREATED", function()
    local p = sell.pending
    if not p then return end
    -- Den zuvor gesehenen Marktpreis teilen (der eigene Einstellpreis zählt nie)
    AH.Share({ p.info.key })
    AH.MarkPosted(p.info.key)          -- kommt es zurück, wird es unter „Verkaufen“ markiert
    if panel then
        ClearSell(); Status(L["Eingestellt."]); RefreshBags()
        if sell.returning and C_Timer then C_Timer.After(0.3, NextReturned) end   -- Taschen erst aktualisieren lassen
    end
end)

AH.Listen("AUCTION_HOUSE_CLOSED", function()
    buy.pending, buy.confirm, U.own.confirm = nil, nil, nil
    buy.lastBuy = nil
    RestoreBlizzard()   -- zuerst, damit das Ausblenden unten das Auktionshaus nicht erneut schließt
    if panel then panel:Hide() end
    sell.pending = nil
end)
