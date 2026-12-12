-- GuildPride Intelligence: Kern (Modulregister, Datenadapter, Regel-Engine, Bewertung, Empfehlungsspeicher)
-- Intelligence verwaltet keine Fachdaten. Sie fragt die zuständigen Module über Adapter und baut daraus
-- Empfehlungen mit Begründung; Klick auf eine Empfehlung öffnet immer das zuständige Werkzeug.
--   I.RegisterModule{ key, label, area, deps = { … }, present = fn, wanted = fn }   internes Modul (nie von außen)
--   I.RegisterAdapter{ key, module, label, get = fn(ctx) → Daten, age = fn(ctx) → Zeitpunkt der Daten }
--   I.RegisterRule{ id, module, area, name, desc, sources = { Adapter … }, base = 0–50, eval = fn(ctx, emit) }
--   I.Evaluate(now)   → { list, byArea, hidden, obsolete, skipped, problems, ms }   (zwischengespeichert)
--   I.Touch(grund)    Daten haben sich geändert → beim nächsten Abruf neu rechnen
--   I.SetStatus(rec, "done" | "ignored" | "later" | nil)
-- Regeln sind Lua-Funktionen aus diesem Addon. Aus gespeicherten oder empfangenen Daten wird nie Code
-- ausgeführt; gespeichert werden nur Status, Schalter und Fingerabdrücke (Texte, Zahlen).
-- Bewertung (I.Score) und Stufen sind in docs/INTELLIGENCE_ARCHITECTURE.md beschrieben.
-- Gespeichert: GuildPrideDB.intelData = { v = 1, status = { [Schlüssel] = { s, fp, t, untilT } },
--              rulesOff = { [Regel] = true }, modulesOff = { [Modul] = true } }
-- Alles bleibt auf diesem PC; es wird nichts gesendet.
local ADDON, ns = ...
local L = ns.L

local I = { VERSION = 1, modules = {}, moduleList = {}, adapters = {}, rules = {}, ruleList = {} }
ns.Intel = I

local DAY = 86400
I.TTL = 60              -- Sekunden: danach ist das Ergebnis alt (Fristen laufen weiter), sonst nur bei I.Touch
I.MAX_STATUS = 400      -- gemerkte Status höchstens
I.KEEP_OBSOLETE = 14 * DAY
I.STALE_AGE = 14 * DAY  -- Daten eines Charakters älter als das: „veraltet“
I.MAX_PER_RULE = 25     -- je Regel höchstens so viele Empfehlungen (große Datenmengen)

I.AREAS = { "personal", "raid", "guild", "economy", "world", "warn" }
I.AREA_LABEL = { personal = L["Persönlich"], raid = L["Raid"], guild = L["Gilde"], economy = L["Wirtschaft"],
                 world = L["Welt und Sammeln"], warn = L["Warnungen"] }
I.BUCKETS = { "must", "recommended", "later", "optional" }
I.BUCKET_LABEL = { must = L["Muss heute erledigt werden"], recommended = L["Empfehlenswert"], later = L["Kann warten"],
                   optional = L["Optional"] }
I.STATUS_LABEL = { open = L["Offen"], done = L["Erledigt"], ignored = L["Ignoriert"], later = L["Verschoben"],
                   obsolete = L["Nicht mehr relevant"] }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function I.Wanted() return Opt("intel") end

---------------------------------------------------------------------
-- Speicher (versioniert, ns.Store aus Core/GuildPrideModules.lua)
---------------------------------------------------------------------
local VALID_STATUS = { done = true, ignored = true, later = true }
function I.Migrate(t)
    for _, k in ipairs({ "status", "rulesOff", "modulesOff" }) do
        if type(t[k]) ~= "table" then t[k] = {} end
    end
    for key, e in pairs(t.status) do
        if type(key) ~= "string" or #key > 200 or type(e) ~= "table" or not VALID_STATUS[e.s]
            or (e.fp ~= nil and type(e.fp) ~= "string") or not ns.Bounded(e.t, 0) then
            t.status[key] = nil
        elseif e.untilT ~= nil and not ns.Bounded(e.untilT, 0) then
            e.untilT = nil
        end
    end
    for _, k in ipairs({ "rulesOff", "modulesOff" }) do
        for key, v in pairs(t[k]) do if type(key) ~= "string" or v ~= true then t[k][key] = nil end end
    end
end
function I.DB() return ns.Store("intelData", I.VERSION, I.Migrate) end

---------------------------------------------------------------------
-- Zwischenspeicher: einmal rechnen, bis sich etwas ändert oder I.TTL um ist
---------------------------------------------------------------------
local cache, dirty, running = nil, true, false
function I.Touch() dirty = true end
function I.Cached() return cache end

---------------------------------------------------------------------
-- Modulregister (nur Module dieses Addons; nichts wird von außen geladen)
---------------------------------------------------------------------
local function Bool(fn)
    if type(fn) ~= "function" then return true end
    local ok, v = pcall(fn)
    return ok and v and true or false
end

function I.RegisterModule(m)
    if type(m) ~= "table" or type(m.key) ~= "string" or I.modules[m.key] then return false end
    m.deps = type(m.deps) == "table" and m.deps or {}
    I.modules[m.key] = m
    I.moduleList[#I.moduleList + 1] = m
    I.Touch()
    return true
end

function I.ModuleOn(key) return not I.DB().modulesOff[key] end
function I.SetModuleOn(key, on)
    I.DB().modulesOff[key] = (not on) and true or nil
    I.Touch()
end

-- Zustand: "on" · "off" (in Intelligence abgeschaltet) · "disabled" (Modul selbst aus) · "missing" (nicht geladen)
-- · "deps" (abhängiges Modul fehlt oder ist aus); zweiter Wert: Grund für die Anzeige
function I.ModuleState(key, seen)
    local m = I.modules[key]
    if not m then return "missing", key end
    if not Bool(m.present) then return "missing", m.label or key end
    if not I.ModuleOn(key) then return "off", m.label or key end
    if not Bool(m.wanted) then return "disabled", m.label or key end
    seen = seen or {}
    if seen[key] then return "deps", key end   -- Kreis in den Abhängigkeiten
    seen[key] = true
    for _, d in ipairs(m.deps) do
        if I.ModuleState(d, seen) ~= "on" then return "deps", (I.modules[d] and I.modules[d].label) or d end
    end
    seen[key] = nil
    return "on"
end

---------------------------------------------------------------------
-- Datenadapter
---------------------------------------------------------------------
function I.RegisterAdapter(a)
    if type(a) ~= "table" or type(a.key) ~= "string" or type(a.get) ~= "function" or I.adapters[a.key] then return false end
    I.adapters[a.key] = a
    I.Touch()
    return true
end

-- Daten eines Adapters für diesen Durchlauf (einmal je Durchlauf geholt, Fehler werden gemerkt, nicht geworfen)
local NONE = {}
local function Data(ctx, key)
    local hit = ctx.data[key]
    if hit ~= nil then return hit ~= NONE and hit or nil end
    local a = I.adapters[key]
    if not a or (a.module and I.ModuleState(a.module) ~= "on") then ctx.data[key] = NONE; return nil end
    local ok, v = ns.Try(a.get, ctx)
    if not ok then
        ctx.problems[#ctx.problems + 1] = (L["Datenquelle %s: Fehler beim Lesen"]):format(a.label or key)
        v = nil
    end
    ctx.data[key] = v == nil and NONE or v
    return v
end
I.Data = Data

function I.AdapterOK(key)
    local a = I.adapters[key]
    return a ~= nil and (not a.module or I.ModuleState(a.module) == "on")
end

---------------------------------------------------------------------
-- Datenqualität: Fakt, berechnet, Schätzung, veraltet, unbekannt
---------------------------------------------------------------------
I.Q = { fact = "fact", computed = "computed", estimate = "estimate", stale = "stale", unknown = "unknown" }
-- Qualität eines Werts mit Zeitpunkt: nil → unbekannt, zu alt → veraltet
function I.AgeQuality(t, now, maxAge)
    t = ns.Bounded(t, 1)
    if not t then return I.Q.unknown end
    if (now or GetServerTime()) - t > (maxAge or I.STALE_AGE) then return I.Q.stale end
    return I.Q.fact
end
-- Zahl oder nil – ein unbekannter Wert bleibt unbekannt (nie 0)
function I.Known(v) return ns.Bounded(v) end

---------------------------------------------------------------------
-- Regeln
---------------------------------------------------------------------
function I.RegisterRule(r)
    if type(r) ~= "table" or type(r.id) ~= "string" or type(r.eval) ~= "function" or I.rules[r.id] then return false end
    if not r.id:match("^[%w%._%-]+$") then return false end
    r.sources = type(r.sources) == "table" and r.sources or {}
    r.base = math.max(0, math.min(50, tonumber(r.base) or 20))
    r.area = r.area or "personal"
    I.rules[r.id] = r
    I.ruleList[#I.ruleList + 1] = r
    table.sort(I.ruleList, function(a, b) return a.id < b.id end)   -- feste Reihenfolge: gleiches Ergebnis bei gleichen Daten
    I.Touch()
    return true
end
function I.RuleOn(id) return not I.DB().rulesOff[id] end
function I.SetRuleOn(id, on)
    I.DB().rulesOff[id] = (not on) and true or nil
    I.Touch()
end
-- Warum läuft eine Regel nicht? nil = sie läuft
function I.RuleBlocked(r)
    if not I.RuleOn(r.id) then return L["abgeschaltet"] end
    if r.module then
        local st, why = I.ModuleState(r.module)
        if st ~= "on" then return (L["Modul %s: %s"]):format(why or r.module, I.STATE_LABEL[st] or st) end
    end
    if r.officer and not (ns.IsOfficer and ns.IsOfficer()) then return L["nur Offiziere"] end
    for _, s in ipairs(r.sources) do
        if not I.AdapterOK(s) then return (L["Datenquelle fehlt: %s"]):format(I.adapters[s] and I.adapters[s].label or s) end
    end
    return nil
end
I.STATE_LABEL = { on = L["an"], off = L["in Intelligence aus"], disabled = L["ausgeschaltet"], missing = L["nicht geladen"],
                  deps = L["Abhängigkeit fehlt"] }

---------------------------------------------------------------------
-- Bewertung: nachvollziehbare Punkte und Gründe (siehe docs/INTELLIGENCE_ARCHITECTURE.md)
---------------------------------------------------------------------
function I.Score(rec, rule, now)
    local score, why = ns.Bounded(rec.base, 0, 60) or (rule and rule.base) or 20, {}
    local due = ns.Bounded(rec.due, 1)
    if due then
        local left = due - now
        if left <= DAY then score = score + 40; why[#why + 1] = (L["Frist in %s"]):format(ns.Countdown(left))
        elseif left <= 3 * DAY then score = score + 20; why[#why + 1] = (L["Frist in %s"]):format(ns.Countdown(left))
        elseif left <= 7 * DAY then score = score + 5 end
    end
    local benefit = ns.Bounded(rec.benefit, 0, 3)
    if benefit then
        score = score + benefit * 5
        if benefit >= 2 then why[#why + 1] = L["hoher Nutzen"] end
    end
    if rec.eventNear then score = score + 10; why[#why + 1] = L["Event oder Raid steht bevor"] end
    if rec.ready then score = score + 10; why[#why + 1] = L["alles Nötige ist vorhanden"] end
    if rec.blockedBy then score = score - 10; why[#why + 1] = (L["hängt ab von: %s"]):format(rec.blockedBy) end
    local effort = ns.Bounded(rec.effort, 0)
    if effort then
        if effort > 60 then score = score - 10 elseif effort > 20 then score = score - 5 end
    end
    local q = rec.quality or I.Q.fact
    if q == I.Q.estimate or q == I.Q.computed and rec.estimate then score = score - 5; why[#why + 1] = L["Schätzung"]
    elseif q == I.Q.stale then score = score - 10; why[#why + 1] = L["Daten veraltet"]
    elseif q == I.Q.unknown then score = score - 10; why[#why + 1] = L["Datenlage unvollständig"] end
    score = math.max(0, math.min(100, math.floor(score + 0.5)))
    -- Stufe: „Muss heute“ nur mit belegter Frist oder ausdrücklichem must, nie bei veralteten oder unbekannten Daten
    local bucket
    local sure = q ~= I.Q.stale and q ~= I.Q.unknown
    if sure and score >= 60 and (rec.must or (due and due - now <= DAY)) then bucket = "must"
    elseif score >= 40 then bucket = "recommended"
    elseif score >= 20 then bucket = "later"
    else bucket = "optional" end
    return score, bucket, why
end

---------------------------------------------------------------------
-- Status (Erledigt, Ignoriert, Verschoben) mit Fingerabdruck der Lage
---------------------------------------------------------------------
local function Fingerprint(rec)
    local fp = rec.fp ~= nil and tostring(rec.fp) or rec.title
    return tostring(fp):sub(1, 120)
end
I.Fingerprint = Fingerprint

-- Sichtbar? Zweiter Wert: der wirksame Status
function I.Visible(rec, now)
    local db = I.DB()
    local e = db.status[rec.full]
    if not e then return true, "open" end
    if e.fp ~= Fingerprint(rec) then db.status[rec.full] = nil; return true, "open" end   -- Lage hat sich geändert
    if e.s == "later" and (e.untilT or 0) <= now then db.status[rec.full] = nil; return true, "open" end
    return false, e.s
end

function I.SetStatus(rec, s, now, untilT)
    if type(rec) ~= "table" or type(rec.full) ~= "string" then return false end
    local db = I.DB()
    now = now or GetServerTime()
    if s == nil or s == "open" then db.status[rec.full] = nil
    elseif VALID_STATUS[s] then
        db.status[rec.full] = { s = s, fp = Fingerprint(rec), t = now,
                                untilT = s == "later" and (untilT or now + DAY) or nil }
    else return false end
    I.Prune(now)
    I.Touch()
    return true
end

-- Status von Empfehlungen, die es nicht mehr gibt, nach I.KEEP_OBSOLETE vergessen; höchstens I.MAX_STATUS
function I.Prune(now, emitted)
    local db = I.DB()
    local n, list = 0, {}
    for key, e in pairs(db.status) do
        if emitted and not emitted[key] and now - (e.t or 0) > I.KEEP_OBSOLETE then db.status[key] = nil
        else n = n + 1; list[n] = { key, e.t or 0 } end
    end
    if n > I.MAX_STATUS then
        table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
        for i = 1, n - I.MAX_STATUS do db.status[list[i][1]] = nil end
    end
end

---------------------------------------------------------------------
-- Auswertung
---------------------------------------------------------------------
local function Now() return GetServerTime() end
local function Clock() return tonumber(debugprofilestop and debugprofilestop()) or 0 end

-- opts.full: auch Regeln mit heavy = true (die Brücke zum Tagesplaner rechnet Quests, Routen, Dungeons). Ohne full
-- (Übersicht, Tagesplaner-Quelle) nur die leichten Regeln; ein frisches volles Ergebnis wird mitbenutzt.
function I.Evaluate(now, force, opts)
    now = now or Now()
    local full = type(opts) == "table" and opts.full and true or false
    if running then return cache or { list = {}, byArea = {}, hidden = {}, obsolete = 0, skipped = {}, problems = {}, ms = 0, all = {} } end
    if cache and not force and not dirty and now - cache.t < I.TTL and (cache.full or not full) then return cache end
    -- Keine schweren Rechnungen im Kampf: alter Stand, neu nach dem Kampf
    if cache and InCombatLockdown and InCombatLockdown() then return cache end
    running = true
    local t0 = Clock()
    local ctx = { now = now, data = {}, problems = {}, me = ns.Me and ns.Me() }
    function ctx.get(key) return Data(ctx, key) end
    local out = { t = now, full = full, list = {}, byArea = {}, hidden = { done = 0, ignored = 0, later = 0 }, obsolete = 0,
                  skipped = {}, problems = ctx.problems, all = {} }
    for _, a in ipairs(I.AREAS) do out.byArea[a] = {} end
    local seen = {}
    local ok, err = pcall(function()
        for _, r in ipairs(I.Wanted() and I.ruleList or {}) do
            local why = I.RuleBlocked(r)
            if r.heavy and not full then
                -- nicht gerechnet: Status dieser Regel bleibt unberührt
                for key in pairs(I.DB().status) do if key:sub(1, #r.id + 1) == r.id .. ":" then seen[key] = true end end
            elseif why then out.skipped[#out.skipped + 1] = { rule = r, why = why }
            else
                local count = 0
                local function emit(rec)
                    if count >= I.MAX_PER_RULE or type(rec) ~= "table" or type(rec.title) ~= "string" or rec.key == nil then return end
                    rec.full = r.id .. ":" .. tostring(rec.key)
                    if seen[rec.full] then return end   -- keine doppelten Empfehlungen
                    seen[rec.full] = true
                    count = count + 1
                    rec.rule, rec.area = r, rec.area or r.area
                    rec.sources = rec.sources or r.sources
                    rec.created = now
                    rec.score, rec.bucket, rec.why = I.Score(rec, r, now)
                    for _, w in ipairs(type(rec.reasons) == "table" and rec.reasons or {}) do table.insert(rec.why, 1, w) end
                    out.all[#out.all + 1] = rec
                end
                local rok = ns.Try(r.eval, ctx, emit)
                if not rok then ctx.problems[#ctx.problems + 1] = (L["Regel %s: Fehler"]):format(r.name or r.id) end
            end
        end
    end)
    running = false
    if not ok then ctx.problems[#ctx.problems + 1] = tostring(err) end
    -- Status anwenden, sortieren, nach Bereich verteilen
    for _, rec in ipairs(out.all) do
        local vis, st = I.Visible(rec, now)
        rec.status = st
        if vis then out.list[#out.list + 1] = rec
        else out.hidden[st] = (out.hidden[st] or 0) + 1 end
    end
    local db = I.DB()
    for key in pairs(db.status) do if not seen[key] then out.obsolete = out.obsolete + 1 end end
    I.Prune(now, seen)
    local rank = { must = 1, recommended = 2, later = 3, optional = 4 }
    table.sort(out.list, function(a, b)
        if rank[a.bucket] ~= rank[b.bucket] then return rank[a.bucket] < rank[b.bucket] end
        if a.score ~= b.score then return a.score > b.score end
        return a.full < b.full
    end)
    for _, rec in ipairs(out.list) do
        local list = out.byArea[rec.area] or out.byArea.personal
        list[#list + 1] = rec
    end
    out.ms = Clock() - t0
    cache, dirty = out, false
    return out
end

-- Zählt je Stufe (für Übersicht und Kopfzeile)
function I.Counts(res)
    local c = { must = 0, recommended = 0, later = 0, optional = 0 }
    for _, rec in ipairs((res or I.Evaluate()).list) do c[rec.bucket] = c[rec.bucket] + 1 end
    return c
end

-- Empfehlung öffnen: die zuständige Funktion (rec.open) – nie eine Spielaktion
function I.Open(rec)
    if type(rec) == "table" and type(rec.open) == "function" then return ns.Try(rec.open) end
    return false
end

-- Geschätzte Zeit einer Liste: Minuten, Zahl mit Schätzung, Zahl ohne
function I.PlanTime(list)
    local min, known, unknown = 0, 0, 0
    for _, rec in ipairs(type(list) == "table" and list or {}) do
        local eff = ns.Bounded(rec.effort, 0, 600)
        if eff then min, known = min + eff, known + 1 else unknown = unknown + 1 end
    end
    return min, known, unknown
end

-- Tooltip-Zeilen einer Empfehlung: Begründung, Quellen, Status
function I.Explain(rec)
    local lines = {}
    if rec.desc then lines[#lines + 1] = rec.desc end
    if rec.char then lines[#lines + 1] = (L["Betrifft: %s"]):format(Ambiguate(rec.char, "none")) end
    lines[#lines + 1] = (L["Stufe: %s (%d Punkte, grob)"]):format(I.BUCKET_LABEL[rec.bucket], rec.score)
    for _, w in ipairs(rec.why or {}) do lines[#lines + 1] = "• " .. w end
    local eff = ns.Bounded(rec.effort, 0)
    if eff then lines[#lines + 1] = (L["Zeitaufwand: etwa %d Min. (geschätzt)"]):format(eff) end
    local src = {}
    for _, s in ipairs(rec.sources or {}) do src[#src + 1] = I.adapters[s] and I.adapters[s].label or s end
    if #src > 0 then lines[#lines + 1] = L["Quellen: "] .. table.concat(src, ", ") end
    lines[#lines + 1] = (L["Regel: %s"]):format(rec.rule and rec.rule.name or "?")
    return lines
end

---------------------------------------------------------------------
-- Ereignisse: nur als Signal „Daten geändert“, gerechnet wird erst beim nächsten Abruf (lazy)
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "BAG_UPDATE_DELAYED", "UPDATE_INSTANCE_INFO", "SKILL_LINES_CHANGED", "QUEST_LOG_UPDATE",
    "PLAYER_MONEY", "MAIL_INBOX_UPDATE", "GUILD_ROSTER_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function() dirty = true end)

-- Für Tests
function I.ResetCache() cache, dirty, running = nil, true, false end
