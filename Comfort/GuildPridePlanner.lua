-- GuildPride: Tagesplaner „Was mache ich heute?“ (/gp heute, Knopf auf der Übersicht neben „Heute“)
-- Baut aus Daten, die GuildPride schon hat, eine Liste für den aktuellen Charakter – das
-- Dringendste zuerst. Nichts wird gesendet oder gespeichert, alles wird beim Öffnen neu berechnet.
--   Events (Gilde, 7 Tage) · „Heute“ (ns.Today: Post, Auktionen, Abklingzeiten, Leveln …)
--   Questbuch: nächster Schritt gemerkter Ketten, dann die Levelroute (ohne sie: Ketten im aktuellen Gebiet)
--   Dungeons zur Stufe mit Dungeon-Quests · Berufe: nächster Guide-Schritt, fehlendes Rezept, Rang-Limit
--   Gildenziele · Rares im Gebiet (frische Sichtungen, bekannte Fundorte zur Stufe)
--   Ruf: verfolgte Fraktionen aus dem Ruf-Planer (/gp ruf) mit dem Rest bis zur nächsten Stufe
-- Klick auf eine Zeile setzt einen Wegpunkt oder öffnet die passende Seite.
-- Ab Light: Events, Ziele, „Heute“; ab Medium dazu Quests, Dungeons, Berufe und Rares.
-- Schalter: dayPlanner (Knopf auf der Übersicht).
local ADDON, ns = ...
local L = ns.L

local P = {}
ns.Planner = P

local DAY = 86400
local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function P.Wanted() return Opt("dayPlanner") end

local function Icon(name) return "|TInterface\\Icons\\" .. name .. ":14:14:0:0|t " end
local ICON = {
    event = Icon("INV_Misc_PocketWatch_01"), today = Icon("INV_Letter_15"), quest = Icon("INV_Misc_Note_01"),
    dungeon = Icon("INV_Misc_Key_03"), craft = Icon("INV_Misc_Gear_01"), goal = Icon("INV_Misc_Tournaments_banner_Human"),
    rare = Icon("INV_Misc_Head_Dragon_01"), upgrade = "|TInterface\\AddOns\\GuildPrideForever\\Media\\Scales\\ArrowUp:14:14:0:0|t ",
    rep = Icon("INV_Misc_Book_09"),
}

local function OpenTabKey(key)
    if not (ns.UIParts and ns.UIParts.tabs and ns.OpenTab) then return end
    for id, t in pairs(ns.UIParts.tabs) do
        if t.key == key then ns.OpenTab({ tabId = id }); return end
    end
end
P.OpenTabKey = OpenTabKey

local function Waypoint(map, x, y, title)
    local N = ns.CraftNPC
    if not (map and x and y) then return end
    if N and N.Waypoint then N.Waypoint(map, x, y, title) end
    if N and N.OpenMap then N.OpenMap(map) end
    ns.Print((L["Wegpunkt: %s"]):format(title or "?"))
end

---------------------------------------------------------------------
-- Quellen: function(add, ctx); add({ prio, kind, text, sub, click })
-- ctx = { now (Serverzeit), me = { level, faction, class, race }, map (Gebietskarte) }
-- Kleinere prio steht weiter oben.
---------------------------------------------------------------------
local function Events(add, ctx)
    local T = ns.Today
    if not (T and T.Upcoming) then return end
    for i, e in ipairs(T.Upcoming(ctx.now, 7 * DAY)) do
        if i > 4 then break end
        local answer, answered = T.AnswerText(e)
        local soon = e.t - ctx.now <= DAY
        add({ prio = soon and (answered and 12 or 8) or 50, kind = "event",
              text = (L["Event: %s – %s"]):format(ns.Clean(e.title, 60), ns.FormatDate(e.t, "short")),
              sub = answer, click = function() OpenTabKey("30") end })
    end
end

local function Today(add)
    local T = ns.Today
    if not (T and T.Lines) then return end
    for _, line in ipairs(T.Lines({ events = true })) do
        add({ prio = 20, kind = "today", text = line, click = function() OpenTabKey("10") end })
    end
end

local function Quests(add, ctx)
    local B = ns.QuestBook
    if not (B and B.Rows and B.Zones and B.Done and B.Available) then return end
    local me, n, seen = ctx.me, 0, {}
    local function Step(id, c, pinned)
        if n >= 3 or seen[id] then return end
        seen[id] = true
        local inLog = B.InLog and B.InLog(id)
        if not inLog and not B.Available(id, me) then return end
        n = n + 1
        add({ prio = pinned and 25 or 30, kind = "quest",
              text = (inLog and L["Quest weitermachen: %s"] or L["Quest annehmen: %s"]):format(B.Name(id)),
              sub = c and c.name and (L["Kette: %s"]):format(B.Name(c.name)) or nil,
              click = function()
                  if inLog and B.Open then B.Open() elseif B.ShowStart then B.ShowStart(id) end
              end })
    end
    local function First(c, pinned)
        for _, id in ipairs(c.ids or {}) do
            if not B.Done(id) then Step(id, c, pinned); return end
        end
    end
    -- 1. eigene Liste (gemerkte Ketten und einzelne Quests)
    for _, r in ipairs(B.Rows("todo", { hideDone = true }, me) or {}) do
        if r.t == "chain" then First(r.c, true)
        elseif r.t == "quest" and r.zone and not r.done then Step(r.id, r.c, true) end
    end
    -- 2. Levelroute (Quests/GuildPrideLevelRoute.lua): die nächsten Questgeber in ihrer Reihenfolge
    local R = ns.LevelRoute
    if R and R.Wanted and R.Wanted() and R.Next then
        for _, s in ipairs(R.Next(me, ctx.here, 3) or {}) do
            if n >= 3 then break end
            if not seen[s.id] then
                seen[s.id] = true
                n = n + 1
                add({ prio = 30, kind = "quest", text = (L["Levelroute: %s"]):format(B.Name(s.id)),
                      sub = (L["%s · Stufe %d · %s"]):format(tostring(s.zone or "?"), s.lvl or 0, tostring(s.giver or "?")),
                      click = function() if B.ShowStart then B.ShowStart(s.id) end end })
            end
        end
        return
    end
    -- ohne Levelroute: Ketten im Gebiet, in dem du gerade bist
    if not ctx.map then return end
    for _, z in ipairs(B.Zones(me) or {}) do
        if z.map == ctx.map then
            for _, c in ipairs(z.chains or {}) do
                if not B.LevelFits or B.LevelFits(c, me) then First(c, false) end
            end
        end
    end
end

local function Dungeons(add, ctx)
    local D, Q = ns.Dungeons, ns.DungeonQuests
    if type(ns.DungeonData) ~= "table" or not D then return end
    local lvl, list = ctx.me.level or 1, {}
    for _, d in ipairs(ns.DungeonData) do
        if d.min and d.max and lvl >= d.min - 1 and lvl <= d.max + 2 then
            local inLog, open = 0, 0
            if Q and Q.ForDungeon and Q.State then
                for _, id in ipairs(Q.ForDungeon(d, ctx.me.faction, ctx.me.class)) do
                    local s = Q.State(id)
                    if s == "log" then inLog = inLog + 1 elseif s == nil then open = open + 1 end
                end
            end
            list[#list + 1] = { d = d, log = inLog, open = open, dist = math.abs((d.min + d.max) / 2 - lvl) }
        end
    end
    table.sort(list, function(a, b)
        if a.log ~= b.log then return a.log > b.log end
        if a.dist ~= b.dist then return a.dist < b.dist end
        return a.d.key < b.d.key
    end)
    for i = 1, math.min(2, #list) do
        local x = list[i]
        add({ prio = x.log > 0 and 32 or 38, kind = "dungeon",
              text = (L["Dungeon: %s (%d–%d)"]):format(D.Name and D.Name(x.d) or x.d.name or x.d.key, x.d.min, x.d.max),
              sub = (L["%d Quests im Questlog, %d noch offen"]):format(x.log, x.open),
              click = function() if D.Open then D.Open(x.d.key) end end })
    end
end

local CAP = 300
local function Craft(add)
    local C, G, N = ns.Craft, ns.CraftGuides, ns.CraftNPC
    if not (C and C.MyProfessions and C.CurrentStep) then return end
    local e = C.MyEntry and C.MyEntry()
    local n = 0
    for _, p in ipairs(C.MyProfessions()) do
        if n >= 3 then break end
        local skill, max = tonumber(p.skill) or 0, tonumber(p.max) or 0
        local name = p.name or (G and G.Name and G.Name(p.line)) or "?"
        if skill < CAP and max > 0 and skill >= max then
            n = n + 1
            add({ prio = 36, kind = "craft", text = (L["%s am Limit (%d/%d): nächsten Rang beim Lehrer lernen"]):format(name, skill, max),
                  click = function() if N and N.ShowOnMap then N.ShowOnMap(p.line) end end })
        elseif skill < CAP and max > 0 then
            local step = C.CurrentStep(p.line, skill)
            if step then
                local known = type(e) == "table" and type(e.known) == "table" and e.known[p.line]
                n = n + 1
                if step.spell and type(known) == "table" and not known[step.spell] then
                    add({ prio = 40, kind = "craft",
                          text = (L["%s %d/%d: Rezept fehlt – %s"]):format(name, skill, max, C.RecipeName(step.spell)),
                          sub = L["beim Lehrer oder Händler lernen"],
                          click = function() if N and N.ShowOnMap then N.ShowOnMap(p.line) end end })
                else
                    local what = step.spell and C.RecipeName(step.spell) or step.text or "?"
                    local left = G and G.Remaining and G.Remaining(step, skill)
                    add({ prio = 42, kind = "craft",
                          text = (L["%s %d/%d: %s bis %d"]):format(name, skill, max, what, step.to),
                          sub = left and (L["noch etwa %d-mal herstellen"]):format(left) or nil,
                          click = function() if SlashCmdList.GUILDPRIDE then SlashCmdList.GUILDPRIDE("handwerk") end end })
                end
            end
        end
    end
    local T = ns.CraftTrack
    if T and T.IsEmpty and T.Missing and not T.IsEmpty() then
        local _, miss = T.Missing()
        if (miss or 0) > 0 then
            add({ prio = 44, kind = "craft", text = (L["Tracker: %d Zutaten fehlen noch"]):format(miss),
                  click = function() if T.Show then T.Show() end end })
        end
    end
end

local function Goals(add)
    local G = ns.Goals
    if not (G and G.List and G.Progress) then return end
    local n = 0
    for _, g in ipairs(G.List()) do
        if n >= 2 then break end
        if not g.doneAt and (g.target or 0) > 0 then
            n = n + 1
            local p = G.Progress(g)
            -- Wochenziele (GuildPrideWeekly.lua): mit Restzeit und eigenem Beitrag
            if G.IsWeekly and G.IsWeekly(g) then
                local W = ns.Weekly
                local mine = W and W.Mine and W.Mine()
                local own = mine and (g.kind == "wdungeons" and mine.d or g.kind == "wbosses" and mine.b) or nil
                add({ prio = 44, kind = "goal", text = (L["Wochenziel: %s – %d/%d"]):format(ns.Clean(g.title, 60), p, g.target),
                      sub = W and ((L["noch %d Tage"]):format(W.DaysLeft()) .. (own and (" · " .. (L["dein Beitrag: %d"]):format(own)) or "")) or nil,
                      click = function() OpenTabKey("65") end })
            else
                add({ prio = 45, kind = "goal", text = (L["Gildenziel: %s – %d/%d"]):format(ns.Clean(g.title, 60), p, g.target),
                      click = function() OpenTabKey("65") end })
            end
        end
    end
end

local FRESH = 30 * 60
local function Rares(add, ctx)
    local R = ns.Rares
    local db = R and R.DB and R.DB()
    if type(db) ~= "table" or not ctx.map or (R.Enabled and not R.Enabled()) then return end
    local fresh, n = {}, 0
    for npc, e in pairs(type(db.seen) == "table" and db.seen or {}) do
        if type(e) == "table" and e.map == ctx.map and e.t and ctx.now - e.t <= FRESH and not (e.dead and e.dead >= e.t) and n < 2 then
            n = n + 1
            fresh[npc] = true
            local name = ns.Clean(e.name or "?", 40)
            add({ prio = 18, kind = "rare", text = (L["Rare gesehen: %s (vor %d Min.)"]):format(name, math.max(1, math.floor((ctx.now - e.t) / 60))),
                  click = function() Waypoint(e.map, e.x, e.y, name) end })
        end
    end
    local lvl, list = ctx.me.level or 1, {}
    local killed = type(db.killed) == "table" and db.killed or {}
    for npc, r in pairs(type(R.RARE_SPAWNS) == "table" and R.RARE_SPAWNS or {}) do
        local level = type(r) == "table" and tonumber(r[3])
        if level and type(r[4]) == "table" and r[4][ctx.map] and not fresh[npc]
            and level >= lvl - 3 and level <= lvl + 3 and ctx.now - (killed[npc] or 0) > FRESH then
            list[#list + 1] = { npc = npc, name = r[1], level = level, elite = r[2] == 1 }
        end
    end
    table.sort(list, function(a, b)
        local da, db2 = math.abs(a.level - lvl), math.abs(b.level - lvl)
        if da ~= db2 then return da < db2 end
        return a.npc < b.npc
    end)
    local pts = #list > 0 and R.StaticPoints and R.StaticPoints() or {}
    for i = 1, math.min(3, #list) do
        local x = list[i]
        local where
        for _, p in ipairs(pts[x.npc] or {}) do if p[1] == ctx.map then where = p; break end end
        add({ prio = 70, kind = "rare",
              text = (x.elite and L["Rare-Elite im Gebiet: %s (Stufe %d)"] or L["Rare im Gebiet: %s (Stufe %d)"]):format(x.name, x.level),
              click = function() if where then Waypoint(where[1], where[2], where[3], x.name) end end })
    end
end

-- { Schlüssel, Funktion, braucht Stufe }
P.SOURCES = {
    { "events", Events }, { "today", Today }, { "quests", Quests, "solo" }, { "dungeons", Dungeons, "solo" },
    { "craft", Craft, "solo" }, { "goals", Goals }, { "rares", Rares, "solo" },
    -- Upgrade-Finder (Dungeons/GuildPrideUpgrades.lua): die zwei stärksten Boss-Drops für deine Ausrüstung
    { "upgrades", function(add, ctx) if ns.Upgrades and ns.Upgrades.PlannerRows then ns.Upgrades.PlannerRows(add, ctx) end end, "solo" },
    -- Abgabe-Runde (Quests/GuildPrideQuestHelp.lua): fertige Quests
    { "turnin", function(add, ctx) if ns.QuestHelp then ns.QuestHelp.PlannerRows(add, ctx) end end, "solo" },
    -- Ruf-Planer (Comfort/GuildPrideReputation.lua): nur verfolgte Fraktionen, Rest bis zur nächsten Stufe
    { "rep", function(add, ctx) if ns.Rep and ns.Rep.PlannerRows then ns.Rep.PlannerRows(add, ctx) end end, "solo" },
}

-- Abgeschaltete Quellen (GuildPrideDB.plannerOff[Schlüssel] = true) und heute Erledigtes
-- (GuildPrideDB.plannerDone[id] = Tag) – nur für Zeilen mit eigener id (die neuen Planungs-Module)
local function Store(key)
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB[key]) ~= "table" then GuildPrideDB[key] = {} end
    return GuildPrideDB[key]
end
local function Today() return date("%Y%m%d", GetServerTime()) end
function P.SourceOn(key) return not Store("plannerOff")[key] end
function P.SetSourceOn(key, on) Store("plannerOff")[key] = (not on) or nil end
function P.IsDone(id) return id ~= nil and Store("plannerDone")[id] == Today() end
function P.MarkDone(id)
    if not id then return end
    local done, today = Store("plannerDone"), Today()
    for k, d in pairs(done) do if d ~= today then done[k] = nil end end   -- Vortage räumen
    done[id] = today
end
-- Alle Quellen: die eigenen und die der Planungs-Module (Core/GuildPrideModules.lua)
function P.AllSources()
    local list = {}
    for _, s in ipairs(P.SOURCES) do list[#list + 1] = s end
    for _, s in ipairs(ns.PLANNER_EXTRA or {}) do list[#list + 1] = s end
    return list
end
-- Filter nach Charakter: nil = alle, sonst nur Zeilen ohne char oder mit diesem char
P.charFilter = nil

-- Alles einsammeln und sortieren; eine kaputte Quelle stört die anderen nicht
function P.Collect(ctx)
    local out, ids = {}, {}
    local function add(e)
        if type(e) ~= "table" or type(e.text) ~= "string" then return end
        if e.id then
            if ids[e.id] or P.IsDone(e.id) then return end   -- keine doppelten, Erledigtes nicht mehr
            ids[e.id] = true
        end
        if P.charFilter and e.char and e.char ~= P.charFilter then return end
        e.order = #out + 1; out[#out + 1] = e
    end
    for _, s in ipairs(P.AllSources()) do
        if P.SourceOn(s[1]) and (not s[3] or not ns.TierAllows or ns.TierAllows(s[3])) then ns.Try(s[2], add, ctx) end
    end
    table.sort(out, function(a, b)
        if (a.prio or 99) ~= (b.prio or 99) then return (a.prio or 99) < (b.prio or 99) end
        return a.order < b.order
    end)
    return out
end

-- Gebietskarte (Stadtteile und Höhlen zählen zu ihrem Gebiet)
local ZONE = 3
local function ZoneMap()
    local M = C_Map
    if not (M and M.GetBestMapForUnit) then return nil end
    local ok, id = pcall(M.GetBestMapForUnit, "player")
    if not ok or ns.IsSecret(id) then return nil end
    for _ = 1, 5 do
        local info = type(id) == "number" and M.GetMapInfo and M.GetMapInfo(id)
        if type(info) ~= "table" or not info.mapType or info.mapType <= ZONE or not info.parentMapID or info.parentMapID == 0 then break end
        id = info.parentMapID
    end
    return type(id) == "number" and id or nil
end

function P.Context()
    local me
    if ns.QuestBook and ns.QuestBook.Me then me = ns.QuestBook.Me() end
    if type(me) ~= "table" then me = { level = tonumber(UnitLevel("player")) or 1 } end
    return { now = GetServerTime(), me = me, map = ZoneMap() }
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local function Lines(list)
    local lines = {}
    for i, e in ipairs(list) do
        local text = (ICON[e.kind] or "") .. e.text
        if e.sub then text = text .. "  |cff999999" .. e.sub .. "|r" end
        lines[i] = text
    end
    return lines
end
P.Lines = Lines

-- Charaktere, die in Zeilen vorkommen (für den Filterknopf), ohne Filter gesammelt
function P.Chars(list)
    local seen, out = {}, {}
    for _, e in ipairs(list) do
        if type(e.char) == "string" and not seen[e.char] then seen[e.char] = true; out[#out + 1] = e.char end
    end
    table.sort(out)
    return out
end
function P.NextChar()
    local keep = P.charFilter
    P.charFilter = nil
    local chars = P.Chars(P.Collect(P.Context()))
    local nxt
    if not keep then nxt = chars[1]
    else for i, c in ipairs(chars) do if c == keep then nxt = chars[i + 1]; break end end end
    P.charFilter = nxt
    return nxt
end

function P.Refresh()
    if not (win and win:IsShown()) then return end
    win.list = P.Collect(P.Context())
    win:SetLines(Lines(win.list))
    if win.char then win.char:SetText(P.charFilter and Ambiguate(P.charFilter, "none") or L["alle Charaktere"]) end
end

function P.Toggle(on)
    if not win then
        win = ns.ListWindow({ name = "GuildPridePlanner", title = L["Was mache ich heute?"], rows = 14, width = 620,
            sub = L["Das Dringendste zuerst – Klick setzt einen Wegpunkt oder öffnet die Seite."],
            empty = L["Gerade steht nichts an. Questbuch (/gp questbuch) und Dungeons (/gp dungeons) haben immer etwas."], extra = 44 })
        if ns.WinButton then
            win.char = ns.WinButton(win, L["alle Charaktere"], 150)
            win.char:SetScript("OnClick", function() P.NextChar(); win.offset = 0; P.Refresh() end)
        end
        for i, row in ipairs(win.rows) do
            row:EnableMouse(true)
            row:SetScript("OnMouseUp", function(_, button)
                local e = win.list and win.list[i + win.offset]
                if not e then return end
                if button == "RightButton" then
                    if e.id then P.MarkDone(e.id); P.Refresh() end
                elseif e.click then ns.Try(e.click) end
            end)
            row:SetScript("OnEnter", function(self)
                local e = win.list and win.list[i + win.offset]
                if not e then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(e.text, 1, 1, 1, 1, true)
                if e.sub then GameTooltip:AddLine(e.sub, 0.8, 0.8, 0.8, true) end
                if e.click then GameTooltip:AddLine(L["Klick: hinführen"], 0.4, 1, 0.4) end
                if e.id then GameTooltip:AddLine(L["Rechtsklick: für heute erledigt"], 0.6, 0.6, 0.6) end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        win:SetScript("OnShow", function() win.offset = 0 end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then P.Refresh() end
end
P.Window = function() return win end

-- Offen: bei neuen Quests, Gebietswechsel oder Berufsstufen neu rechnen
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA", "SKILL_LINES_CHANGED")
ev:SetScript("OnEvent", function()
    if win and win:IsShown() then ns.Debounce("planner", 1, function() ns.Try(P.Refresh) end) end
end)

ns.Command({ "heute", "today", "plan", "planer", "tagesplaner" }, function() P.Toggle() end)
