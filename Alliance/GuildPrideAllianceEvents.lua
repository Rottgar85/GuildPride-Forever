-- GuildPride: Gildenallianz – gemeinsame Events und Anmeldungen (/gp allianz event)
-- Jedes Event gehört der Gilde, die es angelegt hat; nur deren Offiziere ändern oder löschen es.
-- Jede Anmeldung gehört der Gilde des Spielers. Eine Gilde schickt immer nur Eigenes, und zwar an
-- alle verbundenen Gilden – Fremdes wird nie weitergereicht.
-- Zwischen Gilden (Eigentümer ist immer die Gilde des Absenders, nie ein Feld der Nachricht):
--   EVT  event · ver · termin · ersteller · titel · text · gelöscht (0/1)
--   SGN  event · anmeldungen              „Name,y|m|n,T|H|D,ver;…“, höchstens SIGN_CHUNK
--   DIG  prüfwert                         so sieht mein Eigenes aus
--   GET  ""                               Verzeichnis bitte     GET  event;event;…   diese bitte
--   IDX  prüfwert · verzeichnis           „event,e|d|s,ver,prüfwert der Anmeldungen;…“
-- In der eigenen Gilde:
--   GAE  gid · event · ver · termin · ersteller · titel · text · gelöscht
--   GAS  gid · event · anmeldungen
--   GAX  prüfwert                         ist mein Stand vollständig? Der zuständige Relay antwortet;
--                                         fragt ein Relay, meldet jeder sein Eigenes noch einmal
-- Freigaben (ab Werk aus): „events“ schickt unsere Events hinaus, „signups“ unsere Anmeldungen.
local ADDON, ns = ...
local L = ns.L
local A = ns.Alliance
local R, N, G = A.Rules, A.Net, A.Guilds
local SEP = ns.SEP

local E = {}
A.Events = E
local OWN_MAX = 20                       -- so viele kommende Events je Gilde
local LIST_MAX = 40                      -- so viele Einträge im Verzeichnis
local SIGN_CHUNK = 25                    -- Anmeldungen je Nachricht
local SHOW_AFTER = 3 * 3600              -- s: so lange nach Beginn noch sichtbar
local DIGEST = 600                       -- s zwischen zwei Abgleichen
local FRESH = 600                        -- s: nur so Neues wird im Chat gemeldet
local REMIND = 900                       -- s vor Beginn erinnern

local function Now() return math.floor(GetServerTime()) end
local function Short(name) return Ambiguate(name or "?", "none") end
-- E.OnChange: gesetzt vom Event-Fenster (GuildPrideAllianceUI.lua)
local function Changed()
    if ns.RefreshUI then ns.RefreshUI() end
    if E.OnChange then E.OnChange() end
end

local STATUS = { yes = "y", maybe = "m", no = "n" }
local ROLE = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local STATUS_OF, ROLE_OF = {}, {}
for k, c in pairs(STATUS) do STATUS_OF[c] = k end
for k, c in pairs(ROLE) do ROLE_OF[c] = k end
local STATUS_TEXT = { yes = L["Zugesagt"], maybe = L["Vielleicht"], no = L["Abgesagt"] }
local ROLE_TEXT = { TANK = "Tank", HEALER = L["Heiler"], DAMAGER = L["DD"] }

local function Ready()
    local db = A.Enabled() and A.DB()
    return db and db.alliance and db.me.gid and db or nil
end

-- Verbundene Gilde (oder unsere)?
local function Known(db, gid)
    if gid == db.me.gid then return true end
    local g = db.guilds[gid]
    return g ~= nil and g.state == "active" and not g.deleted
end

local function Live(db, e) return not e.deleted and e.title and e.t > Now() - SHOW_AFTER and Known(db, e.owner) end

-- Kommende Events, das nächste zuerst: { { id, e }, … }
function E.List()
    local db, out = Ready(), {}
    if not db then return out end
    for id, e in pairs(db.events) do if Live(db, e) then out[#out + 1] = { id = id, e = e } end end
    table.sort(out, function(a, b) if a.e.t ~= b.e.t then return a.e.t < b.e.t end return a.id < b.id end)
    return out
end

---------------------------------------------------------------------
-- Verpacken und prüfen
---------------------------------------------------------------------
local function EventFields(id, e)
    return id, e.ver, e.t or 0, e.by or "", e.title or "", e.desc or "", e.deleted and 1 or 0
end

-- Geprüftes Event oder nil
local function ReadEvent(gid, id, ver, t, by, title, desc, deleted)
    if not R.Id(id) or not R.Id(gid) then return nil end
    if deleted ~= "1" then return R.Event({ owner = gid, ver = ver, t = t, by = by, title = title, desc = desc }) end
    ver, by, t = ns.Stamp(ver), R.Name(by), ns.Num(t, 0, 2 ^ 31)
    if ver == 0 or not by then return nil end
    return { owner = gid, ver = ver, by = by, t = t ~= 0 and t or nil, deleted = true }
end

-- Anmeldungen einer Gilde zu einem Event: Liste von Texten, je höchstens SIGN_CHUNK
local function SignTexts(db, id, gid, only)
    local rows, out = {}, {}
    for name, s in pairs(db.signups[id] or {}) do
        if s.owner == gid and (not only or only == name) then
            rows[#rows + 1] = ("%s,%s,%s,%d"):format(name, STATUS[s.s] or "n", ROLE[s.r or ""] or "", s.ver)
        end
    end
    table.sort(rows)
    for i = 1, #rows, SIGN_CHUNK do out[#out + 1] = table.concat(rows, ";", i, math.min(i + SIGN_CHUNK - 1, #rows)) end
    return out
end

-- fn(name, anmeldung) für jede brauchbare
local function ReadSigns(gid, text, fn)
    local n = 0
    for row in tostring(text or ""):gmatch("[^;]+") do
        n = n + 1
        if n > SIGN_CHUNK then return end
        local name, s, r, ver = row:match("^([^,]+),(%a),(%a?),(%d+)$")
        name = R.Name(name)
        local sign = name and R.Signup({ owner = gid, ver = ver, s = STATUS_OF[s], r = ROLE_OF[r] })
        if sign then fn(ns.Normalize(name), sign) end
    end
end

-- Prüfwert der Anmeldungen einer Gilde
local function SignHash(db, id, gid)
    local own = {}
    for name, s in pairs(db.signups[id] or {}) do if s.owner == gid then own[name] = s end end
    return ns.SyncHash(own)
end

---------------------------------------------------------------------
-- Übernehmen und melden
---------------------------------------------------------------------
local function PutEvent(db, id, e)
    local old = db.events[id]
    local title = old and old.title
    local sign = db.signups[id] and db.signups[id][ns.Me()]
    if not A.Put("events", id, e) then return false end
    if Now() - e.ver < FRESH and not (e.by == ns.Me()) then
        if not old and not e.deleted then
            ns.Print((L["Neues Allianz-Event von <%s>: |cffffd100%s|r, %s. /gp allianz event"]):format(G.NameOf(e.owner), e.title, ns.FormatDate(e.t, "short")))
        elseif e.deleted and title and sign and sign.s ~= "no" then
            ns.Print((L["Allianz-Event abgesagt: |cffffd100%s|r"]):format(title))
        end
    end
    Changed()
    return true
end

local function PutSign(db, id, name, s)
    local cur = db.signups[id] and db.signups[id][name]
    local before = cur and cur.s
    if not A.PutSignup(id, name, s) then return false end
    local e = db.events[id]
    if e.by == ns.Me() and name ~= ns.Me() and before ~= s.s and Now() - s.ver < FRESH then
        ns.Print(("%s <%s>: %s%s · %s"):format(Short(name), G.NameOf(s.owner), STATUS_TEXT[s.s], s.r and (" (" .. ROLE_TEXT[s.r] .. ")") or "", e.title))
    end
    Changed()
    return true
end

---------------------------------------------------------------------
-- An die anderen Gilden (nur der zuständige Relay)
---------------------------------------------------------------------
local function Peers(db)
    local out = {}
    for gid in pairs(db.guilds) do
        local to = Known(db, gid) and gid ~= db.me.gid and N.PeerName(gid)
        if to then out[#out + 1] = to end
    end
    return out
end

local function SendEvent(db, to, id)
    local e = db.events[id]
    if e and e.owner == db.me.gid and R.Shared("events") then N.Send(to, "EVT", db.alliance.id, { EventFields(id, e) }) end
end
local function SendSigns(db, to, id, only)
    if not R.Shared("signups") then return end
    for _, text in ipairs(SignTexts(db, id, db.me.gid, only)) do N.Send(to, "SGN", db.alliance.id, { id, text }) end
end

local function PushEvent(db, id)
    if not N.Acting() then return end
    for _, to in ipairs(Peers(db)) do SendEvent(db, to, id) end
end
local function PushSign(db, id, name)
    if not N.Acting() then return end
    for _, to in ipairs(Peers(db)) do SendSigns(db, to, id, name) end
end

-- Verzeichnis unseres Eigenen: prüfwert, text
local function Index(db)
    local list, now = {}, Now()
    for id, e in pairs(db.events) do
        local mine = e.owner == db.me.gid and R.Shared("events")
        local signs = R.Shared("signups") and not e.deleted and SignHash(db, id, db.me.gid) or "0.0"
        if (e.t or 0) > now - SHOW_AFTER and (mine or signs ~= "0.0") then
            list[#list + 1] = { t = e.t, id = id, text = ("%s,%s,%d,%s"):format(id, mine and (e.deleted and "d" or "e") or "s", mine and e.ver or 0, signs) }
        end
    end
    table.sort(list, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.id < b.id end)
    local rows, hash = {}, 0
    for i = 1, math.min(LIST_MAX, #list) do rows[i] = list[i].text end
    local text = table.concat(rows, ";")
    for i = 1, #text do hash = (hash * 31 + text:byte(i)) % 1000000007 end
    return tostring(hash), text
end

local function SendDigest(db, gid)
    if not R.Shared("events") and not R.Shared("signups") then return end
    local to = Known(db, gid) and N.PeerName(gid)
    if to then N.Send(to, "DIG", db.alliance.id, { (Index(db)) }) end
end

local inSync = {}   -- [gid] = Prüfwert, zu dem nichts mehr fehlte

local tellPeers = N.OnOnline
N.OnOnline = function(gid)
    tellPeers(gid)
    inSync[gid] = nil
    local db = Ready()
    if db and N.Acting() then SendDigest(db, gid) end
end
function E.DigestAll()
    local db = Ready()
    if not db or not N.Acting() then return end
    for gid in pairs(db.guilds) do SendDigest(db, gid) end
end

---------------------------------------------------------------------
-- Von anderen Gilden
---------------------------------------------------------------------
local function ToGuildEvent(db, id) ns.Queue("GAE", nil, db.events[id].owner, EventFields(id, db.events[id])) end

N.On("EVT", function(f, _, gid)
    local db = Ready()
    local e = db and gid ~= "-" and ReadEvent(gid, f[1], f[2], f[3], f[4], f[5], f[6], f[7])
    if not e or not R.CanWrite(gid, e) then return end
    if not e.deleted and not db.events[f[1]] then
        local n = 0
        for _, x in pairs(db.events) do if x.owner == gid and not x.deleted then n = n + 1 end end
        if n >= OWN_MAX * 2 then return end   -- eine Gilde darf den Platz der anderen nicht füllen
    end
    if PutEvent(db, f[1], e) then ToGuildEvent(db, f[1]) end
end)

N.On("SGN", function(f, _, gid)
    local db, id = Ready(), R.Id(f[1])
    if not db or not id or gid == "-" then return end
    local news = {}
    ReadSigns(gid, f[2], function(name, s)
        -- für unsere Mitglieder spricht keine andere Gilde
        if not ns.IsGuildMember(name) and PutSign(db, id, name, s) then news[#news + 1] = name end
    end)
    if #news == 0 then return end
    local rows = {}
    for _, name in ipairs(news) do rows[#rows + 1] = SignTexts(db, id, gid, name)[1] end
    ns.Queue("GAS", nil, gid, id, table.concat(rows, ";"))
end)

N.On("DIG", function(f, sender, gid, alliance)
    if gid == "-" or not Ready() or inSync[gid] == f[1] then return end
    N.Send(sender, "GET", alliance, { "" })
end)

N.On("GET", function(f, sender, gid, alliance)
    local db = Ready()
    if not db or gid == "-" or not R.Allow("get" .. gid, 10, 60) then return end
    if f[1] == nil or f[1] == "" then
        if not R.Shared("events") and not R.Shared("signups") then return end
        N.Send(sender, "IDX", alliance, { Index(db) })
        return
    end
    local n = 0
    for id in f[1]:gmatch("[^;]+") do
        n = n + 1
        if n > LIST_MAX then return end
        if db.events[id] then
            SendEvent(db, sender, id)
            SendSigns(db, sender, id)
        end
    end
end)

N.On("IDX", function(f, sender, gid, alliance)
    local db = Ready()
    if not db or gid == "-" then return end
    local want, n = {}, 0
    for row in tostring(f[2] or ""):gmatch("[^;]+") do
        n = n + 1
        if n > LIST_MAX then break end
        local id, flag, ver, signs = row:match("^(%w+),([eds]),(%d+),([%d%.]+)$")
        local cur = id and db.events[id]
        if id and not (cur and cur.deleted) then
            local missing
            if flag == "e" then missing = not cur or (cur.owner == gid and tonumber(ver) > cur.ver)
            elseif flag == "d" then missing = cur and cur.owner == gid end
            -- Anmeldungen zu Events, die wir gar nicht kennen, sind uns egal
            if missing or (cur and flag ~= "d" and signs ~= "0.0" and signs ~= SignHash(db, id, gid)) then want[#want + 1] = id end
        end
    end
    if #want == 0 then inSync[gid] = f[1]
    else N.Send(sender, "GET", alliance, { table.concat(want, ";") }) end
end)

---------------------------------------------------------------------
-- In der eigenen Gilde
---------------------------------------------------------------------
ns.On("GAE", function(payload, sender)
    local db = sender ~= ns.Me() and not ns.Forwarded and Ready()
    if not db then return end
    local gid, id, ver, t, by, title, desc, deleted = strsplit(SEP, payload)
    local relay = R.FromOwnRelay(sender)
    if gid == db.me.gid then
        if not relay and not R.FromOfficer(sender) then return end
    elseif not relay or not Known(db, gid) then
        return
    end
    local e = ReadEvent(gid, id, ver, t, by, title, desc, deleted)
    if e and PutEvent(db, id, e) and gid == db.me.gid then PushEvent(db, id) end
end)

ns.On("GAS", function(payload, sender)
    local db = sender ~= ns.Me() and not ns.Forwarded and Ready()
    if not db then return end
    local gid, id, text = strsplit(SEP, payload)
    local relay = R.FromOwnRelay(sender)
    if not R.Id(id) or not Known(db, gid) then return end
    if not relay and (gid ~= db.me.gid or not ns.IsGuildMember(sender) or not R.Allow("gas" .. sender, 20, 30)) then return end
    ReadSigns(gid, text, function(name, s)
        -- jeder meldet nur sich selbst an; gesammelt darf es nur ein Relay weitergeben
        if not relay and not R.SameName(name, sender) then return end
        if (gid == db.me.gid) ~= ns.IsGuildMember(name) then return end
        if PutSign(db, id, name, s) and gid == db.me.gid then PushSign(db, id, name) end
    end)
end)

local function GuildHash(db)
    local live, signs = {}, 0
    for id, e in pairs(db.events) do
        if e.deleted or Live(db, e) then live[id] = e end
        if Live(db, e) then for _, s in pairs(db.signups[id] or {}) do signs = (signs + s.ver) % 1000000007 end end
    end
    return ns.SyncHash(live) .. "/" .. signs
end

-- Alles an die Gilde (nur der zuständige Relay)
local function ShareAll()
    local db = Ready()
    if not db or not N.Acting() then return end
    for id, e in pairs(db.events) do
        if e.deleted or Live(db, e) then
            ToGuildEvent(db, id)
            local owners = {}
            for _, s in pairs(db.signups[id] or {}) do owners[s.owner] = true end
            for gid in pairs(owners) do
                for _, text in ipairs(SignTexts(db, id, gid)) do ns.Queue("GAS", nil, gid, id, text) end
            end
        end
    end
end

-- Eigenes noch einmal melden: ein Relay könnte es verpasst haben
local function ShareMine()
    local db = Ready()
    if not db then return end
    for id, e in pairs(db.events) do
        if e.owner == db.me.gid and e.by == ns.Me() and R.IsManager() and (e.deleted or Live(db, e)) then ToGuildEvent(db, id) end
        if Live(db, e) then
            for _, text in ipairs(SignTexts(db, id, db.me.gid, ns.Me())) do ns.Queue("GAS", nil, db.me.gid, id, text) end
        end
    end
end

function E.Ask()
    local db = Ready()
    if db then ns.Queue("GAX", nil, GuildHash(db)) end
end
ns.On("GAX", function(payload, sender)
    local db = sender ~= ns.Me() and not ns.Forwarded and Ready()
    if not db or payload == GuildHash(db) or not R.Allow("gax" .. sender, 1, 10) then return end
    if N.Acting() then ns.AnswerSoon("allianceEvents", ShareAll)
    elseif R.FromOwnRelay(sender) then ns.AnswerSoon("allianceMine", ShareMine) end
end)

---------------------------------------------------------------------
-- Anlegen, ändern, löschen, anmelden. Alle: true (und die Kennung), oder nil und ein Text
---------------------------------------------------------------------
local function Manager()
    local db = Ready()
    if not db then return nil, L["Deine Gilde ist in keiner Allianz."] end
    if not R.IsManager() then return nil, L["Nur Offiziere können Allianz-Events anlegen oder ändern."] end
    return db
end

local function Save(db, id, e)
    if not PutEvent(db, id, e) then return nil, L["Das Event konnte nicht gespeichert werden."] end
    ToGuildEvent(db, id)
    PushEvent(db, id)
    return true, id
end

local function Own(db, id)
    local e = id and db.events[id]
    if not e or e.deleted then return nil, L["Dieses Event gibt es nicht."] end
    if e.owner ~= db.me.gid then return nil, L["Das Event gehört einer anderen Gilde."] end
    return e
end

local function CheckInput(t, title)
    title = R.Text(title, 40)
    if title == "" then return nil, L["Bitte einen Titel eingeben."] end
    if type(t) ~= "number" or t <= Now() then return nil, L["Der Termin liegt in der Vergangenheit."] end
    return title
end

function E.Create(t, title, desc)
    local db, why = Manager()
    if not db then return nil, why end
    if not R.Shared("events") then return nil, L["Allianz-Events sind für deine Gilde aus. Einschalten: /gp allianz events an"] end
    title, why = CheckInput(t, title)
    if not title then return nil, why end
    local n = 0
    for _, x in ipairs(E.List()) do if x.e.owner == db.me.gid then n = n + 1 end end
    if n >= OWN_MAX then return nil, (L["Höchstens %d kommende Allianz-Events je Gilde."]):format(OWN_MAX) end
    return Save(db, A.NewId(), { owner = db.me.gid, ver = Now(), t = t, title = title, desc = R.Text(desc, 120), by = ns.Me() })
end

function E.Edit(id, t, title, desc)
    local db, why = Manager()
    if not db then return nil, why end
    local e
    e, why = Own(db, id)
    if not e then return nil, why end
    title, why = CheckInput(t, title)
    if not title then return nil, why end
    return Save(db, id, { owner = e.owner, ver = math.max(Now(), e.ver + 1), t = t, title = title,
        desc = desc and R.Text(desc, 120) or e.desc, by = ns.Me() })
end

function E.Delete(id)
    local db, why = Manager()
    if not db then return nil, why end
    local e
    e, why = Own(db, id)
    if not e then return nil, why end
    return Save(db, id, { owner = e.owner, ver = math.max(Now(), e.ver + 1), t = e.t, by = ns.Me(), deleted = true })
end

function E.SignUp(id, status, role)
    local db = Ready()
    if not db then return nil, L["Deine Gilde ist in keiner Allianz."] end
    local e = id and db.events[id]
    if not e or not Live(db, e) then return nil, L["Dieses Event gibt es nicht."] end
    if e.t <= Now() then return nil, L["Das Event hat schon begonnen."] end
    if not STATUS[status] then return nil, L["Bitte ja, vielleicht oder nein angeben."] end
    if e.owner ~= db.me.gid and not R.Shared("signups") then
        return nil, L["Anmeldungen bei anderen Gilden sind für deine Gilde aus. Ein Offizier kann sie einschalten: /gp allianz anmeldungen an"]
    end
    local me = ns.Me()
    local cur = db.signups[id] and db.signups[id][me]
    if status == "no" then role = nil
    else
        role = ROLE[role or ""] and role or cur and cur.r or ROLE[GuildPrideDB.role or ""] and GuildPrideDB.role or "DAMAGER"
    end
    if not PutSign(db, id, me, { owner = db.me.gid, ver = math.max(Now(), (cur and cur.ver or 0) + 1), s = status, r = role }) then
        return nil, L["Das Event ist voll."]
    end
    ns.Queue("GAS", nil, db.me.gid, id, SignTexts(db, id, db.me.gid, me)[1])
    PushSign(db, id, me)
    return true
end

-- Anmeldungen: { yes = { {name, gid, r}, … }, maybe, no }, nach Gilde und Name
function E.Signups(id)
    local db, out = Ready(), { yes = {}, maybe = {}, no = {} }
    for name, s in pairs(db and db.signups[id] or {}) do
        if out[s.s] and Known(db, s.owner) then table.insert(out[s.s], { name = name, gid = s.owner, guild = G.NameOf(s.owner), r = s.r }) end
    end
    for _, list in pairs(out) do
        table.sort(list, function(a, b) if a.guild ~= b.guild then return a.guild < b.guild end return a.name < b.name end)
    end
    return out
end

---------------------------------------------------------------------
-- Befehle: /gp allianz event …
---------------------------------------------------------------------
local shown = {}   -- Kennungen, wie zuletzt aufgelistet

function E.Counts(id)
    local s, r = E.Signups(id), { TANK = 0, HEALER = 0, DAMAGER = 0 }
    for _, x in ipairs(s.yes) do if r[x.r or ""] then r[x.r] = r[x.r] + 1 end end
    return (L["%d Zusagen (%d Tank, %d Heiler, %d DD)"]):format(#s.yes, r.TANK, r.HEALER, r.DAMAGER)
end

function E.PrintList()
    local db, list = Ready(), E.List()
    if not db then ns.Print(L["Deine Gilde ist in keiner Allianz."]); return end
    shown = {}
    if #list == 0 then ns.Print(L["Keine kommenden Allianz-Events."]) end
    for i, x in ipairs(list) do
        shown[i] = x.id
        local s = db.signups[x.id] and db.signups[x.id][ns.Me()]
        ns.Print(("|cffffd100%d.|r %s · %s <%s> · %s%s"):format(i, ns.FormatDate(x.e.t, "short"), x.e.title, G.NameOf(x.e.owner),
            E.Counts(x.id), s and (" · " .. STATUS_TEXT[s.s]) or ""))
    end
    ns.Print(L["/gp allianz event: Nummer · ja Nummer [tank/heiler/dd] · vielleicht Nummer · nein Nummer · neu TT.MM. HH:MM Titel · ändern Nummer TT.MM. HH:MM Titel · löschen Nummer"])
end

local function PrintEvent(id)
    local db = Ready()
    local e = db and id and db.events[id]
    if not e or not Live(db, e) then return nil, L["Dieses Event gibt es nicht."] end
    ns.Print(("|cffffd100%s|r <%s> · %s · %s"):format(e.title, G.NameOf(e.owner), ns.FormatDate(e.t, "long"), Short(e.by)))
    local signs = E.Signups(id)
    for _, key in ipairs({ "yes", "maybe", "no" }) do
        local names = {}
        for i, x in ipairs(signs[key]) do names[i] = ("%s <%s>%s"):format(Short(x.name), x.guild, x.r and (" " .. ROLE_TEXT[x.r]) or "") end
        if #names > 0 then ns.Print(("%s (%d): %s"):format(STATUS_TEXT[key], #names, table.concat(names, ", "))) end
    end
    return true
end

local ANSWER = { ja = "yes", yes = "yes", vielleicht = "maybe", maybe = "maybe", nein = "no", no = "no" }
local ROLE_WORD = { tank = "TANK", heiler = "HEALER", heal = "HEALER", healer = "HEALER", dd = "DAMAGER", dps = "DAMAGER" }
local NEW = { neu = true, new = true, create = true }
local CHANGE = { ["ändern"] = true, aendern = true, edit = true }
local DELETE = { ["löschen"] = true, loeschen = true, delete = true }

local function ByNumber(text)
    local n = tonumber(text)
    if not shown[1] then for i, x in ipairs(E.List()) do shown[i] = x.id end end
    return n and shown[n] or nil
end

-- „TT.MM. HH:MM Titel“ → Zeit, Titel oder nil, Text
local function ReadDate(text)
    local day, clock, title = (text or ""):match("^(%S+)%s+(%S+)%s+(.+)$")
    if not day then return nil, L["Bitte so angeben: 24.12. 20:00 Titel"] end
    local t = ns.EventsX.ParseDate(day, clock)
    if not t then return nil, L["Bitte so angeben: 24.12. 20:00 Titel"] end
    return t, title
end

function E.Command(arg)
    local word, rest = strtrim(arg or ""):match("^(%S*)%s*(.*)$")
    word = word:lower()
    if word == "" then E.PrintList(); return end
    local ok, why
    if NEW[word] then
        local t, title = ReadDate(rest)
        if t then ok, why = E.Create(t, title) else why = title end
    elseif CHANGE[word] then
        local n, more = rest:match("^(%d+)%s+(.+)$")
        local t, title = ReadDate(more)
        if t then ok, why = E.Edit(ByNumber(n), t, title) else why = title end
    elseif DELETE[word] then
        ok, why = E.Delete(ByNumber(rest))
    elseif ANSWER[word] then
        local n, role = rest:match("^(%d+)%s*(%S*)")
        ok, why = E.SignUp(ByNumber(n), ANSWER[word], ROLE_WORD[(role or ""):lower()])
    elseif tonumber(word) then
        ok, why = PrintEvent(ByNumber(word))
        if ok then return end
    else
        E.PrintList()
        return
    end
    ns.Print(ok and L["Erledigt."] or why)
end

---------------------------------------------------------------------
-- Takt
---------------------------------------------------------------------
local reminded = {}
function E.Remind()
    local db = Ready()
    if not db then return end
    for id, e in pairs(db.events) do
        local s = db.signups[id] and db.signups[id][ns.Me()]
        local left = Live(db, e) and e.t - Now() or 0
        if s and s.s ~= "no" and left > 0 and left <= REMIND and reminded[id] ~= e.t then
            reminded[id] = e.t
            ns.Print((L["Allianz-Event in %d Min.: |cffffd100%s|r"]):format(math.ceil(left / 60), e.title))
        end
    end
end

-- Events und Anmeldungen getrennter Gilden vergessen
function E.Clean()
    local db = Ready()
    if not db then return end
    for id, e in pairs(db.events) do
        if not Known(db, e.owner) then db.events[id] = nil; db.signups[id] = nil end
    end
    for _, list in pairs(db.signups) do
        for name, s in pairs(list) do if not Known(db, s.owner) then list[name] = nil end end
    end
    A.Prune()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    C_Timer.After(45, function()
        if not Ready() then return end
        E.Clean()
        E.Ask()
        if not N.Acting() then ShareMine() end
    end)
end)
ns.Every(60, E.Remind)
ns.Every(DIGEST, function() E.Clean(); E.DigestAll() end)
