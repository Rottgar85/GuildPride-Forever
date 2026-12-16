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
