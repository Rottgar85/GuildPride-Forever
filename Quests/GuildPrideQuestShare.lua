-- GuildPride: Questbelohnungen mit allen teilen (Schalter questShare; nil = noch nicht gefragt)
-- Was in den Daten fehlt und du im Spiel siehst (B.LearnReward), geht in den offenen GuildPride-Kanal
-- (Net/GuildPrideChannel.lua, Ziel "@PUBLIC"). Gesendet wird nur nach deinem Ja; empfangen wird immer.
-- Inhalt: Questnummer, Erfahrung, Kupfer, Gegenstandsnummern – sonst nichts.
--   QRS  F · id:ep:kupfer:feste:wahl:o;…   Belohnungen („o“ = selbst gesehen, sonst nur weitergegeben)
--   QRQ  F                                 Bitte nach dem Einloggen: schickt etwas
-- Der Kanal ist offen, jeder kann hineinschreiben. Darum: nur bekannte Quests und nur Lücken, enge Grenzen,
-- Gegenstände muss das Spiel kennen; selbst Gesehenes gilt immer, sonst die Angabe der meisten Spieler.
-- Nie weitergeleitet, nie über Dispatch (Core/GuildPride.lua ruft nur ns.OnQuestSharePublic).
-- Gespeichert: GuildPrideDB.questShared[id] = { xp = { { Wert, Stimmen }, … }, g = …, i = … } (ohne Namen)
local _, ns = ...
local L = ns.L
local B = ns.QuestBook
local SEP = ns.SEP or "\031"

local S = {}
ns.QuestShare = S

local MAX_LEN = 230                       -- Byte je Nachricht
local MAX_XP, MAX_MONEY = 30000, 1000000  -- darüber ist die Angabe falsch
local MAX_ITEMS, MAX_VALUES = 8, 4        -- Gegenstände je Liste; verschiedene Angaben je Wert
local ROUND, QUIET = 300, 1800            -- s: eigener Takt fürs Weitergeben; so lange gilt Gehörtes als verteilt
local PER_SENDER, SPAN = 30, 600          -- höchstens so viele Nachrichten je Absender in so vielen Sekunden

function S.On() return type(GuildPrideDB) == "table" and GuildPrideDB.questShare == true end
local function ChannelOk()
    return ns.PublicDataOn and ns.PublicDataOn() and ns.PublicChannelId and ns.PublicChannelId() and true or false
end
local function Store()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.questShared) ~= "table" then GuildPrideDB.questShared = {} end
    return GuildPrideDB.questShared
end
local function Quest(id) return type(ns.QuestData) == "table" and ns.QuestData.q[id] or nil end

---------------------------------------------------------------------
-- Was gilt? Die Angabe mit den meisten Stimmen, bei Gleichstand die ältere
---------------------------------------------------------------------
local function Top(list)
    local best
    for _, e in ipairs(type(list) == "table" and list or {}) do
        if type(e) == "table" and (not best or (e[2] or 0) > (best[2] or 0)) then best = e end
    end
    return best and best[1] or nil
end
local function Split(text)
    local out = {}
    for n in tostring(text or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
    return out
end
local function ItemText(list)
    local t = {}
    for i, id in ipairs(list or {}) do t[i] = id end
    table.sort(t)
    return table.concat(t, ".")
end

-- Geteilte Belohnung: { xp, money, it, ch } (nur was bekannt ist) oder nil
function S.Get(id)
    local e = Store()[id]
    if type(e) ~= "table" then return nil end
    local out = { xp = Top(e.xp), money = Top(e.g) }
    local items = Top(e.i)
    if items then
        local a, b = items:match("^([%d%.]*)/([%d%.]*)$")
        if a then out.it, out.ch = Split(a), Split(b) end
    end
    return out
end

---------------------------------------------------------------------
-- Kodieren
---------------------------------------------------------------------
-- r = { xp, money, it, ch }; nil, wenn nichts drinsteht
function S.Encode(id, r, own)
    local it, ch = ItemText(r.it), ItemText(r.ch)
    local xp, money = tonumber(r.xp) or 0, tonumber(r.money) or 0
    if xp <= 0 and money <= 0 and it == "" and ch == "" then return nil end
    return ("%d:%s:%s:%s:%s:%s"):format(id, xp > 0 and xp or "", money > 0 and money or "", it, ch, own and "o" or "")
end

local function Known(item)
    local f = C_Item and C_Item.GetItemInfoInstant
    if not f then return true end
    local ok, found = pcall(f, item)
    return ok and found ~= nil
end
local function Items(text)
    local list, seen = Split(text), {}
    if #list > MAX_ITEMS then return nil end
    for _, id in ipairs(list) do
        if id < 1 or id > 999999 or seen[id] or not Known(id) then return nil end
        seen[id] = true
    end
    return list
end
-- Ein Eintrag → id, { xp, money, it, ch }, selbst gesehen; nil bei allem, was nicht stimmt
function S.Decode(text)
    local id, xp, money, it, ch, own = tostring(text):match("^(%d+):(%d*):(%d*):([%d%.]*):([%d%.]*):(o?)$")
    id = tonumber(id)
    if not id or #text > 120 or not Quest(id) then return nil end
    xp, money = tonumber(xp), tonumber(money)
    if xp and (xp < 1 or xp > MAX_XP) or money and (money < 1 or money > MAX_MONEY) then return nil end
    local fixed, choice = Items(it), Items(ch)
    if not fixed or not choice then return nil end
    return id, { xp = xp, money = money, it = fixed, ch = choice }, own == "o"
end

---------------------------------------------------------------------
-- Annehmen
---------------------------------------------------------------------
-- Eine Stimme für einen Wert; weitergegeben (own = false) zählt nur, wenn der Wert noch fehlt
local function Vote(e, field, value, own)
    e[field] = type(e[field]) == "table" and e[field] or {}
    local list = e[field]
    for _, v in ipairs(list) do
        if v[1] == value then
            if own then v[2] = math.min(99, (v[2] or 0) + 1); return true end
            return false
        end
    end
    if #list >= MAX_VALUES then return false end
    list[#list + 1] = { value, own and 1 or 0 }
    return true
end

local voted, votedN = {}, 0   -- [Absender:Quest] = true, je Sitzung eine Stimme
local last = {}               -- [Quest] = wann zuletzt gesendet oder gehört
function S.Accept(id, r, own, sender)
    local q = Quest(id)
    if not q then return false end
    last[id] = GetTime()
    local key = sender .. ":" .. id
    if voted[key] then return false end
    if votedN >= 20000 then voted, votedN = {}, 0 end
    voted[key], votedN = true, votedN + 1
    local e = type(Store()[id]) == "table" and Store()[id] or {}
    local new = false
    if not q.xp and r.xp and Vote(e, "xp", r.xp, own) then new = true end
    if not q.g and r.money and Vote(e, "g", r.money, own) then new = true end
    if not (q.it or q.ch) and (#r.it > 0 or #r.ch > 0) and Vote(e, "i", ItemText(r.it) .. "/" .. ItemText(r.ch), own) then new = true end
    if new then Store()[id] = e end
    return new
end

local counts, answerSoon = {}, nil
local function TooMany(sender)
    local c, now = counts[sender], GetTime()
    if not c or now - c.t > SPAN then counts[sender] = { t = now, n = 1 }; return false end
    c.n = c.n + 1
    return c.n > PER_SENDER
end

-- Aus Core/GuildPride.lua: Nachrichten aus dem offenen Kanal
function ns.OnQuestSharePublic(message, sender)
    if type(message) ~= "string" or #message > 255 or type(sender) ~= "string" then return end
    if #sender > 60 or sender:find("|", 1, true) or sender == ns.Me() then return end
    local kind, value = message:match("^(QR[SQ]):(.*)$")
    if not kind or value:gsub(SEP, ""):find("[%c|]") or TooMany(sender) then return end
    local f = { strsplit(SEP, value) }
    if f[1] ~= ns.CLIENT_TAG then return end
    if kind == "QRQ" then return answerSoon() end
    local any, n = false, 0
    for text in tostring(f[2] or ""):gmatch("[^;]+") do
        n = n + 1
        if n > 20 then break end
        local id, r, own = S.Decode(text)
        if id and S.Accept(id, r, own, sender) then any = true end
    end
    if any and B.Refresh then ns.Debounce("questShare", 5, function() ns.Try(B.Refresh) end) end
end

---------------------------------------------------------------------
-- Senden
---------------------------------------------------------------------
local pending, dice = {}, {}   -- Quests mit neuen eigenen Angaben; Zufallszahl je Quest (nicht alle beginnen mit derselben)

local function Text(id)
    local own = B.OwnReward(id)
    if own then
        -- geminderte Erfahrung (Quest weit unter deiner Stufe) ist keine Angabe für andere
        local t = S.Encode(id, { xp = own.full and own.xp or nil, money = own.money, it = own.it, ch = own.ch }, true)
        if t then return t end
    end
    local r = S.Get(id)
    return r and S.Encode(id, r, false) or nil
end

-- Quests, die jetzt zu senden sind: neue zuerst, sonst was am längsten niemand geschickt hat
function S.Due(now)
    local out = {}
    for id in pairs(pending) do out[#out + 1] = id end
    if #out > 0 then table.sort(out); return out end
    local seen = {}
    local function add(id)
        if seen[id] or not Quest(id) then return end
        seen[id] = true
        if not last[id] or now - last[id] >= QUIET then out[#out + 1] = id end
    end
    for id in pairs(B.OwnRewards()) do add(id) end
    for id in pairs(Store()) do add(id) end
    for _, id in ipairs(out) do dice[id] = dice[id] or math.random() end
    table.sort(out, function(a, b)
        local la, lb = last[a] or -1, last[b] or -1
        if la ~= lb then return la < lb end
        if dice[a] ~= dice[b] then return dice[a] < dice[b] end
        return a < b
    end)
    return out
end

-- Ein Schwung; true, wenn etwas hinausging
function S.Send()
    if not S.On() or not ChannelOk() then return false end
    local now, parts, len = GetTime(), {}, 0
    for _, id in ipairs(S.Due(now)) do
        local t = Text(id)
        if t and len + #t + 1 > MAX_LEN then
            if len > 0 then break end
            t = nil   -- allein schon zu lang
        end
        pending[id] = nil
        if t then
            parts[#parts + 1] = t
            len = len + #t + 1
            last[id] = now
        end
    end
    if #parts == 0 then return false end
    ns.Queue("QRS", "@PUBLIC", ns.CLIENT_TAG, table.concat(parts, ";"))
    return true
end

local lastRound = 0
local function Round()
    lastRound = GetTime()
    ns.Try(S.Send)
end
local planned = false
answerSoon = function()
    if planned or not S.On() or GetTime() - lastRound < 120 then return end
    planned = true
    C_Timer.After(3 + math.random() * 40, function() planned = false; Round() end)
end

-- Neue eigene Angabe (von B.LearnReward)
local wantAsk, asked = false, false
function S.Own(id)
    if not Quest(id) then return end
    pending[id] = true
    if type(GuildPrideDB) == "table" and GuildPrideDB.questShare == nil then wantAsk = true end
end

C_Timer.NewTicker(20, function()
    if not S.On() then return end
    if next(pending) then ns.Try(S.Send)
    elseif GetTime() - lastRound > ROUND + math.random() * 120 then Round() end
end)

---------------------------------------------------------------------
-- Zustimmung: einmal fragen, wenn es das erste Mal etwas zu teilen gibt
---------------------------------------------------------------------
StaticPopupDialogs["GUILDPRIDE_QUEST_SHARE"] = {
    text = L["Questbelohnungen mit allen GuildPride-Spielern teilen?\n\nDann sehen alle schneller, was eine Quest bringt. Gesendet werden nur Questnummer, Erfahrung, Gold und Gegenstände; andere sehen dabei deinen Charakternamen als Absender. Jederzeit änderbar unter Einstellungen › Gilde."],
    button1 = YES, button2 = NO,
    OnAccept = function()
        GuildPrideDB.questShare = true
        -- Einstellungen offen? Haken nachziehen
        if ns.RefreshUI then ns.RefreshUI() end
    end,
    -- nur ein echtes „Nein“ gilt; mit Escape wird in der nächsten Sitzung noch einmal gefragt
    OnCancel = function(_, _, reason) if reason == "clicked" then GuildPrideDB.questShare = false end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
function S.Ask()
    if asked or not wantAsk or type(GuildPrideDB) ~= "table" or GuildPrideDB.questShare ~= nil then return false end
    if InCombatLockdown() or not ChannelOk() or (ns.TierAllows and not ns.TierAllows("solo")) then return false end
    asked = true
    StaticPopup_Show("GUILDPRIDE_QUEST_SHARE")
    return true
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "QUEST_FINISHED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        lastRound = GetTime()
        C_Timer.After(60 + math.random() * 60, function()
            -- auch die Bitte selbst geht nur nach deinem Ja hinaus
            if S.On() and ChannelOk() then ns.Queue("QRQ", "@PUBLIC", ns.CLIENT_TAG) end
        end)
        return
    end
    C_Timer.After(3, function() ns.Try(S.Ask) end)
end)
