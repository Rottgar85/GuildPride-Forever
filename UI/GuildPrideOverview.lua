-- GuildPride: Seite „Übersicht“ – drei Kacheln oben, darunter Karten in zwei Spalten
--   links:  Heute · Nächste Events · Nachricht des Tages (mit Schwarzem Brett) · Diese Woche
--   rechts: Offene Bewerbungen (Offiziere) · Hinweise · Gruppensuche · Letzte Meilensteine
-- Nur Anzeige vorhandener Daten, nichts wird gesendet. Was die Kacheln zeigen und wohin ein Klick
-- führt, bestimmt UI/GuildPrideDashboard.lua. Die Seite selbst legt GuildPrideUI.lua an.
local ADDON, ns = ...
local L = ns.L
local O = {}
ns.Overview = O

local DAY = 86400

---------------------------------------------------------------------
-- Inhalte (ohne Fenster prüfbar)
---------------------------------------------------------------------
O.STATE = { yes = { L["Zugesagt"], "good" }, maybe = { L["Vielleicht"], "gold" }, no = { L["Abgesagt"], "bad" } }

-- Die nächsten n Events: { title, when, yes (Zusagen), text/state (eigene Antwort für Kit.Pill) }
function O.EventRows(now, n)
    local list, out, me = {}, {}, ns.Me()
    for _, e in pairs(ns.GuildTable("events")) do
        if type(e) == "table" and type(e.title) == "string" and not e.deleted and type(e.t) == "number" and e.t > now then
            list[#list + 1] = e
        end
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    for i = 1, math.min(n, #list) do
        local e, yes = list[i], 0
        local signups = type(e.signups) == "table" and e.signups or {}
        for _, s in pairs(signups) do if type(s) == "table" and s.s == "yes" then yes = yes + 1 end end
        local mine = type(signups[me]) == "table" and O.STATE[signups[me].s]
        out[i] = { title = e.title, when = ns.FormatDate(e.t, "short"), yes = yes, text = mine and mine[1] or L["noch offen"], state = mine and mine[2] or "gold" }
    end
    return out, #list
end

-- Neue Bewerbungen, neueste zuerst; zweiter Wert: wie viele insgesamt
function O.AppRows(n)
    local list, out = {}, {}
    for _, a in pairs(ns.GuildTable("apps")) do
        if type(a) == "table" and a.status == "new" and type(a.name) == "string" then list[#list + 1] = a end
    end
    table.sort(list, function(a, b) return (tonumber(a.t) or 0) > (tonumber(b.t) or 0) end)
    for i = 1, math.min(n, #list) do out[i] = list[i] end
    return out, #list
end

-- Menüeinträge mit Hinweis, z. B. ungelesene Nachrichten „(3)“. Bewerbungen haben eine eigene Karte.
function O.NoticeRows(items, hidden)
    local out = {}
    for _, it in ipairs(items) do
        if it.badge and it.key ~= "apps" and it.key ~= "80" and not hidden(it) then out[#out + 1] = it end
    end
    return out
end

-- dieselben als Zeilen für eine Karte
function O.Notices()
    local rows = {}
    for i, it in ipairs(O.NoticeRows(ns.Nav.items, ns.TabHidden)) do
        rows[i] = { text = it.label .. "  |cffff8c40" .. it.badge .. "|r", click = function() it:GetScript("OnClick")(it) end }
    end
    return rows
end

local page = ns.OverviewPage
if not page then return end

---------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------
local Kit, GAP = ns.Kit, ns.Space.gap
local WIDTH, LEFT_W, RIGHT_W, TILE_H = 666, 404, 250, 64

local scroll = ns.NewScroll(page)
scroll:SetPoint("TOPLEFT", 0, 0)
scroll:SetPoint("BOTTOMRIGHT", -22, 0)
local child = CreateFrame("Frame", nil, scroll)
child:SetSize(WIDTH, 10)
scroll:SetScrollChild(child)

-- Knöpfe rechts neben dem Seitentitel (über dem Inhalt)
local bAway = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
bAway:SetSize(176, 24); bAway:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 38); bAway:SetText(L["Abwesenheit melden …"])
bAway:SetScript("OnClick", function() if ns.Absence then ns.Absence.ToggleMine() end end)
local bPlan = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
bPlan:SetSize(176, 24); bPlan:SetPoint("RIGHT", bAway, "LEFT", -8, 0); bPlan:SetText(L["Was mache ich heute?"])
bPlan:SetScript("OnClick", function() if ns.Planner then ns.Planner.Toggle() end end)

-- Kacheln (tile.value, tile.label)
local tiles = {}
for i = 1, 3 do
    local w = (WIDTH - 2 * GAP) / 3
    local f = Kit.Card(child)
    f:SetSize(w, TILE_H)
    f:SetPoint("TOPLEFT", (i - 1) * (w + GAP), 0)
    local edge = f:CreateTexture(nil, "ARTWORK"); edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT"); edge:SetWidth(3)
    ns.Paint(edge, "accent")
    f.value = f:CreateFontString(nil, "OVERLAY", "GPFont_Huge")
    f.value:SetPoint("TOPLEFT", 14, -9)
    ns.Paint(f.value, "button")
    f.label = f:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    f.label:SetPoint("BOTTOMLEFT", 14, 10)
    f.label:SetWidth(w - 24); f.label:SetJustifyH("LEFT"); f.label:SetWordWrap(false)   -- lange Eventnamen nicht über die Kachel hinaus
    tiles[i] = f
end
page.tiles = tiles

local grid = ns.CardColumns(child, { { x = 0, w = LEFT_W }, { x = LEFT_W + GAP, w = RIGHT_W } }, TILE_H + GAP)
local function Card(...) return grid:Card(...) end
local function SetText(c, text) c:SetBody(text) end
local function SetRows(c, list, emptyText) c:SetRows(list, emptyText) end

local function Open(key) return function() if ns.Dashboard then ns.Dashboard.Open(key) end end end
local function Apps() ns.ToggleApps() end

local cToday  = Card(1, L["Heute"])
local cMine   = Card(1, L["Mein Fortschritt"], { L["Planung"], Open("47") })   -- Planungs-Module (ns.Widgets)
local cEvents = Card(1, L["Nächste Events"], { L["Alle Events"], Open("30") })
local cMotd   = Card(1, L["Nachricht des Tages"])
local cWeek   = Card(1, L["Diese Woche"])
local cApps   = Card(2, L["Offene Bewerbungen"], { L["Ansehen"], Apps })
local cNotice = Card(2, L["Hinweise"])
local cGroup  = Card(2, L["Gruppensuche"], { L["Ansehen"], Open("40") })
local cRecent = Card(2, L["Letzte Meilensteine"], { L["Alle"], Open("60") })

---------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------
-- Wochenrückblick aus dem Verlauf (seit dem letzten Wochenreset)
local WEEK_KINDS = {
    { kinds = { LEVEL = true }, label = L["Level-Aufstiege"] },
    { kinds = { BOSS = true },  label = L["Raid-Siege"] },
    { kinds = { MPLUS = true }, label = L["M+-Bestwerte"], retail = true },
    { kinds = { ACH = true },   label = L["Erfolge"] },
    { kinds = { MOUNT = true }, label = L["Reittiere"] },
    { kinds = { JOIN = true },  label = L["Neue Mitglieder"] },
    { kinds = { LEAVE = true, KICK = true }, label = L["Abgänge"] },
}
local function WeekSummary()
    local since, counts, byWho = ns.WeekStart(), {}, {}
    for _, e in ipairs(ns.GuildLog()) do
        if (e.t or 0) >= since then
            for i, w in ipairs(WEEK_KINDS) do
                if w.kinds[e.kind] then counts[i] = (counts[i] or 0) + 1 end
            end
            if e.kind ~= "JOIN" and e.kind ~= "LEAVE" and e.kind ~= "KICK" and e.who then
                byWho[e.who] = (byWho[e.who] or 0) + 1
            end
        end
    end
    local parts = {}
    for i, w in ipairs(WEEK_KINDS) do
        if not w.retail or ns.IS_RETAIL then
            parts[#parts + 1] = ("%s |cffffd18c%d|r"):format(w.label, counts[i] or 0)
        end
    end
    local text = table.concat(parts, "  ·  ")
    local best, n = nil, 0
    for who, c in pairs(byWho) do if c > n then best, n = who, c end end
    if best then text = text .. "\n" .. (L["Fleißigstes Mitglied: |cfff0c88c%s|r (%d Meilensteine)"]):format(best, n) end
    return text
end

function O.WeekText()
    local text = WeekSummary()
    -- Gilde unterwegs: wer gerade in welchem Dungeon oder Raid ist (GuildPrideInstances.lua)
    local ok, road = pcall(function() return ns.Instances and ns.Instances.GuildInInstances and ns.Instances.GuildInInstances() or {} end)
    if ok and #road > 0 then
        local parts = {}
        for i, g in ipairs(road) do
            if i > 4 then break end
            parts[#parts + 1] = ("|cff66ccff%s|r (%s)"):format(g.inst.name, #g.names <= 3 and table.concat(g.names, ", ") or tostring(#g.names))
        end
        text = text .. "\n" .. L["Gilde unterwegs: "] .. table.concat(parts, "  ·  ")
    end
    local jubilee = ns.Jubilee and ns.Jubilee.Text()
    return text .. (jubilee and ("\n" .. jubilee) or "")
end

-- Nachricht des Tages, Schwarzes Brett und für Offiziere, wer heute abgemeldet ist
local function MotdText()
    local text = ns.GuildMOTD()
    text = text ~= "" and text or L["|cff888888Keine Nachricht gesetzt.|r"]
    local board = ns.BoardText and ns.BoardText()
    if board then text = text .. "\n\n" .. board end
    if ns.Absence and ns.IsOfficer() then
        local away = ns.Absence.AwayToday()
        if #away > 0 then
            text = text .. "\n\n" .. (L["|cffffd100Heute abwesend:|r %s"]):format(table.concat(away, ", "))
        end
    end
    return text
end

local function TodayText()
    local lines = ns.Today and ns.Today.Lines({ events = true }) or {}   -- Events haben eine eigene Karte
    if #lines == 0 then return "|cff888888" .. L["Heute steht nichts an."] .. "|r" end
    while #lines > 8 do table.remove(lines) end
    return table.concat(lines, "\n")
end

local function RecentText()
    local lines, log = {}, ns.GuildLog()
    for i = 1, math.min(5, #log) do
        local e = log[i]
        local icon = (e.kind == "LEVEL" and ns.BadgeFor) and ("|T%s:18|t"):format(ns.BadgeFor(e.kind, e.value)) or "|cffff8c40•|r"
        lines[#lines + 1] = ("%s |cfff0c88c%s|r %s  |cff777777%s|r"):format(icon, e.who, ns.LogText(e), ns.FormatDay(e.t))
    end
    return #lines > 0 and table.concat(lines, "\n") or L["|cff888888Noch keine Meilensteine.|r"]
end

---------------------------------------------------------------------
-- Aktualisieren
---------------------------------------------------------------------
function page:Refresh()
    local now = GetServerTime()
    if ns.RollEvents then ns.RollEvents() end   -- wöchentliche Events auf den nächsten Termin

    -- Kacheln (das Dashboard überschreibt sie, wenn es eingeschaltet ist)
    local total, online = GetNumGuildMembers()
    tiles[1].value:SetText(("%d / %d"):format(online or 0, total or 0))
    tiles[1].label:SetText(L["MITGLIEDER ONLINE"])
    local events, nEvents = O.EventRows(now, 3)
    tiles[2].value:SetText(events[1] and events[1].when or "–")
    tiles[2].label:SetText(events[1] and (L["NÄCHSTES EVENT: "] .. events[1].title:upper()) or L["NÄCHSTES EVENT"])
    local week, cutoff = 0, ns.WeekStart()
    for _, e in ipairs(ns.GuildLog()) do if (e.t or 0) >= cutoff then week = week + 1 end end
    tiles[3].value:SetText(week)
    tiles[3].label:SetText(L["MEILENSTEINE DIESE WOCHE"])
    bPlan:SetShown(ns.Planner ~= nil and ns.Planner.Wanted())

    SetText(cToday, TodayText())
    local mine = ns.Widgets and ns.Widgets.Rows(now) or {}
    cMine:SetShown(#mine > 0)
    if #mine > 0 then SetRows(cMine, mine, "") end
    local rows = {}
    for i, e in ipairs(events) do
        rows[i] = { text = e.title, sub = (L["%s · %d Zusagen"]):format(e.when, e.yes), pill = { e.text, e.state }, click = Open("30") }
    end
    if nEvents > #events then cEvents.title:SetText(L["Nächste Events"] .. " |cff92969d(" .. nEvents .. ")|r")
    else cEvents.title:SetText(L["Nächste Events"]) end
    SetRows(cEvents, rows, L["Kein Event geplant"])
    SetText(cMotd, MotdText())
    SetText(cWeek, O.WeekText())

    -- Bewerbungen sehen nur Offiziere (dieselbe Prüfung wie das Fenster selbst)
    local apps, nApps = {}, 0
    if CanEditMOTD and CanEditMOTD() then apps, nApps = O.AppRows(3) end
    cApps:SetShown(#apps > 0)
    if #apps > 0 then
        rows = {}
        for i, a in ipairs(apps) do
            rows[i] = { text = (ns.NameMark and ns.NameMark(a.name) or "") .. Ambiguate(a.name, "none"), sub = date("%d.%m. %H:%M", tonumber(a.t) or 0), click = Apps }
        end
        cApps.title:SetText(L["Offene Bewerbungen"] .. (nApps > #apps and (" (" .. nApps .. ")") or ""))
        SetRows(cApps, rows, "")
    end

    rows = O.Notices()
    cNotice:SetShown(#rows > 0)
    if #rows > 0 then SetRows(cNotice, rows, "") end

    rows = {}
    for i, e in ipairs(ns.GroupSearch and ns.GroupSearch() or {}) do
        if i > 3 then break end
        local c = RAID_CLASS_COLORS[e.class]
        rows[i] = { text = ("|cff%s%s|r"):format(c and c.colorStr and c.colorStr:sub(3) or "f0c88c", Ambiguate(e.name, "guild")), sub = e.text, click = Open("40") }
    end
    SetRows(cGroup, rows, L["Gerade sucht niemand aus der Gilde."])
    SetText(cRecent, RecentText())
    grid:Layout()
end
