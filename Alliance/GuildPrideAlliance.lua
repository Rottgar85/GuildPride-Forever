-- GuildPride: Gildenallianz – Namensraum, Grenzwerte und Speicher
-- Mehrere Gilden tauschen Events und Nachrichten aus; jede behält Mitglieder, Ränge und DKP für sich.
-- Plan und Begründungen: docs/superpowers/plans/2026-12-11-alliance.md
--   GuildPrideAlliance.lua          Speicher (diese Datei)
--   GuildPrideAllianceRules.lua     wer darf was, Prüfung fremder Werte
--   GuildPrideAllianceProtocol.lua  Nachrichten verpacken, zerlegen, zusammensetzen
--   GuildPrideAllianceNet.lua       senden, empfangen, Relays, Lebenszeichen
--   GuildPrideAllianceGuilds.lua    gründen, einladen, trennen, /gp allianz
--   GuildPrideAllianceChat.lua      Nachrichten zwischen Gilden, /gp a Text
--   GuildPrideAllianceEvents.lua    gemeinsame Events, Anmeldungen, Abgleich
--   GuildPrideAllianceUI.lua        Seite im Gildenfenster
-- Gespeichert in ns.GuildTable("alliance"), also je Gilde getrennt:
--   schema, alliance = { id, name, ver }, me = { gid, ver, relays, shares }
--   guilds[gid]    = { name, state ("invited"|"active"), relays = { Name, … }, seen, ver, deleted }
--   invites[id]    = { who, dir ("in"|"out"), alliance, t, state ("sent"|"asked"|"accepted"|"confirming"|"done"), … }
--   events[id]     = { owner = gid, ver, t, title, desc, by, deleted }
--   signups[event][Name] = { owner = gid, ver, s ("yes"|"maybe"|"no"), r }
--   chat           = { { id, owner = gid, t, by, text }, … }
--   outbox[id]     = { id, t, by, text, to = { [gid] = true } }   nur auf Relays: noch zuzustellen
-- gid ist eine zufällige Kennung, nie ns.GuildId(): die kann seit Blizzards Realm-Hotfix in
-- derselben Gilde auf zwei Rechnern verschieden sein.
local ADDON, ns = ...

local A = {}
ns.Alliance = A

A.PREFIX = "GPAlly"         -- eigenes Präfix: Nachrichten von Fremden kommen nie an ns.On (Core/GuildPride.lua)
A.PROTO = 1                 -- Fassung der Nachrichten zwischen Gilden
A.SCHEMA = 1                -- Fassung der gespeicherten Daten
A.SHARES = { "events", "signups", "chat" }
A.LIMIT = { guilds = 10, events = 200, signups = 80, log = 100,
            parts = 8, open = 8, openAll = 64, rateKeys = 500 }
A.INVITE_TTL = 86400        -- s: so lange gilt eine Einladung
local EVENT_KEEP = 7 * 86400   -- s: so lange bleibt ein Event nach seinem Termin
local GRAVE_KEEP = 60 * 86400  -- s: so lange bleibt der Vermerk „gelöscht“

local function Now() return GetServerTime() end

-- Nur für Tester, bis die Allianz fertig ist (Dev/GuildPrideTester.lua)
function A.Enabled() return ns.Feature ~= nil and ns.Feature("alliance") == true end

---------------------------------------------------------------------
-- Protokoll für die Fehlersuche (nur im Speicher)
---------------------------------------------------------------------
local log = {}
function A.Log(fmt, ...)
    local ok, text = pcall(string.format, fmt, ...)
    log[#log + 1] = date("%H:%M:%S", Now()) .. " " .. ns.Clean(ok and text or fmt, 200)
    if #log > A.LIMIT.log then table.remove(log, 1) end
end
function A.LogLines() return log end

-- Zufällige Kennung: 15 Zeichen, 0–9 und a–f
local counter = 0
function A.NewId()
    counter = (counter + 1) % 4096
    return ("%08x%04x%03x"):format(Now(), math.random(0, 65535), counter)
end

---------------------------------------------------------------------
-- Speicher
---------------------------------------------------------------------
-- MIGRATE[n](db) hebt Daten der Fassung n-1 auf n
A.MIGRATE = {}

local function Table(t, key)
    if type(t[key]) ~= "table" then t[key] = {} end
    return t[key]
end

-- Daten der aktuellen Gilde; nil, Grund ohne Gilde oder wenn eine neuere GuildPride-Version sie
-- geschrieben hat (dann werden sie nicht angefasst)
function A.DB()
    if type(GuildPrideDB) ~= "table" or not (ns.GuildId and ns.GuildId()) then return nil, "gilde" end
    local db = ns.GuildTable("alliance")
    if type(db.schema) ~= "number" then db.schema = A.SCHEMA end
    if db.schema > A.SCHEMA then return nil, "neuer" end
    while db.schema < A.SCHEMA do
        local step = A.MIGRATE[db.schema + 1]
        if step and not ns.Try(step, db) then return nil, "fehler" end
        db.schema = db.schema + 1
    end
    for _, k in ipairs({ "me", "guilds", "invites", "events", "signups", "chat", "outbox" }) do Table(db, k) end
    if type(db.alliance) ~= "table" then db.alliance = nil end
    Table(db.me, "relays")
    local shares = Table(db.me, "shares")
    for _, k in ipairs(A.SHARES) do if type(shares[k]) ~= "boolean" then shares[k] = false end end
    return db
end

local function Count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

-- Ist b neuer als a? Bei gleicher Version entscheiden alle gleich: Löschen gewinnt, dann der
-- größere Name – sonst blieben zwei Gilden für immer bei verschiedenen Fassungen.
local function Newer(a, b)
    if a.ver ~= b.ver then return b.ver > a.ver end
    if b.deleted then return true end
    return tostring(b.by or "") > tostring(a.by or "")
end

local STORES = { guilds = true, events = true }

-- Objekt übernehmen, wenn es neuer ist. Prüft nicht, wer es schickt (dafür R.CanWrite).
-- Der Eigentümer wechselt nie, und Gelöschtes bleibt gelöscht: neue Objekte bekommen neue Kennungen.
-- Nur eine getrennte Gilde darf mit neuerer Version zurückkommen (neue Einladung).
function A.Put(kind, id, obj)
    local db = A.DB()
    if not db or not STORES[kind] or not A.Rules.Id(id) then return false end
    if type(obj) ~= "table" or type(obj.ver) ~= "number" then return false end
    local now, cur = Now(), db[kind][id]
    if cur then
        if (cur.deleted and kind ~= "guilds") or cur.owner ~= obj.owner or not Newer(cur, obj) then return false end
    elseif obj.deleted and obj.ver < now - GRAVE_KEEP then
        return false
    end
    if kind == "events" and not obj.deleted and (type(obj.t) ~= "number" or obj.t < now - EVENT_KEEP) then return false end
    if not cur and Count(db[kind]) >= A.LIMIT[kind] then
        A.Prune(now)
        if Count(db[kind]) >= A.LIMIT[kind] then A.Log("voll: %s", kind); return false end
    end
    if obj.deleted then
        db[kind][id] = { owner = obj.owner, ver = obj.ver, by = obj.by, t = obj.t, deleted = true }
        if kind == "events" then db.signups[id] = nil end
    else
        db[kind][id] = obj
    end
    return true
end

function A.PutSignup(eventId, name, s)
    local db = A.DB()
    local e = db and db.events[eventId]
    if not e or e.deleted or type(s) ~= "table" or type(s.ver) ~= "number" then return false end
    local list = Table(db.signups, eventId)
    local cur = list[name]
    if cur then
        if cur.owner ~= s.owner or s.ver <= cur.ver then return false end
    elseif Count(list) >= A.LIMIT.signups then
        return false
    end
    list[name] = s
    return true
end

-- Vergangene Events, alte Grabsteine und abgelaufene Einladungen vergessen
function A.Prune(now)
    local db = A.DB()
    if not db then return end
    now = now or Now()
    for kind in pairs(STORES) do
        for id, o in pairs(db[kind]) do
            local gone
            if o.deleted then
                gone = (tonumber(o.ver) or 0) < now - GRAVE_KEEP
                    -- ein Event mit diesem Termin nähme ohnehin keiner mehr an
                    or (kind == "events" and type(o.t) == "number" and o.t < now - EVENT_KEEP)
            elseif kind == "events" then gone = (tonumber(o.t) or 0) < now - EVENT_KEEP end
            if gone then db[kind][id] = nil end
        end
    end
    for id in pairs(db.signups) do if not db.events[id] then db.signups[id] = nil end end
    for id, i in pairs(db.invites) do
        if type(i) ~= "table" or now - (tonumber(i.t) or 0) > A.INVITE_TTL then db.invites[id] = nil end
    end
end
