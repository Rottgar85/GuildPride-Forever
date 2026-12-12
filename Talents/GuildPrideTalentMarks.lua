-- GuildPride Talentplaner: Markierung im Talentfenster von WoW Forever und Fortschritt daneben
-- Das Talentfenster ist PlayerSpellsFrame.TalentsFrame (Blizzard_PlayerSpells, lädt bei Bedarf). Seine Knöpfe
-- liefern GetNodeID() und GetNodeInfo(); aufgezählt werden sie mit EnumerateAllTalentButtons().
-- Bewusst KEIN EventRegistry-Rückruf und kein Überschreiben von Blizzard-Methoden: ein eigener Aufruf mitten in
-- Blizzards Talent-Code könnte ihn „tainten“ (Zauber landen beim Lernen auf der Aktionsleiste). Stattdessen:
-- HookScript auf OnShow/OnHide (sichere Nach-Hooks) und Spiel-Ereignisse an einem eigenen Frame.
-- Markiert wird mit eigenen Rahmen ÜBER den Knöpfen (eigene Frames, keine Maus, an den Knopf geheftet). An Blizzards
-- Knöpfen und Texturen wird nichts verändert, es wird nichts gesetzt und nichts geklickt. Kein OnUpdate:
-- aktualisiert wird nur bei Ereignissen und höchstens einmal je Frame-Durchlauf.
--   Grün = wie im Zielbuild · Gelb = fehlt noch · Rot = anders verteilt · ohne Rahmen = gehört nicht zum Build
local ADDON, ns = ...
local L = ns.L
local TP = ns.TalentPlan
if not TP then return end
local D, B = TP.Data, TP.Builds
local M = {}
TP.Marks = M

M.COLORS = { ok = { 0.25, 0.9, 0.3 }, todo = { 1, 0.82, 0.1 }, wrong = { 1, 0.25, 0.2 } }

function M.Wanted() return type(GuildPrideDB) ~= "table" or GuildPrideDB.talentMarks ~= false end
function M.SetWanted(on)
    if type(GuildPrideDB) == "table" then GuildPrideDB.talentMarks = on and true or false end
    M.Refresh()
end

local frame          -- PlayerSpellsFrame.TalentsFrame, sobald geladen
local holder         -- eigener Träger der Rahmen (Kind des Talentfensters: blendet mit aus)
local panel          -- Fortschritt neben dem Fenster
local marks = {}     -- Liste eigener Rahmen
M.marks = marks
M.state = { attached = false, buttons = 0, marked = 0, reason = nil }

local function Call(obj, method, ...)
    local fn = obj and obj[method]
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, obj, ...)
    if ok and not ns.IsSecret(a) then return a end
    return nil
end

---------------------------------------------------------------------
-- Rahmen
---------------------------------------------------------------------
local function NewMark()
    local f = CreateFrame("Frame", nil, holder)
    f:EnableMouse(false)
    f.edges = {}
    for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", "h" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "h" }, { "TOPLEFT", "BOTTOMLEFT", "v" }, { "TOPRIGHT", "BOTTOMRIGHT", "v" } }) do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(1, 1, 1, 1)
        t:SetPoint(p[1], f, p[1], 0, 0); t:SetPoint(p[2], f, p[2], 0, 0)
        if p[3] == "h" then t:SetHeight(2) else t:SetWidth(2) end
        f.edges[i] = t
    end
    f.glow = f:CreateTexture(nil, "ARTWORK")
    f.glow:SetAllPoints(); f.glow:SetColorTexture(1, 1, 1, 0.12)
    f.badge = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.badge:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 4)
    return f
end
local function Paint(f, status, info)
    local c = M.COLORS[status]
    for _, t in ipairs(f.edges) do t:SetVertexColor(c[1], c[2], c[3], 1) end
    f.glow:SetVertexColor(c[1], c[2], c[3], 1)
    f.glow:SetShown(status ~= "ok")
    local badge = ""
    if status == "todo" then badge = "+" .. (info.target - info.have)
    elseif status == "wrong" then badge = info.target > 0 and ("-" .. (info.have - info.target)) or "x" end
    f.badge:SetText(badge)
    f.status, f.badgeText = status, badge

    f.badge:SetTextColor(c[1], c[2], c[3])
end
local function HideFrom(i) for k = i, #marks do marks[k]:Hide(); marks[k]:ClearAllPoints() end end

---------------------------------------------------------------------
-- Was gerade gilt (Build, Daten, Vergleich) – auch für das Fortschrittsfeld
---------------------------------------------------------------------
-- Gibt { build, c, cur, cmp, next, why, note } zurück; why = Grund, warum nicht markiert wird
function M.Status()
    local ch = B.Mine()
    local build = ch and B.Active(ch)
    local st = { build = build }
    if not build then st.why = L["Kein Zielbuild gewählt – im Talentplaner einen Build als Ziel festlegen."]; return st end
    local _, class = UnitClass("player")
    if build.class ~= class then st.why = L["Der Zielbuild gehört zu einer anderen Klasse."]; return st end
    local c = D.For(class)
    if not c then st.why = L["Talentdaten fehlen noch – Talentfenster einmal öffnen oder /reload."]; return st end
    st.c = c
    local problems = B.Validate(c, build)
    if B.Broken(problems) then st.note = (L["Build hat %d Fehler – im Planer prüfen."]):format(#problems) end
    for _, p in ipairs(problems) do if p.kind == "unknown" then st.note = L["Build enthält Talente, die es nicht mehr gibt."] end end
    local cur = D.Current(c)
    if not cur then st.why = L["Deine Talente sind gerade nicht lesbar."]; return st end
    st.cur = cur
    st.cmp = B.Compare(c, build, cur)
    st.next, st.blocked = B.Next(c, build, cur)
    local have = 0
    for _, s in ipairs(cur.spent) do have = have + s end
    local level = ns.Bounded(UnitLevel("player"), 1, 100)
    if level and st.cmp and st.cmp.target > have + (cur.free or 0) then
        st.levelNote = (L["Der Build braucht %d Punkte, auf Stufe %d hast du %d."]):format(st.cmp.target, level, have + (cur.free or 0))
    end
    return st
end

---------------------------------------------------------------------
-- Markieren
---------------------------------------------------------------------
-- Zustand der angezeigten Knöpfe; inspiziert das Fenster einen anderen Spieler, wird nichts markiert
local function Shown()
    if not (frame and frame:IsVisible()) then return false, nil end
    if Call(frame, "IsInspecting") then return false, L["Anderer Spieler im Talentfenster: keine Markierung."] end
    return true
end

local function MarkButtons(st)
    local cmp, c = st.cmp, st.c
    local n, buttons = 0, 0
    local okI, iter, state, start = pcall(frame.EnumerateAllTalentButtons, frame)
    if not okI or type(iter) ~= "function" then M.state.reason = L["Talentknöpfe nicht gefunden."]; return 0, 0 end
    -- Ränge aus den Knöpfen: zeigt das Fenster den zweiten Talentsatz, gilt dessen Verteilung
    local shownConfig = Call(frame, "GetConfigID")
    local cur = st.cur
    if shownConfig and shownConfig ~= cur.config then
        cur = D.Current(c, shownConfig) or cur
        cmp = B.Compare(c, st.build, cur) or cmp
    end
    for button in iter, state, start do
        buttons = buttons + 1
        if buttons > 600 then break end
        local id = Call(button, "GetNodeID")
        local info = id and cmp.nodes[id]
        if info and type(button) == "table" and button:IsShown() then
            n = n + 1
            local f = marks[n] or NewMark()
            marks[n] = f
            f:ClearAllPoints()
            f.nodeID = id
            f:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
            f:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
            f:SetFrameLevel((button:GetFrameLevel() or 1) + 6)
            Paint(f, info.status, info)
            f:Show()
        end
    end
    return n, buttons
end

local function Update()
    M.pending = false
    if not frame then return end
    local ok, why = Shown()
    local st = ok and M.Wanted() and M.Status() or {}
    local n, buttons = 0, 0
    if ok and M.Wanted() and st.cmp then n, buttons = MarkButtons(st) end
    HideFrom(n + 1)
    M.state.marked, M.state.buttons = n, buttons
    M.state.reason = why or st.why
    if M.UpdatePanel then M.UpdatePanel(ok and st or nil, why) end
end
M.Update = Update

-- Höchstens einmal je Durchlauf (mehrere Ereignisse hintereinander → eine Aktualisierung)
function M.Refresh()
    if M.pending or not frame then return end
    M.pending = true
    C_Timer.After(0, function() ns.Try(Update) end)
end

---------------------------------------------------------------------
-- Fortschritt neben dem Talentfenster
---------------------------------------------------------------------
local function Line(st)
    local c, cmp = st.c, st.cmp
    local out = {}
    out[#out + 1] = "|cffffd100" .. (L["Talentbuild: %s"]):format(st.build.name) .. "|r"
    out[#out + 1] = (L["%d von %d Zielpunkten korrekt verteilt"]):format(cmp.correct, cmp.target)
    out[#out + 1] = (L["%d Talentpunkte noch offen"]):format(cmp.missing)
    if cmp.wrong > 0 then out[#out + 1] = "|cffff6050" .. (L["%d Talente weichen vom Zielbuild ab"]):format(cmp.wrong) .. "|r" end
    out[#out + 1] = (L["Fortschritt: %d %%"]):format(cmp.percent)
    if st.cur.free and st.cur.free > 0 then out[#out + 1] = (L["Freie Talentpunkte: %d"]):format(st.cur.free) end
    if st.next then
        local node = c.nodes[st.next]
        out[#out + 1] = "|cff40ff40" .. (L["Nächster Punkt: %s"]):format(D.Name(c, st.next)) .. "|r"
        out[#out + 1] = "|cffaaaaaa" .. (L["%s, Reihe %d"]):format(D.TreeName(c, node.tree), node.row) .. "|r"
    elseif st.blocked then
        out[#out + 1] = "|cffaaaaaa" .. st.blocked .. "|r"
    elseif cmp.missing == 0 and cmp.wrong == 0 then
        out[#out + 1] = "|cff40ff40" .. L["Build vollständig verteilt."] .. "|r"
    end
    if st.levelNote then out[#out + 1] = "|cffaaaaaa" .. st.levelNote .. "|r" end
    if st.note then out[#out + 1] = "|cffff8060" .. st.note .. "|r" end
    return table.concat(out, "\n")
end

local function BuildPanel()
    panel = CreateFrame("Frame", "GuildPrideTalentProgress", frame, "BackdropTemplate")
    panel:SetSize(230, 200)
    panel:SetPoint("TOPLEFT", frame:GetParent() or frame, "TOPRIGHT", 4, -30)
    panel:SetFrameStrata("HIGH")
    if ns.SkinDialog then ns.Try(ns.SkinDialog, panel) end
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", 10, -10); panel.title:SetText("GuildPride · " .. L["Talentplaner"])
    panel.text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.text:SetPoint("TOPLEFT", 10, -30); panel.text:SetPoint("RIGHT", -10, 0)
    panel.text:SetJustifyH("LEFT"); panel.text:SetJustifyV("TOP")
    panel.open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.open:SetSize(100, 20); panel.open:SetPoint("BOTTOMLEFT", 10, 8); panel.open:SetText(L["Planer"])
    panel.open:SetScript("OnClick", function() if TP.OpenPlanner then TP.OpenPlanner(true) end end)
    panel.next = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.next:SetSize(100, 20); panel.next:SetPoint("LEFT", panel.open, "RIGHT", 6, 0); panel.next:SetText(L["Build wechseln"])
    panel.next:SetScript("OnClick", function()
        local ch = B.Mine()
        local list = B.List(ch)
        if #list == 0 then return end
        local pick = list[1].id
        for i, e in ipairs(list) do if e.id == (ch and ch.active) then pick = list[i % #list + 1].id end end
        B.SetActive(pick)
        M.Refresh()
    end)
    if ns.SkinButton then ns.Try(ns.SkinButton, panel.open); ns.Try(ns.SkinButton, panel.next) end
    panel:EnableMouse(true)
end

function M.UpdatePanel(st, why)
    if not frame then return end
    if not panel then BuildPanel() end
    if not st or not M.Wanted() then panel:Hide(); return end
    local text
    if st.cmp then text = Line(st)
    else text = "|cffaaaaaa" .. tostring(st.why or why or "") .. "|r" end
    panel.text:SetText(text)
    panel:SetHeight(math.max(110, (tonumber(panel.text:GetStringHeight()) or 80) + 64))
    panel.next:SetEnabled(#B.List(B.Mine()) > 1)
    panel:Show()
end
M.Line = Line

---------------------------------------------------------------------
-- Anbinden, sobald Blizzard_PlayerSpells geladen ist
---------------------------------------------------------------------
function M.Attach()
    if frame then return true end
    local psf = rawget(_G, "PlayerSpellsFrame")
    local tf = type(psf) == "table" and psf.TalentsFrame
    if type(tf) ~= "table" or type(tf.EnumerateAllTalentButtons) ~= "function" or type(tf.HookScript) ~= "function" then
        M.state.reason = L["Talentfenster nicht erkannt."]
        return false
    end
    frame = tf
    holder = CreateFrame("Frame", nil, tf)
    holder:SetAllPoints(tf)
    holder:SetFrameLevel((tf:GetFrameLevel() or 100) + 20)
    holder:EnableMouse(false)
    -- Blizzard baut die Knöpfe beim Öffnen erst im nächsten Bild auf: sofort und kurz danach noch einmal
    tf:HookScript("OnShow", function()
        M.Refresh()
        C_Timer.After(0.3, function() if frame:IsVisible() then M.Refresh() end end)
    end)
    tf:HookScript("OnHide", function() HideFrom(1); if panel then panel:Hide() end end)
    -- Reiter „Primär/Sekundär“: zeigt einen anderen Talentsatz, ohne dass ein Ereignis kommt
    local tabs = type(tf.TabSystem) == "table" and tf.TabSystem.tabs
    for _, tab in ipairs(type(tabs) == "table" and tabs or {}) do
        if type(tab) == "table" and type(tab.HookScript) == "function" then
            pcall(tab.HookScript, tab, "OnClick", function() C_Timer.After(0.1, M.Refresh) end)
        end
    end
    M.state.attached = true
    M.state.reason = nil
    if tf:IsVisible() then M.Refresh() end
    return true
end

local function Loaded(name)
    local A = rawget(_G, "C_AddOns")
    local fn = A and A.IsAddOnLoaded or rawget(_G, "IsAddOnLoaded")
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, name)
    return ok and v and true or false
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "ADDON_LOADED", "PLAYER_LOGIN", "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "TRAIT_CONFIG_UPDATED",
    "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == "Blizzard_PlayerSpells" then ns.Try(M.Attach) end
        return
    end
    if event == "PLAYER_LOGIN" then
        if Loaded("Blizzard_PlayerSpells") then ns.Try(M.Attach) end
        return
    end
    if frame and frame:IsVisible() then M.Refresh() end
end)

-- Nach Änderungen an Builds oder Daten (Talentplaner, Einlesen)
local oldChanged = TP.Changed
function TP.Changed(why)
    if oldChanged then ns.Try(oldChanged, why) end
    ns.Debounce("talentSnap", 3, function() ns.Try(B.Snapshot) end)
    if ns.Intel and ns.Intel.Touch then ns.Intel.Touch("talents") end
    M.Refresh()
end
