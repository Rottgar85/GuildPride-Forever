-- GuildPride: Levelroute als kleines Schrittfenster (/gp levelroute, Kachel „Levelroute“ auf der Seite Planung)
-- Zeigt immer nur die nächste Station: was jetzt zu tun ist (mit Entfernung), bei welchem Questgeber du wie viele Quests
-- annimmst oder abgibst („Person 2 von 8“), die Aufgaben der Quests im Log mit Zählern und „Danach:“ die übernächste Station.
-- Dazu ein Balken mit dem Fortschritt im Gebiet und die Erfahrung pro Stunde mit der Zeit bis zur nächsten Stufe.
-- Knöpfe: Pfad (große Übersicht), Pfeil (Richtungspfeil), Überspringen, Erledigt (für Dinge, die das Spiel nicht erkennt) und Rückgängig.
-- Im Kampf blendet sich das Fenster aus (Befehl „kampf“ schaltet das ab). Dungeon-Quests sind „optional“ markiert.
-- Aussehen (je Charakter unabhängig, in GuildPrideDB.routeStep): Größe (Knöpfe − und +), Breite (unten rechts ziehen),
-- Deckkraft (Strg + Mausrad), Transparent (Knopf T: nur Text mit Umriss, Bedienung erscheint unter der Maus).
-- Befehle: /gp levelroute größe 1.2 · breite 340 · deckkraft 0.7 · transparent · kampf · überspringen · erledigt · rückgängig
-- Die Logik (Reihenfolge, Stationen, Weg) steht in GuildPrideRouteGuide.lua, der Pfeil und die Pfadansicht in GuildPrideRouteUI.lua.
local ADDON, ns = ...
local L = ns.L
local G = ns.RouteGuide
local S = {}
ns.RouteStep = S

local MEDIA = "Interface\\AddOns\\GuildPrideForever\\Media\\"
local DEFAULT = { scale = 1, width = 320, alpha = 0.92, clear = false, open = false, fade = true }
local MIN_W, MAX_W = 240, 560
local MIN_S, MAX_S = 0.7, 1.8

local function P(name) return ns.Palette[name] end

---------------------------------------------------------------------
-- Einstellungen (rein, getestet)
---------------------------------------------------------------------
function S.Clamp(v, lo, hi, default)
    v = tonumber(v)
    if not v or v ~= v then return default end
    return math.max(lo, math.min(hi, v))
end

local function Cfg()
    if type(GuildPrideDB) ~= "table" then return DEFAULT end
    if type(GuildPrideDB.routeStep) ~= "table" then GuildPrideDB.routeStep = {} end
    local c = GuildPrideDB.routeStep
    c.scale = S.Clamp(c.scale, MIN_S, MAX_S, DEFAULT.scale)
    c.width = S.Clamp(c.width, MIN_W, MAX_W, DEFAULT.width)
    c.alpha = S.Clamp(c.alpha, 0.2, 1, DEFAULT.alpha)
    c.clear = c.clear == true
    c.open = c.open == true
    c.fade = c.fade ~= false
    return c
end
S.Cfg = Cfg

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win

local function StyleText(fs, clear)
    if not fs.base then
        local f, sz, fl = fs:GetFont()
        fs.base = { f, sz, fl }
    end
    local b = fs.base
    if b[1] and b[2] then pcall(fs.SetFont, fs, b[1], b[2], clear and "OUTLINE" or b[3]) end
end

local function SmallButton(parent, text, tip, fn)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(20, 18)
    b.t = b:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    b.t:SetAllPoints(); b.t:SetText(text)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints()
    if b.hl.SetColorTexture then b.hl:SetColorTexture(1, 1, 1, 0.12) end
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- Stand der Route neu holen und anzeigen
function S.Refresh()
    if not (win and win:IsShown()) then return end
    local info = G.Build(nil, nil)
    local lines, stops = G.Brief(info)
    local c = Cfg()
    win.focus = info.focus
    win.stops = stops

    win.level:SetText((L["Stufe %d"]):format(info.level or 1))
    if info.zone then
        win.bar:Set(info.done or 0, info.total or 0)
        win.barText:SetText((L["%s – %d %%"]):format(info.zone.name, info.percent or 0))
    else
        win.bar:Set(0, 1)
        win.barText:SetText(L["Gerade kein passendes Gebiet"])
    end

    -- Zeile „jetzt“: Anweisung mit Entfernung (Entfernung kommt live dazu)
    local sig = info.focus and (info.focus.id .. ":" .. info.focus.state) or "-"
    if sig ~= win.sig or GetTime() - (win.guideAt or 0) > 4 then
        win.sig, win.guideAt = sig, GetTime()
        win.guide = G.Guide(info.focus)
    end
    win.body:SetText(table.concat(lines, "\n"))
    if #stops == 0 and #lines == 0 then
        win.body:SetText("|cff92969d" .. L["Im Moment ist nichts frei. Erledige die Quests im Log oder steige eine Stufe auf."] .. "|r")
    end
    win.xpText:SetText(G.XPText() or "")
    win.skip:SetEnabled(stops[1] ~= nil and stops[1].kind == "accept")
    win.mark:SetEnabled(stops[1] ~= nil and stops[1].kind == "accept")
    win.undo:SetEnabled(G.CanUnskip())
    S.UpdateNow()
    S.Fit()
end

-- Entfernung und Anweisung (mehrmals pro Sekunde)
function S.UpdateNow()
    if not (win and win:IsShown()) then return end
    local g = win.guide
    local text = g and g.text or L["Gerade keine Quest auf der Route."]
    local angle, dist, arrived
    if g and g.aim then angle, dist, arrived = G.Pointer(g.aim) end
    if angle then
        text = text .. "  |cff92969d" .. (arrived and L["Da!"] or (L["%d Meter"]):format(math.floor(dist + 0.5))) .. "|r"
    end
    local col = arrived and "|cff8fc2a1" or "|cffe2c98d"
    win.now:SetText(col .. text .. "|r")
end

-- Höhe nach dem Inhalt
function S.Fit()
    if not win then return end
    local h = 40 + 34 + (win.now:GetStringHeight() or 14) + 8 + (win.body:GetStringHeight() or 14) + 8
        + (win.xpText:GetText() ~= "" and 16 or 0) + 64
    win:SetHeight(math.max(150, h))
end

function S.Apply()
    if not win then return end
    local c = Cfg()
    win:SetScale(c.scale)
    win:SetWidth(c.width)
    win.bg:SetShown(not c.clear)
    for _, e in ipairs(win.edge) do e:SetShown(not c.clear) end
    win.bg:SetAlpha(c.alpha)
    S.Combat()
    for _, fs in ipairs(win.texts) do StyleText(fs, c.clear) end
    win.bar:SetAlpha(c.clear and 0.8 or 1)
    -- transparent: Bedienung nur unter der Maus
    win.controls:SetAlpha(c.clear and 0 or 1)
    S.Fit()
end

-- Aktuelle Station: bei offenem Fenster die angezeigte, sonst (Befehle) frisch gerechnet
local function Station()
    if win and win:IsShown() then return win.stops and win.stops[1] end
    return G.Stops(G.Build(nil, nil).nodes)[1]
end

local function DoSkip()
    local st = Station()
    if not (st and st.kind == "accept") then return end
    local ids = {}
    for _, n in ipairs(st.nodes) do ids[#ids + 1] = n.id end
    if G.Skip(ids) then ns.Print((L["Levelroute: %s übersprungen (Rückgängig bringt es zurück)."]):format(st.name)) end
end
local function DoMark()
    local st = Station()
    if not (st and st.kind == "accept") then return end
    local ids = {}
    for _, n in ipairs(st.nodes) do ids[#ids + 1] = n.id end
    if G.MarkDone(ids) then ns.Print((L["Levelroute: %s als erledigt markiert (Rückgängig bringt es zurück)."]):format(st.name)) end
end
local function DoUndo()
    local n = G.Unskip()
    if n > 0 then ns.Print((L["Levelroute: %d Quests wieder auf der Route."]):format(n)) end
end

local function Build()
    win = CreateFrame("Frame", "GuildPrideRouteStep", UIParent)
    win:SetSize(DEFAULT.width, 220)
    win:SetPoint("RIGHT", UIParent, "RIGHT", -60, 40)
    win:SetFrameStrata("MEDIUM")
    win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true)
    if win.SetResizable then win:SetResizable(true) end
    if win.SetResizeBounds then win:SetResizeBounds(MIN_W, 120, MAX_W, 900)
    elseif win.SetMinResize then win:SetMinResize(MIN_W, 120) end
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    if ns.Kit and ns.Kit.KeepPosition then ns.Kit.KeepPosition(win, "GuildPrideRouteStep") end

    win.bg = win:CreateTexture(nil, "BACKGROUND"); win.bg:SetAllPoints()
    local c = P("obsidian")
    if c then win.bg:SetColorTexture(c[1], c[2], c[3], 1) end
    win.edge = ns.Edge(win, "edge", 0.9)
    win.texts = {}
    local function Text(template)
        local fs = win:CreateFontString(nil, "OVERLAY", template)
        win.texts[#win.texts + 1] = fs
        return fs
    end

    win.title = Text("GPFont_Normal")
    win.title:SetPoint("TOPLEFT", 12, -9); win.title:SetText(L["Levelroute"])
    ns.Paint(win.title, "heading")
    win.level = Text("GPFont_TextSmall")
    win.level:SetPoint("LEFT", win.title, "RIGHT", 10, 0)
    ns.Paint(win.level, "mutedCard")

    -- Bedienung (Kopf rechts)
    win.controls = CreateFrame("Frame", nil, win)
    win.controls:SetAllPoints()
    win.controls:SetFrameLevel(win:GetFrameLevel() + 5)
    win.close = SmallButton(win.controls, "x", L["Schließen"], function() S.Open(false) end)
    win.close:SetPoint("TOPRIGHT", -6, -7)
    win.clearBtn = SmallButton(win.controls, "T", L["Transparent: nur Text mit Umriss, die Bedienung erscheint unter der Maus"], function()
        Cfg().clear = not Cfg().clear; S.Apply()
    end)
    win.clearBtn:SetPoint("RIGHT", win.close, "LEFT", -2, 0)
    win.bigger = SmallButton(win.controls, "+", L["Größer (Strg + Mausrad: Deckkraft, unten rechts ziehen: Breite)"], function()
        Cfg().scale = S.Clamp(Cfg().scale + 0.1, MIN_S, MAX_S, 1); S.Apply()
    end)
    win.bigger:SetPoint("RIGHT", win.clearBtn, "LEFT", -2, 0)
    win.smaller = SmallButton(win.controls, "-", L["Kleiner"], function()
        Cfg().scale = S.Clamp(Cfg().scale - 0.1, MIN_S, MAX_S, 1); S.Apply()
    end)
    win.smaller:SetPoint("RIGHT", win.bigger, "LEFT", -2, 0)

    -- Balken: Fortschritt im Gebiet
    win.bar = ns.Kit.Bar(win, 100)
    win.bar:ClearAllPoints()
    win.bar:SetPoint("TOPLEFT", 12, -34); win.bar:SetPoint("TOPRIGHT", -12, -34)
    win:SetScript("OnSizeChanged", function() if win.bar.last then win.bar:Set(win.bar.last[1], win.bar.last[2]) end end)
    local barSet = win.bar.Set
    function win.bar:Set(v, m) self.last = { v, m }; barSet(self, v, m) end
    win.barText = Text("GPFont_MutedSmall")
    win.barText:SetPoint("TOPLEFT", win.bar, "BOTTOMLEFT", 0, -3); win.barText:SetPoint("RIGHT", -12, 0)
    win.barText:SetJustifyH("LEFT")

    win.now = Text("GPFont_Normal")
    win.now:SetPoint("TOPLEFT", win.barText, "BOTTOMLEFT", 0, -8); win.now:SetPoint("RIGHT", -12, 0)
    win.now:SetJustifyH("LEFT"); win.now:SetJustifyV("TOP"); win.now:SetWordWrap(true)

    win.body = Text("GPFont_TextSmall")
    win.body:SetPoint("TOPLEFT", win.now, "BOTTOMLEFT", 0, -8); win.body:SetPoint("RIGHT", -12, 0)
    win.body:SetJustifyH("LEFT"); win.body:SetJustifyV("TOP"); win.body:SetWordWrap(true); win.body:SetSpacing(2)

    win.xpText = Text("GPFont_MutedSmall")
    win.xpText:SetPoint("BOTTOMLEFT", 12, 64); win.xpText:SetPoint("RIGHT", -12, 0)
    win.xpText:SetJustifyH("LEFT")

    -- Fuß: Überspringen, Rückgängig, Pfad, Pfeil
    local function Btn(text, w, fn, tip)
        local b = ns.Kit.Button(win.controls, text, w, fn)
        b:SetSize(w, 22)
        b:SetScript("OnEnter", function(self)
            if not tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    win.skip = Btn(L["Überspringen"], 90, DoSkip, L["Die Quests dieser Station aus der Route nehmen. Rückgängig holt sie zurück."])
    win.skip:SetPoint("BOTTOMLEFT", 10, 8)
    win.mark = Btn(L["Erledigt"], 70, DoMark, L["Die Quests dieser Station als erledigt markieren, wenn das Spiel es nicht erkennt. Rückgängig holt sie zurück."])
    win.mark:SetPoint("LEFT", win.skip, "RIGHT", 4, 0)
    win.undo = Btn(L["Rückgängig"], 84, DoUndo)
    win.undo:SetPoint("LEFT", win.mark, "RIGHT", 4, 0)
    win.path = Btn(L["Pfad"], 50, function() if ns.RouteUI then ns.RouteUI.Open(true) end end, L["Große Übersicht mit allen Stationen als Pfad"])
    win.path:SetPoint("BOTTOMLEFT", 10, 34)
    win.arrowBtn = Btn(L["Pfeil"], 50, function() if ns.RouteUI then ns.RouteUI.ToggleArrow() end end, L["Richtungspfeil zur nächsten Station ein- oder ausschalten"])
    win.arrowBtn:SetPoint("LEFT", win.path, "RIGHT", 4, 0)
    win.stop = nil

    -- Breite ziehen (unten rechts)
    win.grip = CreateFrame("Button", nil, win.controls)
    win.grip:SetSize(14, 14); win.grip:SetPoint("BOTTOMRIGHT", -2, 2)
    win.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    win.grip:SetScript("OnMouseDown", function() win:StartSizing("BOTTOMRIGHT") end)
    win.grip:SetScript("OnMouseUp", function()
        win:StopMovingOrSizing()
        local w = win:GetWidth()
        Cfg().width = S.Clamp(w, MIN_W, MAX_W, DEFAULT.width)
        S.Apply(); S.Refresh()
    end)

    -- Deckkraft mit Strg + Mausrad
    win:EnableMouseWheel(true)
    win:SetScript("OnMouseWheel", function(_, delta)
        if IsControlKeyDown and IsControlKeyDown() then
            Cfg().alpha = S.Clamp(Cfg().alpha + (delta > 0 and 0.05 or -0.05), 0.2, 1, 0.92)
            S.Apply()
        end
    end)

    -- Bedienung im Transparent-Modus nur unter der Maus
    local acc, refreshAcc = 0, 0
    win:SetScript("OnUpdate", function(self, elapsed)
        acc = acc + (elapsed or 0)
        refreshAcc = refreshAcc + (elapsed or 0)
        if acc < 0.15 then return end
        acc = 0
        if Cfg().clear then
            self.controls:SetAlpha((self.IsMouseOver and self:IsMouseOver()) and 1 or 0)
        end
        S.UpdateNow()
        if refreshAcc > 5 then refreshAcc = 0; S.Refresh() end
    end)
    win:SetScript("OnShow", function() S.Apply(); S.Refresh() end)
    win:SetScript("OnHide", function() end)
    win:Hide()

    G.OnChange(function() if win and win:IsShown() then S.Refresh() end end)
end

function S.Open(on)
    if not win then Build() end
    if on == nil then on = not win:IsShown() end
    if type(GuildPrideDB) == "table" then Cfg().open = on and true or false end
    win:SetShown(on)
    if on then S.Apply(); S.Refresh() end
end
function S.Window() return win end

---------------------------------------------------------------------
-- Befehle: /gp levelroute größe 1.2 · breite 340 · deckkraft 0.7 · transparent · kampf · überspringen · erledigt · rückgängig
---------------------------------------------------------------------
function S.Command(rest)
    local word, arg = strtrim(rest or ""):lower():match("^(%S*)%s*(.*)$")
    local c = Cfg()
    if word == "größe" or word == "groesse" or word == "scale" or word == "grösse" then
        c.scale = S.Clamp((arg:gsub(",", ".")), MIN_S, MAX_S, c.scale)
    elseif word == "breite" or word == "width" then
        c.width = S.Clamp(arg, MIN_W, MAX_W, c.width)
    elseif word == "deckkraft" or word == "alpha" then
        c.alpha = S.Clamp((arg:gsub(",", ".")), 0.2, 1, c.alpha)
    elseif word == "transparent" or word == "klar" then
        c.clear = not c.clear
    elseif word == "kampf" or word == "combat" then
        c.fade = not c.fade
        ns.Print(c.fade and L["Levelroute: Fenster blendet sich im Kampf aus."] or L["Levelroute: Fenster bleibt im Kampf sichtbar."])
        S.Combat()
        return true
    elseif word == "erledigt" or word == "done" then
        S.Refresh(); DoMark()
        return true
    elseif word == "überspringen" or word == "ueberspringen" or word == "skip" then
        S.Refresh(); DoSkip()
        return true
    elseif word == "rückgängig" or word == "rueckgaengig" or word == "undo" then
        DoUndo()
        return true
    elseif word == "reset" then
        GuildPrideDB.routeStep = nil
    else
        return false
    end
    if not win then Build() end
    S.Apply(); S.Refresh()
    return true
end

-- Im Kampf ausblenden (nur das Fenster, der Pfeil bleibt)
local inCombat = false
function S.Combat()
    if not win then return end
    local c = Cfg()
    local hide = c.fade and inCombat
    win:SetAlpha(hide and 0.15 or (c.clear and 1 or math.max(0.55, c.alpha)))
    win:EnableMouse(not hide)
end
local combat = CreateFrame("Frame")
ns.RegisterEvents(combat, "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED")
combat:SetScript("OnEvent", function(_, event)
    inCombat = event == "PLAYER_REGEN_DISABLED"
    S.Combat()
end)

-- Beim Einloggen wieder öffnen, wenn es beim Ausloggen offen war
local login = CreateFrame("Frame")
ns.RegisterEvents(login, "PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function()
    if G.Wanted() and type(GuildPrideDB) == "table" and type(GuildPrideDB.routeStep) == "table" and GuildPrideDB.routeStep.open == true then
        ns.Try(S.Open, true)
    end
end)
