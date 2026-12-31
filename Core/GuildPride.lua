-- GuildPride v0.1.0
-- Meilenstein-Ansagen + Gilden-Logo im Chat
local ADDON, ns = ...
local L = ns.L

-- Geschützte Werte (Forever, im Kampf und in Instanzen): schon ein Vergleich stürzt ab.
-- Gemeinsamer Helfer für alle Dateien: erst prüfen, dann vergleichen.
-- Datei:Zeile aus einer Stack-Zeile („[…/Comfort/GuildPrideBuffs.lua]:42: in …“ → „GuildPrideBuffs:42“)
local function Where(level)
    if type(debugstack) ~= "function" then return "?" end
    local ok, s = pcall(debugstack, level, 1, 0)
    if not ok or type(s) ~= "string" then return "?" end
    local file, line = s:match("([%w_]+)%.lua[^:]*:(%d+)")
    return file and (file .. ":" .. line) or (s:match("([%w_]+)%.lua") or "?")
end
ns.Where = Where

-- Für /gp diag: wo geschützte Werte ankamen (seit dem Laden). Die Stelle wird nur für die
-- ersten 2000 Treffer ermittelt, danach wird nur noch gezählt (spart Zeit im Kampf).
local secretHits, secretTotal = {}, 0
local function Hit()
    secretTotal = secretTotal + 1
    if secretTotal <= 2000 then
        local w = Where(4)   -- 1 Where · 2 Hit · 3 IsSecret/AnySecret · 4 wer gefragt hat
        secretHits[w] = (secretHits[w] or 0) + 1
    end
end
function ns.SecretHits() return secretHits, secretTotal end
function ns.ResetSecretHits() secretHits, secretTotal = {}, 0 end

function ns.IsSecret(v)
    if issecretvalue and issecretvalue(v) then Hit(); return true end
    return false
end
function ns.AnySecret(...)
    if not issecretvalue then return false end
    for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then Hit(); return true end end
    return false
end

-- Leistung messen (/gp leistung): Zeit je Teil („Datei: EREIGNIS“, Addon-Nachrichten).
-- Kostet nur etwas, solange eine Messung läuft.
local Perf = { on = false, data = {}, since = nil }
ns.Perf = Perf
local function PerfAdd(key, ms)
    local d = Perf.data[key]
    if not d then d = { n = 0, ms = 0, max = 0 }; Perf.data[key] = d end
    d.n, d.ms = d.n + 1, d.ms + ms
    if ms > d.max then d.max = ms end
end
local function PerfDone(key, t0, ...)
    PerfAdd(key, debugprofilestop() - t0)
    return ...
end
function ns.PerfWrap(key, fn)
    return function(...)
        if not Perf.on or type(debugprofilestop) ~= "function" then return fn(...) end
        return PerfDone(key, debugprofilestop(), fn(...))
    end
end
function Perf.Start() Perf.on = true; Perf.since = Perf.since or GetTime() end
function Perf.Stop() Perf.on = false end
function Perf.Reset() Perf.data = {}; Perf.since = Perf.on and GetTime() or nil end
-- Zeilen, größter Verbrauch zuerst
function Perf.Lines(max)
    local list = {}
    for k, d in pairs(Perf.data) do list[#list + 1] = { k = k, d = d } end
    table.sort(list, function(a, b) return a.d.ms > b.d.ms end)
    local out = {}
    for i = 1, math.min(max or 25, #list) do
        local e = list[i]
        out[i] = ("%s – %.1f ms gesamt, %d×, je %.3f ms, längster %.2f ms"):format(
            e.k, e.d.ms, e.d.n, e.d.ms / math.max(1, e.d.n), e.d.max)
    end
    return out
end
-- Ereignis-Fenster einer Datei messbar machen: OnEvent bekommt die Messung umgelegt
local function PerfFrame(frame, src)
    if type(frame) ~= "table" or rawget(frame, "gpPerf") then return end
    frame.gpPerf = true
    local orig = frame.SetScript
    if type(orig) ~= "function" then return end
    local function Wrap(fn)
        return function(self, event, ...)
            if not Perf.on or type(debugprofilestop) ~= "function" then return fn(self, event, ...) end
            return PerfDone(src .. ": " .. tostring(event), debugprofilestop(), fn(self, event, ...))
        end
    end
    frame.SetScript = function(self, what, fn)
        if what == "OnEvent" and type(fn) == "function" then fn = Wrap(fn) end
        return orig(self, what, fn)
    end
    local cur = frame.GetScript and frame:GetScript("OnEvent")
    if type(cur) == "function" then orig(frame, "OnEvent", Wrap(cur)) end
end

-- Ruhezeit: zu festen Stunden keine Warntöne und keine Meilenstein-Popups (Standard 22 bis 7 Uhr).
-- Die Stunden stehen in quietFrom und quietTo, /gp ruhe Von Bis ändert sie. Über Mitternacht geht auch.
function ns.QuietAt(hour, from, to)
    from, to, hour = tonumber(from) or 22, tonumber(to) or 7, tonumber(hour)
    if not hour or from == to then return false end
    if from < to then return hour >= from and hour < to end
    return hour >= from or hour < to
end
function ns.NowHour()
    return tonumber(date("%H")) or 12
end
function ns.InQuiet(hour)
    if type(GuildPrideDB) ~= "table" or GuildPrideDB.quietHours ~= true then return false end
    return ns.QuietAt(hour or ns.NowHour(), GuildPrideDB.quietFrom, GuildPrideDB.quietTo)
end
-- Darf jetzt ein Warnton kommen? Schalter „Sounds abspielen“ an und nicht in der Ruhezeit.
function ns.SoundOn()
    return type(GuildPrideDB) == "table" and GuildPrideDB.sound ~= false and not ns.InQuiet()
end

-- Häufige Ereignisse bündeln: fn läuft höchstens einmal je delay Sekunden (nach der ersten
-- Meldung; weitere Meldungen in der Wartezeit lösen nichts zusätzlich aus).
local debouncing = {}
function ns.Debounce(key, delay, fn)
    if debouncing[key] then return end
    debouncing[key] = true
    C_Timer.After(delay, function() debouncing[key] = nil; fn() end)
end

-- Link in den Chat einfügen bzw. mithören, wenn einer eingefügt wird (Umschalt-Klick). Je nach Client heißt die
-- Funktion ChatFrameUtil.InsertLink, ChatEdit_InsertLink oder beides; gibt es beide, zählt ein Klick nur einmal.
function ns.InsertLink(link)
    if not link then return end
    if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.InsertLink) == "function" then return ChatFrameUtil.InsertLink(link) end
    if type(ChatEdit_InsertLink) == "function" then return ChatEdit_InsertLink(link) end
end
function ns.OnLink(fn)
    if not hooksecurefunc then return end
    local lastLink, lastAt
    local function Take(link)
        if ns.IsSecret(link) or type(link) ~= "string" then return end
        local now = GetTime()
        if link == lastLink and now == lastAt then return end
        lastLink, lastAt = link, now
        fn(link)
    end
    if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.InsertLink) == "function" then
        hooksecurefunc(ChatFrameUtil, "InsertLink", Take)
    end
    if type(ChatEdit_InsertLink) == "function" then hooksecurefunc("ChatEdit_InsertLink", Take) end
end

-- Chat-Zeilen über ein gemeinsames Budget: bis zu 3 auf einmal, danach eine je 1,5 Sek.
-- Schicken mehrere Funktionen im selben Tastendruck (Discord, Begrüßung, Werbung …),
-- blockt das Spiel sonst („Chat message limits exceeded“). Wer warten muss, behält
-- seine Zeile und versucht es beim nächsten Tastendruck. own = selbst getippt: geht
-- immer, zählt aber mit.
local CHAT_BURST, CHAT_REFILL = 3, 1.5
local chatTokens, chatAt = CHAT_BURST, nil
local function ChatRefill()
    local now = GetTime()
    chatTokens = math.min(CHAT_BURST, chatTokens + (now - (chatAt or now)) / CHAT_REFILL)
    chatAt = now
end
-- Zurückgehalten wird erst einmal nur bei Testern (Testfunktion „chatBudget“)
local function BudgetOn() return ns.Feature ~= nil and ns.Feature("chatBudget") end
function ns.ChatBudget()
    ChatRefill()
    if not BudgetOn() then return math.max(1, math.floor(chatTokens)) end
    return math.floor(chatTokens)
end
-- Chat-Sperre (Kampf im Schlachtfeld oder in einer Begegnung): Addons dürfen dann gar keine
-- Chatzeile schicken, auch nicht aus einem Klick. Ein Versuch löst ADDON_ACTION_BLOCKED aus,
-- pcall hilft dagegen nicht – also vorher fragen.
function ns.ChatLocked()
    local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not f then return false end
    local ok, locked = pcall(f)
    return ok and locked == true
end
function ns.SendChat(text, kind, lang, target, own)
    if ns.ChatLocked() then return false, "lockdown" end
    ChatRefill()
    if not own and chatTokens < 1 and BudgetOn() then return false, "wait" end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send then return false end
    local ok = pcall(send, text, kind, lang, target)
    if ok then chatTokens = math.max(0, chatTokens - 1) end
    return ok
end

---------------------------------------------------------------------
-- Eigene Schriften (DejaVu, siehe Media/Fonts/LICENSE-DejaVu.txt)
---------------------------------------------------------------------
do
    local F = "Interface\\AddOns\\GuildPrideForever\\Media\\Fonts\\"
    local function Make(name, file, size, r, g, b)
        local f = CreateFont(name)
        f:SetFont(F .. file, size, "")
        f:SetTextColor(r, g, b)
        f:SetShadowColor(0, 0, 0, 0.9)
        f:SetShadowOffset(1, -1)
        f:SetJustifyH("LEFT")
        return f
    end
    -- Farben aus der Palette (UI/GuildPrideTheme.lua); ohne sie (Testgerüst) die Werte dahinter
    local function C(name, r, g, b)
        local c = ns.Palette and ns.Palette[name]
        if c then return c[1], c[2], c[3] end
        return r, g, b
    end
    local GOLD, MUTED = { C("goldLight", 0.89, 0.79, 0.55) }, { C("muted", 0.57, 0.59, 0.62) }
    --        Name                 Datei           Größe  Farbe
    Make("GPFont_Huge",        "Heading.ttf",   20, unpack(GOLD))
    Make("GPFont_Large",       "Heading.ttf",   15, unpack(GOLD))
    Make("GPFont_Normal",      "Heading.ttf",   12, unpack(GOLD))
    Make("GPFont_Button",      "Heading.ttf",   12, unpack(GOLD))
    Make("GPFont_ButtonOff",   "Heading.ttf",   12, 0.45, 0.46, 0.48)
    Make("GPFont_ButtonActive", "Heading.ttf",  12, unpack(GOLD))   -- aktiver Umschalter
    Make("GPFont_Text",        "Text.ttf",      12, 0.92, 0.90, 0.88)
    Make("GPFont_TextBold",    "TextBold.ttf",  12, unpack(GOLD))
    Make("GPFont_TextSmall",   "Text.ttf",      11, 0.92, 0.90, 0.88)
    Make("GPFont_Muted",       "Text.ttf",      12, unpack(MUTED))
    Make("GPFont_MutedSmall",  "Text.ttf",      10, unpack(MUTED))
    Make("GPFont_Red",         "Text.ttf",      11, C("badText", 0.89, 0.64, 0.62))
    Make("GPFont_Chat",        "Text.ttf",      12, 0.92, 0.90, 0.88)   -- Größe einstellbar
    ns.FONT_TEXT = F .. "Text.ttf"
end

-- Retail (mit Mythisch+)? WoW Forever hat Interface 16001 und kein M+.
ns.IS_RETAIL = (select(4, GetBuildInfo()) or 0) >= 100000 and C_MythicPlus ~= nil
-- Classic-Clients (Era 115xx, Anniversary, Wrath, Cata, MoP) haben keine Communities.
-- WoW Forever (160xx) schon, obwohl die Interface-Nummer auch unter 100000 liegt.
local toc = select(4, GetBuildInfo()) or 0
ns.IS_CLASSIC = toc < 100000 and not (toc >= 16000 and toc < 20000)
ns.HAS_COMMUNITIES = not ns.IS_CLASSIC
-- Kennung der Spielversion für die serverweite Gruppensuche: jede Version hat
-- einen eigenen Kanal und nimmt nur Nachrichten mit der eigenen Kennung an.
-- R = Retail (über alle Erweiterungen), F = Forever, C1 … C5 = Classic Era bis MoP
if ns.IS_RETAIL then ns.CLIENT_TAG = "R"
elseif toc >= 16000 and toc < 20000 then ns.CLIENT_TAG = "F"
else ns.CLIENT_TAG = "C" .. math.floor(toc / 10000) end
ns.IS_FOREVER = ns.CLIENT_TAG == "F"
-- Serverweite Gruppensuche: in WoW Forever per Addon-Nachricht im offenen Kanal.
-- Classic sperrt Addon-Nachrichten in Chatkanälen (seit 1.13.3): dort geht der
-- eigene Eintrag als normale Chatnachricht in den Kanal (erlaubt Blizzard nur
-- direkt bei einem Klick), Antworten auf Abfragen kommen per Flüstern.
-- Nicht in Retail: Blizzard trennt Kanäle und Flüstern nach Fraktion, und dafür
-- gibt es dort den Gruppenfinder.
ns.HAS_PUBLIC_LFG = JoinTemporaryChannel ~= nil and not ns.IS_RETAIL
ns.PUBLIC_VIA_CHAT = ns.IS_CLASSIC
-- Serverweite Gruppensuche eingeschaltet und in dieser Spielversion möglich?
function ns.PublicLFGOn()
    return ns.HAS_PUBLIC_LFG and GuildPrideDB and GuildPrideDB.publicLFG and true or false
end
-- Offener Kanal für Daten (Zettel, Handwerksanfragen, Schiffs-Zähler): in WoW Forever immer, unabhängig von der
-- Gruppensuche – der Schalter betrifft nur Gruppensuche und Layer-Wechsel. (Auktionshaus hat einen
-- eigenen Kanal und teilt ebenfalls immer.)
function ns.PublicDataOn()
    return ns.HAS_PUBLIC_LFG and ns.IS_FOREVER and not ns.PUBLIC_VIA_CHAT and true or false
end
local function PublicChannelWanted() return ns.PublicLFGOn() or ns.PublicDataOn() end
ns.PublicChannelWanted = PublicChannelWanted
-- Classic-Clients haben außerdem nicht alle Events:
-- unbekannte Events werfen beim Registrieren einen Fehler, daher abgesichert.
function ns.RegisterEvents(frame, ...)
    PerfFrame(frame, (Where(3):gsub(":%d+$", "")))   -- 1 Where · 2 RegisterEvents · 3 die Datei
    for i = 1, select("#", ...) do pcall(frame.RegisterEvent, frame, (select(i, ...))) end
end

-- Beginn der laufenden Woche (Blizzard-Wochenreset, sonst die letzten 7 Tage)
function ns.WeekStart()
    local now = GetServerTime()
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
    if left and not (issecretvalue and issecretvalue(left)) then return now + left - 7 * 86400 end
    return now - 7 * 86400
end
-- Item-Daten: in WoW Forever gibt es nur noch C_Item.GetItemInfo, das globale GetItemInfo ist weg
-- Echte Versionsnummer („2.53.0“, auch „2.53.0-beta1“)? Der Text landet im Chat und in Fenstern,
-- darf also keine Farb- oder Link-Codes enthalten
function ns.ValidVersion(v)
    if type(v) ~= "string" or #v > 20 then return false end
    return (v:match("^%d+%.%d+[%.%d]*$") or v:match("^%d+%.%d+[%.%d]*%-beta%d+$")) ~= nil
end

function ns.ItemInfo(item)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if f and item then return f(item) end
end
local PREFIX = "GuildPride"          -- max. 16 Zeichen
local MILESTONES = { [10]=true, [20]=true, [30]=true, [40]=true, [50]=true,
                     [60]=true, [70]=true, [80]=true, [90]=true }

-- Eigenes Logo: Interface\AddOns\GuildPrideForever\logo.tga (64x64, 32-bit TGA)
-- Fallback, solange du noch kein Logo hast:
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Tournaments_banner_Human"

local defaults = { sound = true, popup = true,
                   replaceGuildFrame = true, memberAlerts = true, helpAlerts = true,
                   minimap = true, chatFont = 12, scale = 1, alpha = 1, welcome = false,
                   publicLFG = true, publicAlerts = false, lfgPublic = false, lfgScope = "all",
                   mapShow = true, groupAlts = true,
                   guildTab = true, wishTooltip = true,
                   remindMin = 15,
                   ahTab = true, ahTooltip = true, ahShare = true, ahReadAuctionator = true,
                   ahTooltipWithAuctionator = true, ahTipSenders = true, ahTipTrend = true, ahTipHistory = true,
                   ahTipVendor = true, ahTipCraft = true, ahSellHint = true, ahMailSummary = true, transitUI = true,
                   flightTimes = true, flightUI = true, showItemID = false, tipDetails = false, bagMarks = false,
                   plateColors = true, plateColorBar = false, welcomePack = true,
                   raidReady = true, readyWindow = true,
                   easyRead = false, colorSafe = false,
                   buffFood = false, buffFoodGroupOnly = false, buffFoodReady = true, restReminder = false,
                   restBag = true, restFire = true, buffCompact = false, buffWarnMin = 2, buffSnoozeMin = 30,
                   dungeonMapAuto = true, dungeonLivePos = true, levelInfo = true, levelBar = true, profBar = false, gatherBar = false, repTrack = true, supplyWarn = true, bagWarn = true,
                   dayPlanner = true, dungeonCheck = true, questTip = true, nextLevel = true, travelTime = true,
                   weeklyGoals = true, roleCheck = true, roleCheckAuto = true, guildDashboard = true,
                   craftAskServer = false, craftAskServerAlways = false,
                   upgradeFinder = true, ahPriceHints = true, perfWarn = true,
                   autoRepair = false, autoRepairGuild = false,
                   craftReqAuto = true, craftReqUpgrades = true, craftReqReceive = true, craftReqSound = true, craftReqTellDecline = true,
                   sellJunk = false, playBreak = false, nameAlert = false, itemFind = false, quietHours = false, quietFrom = 22, quietTo = 7, quickReply = false, levelShot = false, lockInfo = true, bagSort = false, bindConfirm = false, fastLoot = false, acceptSummon = false, acceptRes = false, cameraFar = false, chatTime = false, chatColors = false, levelTime = false, taxiSkip = false, nodeGlow = false, autoQuest = false, acceptInvites = false, declineDuels = false, duelAllowKnown = true,
                   hearthInfo = true, resetInfo = true, missedOnLogin = true, mentorInfo = true, matGoals = false, chatLinks = true, chatLog = true, chatLogKeep = true, chatLogWhisper = false, mapNotes = true, mapNotesPublic = true, mapNotesMinimap = true, craftCard = true, craftHints = true, craftTooltip = true, craftBank = true, craftNPCMap = true, craftTips = true, craftTrade = true, craftNodes = true, craftFish = true, craftSell = true,
                   whisperEnabled = true, whisperWindow = true, whisperCombat = true, whisperKnownOnly = false, whisperOutgoing = true, christmasGreet = true, christmasSnow = true, christmasIcons = true, christmasNews = true }
ns.DEFAULTS = defaults   -- für /gp export und /gp import
-- Bis 2.57: Fänge und Sammelpunkte lagen unter dem Namen ihres Schalters. Der erste Fang machte aus
-- „aus“ wieder eine Tabelle (= an), Stufenwahl und Update löschten die Daten. Daten ziehen um.
local MOVED = { craftFish = "craftFishStats", craftNodes = "craftNodeList" }
function ns.MigrateSwitchData(db)
    if type(db) ~= "table" then return end
    for switch, data in pairs(MOVED) do
        if type(db[switch]) == "table" then
            if type(db[data]) ~= "table" then db[data] = db[switch] end
            db[switch] = true
        end
    end
end

-- Weitere Meilensteine neben LEVEL (Wert ist Text bzw. ID)
local EXTRA_KINDS = { ACH = true, BOSS = true, MPLUS = true, MOUNT = true }
ns.EXTRA_KINDS = EXTRA_KINDS
local guildMembers = {}   -- ["Name-Realm"] = true

-- Modul-Nachrichten: ns.On("KIND", function(payload, sender) ... end)
ns.Handlers = {}
function ns.On(kind, fn)
    ns.Handlers[kind] = ns.Handlers[kind] or {}
    table.insert(ns.Handlers[kind], fn)
end
ns.SEP = "\031"

-- Tastendruck als Spieleraktion (Forever lässt Gildenchat nur aus einer Aktion zu):
-- Ein unsichtbares Fenster bekommt jeden Tastendruck mit und reicht ihn weiter.
-- WICHTIG: Weiterreichen und Tastatur werden nur einmal beim Laden eingestellt –
-- später gesetzt greift das Weiterreichen im Spiel nicht, dann schluckt das
-- Fenster ALLE Tasten. Im Kampf wird das Fenster nur versteckt (Kampfbeginn
-- kommt vor der Kampfsperre) und danach wieder gezeigt.
-- Rückgabe: Sync (nichts mehr zu tun, für ältere Aufrufer), das Fenster.
function ns.KeyAction(hasWork, onKey)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPropagateKeyboardInput(true)
    f:EnableKeyboard(true)
    f:SetScript("OnKeyDown", function()
        if not InCombatLockdown() and hasWork() then onKey() end
    end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then f:Hide() else f:Show() end
    end)
    f:Show()
    local function Sync() end
    f.IsListening = function() return f:IsShown() end   -- für Tests
    return Sync, f
end
-- WoW Forever: Vor- plus Nachname ist regionsweit eindeutig, ein Realm gehört
-- nicht dazu. Das Spiel liefert den Nachnamen teils dort, wo sonst der Realm
-- steht („Reon-Strobek“). Einheitliche Form hier: „Reon Strobek“.
local function ForeverName(name)
    local first, rest = name:match("^([^%-]+)%-(.+)$")
    if not first then return name end
    if first:find(" ", 1, true) or rest == GetNormalizedRealmName() or rest == GetRealmName() then return first end
    local surname = rest:match("^[^%-]+")
    return surname and (first .. " " .. surname) or first
end

local function Normalize(name)
    if not name then return nil end
    if ns.IS_FOREVER then return ForeverName(name) end
    if not name:find("-") then
        name = name .. "-" .. (GetNormalizedRealmName() or "")
    end
    return name
end
ns.Normalize = Normalize

-- Gruppensuche (GuildPrideHelp.lua): Passt eine Gruppe aus dem Dungeonbrowser zur Dungeon-Auswahl?
-- acts = Dungeonnamen der Gruppe, filter = { [Name] = true } oder nil (= alle Dungeons)
function ns.BrowserDungeonMatch(acts, filter)
    if not filter then return true end
    for _, n in ipairs(acts or {}) do if filter[n] then return true end end
    return false
end

-- Volk, Klasse, Stufe und Fraktion des Charakters (Tagesplaner, Stufen-Vorschau, Filter)
function ns.CharInfo()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local _, race, class
    if UnitRace then _, race = UnitRace("player") end
    if UnitClass then _, class = UnitClass("player") end
    return {
        faction = faction == "Alliance" and "A" or (faction == "Horde" and "H" or nil),
        race = type(race) == "string" and race or nil,
        class = type(class) == "string" and class:upper() or nil,
        level = tonumber(UnitLevel and UnitLevel("player")) or 1,
    }
end

function ns.Me()
    if ns.IS_FOREVER and UnitFullName then
        local name, surname = UnitFullName("player")
        if name then return Normalize((surname and surname ~= "") and (name .. "-" .. surname) or name) end
    end
    return Normalize(UnitName("player"))
end

-- Gildeninfo und Nachricht des Tages sind in manchen Zuständen für Addons
-- gesperrt: Schon das Lesen löst dann ADDON_ACTION_BLOCKED aus (kein Lua-Fehler,
-- pcall hilft nicht). Darum vorher prüfen und den letzten Stand weiterzeigen.
local RESTRICTIONS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map" }
function ns.GuildTextLocked()
    if InCombatLockdown() then return true end
    local R, T = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
    if not (R and R.IsAddOnRestrictionActive and T) then return false end
    for _, key in ipairs(RESTRICTIONS) do
        if T[key] and R.IsAddOnRestrictionActive(T[key]) then return true end
    end
    return false
end

local lastMotd = ""
function ns.GuildMOTD()
    if not GetGuildRosterMOTD or ns.GuildTextLocked() then return lastMotd end
    local text = GetGuildRosterMOTD()
    if issecretvalue and issecretvalue(text) then return lastMotd end
    lastMotd = text or ""
    return lastMotd
end

-- Blizzard-Befehl für sichere Makros (/gpromote, /gremove …): bevorzugt einen
-- Namen ohne Umlaute – im deutschen Client lief /gbefördern im Makro ins Leere,
-- /gentfernen dagegen schon. Sonst der englische Name.
function ns.SlashCmd(key, english)
    for i = 1, 9 do
        local cmd = _G["SLASH_" .. key .. i]
        if type(cmd) == "string" and not cmd:find("[\128-\255]") then return cmd end
    end
    return english
end
function ns.IsOfficer()
    return CanEditMOTD and CanEditMOTD()
end

-- Die letzten Meldungen merken: ein Klick auf [GuildPride] im Chat öffnet
-- genau diese Zeile zum Kopieren (siehe GuildPrideCopy.lua). Blizzards
-- "addon:"-Links lösen dabei nur ein Ereignis aus, nichts Geschütztes.
local printLog, printId, PRINT_KEEP = {}, 0, 200
ns.printLog = printLog
local function Print(msg)
    printId = printId + 1
    printLog[printId] = msg
    printLog[printId - PRINT_KEEP] = nil
    print(("|cffff7d0a|Haddon:GuildPride:copy:%d|h[GuildPride]|h|r "):format(printId) .. msg)
end

local function IconString(size)
    local path = "Interface\\AddOns\\GuildPrideForever\\Media\\logo_small"
    return ("|T%s:%d|t"):format(path, size or 14)
end

-- Fremde Eingaben entschärfen: Steuerzeichen und "|" (Farb-, Link- und
-- Bildcodes) entfernen, Länge begrenzen
local function Clean(s, max) return (tostring(s or ""):gsub("[%c|]", "")):sub(1, max) end
ns.Clean = Clean
-- Zahl aus einer fremden Nachricht: nil bei Unsinn, sonst ganzzahlig auf [lo, hi]
function ns.Num(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v then return nil end
    return math.min(math.max(math.floor(v), lo), hi)
end
-- Zeit- und Versionsstempel aus fremden Nachrichten nicht weit in die Zukunft
-- lassen: ein manipulierter Riesenwert würde sonst alle späteren echten
-- Änderungen für immer überstimmen
function ns.Stamp(v) return ns.Num(v, 0, GetServerTime() + 300) or 0 end

---------------------------------------------------------------------
-- Gildenliste
---------------------------------------------------------------------
local rosterAt = 0
local function ReadMember(i)
    local name, rank, rankIndex, level, _, _, _, _, online = GetGuildRosterInfo(i)
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return nil end
    if ns.IsSecret(level) then level = nil end   -- wird später verglichen
    return name, rank, rankIndex, level, online
end
local function RefreshRoster()
    rosterAt = GetTime()
    wipe(guildMembers)
    if not IsInGuild() then return end
    for i = 1, GetNumGuildMembers() do
        local name, _, rankIndex = ReadMember(i)
        -- Wert = Rang + 1 (immer wahr), für die Empfangsstatistik je Rang
        if name then guildMembers[Normalize(name)] = (rankIndex or 0) + 1 end
    end
end

-- Änderungen der Gildenliste: einmal lesen, höchstens jede Sekunde, und allen dieselbe Liste geben:
-- ns.OnRoster(function(list) … end), list = { { name, full, rank, rankIndex, level, online } }.
-- Die Einträge werden wiederverwendet: nicht behalten, sondern kopieren.
local rosterHooks, rosterList, rosterPool = {}, {}, {}
local rosterRun, rosterWait = -10, false
function ns.OnRoster(fn) rosterHooks[#rosterHooks + 1] = fn end
function ns.RosterList() return rosterList end
local function RunRoster()
    rosterRun, rosterAt = GetTime(), GetTime()
    wipe(guildMembers)
    wipe(rosterList)
    if IsInGuild() then
        for i = 1, GetNumGuildMembers() do
            local name, rank, rankIndex, level, online = ReadMember(i)
            if name then
                local n = #rosterList + 1
                local m = rosterPool[n] or {}
                rosterPool[n], rosterList[n] = m, m
                m.name, m.full, m.rank, m.rankIndex, m.level, m.online = name, Normalize(name), rank, rankIndex, level, online
                guildMembers[m.full] = (rankIndex or 0) + 1
            end
        end
    end
    for _, fn in ipairs(rosterHooks) do ns.Try(fn, rosterList) end
    if ns.RefreshUI then ns.RefreshUI() end
end
local function RosterChanged()
    if rosterWait then return end
    local wait = rosterRun + 1 - GetTime()
    if wait <= 0 then return RunRoster() end
    rosterWait = true
    C_Timer.After(wait, function() rosterWait = false; RunRoster() end)
end

-- Gehört der Name zur Gilde? Bei Unbekannten die Liste neu lesen (höchstens
-- alle 5 s, damit fremde Absender das nicht in einer Schleife auslösen)
local function IsMember(name)
    if guildMembers[name] then return true end
    if GetTime() - rosterAt > 5 then RefreshRoster() end
    return guildMembers[name] ~= nil
end
function ns.IsGuildMember(name) return name ~= nil and IsMember(Normalize(name)) end
---------------------------------------------------------------------
-- Vertrauen bei Addon-Nachrichten
-- Ein manipuliertes Addon kann beliebige Nachrichten schicken. Die Regeln:
-- * Offiziere = Ränge, die die Gildennachricht ändern dürfen (sonst Rang 0 und 1).
-- * Weitergeleitete Nachrichten (FWD) sind nie "direkt vom Urheber": wer
--   weiterleitet, könnte den Absender erfunden haben. ns.Forwarded ist dann
--   der Name des Weiterleiters.
-- * Daten über andere (Abgleich) von Nicht-Offizieren zählen erst, wenn zwei
--   verschiedene Mitglieder genau dasselbe melden (ns.Confirmed).
---------------------------------------------------------------------
ns.OFFICER_MAX_RANK = 1
ns.Forwarded = nil
-- Kommt die Nachricht wirklich direkt von "name"?
function ns.IsDirect(sender, name) return not ns.Forwarded and sender == name end

local confirms, confirmCount = {}, 0
function ns.Confirmed(key, sender)
    local who = ns.Forwarded or sender
    local set = confirms[key]
    if not set then
        if confirmCount >= 20000 then wipe(confirms); confirmCount = 0 end
        set = {}
        confirms[key] = set
        confirmCount = confirmCount + 1
    end
    set[who] = true
    local n = 0
    for _ in pairs(set) do n = n + 1; if n >= 2 then return true end end
    return false
end

-- Prüfwert einer Liste mit Versionen: gleicher Wert = gleicher Stand, es muss nichts geschickt werden
function ns.SyncHash(db)
    local n, sum = 0, 0
    for _, e in pairs(db) do n = n + 1; sum = (sum + (tonumber(e.ver) or 0)) % 1000000007 end
    return n .. "." .. sum
end
-- Antworten bündeln: viele Anfragen kurz hintereinander -> eine Antwort an alle, höchstens eine je
-- Minute. Wer später fragt, bekommt sie danach; niemand geht leer aus.
local answerAt, answerPlanned = {}, {}
local ANSWER_GAP = 60
function ns.AnswerSoon(key, fn)
    if answerPlanned[key] then return false end
    answerPlanned[key] = true
    local wait = math.max(2 + math.random() * 8, ANSWER_GAP - (GetTime() - (answerAt[key] or -ANSWER_GAP)))
    C_Timer.After(wait, function()
        answerPlanned[key] = nil
        answerAt[key] = GetTime()
        fn()
    end)
    return true
end
-- Gelöschte Einträge (mit „ver“ als Zeit) nach 60 Tagen ganz vergessen
function ns.PruneDeleted(db)
    local n, cutoff = 0, GetServerTime() - 60 * 86400
    for id, e in pairs(db) do
        if type(e) == "table" and e.deleted and (tonumber(e.ver) or 0) < cutoff then db[id] = nil; n = n + 1 end
    end
    return n
end
-- Ein gemeinsamer Takt (1 s) für alles, was selten etwas tut: ns.Every(30, fn)
local jobs, beat = {}, 0
function ns.Every(seconds, fn)
    jobs[#jobs + 1] = { every = math.max(1, math.floor(seconds)), fn = fn }
end
function ns.Beat()
    beat = beat + 1
    for _, j in ipairs(jobs) do
        if beat % j.every == 0 then
            local ok, err = pcall(j.fn)
            if not ok then geterrorhandler()(err) end
        end
    end
end
C_Timer.NewTicker(1, function() ns.Beat() end)
-- Befehle: ns.Command({ "loot", "beute" }, fn) – fn bekommt den Rest hinter dem Befehl
local commands = {}
-- Ein Befehl kann ns.UNKNOWN zurückgeben: dann verhält sich /gp, als gäbe es ihn nicht
ns.UNKNOWN = {}
function ns.Command(names, fn)
    for _, n in ipairs(names) do commands[n] = fn end
end
function ns.RunCommand(arg)
    local cmd, rest = strtrim(arg or ""):match("^(%S*)%s*(.*)$")
    local fn = commands[cmd:lower()]
    if not fn then return false end
    return fn(rest) ~= ns.UNKNOWN
end

-- Rangnummer eines Gildenmitglieds (0 = Gildenleitung), nil wenn unbekannt
function ns.RankIndexOf(name)
    if not name or not IsMember(Normalize(name)) then return nil end
    return guildMembers[Normalize(name)] - 1
end
-- Welche Ränge sind "Offiziere"? Wer die Gildennachricht ändern darf (Rangrecht 9,
-- "Set MOTD") – dasselbe Recht, das GuildPride für die Verwaltung verlangt.
-- Liefert das Spiel die Rechte nicht (gesperrt oder fehlt), gelten Rang 0 und 1.
local officerRanks, officerRanksAt = nil, 0
local function OfficerRanks()
    if officerRanks and GetTime() - officerRanksAt < 60 then return officerRanks end
    officerRanksAt = GetTime()
    local get = C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags
    local num = GuildControlGetNumRanks and GuildControlGetNumRanks() or 0
    if not get or num == 0 then officerRanks = nil return nil end
    local set = { [0] = true }   -- Gildenleitung immer
    for r = 1, num - 1 do
        local ok, flags = pcall(get, r + 1)
        if not ok or type(flags) ~= "table" then officerRanks = nil return nil end
        if flags[9] == true then set[r] = true end
    end
    officerRanks = set
    return set
end
function ns.IsOfficerRank(r)
    if r == nil then return false end
    local set = OfficerRanks()
    if set then return set[r] == true end
    return r <= ns.OFFICER_MAX_RANK
end
-- Offizier oder Gildenleitung? Weitergeleitet zählt nie als Offizier.
function ns.IsOfficerName(name)
    if ns.Forwarded then return false end
    return ns.IsOfficerRank(ns.RankIndexOf(name))
end

ns.IconString = IconString
ns.Print = Print

-- Realm-Name für gespeicherte Daten. Seit Blizzards Hotfix vom 20.11.2026 liefert Forever
-- oft keinen Realm-Namen mehr (""). Dann gilt der zuletzt gesehene (GuildPrideDB.realmName/
-- realmNorm), sonst der eine Realm, unter dem schon Daten liegen – damit neue Daten nicht
-- unter einem leeren Schlüssel landen und die alten (Meilensteine, Events, Preise …) fehlen.
-- normalized = true: ohne Leerzeichen und Bindestriche („CAMWOWEU4Realm7PvE“)
local function NormRealm(r) return (r:gsub("[%s%-]", "")) end
function ns.RealmName(normalized)
    local db = type(GuildPrideDB) == "table" and GuildPrideDB or nil
    local name = GetRealmName and GetRealmName()
    local norm = GetNormalizedRealmName and GetNormalizedRealmName()
    if type(name) ~= "string" or name == "" then name = nil end
    if type(norm) ~= "string" or norm == "" then norm = name and NormRealm(name) or nil end
    if db then
        if name then db.realmName = name end
        if norm then db.realmNorm = norm end
        name = name or db.realmName
        norm = norm or db.realmNorm
        if not norm then
            -- noch nie gemerkt: den einzigen Realm aus den gespeicherten Gildendaten nehmen
            local found
            for id in pairs(type(db.guilds) == "table" and db.guilds or {}) do
                local r = type(id) == "string" and id:match("@(.+)$")
                if r then
                    if found and found ~= r then found = false break end
                    found = r
                end
            end
            if found then norm = found; db.realmNorm = found end
        end
        if not name and type(db.transit) == "table" then
            for r in pairs(db.transit) do
                if r ~= "?" and r ~= "" and (not norm or NormRealm(r) == norm) then name = r; db.realmName = r break end
            end
        end
    end
    if normalized then return norm end
    return name
end

-- Gespeicherte Daten zusammenführen (src in dst, src ist der neuere Stand): Tabellen werden
-- rekursiv zusammengelegt, sonst gilt der Wert aus src; Listen bekommen nur Einträge dazu,
-- die es noch nicht gibt.
local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if type(v) ~= "table" and b[k] ~= v then return false end end
    for k, v in pairs(b) do if type(v) ~= "table" and a[k] ~= v then return false end end
    return true
end
function ns.MergeSaved(dst, src)
    if #src > 0 or #dst > 0 then
        for _, v in ipairs(src) do
            local dup = false
            for _, w in ipairs(dst) do if Same(v, w) then dup = true break end end
            if not dup then dst[#dst + 1] = v end
        end
        return dst
    end
    for k, v in pairs(src) do
        if type(dst[k]) == "table" and type(v) == "table" then ns.MergeSaved(dst[k], v)
        else dst[k] = v end
    end
    return dst
end

-- Kennung der aktuellen Gilde ("Gilde@Realm"), nil ohne Gilde
function ns.GuildId()
    local guild, _, _, realm = GetGuildInfo("player")
    if not guild then return nil end
    if type(realm) ~= "string" or realm == "" then realm = ns.RealmName(true) or "" end
    local id = guild .. "@" .. realm
    -- Was seit dem Hotfix unter „Gilde@“ (ohne Realm) gespeichert wurde, zurückholen
    local all = type(GuildPrideDB) == "table" and GuildPrideDB.guilds
    local orphan = realm ~= "" and type(all) == "table" and all[guild .. "@"]
    if type(orphan) == "table" then
        all[id] = ns.MergeSaved(type(all[id]) == "table" and all[id] or {}, orphan)
        all[guild .. "@"] = nil
        -- Verlauf: doppelte Meilensteine (auch neu abgeglichene) zusammenlegen und ordnen
        if type(all[id].log) == "table" and ns.CleanLog then ns.CleanLog(all[id].log) end
    end
    return id
end

-- Gespeicherte Daten einer Gilde (Verlauf, Events, Umfragen, Chat …) liegen je
-- Gilde getrennt in GuildPrideDB.guilds["Gilde@Realm"][feld]: ein Account kann
-- Charaktere in mehreren Gilden haben. Ohne Gilde: leere Wegwerf-Tabelle.
function ns.GuildTable(field)
    local id = ns.GuildId()
    if not id or not GuildPrideDB then return {} end
    GuildPrideDB.guilds = GuildPrideDB.guilds or {}
    local g = GuildPrideDB.guilds[id] or {}
    GuildPrideDB.guilds[id] = g
    g[field] = g[field] or {}
    return g[field]
end

-- Meilensteine über den abgesicherten Kanal (ohne Kanal-Schlüssel über die
-- Gilde). Der eigene kommt sofort in den Verlauf: ob der Kanal die eigene
-- Nachricht zurückliefert, ist nicht sicher; ein Echo wird ohnehin aussortiert.
local ShowMilestone
local function Broadcast(kind, value)
    if not IsInGuild() or not ns.Queue then return end
    ns.Queue(kind, "@CHANNEL", value)
    if ShowMilestone then ShowMilestone(ns.Me(), kind, value) end
    -- Wichtige Meilensteine zusätzlich nach Discord (Erfolge/Reittiere wären zu viele).
    -- Bosse nicht: Bei einem Erstkill schickte sonst jeder im Raid eine eigene
    -- Zeile; die Bosse stehen in der Raid-Zusammenfassung.
    -- Nur Offiziere: GameBot nimmt Meilensteine nur von ihnen an.
    if ns.Discord and ns.DescribeMilestone and (kind == "LEVEL" or kind == "MPLUS")
        and ns.IsOfficerName(ns.Me()) then
        ns.Discord.Post(((ns.IS_GERMAN and "Meilenstein" or "Milestone") .. ": %s %s"):format(Ambiguate(ns.Me(), "guild"), ns.DescribeMilestone(kind, value)))
    end
end

local function DescribeMilestone(kind, value)
    if kind == "LEVEL" then
        return (L["hat Level %s erreicht!"]):format(value)
    elseif kind == "ACH" then
        local id = tonumber(value)
        local name = id and GetAchievementInfo and select(2, GetAchievementInfo(id))
        return (L["hat den Erfolg „%s“ errungen!"]):format(name or tostring(value))
    elseif kind == "BOSS" then
        -- Wert: "Schwierigkeit,Bossname"
        local diff, boss = tostring(value):match("^(%d+),(.+)$")
        local dname = diff and GetDifficultyInfo and GetDifficultyInfo(tonumber(diff))
        return (L["hat %s besiegt!"]):format((boss or tostring(value)) .. (dname and (" (" .. dname .. ")") or ""))
    elseif kind == "MPLUS" then
        return (L["hat einen +%s-Schlüssel geschafft!"]):format(value)
    elseif kind == "MOUNT" then
        local id = tonumber(value)
        local name = id and C_MountJournal and C_MountJournal.GetMountInfoByID and C_MountJournal.GetMountInfoByID(id)
        return (L["hat ein neues Reittier: %s!"]):format(name or tostring(value))
    end
    return (L["hat einen Meilenstein erreicht (%s %s)"]):format(kind, value)
end
ns.DescribeMilestone = DescribeMilestone

-- Meilenstein-Wert aus einer fremden Nachricht prüfen (nil = unbrauchbar):
-- BOSS ist Text ("Schwierigkeit,Bossname"), alle anderen sind Zahlen
local function SafeMilestoneValue(kind, value)
    if kind == "BOSS" then
        local v = Clean(value, 80)
        return v ~= "" and v or nil
    end
    return ns.Num(value, 1, 99999999)
end

---------------------------------------------------------------------
-- Verlauf (Meilensteine, Beitritte, Austritte)
-- Jeder Eintrag hat einen Schlüssel (Art + Name + Wert). So kommt er nur einmal
-- in den Verlauf, egal ob er live, über die Gildenliste oder über den Abgleich
-- mit anderen Spielern ankommt.
---------------------------------------------------------------------
local LOG_MAX = 500   -- bis 2.32.0: 100
local DAY = 86400

function ns.LogText(e)
    if e.kind == "LEVEL" or EXTRA_KINDS[e.kind] then return DescribeMilestone(e.kind, e.value) end
    if e.kind == "JOIN" then return L["ist der Gilde beigetreten"] end
    if e.kind == "LEAVE" then return L["hat die Gilde verlassen"] end
    if e.kind == "KICK" then return L["wurde aus der Gilde entfernt."] end
    -- Wochenziel erreicht (Guild/GuildPrideGoals.lua): who = Titel, value = „Ehrentitel: Name“; nur lokal
    if e.kind == "WGOAL" then
        return type(e.value) == "string" and (L["Wochenziel geschafft – %s"]):format(e.value) or L["Wochenziel geschafft!"]
    end
    return e.text or ""
end

local function LogKey(e)
    -- Beitritt/Austritt: ein Eintrag pro Tag und Person
    local v = (e.kind == "LEVEL" or EXTRA_KINDS[e.kind]) and e.value or math.floor((e.t or 0) / DAY)
    return (e.kind or "?") .. ":" .. tostring(e.who) .. ":" .. tostring(v)
end

local function Log() return ns.GuildTable("log") end
ns.GuildLog = Log

-- Meilensteine filtern (Leiste über der Liste): cat = "all" | "level" | "ach" | "boss" | "guild",
-- text = Teil des Spielernamens (leer = alle)
local MS_CATS = {
    level = { LEVEL = true }, ach = { ACH = true, MOUNT = true }, boss = { BOSS = true, MPLUS = true },
    guild = { JOIN = true, LEAVE = true, KICK = true, WGOAL = true },
}
function ns.MilestoneMatch(e, cat, text)
    local kinds = MS_CATS[cat or "all"]
    if kinds and not kinds[e.kind] then return false end
    if text and text ~= "" then
        return type(e.who) == "string" and e.who:lower():find(text:lower(), 1, true) ~= nil
    end
    return true
end

-- Verlauf aufräumen: je Meilenstein ein Eintrag (der früheste Zeitpunkt), neueste zuerst
function ns.CleanLog(log)
    local first = {}
    for _, e in ipairs(log) do
        local key = LogKey(e)
        if not first[key] or (e.t or 0) < (first[key].t or 0) then first[key] = e end
    end
    local out = {}
    for _, e in ipairs(log) do if first[LogKey(e)] == e then out[#out + 1] = e end end
    table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
    for i = 1, math.max(#log, #out) do log[i] = i <= LOG_MAX and out[i] or nil end
    return log
end

-- Neuen Eintrag aufnehmen; true, wenn er neu war
function ns.AddLog(kind, who, value, t)
    local e = { kind = kind, who = who, value = value, t = t or GetServerTime() }
    local key = LogKey(e)
    for _, old in ipairs(Log()) do
        if LogKey(old) == key then
            -- Schon bekannt: den früheren (genaueren) Zeitpunkt behalten
            if e.t < (old.t or e.t) then
                old.t = e.t
                table.sort(Log(), function(a, b) return (a.t or 0) > (b.t or 0) end)
                if ns.RefreshUI then ns.RefreshUI() end
            end
            return false
        end
    end
    table.insert(Log(), e)
    table.sort(Log(), function(a, b) return (a.t or 0) > (b.t or 0) end)
    while #Log() > LOG_MAX do table.remove(Log()) end
    if ns.RefreshUI then ns.RefreshUI() end
    return true
end

-- Meilenstein anzeigen (Popup + Chat), aber nur beim ersten Mal
function ShowMilestone(sender, kind, value, silent)
    local who = Ambiguate(sender, "guild")
    if not ns.AddLog(kind, who, tonumber(value) or value) or silent then return end
    local text = DescribeMilestone(kind, value)
    local line = ("%s |cff00ff00%s|r %s"):format(IconString(20), who, text)
    if ns.PlayMilestoneSound then ns.PlayMilestoneSound() end
    if GuildPrideDB.popup and not ns.InQuiet() then
        if ns.ShowMilestonePopup then
            ns.ShowMilestonePopup(who, text, kind, value)
        else
            RaidNotice_AddMessage(RaidWarningFrame, line, ChatTypeInfo["GUILD"])
        end
    end
    Print(line)
end

-- Level-Aufstiege aus der Gildenliste erkennen – funktioniert auch für
-- Mitglieder ohne GuildPride. Aufstiege, die während man offline war passiert
-- sind, kommen nach dem Login nur still in den Verlauf (kein Popup-Schwall).
local rosterSeen = false
ns.OnRoster(function(list)
    if not IsInGuild() or not ns.GuildId() or #list == 0 then return end
    local known = ns.GuildTable("levels")
    local silent = not rosterSeen
    local inGuild = {}
    for _, m in ipairs(list) do
        local full, level = m.full, m.level
        inGuild[full] = true
        if level and level > 0 then
            local before = known[full]
            if before and level > before then
                for lv = before + 1, level do
                    if MILESTONES[lv] then ShowMilestone(full, "LEVEL", lv, silent) end
                end
            end
            known[full] = level
        end
    end
    -- Ausgetretene Mitglieder vergessen, sonst wächst die Liste für immer
    if next(inGuild) then
        for full in pairs(known) do
            if not inGuild[full] then known[full] = nil end
        end
    end
    rosterSeen = true
end)

-- Abgleich: beim Login fragt man nach Einträgen, die neuer sind als der eigene
-- neueste. Ein zufälliger anderer Spieler antwortet für alle sichtbar; wer die
-- Antwort sieht, schickt keine zweite.
local answered = {}

-- Abgleich ab 1.12.4: MHQ (Anfrage) / MHL (Eintrag), über den abgesicherten
-- Kanal. Ältere Versionen fragen mit MSQ und bekommen weiter MSL; deren MSL
-- werden aber nicht übernommen – ihr Verlauf mischt noch alle Gilden des Accounts.
-- whisper: Anfragender kann den Gildenchat nicht lesen -> Antwort per Flüstern
local function SendHistory(requester, since, whisper, kind)
    local list = {}
    for _, e in ipairs(Log()) do
        -- Wochenziele (WGOAL) rechnet jeder selbst aus, sie werden nicht abgeglichen
        if e.kind and e.kind ~= "WGOAL" and e.t and e.t > since then list[#list + 1] = e end
        if #list >= 25 then break end
    end
    local target = whisper and requester or (kind == "MHL" and "@CHANNEL" or nil)
    for i = #list, 1, -1 do
        local e = list[i]
        ns.Queue(kind, target, requester, e.t, e.who, e.kind, e.value or "")
    end
end

local function OnHistoryQuery(payload, sender, reply)
    if sender == ns.Me() then return end
    local sinceStr, listen = strsplit(ns.SEP, payload)
    local since = ns.Stamp(sinceStr)
    if listen == "0" then
        -- Antworten anderer sieht er nicht; jeder antwortet direkt, aber versetzt
        C_Timer.After(math.random() * 5, function() SendHistory(sender, since, true, reply) end)
        return
    end
    local newest = Log()[1]
    if not newest or (newest.t or 0) <= since then return end
    answered[sender] = nil
    C_Timer.After(1 + math.random() * 5, function()
        if not answered[sender] then
            answered[sender] = true
            SendHistory(sender, since, false, reply)
        end
    end)
end
ns.On("MSQ", function(payload, sender) OnHistoryQuery(payload, sender, "MSL") end)
ns.On("MHQ", function(payload, sender) OnHistoryQuery(payload, sender, "MHL") end)

ns.On("MSL", function(payload)
    local requester = strsplit(ns.SEP, payload)
    if requester then answered[requester] = true end
end)

ns.On("MHL", function(payload, sender)
    local requester, t, who, kind, value = strsplit(ns.SEP, payload)
    if requester then answered[requester] = true end
    if sender == ns.Me() then return end
    if kind ~= "LEVEL" and kind ~= "JOIN" and kind ~= "LEAVE" and kind ~= "KICK" and not EXTRA_KINDS[kind] then return end
    t, who = ns.Stamp(t), Clean(who, 60)
    if t == 0 or who == "" then return end
    if kind == "LEVEL" or EXTRA_KINDS[kind] then
        value = SafeMilestoneValue(kind, value)
        if not value then return end
    else
        value = nil   -- Beitritt/Austritt haben keinen Wert
    end
    -- Meilensteine und Beitritte nur von aktuellen Mitgliedern dieser Gilde
    if kind ~= "LEAVE" and kind ~= "KICK" and not ns.IsGuildMember(who) then return end
    ns.AddLog(kind, who, value, t)
end)

-- Ältere Einträge (ab 2.33.0): MHO fragt nach bis zu 25 Einträgen vor dem eigenen ältesten.
-- Die Antwort kommt als MHL mit „Name#o“ als Anfragendem: So zählt sie getrennt von der
-- Antwort auf MHQ, und auch ältere Versionen übernehmen die Einträge.
local function SendOlder(requester, before, whisper)
    local list = {}
    for _, e in ipairs(Log()) do
        if e.kind and e.kind ~= "WGOAL" and e.t and e.t < before then list[#list + 1] = e end
        if #list >= 25 then break end
    end
    local target = whisper and requester or "@CHANNEL"
    for _, e in ipairs(list) do
        ns.Queue("MHL", target, requester .. "#o", e.t, e.who, e.kind, e.value or "")
    end
end
ns.On("MHO", function(payload, sender)
    if sender == ns.Me() then return end
    local beforeStr, listen = strsplit(ns.SEP, payload)
    local before = ns.Stamp(beforeStr)
    local log = Log()
    local oldest = log[#log]
    if before == 0 or not oldest or (oldest.t or before) >= before then return end
    if listen == "0" then
        C_Timer.After(math.random() * 5, function() SendOlder(sender, before, true) end)
        return
    end
    local key = sender .. "#o"
    answered[key] = nil
    C_Timer.After(1 + math.random() * 5, function()
        if not answered[key] then
            answered[key] = true
            SendOlder(sender, before, false)
        end
    end)
end)

local function RequestHistory()
    local log = Log()
    local newest = log[1]
    -- Wer im Kanal ist, hört die Antworten dort, auch ohne Leserecht im Gildenchat
    local inChannel = ns.DataChannelId and ns.DataChannelId()
    local listen = (inChannel or not ns.CanListenGuild or ns.CanListenGuild()) and 1 or 0
    if not ns.Queue then return end
    ns.Queue("MHQ", "@CHANNEL", newest and newest.t or 0, listen)
    -- noch Platz: auch nach älteren Einträgen fragen
    local oldest = log[#log]
    if oldest and oldest.t and #log < LOG_MAX then ns.Queue("MHO", "@CHANNEL", oldest.t, listen) end
end
ns.RequestHistory = RequestHistory

---------------------------------------------------------------------
-- Chat-Filter: Logo vor Nachrichten von Gildenmitgliedern
---------------------------------------------------------------------
-- Wer hat GuildPride? (jeder, von dem wir eine Addon-Nachricht bekommen haben)
ns.AddonUsers = {}

local IsSecret = ns.IsSecret

---------------------------------------------------------------------
-- Addon-Nachrichten verteilen; mehrteilige ("MP") erst zusammensetzen
---------------------------------------------------------------------
local multipart = {}   -- ["Sender:id"] = { n, got, parts, t }
-- Arten, die Rechte voraussetzen oder Identität beweisen: nie per Weiterleitung
local NO_RELAY = { ALT = true, AUS = true, AUSX = true, AUSL = true,
                   AUC = true, AUH = true, AUE = true, CKY = true, DEL = true, JHL = true, LAY = true, RCP = true, APK = true,
                   CRF = true, CRR = true, GOL = true, BRD = true, LFJ = true, LFJA = true, WSH = true, GPS = true,
                   ORD = true, ORA = true, TRS = true, RDQ = true, RDY = true, GQL = true,
                   RLN = true,
                   GWC = true, GRL = true }
local recent, recentSweep = {}, 0   -- zuletzt empfangene Nachrichten (gegen Doppelte)
local forwarded = {}   -- ["Name:id"] = Zeit, gegen doppelte Weiterleitungen
local MP_MAX = 100

-- Anfragen, auf die alle antworten: pro Absender höchstens eine alle 10 s,
-- sonst könnte einer mit Dauer-Anfragen die Addon-Nachrichten der Gilde lahmlegen
local ASKS = { REQ = true, EVQ = true, PLQ = true, LFGQ = true, KEYQ = true, MSQ = true, MHQ = true, MHO = true, BLQ = true, CKQ = true, AUSQ = true, JHQ = true, RCPQ = true,
               CRQ = true, CRRQ = true, GOQ = true, BRQ = true, WSQ = true, LYGQ = true, ORQ = true, TRQ = true, DNQ = true, RDQ = true, GQQ = true, NMQ = true, GLQ = true, FQQ = true, RLQ = true,
               GWQ = true, GRQ = true, GEARQ = true }
local askedAt, askSweep = {}, 0
local function TooManyAsks(kind, sender)
    local now, key = GetTime(), kind .. ":" .. sender
    if askedAt[key] and now - askedAt[key] < 10 then return true end
    askedAt[key] = now
    if now - askSweep > 60 then
        askSweep = now
        for k, t in pairs(askedAt) do if now - t >= 10 then askedAt[k] = nil end end
    end
    return false
end

local function Dispatch(message, sender)
    local kind, value = message:match("^(%u+):(.+)$")
    if not kind then return end
    -- auch zusammengesetzte (MP) weitergeleitete Nachrichten prüfen
    if ns.Forwarded and NO_RELAY[kind] then return end
    if ASKS[kind] and TooManyAsks(kind, sender) then return end
    if kind == "RLY" then
        -- Ein Mitglied ohne Gildenchat-Recht bittet uns, an die Gilde weiterzugeben
        local id, msg = value:match("^([^\031]+)\031(.+)$")
        -- Kanal-Schlüssel nie weiterleiten: die Weiterleitung ginge auch in den Kanal
        if id and not msg:match("^CKY:") and guildMembers[Normalize(sender)] and ns.Queue
           and (not ns.CanSpeakGuild or ns.CanSpeakGuild()) then
            ns.Queue("FWD", nil, Normalize(sender), id, msg)
        end
        return
    end
    if kind == "FWD" then
        local origin, id, msg = value:match("^([^\031]+)\031([^\031]+)\031(.+)$")
        if not origin or not guildMembers[origin] or msg:match("^FWD:") or msg:match("^RLY:") then return end
        -- Offiziere dürfen im Gildenchat schreiben und brauchen keine Weiterleitung:
        -- eine angebliche Weiterleitung von ihnen ist gefälscht
        if ns.IsOfficerRank(guildMembers[origin] - 1) then return end
        -- Nachrichten, die Rechte voraussetzen, nie weitergeleitet annehmen
        local inner = msg:match("^(%u+):")
        if inner and NO_RELAY[inner] then return end
        local now, key = GetTime(), origin .. ":" .. id
        for k, t in pairs(forwarded) do if now - t > 120 then forwarded[k] = nil end end
        if forwarded[key] then return end
        forwarded[key] = now
        ns.AddonUsers[origin] = true
        local outer = ns.Forwarded
        ns.Forwarded = Normalize(sender)
        local ok, err = pcall(Dispatch, msg, origin)
        ns.Forwarded = outer
        if not ok then geterrorhandler()(err) end
        return
    end
    if kind == "MP" then
        local id, i, n, part = value:match("^([^\031]+)\031(%d+)\031(%d+)\031(.*)$")
        i, n = tonumber(i), tonumber(n)
        if not id or not i or not n or n < 1 or n > 20 or i < 1 or i > n then return end
        local now = GetTime()
        local count = 0
        for k, b in pairs(multipart) do
            if now - b.t > 60 then multipart[k] = nil else count = count + 1 end
        end
        -- weitergeleitete Teile getrennt halten: kein Mischen mit echten Teilen
        local key = (ns.Forwarded and ("F>" .. ns.Forwarded .. ">") or "") .. sender .. ":" .. id
        local buf = multipart[key]
        if not buf then
            -- Gegen Speicherfluten: nur begrenzt viele halbfertige Nachrichten
            if count >= MP_MAX then return end
            buf = { n = n, got = 0, parts = {}, t = now }
            multipart[key] = buf
        end
        if n ~= buf.n then return end
        if not buf.parts[i] then buf.parts[i] = part; buf.got = buf.got + 1 end
        if buf.got < buf.n then return end
        multipart[key] = nil
        local full = table.concat(buf.parts)
        if not full:match("^MP:") then Dispatch(full, sender) end
        return
    end
    if ns.Handlers[kind] then
        -- Jeden Empfänger einzeln absichern: ein Fehler in einem Modul
        -- darf die Nachricht nicht für alle anderen verschlucken
        local t0 = Perf.on and type(debugprofilestop) == "function" and debugprofilestop()
        for _, fn in ipairs(ns.Handlers[kind]) do
            local ok, err = pcall(fn, value, sender)
            if not ok then geterrorhandler()(err) end
        end
        if t0 then PerfAdd("Nachricht " .. kind, debugprofilestop() - t0) end
    elseif kind == "LEVEL" or EXTRA_KINDS[kind] then
        value = SafeMilestoneValue(kind, value)
        if value then ShowMilestone(sender, kind, value) end
    end
end

---------------------------------------------------------------------
-- Events
---------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("CHAT_MSG_ADDON")
ns.RegisterEvents(f, "ACHIEVEMENT_EARNED", "ENCOUNTER_END", "CHALLENGE_MODE_COMPLETED", "NEW_MOUNT_ADDED")

-- Eigene weitere Meilensteine melden (abschaltbar in den Einstellungen)
local function Share(kind, value)
    Broadcast(kind, value)
end

local function OnExtraMilestone(event, ...)
    for i = 1, select("#", ...) do if IsSecret((select(i, ...))) then return end end
    if event == "ACHIEVEMENT_EARNED" then
        local id, already = ...
        -- Nur persönliche Erfolge, keine Gildenerfolge
        local isGuild = id and select(12, GetAchievementInfo(id))
        if id and not already and not isGuild then Share("ACH", id) end
    elseif event == "ENCOUNTER_END" then
        local _, name, diff, size, success = ...
        if success ~= 1 or not IsInRaid() or (size or 0) < 10 or not name then return end
        GuildPrideDB.bossKills = GuildPrideDB.bossKills or {}
        local key = diff .. "," .. name
        if GuildPrideDB.bossKills[key] then return end   -- nur der erste Sieg je Schwierigkeit
        GuildPrideDB.bossKills[key] = true
        Share("BOSS", key)
    elseif event == "CHALLENGE_MODE_COMPLETED" then
        if not C_ChallengeMode then return end
        local info = C_ChallengeMode.GetChallengeCompletionInfo and C_ChallengeMode.GetChallengeCompletionInfo()
        local level = info and info.level
        if not level and C_ChallengeMode.GetCompletionInfo then
            level = select(2, C_ChallengeMode.GetCompletionInfo())
        end
        if not level or level < 10 or (info and info.onTime == false) then return end
        if level <= (GuildPrideDB.mplusBest or 0) then return end   -- nur neue Bestwerte
        GuildPrideDB.mplusBest = level
        Share("MPLUS", level)
    elseif event == "NEW_MOUNT_ADDED" then
        local id = ...
        if id then Share("MOUNT", id) end
    end
end

f:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" and ... == ADDON then
        GuildPrideDB = GuildPrideDB or {}
        ns.MigrateSwitchData(GuildPrideDB)
        for k, v in pairs(defaults) do
            if GuildPrideDB[k] == nil then GuildPrideDB[k] = v end
        end
        GuildPrideDB.cleanStart = nil   -- alte Einmal-Bereinigung, nicht mehr nötig
        -- 2.37.2: Der Auktionshaus-Preis steht als eigener GuildPride-Abschnitt im Tooltip und
        -- verwechselt sich nicht mehr mit Auctionator: einmal auch bei Auctionator einschalten
        if not GuildPrideDB.ahTooltipSection then
            GuildPrideDB.ahTooltipSection = true
            GuildPrideDB.ahTooltipWithAuctionator = true
        end
        -- Bis 1.12.3 lagen Verlauf, Events, Umfragen, Anwesenheit, Chat und der
        -- Gildeninfo-Stand einmal für den ganzen Account vor, Gilden gemischt.
        -- Das wird verworfen: jede Gilde beginnt leer (GuildPrideDB.guilds) und
        -- holt sich ihre Daten über den abgesicherten Kanal von den Mitgliedern.
        GuildPrideDB.log, GuildPrideDB.levels, GuildPrideDB.events, GuildPrideDB.polls = nil, nil, nil, nil
        GuildPrideDB.attendance, GuildPrideDB.chat, GuildPrideDB.infoSeen = nil, nil, nil
        GuildPrideDB.logs, GuildPrideDB.guildLevels = nil, nil
        -- Eigene Regeln wurden durch die Blizzard-Gildeninfo ersetzt
        GuildPrideDB.rules, GuildPrideDB.rulesSeen = nil, nil
        -- BattleTag-Funktion wurde entfernt: alte gespeicherte Daten löschen
        GuildPrideDB.btagQueue, GuildPrideDB.btagAuto = nil, nil
        GuildPrideDB.btagAsked, GuildPrideDB.btagSent, GuildPrideDB.btagDone = nil, nil, nil
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        ns.AddonUsers[ns.Me()] = true

    elseif event == "PLAYER_LOGIN" then
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        Print(L["geladen. /gp für Befehle"])
        -- Alle /gp-Befehle (aus allen Dateien) gegen Fehler absichern: ein Fehler
        -- würde sonst Blizzards Chat-Eingabe offen lassen und den Befehl drin stehen
        local slash = SlashCmdList.GUILDPRIDE
        SlashCmdList.GUILDPRIDE = function(arg)
            local ok, err = pcall(slash, arg)
            if not ok then Print("|cffff4040" .. (IsSecret(err) and "?" or tostring(err)) .. "|r") end
        end
        -- verpasste Meilensteine von anderen holen (nach dem Kanalbeitritt nach 15 s)
        C_Timer.After(22, RequestHistory)

    elseif event == "GUILD_ROSTER_UPDATE" then
        RosterChanged()

    elseif event == "PLAYER_LEVEL_UP" then
        local level = ...
        if MILESTONES[level] then Broadcast("LEVEL", level) end

    elseif event == "ACHIEVEMENT_EARNED" or event == "ENCOUNTER_END"
        or event == "CHALLENGE_MODE_COMPLETED" or event == "NEW_MOUNT_ADDED" then
        OnExtraMilestone(event, ...)

    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        -- Geschützte Werte zuerst prüfen: schon ein Vergleich damit wirft einen Fehler
        if IsSecret(prefix) or prefix ~= PREFIX then return end
        if IsSecret(message) or IsSecret(sender) or IsSecret(channel) then return end
        if channel ~= "GUILD" and channel ~= "WHISPER" and channel ~= "OFFICER" and channel ~= "CHANNEL" then return end
        if type(message) ~= "string" or type(sender) ~= "string" then return end
        -- Absender immer als "Name-Realm": manchmal kommt er ohne Realm an, dann
        -- wurden eigene Nachrichten für fremde gehalten (z. B. doppelte Hinweise)
        sender = Normalize(sender)
        if message:sub(1, 4) == "GPS:" then
            if ns.OnMarkMessage then ns.OnMarkMessage(message, sender) end
            return
        end
        -- Fehler an den Entwickler (GuildPrideErrorShare.lua prüft Absender und Weg selbst):
        -- auch von Fremden, nie Dispatch
        if message:match("^DV[AEKFURTC]:") then
            if ns.OnErrorShareMessage then ns.OnErrorShareMessage(message, sender, channel) end
            return
        end
        -- Serverweite Gruppensuche: offener Kanal, in dem jeder schreiben kann.
        -- Nur die Gruppensuche bekommt diese Nachrichten (prüft Art und Kennung
        -- selbst), nie Dispatch – Weiterleitungen und Gildendaten sind so tabu.
        if channel == "CHANNEL" and ns.IsPublicChannel then
            local _, _, _, _, _, _, localID, chanName = ...
            if not IsSecret(localID) and not IsSecret(chanName) and ns.IsPublicChannel(localID, chanName) then
                -- GuildPride-Spieler (GuildPridePlayers.lua): LYS/LYP
                if message:sub(1, 2) == "LY" then
                    if ns.OnPlayersMessage then ns.OnPlayersMessage(message, sender) end
                -- Schiffs-Zähler (GuildPrideTransit.lua): TPS/TPQ
                elseif message:sub(1, 2) == "TP" then
                    if ns.OnTransitPublic then ns.OnTransitPublic(message, sender, false) end
                -- Notizzettel für alle (GuildPrideZettel.lua): ZTP/ZTD
                elseif message:sub(1, 2) == "ZT" then
                    if ns.OnZettelPublic then ns.OnZettelPublic(message, sender) end
                -- Serverweite Handwerksanfrage (Crafting/GuildPrideCraftAsk.lua): nur CXQ, prüft selbst
                elseif message:sub(1, 2) == "CX" then
                    if ns.OnCraftAskPublic then ns.OnCraftAskPublic(message, sender, "CHANNEL") end
                elseif ns.OnPublicMessage then ns.OnPublicMessage(message, sender) end
                return
            end
        end
        -- Antwort auf eine serverweite Abfrage: kommt per Flüstern, auch von
        -- Fremden – ebenfalls nur an die Gruppensuche, und nur Einträge (PLFG)
        if channel == "WHISPER" and message:sub(1, 5) == "PLFG:" then
            if ns.OnPublicMessage then ns.OnPublicMessage(message, sender, true) end
            return
        end
        -- Schiffs-Zähler: Antwort auf eine serverweite Anfrage, per Flüstern, auch von Fremden
        if channel == "WHISPER" and message:sub(1, 4) == "TPS:" then
            if ns.OnTransitPublic then ns.OnTransitPublic(message, sender, true) end
            return
        end
        -- Serverweite Handwerksanfrage: Antwort (CXA) per Flüstern, auch von Fremden – nur an
        -- GuildPrideCraftAsk.lua, nie Dispatch (dort zählt sie nur zu einer eigenen offenen Anfrage)
        if channel == "WHISPER" and message:sub(1, 2) == "CX" then
            if ns.OnCraftAskPublic then ns.OnCraftAskPublic(message, sender, "WHISPER") end
            return
        end
        -- Kanal: nur unser abgesicherter Gildenkanal zählt, keine anderen Kanäle
        if channel == "CHANNEL" then
            local _, _, _, _, _, _, localID, chanName = ...
            -- Direkt aufrufen: "a and f()" gäbe nur den ersten Rückgabewert weiter
            local ourId, ourName
            if ns.DataChannelId then ourId, ourName = ns.DataChannelId() end
            if not ourId or IsSecret(localID) or IsSecret(chanName) then return end
            local nameOk = type(chanName) == "string" and chanName ~= "" and type(ourName) == "string"
                and chanName:lower():find(ourName:lower(), 1, true) ~= nil
            if not nameOk and localID ~= ourId then return end
        end
        -- Beitrittsanfrage aus der serverweiten Gruppensuche (und Antwort darauf):
        -- per Flüstern, auch von Fremden – nur an die Gruppensuche, nie Dispatch
        if channel == "WHISPER" and not IsMember(sender)
           and (message:sub(1, 4) == "LFJ:" or message:sub(1, 5) == "LFJA:") then
            if ns.OnPublicJoin then ns.OnPublicJoin(message, sender) end
            return
        end
        -- Flüstern und Kanäle kann jeder auf dem Server benutzen:
        -- nur Nachrichten von Gildenmitgliedern annehmen
        if (channel == "CHANNEL" or channel == "WHISPER") and not IsMember(sender) then return end
        -- Kanal-Schlüssel: nur über Gilde oder Flüstern, nie über den Kanal selbst
        if message:sub(1, 4) == "CKY:" then
            if channel ~= "CHANNEL" and ns.OnChannelKey then ns.OnChannelKey(message:sub(5), sender) end
            return
        end
        -- Im Kanal gehört: Antworten an ihn dürfen über den Kanal gehen
        if channel == "CHANNEL" and ns.ChannelSeen then ns.ChannelSeen(sender) end
        -- Rundsendungen kommen über Gilde UND Kanal: zweites Exemplar verwerfen
        local now, key = GetTime(), sender .. "\030" .. message
        if recent[key] and now - recent[key] < 30 then return end
        recent[key] = now
        if now - recentSweep > 60 then
            recentSweep = now
            for k, t in pairs(recent) do if now - t >= 30 then recent[k] = nil end end
        end
        ns.AddonUsers[sender] = true
        Dispatch(message, sender)
    end
end)

---------------------------------------------------------------------
-- Slash-Befehle
---------------------------------------------------------------------
SLASH_GUILDPRIDE1 = "/gp"
SLASH_GUILDPRIDE2 = "/guildpride"
SlashCmdList.GUILDPRIDE = function(arg)
    if ns.RunCommand(arg) then return end
    local raw = strtrim(arg or "")
    arg = raw:lower()
    local toggles = { sound = "sound", popup = "popup" }
    if toggles[arg] then
        local key = toggles[arg]
        GuildPrideDB[key] = not GuildPrideDB[key]
        Print(("%s: %s"):format(arg, GuildPrideDB[key] and L["an"] or L["aus"]))
    elseif arg == "" or arg == "show" then
        if ns.ToggleUI then ns.ToggleUI() end
    elseif arg == "blizzard" then
        GuildPrideDB.replaceGuildFrame = not GuildPrideDB.replaceGuildFrame
        if ns.GuildWindowChoiceChanged then ns.GuildWindowChoiceChanged() end
        Print(L["Eigenes Gildenfenster: "] .. (GuildPrideDB.replaceGuildFrame and L["an"] or L["aus"]))
    elseif arg:match("^einladen%f[%A]") or arg:match("^invite%f[%A]") then
        local name = raw:match("^%S+%s+(.+)$")   -- Forever: Vor- und Nachname mit Leerzeichen
        if name and ns.InviteToGuild then ns.InviteToGuild(name) else Print(L["Bitte einen Charakternamen eingeben."]) end
    elseif arg == "melden" or arg == "bug" or arg == "report" then
        if ns.BugReport then ns.BugReport() end
    elseif arg == "fehler" or arg == "errors" then
        if ns.ErrorReport then ns.ErrorReport() end
    elseif arg == "fehlertest" or arg == "errortest" then
        if ns.ThrowTestError then ns.ThrowTestError() end
    elseif arg == "fehler löschen" or arg == "errors clear" then
        if ns.ClearErrors then ns.ClearErrors() end
    elseif arg == "bewerbungen" or arg == "applications" then
        if ns.ToggleApps then ns.ToggleApps() end
    elseif arg == "backup" or arg == "sicherung" then
        if ns.ToggleBackupWindow then ns.ToggleBackupWindow() end
    elseif arg == "gps" then
        if ns.MarkCommand then ns.MarkCommand() end
    elseif arg == "ausweis" or arg == "id" then
        if ns.AusweisCommand then ns.AusweisCommand() end
    elseif arg == "werben" or arg == "recruit" then
        if ns.PostRecruitText then ns.PostRecruitText() end
    elseif arg == "optionen" or arg == "options" then
        if ns.SettingsCategory and Settings and Settings.OpenToCategory then
            Settings.OpenToCategory(ns.SettingsCategory:GetID())
        elseif ns.SettingsPanel and InterfaceOptionsFrame_OpenToCategory then
            InterfaceOptionsFrame_OpenToCategory(ns.SettingsPanel)
            InterfaceOptionsFrame_OpenToCategory(ns.SettingsPanel)   -- zweimal: alter Blizzard-Fehler
        end
    else
        Print(L["Befehle: /gp (Fenster) · suche · bereit · quests · boss · material · loot · handwerk · tracker · zettel · nachrichten · rares · ah · buff · paket · optionen · sicherung · fehler. Alle mit Erklärung: |cffffd100/gp hilfe|r"])
    end
end
