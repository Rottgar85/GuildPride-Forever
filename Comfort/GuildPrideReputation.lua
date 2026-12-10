-- GuildPride: Ruf-Planer (/gp ruf [Fraktion]; Zeile im Tagesplaner; Schalter repPlanner, ab Medium)
-- Liest die Fraktionen des Charakters (C_Reputation.GetNumFactions/GetFactionDataByIndex, in Forever
-- 1.60.1 vorhanden; alte Clients: GetNumFactions/GetFactionInfo) und zeigt je Fraktion Stand und den
-- Rest bis zur nächsten Stufe. Wege zum Ruf nur aus belegten Daten: offene Quests aus dem Questbuch
-- (GuildPrideQuestData.lua, Feld rep = { Fraktion, Grundwert, … }), die du gerade im Questlog hast
-- oder annehmen kannst; Dungeon-Quests sind markiert (GuildPrideDungeonQuestData.lua). Ruf durch
-- Monster, Abgaben oder Tagesquests kennt GuildPride nicht – dafür steht nur der Rest bis zur Stufe da.
-- Verfolgte Fraktionen (höchstens R.MAX_TRACK je Charakter) erscheinen im Tagesplaner.
-- Gespeichert: GuildPrideDB.repTracked[Charakter] = { [Fraktions-ID] = true }. Nichts wird gesendet.
local ADDON, ns = ...
local L = ns.L

local R = {}
ns.Rep = R
R.MAX_TRACK = 8      -- verfolgte Fraktionen je Charakter
R.WAYS_MAX = 8       -- Quests je Fraktion in der Anzeige
local MAX_FACTIONS = 300

local floor = math.floor

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function R.Wanted() return Opt("repPlanner") and (not ns.TierAllows or ns.TierAllows("solo")) end

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end

---------------------------------------------------------------------
-- Rufstufen (1 = Hasserfüllt … 8 = Ehrfürchtig)
---------------------------------------------------------------------
local STANDING = { L["Hasserfüllt"], L["Feindselig"], L["Unfreundlich"], L["Neutral"], L["Freundlich"],
                   L["Wohlwollend"], L["Respektvoll"], L["Ehrfürchtig"] }
R.TOP = 8

-- Name einer Stufe: vom Spiel (FACTION_STANDING_LABELn), sonst die eigene Liste
function R.StandingName(n)
    n = tonumber(n)
    if not n then return "?" end
    if type(GetText) == "function" then
        local okSex, sex = pcall(UnitSex, "player")
        local ok, t = pcall(GetText, "FACTION_STANDING_LABEL" .. n, okSex and sex or nil)
        if ok and type(t) == "string" and t ~= "" and not t:find("^FACTION_STANDING") and not Secret(t) then return t end
    end
    local g = _G["FACTION_STANDING_LABEL" .. n]
    if type(g) == "string" and g ~= "" and not Secret(g) then return g end
    return STANDING[n] or tostring(n)
end

---------------------------------------------------------------------
-- Fraktionen lesen
---------------------------------------------------------------------
local function Num(v) return type(v) == "number" and not Secret(v) end

-- { id, name, reaction, cur, lo, hi } oder nil, wenn etwas fehlt oder geschützt ist
local function Entry(name, id, reaction, cur, lo, hi)
    if type(name) ~= "string" or name == "" or Secret(name) then return nil end
    if not (Num(id) and Num(reaction) and Num(cur) and Num(lo) and Num(hi)) then return nil end
    if reaction < 1 or reaction > R.TOP then return nil end
    return { id = id, name = name, reaction = reaction, cur = cur, lo = lo, hi = hi }
end
R.Entry = Entry

-- Alle Fraktionen mit Ruf, in der Reihenfolge des Ruf-Fensters → list, collapsed (eine Gruppe ist eingeklappt)
function R.Read()
    local out, collapsed = {}, false
    local C = C_Reputation
    if type(C) == "table" and type(C.GetNumFactions) == "function" and type(C.GetFactionDataByIndex) == "function" then
        local ok, n = pcall(C.GetNumFactions)
        if not ok or not Num(n) then return out, false end
        for i = 1, math.min(n, MAX_FACTIONS) do
            local okD, d = pcall(C.GetFactionDataByIndex, i)
            if okD and type(d) == "table" then
                if d.isHeader and d.isCollapsed then collapsed = true end
                if not d.isHeader or d.isHeaderWithRep then
                    local e = Entry(d.name, d.factionID, d.reaction, d.currentStanding, d.currentReactionThreshold, d.nextReactionThreshold)
                    if e then out[#out + 1] = e end
                end
            end
        end
    elseif type(GetNumFactions) == "function" and type(GetFactionInfo) == "function" then
        local ok, n = pcall(GetNumFactions)
        if not ok or not Num(n) then return out, false end
        for i = 1, math.min(n, MAX_FACTIONS) do
            local okD, name, _, standing, lo, hi, cur, _, _, isHeader, isCollapsed, hasRep, _, _, id = pcall(GetFactionInfo, i)
            if okD then
                if isHeader and isCollapsed then collapsed = true end
                if not isHeader or hasRep then
                    local e = Entry(name, id, standing, cur, lo, hi)
                    if e then out[#out + 1] = e end
                end
            end
        end
    end
    return out, collapsed
end

-- Fortschritt in der Stufe: { have, span, left, pct, next } oder { top = true }
function R.Progress(f)
    local span = (f.hi or 0) - (f.lo or 0)
    local have = (f.cur or 0) - (f.lo or 0)
    if (f.reaction or 0) >= R.TOP or span <= 0 then return { top = true } end
    if have < 0 then have = 0 elseif have > span then have = span end
    return { have = have, span = span, left = span - have, pct = floor(have * 100 / span), next = R.StandingName(f.reaction + 1) }
end

function R.ProgressText(f)
    local p = R.Progress(f)
    if p.top then return L["höchste Stufe"] end
    return (L["%d/%d (%d %%) · noch %d bis %s"]):format(p.have, p.span, p.pct, p.left, p.next)
end

---------------------------------------------------------------------
-- Verfolgte Fraktionen (je Charakter, höchstens R.MAX_TRACK)
---------------------------------------------------------------------
local function Tracked(create)
    if type(GuildPrideDB) ~= "table" then return {} end
    local all = GuildPrideDB.repTracked
    if type(all) ~= "table" then
        if not create then return {} end
        all = {}
        GuildPrideDB.repTracked = all
    end
    local me = ns.Me()
    local t = all[me]
    if type(t) ~= "table" then
        if not create then return {} end
        t = {}
        all[me] = t
    end
    return t
end
R.Tracked = Tracked

function R.IsTracked(id) return Tracked()[id] == true end

function R.TrackedCount()
    local n = 0
    for _ in pairs(Tracked()) do n = n + 1 end
    return n
end

-- an/aus; false, "full", wenn schon R.MAX_TRACK verfolgt werden
function R.SetTracked(id, on)
    if not Num(id) then return false end
    if not on then
        local t = Tracked()
        t[id] = nil
        local all = type(GuildPrideDB) == "table" and GuildPrideDB.repTracked
        if type(all) == "table" and next(t) == nil then all[ns.Me()] = nil end
        return true
    end
    if R.IsTracked(id) then return true end
    if R.TrackedCount() >= R.MAX_TRACK then return false, "full" end
    Tracked(true)[id] = true
    return true
end

function R.ToggleTracked(id)
    local ok, why = R.SetTracked(id, not R.IsTracked(id))
    if not ok and why == "full" then
        ns.Print((L["Ruf-Planer: Du verfolgst schon %d Fraktionen – erst eine abwählen."]):format(R.MAX_TRACK))
    end
    return ok
end

---------------------------------------------------------------------
-- Wege zum Ruf: offene Quests mit Ruf für eine Fraktion (aus dem Questbuch)
---------------------------------------------------------------------
local index, indexFor
local function Index()
    local data = ns.QuestData
    if type(data) ~= "table" or type(data.q) ~= "table" then return {} end
    if index and indexFor == data then return index end
    index, indexFor = {}, data
    for qid, q in pairs(data.q) do
        local rep = type(q) == "table" and q.rep
        if type(rep) == "table" then
            for i = 1, #rep - 1, 2 do
                local fid, v = rep[i], rep[i + 1]
                if type(fid) == "number" and type(v) == "number" and v > 0 then
                    local list = index[fid]
                    if not list then list = {}; index[fid] = list end
                    list[#list + 1] = { qid, v }
                end
            end
        end
    end
    return index
end
function R.Reindex() index, indexFor = nil, nil end

local dungeonOf, dungeonFor
local function DungeonOf(qid)
    local d = ns.DungeonQuestData
    if dungeonFor ~= d then
        dungeonOf, dungeonFor = {}, d
        for key, ids in pairs(type(d) == "table" and type(d.inst) == "table" and d.inst or {}) do
            for _, id in ipairs(type(ids) == "table" and ids or {}) do dungeonOf[id] = dungeonOf[id] or key end
        end
    end
    return dungeonOf[qid]
end

-- → { list = { { id, value, inLog, dungeon } } (höchstens max), count, sum }
function R.Ways(fid, me, max)
    local B = ns.QuestBook
    local out = { list = {}, count = 0, sum = 0 }
    if not (B and B.Available and B.InLog) or not fid then return out end
    me = me or (B.Me and B.Me()) or {}
    local all = {}
    for _, e in ipairs(Index()[fid] or {}) do
        local qid, v = e[1], e[2]
        local inLog = B.InLog(qid) == true
        if inLog or B.Available(qid, me) then
            all[#all + 1] = { id = qid, value = v, inLog = inLog, dungeon = DungeonOf(qid) }
            out.sum = out.sum + v
        end
    end
    table.sort(all, function(a, b)
        if a.inLog ~= b.inLog then return a.inLog end
        if a.value ~= b.value then return a.value > b.value end
        return a.id < b.id
    end)
    out.count = #all
    for i = 1, math.min(#all, max or R.WAYS_MAX) do out.list[i] = all[i] end
    return out
end

local function DungeonName(key)
    local D = ns.Dungeons
    local d = D and D.Get and D.Get(key)
    if d and D.Name then return D.Name(d) end
    return tostring(key)
end

---------------------------------------------------------------------
-- Tagesplaner (Comfort/GuildPridePlanner.lua): nur verfolgte Fraktionen
---------------------------------------------------------------------
function R.PlannerRows(add, ctx)
    if not R.Wanted() then return end
    local tracked = Tracked()
    if next(tracked) == nil then return end
    local n = 0
    for _, f in ipairs((R.Read())) do
        if tracked[f.id] and n < R.MAX_TRACK then
            n = n + 1
            local p = R.Progress(f)
            local text, sub
            if p.top then
                text = (L["Ruf: %s – %s (höchste Stufe)"]):format(f.name, R.StandingName(f.reaction))
            else
                text = (L["Ruf: %s – %s, noch %d bis %s"]):format(f.name, R.StandingName(f.reaction), p.left, p.next)
                local w = R.Ways(f.id, ctx and ctx.me)
                if w.count > 0 then sub = (L["%d offene Quests mit Ruf (zusammen +%d)"]):format(w.count, w.sum) end
            end
            local id = f.id
            add({ prio = 47, kind = "rep", text = text, sub = sub, click = function() R.Open(id) end })
        end
    end
end

---------------------------------------------------------------------
-- Zeilen fürs Fenster: { text, fid | quest }
---------------------------------------------------------------------
local REACT_COLOR = { "cc2222", "ff0000", "ee6622", "ffff00", "00ff00", "00ff88", "00ffcc", "00ffff" }

local function FactionLine(f)
    local mark = R.IsTracked(f.id) and "|cff40ff40●|r " or "   "
    return { text = ("%s%s  |cff%s%s|r  |cff999999%s|r"):format(mark, f.name, REACT_COLOR[f.reaction] or "ffffff",
        R.StandingName(f.reaction), R.ProgressText(f)), fid = f.id }
end

function R.ListLines(list, collapsed)
    local lines, tracked, others = {}, {}, {}
    for _, f in ipairs(list or {}) do
        if R.IsTracked(f.id) then tracked[#tracked + 1] = f else others[#others + 1] = f end
    end
    if #tracked > 0 then
        lines[#lines + 1] = { text = "|cffffd100" .. (L["Verfolgt (%d/%d) – im Tagesplaner"]):format(#tracked, R.MAX_TRACK) .. "|r" }
        for _, f in ipairs(tracked) do lines[#lines + 1] = FactionLine(f) end
    end
    if #others > 0 then
        lines[#lines + 1] = { text = "|cffffd100" .. L["Alle Fraktionen – Klick zeigt Wege zum Ruf"] .. "|r" }
        for _, f in ipairs(others) do lines[#lines + 1] = FactionLine(f) end
    end
    if collapsed then
        lines[#lines + 1] = { text = "|cff888888" .. L["Eingeklappte Gruppen im Ruf-Fenster des Spiels fehlen hier – dort aufklappen."] .. "|r" }
    end
    return lines
end

function R.DetailLines(f, ways)
    local lines = {}
    lines[#lines + 1] = { text = ("|cffffd100%s|r  |cff%s%s|r"):format(f.name, REACT_COLOR[f.reaction] or "ffffff", R.StandingName(f.reaction)) }
    lines[#lines + 1] = { text = "   " .. R.ProgressText(f) }
    lines[#lines + 1] = { text = "   " .. (R.IsTracked(f.id) and ("|cff40ff40" .. L["Verfolgt: steht im Tagesplaner"] .. "|r")
        or ("|cff999999" .. L["Nicht verfolgt"] .. "|r")) }
    if R.Progress(f).top then return lines end
    lines[#lines + 1] = { text = "|cffffd100" .. L["Wege zum Ruf: offene Quests (Grundwert, ohne Boni)"] .. "|r" }
    local B = ns.QuestBook
    if ways.count == 0 then
        lines[#lines + 1] = { text = "   |cff999999" .. L["Keine offene Quest mit Ruf für diese Fraktion bekannt."] .. "|r" }
    end
    for _, w in ipairs(ways.list) do
        local name = B and B.Name and B.Name(w.id) or ("#" .. w.id)
        local tags = {}
        if w.inLog then tags[#tags + 1] = L["im Questlog"] end
        if w.dungeon then tags[#tags + 1] = (L["Dungeon: %s"]):format(DungeonName(w.dungeon)) end
        lines[#lines + 1] = { text = ("   %s  |cff40ff40+%d|r%s"):format(name, w.value,
            #tags > 0 and ("  |cff999999" .. table.concat(tags, " · ") .. "|r") or ""), quest = w.id }
    end
    if ways.count > #ways.list then
        lines[#lines + 1] = { text = "   |cff999999" .. (L["… und %d weitere (zusammen +%d)"]):format(ways.count - #ways.list, ways.sum) .. "|r" }
    end
    lines[#lines + 1] = { text = "|cff888888" .. L["Ruf durch Monster, Abgaben und Tagesquests kennt GuildPride nicht – dafür zählt der Rest bis zur nächsten Stufe."] .. "|r" }
    return lines
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win, detail, items = nil, nil, {}

local function Find(list, id)
    for _, f in ipairs(list) do if f.id == id then return f end end
    return nil
end

function R.Refresh()
    if not (win and win:IsShown()) then return end
    local list, collapsed = R.Read()
    local f = detail and Find(list, detail)
    if detail and not f then detail = nil end
    if f then
        items = R.DetailLines(f, R.Ways(f.id))
        win.title:SetText(L["Ruf-Planer"] .. ": " .. f.name)
        win.track:SetText(R.IsTracked(f.id) and L["Nicht mehr verfolgen"] or L["Verfolgen"])
        win.track:Show(); win.back:Show()
        win.sub:SetText(L["Klick auf eine Quest setzt einen Wegpunkt zum Questgeber."])
    else
        items = R.ListLines(list, collapsed)
        win.title:SetText(L["Ruf-Planer"])
        win.track:Hide(); win.back:Hide()
        win.sub:SetText((L["Klick zeigt Wege zum Ruf. Verfolgte Fraktionen (bis %d) stehen im Tagesplaner."]):format(R.MAX_TRACK))
    end
    local lines = {}
    for i, l in ipairs(items) do lines[i] = l.text end
    win:SetLines(lines)
end

local function Build()
    win = ns.ListWindow({ name = "GuildPrideRep", title = L["Ruf-Planer"], rows = 18, width = 600,
        empty = L["Das Spiel meldet noch keine Fraktionen (Ruf-Fenster einmal öffnen)."] })
    local function B(label, w)
        local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        b:SetSize(w, 22); b:SetText(label)
        if ns.SkinButton then ns.Try(ns.SkinButton, b) end
        return b
    end
    win.back = B(L["Zurück"], 110)
    win.back:SetPoint("TOPLEFT", 14, win.bottomY)
    win.back:SetScript("OnClick", function() detail = nil; win.offset = 0; R.Refresh() end)
    win.track = B(L["Verfolgen"], 170)
    win.track:SetPoint("LEFT", win.back, "RIGHT", 8, 0)
    win.track:SetScript("OnClick", function()
        if detail then R.ToggleTracked(detail) end
        R.Refresh()
        if ns.Planner and ns.Planner.Refresh then ns.Try(ns.Planner.Refresh) end
    end)
    for i, row in ipairs(win.rows) do
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function()
            local it = items[i + win.offset]
            if not it then return end
            if it.fid then detail = it.fid; win.offset = 0; R.Refresh()
            elseif it.quest and ns.QuestBook and ns.QuestBook.ShowStart then ns.QuestBook.ShowStart(it.quest) end
        end)
    end
    win:SetScript("OnShow", function() win.offset = 0 end)
end

-- id = Fraktion direkt öffnen (nil: Liste); on = nil schaltet um
function R.Open(id, on)
    if not R.Wanted() then
        ns.Print(L["Der Ruf-Planer ist aus (Einstellungen › Komfort)."])
        return
    end
    if not win then Build() end
    if on == nil then on = id ~= nil or not win:IsShown() end
    if not on then win:Hide(); return end
    detail = id
    win:Show()
    win.offset = 0
    R.Refresh()
end
R.Window = function() return win end

-- /gp ruf [Teil eines Fraktionsnamens]
function R.Command(rest)
    local q = strtrim(rest or ""):lower()
    if q == "" then return R.Open() end
    for _, f in ipairs((R.Read())) do
        if f.name:lower():find(q, 1, true) then return R.Open(f.id) end
    end
    ns.Print((L["Ruf-Planer: keine Fraktion „%s“ gefunden."]):format(strtrim(rest)))
    R.Open(nil, true)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "UPDATE_FACTION", "QUEST_TURNED_IN")
ev:SetScript("OnEvent", function()
    if win and win:IsShown() then ns.Debounce("repPlanner", 1, function() ns.Try(R.Refresh) end) end
end)

-- Selbsttest: liefert das Spiel Fraktionen mit Stufe und Grenzen?
function R.SelfCheck()
    local ST = ns.SelfTest
    local missing = ST.MissingFns({ "C_Reputation.GetNumFactions", "C_Reputation.GetFactionDataByIndex" })
    local list = R.Read()
    if #missing > 0 and #list == 0 then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(missing, ", ")) end
    if #list == 0 then return ST.UNSURE, L["noch keine Fraktion gelesen – nach dem Einloggen wiederholen"] end
    return ST.OK, (L["%d Fraktionen gelesen, z. B. %s: %s"]):format(#list, list[1].name, R.ProgressText(list[1]))
end
if ns.SelfTest and ns.SelfTest.Add then
    ns.SelfTest.Add("reputation", L["Ruf-Planer: Fraktionen mit Stufe und Fortschritt (C_Reputation)"], R.SelfCheck)
end

ns.Command({ "ruf", "reputation", "rep" }, function(rest) R.Command(rest) end)
