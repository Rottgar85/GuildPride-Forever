-- GuildPride: Baukasten für Fenster und Seiten (Phase 2 des Redesigns)
-- Alle Bauteile nehmen Farben und Abstände aus GuildPrideTheme.lua. Neue Oberfläche hiermit bauen,
-- statt eigene Knöpfe, Karten oder Fenster zu zeichnen:
--   Kit.Window{ name, title, sub, width, height }   Fenster mit Kopfleiste, Kreuz, Esc und gemerkter Position
--   Kit.Button(parent, text, breite, fn)            Knopf · Kit.SetActive(knopf, an) hebt ihn hervor
--   Kit.Search(parent, breite, hinweis, fn)         Suchfeld; fn(text) bei jeder Eingabe
--   Kit.Card(parent, titel)                         Karte mit Überschrift (card.title)
--   Kit.Pill(parent)                                Status-Schildchen: pill:Set(text, "good" | "bad" | "gold" | nil)
--   Kit.Bar(parent, breite)                         Fortschrittsbalken: bar:Set(wert, ziel)
--   Kit.Band(fenster, höhe) · Kit.KeepPosition(fenster, schlüssel)   für Fenster, die es schon gibt
-- Früh geladen: Schriften (GPFont_…) und ns.Skin… gibt es erst später, darum nur in Funktionen benutzen.
local ADDON, ns = ...
local Kit = {}
ns.Kit = Kit

local MEDIA = "Interface\\AddOns\\GuildPrideForever\\Media\\"

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
-- Kopfleiste (dunkler Stahl mit Goldlinie) hinter Titel und Untertitel
function Kit.Band(win, height)
    local t = win:CreateTexture(nil, "BACKGROUND", nil, -7)
    t:SetPoint("TOPLEFT", 5, -5); t:SetPoint("TOPRIGHT", -5, -5)
    t:SetHeight(height)
    t:SetTexture(MEDIA .. "header")
    local line = win:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", t, "BOTTOMLEFT"); line:SetPoint("TOPRIGHT", t, "BOTTOMRIGHT")
    line:SetHeight(1)
    ns.Paint(line, "accent", 0.5)
    return t
end

-- Fensterposition je Schlüssel: GuildPrideDB.uiWindows[key] = { p = Ankerpunkt, r = Gegenpunkt, x, y }
local POINTS = { CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
    TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }
function Kit.SavedPosition(key)
    local all = type(GuildPrideDB) == "table" and GuildPrideDB.uiWindows
    local s = type(all) == "table" and all[key]
    if type(s) == "table" and POINTS[s.p] and POINTS[s.r] and type(s.x) == "number" and type(s.y) == "number" then return s end
    return nil
end
function Kit.SavePosition(win, key)
    if type(GuildPrideDB) ~= "table" then return end
    local p, _, r, x, y = win:GetPoint(1)
    if not (POINTS[p] and POINTS[r] and type(x) == "number" and type(y) == "number") then return end
    if type(GuildPrideDB.uiWindows) ~= "table" then GuildPrideDB.uiWindows = {} end
    GuildPrideDB.uiWindows[key] = { p = p, r = r, x = x, y = y }
end
-- Gemerkte Position anwenden und nach dem Ziehen merken (erst ab ADDON_LOADED rufen)
local kept = {}   -- Schlüssel → { Fenster, ursprünglicher Platz }
function Kit.KeepPosition(win, key)
    if not key then return end
    if not kept[key] then kept[key] = { win = win, home = { win:GetPoint(1) } } end
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        Kit.SavePosition(self, key)
    end)
    local s = Kit.SavedPosition(key)
    if s then
        win:ClearAllPoints()
        win:SetPoint(s.p, UIParent, s.r, s.x, s.y)
    end
end

-- Alle Fenster zurück an ihren ursprünglichen Platz; im Kampf nicht (sichere Knöpfe)
function Kit.ResetPositions()
    if InCombatLockdown() then return false end
    GuildPrideDB.uiWindows = nil
    for _, k in pairs(kept) do
        local p, _, r, x, y = unpack(k.home, 1, 5)
        if p then
            k.win:ClearAllPoints()
            k.win:SetPoint(p, UIParent, r or p, x or 0, y or 0)
        end
    end
    return true
end

-- Kompakte Ansicht (Einstellungen › Darstellung)
function ns.Compact() return type(GuildPrideDB) == "table" and GuildPrideDB.uiDensity == "compact" end

-- o: name (globaler Name, nötig für Esc und Position), title, sub, width, height, strata
function Kit.Window(o)
    local win = CreateFrame("Frame", o.name, UIParent, "BackdropTemplate")
    win:SetSize(o.width or 480, o.height or 360)
    win:SetPoint("CENTER", 0, 60)
    win:SetFrameStrata(o.strata or "DIALOG")
    win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    ns.SkinDialog(win)
    Kit.Band(win, 45)
    if o.name then tinsert(UISpecialFrames, o.name) end
    Kit.KeepPosition(win, o.name)
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -8, -8)
    ns.SkinClose(close)
    close:SetScript("OnClick", function() win:Hide() end)
    win.title = win:CreateFontString(nil, "OVERLAY", "GPFont_Large")
    win.title:SetPoint("TOPLEFT", ns.Space.window, -12); win.title:SetText(o.title or "")
    ns.Paint(win.title, "heading")
    win.sub = win:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    win.sub:SetPoint("TOPLEFT", ns.Space.window, -34); win.sub:SetPoint("RIGHT", -40, 0)
    win.sub:SetJustifyH("LEFT"); win.sub:SetText(o.sub or "")
    win:Hide()
    return win
end

---------------------------------------------------------------------
-- Bedienelemente
---------------------------------------------------------------------
function Kit.Button(parent, text, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 120, 24)
    if ns.SkinButton then ns.SkinButton(b) end   -- beim Laden noch nicht da: dann übernimmt SkinAll
    b:SetText(text or "")
    if fn then b:SetScript("OnClick", fn) end
    return b
end

-- Umschalter: der gewählte Knopf bekommt den goldenen Grund
function Kit.SetActive(button, on)
    if button.gpBg then button.gpBg:SetTexture(MEDIA .. (on and "nav_active" or "nav")) end
end

function Kit.Search(parent, width, hintText, fn)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(width or 180, 22)
    eb:SetAutoFocus(false); eb:SetMaxLetters(60)
    ns.SkinEditBox(eb)
    eb.hint = eb:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
    eb.hint:SetPoint("LEFT", 2, 0); eb.hint:SetText(hintText or "")
    eb:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        self.hint:SetShown(text == "")
        if fn then fn(text) end
    end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return eb
end

---------------------------------------------------------------------
-- Flächen und Anzeigen
---------------------------------------------------------------------
function Kit.Card(parent, title)
    local c = CreateFrame("Frame", nil, parent)
    c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints()
    ns.Paint(c.bg, "card")
    c.edge = ns.Edge(c, "edge", 0.6)
    c.title = c:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
    c.title:SetPoint("TOPLEFT", ns.Space.pad, -10); c.title:SetText(title or "")
    ns.Paint(c.title, "heading")
    return c
end

-- Farben je Zustand: Fläche/Rand und Schrift
local PILL = { good = { "good", "goodText" }, bad = { "bad", "badText" }, gold = { "gold", "goldLight" } }
function Kit.Pill(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(60, 18)
    p.bg = p:CreateTexture(nil, "BACKGROUND"); p.bg:SetAllPoints()
    p.edge = ns.Edge(p, "edge")
    p.text = p:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    p.text:SetPoint("CENTER")
    function p:Set(text, state)
        local s = PILL[state]
        ns.Paint(self.bg, s and s[1] or "steel", s and 0.25 or 1)
        for _, t in ipairs(self.edge) do ns.Paint(t, s and s[1] or "edge") end
        ns.Paint(self.text, s and s[2] or "mutedCard")
        self.text:SetText(text or "")
        self:SetWidth((self.text:GetStringWidth() or 40) + 16)
    end
    return p
end

function Kit.Bar(parent, width)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(width or 160, 8)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); ns.Paint(b.bg, "field")
    b.edge = ns.Edge(b, "edge")
    b.fill = b:CreateTexture(nil, "ARTWORK")
    b.fill:SetPoint("TOPLEFT", 1, -1); b.fill:SetPoint("BOTTOMLEFT", 1, 1)
    ns.Paint(b.fill, "accent")
    function b:Set(value, max)
        local f = (tonumber(max) or 0) > 0 and (tonumber(value) or 0) / max or 0
        f = math.max(0, math.min(1, f))
        self.fill:SetShown(f > 0)
        if f > 0 then self.fill:SetWidth(math.max(1, (self:GetWidth() - 2) * f)) end
    end
    return b
end
