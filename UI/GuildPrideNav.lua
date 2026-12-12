-- GuildPride: Navigation im Hauptfenster – aufklappbare Gruppen in der Seitenleiste
-- Ein Eintrag ist entweder eine Seite (entsteht mit ns.AddTab, Schlüssel = deren Ordnung) oder ein
-- Aufruf aus Nav.EXTRA, der ein vorhandenes Fenster öffnet. Rechte, Stufen und „Menü anpassen“
-- (GuildPrideDB.menu) prüft GuildPrideUI.lua; hier stehen nur Gruppen, Anordnung und Aussehen.
-- Auf- und zugeklappt merkt sich GuildPrideDB.uiNav[Gruppe] = true/false.
-- Die Weltkarte fehlt hier mit Absicht: Öffnet ein Addon sie, kann Blizzards geparktes Gildenfenster
-- dabei zugehen, und dann sperrt das Spiel die Gildeneinladung (siehe GuildPrideInvite.lua).
-- Muss vor GuildPrideUI.lua geladen sein.
local ADDON, ns = ...
local L = ns.L
local Nav = {}
ns.Nav = Nav

-- Höhe eines Eintrags und einer Gruppe; enger in der kompakten Ansicht
local function ItemH() return ns.Compact and ns.Compact() and 22 or 26 end
local function GroupH() return ns.Compact and ns.Compact() and 24 or 28 end
local SETTINGS_H = 82   -- Streifen unten: Einstellungen und Version

Nav.GROUPS = {
    { key = "fav",    label = L["Favoriten"],     open = true, items = {} },   -- GuildPrideDB.uiFavorites
    { key = "gilde",  label = L["Gilde"],         open = true, items = { "10", "members", "apps", "80", "70", "60", "65", "24" } },
    { key = "komm",   label = L["Kommunikation"], open = true, items = { "20", "messenger", "22" } },
    { key = "aktiv",  label = L["Aktivitäten"],   open = true, items = { "30", "56", "57", "46", "47", "48", "45", "40" } },
    { key = "handel", label = L["Handel"],        items = { "55", "orders", "ah" } },
    { key = "welt",   label = L["Welt"],          items = { "54", "travel", "rares" } },
    { key = "werk",   label = L["Werkzeuge"],     items = { "dkp", "84", "50", "85", "58" } },
}
local byGroup = {}
for _, g in ipairs(Nav.GROUPS) do byGroup[g.key] = g end

-- Einträge, die etwas Vorhandenes öffnen. officer = nur Offiziere, cmd = /gp-Befehl, dessen Stufe
-- (Light/Medium/Max) auch hier gilt, ready = gerade benutzbar? (sonst blass, Klick erklärt warum)
Nav.EXTRA = {
    { key = "members", label = L["Mitglieder"], run = function() ns.ShowMembers(true) end },
    { key = "apps", label = L["Bewerbungen"], officer = true, run = function() ns.ToggleApps() end },
    { key = "messenger", label = L["Nachrichten"], run = function() ns.Messenger.Toggle() end },
    { key = "orders", label = L["Aufträge"], cmd = "ah", run = function() ns.AH.OrdersWindow.Toggle() end },
    { key = "ah", label = L["Auktionshaus"], cmd = "ah",
      ready = function() return AuctionHouseFrame and AuctionHouseFrame:IsShown() and true or false end,
      run = function()
          if not (ns.AH and ns.AH.ToggleWindow and ns.AH.ToggleWindow()) then
              ns.Print(L["Das geht nur beim Auktionator: Öffne zuerst das Auktionshaus."])
          end
      end },
    { key = "travel", label = L["Reisezeit"], cmd = "reise", run = function() ns.Travel.Toggle() end },
    { key = "rares", label = L["Rares"], cmd = "rares", run = function()
        local win = _G.GPRaresWindow
        if win then
            win:SetFrameStrata("DIALOG")   -- über das Gildenfenster
            win:SetShown(not win:IsShown())
        end
    end },
    { key = "dkp", label = L["DKP"], run = function() ns.DKP.Toggle() end },
}

---------------------------------------------------------------------
-- Anordnung
---------------------------------------------------------------------
-- items = alle Einträge (key, defaultOrder), orderOf(eintrag) = eigene Reihenfolge oder nil.
-- → Liste in Anzeige-Reihenfolge; jeder Eintrag bekommt group. Wer eine eigene Reihenfolge hat, wird
-- innerhalb seiner Gruppe danach sortiert, alle anderen behalten ihren Platz. Seiten ohne Gruppe
-- (neue Module) stehen am Ende der letzten.
function Nav.Arrange(items, orderOf)
    local byKey, out = {}, {}
    for _, it in ipairs(items) do byKey[it.key] = it end
    local favs = {}
    for _, g in ipairs(Nav.GROUPS) do
        for _, key in ipairs(g.items) do
            if byKey[key] and Nav.IsFavorite(key) then favs[#favs + 1] = byKey[key]; byKey[key] = nil end
        end
    end
    for gi, g in ipairs(Nav.GROUPS) do
        local list = g.key == "fav" and favs or {}
        for _, key in ipairs(g.items) do
            if byKey[key] then list[#list + 1] = byKey[key]; byKey[key] = nil end
        end
        if gi == #Nav.GROUPS then
            -- Schlüssel einer späteren Gruppe gibt es hier nicht mehr: was übrig ist, hat keine Gruppe
            local rest = {}
            for _, it in pairs(byKey) do rest[#rest + 1] = it end
            table.sort(rest, function(a, b)
                local x, y = a.defaultOrder or 0, b.defaultOrder or 0
                if x ~= y then return x < y end
                return a.key < b.key
            end)
            for _, it in ipairs(rest) do list[#list + 1] = it end
        end
        local slots, moved = {}, {}
        for i, it in ipairs(list) do
            local o = tonumber(orderOf(it))
            if o then
                slots[#slots + 1] = i
                moved[#moved + 1] = { it = it, o = o, i = i }
            end
        end
        table.sort(moved, function(a, b)
            if a.o ~= b.o then return a.o < b.o end
            return a.i < b.i
        end)
        for n, slot in ipairs(slots) do list[slot] = moved[n].it end
        for _, it in ipairs(list) do it.group = g.key; out[#out + 1] = it end
    end
    return out
end

function Nav.GroupLabel(key) return byGroup[key] and byGroup[key].label or "" end

-- Favoriten stehen oben in einer eigenen Gruppe statt in ihrer gewöhnlichen
function Nav.IsFavorite(key)
    local all = type(GuildPrideDB) == "table" and GuildPrideDB.uiFavorites
    return type(all) == "table" and all[key] == true
end
function Nav.SetFavorite(key, on)
    if type(GuildPrideDB) ~= "table" then return end
    if type(GuildPrideDB.uiFavorites) ~= "table" then GuildPrideDB.uiFavorites = {} end
    GuildPrideDB.uiFavorites[key] = on and true or nil
end

function Nav.IsOpen(key)
    local all = type(GuildPrideDB) == "table" and GuildPrideDB.uiNav
    local saved = nil
    if type(all) == "table" then saved = all[key] end
    if type(saved) == "boolean" then return saved end
    return byGroup[key] ~= nil and byGroup[key].open == true
end
function Nav.SetOpen(key, on)
    if type(GuildPrideDB) ~= "table" or not byGroup[key] then return end
    if type(GuildPrideDB.uiNav) ~= "table" then GuildPrideDB.uiNav = {} end
    GuildPrideDB.uiNav[key] = on and true or false
end

---------------------------------------------------------------------
-- Aussehen
---------------------------------------------------------------------
local view   -- { scroll, child, thumb, heads, offset, relayout }
Nav.items = {}

-- Seitenleiste anlegen; relayout = Funktion, die nach dem Auf-/Zuklappen neu anordnet
function Nav.Build(frame, width, top, relayout)
    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 4, -top)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", width - 2, SETTINGS_H)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(width - 6, 10)
    scroll:SetScrollChild(child)
    local thumb = scroll:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(3)
    thumb:Hide()
    ns.Paint(thumb, "accent", 0.7)
    local line = frame:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT", 2, SETTINGS_H - 4)
    line:SetSize(width, 1)
    ns.Paint(line, "accent", 0.25)
    view = { frame = frame, scroll = scroll, child = child, thumb = thumb, heads = {}, offset = 0, width = width, height = 10, relayout = relayout }
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        view.offset = view.offset - delta * ItemH() * 2
        Nav.Scroll()
    end)
    scroll:SetScript("OnSizeChanged", function() Nav.Scroll() end)
    for _, g in ipairs(Nav.GROUPS) do
        local h = CreateFrame("Button", nil, child)
        h:SetSize(width - 6, GroupH())
        h.arrow = h:CreateTexture(nil, "ARTWORK")
        h.arrow:SetSize(14, 14); h.arrow:SetPoint("LEFT", 8, 0)
        h.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
        h.text = h:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
        h.text:SetPoint("LEFT", 26, 0); h.text:SetPoint("RIGHT", -8, 0)
        h.text:SetJustifyH("LEFT"); h.text:SetWordWrap(false)
        local hl = h:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); ns.Paint(hl, "glow", 0.08)
        h:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            Nav.SetOpen(g.key, not Nav.IsOpen(g.key))
            view.relayout()
        end)
        view.heads[g.key] = h
    end
end

-- Ein Eintrag der Leiste. fixed = steht fest unten (Einstellungen)
function Nav.Item(key, label, order, fixed)
    local tab = CreateFrame("Button", nil, fixed and view.frame or view.child)
    tab:SetSize(view.width - 6, fixed and 34 or ItemH())
    tab.bgTex = tab:CreateTexture(nil, "BACKGROUND"); tab.bgTex:SetAllPoints()
    ns.Paint(tab.bgTex, "accent", 0.18)
    tab.mark = tab:CreateTexture(nil, "ARTWORK")
    tab.mark:SetPoint("TOPLEFT"); tab.mark:SetPoint("BOTTOMLEFT"); tab.mark:SetWidth(3)
    ns.Paint(tab.mark, "accent")
    tab.bgTex:Hide(); tab.mark:Hide()
    local hl = tab:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); ns.Paint(hl, "glow", 0.10)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
    tab.text:SetPoint("LEFT", fixed and 26 or 34, 0); tab.text:SetPoint("RIGHT", -8, 0)
    tab.text:SetJustifyH("LEFT"); tab.text:SetWordWrap(false)
    tab.text:SetText(label)
    tab.key, tab.label, tab.defaultLabel, tab.shownDefault = key, label, label, label
    tab.defaultOrder, tab.order = order, order
    if fixed then tab:SetPoint("BOTTOMLEFT", 4, 36)
    else
        tab:SetScript("OnMouseUp", function(self, button)
            if button ~= "RightButton" then return end
            Nav.SetFavorite(key, not Nav.IsFavorite(key))
            GameTooltip:Hide()
            view.relayout()
        end)
        tab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.label)
            GameTooltip:AddLine(Nav.IsFavorite(key) and L["Rechtsklick: aus den Favoriten nehmen"] or L["Rechtsklick: zu den Favoriten"], 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        tab:SetScript("OnLeave", GameTooltip_Hide)
    end
    Nav.items[#Nav.items + 1] = tab
    return tab
end

function Nav.ByKey(key)
    for _, it in ipairs(Nav.items) do if it.key == key then return it end end
end

-- list = sichtbare Einträge in Anzeige-Reihenfolge (mit group)
function Nav.Layout(list)
    local y, itemH, groupH = 0, ItemH(), GroupH()
    for _, g in ipairs(Nav.GROUPS) do
        local head, open, n, badge = view.heads[g.key], Nav.IsOpen(g.key), 0, nil
        for _, it in ipairs(list) do
            if it.group == g.key then
                if n == 0 then
                    head:ClearAllPoints(); head:SetPoint("TOPLEFT", 0, -y)
                    head:SetHeight(groupH)
                    y = y + groupH
                end
                n = n + 1
                badge = badge or it.badge
                it:SetShown(open)
                if open then
                    it:ClearAllPoints(); it:SetPoint("TOPLEFT", 0, -y)
                    it:SetHeight(itemH)
                    y = y + itemH
                end
            end
        end
        head:SetShown(n > 0)
        if n > 0 then y = y + (open and 6 or 0) end
        if head.arrow.SetRotation then head.arrow:SetRotation(open and -math.pi / 2 or 0) end
        -- zugeklappt: Hinweis eines verborgenen Eintrags an der Gruppe zeigen
        head.text:SetText(g.label .. ((badge and not open) and ("  |cffff8c40" .. badge .. "|r") or ""))
        head.text:SetTextColor(unpack(ns.Palette.gold))
    end
    view.height = math.max(10, y)
    view.child:SetHeight(view.height)
    Nav.Scroll()
end

-- Blättern mit dem Mausrad; rechts zeigt ein schmaler Strich, wie weit
function Nav.Scroll()
    local h = view.scroll:GetHeight() or 0
    local range = math.max(0, view.height - h)
    view.offset = math.max(0, math.min(view.offset, range))
    view.scroll:SetVerticalScroll(view.offset)
    view.thumb:SetShown(range > 1 and h > 0)
    if range > 1 and h > 0 then
        local th = math.max(20, h * h / view.height)
        view.thumb:SetHeight(th)
        view.thumb:ClearAllPoints()
        view.thumb:SetPoint("TOPRIGHT", view.scroll, "TOPRIGHT", -1, -(h - th) * view.offset / range)
    end
end

-- active = hervorgehobener Eintrag
function Nav.Mark(active)
    local P = ns.Palette
    for _, it in ipairs(Nav.items) do
        local on = it == active
        it.bgTex:SetShown(on); it.mark:SetShown(on)
        local c = on and P.goldLight or P.parchment
        it.text:SetTextColor(c[1], c[2], c[3])
        it.text:SetAlpha((it.ready and not it.ready()) and 0.45 or 1)
    end
end
