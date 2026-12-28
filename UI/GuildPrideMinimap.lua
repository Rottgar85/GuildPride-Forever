-- GuildPride: Knopf am Minimap-Rand
-- Linksklick öffnet das Gildenfenster, Rechtsklick die Einstellungen,
-- ziehen verschiebt ihn am Rand. In den Einstellungen abschaltbar.
local ADDON, ns = ...
local L = ns.L

local btn = CreateFrame("Button", "GuildPrideMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local back = btn:CreateTexture(nil, "BACKGROUND")
back:SetSize(20, 20); back:SetPoint("CENTER")
back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(20, 20); icon:SetPoint("CENTER")
icon:SetTexture(ns.MEDIA .. "logo")
btn.icon = icon   -- Weihnachten tauscht das Symbol (UI/GuildPrideChristmas.lua)
local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53); border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

-- Position als Winkel am Minimap-Rand (GuildPrideDB.minimapAngle, Grad)
local function Place()
    local a = math.rad(GuildPrideDB.minimapAngle or 200)
    local r = Minimap:GetWidth() / 2 + 5
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Drag()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    GuildPrideDB.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    Place()
end
btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Drag) end)
btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

local function Click(button)
    if button == "RightButton" then
        if not ns.GuildFrame:IsShown() then ns.ToggleUI() end
        if ns.GuildFrame:IsShown() and ns.SettingsPage then ns.SelectTab(ns.SettingsPage.tabId) end
    else
        ns.ToggleUI()
    end
end
btn:SetScript("OnClick", function(_, button) Click(button) end)

-- Gemeinsamer Tooltip (Minimap-Knopf, Titan Panel & Co.)
local function OnlineCount()
    if not IsInGuild() then return 0, 0 end
    local total, online = GetNumGuildMembers()
    return online or 0, total or 0
end
-- Wer gerade online ist: { left = "Name 60 (Notiz)", right = Ort, class }, höchste Stufe zuerst,
-- höchstens limit Zeilen, dazu „… und %d weitere“
function ns.OnlineTooltipLines(limit)
    local list = {}
    if not IsInGuild() then return list end
    local function Str(v) return (type(v) == "string" and not ns.IsSecret(v)) and v or "" end
    for i = 1, GetNumGuildMembers() do
        local name, _, _, level, _, zone, note, _, online, _, class = GetGuildRosterInfo(i)
        if online == true and type(name) == "string" and not ns.IsSecret(name) then
            list[#list + 1] = { name = Ambiguate(name, "guild"), level = tonumber(level) or 0,
                                zone = Str(zone), note = Str(note), class = Str(class) }
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    local out = {}
    for i, m in ipairs(list) do
        if i > limit then
            out[#out + 1] = { left = (L["… und %d weitere"]):format(#list - limit), right = "" }
            break
        end
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
        local color = type(c) == "table" and rawget(c, "colorStr")
        local name = type(color) == "string" and ("|c%s%s|r"):format(color, m.name) or m.name
        local note = m.note ~= "" and (" |cff999999(" .. m.note .. ")|r") or ""
        out[#out + 1] = { left = ("%s |cffffd18c%d|r%s"):format(name, m.level, note), right = m.zone }
    end
    return out
end

local function FillTooltip(tip, drag)
    tip:AddLine("GuildPride")
    if IsInGuild() then
        local online, total = OnlineCount()
        tip:AddLine((L["%d von %d Mitgliedern online"]):format(online, total), 0.8, 0.8, 0.8)
        local lines = ns.OnlineTooltipLines(30)
        if #lines > 0 then
            tip:AddLine(" ")
            for _, l in ipairs(lines) do
                if tip.AddDoubleLine then tip:AddDoubleLine(l.left, l.right, 1, 1, 1, 0.7, 0.7, 0.7)
                else tip:AddLine(l.left .. "  " .. l.right) end
            end
        end
    end
    -- Abfahrten in der Nähe (Schiffe, Zeppeline, Tiefenbahn), wenn schon gemessen
    local T = ns.Transit
    local ok, lines = pcall(function() return T and T.NearbyLines and (not ns.TierAllows or ns.TierAllows("solo")) and T.NearbyLines(4) or {} end)
    if ok and #lines > 0 then
        tip:AddLine(" ")
        tip:AddLine(L["Abfahrten in der Nähe"], 1, 0.82, 0)
        for _, l in ipairs(lines) do tip:AddLine(l[1], l[2], l[3], l[4]) end
        tip:AddLine(" ")
    end
    -- ungelesene Nachrichten (GuildPrideMessenger.lua)
    local unread = ns.Messenger and ns.Messenger.AllUnread and ns.Messenger.AllUnread() or 0
    if unread > 0 then
        tip:AddLine((L["%d ungelesene Nachrichten (/gp nachrichten)"]):format(unread), 1, 0.82, 0)
        tip:AddLine(" ")
    end
    tip:AddLine(L["Linksklick: Gildenfenster"], 1, 1, 1)
    tip:AddLine(L["Rechtsklick: Einstellungen"], 1, 1, 1)
    if drag then tip:AddLine(L["Ziehen: verschieben"], 0.7, 0.7, 0.7) end
end
btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    FillTooltip(GameTooltip, true)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", GameTooltip_Hide)
btn:Hide()

function ns.UpdateMinimap()
    if GuildPrideDB.minimap == false then btn:Hide() else Place(); btn:Show() end
end

---------------------------------------------------------------------
-- Infoleisten (Titan Panel, ChocolateBar, Bazooka …) über LibDataBroker,
-- falls eine davon die Bibliothek mitbringt
---------------------------------------------------------------------
local broker
local function BrokerText()
    if not IsInGuild() then return "GuildPride" end
    local online = OnlineCount()
    return (L["%d online"]):format(online)
end
local function SetupBroker()
    if broker then return end
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    if not LDB then return end
    broker = LDB:NewDataObject("GuildPride", {
        type = "data source", label = "GuildPride", text = BrokerText(), icon = ns.MEDIA .. "logo",
        OnClick = function(_, button) Click(button) end,
        OnTooltipShow = function(tip) FillTooltip(tip, false) end,
    })
end

---------------------------------------------------------------------
-- Knopf am Blizzard-Gildenfenster: ein Seitenreiter unter Blizzards eigenen
-- (Chat, Mitglieder …). Wir fügen nur einen eigenen Rahmen hinzu und ändern
-- nichts an Blizzards Fenster. Umschalt+Ziehen verschiebt ihn senkrecht.
---------------------------------------------------------------------
-- Je nach Client: Communities (Retail/MoP), GuildFrame (Cata/Wrath) oder der
-- Gilden-Reiter im Freundesfenster (Era, Anniversary, Forever)
local CANDIDATES = { "CommunitiesFrame", "GuildFrame", "FriendsFrame" }
local gtab, gHost
local function Host()
    for _, n in ipairs(CANDIDATES) do
        local f = _G[n]
        if f and f.GetRight then return f, n end
    end
end

-- Unterkante der Blizzard-Seitenreiter rechts am Fenster (falls vorhanden)
local function SideTabsBottom(host)
    local right, top = host:GetRight(), host:GetTop()
    if not right or not top then return end
    local bottom
    for _, c in ipairs({ host:GetChildren() }) do
        if c ~= gtab and c:IsShown() and c.GetLeft then
            local l, b, w = c:GetLeft(), c:GetBottom(), c:GetWidth()
            if l and b and w and math.abs(l - right) < 8 and w < 64 and (not bottom or b < bottom) then bottom = b end
        end
    end
    return bottom and (bottom - top) or nil
end

local function PlaceTab()
    if not gtab or not gHost then return end
    local y = GuildPrideDB.guildTabY or SideTabsBottom(gHost)
    y = y and (y - (GuildPrideDB.guildTabY and 0 or 14)) or -230
    gtab:ClearAllPoints()
    gtab:SetPoint("TOPLEFT", gHost, "TOPRIGHT", 0, math.min(-20, math.max(-560, y)))
end

local function TabDrag()
    local _, cy = GetCursorPosition()
    local top = gHost:GetTop()
    if not top then return end
    GuildPrideDB.guildTabY = math.floor(cy / gtab:GetEffectiveScale() - top + 16)
    PlaceTab()
end

local function BuildTab(host)
    gHost = host
    gtab = CreateFrame("Button", "GuildPrideGuildTab", host)
    gtab:SetSize(32, 32)
    gtab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    gtab:RegisterForDrag("LeftButton")
    local bg = gtab:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(64, 64); bg:SetPoint("TOPLEFT", -3, 11)
    bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    local ic = gtab:CreateTexture(nil, "ARTWORK")
    ic:SetAllPoints(); ic:SetTexture(ns.MEDIA .. "logo")
    gtab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    gtab:SetScript("OnClick", function(_, button)
        if ns.ParkBlizzardGuild and gHost == rawget(_G, "CommunitiesFrame") then
            -- Forever: Blizzards Fenster nicht per Addon schließen (siehe GuildPrideInvite.lua)
            if gHost:IsShown() then ns.ParkBlizzardGuild() end
        elseif not InCombatLockdown() and gHost and gHost:IsShown() and HideUIPanel then pcall(HideUIPanel, gHost) end
        if not ns.GuildFrame:IsShown() or button == "RightButton" then Click(button) end
    end)
    gtab:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:SetScript("OnUpdate", TabDrag) end end)
    gtab:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    gtab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        FillTooltip(GameTooltip, false)
        GameTooltip:AddLine(L["Umschalt+Ziehen: verschieben"], 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    gtab:SetScript("OnLeave", GameTooltip_Hide)
end

-- Blizzards eigene Reiter stehen erst fest, wenn das Fenster offen ist:
-- jedes in Frage kommende Fenster einmal beim Anzeigen nachmessen lassen
local hookedHosts = {}
local function HookHosts()
    for _, n in ipairs(CANDIDATES) do
        local f = _G[n]
        if f and f.HookScript and not hookedHosts[f] then
            hookedHosts[f] = true
            f:HookScript("OnShow", function() C_Timer.After(0, function() ns.UpdateGuildTab() end) end)
        end
    end
end

function ns.UpdateGuildTab()
    local host = Host()
    if not host or not GuildPrideDB then return end
    HookHosts()
    if not gtab then
        if GuildPrideDB.guildTab == false then return end
        BuildTab(host)
    elseif host ~= gHost then
        -- Das richtige Fenster ist erst jetzt geladen (z. B. Communities): umhängen
        gHost = host
        gtab:SetParent(host)
    end
    gtab:SetShown(GuildPrideDB.guildTab ~= false and IsInGuild())
    PlaceTab()
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
local textPending = false
f:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" then
        ns.UpdateMinimap()
        SetupBroker()
        ns.UpdateGuildTab()
    elseif event == "ADDON_LOADED" then
        -- Blizzards Gildenfenster wird bei Bedarf nachgeladen
        if type(name) == "string" and name:find("^Blizzard_") then ns.UpdateGuildTab() end
    end
end)
-- Anzeigetext des Broker-Knopfs folgt der Gildenliste, höchstens alle 2 Sekunden
ns.OnRoster(function()
    if broker and not textPending then
        textPending = true
        C_Timer.After(2, function() textPending = false; broker.text = BrokerText() end)
    end
end)

-- /gp gknopf: zeigt, an welchem Fenster der Knopf hängt (zum Suchen von Fehlern)
local slash = SlashCmdList.GUILDPRIDE
SlashCmdList.GUILDPRIDE = function(arg)
    local cmd = strtrim(arg or ""):lower()
    if cmd == "gknopf" or cmd == "guildtab" then
        local host, name = Host()
        ns.UpdateGuildTab()
        ns.Print(("Gildenfenster: %s · Knopf: %s · angezeigt: %s · Fenster offen: %s"):format(
            name or "keins", gtab and "ja" or "nein",
            (gtab and gtab:IsShown()) and "ja" or "nein",
            (host and host:IsShown()) and "ja" or "nein"))
        if gtab then
            local l, b = gtab:GetLeft(), gtab:GetBottom()
            ns.Print(("Position: %s / %s"):format(l and math.floor(l) or "?", b and math.floor(b) or "?"))
        end
        return
    end
    return slash(arg)
end
