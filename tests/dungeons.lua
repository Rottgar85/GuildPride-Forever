-- Tests: Dungeons (Dungeons/GuildPrideDungeons.lua und die erzeugten Daten)
return function(test, eq, W, ns)
    W.Load("GuildPrideDungeonData.lua")
    W.Load("GuildPrideDungeons.lua")
    local D = ns.Dungeons

    -- Spielfunktionen für einen Test ersetzen und danach zurücksetzen
    local function with(env, fn)
        local old = { GetInstanceInfo, C_TooltipInfo, GuildPrideDB.dungeonMapAuto, GuildPrideDB.dungeonWing, D.ShowMap, D.HideMap }
        local shown = {}
        GetInstanceInfo = function() return "x", env.id and "party" or "none", 1, "", 5, 0, false, env.id or 0 end
        D.ShowMap = function(d) shown[#shown + 1] = d.key end
        D.HideMap = function() shown[#shown + 1] = "zu" end
        GuildPrideDB.dungeonMapAuto, GuildPrideDB.dungeonWing = true, nil
        D.Left()
        local ok, err = pcall(fn, shown)
        GetInstanceInfo, C_TooltipInfo, GuildPrideDB.dungeonMapAuto, GuildPrideDB.dungeonWing, D.ShowMap, D.HideMap = unpack(old, 1, 6)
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

    test("Dungeons: jeder Dungeon hat Kartenbilder, deren Ausschnitt im Gitter liegt", function()
        for _, d in ipairs(ns.DungeonData) do
            eq(#d.floors > 0, true, d.key)
            for i, f in ipairs(d.floors) do
                local rows = #f.tiles / f.cols
                eq(rows, math.floor(rows), d.key .. " " .. i)
                eq(f.view[1] >= 0 and f.view[1] + f.view[3] <= f.cols + 0.001, true, d.key .. " Breite")
                eq(f.view[2] >= 0 and f.view[2] + f.view[3] * 2 / 3 <= rows + 0.001, true, d.key .. " Höhe")
            end
        end
    end)

    test("Dungeons: Zeichnen schneidet die Kacheln auf den Ausschnitt zu und lässt leere weg", function()
        local made = {}
        local holder = { CreateTexture = function()
            local t = {}
            t.Hide = function() t.shown = false end
            t.Show = function() t.shown = true end
            t.SetTexture = function(_, id) t.id = id end
            t.SetTexCoord = function(_, ...) t.coord = { ... } end
            t.SetSize = function(_, w, h) t.w, t.h = w, h end
            t.ClearAllPoints = function() end
            t.SetPoint = function(_, _, _, _, x, y) t.x, t.y = x, y end
            made[#made + 1] = t
            return t
        end }
        -- 2×2 Kacheln, Ausschnitt ab der Mitte der ersten, 1,5 breit und 1 hoch; Kachel 2 fehlt
        local floor = { cols = 2, view = { 0.5, 0, 1.5 }, tiles = { 11, 0, 13, 14 } }
        local textures = {}
        eq(D.Draw(holder, textures, floor, 300, 200), true)
        eq(#made, 1)
        eq(made[1].id, 11)
        eq(table.concat(made[1].coord, ","), "0.5,1,0,1")
        eq(made[1].w, 100); eq(made[1].h, 200); eq(made[1].x, 0)
        eq(D.Draw(holder, textures, nil, 300, 200), false)
        eq(made[1].shown, false)
    end)

    test("Dungeons: wo bin ich? Instanznummer; bei mehreren Flügeln der zuletzt gewählte", function()
        with({ id = 36 }, function() eq(D.Here().key, "dm") end)
        with({ id = 189 }, function()
            eq(D.Here().key, "sm_gy")
            eq(#D.Wings(D.Here()), 4)
            D.SetWing(D.Get("sm_arm"))
            eq(D.Here().key, "sm_arm")
        end)
        with({}, function() eq(D.Here(), nil) end)
        with({ id = 999999 }, function() eq(D.Here(), nil) end)
    end)

    test("Dungeons: Karte geht beim Betreten einmal auf und schließt beim Verlassen", function()
        local env = { id = 36 }
        with(env, function(shown)
            D.Check(); D.Check()
            eq(table.concat(shown, ","), "dm")
            env.id = nil; D.Check()
            eq(table.concat(shown, ","), "dm,zu")
        end)
    end)

    test("Dungeons: Flügelwechsel öffnet nichts neu; Schalter aus öffnet nichts", function()
        with({ id = 189 }, function(shown)
            D.Check()
            D.SetWing(D.Get("sm_lib"))
            D.Check()
            eq(table.concat(shown, ","), "sm_gy")
        end)
        with({ id = 36 }, function(shown)
            GuildPrideDB.dungeonMapAuto = false
            D.Check()
            eq(#shown, 0)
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
