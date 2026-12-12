-- GuildPride: Charakter-Zentrale (/gp zentrale) – alle eigenen Charaktere nebeneinander
-- Liest nur das einheitliche Charaktermodell von Intelligence (I.Characters: Twink-Übersicht, Handwerk,
-- Instanz-IDs, Sets, Logistik, Abklingzeiten, Questbuch, Talentpunkte). Je Spalte lässt sich sortieren;
-- ein Klick auf eine Zeile zeigt alles zu diesem Charakter. Nichts wird gesendet oder gespeichert außer der
-- gewählten Sortierung (GuildPrideDB.charCenterSort).
local ADDON, ns = ...
local L = ns.L
local I = ns.Intel
if not I then return end

local COLS = {
    { key = "name",   label = "Name",       w = 130 },
    { key = "level",  label = "Stufe",      w = 50 },
    { key = "money",  label = "Gold",       w = 110 },
    { key = "rest",   label = "Ruhe",       w = 50 },
    { key = "tal",    label = "Talente",    w = 80 },
    { key = "quests", label = "Quests",     w = 70 },
    { key = "todo",   label = "Offen",      w = 120 },
    { key = "t",      label = "Zuletzt",    w = 90 },
}
I.CENTER_COLS = COLS

local function Sort()
    local s = type(GuildPrideDB) == "table" and GuildPrideDB.charCenterSort
    for _, c in ipairs(COLS) do if c.key == s then return s end end
    return "level"
end
function I.SetCenterSort(key)
    if type(GuildPrideDB) ~= "table" then return end
    for _, c in ipairs(COLS) do if c.key == key then GuildPrideDB.charCenterSort = key end end
end

-- Wert für die Sortierung (größer = weiter oben, außer beim Namen)
local function Value(c, key)
    if key == "name" then return c.name end
    if key == "tal" then local n = 0; for _, v in ipairs(c.tal or {}) do n = n + v end; return n end
    if key == "quests" then return c.quests and c.quests.done or -1 end
    if key == "todo" then return c.lockouts + c.cdsReady + c.transfersOut + c.transfersIn + (c.mail and tonumber(c.mail.n) or 0) end
    return tonumber(c[key]) or -1
end

-- Charaktere sortiert: der eingeloggte immer oben
function I.CenterList(now, key)
    local list = I.Characters(now)
    key = key or Sort()
    table.sort(list, function(a, b)
        if a.me ~= b.me then return a.me end
        local va, vb = Value(a, key), Value(b, key)
        if va ~= vb then
            if key == "name" then return tostring(va) < tostring(vb) end
            return va > vb
        end
        return a.name < b.name
    end)
    return list
end

local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or ("%dg"):format(math.floor(c / 10000)) end

-- Zelltexte eines Charakters
function I.CenterCells(c, now)
    local todo = {}
    if c.lockouts > 0 then todo[#todo + 1] = (L["%d IDs"]):format(c.lockouts) end
    if c.cdsReady > 0 then todo[#todo + 1] = (L["%d CD"]):format(c.cdsReady) end
    if c.transfersOut + c.transfersIn > 0 then todo[#todo + 1] = (L["%d Lief."]):format(c.transfersOut + c.transfersIn) end
    if c.mail and ns.Bounded(c.mail.n, 1) then todo[#todo + 1] = (L["%d Post"]):format(c.mail.n) end
    return {
        name = (c.me and "|cff40ff40" or (c.quality == I.Q.stale and "|cff999999" or "|cffe6e0da")) .. Ambiguate(c.name, "none") .. "|r",
        level = c.level and tostring(c.level) or "–",
        money = c.money and Money(c.money) or "–",
        rest = c.rest and (c.rest .. " %") or "–",
        tal = c.tal and #c.tal > 0 and table.concat(c.tal, "/") or "–",
        quests = c.quests and ("%d/%d"):format(c.quests.done, c.quests.total) or "–",
        todo = #todo > 0 and table.concat(todo, ", ") or "–",
        t = c.me and L["jetzt"] or (c.t and ns.FormatDate(c.t, "short") or "–"),
    }
end

-- Tooltip mit allem zu einem Charakter
function I.CenterTip(c)
    local tip = { Ambiguate(c.name, "none") }
    if c.level then tip[#tip + 1] = (L["Stufe %d"]):format(c.level) .. (c.zone and (" · " .. c.zone) or "") end
    for _, p in ipairs(c.profs) do
        tip[#tip + 1] = ("%s %s/%s"):format(tostring(p.name or "?"), tostring(p.skill or "?"), tostring(p.max or "?"))
    end
    if c.tal then tip[#tip + 1] = (L["Talente %s"]):format(table.concat(c.tal, "/")) end
    -- Zielbuild aus dem Talentplaner (Stand vom letzten Einloggen)
    local TP = ns.TalentPlan
    local plan = TP and TP.Builds and TP.Builds.Chars()[c.name]
    local snap = type(plan) == "table" and plan.snap
    if type(snap) == "table" and snap.build then
        tip[#tip + 1] = (L["Zielbuild %s: %d %%, %d offen, %d abweichend"]):format(tostring(snap.build), snap.pct or 0, snap.todo or 0, snap.wrong or 0)
    elseif (c.level or 0) >= 10 and TP then
        tip[#tip + 1] = "|cffaaaaaa" .. L["Kein Zielbuild im Talentplaner"] .. "|r"
    end
    if c.sets > 0 then tip[#tip + 1] = (L["%d Ausrüstungssets"]):format(c.sets) end
    if c.quests then tip[#tip + 1] = (L["Questbuch: %d von %d Quests"]):format(c.quests.done, c.quests.total) end
    if not c.me and c.t then tip[#tip + 1] = (L["Stand vom %s"]):format(ns.FormatDate(c.t, "short")) end
    if c.quality == I.Q.stale then tip[#tip + 1] = "|cffff8060" .. L["Daten älter als 14 Tage – einmal einloggen."] .. "|r" end
    return tip
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
function I.RefreshCenter()
    if not (win and win:IsShown()) then return end
    local now = GetServerTime()
    local key = Sort()
    local list = I.CenterList(now, key)
    local head = {}
    for _, col in ipairs(COLS) do
        head[#head + 1] = (col.key == key and "|cffffd100" or "|cff999999") .. L[col.label] .. (col.key == key and " ▼" or "") .. "|r"
    end
    local lines, rows = { table.concat(head, "  ·  ") }, { { tip = L["Sortieren: Knopf „Sortierung“ unten"] } }
    for _, c in ipairs(list) do
        local cells = I.CenterCells(c, now)
        local parts = {}
        for _, col in ipairs(COLS) do parts[#parts + 1] = tostring(cells[col.key] or "–") end
        lines[#lines + 1] = table.concat(parts, "  ·  ")
        local tip = I.CenterTip(c)
        rows[#rows + 1] = { tip = tip[1], tipMore = { unpack(tip, 2) },
                            click = ns.Twinks and function() ns.Twinks.Open() end or nil }
    end
    win.list = rows
    win:SetLines(lines)
    local label
    for _, col in ipairs(COLS) do if col.key == key then label = L[col.label] end end
    win.sort:SetText((L["Sortierung: %s"]):format(label or "?"))
end

function I.OpenCenter(on)
    if not win then
        win = ns.ListWindow({ name = "GuildPrideCharCenter", title = L["Charakter-Zentrale"], rows = 16, width = 760, extra = 44,
            sub = L["Alle deine Charaktere aus dem Stand vom letzten Einloggen. Maus über eine Zeile zeigt Einzelheiten."],
            empty = L["Noch keine Charaktere bekannt – einmal mit jedem einloggen."] })
        win.sort = ns.WinButton(win, L["Sortierung"], 170)
        win.sort:SetScript("OnClick", function()
            local cur = Sort()
            for i, col in ipairs(COLS) do
                if col.key == cur then I.SetCenterSort(COLS[i % #COLS + 1].key); break end
            end
            I.RefreshCenter()
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; I.RefreshCenter() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then I.RefreshCenter() end
end

ns.Command({ "zentrale", "charzentrale", "chars" }, function() I.OpenCenter() end)
