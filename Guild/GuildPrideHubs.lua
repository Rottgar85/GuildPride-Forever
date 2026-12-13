-- GuildPride: Sammelseiten in der Navigation
--   22 Mitteilungen  Nachricht des Tages, Schwarzes Brett, Hinweise
--   46 Raids         alle Raid-Fenster auf einen Blick
--   84 Statistiken   Woche der Gilde, Auswertungen
-- Nur Wegweiser: Jede Kachel öffnet ein Fenster oder eine Seite, die es schon gibt; wer sie nicht
-- sehen darf (Offiziere, Menü anpassen), bekommt auch die Kachel nicht.
-- Muss nach GuildPrideTools.lua geladen sein (ns.TOOLS, ns.ToolTile).
local ADDON, ns = ...
local L = ns.L
if not (ns.AddTab and ns.ToolTile) then return end

local WIDTH = 662

local function Open(key) return function() if ns.Dashboard then ns.Dashboard.Open(key) end end end
local function TabOK(key)
    return function()
        local tab = ns.Nav.ByKey(key)
        return tab ~= nil and not ns.TabHidden(tab)
    end
end

local function ScrollPage(page)
    local scroll = ns.NewScroll(page)
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(WIDTH, 10)
    scroll:SetScrollChild(child)
    return child
end

-- Kacheln zweispaltig; list = Werkzeuge wie in ns.TOOLS, dazu ok = function() → zeigen?
local GAP = 6
local W, H = (WIDTH - GAP) / 2, 52
local function TileGrid(parent, list)
    for _, t in ipairs(list) do
        t.tile = ns.ToolTile(parent, t, W, H)
        t.tile:SetScript("OnClick", function() t.open() end)
    end
    -- → Höhe der sichtbaren Kacheln
    return function(top)
        local n, officer = 0, CanEditMOTD and CanEditMOTD() and true or false
        for _, t in ipairs(list) do
            local on = (not t.officer or officer) and (not t.ok or t.ok()) and true or false
            t.tile:SetShown(on)
            if on then
                t.tile:ClearAllPoints()
                t.tile:SetPoint("TOPLEFT", (n % 2) * (W + GAP), -top - math.floor(n / 2) * (H + GAP))
                n = n + 1
            end
        end
        return math.ceil(n / 2) * (H + GAP)
    end
end

-- Ein Werkzeug aus „Alle Werkzeuge“ (eigene Kopie: die Kachel dort bleibt)
local function Tool(key)
    for _, t in ipairs(ns.TOOLS) do
        if t.key == key then return { icon = t.icon, label = t.label, text = t.text, open = t.open, officer = t.officer } end
    end
    error("Werkzeug fehlt: " .. key)
end

---------------------------------------------------------------------
-- Mitteilungen
---------------------------------------------------------------------
do
    local page = ns.AddTab(L["Mitteilungen"], 22)
    local grid = ns.CardColumns(ScrollPage(page), { { x = 0, w = WIDTH } }, 0)
    local cMotd = grid:Card(1, L["Nachricht des Tages"])
    local cBoard = grid:Card(1, L["Schwarzes Brett"], { L["Aushang schreiben"], Open("80") })
    local cNotice = grid:Card(1, L["Hinweise"])
    function page:Refresh()
        local text = ns.GuildMOTD()
        cMotd:SetBody(text ~= "" and text or L["|cff888888Keine Nachricht gesetzt.|r"])
        local b = ns.Board and ns.Board.Current()
        cBoard:SetBody(b and ("%s\n|cff92969d%s|r"):format(b.text,
                (L["von %s · %s"]):format(Ambiguate(b.author or "?", "guild"), ns.FormatDate(b.t or 0, "long")))
            or ("|cff888888" .. L["Am Schwarzen Brett hängt gerade nichts."] .. "|r"))
        cBoard.more:SetShown(TabOK("80")())
        cNotice:SetRows(ns.Overview.Notices(), L["Keine neuen Hinweise."])
        grid:Layout()
    end
    ns.HubMessages = page
end

---------------------------------------------------------------------
-- Raids
---------------------------------------------------------------------
do
    local page = ns.AddTab(L["Raids"], 46)
    local place = TileGrid(page, {
        Tool("inv_potion_54"), Tool("inv_misc_book_08"), Tool("inv_misc_bag_10"), Tool("inv_crate_02"),
        Tool("inv_misc_pocketwatch_01"), Tool("inv_misc_spyglass_02"),
        { icon = "INV_Misc_Note_02", label = L["Wünsche"], text = L["Wer sich welche Beute wünscht."], open = Open("45"), ok = TabOK("45") },
        { icon = "INV_Misc_Coin_02", label = L["DKP"], text = L["Punkte, Vergabe und Protokoll."], open = function() ns.DKP.Toggle() end, ok = TabOK("dkp") },
    })
    function page:Refresh() place(0) end
    ns.HubRaids = page
end

---------------------------------------------------------------------
-- Statistiken
---------------------------------------------------------------------
do
    local page = ns.AddTab(L["Statistiken"], 84)
    local child = ScrollPage(page)
    local grid = ns.CardColumns(child, { { x = 0, w = WIDTH } }, 0)
    local cWeek = grid:Card(1, L["Diese Woche"])
    local review = ns.Review
    local place = TileGrid(child, {
        Tool("inv_misc_note_01"),
        { icon = "INV_Misc_Book_09", label = L["Jahresrückblick"], text = L["Das Jahr der Gilde in Zahlen."], open = function() review.Open() end,
          ok = function() return review and review.Wanted() end },
        { icon = "INV_Misc_PocketWatch_02", label = L["Aktivität"], text = L["Wer ist da, wer fehlt lange, wer meldet sich an?"], open = Open("85"), ok = TabOK("85") },
        { icon = "INV_Misc_Ribbon_01", label = L["Meilensteine"], text = L["Was die Gilde zuletzt geschafft hat."], open = Open("60"), ok = TabOK("60") },
        { icon = "Ability_Hunter_SniperShot", label = L["Ziele"], text = L["Worauf die Gilde gerade hinarbeitet."], open = Open("65"), ok = TabOK("65") },
    })
    function page:Refresh()
        cWeek:SetBody(ns.Overview.WeekText())
        grid:Layout()
        local top = cWeek:GetHeight() + ns.Space.gap
        child:SetHeight(top + place(top))
    end
    ns.HubStats = page
end

---------------------------------------------------------------------
-- Planung: Fortschritt und die Planungs-Werkzeuge (Instanz-IDs, Abklingzeiten, Sets, Termine, Logistik,
-- Farmrouten, Sammelziele, Loot-Analyse). Jede Kachel nur, wenn das Werkzeug eingeschaltet ist.
---------------------------------------------------------------------
do
    local page = ns.AddTab(L["Planung"], 47)
    local child = ScrollPage(page)
    local grid = ns.CardColumns(child, { { x = 0, w = WIDTH } }, 0)
    local cMine = grid:Card(1, L["Mein Fortschritt"])
    local function M(name) return ns[name] end
    local function Wanted(name) return function() local m = M(name); return m ~= nil and (not m.Wanted or m.Wanted()) end end
    local place = TileGrid(child, {
        { icon = "INV_Misc_Spyglass_02", label = L["Intelligence"], text = L["Empfehlungen mit Begründung aus allen Modulen."],
          open = function() ns.Intel.OpenPage() end, ok = function() return ns.Intel ~= nil and ns.Intel.OpenPage ~= nil and ns.Intel.Wanted() end },
        { icon = "INV_Misc_PocketWatch_02", label = L["Tagesplaner"], text = L["Was heute ansteht, über alle Charaktere."],
          open = function() ns.Planner.Toggle(true) end, ok = Wanted("Planner") },
        { icon = "INV_Misc_Map_01", label = L["Levelroute"], text = L["Dein Weg durch die Quests – die nächste zuerst."],
          open = function() ns.RouteUI.Open(true) end, ok = function() return ns.RouteUI ~= nil and ns.LevelRoute ~= nil and ns.LevelRoute.Wanted() end },
        { icon = "INV_Misc_Key_03", label = L["Instanz-IDs"], text = L["Raid-Sperren aller Charaktere und Resets."],
          open = function() ns.Lockouts.Open(true) end, ok = Wanted("Lockouts") },
        { icon = "Trade_Alchemy", label = L["Abklingzeiten"], text = L["Transmutieren, Mondstoff & Co. aller Charaktere."],
          open = function() ns.CraftCooldowns.Open(true) end, ok = Wanted("CraftCooldowns") },
        { icon = "INV_Shield_06", label = L["Ausrüstungssets"], text = L["Sets je Rolle, fehlende Teile, Wunschliste."],
          open = function() ns.Loadouts.Open(true) end, ok = Wanted("Loadouts") },
        { icon = "INV_Misc_Bag_10", label = L["Twink-Logistik"], text = L["Wer schickt wem welches Material."],
          open = function() ns.Logistics.Open(true) end, ok = Wanted("Logistics") },
        { icon = "Trade_Mining", label = L["Farmrouten"], text = L["Rundwege aus deinen Sammelpunkten."],
          open = function() ns.FarmRoute.Open(true) end, ok = Wanted("FarmRoute") },
        { icon = "Ability_Hunter_BeastTaming", label = L["Sammelziele"], text = L["Reittiere, Haustiere, Ruf und eigene Ziele."],
          open = function() ns.Collections.Open(true) end, ok = Wanted("Collections") },
        { icon = "INV_Misc_Book_09", label = L["Charakter-Zentrale"], text = L["Alle deine Charaktere nebeneinander."],
          open = function() ns.Intel.OpenCenter(true) end, ok = function() return ns.Intel ~= nil and ns.Intel.OpenCenter ~= nil end },
        { icon = "Ability_Marksmanship", label = L["Talentplaner"], text = L["Builds planen, im Talentfenster markieren."],
          open = function() ns.TalentPlan.OpenPlanner(true) end, ok = function() return ns.TalentPlan ~= nil and ns.TalentPlan.OpenPlanner ~= nil end },
        { icon = "INV_Misc_Trophy_03", label = L["Ruhmeshalle"], text = L["Erstkills, Meilensteine und Treueste – der Jahresrückblick."],
          open = function() ns.Review.Open() end, ok = Wanted("Review") },
        { icon = "INV_Misc_Note_06", label = L["Aufgabenbrett"], text = L["Aufgaben der Gilde übernehmen und fertig melden."],
          open = function() ns.Tasks.Open(true) end, ok = Wanted("Tasks") },
        { icon = "INV_Misc_Coin_17", label = L["Handelsbuch"], text = L["Verkäufe, Käufe und eigene Buchungen."],
          open = function() ns.TradeBook.Open(true) end, ok = Wanted("TradeBook") },
        { icon = "INV_Misc_Note_01", label = L["Terminvorschläge"], text = L["Wann die meisten Zeit haben."], officer = true,
          open = function() ns.EventPlan.Open(true) end, ok = Wanted("EventPlan") },
        { icon = "INV_Misc_Coin_02", label = L["Loot-Analyse"], text = L["Wer hat was bekommen – Hinweise, kein Urteil."], officer = true,
          open = function() ns.LootStats.Open(true) end, ok = Wanted("LootStats") },
    })
    function page:Refresh()
        local rows = ns.Widgets and ns.Widgets.Rows(GetServerTime()) or {}
        cMine:SetRows(rows, L["Gerade nichts offen. Was hier erscheint, stellst du in den Einstellungen › Planung ein."])
        grid:Layout()
        local top = cMine:GetHeight() + ns.Space.gap
        child:SetHeight(top + place(top))
    end
    ns.HubPlan = page
end
