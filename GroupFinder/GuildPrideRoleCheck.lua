-- GuildPride: Rollenabgleich vor dem Dungeon (/gp rollen, Knopf „Rollen prüfen“ in der Gruppensuche)
-- Zeigt, welche Rollen (Tank, Heiler, Schaden) in der eigenen Gruppe fehlen und welche
-- Gildenmitglieder gerade online sind, die passen – mit Knöpfen zum Flüstern und Einladen
-- (nur auf Klick; Einladen nur, wer darf: ohne Gruppe oder als Gruppenleitung).
-- Classic kennt keine feste Rolle. Woher die Rolle kommt (die Quelle steht in jeder Zeile):
--   1. selbst angegeben (hier im Fenster je Charakter, sonst die Rolle aus den Events)
--   2. Talente: der Baum mit den meisten Punkten (ab 10 Punkten; Wilder Kampf bleibt „Tank oder Schaden“)
--   3. Event-Anmeldung als Tank oder Heiler (unsicher, die Rolle gilt dort für den Account)
--   4. nur Klasse – was die Klasse kann (unsicher, außer bei reinen Schadensklassen)
-- Nachrichten (nur die eigene Rolle, nie weitergeleitet, siehe NO_RELAY/ASKS in Core/GuildPride.lua):
--   GRL  Version · Rollen ("T", "H", "D", "TD") · Quelle ("s" selbst, "t" Talente)
--   GRQ  1   (Anfrage nach dem Einloggen; geantwortet wird gebündelt)
-- Gespeichert: GuildPrideDB.myRoles[Charakter] = { r, ver }, GuildTable("roles")[Name] = { ver, r, src }.
-- Schalter: roleCheck (Fenster, Teilen), roleCheckAuto (öffnet beim Anmelden in der Gruppensuche).
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP or "\031"

local RC = {}
ns.RoleCheck = RC
local MAX_NAMES = 1000
local ORDER = { "T", "H", "D" }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function RC.Wanted() return Opt("roleCheck") end

-- Was jede Klasse in Classic überhaupt spielen kann; unbekannte Klassen: alles, unsicher
local CAN = { WARRIOR = "TD", PALADIN = "THD", DRUID = "THD", PRIEST = "HD", SHAMAN = "HD",
              HUNTER = "D", ROGUE = "D", MAGE = "D", WARLOCK = "D" }
-- Talentbaum -> Rolle (Reihenfolge der Bäume im Spiel); "TD": Wilder Kampf kann beides
local TREE = { WARRIOR = { "D", "D", "T" }, PALADIN = { "H", "T", "D" }, PRIEST = { "H", "H", "D" },
               SHAMAN = { "D", "D", "H" }, DRUID = { "D", "TD", "H" } }
local SPEC_ROLE = { TANK = "T", HEALER = "H", DAMAGER = "D" }
RC.CAN, RC.TREE = CAN, TREE

function RC.ClassRoles(class) return CAN[class or ""] or "THD" end

-- Passen alle Rollen zur Klasse?
local function Fits(roles, class)
    if type(roles) ~= "string" or roles == "" then return false end
    local can = RC.ClassRoles(class)
    for r in roles:gmatch(".") do if not can:find(r, 1, true) then return false end end
    return true
end

-- "DT" -> "TD", Doppelte weg
local function Norm(roles)
    local out = ""
    for _, r in ipairs(ORDER) do if type(roles) == "string" and roles:find(r, 1, true) then out = out .. r end end
    return out
end
RC.Norm = Norm

local function RolesDB() return ns.GuildTable("roles") end
local function Now() return math.floor(GetServerTime()) end

---------------------------------------------------------------------
-- Eigene Rolle
---------------------------------------------------------------------
local function MyStore()
    GuildPrideDB.myRoles = type(GuildPrideDB.myRoles) == "table" and GuildPrideDB.myRoles or {}
    local me = ns.Me()
    local e = GuildPrideDB.myRoles[me]
    if type(e) ~= "table" then e = { ver = 0 }; GuildPrideDB.myRoles[me] = e end
    return e
end

-- Rolle aus den Talenten: Baum mit den meisten Punkten (ab 10 Punkten insgesamt), sonst nil
function RC.TalentRoles(class)
    local tree = TREE[class or ""]
    if not tree then return nil end
    if GetSpecialization and GetSpecializationRole then
        local ok, spec = pcall(GetSpecialization)
        local ok2, role = false, nil
        if ok and type(spec) == "number" and spec > 0 then ok2, role = pcall(GetSpecializationRole, spec) end
        if ok2 and SPEC_ROLE[role or ""] then return SPEC_ROLE[role] end
    end
    if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
    local best, bestPts, total = nil, -1, 0
    for i = 1, math.min(3, tonumber(GetNumTalentTabs()) or 0) do
        -- Era: (Name, Symbol, Punkte, …); neuere Classic-Clients: (ID, Name, Text, Symbol, Punkte, …)
        local ok, a, _, c, _, e = pcall(GetTalentTabInfo, i)
        local pts = ok and (type(a) == "number" and e or c) or nil
        if type(pts) == "number" and not ns.IsSecret(pts) then
            total = total + pts
            if pts > bestPts then best, bestPts = i, pts end
        end
    end
    if not best or total < 10 then return nil end
    return tree[best]
end

-- { roles, sure, src } für den eigenen Charakter
function RC.MyInfo()
    local _, class = UnitClass("player")
    local pick = MyStore().r
    if pick and Fits(pick, class) then return { roles = pick, sure = true, src = "self" } end
    local talent = RC.TalentRoles(class)
    if talent and #talent == 1 then return { roles = talent, sure = true, src = "talent" } end
    local acct = SPEC_ROLE[type(GuildPrideDB) == "table" and GuildPrideDB.role or ""]
    if acct and Fits(acct, class) and (not talent or talent:find(acct, 1, true)) then
        return { roles = acct, sure = true, src = "self" }
    end
    if talent then return { roles = talent, sure = false, src = "talent" } end
    local can = RC.ClassRoles(class)
    return { roles = can, sure = #can == 1, src = "class" }
end

-- Eigene Rolle festlegen: "T", "H", "D" oder nil (= automatisch)
function RC.SetMine(role)
    if role ~= nil and role ~= "T" and role ~= "H" and role ~= "D" then return false end
    local _, class = UnitClass("player")
    if role and not Fits(role, class) then return false end
    local e = MyStore()
    e.r = role
    e.ver = math.max(Now(), (e.ver or 0) + 1)
    if RC.Send then RC.Send() end
    if RC.Refresh then RC.Refresh() end
    return true
end

---------------------------------------------------------------------
-- Rolle anderer Mitglieder
---------------------------------------------------------------------
-- Zuletzt als Tank oder Heiler zu einem Event angemeldet? (DD ist dort die Vorgabe, zählt nicht)
local function EventRole(name)
    local best, at
    for _, e in pairs(ns.GuildTable("events")) do
        local s = type(e) == "table" and type(e.signups) == "table" and e.signups[name]
        if type(s) == "table" and (s.r == "TANK" or s.r == "HEALER") and (tonumber(s.v) or 0) > (at or -1) then
            best, at = SPEC_ROLE[s.r], tonumber(s.v) or 0
        end
    end
    return best
end

-- { roles = "TD", sure = bool, src = "self" | "talent" | "event" | "class" }
function RC.Info(name, class)
    if name == ns.Me() then return RC.MyInfo() end
    local e = RolesDB()[name]
    if type(e) == "table" and Fits(e.r, class) then
        return { roles = e.r, sure = #e.r == 1, src = e.src == "s" and "self" or "talent" }
    end
    local ev = EventRole(name)
    if ev and Fits(ev, class) then return { roles = ev, sure = false, src = "event" } end
    local can = RC.ClassRoles(class)
    return { roles = can, sure = #can == 1, src = "class" }
end

-- Kann name (Klasse class) die Rolle r übernehmen? Zweiter Wert: die Info dazu
function RC.Can(name, class, r)
    local info = RC.Info(name, class)
    return info.roles:find(r, 1, true) ~= nil, info
end

---------------------------------------------------------------------
-- Senden und Empfangen
---------------------------------------------------------------------
-- Nur selbst angegebene oder aus Talenten erkannte Rollen werden geteilt (die Klasse kennt jeder selbst).
-- Rundsendung nur, wenn sich etwas geändert hat (force: Antwort auf eine Anfrage); target = an einen Spieler
local lastSent
function RC.Send(target, force)
    if not RC.Wanted() or not IsInGuild() or type(GuildPrideDB) ~= "table" then return end
    local info = RC.MyInfo()
    if info.src ~= "self" and info.src ~= "talent" then return end
    local e = MyStore()
    local code = info.roles .. "|" .. info.src
    if not target and code ~= lastSent then
        lastSent = code
        e.ver = math.max(Now(), (e.ver or 0) + 1)
    elseif not target and not force then
        return
    elseif (e.ver or 0) == 0 then
        e.ver = Now()
    end
    ns.Queue("GRL", target, e.ver, info.roles, info.src == "self" and "s" or "t")
end
function RC.ResetSent() lastSent = nil end   -- für Tests

ns.On("GRL", function(payload, sender)
    if sender == ns.Me() or ns.Forwarded or not RC.Wanted() or not ns.IsGuildMember(sender) then return end
    local ver, roles, src = strsplit(SEP, payload or "")
    ver = ns.Stamp(ver)
    if ver == 0 or type(roles) ~= "string" or not roles:match("^[THD]+$") or #roles > 3 or (src ~= "s" and src ~= "t") then return end
    roles = Norm(roles)
    local db = RolesDB()
    local old = db[sender]
    if type(old) == "table" and (old.ver or 0) >= ver then return end
    if type(old) ~= "table" then
        local n = 0
        for _ in pairs(db) do n = n + 1 end
        if n >= MAX_NAMES then return end
    end
    db[sender] = { ver = ver, r = roles, src = src }
    if RC.Refresh then RC.Refresh() end
end)

ns.On("GRQ", function(_, sender)
    if sender == ns.Me() or not RC.Wanted() then return end
    local info = RC.MyInfo()
    if info.src ~= "self" and info.src ~= "talent" then return end
    ns.AnswerSoon("GRL", function() RC.Send(nil, true) end)
end)

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE")
ev:SetScript("OnEvent", function(_, event)
    if not GuildPrideDB then return end
    if event == "PLAYER_LOGIN" then
        C_Timer.After(50, function()
            if not IsInGuild() or not RC.Wanted() then return end
            RC.Send()
            ns.Queue("GRQ", nil, "1")
        end)
    else
        ns.Debounce("roleTalents", 30, function() RC.Send() end)
    end
end)

---------------------------------------------------------------------
-- Gruppe: wer hat welche Rolle, was fehlt
---------------------------------------------------------------------
local function UnitFull(unit)
    if unit == "player" then return ns.Me() end
    local name, r = (ns.IS_FOREVER and UnitFullName or UnitName)(unit)
    if type(name) ~= "string" or ns.AnySecret(name, r) or name == "" then return nil end
    return ns.Normalize((type(r) == "string" and r ~= "") and (name .. "-" .. r) or name)
end

-- Mitglieder der eigenen Gruppe (nil im Schlachtzug): { { name, class, unit, info } }
function RC.Group()
    if IsInRaid() then return nil end
    local out = {}
    local units = { "player" }
    if IsInGroup() then for i = 1, 4 do units[#units + 1] = "party" .. i end end
    for _, u in ipairs(units) do
        if u == "player" or UnitExists(u) then
            local name = UnitFull(u)
            local _, class = UnitClass(u)
            if name and not ns.IsSecret(class) then
                out[#out + 1] = { name = name, class = class, unit = u, info = RC.Info(name, class) }
            end
        end
    end
    return out
end

-- Rollen verteilen: sichere zuerst, dann die flexiblen auf die knappste Rolle (Tank, Heiler, Schaden).
-- Rückgabe: fehlend { T, H, D }, freie Plätze. m.role und m.unsure werden gesetzt.
function RC.Assign(members, size)
    size = size or 5
    local left = { T = 1, H = 1, D = math.max(0, size - 2) }
    local flex = {}
    for _, m in ipairs(members) do
        local r = m.info.roles
        if #r == 1 then
            m.role, m.unsure = r, not m.info.sure
            left[r] = left[r] - 1
        else
            flex[#flex + 1] = m
        end
    end
    for _, m in ipairs(flex) do
        local pick
        for _, r in ipairs(ORDER) do
            if m.info.roles:find(r, 1, true) and left[r] > 0 then pick = r; break end
        end
        pick = pick or (m.info.roles:find("D", 1, true) and "D") or m.info.roles:sub(1, 1)
        m.role, m.unsure = pick, true
        left[pick] = left[pick] - 1
    end
    local missing = {}
    for _, r in ipairs(ORDER) do missing[r] = math.max(0, left[r]) end
    return missing, math.max(0, size - #members)
end

function RC.MissingCode(missing)
    local s = ""
    for _, r in ipairs(ORDER) do if (missing[r] or 0) > 0 then s = s .. r end end
    return s
end

-- Dungeon aus der Gruppensuche oder der, in dem man steht: { name, min, max }
local function CurrentDungeon()
    local D = ns.Dungeons
    local d = D and D.Here and D.Here()
    if d then return { name = D.Name and D.Name(d) or d.name, min = d.min, max = d.max } end
    return nil
end

-- Alles fürs Fenster: { members, missing, open, code, candidates, raid }
function RC.State(dungeon, max)
    local members = RC.Group()
    if not members then return { raid = true, members = {}, candidates = {}, missing = {}, open = 0, code = "" } end
    local missing, open = RC.Assign(members, 5)
    local code = RC.MissingCode(missing)
    local candidates = {}
    if open > 0 and code ~= "" and ns.Needs and ns.Needs.Suggest then
        local ok, list = ns.Try(ns.Needs.Suggest, dungeon or CurrentDungeon(), code, max or 12)
        if ok and type(list) == "table" then candidates = list end
    end
    return { members = members, missing = missing, open = open, code = code, candidates = candidates, dungeon = dungeon }
end

-- Einladen darf: wer allein ist, die Gruppenleitung und im Schlachtzug Assistenten
function RC.CanInvite()
    if not IsInGroup() then return true end
    if UnitIsGroupLeader and UnitIsGroupLeader("player") then return true end
    return IsInRaid() and UnitIsGroupAssistant ~= nil and UnitIsGroupAssistant("player") and true or false
end

function RC.Invite(name)
    if not RC.CanInvite() then ns.Print(L["Nur die Gruppenleitung kann einladen."]); return false end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if not invite then return false end
    local ok = pcall(invite, Ambiguate(name, "none"))
    if ok then ns.Print((L["Einladung an %s verschickt."]):format(Ambiguate(name, "guild"))) end
    return ok
end

function RC.Whisper(name)
    local D = ns.HelpData
    if D and D.SendTell then D.SendTell(Ambiguate(name, "none")) end
end

---------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------
local ROLE_NAME = { T = L["Tank"], H = L["Heiler"], D = L["Schaden"] }
local SRC_NAME = { self = L["selbst angegeben"], talent = L["laut Talenten"], event = L["aus Event-Anmeldung"], class = L["nur Klasse"] }
function RC.RoleName(r) return ROLE_NAME[r] or "?" end

local function RoleIcon(r)
    local D = ns.HelpData
    for _, x in ipairs(D and D.ROLES or {}) do if x.key == r then return x.icon .. " " end end
    return ""
end

local function ClassName(class)
    local t = LOCALIZED_CLASS_NAMES_MALE
    return type(t) == "table" and type(t[class or ""]) == "string" and t[class] or tostring(class or "?")
end
local function Colored(name, class)
    local c = class and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
    local hex = type(c) == "table" and type(c.colorStr) == "string" and c.colorStr:sub(3) or "f0c88c"
    return "|cff" .. hex .. Ambiguate(name, "guild") .. "|r"
end

-- Rollen als Text: „Tank“, „Tank oder Schaden?“
local function RolesText(info, assigned, unsure)
    if assigned then return RC.RoleName(assigned) .. (unsure and "?" or "") end
    local parts = {}
    for r in info.roles:gmatch(".") do parts[#parts + 1] = RC.RoleName(r) end
    return table.concat(parts, L[" oder "]) .. (info.sure and "" or "?")
end

-- Zeilen fürs Fenster: { { text, cand } }
function RC.Lines(st)
    local out = {}
    local function Add(text, cand) out[#out + 1] = { text = text, cand = cand } end
    if st.raid then
        Add(L["Im Schlachtzug gibt es keinen Rollenabgleich – dafür ist die Raid-Aufstellung da."])
        return out
    end
    Add("|cffffd100" .. (L["Deine Gruppe (%d/5)"]):format(#st.members) .. "|r")
    local unsure = false
    for _, m in ipairs(st.members) do
        if m.unsure then unsure = true end
        Add(("   %s%s (%s) – %s  |cff999999%s|r"):format(RoleIcon(m.role), Colored(m.name, m.class), ClassName(m.class),
            RolesText(m.info, m.role, m.unsure), SRC_NAME[m.info.src] or ""))
    end
    if st.open == 0 then
        Add("|cff40ff40" .. L["Die Gruppe ist voll."] .. "|r")
    elseif st.code == "" then
        Add("|cff40ff40" .. (L["Alle Rollen besetzt – noch %d Plätze frei."]):format(st.open) .. "|r")
    else
        local parts = {}
        for _, r in ipairs(ORDER) do
            local n = st.missing[r] or 0
            if n > 0 then parts[#parts + 1] = RoleIcon(r) .. (n > 1 and (n .. "× ") or "") .. RC.RoleName(r) end
        end
        Add("|cffff8060" .. L["Fehlt:"] .. "|r " .. table.concat(parts, ", "))
    end
    if unsure then Add("   |cffaaaaaa" .. L["Mit ? markiert: Rolle nur aus Klasse, Event oder Talenten abgeleitet – kurz nachfragen."] .. "|r") end
    if st.open == 0 or st.code == "" then return out end
    Add("|cffffd100" .. (st.dungeon and st.dungeon.name and (L["Passend online in der Gilde (%s)"]):format(st.dungeon.name)
        or L["Passend online in der Gilde"]) .. "|r")
    if #st.candidates == 0 then Add("   |cff999999" .. L["Gerade niemand passendes online."] .. "|r") end
    for _, c in ipairs(st.candidates) do
        local info = { roles = c.role or "D", sure = c.sure ~= false, src = c.src }
        Add(("   %s%s %d %s – %s%s%s"):format(RoleIcon(c.role), Colored(c.name, c.class), tonumber(c.level) or 0, ClassName(c.class),
            RolesText(info, c.role, c.sure == false), c.src and ("  |cff999999" .. (SRC_NAME[c.src] or "") .. "|r") or "",
            c.needs and ("  |cff8cc8ff" .. L["braucht den Dungeon"] .. "|r") or ""), c)
    end
    return out
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win, current
local PICKS = { false, "T", "H", "D" }
local function PickLabel()
    local r = type(GuildPrideDB) == "table" and MyStore().r
    return (L["Meine Rolle: %s"]):format(r and RC.RoleName(r) or L["automatisch"])
end

local function PaintButtons()
    if not win then return end
    local can = RC.CanInvite()
    for i, row in ipairs(win.rows) do
        local item = win.items and win.items[i + win.offset]
        local cand = item and item.cand
        row.whisper:SetShown(cand ~= nil); row.invite:SetShown(cand ~= nil)
        row.invite:SetEnabled(can)
        row.cand = cand
    end
end

function RC.Refresh()
    if not (win and win:IsShown()) then return end
    local st = RC.State(current)
    win.items = RC.Lines(st)
    local lines = {}
    for i, it in ipairs(win.items) do lines[i] = it.text end
    win.role:SetText(PickLabel())
    win:SetLines(lines)
end

function RC.Open(dungeon)
    if not RC.Wanted() then ns.Print(L["Der Rollenabgleich ist aus (Einstellungen › Gilde)."]); return end
    current = dungeon
    if not win then
        win = ns.ListWindow({ name = "GuildPrideRoleCheck", title = L["Rollenabgleich"], rows = 14, width = 600, extra = 44,
            sub = L["Welche Rollen fehlen der Gruppe, und wer aus der Gilde passt? Flüstern und Einladen nur auf Klick."] })
        local basePaint = win.Paint
        function win:Paint() basePaint(self); PaintButtons() end
        for _, row in ipairs(win.rows) do
            row.text:SetPoint("RIGHT", -136, 0)
            local function B(label, x)
                local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                b:SetSize(64, 18); b:SetPoint("RIGHT", x, 0); b:SetText(label)
                if ns.SkinButton then ns.Try(ns.SkinButton, b) end
                b:Hide()
                return b
            end
            row.invite = B(L["Einladen"], -2)
            row.whisper = B(L["Flüstern"], -68)
            row.whisper:SetScript("OnClick", function() if row.cand then RC.Whisper(row.cand.name) end end)
            row.invite:SetScript("OnClick", function() if row.cand and RC.Invite(row.cand.name) then C_Timer.After(2, RC.Refresh) end end)
            row.invite:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(L["Einladen"], 1, 1, 1)
                if not RC.CanInvite() then GameTooltip:AddLine(L["Nur die Gruppenleitung kann einladen."], 1, 0.4, 0.4, true) end
                GameTooltip:Show()
            end)
            row.invite:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        local role = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        role:SetSize(200, 22); role:SetPoint("TOPLEFT", 14, win.bottomY)
        if ns.SkinButton then ns.Try(ns.SkinButton, role) end
        role:SetScript("OnClick", function()
            local cur = MyStore().r or false
            local _, class = UnitClass("player")
            local at = 1
            for i, p in ipairs(PICKS) do if p == cur then at = i end end
            for step = 1, #PICKS do
                local p = PICKS[(at + step - 1) % #PICKS + 1]
                if not p or Fits(p, class) then RC.SetMine(p or nil); break end
            end
            RC.Refresh()
        end)
        role:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["Meine Rolle"], 1, 1, 1)
            GameTooltip:AddLine(L["Gilt für diesen Charakter und wird mit der Gilde geteilt. Automatisch: aus deinen Talenten."], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        role:SetScript("OnLeave", function() GameTooltip:Hide() end)
        win.role = role
        local refresh = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        refresh:SetSize(110, 22); refresh:SetPoint("LEFT", role, "RIGHT", 8, 0); refresh:SetText(L["Aktualisieren"])
        if ns.SkinButton then ns.Try(ns.SkinButton, refresh) end
        refresh:SetScript("OnClick", function() RC.Refresh() end)
        win:SetScript("OnShow", function() win.offset = 0 end)
    end
    win:Show()
    RC.Refresh()
end

function RC.Toggle(dungeon)
    if win and win:IsShown() then win:Hide() else RC.Open(dungeon) end
end
RC.Window = function() return win end

-- Gruppensuche (GuildPrideHelp.lua): beim Anmelden mit Dungeon öffnen, wenn Rollen fehlen und jemand passt
function RC.AutoOpen(dungeon)
    if not dungeon or not RC.Wanted() or not Opt("roleCheckAuto") then return false end
    local st = RC.State(dungeon)
    if st.raid or st.code == "" or #st.candidates == 0 then return false end
    RC.Open(dungeon)
    return true
end

-- Gruppe ändert sich: offenes Fenster neu rechnen
local grp = CreateFrame("Frame")
ns.RegisterEvents(grp, "GROUP_ROSTER_UPDATE")
grp:SetScript("OnEvent", function()
    if win and win:IsShown() then ns.Debounce("roleCheck", 1, function() ns.Try(RC.Refresh) end) end
end)

-- Knopf in der Gruppensuche
if ns.GroupPage and ns.GroupPageRoleAnchor then
    local b = CreateFrame("Button", nil, ns.GroupPage, "UIPanelButtonTemplate")
    b:SetSize(104, 22); b:SetPoint("LEFT", ns.GroupPageRoleAnchor, "RIGHT", 10, 0); b:SetText(L["Rollen prüfen"])
    if ns.SkinButton then ns.Try(ns.SkinButton, b) end
    b:SetScript("OnClick", function() RC.Toggle(ns.GroupPagePickedDungeon and ns.GroupPagePickedDungeon() or nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Rollenabgleich"], 1, 1, 1)
        GameTooltip:AddLine(L["Welche Rollen fehlen der Gruppe, und wer aus der Gilde passt? Flüstern und Einladen nur auf Klick."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns.GroupPage:HookScript("OnShow", function() b:SetShown(RC.Wanted()) end)
    RC.Button = b
end

local WORDS = { tank = "T", t = "T", heiler = "H", healer = "H", heal = "H", h = "H", schaden = "D", dd = "D", dps = "D", damage = "D", d = "D" }
ns.Command({ "rollen", "roles", "rolle", "role", "rollencheck" }, function(rest)
    local w = strtrim(rest or ""):lower()
    if w == "" then return RC.Toggle() end
    if w == "auto" or w == "automatisch" then RC.SetMine(nil)
    elseif WORDS[w] then
        if not RC.SetMine(WORDS[w]) then ns.Print(L["Diese Rolle kann deine Klasse nicht spielen."]); return end
    else
        ns.Print(L["/gp rolle tank · heiler · schaden · auto"]); return
    end
    ns.Print(PickLabel())
end)
