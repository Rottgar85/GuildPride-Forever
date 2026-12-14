-- GuildPride Intelligence: Module, Datenadapter und Regeln (Kern: Core/GuildPrideIntel.lua)
-- Jedes Fachmodul bleibt zuständig für seine Daten; hier wird nur gelesen. Ein Adapter gibt die Daten eines
-- Moduls so zurück, wie das Modul sie schon führt (keine Kopien großer Tabellen). Regeln verbinden Module:
-- Was eine Quelle des Tagesplaners schon meldet, kommt über die Brücke „planner“ und wird nicht doppelt gebaut.
-- Muss nach allen Fachmodulen geladen sein (Ende der TOC vor Scales).
local ADDON, ns = ...
local L = ns.L
local I = ns.Intel
if not I then return end

local DAY = 86400
local function M(name) return ns[name] end
local function Has(name) return function() return ns[name] ~= nil end end
local function W(name) return function() local m = ns[name]; return m ~= nil and (not m.Wanted or m.Wanted()) end end
local function Opt(key) return function() return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end end
local function Short(name) return Ambiguate and Ambiguate(tostring(name), "none") or tostring(name) end
local function OpenTab(key) return function() if ns.Planner and ns.Planner.OpenTabKey then ns.Planner.OpenTabKey(key) end end end
local function ItemName(id)
    local name = ns.ItemInfo and ns.ItemInfo(id)
    return type(name) == "string" and name or (L["Gegenstand %d"]):format(tonumber(id) or 0)
end
local function Tbl(v) return type(v) == "table" and v or {} end

---------------------------------------------------------------------
-- Module (Reihenfolge = Anzeige in den Einstellungen)
---------------------------------------------------------------------
for _, m in ipairs({
    { key = "planner",     label = L["Tagesplaner"],         area = "personal", present = Has("Planner"), wanted = W("Planner") },
    { key = "twinks",      label = L["Charaktere"],          area = "personal", present = Has("Twinks") },
    { key = "craft",       label = L["Handwerk"],            area = "economy",  present = Has("Craft") },
    { key = "lockouts",    label = L["Instanz-IDs"],         area = "raid",     present = Has("Lockouts"), wanted = W("Lockouts") },
    { key = "craftcd",     label = L["Abklingzeiten"],       area = "personal", present = Has("CraftCooldowns"), wanted = W("CraftCooldowns"), deps = { "craft" } },
    { key = "loadouts",    label = L["Ausrüstungssets"],     area = "personal", present = Has("Loadouts"), wanted = W("Loadouts") },
    { key = "logistics",   label = L["Twink-Logistik"],      area = "economy",  present = Has("Logistics"), wanted = W("Logistics"), deps = { "craft" } },
    { key = "collections", label = L["Sammelziele"],         area = "world",    present = Has("Collections"), wanted = W("Collections") },
    { key = "events",      label = L["Events"],              area = "raid",     present = Has("Today") },
    { key = "ready",       label = L["Raid-Bereitschaft"],   area = "raid",     present = Has("Ready"), wanted = Opt("raidReady") },
    { key = "bossnotes",   label = L["Boss-Notizen"],        area = "raid",     present = Has("BossNotes"), wanted = Opt("bossNotes") },
    { key = "stock",       label = L["Materialliste"],       area = "guild",    present = Has("Stock") },
    { key = "orders",      label = L["Gildenaufträge"],      area = "guild",    present = function() return ns.AH ~= nil and ns.AH.Orders ~= nil end, deps = { "craft" } },
    { key = "goals",       label = L["Ziele"],               area = "guild",    present = Has("Goals") },
    { key = "ah",          label = L["Auktionshaus"],        area = "economy",  present = function() return ns.AH ~= nil and ns.AH.PriceFor ~= nil end,
      wanted = function() return not ns.TierAllows or ns.TierAllows("max") end },
}) do I.RegisterModule(m) end

---------------------------------------------------------------------
-- Datenadapter: geben vorhandene Strukturen zurück (keine Kopien)
---------------------------------------------------------------------
-- Charaktere: einheitliches Modell aus Twink-Übersicht, Handwerk, Instanz-IDs, Sets und Logistik
function I.Characters(now)
    now = now or GetServerTime()
    local out, by = {}, {}
    local function Get(name)
        if type(name) ~= "string" or name == "" then return nil end
        local c = by[name]
        if not c then
            c = { name = name, profs = {}, lockouts = 0, sets = 0, transfersOut = 0, transfersIn = 0, cdsReady = 0 }
            by[name] = c; out[#out + 1] = c
        end
        return c
    end
    for name, e in pairs(Tbl(type(GuildPrideDB) == "table" and GuildPrideDB.twinkInfo)) do
        local c = type(e) == "table" and Get(name)
        if c then
            c.class, c.level, c.money = e.class, ns.Bounded(e.level, 1, 100), ns.Bounded(e.money, 0)
            c.rest, c.zone, c.mail = ns.Bounded(e.rest, 0, 200), e.zone, type(e.mail) == "table" and e.mail or nil
            c.t = ns.Bounded(e.t, 1)
            if type(e.tal) == "table" then
                local tal = {}
                for i = 1, math.min(4, #e.tal) do tal[i] = ns.Bounded(e.tal[i], 0, 100) or 0 end
                c.tal = tal
            end
        end
    end
    -- Questbuch: erledigt/gesamt über alle Gebiete (Stand vom letzten Speichern)
    for name, sum in pairs(Tbl(type(GuildPrideDB) == "table" and GuildPrideDB.questBookSum)) do
        local c = type(sum) == "table" and type(sum.zones) == "table" and Get(name)
        if c then
            local d, n = 0, 0
            for _, z in pairs(sum.zones) do
                if type(z) == "table" then d, n = d + (tonumber(z[1]) or 0), n + (tonumber(z[2]) or 0) end
            end
            if n > 0 then c.quests = { done = d, total = n } end
        end
    end
    local Craft = M("Craft")
    for name, e in pairs(Tbl(Craft and Craft.Chars())) do
        local c = type(e) == "table" and Get(name)
        if c then
            c.level = c.level or ns.Bounded(e.level, 1, 100)
            local ct = ns.Bounded(e.t, 1)
            if ct and (not c.t or ct > c.t) then c.t = ct end
            for line, p in pairs(Tbl(e.profs)) do
                if type(p) == "table" then
                    c.profs[#c.profs + 1] = { line = line, name = p.name, skill = ns.Bounded(p.skill, 0), max = ns.Bounded(p.max, 0) }
                end
            end
            table.sort(c.profs, function(a, b) return tostring(a.name) < tostring(b.name) end)
        end
    end
    local Lk = M("Lockouts")
    if Lk and Lk.Wanted() then
        for _, ch in ipairs(Lk.Chars()) do
            local c = Get(ch.name)
            if c and ch.c then c.lockouts = #(Lk.Active(ch.c, now)) end
        end
    end
    local Lo = M("Loadouts")
    if Lo and Lo.Wanted() then
        for name, e in pairs(Tbl(Lo.DB().chars)) do
            local c = type(e) == "table" and Get(name)
            if c then c.sets = #Tbl(e.sets) end
        end
    end
    local Lg = M("Logistics")
    if Lg and Lg.Wanted() then
        for _, x in ipairs(Lg.OpenTransfers()) do
            local f, t = Get(x.from), Get(x.to)
            if f then f.transfersOut = f.transfersOut + 1 end
            if t then t.transfersIn = t.transfersIn + 1 end
        end
    end
    local CD = M("CraftCooldowns")
    if CD then
        for _, x in ipairs(CD.List()) do
            local c = (tonumber(x.readyAt) or now + 1) <= now and Get(x.name)
            if c then c.cdsReady = c.cdsReady + 1 end
        end
    end
    local me = ns.Me and ns.Me()
    for _, c in ipairs(out) do
        c.me = c.name == me
        c.quality = c.me and I.Q.fact or I.AgeQuality(c.t, now)
    end
    table.sort(out, function(a, b)
        if a.me ~= b.me then return a.me end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return a.name < b.name
    end)
    return out
end

I.RegisterAdapter({ key = "chars", module = "twinks", label = L["Charaktere"], get = function(ctx) return I.Characters(ctx.now) end })
I.RegisterAdapter({ key = "events", module = "events", label = L["Events"],
    get = function(ctx) return ns.Today.Upcoming(ctx.now, 7 * DAY) end })
I.RegisterAdapter({ key = "lockouts", module = "lockouts", label = L["Instanz-IDs"], get = function() return ns.Lockouts end })
I.RegisterAdapter({ key = "logistics", module = "logistics", label = L["Twink-Logistik"], get = function() return ns.Logistics end })
I.RegisterAdapter({ key = "ready", module = "ready", label = L["Raid-Bereitschaft"], get = function() return ns.Ready.Status() end })
I.RegisterAdapter({ key = "bossnotes", module = "bossnotes", label = L["Boss-Notizen"], get = function() return ns.BossNotes end })
I.RegisterAdapter({ key = "stock", module = "stock", label = L["Materialliste"], get = function() return ns.Stock.List() end })
I.RegisterAdapter({ key = "orders", module = "orders", label = L["Gildenaufträge"], get = function(ctx) return ns.AH.Orders(ctx.now) end })
I.RegisterAdapter({ key = "craft", module = "craft", label = L["Handwerk"], get = function() return ns.Craft end })
I.RegisterAdapter({ key = "prices", module = "ah", label = L["Auktionspreise"], get = function() return ns.AH end })
I.RegisterAdapter({ key = "planner", module = "planner", label = L["Tagesplaner"], get = function() return ns.Planner end })

---------------------------------------------------------------------
-- Brücke zum Tagesplaner: alle Quellen außer der von Intelligence selbst (kein Kreis)
---------------------------------------------------------------------
local KIND_AREA = { event = "raid", today = "personal", quest = "personal", dungeon = "personal", craft = "personal",
                    goal = "guild", rare = "world", upgrade = "personal", rep = "world" }
I.KIND_AREA = KIND_AREA
I.RegisterRule({ id = "planner.bridge", module = "planner", area = "personal", base = 0, heavy = true, sources = { "planner" },
    name = L["Tagesplaner-Quellen"], desc = L["Übernimmt, was die Quellen des Tagesplaners melden (Events, Quests, Berufe, Instanz-IDs …)."],
    eval = function(ctx, emit)
        local P = ctx.get("planner")
        local pctx = P.Context()
        pctx.now = ctx.now
        for _, s in ipairs(P.AllSources()) do
            if s[1] ~= "intel" and P.SourceOn(s[1]) and (not s[3] or not ns.TierAllows or ns.TierAllows(s[3])) then
                ns.Try(s[2], function(e)
                    if type(e) ~= "table" or type(e.text) ~= "string" or (e.id and P.IsDone(e.id)) then return end
                    local prio = tonumber(e.prio) or 50
                    -- Planer-Rang (klein = dringend) → Grundpunkte 70 - Rang (0–60); Rang ≤ 15 gilt als „heute“
                    emit({ key = e.id or ("auto:" .. tostring(e.kind) .. ":" .. e.text:gsub("%d+", "#")),
                           title = e.text, desc = e.sub, char = e.char, open = e.click, area = KIND_AREA[e.kind] or "personal",
                           base = math.max(0, math.min(60, 70 - prio)), must = prio <= 15,
                           fp = e.id and e.text or nil, reasons = { (L["aus dem Tagesplaner (%s)"]):format(s.label or s[1]) } })
                end, pctx)
            end
        end
    end })

---------------------------------------------------------------------
-- Persönlich
---------------------------------------------------------------------
I.RegisterRule({ id = "mail.expiring", module = "twinks", area = "personal", base = 25, sources = { "chars" },
    name = L["Post läuft ab"], desc = L["Post mit Inhalt verfällt bald auf einem Charakter (Stand vom letzten Briefkasten-Besuch)."],
    eval = function(ctx, emit)
        for _, c in ipairs(ctx.get("chars")) do
            local exp = c.mail and ns.Bounded(c.mail.exp, 1)
            if exp and exp > ctx.now and exp - ctx.now <= 3 * DAY then
                emit({ key = c.name, char = c.name, due = exp, effort = 5, quality = c.quality, fp = tostring(exp),
                       title = (L["Post abholen: %s"]):format(Short(c.name)),
                       desc = (L["%d Briefe mit Inhalt, der erste verfällt in %s."]):format(ns.Bounded(c.mail.n, 0) or 0, ns.Countdown(exp - ctx.now)),
                       open = function() if ns.Twinks then ns.Twinks.Open() end end })
            end
        end
    end })

I.RegisterRule({ id = "craft.rankcap", module = "craft", area = "personal", base = 20, sources = { "chars" },
    name = L["Beruf am Rang-Limit (Twinks)"], desc = L["Ein Beruf eines anderen Charakters steht am Limit seines Rangs."],
    eval = function(ctx, emit)
        for _, c in ipairs(ctx.get("chars")) do
            if not c.me then   -- der eingeloggte Charakter kommt schon über den Tagesplaner
                for _, p in ipairs(c.profs) do
                    if p.skill and p.max and p.max > 0 and p.max < 300 and p.skill >= p.max then
                        emit({ key = c.name .. ":" .. tostring(p.line), char = c.name, effort = 10, quality = c.quality,
                               fp = p.skill .. "/" .. p.max,
                               title = (L["%s: %s am Limit (%d/%d)"]):format(Short(c.name), tostring(p.name or "?"), p.skill, p.max),
                               desc = L["Beim Lehrer den nächsten Rang lernen, sonst gibt es keine Punkte mehr."],
                               open = function() if SlashCmdList and SlashCmdList.GUILDPRIDE then SlashCmdList.GUILDPRIDE("handwerk") end end })
                    end
                end
            end
        end
    end })

I.RegisterRule({ id = "rest.full", module = "twinks", area = "personal", base = 5, sources = { "chars" },
    name = L["Ruhebonus voll"], desc = L["Ein Charakter unter der Höchststufe hat den vollen Ruhebonus (anderthalb Stufen) angesammelt."],
    eval = function(ctx, emit)
        for _, c in ipairs(ctx.get("chars")) do
            if not c.me and c.rest and c.rest >= 150 and c.level and c.level < 60 then
                emit({ key = c.name, char = c.name, quality = c.quality, fp = tostring(c.level),
                       title = (L["%s: Ruhebonus ist voll"]):format(Short(c.name)),
                       desc = L["Weiteres Ausruhen bringt nichts mehr – der Charakter kann spielen."],
                       open = function() if ns.Twinks then ns.Twinks.Open() end end })
            end
        end
    end })

I.RegisterRule({ id = "data.stale", module = "twinks", area = "warn", base = 10, sources = { "chars" },
    name = L["Veraltete Charakterdaten"], desc = L["Ein Charakter, für den Lieferungen geplant sind, war lange nicht eingeloggt."],
    eval = function(ctx, emit)
        for _, c in ipairs(ctx.get("chars")) do
            if c.quality == I.Q.stale and (c.transfersOut > 0 or c.transfersIn > 0 or c.lockouts > 0) then
                emit({ key = c.name, char = c.name, quality = I.Q.stale, fp = tostring(c.t),
                       title = (L["Daten von %s sind alt"]):format(Short(c.name)),
                       desc = (L["Zuletzt eingeloggt: %s. Einmal einloggen aktualisiert Bestand, Post und Instanz-IDs."]):format(ns.FormatDate(c.t or 0, "short")),
                       open = function() if ns.Twinks then ns.Twinks.Open() end end })
            end
        end
    end })

---------------------------------------------------------------------
-- Raid
---------------------------------------------------------------------
local function GroupEvent(e) return type(e) == "table" and (e.kind == "raid" or e.kind == "dungeon") and e.inst end
local function InstName(e)
    local x = ns.Instances and ns.Instances.Find and ns.Instances.Find(e.kind, e.inst)
    return x and (x.name or x.key) or tostring(e.inst)
end

-- Vor einem Event mit Zusage: Haltbarkeit, Tränke/Elixiere, Buff-Food des eingeloggten Charakters
I.RegisterRule({ id = "raid.prep", module = "ready", area = "raid", base = 25, sources = { "events", "ready" },
    name = L["Raid-Vorbereitung"], desc = L["Du hast für ein Event in den nächsten 48 Stunden zugesagt, aber Reparatur oder Verbrauchsgüter fehlen."],
    eval = function(ctx, emit)
        for _, e in ipairs(ctx.get("events")) do
            local s = type(e.signups) == "table" and e.signups[ctx.me]
            if GroupEvent(e) and s and s.s == "yes" and e.t - ctx.now <= 2 * DAY then
                local st = ctx.get("ready")   -- Taschen und Haltbarkeit erst lesen, wenn ein Event ansteht
                if type(st) ~= "table" then return end
                local miss = {}
                local dur = ns.Bounded(st.dur, 0, 100)
                if dur and dur < 50 then miss[#miss + 1] = (L["Haltbarkeit %d %%"]):format(dur) end
                if ns.Bounded(st.pots, 0) == 0 and ns.Bounded(st.elix, 0) == 0 then miss[#miss + 1] = L["keine Tränke oder Elixiere"] end
                if ns.Bounded(st.foods, 0) == 0 then miss[#miss + 1] = L["kein Buff-Food"] end
                if #miss > 0 then
                    emit({ key = e.id or e.title, char = ctx.me, due = e.t, eventNear = true, effort = 15, benefit = 2,
                           fp = table.concat(miss, ","),
                           title = (L["Vorbereiten für %s"]):format(ns.Clean(e.title, 40)),
                           desc = table.concat(miss, " · "), reasons = { (L["Zusage für %s"]):format(ns.FormatDate(e.t, "short")) },
                           open = function()
                               if ns.Prep and ns.Prep.Open then ns.Prep.Open()
                               elseif ns.Ready and ns.Ready.Open then ns.Ready.Open(true) end
                           end })
                end
                break   -- nur das nächste Event
            end
        end
    end })

-- Rollenlücken: Zusagen je Rolle gegen den Bedarf der Gruppengröße (ns.Instances.Need)
I.RegisterRule({ id = "raid.roles", module = "events", area = "raid", base = 20, sources = { "events" },
    name = L["Rollenlücken bei Events"], desc = L["Zusagen je Rolle im Vergleich zum Bedarf der Instanz. Nur für Offiziere und den Ersteller des Events."],
    eval = function(ctx, emit)
        local Inst = ns.Instances
        if not (Inst and Inst.Find and Inst.Need) then return end
        local officer = ns.IsOfficer and ns.IsOfficer()
        for _, e in ipairs(ctx.get("events")) do
            local x = GroupEvent(e) and Inst.Find(e.kind, e.inst)
            if x and (officer or e.creator == ctx.me) then
                local need = Inst.Need(tonumber(x.size) or 5)
                local have, unknown, yes = { TANK = 0, HEALER = 0, DAMAGER = 0 }, 0, 0
                for _, s in pairs(Tbl(e.signups)) do
                    if type(s) == "table" and s.s == "yes" then
                        yes = yes + 1
                        if have[s.r] then have[s.r] = have[s.r] + 1 else unknown = unknown + 1 end
                    end
                end
                local gaps = {}
                for _, r in ipairs({ "TANK", "HEALER" }) do
                    local miss = need[r] - have[r]
                    if miss > 0 then gaps[#gaps + 1] = (L["%d %s"]):format(miss, r == "TANK" and L["Tank(s)"] or L["Heiler"]) end
                end
                if #gaps > 0 then
                    emit({ key = e.id or e.title, due = e.t, eventNear = e.t - ctx.now <= 2 * DAY, effort = 10, benefit = 2,
                           area = "raid", fp = table.concat(gaps, ",") .. "|" .. yes,
                           quality = unknown > 0 and I.Q.estimate or I.Q.fact,
                           title = (L["%s: es fehlen %s"]):format(ns.Clean(e.title, 40), table.concat(gaps, ", ")),
                           desc = (L["%d Zusagen für %s (%d Plätze)"]):format(yes, InstName(e), tonumber(x.size) or 5)
                               .. (unknown > 0 and (" · " .. (L["%d ohne Rolle – könnten die Lücke füllen"]):format(unknown)) or ""),
                           open = OpenTab("30") })
                end
            end
        end
    end })

-- Instanz-ID schon vergeben: geplanter Raid in eine Instanz, in der ein eigener Charakter gespeichert ist
I.RegisterRule({ id = "raid.lockout", module = "lockouts", area = "raid", base = 25, sources = { "events", "lockouts" },
    name = L["Event und Instanz-ID"], desc = L["Ein eigener Charakter mit Zusage ist für die Instanz des Events schon gespeichert."],
    eval = function(ctx, emit)
        local Lk = ctx.get("lockouts")
        local mine = {}
        for _, ch in ipairs(Lk.Chars()) do
            local _, by = Lk.Active(ch.c, ctx.now)
            mine[ch.name] = by
        end
        for _, e in ipairs(ctx.get("events")) do
            if GroupEvent(e) then
                for name, by in pairs(mine) do
                    local lock = by[e.inst]
                    local s = Tbl(e.signups)[name]
                    if lock and type(s) == "table" and s.s == "yes" and lock.exp > e.t then
                        emit({ key = (e.id or e.title) .. ":" .. name, char = name, due = e.t, eventNear = true, benefit = 3, must = e.t - ctx.now <= DAY,
                               fp = tostring(lock.exp),
                               title = (L["%s ist für %s schon gespeichert"]):format(Short(name), InstName(e)),
                               desc = (L["Event „%s“ am %s – die Sperre läuft erst in %s ab."]):format(ns.Clean(e.title, 40),
                                   ns.FormatDate(e.t, "short"), ns.Countdown(lock.exp - ctx.now)),
                               open = function() ns.Lockouts.Open(true) end })
                    end
                end
            end
        end
    end })

I.RegisterRule({ id = "raid.bossnotes", module = "bossnotes", area = "raid", base = 10, officer = true, sources = { "events", "bossnotes" },
    name = L["Taktik fehlt"], desc = L["Für die Instanz eines geplanten Events gibt es noch keine Boss-Notizen (nur Offiziere)."],
    eval = function(ctx, emit)
        local B, done = ctx.get("bossnotes"), {}
        for _, e in ipairs(ctx.get("events")) do
            if e.kind == "raid" and e.inst and not done[e.inst] then
                done[e.inst] = true
                local key = "r:" .. e.inst
                if #B.For(key) == 0 and #B.For(e.inst) == 0 then
                    emit({ key = e.inst, due = e.t, effort = 20, fp = e.inst,
                           title = (L["Boss-Notizen für %s schreiben"]):format(InstName(e)),
                           desc = (L["Event „%s“ am %s"]):format(ns.Clean(e.title, 40), ns.FormatDate(e.t, "short")),
                           open = function() B.Open(key) end })
                end
            end
        end
    end })

---------------------------------------------------------------------
-- Gilde
---------------------------------------------------------------------
-- Was die Materialliste sucht, liegt bei einem eigenen Charakter
I.RegisterRule({ id = "guild.stock", module = "stock", area = "guild", base = 20, sources = { "stock", "logistics" },
    name = L["Material für die Gilde"], desc = L["Die Materialliste der Gilde sucht etwas, das einer deiner Charaktere hat (nichts reserviert, Stand vom letzten Einloggen)."],
    eval = function(ctx, emit)
        local Lg = ctx.get("logistics")
        local chars = Lg.Chars()
        for _, g in ipairs(ctx.get("stock")) do
            if (g.open or 0) > 0 then
                local best, bestN = nil, 0
                for _, c in ipairs(chars) do
                    local n = Lg.Have(c, g.item)
                    if n > bestN then best, bestN = c, n end
                end
                if best then
                    local q = best == ctx.me and I.Q.fact or I.AgeQuality((Tbl(ns.Craft and ns.Craft.Chars()[best])).t, ctx.now)
                    emit({ key = g.id, char = best, benefit = 2, effort = 10, ready = bestN >= g.open, quality = q,
                           fp = g.open .. ":" .. bestN,
                           title = (L["Die Gilde sucht %d× %s"]):format(g.open, ItemName(g.item)),
                           desc = (L["%s hat %d davon"]):format(Short(best), bestN),
                           open = function() if ns.Stock.Open then ns.Stock.Open() end end })
                end
            end
        end
    end })

-- Offener Gildenauftrag, den ein eigener Charakter herstellen kann (nur bekannte Rezepte mit bekanntem Ergebnis)
local outIndex, outStamp
function I.CraftableIndex(Craft)
    local chars = Craft.Chars()
    local reagents = type(GuildPrideDB) == "table" and type(GuildPrideDB.craftReagents) == "table" and GuildPrideDB.craftReagents or {}
    -- Neu bauen nur, wenn sich Charaktere geändert haben könnten (Summe der Zeitstempel)
    local stamp = 0
    for _, e in pairs(chars) do stamp = stamp + (type(e) == "table" and tonumber(e.t) or 0) end
    if outIndex and outStamp == stamp then return outIndex end
    local idx = {}
    for name, e in pairs(chars) do
        for _, known in pairs(Tbl(type(e) == "table" and e.known)) do
            for recipe in pairs(Tbl(known)) do
                local r = reagents[recipe]
                local out = type(r) == "table" and tonumber(r.out)
                if out then
                    idx[out] = idx[out] or {}
                    if #idx[out] < 4 then idx[out][#idx[out] + 1] = { char = name, recipe = recipe } end
                end
            end
        end
    end
    outIndex, outStamp = idx, stamp
    return idx
end
function I.ResetCraftIndex() outIndex, outStamp = nil, nil end

I.RegisterRule({ id = "guild.orders", module = "orders", area = "guild", base = 20, sources = { "orders", "craft" },
    name = L["Gildenauftrag herstellen"], desc = L["Ein offener Gildenauftrag, den einer deiner Charaktere herstellen kann."],
    eval = function(ctx, emit)
        local Craft = ctx.get("craft")
        local idx = I.CraftableIndex(Craft)
        for _, o in ipairs(ctx.get("orders")) do
            local who = not o.mine and not o.by and idx[tonumber(o.item) or 0]
            if who then
                local w = who[1]
                local ready = true
                local list = Craft.Reagents and Craft.Reagents(w.recipe)
                if type(list) ~= "table" or #list == 0 then ready = nil end
                for _, r in ipairs(type(list) == "table" and list or {}) do
                    local have = ns.Logistics and ns.Logistics.Have(w.char, r[1]) or 0
                    if have < (tonumber(r[2]) or 1) * (tonumber(o.qty) or 1) then ready = false end
                end
                emit({ key = tostring(o.owner) .. ":" .. tostring(o.id), char = w.char, benefit = 2, effort = 15, ready = ready or nil,
                       quality = ready == nil and I.Q.estimate or I.Q.fact,
                       title = (L["Auftrag von %s: %d× %s"]):format(Short(o.owner), tonumber(o.qty) or 1, ItemName(o.item)),
                       desc = (L["%s kann es herstellen"]):format(Short(w.char)) .. (ready == true and (" · " .. L["Zutaten vorhanden"])
                           or ready == false and (" · " .. L["Zutaten fehlen"]) or (" · " .. L["Zutaten unbekannt"])),
                       open = function() if ns.AH.OrdersWindow and ns.AH.OrdersWindow.Toggle then ns.AH.OrdersWindow.Toggle() end end })
            end
        end
    end })

---------------------------------------------------------------------
-- Wirtschaft
---------------------------------------------------------------------
-- Material liegt bei einem Twink, ist aber noch nicht als Lieferung übernommen
I.RegisterRule({ id = "economy.transfer", module = "logistics", area = "economy", base = 20, sources = { "logistics" },
    name = L["Material von Twinks nutzen"], desc = L["Ein Charakter braucht Material, das ein anderer übrig hat (Vorschlag der Twink-Logistik)."],
    eval = function(ctx, emit)
        local Lg = ctx.get("logistics")
        for _, r in ipairs(Lg.Plan()) do
            for _, f in ipairs(r.from or {}) do
                emit({ key = f.name .. ">" .. r.to .. ":" .. r.item, char = r.to, benefit = 1, effort = 10, ready = true,
                       quality = I.Q.computed, fp = tostring(f.n),
                       title = (L["%d× %s von %s an %s schicken"]):format(f.n, ItemName(r.item), Short(f.name), Short(r.to)),
                       desc = (L["%s fehlen noch %d"]):format(Short(r.to), r.missing),
                       open = function() Lg.Open(true) end })
            end
        end
    end })

-- Überschuss mit bekanntem Auktionspreis: Verkaufsvorschlag (Preis ist eine Momentaufnahme)
I.RegisterRule({ id = "economy.surplus", module = "logistics", area = "economy", base = 5, sources = { "logistics", "prices" },
    name = L["Überschuss verkaufen"], desc = L["Material, das kein Charakter braucht und das im Auktionshaus Geld bringt (Preis ohne Gewähr)."],
    eval = function(ctx, emit)
        local Lg, AH = ctx.get("logistics"), ctx.get("prices")
        local need = {}
        for _, c in ipairs(Lg.Chars()) do for id, x in pairs(Lg.Needs(c)) do need[id] = (need[id] or 0) + x.n end end
        local n = 0
        for name, e in pairs(Tbl(ns.Craft and ns.Craft.Chars())) do
            for id, cnt in pairs(Tbl(type(e) == "table" and e.items)) do
                cnt = tonumber(cnt) or 0
                if not need[id] and cnt >= 20 and n < 200 then
                    n = n + 1
                    local p, t = AH.PriceFor(AH.Key and AH.Key(id) or tostring(id))
                    p = ns.Bounded(p, 1)
                    if p and p * cnt >= 50000 then   -- ab 5 Gold
                        emit({ key = name .. ":" .. id, char = name, benefit = 1, quality = I.AgeQuality(t, ctx.now, 7 * DAY) == I.Q.fact and I.Q.estimate or I.Q.stale,
                               fp = tostring(cnt),
                               title = (L["%s: %d× %s verkaufen?"]):format(Short(name), cnt, ItemName(id)),
                               desc = (L["etwa %s im Auktionshaus (Preis vom %s, keine Garantie)"]):format(
                                   AH.Money and AH.Money(p * cnt) or tostring(p * cnt), ns.FormatDate(t or 0, "short")),
                               open = function() if SlashCmdList and SlashCmdList.GUILDPRIDE then SlashCmdList.GUILDPRIDE("aufraeumen") end end })
                    end
                end
            end
        end
    end })

---------------------------------------------------------------------
-- Welt und Sammeln
---------------------------------------------------------------------
I.RegisterRule({ id = "world.collect", module = "collections", area = "world", base = 15, sources = {},
    name = L["Sammelziel fast geschafft"], desc = L["Ein Sammelziel ist zu mindestens drei Vierteln erreicht."],
    eval = function(ctx, emit)
        local Col = ns.Collections
        for _, e in ipairs(Col.List({ open = true }, ctx.now)) do
            local s, g = e.status, e.goal
            local have, target = ns.Bounded(s and s.have, 0), ns.Bounded(g.target, 1)
            if not (s and s.unreadable) and have and target and have < target and have / target >= 0.75 then
                emit({ key = g.id, char = g.char, benefit = 1, fp = tostring(have),
                       quality = s.stale and I.AgeQuality(s.stale, ctx.now) or I.Q.fact,
                       title = (L["Fast geschafft: %s"]):format(tostring(g.name)), desc = Col.ProgressText(g, s),
                       open = function() Col.Open(true) end })
            end
        end
    end })

---------------------------------------------------------------------
-- Tagesplaner: Querverbindungen von Intelligence erscheinen auch dort (nicht die Brücke selbst)
---------------------------------------------------------------------
local BUCKET_PRIO = { must = 14, recommended = 34, later = 54, optional = 74 }
if ns.AddPlannerSource then
    ns.AddPlannerSource("intel", function(add)
        if not I.Wanted() then return end
        for _, rec in ipairs(I.Evaluate().list) do
            if rec.rule.id ~= "planner.bridge" and rec.area ~= "warn" then
                add({ id = "intel:" .. rec.full, prio = BUCKET_PRIO[rec.bucket], kind = "today", char = rec.char,
                      text = rec.title, sub = rec.desc, click = rec.open })
            end
        end
    end, nil, L["GuildPride Intelligence"])
end
