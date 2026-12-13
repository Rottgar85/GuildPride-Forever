-- GuildPride: Levelroute-Führer – die Reihenfolge der Levelroute als Pfad aus Quest-Knoten (Fenster: GuildPrideRouteUI.lua)
-- und die Routen-Automatik: Quests der Route beim Ansprechen des Questgebers annehmen, fertige abgeben.
-- Alles baut auf dem auf, was GuildPride schon hat: Questdaten (Quests/GuildPrideQuestData.lua), Questbuch
-- (ns.QuestBook: Voraussetzungen, Erledigtes, Startpunkte, Belohnungen) und die Levelroute (ns.LevelRoute: Gebiete,
-- passende Quests, Reihenfolge nach Entfernung). Hier kommt nur dazu: Knotenpfad, Fortschritt in Prozent,
-- Sperrgründe und die Automatik. Es werden keine Quests erfunden und nichts an andere gesendet.
--
-- Knotenzustände: done (erledigt) · turnin (fertig, abgeben) · active (im Log) · next (jetzt annehmbar) · locked (noch gesperrt)
-- Gespeichert wird je Charakter (GuildPrideDB.routeGuide[Charakter]):
--   recent = zuletzt über die Route erledigte Quests · acc = von der Automatik angenommene Quests · turned = Zähler
-- Schalter: routeAuto (aus ab Werk; Umschalt halten unterdrückt die Automatik). Quest-Abschluss und Belohnung
-- macht immer der Spielserver, GuildPride nimmt nur an und gibt ab – ein Abschluss lässt sich nicht doppelt auslösen.
local ADDON, ns = ...
local L = ns.L

local G = {}
ns.RouteGuide = G

local MAX_STEPS = 9     -- so viele Schritte des Gebiets zeigt der Pfad
local MAX_FOLLOW = 2    -- spätere Teile der Kette des Fokus
local MAX_LOCKED = 3    -- noch gesperrte Quests ab höherer Stufe
local MAX_RECENT = 6
local MAX_ACC = 150
local AUTO_ZONES = 2    -- die Automatik nimmt Quests der obersten Gebiete der Route
local ABOVE = 3

local function Rt() return ns.LevelRoute end
local function Bk() return ns.QuestBook end
local function Data()
    local d = ns.QuestData
    return type(d) == "table" and type(d.q) == "table" and d or { zones = {}, q = {} }
end
local function QLevel(id)
    local q = Data().q[id]
    return q and tonumber(q[2]) or 0
end

function G.Wanted() return Rt() ~= nil and Rt().Wanted() end
function G.AutoOn() return type(GuildPrideDB) == "table" and GuildPrideDB.routeAuto == true end
function G.SetAuto(on)
    if type(GuildPrideDB) == "table" then GuildPrideDB.routeAuto = on and true or false end
end

---------------------------------------------------------------------
-- Gespeichert (je Charakter)
---------------------------------------------------------------------
local function Mine()
    if type(GuildPrideDB) ~= "table" then return { recent = {}, acc = {}, turned = 0 } end
    if type(GuildPrideDB.routeGuide) ~= "table" then GuildPrideDB.routeGuide = {} end
    local me = ns.Me()
    local e = GuildPrideDB.routeGuide[me]
    if type(e) ~= "table" then e = {}; GuildPrideDB.routeGuide[me] = e end
    if type(e.recent) ~= "table" then e.recent = {} end
    if type(e.acc) ~= "table" then e.acc = {} end
    if type(e.turned) ~= "number" then e.turned = 0 end
    return e
end
G.Mine = Mine

local function Remember(list, id, cap)
    for i = #list, 1, -1 do if list[i] == id then table.remove(list, i) end end
    list[#list + 1] = id
    while #list > cap do table.remove(list, 1) end
end

---------------------------------------------------------------------
-- Zustand und Sperrgrund
---------------------------------------------------------------------
local function IsComplete(id)
    local api = C_QuestLog and C_QuestLog.IsComplete
    if not api then return false end
    local ok, v = pcall(api, id)
    return ok and v == true
end

function G.State(id, me)
    local B = Bk()
    if not B then return "locked" end
    if B.Done(id) then return "done" end
    if B.InLog(id) then return IsComplete(id) and "turnin" or "active" end
    return B.Available(id, me) and "next" or "locked"
end

-- Vorquest in der Kette (die Quest davor)
local function PrevInChain(c, id)
    local prev
    for _, qid in ipairs(c and c.ids or {}) do
        if qid == id then return prev end
        prev = qid
    end
end

-- Warum ist die Quest noch gesperrt? → Text
function G.Reason(id, me, c)
    local B, q = Bk(), Data().q[id]
    if not (B and q) then return nil end
    me = me or B.Me()
    if not B.Allowed(type(q[4]) == "string" and q[4] or nil, me) then return L["nicht für diesen Charakter"] end
    local req = tonumber(q[3]) or 0
    if req > (me.level or 1) then return (L["ab Stufe %d"]):format(req) end
    local prev = c and PrevInChain(c, id)
    if prev and not B.Done(prev) then return (L["erst: %s"]):format(B.Name(prev)) end
    for _, pid in ipairs(q.pa or {}) do
        if not B.Done(pid) then return (L["erst: %s"]):format(B.Name(pid)) end
    end
    if q.p then
        for _, pid in ipairs(q.p) do
            if not B.Done(pid) then return (L["erst: %s"]):format(B.Name(pid)) end
        end
    end
    local lvl = QLevel(id)
    if lvl > (me.level or 1) + ABOVE then return (L["empfohlen ab Stufe %d"]):format(lvl) end
    return nil
end

---------------------------------------------------------------------
-- Knoten
---------------------------------------------------------------------
local function Node(id, state, me, extra)
    local B = Bk()
    local q = Data().q[id]
    local n = { id = id, state = state, lvl = QLevel(id), req = q and tonumber(q[3]) or 0, name = B.Name(id) }
    if extra then for k, v in pairs(extra) do n[k] = v end end
    local s = B.Start and B.Start(id)
    if s then n.giver, n.map, n.x, n.y = s.name, s.map, s.x, s.y end
    local xp, money = B.Reward(id, me.level or 1)
    n.xp, n.money = xp or 0, money or 0
    return n
end

-- Quests ab höherer Stufe: je Kette die erste offene, aufsteigend nach Stufe
local function Upcoming(chains, me, n, skip)
    local B, list = Bk(), {}
    for _, c in ipairs(chains or {}) do
        local id = B.ChainNext(c)
        local lvl = id and QLevel(id) or 0
        local q = id and Data().q[id]
        if id and not skip[id] and not B.InLog(id) and q and B.Allowed(type(q[4]) == "string" and q[4] or nil, me)
            and (lvl > (me.level or 1) + ABOVE or (tonumber(q[3]) or 0) > (me.level or 1)) then
            list[#list + 1] = { id = id, lvl = math.max(lvl, tonumber(q[3]) or 0), c = c }
        end
    end
    table.sort(list, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.id < b.id end)
    while #list > n do table.remove(list) end
    return list
end

-- Der Knoten, um den es jetzt geht: fertige Quest zum Abgeben, sonst die nächste zum Annehmen, sonst die im Log
function G.Focus(nodes)
    for _, n in ipairs(nodes) do if n.state == "turnin" then return n end end
    for _, n in ipairs(nodes) do if n.state == "next" then return n end end
    for _, n in ipairs(nodes) do if n.state == "active" then return n end end
end

-- Pfad: { level, nodes, focus, zone = { name, lo, hi, map }, done, total, percent, next (Zahl neuer Quests), empty }
function G.Build(me, here)
    local B, R = Bk(), Rt()
    me = me or (B and B.Me and B.Me()) or { level = 1 }
    local out = { level = me.level or 1, nodes = {}, next = 0 }
    if not (B and R) then out.empty = true; return out end
    local nodes, seen = out.nodes, {}
    local function Add(id, state, extra)
        if seen[id] then return end
        seen[id] = true
        nodes[#nodes + 1] = Node(id, state, me, extra)
    end

    local rec = Mine().recent
    for i = math.max(1, #rec - 1), #rec do
        if rec[i] and B.Done(rec[i]) and Data().q[rec[i]] then Add(rec[i], "done") end
    end

    local plan = R.Plan(me, here)
    local z = plan[1]
    local zones = B.Zones(me)
    if not z then
        out.empty = true
        local all = {}
        for _, zz in ipairs(zones) do for _, c in ipairs(zz.chains) do all[#all + 1] = c end end
        for _, u in ipairs(Upcoming(all, me, MAX_LOCKED + 1, seen)) do
            Add(u.id, "locked", { reason = G.Reason(u.id, me, u.c), c = u.c })
        end
        out.focus = nil
        return out
    end
    out.zone = { name = z.name, lo = z.lo, hi = z.hi, map = z.map, here = z.here }
    local full
    for _, zz in ipairs(zones) do if zz.file == z.file then full = zz break end end
    if full then
        out.done, out.total = B.Count(full.chains)
        out.percent = out.total > 0 and math.floor(out.done * 100 / out.total) or 0
    end

    local first
    for i, s in ipairs(z.steps) do
        if i > MAX_STEPS then break end
        local state = G.State(s.id, me)
        if state == "locked" then state = s.inLog and "active" or "next" end   -- die Levelroute hat es als machbar geführt
        Add(s.id, state, { c = s.c, route = true })
        if state == "next" then out.next = out.next + 1 end
        first = first or s
    end
    out.focus = G.Focus(nodes)

    -- spätere Teile der Kette des Fokus: noch gesperrt, bis die davor erledigt ist
    local fc = out.focus and out.focus.c
    if fc then
        local passed, added = false, 0
        for _, id in ipairs(fc.ids) do
            if id == out.focus.id then passed = true
            elseif passed and not B.Done(id) and added < MAX_FOLLOW then
                Add(id, "locked", { reason = G.Reason(id, me, fc), c = fc })
                added = added + 1
            end
        end
    end
    if full then
        for _, u in ipairs(Upcoming(full.chains, me, MAX_LOCKED, seen)) do
            Add(u.id, "locked", { reason = G.Reason(u.id, me, u.c), c = u.c })
        end
    end
    return out
end

-- Einzelheiten für die Karte des Knotens: { objectives = { Text }, got, need (Ziele gesamt) }
function G.Details(id)
    local out = { objectives = {}, got = 0, need = 0 }
    local api = C_QuestLog and C_QuestLog.GetQuestObjectives
    if not api then return out end
    local ok, list = pcall(api, id)
    if not ok or type(list) ~= "table" then return out end
    for _, o in ipairs(list) do
        if type(o) == "table" and type(o.text) == "string" and not ns.IsSecret(o.text) then
            out.objectives[#out.objectives + 1] = o.text
            local have, need = o.numFulfilled, o.numRequired
            if ns.IsSecret(have) or ns.IsSecret(need) then have, need = nil, nil end
            if have and need and need > 0 then
                out.got = out.got + math.min(have, need); out.need = out.need + need
            elseif o.finished == true then out.got, out.need = out.got + 1, out.need + 1
            else out.need = out.need + 1 end
        end
    end
    return out
end

---------------------------------------------------------------------
-- Automatik: welche Quests gehören zur Route?
---------------------------------------------------------------------
-- Menge der Quests der obersten Gebiete der Route (annehmbare und schon angenommene)
function G.RouteSet(me)
    local R = Rt()
    local set = {}
    if not R then return set end
    local plan = R.Plan(me, R.Here and R.Here() or nil)
    for i = 1, math.min(AUTO_ZONES, #plan) do
        for _, s in ipairs(plan[i].steps) do set[s.id] = true end
    end
    return set
end

local cache, cacheT
local function Route(id)
    local now = GetTime and GetTime() or 0
    if not cache or not cacheT or now - cacheT > 2 then cache, cacheT = G.RouteSet(), now end
    return cache[id] == true
end
function G.Forget() cache = nil end
function G.IsRouteQuest(id) return type(id) == "number" and Route(id) end

local function Shift() return IsShiftKeyDown and IsShiftKeyDown() or false end
local function QoLDoesIt() return type(GuildPrideDB) == "table" and GuildPrideDB.autoQuest == true end
local function Active() return G.Wanted() and G.AutoOn() and not Shift() end
local function QuestId()
    local id = GetQuestID and GetQuestID()
    if type(id) == "number" and not ns.IsSecret(id) and id > 0 then return id end
end

local function Accepted(id) return Mine().acc[id] == true end

local function Detail()
    if not Active() or QoLDoesIt() then return end
    local id = QuestId()
    if not id or not G.IsRouteQuest(id) or (Bk() and Bk().Done(id)) then return end
    if AcceptQuest then
        pcall(AcceptQuest)
        local acc = Mine().acc
        acc[id] = true
        local n = 0
        for _ in pairs(acc) do n = n + 1 end
        if n > MAX_ACC then wipe(acc); acc[id] = true end
    end
end

local function Progress()
    if not Active() or QoLDoesIt() then return end
    local id = QuestId()
    if not id or not (Accepted(id) or G.IsRouteQuest(id)) then return end
    local money = GetQuestMoneyToGet and GetQuestMoneyToGet() or 0
    if IsQuestCompletable and IsQuestCompletable() and (money or 0) == 0 and CompleteQuest then pcall(CompleteQuest) end
end

-- Belohnung: eine oder keine Wahl gleich nehmen; bei mehreren die beste laut Upgrade-Finder oder Händlerpreis
local function Complete(try)
    if not Active() then return end
    local id = QuestId()
    if not id or not (Accepted(id) or G.IsRouteQuest(id)) or not GetQuestReward then return end
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0
    if n <= 1 then
        if not QoLDoesIt() then pcall(GetQuestReward, n == 1 and 1 or nil) end
        return
    end
    local H = ns.QuestHelp
    if not (H and H.Choices and H.Best) then return end
    local list = H.Choices()
    if not list then
        try = (try or 0) + 1
        if try < 6 then C_Timer.After(0.4, function() ns.Try(Complete, try) end) end
        return
    end
    local best = H.Best(list)
    if best then pcall(GetQuestReward, best) end   -- sonst wählst du selbst
end

local function Gossip()
    if not Active() then return end
    local C = C_GossipInfo
    if not C then return end
    if C.GetActiveQuests and C.SelectActiveQuest then
        for _, q in ipairs(C.GetActiveQuests() or {}) do
            if q.isComplete and q.questID and (Accepted(q.questID) or G.IsRouteQuest(q.questID)) then
                C.SelectActiveQuest(q.questID); return
            end
        end
    end
    if QoLDoesIt() then return end
    if C.GetAvailableQuests and C.SelectAvailableQuest then
        for _, q in ipairs(C.GetAvailableQuests() or {}) do
            if q.questID and G.IsRouteQuest(q.questID) and not (Bk() and Bk().Done(q.questID)) then
                C.SelectAvailableQuest(q.questID); return
            end
        end
    end
end

-- Questliste ohne Nummern (alte Gesprächsfenster): nur fertige Quests der Route abgeben, neue über den Titel
local function Greeting()
    if not Active() or QoLDoesIt() then return end
    local B = Bk()
    local set = {}
    for id in pairs(cache or G.RouteSet()) do set[B.Name(id)] = id end
    for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
        local title, complete = GetActiveTitle(i)
        if complete and set[title] and SelectActiveQuest then SelectActiveQuest(i); return end
    end
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        local title = GetAvailableTitle and GetAvailableTitle(i)
        if title and set[title] and not B.Done(set[title]) and SelectAvailableQuest then SelectAvailableQuest(i); return end
    end
end

---------------------------------------------------------------------
-- Meldungen an das Fenster
---------------------------------------------------------------------
local listeners = {}
function G.OnChange(fn) listeners[#listeners + 1] = fn end
local function Notify(kind, id)
    for _, fn in ipairs(listeners) do ns.Try(fn, kind, id) end
end
G.Notify = Notify

local function Turned(id)
    local B = Bk()
    if B and B.Invalidate then B.Invalidate() end
    if type(id) == "number" and Data().q[id] then
        local e = Mine()
        Remember(e.recent, id, MAX_RECENT)
        e.acc[id] = nil
        e.turned = e.turned + 1
    end
    G.Forget()
    Notify("done", id)
end

local function LevelUp(level)
    local B = Bk()
    if B and B.Invalidate then B.Invalidate() end
    G.Forget()
    if not G.Wanted() then return end
    local me = B and B.Me and B.Me() or { level = 1 }
    me.level = tonumber(level) or me.level
    local info = G.Build(me, nil)
    if info.next > 0 then
        ns.Print((L["Levelroute: Stufe %d – %d passende Quests warten auf dich (/gp levelroute)."]):format(me.level, info.next))
    end
    Notify("level", me.level)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "GOSSIP_SHOW", "QUEST_GREETING",
    "QUEST_ACCEPTED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, event, a)
    if event == "QUEST_DETAIL" then ns.Try(Detail)
    elseif event == "QUEST_PROGRESS" then ns.Try(Progress)
    elseif event == "QUEST_COMPLETE" then ns.Try(Complete)
    elseif event == "GOSSIP_SHOW" then ns.Try(Gossip)
    elseif event == "QUEST_GREETING" then ns.Try(Greeting)
    elseif event == "QUEST_TURNED_IN" then ns.Try(Turned, a)
    elseif event == "PLAYER_LEVEL_UP" then ns.Try(LevelUp, a)
    else
        if event ~= "QUEST_LOG_UPDATE" then G.Forget() end
        ns.Debounce("routeGuide", 0.5, function() Notify("refresh") end)
    end
end)
