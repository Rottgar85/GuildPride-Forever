-- GuildPride: Überblick über deine Charaktere (/gp twinks): Stufe, Gold, Ruhebonus, Berufe, ablaufende Post
-- Jeder Charakter merkt seinen Stand beim Spielen; es ist immer der Stand vom letzten Mal. Nur der aktuelle
-- Goldstand, kein Verlauf. Nichts wird gesendet. Berufe: Crafting/GuildPrideCraftCore.lua (Craft.MyProfessions).
-- Gespeichert: GuildPrideDB.twinkInfo[Charakter] = { class, level, money, rest (Prozent einer Stufe), zone, t, mail = { n, exp },
--              tal = { Punkte je Talentbaum } }
local _, ns = ...
local L = ns.L

local T = {}
ns.Twinks = T
local DAY = 86400

local function Number(v) return type(v) == "number" and not ns.IsSecret(v) and v or nil end
local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or (("%dg"):format(math.floor(c / 10000))) end
local function Short(key) return Ambiguate and Ambiguate(key, "none") or key end

local function Store()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.twinkInfo) ~= "table" then GuildPrideDB.twinkInfo = {} end
    return GuildPrideDB.twinkInfo
end
T.Store = Store

---------------------------------------------------------------------
-- Merken
---------------------------------------------------------------------
function T.Save()
    local me = ns.Me()
    if type(me) ~= "string" then return end
    local s = Store()
    local e = type(s[me]) == "table" and s[me] or {}
    s[me] = e
    local _, class = UnitClass("player")
    if type(class) == "string" then e.class = class end
    e.level = Number(UnitLevel("player")) or e.level
    e.money = Number(GetMoney and GetMoney()) or e.money
    local max, rest = Number(UnitXPMax and UnitXPMax("player")), GetXPExhaustion and GetXPExhaustion()
    if max and max > 0 then e.rest = math.floor((Number(rest) or 0) / max * 100 + 0.5) end
    local zone = GetRealZoneText and GetRealZoneText()
    if type(zone) == "string" and zone ~= "" and not ns.IsSecret(zone) then e.zone = zone end
    -- Talentpunkte je Baum (nur Zahlen, Reihenfolge wie im Talentfenster); nicht lesbar: alter Stand bleibt
    local trees = ns.TalentTrees and ns.TalentTrees()
    if type(trees) == "table" and #trees > 0 then
        local tal = {}
        for i, t in ipairs(trees) do if i <= 4 then tal[i] = Number(t.points) or 0 end end
        e.tal = tal
    end
    e.t = time()
end

-- mails = { { days = Tage bis zum Ablauf, value = Geld oder Gegenstände dabei } } → { n, exp } oder nil
function T.MailInfo(mails, now)
    local n, exp = 0, nil
    for _, m in ipairs(mails) do
        if m.value then
            n = n + 1
            local at = now + math.floor(m.days * DAY)
            if not exp or at < exp then exp = at end
        end
    end
    return n > 0 and { n = n, exp = exp } or nil
end

function T.ReadMail()
    if not (GetInboxNumItems and GetInboxHeaderInfo) then return end
    local mails = {}
    for i = 1, Number((GetInboxNumItems())) or 0 do
        local _, _, _, _, money, _, days, items = GetInboxHeaderInfo(i)
        if Number(days) then mails[#mails + 1] = { days = days, value = (Number(money) or 0) > 0 or (Number(items) or 0) > 0 } end
    end
    T.Save()
    local e = Store()[ns.Me()]
    if e then e.mail = T.MailInfo(mails, time()) end
end

---------------------------------------------------------------------
-- Anzeigen
---------------------------------------------------------------------
-- { { key, e } }: der eigene zuerst, dann nach Stufe; dazu das Gold zusammen
function T.List()
    local out, gold, me = {}, 0, ns.Me()
    for key, e in pairs(Store()) do
        if type(e) == "table" then
            out[#out + 1] = { key = key, e = e }
            gold = gold + (tonumber(e.money) or 0)
        end
    end
    table.sort(out, function(a, b)
        if (a.key == me) ~= (b.key == me) then return a.key == me end
        local la, lb = tonumber(a.e.level) or 0, tonumber(b.e.level) or 0
        if la ~= lb then return la > lb end
        return a.key < b.key
    end)
    return out, gold
end

function T.MailText(mail, now)
    if type(mail) ~= "table" or not mail.exp or mail.exp <= now then return nil end
    local days = math.floor((mail.exp - now) / DAY)
    local text = (L["Post: %d, läuft in %d Tagen ab"]):format(mail.n or 0, days)
    return days < 3 and ("|cffff6060" .. text .. "|r") or text
end

function T.Line(key, e, now, profs)
    local color = RAID_CLASS_COLORS and type(e.class) == "string" and RAID_CLASS_COLORS[e.class]
    local hex = type(color) == "table" and type(color.colorStr) == "string" and color.colorStr or "ffffd100"
    local parts = { ("|c%s%s|r (%d)"):format(hex, Short(key), tonumber(e.level) or 0), Money(tonumber(e.money) or 0) }
    if (tonumber(e.level) or 0) < 60 and (tonumber(e.rest) or 0) > 0 then parts[#parts + 1] = (L["Ruhebonus %d %%"]):format(e.rest) end
    for _, p in ipairs(profs or {}) do parts[#parts + 1] = ("%s %d"):format(p.name, p.skill or 0) end
    local mail = T.MailText(e.mail, now)
    if mail then parts[#parts + 1] = mail end
    local days = math.floor(math.max(0, now - (tonumber(e.t) or now)) / DAY)
    if key ~= ns.Me() and days > 0 then parts[#parts + 1] = "|cff999999" .. (L["Stand: vor %d Tagen"]):format(days) .. "|r" end
    return table.concat(parts, "  ·  ")
end

local win
function T.Refresh()
    if not win or not win:IsShown() then return end
    local list, gold = T.List()
    local lines, now = {}, time()
    for i, c in ipairs(list) do
        local C = ns.Craft
        lines[i] = T.Line(c.key, c.e, now, C and C.MyProfessions and C.Chars()[c.key] and C.MyProfessions(c.key) or nil)
    end
    win.list = list
    win.sub:SetText((L["Zusammen %s · Stand vom letzten Einloggen je Charakter · Rechtsklick entfernt einen Eintrag"]):format(Money(gold)))
    win:SetLines(lines)
end
function T.Open()
    T.Save()
    if not win then
        win = ns.ListWindow({ name = "GuildPrideTwinks", title = L["Meine Charaktere"], rows = 14, width = 820,
            empty = L["Logge dich mit deinen anderen Charakteren einmal ein, dann stehen sie hier."] })
        for i, row in ipairs(win.rows) do
            row:EnableMouse(true)
            row:SetScript("OnMouseUp", function(_, button)
                local c = win.list and win.list[i + win.offset]
                if button == "RightButton" and c and c.key ~= ns.Me() then
                    Store()[c.key] = nil
                    T.Refresh()
                end
            end)
        end
    end
    win:SetShown(not win:IsShown())
    win.offset = 0
    T.Refresh()
end

-- „Heute“: Post anderer Charaktere, die bald verfällt
function T.TodayRows(add, now)
    for _, c in ipairs((T.List())) do
        local m = c.e.mail
        if c.key ~= ns.Me() and type(m) == "table" and m.exp and m.exp > now and m.exp < now + 3 * DAY then
            add((L["Post von %s läuft in %d Tagen ab"]):format(Short(c.key), math.floor((m.exp - now) / DAY)))
        end
    end
end
if ns.Today and ns.Today.EXTRA then
    table.insert(ns.Today.EXTRA, function(add) T.TodayRows(add, time()) end)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "PLAYER_MONEY", "PLAYER_LEVEL_UP", "PLAYER_LOGOUT", "MAIL_INBOX_UPDATE")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then T.Save(); return end
    if event == "MAIL_INBOX_UPDATE" then ns.Debounce("twinkMail", 1, function() ns.Try(T.ReadMail) end); return end
    ns.Debounce("twinkSave", 6, function() ns.Try(T.Save); ns.Try(T.Refresh) end)
end)

ns.Command({ "twinks", "twink", "charaktere", "alts" }, function() T.Open() end)
