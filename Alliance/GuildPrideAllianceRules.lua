-- GuildPride: Gildenallianz – wer darf was, und Prüfung fremder Werte
-- Sicher ist nur der Absendername (dafür bürgt der Spielserver). Ob ein Fremder wirklich Offizier
-- seiner Gilde ist, lässt sich nicht prüfen: darum zählen nur Relays, die ein Offizier der eigenen
-- Seite beim Beitritt bestätigt hat, und sie dürfen nur Daten ihrer eigenen Gilde ändern.
local ADDON, ns = ...
local A = ns.Alliance

local R = {}
A.Rules = R

-- Erlaubte Nachrichten zwischen Gilden; alles andere wird verworfen. Für DKP, Ränge, Notizen und
-- Mitglieder gibt es mit Absicht keine Art.
--   pri  1 zuerst … 3 zuletzt
--   who  "any" jeder · "relay" Relay einer verbundenen Gilde · "invited" Gegenüber einer offenen
--        Einladung (dir: von uns = out, an uns = in) · "known" Relay oder Gegenüber
R.KINDS = {
    INV = { pri = 1, who = "any" },                     -- Einladung
    ACC = { pri = 1, who = "invited", dir = "out" },    -- angenommen
    REJ = { pri = 1, who = "invited" },                 -- abgelehnt
    CNF = { pri = 1, who = "invited", dir = "in" },     -- bestätigt, mit Schlüssel
    BYE = { pri = 1, who = "relay" },                   -- Austritt
    ACK = { pri = 1, who = "known" },                   -- Quittung
    HB  = { pri = 1, who = "relay" },                   -- Lebenszeichen
    GLD = { pri = 1, who = "relay" },                   -- Name und Relays der eigenen Gilde
    EVT = { pri = 2, who = "relay" },                   -- Event (auch gelöscht)
    SGN = { pri = 2, who = "relay" },                   -- Anmeldung
    MSG = { pri = 2, who = "relay" },                   -- Nachricht
    DIG = { pri = 3, who = "relay" },                   -- Abgleich: Prüfwert
    IDX = { pri = 3, who = "relay" },                   -- Abgleich: Kennungen und Versionen
    GET = { pri = 3, who = "relay" },                   -- Abgleich: bitte schicken
}

---------------------------------------------------------------------
-- Werte prüfen
---------------------------------------------------------------------
-- Text ohne Codes und Steuerzeichen, höchstens max Byte, kein halbes UTF-8-Zeichen
function R.Text(s, max)
    if ns.IsSecret(s) or (type(s) ~= "string" and type(s) ~= "number") then return "" end
    s = strtrim(ns.Clean(s, 4000))
    if #s > max then
        -- ist das erste abgeschnittene Byte ein Folgebyte, muss der Anfang des Zeichens mit weg
        local cut = max
        while cut > 0 and (s:byte(cut + 1) or 0) >= 128 and s:byte(cut + 1) < 192 do cut = cut - 1 end
        s = strtrim(s:sub(1, cut))
    end
    return s
end

-- Charaktername („Vorname Nachname“ in Forever) oder nil
function R.Name(n)
    if type(n) ~= "string" or ns.IsSecret(n) or #n < 2 or #n > 60 then return nil end
    if n:find("[%c|:,]") or n:find("^%s") or n:find("%s$") or n:find("%s%s") then return nil end
    return n
end

-- Kennung von Gilde, Allianz, Event oder Einladung, oder nil
function R.Id(id)
    if type(id) ~= "string" or ns.IsSecret(id) then return nil end
    return #id >= 8 and #id <= 24 and id:match("^[0-9a-z]+$") or nil
end

local function Ver(v)
    v = ns.Stamp(v)
    return v > 0 and v or nil
end

-- Event aus fremden Werten: geprüfte Kopie mit den bekannten Feldern, oder nil
function R.Event(e)
    if type(e) ~= "table" then return nil end
    local out = { owner = R.Id(e.owner), ver = Ver(e.ver), t = ns.Num(e.t, 0, 2 ^ 31), title = R.Text(e.title, 40),
                  desc = R.Text(e.desc, 120), by = R.Name(e.by) }
    if not (out.owner and out.ver and out.by) or not out.t or out.t == 0 or out.title == "" then return nil end
    return out
end

local STATUS = { yes = true, maybe = true, no = true }
local ROLES = { TANK = true, HEALER = true, DAMAGER = true }
function R.Signup(s)
    if type(s) ~= "table" or not STATUS[s.s] then return nil end
    local owner, ver = R.Id(s.owner), Ver(s.ver)
    if not owner or not ver then return nil end
    return { owner = owner, ver = ver, s = s.s, r = ROLES[s.r] and s.r or nil }
end

---------------------------------------------------------------------
-- Wer darf was?
---------------------------------------------------------------------
-- Derselbe Charakter? Groß- und Kleinschreibung egal, Namen sind im Spiel auch so eindeutig.
function R.SameName(a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    return ns.Normalize(a):lower() == ns.Normalize(b):lower()
end
local Same = R.SameName
local function Has(list, name)
    for _, n in ipairs(type(list) == "table" and list or {}) do if Same(n, name) then return true end end
    return false
end

-- Zu welcher verbundenen Gilde gehört dieser Relay? gid oder nil
function R.PeerOf(sender)
    local db = A.DB()
    if not db or type(sender) ~= "string" then return nil end
    sender = ns.Normalize(sender)
    for gid, g in pairs(db.guilds) do
        if g.state == "active" and not g.deleted and gid ~= db.me.gid and Has(g.relays, sender) then return gid end
    end
    return nil
end

-- Offene Einladung mit diesem Gegenüber? dir nil = beide Richtungen
local function Invited(db, sender, alliance, dir)
    local now = GetServerTime()
    for _, i in pairs(db.invites) do
        if type(i) == "table" and Same(i.who, sender) and i.alliance == alliance and (not dir or i.dir == dir)
            and now - (tonumber(i.t) or 0) <= A.INVITE_TTL then return true end
    end
    return false
end

-- Nachricht einer anderen Gilde annehmen? → gid ("-" vor dem Beitritt) oder nil, Grund
function R.Accept(kind, sender, alliance)
    local rule = R.KINDS[kind]
    if not rule then return nil, "art" end
    if ns.IsSecret(sender) or type(sender) ~= "string" then return nil, "fremd" end
    local db, why = A.DB()
    if not db then return nil, why end
    sender = ns.Normalize(sender)
    if sender == ns.Me() or ns.IsGuildMember(sender) then return nil, "eigen" end
    if rule.who == "any" then
        if ns.Block and ns.Block.IsBlocked(sender) then return nil, "gesperrt" end
        return "-"
    end
    if rule.who ~= "relay" and Invited(db, sender, alliance, rule.dir) then return "-" end
    if rule.who == "invited" then return nil, "fremd" end
    if not db.alliance or db.alliance.id ~= alliance then return nil, "allianz" end
    local gid = R.PeerOf(sender)
    if not gid then return nil, "fremd" end
    return gid
end

-- Darf die Gilde gid dieses Objekt ändern? Nur Eigenes – und nie unseres von außen.
function R.CanWrite(gid, obj)
    local db = A.DB()
    if not db or type(gid) ~= "string" or type(obj) ~= "table" then return false end
    return obj.owner == gid and gid ~= db.me.gid
end

-- Nachrichten in der eigenen Gilde: weitergeleitet (FWD) zählt nie
function R.FromOfficer(sender) return not ns.Forwarded and ns.IsOfficerName(sender) == true end
function R.FromOwnRelay(sender)
    local db = A.DB()
    if not db or ns.Forwarded or not ns.IsGuildMember(sender) then return false end
    return Has(db.me.relays, ns.Normalize(sender))
end

-- Darf ich die Allianz verwalten? (nur für Knöpfe; die anderen prüfen mit FromOfficer selbst)
function R.IsManager() return ns.IsOfficer() and true or false end

-- Gibt unsere Gilde das frei? Nur ein ausdrückliches Ja zählt.
local SHARE = {}
for _, k in ipairs(A.SHARES) do SHARE[k] = true end
function R.Shared(key)
    local db = A.DB()
    return db ~= nil and SHARE[key] == true and db.me.shares[key] == true
end

---------------------------------------------------------------------
-- Nachrichtenrate: höchstens max je window Sekunden. Bekannte Absender (R.Accept) immer vor
-- Fremden zählen: ist die Tabelle voll, werden neue Namen abgelehnt.
---------------------------------------------------------------------
local rate, rateN, sweptAt = {}, 0, -10
function R.Allow(key, max, window)
    local now, e = GetTime(), rate[key]
    if e and now >= e.till then rate[key] = nil; rateN = rateN - 1; e = nil end
    if not e then
        if rateN >= A.LIMIT.rateKeys and now - sweptAt >= 1 then
            sweptAt = now
            for k, x in pairs(rate) do if now >= x.till then rate[k] = nil; rateN = rateN - 1 end end
        end
        if rateN >= A.LIMIT.rateKeys then return false end
        e = { n = 0, till = now + window }
        rate[key] = e
        rateN = rateN + 1
    end
    if e.n >= max then return false end
    e.n = e.n + 1
    return true
end
