-- GuildPride: Reisezeit-Rechner (/gp reise [Ziel]; Schalter travelTime)
-- Ziel wählen (nächster Questgeber der Levelroute, eigener Kartenwegpunkt, Flugpunkte, Anleger,
-- Dungeon- und Raid-Eingänge aus GuildPrideDungeonEntrances.lua, Gebiete aus dem Questbuch) –
-- GuildPride vergleicht die Wege und zeigt den schnellsten zuerst. Der Knopf „Reisezeit dorthin“ im
-- Dungeon-Reiter rechnet direkt zum Eingang (bei mehreren Eingängen zum schnelleren):
--   Flug:     Direktflüge aus GuildPrideFlightData.lua, Dauer aus ns.Flight (gemessen oder geschätzt)
--   Schiff, Zeppelin, Luftschiff, Tiefenbahn: Fahrpläne aus GuildPrideTransitData.lua; Wartezeit aus dem
--             gemessenen Fahrplan (ns.Transit.Board) für die Uhrzeit, zu der du am Anleger bist, sonst die
--             mittlere Wartezeit. Die Tiefenbahn-Eingänge sind grob am Flugmeister der Stadt angenommen.
--   Ruhestein: Bindeort und Abklingzeit; der Ort wird gelernt, wenn du den Ruhestein setzt oder benutzt
--             (GuildPrideDB.hearthSpot[Charakter]), sonst grob über den Namen eines Flugpunkts.
--   Zu Fuß:   Luftlinie × 1,25 bei 7 m/s Laufen (mit Reittier die gemessene Geschwindigkeit).
-- Alles sind Schätzungen und steht so in der Anzeige. Klick auf einen Weg setzt einen Wegpunkt zum
-- ersten Ziel (Flugmeister, Anleger oder Ziel). Flugpunkte, die du kennst, lernt GuildPride an jeder
-- Flugkarte (GuildPrideDB.flightKnown[Charakter]); vorher gelten alle deiner Fraktion (geschätzt aus
-- dem Flugnetz: welche Hauptstadt ist näher).
local ADDON, ns = ...
local L = ns.L

local TT = {}
ns.Travel = TT

local sqrt, floor, max = math.sqrt, math.floor, math.max

TT.WALK = 7            -- yd/s Laufen ohne Reittier
TT.DETOUR = 1.25       -- Umwege: Luftlinie × 1,25 (grob)
TT.HEARTH_CAST = 10    -- s Zauberzeit des Ruhesteins
TT.LOAD = 15           -- s Ladebildschirm (grob)
local HEARTHSTONE, HEARTH_SPELL = 6948, 8690
local SEEDS = { A = { 2, 6, 27 }, H = { 23, 22, 11 } }   -- Sturmwind, Eisenschmiede, Rut'theran · Orgrimmar, Donnerfels, Unterstadt
local DRUID_ONLY = { [62] = true, [63] = true }          -- Nachthafen: nur für Druiden
local TRAM_ENDS = { a = 2, b = 6 }                       -- Tiefenbahn: Eingang grob am Flugmeister
local KIND_FACTION = { zeppelin = "H", tram = "A" }
local HOSTILE_NEAR = 1000                                 -- yd: Anleger in einem Ort der anderen Fraktion
local PAIR_NEAR = 400                                     -- yd: zwei Flugpunkte so nah = einer je Fraktion
local CONT_MAP = { [0] = 1415, [1] = 1414 }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function TT.Wanted() return Opt("travelTime") end

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end
local function Store(key)
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB[key]) ~= "table" then GuildPrideDB[key] = {} end
    return GuildPrideDB[key]
end

---------------------------------------------------------------------
-- Flugnetz: Fraktion je Flugpunkt (aus dem Netz geschätzt), bekannte Flugpunkte
---------------------------------------------------------------------
local function FlightData()
    local d = ns.FlightData
    return type(d) == "table" and type(d.nodes) == "table" and d or { nodes = {}, flights = {} }
end

local colors, colorsFor
-- "A", "H" oder "N" (beide): näher an den Hauptstädten welcher Fraktion; wer direkt mit beiden
-- verbunden ist (oder nur mit solchen), gilt für beide
function TT.Colors()
    local data = FlightData()
    if colors and colorsFor == data then return colors end
    local adj = {}
    for from, list in pairs(data.flights or {}) do
        for i = 1, #list - 1, 2 do
            local to = list[i]
            adj[from] = adj[from] or {}; adj[to] = adj[to] or {}
            adj[from][to], adj[to][from] = true, true
        end
    end
    local dist = { A = {}, H = {} }
    for f, seeds in pairs(SEEDS) do
        local queue, head = {}, 1
        for _, s in ipairs(seeds) do if data.nodes[s] then dist[f][s] = 0; queue[#queue + 1] = s end end
        while queue[head] do
            local u = queue[head]; head = head + 1
            for v in pairs(adj[u] or {}) do
                if not dist[f][v] then dist[f][v] = dist[f][u] + 1; queue[#queue + 1] = v end
            end
        end
    end
    local out, fixed = {}, {}
    for _, list in pairs(SEEDS) do for _, s in ipairs(list) do fixed[s] = true end end
    for id in pairs(data.nodes) do
        local a, h = dist.A[id], dist.H[id]
        if a and (not h or a < h) then out[id] = "A" elseif h and (not a or h < a) then out[id] = "H" else out[id] = "N" end
    end
    local function Counts(id)
        local a, h, any = 0, 0, false
        for v in pairs(adj[id] or {}) do
            any = true
            if out[v] == "A" then a = a + 1 elseif out[v] == "H" then h = h + 1 end
        end
        return a, h, any
    end
    -- Nachbarn entscheiden: überwiegend eine Fraktion = diese; beide etwa gleich (Brücke wie Ratschet
    -- oder Hyjal) oder nur Brücken als Nachbarn = beide. Hauptstädte bleiben, wie sie sind.
    local function Settle()
        for _ = 1, 5 do
            local new, changed = {}, false
            for id in pairs(data.nodes) do
                local a, h, any = Counts(id)
                local c = out[id]
                if not fixed[id] and any then
                    if a > 0 and h > 0 and math.min(a, h) / math.max(a, h) >= 0.5 then c = "N"
                    elseif a > h then c = "A"
                    elseif h > a then c = "H"
                    elseif a == 0 then c = "N" end
                end
                new[id] = c
                if c ~= out[id] then changed = true end
            end
            out = new
            if not changed then break end
        end
    end
    Settle()
    -- Zwei Flugpunkte am selben Ort (Beutebucht, Gadgetzan, Everlook …) gehören je einer Fraktion:
    -- der mit mehr Allianz-Nachbarn der Allianz, der andere der Horde
    -- (die nächsten Paare zuerst)
    local ids, pairsList = {}, {}
    for id in pairs(data.nodes) do ids[#ids + 1] = id end
    table.sort(ids)
    for i, p in ipairs(ids) do
        for k = i + 1, #ids do
            local q = ids[k]
            local np, nq = data.nodes[p], data.nodes[q]
            local d2 = (np[2] - nq[2]) ^ 2 + (np[3] - nq[3]) ^ 2
            if np[1] == nq[1] and d2 <= PAIR_NEAR * PAIR_NEAR then pairsList[#pairsList + 1] = { p, q, d2 } end
        end
    end
    table.sort(pairsList, function(x, y) return x[3] < y[3] end)
    for _, pq in ipairs(pairsList) do
        local p, q = pq[1], pq[2]
        if not fixed[p] and not fixed[q] then
            local ap, hp = Counts(p)
            local aq, hq = Counts(q)
            if ap - hp >= aq - hq then out[p], out[q] = "A", "H" else out[p], out[q] = "H", "A" end
            fixed[p], fixed[q] = true, true
        end
    end
    Settle()
    colors, colorsFor = out, data
    return out
end

-- Bekannte Flugpunkte dieses Charakters (nil: noch nie eine Flugkarte gesehen)
function TT.Known(who)
    local k = Store("flightKnown")[who or ns.Me()]
    return type(k) == "table" and next(k) ~= nil and k or nil
end

-- An der Flugkarte: alle Punkte merken, die sie zeigt
function TT.LearnTaxi(who)
    local F = ns.Flight
    if not (F and F.SlotIDs and NumTaxiNodes) then return 0 end
    local ids = F.SlotIDs()
    local store = Store("flightKnown")
    local me = who or ns.Me()
    local k = type(store[me]) == "table" and store[me] or {}
    local n = 0
    for slot = 1, NumTaxiNodes() or 0 do
        local kind = TaxiNodeGetType and TaxiNodeGetType(slot)
        local id = ids[slot]
        if id and (kind == "CURRENT" or kind == "REACHABLE" or kind == "DISTANT") then
            if not k[id] then n = n + 1 end
            k[id] = true
        end
    end
    if next(k) then store[me] = k end
    return n
end

-- Darf ich diesen Flugpunkt benutzen? opts = { faction, class, known }
function TT.NodeUsable(id, opts)
    if DRUID_ONLY[id] and opts.class ~= "DRUID" then return false end
    if opts.known then return opts.known[id] == true end
    local c = TT.Colors()[id]
    return c == "N" or c == opts.faction or opts.faction == nil
end

---------------------------------------------------------------------
-- Anleger (aus den Fahrplänen)
---------------------------------------------------------------------
local function Dist(a, b)
    if not (a and b) or a.c ~= b.c then return nil end
    local dx, dy = a.x - b.x, a.y - b.y
    return sqrt(dx * dx + dy * dy)
end
TT.Dist = Dist

function TT.Docks()
    local T, out = ns.Transit, {}
    if not (T and T.Services and T.Routes) then return out end
    local nodes = FlightData().nodes
    for id, s in pairs(T.Services()) do
        for _, side in ipairs({ "a", "b" }) do
            local c, x, y, rough
            if s.kind == "tram" then
                local n = nodes[TRAM_ENDS[side]]
                if n then c, x, y, rough = n[1], n[2], n[3], true end
            else
                for _, part in ipairs(s.routes or {}) do
                    local r = T.Routes()[part.route]
                    local st = r and part[side] and r.stops[part[side][1]]
                    if st then c, x, y = st[3], st[4], st[5]; break end
                end
            end
            if c then
                out[#out + 1] = { key = "d:" .. id .. "|" .. side, kind = "dock", service = id, side = side, mode = s.kind,
                    c = c, x = x, y = y, rough = rough, name = T.EndName and T.EndName(id, side) or id }
            end
        end
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

-- Anleger in einem Ort der anderen Fraktion: dort ein Flugpunkt der anderen, keiner der eigenen
function TT.DockHostile(d, faction)
    if not faction then return false end
    local need = KIND_FACTION[d.mode]
    if need and need ~= faction then return true end
    if d.rough then return false end
    local mine, theirs = false, false
    local col = TT.Colors()
    for id, n in pairs(FlightData().nodes) do
        if n[1] == d.c then
            local dx, dy = n[2] - d.x, n[3] - d.y
            if dx * dx + dy * dy <= HOSTILE_NEAR * HOSTILE_NEAR then
                if col[id] == faction or col[id] == "N" then mine = true else theirs = true end
            end
        end
    end
    return theirs and not mine
end

---------------------------------------------------------------------
-- Wege rechnen (Dijkstra mit Abfahrtszeiten)
-- start, dest = { c (Kontinent), x, y, name }
-- opts = { faction, class, known, speed, now, hearth = { c, x, y, name, left } | nil,
--          fly, boat, useHearth (je true = erlaubt) }
-- → { total (s), legs = { { kind = "walk"|"fly"|"boat"|"hearth", from, to, secs, … } } } oder nil
---------------------------------------------------------------------
local function Nodes(start, dest, opts)
    local list = { start, dest }
    start.kind, dest.kind = "start", "dest"
    if opts.fly then
        for id, n in pairs(FlightData().nodes) do
            if TT.NodeUsable(id, opts) then
                list[#list + 1] = { kind = "flight", id = id, c = n[1], x = n[2], y = n[3], name = n[4] }
            end
        end
    end
    if opts.boat then
        for _, d in ipairs(TT.Docks()) do
            if not TT.DockHostile(d, opts.faction) then list[#list + 1] = d end
        end
    end
    if opts.useHearth and opts.hearth then
        local h = opts.hearth
        list[#list + 1] = { kind = "hearth", c = h.c, x = h.x, y = h.y, name = h.name, rough = h.rough, left = h.left or 0 }
    end
    table.sort(list, function(a, b)
        local ka = a.kind == "start" and "0" or (a.kind == "dest" and "1" or (a.key or (a.kind .. ":" .. tostring(a.id or a.name))))
        local kb = b.kind == "start" and "0" or (b.kind == "dest" and "1" or (b.key or (b.kind .. ":" .. tostring(b.id or b.name))))
        return ka < kb
    end)
    return list
end

-- Fahrt mit Schiff & Co. ab Anleger d, wenn man in t Sekunden dort ist: Dauer bis zur Ankunft, Angaben
local function BoatLeg(d, other, t, opts)
    local T = ns.Transit
    local s = T and T.Services and T.Services()[d.service]
    if not s then return nil end
    local b = T.Board and T.Board(d.service, d.side, (opts.now or 0) + t)
    local ride = s.ride and tonumber(s.ride[d.side]) or 0
    local post = s.post or 0
    if b and b.timed then
        local total = b.arriveThereIn or (b.departIn + ride + post)
        return total, { kind = "boat", mode = d.mode, wait = b.departIn, ride = ride, timed = true, to = other }
    end
    local wait = (b and b.wait) or (s.wait and s.wait[d.side]) or 0
    return wait + ride + post + (s.pre or 0), { kind = "boat", mode = d.mode, wait = wait, ride = ride, timed = false, to = other }
end

function TT.Plan(start, dest, opts)
    opts = opts or {}
    local speed = opts.speed or TT.WALK
    local F = ns.Flight
    local nodes = Nodes(start, dest, opts)
    local n = #nodes
    local partner = {}
    for i, u in ipairs(nodes) do
        if u.kind == "dock" then
            for j, v in ipairs(nodes) do
                if v.kind == "dock" and v.service == u.service and v.side ~= u.side then partner[i] = j end
            end
        end
    end
    local best, prev, done = {}, {}, {}
    best[1] = 0
    for _ = 1, n do
        local u, bu
        for i = 1, n do
            if not done[i] and best[i] and (not bu or best[i] < bu) then u, bu = i, best[i] end
        end
        if not u or u == 2 then break end
        done[u] = true
        local a = nodes[u]
        local function Relax(j, cost, leg)
            if cost and not done[j] and (not best[j] or bu + cost < best[j] - 1e-6) then
                best[j] = bu + cost
                leg.from, leg.to, leg.secs = a, nodes[j], cost
                prev[j] = { u = u, leg = leg }
            end
        end
        -- zu Fuß (nie zum Ruhestein-Ort: der ist nur per Ruhestein erreichbar; forceHearth: vom Start nur der Ruhestein)
        for j = 2, n do
            local b = nodes[j]
            if j ~= u and b.kind ~= "hearth" and not (opts.forceHearth and a.kind == "start") then
                local d = Dist(a, b)
                if d then Relax(j, d * TT.DETOUR / speed, { kind = "walk" }) end
            end
        end
        -- Flug
        if a.kind == "flight" and F and F.Time then
            for j = 3, n do
                local b = nodes[j]
                if b.kind == "flight" and F.Yards and F.Yards(a.id, b.id) then
                    local secs, measured = F.Time({ a.id, b.id })
                    if secs then Relax(j, secs, { kind = "fly", measured = measured and true or false }) end
                end
            end
        end
        -- Schiff, Zeppelin, Luftschiff, Tiefenbahn
        if a.kind == "dock" and partner[u] then
            local cost, leg = BoatLeg(a, nodes[partner[u]], bu, opts)
            if cost then Relax(partner[u], cost, leg) end
        end
        -- Ruhestein (nur vom Start)
        if a.kind == "start" then
            for j = 3, n do
                local b = nodes[j]
                if b.kind == "hearth" then
                    Relax(j, (b.left or 0) + TT.HEARTH_CAST + TT.LOAD, { kind = "hearth", left = b.left or 0 })
                end
            end
        end
    end
    if not best[2] then return nil end
    local legs, j = {}, 2
    while prev[j] do
        table.insert(legs, 1, prev[j].leg)
        j = prev[j].u
    end
    -- Teilflüge zu einem Flug zusammenfassen; Wege ohne Länge mitten in der Route (Bahnsteig = Flugmeister) weglassen
    local merged = {}
    for i, leg in ipairs(legs) do
        local last = merged[#merged]
        local empty = leg.kind == "walk" and i > 1 and i < #legs and (Dist(leg.from, leg.to) or 1) < 1
        if not empty then
            if last and last.kind == "fly" and leg.kind == "fly" then
                last.via = last.via or {}
                last.via[#last.via + 1] = last.to
                last.to, last.secs = leg.to, last.secs + leg.secs
                last.measured = last.measured and leg.measured
            else
                merged[#merged + 1] = leg
            end
        end
    end
    return { total = best[2], legs = merged }
end

-- Signatur eines Wegs (gleiche Wege nur einmal zeigen)
local function Sig(res)
    local parts = {}
    for _, leg in ipairs(res.legs) do parts[#parts + 1] = leg.kind .. ">" .. tostring(leg.to and (leg.to.key or leg.to.id or leg.to.kind)) end
    return table.concat(parts, ",")
end

-- Varianten vergleichen: alles, erst Ruhestein, ohne Ruhestein, ohne Flug, nur zu Fuß – schnellste zuerst, ohne Doppelte
TT.VARIANTS = {
    { fly = true, boat = true, useHearth = true },
    { fly = true, boat = true, useHearth = true, forceHearth = true },
    { fly = true, boat = true, useHearth = false },
    { fly = false, boat = true, useHearth = false },
    { fly = false, boat = false, useHearth = false },
}
function TT.Compare(start, dest, base)
    local out, seen = {}, {}
    for _, v in ipairs(TT.VARIANTS) do
        local opts = {}
        for k, x in pairs(base or {}) do opts[k] = x end
        for k, x in pairs(v) do opts[k] = x end
        local s = { c = start.c, x = start.x, y = start.y, name = start.name }
        local d = { c = dest.c, x = dest.x, y = dest.y, name = dest.name, map = dest.map, mx = dest.mx, my = dest.my, rough = dest.rough }
        local res = TT.Plan(s, d, opts)
        if res then
            local sig = Sig(res)
            if not seen[sig] then seen[sig] = true; out[#out + 1] = res end
        end
    end
    table.sort(out, function(a, b) return a.total < b.total end)
    return out
end

---------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------
local KIND = { boat = L["Schiff"], zeppelin = L["Zeppelin"], airship = L["Luftschiff"], tram = L["Tiefenbahn"] }

function TT.Minutes(secs)
    secs = tonumber(secs) or 0
    if secs < 60 then return L["unter 1 Min."] end
    local m = floor(secs / 60 + 0.5)
    if m < 60 then return (L["ca. %d Min."]):format(m) end
    return (L["ca. %d Std. %d Min."]):format(floor(m / 60), m % 60)
end

local function Clock(secs)
    secs = max(0, floor((secs or 0) + 0.5))
    return ("%d:%02d"):format(floor(secs / 60), secs % 60)
end

local function PlaceName(p)
    if not p then return "?" end
    if p.kind == "dest" then return p.name or L["Ziel"] end
    local name = p.name or "?"
    if p.kind == "flight" and ns.Flight and ns.Flight.ShortName then name = ns.Flight.ShortName(name) or name end
    return tostring(name)
end
TT.PlaceName = PlaceName

function TT.LegText(leg, speed)
    local to = PlaceName(leg.to)
    if leg.kind == "walk" then
        local fmt = (speed or TT.WALK) > TT.WALK and L["Reiten nach %s"] or L["Zu Fuß nach %s"]
        local text = fmt:format(to) .. " – " .. TT.Minutes(leg.secs)
        if leg.to and leg.to.rough then text = text .. " |cff999999(" .. L["Ort grob"] .. ")|r" end
        return text
    elseif leg.kind == "fly" then
        local text = (L["Flug nach %s"]):format(to)
        if leg.via and #leg.via > 0 then
            local via = {}
            for i, p in ipairs(leg.via) do via[i] = PlaceName(p) end
            text = text .. " " .. (L["(über %s)"]):format(table.concat(via, ", "))
        end
        return text .. " – " .. (leg.measured and (L["%s gemessen"]):format(Clock(leg.secs)) or (L["ca. %s geschätzt"]):format(Clock(leg.secs)))
    elseif leg.kind == "boat" then
        local text = (L["%s nach %s"]):format(KIND[leg.mode] or KIND.boat, to)
        if leg.timed then
            text = text .. " – " .. (L["Abfahrt in %s, Fahrt %s"]):format(Clock(leg.wait), Clock(leg.ride))
        else
            text = text .. " – " .. (L["noch nicht gemessen: Ø %s Wartezeit, Fahrt %s"]):format(Clock(leg.wait), Clock(leg.ride))
        end
        if leg.from and leg.from.rough then text = text .. " |cff999999(" .. L["Eingang grob"] .. ")|r" end
        return text
    elseif leg.kind == "hearth" then
        local text = (L["Ruhestein nach %s"]):format(to)
        if (leg.left or 0) > 0 then text = text .. " – " .. (L["Abklingzeit noch %s"]):format(TT.Minutes(leg.left))
        else text = text .. " – " .. L["bereit"] end
        if leg.to and leg.to.rough then text = text .. " |cff999999(" .. L["Ort grob"] .. ")|r" end
        return text
    end
    return "?"
end

local SHORT = { walk = L["zu Fuß"], fly = L["Flug"], hearth = L["Ruhestein"] }
function TT.Summary(res)
    local parts = {}
    for _, leg in ipairs(res.legs) do
        local word = leg.kind == "boat" and (KIND[leg.mode] or KIND.boat) or SHORT[leg.kind] or "?"
        if parts[#parts] ~= word then parts[#parts + 1] = word end
    end
    return table.concat(parts, " → ")
end

---------------------------------------------------------------------
-- Karte und Welt
---------------------------------------------------------------------
function TT.ToWorld(map, x, y)
    if not (map and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not ok or type(cont) ~= "number" or type(pos) ~= "table" or not pos.GetXY then return nil end
    local ok2, wx, wy = pcall(pos.GetXY, pos)
    if not ok2 or type(wx) ~= "number" or type(wy) ~= "number" or Secret(wx) then return nil end
    return cont, wx, wy
end

function TT.ToMap(c, x, y)
    if not (c and x and y and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local function Try(override)
        local ok, map, pos = pcall(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(x, y), override)
        if not ok or type(pos) ~= "table" or not pos.GetXY then return nil end
        local ok2, u, v = pcall(pos.GetXY, pos)
        if not ok2 or type(u) ~= "number" or type(v) ~= "number" or u < 0 or u > 1 or v < 0 or v > 1 then return nil end
        map = type(map) == "number" and map or override
        if not map then return nil end
        return map, u, v
    end
    local map, u, v = Try(nil)
    if not map and CONT_MAP[c] then map, u, v = Try(CONT_MAP[c]) end
    return map, u, v
end

-- Wegpunkt zum ersten Ort, den man ansteuern muss
function TT.Waypoint(res)
    if type(res) ~= "table" then return false end
    local target
    for _, leg in ipairs(res.legs or {}) do
        if leg.kind == "walk" then target = leg.to; break end
    end
    if not target then return false end
    local map, x, y
    if target.kind == "dest" and target.map and target.mx then map, x, y = target.map, target.mx, target.my
    else map, x, y = TT.ToMap(target.c, target.x, target.y) end
    local title = PlaceName(target)
    if not map then
        ns.Print((L["%s: GuildPride kann den Ort nicht auf der Karte zeigen."]):format(title))
        return false
    end
    local N = ns.CraftNPC
    if N and N.Waypoint then N.Waypoint(map, x, y, title) end
    if N and N.OpenMap then N.OpenMap(map) end
    ns.Print((L["Wegpunkt: %s"]):format(title))
    return true
end

---------------------------------------------------------------------
-- Spiel: Position, Geschwindigkeit, Ruhestein
---------------------------------------------------------------------
function TT.Start()
    local T = ns.Transit
    local x, y, _, c
    if T and T.Position then x, y, _, c = T.Position() end
    if not (x and y and c) then return nil end
    return { c = c, x = x, y = y, name = L["Hier"] }
end

-- Laufen 7 m/s; auf dem Reittier gemessen und gemerkt
function TT.Speed()
    local store = Store("travelSpeed")
    local me = ns.Me()
    if GetUnitSpeed and IsMounted then
        local ok, _, run = pcall(GetUnitSpeed, "player")
        local okM, mounted = pcall(IsMounted)
        if ok and okM and mounted == true and type(run) == "number" and not Secret(run) and run > TT.WALK and run < 50 then
            store[me] = run
        end
    end
    local s = tonumber(store[me])
    return s and s > TT.WALK and s or TT.WALK
end

local function BindName()
    local ok, name = pcall(function() return GetBindLocation and GetBindLocation() end)
    if ok and type(name) == "string" and name ~= "" and not Secret(name) then return name end
    return nil
end

local function HasHearthstone()
    local f = C_Item and C_Item.GetItemCount
    if not f then return true end
    local ok, n = pcall(f, HEARTHSTONE)
    return not ok or type(n) ~= "number" or n > 0
end

-- Ort merken, an dem der Ruhestein landet
function TT.RecordHearth(name)
    local start = TT.Start()
    name = name or BindName()
    if not (start and name) then return false end
    Store("hearthSpot")[ns.Me()] = { name = name, c = start.c, x = start.x, y = start.y, t = time() }
    return true
end

-- Ruhestein: { c, x, y, name, left, rough } oder nil
function TT.Hearth()
    if not HasHearthstone() then return nil end
    local name = BindName()
    if not name then return nil end
    local left = 0
    local Q = ns.QoL
    if Q and Q.HearthLeft then
        local ok, v = pcall(Q.HearthLeft)
        if ok and type(v) == "number" then left = v end
    end
    local spot = Store("hearthSpot")[ns.Me()]
    if type(spot) == "table" and spot.name == name and spot.c and spot.x and spot.y then
        return { c = spot.c, x = spot.x, y = spot.y, name = name, left = left }
    end
    -- grob: Flugpunkt mit diesem Namen (englische Namen)
    local low = name:lower()
    for id, n in pairs(FlightData().nodes) do
        local short = tostring(n[4]):match("^([^,]+)") or n[4]
        if short:lower() == low then return { c = n[1], x = n[2], y = n[3], name = name, left = left, rough = true, node = id } end
    end
    return nil
end

function TT.Options()
    local B = ns.QuestBook
    local me = B and B.Me and B.Me() or {}
    return { faction = me.faction, class = me.class, known = TT.Known(), speed = TT.Speed(),
             now = ns.Transit and ns.Transit.Now and ns.Transit.Now() or GetServerTime(), hearth = TT.Hearth() }
end

---------------------------------------------------------------------
-- Dungeon- und Raid-Eingänge (Daten: Travel/GuildPrideDungeonEntrances.lua, mit Quellen)
---------------------------------------------------------------------
local function EntranceList()
    local d = ns.DungeonEntrances
    return type(d) == "table" and d or {}
end

local function EntranceKind(key)
    for _, e in ipairs(EntranceList()) do if e[1] == key then return e[2] end end
    return nil
end

-- Name der Instanz: Dungeon-Daten (mit Flügel), sonst Instanzliste, sonst der Schlüssel
function TT.InstanceName(key, kind)
    local D = ns.Dungeons
    local d = D and D.Get and D.Get(key)
    if d and D.Name then return D.Name(d) end
    local x = ns.Instances and ns.Instances.Find(kind or EntranceKind(key) or "dungeon", key)
    return x and x.name or tostring(key)
end

local function ZoneName(map)
    local ok, info = pcall(function() return C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map) end)
    if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" and not Secret(info.name) then return info.name end
    return nil
end

function TT.HasEntrance(key) return EntranceKind(key) ~= nil end

-- Ziele an den Eingängen: key = nil (alle) oder nur die einer Instanz. Eingänge in einer Hauptstadt
-- der anderen Fraktion bleiben in der Liste, sind aber markiert (hostile).
function TT.Entrances(key, faction)
    local out, count = {}, {}
    for _, e in ipairs(EntranceList()) do count[e[1]] = (count[e[1]] or 0) + 1 end
    for i, e in ipairs(EntranceList()) do
        if not key or e[1] == key then
            local c, x, y = TT.ToWorld(e[3], e[4], e[5])
            if c then
                local name = TT.InstanceName(e[1], e[2])
                if count[e[1]] > 1 then name = ("%s (%s)"):format(name, ZoneName(e[3]) or ("#" .. tostring(e[3]))) end
                out[#out + 1] = { key = "e:" .. i, kind = e[2] == "raid" and "raid" or "entrance", name = name, inst = e[1],
                    c = c, x = x, y = y, map = e[3], mx = e[4], my = e[5],
                    hostile = (faction ~= nil and e.faction ~= nil and e.faction ~= faction) or nil }
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

---------------------------------------------------------------------
-- Ziele
---------------------------------------------------------------------
-- { key, kind, name, c, x, y [, map, mx, my, rough] }
function TT.Targets(opts)
    opts = opts or TT.Options()
    local out = {}
    -- nächster Questgeber der Levelroute
    local R = ns.LevelRoute
    if R and R.Wanted and R.Wanted() and R.Next then
        local ok, list = pcall(R.Next, nil, nil, 1)
        local s = ok and type(list) == "table" and list[1]
        if s and s.map and s.x then
            local c, x, y = TT.ToWorld(s.map, s.x, s.y)
            local B = ns.QuestBook
            if c then
                out[#out + 1] = { key = "quest", kind = "quest", name = (s.giver or "?") .. ": " .. (B and B.Name and B.Name(s.id) or "?"),
                    c = c, x = x, y = y, map = s.map, mx = s.x, my = s.y }
            end
        end
    end
    -- eigener Kartenwegpunkt
    if C_Map and C_Map.GetUserWaypoint then
        local ok, wp = pcall(C_Map.GetUserWaypoint)
        if ok and type(wp) == "table" and type(wp.uiMapID) == "number" and type(wp.position) == "table" and wp.position.GetXY then
            local ok2, mx, my = pcall(wp.position.GetXY, wp.position)
            local c, x, y
            if ok2 then c, x, y = TT.ToWorld(wp.uiMapID, mx, my) end
            if c then out[#out + 1] = { key = "waypoint", kind = "waypoint", name = L["Dein Wegpunkt"], c = c, x = x, y = y, map = wp.uiMapID, mx = mx, my = my } end
        end
    end
    -- Flugpunkte
    local flights = {}
    for id, n in pairs(FlightData().nodes) do
        if TT.NodeUsable(id, opts) then flights[#flights + 1] = { key = "f:" .. id, kind = "flight", name = n[4], c = n[1], x = n[2], y = n[3] } end
    end
    table.sort(flights, function(a, b) return a.name < b.name end)
    -- Anleger
    local docks = {}
    for _, d in ipairs(TT.Docks()) do
        if not TT.DockHostile(d, opts.faction) then
            docks[#docks + 1] = { key = d.key, kind = "dock", name = d.name, c = d.c, x = d.x, y = d.y, rough = d.rough, mode = d.mode }
        end
    end
    -- Gebiete aus dem Questbuch (Mitte der Karte, grob)
    local zones = {}
    local data = ns.QuestData
    for _, z in ipairs(type(data) == "table" and data.zones or {}) do
        if z[2] then
            local c, x, y = TT.ToWorld(z[2], 0.5, 0.5)
            if c then
                local name = ns.QuestBook and ns.QuestBook.ZoneName and ns.QuestBook.ZoneName(z) or z[1]
                zones[#zones + 1] = { key = "z:" .. z[2], kind = "zone", name = name, c = c, x = x, y = y, map = z[2], mx = 0.5, my = 0.5, rough = true }
            end
        end
    end
    table.sort(zones, function(a, b) return a.name < b.name end)
    local entrances = TT.Entrances(nil, opts.faction)
    for _, list in ipairs({ flights, docks, entrances, zones }) do
        for _, t in ipairs(list) do out[#out + 1] = t end
    end
    return out
end

function TT.Filter(list, text)
    local q = strtrim(text or ""):lower()
    if q == "" then return list end
    local out = {}
    for _, t in ipairs(list) do
        if tostring(t.name):lower():find(q, 1, true) then out[#out + 1] = t end
    end
    return out
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local TARGET_KIND = { quest = L["Levelroute"], waypoint = L["Kartenwegpunkt"], flight = L["Flugpunkt"], dock = L["Anleger"], zone = L["Gebiet (Mitte)"],
    entrance = L["Dungeon-Eingang"], raid = L["Raid-Eingang"] }
local win, mode, target, results, targets = nil, "pick", nil, {}, {}

-- Zeilen für die Ergebnisse: { text, res } (res = Klick setzt Wegpunkt)
function TT.ResultLines(dest, list, speed)
    local lines = {}
    lines[#lines + 1] = { text = "|cffffd100" .. (L["Ziel: %s"]):format(tostring(dest.name)) .. "|r" .. (dest.rough and (" |cff999999(" .. L["Ort grob"] .. ")|r") or "") }
    if #list == 0 then
        lines[#lines + 1] = { text = L["Kein Weg gefunden – anderer Kontinent ohne bekannte Verbindung?"] }
        return lines
    end
    for i, res in ipairs(list) do
        local head = ("|cffffd100%d.|r %s – |cff40ff40%s|r"):format(i, TT.Summary(res), TT.Minutes(res.total))
        if i == 1 then head = head .. "  |cff40ff40" .. L["schnellster Weg"] .. "|r" end
        lines[#lines + 1] = { text = head, res = res }
        for _, leg in ipairs(res.legs) do lines[#lines + 1] = { text = "      " .. TT.LegText(leg, speed), res = res } end
    end
    return lines
end

local function Paint()
    if not win then return end
    local lines = {}
    if mode == "pick" then
        win.title:SetText(L["Reisezeit-Rechner"])
        win.sub:SetText(L["Ziel wählen – GuildPride vergleicht Flug, Schiff, Ruhestein und zu Fuß."])
        for i, t in ipairs(targets) do
            lines[i] = ("%s  |cff888888%s%s%s|r"):format(tostring(t.name), TARGET_KIND[t.kind] or "", t.rough and (" · " .. L["grob"]) or "",
                t.hostile and (" · " .. L["Stadt der anderen Fraktion"]) or "")
        end
        win.empty:SetText(L["Kein Ziel gefunden."])
        win.back:Hide()
    else
        win.title:SetText(L["Reisezeit-Rechner"])
        win.sub:SetText(L["Alles Schätzungen (Luftlinie, Fahrpläne, Flugzeiten) – Klick auf einen Weg setzt den Wegpunkt."])
        for i, l in ipairs(results) do lines[i] = l.text end
        win.back:Show()
    end
    win:SetLines(lines)
end

function TT.Calculate(dest)
    local start = TT.Start()
    if not start then
        ns.Print(L["Reisezeit: Hier kennt das Spiel deine Position nicht (Dungeon?)."])
        return nil
    end
    local opts = TT.Options()
    local list = TT.Compare(start, dest, opts)
    return TT.ResultLines(dest, list, opts.speed), list
end

local function Choose(t)
    local lines = TT.Calculate(t)
    if not lines then return end
    target, results, mode = t, lines, "result"
    win.offset = 0
    Paint()
end

local function Build()
    win = ns.ListWindow({ name = "GuildPrideTravel", title = L["Reisezeit-Rechner"], rows = 16, width = 640 })
    local box = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    box:SetSize(470, 22); box:SetPoint("TOPLEFT", 20, win.bottomY); box:SetAutoFocus(false); box:SetMaxLetters(40)
    if ns.SkinEditBox then ns.SkinEditBox(box) end
    box:SetScript("OnTextChanged", function()
        if mode ~= "pick" then mode = "pick" end
        targets = TT.Filter(TT.Targets(), box:GetText())
        win.offset = 0
        Paint()
    end)
    box:SetScript("OnEscapePressed", function() win:Hide() end)
    box:SetScript("OnEnterPressed", function() if mode == "pick" and targets[1] then Choose(targets[1]) end end)
    win.box = box
    local back = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    back:SetSize(120, 22); back:SetPoint("LEFT", box, "RIGHT", 12, 0); back:SetText(L["Zurück"])
    if ns.SkinButton then ns.SkinButton(back) end
    back:SetScript("OnClick", function() mode = "pick"; win.offset = 0; Paint() end)
    win.back = back
    for i, row in ipairs(win.rows) do
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function()
            local k = i + win.offset
            if mode == "pick" then
                if targets[k] then Choose(targets[k]) end
            elseif results[k] and results[k].res then
                TT.Waypoint(results[k].res)
            end
        end)
    end
    win:SetScript("OnShow", function() win.offset = 0 end)
end

function TT.Toggle(on, text)
    if not TT.Wanted() then
        ns.Print(L["Der Reisezeit-Rechner ist aus (Einstellungen › Komfort)."])
        return
    end
    if not win then Build() end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if not on then return end
    mode = "pick"
    targets = TT.Filter(TT.Targets(), text)
    win.box:SetText(text or "")
    Paint()
end
TT.Window = function() return win end

-- Direkt zu einem Ort auf der Karte rechnen (z. B. Questgeber aus der Levelroute)
function TT.OpenToMap(map, x, y, name)
    if not TT.Wanted() then return TT.Toggle(true) end
    local c, wx, wy = TT.ToWorld(map, x, y)
    if not c then
        ns.Print((L["%s: GuildPride kann den Ort nicht auf der Karte zeigen."]):format(tostring(name)))
        return
    end
    TT.Toggle(true)
    Choose({ key = "map", kind = "quest", name = name, c = c, x = wx, y = wy, map = map, mx = x, my = y })
end

-- Zum Eingang eines Dungeons oder Raids rechnen (Knopf „Reisezeit dorthin“ im Dungeon-Reiter).
-- Mehrere Eingänge (Schwarzfelsspitze): der mit dem schnellsten Weg. true, wenn gerechnet wird.
function TT.OpenToDungeon(key)
    if not TT.Wanted() then TT.Toggle(true); return false end
    local name = TT.InstanceName(key)
    if not TT.HasEntrance(key) then
        ns.Print((L["%s: Für diesen Eingang hat GuildPride keine belegten Koordinaten."]):format(name))
        return false
    end
    local opts = TT.Options()
    local list = TT.Entrances(key, opts.faction)
    if #list == 0 then
        ns.Print((L["%s: GuildPride kann den Ort nicht auf der Karte zeigen."]):format(name))
        return false
    end
    local pick, best = list[1], nil
    local start = #list > 1 and TT.Start()
    if start then
        for _, t in ipairs(list) do
            local r = TT.Compare(start, t, opts)[1]
            if r and (not best or r.total < best) then best, pick = r.total, t end
        end
    end
    TT.Toggle(true)
    Choose(pick)
    return true
end

-- Selbsttest: lassen sich die Eingänge (Kartenpunkte) in Weltkoordinaten umrechnen?
function TT.EntranceCheck()
    local ST = ns.SelfTest
    local missing = ST.MissingFns({ "C_Map.GetWorldPosFromMapPos" })
    if #missing > 0 or not CreateVector2D then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(missing, ", ")) end
    local bad, n = {}, 0
    for _, e in ipairs(EntranceList()) do
        n = n + 1
        if not TT.ToWorld(e[3], e[4], e[5]) then bad[#bad + 1] = ("%s (%d)"):format(tostring(e[1]), e[3]) end
    end
    if #bad == 0 then return ST.OK, (L["%d Eingänge umgerechnet"]):format(n) end
    return ST.MISSING, { (L["%d von %d Eingängen ohne Weltkoordinaten"]):format(#bad, n), table.concat(bad, ", ") }
end
if ns.SelfTest and ns.SelfTest.Add then
    ns.SelfTest.Add("entrances", L["Reisezeit: Dungeon-Eingänge lassen sich auf die Weltkarte umrechnen"], TT.EntranceCheck)
end

---------------------------------------------------------------------
-- Lernen: Flugkarte, Ruhestein gesetzt oder benutzt
---------------------------------------------------------------------
local hearthCast
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "TAXIMAP_OPENED", "HEARTHSTONE_BOUND", "PLAYER_ENTERING_WORLD")
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player") end
ev:SetScript("OnEvent", function(_, event, unit, _, spell)
    if event == "TAXIMAP_OPENED" then
        if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Try(TT.LearnTaxi) end) else ns.Try(TT.LearnTaxi) end
    elseif event == "HEARTHSTONE_BOUND" then
        -- der neue Bindeort steht erst kurz danach bereit
        C_Timer.After(1, function() ns.Try(TT.RecordHearth) end)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit == "player" and spell == HEARTH_SPELL and not Secret(spell) then
            hearthCast = GetTime()
            -- ohne Ladebildschirm (gleicher Kontinent, nah) steht man nach kurzer Zeit am Ziel
            C_Timer.After(4, function()
                if not (hearthCast and GetTime() - hearthCast < 60) then return end
                local ok, saved = ns.Try(TT.RecordHearth)
                if ok and saved then hearthCast = nil end
            end)
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if hearthCast and GetTime() - hearthCast < 120 then
            C_Timer.After(2, function() if hearthCast then ns.Try(TT.RecordHearth); hearthCast = nil end end)
        end
    end
end)

ns.Command({ "reise", "reisezeit", "travel" }, function(rest) TT.Toggle(true, rest ~= "" and rest or nil) end)
