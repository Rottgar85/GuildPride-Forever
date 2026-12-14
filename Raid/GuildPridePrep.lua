-- GuildPride Raid-Vorbereitung (/gp vorbereitung): eine Liste für das nächste Gruppen-Event.
-- Baut nichts Eigenes, sondern verbindet vorhandene Module:
--   Events (Guild/GuildPrideToday.lua)    welches Event, Zusage, Zeitpunkt
--   Bereitschaft (Raid/GuildPrideReady)   Haltbarkeit, Tränke, Elixiere, Buff-Food
--   Ausrüstung                            leere Plätze an der Figur
--   Materialien                           eigener Bedarf (Twink-Logistik) und Materialliste der Gilde
--   Handwerker (Crafting/GuildPrideCrafts) wer in der Gilde Tränke oder Essen herstellen kann, Online zuerst
-- Nichts wird gesendet oder gespeichert; die Liste wird beim Öffnen frisch gerechnet.
-- P.Build(now) → { event, when, signed, groups = { { key, title, rows = { { ok, text } } } }, open = Anzahl offener Punkte }
local ADDON, ns = ...
local L = ns.L

local P = {}
ns.Prep = P

local DAY = 86400
P.SPAN = 7 * DAY          -- so weit voraus wird ein Event gesucht
P.MAX_NAMES = 4           -- Handwerker je Zeile

local function Tbl(t) return type(t) == "table" and t or {} end
local function GroupEvent(e) return type(e) == "table" and (e.kind == "raid" or e.kind == "dungeon") and e.inst end

-- Nächstes Gruppen-Event: eines mit eigener Zusage hat Vorrang, sonst das nächste überhaupt
function P.NextEvent(now)
    if not (ns.Today and ns.Today.Upcoming) then return nil end
    local me, first = ns.Me(), nil
    for _, e in ipairs(ns.Today.Upcoming(now, P.SPAN)) do
        if GroupEvent(e) then
            local s = Tbl(e.signups)[me]
            if type(s) == "table" and s.s == "yes" then return e, true end
            first = first or e
        end
    end
    return first, false
end

local function Row(ok, text) return { ok = ok, text = text } end

-- Verbrauchsgüter und Haltbarkeit (Bereitschaft)
local function Consumables(g)
    if not (ns.Ready and ns.Ready.Status) then return end
    local ok, s = pcall(ns.Ready.Status)
    if not ok or type(s) ~= "table" then return end
    local dur = ns.Bounded(s.dur, 0, 100) or 100
    local broken = ns.Bounded(s.broken, 0, 19) or 0
    local rows = g.rows
    if broken > 0 then rows[#rows + 1] = Row(false, (L["%d Teile kaputt"]):format(broken))
    elseif dur < 50 then rows[#rows + 1] = Row(false, (L["Haltbarkeit %d %%"]):format(dur))
    else rows[#rows + 1] = Row(true, (L["Haltbarkeit %d %%"]):format(dur)) end
    local pots, elix, foods = ns.Bounded(s.pots, 0) or 0, ns.Bounded(s.elix, 0) or 0, ns.Bounded(s.foods, 0) or 0
    rows[#rows + 1] = Row(pots > 0, (L["%d Tränke"]):format(pots))
    rows[#rows + 1] = Row(elix > 0, (L["%d Elixiere"]):format(elix))
    rows[#rows + 1] = Row(foods > 0, foods > 0 and (L["%d Buff-Food"]):format(foods) or L["kein Buff-Food"])
    g.lack = { pots = pots == 0 and elix == 0, food = foods == 0, repair = broken > 0 or dur < 50 }
end

-- Leere Plätze an der Figur (Hemd, Wappenrock und Fernkampfplatz zählen nicht)
local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }
function P.EmptySlots()
    if not GetInventoryItemID then return {} end
    local out = {}
    for _, slot in ipairs(SLOTS) do
        local id = GetInventoryItemID("player", slot)
        if id == nil then out[#out + 1] = slot end
    end
    return out
end
local function Gear(g)
    local empty = P.EmptySlots()
    if #empty > 0 then
        g.rows[#g.rows + 1] = Row(false, (L["%d Ausrüstungsplätze leer"]):format(#empty))
    else
        g.rows[#g.rows + 1] = Row(true, L["Ausrüstung vollständig"])
    end
end

-- Eigener Bedarf (Twink-Logistik) und Gildenliste: was fehlt noch?
local function Mats(g)
    local rows = g.rows
    local Lg = ns.Logistics
    if Lg and Lg.Needs and Lg.Have then
        local me = ns.Craft and ns.Craft.Me and ns.Craft.Me() or ns.Me()
        local ok, needs = pcall(Lg.Needs, me)
        local n = 0
        for id, x in pairs(ok and Tbl(needs) or {}) do
            local have = Lg.Have(me, id) or 0
            if type(x) == "table" and (x.n or 0) > have and n < 8 then
                n = n + 1
                rows[#rows + 1] = Row(false, (L["%s: %d von %d"]):format(P.ItemName(id), have, x.n))
            end
        end
    end
    if ns.Stock and ns.Stock.List then
        local ok, list = pcall(ns.Stock.List)
        local n = 0
        for _, it in ipairs(ok and Tbl(list) or {}) do
            if (it.open or 0) > 0 and (it.mine or 0) == 0 and n < 5 then
                n = n + 1
                rows[#rows + 1] = Row(false, (L["Gilde sucht: %s (noch %d offen)"]):format(P.ItemName(it.item or it.id), it.open))
            end
        end
    end
    if #rows == 0 then rows[1] = Row(true, L["Kein offener Materialbedarf"]) end
end

function P.ItemName(id)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name = f and f(id)
    return type(name) == "string" and name or (L["Gegenstand %d"]):format(tonumber(id) or 0)
end

-- Wer in der Gilde hat den Beruf? Berufsnamen sind je Sprache anders: Teiltext, Kleinbuchstaben.
-- → { { name, level, online } } (online zuerst, dann höherer Stand), ohne dich selbst
local PROF = {
    pots = { "alchemie", "alchemy" },
    food = { "koch", "cooking" },
}
local function Online()
    local set = {}
    for _, m in ipairs(ns.RosterList and ns.RosterList() or {}) do
        if m.online and m.full then set[m.full] = true end
    end
    return set
end
function P.Crafters(kind)
    local pats = PROF[kind]
    if not pats then return {} end
    local me, online, seen, out = ns.Me(), Online(), {}, {}
    local function Take(name, prof, level)
        if name == me or seen[name] or type(prof) ~= "string" then return end
        local low = prof:lower()
        for _, pat in ipairs(pats) do
            if low:find(pat, 1, true) then
                seen[name] = true
                out[#out + 1] = { name = name, level = tonumber(level) or 0, online = online[name] == true }
                return
            end
        end
    end
    for name, e in pairs(Tbl(ns.GuildTable and ns.GuildTable("crafts"))) do
        if ns.IsGuildMember(name) then for _, p in ipairs(Tbl(e.profs)) do if type(p) == "table" then Take(name, p.n, p.l) end end end
    end
    for name, list in pairs(Tbl(ns.GuildTable and ns.GuildTable("craftsRoster"))) do
        if ns.IsGuildMember(name) then for _, p in ipairs(Tbl(list)) do if type(p) == "table" then Take(name, p.n, p.l) end end end
    end
    table.sort(out, function(a, b)
        if a.online ~= b.online then return a.online end
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    return out
end

local function CrafterText(kind)
    local list, parts = P.Crafters(kind), {}
    for i = 1, math.min(#list, P.MAX_NAMES) do
        local c = list[i]
        parts[#parts + 1] = ("%s%s"):format(Ambiguate(c.name, "guild"), c.online and " (" .. L["online"] .. ")" or "")
    end
    if #parts == 0 then return L["niemand in der Gilde bekannt"] end
    return table.concat(parts, ", ")
end

local function Crafters(g, lack)
    if lack.pots then g.rows[#g.rows + 1] = Row(false, (L["Tränke und Elixiere: %s"]):format(CrafterText("pots"))) end
    if lack.food then g.rows[#g.rows + 1] = Row(false, (L["Buff-Food: %s"]):format(CrafterText("food"))) end
end

function P.Build(now)
    now = now or GetServerTime()
    local e, signed = P.NextEvent(now)
    local res = { event = e, signed = signed, groups = {}, open = 0 }
    if e then res.when = e.t end
    local function Add(key, title, fn, ...)
        local g = { key = key, title = title, rows = {} }
        fn(g, ...)
        if #g.rows > 0 then res.groups[#res.groups + 1] = g end
        return g
    end
    local cons = Add("cons", L["Verbrauchsgüter und Reparatur"], Consumables)
    Add("gear", L["Ausrüstung"], Gear)
    Add("mats", L["Materialien"], Mats)
    if cons.lack and (cons.lack.pots or cons.lack.food) then
        Add("crafters", L["Handwerker in der Gilde"], Crafters, cons.lack)
    end
    for _, g in ipairs(res.groups) do
        for _, r in ipairs(g.rows) do if not r.ok then res.open = res.open + 1 end end
    end
    return res
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local function Lines(res)
    local lines = {}
    for _, g in ipairs(res.groups) do
        lines[#lines + 1] = "|cfff0c88c" .. g.title .. "|r"
        for _, r in ipairs(g.rows) do
            lines[#lines + 1] = (r.ok and "  |cff40ff40✔|r  " or "  |cffff6060✘|r  ") .. r.text
        end
    end
    return lines
end
function P.Refresh()
    if not win or not win:IsShown() then return end
    local res = P.Build()
    if res.event then
        local when = ns.FormatDate and ns.FormatDate(res.when, "short") or date("%d.%m. %H:%M", res.when)
        win.sub:SetText(("%s · %s%s"):format(ns.Clean(res.event.title, 40), when,
            res.signed and "" or " · " .. L["ohne Zusage von dir"]))
    else
        win.sub:SetText(L["Kein Raid oder Dungeon-Event in den nächsten 7 Tagen – so sieht deine Bereitschaft aus."])
    end
    win:SetLines(Lines(res))
end
function P.Open()
    if not win then
        win = ns.ListWindow({ name = "GuildPridePrep", title = L["Raid-Vorbereitung"], rows = 16, width = 560, empty = "" })
        win:SetScript("OnShow", function() win.offset = 0; P.Refresh() end)
    end
    win:Show()
    P.Refresh()
end

ns.Command({ "vorbereitung", "prep" }, function() P.Open() end)
