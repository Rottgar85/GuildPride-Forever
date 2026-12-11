-- GuildPride: Gildenallianz – Senden und Empfangen zwischen Gilden, Relays und Lebenszeichen
-- Zwischen Gilden wird nur geflüstert (Präfix A.PREFIX). Innerhalb der Gilde läuft alles über
-- ns.Queue / ns.On. Während der Chat-Sperre (Bosskampf, PvP) wartet die Warteschlange.
-- Es fragt immer nur ein Relay je Gilde nach den anderen (N.Acting), antworten darf jeder.
--   HB   "p" | "r"                       da? / ja (ohne Quittung)
--   ACK  Nummer                          Quittung
--   GAH  1 · gid,gid,…  (in der Gilde)   ich bin Relay und mit diesen Gilden verbunden
local ADDON, ns = ...
local A = ns.Alliance
local R, P = A.Rules, A.Protocol

local N = {}
A.Net = N

local ACK_WAIT, TRIES = 15, 3            -- s bis zur Wiederholung; höchstens so oft senden
local PAUSE = 3                          -- s Pause, wenn das Spiel drosselt oder sperrt
local QUEUE_MAX = 200
local BEAT, MISS = 60, 3                 -- s zwischen Lebenszeichen; so viele ohne Antwort = offline
local PROBE, WAIT_MAX = 10, 600          -- s zwischen zwei Relays beim Suchen; längster Abstand
local HELLO, HELLO_TTL = 300, 660        -- s: so oft meldet sich ein Relay in der Gilde; so lange gilt es
local NO_ACK = { ACK = true, HB = true, BYE = true }

local queues, waiting, pauseUntil = { {}, {}, {} }, {}, 0
local asm, seen = P.NewAssembler(), P.NewSeen(500, 900)
local handlers = {}
local peers = {}        -- [gid] = { online, cur, heard, asked, miss, idx, wait, nextAt }
local relayHeard = {}   -- [Name] = GetTime(): Relays der eigenen Gilde
local remote = {}       -- [gid] = { t, by }: von einem eigenen Relay als verbunden gemeldet

-- Nachrichten einer anderen Gilde: fn(felder, sender, gid, allianz)
function N.On(kind, fn) handlers[kind] = fn end

---------------------------------------------------------------------
-- Senden
---------------------------------------------------------------------
local RESULT = Enum and Enum.SendAddonMessageResult
local function Busy(res)
    if not RESULT or res == nil then return false end
    return res == RESULT.AddonMessageThrottle or res == RESULT.ChannelThrottle or res == RESULT.AddOnMessageLockdown
end

function N.QueueLength() return #queues[1] + #queues[2] + #queues[3] end

local function Finish(item, ok)
    waiting[item.nr] = nil
    if item.done then ns.Try(item.done, ok) end
end

-- done(ok): quittiert (bzw. gesendet, wenn es keine Quittung gibt) oder aufgegeben
function N.Send(to, kind, alliance, fields, done)
    local nr = P.NewNr()
    local msgs, why = P.Encode(kind, alliance, nr, unpack(fields or {}))
    if msgs and N.QueueLength() >= QUEUE_MAX then msgs, why = nil, "voll" end
    if not msgs then
        A.Log("nicht gesendet: %s an %s (%s)", kind, to, why)
        if done then ns.Try(done, false) end
        return nil
    end
    local list = queues[R.KINDS[kind].pri]
    list[#list + 1] = { to = to, kind = kind, nr = nr, msgs = msgs, pos = 1, tries = 0, done = done }
    return nr
end

-- Alles Wartende verwerfen (Allianz verlassen)
function N.Clear()
    queues, waiting = { {}, {}, {} }, {}
    peers, remote = {}, {}
end

-- Alle 1,2 s: Quittungen prüfen, eine Nachricht senden
function N.Tick()
    if not A.Enabled() then return end
    local now = GetTime()
    if now < pauseUntil or ns.ChatLocked() then return end
    local late = {}
    for _, item in pairs(waiting) do if now - item.at >= ACK_WAIT then late[#late + 1] = item end end
    for _, item in ipairs(late) do
        waiting[item.nr] = nil
        if item.tries >= TRIES then
            A.Log("keine Antwort: %s an %s", item.kind, item.to)
            Finish(item, false)
        else
            item.pos = 1
            local list = queues[R.KINDS[item.kind].pri]
            list[#list + 1] = item
        end
    end
    for pri = 1, 3 do
        local item = queues[pri][1]
        if item then
            local res = ns.SendAddonMsg(A.PREFIX, item.msgs[item.pos], "WHISPER", item.to)
            if Busy(res) then pauseUntil = now + PAUSE; return end
            item.pos = item.pos + 1
            if item.pos > #item.msgs then
                table.remove(queues[pri], 1)
                item.tries = item.tries + 1
                if NO_ACK[item.kind] then Finish(item, true)
                else item.at = now; waiting[item.nr] = item end
            end
            return
        end
    end
end

---------------------------------------------------------------------
-- Relays
---------------------------------------------------------------------
function N.IsRelay()
    local db = A.DB()
    if not db or not db.alliance then return false end
    for _, n in ipairs(db.me.relays) do if R.SameName(n, ns.Me()) then return true end end
    return false
end

-- Bin ich der Relay, der gerade zuständig ist? Der erste der Liste, der da ist und sich gemeldet hat.
function N.Acting()
    local db = A.DB()
    if not db or not db.alliance then return false end
    local online = {}
    for _, m in ipairs(ns.RosterList()) do if m.online then online[m.full] = true end end
    for _, n in ipairs(db.me.relays) do
        n = ns.Normalize(n)
        if n == ns.Me() then return true end
        if online[n] and relayHeard[n] and GetTime() - relayHeard[n] < HELLO_TTL then return false end
    end
    return false
end

-- In der eigenen Gilde melden: ich bin Relay, verbunden mit … → true, wenn gesendet
local helloAt
function N.Hello(force)
    if not A.Enabled() or not N.IsRelay() then return false end
    local gap = helloAt and GetTime() - helloAt or HELLO
    if gap < (force and 15 or HELLO) then return false end
    helloAt = GetTime()
    local list = {}
    for gid, p in pairs(peers) do if p.online then list[#list + 1] = gid end end
    table.sort(list)
    ns.Queue("GAH", nil, "1", table.concat(list, ","))
    return true
end

ns.On("GAH", function(payload, sender)
    if not A.Enabled() or sender == ns.Me() or not R.FromOwnRelay(sender) then return end
    sender = ns.Normalize(sender)
    relayHeard[sender] = GetTime()
    for gid, e in pairs(remote) do if e.by == sender then remote[gid] = nil end end
    local _, list = strsplit(ns.SEP, payload)
    for gid in (list or ""):sub(1, 300):gmatch("[^,]+") do
        if R.Id(gid) then remote[gid] = { t = GetTime(), by = sender } end
    end
    if ns.RefreshUI then ns.RefreshUI() end
end)

local function Peer(gid)
    if not peers[gid] then peers[gid] = { online = false, miss = 0, idx = 0, nextAt = 0 } end
    return peers[gid]
end

function N.IsOnline(gid)
    if peers[gid] and peers[gid].online then return true end
    return remote[gid] ~= nil and GetTime() - remote[gid].t < HELLO_TTL
end
-- Relay, über den die Gilde gerade erreichbar ist (nur auf Relays bekannt)
function N.PeerName(gid) return peers[gid] and peers[gid].online and peers[gid].cur or nil end

local helloSoon
local function StatusChanged()
    if ns.RefreshUI then ns.RefreshUI() end
    helloSoon = true   -- der Takt meldet es der Gilde
end

-- A.Net.OnOnline(gid): eine Gilde ist (wieder) erreichbar
function N.Heard(gid, sender)
    local db, p, now = A.DB(), Peer(gid), GetTime()
    local was = p.online
    p.online, p.cur, p.heard, p.asked, p.miss, p.wait = true, sender, now, false, 0, nil
    if db and db.guilds[gid] then db.guilds[gid].seen = math.floor(GetServerTime()) end
    if not was then
        p.nextAt = now + BEAT
        A.Log("verbunden: %s über %s", gid, sender)
        StatusChanged()
        if N.OnOnline then ns.Try(N.OnOnline, gid) end
    end
end

local function Offline(gid, p)
    p.online, p.asked, p.miss, p.idx, p.nextAt = false, false, 0, 0, 0
    A.Log("getrennt: %s", gid)
    StatusChanged()
end

local function Ping(db, gid, g, p, now)
    if p.online and now - p.heard < BEAT - 10 then p.nextAt = p.heard + BEAT; return end
    if p.online and p.asked then
        p.miss = p.miss + 1
        if p.miss >= MISS then Offline(gid, p) end
    end
    local to
    if p.online then
        to, p.nextAt = p.cur, now + (p.asked and 20 or BEAT)
    else
        -- der Reihe nach alle Relays versuchen, danach mit wachsendem Abstand von vorn
        p.idx = p.idx % #g.relays + 1
        to = g.relays[p.idx]
        if p.idx == #g.relays then
            p.wait = math.min(WAIT_MAX, (p.wait or BEAT / 2) * 2)
            p.nextAt = now + p.wait
        else
            p.nextAt = now + PROBE
        end
    end
    p.asked = true
    N.Send(to, "HB", db.alliance.id, { "p" })
end

-- Alle 5 s: Lebenszeichen
function N.Beat()
    if not A.Enabled() then return end
    local db = A.DB()
    if not db or not db.alliance or not N.IsRelay() then return end
    if helloSoon then
        if N.Hello(true) then helloSoon = nil end
    else
        N.Hello()
    end
    if ns.ChatLocked() then return end
    local acting, now = N.Acting(), GetTime()
    for gid, g in pairs(db.guilds) do
        if g.state == "active" and not g.deleted and gid ~= db.me.gid and #(g.relays or {}) > 0 then
            local p = Peer(gid)
            if acting then
                if now >= p.nextAt then Ping(db, gid, g, p, now) end
            elseif p.online and now - p.heard > (MISS + 1) * BEAT then
                Offline(gid, p)
            end
        else
            peers[gid] = nil
        end
    end
end

N.On("HB", function(f, sender, _, alliance)
    if f[1] == "p" then N.Send(sender, "HB", alliance, { "r" }) end
end)

---------------------------------------------------------------------
-- Empfangen
---------------------------------------------------------------------
function N.Receive(msg, sender, channel)
    if ns.AnySecret(msg, sender, channel) or not A.Enabled() then return end
    if channel ~= "WHISPER" or type(sender) ~= "string" then return end
    sender = ns.Normalize(sender)
    local p, why = P.Decode(msg)
    local gid
    if p then gid, why = R.Accept(p.kind, sender, p.alliance) end
    if not gid then
        if R.Allow("log" .. sender, 1, 60) then
            A.Log("abgelehnt: %s von %s (%s)", p and p.kind or "?", sender, tostring(why))
        end
        return
    end
    if not R.Allow("msg" .. sender, 30, 30) then return end
    -- Einladungen darf jeder schicken und bekommt eine Quittung: deshalb enger begrenzt
    if p.kind == "INV" and not (R.Allow("invite" .. sender, 8, 60) and R.Allow("invite", 20, 60)) then return end
    local body = asm:Add(sender, p)
    if not body then return end
    if gid ~= "-" then N.Heard(gid, sender) end
    local fields = P.Fields(body)
    if p.kind == "ACK" then
        local item = waiting[fields[1]]
        if item and R.SameName(item.to, sender) then Finish(item, true) end
        return
    end
    -- Quittung auch bei Doppelten: die erste könnte verloren gegangen sein
    if not NO_ACK[p.kind] then N.Send(sender, "ACK", p.alliance, { p.nr }) end
    if not seen:New(sender, p.nr) then return end
    local fn = handlers[p.kind]
    if fn then ns.Try(fn, fields, sender, gid, p.alliance) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(_, event, prefix, msg, channel, sender)
    if event == "PLAYER_LOGIN" then
        C_ChatInfo.RegisterAddonMessagePrefix(A.PREFIX)
        return
    end
    -- geschützte Werte zuerst prüfen: schon ein Vergleich damit wirft einen Fehler
    if ns.IsSecret(prefix) or prefix ~= A.PREFIX then return end
    N.Receive(msg, sender, channel)
end)
C_Timer.NewTicker(1.2, function() N.Tick() end)
ns.Every(5, function() N.Beat() end)
