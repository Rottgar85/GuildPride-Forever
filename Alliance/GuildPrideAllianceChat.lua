-- GuildPride: Gildenallianz – Nachrichten zwischen Gilden (/gp a Text)
-- Wer schreibt, schickt es an die eigene Gilde (GAM). Jeder eigene Relay legt es in seinen
-- Ausgang (db.outbox); der zuständige (N.Acting) stellt es den anderen Gilden zu (MSG), auch später,
-- wenn eine gerade nicht erreichbar ist. Deren Relay gibt es wieder mit GAM an seine Gilde.
-- Fremde Nachrichten werden nie an eine dritte Gilde weitergereicht.
--   MSG  kennung · zeit · verfasser · text                  (Gilde → Gilde)
--   GAM  kennung · gid · zeit · verfasser · text            (in der Gilde)
--   GAD  kennung · gid       zugestellt, andere Relays können es streichen (in der Gilde)
-- Freigabe „chat“ (aus ab Werk) gilt für das, was hinausgeht. Ankommendes wird immer gezeigt;
-- wer das nicht will, schaltet es für sich stumm (GuildPrideDB.allianceChatMuted).
local ADDON, ns = ...
local L = ns.L
local A = ns.Alliance
local R, N, G = A.Rules, A.Net, A.Guilds
local SEP = ns.SEP

local C = {}
A.Chat = C
local TEXT_MAX = 200
local KEEP = 86400                       -- s: so lange wird eine Nachricht nachgeliefert
local LOG_MAX, OUT_MAX = 200, 100
local LATE = 300                         -- s: ältere Nachrichten zeigen ihre Uhrzeit
local RETRY, STUCK = 10, 120             -- s nach einem Fehlschlag; s, nach denen „unterwegs“ verfällt

local function Now() return math.floor(GetServerTime()) end

-- Geprüfte Nachricht oder nil
local function Entry(id, gid, t, by, text)
    t = ns.Stamp(t)
    by = R.Name(by)
    text = R.Text(text, TEXT_MAX)
    if not R.Id(id) or not R.Id(gid) or not by or text == "" or t < Now() - KEEP then return nil end
    return { id = id, owner = gid, t = t, by = ns.Normalize(by), text = text }
end


-- Chatzeile; Name, Gilde und Text sind geprüft und enthalten keine Codes
local function Line(db, e)
    local late = Now() - e.t > LATE and (" (" .. date("%H:%M", e.t) .. ")") or ""
    return ("|cff66ccff[%s] <%s> |Hplayer:%s|h[%s]|h%s: %s|r"):format(
        L["Allianz"], G.NameOf(e.owner), e.by, Ambiguate(e.by, "none"), late, e.text)
end
function C.Show(line) DEFAULT_CHAT_FRAME:AddMessage(line) end

-- Aufnehmen und zeigen; false, wenn schon bekannt
local function Add(db, e)
    for _, x in ipairs(db.chat) do if x.id == e.id and x.owner == e.owner then return false end end
    db.chat[#db.chat + 1] = e
    while #db.chat > LOG_MAX do table.remove(db.chat, 1) end
    local blocked = ns.Block and ns.Block.IsBlocked(e.by)
    if not GuildPrideDB.allianceChatMuted and not blocked then C.Show(Line(db, e)) end
    if ns.RefreshUI then ns.RefreshUI() end
    return true
end

---------------------------------------------------------------------
-- Ausgang (nur auf Relays)
---------------------------------------------------------------------
-- Älteste zuerst; was abgelaufen ist, fliegt raus
local function Outbox(db)
    local list = {}
    for id, e in pairs(db.outbox) do
        if type(e) ~= "table" or type(e.to) ~= "table" or not next(e.to) or (tonumber(e.t) or 0) < Now() - KEEP then
            db.outbox[id] = nil
        else
            list[#list + 1] = e
        end
    end
    table.sort(list, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.id < b.id end)
    return list
end

local function PutOut(db, e)
    if not N.IsRelay() or not R.Shared("chat") then return end
    local to = {}
    for gid, g in pairs(db.guilds) do if g.state == "active" and not g.deleted then to[gid] = true end end
    if not next(to) then return end
    local list = Outbox(db)
    while #list >= OUT_MAX do db.outbox[list[1].id] = nil; table.remove(list, 1) end
    db.outbox[e.id] = { id = e.id, t = e.t, by = e.by, text = e.text, to = to }
end

local function Delivered(db, id, gid)
    local e = db.outbox[id]
    if type(e) ~= "table" or type(e.to) ~= "table" then return end
    e.to[gid] = nil
    if not next(e.to) then db.outbox[id] = nil end
end

local busy, waitTill = {}, {}   -- [gid] = GetTime(): eine Nachricht unterwegs; nächster Versuch

-- Alle 5 s: je Gilde die älteste wartende Nachricht zustellen (eine nach der anderen, der Reihe nach)
function C.Flush()
    local db = A.Enabled() and A.DB()
    if not db or not db.alliance or not next(db.outbox) then return end
    if not R.Shared("chat") then wipe(db.outbox); return end
    local list = Outbox(db)
    if #list == 0 or ns.ChatLocked() or not N.Acting() then return end
    local now, alliance, tried = GetTime(), db.alliance.id, {}
    for _, e in ipairs(list) do
        local gids = {}
        for gid in pairs(e.to) do gids[#gids + 1] = gid end
        for _, gid in ipairs(gids) do
            local g, to = db.guilds[gid], N.PeerName(gid)
            if not g or g.deleted then
                Delivered(db, e.id, gid)   -- nicht mehr verbunden
            elseif to and not tried[gid] then
                tried[gid] = true
                if not (busy[gid] and now - busy[gid] < STUCK) and now >= (waitTill[gid] or 0) then
                    busy[gid] = now
                    N.Send(to, "MSG", alliance, { e.id, e.t, e.by, e.text }, function(ok)
                        busy[gid] = nil
                        if not ok then waitTill[gid] = GetTime() + RETRY; return end
                        local d = A.DB()
                        if not d or not d.alliance or d.alliance.id ~= alliance then return end
                        Delivered(d, e.id, gid)
                        ns.Queue("GAD", nil, e.id, gid)
                        C.Flush()
                    end)
                end
            end
        end
    end
end

---------------------------------------------------------------------
-- Schreiben
---------------------------------------------------------------------
-- Ist einer unserer Relays da (oder ich selbst einer)?
local function RelayOnline(db)
    if N.IsRelay() then return true end
    for _, m in ipairs(ns.RosterList()) do
        if m.online then for _, n in ipairs(db.me.relays) do if R.SameName(n, m.full) then return true end end end
    end
    return false
end

local hintAt
-- true, oder nil und ein Text für den Spieler
function C.Say(text)
    local db = A.DB()
    if not db or not db.alliance then return nil, L["Deine Gilde ist in keiner Allianz."] end
    if not R.Shared("chat") then
        return nil, L["Der Allianz-Chat ist für deine Gilde aus. Ein Offizier kann ihn einschalten: /gp allianz chat an"]
    end
    -- Farben und Links zu schlichtem Text: aus einem Gegenstand wird „[Name]“
    text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|r", "")
    text = R.Text(text, TEXT_MAX)
    if text == "" then return nil, L["Bitte einen Text angeben: /gp a Text"] end
    if ns.ChatLocked() then return nil, L["Im Bosskampf und im PvP sind Nachrichten gesperrt."] end
    local away, any = {}, false
    for gid, g in pairs(db.guilds) do
        if g.state == "active" and not g.deleted then
            any = true
            if not N.IsOnline(gid) then away[#away + 1] = g.name or "?" end
        end
    end
    if not any then return nil, L["Noch mit keiner Gilde verbunden."] end
    if not RelayOnline(db) then return nil, L["Gerade ist keiner eurer Relays online, deshalb kommt nichts an."] end
    if not R.Allow("say", 5, 15) then return nil, L["Nicht so schnell, bitte kurz warten."] end
    local e = { id = A.NewId(), owner = db.me.gid, t = Now(), by = ns.Me(), text = text }
    Add(db, e)
    ns.Queue("GAM", nil, e.id, e.owner, e.t, e.by, e.text)
    PutOut(db, e)
    C.Flush()
    if #away > 0 and (not hintAt or GetTime() - hintAt > 300) then
        hintAt = GetTime()
        table.sort(away)
        ns.Print((L["Gerade nicht erreichbar: %s. Die Nachricht wird bis zu 24 Stunden lang nachgeliefert."]):format(table.concat(away, ", ")))
    end
    return true
end

---------------------------------------------------------------------
-- Empfangen
---------------------------------------------------------------------
-- Aus der eigenen Gilde: Eigenes nur vom Verfasser selbst, Fremdes nur von einem eigenen Relay
ns.On("GAM", function(payload, sender)
    if not A.Enabled() or sender == ns.Me() or ns.Forwarded then return end
    local db = A.DB()
    if not db or not db.alliance then return end
    local id, gid, t, by, text = strsplit(SEP, payload)
    local e = Entry(id, gid, t, by, text)
    if not e then return end
    if gid == db.me.gid then
        if not R.SameName(e.by, sender) or not ns.IsGuildMember(sender) then return end
        if not R.Shared("chat") or not R.Allow("gam" .. sender, 6, 15) then return end
        if Add(db, e) then
            PutOut(db, e)
            C.Flush()
        end
    else
        local g = db.guilds[gid]
        if g and g.state == "active" and not g.deleted and R.FromOwnRelay(sender) then Add(db, e) end
    end
end)

ns.On("GAD", function(payload, sender)
    if not A.Enabled() or sender == ns.Me() or not R.FromOwnRelay(sender) then return end
    local db = A.DB()
    local id, gid = strsplit(SEP, payload)
    if db and id and gid then Delivered(db, id, gid) end
end)

-- Von einer anderen Gilde: gid kommt aus der Prüfung des Absenders, nie aus der Nachricht
N.On("MSG", function(f, _, gid)
    local db = A.DB()
    local e = db and gid ~= "-" and Entry(f[1], gid, f[2], f[3], f[4])
    if e and Add(db, e) then ns.Queue("GAM", nil, e.id, gid, e.t, e.by, e.text) end
end)

---------------------------------------------------------------------
-- Befehle
---------------------------------------------------------------------
-- Die letzten Nachrichten
function C.History()
    local db = A.DB()
    local list = db and db.chat or {}
    if #list == 0 then ns.Print(L["Noch keine Allianz-Nachrichten."]) end
    for i = math.max(1, #list - 14), #list do C.Show(Line(db, list[i])) end
end

function C.ToggleMute()
    GuildPrideDB.allianceChatMuted = not GuildPrideDB.allianceChatMuted or nil
    ns.Print(GuildPrideDB.allianceChatMuted and L["Allianz-Chat ist für dich stumm."] or L["Allianz-Chat wird dir wieder angezeigt."])
end

ns.Command({ "a" }, function(rest)
    if not A.Enabled() then return ns.UNKNOWN end
    local ok, why = C.Say(rest)
    if not ok then ns.Print(why) end
end)
ns.Every(5, C.Flush)
