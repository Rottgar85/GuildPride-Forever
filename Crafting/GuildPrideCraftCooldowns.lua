-- GuildPride Handwerk: Übersicht der Berufs-Abklingzeiten (/gp abklingzeiten-beruf, /gp cds; Knopf im Reiter Handwerk)
-- Baut auf der zentralen Liste in GuildPrideCraftMini.lua auf (Mini.COOLDOWNS, Mini.CooldownList): dort werden
-- Transmutieren, Mondstoff und Salzstreuer aller Charaktere automatisch gelesen und gemeldet, sobald sie bereit sind.
-- Neu hier: Filter nach Beruf und Charakter, manuelle Einträge (falls das Spiel eine Abklingzeit nicht verrät oder
-- der Twink lange nicht eingeloggt war), Zeile im Tagesplaner und auf der Übersicht.
-- Manuell: craftChars[Name].cdm[key] = { at = bereit ab (Serverzeit), name = eigener Name (nur bei eigenen Arten) }
-- Keine erfundenen Abklingzeiten: Bei manuellen Einträgen gibt der Spieler die Restzeit selbst an.
local ADDON, ns = ...
local L = ns.L
local Craft, G = ns.Craft, ns.CraftGuides

local CD = {}
ns.CraftCooldowns = CD
CD.MAX_MANUAL = 12

local function Mini() return ns.CraftMini end
function CD.Wanted() return not ns.TierAllows or ns.TierAllows("solo") end

---------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------
-- Eingabe "Art; Stunden" → key, name, Sekunden
function CD.Parse(text)
    if type(text) ~= "string" then return nil, L["Eingabe fehlt."] end
    local what, hours = strsplit(";", text)
    what = strtrim(what or "")
    hours = tonumber(strtrim((hours or ""):gsub(",", ".")))
    if what == "" then return nil, L["Abklingzeit fehlt."] end
    if not hours or hours < 0 or hours > 14 * 24 then return nil, L["Stunden bis bereit: 0 bis 336."] end
    local low = what:lower()
    for _, c in ipairs(Mini() and Mini().COOLDOWNS or {}) do
        if c.key == low or (c.de and c.de:lower() == low) or (c.en and c.en:lower() == low) then
            return c.key, nil, math.floor(hours * 3600)
        end
    end
    local name = ns.Clean(what, 40)
    return "c:" .. name:lower(), name, math.floor(hours * 3600)
end

function CD.AddManual(char, text, now)
    now = math.floor(now or GetServerTime())
    local key, name, sec = CD.Parse(text)
    if not key then return false, name end
    local e = Craft.Chars()[char or Craft.Me()]
    if type(e) ~= "table" then
        e = {}
        Craft.Chars()[char or Craft.Me()] = e
    end
    e.cdm = type(e.cdm) == "table" and e.cdm or {}
    if not e.cdm[key] then
        local n = 0
        for _ in pairs(e.cdm) do n = n + 1 end
        if n >= CD.MAX_MANUAL then return false, L["Zu viele manuelle Einträge für diesen Charakter."] end
    end
    e.cdm[key] = { at = now + sec, name = name }
    return true
end

function CD.RemoveManual(char, key)
    local e = Craft.Chars()[char]
    if type(e) ~= "table" or type(e.cdm) ~= "table" or not e.cdm[key] then return false end
    e.cdm[key] = nil
    if not next(e.cdm) then e.cdm = nil end
    return true
end

-- Gefilterte Liste: f = { line = Beruf oder nil, char = Name oder nil }
function CD.List(f)
    f = f or {}
    local out = {}
    for _, c in ipairs(Mini() and Mini().CooldownList() or {}) do
        if (not f.line or c.line == f.line) and (not f.char or c.name == f.char) then out[#out + 1] = c end
    end
    return out
end

-- Berufe und Charaktere, die überhaupt vorkommen (für die Filterknöpfe)
function CD.Choices()
    local lines, chars, seenL, seenC = {}, {}, {}, {}
    for _, c in ipairs(CD.List()) do
        if c.line and not seenL[c.line] then seenL[c.line] = true; lines[#lines + 1] = c.line end
        if not seenC[c.name] then seenC[c.name] = true; chars[#chars + 1] = c.name end
    end
    table.sort(lines); table.sort(chars)
    return lines, chars
end

-- Zusammenfassung: bereit, nächste
function CD.Summary(now)
    now = now or GetServerTime()
    local ready, nxt = 0, nil
    for _, c in ipairs(CD.List()) do
        if c.readyAt <= now then ready = ready + 1 elseif not nxt then nxt = c end
    end
    return ready, nxt
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { line = nil, char = nil }

function CD.Lines(list, now)
    local lines, rows = {}, {}
    for _, c in ipairs(list) do
        local prof = c.line and G and G.Name and G.Name(c.line) or ""
        local left = c.readyAt <= now and ("|cff40ff40" .. L["bereit"] .. "|r") or ("|cffffd100" .. ns.Countdown(c.readyAt - now) .. "|r")
        lines[#lines + 1] = ("|cff8899aa%s|r  %s  %s  |cff888888%s%s|r"):format(Ambiguate(c.name, "none"), c.what, left, prof,
            c.src == "manual" and (" · " .. L["manuell"]) or "")
        local who, key = c.name, c.key
        rows[#rows + 1] = { tip = c.what, tipMore = { (L["bereit ab %s"]):format(ns.FormatDate(c.readyAt, "short")),
            c.src == "manual" and L["Rechtsklick: manuellen Eintrag löschen"] or L["vom Spiel gelesen"] },
            right = c.src == "manual" and function() CD.RemoveManual(who, key); CD.Refresh() end or nil }
    end
    return lines, rows
end

function CD.Refresh()
    if not (win and win:IsShown()) then return end
    local now = GetServerTime()
    local lines, rows = CD.Lines(CD.List(state), now)
    win.list = rows
    win:SetLines(lines)
    win.line:SetText(state.line and G.Name(state.line) or L["Alle Berufe"])
    win.char:SetText(state.char and Ambiguate(state.char, "none") or L["Alle Charaktere"])
end

local function Cycle(list, cur)
    if cur == nil then return list[1] end
    for i, v in ipairs(list) do if v == cur then return list[i + 1] end end
    return nil
end

function CD.Open(on)
    if not CD.Wanted() then ns.Print((L["Das gehört zu GuildPride %s. Stufe ändern: /gp stufe"]):format("Medium")); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideCraftCooldowns", title = L["Berufs-Abklingzeiten"], rows = 14, width = 560, extra = 44,
            sub = L["Transmutieren, Mondstoff und Salzstreuer aller Charaktere. Rechtsklick löscht manuelle Einträge."],
            empty = L["Noch keine Abklingzeiten. Sie erscheinen, sobald ein Charakter mit passendem Rezept eingeloggt war."] })
        win.line = ns.WinButton(win, L["Alle Berufe"], 130)
        win.char = ns.WinButton(win, L["Alle Charaktere"], 130, win.line)
        win.add = ns.WinButton(win, L["Manuell …"], 100, win.char)
        win.line:SetScript("OnClick", function() state.line = Cycle((CD.Choices()), state.line); win.offset = 0; CD.Refresh() end)
        win.char:SetScript("OnClick", function() state.char = Cycle(select(2, CD.Choices()), state.char); win.offset = 0; CD.Refresh() end)
        win.add:SetScript("OnClick", function()
            local who = state.char or Craft.Me()
            ns.AskLine((L["Abklingzeit für %s: Art; Stunden bis bereit (z. B. Transmutieren; 20)"]):format(Ambiguate(who, "none")), "", function(text)
                local ok, err = CD.AddManual(who, text)
                if not ok then ns.Print(err) end
                CD.Refresh()
            end)
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function()
            win.offset = 0
            if Mini() and Mini().ReadCooldowns then ns.Try(Mini().ReadCooldowns) end
            CD.Refresh()
        end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then CD.Refresh() end
end
CD.Window = function() return win end
CD.State = state

---------------------------------------------------------------------
-- Dashboard und Tagesplaner
---------------------------------------------------------------------
if ns.Widgets then
    ns.Widgets.Register({ key = "craftcd", order = 20, label = L["Verfügbare Berufs-Abklingzeiten"], wanted = CD.Wanted,
        row = function(now)
            local ready, nxt = CD.Summary(now)
            if ready == 0 and not nxt then return nil end
            return { text = (L["Berufs-Abklingzeiten: %d bereit"]):format(ready),
                     sub = nxt and (L["nächste: %s (%s) in %s"]):format(nxt.what, Ambiguate(nxt.name, "none"), ns.Countdown(nxt.readyAt - now)) or nil,
                     click = function() CD.Open(true) end }
        end })
end

if ns.AddPlannerSource then
    ns.AddPlannerSource("craftcd", function(add, ctx)
        local n = 0
        for _, c in ipairs(CD.List()) do
            if c.readyAt <= ctx.now and n < 4 then
                n = n + 1
                add({ id = "craftcd:" .. c.name .. ":" .. tostring(c.key), prio = c.name == Craft.Me() and 22 or 40, kind = "craft", char = c.name,
                      text = (L["Abklingzeit bereit: %s"]):format(c.what),
                      sub = Ambiguate(c.name, "none") .. (c.src == "manual" and (" · " .. L["manuell"]) or ""),
                      click = function() CD.Open(true) end })
            end
        end
    end, "solo", L["Berufs-Abklingzeiten"])
end

ns.Command({ "cds", "berufscds", "handwerkcds", "transmute" }, function() CD.Open() end)
