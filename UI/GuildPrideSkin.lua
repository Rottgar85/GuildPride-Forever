-- GuildPride: Einheitlicher Look für alle Knöpfe, Eingabefelder und Dialoge
-- Wandelt Blizzard-Standardelemente in den gewählten Style um (GuildPrideTheme.lua).
local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\GuildPrideForever\\Media\\"
local Paint, PaintEnabled = ns.Paint, ns.PaintEnabled
local skinned = setmetatable({}, { __mode = "k" })

local function HideRegions(obj, ...)
    for i = 1, select("#", ...) do
        local r = obj[select(i, ...)]
        if r and r.SetAlpha then r:SetAlpha(0) end
    end
end

-- Knopf (UIPanelButtonTemplate) -> dunkler Stahlknopf mit feinem Goldrand
local function SkinButton(btn)
    if skinned[btn] then return end
    skinned[btn] = true
    HideRegions(btn, "Left", "Middle", "Right", "LeftSeparator", "RightSeparator")
    local n = btn:GetNormalTexture(); if n then n:SetAlpha(0) end
    local p = btn:GetPushedTexture(); if p then p:SetAlpha(0) end
    local d = btn:GetDisabledTexture(); if d then d:SetAlpha(0) end

    local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetAllPoints()
    bg:SetTexture(MEDIA .. "nav")
    btn.gpBg = bg
    bg.gpEdge = ns.Edge(btn, "edgeButton")
    PaintEnabled(bg, btn:IsEnabled())
    Paint(bg, "tex")

    local hl = btn:GetHighlightTexture()
    if hl then
        hl:SetTexture(nil)
        Paint(hl, "glow", 0.15)
        hl:ClearAllPoints(); hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
    end

    btn:SetNormalFontObject(GPFont_Button)
    btn:SetHighlightFontObject(GPFont_Button)
    btn:SetDisabledFontObject(GPFont_ButtonOff)

    btn:HookScript("OnMouseDown", function(self) if self:IsEnabled() then bg:SetTexture(MEDIA .. "nav_active") end end)
    btn:HookScript("OnMouseUp", function() bg:SetTexture(MEDIA .. "nav") end)
    hooksecurefunc(btn, "SetEnabled", function(_, on) PaintEnabled(bg, on) end)
    hooksecurefunc(btn, "Disable", function() PaintEnabled(bg, false) end)
    hooksecurefunc(btn, "Enable", function() PaintEnabled(bg, true) end)
end
ns.SkinButton = SkinButton

-- Schließen-Kreuz
local function SkinClose(btn)
    if skinned[btn] then return end
    skinned[btn] = true
    btn:SetSize(22, 22)
    btn:SetNormalTexture(MEDIA .. "close")
    btn:SetPushedTexture(MEDIA .. "close_hover")
    btn:SetHighlightTexture(MEDIA .. "close_hover")
    if btn.SetDisabledTexture then btn:SetDisabledTexture(MEDIA .. "close") end
end
ns.SkinClose = SkinClose

-- Eingabefeld (InputBoxTemplate)
local function SkinEditBox(eb)
    if skinned[eb] then return end
    skinned[eb] = true
    HideRegions(eb, "Left", "Middle", "Right")
    local bg = eb:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetPoint("TOPLEFT", -6, 2)
    bg:SetPoint("BOTTOMRIGHT", 2, -2)
    bg:SetTexture(MEDIA .. "input")
    Paint(bg, "tex")
    ns.Edge(eb, "edge", 1, 0, bg)
    eb:SetFontObject(GPFont_Text)
    eb:SetTextInsets(2, 2, 0, 0)
end
ns.SkinEditBox = SkinEditBox

-- Dialogfenster: Goldrahmen wie das Gildenfenster (ns.GoldFrame, GuildPrideTheme.lua).
-- Geht für BackdropTemplate, BasicFrameTemplate(WithInset) und schlichte Frames.
local function SkinDialog(f)
    if not f or skinned[f] then return f end
    skinned[f] = true
    ns.GoldFrame(f)
    local close = rawget(f, "CloseButton")
    if close then SkinClose(close) end
    return f
end
ns.SkinDialog = SkinDialog

---------------------------------------------------------------------
-- Rekursiv alle Elemente eines Fensters umstylen
---------------------------------------------------------------------
-- skipPages: die Seiten des Hauptfensters auslassen (jede kommt dran, wenn sie gewählt wird)
local function Walk(obj, skipPages)
    if not obj or not obj.GetObjectType then return end
    local t = obj:GetObjectType()
    if t == "Button" and obj.Left and obj.Middle and obj.Right then
        SkinButton(obj)
    elseif t == "EditBox" and obj.Left and obj.Middle then
        SkinEditBox(obj)
    end
    -- Blizzard-Schließen-Knopf erkennen
    if t == "Button" and not skinned[obj] then
        local n = obj.GetNormalTexture and obj:GetNormalTexture()
        local tex = n and n.GetAtlas and n:GetAtlas()
        local file = n and n.GetTexture and n:GetTexture()
        if (tex and tex:find("RedButton%-Exit")) or (type(file) == "string" and file:find("UI%-Panel%-MinimizeButton")) then
            SkinClose(obj)
        end
    end
    if obj.GetChildren then
        for _, child in ipairs({ obj:GetChildren() }) do
            if not (skipPages and rawget(child, "tabId")) then Walk(child, skipPages) end
        end
    end
end

local function SkinAll(skipPages)
    Walk(GuildPrideFrame, skipPages)
    for _, name in ipairs({ "GuildPrideCreateEvent", "GuildPrideMemberToast", "GuildPridePollDialog", "GuildPrideCopyFrame" }) do
        local f = _G[name]
        if f then SkinDialog(f); Walk(f) end
    end
end
-- Eine Seite des Hauptfensters (ruft SelectTab)
function ns.SkinPage(page) Walk(page) end

-- Eigene Zusatzfenster (Sicherung, DKP-Protokoll, Aufstellung, Bewerbungen):
-- Knöpfe und Eingabefelder im GuildPride-Design
function ns.SkinWindow(f)
    if not f then return end
    SkinDialog(f)
    Walk(f)
end

---------------------------------------------------------------------
-- Blizzards Gildenfenster und Mitglieder-Detail im GuildPride-Look (dort werden
-- Rang und Notizen geändert). Nur Optik: eigene Texturen darauf, Blizzards Grafik
-- durchsichtig. Keine Felder an Blizzards Frames schreiben, keine Skripte ersetzen,
-- nichts verschieben – sonst sperrt Forever die Aktionen dort (Taint).
---------------------------------------------------------------------
do
    local done = setmetatable({}, { __mode = "k" })

    local function Fade(obj, ...)
        for i = 1, select("#", ...) do
            local r = obj[select(i, ...)]
            if type(r) == "table" and r.SetAlpha then r:SetAlpha(0) end
        end
    end

    local function Gold(f)
        local made = {}
        local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
        bg:SetAllPoints()
        bg:SetTexture(MEDIA .. "bg")
        Paint(bg, "tex")
        made[1] = bg
        for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                                { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
            local t = f:CreateTexture(nil, "BORDER")
            Paint(t, "accent")
            t:SetPoint(edge[1]); t:SetPoint(edge[2])
            if edge[3] then t:SetWidth(2) else t:SetHeight(2) end
            made[#made + 1] = t
        end
        return made
    end

    local function Plate(button)
        if type(button) ~= "table" or done[button] then return end
        done[button] = true
        Fade(button, "Left", "Middle", "Right")
        local bg = button:CreateTexture(nil, "BACKGROUND", nil, -1)
        bg:SetAllPoints()
        bg:SetTexture(MEDIA .. "nav")
        Paint(bg, "tex")
        ns.Edge(button, "edgeButton")
    end

    -- Blizzards Dialogfenster (Einladen) tragen den Look nur, solange sie dafür offen
    -- sind: Dieselben Fenster benutzt Blizzard auch für alle anderen Rückfragen.
    local popups = setmetatable({}, { __mode = "k" })
    function ns.SkinBlizzardPopup(popup)
        local look = popups[popup]
        if not look then
            look = { own = Gold(popup), faded = {} }
            popups[popup] = look
            for _, key in ipairs({ "Border", "BG" }) do
                local r = popup[key]
                if type(r) == "table" and r.SetAlpha then look.faded[#look.faded + 1] = r end
            end
            popup:HookScript("OnHide", function()
                for _, t in ipairs(look.own) do t:Hide() end
                for _, r in ipairs(look.faded) do r:SetAlpha(1) end
            end)
        end
        for _, t in ipairs(look.own) do t:Show() end
        for _, r in ipairs(look.faded) do r:SetAlpha(0) end
    end

    -- Blizzards X im GuildPride-Look
    local function Cross(button, x, y)
        if type(button) ~= "table" or done[button] then return end
        done[button] = true
        SkinClose(button)
        if x then
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", x, y)
        end
    end

    function ns.SkinBlizzardGuild()
        local f = rawget(_G, "CommunitiesFrame")
        if type(f) ~= "table" then return end
        if not done[f] then
            done[f] = true
            Fade(f, "NineSlice", "Bg", "TopTileStreaks")
            Gold(f)
            Plate(f.InviteButton)
            Plate(f.GuildLogButton)
            Cross(f.CloseButton)
        end
        -- Liste: erscheint notfalls allein (ns.AttachBlizzardMember), braucht dann Grund
        local list = f.MemberList
        if type(list) == "table" and not done[list] then
            done[list] = true
            Gold(list)
            -- eigenes X: nur zu sehen, solange die Liste allein neben GuildPride steht
            local x = CreateFrame("Button", nil, list)
            x:SetPoint("TOPRIGHT", -4, 24)
            x:SetFrameLevel((list:GetFrameLevel() or 1) + 20)
            SkinClose(x)
            x:SetScript("OnClick", function() ns.ReleaseBlizzardParts() end)
            x:Hide()
            ns.blizzardListClose = x
        end
        local detail = f.GuildMemberDetailFrame
        if type(detail) == "table" and not done[detail] then
            done[detail] = true
            Fade(detail, "Border")
            Gold(detail)
            Plate(detail.RemoveButton)
            Plate(detail.GroupInviteButton)
            Cross(detail.CloseButton, -6, -6)
            -- X am Mitglieds-Fenster schließt auch die Liste daneben
            detail:HookScript("OnHide", function() ns.ReleaseBlizzardParts() end)
            for _, key in ipairs({ "NoteBackground", "OfficerNoteBackground" }) do
                local box = detail[key]
                if type(box) == "table" and box.SetBackdropBorderColor then Paint(box, "accent", 0.8) end
            end
        end
    end

    local watch = CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_LOGIN")
    watch:RegisterEvent("ADDON_LOADED")
    watch:SetScript("OnEvent", function() ns.Try(ns.SkinBlizzardGuild) end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    SkinAll()
    -- Nachträglich erzeugte Elemente (z. B. Listenzeilen) beim Öffnen mitnehmen, Seiten erst beim Wählen
    GuildPrideFrame:HookScript("OnShow", function() C_Timer.After(0, function() SkinAll(true) end) end)
    if GuildPrideCreateEvent then GuildPrideCreateEvent:HookScript("OnShow", function() Walk(GuildPrideCreateEvent) end) end
    if GuildPridePollDialog then GuildPridePollDialog:HookScript("OnShow", function() Walk(GuildPridePollDialog) end) end
end)
