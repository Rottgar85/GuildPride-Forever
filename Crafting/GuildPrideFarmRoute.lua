-- GuildPride: Farmrouten-Planer (/gp farm; Schalter farmRoutes, ab Medium)
-- Baut auf deinen eigenen Sammelpunkten auf (GuildPrideDB.craftNodeList, Crafting/GuildPrideCraftGather.lua: jedes
-- Vorkommen/Kraut, das du abgebaut hast). Es gibt KEINE fremde Datenbank mit Vorkommen: Wo du noch nicht gesammelt
-- hast, kennt GuildPride keine Punkte – das steht so in der Anzeige.
--   Route:      Rundweg durch die Punkte eines Gebiets (nächster Nachbar, dann 2-opt), Länge in Metern über die
--               Weltkoordinaten (C_Map.GetWorldPosFromMapPos). Rundenzeit = Länge × Umweg / Geschwindigkeit.
--   Anreise:    Reisezeit-Rechner (ns.Travel) von deiner Position zum ersten Punkt.
--   Wert:       Auktionspreis (ns.AH.PriceFor) × angenommene Menge je Vorkommen (YIELD) – eine Annahme, so markiert.
--   Bedarf:     was der eingeloggte Charakter laut Twink-Logistik/Item-Tracker noch braucht (abzüglich Bestand).
--   Fehlende Daten: werden aufgezählt statt geschätzt (zu wenige Punkte, kein Preis, keine Weltkoordinaten …).
-- Gerechnet wird nur auf Knopfdruck, nie im Hintergrund. Gespeichert werden nur die Einstellungen einer Route:
-- GuildPrideDB.farmRouteData = { v = 1, routes = { { name, map, line, item, useful, t } } }
local ADDON, ns = ...
local L = ns.L
local Craft, G = ns.Craft, ns.CraftGuides

local FR = {}
ns.FarmRoute = FR
FR.VERSION = 1
FR.MAX_ROUTES = 30
FR.MAX_POINTS = 150     -- mehr Punkte: die zuletzt gesehenen
FR.YIELD = 2            -- Annahme: Stück je Vorkommen (nur für den Wert)
FR.MIN_POINTS = 5       -- darunter: Hinweis „wenige Punkte“
FR.LINES = { 186, 182 } -- Bergbau, Kräuterkunde

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function FR.Wanted() return Opt("farmRoutes") and (not ns.TierAllows or ns.TierAllows("solo")) end
local function Ga() return ns.CraftGather end

---------------------------------------------------------------------
-- Gespeicherte Routen
---------------------------------------------------------------------
function FR.Migrate(t)
    t.routes = type(t.routes) == "table" and t.routes or {}
    for i = #t.routes, 1, -1 do
        local r = t.routes[i]
        if type(r) ~= "table" or not ns.Bounded(r.map, 1, 100000) or type(r.name) ~= "string" then table.remove(t.routes, i)
        else
            r.line = ns.Bounded(r.line, 1, 1000)
            r.item = ns.Bounded(r.item, 1, 2 ^ 31)
        end
    end
    ns.Trim(t.routes, FR.MAX_ROUTES)
end
function FR.DB() return ns.Store("farmRouteData", FR.VERSION, FR.Migrate) end

function FR.Save(spec, name, now)
    if type(spec) ~= "table" or not ns.Bounded(spec.map, 1, 100000) then return nil end
    name = ns.Clean(strtrim(name or ""), 40)
    if name == "" then name = FR.SpecName(spec) end
    local routes = FR.DB().routes
    for _, r in ipairs(routes) do
        if r.name == name then
            r.map, r.line, r.item, r.useful, r.t = spec.map, spec.line, spec.item, spec.useful or nil, math.floor(now or GetServerTime())
            return r
        end
    end
    local r = { name = name, map = spec.map, line = spec.line, item = spec.item, useful = spec.useful or nil, t = math.floor(now or GetServerTime()) }
    routes[#routes + 1] = r
    ns.Trim(routes, FR.MAX_ROUTES)
    return r
end
function FR.Delete(name)
    local routes = FR.DB().routes
    for i, r in ipairs(routes) do
        if r.name == name then table.remove(routes, i); return true end
    end
    return false
end

---------------------------------------------------------------------
-- Punkte
---------------------------------------------------------------------
local function ZoneName(map)
    local N = ns.CraftNPC
    local name = N and N.ZoneName and N.ZoneName(map)
    return type(name) == "string" and name ~= "" and name or ("#" .. tostring(map))
end
FR.ZoneName = ZoneName

local function ItemName(id) return Craft and Craft.ItemName and Craft.ItemName(id) or ("#" .. id) end

function FR.SpecName(spec)
    local what = spec.item and ItemName(spec.item) or (spec.line and G and G.Name and G.Name(spec.line)) or L["alles"]
    return ("%s – %s"):format(ZoneName(spec.map), what)
end

-- Passt ein Vorkommen? spec = { line, item, useful = nur Punkte, die noch Fertigkeit geben }
function FR.Match(item, spec)
    local n = Ga() and Ga().NODES[item]
    if not n then return false end
    if spec.item and spec.item ~= item then return false end
    if spec.line and spec.line ~= n[1] then return false end
    local skill = Craft.Skill and Craft.Skill(n[1])
    if skill then
        local c = Ga().Color(n[2], skill)
        if c == "red" then return false end                      -- kannst du noch nicht abbauen
        if spec.useful and c == "gray" then return false end
    end
    return true
end

-- Punkte eines Gebiets → { { x, y, item, t } } (höchstens MAX_POINTS, die zuletzt gesehenen)
function FR.Points(map, spec)
    local out = {}
    local list = Ga() and Ga().Nodes()[map]
    for _, p in ipairs(type(list) == "table" and list or {}) do
        if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) and FR.Match(p[3], spec) then
            out[#out + 1] = { x = p[1], y = p[2], item = p[3], t = tonumber(p[4]) or 0 }
        end
    end
    if #out > FR.MAX_POINTS then
        table.sort(out, function(a, b) return a.t > b.t end)
        for i = #out, FR.MAX_POINTS + 1, -1 do out[i] = nil end
    end
    return out
end

-- Gebiete mit passenden Punkten, meiste zuerst → { { map, n, name } }
function FR.Maps(spec)
    local out = {}
    for map in pairs(Ga() and Ga().Nodes() or {}) do
        local n = #FR.Points(map, spec)
        if n > 0 then out[#out + 1] = { map = map, n = n, name = ZoneName(map) } end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.map < b.map end)
    return out
end

---------------------------------------------------------------------
-- Rundweg
---------------------------------------------------------------------
-- Weltkoordinaten (Meter) je Punkt; ohne: Kartenanteile (Länge dann unbekannt)
function FR.Place(map, points, toWorld)
    toWorld = toWorld or (ns.Travel and ns.Travel.ToWorld)
    local world = toWorld ~= nil
    for _, p in ipairs(points) do
        local c, wx, wy
        if toWorld then c, wx, wy = toWorld(map, p.x, p.y) end
        if c and wx then p.wx, p.wy = wx, wy else world = false end
    end
    for _, p in ipairs(points) do
        if world then p.px, p.py = p.wx, p.wy else p.px, p.py = p.x, p.y end
    end
    return world
end

local function D(a, b)
    local dx, dy = a.px - b.px, a.py - b.py
    return math.sqrt(dx * dx + dy * dy)
end

function FR.Length(order)
    local n, len = #order, 0
    if n < 2 then return 0 end
    for i = 1, n do len = len + D(order[i], order[i % n + 1]) end
    return len
end

-- Reihenfolge: nächster Nachbar ab start (Index), dann 2-opt auf dem Rundweg
function FR.Order(points, start)
    local n = #points
    if n < 3 then
        local out = {}
        for i, p in ipairs(points) do out[i] = p end
        return out
    end
    local used, order = {}, {}
    local cur = points[start or 1]
    used[cur] = true
    order[1] = cur
    for _ = 2, n do
        local best, bd
        for _, p in ipairs(points) do
            if not used[p] then
                local d = D(cur, p)
                if not bd or d < bd then best, bd = p, d end
            end
        end
        used[best] = true
        order[#order + 1] = best
        cur = best
    end
    -- 2-opt: Kanten (i, i+1) und (j, j+1) tauschen, solange es kürzer wird
    for _ = 1, 25 do
        local better = false
        for i = 1, n - 2 do
            for j = i + 2, n do
                local a, b, c, d = order[i], order[i + 1], order[j], order[j % n + 1]
                if a ~= d and D(a, c) + D(b, d) < D(a, b) + D(c, d) - 1e-9 then
                    local lo, hi = i + 1, j
                    while lo < hi do order[lo], order[hi] = order[hi], order[lo]; lo, hi = lo + 1, hi - 1 end
                    better = true
                end
            end
        end
        if not better then break end
    end
    return order
end

-- Nächster Punkt zur eigenen Position (gleiche Karte), sonst 1
local function StartIndex(map, points)
    local pos = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if pos ~= map or not C_Map.GetPlayerMapPosition then return 1 end
    local ok, v = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or type(v) ~= "table" or not v.GetXY then return 1 end
    local x, y = v:GetXY()
    if type(x) ~= "number" or (ns.IsSecret and ns.IsSecret(x)) then return 1 end
    local best, bd = 1, nil
    for i, p in ipairs(points) do
        local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
        if not bd or d < bd then best, bd = i, d end
    end
    return best
end

-- Noch gebraucht (eingeloggter Charakter): Bedarf − Bestand je Item
function FR.Needed(item)
    local Lg = ns.Logistics
    if not (Lg and Lg.Needs) then return 0 end
    local me = Craft.Me()
    local x = Lg.Needs(me)[item]
    if not x then return 0 end
    return math.max(0, x.n - Lg.Have(me, item))
end

-- Route berechnen. opts: toWorld, speed, travel (function(first) → Sekunden), now
-- → { spec, map, points (Reihenfolge), length (m oder nil), loop (s oder nil), travel (s oder nil), items = { [id] = Anzahl Punkte },
--     value (Kupfer je Runde oder nil), priced = Anzahl Items mit Preis, needed = { [id] = Menge }, loops (Runden für den Bedarf), missing = { Text } }
function FR.Build(spec, opts)
    opts = opts or {}
    local r = { spec = spec, map = spec.map, missing = {}, items = {}, needed = {} }
    local points = FR.Points(spec.map, spec)
    if #points == 0 then
        r.points = {}
        r.missing[#r.missing + 1] = L["Keine eigenen Sammelpunkte in diesem Gebiet. GuildPride merkt sich jedes Vorkommen, das du abbaust (Einstellungen › Handwerk › Eigene Sammelpunkte)."]
        return r
    end
    local world = FR.Place(spec.map, points, opts.toWorld)
    r.points = FR.Order(points, opts.start or StartIndex(spec.map, points))
    if world then
        r.length = FR.Length(r.points)
        local TT = ns.Travel
        local speed = opts.speed or (TT and TT.Speed and TT.Speed()) or 7
        r.loop = r.length * ((TT and TT.DETOUR) or 1.25) / speed
    else
        r.missing[#r.missing + 1] = L["Weltkoordinaten für dieses Gebiet fehlen: Reihenfolge stimmt, Länge und Zeit sind unbekannt."]
    end
    if #points < FR.MIN_POINTS then
        r.missing[#r.missing + 1] = (L["Nur %d Sammelpunkte bekannt – je mehr du abbaust, desto besser die Route."]):format(#points)
    end
    for _, p in ipairs(points) do r.items[p.item] = (r.items[p.item] or 0) + 1 end
    -- Wert je Runde (Annahme YIELD Stück je Vorkommen)
    local AH = ns.AH
    local value, priced, unpriced = 0, 0, {}
    for id, n in pairs(r.items) do
        local p = AH and AH.PriceFor and AH.PriceFor(tostring(id))
        if p then value, priced = value + p * n * FR.YIELD, priced + 1 else unpriced[#unpriced + 1] = ItemName(id) end
    end
    r.priced = priced
    r.value = priced > 0 and value or nil
    if #unpriced > 0 then
        table.sort(unpriced)
        r.missing[#r.missing + 1] = (L["Kein Auktionspreis bekannt für: %s (Auktionshaus einmal scannen)."]):format(table.concat(unpriced, ", "))
    end
    -- Bedarf
    local perLoop, need = 0, 0
    for id, n in pairs(r.items) do
        local want = opts.needed and opts.needed(id) or FR.Needed(id)
        if want > 0 then r.needed[id] = want; need = need + want; perLoop = perLoop + n * FR.YIELD end
    end
    if need > 0 and perLoop > 0 then r.loops = math.ceil(need / perLoop) end
    -- Anreise
    if opts.travel then r.travel = opts.travel(r.points[1])
    else r.travel = FR.TravelTo(spec.map, r.points[1]) end
    if not r.travel then r.missing[#r.missing + 1] = L["Anreisezeit unbekannt (Position oder Ziel nicht auf der Weltkarte)."] end
    return r
end

-- Reisezeit von hier zum Punkt (Sekunden) über den Reisezeit-Rechner
function FR.TravelTo(map, p)
    local TT = ns.Travel
    if not (TT and TT.Start and TT.Compare and TT.ToWorld and p) then return nil end
    local start = TT.Start()
    local c, wx, wy = TT.ToWorld(map, p.x, p.y)
    if not (start and c) then return nil end
    local ok, list = pcall(TT.Compare, start, { key = "farm", kind = "quest", name = ZoneName(map), c = c, x = wx, y = wy, map = map, mx = p.x, my = p.y }, TT.Options())
    local best = ok and type(list) == "table" and list[1]
    return best and tonumber(best.total) or nil
end

---------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------
local function Minutes(s)
    local TT = ns.Travel
    return TT and TT.Minutes and TT.Minutes(s) or (("%d Min."):format(math.floor(s / 60 + 0.5)))
end
local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or ("%dg"):format(math.floor(c / 10000)) end

function FR.Lines(r)
    local lines, rows = {}, {}
    local function Add(text, row) lines[#lines + 1] = text; rows[#rows + 1] = row or {} end
    Add("|cffffd100" .. FR.SpecName(r.spec) .. "|r")
    if #r.points > 0 then
        local parts = { (L["%d Punkte"]):format(#r.points) }
        if r.length then parts[#parts + 1] = (L["Rundweg %d m"]):format(math.floor(r.length + 0.5)) end
        if r.loop then parts[#parts + 1] = (L["Runde %s (geschätzt)"]):format(Minutes(r.loop)) end
        if r.travel then parts[#parts + 1] = (L["Anreise %s"]):format(Minutes(r.travel)) end
        Add(table.concat(parts, " · "))
        local items = {}
        for id, n in pairs(r.items) do items[#items + 1] = ("%s ×%d"):format(ItemName(id), n) end
        table.sort(items)
        Add("|cff888888" .. table.concat(items, ", ") .. "|r")
        if r.value then
            Add((L["Wert je Runde: ca. %s (Annahme: %d Stück je Vorkommen, Preise aus deinem Auktionshaus)"]):format(Money(r.value), FR.YIELD))
            if r.loop and r.loop > 0 then Add((L["≈ %s pro Stunde"]):format(Money(r.value * 3600 / r.loop))) end
        end
        for id, n in pairs(r.needed) do
            Add((L["Noch gebraucht: %d× %s"]):format(n, ItemName(id)) .. (r.loops and ("  |cff888888" .. (L["≈ %d Runden"]):format(r.loops) .. "|r") or ""))
        end
    end
    for _, m in ipairs(r.missing) do Add("|cffff9040" .. L["Fehlt:"] .. "|r " .. m) end
    if #r.points > 0 then
        Add("|cff888888" .. L["Klick auf einen Punkt: Wegpunkt dorthin. Vorkommen erscheinen neu – ob gerade eins da ist, weiß niemand vorher."] .. "|r")
        for i, p in ipairs(r.points) do
            local idx = i
            Add(("%2d. %s  %.1f, %.1f"):format(i, ItemName(p.item), p.x * 100, p.y * 100),
                { tip = L["Klick: Wegpunkt setzen"], click = function() FR.Waypoint(r, idx) end })
        end
    end
    return lines, rows
end

function FR.Waypoint(r, i)
    local p = r and r.points and r.points[i]
    if not p then return false end
    local N = ns.CraftNPC
    local title = ("%s (%d/%d)"):format(ItemName(p.item), i, #r.points)
    if N and N.Waypoint then N.Waypoint(r.map, p.x, p.y, title) end
    ns.Print((L["Wegpunkt: %s"]):format(title))
    return true
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { line = 186, item = nil, map = nil, useful = false, step = 0, route = nil }

-- Auswahl: Bergbau → Kräuterkunde → gespeicherte Routen
function FR.Spec()
    local maps = FR.Maps({ line = state.line, item = state.item, useful = state.useful })
    if not state.map or not FR.MapIn(maps, state.map) then state.map = maps[1] and maps[1].map end
    return state.map and { map = state.map, line = state.line, item = state.item, useful = state.useful } or nil, maps
end
function FR.MapIn(maps, map)
    for _, m in ipairs(maps) do if m.map == map then return true end end
    return false
end

function FR.Refresh()
    if not (win and win:IsShown()) then return end
    local spec, maps = FR.Spec()
    local lines, rows
    if spec then
        state.route = state.route and state.route.map == spec.map and state.route.spec.line == spec.line
            and state.route.spec.item == spec.item and state.route.spec.useful == spec.useful and state.route or FR.Build(spec)
        lines, rows = FR.Lines(state.route)
    else
        state.route = nil
        lines = { L["Noch keine eigenen Sammelpunkte für diesen Beruf. GuildPride merkt sich jedes Vorkommen, das du abbaust – danach kann hier eine Route entstehen."] }
        rows = { {} }
    end
    local saved = FR.DB().routes
    if #saved > 0 then
        lines[#lines + 1] = " "; rows[#rows + 1] = {}
        lines[#lines + 1] = "|cffffd100" .. L["Gespeicherte Routen"] .. "|r  |cff888888" .. L["(Klick: laden · Rechtsklick: löschen)"] .. "|r"; rows[#rows + 1] = {}
        for _, r in ipairs(saved) do
            local name = r.name
            lines[#lines + 1] = "   " .. name
            rows[#rows + 1] = { click = function()
                state.line, state.item, state.map, state.useful, state.route, state.step = r.line, r.item, r.map, r.useful or false, nil, 0
                FR.Refresh()
            end, right = function() FR.Delete(name); FR.Refresh() end }
        end
    end
    win.list = rows
    win:SetLines(lines)
    win.line:SetText(state.line and G and G.Name and G.Name(state.line) or L["alles"])
    win.map:SetText(spec and ZoneName(spec.map) or L["Gebiet"])
    win.map:SetEnabled(#maps > 1)
    win.useful:SetText(state.useful and L["nur mit Punkten"] or L["alle Vorkommen"])
    win.save:SetEnabled(spec ~= nil)
    win.next:SetEnabled(state.route ~= nil and #state.route.points > 0)
end

function FR.Open(on)
    if not FR.Wanted() then ns.Print(L["Farmrouten sind aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideFarmRoute", title = L["Farmrouten"], rows = 18, width = 600, extra = 44,
            sub = L["Aus deinen eigenen Sammelpunkten. Zeiten und Werte sind Schätzungen."] })
        win.line = ns.WinButton(win, L["Bergbau"], 110)
        win.map = ns.WinButton(win, L["Gebiet"], 150, win.line)
        win.useful = ns.WinButton(win, L["alle Vorkommen"], 110, win.map)
        win.next = ns.WinButton(win, L["Nächster Punkt"], 110, win.useful)
        win.save = ns.WinButton(win, L["Speichern …"], 90, win.next)
        win.line:SetScript("OnClick", function()
            state.line = state.line == 186 and 182 or 186
            state.item, state.map, state.route, state.step = nil, nil, nil, 0
            win.offset = 0; FR.Refresh()
        end)
        win.map:SetScript("OnClick", function()
            local _, maps = FR.Spec()
            for i, m in ipairs(maps) do
                if m.map == state.map then state.map = (maps[i + 1] or maps[1]).map; break end
            end
            state.route, state.step = nil, 0
            win.offset = 0; FR.Refresh()
        end)
        win.useful:SetScript("OnClick", function() state.useful = not state.useful; state.route = nil; FR.Refresh() end)
        win.next:SetScript("OnClick", function()
            if not state.route or #state.route.points == 0 then return end
            state.step = state.step % #state.route.points + 1
            FR.Waypoint(state.route, state.step)
        end)
        win.save:SetScript("OnClick", function()
            local spec = FR.Spec()
            if not spec then return end
            ns.AskLine(L["Name der Route:"], FR.SpecName(spec), function(text) FR.Save(spec, text); FR.Refresh() end)
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; state.route = nil; FR.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then FR.Refresh() end
end
FR.Window = function() return win end
FR.State = state

---------------------------------------------------------------------
-- Tagesplaner: gebrauchtes Sammelgut mit bekannter Route
---------------------------------------------------------------------
if ns.AddPlannerSource then
    ns.AddPlannerSource("farmroute", function(add)
        if not FR.Wanted() or not (Ga() and ns.Logistics) then return end
        local me, Lg = Craft.Me(), ns.Logistics
        local list = {}
        for item, x in pairs(Lg.Needs(me)) do
            local node = Ga().NODES[item]
            local need = node and math.max(0, x.n - Lg.Have(me, item)) or 0
            if need > 0 then list[#list + 1] = { item = item, need = need, line = node[1] } end
        end
        table.sort(list, function(a, b) return a.item < b.item end)
        local shown = 0
        for _, e in ipairs(list) do
            if shown >= 2 then break end
            local maps = FR.Maps({ item = e.item })
            if maps[1] then
                shown = shown + 1
                local map, item, line = maps[1].map, e.item, e.line
                add({ id = "farm:" .. item, prio = 52, kind = "today",
                      text = (L["Farmen: %d× %s"]):format(e.need, ItemName(item)),
                      sub = (L["%s · %d eigene Punkte"]):format(maps[1].name, maps[1].n),
                      click = function()
                          state.line, state.item, state.map, state.route, state.step = line, item, map, nil, 0
                          FR.Open(true)
                      end })
            end
        end
    end, "solo", L["Farmrouten"])
end

ns.Command({ "farm", "farmroute", "farmrouten" }, function() FR.Open() end)
