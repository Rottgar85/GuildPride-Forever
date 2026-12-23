-- GuildPride: Levelroute-Fenster (/gp levelroute, Kachel „Levelroute“ auf der Seite Planung, Knopf im Questbuch)
-- Zeigt den Pfad der Levelroute (Quests/GuildPrideRouteGuide.lua) senkrecht: jede Quest ein Knoten, dazwischen Linien.
--   Erledigt: grüner Haken · Aktiv/Fertig: Gold · Als Nächstes: groß in der Mitte mit leuchtendem Rand · Gesperrt: grau
-- Oben die Stufe und zwei Balken (Erfahrung bis zur nächsten Stufe, Fortschritt im Gebiet in Prozent).
-- Klick auf eine Karte setzt den Wegpunkt zum Questgeber. Schalter „Automatisch“: nimmt Quests der Route beim
-- Ansprechen des Questgebers an und gibt fertige ab (Umschalt halten: nichts automatisch).
-- Richtungspfeil (Knopf „Richtungspfeil“, /gp levelroute pfeil): kleines Fenster mit Pfeil, Entfernung und Anweisung zur nächsten
-- Station – zum Flugmeister oder Anleger, wenn der Weg dorthin schneller ist, sonst zum Questgeber. „Weg dorthin“ listet die Schritte.
-- Animationen: Aufleuchten beim Erledigen (grün) und beim Freischalten (gold), Pulsieren der nächsten Quest.
local ADDON, ns = ...
local L = ns.L
local G = ns.RouteGuide
local U = {}
ns.RouteUI = U

local MEDIA = "Interface\\AddOns\\GuildPrideForever\\Media\\"
local WIDTH, HEIGHT = 660, 700
local SPINE = 34        -- Mitte der Linie von links
local CARD_X = 70
local CARD_W = 540
local CARD_H, FOCUS_H = 70, 132
local GAP = 12
local MAX_NODES = 20

local function P(name) return ns.Palette[name] end
local function Color(tex, name, alpha)
    local c = P(name)
    if c and tex and tex.SetColorTexture then tex:SetColorTexture(c[1], c[2], c[3], alpha or 1) end
end

local function Money(copper)
    copper = tonumber(copper) or 0
    if copper <= 0 then return nil end
    if GetCoinTextureString then
        local ok, s = pcall(GetCoinTextureString, copper)
        if ok and type(s) == "string" then return s end
    end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local STATE = {
    done   = { text = L["Abgeschlossen"], pill = "good", line = "good", name = "goodText" },
    turnin = { text = L["Abgeben"],       pill = "gold", line = "gold", name = "goldLight" },
    active = { text = L["Aktiv"],         pill = "gold", line = "gold", name = "goldLight" },
    next   = { text = L["Als Nächstes"],  pill = "gold", line = "gold", name = "goldLight" },
    locked = { text = L["Gesperrt"],      pill = nil,    line = "edge", name = "muted" },
}
U.STATE = STATE

---------------------------------------------------------------------
-- Knoten (werden wiederverwendet)
---------------------------------------------------------------------
local function Flash(tex, r, g, b)
    if not tex then return end
    tex:SetColorTexture(r, g, b, 1)
    tex:Show()
    if tex.ag then tex.ag:Stop(); tex.ag:Play() end
end

local function MakeNode(parent)
    local f = CreateFrame("Button", nil, parent)
    f:SetWidth(CARD_X + CARD_W)
    f:RegisterForClicks("LeftButtonUp")

    f.line = f:CreateTexture(nil, "BACKGROUND")
    f.line:SetWidth(3)
    f.line:SetPoint("TOP", f, "TOPLEFT", SPINE, 0)
    f.line:SetPoint("BOTTOM", f, "BOTTOMLEFT", SPINE, -GAP)

    f.dot = f:CreateTexture(nil, "ARTWORK")
    f.dot:SetSize(18, 18)
    f.dot:SetPoint("CENTER", f, "TOPLEFT", SPINE, -22)
    if f.dot.SetRotation then f.dot:SetRotation(math.pi / 4) end
    f.dotEdge = f:CreateTexture(nil, "BORDER")
    f.dotEdge:SetSize(22, 22)
    f.dotEdge:SetPoint("CENTER", f.dot, "CENTER")
    if f.dotEdge.SetRotation then f.dotEdge:SetRotation(math.pi / 4) end
    f.mark = f:CreateTexture(nil, "OVERLAY")
    f.mark:SetSize(20, 20)
    f.mark:SetPoint("CENTER", f.dot, "CENTER")

    f.card = CreateFrame("Frame", nil, f)
    f.card:SetPoint("TOPLEFT", CARD_X, 0)
    f.card:SetPoint("TOPRIGHT", 0, 0)
    f.card.bg = f.card:CreateTexture(nil, "BACKGROUND")
    f.card.bg:SetAllPoints()
    f.card.edge = ns.Edge(f.card, "edge", 0.7)
    f.glow = f.card:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.glow:SetAllPoints()
    Color(f.glow, "gold", 1)
    f.glow:SetAlpha(0)
    f.flash = f.card:CreateTexture(nil, "OVERLAY")
    f.flash:SetAllPoints()
    f.flash:SetColorTexture(1, 1, 1, 0)
    f.flash:Hide()

    -- Animationen: Aufleuchten (einmal) und Pulsieren (dauernd, nur beim Fokus)
    f.flash.ag = f.flash:CreateAnimationGroup()
    local a = f.flash.ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.55); a:SetToAlpha(0); a:SetDuration(1.3)
    f.flash.ag:SetScript("OnFinished", function() f.flash:Hide() end)
    f.pulse = f.glow:CreateAnimationGroup()
    if f.pulse.SetLooping then f.pulse:SetLooping("BOUNCE") end
    local p = f.pulse:CreateAnimation("Alpha")
    p:SetFromAlpha(0.08); p:SetToAlpha(0.30); p:SetDuration(1.1)

    f.name = f.card:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
    f.name:SetPoint("TOPLEFT", 12, -9)
    f.name:SetPoint("RIGHT", f.card, "RIGHT", -110, 0)
    f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
    f.meta = f.card:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    f.meta:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
    f.meta:SetPoint("RIGHT", f.card, "RIGHT", -12, 0)
    f.meta:SetJustifyH("LEFT"); f.meta:SetWordWrap(false)
    f.info = f.card:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    f.info:SetPoint("TOPLEFT", f.meta, "BOTTOMLEFT", 0, -3)
    f.info:SetPoint("RIGHT", f.card, "RIGHT", -12, 0)
    f.info:SetJustifyH("LEFT"); f.info:SetWordWrap(false)
    f.more = f.card:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    f.more:SetPoint("TOPLEFT", f.info, "BOTTOMLEFT", 0, -4)
    f.more:SetPoint("RIGHT", f.card, "RIGHT", -12, 0)
    f.more:SetJustifyH("LEFT"); f.more:SetJustifyV("TOP")
    f.more:SetSpacing(2)

    f.pill = ns.Kit.Pill(f.card)
    f.pill:SetPoint("TOPRIGHT", -10, -9)

    f:SetScript("OnClick", function(self)
        if self.node then G.ShowGoal(self.node) end
    end)
    f:SetScript("OnEnter", function(self)
        local n = self.node
        if not n then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(n.name or "?", 1, 1, 1, 1, true)
        GameTooltip:AddLine((L["Quest Nr. %d · empfohlene Stufe %d"]):format(n.id, n.lvl or 0), 0.8, 0.8, 0.8)
        if n.giver then GameTooltip:AddLine((L["Questgeber: %s"]):format(n.giver), 0.8, 0.8, 0.8) end
        if n.reason then GameTooltip:AddLine(n.reason, 0.9, 0.6, 0.5, true) end
        GameTooltip:AddLine(L["Klick: Wegpunkt zum Questgeber"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function Paint(f, n, focus, last, anim)
    local st = STATE[n.state] or STATE.locked
    f.node = n
    f:SetHeight((focus and FOCUS_H or CARD_H))
    f.card:SetHeight(focus and FOCUS_H or CARD_H)

    -- Linie und Knoten
    Color(f.line, st.line, n.state == "locked" and 0.5 or 0.9)
    f.line:SetShown(not last)
    Color(f.dot, n.state == "locked" and "steel" or st.line, 1)
    Color(f.dotEdge, n.state == "locked" and "edge" or "obsidian", 1)
    local dim = n.state == "locked"
    f.mark:SetTexture(n.state == "done" and "Interface\\Buttons\\UI-CheckBox-Check"
        or (dim and "Interface\\Buttons\\LockButton-Locked-Up" or nil))
    f.mark:SetShown(n.state == "done" or dim)
    f.mark:SetSize(n.state == "done" and 26 or 14, n.state == "done" and 26 or 14)
    f.dot:SetSize(focus and 24 or 18, focus and 24 or 18)
    f.dotEdge:SetSize(focus and 28 or 22, focus and 28 or 22)

    -- Karte
    Color(f.card.bg, focus and "card" or (dim and "obsidian" or "steel"), dim and 0.55 or 1)
    for _, t in ipairs(f.card.edge) do
        local c = P(focus and "gold" or (dim and "edgeDim" or "edge"))
        if c then t:SetColorTexture(c[1], c[2], c[3], focus and 1 or 0.7) end
    end
    f.card:SetAlpha(dim and 0.6 or 1)
    local nm = P(st.name)
    if nm then f.name:SetTextColor(nm[1], nm[2], nm[3]) end
    f.name:SetText(n.name or ("#" .. n.id))
    f.meta:SetText((L["Quest Nr. %d · empfohlene Stufe %d"]):format(n.id, n.lvl or 0)
        .. (n.optional and ("  |cffe2a39d" .. L["optional (Dungeon)"] .. "|r") or ""))
    f.pill:Set(st.text, st.pill)
    f.pill:SetShown(true)

    -- Zeile 1: Voraussetzung oder Questgeber; Zeile 2 (nur Fokus): Fortschritt und Belohnung
    local info
    if n.state == "locked" then info = (L["Voraussetzung: %s"]):format(n.reason or L["noch nicht freigeschaltet"])
    elseif n.state == "done" then info = L["Erledigt – bleibt erledigt, wird nie wieder angenommen."]
    elseif n.state == "next" then info = n.giver and (L["Annehmen bei %s"]):format(n.giver) or L["Questgeber siehe Questbuch"]
    elseif n.state == "turnin" then info = L["Fertig – beim Questgeber abgeben."]
    else
        local d = G.Details(n.id)
        info = d.need > 0 and (L["Fortschritt: %d von %d Zielen"]):format(d.got, d.need) or L["Im Questlog – erledige die Aufgaben."]
        n.details = d
    end
    f.info:SetText(info)

    local reward = {}
    if (n.xp or 0) > 0 then reward[#reward + 1] = (L["%d Erfahrung"]):format(n.xp) end
    local m = Money(n.money)
    if m then reward[#reward + 1] = m end
    local rewardText = #reward > 0 and (L["Belohnung: %s"]):format(table.concat(reward, "  ·  ")) or nil
    if focus then
        local lines = {}
        local d = n.details or (n.state == "active" and G.Details(n.id)) or nil
        for i, o in ipairs(d and d.objectives or {}) do
            if i > 3 then break end
            lines[#lines + 1] = "|cffd7c8a5- " .. o .. "|r"
        end
        if rewardText then lines[#lines + 1] = "|cffe2c98d" .. rewardText .. "|r" end
        if n.reason then lines[#lines + 1] = "|cffe2a39d" .. n.reason .. "|r" end
        f.more:SetText(table.concat(lines, "\n"))
        f.more:Show()
    else
        f.more:SetText("")
        f.more:Hide()
        if rewardText and n.state ~= "locked" and n.state ~= "done" then f.info:SetText(info .. "   |cffe2c98d" .. rewardText .. "|r") end
    end

    -- Aufmerksamkeit: Fokus pulsiert, Wechsel leuchten auf
    if focus then
        Color(f.glow, "gold", 1)
        f.glow:SetAlpha(0.2)
        if f.pulse.Play then f.pulse:Play() end
    else
        if f.pulse.Stop then f.pulse:Stop() end
        f.glow:SetAlpha(0)
    end
    if anim == "done" then Flash(f.flash, 0.32, 0.62, 0.38)
    elseif anim == "unlock" then Flash(f.flash, 0.89, 0.79, 0.55) end
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local before = {}   -- Quest -> Zustand beim letzten Aufbau (für die Animationen)
local pending       -- Quest, die gerade abgeschlossen wurde (leuchtet auf)

-- Standort für die Reihenfolge: bleibt innerhalb eines Gebiets gleich (der Pfad springt nicht beim Laufen),
-- wechselt aber mit dem Gebiet; ist der Standort kurz unbekannt, gilt der letzte
local function UpdateHere()
    local now = ns.LevelRoute and ns.LevelRoute.Here and ns.LevelRoute.Here()
    if now and (not win.here or win.here.map ~= now.map) then win.here = now end
end

local function Layout()
    UpdateHere()
    local info = G.Build(nil, win.here)
    local child = win.child
    -- Kopf
    win.level:SetText(tostring(info.level))
    local xp, xpMax = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
    if type(xp) == "number" and type(xpMax) == "number" and not ns.IsSecret(xp) and not ns.IsSecret(xpMax) and xpMax > 0 then
        win.xpBar:Set(xp, xpMax)
        win.xpText:SetText((L["Erfahrung bis zur nächsten Stufe: %d %%"]):format(math.floor(xp * 100 / xpMax)))
    else
        win.xpBar:Set(0, 1)
        win.xpText:SetText(L["Höchststufe erreicht oder Erfahrung unbekannt"])
    end
    if info.zone then
        win.zoneBar:Set(info.done or 0, info.total or 0)
        win.zoneText:SetText((L["%s: %d von %d Quests – %d %%"]):format(info.zone.name, info.done or 0, info.total or 0, info.percent or 0))
        win:SetSubText((info.zone.lo and (L["Quests Stufe %d–%d"]):format(info.zone.lo, info.zone.hi) or "")
            .. (info.next > 0 and ("  ·  " .. (L["%d jetzt annehmbar"]):format(info.next)) or ""))
    else
        win.zoneBar:Set(0, 1)
        win.zoneText:SetText(L["Gerade kein passendes Gebiet"])
        win:SetSubText(L["Keine Quest passt zu deiner Stufe – die nächsten sind unten grau."])
    end
    win.auto:SetChecked(G.AutoOn())
    U.Guide(info.focus)
    local g = U.guide
    local lines = {}
    if g and g.travel and #g.travel.steps > 0 then
        lines[1] = "|cffe2c98d" .. (L["Weg dorthin: %s – %s"]):format(g.travel.summary or "?", ns.Travel.Minutes(g.travel.total or 0)) .. "|r"
        for i, t in ipairs(g.travel.steps) do
            if i > 4 then break end
            lines[#lines + 1] = ("%d. %s"):format(i, t)
        end
    elseif g and g.text then
        lines[1] = "|cffd7c8a5" .. g.text .. "|r"
    end
    win.travel:SetText(table.concat(lines, "\n"))

    -- Pfad
    local y = 0
    local shown = math.min(#info.nodes, MAX_NODES)
    for i = 1, shown do
        local n = info.nodes[i]
        local f = win.nodes[i]
        if not f then f = MakeNode(child); win.nodes[i] = f end
        local focus = info.focus ~= nil and info.focus.id == n.id
        local old = before[n.id]
        local anim
        if pending == n.id and n.state == "done" then anim = "done"
        elseif old and old ~= n.state and old == "locked" and n.state ~= "locked" then anim = "unlock" end
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
        Paint(f, n, focus, i == shown, anim)
        f:Show()
        before[n.id] = n.state
        y = y + (focus and FOCUS_H or CARD_H) + GAP
    end
    for i = shown + 1, #win.nodes do win.nodes[i]:Hide() end
    child:SetHeight(math.max(y, 10))
    win.empty:SetShown(shown == 0)
    win.focus = info.focus
    win.info = info
    pending = nil
    win.way:SetEnabled(info.focus ~= nil)
end

function U.Refresh()
    if not (win and win:IsShown()) then return end
    Layout()
end

local function Build()
    win = ns.Kit.Window({ name = "GuildPrideLevelRoute", title = L["Levelroute"], sub = "", width = WIDTH, height = HEIGHT })
    function win:SetSubText(t) self.sub:SetText(t or "") end

    -- Stufe groß
    win.levelCap = win:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    win.levelCap:SetPoint("TOPLEFT", 20, -62); win.levelCap:SetText(L["STUFE"])
    win.level = win:CreateFontString(nil, "OVERLAY", "GPFont_Large")
    win.level:SetPoint("TOPLEFT", win.levelCap, "BOTTOMLEFT", 0, -2)
    local font, _, flags = GPFont_Large and GPFont_Large:GetFont()
    if font then pcall(win.level.SetFont, win.level, font, 40, flags) end
    ns.Paint(win.level, "heading")

    win.xpText = win:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    win.xpText:SetPoint("TOPLEFT", 100, -66); win.xpText:SetPoint("RIGHT", win, "RIGHT", -20, 0); win.xpText:SetJustifyH("LEFT")
    win.xpBar = ns.Kit.Bar(win, WIDTH - 130)
    win.xpBar:SetPoint("TOPLEFT", win.xpText, "BOTTOMLEFT", 0, -4)
    win.zoneText = win:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    win.zoneText:SetPoint("TOPLEFT", win.xpBar, "BOTTOMLEFT", 0, -8); win.zoneText:SetPoint("RIGHT", win, "RIGHT", -20, 0)
    win.zoneText:SetJustifyH("LEFT")
    win.zoneBar = ns.Kit.Bar(win, WIDTH - 130)
    win.zoneBar:SetPoint("TOPLEFT", win.zoneText, "BOTTOMLEFT", 0, -4)

    -- Knöpfe
    win.way = ns.Kit.Button(win, L["Wegpunkt zur nächsten Quest"], 200, function()
        if win.focus then G.ShowGoal(win.focus) end
    end)
    win.way:SetPoint("TOPLEFT", 20, -134)
    win.book = ns.Kit.Button(win, L["Im Questbuch"], 120, function()
        if ns.QuestBook and ns.QuestBook.ShowView then ns.QuestBook.ShowView("route") end
    end)
    win.book:SetPoint("LEFT", win.way, "RIGHT", 8, 0)
    win.arrowBtn = ns.Kit.Button(win, L["Richtungspfeil"], 130, function() U.ToggleArrow() end)
    win.arrowBtn:SetPoint("LEFT", win.book, "RIGHT", 8, 0)
    win.stepBtn = ns.Kit.Button(win, L["Schrittfenster"], 130, function() if ns.RouteStep then ns.RouteStep.Open(true) end end)
    win.stepBtn:SetPoint("LEFT", win.arrowBtn, "RIGHT", 8, 0)
    win.auto = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
    win.auto:SetSize(24, 24)
    win.auto:SetPoint("TOPLEFT", 16, -162)
    win.autoText = win:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    win.autoText:SetPoint("LEFT", win.auto, "RIGHT", 2, 0)
    win.autoText:SetText(L["Quests der Route automatisch annehmen und abgeben"])
    win.auto:SetScript("OnClick", function(self)
        G.SetAuto(self:GetChecked())
        ns.Print(G.AutoOn() and L["Levelroute: Automatik an – Quests der Route werden beim Ansprechen des Questgebers angenommen und fertige abgegeben (Umschalt halten: nichts automatisch)."]
            or L["Levelroute: Automatik aus."])
    end)
    win.auto:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Automatik der Levelroute"], 1, 1, 1)
        GameTooltip:AddLine(L["Nimmt nur Quests an, die die Route für dich vorsieht (richtige Stufe, Voraussetzungen erledigt), und gibt sie fertig wieder ab."], 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L["Bei mehreren Belohnungen wird die beste laut Upgrade-Finder oder Händlerpreis genommen, sonst wählst du selbst. Umschalt halten: nichts automatisch."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    win.auto:SetScript("OnLeave", function() GameTooltip:Hide() end)

    win.travel = win:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    win.travel:SetPoint("TOPLEFT", 20, -192); win.travel:SetPoint("RIGHT", win, "RIGHT", -20, 0)
    win.travel:SetJustifyH("LEFT"); win.travel:SetJustifyV("TOP"); win.travel:SetSpacing(2)
    win.travel:SetHeight(66)

    -- Pfad
    win.scroll = ns.NewScroll(win)
    win.scroll:SetPoint("TOPLEFT", 16, -264)
    win.scroll:SetPoint("BOTTOMRIGHT", -34, 16)
    win.child = CreateFrame("Frame", nil, win.scroll)
    win.child:SetSize(CARD_X + CARD_W, 10)
    win.scroll:SetScrollChild(win.child)
    win.nodes = {}
    win.empty = win:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
    win.empty:SetPoint("TOPLEFT", 24, -284); win.empty:SetPoint("RIGHT", -24, 0); win.empty:SetJustifyH("LEFT")
    win.empty:SetText(L["Für diesen Charakter ist gerade nichts auf der Route. Questbuch und Karte zeigen, was es sonst gibt."])

    win:SetScript("OnShow", function() U.Refresh() end)
    G.OnChange(function(kind, id)
        if kind == "done" then pending = id end
        if win and win:IsShown() then
            if kind == "done" or kind == "level" then
                -- kurz warten, bis das Spiel den neuen Stand kennt
                C_Timer.After(0.4, function() ns.Try(U.Refresh) end)
            else
                U.Refresh()
            end
        end
    end)
end

function U.Open(on)
    if not win then Build() end
    if on == nil then on = not win:IsShown() end
    if on then
        win.here = ns.LevelRoute and ns.LevelRoute.Here and ns.LevelRoute.Here() or nil
        win:Show()
        U.Refresh()
    else
        win:Hide()
    end
end

function U.Window() return win end

---------------------------------------------------------------------
-- Richtungspfeil
---------------------------------------------------------------------
local arrow
U.guide = nil
local lastGuide = 0

-- Station und Weg neu rechnen (der Weg ändert sich mit dem Standort)
function U.Guide(focus)
    if not focus then U.guide = nil; return end
    U.guide = G.Guide(focus)
    lastGuide = GetTime()
end

local function ArrowOn() return type(GuildPrideDB) == "table" and GuildPrideDB.routeArrow == true end

local function UpdateArrow(self)
    local g = U.guide
    self.text:SetText(g and g.text or L["Gerade keine Quest auf der Route."])
    local angle, dist, arrived = nil, nil, false
    if g and g.aim then angle, dist, arrived = G.Pointer(g.aim) end
    if angle then
        self.arrow:Show()
        if self.arrow.SetRotation then self.arrow:SetRotation(angle) end
        local c = P(arrived and "goodText" or "goldLight")
        if c then self.arrow:SetVertexColor(c[1], c[2], c[3]) end
        local TT = ns.Travel
        local speed = TT and TT.Speed and TT.Speed() or 0
        if arrived then self.dist:SetText(L["Da!"])
        elseif type(speed) == "number" and speed > 0 and dist > 30 then
            self.dist:SetText((L["%d Meter · ca. %s"]):format(math.floor(dist + 0.5), G.Duration(dist / speed)))
        else self.dist:SetText((L["%d Meter"]):format(math.floor(dist + 0.5))) end
    else
        self.arrow:Hide()
        self.dist:SetText(dist == "far" and L["Anderes Gebiet – folge der Wegbeschreibung"]
            or (g and g.aim and L["Position unbekannt (Instanz?)"] or ""))
    end
end

local function BuildArrow()
    local f = CreateFrame("Frame", "GuildPrideRouteArrow", UIParent)
    f:SetSize(250, 74)
    f:SetPoint("TOP", UIParent, "TOP", 0, -140)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); Color(f.bg, "obsidian", 0.85)
    f.edge = ns.Edge(f, "edge", 0.8)
    f.arrow = f:CreateTexture(nil, "ARTWORK")
    f.arrow:SetSize(46, 46); f.arrow:SetPoint("LEFT", 12, 0)
    f.arrow:SetTexture("Interface\\Minimap\\ROTATING-MINIMAPARROW")
    f.dist = f:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
    f.dist:SetPoint("TOPLEFT", 68, -10); f.dist:SetPoint("RIGHT", -26, 0); f.dist:SetJustifyH("LEFT")
    ns.Paint(f.dist, "heading")
    f.text = f:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    f.text:SetPoint("TOPLEFT", f.dist, "BOTTOMLEFT", 0, -4); f.text:SetPoint("RIGHT", -10, 0)
    f.text:SetJustifyH("LEFT"); f.text:SetJustifyV("TOP"); f.text:SetHeight(32)
    f.close = CreateFrame("Button", nil, f)
    f.close:SetSize(16, 16); f.close:SetPoint("TOPRIGHT", -4, -4)
    f.close.t = f.close:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    f.close.t:SetAllPoints(); f.close.t:SetText("x")
    f.close:SetScript("OnClick", function() U.SetArrow(false) end)
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then U.Open(true) end
    end)
    local acc = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        acc = acc + (elapsed or 0)
        if acc < 0.1 then return end
        acc = 0
        -- Weg alle paar Sekunden neu rechnen (Standort, Abklingzeit des Ruhesteins, Abfahrtszeiten)
        if GetTime() - lastGuide > 4 then
            local info = G.Build(nil, nil)
            U.Guide(info and info.focus)
        end
        UpdateArrow(self)
    end)
    if ns.Kit and ns.Kit.KeepPosition then ns.Kit.KeepPosition(f, "GuildPrideRouteArrow") end
    return f
end

function U.SetArrow(on)
    if type(GuildPrideDB) == "table" then GuildPrideDB.routeArrow = on and true or false end
    if on then
        if not arrow then arrow = BuildArrow() end
        local info = G.Build(nil, nil)
        U.Guide(info and info.focus)
        UpdateArrow(arrow)
        arrow:Show()
    elseif arrow then
        arrow:Hide()
    end
end
function U.ToggleArrow() U.SetArrow(not (arrow and arrow:IsShown())) end
function U.Arrow() return arrow end

local login = CreateFrame("Frame")
ns.RegisterEvents(login, "PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function()
    if ArrowOn() and G.Wanted() then ns.Try(U.SetArrow, true) end
end)
