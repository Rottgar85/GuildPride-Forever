-- GuildPride Handwerk: Angel-Helfer
-- Mit Angel in der Hand erscheint eine kleine Leiste: „Auswerfen“, „Köder“ (bester Köder aus
-- den Taschen), Angel-Fertigkeit, ob ein Köder drauf ist, und der Fang dieser Sitzung mit Wert.
-- Gezählt wird auch insgesamt: GuildPrideDB.craftFishStats = { total = { [itemID] = n }, casts }
-- Sichere Knöpfe (SecureActionButton): ein-/ausblenden nur außerhalb des Kampfes.
-- Schalter: craftFish
local ADDON, ns = ...
local L = ns.L
local Craft = ns.Craft

local F = {}
ns.CraftFish = F

local FISHING = 7620
-- Köder, bester zuerst: { itemID, Bonus }
F.LURES = { { 6533, 100 }, { 7307, 75 }, { 6532, 75 }, { 6811, 50 }, { 6530, 50 }, { 6529, 25 } }

local function Opt() return not (type(GuildPrideDB) == "table" and GuildPrideDB.craftFish == false) end
local function Stats()
    if type(GuildPrideDB) ~= "table" then return { total = {} } end
    if ns.MigrateSwitchData then ns.MigrateSwitchData(GuildPrideDB) end
    GuildPrideDB.craftFishStats = type(GuildPrideDB.craftFishStats) == "table" and GuildPrideDB.craftFishStats or {}
    local s = GuildPrideDB.craftFishStats
    s.total = type(s.total) == "table" and s.total or {}
    return s
end
F.Stats = Stats
F.session = {}

-- Angel in der Waffenhand?
function F.HasPole()
    local id = GetInventoryItemID and GetInventoryItemID("player", 16)
    if not id then return false end
    local f = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not f then return false end
    local _, _, _, _, _, classID, subID = f(id)
    return classID == 2 and subID == 20
end

function F.BestLure()
    for _, l in ipairs(F.LURES) do
        if Craft.Count(l[1]) > 0 then return l[1], l[2] end
    end
end

function F.HasLure()
    if not GetWeaponEnchantInfo then return nil end
    local has = GetWeaponEnchantInfo()
    return has and true or false
end

-- Was ein Stück Fang dir bringt: Händler-Verkaufspreis oder AH-Preis nach 5 % Gebühr, je nachdem was mehr ist
function F.ItemValue(id)
    local best = tonumber((select(11, ns.ItemInfo(id)))) or 0
    local AH = ns.AH
    local ah = AH and AH.PriceFor and AH.Key and tonumber((AH.PriceFor(AH.Key(id))))
    if ah and ah * 0.95 > best then best = ah * 0.95 end
    return math.floor(best + 0.5)
end

-- Wert des Fangs dieser Sitzung
function F.SessionValue()
    local sum, n = 0, 0
    for id, k in pairs(F.session) do
        n = n + k
        sum = sum + F.ItemValue(id) * k
    end
    return sum, n
end

-- „Ihr erhaltet Beute: [X]x3.“ → itemID, Anzahl (nur eigene Beute; Muster aus den Spieltexten)
local function LootPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    fmt = fmt:gsub("%%%d%$", "%%")                          -- %1$s → %s
    fmt = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")    -- Sonderzeichen schützen
    fmt = fmt:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. fmt
end

function F.ParseLoot(msg)
    if type(msg) ~= "string" then return nil end
    for _, fmt in ipairs({ LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_PUSHED_SELF_MULTIPLE, LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF }) do
        local pat = LootPattern(fmt)
        if pat then
            local link, qty = msg:match(pat)
            local id = link and tonumber(link:match("item:(%d+)"))
            if id then return id, tonumber(qty) or 1 end
        end
    end
    return nil
end

-- Kam die Beute gerade vom Angeln? (während der Angel draußen ist bzw. kurz danach)
F.fishUntil = 0
function F.FromFishing()
    return GetTime() <= F.fishUntil
end

function F.Record(id, count, map)
    count = count or 1
    F.session[id] = (F.session[id] or 0) + count
    local s = Stats()
    s.total[id] = (s.total[id] or 0) + count
    -- wo es gebissen hat (für „Wo beißt was?“)
    if type(map) == "number" then
        s.where = type(s.where) == "table" and s.where or {}
        local w = type(s.where[id]) == "table" and s.where[id] or {}
        s.where[id] = w
        w[map] = (w[map] or 0) + count
    end
end

---------------------------------------------------------------------
-- Wo beißt was? Feste Liste plus das, was du selbst schon gefangen hast.
-- F.ZONES[itemID] = { Karten-IDs (häufigstes Gebiet zuerst) …, ord = Reihenfolge (grob nach Fertigkeit),
--                     note = "night"/"day"/"pool"/"winter"/"summer" }
-- Quelle: Wowhead Classic „Geangelt in“ (Stand 07.12.2026), Gebiete ab 1 % Anteil, höchstens 8,
-- ohne Schlachtfelder. Eigene Zusammenstellung.
---------------------------------------------------------------------
F.ZONES = {
    [6291] = { 1426, 1412, 1429, 1420, 1438, 1411, 1431, 1453, ord = 1 },   -- Raw Brilliant Smallfish
    [6303] = { 1411, 1438, 1436, 1439, 1421, 1413, 1420, ord = 2 },   -- Raw Slitherskin Mackerel
    [6289] = { 1456, 1453, 1457, 1454, 1458, 1412, 1426, 1429, ord = 3 },   -- Raw Longjaw Mud Snapper
    [6317] = { 1432, ord = 4 },   -- Raw Loch Frenzy
    [6358] = { 1436, 1421, 1437, 1413, 1439, 1424, 1434, 1443, ord = 5 },   -- Oily Blackmouth
    [6361] = { 1437, 1436, 1440, 1439, 1421, 1424, 1413, ord = 6 },   -- Raw Rainbow Fin Albacore
    [6522] = { 1413, 1419, 1458, ord = 7 },   -- Deviate Fish
    [21071] = { 1424, 1432, 1442, 1440, 1421, ord = 8 },   -- Raw Sagefish
    [6308] = { 1433, 1442, 1431, 1440, 1441, 1417, 1454, 1457, ord = 9 },   -- Raw Bristle Whisker Catfish
    [6362] = { 1435, 1445, 1434, 1443, 1417, 1446, 1425, 1420, ord = 10 },   -- Raw Rockscale Cod
    [6359] = { 1434, 1437, 1443, 1446, 1424, 1445, 1435, 1442, ord = 11 },   -- Firefin Snapper
    [8365] = { 1441, 1417, 1443, 1445, 1416, 1449, 1422, 1450, ord = 12 },   -- Raw Mithril Head Trout
    [21153] = { 1416, 1434, ord = 13 },   -- Raw Greater Sagefish
    [4603] = { 1446, 1425, 1435, 1447, 1445, 1444, 1434, 1443, ord = 14 },   -- Raw Spotted Yellowtail
    [13754] = { 1446, 1425, 1447, 1444, ord = 15 },   -- Raw Glossy Mightfish
    [13758] = { 1448, 1422, 1450, 1449, 1444, 1425, 1423, 1452, ord = 16 },   -- Raw Redgill
    [13759] = { 1450, 1449, 1422, 1452, 1423, 1430, 1448, 1444, ord = 17, note = "night" },   -- Raw Nightfin Snapper
    [13760] = { 1451, 1423, 1430, 1452, 1448, 1428, 1422, 1449, ord = 18, note = "day" },   -- Raw Sunscale Salmon
    [13889] = { 1430, 1452, 1423, 1451, 1428, 1431, 1419, ord = 19 },   -- Raw Whitescale Salmon
    [13757] = { 1451, 1428, 1430, 1423, 1452, 1458, 1448, 1431, ord = 20 },   -- Lightning Eel
    [13755] = { 1447, 1446, 1425, 1444, ord = 21, note = "winter" },   -- Winter Squid
    [13756] = { 1423, 1425, 1446, 1447, ord = 22, note = "summer" },   -- Raw Summer Bass
    [13422] = { 1446, 1447, 1423, 1425, 1444, 1434, ord = 23, note = "pool" },   -- Stonescale Eel
    [13888] = { 1423, 1447, ord = 24 },   -- Darkclaw Lobster
    [13893] = { 1423, 1447, ord = 25 },   -- Large Raw Mightfish
}
F.NOTES = { night = L["nur nachts"], day = L["nur tagsüber"], pool = L["nur aus Fischschwärmen"],
            winter = L["nur im Winter"], summer = L["nur im Sommer"] }

local function IsFishItem(id)
    if F.ZONES[id] then return true end
    local w = Stats().where
    return type(w) == "table" and type(w[id]) == "table"
end
F.IsFish = IsFishItem

-- Gebiete eines Fischs: { { map, caught = n } }, eigene Fänge zuerst, dann die feste Liste
function F.ZonesOf(id)
    local out, seen = {}, {}
    local w = Stats().where
    local mine = type(w) == "table" and type(w[id]) == "table" and w[id] or {}
    for map, n in pairs(mine) do
        if type(map) == "number" then out[#out + 1] = { map = map, caught = n }; seen[map] = true end
    end
    table.sort(out, function(a, b) return a.caught > b.caught end)
    for _, map in ipairs(F.ZONES[id] or {}) do
        if not seen[map] then out[#out + 1] = { map = map, caught = 0 }; seen[map] = true end
    end
    return out
end

-- Reihenfolge der Liste (grob nach Fertigkeit), selbst gefangene unbekannte Fische ans Ende
function F.ByOrder(a, b)
    local sa, sb = (F.ZONES[a] or {}).ord or 999, (F.ZONES[b] or {}).ord or 999
    if sa ~= sb then return sa < sb end
    return a < b
end

-- Fische in einem Gebiet: { itemID … }, grob nach Fertigkeit
function F.Here(map)
    local out, seen = {}, {}
    if not map then return out end
    for id, z in pairs(F.ZONES) do
        for _, m in ipairs(z) do if m == map then out[#out + 1] = id; seen[id] = true; break end end
    end
    local w = Stats().where
    for id, maps in pairs(type(w) == "table" and w or {}) do
        if not seen[id] and type(maps) == "table" and maps[map] then out[#out + 1] = id; seen[id] = true end
    end
    table.sort(out, F.ByOrder)
    return out
end

-- Alle bekannten Fische: { itemID … }
function F.AllFish()
    local out, seen = {}, {}
    for id in pairs(F.ZONES) do out[#out + 1] = id; seen[id] = true end
    local w = Stats().where
    for id in pairs(type(w) == "table" and w or {}) do
        if not seen[id] and type(id) == "number" then out[#out + 1] = id end
    end
    table.sort(out, F.ByOrder)
    return out
end

local function ZoneName(map) return ns.CraftNPC and ns.CraftNPC.ZoneName(map) or tostring(map) end

-- Name eines Fischs. Kennt das Spiel ihn noch nicht (nie in der Tasche gehabt), fordern wir die
-- Daten an; GET_ITEM_INFO_RECEIVED frischt danach Liste und Leiste auf.
F.pending = {}
local function RequestItem(id)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
function F.Name(id)
    local n = Craft.ItemName(id)
    if type(n) == "string" and n:sub(1, 1) ~= "#" then return n end
    F.pending[id] = true
    RequestItem(id)
    return "|cff888888" .. L["(lädt …)"] .. "|r"
end

-- Alle Fische der Liste vorab anfordern (nach dem Einloggen, damit die Namen bereit sind)
function F.Preload()
    for id in pairs(F.ZONES) do
        local n = Craft.ItemName(id)
        if not (type(n) == "string" and n:sub(1, 1) ~= "#") then F.pending[id] = true; RequestItem(id) end
    end
end

-- Daten eines angeforderten Fischs sind da: was ihn zeigt, neu zeichnen
function F.OnItemInfo(id)
    if not (id and F.pending[id]) then return false end
    F.pending[id] = nil
    ns.Debounce("fishNames", 0.3, function()
        if F.ListShown() then F.ShowList() end
        F.Refresh()
    end)
    return true
end

-- „Westfall, Dunkelküste (+2)“
function F.ZoneText(id, max)
    max = max or 3
    local names = {}
    local zones = F.ZonesOf(id)
    for i = 1, math.min(max, #zones) do names[#names + 1] = ZoneName(zones[i].map) end
    local text = table.concat(names, ", ")
    if #zones > max then text = text .. (" (+%d)"):format(#zones - max) end
    return text
end

function F.NoteText(id)
    local z = F.ZONES[id]
    local key = z and z.note
    return key and F.NOTES[key] or nil
end

-- Karte: Gebiete des gewählten Fischs markieren (Punkt in der Gebietsmitte)
F.mapFish = nil
if ns.AddMapSource then
    ns.AddMapSource(function(shown)
        local list = {}
        local id = F.mapFish
        if not (id and shown) then return list end
        local Translate = ns.Zettel and ns.Zettel.Translate
        local icon = ns.Craft and ns.Craft.ItemIcon and ns.Craft.ItemIcon(id) or "Interface\\Icons\\INV_Misc_Fish_02"
        for _, z in ipairs(F.ZonesOf(id)) do
            local x, y
            if z.map == shown then x, y = 0.5, 0.5 elseif Translate then x, y = Translate(z.map, 0.5, 0.5, shown) end
            if x then
                list[#list + 1] = { x = x, y = y, tex = icon, size = 24, ring = true, glow = z.caught > 0,
                    enter = function(pin)
                        GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
                        GameTooltip:AddLine(F.Name(id), 1, 0.82, 0)
                        GameTooltip:AddLine(ZoneName(z.map), 1, 1, 1)
                        if z.caught > 0 then GameTooltip:AddLine((L["Hier schon %d gefangen"]):format(z.caught), 0.25, 1, 0.25) end
                        local note = F.NoteText(id)
                        if note then GameTooltip:AddLine(note, 1, 0.6, 0.2) end
                        GameTooltip:Show()
                    end }
            end
        end
        return list
    end)
end

-- Fisch auf der Karte zeigen: Kontinent mit allen Gebieten (oder dein Gebiet, wenn er hier beißt)
function F.ShowFish(id)
    local zones = F.ZonesOf(id)
    if #zones == 0 then ns.Print(L["Für diesen Fisch kennt GuildPride noch kein Gebiet."]); return false end
    F.mapFish = id
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local target = zones[1].map
    for _, z in ipairs(zones) do if z.map == here then target = here end end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(target)
    local parent = type(info) == "table" and type(info.parentMapID) == "number" and info.parentMapID or nil
    if target ~= here and parent and parent > 0 then target = parent end
    if ns.CraftNPC then ns.CraftNPC.OpenMap(target) end
    if ns.RefreshMapPins then ns.RefreshMapPins(true) end
    ns.Print(F.Name(id) .. ": " .. F.ZoneText(id, 8))
    return true
end

-- Liste „Wo beißt was?“
local fishWin
function F.ListLines()
    local lines, ids = {}, {}
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local hereSet = {}
    for _, id in ipairs(F.Here(here)) do hereSet[id] = true end
    for _, id in ipairs(F.AllFish()) do
        local note = F.NoteText(id)
        local caught = Stats().total[id] or 0
        lines[#lines + 1] = ("%s%s|r  |cffaaaaaa%s|r%s%s"):format(hereSet[id] and "|cff40ff40" or "|cffffffff",
            F.Name(id), F.ZoneText(id, 4), note and ("  |cffff9933" .. note .. "|r") or "",
            caught > 0 and ("  |cff777777" .. (L["%d gefangen"]):format(caught) .. "|r") or "")
        ids[#ids + 1] = id
    end
    return lines, ids
end

function F.ListShown() return fishWin ~= nil and fishWin:IsShown() end

function F.ShowList()
    if not fishWin then
        fishWin = ns.ListWindow({ name = "GuildPrideFishWhere", title = L["Wo beißt was?"],
            sub = L["Grün: beißt in deinem Gebiet · Klick: Gebiete auf der Karte"], rows = 16, width = 560,
            empty = L["Noch keine Fische bekannt – angle einfach, GuildPride merkt sich, wo was beißt."] })
        for i, r in ipairs(fishWin.rows) do
            r:EnableMouse(true)
            r:SetScript("OnMouseUp", function()
                local id = fishWin.ids and fishWin.ids[i + fishWin.offset]
                if id then F.ShowFish(id) end
            end)
            r:SetScript("OnEnter", function(self)
                local id = fishWin.ids and fishWin.ids[i + fishWin.offset]
                if not id then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetHyperlink("item:" .. id) end
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", GameTooltip_Hide)
        end
    end
    local lines, ids = F.ListLines()
    fishWin.ids = ids
    fishWin:SetLines(lines)
    fishWin:Show()
end

if ns.Command then ns.Command({ "fische", "fish" }, function() F.ShowList() end) end

-- Tooltip eines Fischs: wo er beißt
if ns.Tip and ns.Tip.Add then
    ns.Tip.Add(35, function(ctx)
        if not (Opt() and ctx.id and IsFishItem(ctx.id)) then return nil end
        local text = F.ZoneText(ctx.id, 4)
        if text == "" then return nil end
        local note = F.NoteText(ctx.id)
        return { { "|cff8899aa" .. (L["Angeln: %s"]):format(text) .. (note and (" – " .. note) or "") .. "|r" } }
    end)
end

-- Zaubername „Angeln“: aus deinem Beruf (sicher in deiner Sprache), sonst über die Zauber-ID
function F.SpellName()
    local _, _, name = Craft.Skill(356)
    if type(name) == "string" and name ~= "" then return name end
    local n = Craft.RecipeName(FISHING)
    if n and not n:find("^#") then return n end
    return ns.IS_GERMAN and "Angeln" or "Fishing"
end

---------------------------------------------------------------------
-- Eine Taste für alles: auswerfen und (während die Angel draußen ist) den Schwimmer einholen.
-- Gilt nur, solange die Angel in der Hand ist und kein Kampf läuft (Override-Binding),
-- danach hat die Taste wieder ihre normale Belegung. Einholen läuft über „Mit Ziel
-- interagieren“ (Soft-Target auf den Schwimmer) – dafür setzen wir die Soft-Interact-CVars
-- beim Angeln und stellen die alten Werte danach wieder her.
---------------------------------------------------------------------
F.FISHING_SPELLS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true }
local MODS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

-- Taste/Maustaste in Binding-Schreibweise („ALT-CTRL-SHIFT-F“); nil = nicht erlaubt,
-- false = abbrechen (Esc). Linke/rechte Maustaste sind tabu (sonst ginge nichts mehr).
function F.KeyName(key, shift, ctrl, alt)
    if type(key) ~= "string" or key == "" then return nil end
    if key == "ESCAPE" then return false end
    if MODS[key] or key == "LeftButton" or key == "RightButton" then return nil end
    key = MOUSE[key] or key
    return (alt and "ALT-" or "") .. (ctrl and "CTRL-" or "") .. (shift and "SHIFT-" or "") .. key
end

function F.Key()
    local k = type(GuildPrideDB) == "table" and GuildPrideDB.craftFishKey
    return type(k) == "string" and k ~= "" and k or nil
end

function F.IsFishing(spellID)
    if F.FISHING_SPELLS[spellID] then return true end
    local name = UnitChannelInfo and UnitChannelInfo("player")
    return name ~= nil and name == F.SpellName()
end

-- Soft-Interact für den Schwimmer (Reichweite ~20 m statt 10 m)
local SOFT = { SoftTargetInteract = "3", SoftTargetInteractRange = "30", SoftTargetInteractArc = "2" }
local softSaved
local function GetCV(k) return C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(k) or (GetCVar and GetCVar(k)) end
local function SetCV(k, v)
    if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, k, v) elseif SetCVar then pcall(SetCVar, k, v) end
end
function F.SoftOn()
    if softSaved or InCombatLockdown() then return end
    softSaved = {}
    for k, v in pairs(SOFT) do
        local old = GetCV(k)
        if old ~= nil then softSaved[k] = old; SetCV(k, v) end
    end
end
function F.SoftOff()
    if not softSaved or InCombatLockdown() then return end
    for k, v in pairs(softSaved) do SetCV(k, v) end
    softSaved = nil
    if ns.NodeGlow then ns.NodeGlow.Settle() end   -- das Funkeln braucht dieselben Einstellungen und hat gewartet
end
function F.SoftHeld() return softSaved ~= nil end

-- Bis 2.82.0 blieben die Werte nach dem Ausloggen mit angelegter Angel stehen, die eigenen sind verloren.
-- Stehen genau diese drei noch da, einmalig zurück auf den Standard des Spiels.
function F.RepairSoft()
    if type(GuildPrideDB) ~= "table" or GuildPrideDB.fishSoftFixed or softSaved or InCombatLockdown() then return end
    GuildPrideDB.fishSoftFixed = true
    if not (C_CVar and C_CVar.GetCVarDefault) then return end
    for k, v in pairs(SOFT) do if tonumber(GetCV(k)) ~= tonumber(v) then return end end
    for k in pairs(SOFT) do
        local ok, std = pcall(C_CVar.GetCVarDefault, k)
        if ok and std ~= nil then SetCV(k, std) end
    end
end

---------------------------------------------------------------------
-- Leiste
---------------------------------------------------------------------
local bar
F.reeling = false

function F.ApplyKey()
    if not bar or InCombatLockdown() then return end
    ClearOverrideBindings(bar)
    local key = F.Key()
    if not (key and bar:IsShown()) then F.SoftOff(); return end
    F.SoftOn()
    if F.reeling then
        SetOverrideBinding(bar, true, key, "INTERACTTARGET")
    else
        SetOverrideBindingClick(bar, true, key, "GuildPrideFishCast", "LeftButton")
    end
end

local function KeyLabel()
    local k = F.Key()
    if not k then return L["Taste wählen"] end
    local short = GetBindingText and GetBindingText(k, "KEY_") or k
    return (L["Taste: %s"]):format(short)
end

local cap
function F.SetKey(key)
    if type(GuildPrideDB) ~= "table" then return end
    GuildPrideDB.craftFishKey = key
    if key then
        local used = GetBindingAction and GetBindingAction(key)
        if used and used ~= "" then
            local nice = GetBindingName and GetBindingName(used) or used
            ns.Print((L["Angel-Taste %s – solange du die Angel trägst, ersetzt sie: %s"]):format(key, nice))
        else
            ns.Print((L["Angel-Taste %s – einmal drücken: auswerfen, nochmal: einholen."]):format(key))
        end
    else
        ns.Print(L["Angel-Taste gelöscht."])
    end
    if bar and bar.key then bar.key:SetText(KeyLabel()) end
    F.ApplyKey()
end

local function Capture()
    if InCombatLockdown() then return end
    if not cap then
        cap = CreateFrame("Button", nil, UIParent)
        cap:SetAllPoints(UIParent)
        cap:SetFrameStrata("FULLSCREEN_DIALOG")
        cap:EnableMouse(true)
        cap:EnableKeyboard(true)
        cap:SetPropagateKeyboardInput(false)   -- einmal beim Erstellen, nie zur Laufzeit umschalten
        local bg = cap:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); ns.Paint(bg, "obsidian", 0.6)
        local t = cap:CreateFontString(nil, "OVERLAY", "GPFont_Large")
        t:SetPoint("CENTER"); t:SetText(L["Drück jetzt die Taste oder Maustaste fürs Angeln (Esc = abbrechen)"])
        local function Take(self, key)
            local k = F.KeyName(key, IsShiftKeyDown(), IsControlKeyDown(), IsAltKeyDown())
            if k == nil then return end
            self:Hide()
            if k then F.SetKey(k) end
        end
        cap:SetScript("OnKeyDown", Take)
        cap:SetScript("OnMouseDown", Take)
        cap:Hide()
    end
    cap:Show()
end
F.Capture = Capture

-- Ziehen beenden und Platz merken. In der Leiste liegen sichere Knöpfe: im Kampf darf sie sich
-- nicht bewegen, auch nicht anhalten (das erledigt PLAYER_REGEN_DISABLED kurz vor der Sperre)
local function StopDrag()
    if not (bar and bar.dragging) or InCombatLockdown() then return end
    bar.dragging = nil
    bar:StopMovingOrSizing()
    local p, _, rp, x, y = bar:GetPoint()
    GuildPrideDB.craftFishPos = { p, rp, x, y }
end

local function Build()
    if bar or InCombatLockdown() then return end
    bar = CreateFrame("Frame", "GuildPrideFishBar", UIParent, "BackdropTemplate")
    bar:SetSize(440, 74)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:EnableMouse(true)
    bar:SetMovable(true)
    bar:RegisterForDrag("LeftButton")
    bar.dragging = nil
    bar:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        self.dragging = true
        self:StartMoving()
    end)
    bar:SetScript("OnDragStop", StopDrag)
    if ns.SkinDialog then ns.SkinDialog(bar) end
    local pos = type(GuildPrideDB) == "table" and GuildPrideDB.craftFishPos
    if type(pos) == "table" then bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180) end

    local cast = CreateFrame("Button", "GuildPrideFishCast", bar, "UIPanelButtonTemplate,SecureActionButtonTemplate")
    cast:SetSize(96, 22); cast:SetPoint("BOTTOMLEFT", 10, 8)
    cast:SetText(L["Auswerfen"])
    -- Neuere Clients lösen sichere Knöpfe nur in der Phase aus, die „Aktion beim Drücken der
    -- Taste“ vorgibt – ohne diese Angabe wurde ein Mausklick (Loslassen) verworfen
    cast:RegisterForClicks("AnyUp", "AnyDown")
    cast:SetAttribute("useOnKeyDown", false)
    cast:SetAttribute("type", "spell")
    cast:SetAttribute("spell", F.SpellName())
    if ns.SkinButton then ns.SkinButton(cast) end
    bar.cast = cast

    local lure = CreateFrame("Button", "GuildPrideFishLure", bar, "UIPanelButtonTemplate,SecureActionButtonTemplate")
    lure:SetSize(96, 22); lure:SetPoint("LEFT", cast, "RIGHT", 6, 0)
    lure:SetText(L["Köder"])
    lure:RegisterForClicks("AnyUp", "AnyDown")
    lure:SetAttribute("useOnKeyDown", false)
    lure:SetAttribute("type", "item")
    lure:SetAttribute("target-slot", 16)
    if ns.SkinButton then ns.SkinButton(lure) end
    bar.lure = lure

    local key = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    key:SetSize(110, 22); key:SetPoint("LEFT", lure, "RIGHT", 6, 0)
    key:SetText(KeyLabel())
    key:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    key:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then F.SetKey(nil) else Capture() end
    end)
    key:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Eine Taste fürs Angeln"])
        GameTooltip:AddLine(L["Linksklick: Taste oder Maustaste wählen. Damit wirfst du aus – und solange die Angel draußen ist, holst du mit derselben Taste den Schwimmer ein."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Gilt nur mit Angel in der Hand und außerhalb des Kampfes. Rechtsklick: Taste löschen."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    key:SetScript("OnLeave", GameTooltip_Hide)
    if ns.SkinButton then ns.SkinButton(key) end
    bar.key = key

    local where = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    where:SetSize(96, 22); where:SetPoint("LEFT", key, "RIGHT", 6, 0)
    where:SetText(L["Wo beißt was?"])
    where:SetScript("OnClick", function() F.ShowList() end)
    where:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Wo beißt was?"])
        GameTooltip:AddLine(L["Alle Fische mit ihren Gebieten. Klick auf einen Fisch zeigt die Gebiete auf der Karte. Was du selbst fängst, merkt sich GuildPride mit Gebiet."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    where:SetScript("OnLeave", GameTooltip_Hide)
    if ns.SkinButton then ns.SkinButton(where) end
    bar.where = where

    bar.text = bar:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    bar.text:SetPoint("TOPLEFT", 10, -8); bar.text:SetPoint("RIGHT", -10, 0)
    bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)
    bar.here = bar:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    bar.here:SetPoint("TOPLEFT", 10, -25); bar.here:SetPoint("RIGHT", -10, 0)
    bar.here:SetJustifyH("LEFT"); bar.here:SetWordWrap(false)
    bar:Hide()
end

-- „Hier beißen: Brassbarbe, Schlammschnapper …“ (grau: nur zu bestimmten Zeiten oder aus Schwärmen)
function F.HereText()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local ids = F.Here(map)
    if #ids == 0 then return "|cff888888" .. L["Hier beißen: noch unbekannt"] .. "|r" end
    local names = {}
    for i = 1, math.min(5, #ids) do
        names[#names + 1] = (F.NoteText(ids[i]) and "|cff888888" or "|cffffffff") .. F.Name(ids[i]) .. "|r"
    end
    return "|cffffd100" .. L["Hier beißen:"] .. "|r " .. table.concat(names, ", ") .. (#ids > 5 and (" (+" .. (#ids - 5) .. ")") or "")
end

function F.Refresh()
    if not bar then return end
    local skill, max = Craft.Skill(356)
    local lure = F.HasLure()
    local value, n = F.SessionValue()
    local money = ns.AH and ns.AH.Money or tostring
    bar.text:SetText(("|cffffd100%s|r %s  ·  %s  ·  %s"):format(L["Angeln"],
        skill and (skill .. "/" .. (max or 0)) or "?",
        lure and ("|cff40ff40" .. L["Köder drauf"] .. "|r") or ("|cffff8040" .. L["kein Köder"] .. "|r"),
        (L["Fang %d (≈ %s)"]):format(n, money(value))))
    bar.here:SetText(F.HereText())
    if not InCombatLockdown() then
        bar.cast:SetAttribute("spell", F.SpellName())
        local id = F.BestLure()
        bar.lure:SetAttribute("item", id and ("item:" .. id) or nil)
        bar.lure:SetEnabled(id ~= nil)
    end
end

function F.Update()
    if InCombatLockdown() then return end
    local want = Opt() and F.HasPole()
    if want then Build() end
    if bar then bar:SetShown(want); F.Refresh() end
    F.reeling = false
    F.ApplyKey()
end

local stopToken = 0
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED", "PLAYER_LOGOUT", "CHAT_MSG_LOOT", "BAG_UPDATE_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP", "ZONE_CHANGED_NEW_AREA", "GET_ITEM_INFO_RECEIVED")
function F.OnEvent(_, event, arg, _, spellID)
    if event == "PLAYER_LOGOUT" then F.SoftOff(); return end   -- sonst speichert das Spiel die geliehenen Werte
    if ns.IsSecret(arg) then return end   -- geschützte Chat-Zeilen: schon der Vergleich würde abstürzen
    if event == "GET_ITEM_INFO_RECEIVED" then F.OnItemInfo(tonumber(arg)); return end
    if event == "PLAYER_LOGIN" then ns.Try(F.RepairSoft) end
    if event == "PLAYER_LOGIN" then C_Timer.After(5, function() ns.Try(F.Preload) end) end
    -- Angel-Zeitfenster merken (unabhängig von Leiste und Taste)
    if arg == "player" and event == "UNIT_SPELLCAST_CHANNEL_START" and F.IsFishing(spellID) then
        F.fishUntil = GetTime() + 40
    elseif arg == "player" and event == "UNIT_SPELLCAST_CHANNEL_STOP" and F.fishUntil > GetTime() then
        F.fishUntil = GetTime() + 5
    end
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        -- Angel ist draußen: dieselbe Taste holt jetzt ein
        if arg == "player" and bar and bar:IsShown() and F.IsFishing(spellID) then
            stopToken = stopToken + 1
            F.reeling = true
            F.ApplyKey()
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        -- kurz warten, damit das Loslassen der Einhol-Taste nicht gleich neu auswirft
        if arg == "player" and F.reeling then
            stopToken = stopToken + 1
            local my = stopToken
            C_Timer.After(0.4, function()
                if my ~= stopToken then return end
                F.reeling = false
                F.ApplyKey()
            end)
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- letzte Gelegenheit vor der Kampfsperre: Taste wieder normal belegen
        StopDrag()
        if bar then ClearOverrideBindings(bar) end
        F.reeling = false
        F.SoftOff()
    elseif event == "CHAT_MSG_LOOT" then
        if F.FromFishing() then
            local id, qty = F.ParseLoot(arg)
            local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            if id then F.Record(id, qty, type(map) == "number" and map or nil); F.Refresh() end
        end
    elseif event == "UNIT_INVENTORY_CHANGED" and arg ~= "player" then
        return
    elseif event == "BAG_UPDATE_DELAYED" then
        F.Refresh()
    else
        C_Timer.After(0.5, F.Update)
    end
end
ev:SetScript("OnEvent", F.OnEvent)
