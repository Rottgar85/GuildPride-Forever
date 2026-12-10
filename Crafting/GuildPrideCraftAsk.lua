-- GuildPride Handwerk: „Wer kann das?“ – erst die Gilde, auf Wunsch danach den Server fragen
-- Gilde: Frage an alle Mitglieder mit GuildPride (abgesicherter Gildenkanal); wer einen Charakter mit
-- passendem Rezept hat, antwortet von selbst. Antworten werden gemerkt (auch wenn der Handwerker
-- später offline ist).
--   CWQ  frage                        Frage (ab 3 Buchstaben, Rezeptname)
--   CWA  frage · charakter · rezept   Antwort (nur über die eigenen Charaktere)
-- Gespeichert: GuildPrideDB.craftAsk = { { q, who, char, id, t }, … } (die neuesten 150)
--
-- Server (craftAskServer, ab Werk AUS): Antwortet aus der Gilde nach SERVER_WAIT Sekunden niemand (oder
-- mit craftAskServerAlways sofort), geht die Frage in den offenen GuildPride-Kanal der serverweiten
-- Gruppensuche (Net/GuildPrideChannel.lua, Ziel "@PUBLIC": eigener Takt, höchstens eine Nachricht alle
-- 2 s, nie mehrteilig). Nur wer den Schalter selbst eingeschaltet hat, antwortet – per Flüstern, nur mit
-- dem gerade eingeloggten Charakter (keine Twinks, keine Gilde, kein Account) und gebündelt.
--   CXQ  F · Zeit · frage                         offener Kanal (sonst verworfen)
--   CXA  F · Zeit · frage · rezepte (1–3, „,“) · wunsch   nur per Flüstern, nur zu einer eigenen offenen Frage
-- Geprüft wird: Kennung der Spielversion, Zeitstempel (±5 Min.), Länge, Zeichen (keine Codes), Absender
-- (gültiger Name, nicht du, nicht in der Gilde, nicht auf Blockliste oder Ignorierliste), eine Frage je
-- Spieler und Minute. Nie weitergeleitet, nie über Dispatch (Core/GuildPride.lua ruft nur
-- ns.OnCraftAskPublic). Gold bewegt GuildPride nie – der Wunsch ist nur ein kurzer Text.
-- Gespeichert: GuildPrideDB.craftAskPublic = { { q, who, id, wish, t }, … } (höchstens 40, einen Tag)
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP or "\031"
local Craft = ns.Craft

local Ask = {}
ns.CraftAsk = Ask

local MAX_KEEP, MAX_HITS = 150, 6
local SERVER_WAIT = 20        -- s: so lange auf Antworten aus der Gilde warten
local SERVER_GAP = 60         -- s: eine Anfrage je Spieler und Minute (eigene und fremde)
local SERVER_HITS = 3         -- Rezepte je Antwort
local SERVER_OPEN = 180       -- s: so lange nimmt eine eigene Anfrage Antworten an
local SERVER_PER_Q = 12       -- Antworten je Anfrage
local SERVER_KEEP = 40        -- gemerkte Antworten vom Server …
local SERVER_AGE = 86400      -- … höchstens einen Tag
local SERVER_BURST = 5        -- eigene Antworten an Fremde je Bündel (höchstens ein Bündel je Minute)
local STAMP_GAP = 300         -- s: Zeitstempel darf so weit abweichen
local MAX_MSG = 200           -- längste angenommene Nachricht (Byte)
local WISH_MAX = 24           -- Wunsch (Trinkgeld/Material), Byte
local Q_MAX = 40
Ask.SERVER_WAIT, Ask.SERVER_GAP, Ask.WISH_MAX, Ask.SERVER_PER_Q, Ask.SERVER_KEEP = SERVER_WAIT, SERVER_GAP, WISH_MAX, SERVER_PER_Q, SERVER_KEEP

local function Clean(s, max) return ns.Clean and ns.Clean(s, max) or tostring(s or ""):sub(1, max) end
local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] == true end
local function Answers()
    if type(GuildPrideDB) ~= "table" then return {} end
    GuildPrideDB.craftAsk = type(GuildPrideDB.craftAsk) == "table" and GuildPrideDB.craftAsk or {}
    return GuildPrideDB.craftAsk
end
Ask.Answers = Answers

-- UTF-8 nicht mitten im Zeichen abschneiden
local function Cut(s, max)
    if #s <= max then return s end
    s = s:sub(1, max)
    local i = #s
    while i > 0 and s:byte(i) >= 128 and s:byte(i) < 192 do i = i - 1 end
    if i > 0 then
        local b = s:byte(i)
        local need = (b >= 240 and 4) or (b >= 224 and 3) or (b >= 192 and 2) or 1
        if #s - i + 1 < need then s = s:sub(1, i - 1) end
    end
    return s
end

-- Wunsch des Antwortenden (Trinkgeld/Material): kurz, ohne Codes, Links und Trennzeichen
function Ask.CleanWish(s)
    if type(s) ~= "string" or (ns.IsSecret and ns.IsSecret(s)) then return "" end
    s = strtrim((s:gsub("[%c|~]", " "):gsub("%s+", " ")))
    return strtrim(Cut(s, WISH_MAX))
end

-- Welche deiner Charaktere können ein Rezept, dessen Name q enthält? { { char, id } }
-- onlyMe: nur der eingeloggte Charakter (Antworten an den Server verraten keine Twinks)
function Ask.MyMatches(q, onlyMe, max)
    q = strtrim(q or ""):lower()
    local out, seen = {}, {}
    if #q < 3 then return out end
    max = max or MAX_HITS
    local me = Craft.Me()
    for name, e in pairs(Craft.Chars()) do
        if type(e) == "table" and e.known and (not onlyMe or name == me) then
            for _, set in pairs(e.known) do
                for id in pairs(set) do
                    local n = Craft.RecipeName(id)
                    if n and not (onlyMe and seen[id]) and n:lower():find(q, 1, true) then
                        seen[id] = true
                        out[#out + 1] = { char = name, id = id }
                        if #out >= max then return out end
                    end
                end
            end
        end
    end
    return out
end

---------------------------------------------------------------------
-- Server: Schalter, Prüfungen
---------------------------------------------------------------------
function Ask.ServerOn() return Opt("craftAskServer") end
-- Geht es gerade? Nur mit offenem Kanal per Addon-Nachricht (WoW Forever), nie über den Chat-Weg
function Ask.ServerReady()
    if not Ask.ServerOn() or not ns.HAS_PUBLIC_LFG or ns.PUBLIC_VIA_CHAT then return false end
    return ns.PublicChannelId ~= nil and ns.PublicChannelId() ~= nil
end

-- WoW Forever: „Vorname Nachname“ (Core/GuildPride.lua, ForeverName) – ein Leerzeichen innen ist erlaubt
local function ValidName(n)
    if type(n) ~= "string" or (ns.IsSecret and ns.IsSecret(n)) or #n < 2 or #n > 60 then return false end
    return not n:find("[%c|:,]") and not n:find("^%s") and not n:find("%s$") and not n:find("%s%s")
end

local function Blocked(name)
    if ns.Block and ns.Block.IsBlocked and ns.Block.IsBlocked(name) then return true end
    local short = Ambiguate and Ambiguate(name, "none") or name
    local F = C_FriendList
    local f = (type(F) == "table" and type(F.IsIgnored) == "function" and F.IsIgnored)
        or (type(rawget(_G, "IsIgnored")) == "function" and rawget(_G, "IsIgnored")) or nil
    if f then
        local ok, r = pcall(f, short)
        if ok and r == true then return true end
    end
    return false
end
Ask.Blocked = Blocked

-- Eine Frage je Spieler und Minute (Tabelle begrenzt)
local heardAt, heardN = {}, 0
local function TooSoon(name)
    local now, t = GetTime(), heardAt[name]
    if t and now - t < SERVER_GAP then return true end
    if not t then
        if heardN >= 300 then wipe(heardAt); heardN = 0 end
        heardN = heardN + 1
    end
    heardAt[name] = now
    return false
end

---------------------------------------------------------------------
-- Gemerkte Antworten vom Server
---------------------------------------------------------------------
local function ServerList()
    if type(GuildPrideDB) ~= "table" then return {} end
    local list = type(GuildPrideDB.craftAskPublic) == "table" and GuildPrideDB.craftAskPublic or {}
    GuildPrideDB.craftAskPublic = list
    local now = GetServerTime()
    for i = #list, 1, -1 do
        local a = list[i]
        if type(a) ~= "table" or now - (tonumber(a.t) or 0) > SERVER_AGE then table.remove(list, i) end
    end
    return list
end
Ask.ServerAnswers = ServerList

local function StoreServer(q, who, id, wish)
    local list = ServerList()
    for _, a in ipairs(list) do
        if a.who == who and a.id == id then a.t, a.q, a.wish = GetServerTime(), q, wish; return end
    end
    list[#list + 1] = { q = q, who = who, id = id, wish = wish ~= "" and wish or nil, t = GetServerTime() }
    while #list > SERVER_KEEP do table.remove(list, 1) end
end

-- Antworten vom Server zu einem Suchtext (leer = alle): neueste zuerst
function Ask.FindServer(text)
    text = strtrim(text or ""):lower()
    local out = {}
    for _, a in ipairs(ServerList()) do
        local name = Craft.RecipeName(a.id) or ""
        if text == "" or name:lower():find(text, 1, true) or (a.q or ""):lower():find(text, 1, true) then
            out[#out + 1] = a
        end
    end
    table.sort(out, function(x, y) return (x.t or 0) > (y.t or 0) end)
    return out
end

---------------------------------------------------------------------
-- Fragen
---------------------------------------------------------------------
local lastAsk, lastServerAsk = 0, -999
local guildPending   -- { q = klein, text, at, answered }
local serverPending  -- { q = klein, at, n, from = {} }

function Ask.AskServer(q)
    q = Clean(strtrim(q or ""), Q_MAX)
    if #q < 3 or not Ask.ServerReady() then return false end
    if GetTime() - lastServerAsk < SERVER_GAP then
        ns.Print(L["Den Server fragst du höchstens einmal pro Minute."])
        return false
    end
    lastServerAsk = GetTime()
    serverPending = { q = q:lower(), at = GetTime(), n = 0, from = {} }
    ns.Queue("CXQ", "@PUBLIC", ns.CLIENT_TAG, GetServerTime(), q)
    ns.Print((L["Server gefragt: Wer kann „%s“? Antworten stehen im Handwerk-Fenster, markiert als „vom Server“."]):format(q))
    return true
end

function Ask.Ask(q)
    q = Clean(strtrim(q or ""), Q_MAX)
    if #q < 3 then ns.Print(L["Bitte mindestens 3 Buchstaben eingeben."]); return false end
    if GetTime() - lastAsk < 20 then ns.Print(L["Bitte kurz warten, bevor du wieder fragst."]); return false end
    local guild, server = IsInGuild(), Ask.ServerReady()
    if not guild and not server then return false end
    lastAsk = GetTime()
    if guild then
        guildPending = { q = q:lower(), text = q, at = GetTime() }
        ns.Queue("CWQ", "@CHANNEL", q)
        ns.Print((L["Gilde gefragt: Wer kann „%s“? Antworten erscheinen hier unter Gilde."]):format(q))
    end
    if server then
        if not guild or Opt("craftAskServerAlways") then
            Ask.AskServer(q)
        else
            -- Gilde zuerst: erst wenn niemand antwortet, geht die Frage an den Server
            local mine = guildPending
            ns.Print((L["Antwortet in %d Sekunden niemand aus der Gilde, geht die Frage an alle GuildPride-Spieler des Servers."]):format(SERVER_WAIT))
            C_Timer.After(SERVER_WAIT, function()
                if guildPending == mine and not mine.answered and Ask.ServerReady() then Ask.AskServer(mine.text) end
            end)
        end
    end
    return true
end

-- Gemerkte Antworten zu einem Suchtext (leer = alle): neueste zuerst
function Ask.Find(text)
    text = strtrim(text or ""):lower()
    local out = {}
    for _, a in ipairs(Answers()) do
        local name = Craft.RecipeName(a.id) or ""
        if text == "" or name:lower():find(text, 1, true) or (a.q or ""):lower():find(text, 1, true) then
            out[#out + 1] = a
        end
    end
    table.sort(out, function(x, y) return (x.t or 0) > (y.t or 0) end)
    return out
end

-- Wer in der Gilde kann das Rezept? Verzeichnis plus gemerkte Antworten, ohne deine Charaktere.
-- { { name = Spieler, char = Twink oder nil } }
function Ask.WhoKnows(id)
    local out, seen = {}, {}
    local mine = Craft.Chars()
    local C = ns.Crafts
    for _, name in ipairs(C and C.WhoKnows and C.WhoKnows(id) or {}) do
        if not seen[name] and not mine[name] then seen[name] = true; out[#out + 1] = { name = name } end
    end
    for _, a in ipairs(Answers()) do
        if a.id == id and a.who and not mine[a.who] then
            local key = a.who .. "\030" .. (a.char or "")
            local same = seen[a.who] and (not a.char or a.char == a.who)
            if not seen[key] and not same then
                seen[key] = true
                out[#out + 1] = { name = a.who, char = (a.char and a.char ~= a.who) and a.char or nil }
            end
        end
    end
    return out
end

-- „Anna, Bert (Twink Cleo), Dora (+2)“ oder nil
function Ask.WhoText(id, max)
    max = max or 5
    local list = Ask.WhoKnows(id)
    if #list == 0 then return nil end
    local parts = {}
    for i = 1, math.min(max, #list) do
        local w = list[i]
        parts[#parts + 1] = w.char and ("%s (%s)"):format(w.name, w.char) or w.name
    end
    return table.concat(parts, ", ") .. (#list > max and (" (+" .. (#list - max) .. ")") or "")
end

function Ask.Store(q, who, char, id)
    local list = Answers()
    for _, a in ipairs(list) do
        if a.who == who and a.char == char and a.id == id then a.t = GetServerTime(); a.q = q; return end
    end
    list[#list + 1] = { q = q, who = who, char = char, id = id, t = GetServerTime() }
    while #list > MAX_KEEP do table.remove(list, 1) end
end

---------------------------------------------------------------------
-- Empfang: Gilde
---------------------------------------------------------------------
local answeredAt = {}
ns.On("CWQ", function(payload, sender)
    if sender == Craft.Me() then return end
    if answeredAt[sender] and GetTime() - answeredAt[sender] < 30 then return end
    local q = Clean((strsplit(SEP, payload or "")), Q_MAX)
    local hits = Ask.MyMatches(q)
    if #hits == 0 then return end
    answeredAt[sender] = GetTime()
    C_Timer.After(1 + math.random() * 3, function()
        for _, h in ipairs(hits) do ns.Queue("CWA", sender, q, h.char, h.id) end
    end)
end)

ns.On("CWA", function(payload, sender)
    if sender == Craft.Me() then return end
    local a = { strsplit(SEP, payload or "") }
    local q, char, id = Clean(a[1], Q_MAX), Clean(a[2], 60), tonumber(a[3])
    if not (id and id > 0 and id < 2000000 and char ~= "") then return end
    Ask.Store(q, sender, char, id)
    -- die Gilde hat geantwortet: die Frage muss nicht an den Server
    if guildPending and strtrim(q):lower() == guildPending.q then guildPending.answered = true end
    if ns.CraftWindow and ns.CraftWindow.Refresh then ns.CraftWindow.Refresh() end
end)

---------------------------------------------------------------------
-- Empfang: Server (aus Core/GuildPride.lua, nie über Dispatch)
---------------------------------------------------------------------
local outbox, outN = {}, 0   -- Antworten an Fremde, die im nächsten Bündel rausgehen

local function OnServerQuestion(q, sender)
    if not Ask.ServerOn() then return false end   -- wer nicht mitmacht, antwortet nie
    q = strtrim(q or "")
    if #q < 3 or #q > Q_MAX then return false end
    if TooSoon(sender) then return false end
    local hits = Ask.MyMatches(q, true, SERVER_HITS)
    if #hits == 0 then return true end
    if not outbox[sender] then
        if outN >= SERVER_BURST then return true end   -- Bündel voll: diese Frage bleibt unbeantwortet
        outN = outN + 1
    end
    local ids = {}
    for _, h in ipairs(hits) do ids[#ids + 1] = h.id end
    outbox[sender] = { q = q, ids = table.concat(ids, ",") }
    ns.AnswerSoon("CXA", function()
        local list = outbox
        outbox, outN = {}, 0
        if not Ask.ServerOn() or not ns.QueuePublicTo then return end
        local wish = Ask.CleanWish(type(GuildPrideDB) == "table" and GuildPrideDB.craftAskWish or "")
        for to, a in pairs(list) do
            ns.QueuePublicTo(to, "CXA", ns.CLIENT_TAG, GetServerTime(), a.q, a.ids, wish)
        end
    end)
    return true
end

local said = 0
local function OnServerAnswer(q, ids, wish, sender)
    local p = serverPending
    -- nur zu einer eigenen, noch offenen Frage (alles andere ist eine Fremdquelle)
    if not p or GetTime() - p.at > SERVER_OPEN then return false end
    if strtrim(q or ""):lower() ~= p.q then return false end
    if p.from[sender] or p.n >= SERVER_PER_Q then return false end
    if type(ids) ~= "string" or #ids > 30 then return false end
    local list = {}
    for part in ids:gmatch("[^,]+") do
        local id = part:match("^%d+$") and #part <= 7 and tonumber(part)
        if not id or id <= 0 or id >= 2000000 or #list >= SERVER_HITS then return false end
        list[#list + 1] = id
    end
    if #list == 0 then return false end
    wish = Ask.CleanWish(wish)
    p.from[sender], p.n = true, p.n + 1
    for _, id in ipairs(list) do StoreServer(p.q, sender, id, wish) end
    if p.n == 1 then said = 0 end
    if said < 3 then
        said = said + 1
        ns.Print((L["Vom Server: %s kann %s."]):format(Ambiguate and Ambiguate(sender, "none") or sender, Craft.RecipeName(list[1]))
            .. (wish ~= "" and ("  " .. (L["Wunsch: %s"]):format(wish)) or ""))
    end
    if ns.CraftWindow and ns.CraftWindow.Refresh then ns.CraftWindow.Refresh() end
    return true
end

-- channel: "CHANNEL" (offener Kanal) oder "WHISPER". Rückgabe: angenommen?
function ns.OnCraftAskPublic(message, sender, channel)
    if type(message) ~= "string" or (ns.IsSecret and ns.IsSecret(message)) or #message > MAX_MSG then return false end
    if not ValidName(sender) or sender == Craft.Me() then return false end
    local kind, value = message:match("^(CX[QA]):(.*)$")
    if not kind then return false end
    -- keine Farb-/Link-Codes und keine Steuerzeichen (außer dem Trennzeichen)
    if value:gsub(SEP, ""):find("[%c|]") then return false end
    local f = { strsplit(SEP, value) }
    if f[1] ~= ns.CLIENT_TAG then return false end
    local t = ns.Stamp(f[2])
    if t == 0 or math.abs(GetServerTime() - t) > STAMP_GAP then return false end
    if ns.IsGuildMember and ns.IsGuildMember(sender) then return false end   -- die Gilde fragt und antwortet über die Gilde
    if Blocked(sender) then return false end
    if kind == "CXQ" then
        if channel ~= "CHANNEL" or #f ~= 3 then return false end
        return OnServerQuestion(f[3], sender)
    end
    if channel ~= "WHISPER" or #f ~= 5 then return false end
    return OnServerAnswer(f[3], f[4], f[5], sender)
end

-- Für Tests: offene Fragen und Zähler vergessen
function Ask.ResetSession()
    lastAsk, lastServerAsk, guildPending, serverPending = 0, -999, nil, nil
    wipe(heardAt); heardN = 0
    outbox, outN, said = {}, 0, 0
end

-- /gp wunschtext <Text>: kurzer Wunsch, der bei Antworten an den Server mitgeht; ohne Text: zeigen,
-- „aus“: löschen
ns.Command({ "wunschtext", "craftnote" }, function(rest)
    if type(GuildPrideDB) ~= "table" then return end
    local word = strtrim(rest or ""):lower()
    if word == "" then
        local cur = Ask.CleanWish(GuildPrideDB.craftAskWish or "")
        ns.Print(cur ~= "" and (L["Dein Wunsch bei Antworten an den Server: „%s“ (höchstens %d Zeichen, Gold bewegt GuildPride nie)."]):format(cur, WISH_MAX)
            or L["Kein Wunsch gesetzt. Setzen: /gp wunschtext Trinkgeld 1g · löschen: /gp wunschtext aus"])
        return
    end
    local w = Ask.CleanWish(rest)
    if word == "aus" or word == "off" or word == "-" or w == "" then
        GuildPrideDB.craftAskWish = nil
        ns.Print(L["Kein Wunsch mehr bei Antworten an den Server."])
        return
    end
    GuildPrideDB.craftAskWish = w
    ns.Print((L["Dein Wunsch bei Antworten an den Server: „%s“ (höchstens %d Zeichen, Gold bewegt GuildPride nie)."]):format(w, WISH_MAX))
end)

-- Selbsttest: offener Kanal per Addon-Nachricht (nur lesen, nichts senden)
function Ask.SelfCheck()
    local ST = ns.SelfTest
    if type(C_ChatInfo) ~= "table" or type(C_ChatInfo.SendAddonMessage) ~= "function" then
        return ST.MISSING, (L["fehlt: %s"]):format("C_ChatInfo.SendAddonMessage")
    end
    if not ns.HAS_PUBLIC_LFG or ns.PUBLIC_VIA_CHAT then
        return ST.MISSING, L["Diese Spielversion lässt keine Addon-Nachrichten im offenen Kanal zu – nur die Gilde wird gefragt"]
    end
    local state = (L["Schalter: %s"]):format(Ask.ServerOn() and L["an"] or L["aus"])
    local ok, id = pcall(function() return ns.PublicChannelId and ns.PublicChannelId() end)
    if not ok or not id then return ST.UNSURE, { L["offener Kanal noch nicht betreten – in einer Minute wiederholen"], state } end
    return ST.OK, { (L["offener Kanal: %s"]):format(tostring(id)), state }
end
if ns.SelfTest and ns.SelfTest.Add then
    ns.SelfTest.Add("craftserver", L["Serverweite Handwerksanfrage: offener Kanal per Addon-Nachricht, Antworten per Flüstern"], Ask.SelfCheck)
end
