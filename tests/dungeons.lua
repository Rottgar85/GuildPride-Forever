-- Tests: Dungeons (Dungeons/GuildPrideDungeons.lua und die erzeugten Daten)
return function(test, eq, W, ns)
    W.Load("GuildPrideDungeonData.lua")
    W.Load("GuildPrideDungeons.lua")
    local D = ns.Dungeons

    -- Spielfunktionen für einen Test ersetzen und danach zurücksetzen
    local function with(env, fn)
        local old = { GetInstanceInfo, C_Map, C_TooltipInfo, GuildPrideDB.dungeonMapAuto, GuildPrideDB.dungeonArt, D.ShowMap, D.HideMap, ns.Print }
        local shown, printed = {}, {}
        GetInstanceInfo = function() return "x", env.id and "party" or "none", 1, "", 5, 0, false, env.id or 0 end
        C_Map = {
            GetBestMapForUnit = function() return env.ui end,
            GetMapInfo = function(id) return { mapID = id, name = "Karte " .. id, mapType = env.mapType or 4 } end,
            GetMapArtLayers = function(id) return env.art and env.art[id] and { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } or nil end,
            GetMapArtLayerTextures = function(id) return env.art and env.art[id] or nil end,
        }
        D.ShowMap = function(d, floor) shown[#shown + 1] = d.key .. ":" .. floor end
        D.HideMap = function() shown[#shown + 1] = "zu" end
        ns.Print = function(text) printed[#printed + 1] = text end
        GuildPrideDB.dungeonMapAuto, GuildPrideDB.dungeonArt = true, nil
        D.Left()
        local ok, err = pcall(fn, shown, printed)
        GetInstanceInfo, C_Map, C_TooltipInfo, GuildPrideDB.dungeonMapAuto, GuildPrideDB.dungeonArt, D.ShowMap, D.HideMap, ns.Print = unpack(old, 1, 8)
        D.Left()
        if not ok then error(err, 0) end
    end

    test("Dungeons: Daten vollständig und eindeutig", function()
        local seen, bosses = {}, 0
        for _, d in ipairs(ns.DungeonData) do
            eq(seen[d.key], nil, "Schlüssel doppelt: " .. d.key); seen[d.key] = true
            eq(d.min <= d.max, true, d.key)
            eq(#d.bosses > 0, true, d.key)
            bosses = bosses + #d.bosses
        end
        eq(#ns.DungeonData, 30)
        eq(bosses, 217)
        eq(D.Get("dm").map, 36)
        eq(D.Get("gibtsnicht"), nil)
    end)

    test("Dungeons: wo bin ich? Instanznummer, Flügel über die Ebene, draußen nichts", function()
        with({ id = 36, ui = 292 }, function()
            local d, floor = D.Here()
            eq(d.key, "dm"); eq(floor, 2)
        end)
        with({ id = 189, ui = 304 }, function() eq(D.Here().key, "sm_arm") end)
        with({ id = 429, ui = 237 }, function()
            local d, floor = D.Here()
            eq(d.key, "dmw"); eq(floor, 2)
        end)
        with({}, function() eq(D.Here(), nil) end)
        with({ id = 999999 }, function() eq(D.Here(), nil) end)
    end)

    test("Dungeons: Karte geht beim Betreten einmal auf, folgt der Ebene, schließt beim Verlassen", function()
        local env = { id = 36, ui = 291 }
        with(env, function(shown)
            D.Check(); D.Check()
            eq(table.concat(shown, ","), "dm:1")
            D.mapOpen = true
            env.ui = 292; D.Check()
            eq(table.concat(shown, ","), "dm:1,dm:2")
            env.id = nil; D.Check()
            eq(table.concat(shown, ","), "dm:1,dm:2,zu")
        end)
    end)

    test("Dungeons: vom Spieler geschlossen bleibt die Karte zu; Schalter aus öffnet nichts", function()
        local env = { id = 36, ui = 291 }
        with(env, function(shown)
            D.Check()
            D.mapOpen = false
            env.ui = 292; D.Check()
            eq(table.concat(shown, ","), "dm:1")
        end)
        with({ id = 36, ui = 291 }, function(shown)
            GuildPrideDB.dungeonMapAuto = false
            D.Check()
            eq(#shown, 0)
        end)
    end)

    test("Dungeons: neue Dungeons ohne Karte melden sich einmal; eine Spielkarte wird gemerkt", function()
        with({ id = 3065 }, function(shown, printed)
            D.Check(); D.Check()
            eq(#shown, 0); eq(#printed, 1)
        end)
        with({ id = 3065, ui = 5000, art = { [5000] = { 1, 2 } } }, function(shown)
            D.Check()
            eq(table.concat(shown, ","), "thanes:1")
            eq(GuildPrideDB.dungeonArt.thanes, 5000)
        end)
        -- eine Außenkarte (kein Dungeon-Typ) zählt nicht
        with({ id = 3065, ui = 1426, mapType = 3, art = { [1426] = { 1 } } }, function(shown)
            D.Check()
            eq(#shown, 0); eq(GuildPrideDB.dungeonArt and GuildPrideDB.dungeonArt.thanes, nil)
        end)
    end)

    test("Dungeons: Bossname aus dem Spiel, sonst der aus den Daten", function()
        with({}, function()
            C_TooltipInfo = { GetHyperlink = function(link)
                if link:find("-644-", 1, true) then return { lines = { { leftText = "Rhahk'Zor der Große" } } } end
            end }
            eq(D.BossName(644, "Rhahk'Zor"), "Rhahk'Zor der Große")
            eq(D.BossName(642, "Sneed's Shredder"), "Sneed's Shredder")
            eq(D.BossName(0, "Truhe"), "Truhe")
        end)
    end)
    -- Filter: Item-Art kommt aus GetItemInfoInstant (Platz, Klasse, Unterklasse)
    local ITEMS = {
        [1] = { "INVTYPE_HEAD", 4, 4 },         -- Plattenhelm
        [2] = { "INVTYPE_HEAD", 4, 1 },         -- Stoffhut
        [3] = { "INVTYPE_CLOAK", 4, 1 },        -- Umhang (Stoff, für alle)
        [4] = { "INVTYPE_2HWEAPON", 2, 10 },    -- Stab
        [5] = { "INVTYPE_WEAPONOFFHAND", 2, 15 }, -- Dolch für die Nebenhand
        [6] = { "INVTYPE_SHIELD", 4, 6 },
        [7] = { "", 12, 0 },                    -- Questgegenstand
        [8] = { "INVTYPE_ROBE", 4, 1 },
    }
    local function items(fn)
        local old = C_Item
        C_Item = { GetItemInfoInstant = function(id)
            local x = ITEMS[id]
            if x then return id, "t", "s", x[1], 0, x[2], x[3] end
        end }
        local ok, err = pcall(fn)
        C_Item = old
        if not ok then error(err, 0) end
    end
    local function fits(class, slot)
        local out = {}
        for id = 1, 9 do if D.Matches(id, class, slot) then out[#out + 1] = id end end
        return table.concat(out, ",")
    end

    test("Dungeons: Klassenfilter nach Rüstung und Waffen", function()
        W.Load("GuildPrideScalesArmorTypes.lua")
        items(function()
            eq(fits("WARRIOR"), "1,3,4,5,6")
            eq(fits("MAGE"), "2,3,4,8")
            eq(fits("ROGUE"), "3,5")
            eq(fits("PALADIN"), "1,3,6")
        end)
    end)

    test("Dungeons: Slotfilter, auch zusammen mit der Klasse; ohne Filter passt alles", function()
        items(function()
            eq(fits(nil, "head"), "1,2")
            eq(fits(nil, "chest"), "8")
            eq(fits(nil, "offhand"), "5,6")
            eq(fits("MAGE", "head"), "2")
            eq(fits(nil, nil), "1,2,3,4,5,6,7,8,9")
        end)
    end)

    test("Dungeons: Treffer nennen Dungeon und Boss, nach Stufe sortiert, auf Wunsch nur ein Dungeon", function()
        local keep = ns.DungeonData
        local dm, rfc = D.Get("dm"), D.Get("rfc")
        local bosses = { dm.bosses, dm.rares, dm.trash, rfc.bosses, rfc.rares, rfc.trash }
        dm.bosses, dm.rares, dm.trash = { { 1, "VanCleef", { 1, 7 } } }, {}, {}
        rfc.bosses, rfc.rares, rfc.trash = { { 2, "Taragaman", { 2 } } }, {}, { 1 }
        ns.DungeonData = { dm, rfc }
        local ok, err = pcall(items, function()
            local hits = D.Search(nil, "head")
            local text = {}
            for _, h in ipairs(hits) do text[#text + 1] = h.dungeon.key .. ":" .. h.entry .. ":" .. h.id end
            eq(table.concat(text, " "), "rfc:1:2 rfc:2:1 dm:1:1")
            eq(#D.Search(nil, "head", "dm"), 1)
        end)
        ns.DungeonData = keep
        dm.bosses, dm.rares, dm.trash, rfc.bosses, rfc.rares, rfc.trash = unpack(bosses, 1, 6)
        if not ok then error(err, 0) end
    end)
end
