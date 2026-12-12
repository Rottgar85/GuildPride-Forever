-- GuildPride: gemeinsamer Unterbau der Planungs-Module (Instanz-IDs, Berufs-Abklingzeiten, Ausrüstungssets,
-- Terminplanung, Materiallogistik, Farmrouten, Sammlungen, Loot-Analyse)
--   ns.Store(key, version, migrate)  versionierte Tabelle in GuildPrideDB; migrate(t) räumt auf und ergänzt,
--                                    läuft einmal je Sitzung und darf beliebig oft laufen (nichts doppelt)
--   ns.Widgets                       Zeilen der Karte „Mein Fortschritt“ auf der Übersicht (ein-/ausblendbar)
--   ns.PLANNER_EXTRA                 weitere Quellen des Tagesplaners (Comfort/GuildPridePlanner.lua)
--   ns.Countdown(sek)                „2 T. 5 Std.“, „3 Std. 10 Min.“, „12 Min.“
-- Nichts läuft von selbst: alles wird erst gerechnet, wenn eine Seite, ein Fenster oder der Planer es braucht.
local ADDON, ns = ...
local L = ns.L

---------------------------------------------------------------------
-- Versionierte Tabellen
---------------------------------------------------------------------
local checked = {}   -- [key] = true: in dieser Sitzung schon geprüft
function ns.Store(key, version, migrate)
    if type(GuildPrideDB) ~= "table" then return { v = version } end   -- vor dem Laden: Wegwerf-Tabelle
    local t = GuildPrideDB[key]
    if type(t) ~= "table" then
        t = { v = version }
        GuildPrideDB[key] = t
        checked[key] = nil
    end
    if not checked[key] then
        checked[key] = true
        local v = tonumber(t.v) or 0
        -- Neuere Version (Rückkehr zu einer älteren GuildPride-Version): Daten nicht anfassen
        if v <= version then
            if migrate then ns.Try(migrate, t, v) end
            t.v = version
        end
    end
    return t
end
-- Für Tests und /gp import: beim nächsten Zugriff erneut prüfen
function ns.StoreRecheck(key) if key then checked[key] = nil else wipe(checked) end end

-- Zahl in Grenzen oder nil
function ns.Bounded(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or (ns.IsSecret and ns.IsSecret(v)) then return nil end
    if lo and v < lo then return nil end
    if hi and v > hi then return nil end
    return v
end

-- Liste auf höchstens n Einträge kürzen (älteste vorne fallen weg)
function ns.Trim(list, n)
    if type(list) ~= "table" then return 0 end
    local cut = #list - n
    if cut > 0 then for _ = 1, cut do table.remove(list, 1) end end
    return math.max(cut, 0)
end

---------------------------------------------------------------------
-- Zeitangaben
---------------------------------------------------------------------
function ns.Countdown(sec)
    sec = tonumber(sec) or 0
    if sec <= 0 then return L["jetzt"] end
    local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
    if d > 0 then return (L["%d T. %d Std."]):format(d, h) end
    if h > 0 then return (L["%d Std. %d Min."]):format(h, m) end
    return (L["%d Min."]):format(math.max(1, m))
end

-- Sekunden bis zum nächsten Tages- bzw. Wochenreset (nil, wenn das Spiel es nicht verrät)
local function ResetIn(fn)
    local D = C_DateAndTime
    local f = D and D[fn]
    if type(f) ~= "function" then return nil end
    local ok, left = pcall(f)
    if not ok then return nil end
    return ns.Bounded(left, 0, 8 * 86400)
end
function ns.DailyResetIn() return ResetIn("GetSecondsUntilDailyReset") end
function ns.WeeklyResetIn() return ResetIn("GetSecondsUntilWeeklyReset") end

---------------------------------------------------------------------
-- Woher kommt ein Gegenstand? Boss-Drops aus Dungeons/GuildPrideDungeonData.lua (erst bei Bedarf indiziert)
-- → { { dungeon = Eintrag, boss = Name, npc = ID } } oder nil
---------------------------------------------------------------------
local dropIndex
function ns.ItemDrops(id)
    id = tonumber(id)
    if not id then return nil end
    if not dropIndex then
        dropIndex = {}
        for _, d in ipairs(type(ns.DungeonData) == "table" and ns.DungeonData or {}) do
            for _, b in ipairs(type(d.bosses) == "table" and d.bosses or {}) do
                for _, item in ipairs(type(b[3]) == "table" and b[3] or {}) do
                    local list = dropIndex[item] or {}
                    dropIndex[item] = list
                    if #list < 4 then list[#list + 1] = { dungeon = d, npc = b[1], boss = b[2] } end
                end
            end
        end
    end
    return dropIndex[id]
end
function ns.ItemDropsReset() dropIndex = nil end   -- für Tests

-- Kurztext „Boss (Dungeon)“ zur ersten Quelle
function ns.ItemDropText(id)
    local src = ns.ItemDrops(id)
    src = src and src[1]
    if not src then return nil end
    local D = ns.Dungeons
    local boss = D and D.BossName and D.BossName(src.npc, src.boss) or src.boss
    local inst = D and D.Name and D.Name(src.dungeon) or src.dungeon.name or src.dungeon.key
    return ("%s (%s)"):format(tostring(boss), tostring(inst))
end

---------------------------------------------------------------------
-- Dashboard-Widgets (Karte „Mein Fortschritt“, UI/GuildPrideOverview.lua)
--   ns.Widgets.Register({ key, label, order, row = function(now) → { text, sub, click } oder nil })
---------------------------------------------------------------------
local Wg = { list = {} }
ns.Widgets = Wg

function Wg.Register(w)
    if type(w) ~= "table" or type(w.key) ~= "string" or type(w.row) ~= "function" then return end
    for i, old in ipairs(Wg.list) do if old.key == w.key then Wg.list[i] = w; return end end
    Wg.list[#Wg.list + 1] = w
    table.sort(Wg.list, function(a, b) return (a.order or 50) < (b.order or 50) end)
end

local function Hidden()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.dashWidgets) ~= "table" then GuildPrideDB.dashWidgets = {} end
    return GuildPrideDB.dashWidgets
end
function Wg.Enabled(key) return Hidden()[key] ~= false end
function Wg.SetEnabled(key, on) if on then Hidden()[key] = nil else Hidden()[key] = false end end

-- Zeilen aller eingeschalteten Widgets; ein kaputtes Widget stört die anderen nicht
function Wg.Rows(now)
    local out = {}
    now = now or GetServerTime()
    for _, w in ipairs(Wg.list) do
        if Wg.Enabled(w.key) and (not w.wanted or w.wanted()) then
            local ok, row = ns.Try(w.row, now)
            if ok and type(row) == "table" and type(row.text) == "string" then
                row.key = w.key
                out[#out + 1] = row
            end
        end
    end
    return out
end

---------------------------------------------------------------------
-- Eine Zeile abfragen: ns.AskLine(frage, vorgabe, function(text) … end)
---------------------------------------------------------------------
StaticPopupDialogs["GUILDPRIDE_ASK_LINE"] = {
    text = "%s",
    button1 = OKAY or "OK", button2 = CANCEL,
    hasEditBox = true, editBoxWidth = 320, maxLetters = 120,
    OnShow = function(self, data)
        local eb = self.editBox or self.EditBox
        eb:SetText(type(data) == "table" and data.default or ""); eb:SetFocus(); eb:HighlightText()
    end,
    OnAccept = function(self, data)
        local eb = self.editBox or self.EditBox
        if type(data) == "table" and data.fn then ns.Try(data.fn, eb:GetText() or "") end
    end,
    EditBoxOnEnterPressed = function(eb)
        local p = eb:GetParent()
        local data = p.data
        if type(data) == "table" and data.fn then ns.Try(data.fn, eb:GetText() or "") end
        p:Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
function ns.AskLine(question, default, fn)
    if not ns.Popup then return end
    ns.Popup("GUILDPRIDE_ASK_LINE", question, nil, { default = default or "", fn = fn })
end

-- Knopf im GuildPride-Aussehen (für ListWindow-Fenster): parent, Text, Breite, links daneben (oder x, y)
function ns.WinButton(parent, label, w, anchor, x, y)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 100, 22); b:SetText(label)
    if anchor then b:SetPoint("LEFT", anchor, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", x or 14, y or parent.bottomY or -10) end
    if ns.SkinButton then ns.Try(ns.SkinButton, b) end
    return b
end

-- Zeilen eines ListWindow anklickbar machen; list() liefert die Einträge { click, tip, right }
function ns.ClickableRows(win, list)
    for i, row in ipairs(win.rows) do
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function(_, button)
            local all = list()
            local e = all and all[i + (win.offset or 0)]
            if not e then return end
            if button == "RightButton" and e.right then ns.Try(e.right) elseif button ~= "RightButton" and e.click then ns.Try(e.click) end
        end)
        row:SetScript("OnEnter", function(self)
            local all = list()
            local e = all and all[i + (win.offset or 0)]
            if not (e and (e.tip or e.link)) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local tip, more = e.tip, e.tipMore
            if type(tip) == "table" then more = more or { unpack(tip, 2) }; tip = tip[1] end
            if e.link then GameTooltip:SetHyperlink(e.link) else GameTooltip:SetText(tostring(tip or ""), 1, 1, 1, 1, true) end
            if type(more) == "table" then for _, l in ipairs(more) do GameTooltip:AddLine(tostring(l), 0.8, 0.8, 0.8, true) end end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
end

---------------------------------------------------------------------
-- Tagesplaner: weitere Quellen { key, fn(add, ctx), need } (siehe Comfort/GuildPridePlanner.lua)
---------------------------------------------------------------------
ns.PLANNER_EXTRA = ns.PLANNER_EXTRA or {}
function ns.AddPlannerSource(key, fn, need, label)
    for _, s in ipairs(ns.PLANNER_EXTRA) do if s[1] == key then return end end
    ns.PLANNER_EXTRA[#ns.PLANNER_EXTRA + 1] = { key, fn, need, label = label }
end
