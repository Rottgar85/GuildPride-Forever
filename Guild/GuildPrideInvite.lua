-- GuildPride: Gildeneinladung auf WoW Forever (Vorbild: das Addon Guildy)
--
-- Forever sperrt die Gildeneinladung für alles, was ein Addon auslöst: direkter Aufruf,
-- /ginvite im Makro, vom Addon geöffnete Dialoge und gefüllte Chatzeilen. Sauber bleibt
-- ein sicherer Klick auf Blizzards eigenen Knopf „Mitglied einladen“
-- (CommunitiesFrame.InviteButton): Blizzard öffnet seinen normalen Einladedialog, und der
-- Spieler tippt den Namen dort selbst ein. GuildPride trägt nichts ein.
--
-- Wichtig dafür: Blizzards Gildenfenster darf nie von Addon-Code geschlossen werden
-- (siehe „parken“ unten), sonst blockiert Forever die Einladung.
--
-- Der sichere Klick: Beim Überfahren legt sich ein unsichtbarer sicherer Knopf über
-- unseren Einladen-Knopf. Er hängt an UIParent und wird absolut platziert, nie an unser
-- Fenster geankert: So bleibt das GuildPride-Fenster ungeschützt und lässt sich im Kampf
-- schließen.
--
-- Blizzards Knopf geht nur, wenn Blizzards Gildenfenster geladen ist und darin die Gilde
-- ausgewählt hat. Das passiert, sobald Blizzard es selbst öffnet (Taste J, Gildenknopf der
-- Mikroleiste). Ist das noch nicht geschehen, klickt der erste Klick sicher den Gildenknopf
-- der Mikroleiste (Blizzard lädt sein Fenster und wählt die Gilde, wir parken es), der
-- zweite Klick öffnet den Einladedialog.
local _, ns = ...
local L = ns.L
if not ns.IS_FOREVER then return end

-- Blizzards Einladeknopf, wenn sein Gildenfenster geladen ist und die Gilde zeigt
local function BlizzardInviteButton()
    local frame = rawget(_G, "CommunitiesFrame")
    local button = frame and frame.InviteButton
    if type(button) ~= "table" or not button.IsEnabled or not button:IsEnabled() then return nil end
    local guildClub = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
    if not guildClub or not frame.GetSelectedClubId then return nil end
    local ok, selected = pcall(frame.GetSelectedClubId, frame)
    if not ok or selected ~= guildClub then return nil end
    return button
end

local function Clean(raw)
    if type(raw) ~= "string" then return "" end
    return (raw:gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "))
end

-- Läuft gerade der Vorbereitungsklick? Dann schaltet der ToggleGuildFrame-Hook
-- (GuildPrideUI.lua) unser Fenster nicht um.
local priming = false
function ns.InvitePriming() return priming end

---------------------------------------------------------------------
-- Blizzards Gildenfenster „parken“ statt schließen (wie Guildy)
--
-- Schließt Addon-Code Blizzards Gildenfenster (HideUIPanel, Hide), laufen dessen
-- OnHide-Teile „verseucht“ (Taint). Danach blockiert Forever die Einladung über
-- Blizzards Dialog mit „nur für Blizzard-Oberfläche“ – auch mit selbst getipptem Namen
-- (im Spiel gesehen 18.11.2026). Guildy öffnet und schließt Blizzards Fenster darum nie
-- selbst. Wir genauso: Öffnet J es, machen wir es unsichtbar, winzig und schieben es
-- aus dem Bild (nur Alpha, Größe und Position, kein Blizzard-Code läuft). Winzig, weil
-- die Position allein nicht reicht: Im Spiel (3.12.2026) blieb das unsichtbare Fenster
-- anklickbar auf dem Bildschirm. Öffnen und schließen tut es weiter nur Blizzard
-- (J, Gildenknopf, Esc, sicherer Klick auf sein X).
---------------------------------------------------------------------
local parked, placing, saved = false, false, nil
local TINY = 0.001
local showBlizzard = false      -- Spieler will Blizzards Fenster sehen (bis es wieder zugeht)

local function Host() return rawget(_G, "CommunitiesFrame") end

local function Park()
    local f = Host()
    if not f then return end
    if not parked then
        saved = { alpha = f:GetAlpha(), scale = f.GetScale and f:GetScale(), clamped = f.IsClampedToScreen and f:IsClampedToScreen(), points = {} }
        for i = 1, f:GetNumPoints() do saved.points[i] = { f:GetPoint(i) } end
        parked = true
    end
    placing = true
    pcall(function()
        f:SetAlpha(0)
        if f.SetScale then f:SetScale(TINY) end
        if f.SetClampedToScreen then f:SetClampedToScreen(false) end
        f:ClearAllPoints()
        f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -4000, -4000)
    end)
    placing = false
end

---------------------------------------------------------------------
-- Einzelne Teile des geparkten Fensters zeigen (Mitglieds-Fenster, zur Not die Liste):
-- Sie ignorieren Größe und Durchsichtigkeit des versteckten Elternfensters. Nur
-- Frame-Eigenschaften, kein Blizzard-Code läuft, nichts wird geöffnet oder geschlossen.
---------------------------------------------------------------------
local lifted = {}

local function Lift(part, left)
    if not (part and part.SetIgnoreParentAlpha) then return end
    if not lifted[part] then
        local s = { scale = part:GetScale(), strata = part:GetFrameStrata(), points = {} }
        for i = 1, part:GetNumPoints() do s.points[i] = { part:GetPoint(i) } end
        lifted[part] = s
    end
    local scale = UIParent:GetEffectiveScale()
    part:SetIgnoreParentAlpha(true)
    part:SetIgnoreParentScale(true)
    part:SetScale(scale)
    part:SetFrameStrata("DIALOG")
    part:ClearAllPoints()
    -- rechts neben left, wandert beim Verschieben mit
    part:SetPoint("TOPLEFT", left, "TOPRIGHT", 8, left == ns.GuildFrame and -30 or 0)
    if part.Raise then part:Raise() end
end

local function Release()
    if ns.blizzardListClose then ns.blizzardListClose:Hide() end
    for part, s in pairs(lifted) do
        lifted[part] = nil
        pcall(function()
            part:SetIgnoreParentAlpha(false)
            part:SetIgnoreParentScale(false)
            part:SetScale(s.scale)
            part:SetFrameStrata(s.strata)
            part:ClearAllPoints()
            for _, p in ipairs(s.points) do part:SetPoint(unpack(p)) end
        end)
    end
end
ns.ReleaseBlizzardParts = Release

-- Reicht rechts neben unserem Fenster der Platz bis zum Bildschirmrand nicht, rückt
-- unser Fenster nach links, damit nichts verdeckt wird.
local function MakeRoom(win, need)
    local s, eff = UIParent:GetEffectiveScale(), win:GetEffectiveScale()
    local left, right, top = win:GetLeft(), win:GetRight(), win:GetTop()
    if left and right and top and not InCombatLockdown() then
        local over = right * eff / s + need - UIParent:GetWidth()
        if over > 0 then
            local x = math.max(0, left * eff / s - over)
            win:ClearAllPoints()
            win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * s / eff, top)
        end
    end
end

-- Blizzard rechnet die Höhe des Mitglieds-Fensters aus Grundhöhe + Namens- und Rangzeile.
-- Klickt der sichere Klick die Zeile, solange sein Gildenfenster geparkt (winzig skaliert)
-- ist, misst Blizzard die Namenszeile riesig und das Fenster reicht bis zum Bildschirmrand.
-- Darum nach dem Hervorholen dieselbe Rechnung mit Höchstwerten. Nur SetHeight, kein Blizzard-Code.
function ns.MemberDetailHeight(officerShown, nameH, rankH)
    local base = officerShown and (tonumber(rawget(_G, "COMMUNITIES_GUILD_DETAIL_OFFICER_HEIGHT")) or 228)
        or (tonumber(rawget(_G, "COMMUNITIES_GUILD_DETAIL_NORM_HEIGHT")) or 175)
    nameH = math.min(math.max(tonumber(nameH) or 0, 0), 40)
    rankH = math.min(math.max(tonumber(rankH) or 0, 0), 20)
    return base + nameH + rankH
end

local function FitDetail(detail)
    local function fit()
        if not lifted[detail] or not detail.SetHeight then return end
        local off, name, rank = detail.OfficerNoteBackground, detail.Name, detail.RankLabel
        detail:SetHeight(ns.MemberDetailHeight(type(off) == "table" and off.IsShown and off:IsShown(),
            type(name) == "table" and name.GetHeight and name:GetHeight(),
            type(rank) == "table" and rank.GetHeight and rank:GetHeight()))
    end
    pcall(fit)
    -- Schrift misst nach dem Skalieren erst im nächsten Bild richtig
    C_Timer.After(0, function() pcall(fit) end)
end

-- Blizzards Teile nebeneinander rechts an unser Fenster hängen
local function Beside(...)
    local win = ns.GuildFrame
    if not win then return end
    Release()
    local need = 0
    for i = 1, select("#", ...) do need = need + (tonumber((select(i, ...)):GetWidth()) or 212) + 8 end
    MakeRoom(win, need)
    local previous = win
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        Lift(part, previous)
        local host = Host()
        if host and part == host.GuildMemberDetailFrame then FitDetail(part) end
        previous = part
    end
end

local function Unpark()
    Release()
    local f = Host()
    if not (f and parked) then return end
    parked = false
    placing = true
    pcall(function()
        f:ClearAllPoints()
        for _, p in ipairs(saved.points) do f:SetPoint(unpack(p)) end
        if #saved.points == 0 then f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) end
        if f.SetClampedToScreen and saved.clamped ~= nil then f:SetClampedToScreen(saved.clamped) end
        if f.SetScale and saved.scale then f:SetScale(saved.scale) end
        f:SetAlpha(saved.alpha or 1)
    end)
    placing = false
end

-- Blizzards Fenster-Verwaltung (oder ein Fenster-Addon) setzt Position, Größe oder
-- Sichtbarkeit neu: dann gleich wieder parken
local pending = false
local function Repark()
    if not parked or placing or pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        if parked then Park() end
    end)
end

local hooked = false
local function HookHost()
    local f = Host()
    if hooked or not f then return end
    hooked = true
    for _, method in ipairs({ "SetPoint", "SetAllPoints", "SetAlpha", "SetClampedToScreen" }) do
        if f[method] then hooksecurefunc(f, method, Repark) end
    end
    if f.SetScale then
        hooksecurefunc(f, "SetScale", function(_, scale)
            if parked and not placing then saved.scale = scale end   -- beim Zurückholen Blizzards neue Größe
            Repark()
        end)
    end
    -- Erscheint Blizzards Fenster, während GuildPride das Gildenfenster ersetzt, sofort parken.
    -- Nötig beim ersten J nach dem Einloggen: Da lädt Blizzard sein Fenster erst und zeigt es
    -- nach unserem ToggleGuildFrame-Haken, sonst stünden beide Fenster offen.
    f:HookScript("OnShow", function()
        if showBlizzard or not (GuildPrideDB and GuildPrideDB.replaceGuildFrame) or not IsInGuild() then return end
        Park()
    end)
    f:HookScript("OnHide", function() showBlizzard = false end)
end
local hostWatch = CreateFrame("Frame")
hostWatch:RegisterEvent("ADDON_LOADED")
hostWatch:RegisterEvent("PLAYER_LOGIN")
local closeHooked, guildHooked = false, false
hostWatch:SetScript("OnEvent", function(_, event)
    HookHost()
    if event == "PLAYER_LOGIN" and not guildHooked and ns.GuildFrame then
        guildHooked = true
        ns.GuildFrame:HookScript("OnHide", function() ns.ReleaseBlizzardParts() end)
    end
    if event ~= "PLAYER_LOGIN" or closeHooked or not ns.UIParts then return end
    closeHooked = true
    ns.AttachGuildClose(ns.UIParts.close, function()
        if ns.GuildFrame:IsShown() then ns.ToggleUI() end
    end)
end)

-- Für GuildPrideUI.lua (ToggleGuildFrame-Hook, „Blizzard-Gildenfenster öffnen“) und den Reiter
function ns.ParkBlizzardGuild() HookHost(); showBlizzard = false; Park() end
function ns.UnparkBlizzardGuild() HookHost(); showBlizzard = true; Unpark() end
function ns.BlizzardGuildParked() return parked end
-- Einstellung „Blizzards Gildenfenster behalten“: ein gerade geparktes Fenster gleich zurückholen
function ns.GuildWindowChoiceChanged()
    if GuildPrideDB and not GuildPrideDB.replaceGuildFrame then Unpark() end
end

-- Hinweis, wenn kein sicherer Klick möglich ist (im Kampf o. Ä.)
function ns.ShowInviteHint(rawName)
    if InCombatLockdown() then
        ns.Print(L["|cffff4040Gildeneinladung geht nicht im Kampf.|r"])
        return
    end
    local name = Clean(rawName)
    if name == "" then name = L["Vor- und Nachname"] end
    ns.Print((L["Gildeneinladung gerade nicht möglich. Im Chat eingeben: |cffffd100/ginvite %s|r"]):format(name))
end

---------------------------------------------------------------------
-- Der unsichtbare sichere Knopf
---------------------------------------------------------------------
local overlay

local function Overlay()
    if overlay then return overlay end
    overlay = CreateFrame("Button", "GuildPrideInviteOverlay", UIParent, "SecureActionButtonTemplate")
    overlay:SetFrameStrata("TOOLTIP")
    -- genau eine Klick-Phase: beim Loslassen, unabhängig von ActionButtonUseKeyDown
    overlay:RegisterForClicks("LeftButtonUp")
    overlay:SetAttribute("useOnKeyDown", false)
    overlay:SetAttribute("type", "click")
    overlay:SetScript("PreClick", function(self)
        if self.before then ns.Try(self.before) end
    end)
    overlay:SetScript("PostClick", function(self)
        local after = self.after
        if self.owner and self.owner.UnlockHighlight then self.owner:UnlockHighlight() end
        GameTooltip:Hide()
        if not InCombatLockdown() then self:Hide() end
        if after then
            local ok, err = pcall(after)
            if not ok then geterrorhandler()(err) end
        end
    end)
    overlay:SetScript("OnEnter", function(self)
        if self.owner and self.owner.LockHighlight then self.owner:LockHighlight() end
        if self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    overlay:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if self.owner and self.owner.UnlockHighlight then self.owner:UnlockHighlight() end
        if not InCombatLockdown() then self:Hide() end
    end)
    overlay:Hide()
    return overlay
end

-- Legt den sicheren Knopf über button. action = { click = Blizzard-Knopf, before, after }
local function Lay(button, action, tip)
    if InCombatLockdown() or not (action and action.click) or not button:IsVisible() then return end
    local left, bottom = button:GetLeft(), button:GetBottom()
    if not left or not bottom then return end
    local o = Overlay()
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    o:SetAttribute("clickbutton", action.click)
    o.before, o.after, o.owner, o.tip = action.before, action.after, button, tip
    o:ClearAllPoints()
    o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
    o:SetSize(button:GetWidth() * scale, button:GetHeight() * scale)
    o:Show()
end

local Arm

---------------------------------------------------------------------
-- Blizzards Einladedialog wie das Mitglieds-Fenster: rechts neben GuildPride, im Look.
-- Nur Lage und Optik; Eingabe und Einladen bleiben Blizzards eigener Dialog.
---------------------------------------------------------------------
local function ShownPopups()
    local shown = {}
    for i = 1, 4 do
        local p = rawget(_G, "StaticPopup" .. i)
        if type(p) == "table" and p.IsShown and p:IsShown() then shown[p] = true end
    end
    return shown
end

local function DockNewPopup(before)
    for popup in pairs(ShownPopups()) do
        if not before[popup] then
            if ns.SkinBlizzardPopup then ns.Try(ns.SkinBlizzardPopup, popup) end
            local win = ns.GuildFrame
            if win and win:IsShown() then
                MakeRoom(win, (tonumber(popup:GetWidth()) or 320) + 8)
                popup:ClearAllPoints()
                popup:SetPoint("TOPLEFT", win, "TOPRIGHT", 8, -30)
            end
        end
    end
end

-- Was ein Klick gerade tut: Blizzards Einladedialog öffnen oder erst sein Gildenfenster vorbereiten
local function InviteAction(button, onDone)
    local invite = BlizzardInviteButton()
    if invite then
        local open
        return { click = invite,
            before = function() open = ShownPopups() end,
            after = function()
                DockNewPopup(open or {})
                if onDone then onDone() end
            end }
    end
    local primer = rawget(_G, "GuildMicroButton")
    if type(primer) ~= "table" then return nil end
    return { click = primer,
        before = function() priming = true end,
        after = function()
            priming = false
            C_Timer.After(0.2, function()
                if not BlizzardInviteButton() then
                    ns.ShowInviteHint()
                    return
                end
                ns.Print(L["Gildeneinladung ist bereit: bitte noch einmal klicken."])
                -- Maus steht noch auf dem Knopf: gleich wieder scharf machen
                if button:IsVisible() and button:IsMouseOver() then Arm(button, onDone) end
            end)
        end }, L["Erster Klick bereitet Blizzards Gildenfenster vor, der zweite lädt ein."]
end

Arm = function(button, onDone)
    if InCombatLockdown() or not IsInGuild() then return end
    if button.IsEnabled and not button:IsEnabled() then return end
    local action, tip = InviteAction(button, onDone)
    if action then Lay(button, action, tip) end
end

-- Macht einen normalen Knopf zum Gilden-Einladeknopf: ein Klick öffnet Blizzards Einladedialog.
-- active(): nil oder true = Gildeneinladung (false z. B. bei Community-Einladung);
-- onDone(): nach dem Öffnen von Blizzards Dialog.
-- Der normale Klick des Knopfes läuft nur, wenn kein sicherer Klick möglich war.
function ns.AttachGuildInvite(button, active, onDone)
    button:HookScript("OnEnter", function(self)
        if active and not active() then return end
        Arm(self, onDone)
    end)
end

-- Unser Schließen-X: Ist Blizzards Fenster geparkt noch offen, schließt derselbe Klick
-- sicher auch dessen X. Sonst bliebe es unsichtbar offen und Esc ginge erst dorthin.
-- onDone() schließt unser Fenster; ohne sicheren Klick (Kampf) läuft der normale Klick.
function ns.AttachGuildClose(button, onDone)
    button:HookScript("OnEnter", function(self)
        local f = Host()
        if not (parked and f and f.CloseButton and f:IsShown()) then return end
        Lay(self, { click = f.CloseButton, after = onDone })
    end)
end

-- Blizzards Gildenfenster zeigen (für Rang und Notizen: das macht dort Blizzard selbst).
-- Ist es schon offen (geparkt), holt der normale Klick es nur zurück. Ist es zu, öffnet es
-- ein sicherer Klick auf den Gildenknopf der Mikroleiste: So läuft nur Blizzard-Code und
-- Rang und Notizen bleiben dort erlaubt. onShown(): wenn das Fenster zu sehen ist.
function ns.AttachBlizzardGuild(button, onShown)
    local function show()
        if ns.OpenBlizzardGuild() and onShown then onShown() end
    end
    button:SetScript("OnClick", show)
    button:HookScript("OnEnter", function(self)
        local f = Host()
        if f and f:IsShown() then return end
        local opener = rawget(_G, "GuildMicroButton")
        if type(opener) ~= "table" then return end
        Lay(self, { click = opener,
            before = function() priming = true end,
            after = function() priming = false; show() end })
    end)
end

---------------------------------------------------------------------
-- Nur Blizzards Mitglieds-Fenster (Rang, Notizen)
--
-- Forever erlaubt Rang und Notiz nur, wenn Blizzards eigener Code das Fenster füllt.
-- Darum klickt ein sicherer Klick die Zeile des Mitglieds in Blizzards (versteckter)
-- Mitgliederliste. Die Liste erzeugt nur die gerade sichtbaren Zeilen: Fehlt die Zeile,
-- zeigen wir die Liste dazu, der Spieler scrollt und klickt dort selbst.
---------------------------------------------------------------------
local function GuildShown()
    local f = Host()
    if not (f and f:IsShown() and f.GetSelectedClubId and f.MemberList and f.GuildMemberDetailFrame) then return nil end
    local guildClub = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
    local ok, selected = pcall(f.GetSelectedClubId, f)
    if not (guildClub and ok and selected == guildClub) then return nil end
    return f
end

local function IsRowOf(row, full)
    local info = row.memberInfo
    local name = info and info.name
    return name ~= nil and not ns.IsSecret(name) and ns.FullName(name) == full
end

local function MemberRow(full)
    local f = GuildShown()
    if not (f and full and f.MemberList:IsShown()) then return nil end
    local box, found = f.MemberList.ScrollBox, nil
    if not (box and box.ForEachFrame) then return nil end
    box:ForEachFrame(function(row)
        if not found and IsRowOf(row, full) and row:IsShown() then found = row end
    end)
    return found
end

-- Öffentliche Notiz: Blizzards Mitglieds-Fenster erlaubt die eigene immer
-- (memberInfo.isSelf or CanEditPublicNote()), fremde nur mit dem Rangrecht.
-- Gespeichert wird dort von Blizzard selbst, nicht von uns.
function ns.CanEditMemberNote(isSelf)
    if isSelf then return true end
    local can = (C_GuildInfo and C_GuildInfo.CanEditPublicNote) or CanEditPublicNote
    return (can and can()) and true or false
end

-- getName(): voller Name; onDone(): nach dem Erscheinen von Blizzards Fenster
function ns.AttachBlizzardMember(button, getName, onDone)
    local function Arm(self)
        local f = Host()
        if not (f and f:IsShown()) then
            -- Blizzards Fenster ist noch zu: sicher öffnen lassen und gleich verstecken
            local opener = rawget(_G, "GuildMicroButton")
            if type(opener) ~= "table" then return end
            Lay(self, { click = opener,
                before = function() priming = true end,
                after = function()
                    priming = false
                    ns.ParkBlizzardGuild()
                    C_Timer.After(0.3, function()
                        if self:IsVisible() and self:IsMouseOver() then Arm(self) end
                    end)
                    ns.Print(L["Bereit: bitte noch einmal klicken."])
                end })
            return
        end
        local full = getName()
        local row = MemberRow(full)
        if not row then return end
        Lay(self, { click = row,
            before = function()
                -- Zeilen werden wiederverwendet: nie das falsche Mitglied öffnen
                if not IsRowOf(row, full) and not InCombatLockdown() then overlay:SetAttribute("clickbutton", nil) end
            end,
            after = function()
                if not IsRowOf(row, full) then return end
                if parked then Beside(Host().GuildMemberDetailFrame) end
                if onDone then onDone() end
            end })
    end
    button:HookScript("OnEnter", Arm)
    -- Ohne sicheren Klick: die Zeile ist gerade nicht in Blizzards Liste
    button:SetScript("OnClick", function()
        local f = GuildShown()
        if not (f and parked) then
            ns.Print(L["Bitte Blizzards Gildenfenster mit J oder dem Gildenknopf öffnen."])
            return
        end
        Beside(f.MemberList, f.GuildMemberDetailFrame)
        if ns.blizzardListClose then ns.blizzardListClose:Show() end
        ns.Print(L["Mitglied nicht im sichtbaren Teil der Liste: dort bis zum Namen scrollen und anklicken."])
        if onDone then onDone() end
    end)
end

-- Namensfeld neben einem Einladen-Knopf: bei der Gilde braucht es keins (der Name wird in
-- Blizzards Dialog getippt), der Knopf rückt an die Stelle des Feldes. Für Communities
-- bleibt das Feld.
function ns.ArrangeInvite(box, button, guild)
    if not box.gpPoint then
        box.gpPoint = { box:GetPoint(1) }
        button.gpPoint = { button:GetPoint(1) }
        box:HookScript("OnShow", function(self) if self.gpGuild then self:Hide() end end)
    end
    if box.gpGuild == guild then return end
    box.gpGuild = guild
    button:ClearAllPoints()
    if guild then
        box:Hide()
        button:SetPoint(unpack(box.gpPoint))
    else
        button:SetPoint(unpack(button.gpPoint))
        box:SetShown(button:IsShown())
    end
end

---------------------------------------------------------------------
-- /gp einladen Name: ein Slash-Befehl ist kein sicherer Klick, darum fragt ein kleines
-- Fenster nach, dessen Knopf Blizzards Einladedialog öffnet. Der Name steht dort zum
-- Abtippen. (Rechtsklick-Menüs laden nicht mehr in die Gilde ein: Forever blockiert das.)
---------------------------------------------------------------------
local dialog

function ns.GuildInviteDialog(rawName)
    local name = Clean(rawName)
    name = ns.Normalize(name) or name
    if name ~= "" and ns.Block and ns.Block.Refuse(name) then return end   -- Blockliste
    if not dialog then
        dialog = CreateFrame("Frame", "GuildPrideInviteDialog", UIParent, "BackdropTemplate")
        dialog:SetFrameStrata("DIALOG")
        dialog:SetSize(340, 104)
        dialog:SetPoint("CENTER", 0, 140)
        dialog:EnableMouse(true)
        dialog:SetMovable(true)
        dialog:RegisterForDrag("LeftButton")
        dialog:SetScript("OnDragStart", dialog.StartMoving)
        dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
        dialog.text = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        dialog.text:SetPoint("TOPLEFT", 20, -22)
        dialog.text:SetPoint("TOPRIGHT", -20, -22)
        dialog.text:SetJustifyH("CENTER")
        dialog.ok = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
        dialog.ok:SetSize(140, 24)
        dialog.ok:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -4, 18)
        dialog.ok:SetText(L["In Gilde einladen"])
        dialog.ok:SetScript("OnClick", function() ns.ShowInviteHint(dialog.name) end)
        ns.AttachGuildInvite(dialog.ok, nil, function() dialog:Hide() end)
        dialog.cancel = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
        dialog.cancel:SetSize(140, 24)
        dialog.cancel:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 4, 18)
        dialog.cancel:SetText(L["Abbrechen"])
        dialog.cancel:SetScript("OnClick", function() dialog:Hide() end)
        tinsert(UISpecialFrames, "GuildPrideInviteDialog") -- ESC schließt
        if ns.SkinWindow then ns.Try(ns.SkinWindow, dialog) end   -- Goldrahmen
    end
    dialog.name = name
    dialog.text:SetText((L["|cffffd100%s|r in die Gilde einladen?"]):format(name))
    dialog:Show()
end
