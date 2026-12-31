-- GuildPride: kleine Helfer im Alltag (jeder einzeln in den Einstellungen › Komfort)
-- * sellJunk:      beim Händler Graues verkaufen, Erlös im Chat (Rückkauf beim Händler geht weiter);
--                  /gp behalten [Gegenstand] nimmt einen Gegenstand davon aus (Liste: /gp behalten)
-- * playBreak:     nach zwei Stunden am Stück eine Zeile im Chat (Abwesend zählt als Pause)
-- * nameAlert:     nennt dich jemand im Gilden-, Offiziers-, Gruppen-, Schlachtzug- oder Instanzchat: Ton und Zeile
-- * autoQuest:     Quests annehmen und abgeben; bei mehreren Belohnungen wählst du selbst,
--                  Quests mit Goldkosten nie; Umschalt gedrückt halten = nichts automatisch
-- * acceptInvites: Gruppen-Einladungen von Gildenmitgliedern und Freunden annehmen
-- * declineDuels:  Duell-Anfragen ablehnen (duelAllowKnown: Gilde und Freunde dürfen)
-- * bindConfirm:   „Wird beim Aufheben gebunden“ bestätigen, nur ohne Gruppe
-- * fastLoot:      automatisches Plündern ohne Wartezeit; nicht bei Plündermeister
-- * acceptSummon:  Beschwörung annehmen; nie im Kampf, Umschalt = nicht
-- * acceptRes:     Wiederbelebung annehmen, außer der Helfer kämpft; Umschalt = nicht
-- * cameraFar:     Kamera weiter herauszoomen (cameraDistanceMaxZoomFactor), alter Wert kommt zurück
-- * chatTime:      Uhrzeit vor Chatzeilen (Spieleinstellung showTimestamps), eigenes Format bleibt
-- * chatColors:    Namen im Chat in Klassenfarbe (Spieleinstellung, der Text wird nicht angefasst)
-- * levelTime:     beim Stufenaufstieg Dauer der Stufe und gesamte Spielzeit
-- * taxiSkip:      Gespräch beim Flugmeister überspringen; Umschalt = nicht
-- * hearthInfo:    Ruhestein-Ort und Abklingzeit unter „Heute“ und im Tooltip des Ruhesteins
-- * chatLinks:     Webadressen aus dem Chat merken, /gp links zeigt sie zum Kopieren.
--                  Der Chat selbst wird nicht verändert (Umschreiben hat früher Nachrichten verschluckt).
local ADDON, ns = ...
local L = ns.L

local Q = {}
ns.QoL = Q

local HEARTHSTONE = 6948

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
local function On(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] == true end

---------------------------------------------------------------------
-- Rechnen (rein, getestet)
---------------------------------------------------------------------
-- Graues mit Händlerpreis, nicht gesperrt und nicht auf der Ausnahmeliste (keep: itemID → Name) → Liste, Summe in Kupfer
function Q.JunkList(items, keep)
    local out, total = {}, 0
    for _, it in ipairs(items) do
        local kept = keep and it.itemID and keep[it.itemID]
        if it.quality == 0 and (it.price or 0) > 0 and not it.locked and not kept then
            out[#out + 1] = it
            total = total + it.price * (it.count or 1)
        end
    end
    return out, total
end

-- Belohnung: true + Nummer (nil = keine Auswahl nötig) oder false (du wählst)
function Q.RewardChoice(numChoices)
    if (numChoices or 0) == 0 then return true, nil end
    if numChoices == 1 then return true, 1 end
    return false
end

function Q.CanAutoComplete(completable, moneyNeeded, shift)
    return completable and (moneyNeeded or 0) == 0 and not shift or false
end

function Q.AcceptInvite(opt, isGuild, isFriend)
    return opt and (isGuild or isFriend) and true or false
end

function Q.DeclineDuel(opt, allowKnown, isGuild, isFriend)
    if not opt then return false end
    return not (allowKnown and (isGuild or isFriend))
end

-- Gesprächsoptionen → Nummer der Flug-Option; nil bei Quests am NSC oder mehreren Flug-Optionen.
-- Erkannt am Symbol (TaxiGossipIcon), nie am Text
local TAXI_ICON = 132057
function Q.TaxiOption(options, quests)
    if (quests or 0) > 0 then return nil end
    local found
    for _, o in ipairs(type(options) == "table" and options or {}) do
        if type(o) == "table" and not ns.IsSecret(o.icon) and o.icon == TAXI_ICON and o.gossipOptionID then
            if found then return nil end
            found = o.gossipOptionID
        end
    end
    return found
end

function Q.HearthText(loc, left)
    if type(loc) ~= "string" or loc == "" then return nil end
    if not left or left <= 0 then return (L["Ruhestein: %s – bereit"]):format(loc) end
    return (L["Ruhestein: %s – bereit in %d Min."]):format(loc, math.ceil(left / 60))
end

-- Webadressen in einem Text (Reihenfolge wie im Text)
function Q.FindURLs(text)
    local out = {}
    if type(text) ~= "string" then return out end
    for word in text:gmatch("%S+") do
        local w = word:gsub("^[%(%[<\"']+", ""):gsub("[%.,;:!%?%)%]>\"']+$", "")
        local low = w:lower()
        if low:match("^https?://%S") or low:match("^www%.[%w%-]+%.%a%a") or low:match("^discord%.gg/%w") then
            out[#out + 1] = w
        end
    end
    return out
end

-- Neueste oben, ohne Doppelte, höchstens max (20)
function Q.Remember(list, entry, max)
    for i = #list, 1, -1 do if list[i].url == entry.url then table.remove(list, i) end end
    table.insert(list, 1, entry)
    while #list > (max or 20) do table.remove(list) end
end

---------------------------------------------------------------------
-- Spiel
---------------------------------------------------------------------
local Secret = ns.IsSecret
local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or (("%dg"):format(math.floor(c / 10000))) end
local function Short(name) return type(name) == "string" and (name:match("^([^%-]+)") or name) or name end
local function IsGuild(name) return ns.IsGuildMember and name and ns.IsGuildMember(Short(name)) or false end
local function IsFriend(name, guid)
    local F = C_FriendList
    if guid and F and F.IsFriend then
        local ok, r = pcall(F.IsFriend, guid)
        if ok and r then return true end
    end
    if guid and C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID then
        local ok, r = pcall(C_BattleNet.GetGameAccountInfoByGUID, guid)
        if ok and r then return true end
    end
    if name and F and F.GetFriendInfo then
        local ok, r = pcall(F.GetFriendInfo, Short(name))
        if ok and r then return true end
    end
    return false
end

-- 1. Plunder verkaufen (in kleinen Schritten, damit der Server mitkommt)
local merchantOpen = false
local function SellJunk()
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo and C.UseContainerItem) then return end
    local items = {}
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local info = C.GetContainerItemInfo(bag, slot)
            if type(info) == "table" and info.itemID and not info.hasNoValue then
                local price = C_Item and C_Item.GetItemInfo and select(11, C_Item.GetItemInfo(info.itemID)) or 0
                items[#items + 1] = { bag = bag, slot = slot, quality = info.quality, price = price or 0,
                                      count = info.stackCount or 1, locked = info.isLocked, itemID = info.itemID }
            end
        end
    end
    local keep = type(GuildPrideDB) == "table" and GuildPrideDB.sellKeep or nil
    local list, total = Q.JunkList(items, type(keep) == "table" and keep or nil)
    if #list == 0 then return end
    local i = 0
    local function Step()
        for _ = 1, 10 do
            i = i + 1
            local it = list[i]
            if not it or not merchantOpen then break end
            pcall(C.UseContainerItem, it.bag, it.slot)
        end
        if list[i + 1] and merchantOpen then C_Timer.After(0.3, Step)
        else ns.Print((L["Plunder verkauft: %d Gegenstände für %s."]):format(math.min(i, #list), Money(total))) end
    end
    Step()
end

-- 2. Quests
local function Shift() return IsShiftKeyDown and IsShiftKeyDown() or false end
local function QuestDetail()
    if not On("autoQuest") or Shift() then return end
    if AcceptQuest then pcall(AcceptQuest) end
end
local function QuestProgress()
    if not On("autoQuest") then return end
    local completable = IsQuestCompletable and IsQuestCompletable()
    local money = GetQuestMoneyToGet and GetQuestMoneyToGet() or 0
    if Q.CanAutoComplete(completable, money, Shift()) and CompleteQuest then pcall(CompleteQuest) end
end
local function QuestComplete()
    if not On("autoQuest") or Shift() then return end
    local ok, index = Q.RewardChoice(GetNumQuestChoices and GetNumQuestChoices() or 0)
    if ok and GetQuestReward then pcall(GetQuestReward, index or 0) end   -- 0 = keine Auswahl
end
-- Gesprächsfenster: fertige Quests zuerst abgeben, sonst eine neue nehmen
local function Gossip()
    if not On("autoQuest") or Shift() then return end
    local G = C_GossipInfo
    if G and G.GetActiveQuests and G.SelectActiveQuest then
        for _, q in ipairs(G.GetActiveQuests() or {}) do
            if q.isComplete and q.questID then G.SelectActiveQuest(q.questID); return end
        end
    end
    if G and G.GetAvailableQuests and G.SelectAvailableQuest then
        local q = (G.GetAvailableQuests() or {})[1]
        if q and q.questID then G.SelectAvailableQuest(q.questID) end
    end
end
local function Greeting()
    if not On("autoQuest") or Shift() then return end
    for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
        local _, complete = GetActiveTitle(i)
        if complete and SelectActiveQuest then SelectActiveQuest(i); return end
    end
    if (GetNumAvailableQuests and GetNumAvailableQuests() or 0) > 0 and SelectAvailableQuest then SelectAvailableQuest(1) end
end

-- Flugmeister: gleich die Flugkarte
local function Taxi()
    if not On("taxiSkip") or Shift() then return end
    local G = C_GossipInfo
    if not (G and G.GetOptions and G.SelectOption) then return end
    local quests = (G.GetNumAvailableQuests and G.GetNumAvailableQuests() or 0) + (G.GetNumActiveQuests and G.GetNumActiveQuests() or 0)
    local id = Q.TaxiOption(G.GetOptions(), quests)
    if id then G.SelectOption(id) end
end
-- Beute, die beim Aufheben bindet: allein gibt es niemanden, der sie auch will
local function Bind(slot)
    if not On("bindConfirm") or Secret(slot) or type(slot) ~= "number" then return end
    if IsInGroup() or IsInRaid() or not ConfirmLootSlot then return end
    ConfirmLootSlot(slot)
    if StaticPopup_Hide then StaticPopup_Hide("LOOT_BIND") end
end

-- Schnell plündern: alles auf einmal nehmen, sobald die Beute da ist. Nur wenn das Spiel
-- gerade automatisch plündert (Einstellung oder Taste); was nicht geht, bleibt im Beutefenster.
local lootAt = -1
local function AutoLoot(flag)
    if type(flag) == "boolean" and not Secret(flag) then return flag end
    local on = GetCVarBool and GetCVarBool("autoLootDefault") or false
    if IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") then on = not on end
    return on
end
local function MasterLoot()
    local P = C_PartyInfo
    local m
    if type(P) == "table" and rawget(P, "GetLootMethod") then m = P.GetLootMethod()
    elseif GetLootMethod then m = GetLootMethod() end
    return m == "master" or m == 2   -- Text (Classic) oder Enum.LootMethod.Masterlooter
end
local function FastLoot(flag)
    if not On("fastLoot") or not (LootSlot and GetNumLootItems) or not AutoLoot(flag) or MasterLoot() then return end
    local now = GetTime()
    if now - lootAt < 0.3 then return end   -- das Ereignis kommt je Leiche manchmal doppelt
    lootAt = now
    for slot = GetNumLootItems() or 0, 1, -1 do
        local locked = GetLootSlotInfo and select(6, GetLootSlotInfo(slot))
        if Secret(locked) or not locked then LootSlot(slot) end
    end
end

-- Beschwörung: im Kampf oder wenn das Spiel den Teleport sperrt, bleibt die Frage stehen
local function Fighting(unit)
    local v = UnitAffectingCombat and UnitAffectingCombat(unit)
    return Secret(v) or (v and true or false)
end
local function Summon()
    local S = C_SummonInfo
    if not On("acceptSummon") or Shift() or not (S and S.ConfirmSummon) then return end
    if InCombatLockdown() or Fighting("player") then return end
    if PlayerCanTeleport and not PlayerCanTeleport() then return end
    local who = S.GetSummonConfirmSummoner and S.GetSummonConfirmSummoner()
    local where = S.GetSummonConfirmAreaName and S.GetSummonConfirmAreaName()
    if Secret(who) or type(who) ~= "string" then who = "?" end
    if Secret(where) or type(where) ~= "string" then where = "?" end
    S.ConfirmSummon()
    -- erst danach schließen: Blizzards Fenster kann nach uns aufgehen
    C_Timer.After(0, function() if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_SUMMON") end end)
    ns.Print((L["Beschwörung von %s nach %s angenommen."]):format(Short(who), where))
end

-- Wiederbelebung: Das Spiel lässt manchmal erst nach einer Wartezeit zu (GetCorpseRecoveryDelay)
local function CanRes(who)
    if not On("acceptRes") or Shift() or not AcceptResurrect then return false end
    local R = C_GameRules
    if R and R.IsHardcoreActive and R.IsHardcoreActive() then return false end
    return not Fighting(who)
end
local function Resurrect(who, again)
    if Secret(who) or type(who) ~= "string" or who == "" or not CanRes(who) then return end
    if again then
        local offer = ResurrectGetOfferer and ResurrectGetOfferer()
        if Secret(offer) or offer ~= who then return end   -- Angebot weg oder von jemand anderem
    end
    local left = GetCorpseRecoveryDelay and GetCorpseRecoveryDelay() or 0
    if Secret(left) or type(left) ~= "number" then return end
    if left > 0 then
        if not again then C_Timer.After(left + 0.2, function() ns.Try(Resurrect, who, true) end) end
        return
    end
    AcceptResurrect()
    ns.Print((L["Wiederbelebung von %s angenommen."]):format(Short(who)))
end

-- Kamera: Das Spiel merkt sich den Wert selbst, deshalb den alten aufheben und beim Ausschalten zurückgeben
local CAM, CAM_FAR = "cameraDistanceMaxZoomFactor", 2.6
function Q.ApplyCamera()
    if type(GuildPrideDB) ~= "table" or not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end
    local cur, saved = tonumber(C_CVar.GetCVar(CAM)), GuildPrideDB.cameraFarSaved
    if not cur then return end
    if On("cameraFar") then
        if cur >= CAM_FAR then return end
        pcall(C_CVar.SetCVar, CAM, CAM_FAR)
        local now = tonumber(C_CVar.GetCVar(CAM)) or cur
        if now ~= cur then GuildPrideDB.cameraFarSaved = { old = cur, set = now } end
    elseif type(saved) == "table" then
        GuildPrideDB.cameraFarSaved = nil
        -- inzwischen selbst umgestellt: so lassen
        if tonumber(saved.old) and math.abs(cur - (tonumber(saved.set) or 0)) < 0.01 then pcall(C_CVar.SetCVar, CAM, saved.old) end
    end
end

-- Uhrzeit und Klassenfarben sind Einstellungen des Spiels: nur setzen, was aus ist, und nur das zurückgeben
local TIME, TIME_FORMAT = "showTimestamps", "%H:%M "
function Q.ApplyChatTime()
    if type(GuildPrideDB) ~= "table" or not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end
    local cur, saved = C_CVar.GetCVar(TIME), GuildPrideDB.chatTimeSaved
    if Secret(cur) then return end
    if On("chatTime") then
        if cur and cur ~= "none" and cur ~= "" then return end
        GuildPrideDB.chatTimeSaved = { old = cur or "none" }
        pcall(C_CVar.SetCVar, TIME, TIME_FORMAT)
    elseif type(saved) == "table" then
        GuildPrideDB.chatTimeSaved = nil
        if cur == TIME_FORMAT then pcall(C_CVar.SetCVar, TIME, saved.old) end
    end
end

local COLOR_TYPES = { "SAY", "EMOTE", "YELL", "GUILD", "OFFICER", "WHISPER", "PARTY", "PARTY_LEADER",
    "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }
for i = 1, 10 do COLOR_TYPES[#COLOR_TYPES + 1] = "CHANNEL" .. i end

-- Das Spiel speichert die Farben je Charakter, also merken wir uns das auch je Charakter
local function CharKey()
    local id = UnitGUID and UnitGUID("player")
    if Secret(id) or type(id) ~= "string" then return nil end
    return id
end

function Q.ApplyChatColors()
    local me = CharKey()
    if type(GuildPrideDB) ~= "table" or not me or not (SetChatColorNameByClass and ChatTypeInfo) then return end
    local all = type(GuildPrideDB.chatColorSaved) == "table" and GuildPrideDB.chatColorSaved or {}
    local mine = all[me]
    if On("chatColors") then
        mine = mine or {}
        for _, t in ipairs(COLOR_TYPES) do
            local info = ChatTypeInfo[t]
            if info and not info.colorNameByClass then
                mine[t] = true
                pcall(SetChatColorNameByClass, t, true)
            end
        end
    elseif mine then
        for t in pairs(mine) do pcall(SetChatColorNameByClass, t, false) end
        mine = nil
    end
    all[me] = mine
    GuildPrideDB.chatColorSaved = all
end

-- Spielzeit: gemerkt wird je Charakter, bei wie viel Gesamtzeit die Stufe begann
function Q.Duration(sec)
    local min = math.floor((sec or 0) / 60)
    if min >= 1440 then return (L["%d T. %d Std."]):format(math.floor(min / 1440), math.floor(min % 1440 / 60)) end
    if min >= 60 then return (L["%d Std. %d Min."]):format(math.floor(min / 60), min % 60) end
    return (L["%d Min."]):format(min)
end

local reached   -- gerade erreichte Stufe, bis die Antwort des Spiels da ist
function Q.LevelUp(level)
    if not On("levelTime") or not RequestTimePlayed or Secret(level) or type(level) ~= "number" then return end
    reached = level
    C_Timer.After(1, function() ns.Try(RequestTimePlayed) end)
end

-- Kommt auch bei /played: dann nur merken
function Q.TimePlayed(total, inLevel)
    local up = reached
    reached = nil
    local me = CharKey()
    if type(GuildPrideDB) ~= "table" or not me or Secret(total) or Secret(inLevel)
        or type(total) ~= "number" or type(inLevel) ~= "number" then return end
    local level = up or (UnitLevel and UnitLevel("player"))
    if Secret(level) or type(level) ~= "number" then return end
    local all = type(GuildPrideDB.levelPlayed) == "table" and GuildPrideDB.levelPlayed or {}
    local before, start = all[me], total - inLevel
    all[me] = { level = level, at = start }
    GuildPrideDB.levelPlayed = all
    if not up or not On("levelTime") then return end
    if before and before.level == up - 1 then
        ns.Print((L["Stufe %d nach %s (gesamt gespielt: %s)"]):format(up, Q.Duration(start - before.at), Q.Duration(total)))
    else
        ns.Print((L["Stufe %d erreicht (gesamt gespielt: %s)"]):format(up, Q.Duration(total)))
    end
end

-- 3. Einladungen
local function Invite(name, guid)
    if Secret(name) or Secret(guid) then return end
    if not Q.AcceptInvite(On("acceptInvites"), IsGuild(name), IsFriend(name, guid)) then return end
    if AcceptGroup then
        pcall(AcceptGroup)
        ns.Print((L["Einladung von %s angenommen."]):format(Short(name) or "?"))
    end
end

-- 4. Duelle
local function Duel(name)
    if Secret(name) then return end
    if not Q.DeclineDuel(On("declineDuels"), Opt("duelAllowKnown"), IsGuild(name), IsFriend(name)) then return end
    if CancelDuel then
        pcall(CancelDuel)
        ns.Print((L["Duell von %s abgelehnt."]):format(Short(name) or "?"))
    end
end

-- 5. Ruhestein
local function HearthLeft()
    local f = C_Container and C_Container.GetItemCooldown
    if not f then return 0 end
    local start, dur = f(HEARTHSTONE)
    if Secret(start) or Secret(dur) or type(start) ~= "number" or type(dur) ~= "number" or dur <= 1.5 then return 0 end
    return math.max(0, start + dur - GetTime())
end
Q.HearthLeft = HearthLeft
function Q.HearthLine()
    if not Opt("hearthInfo") then return nil end
    local f = C_Item and C_Item.GetItemCount
    if f and (f(HEARTHSTONE) or 0) == 0 then return nil end
    return Q.HearthText(GetBindLocation and GetBindLocation(), HearthLeft())
end
if ns.Today and ns.Today.EXTRA then
    table.insert(ns.Today.EXTRA, function(add) local l = Q.HearthLine(); if l then add(l) end end)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip or type(data) ~= "table" or Secret(data.id) or data.id ~= HEARTHSTONE then return end
        local line = Q.HearthLine()
        if line then tooltip:AddLine(line, 0.5, 0.8, 1) end
    end)
end

-- 6. Webadressen aus dem Chat merken (nur lesen)
local links = {}
local CHAT = { "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_CHANNEL",
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_COMMUNITIES_CHANNEL" }
local CHAT_SET = {}
for _, e in ipairs(CHAT) do CHAT_SET[e] = true end
local function OnChat(text, sender)
    if not Opt("chatLinks") or Secret(text) or Secret(sender) then return end
    if type(text) ~= "string" or not (text:find("://", 1, true) or text:find("www.", 1, true) or text:find("discord.gg", 1, true)) then return end
    for _, url in ipairs(Q.FindURLs(text)) do
        Q.Remember(links, { url = url, who = Short(sender) or "?", t = time and time() or 0 })
    end
end
function Q.Links() return links end

-- Namens-Hinweis: nennt dich jemand im Gilden-, Offiziers-, Gruppen-, Schlachtzug- oder Instanzchat,
-- gibt es einen Ton (wenn „Sounds abspielen“ an ist) und eine Zeile, höchstens alle 10 Sekunden. Nur lesen.
local NAME_EVENTS = { CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true, CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
    CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true }
-- Reine Rechnung (getestet): steht der Name als ganzes Wort im Text, ohne Groß und Klein?
function Q.NameIn(text, name)
    if type(text) ~= "string" or type(name) ~= "string" or name == "" then return false end
    local low, needle = text:lower(), name:lower()
    local from = 1
    while true do
        local s, e = low:find(needle, from, true)
        if not s then return false end
        if not low:sub(s - 1, s - 1):match("[%w_]") and not low:sub(e + 1, e + 1):match("[%w_]") then return true end
        from = s + 1
    end
end
local nameSince = -100
local function NameHint(event, text, sender)
    if not NAME_EVENTS[event] or not On("nameAlert") or Secret(text) or Secret(sender) then return end
    if type(text) ~= "string" or type(sender) ~= "string" then return end
    local me = ns.Me()
    if ns.Normalize(sender) == me then return end   -- eigene Zeilen nie
    local first = type(me) == "string" and me:match("^([^%s%-]+)") or nil
    if not first or not Q.NameIn(text, first) then return end
    local now = GetTime()
    if now - nameSince < 10 then return end
    nameSince = now
    if ns.SoundOn() and PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE) end
    ns.Print((L["%s nennt dich im Chat: %s"]):format(Short(sender) or "?", text:sub(1, 120)))
end
Q.NameHint = NameHint

-- Ausnahmeliste fürs Verkaufen: itemID → Name (der Name ist nur für die Liste da)
function Q.KeepParse(text)
    if type(text) ~= "string" then return nil end
    return tonumber(text:match("item:(%d+)")), text:match("%[(.-)%]")
end
function Q.KeepCommand(rest)
    if type(GuildPrideDB) ~= "table" then return end
    rest = rest or ""
    local keep = type(GuildPrideDB.sellKeep) == "table" and GuildPrideDB.sellKeep or {}
    local word, tail = rest:match("^(%S*)%s*(.*)$")
    local remove = (word or ""):lower() == "weg"
    if rest == "" then Q.KeepShow(); return end
    local id, name = Q.KeepParse(remove and tail or rest)
    if not id then ns.Print(L["Ausnahme fürs Verkaufen: /gp behalten [Gegenstand] · wieder freigeben: /gp behalten weg [Gegenstand] · Liste: /gp behalten"]); return end
    name = name or ("#" .. id)
    if remove then
        keep[id] = nil
        ns.Print((L["%s wird wieder beim Händler verkauft."]):format(name))
    else
        keep[id] = name
        ns.Print((L["%s bleibt beim Verkaufen von Grauem liegen."]):format(name))
    end
    GuildPrideDB.sellKeep = next(keep) and keep or nil
end

-- Die Ausnahmeliste als Fenster: Klick auf eine Zeile nimmt den Gegenstand wieder von der Liste
local keepWin, keepIds = nil, {}
local function KeepSorted()
    local keep = type(GuildPrideDB) == "table" and GuildPrideDB.sellKeep or nil
    if type(keep) ~= "table" then keep = {} end
    local ids = {}
    for id in pairs(keep) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b)
        local na, nb = tostring(keep[a]), tostring(keep[b])
        if na ~= nb then return na < nb end
        return a < b
    end)
    return ids, keep
end
function Q.KeepRefresh()
    local ids, keep = KeepSorted()
    keepIds = ids
    if not keepWin then return end
    local lines = {}
    for i, id in ipairs(ids) do lines[i] = tostring(keep[id]) end
    keepWin:SetLines(lines)
end
function Q.KeepRemoveAt(idx)
    local id = keepIds[idx]
    local keep = type(GuildPrideDB) == "table" and GuildPrideDB.sellKeep or nil
    if not id or type(keep) ~= "table" then return end
    local name = keep[id]
    keep[id] = nil
    GuildPrideDB.sellKeep = next(keep) and keep or nil
    ns.Print((L["%s wird wieder beim Händler verkauft."]):format(tostring(name)))
    Q.KeepRefresh()
end
function Q.KeepShow()
    if not ns.ListWindow then   -- ohne Fenster (Testgerüst): die Liste als Zeilen
        local ids, keep = KeepSorted()
        if #ids == 0 then ns.Print(L["Ausnahmeliste leer."]); return end
        local names = {}
        for _, id in ipairs(ids) do names[#names + 1] = tostring(keep[id]) end
        ns.Print((L["Nicht verkaufen (Graues): %s"]):format(table.concat(names, ", ")))
        return
    end
    if not keepWin then
        keepWin = ns.ListWindow({ name = "GuildPrideKeepWin", title = L["Nicht verkaufen (Graues)"],
            sub = L["Klick auf einen Gegenstand nimmt ihn von der Liste."], rows = 10, width = 420,
            empty = L["Ausnahmeliste leer. Mit /gp behalten [Gegenstand] kommt etwas dazu."],
            onRow = Q.KeepRemoveAt })
    end
    Q.KeepRefresh()
    keepWin:Show()
end

-- Pausen-Erinnerung: läuft die Zeit am Stück, kommt nach Q.BREAK_SEC eine Zeile. Abwesend setzt sie zurück.
Q.BREAK_SEC = 2 * 3600
-- Reine Rechnung (getestet): ist die Pause fällig?
function Q.BreakDue(now, since, every)
    return type(now) == "number" and type(since) == "number" and type(every) == "number" and now - since >= every
end
local playSince
local function BreakTick()
    local now = GetTime()
    local afk = UnitIsAFK and UnitIsAFK("player")
    if Secret(afk) then afk = false end
    if not On("playBreak") or afk or not playSince then playSince = now; return end
    if Q.BreakDue(now, playSince, Q.BREAK_SEC) then
        ns.Print((L["Du spielst seit %s am Stück. Zeit für eine Pause?"]):format(Q.Duration(now - playSince)))
        playSince = now
    end
end
Q.BreakTick = BreakTick

-- Bildschirmfoto beim Stufenaufstieg (Schalter „levelShot“): drei Sekunden später, damit die Einblendung fertig ist
function Q.LevelShot()
    if not On("levelShot") or type(Screenshot) ~= "function" then return end
    if C_Timer and C_Timer.After then C_Timer.After(3, function() ns.Try(Screenshot) end) end
end

-- /gp ruhe [Von Bis]: Ruhezeit anzeigen oder setzen (Stunden 0 bis 23, über Mitternacht geht auch)
function Q.QuietCommand(rest)
    if type(GuildPrideDB) ~= "table" then return end
    rest = strtrim(rest or "")
    local from, to = rest:match("^(%d%d?)%s+(%d%d?)$")
    if rest ~= "" and not from then
        ns.Print(L["Benutzung: /gp ruhe Von Bis, zum Beispiel /gp ruhe 23 6 (Stunden 0 bis 23)."])
        return
    end
    if from then
        from, to = tonumber(from), tonumber(to)
        if from > 23 or to > 23 then ns.Print(L["Stunden sind 0 bis 23."]); return end
        GuildPrideDB.quietFrom, GuildPrideDB.quietTo = from, to
        ns.Print((L["Ruhezeit: von %02d bis %02d Uhr."]):format(from, to))
        if GuildPrideDB.quietHours ~= true then ns.Print(L["Die Ruhezeit ist noch aus. Einschalten: Einstellungen, Komfort."]) end
        return
    end
    ns.Print((L["Ruhezeit: von %02d bis %02d Uhr, %s."]):format(tonumber(GuildPrideDB.quietFrom) or 22,
        tonumber(GuildPrideDB.quietTo) or 7, GuildPrideDB.quietHours == true and L["an"] or L["aus"]))
end
ns.Command({ "ruhe" }, Q.QuietCommand)

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "MERCHANT_SHOW", "MERCHANT_CLOSED", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "GOSSIP_SHOW", "QUEST_GREETING", "LOOT_BIND_CONFIRM", "PARTY_INVITE_REQUEST", "DUEL_REQUESTED",
    "LOOT_READY", "CONFIRM_SUMMON", "RESURRECT_REQUEST", "PLAYER_LOGIN",
    "PLAYER_LEVEL_UP", "TIME_PLAYED_MSG", unpack(CHAT))
ev:SetScript("OnEvent", function(_, event, a1, a2, _, _, _, _, a7)
    if event == "MERCHANT_SHOW" then
        merchantOpen = true
        if On("sellJunk") then ns.Try(SellJunk) end
    elseif event == "MERCHANT_CLOSED" then merchantOpen = false
    elseif event == "QUEST_DETAIL" then ns.Try(QuestDetail)
    elseif event == "QUEST_PROGRESS" then ns.Try(QuestProgress)
    elseif event == "QUEST_COMPLETE" then ns.Try(QuestComplete)
    elseif event == "GOSSIP_SHOW" then ns.Try(Gossip); ns.Try(Taxi)
    elseif event == "LOOT_BIND_CONFIRM" then ns.Try(Bind, a1)
    elseif event == "LOOT_READY" then ns.Try(FastLoot, a1)
    elseif event == "CONFIRM_SUMMON" then ns.Try(Summon)
    elseif event == "RESURRECT_REQUEST" then ns.Try(Resurrect, a1)
    elseif event == "PLAYER_LOGIN" then
        ns.Try(Q.ApplyCamera)
        -- die Chat-Einstellungen kommen erst kurz nach dem Einloggen vom Server
        C_Timer.After(5, function() ns.Try(Q.ApplyChatTime); ns.Try(Q.ApplyChatColors) end)
        if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() ns.Try(BreakTick) end) end
    elseif event == "PLAYER_LEVEL_UP" then ns.Try(Q.LevelUp, a1); ns.Try(Q.LevelShot)
    elseif event == "TIME_PLAYED_MSG" then ns.Try(Q.TimePlayed, a1, a2)
    elseif event == "QUEST_GREETING" then ns.Try(Greeting)
    elseif event == "PARTY_INVITE_REQUEST" then ns.Try(Invite, a1, a7)
    elseif event == "DUEL_REQUESTED" then ns.Try(Duel, a1)
    elseif CHAT_SET[event] then ns.Try(OnChat, a1, a2); ns.Try(NameHint, event, a1, a2)
    end
end)

---------------------------------------------------------------------
-- /gp qol: alle Schalter aus Einstellungen › Komfort in einem kleinen Fenster.
-- Die Liste kommt aus den Einstellungen selbst – neue Schalter erscheinen hier von allein.
---------------------------------------------------------------------
function Q.MenuOptions(list)
    local out, inside = {}, false
    for _, o in ipairs(type(list) == "table" and list or {}) do
        if o.header then inside = (o.header == L["Komfort"])
        elseif inside and o.key then out[#out + 1] = o end
    end
    return out
end

local menu
local ROW = 24
-- Höhe der Schalterliste: passt sie nicht auf den Bildschirm, wird gescrollt
function Q.MenuListHeight(n, screen)
    return math.min(n * ROW, math.max(ROW * 8, math.floor(((screen or 768) - 190) / ROW) * ROW))
end
local function Checked(o)
    if ns.OptGet and o.get then return ns.OptGet(o) end   -- eigene Daten (Scales)
    local key = o.key
    local v = GuildPrideDB[key]
    if v == nil then return ns.DEFAULTS and ns.DEFAULTS[key] == true or false end
    return v == true
end
local function BuildMenu()
    if menu then return menu end
    local opts = Q.MenuOptions(ns.SettingOptions)
    menu = CreateFrame("Frame", "GuildPrideQoLMenu", UIParent, "BackdropTemplate")
    local listH = Q.MenuListHeight(#opts, UIParent:GetHeight())
    menu:SetSize(562, 70 + listH)
    menu:SetPoint("CENTER", 0, 60)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:SetMovable(true); menu:EnableMouse(true)
    menu:RegisterForDrag("LeftButton")
    menu:SetScript("OnDragStart", menu.StartMoving)
    ns.Kit.KeepPosition(menu, "GuildPrideQoLMenu")
    if ns.SkinDialog then ns.SkinDialog(menu) end
    if UISpecialFrames then table.insert(UISpecialFrames, "GuildPrideQoLMenu") end   -- Esc schließt
    local title = menu:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
    title:SetPoint("TOPLEFT", 16, -14); title:SetText(L["GuildPride – Komfort"])
    local close = CreateFrame("Button", nil, menu, "UIPanelCloseButton")
    close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -8)
    if ns.SkinClose then ns.SkinClose(close) end
    close:SetScript("OnClick", function() menu:Hide() end)
    local scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -38); scroll:SetSize(530, listH)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(530, #opts * ROW)
    scroll:SetScrollChild(list)
    menu.checks = {}
    for i, o in ipairs(opts) do
        local sub = type(o.label) == "string" and o.label:find("^…") ~= nil
        local cb = CreateFrame("CheckButton", nil, list, "UICheckButtonTemplate")
        cb:SetSize(22, 22); cb:SetPoint("TOPLEFT", sub and 34 or 14, -(i - 1) * ROW)
        local fs = cb:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
        fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        fs:SetWidth(sub and 470 or 490); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
        fs:SetText(o.label)
        cb:SetScript("OnClick", function(self)
            if ns.OptSet then ns.Try(ns.OptSet, o, self:GetChecked())
            else GuildPrideDB[o.key] = self:GetChecked() and true or false; if o.changed then ns.Try(o.changed) end end
        end)
        menu.checks[#menu.checks + 1] = { cb = cb, opt = o }
    end
    local hint = menu:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 12)
    hint:SetText(L["Dieselben Schalter stehen in den Einstellungen unter „Komfort“."])
    menu:SetScript("OnShow", function()
        for _, c in ipairs(menu.checks) do c.cb:SetChecked(Checked(c.opt)) end
    end)
    menu:Hide()
    return menu
end

function Q.ToggleMenu(on)
    if type(GuildPrideDB) ~= "table" then return end
    BuildMenu()
    if on == nil then on = not menu:IsShown() end
    menu:SetShown(on)
end

local orig = SlashCmdList.GUILDPRIDE
SlashCmdList.GUILDPRIDE = function(arg)
    local cmd = strtrim(arg or ""):lower()
    if cmd == "qol" or cmd == "komfort" or cmd == "comfort" then
        Q.ToggleMenu()
    elseif cmd == "links" or cmd == "link" then
        if #links == 0 then ns.Print(L["Noch keine Webadressen im Chat gesehen."]); return end
        local lines = {}
        for _, e in ipairs(links) do lines[#lines + 1] = e.url .. "   (" .. e.who .. ")" end
        if ns.ShowCopy then ns.ShowCopy(L["Webadressen aus dem Chat – markieren und kopieren"], table.concat(lines, "\n"))
        else print(table.concat(lines, "\n")) end
    elseif cmd == "behalten" or cmd:match("^behalten%s") then
        Q.KeepCommand(strtrim(arg or ""):match("^%S+%s*(.*)$") or "")
    elseif cmd == "reittiere" or cmd == "sammlung" then
        if ns.Collection then ns.Try(ns.Collection.Show) end
    elseif cmd == "set" or cmd:match("^set%s") then
        if ns.Sets then ns.Try(ns.Sets.Command, strtrim(arg or ""):match("^%S+%s*(.*)$") or "") end
    elseif cmd == "wo" or cmd:match("^wo%s") then
        if ns.ItemFinder then ns.Try(ns.ItemFinder.Command, strtrim(arg or ""):match("^%S+%s*(.*)$") or "") end
    elseif orig then
        orig(arg)
    end
end
