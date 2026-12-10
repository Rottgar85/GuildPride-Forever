-- GuildPride: Was bringt die nächste Stufe? (/gp aufstieg [Stufe]; beim Aufstieg eine Zeile im Chat, Schalter nextLevel)
-- Zauber: lernt GuildPride beim Besuch deines Lehrers (Name, Stufe, Preis); vorher gibt es dazu nur einen Hinweis.
-- Dungeons (Dungeons/GuildPrideDungeonData.lua) und Quests (Questbuch) kommen aus den eigenen Daten.
-- Gespeichert: GuildPrideDB.trainerSpells[Klasse][Name] = { Stufe, Kupfer }. Nichts wird gesendet.
local _, ns = ...
local L = ns.L

local N = {}
ns.NextLevel = N

local function Opt()
    return type(GuildPrideDB) == "table" and GuildPrideDB.nextLevel ~= false and (not ns.TierAllows or ns.TierAllows("solo"))
end
local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or (("%dg"):format(math.floor(c / 10000))) end

local function Store(class)
    if type(GuildPrideDB) ~= "table" or not class then return {} end
    if type(GuildPrideDB.trainerSpells) ~= "table" then GuildPrideDB.trainerSpells = {} end
    local s = GuildPrideDB.trainerSpells
    if type(s[class]) ~= "table" then s[class] = {} end
    return s[class]
end

---------------------------------------------------------------------
-- Lehrer
---------------------------------------------------------------------
local STATES = { available = true, unavailable = true, used = true, header = true }
-- Angebot i des Lehrers: Name, Rang, Zustand, nötige Stufe (Reihenfolge der Werte je nach Client verschieden)
function N.Service(i)
    local ok, name, a, b, req = pcall(GetTrainerServiceInfo, i)
    if not ok or type(name) ~= "string" or ns.IsSecret(name) then return nil end
    local kind, rank
    if STATES[a] then kind = a
    elseif STATES[b] then kind, rank = b, a end
    if not kind or kind == "header" then return nil end
    req = STATES[a] and type(req) == "number" and req or nil
    if GetTrainerServiceLevelReq then
        local ok2, l = pcall(GetTrainerServiceLevelReq, i)
        if ok2 and type(l) == "number" then req = l end
    end
    return name, type(rank) == "string" and rank ~= "" and rank or nil, kind, req
end

function N.LearnTrainer(class)
    if IsTradeskillTrainer and IsTradeskillTrainer() == true then return 0 end
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return 0 end
    local s, n = Store(class), 0
    for i = 1, tonumber(GetNumTrainerServices()) or 0 do
        local name, rank, _, req = N.Service(i)
        if name and req and req > 0 then
            local cost = GetTrainerServiceCost and GetTrainerServiceCost(i)
            -- derselbe Name kommt je Rang einmal vor: ohne Rangangabe unterscheidet die Stufe
            s[name .. " (" .. (rank or (L["Stufe"] .. " " .. req)) .. ")"] = { req, type(cost) == "number" and cost or 0 }
            n = n + 1
        end
    end
    return n
end

-- { { name, cost } } für eine Stufe; zweiter Wert: kennt GuildPride den Lehrer schon?
function N.Spells(level, class)
    local out, s = {}, Store(class)
    for name, e in pairs(s) do
        if type(e) == "table" and e[1] == level then out[#out + 1] = { name = name, cost = e[2] or 0 } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out, next(s) ~= nil
end

---------------------------------------------------------------------
-- Dungeons und Quests
---------------------------------------------------------------------
function N.Dungeons(level)
    local out, D = {}, ns.Dungeons
    for _, d in ipairs(ns.DungeonData or {}) do
        if d.min == level then out[#out + 1] = D and D.Name and D.Name(d) or d.name end
    end
    return out
end

-- Quests, die mit genau dieser Stufe annehmbar werden
function N.Quests(level, me)
    local B, out, seen = ns.QuestBook, {}, {}
    if not (B and ns.QuestData) then return out end
    local who = {}
    for k, v in pairs(me or B.Me()) do who[k] = v end
    who.level = level
    for _, z in ipairs(B.Zones(who)) do
        for _, c in ipairs(z.chains) do
            for _, id in ipairs(c.ids) do
                local q = ns.QuestData.q[id]
                if q and q[3] == level and not seen[id] and B.Available(id, who) then
                    seen[id] = true
                    out[#out + 1] = { id = id, zone = z.name }
                end
            end
        end
    end
    return out
end

function N.Summary(level, class, me)
    local spells, known = N.Spells(level, class)
    local cost = 0
    for _, s in ipairs(spells) do cost = cost + s.cost end
    return { level = level, spells = spells, known = known, cost = cost, dungeons = N.Dungeons(level), quests = N.Quests(level, me) }
end

-- Eine Zeile für den Chat; nil, wenn es nichts Neues gibt
function N.Line(s)
    local parts = {}
    if #s.spells > 0 then parts[#parts + 1] = (L["%d Zauber beim Lehrer (%s)"]):format(#s.spells, Money(s.cost)) end
    if #s.dungeons > 0 then parts[#parts + 1] = (L["Dungeons: %s"]):format(table.concat(s.dungeons, ", ")) end
    if #s.quests > 0 then parts[#parts + 1] = (L["%d neue Quests"]):format(#s.quests) end
    if #parts == 0 then return nil end
    return (L["Stufe %d bringt: %s"]):format(s.level, table.concat(parts, " · "))
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
function N.Open(level)
    local me = ns.QuestBook.Me()
    level = level or (me.level + 1)
    if not win then
        win = ns.ListWindow({ name = "GuildPrideNextLevel", rows = 18, width = 520, empty = L["Diese Stufe bringt nichts Neues, das GuildPride kennt."] })
    end
    local s = N.Summary(level, me.class, me)
    local lines = {}
    local function head(text) lines[#lines + 1] = "|cffffd100" .. text .. "|r" end
    if #s.spells > 0 then
        head((L["%d Zauber beim Lehrer (%s)"]):format(#s.spells, Money(s.cost)))
        for _, e in ipairs(s.spells) do lines[#lines + 1] = "  " .. e.name .. "  |cff999999" .. Money(e.cost) .. "|r" end
    elseif not s.known then
        lines[#lines + 1] = "|cff999999" .. L["Zauber: Sprich einmal mit deinem Klassenlehrer, dann merkt sich GuildPride seine Liste."] .. "|r"
    end
    if #s.dungeons > 0 then
        head(L["Neue Dungeons"])
        for _, name in ipairs(s.dungeons) do lines[#lines + 1] = "  " .. name end
    end
    if #s.quests > 0 then
        head((L["%d neue Quests"]):format(#s.quests))
        for _, q in ipairs(s.quests) do lines[#lines + 1] = "  " .. ns.QuestBook.Name(q.id) .. "  |cff999999" .. q.zone .. "|r" end
    end
    win.title:SetText((L["Was bringt Stufe %d?"]):format(level))
    win.offset = 0
    win:SetLines(lines)
    win:Show()
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "TRAINER_SHOW", "TRAINER_UPDATE", "PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, event, level)
    if event == "PLAYER_LEVEL_UP" then
        if not Opt() or type(level) ~= "number" then return end
        C_Timer.After(4, function()
            ns.Try(function()
                local me = ns.QuestBook.Me()
                local line = N.Line(N.Summary(level, me.class, me))
                if line then ns.Print(line .. "  |cff888888(/gp aufstieg " .. level .. ")|r") end
            end)
        end)
        return
    end
    ns.Debounce("trainerLearn", 0.5, function() ns.Try(N.LearnTrainer, ns.QuestBook.Me().class) end)
end)

ns.Command({ "aufstieg", "nextlevel" }, function(rest)
    local n = tonumber(strtrim(rest or ""))
    N.Open(n and math.max(1, math.min(60, math.floor(n))) or nil)
end)
