-- GuildPride Handwerk: günstigste Route 1–300 mit den Auktionspreisen, die GuildPride kennt
-- Für jeden Fertigkeitspunkt das Rezept mit den kleinsten erwarteten Kosten (Zutaten × Versuche je Punkt, dazu die
-- Lernkosten beim Wechsel). Auswahl: Rezepte vom Lehrer, Startrezepte (GuildPrideCraftRouteData.lua), Guide-Rezepte und
-- was dein Charakter schon kann. Punkte ohne bekannte Preise: Rezept der Standardroute.
-- Einzelschritte der Standardroute (Runenruten, Werkzeug) und Sonderschritte (Entzaubern) bleiben, wo sie sind.
-- Gespeichert: GuildPrideDB.craftCheap = true/nil (Knopf im Handwerk-Fenster). Nichts wird gesendet.
local ADDON, ns = ...
local L = ns.L
local Craft, G = ns.Craft, ns.CraftGuides

local R = {}
ns.CraftRoute = R

local MAX = 300
local CHANCE = { orange = 1, yellow = 0.75, green = 0.25 }   -- Punkt je Herstellung (Erfahrungswert)
local TTL = 600            -- Sekunden, dann mit neuen Preisen rechnen
local NO_PRICE = 1e9       -- Standardrezept ohne Preis: nur, wenn es gar nichts anderes gibt
local SWITCH = 100         -- kleiner Aufschlag je Rezeptwechsel (Kupfer), damit die Route nicht springt

local cache = {}           -- [Beruf] = { t, steps, info }

function R.On() return type(GuildPrideDB) == "table" and GuildPrideDB.craftCheap == true end
function R.Invalidate() cache = {} end
function R.Set(on)
    if type(GuildPrideDB) ~= "table" then return end
    GuildPrideDB.craftCheap = on and true or nil
    R.Invalidate()
    if Craft.Changed then Craft.Changed() end
end

-- Wie viele Herstellungen für den Punkt skill → skill+1? nil = das Rezept bringt hier nichts (zu früh oder grau)
function R.Tries(d, skill, learn)
    if not d or skill < (learn or d[1]) or skill >= d[5] then return nil end
    if skill < d[3] then return 1 / CHANCE.orange end
    if skill < d[4] then return 1 / CHANCE.yellow end
    return 1 / CHANCE.green
end

-- Alle Rezepte zur Auswahl: { { id, learn, cost (Lernkosten), r = { { Item, Anzahl } }, made, out, d, pattern, vendor } }
function R.Candidates(line)
    local data = ns.CraftRouteData and ns.CraftRouteData.lines[line] or {}
    local spells = ns.RecipeSkillData and ns.RecipeSkillData.spells or {}
    local me = Craft.Chars()[Craft.Me()]
    local known = type(me) == "table" and type(me.known) == "table" and me.known[line] or {}
    local list, at = {}, {}
    local function Add(id, learn, cost, made, out, r)
        local d = spells[id]
        if at[id] or not d or not r or #r == 0 or Craft.InGame(line, id) == false then return end
        local c = { id = id, d = d, learn = learn or d[1], cost = known[id] and 0 or cost or 0, r = r, made = made or 1, out = out }
        at[id] = c
        list[#list + 1] = c
    end
    for id, e in pairs(data) do
        local _, live = Craft.Reagents(id)
        local r = live and not live.guide and live.r
        if not r then
            r = {}
            for i = 1, #e[4], 2 do r[#r + 1] = { e[4][i], e[4][i + 1] } end
        end
        Add(id, e[1] < 0 and 1 or nil, math.max(0, e[1]), e[3], e[2] > 0 and e[2] or nil, r)
    end
    for id in pairs(known) do
        local r, c = Craft.Reagents(id)
        Add(id, 1, 0, c and c.made, c and c.out, r)
    end
    for _, s in ipairs(G.STEPS[line] or {}) do
        Add(s[3], s[1], 0, 1, nil, Craft.KnownReagents(s[3]))
        local c = at[s[3]]
        if c then
            if s[1] < c.learn then c.learn = s[1] end
            if s[5] then c.pattern, c.vendor = s[5], s[6] end
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list, at
end

-- Preis eines Items: kaufen oder mit einem Rezept desselben Berufs vorher selbst machen (Stoffballen, Schleifsteine …)
local function Pricer(list)
    local makers, memo = {}, {}
    for _, c in ipairs(list) do
        if c.out then
            makers[c.out] = makers[c.out] or {}
            table.insert(makers[c.out], c)
        end
    end
    local function Price(item, skill, depth)
        local best = memo[item]
        if best == nil then best = Craft.CheapestPrice(item) or false; memo[item] = best end
        if depth < 3 then
            for _, c in ipairs(makers[item] or {}) do
                if c.learn <= skill and not c.pattern then
                    local sum = 0
                    for _, x in ipairs(c.r) do
                        local p = x[1] ~= item and Price(x[1], skill, depth + 1)
                        if not p then sum = nil; break end
                        sum = sum + p * x[2]
                    end
                    if sum and (not best or sum / c.made < best) then best = sum / c.made end
                end
            end
        end
        return best
    end
    return function(c, skill)
        local sum = 0
        for _, x in ipairs(c.r) do
            local p = Price(x[1], skill, 0)
            if not p then return nil end
            sum = sum + p * x[2]
        end
        return sum
    end
end

-- Rechnet die Route: Schritte (wie G.Steps) und { priced = Punkte mit Preis, points = Punkte, cost, standard = Kosten der Standardroute oder nil }
function R.Compute(line)
    local std = G.STEPS[line]
    if not std or #std == 0 then return nil end
    local list, at = R.Candidates(line)
    local unit = Pricer(list)
    local fixed, guide, gap = {}, {}, {}      -- [Stufe] = Standardschritt
    for _, s in ipairs(std) do
        for k = s[1], s[2] - 1 do
            guide[k] = guide[k] or s
            if s[2] - s[1] == 1 then fixed[k] = s end
        end
    end
    for _, s in ipairs(G.EXTRA[line] or {}) do for k = s[1], s[2] - 1 do gap[k] = true end end

    local info = { priced = 0, points = 0, cost = 0 }
    local standard = 0
    local best, bestRow = 0, nil       -- billigster Weg bis hierher: Kosten, letzte Zeile
    local prev = {}                    -- [Rezept] = Zeile der vorigen Stufe
    for k = 1, MAX - 1 do
        local rows = {}
        local function Try(id, cost, switch, tries, priced)
            local stay = prev[id]
            local a, b = stay and stay.total, best + switch
            local from = bestRow
            if a and a <= b then b, from = a, stay end
            rows[id] = { id = id, total = b + cost, cost = cost, tries = tries, priced = priced, from = from, k = k }
        end
        local g = guide[k]
        if not gap[k] then
            if fixed[k] and fixed[k][3] then
                Try(fixed[k][3], 0, 0, fixed[k][4], false)
            else
                info.points = info.points + 1
                for _, c in ipairs(list) do
                    local tries = R.Tries(c.d, k, c.learn)
                    local u = tries and unit(c, k)
                    if u then Try(c.id, u * tries, SWITCH + c.cost, tries, true) end
                end
                if g and g[3] and not rows[g[3]] then
                    Try(g[3], NO_PRICE, SWITCH, g[4] / math.max(1, g[2] - g[1]), false)
                end
                -- Vergleich: was kostet der Punkt auf der Standardroute?
                local c = g and at[g[3]]
                local u = c and unit(c, k)
                if standard and u then standard = standard + u * (R.Tries(c.d, k, c.learn) or 1 / CHANCE.green) else standard = nil end
            end
        end
        local low
        for _, row in pairs(rows) do
            if not low or row.total < low.total or (row.total == low.total and row.id < low.id) then low = row end
        end
        if low then best, bestRow = low.total, low end
        prev = rows
    end

    -- Rückwärts einsammeln, gleiche Rezepte zusammenfassen
    local chain = {}
    local row = bestRow
    while row do table.insert(chain, 1, row); row = row.from end
    local steps = {}
    for _, x in ipairs(chain) do
        if x.priced then info.priced = info.priced + 1; info.cost = info.cost + x.cost end
        local s = steps[#steps]
        if s and s.spell == x.id and s.to == x.k and not fixed[x.k] then
            s.to, s.tries = x.k + 1, s.tries + x.tries
        else
            local c = at[x.id]
            steps[#steps + 1] = { from = x.k, to = x.k + 1, spell = x.id, tries = x.tries, pattern = c and c.pattern, vendor = c and c.vendor }
        end
    end
    for _, s in ipairs(steps) do s.count = math.max(1, math.ceil(s.tries - 0.001)); s.tries = nil end
    for _, s in ipairs(G.EXTRA[line] or {}) do steps[#steps + 1] = { from = s[1], to = s[2], text = G.Lang(s) } end
    table.sort(steps, function(a, b) return a.from < b.from end)
    info.standard = standard
    return steps, info
end

local function Get(line)
    if not G.STEPS[line] then return nil end
    local now = GetTime and GetTime() or 0
    local c = cache[line]
    if not c or now - c.t > TTL then
        local steps, info = R.Compute(line)
        c = { t = now, steps = steps, info = info }
        cache[line] = c
    end
    return c
end

-- Schritte der günstigsten Route; nil = Standardroute nehmen (Sammelberuf oder kein einziger Preis bekannt)
function R.Steps(line)
    local c = Get(line)
    if not c or not c.steps or c.info.priced == 0 then return nil end
    return c.steps
end

-- Kurztext: was bringt die Route?
function R.Summary(line)
    local c = Get(line)
    local i = c and c.info
    if not i or i.cost <= 0 then return (L["%s: noch keine Preise bekannt – die Standardroute bleibt. Scanne einmal das Auktionshaus."]):format(G.Name(line)) end
    local money = ns.AH and ns.AH.Money or tostring
    local text = (L["Günstigste Route für %s: etwa %s von 1 bis 300."]):format(G.Name(line), money(math.floor(i.cost + 0.5)))
    local save = i.standard and i.standard - i.cost or 0
    if i.priced < i.points then
        text = text .. " " .. (L["Für %d von %d Punkten fehlen Preise, dort gilt die Standardroute."]):format(i.points - i.priced, i.points)
    elseif save >= 1 then
        text = text .. " " .. (L["Das spart etwa %s gegenüber der Standardroute."]):format(money(math.floor(save + 0.5)))
    end
    return text
end
