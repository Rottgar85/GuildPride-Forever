-- GuildPride Intelligence: Seite „Intelligence“ im Gildenfenster (Gruppe Aktivitäten, /gp intel)
-- Zeigt die Empfehlungen aus Core/GuildPrideIntel.lua: oben „Muss heute“ und „Empfehlenswert“, darunter Charaktere,
-- Raid, Gilde, Wirtschaft, Welt und eine Karte „Warnungen und Datenlage“. Kein eigenes Fenster, keine Pop-ups.
--   Klick           öffnet das zuständige Werkzeug (Materialliste, Instanz-IDs, Events …)
--   Rechtsklick     erledigt · Umschalt+Rechtsklick ignorieren · Strg+Rechtsklick auf morgen verschieben
-- Ein Status gilt, bis sich die Lage ändert (Fingerabdruck); Verschobenes kommt nach 24 Stunden wieder.
-- Gerechnet wird beim Öffnen der Seite (zwischengespeichert, siehe I.Evaluate), nie in einer Schleife.
local ADDON, ns = ...
local L = ns.L
local I = ns.Intel
if not (I and ns.AddTab and ns.CardColumns) then return end

local WIDTH = 662
local PER_AREA, TOP = 6, 12
local PILL = { must = { L["heute"], "bad" }, recommended = { L["empfohlen"], "gold" }, later = { L["kann warten"] }, optional = { L["optional"] } }
local QTEXT = { estimate = L["Schätzung"], stale = L["veraltet"], unknown = L["unvollständig"] }

local page
local function Refresh() if page and page:IsShown() then page:Refresh() end end
I.RefreshPage = Refresh

local function Status(rec)
    local s, label
    if IsControlKeyDown and IsControlKeyDown() then s, label = "later", L["Verschoben bis morgen: %s"]
    elseif IsShiftKeyDown and IsShiftKeyDown() then s, label = "ignored", L["Ignoriert: %s"]
    else s, label = "done", L["Erledigt: %s"] end
    I.SetStatus(rec, s)
    ns.Print(label:format(rec.title))
    Refresh()
end

-- Zeile einer Empfehlung für eine Karte
local function Row(rec)
    local sub = {}
    if rec.desc then sub[#sub + 1] = rec.desc end
    if rec.char then sub[#sub + 1] = Ambiguate(rec.char, "none") end
    local q = QTEXT[rec.quality or ""]
    if q then sub[#sub + 1] = "|cffff9040" .. q .. "|r" end
    local tip = { rec.title }
    for _, l in ipairs(I.Explain(rec)) do tip[#tip + 1] = l end
    if rec.open then tip[#tip + 1] = "|cff66ff66" .. L["Klick: zuständiges Werkzeug öffnen"] .. "|r" end
    tip[#tip + 1] = "|cff999999" .. L["Rechtsklick: erledigt · Umschalt: ignorieren · Strg: auf morgen"] .. "|r"
    return { text = rec.title, sub = table.concat(sub, " · "), pill = PILL[rec.bucket], tip = tip,
             click = rec.open and function() I.Open(rec) end or nil, right = function() Status(rec) end }
end
I.Row = Row

-- Zeilen der Charakter-Zentrale (einheitliches Modell aus I.Characters)
local function CharRows(now)
    local rows = {}
    local list = I.AdapterOK("chars") and I.Characters(now) or {}
    for i, c in ipairs(list) do
        if i > 12 then
            rows[#rows + 1] = { text = (L["… und %d weitere (/gp twinks)"]):format(#list - 12), click = function() ns.Twinks.Open() end }
            break
        end
        local parts = {}
        for _, p in ipairs(c.profs) do
            if #parts < 2 and p.skill then parts[#parts + 1] = ("%s %d/%d"):format(tostring(p.name or "?"), p.skill, p.max or 0) end
        end
        if c.tal and #c.tal > 0 then parts[#parts + 1] = (L["Talente %s"]):format(table.concat(c.tal, "/")) end
        if c.lockouts > 0 then parts[#parts + 1] = (L["%d IDs"]):format(c.lockouts) end
        if c.cdsReady > 0 then parts[#parts + 1] = (L["%d Abklingzeit(en) bereit"]):format(c.cdsReady) end
        if c.transfersOut + c.transfersIn > 0 then parts[#parts + 1] = (L["%d Lieferungen offen"]):format(c.transfersOut + c.transfersIn) end
        if c.mail and ns.Bounded(c.mail.n, 1) then parts[#parts + 1] = (L["Post: %d"]):format(c.mail.n) end
        local head = Ambiguate(c.name, "none")
        if c.level then head = head .. "  " .. (L["Stufe %d"]):format(c.level) end
        if c.money and ns.AH and ns.AH.Money then head = head .. " · " .. ns.AH.Money(c.money) end
        local pill
        if c.me then pill = { L["eingeloggt"], "good" }
        elseif c.quality == I.Q.stale then pill = { L["veraltet"], "bad" }
        elseif c.t then pill = { ns.FormatDate(c.t, "short") } end
        rows[#rows + 1] = { text = head, sub = #parts > 0 and table.concat(parts, " · ") or nil, pill = pill,
                            click = ns.Twinks and function() ns.Twinks.Open() end or nil }
    end
    return rows
end
I.CharRows = CharRows

-- Datenlage: Probleme, abgeschaltete Regeln, ausgeblendete Empfehlungen, Module (Klick schaltet sie in Intelligence)
local function InfoRows(res)
    local rows = {}
    for _, rec in ipairs(res.byArea.warn or {}) do rows[#rows + 1] = Row(rec) end
    for _, p in ipairs(res.problems) do rows[#rows + 1] = { text = "|cffff6060" .. tostring(p) .. "|r" } end
    local h = res.hidden
    local hiddenN = (h.done or 0) + (h.ignored or 0) + (h.later or 0)
    rows[#rows + 1] = { text = (L["Ausgeblendet: %d erledigt · %d ignoriert · %d verschoben · %d nicht mehr relevant"]):format(
                            h.done or 0, h.ignored or 0, h.later or 0, res.obsolete or 0),
                        sub = hiddenN > 0 and L["Klick: alle wieder zeigen"] or nil,
                        click = hiddenN > 0 and function() I.ResetStatus(); Refresh() end or nil }
    rows[#rows + 1] = { text = (L["%d Regeln aktiv, %d pausiert · berechnet in %.1f ms"]):format(
                            #I.ruleList - #res.skipped, #res.skipped, tonumber(res.ms) or 0),
                        tip = (function()
                            local t = { L["Pausierte Regeln"] }
                            for _, s in ipairs(res.skipped) do t[#t + 1] = ("%s: %s"):format(s.rule.name or s.rule.id, s.why) end
                            if #t == 1 then t[2] = L["keine"] end
                            return t
                        end)() }
    for _, m in ipairs(I.moduleList) do
        local st, why = I.ModuleState(m.key)
        if st ~= "on" then
            rows[#rows + 1] = { text = (L["Modul %s: %s"]):format(m.label or m.key, I.STATE_LABEL[st] or st),
                                sub = st == "deps" and (L["braucht %s"]):format(tostring(why)) or (st == "off" and L["Klick: in Intelligence wieder einschalten"] or nil),
                                click = st == "off" and function() I.SetModuleOn(m.key, true); Refresh() end or nil }
        end
    end
    return rows
end

function I.ResetStatus()
    wipe(I.DB().status)
    I.Touch()
end

do
    page = ns.AddTab(L["Intelligence"], 48)
    local scroll = ns.NewScroll(page)
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(WIDTH, 10)
    scroll:SetScrollChild(child)
    local grid = ns.CardColumns(child, { { x = 0, w = WIDTH } }, 0)
    local cTop = grid:Card(1, L["Als Nächstes"], { L["Tagesplaner"], function() if ns.Planner then ns.Planner.Toggle(true) end end })
    local cChars = grid:Card(1, L["Charaktere"], { L["Charakter-Zentrale"], function() if I.OpenCenter then I.OpenCenter(true) end end })
    local cArea = {}
    for _, a in ipairs({ "raid", "guild", "economy", "world", "personal" }) do
        cArea[a] = grid:Card(1, a == "personal" and L["Weitere persönliche Ziele"] or I.AREA_LABEL[a])
    end
    local cInfo = grid:Card(1, L["Warnungen und Datenlage"])

    function page:Refresh()
        if not I.Wanted() then
            cTop:SetBody(L["GuildPride Intelligence ist aus (Einstellungen › Planung)."])
            cChars:Hide(); cInfo:Hide()
            for _, c in pairs(cArea) do c:Hide() end
            grid:Layout(); child:SetHeight(cTop:GetHeight() + 10)
            return
        end
        cChars:Show(); cInfo:Show()
        local now = GetServerTime()
        local res = I.Evaluate(now, nil, { full = true })
        local top, shown, recs = {}, {}, {}
        for _, rec in ipairs(res.list) do
            if #top < TOP and rec.area ~= "warn" and (rec.bucket == "must" or rec.bucket == "recommended") then
                top[#top + 1] = Row(rec); shown[rec] = true; recs[#recs + 1] = rec
            end
        end
        if #recs > 0 then
            local min, known, unknown = I.PlanTime(recs)
            if known > 0 then
                top[#top + 1] = { text = "|cff999999" .. (L["Zeit für diese Liste: etwa %s"]):format(ns.Countdown(min * 60)) .. "|r",
                                  sub = unknown > 0 and (L["%d Punkte ohne Schätzung"]):format(unknown) or nil,
                                  tip = { L["Grobe Schätzung aus den Regeln, ohne Wege und Wartezeiten."] } }
            end
        end
        cTop:SetRows(top, L["Gerade nichts Dringendes. Unten stehen Ziele, die warten können."])
        cChars:SetRows(CharRows(now), L["Noch keine Charaktere bekannt – einmal mit jedem einloggen."])
        for a, card in pairs(cArea) do
            local rows = {}
            for _, rec in ipairs(res.byArea[a] or {}) do
                if not shown[rec] and #rows < PER_AREA then rows[#rows + 1] = Row(rec) end
            end
            card:SetShown(#rows > 0 or a ~= "personal")
            card:SetRows(rows, L["Nichts offen."])
        end
        cInfo:SetRows(InfoRows(res), "")
        grid:Layout()
        local h = 0
        for _, c in ipairs({ cTop, cChars, cArea.raid, cArea.guild, cArea.economy, cArea.world, cArea.personal, cInfo }) do
            if c:IsShown() then h = h + c:GetHeight() + (ns.Space and ns.Space.gap or 8) end
        end
        child:SetHeight(h + 10)
    end
    I.Page = page
end

function I.OpenPage()
    if ns.Planner and ns.Planner.OpenTabKey then ns.Planner.OpenTabKey("48") end
end

---------------------------------------------------------------------
-- Übersicht „Mein Fortschritt“: eine Zeile mit der Zahl der Empfehlungen
---------------------------------------------------------------------
if ns.Widgets then
    ns.Widgets.Register({ key = "intel", order = 5, label = L["GuildPride Intelligence"], wanted = I.Wanted,
        row = function(now)
            local c = I.Counts(I.Evaluate(now))
            if c.must + c.recommended == 0 then return nil end
            return { text = (L["Intelligence: %d heute, %d empfohlen"]):format(c.must, c.recommended),
                     sub = L["mit Begründung, Klick öffnet die Seite"], click = I.OpenPage }
        end })
end

-- Leistungs-Monitor (/gp leistung): jede volle Auswertung wird mitgemessen
if ns.Monitor and ns.Monitor.Watch then ns.Monitor.Watch(I, "Evaluate", L["GuildPride Intelligence"]) end

ns.Command({ "intel", "intelligence", "empfehlungen" }, function() I.OpenPage() end)
