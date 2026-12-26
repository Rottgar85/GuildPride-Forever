-- GuildPride: eigenes Gildenfenster im "Schmiede"-Stil
-- Kopf mit Wappen und Gildenname oben, Navigation links (UI/GuildPrideNav.lua), Inhalt rechts
local ADDON, ns = ...
local L = ns.L

local MEDIA = "Interface\\AddOns\\GuildPrideForever\\Media\\"
local CLASS_COLORS = RAID_CLASS_COLORS
local GOLD_TEXT = "|cfff0c88c"
local Paint = ns.Paint

local W, H, SIDEBAR, HEADER = 940, 640, 220, 74

---------------------------------------------------------------------
-- Hauptfenster
---------------------------------------------------------------------
local frame = CreateFrame("Frame", "GuildPrideFrame", UIParent)
frame:SetSize(W, H)
frame:SetPoint("CENTER")
frame:SetFrameStrata("HIGH")
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
frame:SetClampedToScreen(true)
frame:Hide()
tinsert(UISpecialFrames, "GuildPrideFrame") -- ESC schließt

-- Hintergrund
local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
bg:SetAllPoints()
bg:SetTexture(MEDIA .. "bg")
Paint(bg, "tex")

-- Rahmen (2 px, Farbe je nach Style) und Ecken-Ornamente
local function Line(p1, p2, size)
    local t = frame:CreateTexture(nil, "BORDER")
    Paint(t, "accent")
    t:SetPoint(p1); t:SetPoint(p2)
    if p1:find("LEFT") and p2:find("LEFT") or p1:find("RIGHT") and p2:find("RIGHT") then t:SetWidth(size) else t:SetHeight(size) end
end
Line("TOPLEFT", "TOPRIGHT", 2)
Line("BOTTOMLEFT", "BOTTOMRIGHT", 2)
Line("TOPLEFT", "BOTTOMLEFT", 2)
Line("TOPRIGHT", "BOTTOMRIGHT", 2)

local corners = {
    { "TOPLEFT",     0, 1, 0, 1 },
    { "TOPRIGHT",    1, 0, 0, 1 },
    { "BOTTOMLEFT",  0, 1, 1, 0 },
    { "BOTTOMRIGHT", 1, 0, 1, 0 },
}
for _, c in ipairs(corners) do
    local t = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(40, 40)
    t:SetPoint(c[1], c[1]:find("LEFT") and -6 or 6, c[1]:find("TOP") and 6 or -6)
    t:SetTexture(MEDIA .. "corner")
    t:SetTexCoord(c[2], c[3], c[4], c[5])
    Paint(t, "tex")
end

-- Seitenleiste
local side = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
side:SetPoint("TOPLEFT", 2, -2)
side:SetPoint("BOTTOMLEFT", 2, 2)
side:SetWidth(SIDEBAR)
side:SetTexture(MEDIA .. "sidebar")
Paint(side, "tex")

-- Fraktionslogo (Horde/Allianz) oben in der Seitenleiste
local crestGlow = frame:CreateTexture(nil, "ARTWORK", nil, 0)
crestGlow:SetSize(140, 140)
crestGlow:SetPoint("TOP", frame, "TOPLEFT", SIDEBAR / 2 + 2, -10)
crestGlow:SetTexture(MEDIA .. "crest_glow")
Paint(crestGlow, "tex")

local factionLogo = frame:CreateTexture(nil, "ARTWORK", nil, 1)
factionLogo:SetSize(104, 104)
factionLogo:SetPoint("CENTER", crestGlow, "CENTER", 0, 0)

local FACTION_LOGO = {
    Horde = "Interface\\Timer\\Horde-Logo",
    Alliance = "Interface\\Timer\\Alliance-Logo",
}

-- Neutral (z. B. Pandaren vor der Fraktionswahl): eigenes GuildPride-Wappen
local function UpdateCrest()
    local logo = FACTION_LOGO[UnitFactionGroup("player") or ""]
    factionLogo:SetTexture(logo or (MEDIA .. "logo"))
    local size = logo and 72 or 54
    factionLogo:SetSize(size, size)
end

local versionText = frame:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
versionText:SetPoint("BOTTOM", frame, "BOTTOMLEFT", SIDEBAR / 2 + 2, 14)

-- Banner oben
local header = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
header:SetPoint("TOPLEFT", 2, -2)
header:SetPoint("TOPRIGHT", -2, -2)
header:SetHeight(HEADER)
header:SetTexture(MEDIA .. "header")
Paint(header, "tex")

local title = frame:CreateFontString(nil, "OVERLAY", "GPFont_Huge")
title:SetPoint("TOPLEFT", header, "TOPLEFT", 24, -20)
title:SetShadowOffset(2, -2)

local subtitle = frame:CreateFontString(nil, "OVERLAY", "GPFont_Text")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 2, -6)

local pageTitle = frame:CreateFontString(nil, "OVERLAY", "GPFont_Large")
pageTitle:SetPoint("TOPRIGHT", header, "TOPRIGHT", -46, -24)
Paint(pageTitle, "title")

local close = CreateFrame("Button", nil, frame)
close:SetSize(26, 26)
close:SetPoint("TOPRIGHT", -12, -12)
close:SetNormalTexture(MEDIA .. "close")
close:SetHighlightTexture(MEDIA .. "close_hover")
close:SetPushedTexture(MEDIA .. "close_hover")
close:SetScript("OnClick", function() ns.ToggleUI() end)

-- Platzhalter oben rechts (Platz: GuildPrideLayout.lua): Community-, Nachrichten-
-- und Suchknopf reihen sich links davon auf. Unsichtbar und ohne Maus.
local head = CreateFrame("Frame", "GuildPrideHeadAnchor", frame)
head:SetSize(1, 26)
head:SetPoint("TOPRIGHT", -9, -64)
head:SetFrameLevel(frame:GetFrameLevel() + 20)

-- Ingame-Community: Knopf ganz rechts oben. Klick zeigt den Einladungslink zum Einfügen in Blizzards Fenster –
-- ohne Blizzards Communities-Fenster selbst anzufassen (Taint, Gildeneinladung).
do
    -- je Fraktion eine eigene Community (Einladungscode aus dem Blizzard-Link)
    local COMMUNITY_TICKETS = { Alliance = "O4qG9NnUpLM", Horde = "vpG0eJPCqEX" }
    local function CommunityURL()
        local faction = UnitFactionGroup("player")
        local ticket = COMMUNITY_TICKETS[faction]
        return ticket and ("https://www.worldofwarcraft.com/invite/" .. ticket .. "?region=EU&faction=" .. faction) or nil
    end
    ns.CommunityURL = CommunityURL
    local canJoin = ns.HAS_COMMUNITIES and C_Club and true or false
    StaticPopupDialogs["GUILDPRIDE_COMMUNITY"] = {
        text = canJoin and L["GuildPride Ingame-Community\n\n1. Strg+C kopiert den Link\n2. „Gilde & Communitys“ im Mikromenü öffnen\n3. Community beitreten › Link einfügen (Strg+V)"]
            or L["GuildPride Ingame-Community\n\nStrg+C kopiert den Link, dann im Browser einfügen."],
        button1 = CLOSE or OKAY,
        hasEditBox = true, editBoxWidth = 300,
        OnShow = function(self)
            local eb = self.editBox or self.EditBox
            eb:SetText(CommunityURL() or ""); eb:SetFocus(); eb:HighlightText()
        end,
        EditBoxOnTextChanged = function(eb)
            local url = CommunityURL() or ""
            if eb:GetText() ~= url then eb:SetText(url); eb:HighlightText() end
        end,
        EditBoxOnEnterPressed = function(eb) eb:GetParent():Hide() end,
        EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    local community = CreateFrame("Button", "GuildPrideCommunityButton", frame)
    community:SetSize(26, 26)
    community:SetPoint("RIGHT", head, "LEFT", -6, 0)
    community:SetFrameLevel(frame:GetFrameLevel() + 20)
    -- Blizzards Communities-Zeichen (Knopf „Gilde & Communitys“ im Mikromenü), im Seitenverhältnis
    -- des Atlas; fehlt es im Client, das Zeichen aus der Communities-Liste, dann Classics Sozial-Knopf
    local icon = community:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(26, 26)
    local atlas, info
    for _, a in ipairs({ "UI-HUD-MicroMenu-GuildCommunities-Up", "communities-icon-chat" }) do
        info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a)
        if info then atlas = a; break end
    end
    if atlas then
        icon:SetAtlas(atlas)
        local w, h = tonumber(info.width) or 0, tonumber(info.height) or 0
        if w > 0 and h > 0 then icon:SetSize(26 * math.min(1, w / h), 26 * math.min(1, h / w)) end
    elseif icon:SetTexture("Interface\\Buttons\\UI-MicroButton-Socials-Up") ~= false then
        icon:SetTexCoord(0.05, 0.95, 0.4, 0.95)   -- Classic-Mikroknopf: Zeichen sitzt im unteren Teil
    else
        icon:SetColorTexture(0.83, 0.69, 0.22, 1)   -- GuildPride-Gold
        local c = community:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
        c:SetPoint("CENTER"); c:SetText("C"); c:SetTextColor(0, 0, 0)
    end
    local hl = community:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.2)
    -- C_Club.RedeemTicket ist Blizzards Oberfläche vorbehalten, und Einladungslinks im Chat öffnet
    -- Forever nicht. Darum zeigt der Klick den Link zum Kopieren mit kurzer Anleitung: einfügen in
    -- Blizzards Fenster „Gilde & Communitys“ › Community beitreten – das läuft ganz über Blizzard.
    -- Schon Mitglied? Den Ticket-Code verrät Blizzard nicht zur Community. Darum merken wir
    -- uns die Community, die nach dem Klick neu dazukommt (CLUB_ADDED, bis 15 Minuten danach),
    -- in GuildPrideDB.communityClubId; außerdem zählt eine Community mit „GuildPride“ im Namen.
    local askedAt = 0
    local function IsMember()
        local ok, clubs = pcall(C_Club.GetSubscribedClubs)
        if not ok or type(clubs) ~= "table" then return false end
        local id = GuildPrideDB and GuildPrideDB.communityClubId
        local guildType = Enum and Enum.ClubType and Enum.ClubType.Guild
        for _, c in ipairs(clubs) do
            if id and c.clubId == id then return true end
            if c.clubType ~= guildType and type(c.name) == "string" and not ns.IsSecret(c.name) and c.name:lower():find("guildpride", 1, true) then
                return true
            end
        end
        return false
    end
    community:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        askedAt = GetTime()
        ns.Popup("GUILDPRIDE_COMMUNITY")
    end)
    community:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(L["GuildPride Ingame-Community"])
        GameTooltip:AddLine(L["Klick: Einladungslink zum Kopieren – dann unter „Gilde & Communitys“ › Community beitreten einfügen."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    community:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Die Community gibt es nur für EU, Realm „Normal“, je eine für Allianz und Horde: sonst kein Knopf.
    -- Bei jedem Öffnen neu prüfen (Fraktion kann sich ändern, z. B. Pandaren).
    local function CommunityHere()
        if GetCurrentRegion and GetCurrentRegion() ~= 3 then return false end   -- 3 = EU
        if not CommunityURL() then return false end   -- weder Allianz noch Horde (Pandaren ohne Fraktion)
        -- Seit Blizzards Hotfix vom 20.11.2026 kann der Realm-Name leer sein: dann nicht danach filtern
        local realm = (GetRealmName and GetRealmName() or ""):lower()
        if realm ~= "" and not realm:find("normal", 1, true) then return false end
        return not (canJoin and IsMember())
    end
    ns.CommunityHere = CommunityHere
    community:SetShown(CommunityHere())
    frame:HookScript("OnShow", function() community:SetShown(CommunityHere()) end)
    if canJoin then
        local watch = CreateFrame("Frame")
        watch:RegisterEvent("CLUB_ADDED")
        watch:SetScript("OnEvent", function(_, _, clubId)
            if askedAt > 0 and GetTime() - askedAt < 900 and GuildPrideDB then
                GuildPrideDB.communityClubId = clubId
                askedAt = 0
                ns.PopupHide("GUILDPRIDE_COMMUNITY")
                print("|cffd4af37GuildPride|r " .. L["Willkommen in der GuildPride-Community!"])
            end
            community:SetShown(CommunityHere())
        end)
    end
end

local function UpdateHeader()
    local guildName, rank = GetGuildInfo("player")
    title:SetText(guildName or L["Keine Gilde"])
    UpdateCrest()
    local total, online = GetNumGuildMembers()
    subtitle:SetText((L["%s%d|r Mitglieder  ·  |cff40ff40%d|r online"]):format(GOLD_TEXT, total or 0, online or 0)
        .. ((guildName and rank and rank ~= "") and ("  ·  " .. (L["Rang: %s"]):format(rank)) or ""))
    versionText:SetText("GuildPride " .. (ns.VERSION or "") .. (ns.UserCount and ns.UserCount.Badge() or ""))
end

---------------------------------------------------------------------
-- Navigation (Seitenleiste)
---------------------------------------------------------------------
local pages, tabs = {}, {}
local content = CreateFrame("Frame", nil, frame)
content:SetPoint("TOPLEFT", SIDEBAR + 16, -HEADER - 54)
content:SetPoint("BOTTOMRIGHT", -16, 14)

-- Jede Seite und jeder Aufruf (Nav.EXTRA) hat einen Eintrag in einer Gruppe der Seitenleiste.
-- Schlüssel einer Seite = feste Standard-Ordnung (45 Wünsche, 50 Umfragen, 57 Offene Dungeons,
-- 58 Werkzeuge, 60 Meilensteine, 65 Ziele, 85 Aktivität); 75 („Mehr“) gibt es nicht mehr.
local Nav = ns.Nav
local LayoutTabs, TabHidden, SelectTab
Nav.Build(frame, SIDEBAR, HEADER + 10, function() LayoutTabs() end)

-- Hervorgehobener Eintrag: die offene Seite, bei der großen Mitgliederliste „Mitglieder“
local function ActiveItem()
    local tab = tabs[frame.selected or 0]
    if tab and tab.key == "20" and GuildPrideDB and GuildPrideDB.listView then
        local members = Nav.ByKey("members")
        if members and not TabHidden(members) then return members end
    end
    return tab
end

local function MarkTabs()
    local active = ActiveItem()
    Nav.Mark(active)
    pageTitle:SetText(active and active.label or "")
end
ns.OnThemeChanged(MarkTabs)

function SelectTab(id)
    local changed = frame.selected ~= id
    for i, page in ipairs(pages) do page:SetShown(i == id) end
    frame.selected = id
    if ns.Usage and tabs[id] then ns.Usage.Count("tab:" .. tabs[id].key) end
    -- Seite über einen anderen Weg geöffnet (Übersicht, Suche …): ihre Gruppe aufklappen
    local active = ActiveItem()
    if changed and active and active.group and not Nav.IsOpen(active.group) then
        Nav.SetOpen(active.group, true)
        LayoutTabs()
    end
    MarkTabs()
    if pages[id] and pages[id].Refresh then pages[id]:Refresh() end
    -- neue Knöpfe der Seite einkleiden (GuildPrideSkin.lua)
    if ns.SkinPage and pages[id] then C_Timer.After(0, function() ns.SkinPage(pages[id]) end) end
end

-- Eigene Menü-Einstellungen: GuildPrideDB.menu[Schlüssel] = { hide, name, order }
-- Schlüssel ist die feste Standard-Ordnung des Reiters (z. B. "30" = Events)
local function MenuEntry(tab, create)
    local db = GuildPrideDB
    if not db then return nil end
    if create then db.menu = db.menu or {} end
    local menu = db.menu
    if not menu then return nil end
    if create and not menu[tab.key] then menu[tab.key] = {} end
    return menu[tab.key]
end

-- Einstellungen (ab Ordnung 90) bleiben immer sichtbar und unten
local function IsFixed(tab) return tab.defaultOrder >= 90 end

-- Reiter nur für Offiziere (wer die Gildennachricht ändern darf), z. B. Verwaltung
local function OfficerOK(tab) return not tab.officerOnly or (CanEditMOTD and CanEditMOTD()) and true or false end
-- Stufe (Light/Medium/Max) und Offiziersrecht
local function Allowed(tab)
    if not OfficerOK(tab) then return false end
    if tab.show and not tab.show() then return false end   -- eigene Bedingung (Gildenallianz)
    local need = ns.TIER_TABS and ns.TIER_TABS[tab.key]
    if need and ns.TierAllows and not ns.TierAllows(need) then return false end
    if tab.cmd and ns.TierCommandOK and not (ns.TierCommandOK(tab.cmd)) then return false end
    return true
end
function TabHidden(tab)
    if not Allowed(tab) then return true end
    if IsFixed(tab) then return false end
    local e = MenuEntry(tab)
    return e ~= nil and e.hide and true or false
end

local function ApplyTabText(tab)
    local e = MenuEntry(tab)
    local name = e and type(e.name) == "string" and e.name ~= "" and e.name or nil
    tab.label = name or tab.defaultLabel
    tab.text:SetText(tab.label .. (tab.badge and ("  |cffff8c40" .. tab.badge .. "|r") or ""))
end

-- Einträge in Anzeige-Reihenfolge (ohne Einstellungen, auch ausgeblendete)
local function MenuTabs()
    local list = {}
    for _, tab in ipairs(Nav.items) do
        if not IsFixed(tab) and Allowed(tab) then list[#list + 1] = tab end
    end
    return Nav.Arrange(list, function(tab)
        local e = MenuEntry(tab)
        return e and e.order
    end)
end
ns.MenuTabs = MenuTabs

function LayoutTabs()
    local list = {}
    -- Erst alle ausblenden: Offiziers-Einträge ohne Rechte stehen nicht in MenuTabs
    for _, tab in ipairs(Nav.items) do
        ApplyTabText(tab)
        if not IsFixed(tab) then tab:Hide() end
    end
    for _, tab in ipairs(MenuTabs()) do
        if not TabHidden(tab) then list[#list + 1] = tab end
    end
    Nav.Layout(list)
end

-- Startreiter: gespeicherter Schlüssel, falls sichtbar, sonst der erste sichtbare
local function StartTabId()
    local key = GuildPrideDB and GuildPrideDB.startTab
    for i, tab in ipairs(tabs) do
        if key and tab.key == key and not TabHidden(tab) then return i end
    end
    for _, tab in ipairs(MenuTabs()) do
        if tab.id and not TabHidden(tab) then return tab.id end
    end
    for i, tab in ipairs(tabs) do
        if IsFixed(tab) then return i end
    end
    return 1
end
ns.StartTabId = StartTabId
ns.TabHidden = TabHidden

-- Nach Änderungen im Menü neu anordnen; ausgeblendete Seite verlassen
function ns.MenuChanged()
    LayoutTabs()
    local id = frame.selected
    if not (id and tabs[id]) then return end
    SelectTab(TabHidden(ActiveItem()) and StartTabId() or id)
end

-- order: Platz in der Seitenleiste (kleiner = weiter oben)
local function AddTab(label, order)
    local id = #pages + 1
    local page = CreateFrame("Frame", nil, content)
    page:SetAllPoints()
    page:Hide()
    pages[id] = page

    order = order or id * 10
    local tab = Nav.Item(tostring(order), label, order, order >= 90)
    tab.id = id
    tab:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        if tab.key == "20" then GuildPrideDB.listView = false end   -- Eintrag „Chat“: nicht die große Liste
        SelectTab(id)
    end)
    tabs[id] = tab
    page.tabId = id
    LayoutTabs()
    return page
end

-- Einträge, die ein vorhandenes Fenster öffnen (Nav.EXTRA)
for i, e in ipairs(Nav.EXTRA) do
    local item = Nav.Item(e.key, e.label, i)
    item.officerOnly, item.cmd, item.ready = e.officer, e.cmd, e.ready
    item:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        e.run()
    end)
end
-- Auktionator auf oder zu: Eintrag „Auktionshaus“ hell oder blass
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("AUCTION_HOUSE_SHOW")
    ev:RegisterEvent("AUCTION_HOUSE_CLOSED")
    ev:SetScript("OnEvent", function() C_Timer.After(0, MarkTabs) end)
end

-- Reiter nur für Offiziere zeigen
function ns.SetTabOfficerOnly(page)
    local tab = tabs[page.tabId]
    if tab then tab.officerOnly = true; LayoutTabs() end
end

-- Fenster öffnen (falls zu) und direkt auf diesen Reiter wechseln
function ns.OpenTab(page)
    local tab = page and tabs[page.tabId]
    if not tab then return end
    if not frame:IsShown() and ns.ToggleUI then ns.ToggleUI() end
    if not TabHidden(tab) then SelectTab(tab.id) end
end

-- Zusatz hinter dem Reiternamen, z. B. ungelesene Nachrichten "(3)"
function ns.SetTabBadge(page, text)
    local tab = tabs[page.tabId]
    if not tab then return end
    if tab.badge == text then return end
    tab.badge = text
    LayoutTabs()   -- zugeklappte Gruppen zeigen den Hinweis ihrer Einträge
end
-- dasselbe für einen Aufruf aus Nav.EXTRA
function ns.SetNavBadge(key, text)
    local item = Nav.ByKey(key)
    if not item or item.badge == text then return end
    item.badge = text
    LayoutTabs()
end

-- Abschnitts-Überschrift mit Kupferlinie
local function Section(parent, text, anchor, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GPFont_Large")
    if anchor then fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y or -20) else fs:SetPoint("TOPLEFT", 4, y or -4) end
    fs:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
    Paint(line, "accent", 0.5)
    return fs
end
ns.Section = Section

-- Scrollbereich mit schmalem Blizzard-Scrollbalken wie im Chat
-- (ältere Clients ohne die Vorlage: klassischer Balken)
function ns.NewScroll(parent)
    local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, parent, "ScrollFrameTemplate")
    if not ok or not scroll then scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate") end
    return scroll
end

-- Scrollbare Liste (width: Zeilenbreite, Standard 620)
local function CreateList(parent, rowHeight, width)
    width = width or 620
    local scroll = ns.NewScroll(parent)
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -26, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(width, 1)
    scroll:SetScrollChild(child)
    child.rows = {}
    function child:GetRow(i)
        local row = self.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, self)
            row:SetSize(self:GetWidth(), rowHeight)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            Paint(row.bg, "glow", i % 2 == 0 and 0.05 or 0)
            row.left = row:CreateFontString(nil, "OVERLAY", "GPFont_Text")
            row.left:SetPoint("LEFT", 8, 0)
            row.mid = row:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
            row.mid:SetPoint("LEFT", 200, 0)
            row.right = row:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
            row.right:SetPoint("RIGHT", -8, 0)
            -- Farben für Farbenblinde (GuildPrideReadable.lua) gelten auch in diesen Listen
            for _, fs in ipairs({ row.left, row.mid, row.right }) do
                local set = fs.SetText
                fs.SetText = function(o, text) return set(o, ns.ColorSafe and ns.ColorSafe(text) or text) end
            end
            self.rows[i] = row
        end
        row:Show()
        return row
    end
    -- Breite nachträglich ändern (Ziehgriff der Seitenliste), auch für schon gebaute Zeilen
    function child:SetListWidth(w)
        self:SetWidth(w)
        for _, row in ipairs(self.rows) do row:SetWidth(w) end
    end
    function child:Finish(count)
        for i = count + 1, #self.rows do self.rows[i]:Hide() end
        self:SetHeight(math.max(1, count * rowHeight))
    end
    return child
end

---------------------------------------------------------------------
-- 1) Übersicht
---------------------------------------------------------------------
ns.OverviewPage = AddTab(L["Übersicht"], 10)   -- Inhalt: UI/GuildPrideOverview.lua
-- Der Gildenknopf in der Mikroleiste ruft ToggleGuildFrame auf und
-- öffnet damit automatisch dieses Fenster (siehe Hook unten).


---------------------------------------------------------------------
-- 2) Gilde & Chat – wie Blizzards Community-Fenster: Chat links, Mitglieder
--    rechts. "Mitgliederliste" schaltet auf die große Liste mit Details um.
--    Die Kanal-Leiste oben links (GuildPrideChat.lua) bestimmt auch, wessen
--    Mitglieder angezeigt werden (Gilde oder eine Community).
---------------------------------------------------------------------
local community = AddTab(L["Chat"], 20)
local rosterW = 210   -- Breite der Mitgliederliste neben dem Chat (Ziehgriff, siehe unten)

local bViewList = CreateFrame("Button", nil, community, "UIPanelButtonTemplate")
bViewList:SetSize(130, 24); bViewList:SetPoint("TOPRIGHT", 0, 0); bViewList:SetText(L["Mitgliederliste"])
local bViewChat = CreateFrame("Button", nil, community, "UIPanelButtonTemplate")
bViewChat:SetSize(70, 24); bViewChat:SetPoint("RIGHT", bViewList, "LEFT", -6, 0); bViewChat:SetText(L["Chat"])

-- Chat-Bereich (wird von GuildPrideChat.lua gefüllt)
local chatPane = CreateFrame("Frame", nil, community)
chatPane:SetPoint("TOPLEFT", 0, -32)
chatPane:SetPoint("BOTTOMRIGHT", -(rosterW + 10), 0)

-- Kompakte Mitgliederliste neben dem Chat
local roster = CreateFrame("Frame", nil, community)
roster:SetPoint("TOPRIGHT", 0, -32)
roster:SetPoint("BOTTOMRIGHT", 0, 0)
roster:SetWidth(rosterW)

-- Sicherer Knopf, der beim Klick einen Makrotext ausführt (/gremove, /gpromote …):
-- Befördern, Degradieren und Entfernen sind für Addons gesperrt, ein Makro nicht.
-- Nur die sichere Vorlage: eine zweite Vorlage (z. B. UIPanelButtonTemplate)
-- kann den sicheren Klick-Handler ersetzen – dann passiert beim Klick nichts.
-- Aussehen deshalb selbst gebaut, im Stil der übrigen Knöpfe.
local secureButtons = {}

-- Im Kampf darf ein sicherer Knopf weder gezeigt, versteckt, verschoben noch
-- umgestellt werden. Damit sich das Gildenfenster trotzdem im Kampf öffnen
-- lässt (die Seiten stellen beim Anzeigen ihre Knöpfe ein), merken sich die
-- Knöpfe solche Aufrufe und holen sie nach dem Kampf nach.
local GUARDED = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize",
    "SetWidth", "SetHeight", "SetAttribute", "SetEnabled", "Enable", "Disable" }
local function GuardSecure(b)
    local base = getmetatable(b).__index
    for _, m in ipairs(GUARDED) do
        local orig = base[m]
        b[m] = function(self, ...)
            if not InCombatLockdown() then return orig(self, ...) end
            local parked = self.gpParked
            if parked and (m == "Show" or m == "Hide" or m == "SetShown") then
                parked.shown = m == "Show" or (m == "SetShown" and (...) and true or false)
                return
            end
            self.gpLater = self.gpLater or {}
            table.insert(self.gpLater, { m = m, n = select("#", ...), ... })
        end
    end
end
local function ReplaySecure(b)
    local later = b.gpLater
    if not later then return end
    b.gpLater = nil
    for _, c in ipairs(later) do b[c.m](b, unpack(c, 1, c.n)) end
end

local function SecureButton(parent, w, label)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    GuardSecure(b)
    b:SetSize(w, 24)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetTexture(MEDIA .. "nav")
    ns.Paint(bg, "tex")
    b.gpBg = bg
    bg.gpEdge = ns.Edge(b, "edgeButton")   -- nur Optik, der sichere Klick bleibt unberührt
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
    ns.Paint(hl, "glow", 0.15)
    b:SetNormalFontObject(GPFont_Button)
    b:SetHighlightFontObject(GPFont_Button)
    b:SetDisabledFontObject(GPFont_ButtonOff)
    b:SetText(label)
    hooksecurefunc(b, "SetEnabled", function(_, on) ns.PaintEnabled(bg, on) end)

    -- Genau eine Klick-Phase: ohne festes useOnKeyDown hängt es an der
    -- Einstellung ActionButtonUseKeyDown und der Knopf kann "tot" sein.
    b:RegisterForClicks("AnyDown")
    b:SetAttribute("useOnKeyDown", true)
    secureButtons[#secureButtons + 1] = b
    return b
end

-- Klickt sicher einen Blizzard-Knopf: So öffnet Blizzard sein Fenster selbst,
-- und unser Addon-Code läuft nicht mit (keine Sperren in dem Fenster).
function ns.SecureClickButton(parent, w, label, target)
    local b = SecureButton(parent, w, label)
    b:SetAttribute("type", "click")
    b:SetAttribute("clickbutton", target)
    return b
end

function ns.SecureMacroButton(parent, w, label)
    local b = SecureButton(parent, w, label)
    b:SetAttribute("type", "macro")

    b:HookScript("OnClick", function(self)
        local text = self:GetAttribute("macrotext")
        if text and text ~= "" then
            -- gleiche Zeilen in Folge (mehrere Rangstufen) zu "Befehl ×3" zusammenfassen
            local parts, last, n = {}, nil, 0
            local function Flush() if last then parts[#parts + 1] = n > 1 and (last .. " ×" .. n) or last end end
            for line in text:gmatch("[^\n]+") do
                if line == last then n = n + 1 else Flush(); last, n = line, 1 end
            end
            Flush()
            ns.Print((L["Befehl gesendet: |cffffd100%s|r"]):format(table.concat(parts, " · ")))
        end
        -- Nach der Aktion die Gildenliste neu laden
        C_Timer.After(1, function() if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end end)
    end)
    return b
end

-- Sichere Knöpfe machen ihre Elternfenster im Kampf mitgeschützt: dann ließe sich das
-- Gildenfenster nicht öffnen oder schließen. Deshalb hängen wir sie kurz vor
-- Kampfbeginn (PLAYER_REGEN_DISABLED ist noch erlaubt) ab und danach wieder an.
local parking = CreateFrame("Frame")
parking:Hide()
local secureState = CreateFrame("Frame")
secureState:RegisterEvent("PLAYER_REGEN_DISABLED")
secureState:RegisterEvent("PLAYER_REGEN_ENABLED")
secureState:SetScript("OnEvent", function(_, event)
    for _, b in ipairs(secureButtons) do
        if event == "PLAYER_REGEN_DISABLED" then
            if not b.gpParked then
                local points = {}
                for i = 1, b:GetNumPoints() do points[i] = { b:GetPoint(i) } end
                b.gpParked = { parent = b:GetParent(), points = points, shown = b:IsShown() }
                b:Hide(); b:ClearAllPoints(); b:SetParent(parking)
            end
        elseif b.gpParked then
            local s = b.gpParked
            b.gpParked = nil
            b:SetParent(s.parent)
            for _, p in ipairs(s.points) do b:SetPoint(unpack(p)) end
            ReplaySecure(b)   -- im Kampf aufgeschobene Änderungen nachholen
            -- Bestätigungsknöpfe nicht wieder zeigen: ihr Makro kann im Kampf veraltet sein
            if b.gpAfterCombat then b.gpAfterCombat(b, s.shown) else b:SetShown(s.shown) end
        else
            ReplaySecure(b)   -- erst im Kampf entstanden: nichts geparkt, nur nachholen
        end
    end
end)

-- Große Mitgliederliste (statt Chat)
local members = CreateFrame("Frame", nil, community)
members:SetPoint("TOPLEFT", 0, -32)
members:SetPoint("BOTTOMRIGHT")
members:Hide()

local showOffline = false
local source   -- nil = Gilde, sonst { id, name, bnet } einer Community
local HAS_CLUB = C_Club and C_Club.GetSubscribedClubs and C_Club.GetClubMembers and C_Club.GetMemberInfo

local function FullName(name)
    return ns.Normalize(name)
end

-- Communities (ohne Gilde), nach Name sortiert
local function Communities()
    local out = {}
    if not (HAS_CLUB and ns.HAS_COMMUNITIES) then return out end
    for _, club in ipairs(C_Club.GetSubscribedClubs() or {}) do
        if club.clubType ~= Enum.ClubType.Guild then
            out[#out + 1] = { id = club.clubId, name = club.name, bnet = club.clubType == Enum.ClubType.BattleNet }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function CanInviteToClub(clubId)
    local priv = C_Club.GetClubPrivileges and C_Club.GetClubPrivileges(clubId)
    return priv and priv.canSendInvitation
end

-- Einladen: in die Gilde bzw. in eine Charakter-Community.
-- Forever sperrt die Gildeneinladung für jeden Addon-Aufruf; dort lädt ein sicherer
-- Klick auf Blizzards eigenen Einladeknopf ein (Guild/GuildPrideInvite.lua). Für
-- /gp einladen fragt erst ein kleines Fenster nach, dessen Knopf diesen Klick auslöst.
function ns.InviteToGuild(name)
    if not IsInGuild() then ns.Print(L["Du bist in keiner Gilde."]); return end
    if CanGuildInvite and not CanGuildInvite() then
        ns.Print(L["|cffff4040Du darfst keine Spieler in die Gilde einladen.|r"]); return
    end
    -- Blockliste (GuildPrideBlock.lua): gesperrte Spieler gar nicht erst einladen
    if ns.Block and ns.Block.Refuse(name) then return end
    if ns.IS_FOREVER then
        if ns.GuildInviteDialog then ns.GuildInviteDialog(name) elseif ns.ShowInviteHint then ns.ShowInviteHint(name) end
        return
    end
    if C_GuildInfo and C_GuildInfo.Invite then C_GuildInfo.Invite(name) else GuildInvite(name) end
    ns.Print((L["Gildeneinladung an |cffffd100%s|r gesendet."]):format(name))
end

function ns.InviteToClub(club, name)
    if club.bnet then
        ns.Print(L["Battle.net-Communities: Einladungen bitte über das Blizzard-Community-Fenster verschicken."]); return
    end
    if not (C_Club and C_Club.SendCharacterInvitation) then return end
    if not CanInviteToClub(club.id) then
        ns.Print((L["|cffff4040Du darfst in „%s“ niemanden einladen.|r"]):format(club.name)); return
    end
    local ok = pcall(C_Club.SendCharacterInvitation, club.id, name)
    if ok then
        ns.Print((L["Einladung in „%s“ an |cffffd100%s|r gesendet."]):format(club.name, name))
    else
        ns.Print(L["|cffff4040Einladung konnte nicht gesendet werden.|r"])
    end
end

-- Große Liste, Kopfzeile: Nur online | Alle
local bOnline = CreateFrame("Button", nil, members, "UIPanelButtonTemplate")
bOnline:SetSize(110, 24); bOnline:SetPoint("TOPLEFT", 0, 0); bOnline:SetText(L["Nur online"])
local bAll = CreateFrame("Button", nil, members, "UIPanelButtonTemplate")
bAll:SetSize(150, 24); bAll:SetPoint("LEFT", bOnline, "RIGHT", 6, 0); bAll:SetText(L["Alle (inkl. offline)"])

-- Suche (Name, Rang, Notiz, Zone)
local searchBox = CreateFrame("EditBox", nil, members, "InputBoxTemplate")
searchBox:SetSize(150, 22); searchBox:SetPoint("LEFT", bAll, "RIGHT", 14, 0)
searchBox:SetAutoFocus(false); searchBox:SetMaxLetters(30)
local searchHint = searchBox:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
searchHint:SetPoint("LEFT", 2, 0); searchHint:SetText(L["Suchen …"])
searchBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
searchBox:SetScript("OnEnterPressed", searchBox.ClearFocus)

-- Inaktive Mitglieder (nur Gilde, nur wer entfernen darf): Tage im Menü wählbar,
-- Ränge ausnehmbar – die Liste zeigt dann genau die, die entfernt würden
local INACTIVE_STEPS = { 0, 14, 30, 60, 90, 180 }
local inactiveDays = 0
local promoteMode = false   -- Liste zeigt fällige Beförderungen
local bInactive = CreateFrame("Button", nil, members, "UIPanelButtonTemplate")
bInactive:SetSize(150, 24); bInactive:SetPoint("TOPRIGHT", 0, 0)

-- Spaltenköpfe: Klick sortiert, erneuter Klick dreht die Richtung
local SORT_COLS = {
    { key = "name",  label = L["Name"],             x = 8 },
    { key = "level", label = L["Level"],            x = 200 },
    { key = "rank",  label = L["Rang"],             x = 244 },
    { key = "last",  label = L["Online / zuletzt"], right = true },
}
local sortHeads = {}
local function MarkSort()
    local s = GuildPrideDB.memberSort or {}
    for _, h in ipairs(sortHeads) do
        local on = (s.key or "last") == h.key
        local arrow = s.desc and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up"
        h.text:SetText(h.label .. (on and (" |T" .. arrow .. ":10|t") or ""))
        if on then h.text:SetTextColor(unpack(ns.Palette.goldLight)) else h.text:SetTextColor(unpack(ns.Palette.muted)) end
    end
end
do
    local strip = members:CreateTexture(nil, "BACKGROUND")   -- Streifen hinter den Spaltenköpfen
    strip:SetPoint("TOPLEFT", 0, -28); strip:SetPoint("TOPRIGHT", -26, -28); strip:SetHeight(20)
    Paint(strip, "steel")
end
for _, c in ipairs(SORT_COLS) do
    local h = CreateFrame("Button", nil, members)
    h:SetSize(110, 16)
    if c.right then h:SetPoint("TOPRIGHT", -34, -30) else h:SetPoint("TOPLEFT", c.x, -30) end
    h.text = h:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    h.text:SetPoint(c.right and "RIGHT" or "LEFT")
    h.key, h.label = c.key, c.label
    h:SetScript("OnClick", function(self)
        local s = GuildPrideDB.memberSort or {}
        if (s.key or "last") == self.key then s.desc = not s.desc else s.key, s.desc = self.key, false end
        GuildPrideDB.memberSort = s
        members:Refresh()
    end)
    sortHeads[#sortHeads + 1] = h
end

local listHolder = CreateFrame("Frame", nil, members)
listHolder:SetPoint("TOPLEFT", 0, -46)
listHolder:SetPoint("BOTTOMRIGHT", 0, 36)
local memberList = CreateList(listHolder, 24, 662)

-- Kompakte Liste: Kopf mit Anzahl und "Offline zeigen", darunter die Namen
local rosterBg = roster:CreateTexture(nil, "BACKGROUND")
rosterBg:SetAllPoints(); ns.DarkBg(rosterBg, 0.45)
local rosterCount = roster:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
rosterCount:SetPoint("TOPLEFT", 10, -10)
local rosterOffline = CreateFrame("CheckButton", nil, roster, "UICheckButtonTemplate")
rosterOffline:SetSize(20, 20); rosterOffline:SetPoint("TOPRIGHT", -4, -3)
local rosterOfflineText = roster:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
rosterOfflineText:SetPoint("RIGHT", rosterOffline, "LEFT", -2, 0); rosterOfflineText:SetText(L["Offline zeigen"])
local rosterHolder = CreateFrame("Frame", nil, roster)
rosterHolder:SetPoint("TOPLEFT", 6, -24)
rosterHolder:SetPoint("BOTTOMRIGHT", -2, 4)
local rosterList = CreateList(rosterHolder, 20, rosterW - 34)

-- Mitgliederliste neben dem Chat: die Breite verstellt man mit dem Ziehgriff am linken Rand (wird gespeichert)
do
    local MIN_W, MAX_W = 180, 300
    local function Apply(w)
        w = math.max(MIN_W, math.min(MAX_W, math.floor(w + 0.5)))
        rosterW = w
        roster:SetWidth(w)
        chatPane:SetPoint("BOTTOMRIGHT", -(w + 10), 0)
        rosterList:SetListWidth(w - 34)
        return w
    end
    ns.SetRosterWidth = Apply

    local grip = CreateFrame("Frame", nil, roster)
    grip:SetPoint("TOPLEFT", roster, "TOPLEFT", -8, 0)
    grip:SetPoint("BOTTOMLEFT", roster, "BOTTOMLEFT", -8, 0)
    grip:SetWidth(10)
    grip:EnableMouse(true)
    local line = grip:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOP")
    line:SetPoint("BOTTOM")
    line:SetWidth(2)
    ns.Paint(line, "edge", 0.5)
    grip:SetScript("OnEnter", function() line:SetAlpha(1) end)
    grip:SetScript("OnLeave", function() line:SetAlpha(0.5) end)

    -- Solange die Maustaste unten ist, folgt die Breite dem Zeiger; der rechte Rand bleibt stehen
    local function Stop(self)
        self:SetScript("OnUpdate", nil)
        GuildPrideDB.rosterWidth = rosterW
        roster:Refresh()
        if ns.ChatRefresh then ns.ChatRefresh() end   -- Chat neu umbrechen
    end
    local function Track(self)
        if not IsMouseButtonDown("LeftButton") then return Stop(self) end
        Apply(roster:GetRight() - GetCursorPosition() / roster:GetEffectiveScale())
    end
    grip:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and not InCombatLockdown() then self:SetScript("OnUpdate", Track) end
    end)
end

-- Fußzeile: Name eingeben + Einladen, rechts die Anzahl
local inviteBox = CreateFrame("EditBox", nil, members, "InputBoxTemplate")
inviteBox:SetSize(170, 22); inviteBox:SetPoint("BOTTOMLEFT", 8, 6)
inviteBox:SetAutoFocus(false); inviteBox:SetMaxLetters(60)
local inviteHint = inviteBox:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
local INVITE_HINT = ns.IS_FOREVER and L["Vor- und Nachname"] or L["Name-Realm"]
inviteHint:SetPoint("LEFT", 2, 0); inviteHint:SetText(INVITE_HINT)
inviteBox:SetScript("OnTextChanged", function(self) inviteHint:SetShown(self:GetText() == "") end)
local inviteBtn = CreateFrame("Button", nil, members, "UIPanelButtonTemplate")
inviteBtn:SetSize(210, 24); inviteBtn:SetPoint("LEFT", inviteBox, "RIGHT", 8, 0)
local countText = members:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
countText:SetPoint("BOTTOMRIGHT", -4, 12)

-- Inaktive entfernen / fällige Beförderungen (statt Einladen, solange der Filter
-- an ist): erst fragen, dann sicherer Knopf mit /gremove bzw. /gpromote. Ein
-- Makro fasst nur 255 Zeichen, daher je Klick ein Paket; danach zeigt der Knopf den Rest.
local REMOVE_CMD, PROMOTE_CMD = ns.SlashCmd("GUILD_UNINVITE", "/gremove"), ns.SlashCmd("GUILD_PROMOTE", "/gpromote")
local MACRO_MAX = 255
local bActAsk = CreateFrame("Button", nil, members, "UIPanelButtonTemplate")
bActAsk:SetSize(260, 24); bActAsk:SetPoint("BOTTOMLEFT", 8, 6); bActAsk:Hide()
local bActYes = ns.SecureMacroButton(members, 260, "")
bActYes:SetPoint("BOTTOMLEFT", 8, 6); bActYes:Hide()
-- nach dem Kampf neu aufbauen, damit Makro und Namen zur aktuellen Liste passen
bActYes.gpAfterCombat = function(self)
    self:Hide()
    if members:IsShown() then members:Refresh() end
end
local actNames, actKind = {}, "kick"
bActAsk:SetScript("OnClick", function()
    if not InCombatLockdown() then bActAsk:Hide(); bActYes:Show() end
end)
bActYes:HookScript("OnClick", function()
    -- verzögert, damit der Befehl beim Klick noch läuft
    C_Timer.After(0.3, function() if not InCombatLockdown() then bActYes:Hide(); members:Refresh() end end)
end)
bActYes:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(actKind == "kick" and L["Wird jetzt entfernt:"] or L["Wird jetzt befördert:"])
    for _, n in ipairs(actNames) do GameTooltip:AddLine(n, 1, 1, 1) end
    GameTooltip:Show()
end)
bActYes:HookScript("OnLeave", function() GameTooltip:Hide() end)

-- kind: "kick" oder "promote"; list: die gerade gezeigten Mitglieder,
-- nil = Filter aus (dann Einladen zeigen)
local function UpdateAction(kind, list)
    if InCombatLockdown() then return end
    inviteBox:SetShown(not list); inviteBtn:SetShown(not list)
    if not list then bActAsk:Hide(); bActYes:Hide(); return end
    if kind ~= actKind then bActYes:Hide(); actKind = kind end
    local _, _, my = GetGuildInfo("player")
    local lines, len, total = {}, 0, 0
    wipe(actNames)
    for _, m in ipairs(list) do
        -- nur Ränge unter mir, nie ich selbst
        local target = kind == "promote" and ns.PromoteTarget and ns.PromoteTarget(m)
        if not m.isSelf and (m.rankIndex or -1) > (my or 99) and (kind == "kick" and not m.online or target) then
            total = total + 1
            local part = {}
            if kind == "kick" then part[1] = REMOVE_CMD .. " " .. Ambiguate(m.full, "none")
            -- /gpromote braucht in Retail den vollen Namen mit Server (wie Guild Roster Manager)
            else for _ = 1, m.rankIndex - target do part[#part + 1] = PROMOTE_CMD .. " " .. m.full end end
            local text = table.concat(part, "\n")
            if len + #text + 1 <= MACRO_MAX then
                lines[#lines + 1] = text; len = len + #text + 1
                actNames[#actNames + 1] = kind == "kick" and m.name
                    or (m.name .. "  »  " .. (GuildControlGetRankName(target + 1) or ""))
            end
        end
    end
    local allowed = kind == "kick" and CanGuildRemove and CanGuildRemove() or kind == "promote" and CanGuildPromote and CanGuildPromote()
    local can = total > 0 and allowed
    if kind == "kick" then
        bActAsk:SetText(total > 0 and (L["Inaktive entfernen (%d) …"]):format(total) or L["Niemand zum Entfernen"])
        bActYes:SetText((L["|cffff4040Wirklich %d entfernen|r"]):format(#actNames))
    else
        bActAsk:SetText(total > 0 and (L["Fällige befördern (%d) …"]):format(total) or L["Keine Beförderung fällig"])
        bActYes:SetText((L["|cff40ff40Jetzt %d befördern|r"]):format(#actNames))
    end
    bActAsk:SetEnabled(can and true or false)
    bActYes:SetAttribute("macrotext", table.concat(lines, "\n"))
    if not can then bActYes:Hide() end
    bActAsk:SetShown(not bActYes:IsShown())
end

-- Ausgenommene Ränge (Rangname -> true), je Gilde gespeichert
local function SkippedRanks()
    local guild = GetGuildInfo("player") or ""
    GuildPrideDB.kickSkip = GuildPrideDB.kickSkip or {}
    GuildPrideDB.kickSkip[guild] = GuildPrideDB.kickSkip[guild] or {}
    return GuildPrideDB.kickSkip[guild]
end

local function DoInvite(box)
    local name = strtrim(box:GetText() or "")
    -- Gilde auf Forever: der Klick öffnet per sicherem Klick Blizzards Dialog
    -- (GuildPrideInvite.lua); hierher kommt man nur, wenn das nicht ging (z. B. im Kampf)
    if not source and ns.IS_FOREVER and ns.ShowInviteHint then ns.ShowInviteHint(name); return end
    if name == "" then ns.Print(L["Bitte einen Charakternamen eingeben."]); return end
    if source then ns.InviteToClub(source, name) else ns.InviteToGuild(name) end
    box:SetText(""); box:ClearFocus()
end
inviteBtn:SetScript("OnClick", function() DoInvite(inviteBox) end)
inviteBox:SetScript("OnEnterPressed", DoInvite)
inviteBox:SetScript("OnEscapePressed", inviteBox.ClearFocus)

-- Dasselbe unter der kompakten Mitgliederliste neben dem Chat, nur mit Einladerecht
local rosterInviteBox = CreateFrame("EditBox", nil, roster, "InputBoxTemplate")
rosterInviteBox:SetSize(118, 22); rosterInviteBox:SetPoint("BOTTOMLEFT", 10, 5)
rosterInviteBox:SetAutoFocus(false); rosterInviteBox:SetMaxLetters(60)
local rosterInviteHint = rosterInviteBox:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
rosterInviteHint:SetPoint("LEFT", 2, 0); rosterInviteHint:SetText(INVITE_HINT)
rosterInviteBox:SetScript("OnTextChanged", function(self) rosterInviteHint:SetShown(self:GetText() == "") end)
rosterInviteBox:SetScript("OnEnterPressed", DoInvite)
rosterInviteBox:SetScript("OnEscapePressed", rosterInviteBox.ClearFocus)
local rosterInviteBtn = CreateFrame("Button", nil, roster, "UIPanelButtonTemplate")
rosterInviteBtn:SetSize(72, 24); rosterInviteBtn:SetPoint("LEFT", rosterInviteBox, "RIGHT", 4, 0)
rosterInviteBtn:SetText(L["Einladen"])
rosterInviteBtn:SetScript("OnClick", function() DoInvite(rosterInviteBox) end)
-- Forever: Klick auf die Einladen-Knöpfe öffnet per sicherem Klick Blizzards normalen
-- Einladedialog, der Name wird dort getippt (Guild/GuildPrideInvite.lua).
-- (ohne neue Locals: der Hauptteil dieser Datei ist am 200-Locals-Limit)
if ns.AttachGuildInvite then
    ns.AttachGuildInvite(inviteBtn, function() return source == nil end)
    ns.AttachGuildInvite(rosterInviteBtn, function() return source == nil end)
end

local function UpdateRosterInvite()
    local can
    if source then can = not source.bnet and CanInviteToClub(source.id)
    else can = IsInGuild() and (not CanGuildInvite or CanGuildInvite()) end
    rosterInviteBox:SetShown(can and true or false)
    rosterInviteBtn:SetShown(can and true or false)
    -- Forever-Gilde: nur der Knopf, der Name wird in Blizzards Dialog getippt
    if ns.ArrangeInvite then ns.ArrangeInvite(rosterInviteBox, rosterInviteBtn, source == nil) end
    rosterHolder:SetPoint("BOTTOMRIGHT", -2, can and 32 or 4)
end

-- Beide Listen neu zeichnen (nur die sichtbare)
local function RefreshMembers()
    if members:IsShown() then members:Refresh() end
    if roster:IsShown() then roster:Refresh() end
end

local function SetOffline(on)
    showOffline = on
    -- Manche Clients liefern Offline-Mitglieder nur, wenn das eingeschaltet ist
    if not source then
        if SetGuildRosterShowOffline then SetGuildRosterShowOffline(on) end
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    end
    RefreshMembers()
end
bOnline:SetScript("OnClick", function() SetOffline(false) end)
bAll:SetScript("OnClick", function() SetOffline(true) end)
searchBox:SetScript("OnTextChanged", function(self)
    searchHint:SetShown(self:GetText() == "")
    if members:IsShown() then members:Refresh() end
end)
local function SetInactive(days, promote)
    inactiveDays, promoteMode = days, promote and true or false
    -- Offline-Mitglieder vom Server holen
    if (days > 0 or promote) and SetGuildRosterShowOffline then SetGuildRosterShowOffline(true) end
    if promote and ns.QueryRankLog then ns.QueryRankLog() end   -- Ereignisprotokoll für die Zeit im Rang
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    members:Refresh()
end
-- Beförderungsregel anlegen: je Ausgangsrang höchstens eine Regel
local function AddPromoteRule(from, to, days)
    local rules = ns.PromoteRules()
    for i = #rules, 1, -1 do if rules[i].from == from then table.remove(rules, i) end end
    rules[#rules + 1] = { from = from, to = to, days = days }
    ns.Print((L["Regel: %s » %s nach %d Tagen im Rang."]):format(from, to, days))
    members:Refresh()
end
StaticPopupDialogs["GUILDPRIDE_PROMOTE_DAYS"] = {
    text = L["Befördern nach wie vielen Tagen im Rang? (1–3650)"],
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox
        eb:SetText("30"); eb:SetFocus(); eb:HighlightText()
    end,
    OnAccept = function(self, data)
        local n = tonumber((self.editBox or self.EditBox):GetText())
        if n and n >= 1 and n <= 3650 and data then
            AddPromoteRule(data.from, data.to, math.floor(n))
        else
            ns.Print(L["Bitte eine Zahl von 1 bis 3650 eingeben."])
        end
    end,
    EditBoxOnEnterPressed = function(self)
        local p = self:GetParent()
        StaticPopupDialogs["GUILDPRIDE_PROMOTE_DAYS"].OnAccept(p, p.data); p:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local PROMOTE_DAYS = { 7, 14, 30, 60, 90 }
StaticPopupDialogs["GUILDPRIDE_INACTIVE_DAYS"] = {
    text = L["Inaktiv seit wie vielen Tagen? (1–3650)"],
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox
        eb:SetText(tostring(GuildPrideDB.inactiveCustom or 45)); eb:SetFocus(); eb:HighlightText()
    end,
    OnAccept = function(self)
        local n = tonumber((self.editBox or self.EditBox):GetText())
        if n and n >= 1 and n <= 3650 then
            GuildPrideDB.inactiveCustom = math.floor(n)
            SetInactive(GuildPrideDB.inactiveCustom)
        else
            ns.Print(L["Bitte eine Zahl von 1 bis 3650 eingeben."])
        end
    end,
    EditBoxOnEnterPressed = function(self)
        local p = self:GetParent()
        StaticPopupDialogs["GUILDPRIDE_INACTIVE_DAYS"].OnAccept(p); p:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local function DaysLabel(d) return d == 0 and L["Aus"] or (L["%d Tage"]):format(d) end
bInactive:SetScript("OnClick", function(self)
    -- ohne Blizzards Menüsystem: Klick schaltet weiter (aus -> 14 -> … -> 180)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        local nextDays = 0
        for i, d in ipairs(INACTIVE_STEPS) do
            if d == inactiveDays then nextDays = INACTIVE_STEPS[i % #INACTIVE_STEPS + 1]; break end
        end
        SetInactive(nextDays)
        return
    end
    MenuUtil.CreateContextMenu(self, function(_, root)
        root:CreateTitle(L["Inaktiv seit"])
        local steps = { unpack(INACTIVE_STEPS) }
        local custom = GuildPrideDB.inactiveCustom
        if custom and not tContains(steps, custom) then steps[#steps + 1] = custom end
        for _, d in ipairs(steps) do
            root:CreateRadio(DaysLabel(d), function() return not promoteMode and inactiveDays == d end, function() SetInactive(d) end)
        end
        root:CreateButton(L["Eigene Tage …"], function() ns.Popup("GUILDPRIDE_INACTIVE_DAYS") end)
        -- Ränge unter mir, die nie angezeigt und entfernt werden (z. B. Twinks)
        local _, _, my = GetGuildInfo("player")
        local num = GuildControlGetNumRanks and GuildControlGetNumRanks() or 0
        if my and num > my + 1 then
            root:CreateDivider()
            local sub = root:CreateButton(L["Ränge ausnehmen"])
            local skip = SkippedRanks()
            for r = my + 1, num - 1 do
                local name = GuildControlGetRankName(r + 1)
                if name and name ~= "" then
                    sub:CreateCheckbox(name, function() return skip[name] and true or false end, function()
                        skip[name] = not skip[name] or nil
                        members:Refresh()
                    end)
                end
            end
        end
        -- Beförderung nach Zeit im Rang: Regeln und fällige Mitglieder
        if my and num > my + 2 and CanGuildPromote and CanGuildPromote() then
            root:CreateDivider()
            root:CreateRadio(L["Beförderung fällig"], function() return promoteMode end, function() SetInactive(0, true) end)
            local rules = root:CreateButton(L["Beförderungsregeln"])
            for i, rule in ipairs(ns.PromoteRules()) do
                local entry = rules:CreateButton((L["%s » %s nach %d Tagen"]):format(rule.from, rule.to, rule.days))
                entry:CreateButton(L["|cffff4040Regel löschen|r"], function()
                    table.remove(ns.PromoteRules(), i)
                    members:Refresh()
                end)
            end
            -- Neue Regel: Ausgangsrang -> Zielrang (über ihm, unter mir) -> Tage
            local add = rules:CreateButton(L["Neue Regel …"])
            for a = num - 1, my + 2, -1 do
                local from = GuildControlGetRankName(a + 1)
                local fromSub = add:CreateButton((L["Von %s"]):format(from))
                for b = a - 1, my + 1, -1 do
                    local to = GuildControlGetRankName(b + 1)
                    local toSub = fromSub:CreateButton((L["nach %s"]):format(to))
                    for _, d in ipairs(PROMOTE_DAYS) do
                        toSub:CreateButton((L["%d Tage"]):format(d), function() AddPromoteRule(from, to, d) end)
                    end
                    toSub:CreateButton(L["Eigene Tage …"], function()
                        ns.Popup("GUILDPRIDE_PROMOTE_DAYS", nil, nil, { from = from, to = to })
                    end)
                end
            end
        end
    end)
end)
rosterOffline:SetScript("OnClick", function(self) SetOffline(self:GetChecked() and true or false) end)

-- Wessen Mitglieder? nil = Gilde, sonst { id, name, bnet } einer Community.
-- Wird beim Kanalwechsel im Chat aufgerufen.
function ns.SetMemberSource(club)
    if (club and club.id) == (source and source.id) then return end
    source = club
    if ns.HideMemberPanel then ns.HideMemberPanel() end
    -- Online-Status der Community-Mitglieder vom Server holen
    if C_Club and C_Club.ClearClubPresenceSubscription then pcall(C_Club.ClearClubPresenceSubscription) end
    if club and C_Club.SetClubPresenceSubscription then pcall(C_Club.SetClubPresenceSubscription, club.id) end
    if not club and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    RefreshMembers()
end

-- Chat oder große Liste
local function SetView(list)
    GuildPrideDB.listView = list
    chatPane:SetShown(not list); roster:SetShown(not list); members:SetShown(list)
    if not list then ns.SetRosterWidth(GuildPrideDB.rosterWidth or rosterW) end
    if bViewChat.gpBg then bViewChat.gpBg:SetTexture(MEDIA .. (list and "nav" or "nav_active")) end
    if bViewList.gpBg then bViewList.gpBg:SetTexture(MEDIA .. (list and "nav_active" or "nav")) end
    if frame.selected == community.tabId then MarkTabs() end
    RefreshMembers()
end
-- Gildenseite öffnen: große Mitgliederliste oder Chat
function ns.ShowMembers(list)
    GuildPrideDB.listView = list and true or false
    SelectTab(community.tabId)
end
bViewChat:SetScript("OnClick", function() SetView(false) end)
bViewList:SetScript("OnClick", function() SetView(true) end)

function community:Refresh()
    SetView(GuildPrideDB.listView and true or false)
    if ns.ChatRefresh then ns.ChatRefresh() end
end

-- Für Chat und Mitgliederverwaltung (GuildPrideChat.lua, GuildPrideManage.lua)
ns.Communities = Communities
ns.CanInviteToClub = CanInviteToClub
ns.FullName = FullName
ns.CommunityPage = community
ns.ChatPane = chatPane
ns.MembersPage = community

-- "zuletzt online vor …"
local function LastOnline(i)
    if not GetGuildRosterLastOnline then return L["offline"] end
    local y, m, d, h = GetGuildRosterLastOnline(i)
    if not y then return L["offline"] end
    if y > 0 then return (L["vor %d Jahr(en)"]):format(y) end
    if m > 0 then return (L["vor %d Monat(en)"]):format(m) end
    if d > 0 then return (L["vor %d Tag(en)"]):format(d) end
    if h > 0 then return (L["vor %d Std."]):format(h) end
    return L["vor < 1 Std."]
end

local function LastOnlineHours(i)
    if not GetGuildRosterLastOnline then return 0 end
    local y, m, d, h = GetGuildRosterLastOnline(i)
    return ((y or 0) * 365 + (m or 0) * 30 + (d or 0)) * 24 + (h or 0)
end

local function AgoText(y, m, d, h)
    if not y then return L["offline"] end
    if y > 0 then return (L["vor %d Jahr(en)"]):format(y) end
    if m > 0 then return (L["vor %d Monat(en)"]):format(m) end
    if d > 0 then return (L["vor %d Tag(en)"]):format(d) end
    if h > 0 then return (L["vor %d Std."]):format(h) end
    return L["vor < 1 Std."]
end

local CLUB_ROLES = { [1] = L["Besitzer"], [2] = L["Leiter"], [3] = L["Moderator"], [4] = L["Mitglied"] }
ns.CLUB_ROLES = CLUB_ROLES

local function ClassFile(classID)
    local info = classID and C_CreatureInfo and C_CreatureInfo.GetClassInfo and C_CreatureInfo.GetClassInfo(classID)
    return info and info.classFile
end

-- Gildenmitglieder (Name-Realm -> true), um "In Gilde einladen" nur Nicht-Mitgliedern anzubieten
local function GuildNames()
    local set = {}
    for i = 1, GetNumGuildMembers() do
        local name = GetGuildRosterInfo(i)
        if not ns.IsSecret(name) and name then set[FullName(name)] = true end
    end
    return set
end

local function GuildData(withOffline)
    local data, total, online = {}, 0, 0
    for i = 1, GetNumGuildMembers() do
        local name, rank, rankIndex, level, _, zone, note, officerNote, isOnline, _, classFile = GetGuildRosterInfo(i)
        if not ns.AnySecret(name, isOnline) and name then
            -- Stufe und Rang werden beim Sortieren verglichen
            if ns.IsSecret(level) then level = nil end
            if ns.IsSecret(rankIndex) then rankIndex = nil end
            total = total + 1
            if isOnline then online = online + 1 end
            if isOnline or withOffline then
                local full = FullName(name)
                data[#data + 1] = { name = Ambiguate(name, "guild"), full = full, rank = rank, rankIndex = rankIndex,
                                    level = level, zone = zone, note = note, officerNote = officerNote,
                                    online = isOnline, class = classFile, inGuild = true, guild = true,
                                    isSelf = full == ns.Me(), guid = select(17, GetGuildRosterInfo(i)),
                                    last = not isOnline and LastOnline(i) or nil,
                                    hours = not isOnline and LastOnlineHours(i) or 0 }
            end
        end
    end
    return data, total, online
end

local function ClubData(club, inGuild, withOffline)
    local data, total, online = {}, 0, 0
    local P = Enum.ClubMemberPresence or {}
    for _, id in ipairs(C_Club.GetClubMembers(club.id) or {}) do
        local info = C_Club.GetMemberInfo(club.id, id)
        if info and info.name and not (issecretvalue and issecretvalue(info.name)) then
            total = total + 1
            local p = info.presence
            local isOnline = p ~= nil and p ~= P.Offline and p ~= P.Unknown
            local mobile = p ~= nil and p == P.OnlineMobile
            if isOnline then online = online + 1 end
            if isOnline or withOffline then
                local full = not club.bnet and FullName(info.name) or nil
                local y, mo, d, h = info.lastOnlineYear, info.lastOnlineMonth, info.lastOnlineDay, info.lastOnlineHour
                data[#data + 1] = { name = club.bnet and info.name or Ambiguate(info.name, "guild"), full = full,
                                    rank = CLUB_ROLES[info.role] or "", level = info.level, online = isOnline,
                                    zone = mobile and L["Battle.net-App"] or info.zone,
                                    class = ClassFile(info.classID), isSelf = info.isSelf, club = club, clubId = club.id,
                                    memberId = info.memberId, role = info.role, note = info.memberNote,
                                    inGuild = full and inGuild[full] or false,
                                    last = not isOnline and AgoText(y, mo, d, h) or nil,
                                    hours = not isOnline and (((y or 0) * 365 + (mo or 0) * 30 + (d or 0)) * 24 + (h or 0)) or 0 }
            end
        end
    end
    return data, total, online
end

local function Plain(v)
    return type(v) == "string" and not (issecretvalue and issecretvalue(v)) and v or ""
end

-- Passt das Mitglied zur Suche? (Name, Rang, Notiz, Zone)
local function Matches(m, q)
    if q == "" then return true end
    for _, v in ipairs({ m.name, m.rank, m.note, m.zone }) do
        if Plain(v):lower():find(q, 1, true) then return true end
    end
    return false
end

-- Sortierwert je Spalte; "last": online zuerst, dann zuletzt online
local function SortValue(m, key)
    if key == "name" then return Plain(m.name):lower() end
    if key == "level" then return -(m.level or 0) end
    if key == "rank" then return m.rankIndex or m.role or 99 end
    if m.alts then return m.groupOnline and -1 or (m.groupHours or 0) end
    return m.online and -1 or (m.hours or 0)
end

---------------------------------------------------------------------
-- Twinks: Charaktere eines Spielers (GuildPrideAusweis.lua) zu einer Zeile
-- zusammenfassen. m.alts = Twinks, m.groupOnline = irgendein Charakter online,
-- m.groupHours = kürzeste Abwesenheit, m.playing = online gespielter Twink.
---------------------------------------------------------------------
local expanded = {}   -- [Main] = true: Twinks aufgeklappt
ns.ExpandedAlts = expanded

local GroupedMemberData
local function GroupingOn() return ns.AltGroups and GuildPrideDB.groupAlts ~= false end

local function GroupAlts(data)
    local groups, byFull, mains = ns.AltGroups(), {}, {}
    for _, m in ipairs(data) do byFull[m.full] = m end
    for _, m in ipairs(data) do
        local alts = groups[m.full]
        if alts then
            m.alts, m.playing = {}, nil
            m.groupOnline, m.groupHours = m.online, m.online and 0 or (m.hours or 0)
            for _, name in ipairs(alts) do
                local a = byFull[name]
                if a then
                    a.isAlt, a.mainName = true, m.name
                    m.alts[#m.alts + 1] = a
                    if a.online then
                        m.groupOnline, m.groupHours = true, 0
                        if not m.online and not m.playing then m.playing = a end
                    else
                        m.groupHours = math.min(m.groupHours, a.hours or 0)
                    end
                end
            end
            mains[#mains + 1] = m
        end
    end
    return mains
end

-- Tooltip: alle Twinks mit Level und Status
function ns.AddAltLines(tt, m)
    if not (m and m.alts and #m.alts > 0) then return end
    tt:AddLine(" ")
    tt:AddLine(L["Twinks:"], 0.94, 0.78, 0.55)
    for _, a in ipairs(m.alts) do
        local c = CLASS_COLORS[a.class] or NORMAL_FONT_COLOR
        tt:AddDoubleLine(("%s (%d)"):format(a.name, a.level or 0),
            a.online and L["online"] or (a.last or L["offline"]),
            c.r, c.g, c.b, a.online and 0.25 or 0.5, a.online and 1 or 0.5, a.online and 0.25 or 0.5)
    end
end

local function GroupMatches(m, q)
    if Matches(m, q) then return true end
    for _, a in ipairs(m.alts or {}) do if Matches(a, q) then return true end end
    return false
end

-- Wie MemberData, aber eine Zeile je Spieler. Inaktiv zählt je Spieler: Wer mit
-- irgendeinem Charakter da war, ist nicht inaktiv. Im Inaktiv-Filter stehen
-- alle Charaktere inaktiver Spieler einzeln in der Liste (für das Entfernen).
-- Rückgabe: Liste, Spieler gesamt, Spieler online, Charaktere gesamt
GroupedMemberData = function(opts, inactive, withOffline)
    local all = GuildData(true)
    local mains = GroupAlts(all)
    local total, online = #mains, 0
    for _, m in ipairs(mains) do if m.groupOnline then online = online + 1 end end
    local q, keep = strtrim(opts.query or ""):lower(), {}
    for _, m in ipairs(mains) do
        if GroupMatches(m, q) and (withOffline or m.groupOnline)
                and (inactive == 0 or (not m.groupOnline and m.groupHours >= inactive * 24
                     and not (opts.skip and opts.skip[m.rank or ""]))) then
            keep[#keep + 1] = m
        end
    end
    local key = opts.sort or "last"
    table.sort(keep, function(a, b)
        local va, vb = SortValue(a, key), SortValue(b, key)
        if va ~= vb then if opts.desc then return va > vb end return va < vb end
        if a.groupOnline ~= b.groupOnline then return a.groupOnline end
        return Plain(a.name):lower() < Plain(b.name):lower()
    end)
    local out = {}
    for _, m in ipairs(keep) do
        out[#out + 1] = m
        if inactive > 0 then
            for _, a in ipairs(m.alts) do
                if not (opts.skip and opts.skip[a.rank or ""]) then out[#out + 1] = a end
            end
        elseif expanded[m.full] and not opts.noExpand then
            for _, a in ipairs(m.alts) do out[#out + 1] = a end
        end
    end
    return out, total, online, #all
end

-- Mitglieder der aktuellen Quelle
-- opts: offline (auch Offline), query (Suche), inactive (Tage, nur Offline ab da),
--       sort/desc (Spalte und Richtung, Standard "last"), noExpand (Twinks nie aufklappen)
local function MemberData(opts)
    opts = opts or {}
    -- Community nicht mehr vorhanden (verlassen) -> zurück zur Gilde
    if source and not (C_Club.GetClubInfo and C_Club.GetClubInfo(source.id)) then source = nil end
    local inactive = opts.inactive or 0
    local withOffline = opts.offline or inactive > 0 or opts.filter
    local data, total, online
    -- Gilde mit Twink-Gruppen (nicht bei fälligen Beförderungen: die gelten je Charakter)
    if not source and not opts.filter and GroupingOn() then
        return GroupedMemberData(opts, inactive, withOffline)
    end
    if source then data, total, online = ClubData(source, GuildNames(), withOffline) else data, total, online = GuildData(withOffline) end
    local q, keep = strtrim(opts.query or ""):lower(), {}
    for _, m in ipairs(data) do
        if Matches(m, q) and (inactive == 0 or (not m.online and (m.hours or 0) >= inactive * 24
                and not (opts.skip and opts.skip[m.rank or ""])))
                and (not opts.filter or opts.filter(m)) then keep[#keep + 1] = m end
    end
    local key = opts.sort or "last"
    table.sort(keep, function(a, b)
        local va, vb = SortValue(a, key), SortValue(b, key)
        if va ~= vb then if opts.desc then return va > vb end return va < vb end
        if a.online ~= b.online then return a.online end
        return Plain(a.name):lower() < Plain(b.name):lower()
    end)
    return keep, total, online
end

local function ClassName(m)
    local c = CLASS_COLORS[m.class] or NORMAL_FONT_COLOR
    return (ns.NameMark and m.full and ns.NameMark(m.full) or "")
        .. ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, m.name)
end

-- Name mit Rang-Krone; nur Gildenmitglieder, in Communities sagt der Gildenrang nichts aus
local function CrownedName(m)
    local crown = m.guild and ns.RankCrown and ns.RankCrown(m.rankIndex) or ""
    return crown .. ClassName(m)
end

-- Linksklick: Details/Verwaltung · Rechtsklick: Menü (GuildPrideManage.lua)
local function RowClicks(row)
    row:EnableMouse(true)
    row:SetScript("OnMouseUp", function(self, button)
        if not self.data then return end
        local who = self.data.playing or self.data   -- der gezeigte Charakter
        if button == "RightButton" then
            if ns.MemberMenu then ns.MemberMenu(self, who) end
        elseif ns.ShowMemberPanel then
            ns.ShowMemberPanel(who, self)
        end
    end)
end

-- Eine Zeile der großen Liste füllen
function members.FillRow(row, m)
    if not row.gpMenu then
        row.gpMenu = true
        row.mid:ClearAllPoints(); row.mid:SetPoint("LEFT", 244, 0)
        row.mid:SetWidth(264); row.mid:SetJustifyH("LEFT"); row.mid:SetWordWrap(false)
        row.right:SetWidth(144); row.right:SetJustifyH("RIGHT"); row.right:SetWordWrap(false)
        row.lvl = row:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
        row.lvl:SetPoint("LEFT", 200, 0)
        local hl = row:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); Paint(hl, "glow", 0.10)
        RowClicks(row)
        -- Online mit einem Twink: wer der Main ist, zeigt erst die Maus
        row:SetScript("OnEnter", function(self)
            if self.data and self.data.playing then members.PlayingTooltip(self) end
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end
    row.data = m
    local who = m.playing or m   -- Main offline, Twink online: der Twink steht in der Zeile
    local active = m.online or (m.alts and m.groupOnline)
    local alpha = active and 1 or 0.55   -- Offline-Mitglieder gedimmt
    if m.isAlt then
        -- nur ASCII: das Baumzeichen fehlt in der Spielschrift und erschien als Kästchen
        row.left:SetText("    |cff777777-|r " .. CrownedName(who))
    else
        row.left:SetText(CrownedName(who))
    end
    row.left:SetAlpha(alpha); row.mid:SetAlpha(alpha)
    -- Knopf "+3" hinter dem Namen: Twinks auf- und zuklappen
    if not row.gpToggle then
        local t = CreateFrame("Button", nil, row)
        t:SetSize(28, 16)
        t:SetPoint("LEFT", row.left, "RIGHT", 6, 0)
        t.text = t:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
        t.text:SetAllPoints()
        t:SetScript("OnClick", function(self)
            local d = self:GetParent().data
            if not d then return end
            ns.ExpandedAlts[d.full] = not ns.ExpandedAlts[d.full] or nil
            RefreshMembers()
        end)
        t:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(ns.ExpandedAlts[self:GetParent().data.full] and L["Twinks zuklappen"] or L["Twinks zeigen"])
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", GameTooltip_Hide)
        row.gpToggle = t
    end
    local nAlts = m.alts and #m.alts or 0
    row.gpToggle:SetShown(nAlts > 0 and inactiveDays == 0)
    if nAlts > 0 then
        row.gpToggle.text:SetText((expanded[m.full] and "−" or "+") .. nAlts)
    end
    row.lvl:SetText((who.level and who.level > 0) and who.level or "")
    row.lvl:SetAlpha(alpha)
    local mid = who.rank or ""
    if source and who.inGuild then mid = mid .. "  |cff999999(" .. L["Gilde"] .. ")|r" end
    local key = ns.KeyText and who.full and ns.KeyText(who.full)
    if key then mid = mid .. "  " .. key end
    if who.note and who.note ~= "" then mid = mid .. "  |cff888888" .. who.note .. "|r" end
    if m.isAlt and ns.IsNewLink and ns.CanSetAlts and ns.CanSetAlts() and ns.IsNewLink(m.full) then
        mid = mid .. "  |cffffd100" .. L["neu verknüpft"] .. "|r"
    end
    row.mid:SetText(mid)
    row.right:SetText(who.online and ("|cff40ff40●|r " .. (who.zone or "")) or ("|cff777777" .. (who.last or "") .. "|r"))
end

-- Nur die sichtbaren Zeilen zeichnen: Die Zeilen wandern beim Blättern mit, statt dass jedes
-- Mitglied eine eigene bekommt (große Gilden mit allen Offline-Mitgliedern).
-- list: Liste aus CreateList, rowH: Zeilenhöhe, fill(row, mitglied); → Funktion Draw(daten)
function members.Virtual(list, rowH, fill)
    local scroll, data, drawing = list:GetParent(), {}, false
    local function Draw(new)
        if drawing then return end
        drawing = true
        data = new or data
        local h = scroll:GetHeight() or 0
        if h < rowH then h = 480 end   -- Größe noch unbekannt
        list:SetHeight(math.max(1, #data * rowH))
        -- Liste ist kürzer geworden (Suche, Filter): nicht ins Leere blättern
        local pos, last = scroll:GetVerticalScroll() or 0, math.max(0, #data * rowH - h)
        if pos > last then
            pos = last
            if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
            scroll:SetVerticalScroll(last)
        end
        local first, n = math.floor(pos / rowH), 0
        for k = 1, math.ceil(h / rowH) + 1 do
            local m = data[first + k]
            if not m then break end
            local row = list:GetRow(k)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(first + k - 1) * rowH)
            Paint(row.bg, "glow", 0.05)
            row.bg:SetShown((first + k) % 2 == 0)
            fill(row, m)
            n = k
        end
        for k = n + 1, #list.rows do list.rows[k]:Hide() end
        drawing = false
    end
    scroll:HookScript("OnVerticalScroll", function() Draw() end)
    scroll:HookScript("OnSizeChanged", function() Draw() end)
    return Draw
end
members.Draw = members.Virtual(memberList, 24, members.FillRow)

function members:Refresh()
    local function mark(btn, on)
        if btn.gpBg then btn.gpBg:SetTexture(MEDIA .. (on and "nav_active" or "nav")) end
    end
    mark(bOnline, not showOffline); mark(bAll, showOffline)
    inviteBtn:SetText(source and L["In Community einladen"] or L["In Gilde einladen"])
    if ns.ArrangeInvite then ns.ArrangeInvite(inviteBox, inviteBtn, source == nil) end
    -- Inaktive / Beförderungen: nur Gilde, nur wer entfernen oder befördern darf
    local canInactive = not source and ((CanGuildRemove and CanGuildRemove())
        or (CanGuildPromote and CanGuildPromote()) or ns.IsOfficer())
    if not canInactive then inactiveDays, promoteMode = 0, false end
    bInactive:SetShown(canInactive and true or false)
    bInactive:SetText(promoteMode and L["Beförderung fällig"]
        or inactiveDays > 0 and (L["Inaktiv %d+ Tage"]):format(inactiveDays) or L["Inaktive: aus"])
    MarkSort()

    local s = GuildPrideDB.memberSort or {}
    local data, total, online, chars = MemberData({ offline = showOffline, sort = s.key, desc = s.desc,
                                             query = searchBox:GetText(), inactive = inactiveDays,
                                             skip = inactiveDays > 0 and SkippedRanks() or nil,
                                             filter = promoteMode and ns.PromoteTarget or nil })
    if chars then
        countText:SetText((L["%d Spieler online · %d offline (%d Charaktere)"]):format(online, total - online, chars))
    else
        countText:SetText((L["%d online · %d offline"]):format(online, total - online))
    end
    if promoteMode then UpdateAction("promote", data)
    else UpdateAction("kick", canInactive and inactiveDays > 0 and data or nil) end
    members.Draw(data)
end

-- Kompakte Liste: Name und Level, Rest im Tooltip
local function RosterTooltip(row)
    local main = row.data
    if not main then return end
    local m = main.playing or main
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:AddLine(ClassName(m))
    if main.playing then GameTooltip:AddLine((L["Main: %s (%d)"]):format(main.name, main.level or 0), 0.94, 0.78, 0.55) end
    if m.level and m.level > 0 then GameTooltip:AddLine(("Lvl %d"):format(m.level), 1, 1, 1) end
    if m.rank and m.rank ~= "" then GameTooltip:AddLine((L["Rang: %s"]):format(m.rank), 0.8, 0.8, 0.8) end
    -- Blizzards Tooltip-Schrift kennt "●" nicht (Kästchen) -> Online-Symbol als Grafik
    if m.online then GameTooltip:AddLine("|TInterface\\FriendsFrame\\StatusIcon-Online:12:12|t " .. (m.zone or ""), 1, 1, 1)
    else GameTooltip:AddLine(m.last or L["offline"], 0.5, 0.5, 0.5) end
    if m.note and m.note ~= "" then GameTooltip:AddLine(m.note, 0.6, 0.6, 0.6, true) end
    if ns.KeyTooltip and m.full then ns.KeyTooltip(GameTooltip, m.full) end
    local since = m.guild and ns.HistoryLine and ns.HistoryLine(m.full)
    if since then GameTooltip:AddLine(since, 0.6, 0.6, 0.6) end
    ns.AddAltLines(GameTooltip, main)
    GameTooltip:Show()
end
members.PlayingTooltip = RosterTooltip

do
-- Text in ein Feld setzen; ist er zu breit, wird er hinten gekürzt (mit „.“), nie mitten im Zeichen
local function FitZone(fs, text, room)
    fs:SetText(text)
    local s = text
    while s ~= "" and fs:GetStringWidth() > room do
        s = s:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
        fs:SetText(s ~= "" and (s .. ".") or "")
    end
end
ns.FitZone = FitZone

roster.Draw = members.Virtual(rosterList, 20, function(row, m)
    if not row.gpMenu then
        row.gpMenu = true
        row.mid:Hide()
        row.right:SetWordWrap(false)
        row.left:SetWordWrap(false)
        RowClicks(row)
        row:SetScript("OnEnter", RosterTooltip)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end
    row.data = m
    local active = m.online or (m.alts and m.groupOnline)
    local who = m.playing or m
    row.left:SetText((active and "|cff40ff40●|r " or "|cff555555●|r ") .. CrownedName(who)
        .. ((m.alts and #m.alts > 0) and (" |cff999999+" .. #m.alts .. "|r") or ""))
    row.left:SetAlpha(active and 1 or 0.55)
    -- Online: die Zone rechts, gekürzt wenn der Name Platz braucht (der Name bleibt ganz);
    -- offline: die Stufe. Geschützte Zonen nicht anzeigen.
    local zone = who.zone
    if who.online and not ns.IsSecret(zone) and zone and zone ~= "" then
        FitZone(row.right, zone, row:GetWidth() - row.left:GetStringWidth() - 24)
    else
        row.right:SetText((who.level and who.level > 0) and who.level or "")
    end
end)
end

function roster:Refresh()
    rosterOffline:SetChecked(showOffline)
    UpdateRosterInvite()
    local data, total, online = MemberData({ offline = showOffline, noExpand = true })
    rosterCount:SetText((L["%d online · %d offline"]):format(online, total - online))
    roster.Draw(data)
end

-- Style gewechselt: Kronen in der neuen Farbe zeigen
ns.OnThemeChanged(RefreshMembers)

-- Community-Mitglieder ändern sich -> Liste neu zeichnen (gebündelt)
if HAS_CLUB then
    local pending
    local cf = CreateFrame("Frame")
    for _, e in ipairs({ "CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED", "CLUB_MEMBER_UPDATED",
                         "CLUB_MEMBER_PRESENCE_UPDATED", "CLUB_REMOVED" }) do
        pcall(cf.RegisterEvent, cf, e)
    end
    cf:SetScript("OnEvent", function(_, _, clubId)
        if not (source and community:IsVisible()) or pending then return end
        if clubId and clubId ~= source.id then return end
        pending = C_Timer.NewTimer(0.5, function() pending = nil; RefreshMembers() end)
    end)
    community:HookScript("OnHide", function()
        if C_Club.ClearClubPresenceSubscription then pcall(C_Club.ClearClubPresenceSubscription) end
    end)
    community:HookScript("OnShow", function()
        if source and C_Club.SetClubPresenceSubscription then pcall(C_Club.SetClubPresenceSubscription, source.id) end
    end)
end

---------------------------------------------------------------------
-- Öffnen / Aktualisieren
---------------------------------------------------------------------
-- Offener Reiter (Schlüssel) für den Fehlerbericht
function ns.CurrentTabKey() local t = tabs[frame.selected or 0]; return t and t.key or nil end
function ns.RefreshUI()
    if not frame:IsShown() then return end
    UpdateHeader()
    local page = pages[frame.selected or 1]
    if page and page.Refresh then page:Refresh() end
end

-- Öffnen und Schließen geht auch im Kampf: Die sicheren Knöpfe (Einladen,
-- Befördern …) hängen dann außerhalb des Fensters (siehe "parking") und
-- holen Änderungen nach dem Kampf nach. Sie sind im Kampf so lange ausgeblendet.
do   -- eigener Block: Lua erlaubt nur 200 lokale Variablen je Datei-Ebene
local hinted = false
function ns.ToggleUI()
    if frame:IsShown() then
        frame:Hide()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
    else
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        LayoutTabs()
        -- Gewählter Startreiter bei jedem Öffnen, sonst der zuletzt offene
        local cur = tabs[frame.selected or 0]
        if (GuildPrideDB and GuildPrideDB.startTab) or not cur or TabHidden(cur) then
            frame.selected = StartTabId()
        end
        frame:Show()   -- OnShow-Haken (z. B. geänderte Gildeninfo) darf das noch ändern
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        UpdateHeader()
        SelectTab(frame.selected or 1)
        if InCombatLockdown() and not hinted then
            hinted = true
            ns.Print(L["Im Kampf: Knöpfe wie Einladen oder Befördern erscheinen erst nach dem Kampf."])
        end
    end
end
end

---------------------------------------------------------------------
-- Blizzard-Gildenfenster ersetzen
---------------------------------------------------------------------
do   -- eigener Block: Lua erlaubt nur 200 lokale Variablen je Datei-Ebene
local bypass = false
local blockUntil = 0   -- Blizzard-Fenster bis zu diesem Zeitpunkt sofort wieder schließen

-- Blizzard-Gildenfenster je nach Client: Communities (Retail, MoP),
-- GuildFrame (Cata/Wrath) oder der Gilden-Reiter im Freundesfenster (Era, Anniversary)
local function HideBlizzardGuild()
    -- Im Kampf kein HideUIPanel: das läuft über den geschützten Fenster-Manager
    local hide = InCombatLockdown() and function(f) f:Hide() end or HideUIPanel
    local hidden = false
    for _, f in ipairs({ CommunitiesFrame, GuildFrame }) do
        if f and f:IsShown() then hide(f); hidden = true end
    end
    -- Freundesfenster nur, wenn ToggleGuildFrame kein eigenes Gildenfenster geöffnet hat
    if not hidden and FriendsFrame and FriendsFrame:IsShown() then hide(FriendsFrame) end
end

-- true = Blizzards Fenster ist jetzt zu sehen
function ns.OpenBlizzardGuild()
    blockUntil = 0
    -- Forever: Blizzards Fenster ist meist schon offen (geparkt): nur zurückholen,
    -- nie per Addon öffnen. Sonst gilt es als „verseucht“ und Rang, Notizen und
    -- Einladen sind dort gesperrt (siehe GuildPrideInvite.lua)
    if ns.UnparkBlizzardGuild then
        if CommunitiesFrame and CommunitiesFrame:IsShown() then
            frame:Hide()
            ns.UnparkBlizzardGuild()
            return true
        end
        ns.Print(L["Bitte Blizzards Gildenfenster mit J oder dem Gildenknopf öffnen."])
        return false
    end
    frame:Hide()
    bypass = true
    if ToggleGuildFrame then ToggleGuildFrame() end
    bypass = false
end

-- Öffnet sich das Blizzard-Fenster verzögert oder ein zweites Mal (Laden bei Bedarf,
-- Fenster-Manager), schließen wir es beim Anzeigen gleich wieder.
local hookedShow = {}
local function HookBlizzardShow()
    for _, f in ipairs({ CommunitiesFrame, GuildFrame }) do
        if f and not hookedShow[f] then
            hookedShow[f] = true
            f:HookScript("OnShow", function(self)
                if GetTime() < blockUntil then C_Timer.After(0, HideBlizzardGuild) end
            end)
        end
    end
end
HookBlizzardShow()
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", HookBlizzardShow)

-- Wir überschreiben ToggleGuildFrame NICHT (würde Taint verursachen),
-- sondern schließen das Blizzard-Fenster direkt nach dem Öffnen wieder.
-- Gilt auch im Kampf: unser Fenster ist dann weiter bedienbar (Chat lesen und schreiben).
if ToggleGuildFrame then
    hooksecurefunc("ToggleGuildFrame", function()
        -- Vorbereitungsklick (GuildPrideInvite.lua): Blizzards Fenster verstecken, unseres bleibt
        if ns.InvitePriming and ns.InvitePriming() then ns.ParkBlizzardGuild(); return end
        if bypass or not GuildPrideDB or not GuildPrideDB.replaceGuildFrame or not IsInGuild() then
            -- Blizzards Fenster soll sichtbar sein: war es in dieser Sitzung schon einmal
            -- geparkt, bliebe es sonst unsichtbar (Einstellung „Blizzards Gildenfenster“)
            if ns.UnparkBlizzardGuild then ns.UnparkBlizzardGuild() end
            -- Immer nur ein Gildenfenster: ist unseres noch offen (z. B. Haken gerade in den
            -- Einstellungen entfernt), geht es zu, sobald J Blizzards Fenster zeigt
            if not bypass and frame:IsShown() then frame:Hide() end
            return
        end
        if ns.ParkBlizzardGuild then
            -- Forever: Blizzards Fenster nie per Addon schließen, nur unsichtbar parken
            -- (sonst blockiert Forever die Gildeneinladung, siehe GuildPrideInvite.lua)
            ns.ParkBlizzardGuild()
        else
            blockUntil = GetTime() + 0.5
            HookBlizzardShow()
            HideBlizzardGuild()
            C_Timer.After(0, HideBlizzardGuild)
        end
        ns.ToggleUI()
    end)
end
end

-- Für andere Module freigeben
-- Teile des Fensters (Aufbau: GuildPrideLayout.lua)
ns.UIParts = { frame = frame, bg = bg, side = side, header = header, crestGlow = crestGlow,
    factionLogo = factionLogo, versionText = versionText, title = title, subtitle = subtitle,
    pageTitle = pageTitle, close = close, head = head, content = content, tabs = tabs,
    LayoutTabs = LayoutTabs, MarkTabs = MarkTabs }
ns.AddTab = AddTab
ns.MenuEntry = MenuEntry   -- für GuildPrideSettingsUI.lua
ns.SelectTab = SelectTab
ns.CreateList = CreateList
ns.GuildFrame = frame
ns.MEDIA = MEDIA
