-- GuildPride: Funkeln über Kräutern und Erzen deiner Berufe, rot = Fertigkeit reicht noch nicht,
-- und über Objekten offener Quests, blau (Schalter nodeGlow, ab Werk aus)
-- Addons kommen nicht an die 3D-Welt heran. Das Spiel gibt aber dem Objekt, das die Interaktionstaste gerade
-- erreicht („softinteract“), eine Namensplakette – daran hängt das Funkeln. Darum funkelt immer nur ein
-- Vorkommen, das nächste, gewünscht 200 m weit (wie weit das Spiel wirklich
-- mitmacht, ist offen; 30 m sind bestätigt).
-- Dafür nötige Spieleinstellungen werden gemerkt (GuildPrideDB.nodeGlowSaved) und beim Ausschalten und
-- Ausloggen zurückgestellt; was inzwischen jemand anders geändert hat, bleibt.
local ADDON, ns = ...
local L = ns.L
local Craft, Ga, Fish = ns.Craft, ns.CraftGather, ns.CraftFish

local N = {}
ns.NodeGlow = N

-- Objekt-Nummern je Gegenstand (Beruf und Mindeststufe stehen in ns.CraftGather.NODES)
local OBJECTS = {
    [2770] = "1731 2055 3763 103713 562111",                 -- Kupfer
    [2771] = "1732 2054 3764 103711 422911",                 -- Zinn
    [2775] = "1733 73940 105569",                            -- Silber
    [2772] = "1735 73939",                                   -- Eisen
    [2776] = "1734 73941 150080 181109",                     -- Gold
    [3858] = "2040 123310 150079 176645",                    -- Mithril
    [7911] = "2047 123309 150081 181108",                    -- Echtsilber
    [10620] = "324 123848 150082 176643 566779",             -- Thorium
    [2447] = "1618 3724 656160 657382", [765] = "1617 3725 656161 657380", [2449] = "1619 3726 657383",
    [785] = "1620 3727", [2450] = "1621 3729", [2452] = "", [3820] = "2045", [2453] = "1622 3730",
    [3355] = "1623", [3369] = "1628", [3356] = "1624", [3357] = "2041 657390", [3818] = "2042 657391",
    [3821] = "2046", [3358] = "2043", [3819] = "2044", [4625] = "2866", [8831] = "142140 180165",
    [8836] = "142141 176642", [8838] = "142142 176636 180164", [8839] = "142143", [8845] = "142144",
    [8846] = "142145 176637", [13464] = "176583 176638 180167", [13463] = "176584 176639 180168",
    [13465] = "176586 176640 180166", [13466] = "176587 176641", [13467] = "176588",
}
-- Vorkommen mit eigener Stufe: Objekt → { Beruf, Mindeststufe }
N.NODES = {
    [1610] = { 186, 65 }, [1667] = { 186, 65 }, [2653] = { 186, 75 }, [19903] = { 186, 150 },
    [165658] = { 186, 230 }, [175404] = { 186, 275 }, [177388] = { 186, 275 }, [180215] = { 186, 275 },
    [181068] = { 186, 305 }, [181069] = { 186, 305 }, [176589] = { 182, 300 },
}
for item, ids in pairs(OBJECTS) do
    for id in ids:gmatch("%d+") do N.NODES[tonumber(id)] = Ga.NODES[item] end
end

local COLORS = { red = { 1, 0.15, 0.1 }, orange = { 1, 0.55, 0.2 }, yellow = { 1, 0.9, 0.2 }, green = { 0.35, 1, 0.4 }, gray = { 0.85, 0.85, 0.9 },
    quest = { 0.3, 0.65, 1 } }

---------------------------------------------------------------------
-- Rechnen (rein, getestet)
---------------------------------------------------------------------
-- „GameObject-0-…-1731-…“ → 1731
function N.ObjectID(guid)
    if ns.IsSecret(guid) or type(guid) ~= "string" then return nil end
    return tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
end

-- Farbe nach deiner Fertigkeit (rot: noch zu niedrig), nil: kein Vorkommen oder Beruf fehlt
function N.ColorFor(id, skillOf)
    local node = id and N.NODES[id]
    local skill = node and skillOf(node[1])
    if not skill then return nil end
    return COLORS[Ga.Color(node[2], skill)]
end

-- Sichtbarkeit eines Funkens über sein Leben (k = 0…1): blitzt auf und verglimmt
function N.Twinkle(k)
    if k <= 0 or k >= 1 then return 0 end
    return math.sin(k * math.pi) ^ 2
end

---------------------------------------------------------------------
-- Spieleinstellungen
---------------------------------------------------------------------
-- min = nur anheben, ein größerer eigener Wert bleibt; less = kleinere Werte, falls das Spiel den Wunsch ablehnt
local CVARS = {
    { "SoftTargetInteract", "3" },              -- auch mit Tastatur und Maus
    { "SoftTargetIconGameObject", "1" },        -- Objekte bekommen eine Plakette
    { "SoftTargetInteractOnlyInRange", "0" },   -- schon, bevor man nah genug zum Abbauen ist
    { "SoftTargetInteractRange", "200", min = true, less = { "100", "60", "45", "30" } },
    { "SoftTargetInteractArc", "2", min = true },   -- rundum, nicht nur vor dir
    { "nameplateGameObjectMaxDistance", "200", min = true, less = { "100", "60", "45", "40" } },
}
local function GetCV(k)
    local ok, v = pcall(C_CVar.GetCVar, k)
    if ok and not ns.IsSecret(v) then return v end
end
local function Same(a, b) return a == b or (tonumber(a) ~= nil and tonumber(a) == tonumber(b)) end

local leaving = false
local function On()
    return type(GuildPrideDB) == "table" and GuildPrideDB.nodeGlow == true and not (ns.TierAllows and not ns.TierAllows("solo"))
end
N.On = On

-- Wert setzen; nimmt das Spiel ihn nicht an, die kleineren der Reihe nach. → was danach gilt, nil = unverändert
local function Put(c, cur)
    local tries = { c[2] }
    for _, v in ipairs(c.less or {}) do tries[#tries + 1] = v end
    for _, v in ipairs(tries) do
        if c.min and (tonumber(cur) or 0) >= tonumber(v) then return nil end
        pcall(C_CVar.SetCVar, c[1], v)
        local now = GetCV(c[1])
        if now ~= nil and not Same(now, cur) then return now end
    end
end

-- Einstellungen passend zum Schalter setzen oder zurückgeben. Im Kampf und solange die Angel-Leiste
-- dieselben Werte hält, passiert nichts: beide rufen danach noch einmal auf
function N.Settle()
    if type(GuildPrideDB) ~= "table" or InCombatLockdown() or Fish.SoftHeld() then return end
    local saved = GuildPrideDB.nodeGlowSaved
    if On() and not leaving then
        if type(saved) ~= "table" then saved = {}; GuildPrideDB.nodeGlowSaved = saved end
        for _, c in ipairs(CVARS) do
            local key, want = c[1], c[2]
            local cur = GetCV(key)
            local enough = cur == nil or Same(cur, want) or (c.min and (tonumber(cur) or 0) >= tonumber(want))
            local set = not enough and Put(c, cur)
            if set then
                local e = saved[key]
                saved[key] = { old = type(e) == "table" and e.old or e or cur, set = set }
            end
        end
    elseif type(saved) == "table" then
        for _, c in ipairs(CVARS) do
            local e = saved[c[1]]
            if type(e) == "table" and e.old ~= nil and Same(GetCV(c[1]), e.set) then pcall(C_CVar.SetCVar, c[1], e.old) end
        end
        GuildPrideDB.nodeGlowSaved = nil
    end
end

---------------------------------------------------------------------
-- Funkeln
---------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\GuildPrideForever\\Media\\"
local SIZE, SPARKS = 160, 14
local glow

local function Born(s, delay)
    local angle, dist = math.random() * 6.283, math.sqrt(math.random()) * SIZE * 0.45
    s.age, s.life = -delay, 0.6 + math.random() * 0.8
    s.x, s.y = math.cos(angle) * dist, math.sin(angle) * dist * 0.8
    local size = 26 + math.random() * 30
    s:SetSize(size, size)
end

local function Step(self, elapsed)
    self.t = self.t + elapsed
    self.halo:SetAlpha(0.75 + 0.25 * math.sin(self.t * 3))
    for _, s in ipairs(self.sparks) do
        s.age = s.age + elapsed
        if s.age >= s.life then Born(s, math.random() * 0.4) end
        local k = s.age / s.life
        s:SetAlpha(N.Twinkle(k))
        s:SetPoint("CENTER", self, "CENTER", s.x, s.y + 14 * math.max(0, k))
    end
    -- Plaketten werden wiederverwendet: regelmäßig nachsehen, ob es noch dieselbe ist
    self.check = self.check + elapsed
    if self.check >= 0.2 then self.check = 0; N.Update() end
end

local function Build()
    glow = CreateFrame("Frame", nil, UIParent)
    glow:SetSize(SIZE, SIZE)
    glow:SetFrameStrata("LOW")
    glow:EnableMouse(false)
    glow:Hide()
    glow.halo = glow:CreateTexture(nil, "BACKGROUND")
    glow.halo:SetTexture(MEDIA .. "node_glow.tga")
    glow.halo:SetBlendMode("ADD")
    glow.halo:SetAllPoints()
    glow.sparks, glow.t, glow.check = {}, 0, 0
    for i = 1, SPARKS do
        local s = glow:CreateTexture(nil, "OVERLAY")
        s:SetTexture(MEDIA .. "node_star.tga")
        s:SetBlendMode("ADD")
        s:SetAlpha(0)
        Born(s, math.random())
        glow.sparks[i] = s
    end
    glow:SetScript("OnUpdate", Step)
end

-- Plakette des Objekts, das die Interaktionstaste erreicht
local function Plate()
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softinteract")
    if not ok or type(plate) ~= "table" or (plate.IsForbidden and plate:IsForbidden()) then return nil end
    return plate
end

-- Gehört das Objekt zu einer offenen Quest? Erst die Abfrage des Spiels, sonst eine Questzeile im Tooltip.
-- Zweiter Wert: woran erkannt (für /gp funkeln test)
function N.IsQuest()
    if C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest then
        local ok, related = pcall(C_QuestLog.UnitIsRelatedToActiveQuest, "softinteract")
        if ok and not ns.IsSecret(related) and related == true then return true, "Abfrage" end
    end
    local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
    if not (kind and C_TooltipInfo and C_TooltipInfo.GetUnit) then return false end
    local ok, data = pcall(C_TooltipInfo.GetUnit, "softinteract")
    if not ok or ns.IsSecret(data) or type(data) ~= "table" or ns.IsSecret(data.lines) or type(data.lines) ~= "table" then return false end
    for _, line in ipairs(data.lines) do
        if not ns.IsSecret(line) and type(line) == "table" and not ns.IsSecret(line.type) and line.type == kind then
            return true, "Tooltip"
        end
    end
    return false
end

-- → Farbe, Plakette; ohne Farbe ist nichts zu zeigen. Quest geht vor Beruf
function N.Find()
    local ok, guid = pcall(UnitGUID, "softinteract")
    local id = ok and N.ObjectID(guid)
    if not id then return nil end   -- Gegner und NSCs nie
    local color = N.IsQuest() and COLORS.quest or N.ColorFor(id, Craft.Skill)
    if color then return color, Plate() end
end

function N.Update()
    local color, plate
    if On() then color, plate = N.Find() end
    if not (color and plate) then
        if glow then glow.plate = nil; glow:Hide() end
        return false
    end
    if not glow then Build() end
    if glow.plate ~= plate then
        glow.plate = plate
        glow:ClearAllPoints()
        glow:SetPoint("CENTER", plate, "CENTER", 0, -45)   -- die Plakette schwebt über dem Vorkommen
    end
    if glow.color ~= color then
        glow.color = color
        glow.halo:SetVertexColor(color[1], color[2], color[3])
        for i, s in ipairs(glow.sparks) do   -- abwechselnd weißgold und Farbe der Fertigkeit; Rot bleibt rein
            if i % 2 == 0 or color == COLORS.red then s:SetVertexColor(color[1], color[2], color[3]) else s:SetVertexColor(1, 0.96, 0.75) end
        end
    end
    glow:Show()
    return true
end

function N.Refresh()
    N.Settle()
    N.Update()
end

---------------------------------------------------------------------
-- Ereignisse und Befehl
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED",
    "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "QUEST_LOG_UPDATE")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then
        leaving = true
        ns.Try(N.Settle)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
        ns.Try(N.Refresh)
    elseif not On() then
        return
    elseif event == "QUEST_LOG_UPDATE" then   -- kommt oft mehrfach: Quest angenommen oder Ziel erfüllt
        ns.Debounce("nodeGlow", 0.5, function() ns.Try(N.Update) end)
    else
        ns.Try(N.Update)
    end
end)

-- /gp funkeln schaltet um, /gp funkeln test zeigt, was das Spiel zum Vorkommen vor dir meldet
function N.Test()
    local ok, guid = pcall(UnitGUID, "softinteract")
    local id = ok and N.ObjectID(guid)
    local quest, how = N.IsQuest()
    ns.Print(("Objekt %s · %s · %s · %s"):format(tostring(id), id and N.NODES[id] and "Vorkommen" or "kein Vorkommen",
        quest and "Quest (" .. how .. ")" or "keine Quest", Plate() and "Plakette da" or "keine Plakette"))
    for _, c in ipairs(CVARS) do ns.Print(("%s = %s (%s)"):format(c[1], tostring(GetCV(c[1])), c[2])) end
end

ns.Command({ "funkeln", "sparkle" }, function(rest)
    if type(GuildPrideDB) ~= "table" then return end
    if strtrim(rest or ""):lower() == "test" then return N.Test() end
    GuildPrideDB.nodeGlow = not GuildPrideDB.nodeGlow
    N.Refresh()
    ns.Print(GuildPrideDB.nodeGlow and L["Funkeln an: Das nächste Kraut, Erz oder Questobjekt funkelt. Rot heißt: Fertigkeit reicht noch nicht, blau: Quest."] or L["Funkeln aus."])
end)
