-- GuildPride: Quest-Helfer rund um das Questbuch
--   /gp questlog  Questlog aufräumen: grau, zu schwer, Gruppe nötig. Abbrechen nur per Klick und Rückfrage.
--   /gp abgabe    Abgabe-Runde: wo du fertige Quests abgibst, in kurzer Reihenfolge, mit Wegpunkten
--   questNear     Hinweis, wenn ein Questgeber von deiner To-Do-Liste in der Nähe steht
--   questReward   Markierung an der besten Belohnung im Questfenster (gewählt wird nichts)
-- Dazu merkt sich GuildPride Belohnungen, die in den Daten fehlen (B.LearnReward, GuildPrideQuestBook.lua).
-- Gesendet wird hier nichts; Belohnungen teilt auf Wunsch Quests/GuildPrideQuestShare.lua.
local _, ns = ...
local L = ns.L
local B = ns.QuestBook

local H = {}
ns.QuestHelp = H

local function Opt(key)
    return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false and (not ns.TierAllows or ns.TierAllows("solo"))
end
local function Number(v) return type(v) == "number" and not ns.IsSecret(v) and v or nil end

---------------------------------------------------------------------
-- Questlog lesen und einteilen
---------------------------------------------------------------------
-- Ab hier ist eine Quest grau (Classic-Regel): höchste graue Queststufe
function H.GreyLevel(level)
    if level <= 5 then return 0 end
    if level <= 39 then return level - 5 - math.floor(level / 10) end
    if level <= 59 then return level - 1 - math.floor(level / 5) end
    return level - 9
end

-- e = { id, name, level, group (empfohlene Spieler), complete, trivial (Angabe des Spiels oder nil), dungeon }
-- → "done", "grey", "hard", "group" oder "ok"
function H.Kind(e, level)
    if e.complete then return "done" end
    local grey = e.trivial
    if grey == nil then grey = (e.level or 0) > 0 and e.level <= H.GreyLevel(level) end
    if grey then return "grey" end
    if (e.level or 0) >= level + 5 then return "hard" end
    if (e.group or 0) > 1 or e.dungeon then return "group" end
    return "ok"
end

local ORDER = { grey = 1, hard = 2, group = 3, done = 4, ok = 5 }
function H.Sort(list, level)
    for _, e in ipairs(list) do e.kind = H.Kind(e, level) end
    table.sort(list, function(a, b)
        if a.kind ~= b.kind then return ORDER[a.kind] < ORDER[b.kind] end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.id < b.id
    end)
    return list
end

function H.Read()
    local Q, out = C_QuestLog, {}
    if not (Q and Q.GetInfo and Q.GetNumQuestLogEntries) then return out end
    for i = 1, Number(Q.GetNumQuestLogEntries()) or 0 do
        local q = Q.GetInfo(i)
        if type(q) == "table" and not q.isHeader and not q.isHidden and (Number(q.questID) or 0) > 0 then
            local e = { id = q.questID, name = q.title, level = Number(q.level) or 0, group = Number(q.suggestedGroup) or 0, dungeon = B.IsDungeon(q.questID) }
            if Q.IsComplete then e.complete = Q.IsComplete(q.questID) == true end
            if Q.IsQuestTrivial then
                local t = Q.IsQuestTrivial(q.questID)
                if type(t) == "boolean" then e.trivial = t end
            end
            out[#out + 1] = e
        end
    end
    return out
end

---------------------------------------------------------------------
-- Fenster: Questlog aufräumen
---------------------------------------------------------------------
local TEXT = {
    grey = "|cff999999" .. L["grau, bringt kaum noch Erfahrung"] .. "|r",
    hard = "|cffff6060" .. L["zu schwer"] .. "|r",
    group = "|cffff9933" .. L["Gruppe nötig"] .. "|r",
    done = "|cff40ff40" .. L["fertig, abgeben"] .. "|r",
    ok = "",
}

-- Eine Quest abbrechen (nur aus der Rückfrage). true, wenn das Spiel sie als gewählt bestätigt hat.
function H.Abandon(id)
    local Q = C_QuestLog
    if not (Q and Q.SetSelectedQuest and Q.GetSelectedQuest and Q.SetAbandonQuest and Q.AbandonQuest) or not B.InLog(id) then return false end
    if Q.CanAbandonQuest and Q.CanAbandonQuest(id) == false then
        ns.Print(L["Diese Quest lässt sich nicht abbrechen."])
        return false
    end
    local old = Q.GetSelectedQuest()
    Q.SetSelectedQuest(id)
    -- nie eine andere Quest treffen
    if Q.GetSelectedQuest() ~= id then return false end
    Q.SetAbandonQuest()
    Q.AbandonQuest()
    if type(old) == "number" and old > 0 and old ~= id and B.InLog(old) then Q.SetSelectedQuest(old) end
    return true
end

StaticPopupDialogs["GUILDPRIDE_ABANDON_QUEST"] = {
    text = L["Quest „%s“ wirklich abbrechen? Fortschritt und Questgegenstände gehen verloren."],
    button1 = YES, button2 = NO,
    OnAccept = function(_, id) H.Abandon(id) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function RowButton(win, label, fn)
    for i, r in ipairs(win.rows) do
        r.text:ClearAllPoints()
        r.text:SetPoint("LEFT", 4, 0)
        r.text:SetWidth(r:GetWidth() - 130)
        local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        b:SetSize(120, 18)
        b:SetPoint("RIGHT", 0, 0)
        b:SetText(label)
        if ns.SkinButton then ns.SkinButton(b) end
        b:SetScript("OnClick", function()
            local e = win.list and win.list[i + win.offset]
            if e then fn(e) end
        end)
        r.button = b
    end
    local paint = win.Paint
    function win:Paint()
        paint(self)
        for i, r in ipairs(self.rows) do
            local e = self.list and self.list[i + self.offset]
            r.button:SetShown(e ~= nil and (not self.canPress or self.canPress(e)))
        end
    end
end

local logWin
function H.RefreshLog()
    if not logWin or not logWin:IsShown() then return end
    local level = Number(UnitLevel("player")) or 1
    logWin.list = H.Sort(H.Read(), level)
    local lines, n = {}, 0
    for _, e in ipairs(logWin.list) do
        if e.kind == "grey" or e.kind == "hard" then n = n + 1 end
        lines[#lines + 1] = ("|cffffd100[%d]|r %s  %s"):format(e.level or 0, tostring(e.name), TEXT[e.kind])
    end
    local max = C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and Number(C_QuestLog.GetMaxNumQuestsCanAccept())
    logWin.sub:SetText((L["%d Quests im Log%s · %d davon grau oder zu schwer. Abbrechen fragt immer nach."]):format(#lines, max and (" / " .. max) or "", n))
    logWin:SetLines(lines)
end
function H.OpenLog()
    if not logWin then
        logWin = ns.ListWindow({ name = "GuildPrideQuestLog", title = L["Questlog aufräumen"], rows = 16, width = 620, empty = L["Dein Questlog ist leer."] })
        RowButton(logWin, L["Quest abbrechen"], function(e) StaticPopup_Show("GUILDPRIDE_ABANDON_QUEST", tostring(e.name), nil, e.id) end)
        logWin.canPress = function(e) return e.kind ~= "done" end
    end
    logWin:SetShown(not logWin:IsShown())
    logWin.offset = 0
    H.RefreshLog()
end

---------------------------------------------------------------------
-- Abgabe-Runde
---------------------------------------------------------------------
-- list: Einträge aus H.Read(); → { { name, map, x, y (Prozent), quests = { ids } } }, { Quests ohne bekannten Ort }
function H.Stops(list)
    local out, by, unknown = {}, {}, {}
    for _, e in ipairs(list) do
        if e.complete then
            local p = B.End(e.id)
            if p and p.map then
                local key = p.map .. "|" .. (p.id or p.name) .. (p.object and "o" or "")
                local s = by[key]
                if not s then
                    s = { name = p.name, map = p.map, x = p.x, y = p.y, quests = {} }
                    by[key], out[#out + 1] = s, s
                end
                s.quests[#s.quests + 1] = e.id
            else
                unknown[#unknown + 1] = e.id
            end
        end
    end
    return out, unknown
end

-- Immer zum nächsten Ort. here = { map, x, y (0–1) }; world(map, x, y) -> Kontinent, wx, wy (oder nil)
function H.Order(stops, here, world)
    local function pos(map, x, y)
        if not (map and x and y) then return { map = map } end
        local c, wx, wy = world(map, x, y)
        return { map = map, x = x, y = y, c = c, wx = wx, wy = wy }
    end
    local function dist(a, b)
        if a.c and b.c then
            if a.c ~= b.c then return 1e8 end
            return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2)
        end
        if a.map ~= b.map then return 1e7 end
        if a.x and b.x then return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) * 1000 end
        return 0
    end
    local left, out = {}, {}
    for i, s in ipairs(stops) do left[i] = { s = s, p = pos(s.map, s.x / 100, s.y / 100) } end
    local cur = pos(here and here.map, here and here.x, here and here.y)
    while #left > 0 do
        local best, bd
        for i, e in ipairs(left) do
            local d = dist(cur, e.p)
            if not bd or d < bd then best, bd = i, d end
        end
        local e = table.remove(left, best)
        out[#out + 1] = e.s
        cur = e.p
    end
    return out
end

local function World(map, x, y)
    local T = ns.Travel
    if T and T.ToWorld then return T.ToWorld(map, x, y) end
end
function H.Round()
    local stops, unknown = H.Stops(H.Read())
    local R = ns.LevelRoute
    return H.Order(stops, R and R.Here and R.Here(), World), unknown
end

local touring = false   -- nach jeder Abgabe den nächsten Wegpunkt setzen
local function Go(s, open)
    local N = ns.CraftNPC
    if N and N.Waypoint then N.Waypoint(s.map, s.x / 100, s.y / 100, s.name) end
    if open and N and N.OpenMap then N.OpenMap(s.map) end
    ns.Print((L["Wegpunkt: %s – %s"]):format(s.name, ("%s %.1f, %.1f"):format(B.MapName(s.map) or "?", s.x, s.y)))
end

local turnWin
function H.RefreshTurnIn()
    if not turnWin or not turnWin:IsShown() then return end
    local stops, unknown = H.Round()
    local list, lines = {}, {}
    for i, s in ipairs(stops) do
        local names = {}
        for k, id in ipairs(s.quests) do names[k] = B.Name(id) end
        list[#list + 1] = s
        lines[#lines + 1] = ("|cffffd100%d. %s|r  %s  |cff999999%s|r"):format(i, s.name, B.MapName(s.map) or "", table.concat(names, ", "))
    end
    for _, id in ipairs(unknown) do
        list[#list + 1] = { unknown = true }
        lines[#lines + 1] = ("|cff999999%s: %s|r"):format(B.Name(id), L["Abgabeort unbekannt"])
    end
    turnWin.list = list
    turnWin:SetLines(lines)
end
function H.OpenTurnIn()
    if not turnWin then
        turnWin = ns.ListWindow({ name = "GuildPrideTurnIn", title = L["Abgabe-Runde"], rows = 10, width = 620,
            sub = L["Fertige Quests, der nächste Ort zuerst. „Start“ setzt nach jeder Abgabe den nächsten Wegpunkt."],
            empty = L["Gerade ist keine Quest fertig."] })
        RowButton(turnWin, L["Wegpunkt"], function(s) if not s.unknown then Go(s, true) end end)
        turnWin.canPress = function(s) return not s.unknown end
        local b = CreateFrame("Button", nil, turnWin, "UIPanelButtonTemplate")
        b:SetSize(140, 22)
        b:SetPoint("TOPLEFT", 14, turnWin.bottomY)
        b:SetText(L["Start"])
        if ns.SkinButton then ns.SkinButton(b) end
        b:SetScript("OnClick", function()
            local s = H.Round()[1]
            touring = s ~= nil
            if s then Go(s, true) end
        end)
    end
    turnWin:SetShown(not turnWin:IsShown())
    turnWin.offset = 0
    H.RefreshTurnIn()
end
function H.NextStop()
    if not touring then return end
    local stops = H.Round()
    if stops[1] then Go(stops[1]) else touring = false; ns.Print(L["Abgabe-Runde fertig."]) end
end

-- Tagesplaner
function H.PlannerRows(add)
    local stops = H.Round()
    local n = 0
    for _, s in ipairs(stops) do n = n + #s.quests end
    if n == 0 then return end
    add({ prio = 20, kind = "quest", text = (L["Quests abgeben: %d"]):format(n), sub = stops[1].name, click = function() H.OpenTurnIn() end })
end

---------------------------------------------------------------------
-- Hinweis beim Vorbeilaufen
---------------------------------------------------------------------
H.NEAR = 60   -- Yards
-- Questgeber deiner To-Do-Liste, bei denen du jetzt etwas annehmen kannst: { { name, map, x, y (0–1), quests } }
function H.Pinned(me)
    local mine = B.Mine()
    local out, by = {}, {}
    if not (next(mine.pinQ) or next(mine.pinC)) then return out end
    local function add(id)
        if not B.Available(id, me) then return end
        local s = B.Start(id)
        if not (s and s.map) then return end
        local key = s.map .. "|" .. (s.id or s.name)
        local g = by[key]
        if not g then
            g = { key = key, name = s.name, map = s.map, x = s.x / 100, y = s.y / 100, quests = {} }
            by[key], out[#out + 1] = g, g
        end
        for _, x in ipairs(g.quests) do if x == id then return end end
        g.quests[#g.quests + 1] = id
    end
    for id in pairs(mine.pinQ) do add(id) end
    for _, z in ipairs(next(mine.pinC) and B.Zones(me) or {}) do
        for _, c in ipairs(z.chains) do
            if mine.pinC[c.key] then for _, id in ipairs(c.ids) do add(id) end end
        end
    end
    return out
end

-- Erster noch nicht gemeldeter Geber in Reichweite; distance(g) -> Yards oder nil
function H.Near(list, told, distance)
    for _, g in ipairs(list) do
        local fresh
        for _, id in ipairs(g.quests) do if not told[id] then fresh = true end end
        local d = fresh and distance(g)
        if d and d <= H.NEAR then return g end
    end
end

local givers, told = nil, {}
function H.Forget() givers = nil end
local function Check()
    if not Opt("questNear") or not (ns.Zettel and ns.Zettel.Distance) then return end
    if InCombatLockdown() or (UnitOnTaxi and UnitOnTaxi("player") == true) or (IsInInstance and IsInInstance() == true) then return end
    if not givers then
        B.Invalidate()
        givers = H.Pinned()
    end
    local g = H.Near(givers, told, ns.Zettel.Distance)
    if not g then return end
    local names = {}
    for i, id in ipairs(g.quests) do
        told[id] = true
        names[i] = B.Name(id)
    end
    local text = (L["In der Nähe: %s – %s"]):format(g.name, table.concat(names, ", "))
    ns.Print(text)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(text, 1, 0.82, 0) end
end
C_Timer.NewTicker(2, function() ns.Try(Check) end)

---------------------------------------------------------------------
-- Beste Belohnung
---------------------------------------------------------------------
-- list = { { up = Treffer des Upgrade-Finders oder nil, sell = Händlerpreis des Stapels } } → Nummer, "up" oder "sell"
function H.Best(list)
    if #list < 2 then return nil end
    local best, kind
    for i, e in ipairs(list) do
        if e.up and (not best or (e.up.pct or 0) > (list[best].up.pct or 0)) then best, kind = i, "up" end
    end
    if best then return best, kind end
    for i, e in ipairs(list) do
        if (e.sell or 0) > 0 and (not best or e.sell > list[best].sell) then best, kind = i, "sell" end
    end
    return best, kind
end

local function Link(kind, i)
    local link = GetQuestItemLink and GetQuestItemLink(kind, i)
    if type(link) ~= "string" or ns.IsSecret(link) then return nil end
    return tonumber(link:match("item:(%d+)"))
end

-- Auswahl im Questfenster; nil, solange das Spiel Gegenstände lädt
function H.Choices()
    local out = {}
    for i = 1, Number(GetNumQuestChoices and GetNumQuestChoices()) or 0 do
        local id = Link("choice", i)
        local name, sell, _
        if id then name, _, _, _, _, _, _, _, _, _, sell = ns.ItemInfo(id) end
        if type(name) ~= "string" then return nil end
        local count
        if GetQuestItemInfo then _, _, count = GetQuestItemInfo("choice", i) end
        out[i] = { id = id, up = ns.Upgrades and ns.Upgrades.Item(id) or nil, sell = (Number(sell) or 0) * math.max(1, Number(count) or 1) }
    end
    return out
end

local marks = {}   -- Knopf -> unser Symbol (nichts in Blizzards Tabellen schreiben)
local function HideMarks() for _, m in pairs(marks) do m:Hide() end end
local function RewardButton(i)
    local f = QuestInfoFrame and QuestInfoFrame.rewardsFrame or QuestInfoRewardsFrame
    local list = type(f) == "table" and f.RewardButtons
    for _, b in ipairs(type(list) == "table" and list or {}) do
        if b.type == "choice" and b:GetID() == i and b:IsShown() then return b end
    end
end
function H.PaintReward(try)
    HideMarks()
    if not Opt("questReward") or not (QuestFrame and QuestFrame:IsShown()) then return end
    local list = H.Choices()
    if not list then
        try = (try or 0) + 1
        if try < 6 then C_Timer.After(0.4, function() ns.Try(H.PaintReward, try) end) end
        return
    end
    local i, kind = H.Best(list)
    local b = i and RewardButton(i)
    if not b then return end
    local m = marks[b]
    if not m then
        m = CreateFrame("Frame", nil, b)
        m:SetSize(20, 20)
        m:SetPoint("TOPRIGHT", 2, 4)
        m:SetFrameLevel(b:GetFrameLevel() + 5)
        m.tex = m:CreateTexture(nil, "OVERLAY")
        m.tex:SetAllPoints()
        m:EnableMouse(false)
        marks[b] = m
    end
    m.tex:SetTexture(kind == "up" and "Interface\\AddOns\\GuildPrideForever\\Media\\Scales\\ArrowUp" or "Interface\\MoneyFrame\\UI-GoldIcon")
    m:Show()
end

-- Belohnungen im Questfenster merken (nur, was die Daten nicht kennen)
-- Volle Erfahrung gibt es bis 5 Stufen über der Quest. Auf der Höchststufe wird Erfahrung zu Gold: dann nichts merken.
function H.Seen(id, xp, money, level)
    local q = ns.QuestData and ns.QuestData.q[id]
    if not q or level >= 60 then return {} end
    local qLevel = q[2] or 0
    return { xp = xp, money = money, full = qLevel > 0 and level <= qLevel + 5 }
end
local function Learn()
    local id = Number(GetQuestID and GetQuestID())
    if not id or id <= 0 then return end
    local function items(kind, n)
        local out = {}
        for i = 1, Number(n) or 0 do
            local item = Link(kind, i)
            if not item then return nil end   -- lädt noch: lieber nichts als die Hälfte
            out[i] = item
        end
        return out
    end
    local r = H.Seen(id, Number(GetRewardXP and GetRewardXP()), Number(GetRewardMoney and GetRewardMoney()), Number(UnitLevel("player")) or 60)
    local it, ch = items("reward", GetNumQuestRewards and GetNumQuestRewards()), items("choice", GetNumQuestChoices and GetNumQuestChoices())
    if it and ch then r.it, r.ch = it, ch end
    B.LearnReward(id, r)
end

---------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "QUEST_DETAIL", "QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, event, id, xp, money)
    if event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
        ns.Try(Learn)
        C_Timer.After(0.05, function() ns.Try(H.PaintReward) end)
        C_Timer.After(1, function() if QuestFrame and QuestFrame:IsShown() then ns.Try(Learn) end end)
        return
    elseif event == "QUEST_FINISHED" then
        HideMarks()
        return
    elseif event == "QUEST_TURNED_IN" then
        C_Timer.After(1.5, function() ns.Try(H.NextStop) end)
    end
    if event ~= "QUEST_LOG_UPDATE" then givers = nil end
    if (logWin and logWin:IsShown()) or (turnWin and turnWin:IsShown()) then
        ns.Debounce("questHelp", 1, function() ns.Try(H.RefreshLog); ns.Try(H.RefreshTurnIn) end)
    end
end)

ns.Command({ "questlog", "logbuch" }, function() H.OpenLog() end)
ns.Command({ "abgabe", "abgeben", "turnin" }, function() H.OpenTurnIn() end)
