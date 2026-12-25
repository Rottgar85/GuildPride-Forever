-- GuildPride Handwerk: Woher kommt ein vorgeschlagenes Rezept?
-- Für jeden Schritt der Leveling-Route: Lehrer (Rezept ohne Bauplan), Händler (Bauplan zu kaufen)
-- oder Gegner, die den Bauplan fallen lassen. Strg+Klick auf den Schritt (oder „Auf der Karte“)
-- markiert die Quelle auf der Weltkarte, öffnet die Karte dort und setzt einen Wegpunkt.
-- Rezepte außerhalb der Route: ns.CraftSourceData (Händler, Quest, Beute); Lehrer nur, wenn es kein Rezept-Item gibt.
-- Händler-Standorte: feste Liste (Wowhead Classic/Forever, Stand 07.12.2026, eigene Zusammenstellung),
-- sonst der im Spiel gelernte Standort (ns.CraftNPC.Seen).
local ADDON, ns = ...
local L = ns.L
local N, G = ns.CraftNPC, ns.CraftGuides

local S = {}

-- Questname aus dem Spiel, sonst die Nummer
local function QuestName(id)
    local api = C_QuestLog and C_QuestLog.GetTitleForQuestID
    local title = api and api(id)
    if type(title) == "string" and title ~= "" and not ns.IsSecret(title) then return title end
    return "#" .. tostring(id)
end
ns.CraftSource = S

-- Wer verkauft den Bauplan: [Bauplan-Item] = { { Name, Fraktion (A/H/N), Karte, x, y (Prozent), move = wechselt den Platz } }
-- Ohne Karte: place = Ort als Text (z. B. in einer Instanz).
local BRD = { de = "Schwarzfelstiefe (Instanz)", en = "Blackrock Depths (dungeon)" }
S.PATTERNS = {
    [8030] = { { "Magnus Frostwake", "N", 1422, 68, 77.4 } },   -- Plans: Ebon Shiv
    [251468] = { { "Pexmit", "N", 2482, 46.8, 80.4, move = true } },   -- Plans: Bold Dirk (Forever)
    [12819] = { { "Magnus Frostwake", "N", 1422, 68, 77.4 } },   -- Plans: Ornate Thorium Handaxe
    [9303] = { { "Alchemist Pestlezugg", "N", 1446, 50.8, 27 } },   -- Recipe: Philosopher's Stone
    [13477] = { { "Ulthir", "A", 1457, 55.4, 23.2 }, { "Algernon", "H", 1458, 51.4, 74.4 } },   -- Recipe: Superior Mana Potion
    [14472] = { { "Darnall", "N", 1450, 51.4, 33.2 } },   -- Pattern: Runecloth Cloak
    [14488] = { { "Darnall", "N", 1450, 51.4, 33.2 } },   -- Pattern: Runecloth Boots
    [254124] = { { "Pexmit", "N", 2482, 46.8, 80.4, move = true } },   -- Pattern: Runecloth Cuffs (Forever)
    [19215] = { { "Meilosh", "N", 1448, 65.6, 2.8 } },   -- Pattern: Wisdom of the Timbermaw
    [275580] = { { "Mishta", "N", 1451, 49.8, 36.4 } },   -- Pattern: Venomspew Gloves (Forever)
    [275581] = { { "Mishta", "N", 1451, 49.8, 36.4 } },   -- Pattern: Venomspew Cord (Forever)
    [275582] = { { "Mishta", "N", 1451, 49.8, 36.4 } },   -- Pattern: Venomspew Footpads (Forever)
    [14635] = { { "Rikqiz", "N", 1434, 28.4, 76 }, { "Vendor-Tron 1000", "N", 1443, 60.2, 38.2 } },   -- Pattern: Gem-studded Leather Belt
    [15725] = { { "Leonard Porter", "A", 1422, 43, 84.2 }, { "Werg Thickblade", "H", 1420, 83.2, 69.6 } },   -- Pattern: Wicked Leather Gauntlets
    [15724] = { { "Zannok Hidepiercer", "N", 1451, 81.8, 17.8 } },   -- Pattern: Heavy Scorpid Bracers
    [15762] = { { "Zannok Hidepiercer", "N", 1451, 81.8, 17.8 } },   -- Pattern: Heavy Scorpid Helm
    [16042] = { { "Sovik", "H", 1454, 75, 24.4 }, { "Gearcutter Cogspinner", "A", 1455, 67.8, 43 } },   -- Schematic: Thorium Widget
    [16047] = { { "Xizzer Fizzbolt", "N", 1452, 60.8, 38.4 } },   -- Schematic: Thorium Tube
    [11039] = { { "Dalria", "A", 1440, 35, 52 }, { "Kulwia", "H", 1442, 45.4, 59.4 } },   -- Formula: Enchant Cloak - Minor Agility
    [11101] = { { "Dalria", "A", 1440, 35, 52 }, { "Kulwia", "H", 1442, 45.4, 59.4 } },   -- Formula: Enchant Bracer - Lesser Strength
    [20754] = { { "Kania", "N", 1451, 52, 39.4 }, { "Lokhtos Darkbargainer", "N", place = BRD } },   -- Formula: Lesser Mana Oil
    [16217] = { { "Mythrin'dir", "A", 1457, 61, 17.4 }, { "Daniel Bartlett", "H", 1458, 64.2, 37.4 } },   -- Formula: Enchant Shield - Greater Stamina
    [16243] = { { "Lorelae Wintersong", "N", 1450, 48.2, 40 } },   -- Formula: Runed Arcanite Rod
    [16224] = { { "Lorelae Wintersong", "N", 1450, 48.2, 40 } },   -- Formula: Enchant Cloak - Superior Defense
    [6328] = { { "Tharynn Bouden", "A", 1429, 41.8, 67 }, { "Khara Deepwater", "A", 1432, 39.4, 39.2 }, { "Naal Mistrunner", "H", 1456, 50.2, 51.6 }, { "Nyoma", "A", 1438, 57.2, 61.2 }, { "Lizbeth Cromwell", "H", 1458, 81, 29.2 }, { "Tansy Puddlefizz", "A", 1455, 47.8, 6.4 }, { "Killian Sanatha", "H", 1421, 33, 17.8 }, { "Harn Longcast", "H", 1412, 46.6, 59.2 } },   -- Recipe: Longjaw Mud Snapper
    [6330] = { { "Lindea Rabonne", "A", 1424, 50, 62.6 }, { "Derak Nightfall", "H", 1424, 63, 19.4 }, { "Naal Mistrunner", "H", 1456, 50.2, 51.6 }, { "Sewa Mistrunner", "H", 1456, 55.2, 48 }, { "Kilxx", "N", 1413, 62.8, 38.2 }, { "Ronald Burch", "H", 1458, 62.4, 43.4 }, { "Catherine Leland", "A", 1453, 55, 69.4 } },   -- Recipe: Bristle Whisker Catfish
    [17062] = { { "Lindea Rabonne", "A", 1424, 50, 62.6 }, { "Kelsey Yance", "N", 1434, 28.2, 74.4 }, { "Stuart Fleming", "A", 1437, 8, 58.2 }, { "Shankys", "H", 1454, 69.8, 29.6 }, { "Heldan Galesong", "A", 1439, 37, 56.2 }, { "Lizbeth Cromwell", "H", 1458, 81, 29.2 }, { "Tansy Puddlefizz", "A", 1455, 47.8, 6.4 }, { "Wulan", "H", 1443, 26.2, 69.8 }, { "Wik'Tar", "H", 1440, 11.8, 34 } },   -- Recipe: Mithril Head Trout
    [13939] = { { "Gikkix", "N", 1446, 66.6, 22 } },   -- Recipe: Spotted Yellowtail
    [13948] = { { "Vivianna", "A", 1444, 31.2, 43.4 }, { "Sheendra Tallgrass", "H", 1444, 74.4, 42.8 } },   -- Recipe: Mightfish Steak
    [16112] = { { "Deneb Walker", "A", 1417, 27, 58.8 }, { "Balai Lok'Wein", "H", 1445, 36.4, 30.4 } },   -- Manual: Heavy Silk Bandage
    [16113] = { { "Deneb Walker", "A", 1417, 27, 58.8 }, { "Balai Lok'Wein", "H", 1445, 36.4, 30.4 } },   -- Manual: Mageweave Bandage
}

-- Baupläne, die (auch) von Gegnern fallen: [Bauplan-Item] = { { Name, Karte, x, y }, … }
-- Für die Route-Baupläne nennt Wowhead keine lohnenden Drops (alle beim Händler); die Tabelle
-- bleibt für spätere Schritte. x/y dürfen fehlen.
S.DROPS = {
}

local function MyFaction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Horde" and "H" or (f == "Alliance" and "A" or nil)
end

-- Name der Fraktion in deiner Sprache und Name der Stufe
local STANDING_EN = { [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
local function FactionName(id, fallback)
    local name
    if GetFactionInfoByID then name = GetFactionInfoByID(id) end
    if (ns.IsSecret and ns.IsSecret(name)) or type(name) ~= "string" or name == "" then name = fallback or ("#" .. id) end
    return name
end
local function StandingName(standing)
    local label = _G["FACTION_STANDING_LABEL" .. standing]
    return type(label) == "string" and label or STANDING_EN[standing] or tostring(standing)
end

-- Ruf, den dieser Händler für dieses Rezept-Item verlangt (Daten: Crafting/GuildPrideCraftVendorRepData.lua)
-- { faction, name, standing (0 = über Freundlich), label, quest, spec }; nil ohne Ruf
local byVendor
function S.VendorRep(vendor, item)
    local D = ns.CraftVendorRep
    if not D or not vendor or not item then return nil end
    if not byVendor then
        byVendor = {}
        for name, v in pairs(D.vendors) do
            local items = {}
            for i = 2, #v do
                for token in v[i][2]:gmatch("%S+") do
                    local a, b, step = token:match("^(%d+)%-?(%d*)/?(%d*)$")
                    for id = tonumber(a), tonumber(b) or tonumber(a), tonumber(step) or 1 do items[id] = v[i] end
                end
            end
            byVendor[name] = items
        end
    end
    local r = byVendor[vendor] and byVendor[vendor][item]
    if not r then return nil end
    local faction = D.vendors[vendor][1]
    return { faction = faction, name = FactionName(faction, D.factions[faction]), standing = r[1], quest = r.quest, spec = r.spec,
        label = r[1] > 0 and StandingName(r[1]) or (L["mehr als %s"]):format(StandingName(5)) }
end

-- „Gelkis – Wohlwollend“, dazu Quest oder Spezialisierung
local SPEC = { gloves = L["Handschuhe"], shoulders = L["Schultern"], boots = L["Stiefel"] }
function S.VendorRepText(rep)
    local text = rep.name .. " – " .. rep.label
    if rep.quest then
        local name = QuestName(rep.quest)
        text = text .. ", " .. (L["Quest: %s"]):format(name)
    end
    if rep.spec then text = text .. ", " .. (L["Spezialisierung: %s"]):format(SPEC[rep.spec]) end
    return text
end

-- „Ulthir (A) / Algernon (H)“ → { { name = "Ulthir", fac = "A" }, { name = "Algernon", fac = "H" } }
function S.VendorNames(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^/]+") do
        local fac = part:match("%((%a)%)")
        local name = strtrim((part:gsub("%(%a%)", "")))
        if name ~= "" then out[#out + 1] = { name = name, fac = fac } end
    end
    return out
end

-- Quellen eines Rezepts aus ns.CraftSourceData; nil = kein Rezept-Item bekannt (dann lehrt es der Lehrer).
-- Zweiter Wert: true, wenn es das Rezept auch beim Lehrer gibt.
local function FromData(spell, faction)
    local D = ns.CraftSourceData
    local text = D and D.recipes[spell]
    if not text then return nil end
    local out, others, seen, trainer = {}, {}, {}, false
    local function Add(kind, id, tag, quest, item)
        local n = D.npcs[id]
        if not n or seen[kind .. id] then return end
        seen[kind .. id] = true
        local src = { kind = kind, name = n[1], tag = tag, map = n[3], x = n[4] and n[4] / 100, y = n[5] and n[5] / 100, quest = quest,
            rep = kind == "vendor" and S.VendorRep(n[1], item) or nil }
        if kind ~= "drop" and n[2] ~= "N" and faction and n[2] ~= faction then
            src.fac = n[2]
            others[#others + 1] = src
        else
            out[#out + 1] = src
        end
    end
    for item in text:gmatch("[^|]+") do
        local id = tonumber(item:match("^%d+"))
        for tag, value in item:gmatch(";(%a)([^;]*)") do
            if tag == "v" then for npc in value:gmatch("%d+") do Add("vendor", tonumber(npc), L["Händler"], nil, id) end
            elseif tag == "q" then
                for quest, npc in value:gmatch("(%d+):?(%d*)") do
                    quest, npc = tonumber(quest), tonumber(npc)
                    if npc and D.npcs[npc] then Add("quest", npc, L["Questbelohnung"], quest)
                    else out[#out + 1] = { kind = "quest", tag = L["Questbelohnung"], quest = quest } end
                end
            elseif tag == "d" then for npc in value:gmatch("%d+") do Add("drop", tonumber(npc), L["Drop"]) end
            elseif tag == "w" and not seen.world then
                seen.world = true
                local a, b = value:match("(%d+)%-(%d+)")
                out[#out + 1] = { kind = "world", min = tonumber(a), max = tonumber(b) }
            elseif tag == "o" then seen.chest = true
            elseif tag == "t" then trainer = true end
        end
        seen.item = seen.item or id
    end
    -- nur bei der anderen Fraktion: trotzdem nennen, mit Fraktion dahinter
    if #out == 0 then out = others end
    if #out == 0 and seen.chest then out[1] = { kind = "chest" } end
    if #out == 0 and not trainer then out[1] = { kind = "unknown", item = seen.item } end
    return out, trainer
end

-- Händler (oder Questgeber) in deinem Gebiet zuerst
local function NearFirst(out)
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if type(here) ~= "number" then return end
    for i, src in ipairs(out) do
        if src.map == here then
            if i > 1 then table.remove(out, i); table.insert(out, 1, src) end
            return
        end
    end
end

-- Quellen eines Schritts: { { kind = "trainer"/"vendor"/"drop"/"quest"/"world"/"chest"/"unknown", name, tag, map, x, y (0–1) } }
-- map/x/y fehlen, wenn der Ort unbekannt ist.
function S.For(line, step, faction)
    local out = {}
    if type(step) ~= "table" or not step.spell then return out end
    faction = faction or MyFaction()
    if step.pattern then
        local seenAll = N.Seen()
        local function Learned(src)
            local seen = seenAll[src.name]
            if not src.map and type(seen) == "table" and seen.map then src.map, src.x, src.y = seen.map, seen.x, seen.y end
            src.rep = S.VendorRep(src.name, step.pattern)
            return src
        end
        local rows = S.PATTERNS[step.pattern]
        if rows then
            for _, r in ipairs(rows) do
                local fac = r[2] ~= "N" and r[2] or nil
                if not (fac and faction and fac ~= faction) then
                    out[#out + 1] = Learned({ kind = "vendor", name = r[1], tag = L["Händler"], map = r[3],
                        x = r[4] and r[4] / 100 or nil, y = r[5] and r[5] / 100 or nil,
                        move = r.move, place = r.place and G.Lang(r.place) or nil })
                end
            end
        else
            for _, v in ipairs(S.VendorNames(step.vendor)) do
                if not (v.fac and faction and v.fac ~= faction) then
                    out[#out + 1] = Learned({ kind = "vendor", name = v.name, tag = L["Händler"] })
                end
            end
        end
        NearFirst(out)
        for _, d in ipairs(S.DROPS[step.pattern] or {}) do
            out[#out + 1] = { kind = "drop", name = d[1], tag = L["Drop"], map = d[2],
                x = d[3] and d[3] / 100 or nil, y = d[4] and d[4] / 100 or nil }
        end
    else
        local data, trainer = FromData(step.spell, faction)
        if data then
            out = data
            NearFirst(out)
            if not trainer then return out end
        end
        local n = N.Best(line)
        if n then table.insert(out, 1, { kind = "trainer", name = n.name, tag = n.tag, map = n.map, x = n.x, y = n.y }) end
    end
    return out
end

-- Ruf, den das Rezept braucht (Daten: Crafting/GuildPrideCraftRepData.lua). Lehren zwei Items dasselbe Rezept
-- (Forever), gibt es mehrere Wege: Liste { { faction, name, standing, label, item }, … }, leichteste Stufe zuerst; nil ohne Ruf
function S.Rep(spell)
    local D = ns.CraftRepData
    local opts = D and D.recipes and D.recipes[spell]
    if not opts then return nil end
    local out = {}
    for _, r in ipairs(opts) do
        out[#out + 1] = { faction = r[2], name = FactionName(r[2], D.factions[r[2]]), standing = r[3], label = StandingName(r[3]), item = r[1] }
    end
    return out
end

function S.RepText(spell)
    local list = S.Rep(spell)
    if not list then return nil end
    local parts, seen = {}, {}
    for _, r in ipairs(list) do
        local t = (L["Ruf nötig: %s – %s"]):format(r.name, r.label)
        if not seen[t] then seen[t] = true; parts[#parts + 1] = t end
    end
    return table.concat(parts, " / ")
end

-- Kurztext für eine Quelle: „Händler: Pexmit (Tanaris)“
function S.Text(src)
    if src.kind == "world" then
        if (src.max or 0) == 0 then return L["Seltene Beute verschiedener Gegner"] end
        return (L["Zufällige Beute von Gegnern (Stufe %d–%d)"]):format(src.min, src.max)
    end
    if src.kind == "chest" then return L["Aus Truhen oder Behältern"] end
    if src.kind == "unknown" then return L["Bauplan nötig, Herkunft unbekannt"] end
    local where = src.map and (" (" .. N.ZoneName(src.map) .. ")") or (src.place and (" (" .. src.place .. ")") or "")
    if src.move then where = where .. " – " .. L["wechselt den Platz"] end
    if src.fac then where = where .. " – " .. (src.fac == "H" and "Horde" or L["Allianz"]) end
    if src.kind == "quest" then
        local name = QuestName(src.quest)
        return (L["Questbelohnung: %s"]):format(name .. (src.name and (" – " .. src.name .. where) or ""))
    end
    if src.kind == "trainer" then return (L["Lehrer: %s"]):format(src.name .. where) end
    if src.kind == "drop" then return (L["Drop: %s"]):format(src.name .. where) end
    if src.rep then where = where .. " – " .. (L["Ruf: %s"]):format(S.VendorRepText(src.rep)) end
    return (L["Händler: %s"]):format(src.name .. where)
end

-- Der Guide-Schritt zu einem Rezept (für die Rezept-Liste)
function S.StepFor(line, spell)
    for _, s in ipairs(G.Steps(line)) do
        if s.spell == spell then return s end
    end
end

---------------------------------------------------------------------
-- Karte: markierte Quellen (größer, mit Leuchten)
---------------------------------------------------------------------
S.focus = nil   -- { line, list }
local TEX = {
    trainer = "Interface\\Minimap\\Tracking\\Profession",
    vendor = "Interface\\Minimap\\Tracking\\Banker",
    quest = "Interface\\GossipFrame\\AvailableQuestIcon",
    drop = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
}

function S.Clear()
    S.focus = nil
    if ns.RefreshMapPins then ns.RefreshMapPins(true) end
end

local function PinEnter(pin, src, recipe)
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:AddLine(src.name, 1, 0.82, 0)
    GameTooltip:AddLine(src.tag or "", 1, 1, 1)
    if src.rep then GameTooltip:AddLine((L["Ruf: %s"]):format(S.VendorRepText(src.rep)), 1, 0.6, 0.2, true) end
    if recipe then GameTooltip:AddLine(recipe, 0.6, 0.8, 1, true) end
    if src.x then GameTooltip:AddLine(("%s  (%.1f, %.1f)"):format(N.ZoneName(src.map), src.x * 100, src.y * 100), 0.7, 0.7, 0.7) end
    GameTooltip:Show()
end

if ns.AddMapSource then
    ns.AddMapSource(function(shown)
        local list = {}
        local f = S.focus
        if not (f and shown) then return list end
        local Translate = ns.Zettel and ns.Zettel.Translate
        for _, src in ipairs(f.list) do
            local x, y
            if src.x then
                if src.map == shown then x, y = src.x, src.y elseif Translate then x, y = Translate(src.map, src.x, src.y, shown) end
            end
            if x then
                list[#list + 1] = { x = x, y = y, tex = TEX[src.kind] or TEX.vendor, size = 22, glow = true, level = 10,
                    enter = function(pin) PinEnter(pin, src, f.recipe) end }
            end
        end
        return list
    end)
end

-- Quellen eines Schritts auf der Karte zeigen; gibt die Zahl der Quellen mit Ort zurück
function S.Show(line, step)
    local list = S.For(line, step)
    if #list == 0 then
        ns.Print(L["Für diesen Schritt kennt GuildPride keine Bezugsquelle."])
        return 0
    end
    local recipe = step.spell and ns.Craft and ns.Craft.RecipeName(step.spell) or nil
    S.focus = { line = line, list = list, recipe = recipe }
    local repText = S.RepText(step.spell)
    if repText then ns.Print((recipe and (recipe .. " – ") or "") .. repText) end
    local placed, first, vendor = 0, nil, false
    for _, src in ipairs(list) do
        ns.Print((recipe and (recipe .. " – ") or "") .. S.Text(src)
            .. (src.x and ("  %.1f, %.1f"):format(src.x * 100, src.y * 100) or ""))
        if src.kind == "vendor" then vendor = true end
        if src.map then
            placed = placed + 1
            first = first or src
        end
    end
    if first then
        if first.x then N.Waypoint(first.map, first.x, first.y, first.name) end
        N.OpenMap(first.map)
    elseif vendor then
        ns.Print(L["Den Ort kennt GuildPride noch nicht – sprich den Händler einmal an, dann merkt es ihn sich."])
    end
    if ns.RefreshMapPins then ns.RefreshMapPins(true) end
    return placed
end
