-- GuildPride: Gildenziele
-- Offiziere legen gemeinsame Ziele an, alle sehen den Fortschritt als Balken.
-- Arten: Mitgliederzahl (zählt das Spiel), Spieler auf Stufe X (zählt die
-- Gildenliste) und eigene Ziele, deren Stand Offiziere von Hand setzen.
-- Wochenziele (beginnen mit jedem Wochenreset neu, Guild/GuildPrideWeekly.lua zählt die Beiträge):
--   wdungeons  Dungeonläufe der Gilde · wbosses  besiegte Bosse · wbank  Gold in die Gildenbank
--   (das liest ein Offizier beim Öffnen der Gildenbank aus dem Protokoll und teilt den Stand).
-- Belohnung: Ehrentitel für das fleißigste Mitglied der Woche, Eintrag im Verlauf, Meilenstein-Meldung.
-- Gibt es kein Wochenziel der Gildenleitung, gilt eine Vorgabe (10 Dungeonläufe), die nie gesendet wird.
--   GOL: id, ver, art, ziel, stufe, stand, gelöscht (0/1), titel, ehrentitel (nur Wochenziele)
--   GOQ: Anfrage (Login) -> Antwort per Flüstern
-- Von Offizieren sofort, über andere Mitglieder erst bei zwei gleichen Meldungen.
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP

local Goals = {}
ns.Goals = Goals
local KINDS = { members = true, level = true, manual = true, wdungeons = true, wbosses = true, wbank = true, mats = true }
-- Wochenziele: welcher Zähler aus GuildPrideWeekly.lua (wbank: Stand vom Offizier)
local WEEKLY = { wdungeons = "d", wbosses = "b", wbank = "gold", mats = "m" }
local MAX_GOALS = 30
local MAX_HONORS = 10
local DEFAULT_ID = "\001week"

local function DB() return ns.GuildTable("goals") end
local function Me() return ns.Me() end
local function Now() return GetServerTime() end
local function CanManage() return CanEditMOTD and CanEditMOTD() and true or false end
local function Clean(s, max) return (tostring(s or ""):gsub("[%c|]", "")):sub(1, max) end
local function WeeklyOn() return ns.Weekly ~= nil and ns.Weekly.Wanted() end
local function WeekId() return ns.Weekly and ns.Weekly.WeekId() or 0 end

function Goals.IsWeekly(g) return type(g) == "table" and WEEKLY[g.kind] ~= nil end

---------------------------------------------------------------------
-- Fortschritt
---------------------------------------------------------------------
local function RosterCount(minLevel)
    local n = 0
    for i = 1, GetNumGuildMembers() do
        local name, _, _, level = GetGuildRosterInfo(i)
        if name and (not minLevel or (tonumber(level) or 0) >= minLevel) then n = n + 1 end
    end
    return n
end

function Goals.Progress(g)
    -- Gesamtzahl direkt vom Spiel (die Liste enthält Offline-Mitglieder nur, wenn sie eingeblendet sind)
    if g.kind == "members" then return math.min((GetNumGuildMembers()) or RosterCount(), g.target) end
    if g.kind == "level" then return math.min(RosterCount(g.param), g.target) end
    if g.kind == "wbank" then
        -- Der Stand gilt für die Woche, in der der Offizier ihn gesetzt hat
        return (ns.Weekly and ns.Weekly.SameWeek(g.ver)) and math.min(g.progress or 0, g.target) or 0
    end
    if WEEKLY[g.kind] then return math.min(ns.Weekly and ns.Weekly.Total(WEEKLY[g.kind]) or 0, g.target) end
    return math.min(g.progress or 0, g.target)
end

function Goals.Describe(g)
    if g.kind == "members" then return (L["%d Mitglieder"]):format(g.target) end
    if g.kind == "level" then return (L["%d Spieler auf Stufe %d"]):format(g.target, g.param or 0) end
    if g.kind == "wdungeons" then return (L["Wochenziel: %d Dungeonläufe"]):format(g.target) end
    if g.kind == "wbosses" then return (L["Wochenziel: %d Bosse"]):format(g.target) end
    if g.kind == "wbank" then return (L["Wochenziel: %d Gold in die Gildenbank"]):format(g.target) end
    if g.kind == "mats" then return (L["Wochenziel: %d Materialien in die Gildenbank"]):format(g.target) end
    return L["Eigenes Ziel"]
end

---------------------------------------------------------------------
-- Senden / Anwenden (neuere Version gewinnt)
---------------------------------------------------------------------
local function Send(g, target)
    if g.id == DEFAULT_ID then return end
    ns.Queue("GOL", target, g.id, g.ver, g.kind, g.target, g.param or 0, g.progress or 0, g.deleted and 1 or 0, g.title or "",
        g.reward or "")
end

local function Count()
    local n = 0
    for _, g in pairs(DB()) do if not g.deleted then n = n + 1 end end
    return n
end

local function Apply(id, ver, kind, target, param, progress, deleted, title, reward)
    local g = DB()[id]
    if g and ver <= g.ver then return false end
    if not g and (deleted or Count() >= MAX_GOALS) then return false end
    g = g or { id = id }
    g.ver, g.kind, g.target, g.param, g.progress, g.deleted, g.title = ver, kind, target, param, progress, deleted, title
    g.reward = WEEKLY[kind] and reward ~= "" and reward or nil
    DB()[id] = g
    return true
end

-- Vorgabe, solange die Gildenleitung kein Wochenziel festgelegt hat (nur auf diesem PC, nie gesendet)
local function HasOfficerWeekly()
    for _, g in pairs(DB()) do if g.title and not g.deleted and WEEKLY[g.kind] then return true end end
    return false
end
function Goals.Default()
    if not WeeklyOn() or HasOfficerWeekly() then return nil end
    local t = ns.GuildTable("goalDefault")
    t.id, t.kind, t.target, t.ver, t.default = DEFAULT_ID, "wdungeons", 10, 0, true
    t.title = L["Gemeinsam durch die Dungeons"]
    return t
end

-- Alle aktiven Ziele (mit Vorgabe)
local function All()
    local list = {}
    for _, g in pairs(DB()) do if g.title and not g.deleted then list[#list + 1] = g end end
    local d = Goals.Default()
    if d then list[#list + 1] = d end
    return list
end

-- Belohnung eines Wochenziels: Ehrentitel für das fleißigste Mitglied, Eintrag im Verlauf und –
-- wenn der Client das Ziel offen gesehen hat – Meilenstein-Meldung
local function Reward(g, week, loud)
    -- Materialien: nur die Summe, nie der Name des Einzahlers
    local top = ns.Weekly and WEEKLY[g.kind] ~= "gold" and g.kind ~= "mats" and ns.Weekly.Top(WEEKLY[g.kind], 1)[1]
    local honor = Clean(g.reward or "", 30)
    if honor == "" then honor = L["Held der Woche"] end
    g.honors = type(g.honors) == "table" and g.honors or {}
    local last = g.honors[#g.honors]
    if not (last and last.week == week) then
        g.honors[#g.honors + 1] = { week = week, name = top and top.name or nil, title = honor }
        while #g.honors > MAX_HONORS do table.remove(g.honors, 1) end
    end
    local value = top and ("%s: %s"):format(honor, Ambiguate(top.name, "guild")) or nil
    if ns.AddLog then ns.AddLog("WGOAL", g.title, value) end
    if not loud then return end
    local text = top and (L["Wochenziel geschafft! Ehrentitel „%s“: %s"]):format(honor, Ambiguate(top.name, "guild"))
        or L["Wochenziel geschafft!"]
    ns.Print(("|cff40ff40%s|r %s – %s"):format(L["Gildenziel erreicht:"], g.title, text))
    if GuildPrideDB.popup and ns.ShowMilestonePopup then ns.ShowMilestonePopup(g.title, text, "WGOAL", 0) end
    if ns.PlayMilestoneSound then ns.PlayMilestoneSound() elseif GuildPrideDB.sound then PlaySound(SOUNDKIT.READY_CHECK) end
    if CanManage() and ns.Discord then
        ns.Discord.Post((ns.IS_GERMAN and "Meilenstein: Wochenziel erreicht – %s" or "Milestone: weekly goal reached – %s"):format(g.title))
    end
end
Goals.Reward = Reward   -- für Tests

-- Erreicht? Gefeiert (und von Offizieren an Discord gemeldet) wird nur, wenn
-- dieser Client das Ziel in dieser Sitzung noch offen gesehen hat – sonst
-- gäbe es nach jedem Login oder beim ersten Abgleich alte Erfolgsmeldungen.
local seenOpen = {}
local function CheckDone()
    local week = WeekId()
    for _, g in ipairs(All()) do
        local reached = Goals.Progress(g) >= g.target
        if WEEKLY[g.kind] then
            -- Wochenziele beginnen mit jeder Woche neu
            if g.doneWeek ~= week then g.doneAt = nil end
            if not reached then
                seenOpen[g.id] = true
            elseif g.doneWeek ~= week and WeeklyOn() then
                g.doneWeek, g.doneAt = week, Now()
                Reward(g, week, seenOpen[g.id] == true)
            end
        elseif not reached then
            seenOpen[g.id] = true
            if g.doneAt and g.kind == "manual" then g.doneAt = nil end   -- von Hand zurückgesetzt
        elseif not g.doneAt then
            g.doneAt = Now()
            if seenOpen[g.id] then
                ns.Print((L["|cff40ff40Gildenziel erreicht:|r %s"]):format(g.title))
                if GuildPrideDB.sound then PlaySound(SOUNDKIT.READY_CHECK) end
                if CanManage() and ns.Discord then
                    ns.Discord.Post((ns.IS_GERMAN and "Meilenstein: Gildenziel erreicht – %s" or "Milestone: guild goal reached – %s"):format(g.title))
                end
            end
        end
    end
end
Goals.CheckDone = CheckDone

ns.On("GOL", function(payload, sender)
    if sender == Me() then return end
    local a = { strsplit(SEP, payload) }
    local id, ver, kind = Clean(a[1], 80), ns.Stamp(a[2]), a[3]
    local target = ns.Num(a[4], 1, 100000)
    if id == "" or ver == 0 or not KINDS[kind] or not target then return end
    -- Ein Ziel gehört dem, dessen Name vorne in der ID steht; angelegt nur von Offizieren
    local author = id:match("^(.+)%-%d+%-%d+$")
    if not author or not ns.IsOfficerName(author) then return end
    if not ns.IsOfficerName(sender) and not ns.Confirmed("GOL\030" .. payload, sender) then return end
    local title = Clean(a[8], 60)
    if title == "" then return end
    if Apply(id, ver, kind, target, ns.Num(a[5], 0, 1000) or 0, ns.Num(a[6], 0, 100000) or 0, a[7] == "1", title,
        Clean(a[9], 30)) then
        CheckDone()
        if ns.RefreshUI then ns.RefreshUI() end
    end
end)

ns.On("GOQ", function(_, sender)
    if sender == Me() then return end
    C_Timer.After(math.random() * 4, function()
        for _, g in pairs(DB()) do if g.title then Send(g, sender) end end
    end)
end)

---------------------------------------------------------------------
-- Aktionen (nur Offiziere)
---------------------------------------------------------------------
-- reward: Ehrentitel für das fleißigste Mitglied (nur Wochenziele)
function Goals.Create(title, kind, target, param, reward)
    if not CanManage() then return end
    title = Clean(strtrim(title or ""), 60)
    target = ns.Num(target, 1, 100000)
    if title == "" or not KINDS[kind] or not target then return false end
    if kind == "wbank" and not (ns.Weekly and ns.Weekly.BankGold()) then return false end
    local id = Me() .. "-" .. Now() .. "-" .. math.random(1000, 9999)
    if not Apply(id, Now(), kind, target, ns.Num(param, 0, 1000) or 0, 0, false, title, Clean(strtrim(reward or ""), 30)) then return false end
    if kind == "wbank" then DB()[id].progress = math.min(target, ns.Weekly.BankGold() or 0) end
    Send(DB()[id])
    CheckDone()
    if ns.RefreshUI then ns.RefreshUI() end
    return true
end

local function Change(g, fn)
    if not CanManage() or g.id == DEFAULT_ID then return end
    fn(g)
    g.ver = math.max(Now(), g.ver + 1)
    Send(g)
    CheckDone()
    if ns.RefreshUI then ns.RefreshUI() end
end
function Goals.Step(g, d) Change(g, function(x) x.progress = math.max(0, math.min(x.target, (x.progress or 0) + d)) end) end
function Goals.Delete(g) Change(g, function(x) x.deleted = true end) end

-- Gildenbank-Protokoll gelesen (Guild/GuildPrideBank.lua): Offiziere setzen den Stand der Gold-Wochenziele
function Goals.BankRead()
    if not CanManage() or not ns.Weekly then return end
    local gold = ns.Weekly.BankGold()
    if not gold then return end
    for _, g in pairs(DB()) do
        if g.kind == "wbank" and g.title and not g.deleted then
            local p = math.min(g.target, gold)
            if p ~= Goals.Progress(g) or not ns.Weekly.SameWeek(g.ver) then Change(g, function(x) x.progress = p end) end
        end
    end
end

-- Vorlagen für Offiziere: { Titel, Art, Ziel, Ehrentitel }
function Goals.Presets()
    local list = {
        { L["Dungeonwoche"], "wdungeons", 20, L["Dungeonmeister"] },
        { L["Bossjagd"], "wbosses", 60, L["Bossjäger"] },
    }
    if ns.Weekly and ns.Weekly.BankGold() then list[#list + 1] = { L["Gildenkasse"], "wbank", 100, L["Schatzmeister"] } end
    return list
end

-- Zusatz für Wochenziele: wer vorne liegt bzw. der letzte Ehrentitel
function Goals.WeekNote(g)
    if not WEEKLY[g.kind] then return "" end
    local h = type(g.honors) == "table" and g.honors[#g.honors]
    if g.doneAt and h and h.name then return (L["Ehrentitel „%s“: %s"]):format(h.title or "", Ambiguate(h.name, "guild")) end
    if WEEKLY[g.kind] == "gold" or not ns.Weekly then return "" end
    local parts = {}
    for _, t in ipairs(ns.Weekly.Top(WEEKLY[g.kind], 3)) do parts[#parts + 1] = ("%s (%d)"):format(Ambiguate(t.name, "guild"), t.value) end
    return #parts > 0 and (L["Vorne: %s"]):format(table.concat(parts, ", ")) or ""
end

-- Offene zuerst (nach Fortschritt), erreichte danach
function Goals.List()
    local list = All()
    table.sort(list, function(a, b)
        local da, db = a.doneAt and true or false, b.doneAt and true or false
        if da ~= db then return not da end
        local pa, pb = Goals.Progress(a) / a.target, Goals.Progress(b) / b.target
        if pa ~= pb then return pa > pb end
        return a.id < b.id
    end)
    return list
end

---------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
local started, lastCheck = false, 0
ev:SetScript("OnEvent", function(_, event)
    if not GuildPrideDB or not IsInGuild() then return end
    if event == "PLAYER_ENTERING_WORLD" then
        if started then return end
        started = true
        C_Timer.After(45, function() if IsInGuild() then ns.Queue("GOQ", nil, "1") end end)
    end
end)
-- Ziele prüfen, höchstens alle 30 Sekunden (über ns.OnRoster gebremst)
ns.OnRoster(function()
    if not GuildPrideDB or not IsInGuild() then return end
    if GetTime() - lastCheck > 30 then
        lastCheck = GetTime()
        CheckDone()
    end
end)

---------------------------------------------------------------------
-- Reiter "Ziele"
---------------------------------------------------------------------
if not ns.AddTab then return end
local page = ns.AddTab(L["Ziele"], 65)

-- Leiste für alle: eigener Beitrag zur Woche
local bar = CreateFrame("Frame", nil, page)
bar:SetPoint("TOPLEFT", 0, 0); bar:SetPoint("TOPRIGHT", 0, 0); bar:SetHeight(26)
local weekText = bar:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
weekText:SetPoint("LEFT", 8, 0); weekText:SetWidth(460); weekText:SetJustifyH("LEFT"); weekText:SetWordWrap(false)

-- Anlegen (nur Offiziere)
local form = CreateFrame("Frame", nil, page)
form:SetPoint("TOPLEFT", 0, -28); form:SetPoint("TOPRIGHT", 0, -28); form:SetHeight(84)
local KIND_ORDER = { "members", "level", "manual", "wdungeons", "wbosses", "wbank", "mats" }
local KIND_LABEL = { members = L["Mitgliederzahl"], level = L["Spieler auf Stufe"], manual = L["Eigenes Ziel"],
    wdungeons = L["Woche: Dungeonläufe"], wbosses = L["Woche: Bosse"], wbank = L["Woche: Gold (Bank)"], mats = L["Woche: Materialien"] }
local newKind = "manual"

local function Box(w, x, maxLetters, numeric, y)
    local b = CreateFrame("EditBox", nil, form, "InputBoxTemplate")
    b:SetSize(w, 22); b:SetPoint("TOPLEFT", x, y or -24)
    b:SetAutoFocus(false); b:SetMaxLetters(maxLetters)
    if numeric then b:SetNumeric(true) end
    b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return b
end
local function Label(x, text, y)
    local fs = form:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    fs:SetPoint("TOPLEFT", x, y or -8); fs:SetText(text)
    return fs
end
Label(10, L["Neues Ziel"])
local titleBox = Box(220, 12, 60)
Label(244, L["Art"])
local kindBtn = CreateFrame("Button", nil, form, "UIPanelButtonTemplate")
kindBtn:SetSize(140, 22); kindBtn:SetPoint("TOPLEFT", 240, -24)
Label(390, L["Ziel"])
local targetBox = Box(50, 392, 6, true)
local levelLabel = Label(452, L["Stufe"])
local levelBox = Box(40, 454, 3, true)
local bCreate = CreateFrame("Button", nil, form, "UIPanelButtonTemplate")
bCreate:SetSize(100, 22); bCreate:SetPoint("TOPLEFT", 504, -24); bCreate:SetText(L["Anlegen"])
-- zweite Zeile: Ehrentitel der Wochenziele und Vorlagen
local rewardLabel = Label(10, L["Ehrentitel (Wochenziele)"], -52)
local rewardBox = Box(160, 12, 30, false, -68)
local bPreset = CreateFrame("Button", nil, form, "UIPanelButtonTemplate")
bPreset:SetSize(110, 22); bPreset:SetPoint("TOPLEFT", 186, -68); bPreset:SetText(L["Vorlage …"])
local presetHint = form:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
presetHint:SetPoint("TOPLEFT", 306, -66); presetHint:SetWidth(300); presetHint:SetJustifyH("LEFT")
presetHint:SetText(L["Wochenziele beginnen mit jedem Wochenreset neu. Belohnung: Ehrentitel für das fleißigste Mitglied und ein Eintrag im Verlauf."])
if ns.SkinButton then ns.Try(ns.SkinButton, kindBtn); ns.Try(ns.SkinButton, bCreate); ns.Try(ns.SkinButton, bPreset) end

-- Gold-Wochenziele nur, wenn es eine Gildenbank mit lesbarem Protokoll gibt
local function KindAvailable(k) return k ~= "wbank" or (ns.Weekly ~= nil and ns.Weekly.BankGold() ~= nil) end
local function ShowKind()
    kindBtn:SetText(KIND_LABEL[newKind])
    levelLabel:SetShown(newKind == "level"); levelBox:SetShown(newKind == "level")
    local weekly = WEEKLY[newKind] ~= nil
    rewardLabel:SetShown(weekly); rewardBox:SetShown(weekly)
    if newKind == "members" and titleBox:GetText() == "" then titleBox:SetText(L["Gilde wächst"]) end
end
kindBtn:SetScript("OnClick", function()
    for _ = 1, #KIND_ORDER do
        for i, k in ipairs(KIND_ORDER) do
            if k == newKind then newKind = KIND_ORDER[i % #KIND_ORDER + 1]; break end
        end
        if KindAvailable(newKind) then break end
    end
    ShowKind()
end)
local presetAt = 0
bPreset:SetScript("OnClick", function()
    local list = Goals.Presets()
    presetAt = presetAt % #list + 1
    local p = list[presetAt]
    titleBox:SetText(p[1]); newKind = p[2]; targetBox:SetText(tostring(p[3])); rewardBox:SetText(p[4])
    ShowKind()
end)
bCreate:SetScript("OnClick", function()
    local ok = Goals.Create(titleBox:GetText(), newKind, tonumber(targetBox:GetText()), tonumber(levelBox:GetText()),
        WEEKLY[newKind] and rewardBox:GetText() or nil)
    if ok then
        titleBox:SetText(""); targetBox:SetText(""); levelBox:SetText(""); rewardBox:SetText("")
        titleBox:ClearFocus(); targetBox:ClearFocus(); levelBox:ClearFocus(); rewardBox:ClearFocus()
    else
        ns.Print(L["Bitte Titel und Zielwert angeben (bei „Spieler auf Stufe“ auch die Stufe)."])
    end
end)
ShowKind()

local scroll = ns.NewScroll(page)
scroll:SetPoint("BOTTOMRIGHT", -26, 0)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(620, 10)
scroll:SetScrollChild(content)
local empty = page:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
empty:SetPoint("TOP", 0, -140); empty:SetWidth(560)

local WeekNote = Goals.WeekNote

local function RowTooltip(r)
    local g = r.goal
    if not g then return end
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    GameTooltip:SetText(g.title, 1, 1, 1)
    GameTooltip:AddLine(Goals.Describe(g), 0.8, 0.8, 0.8)
    if WEEKLY[g.kind] then
        if g.default then GameTooltip:AddLine(L["Vorgabe, solange die Gildenleitung kein Wochenziel festlegt."], 0.6, 0.8, 1, true) end
        if g.kind == "wbank" then
            GameTooltip:AddLine(L["Der Stand kommt aus dem Gildenbank-Protokoll, sobald ein Offizier die Gildenbank öffnet."], 0.7, 0.7, 0.7, true)
        elseif ns.Weekly then
            GameTooltip:AddLine(L["Gezählt werden besiegte Bosse; ein Dungeonlauf zählt beim ersten Boss (dieselbe Instanz höchstens einmal in 90 Min.). Nur Mitglieder mit GuildPride."], 0.7, 0.7, 0.7, true)
            for _, t in ipairs(ns.Weekly.Top(WEEKLY[g.kind], 5)) do
                GameTooltip:AddDoubleLine(Ambiguate(t.name, "guild"), tostring(t.value), 1, 1, 1, 1, 0.82, 0)
            end
        end
        for i = #(g.honors or {}), math.max(1, #(g.honors or {}) - 4), -1 do
            local h = g.honors[i]
            GameTooltip:AddLine((L["Woche vom %s: %s – %s"]):format(ns.FormatDay(h.week), h.title or "", h.name and Ambiguate(h.name, "guild") or "–"),
                0.94, 0.78, 0.55)
        end
    end
    GameTooltip:Show()
end

local rows = {}
local ROW_H = 54
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, content)
    r:SetSize(620, ROW_H - 6)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); ns.DarkBg(r.bg, 0.35)
    r.title = r:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
    r.title:SetPoint("TOPLEFT", 10, -6)
    r.kind = r:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    r.kind:SetPoint("LEFT", r.title, "RIGHT", 8, 0)
    r.bar = CreateFrame("StatusBar", nil, r)
    r.bar:SetSize(380, 12); r.bar:SetPoint("BOTTOMLEFT", 10, 8)
    r.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    r.barBg = r.bar:CreateTexture(nil, "BACKGROUND"); r.barBg:SetAllPoints(); r.barBg:SetColorTexture(0.2, 0.16, 0.14, 1)
    r.value = r:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    r.value:SetPoint("LEFT", r.bar, "RIGHT", 10, 0)
    r.note = r:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    r.note:SetPoint("TOPRIGHT", -84, -6); r.note:SetWidth(220); r.note:SetJustifyH("RIGHT"); r.note:SetWordWrap(false)
    r:EnableMouse(true)
    r:SetScript("OnEnter", RowTooltip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local function B(label, w)
        local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        b:SetSize(w, 20); b:SetText(label)
        if ns.SkinButton then ns.Try(ns.SkinButton, b) end
        return b
    end
    r.del = B(L["Löschen"], 70); r.del:SetPoint("RIGHT", -6, 0)
    r.plus = B("+1", 34); r.plus:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
    r.minus = B("−1", 34); r.minus:SetPoint("RIGHT", r.plus, "LEFT", -4, 0)
    rows[i] = r
    return r
end

StaticPopupDialogs["GUILDPRIDE_DELETE_GOAL"] = {
    text = L["Gildenziel \"%s\" wirklich löschen?"],
    button1 = YES, button2 = NO,
    OnAccept = function(_, g) Goals.Delete(g) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function page:Refresh()
    local officer = CanManage()
    form:SetShown(officer)
    weekText:SetText(WeeklyOn() and ns.Weekly.MineText() or L["Wochenziele sind aus (Einstellungen › Gilde)."])
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", 0, officer and -114 or -30)
    scroll:SetPoint("BOTTOMRIGHT", -26, 0)
    local list = Goals.List()
    local ember = ns.Theme and ns.Theme().ember or { 0.9, 0.5, 0.2 }
    for i, g in ipairs(list) do
        local r = Row(i)
        local p = Goals.Progress(g)
        r.goal = g
        r.title:SetText(g.title)
        r.kind:SetText(Goals.Describe(g) .. (g.default and ("  |cff8cc8ff" .. L["Vorgabe"] .. "|r") or "")
            .. (g.doneAt and ("  |cff40ff40" .. (L["erreicht am %s"]):format(ns.FormatDay(g.doneAt)) .. "|r") or ""))
        r.note:SetText(WeekNote(g))
        r.bar:SetMinMaxValues(0, g.target); r.bar:SetValue(p)
        if g.doneAt then r.bar:SetStatusBarColor(0.25, 0.8, 0.3) else r.bar:SetStatusBarColor(ember[1], ember[2], ember[3]) end
        r.value:SetText(("%d / %d  |cff999999(%d %%)|r"):format(p, g.target, math.floor(p / g.target * 100)))
        r.del:SetShown(officer and not g.default)
        r.plus:SetShown(officer and g.kind == "manual"); r.minus:SetShown(officer and g.kind == "manual")
        r.plus:SetScript("OnClick", function() Goals.Step(g, 1) end)
        r.minus:SetScript("OnClick", function() Goals.Step(g, -1) end)
        r.del:SetScript("OnClick", function() ns.Popup("GUILDPRIDE_DELETE_GOAL", g.title, nil, g) end)
        r:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(10, #list * ROW_H))
    empty:SetShown(#list == 0)
    empty:SetText(officer and L["Noch keine Gildenziele. Lege oben das erste an, z. B. „Geschmolzener Kern besiegt“ (Eigenes Ziel, Ziel 1)."]
        or L["Noch keine Gildenziele. Die Gildenleitung kann welche anlegen."])
end

-- Eigene Einzahlung für Materialziele (von Hand gemeldet)
function Goals.Donate(n)
    local ok = ns.Weekly and ns.Weekly.Donate(n)
    if ok then
        CheckDone()
        if ns.RefreshUI then ns.RefreshUI() end
    end
    return ok and true or false
end

ns.Command({ "einzahlen", "donate" }, function(rest)
    local n = tonumber(strtrim(rest or ""))
    if not n or n < 1 then
        ns.Print(L["Bitte eine Zahl angeben, z. B. /gp einzahlen 40"])
        return
    end
    if not Goals.Donate(math.floor(n)) then
        ns.Print(L["Einzahlung nicht gemeldet: Die Wochenziele müssen eingeschaltet und du in einer Gilde sein."])
        return
    end
    ns.Print((L["%d Materialien gemeldet."]):format(math.floor(n)))
    if not (ns.Weekly and ns.Weekly.Shares()) then
        ns.Print(L["Die Zahl bleibt bei dir, bis du unter Komfort „Materialien“ einschaltest."])
    end
end)
