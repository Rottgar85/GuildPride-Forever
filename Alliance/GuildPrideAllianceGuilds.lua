-- GuildPride: Gildenallianz – gründen, einladen, beitreten, trennen, Relays, /gp allianz
-- Zwischen Gilden:
--   INV  einladung · allianzname · gildenname · gid        Einladung an einen Offizier
--   ACC  einladung · gid · gildenname · ver · relays       angenommen; erst die Bestätigung verbindet
--   CNF  einladung · gid · gildenname · ver · relays · allianzname
--   REJ  einladung          BYE  –          GLD  gildenname · ver · relays
-- In der eigenen Gilde, nur direkt von Offizieren (GAG auch vom eigenen Relay, siehe dort):
--   GAC  ver · allianz ("" = keine) · name · gid · relays · freigaben
--   GAG  gid · ver · name · relays · gelöscht (0/1)
--   GAQ  ver · prüfwert                     ist mein Stand noch richtig? Offiziere antworten
-- Die Allianz-Kennung (db.alliance.id) ist zugleich der Schlüssel der Allianz: zufällig, nie aus dem
-- Kanal-Schlüssel der Gilde abgeleitet. Vor Mitlesen schützt sie nicht, sie trennt Allianzen.
local ADDON, ns = ...
local L = ns.L
local A = ns.Alliance
local R, N = A.Rules, A.Net
local SEP = ns.SEP

local G = {}
A.Guilds = G
local RELAYS_MAX, INVITES_MAX, NAME_MAX = 8, 5, 40

local function Me() return ns.Me() end
local function Now() return math.floor(GetServerTime()) end
local function Short(name) return Ambiguate(name or "?", "none") end
function G.GuildName() return R.Text((GetGuildInfo("player")), NAME_MAX) end

local function Join(list) return table.concat(list or {}, ",") end
-- Relay-Liste aus einer Nachricht: gültige Namen, ohne Doppelte, höchstens RELAYS_MAX
local function Relays(text)
    local out, had = {}, {}
    for n in tostring(text or ""):gmatch("[^,]+") do
        n = R.Name(n) and ns.Normalize(n)
        if n and not had[n] and #out < RELAYS_MAX then had[n] = true; out[#out + 1] = n end
    end
    return out
end
local function Has(list, name)
    for i, n in ipairs(list) do if R.SameName(n, name) then return i end end
    return nil
end

local function Active(db)
    local out = {}
    for gid, g in pairs(db.guilds) do
        if g.state == "active" and not g.deleted then out[#out + 1] = { gid = gid, g = g } end
    end
    table.sort(out, function(a, b) return (a.g.name or "") < (b.g.name or "") end)
    return out
end

-- Verbundene Gilden nach Name: { { gid, g }, … }
function G.List()
    local db = A.DB()
    return db and Active(db) or {}
end
-- Name einer Gilde (auch unserer)
function G.NameOf(gid)
    local db = A.DB()
    if db and gid == db.me.gid then return G.GuildName() end
    return db and db.guilds[gid] and db.guilds[gid].name or "?"
end

---------------------------------------------------------------------
-- Stand in der eigenen Gilde verteilen
---------------------------------------------------------------------
local function SharesText(db)
    local t = {}
    for i, k in ipairs(A.SHARES) do t[i] = db.me.shares[k] and "1" or "0" end
    return table.concat(t)
end

local function ShareGuild(gid, g)
    ns.Queue("GAG", nil, gid, g.ver, g.name or "", Join(g.relays), g.deleted and 1 or 0)
end
function G.Share()
    local db = A.DB()
    if not db or not db.me.ver then return end
    local a = db.alliance
    ns.Queue("GAC", nil, db.me.ver, a and a.id or "", a and a.name or "", a and db.me.gid or "",
        a and Join(db.me.relays) or "", SharesText(db))
    if a then for gid, g in pairs(db.guilds) do ShareGuild(gid, g) end end
end

-- Unsere Angaben an die verbundenen Gilden (nur Relays)
function G.TellPeers(only)
    local db = A.DB()
    if not db or not db.alliance or not N.IsRelay() then return end
    for _, x in ipairs(Active(db)) do
        local to = (not only or only == x.gid) and N.PeerName(x.gid)
        if to then N.Send(to, "GLD", db.alliance.id, { G.GuildName(), db.me.ver or 0, Join(db.me.relays) }) end
    end
end
N.OnOnline = function(gid) G.TellPeers(gid) end

local function Changed() if ns.RefreshUI then ns.RefreshUI() end end

-- Etwas an unserer Seite geändert (nur Offiziere): neue Version, allen sagen
local function Touch(db)
    db.me.ver = math.max(Now(), (db.me.ver or 0) + 1)
    G.Share()
    G.TellPeers()
    if A.Events then A.Events.DigestAll() end
    Changed()
end

-- Allianz vergessen; Freigaben zurück auf aus
local function Wipe(db)
    if db.alliance then N.Clear() end
    db.alliance, db.me.gid = nil, nil
    for _, k in ipairs({ "guilds", "events", "signups", "chat", "outbox" }) do wipe(db[k]) end
    db.me.relays = {}
    for _, k in ipairs(A.SHARES) do db.me.shares[k] = false end
end

-- Partnergilde eintragen oder ändern; behält, wann sie zuletzt da war
local function PutGuild(db, gid, name, relays, ver)
    local cur = db.guilds[gid]
    return A.Put("guilds", gid, { name = R.Text(name, NAME_MAX), relays = relays, ver = ver, state = "active",
        seen = cur and cur.seen or nil })
end
local function DropGuild(db, gid)
    local cur = db.guilds[gid]
    if not cur or cur.deleted then return false end
    A.Put("guilds", gid, { ver = math.max(Now(), (cur.ver or 0) + 1), deleted = true })
    ShareGuild(gid, db.guilds[gid])
    Changed()
    return true
end

-- Darf diese Relay-Liste für die Gilde gid gelten? Keiner davon aus unserer Gilde oder schon Relay
-- einer anderen – sonst wäre nicht klar, für wen er spricht.
local function RelaysFree(gid, relays)
    for _, n in ipairs(relays) do
        if ns.IsGuildMember(n) then return false end
        local other = R.PeerOf(n)
        if other and other ~= gid then return false end
    end
    return #relays > 0
end

ns.On("GAC", function(payload, sender)
    if not A.Enabled() or sender == Me() or not R.FromOfficer(sender) then return end
    local db = A.DB()
    local ver, id, name, gid, relays, shares = strsplit(SEP, payload)
    ver = ns.Stamp(ver)
    if not db or ver <= (db.me.ver or 0) then return end
    if id == "" then
        Wipe(db)
    else
        if not R.Id(id) or not R.Id(gid) then return end
        if db.alliance and db.alliance.id ~= id then Wipe(db) end
        db.alliance = { id = id, name = R.Text(name, NAME_MAX), ver = ver }
        db.me.gid, db.me.relays = gid, Relays(relays)
        for i, k in ipairs(A.SHARES) do db.me.shares[k] = (shares or ""):sub(i, i) == "1" end
    end
    db.me.ver = ver
    G.TellPeers()
    if A.Events then A.Events.DigestAll() end   -- vielleicht ist eine Freigabe dazugekommen
    Changed()
end)

-- Der eigene Relay darf nur ändern, was er von der Partnergilde hört: schon bekannte Gilden
ns.On("GAG", function(payload, sender)
    if not A.Enabled() or sender == Me() then return end
    local officer = R.FromOfficer(sender)
    if not officer and not R.FromOwnRelay(sender) then return end
    local db = A.DB()
    local gid, ver, name, relays, deleted = strsplit(SEP, payload)
    ver = ns.Stamp(ver)
    if not db or not db.alliance or not R.Id(gid) or ver == 0 or gid == db.me.gid then return end
    local cur = db.guilds[gid]
    if not officer and (not cur or cur.deleted) then return end
    if deleted == "1" then
        A.Put("guilds", gid, { ver = ver, deleted = true })
    else
        local list = Relays(relays)
        if RelaysFree(gid, list) then PutGuild(db, gid, name, list, ver) end
    end
    Changed()
end)

local function Ask()
    local db = A.DB()
    if db then ns.Queue("GAQ", nil, db.me.ver or 0, ns.SyncHash(db.guilds)) end
end
G.Ask = Ask
ns.On("GAQ", function(payload, sender)
    if not A.Enabled() or sender == Me() or ns.Forwarded then return end
    N.Hello(true)   -- wer neu da ist, erfährt so gleich, welche Gilden erreichbar sind
    if not R.IsManager() then return end
    local db = A.DB()
    if not db or not R.Allow("gaq" .. sender, 1, 10) then return end
    local ver, hash = strsplit(SEP, payload)
    ver = ns.Stamp(ver)
    local mine = db.me.ver or 0
    if ver > mine then
        if R.Allow("gaq", 1, 60) then Ask() end   -- er weiß mehr als ich
    elseif mine > 0 and (ver < mine or hash ~= ns.SyncHash(db.guilds)) then
        ns.AnswerSoon("alliance", G.Share)
    end
end)

---------------------------------------------------------------------
-- Gründen und Relays. Alle Aktionen: true, oder nil und ein Text für den Spieler
---------------------------------------------------------------------
local function Manager(needAlliance)
    local db, why = A.DB()
    if not db then
        return nil, why == "neuer" and L["Die Allianz-Daten stammen von einer neueren GuildPride-Version."] or L["Dafür musst du in einer Gilde sein."]
    end
    if not R.IsManager() then return nil, L["Nur Offiziere können die Allianz verwalten."] end
    if needAlliance and not db.alliance then return nil, L["Deine Gilde ist in keiner Allianz."] end
    return db
end

local function AddMe(db)
    if Has(db.me.relays, Me()) then return end
    table.insert(db.me.relays, 1, Me())
    while #db.me.relays > RELAYS_MAX do table.remove(db.me.relays) end
end

function G.Create(name)
    local db, why = Manager()
    if not db then return nil, why end
    if db.alliance then return nil, L["Deine Gilde ist schon in einer Allianz."] end
    name = R.Text(name, NAME_MAX)
    if name == "" then return nil, L["Bitte einen Namen angeben: /gp allianz gründen Name"] end
    Wipe(db)
    db.alliance = { id = A.NewId(), name = name, ver = Now() }
    db.me.gid, db.me.relays = A.NewId(), { Me() }
    Touch(db)
    return true
end

-- Name aus der eigenen Gildenliste (Groß- und Kleinschreibung egal), oder nil
local function FromRoster(text)
    for _, m in ipairs(ns.RosterList()) do
        if R.SameName(m.full, text) or R.SameName(Ambiguate(m.full, "guild"), text) then return m.full end
    end
    return nil
end

function G.AddRelay(text)
    local db, why = Manager(true)
    if not db then return nil, why end
    local name = FromRoster(text)
    if not name then return nil, L["Diesen Charakter gibt es in deiner Gilde nicht."] end
    if Has(db.me.relays, name) then return nil, L["Dieser Charakter ist schon Relay."] end
    if #db.me.relays >= RELAYS_MAX then return nil, (L["Höchstens %d Relays."]):format(RELAYS_MAX) end
    db.me.relays[#db.me.relays + 1] = name
    Touch(db)
    return true
end

function G.RemoveRelay(text)
    local db, why = Manager(true)
    if not db then return nil, why end
    local i = Has(db.me.relays, text)
    if not i then return nil, L["Dieser Charakter ist kein Relay."] end
    if #db.me.relays == 1 then return nil, L["Der letzte Relay bleibt, sonst reißt die Verbindung ab."] end
    table.remove(db.me.relays, i)
    Touch(db)
    return true
end

-- Freigabe für die ganze Gilde ein- oder ausschalten
function G.SetShare(key, on)
    local db, why = Manager(true)
    if not db then return nil, why end
    on = on and true or false
    if db.me.shares[key] ~= on then
        db.me.shares[key] = on
        Touch(db)
    end
    return true
end

---------------------------------------------------------------------
-- Einladen und beitreten
---------------------------------------------------------------------
local function OpenInvites(db, dir)
    local n = 0
    for _, i in pairs(db.invites) do if i.dir == dir and i.state ~= "done" then n = n + 1 end end
    return n
end

-- Neueste Einladung in dieser Richtung, deren Stand in states vorkommt
local function Newest(db, dir, states)
    local best
    for id, i in pairs(db.invites) do
        if i.dir == dir and states[i.state] and (not best or i.t > db.invites[best].t) then best = id end
    end
    return best
end

function G.Invite(name)
    local db, why = Manager(true)
    if not db then return nil, why end
    name = R.Name(strtrim(name or ""))
    name = name and ns.Normalize(name)
    if not name then return nil, L["Bitte einen Offizier der anderen Gilde angeben: /gp allianz einladen Name"] end
    if R.SameName(name, Me()) or FromRoster(name) then return nil, L["Dieser Charakter ist in deiner Gilde."] end
    A.Prune()
    if OpenInvites(db, "out") >= INVITES_MAX then return nil, L["Zu viele offene Einladungen."] end
    if not Has(db.me.relays, Me()) then AddMe(db); Touch(db) end   -- die Antwort kommt an mich
    local id = A.NewId()
    db.invites[id] = { who = name, dir = "out", alliance = db.alliance.id, t = Now(), state = "sent" }
    N.Send(name, "INV", db.alliance.id, { id, db.alliance.name, G.GuildName(), db.me.gid }, function(ok)
        if ok then
            ns.Print((L["Die Einladung ist bei |cffffd100%s|r angekommen. Gezeigt wird sie dort nur Offizieren."]):format(Short(name)))
        else
            db.invites[id] = nil
            Changed()
            ns.Print((L["|cffffd100%s|r hat nicht geantwortet: offline oder ohne passende GuildPride-Version."]):format(Short(name)))
        end
    end)
    return true
end

N.On("INV", function(f, sender, _, alliance)
    local db = A.DB()
    local id, gid = R.Id(f[1]), R.Id(f[4])
    if not db or not R.IsManager() or not id or not gid or not R.Id(alliance) then return end
    if db.alliance and db.alliance.id ~= alliance then return end
    if gid == db.me.gid or (db.guilds[gid] and not db.guilds[gid].deleted) or db.invites[id] then return end
    A.Prune()
    if not R.Allow("inv" .. sender, 2, 60) then return end
    -- eine neue Einladung desselben Spielers ersetzt seine alte, noch unbeantwortete
    for k, i in pairs(db.invites) do
        if i.dir == "in" and i.state == "asked" and R.SameName(i.who, sender) then db.invites[k] = nil end
    end
    if OpenInvites(db, "in") >= INVITES_MAX then return end
    local inv = { who = sender, dir = "in", alliance = alliance, t = Now(), state = "asked",
        name = R.Text(f[2], NAME_MAX), guild = R.Text(f[3], NAME_MAX), gid = gid }
    db.invites[id] = inv
    ns.Print((L["|cffffd100%s|r (%s) lädt deine Gilde in die Allianz „%s“ ein: /gp allianz annehmen"]):format(Short(sender), inv.guild, inv.name))
    ns.Popup("GUILDPRIDE_ALLIANCE_INVITE", Short(sender) .. " (" .. inv.guild .. ")", inv.name, id)
    Changed()
end)

-- Einladung annehmen (id nil: die neueste offene)
function G.Accept(id)
    local db, why = Manager()
    if not db then return nil, why end
    A.Prune()
    id = id or Newest(db, "in", { asked = true, accepted = true })
    local inv = id and db.invites[id]
    if not inv or inv.dir ~= "in" or inv.state == "done" then return nil, L["Keine offene Einladung."] end
    if db.alliance and db.alliance.id ~= inv.alliance then return nil, L["Deine Gilde ist schon in einer Allianz."] end
    inv.state = "accepted"
    inv.myGid = db.me.gid or inv.myGid or A.NewId()
    if db.alliance then AddMe(db) end
    N.Send(inv.who, "ACC", inv.alliance, { id, inv.myGid, G.GuildName(), db.me.ver or Now(), Join(db.alliance and db.me.relays or { Me() }) }, function(ok)
        if ok then ns.Print((L["Zusage an |cffffd100%s|r geschickt. Jetzt muss die andere Seite noch bestätigen."]):format(Short(inv.who)))
        else ns.Print((L["|cffffd100%s|r ist gerade nicht erreichbar. Später noch einmal: /gp allianz annehmen"]):format(Short(inv.who))) end
    end)
    return true
end

function G.Decline(id)
    local db = A.DB()
    local inv = db and db.invites[id]
    if not inv or inv.state == "done" or inv.state == "confirming" then return end
    db.invites[id] = nil
    N.Send(inv.who, "REJ", inv.alliance, { id })
    Changed()
end

-- Gehört die Antwort zu einer offenen Einladung mit genau diesem Spieler?
local function Find(db, id, sender, alliance, dir)
    local inv = db and R.Id(id) and db.invites[id]
    if not inv or inv.alliance ~= alliance or not R.SameName(inv.who, sender) or (dir and inv.dir ~= dir) then return nil end
    return inv
end

-- Angaben der anderen Gilde: brauchbar? Der Absender muss selbst einer der Relays sein.
local function Usable(db, gid, relays, sender)
    return R.Id(gid) and gid ~= db.me.gid and Has(relays, sender) and RelaysFree(gid, relays) and true or false
end

N.On("ACC", function(f, sender, _, alliance)
    local db = A.DB()
    local inv = Find(db, f[1], sender, alliance, "out")
    if not inv or not R.IsManager() or not db.alliance or (inv.state ~= "sent" and inv.state ~= "accepted") then return end
    local relays = Relays(f[5])
    if not Usable(db, f[2], relays, sender) then A.Log("Zusage von %s unbrauchbar", sender); return end
    inv.state, inv.who, inv.gid, inv.relays = "accepted", sender, f[2], relays
    inv.guild, inv.ver = R.Text(f[3], NAME_MAX), math.max(ns.Stamp(f[4]), 1)
    ns.Print((L["|cffffd100%s|r sagt für die Gilde „%s“ zu: /gp allianz bestätigen"]):format(Short(sender), inv.guild))
    ns.Popup("GUILDPRIDE_ALLIANCE_CONFIRM", Short(sender), inv.guild, f[1])
    Changed()
end)

local function SendConfirm(db, id, inv)
    inv.sentAt = Now()
    N.Send(inv.who, "CNF", inv.alliance, { id, db.me.gid, G.GuildName(), db.me.ver or Now(), Join(db.me.relays), db.alliance.name },
        function(ok) if ok then inv.state = "done" end end)
end

-- Der Vermerk „getrennt“ einer früheren Verbindung muss überboten werden
local function VerAfter(db, gid, ver)
    local cur = db.guilds[gid]
    return cur and cur.deleted and math.max(ver, cur.ver + 1) or ver
end

-- Zusage bestätigen (id nil: die neueste)
function G.Confirm(id)
    local db, why = Manager(true)
    if not db then return nil, why end
    id = id or Newest(db, "out", { accepted = true })
    local inv = id and db.invites[id]
    if not inv or inv.dir ~= "out" or inv.state ~= "accepted" then return nil, L["Keine Zusage, die du bestätigen könntest."] end
    AddMe(db)
    if not PutGuild(db, inv.gid, inv.guild, inv.relays, VerAfter(db, inv.gid, inv.ver)) then
        return nil, L["Diese Gilde ist schon verbunden, oder die Allianz ist voll."]
    end
    inv.state = "confirming"
    Touch(db)
    SendConfirm(db, id, inv)
    ns.Print((L["Verbunden mit der Gilde „%s“."]):format(inv.guild))
    return true
end

-- Noch nicht quittierte Bestätigungen jede Minute wiederholen
function G.Retry()
    local db = A.Enabled() and A.DB()
    if not db or not db.alliance then return end
    for id, inv in pairs(db.invites) do
        if inv.state == "confirming" and Now() - inv.t < A.INVITE_TTL and Now() - (inv.sentAt or 0) >= 60 then
            SendConfirm(db, id, inv)
        end
    end
end

N.On("CNF", function(f, sender, _, alliance)
    local db = A.DB()
    local inv = Find(db, f[1], sender, alliance, "in")
    -- nur, was ein Offizier hier auch angenommen hat
    if not inv or inv.state ~= "accepted" or not R.IsManager() then return end
    if db.alliance and db.alliance.id ~= alliance then return end
    local relays, ver = Relays(f[5]), math.max(ns.Stamp(f[4]), 1)
    if f[2] ~= inv.gid or not Usable(db, f[2], relays, sender) then return end
    if not db.alliance then
        Wipe(db)
        db.alliance = { id = alliance, name = R.Text(f[6], NAME_MAX), ver = Now() }
        db.me.gid = inv.myGid
    end
    AddMe(db)
    PutGuild(db, inv.gid, f[3], relays, VerAfter(db, inv.gid, ver))
    inv.state = "done"
    Touch(db)
    ns.Print((L["Deine Gilde ist jetzt in der Allianz „%s“, verbunden mit „%s“."]):format(db.alliance.name, R.Text(f[3], NAME_MAX)))
end)

N.On("REJ", function(f, sender, _, alliance)
    local db = A.DB()
    local inv = Find(db, f[1], sender, alliance)
    if not inv or inv.state == "done" or inv.state == "confirming" then return end
    db.invites[f[1]] = nil
    Changed()
    ns.Print((L["|cffffd100%s|r hat die Allianz abgelehnt."]):format(Short(sender)))
end)

N.On("GLD", function(f, _, gid)
    local db, relays = A.DB(), Relays(f[3])
    if not db or gid == "-" or not RelaysFree(gid, relays) then return end
    if PutGuild(db, gid, f[1], relays, ns.Stamp(f[2])) then
        ShareGuild(gid, db.guilds[gid])
        Changed()
    end
end)

---------------------------------------------------------------------
-- Trennen und verlassen
---------------------------------------------------------------------
local function SendBye(g, alliance)
    for _, to in ipairs(g.relays or {}) do N.Send(to, "BYE", alliance, {}) end
end

N.On("BYE", function(_, _, gid)
    local db = A.DB()
    local g = db and db.guilds[gid]
    local name = g and g.name
    if name and DropGuild(db, gid) then ns.Print((L["Die Gilde „%s“ hat die Verbindung getrennt."]):format(name)) end
end)

local function NeedRelay()
    if N.IsRelay() then return true end
    return nil, L["Das geht nur mit einem Relay-Charakter, sonst erfährt es die andere Gilde nicht."]
end

function G.Disconnect(name)
    local db, why = Manager(true)
    if not db then return nil, why end
    local ok
    ok, why = NeedRelay()
    if not ok then return nil, why end
    for _, x in ipairs(Active(db)) do
        if (x.g.name or ""):lower() == strtrim(name or ""):lower() then
            SendBye(x.g, db.alliance.id)
            DropGuild(db, x.gid)
            return true
        end
    end
    return nil, L["Mit dieser Gilde seid ihr nicht verbunden."]
end

function G.Leave()
    local db, why = Manager(true)
    if not db then return nil, why end
    local ok
    ok, why = NeedRelay()
    if not ok then return nil, why end
    local id, list = db.alliance.id, Active(db)
    Wipe(db)
    wipe(db.invites)
    for _, x in ipairs(list) do SendBye(x.g, id) end
    Touch(db)
    return true
end

---------------------------------------------------------------------
-- Rückfragen
---------------------------------------------------------------------
local function Say(ok, why)
    if not ok and why then ns.Print(why) end
    return ok
end

StaticPopupDialogs["GUILDPRIDE_ALLIANCE_INVITE"] = {
    text = L["%s lädt deine Gilde in die Allianz „%s“ ein.\n\nGuildPride kann nicht prüfen, ob dieser Spieler wirklich für seine Gilde spricht. Nimm nur an, wenn ihr euch abgesprochen habt. Geteilt wird zunächst nichts."],
    button1 = L["Annehmen"], button2 = L["Ablehnen"],
    OnAccept = function(_, id) Say(G.Accept(id)) end,
    OnCancel = function(_, id, reason) if id and reason == "clicked" then G.Decline(id) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs["GUILDPRIDE_ALLIANCE_CONFIRM"] = {
    text = L["%s sagt für die Gilde „%s“ zu.\n\nGuildPride kann nicht prüfen, ob das stimmt. Verbinden?"],
    button1 = L["Verbinden"], button2 = L["Ablehnen"],
    OnAccept = function(_, id) Say(G.Confirm(id)) end,
    OnCancel = function(_, id, reason) if id and reason == "clicked" then G.Decline(id) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs["GUILDPRIDE_ALLIANCE_LEAVE"] = {
    text = L["Allianz „%s“ verlassen? Das gilt für die ganze Gilde; alle Allianz-Daten werden gelöscht."],
    button1 = YES, button2 = NO,
    OnAccept = function() if Say(G.Leave()) then ns.Print(L["Deine Gilde hat die Allianz verlassen."]) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---------------------------------------------------------------------
-- /gp allianz
---------------------------------------------------------------------
function G.StatusLines()
    local db, why = A.DB()
    if not db then
        return { why == "neuer" and L["Die Allianz-Daten stammen von einer neueren GuildPride-Version."] or L["Dafür musst du in einer Gilde sein."] }
    end
    if not db.alliance then return { L["Deine Gilde ist in keiner Allianz."] } end
    local names = {}
    for i, n in ipairs(db.me.relays) do names[i] = Short(n) end
    local out = { (L["Allianz „%s“"]):format(db.alliance.name), (L["Eure Relays: %s"]):format(table.concat(names, ", ")) }
    local function OnOff(key) return db.me.shares[key] and L["an"] or L["aus"] end
    out[3] = (L["Geteilt wird: Chat %s, Events %s, Anmeldungen %s"]):format(OnOff("chat"), OnOff("events"), OnOff("signups"))
    local list = Active(db)
    if #list == 0 then out[#out + 1] = L["Noch mit keiner Gilde verbunden."] end
    for _, x in ipairs(list) do
        local on, via = N.IsOnline(x.gid), N.PeerName(x.gid)
        local state = on and ("|cff40ff40" .. L["verbunden"] .. "|r") or ("|cffff6060" .. L["nicht erreichbar"] .. "|r")
        if via then state = state .. " (" .. Short(via) .. ")"
        elseif not on and x.g.seen then state = state .. " (" .. (L["zuletzt %s"]):format(ns.FormatDate(x.g.seen, "short")) .. ")" end
        out[#out + 1] = ("%s: %s"):format(x.g.name or "?", state)
    end
    return out
end

local ACTIONS = {
    create = function(arg) return G.Create(arg) end,
    invite = function(arg) return G.Invite(arg) end,
    accept = function() return G.Accept() end,
    confirm = function() return G.Confirm() end,
    relay = function(arg)
        local word, name = arg:match("^(%S+)%s+(.+)$")
        word = word and word:lower()
        if word == "weg" or word == "remove" then return G.RemoveRelay(strtrim(name)) end
        return G.AddRelay(strtrim(arg))
    end,
    disconnect = function(arg) return G.Disconnect(arg) end,
}
local WORDS = { ["gründen"] = "create", gruenden = "create", create = "create", einladen = "invite", invite = "invite",
    annehmen = "accept", accept = "accept", ["bestätigen"] = "confirm", bestaetigen = "confirm", confirm = "confirm",
    relay = "relay", trennen = "disconnect", disconnect = "disconnect" }

local SWITCH = { an = true, on = true, aus = false, off = false }

function G.Command(rest)
    local word, arg = strtrim(rest or ""):match("^(%S*)%s*(.*)$")
    word = word:lower()
    if word == "log" then
        local lines = A.LogLines()
        for i = math.max(1, #lines - 14), #lines do ns.Print(lines[i]) end
        if #lines == 0 then ns.Print(L["Noch nichts passiert."]) end
    elseif word == "verlassen" or word == "leave" then
        local db = A.DB()
        if db and db.alliance then ns.Popup("GUILDPRIDE_ALLIANCE_LEAVE", db.alliance.name)
        else ns.Print(L["Deine Gilde ist in keiner Allianz."]) end
    elseif word == "event" or (word == "events" and SWITCH[arg:lower()] == nil) then
        A.Events.Command(arg)
    elseif word == "events" or word == "anmeldungen" or word == "signups" then
        local key, on = word == "events" and "events" or "signups", SWITCH[arg:lower()]
        local ok, why
        if on ~= nil then ok, why = G.SetShare(key, on) end
        if on == nil then ns.Print(L["Bitte an oder aus angeben."])
        elseif not ok then ns.Print(why)
        elseif not on then ns.Print(L["Ab jetzt geht davon nichts mehr hinaus. Schon Verschicktes bleibt bei den anderen Gilden."])
        elseif key == "events" then ns.Print(L["Allianz-Events deiner Gilde sehen jetzt auch die verbundenen Gilden."])
        else ns.Print(L["Anmeldungen deiner Gilde (Name, Rolle, Zusage) sehen jetzt auch die verbundenen Gilden."]) end
    elseif word == "chat" then
        local on = SWITCH[arg:lower()]
        if on == nil then A.Chat.History()
        else
            local ok, why = G.SetShare("chat", on)
            ns.Print(not ok and why or on and L["Allianz-Chat ist jetzt an: Was deine Gilde mit /gp a schreibt, lesen auch die verbundenen Gilden."]
                or L["Allianz-Chat ist jetzt aus: Von deiner Gilde geht nichts mehr hinaus."])
        end
    elseif word == "stumm" or word == "mute" then
        A.Chat.ToggleMute()
    elseif WORDS[word] then
        local ok, why = ACTIONS[WORDS[word]](arg)
        ns.Print(ok and L["Erledigt."] or why)
    else
        for _, l in ipairs(G.StatusLines()) do ns.Print(l) end
        ns.Print(L["/gp allianz: gründen Name · einladen Name · annehmen · bestätigen · relay Name · relay weg Name · trennen Gilde · verlassen · event · chat [an/aus] · events an/aus · anmeldungen an/aus · stumm · log"])
    end
end
ns.Command({ "allianz", "alliance" }, function(rest)
    if not A.Enabled() then return ns.UNKNOWN end
    G.Command(rest)
end)

-- Nach dem Einloggen: aufräumen, in der Gilde nach dem Stand fragen
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    C_Timer.After(30, function()
        if not A.Enabled() then return end
        A.Prune()
        Ask()
        N.Hello(true)
    end)
end)
ns.Every(15, function() G.Retry() end)
