-- Tests: Farmrouten (Crafting/GuildPrideFarmRoute.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.CraftGather then W.Load("GuildPrideCraftGather.lua") end
    W.Load("GuildPrideFarmRoute.lua")
    local FR, Craft, P = ns.FarmRoute, ns.Craft, ns.Planner
    local COPPER, TIN, PEACE = 2770, 2771, 2447   -- Kupfererz (186, ab 1), Zinnerz (186, ab 65), Friedensblume (182)
    local MAP = 1429

    -- Karte 1000 × 1000 m: Kartenanteil × 1000 = Meter
    local function world(_, x, y) return 0, x * 1000, y * 1000 end

    local function frtest(name, fn)
        test(name, function()
            local old = { GuildPrideDB.craftNodeList, GuildPrideDB.farmRouteData, GuildPrideDB.farmRoutes, Craft.Skill, ns.AH,
                GuildPrideDB.logisticsData, GuildPrideDB.craftChars, GuildPrideDB.craftTrack, Craft.Count, ns.Print, ns.CraftNPC }
            GuildPrideDB.craftNodeList, GuildPrideDB.farmRouteData, GuildPrideDB.farmRoutes = {}, nil, true
            GuildPrideDB.logisticsData, GuildPrideDB.craftChars, GuildPrideDB.craftTrack = nil, {}, {}
            ns.StoreRecheck("farmRouteData"); ns.StoreRecheck("logisticsData")
            local skills = { [186] = 100, [182] = 100 }
            Craft.Skill = function(line) return skills[line] end
            Craft.Count = function() return 0, 0 end
            local prices = {}
            ns.AH = { PriceFor = function(key) return prices[key] end, Money = function(c) return c .. "c" end }
            local said, wps = {}, {}
            ns.Print = function(m) said[#said + 1] = m end
            ns.CraftNPC = { Waypoint = function(map, x, y, title) wps[#wps + 1] = { map, x, y, title } end,
                            ZoneName = function(map) return "Zone" .. map end }
            local ok, err = pcall(fn, { nodes = GuildPrideDB.craftNodeList, skills = skills, prices = prices, said = said, wps = wps })
            GuildPrideDB.craftNodeList, GuildPrideDB.farmRouteData, GuildPrideDB.farmRoutes, Craft.Skill, ns.AH,
                GuildPrideDB.logisticsData, GuildPrideDB.craftChars, GuildPrideDB.craftTrack, Craft.Count, ns.Print, ns.CraftNPC = unpack(old, 1, 11)
            ns.StoreRecheck("farmRouteData"); ns.StoreRecheck("logisticsData")
            if FR.Window() then FR.Window():Hide() end
            local st = FR.State
            st.line, st.item, st.map, st.useful, st.step, st.route = 186, nil, nil, false, 0, nil
            if not ok then error(err, 0) end
        end)
    end

    local function square(nodes, item)
        nodes[MAP] = { { 0.1, 0.1, item, 1 }, { 0.9, 0.9, item, 2 }, { 0.1, 0.9, item, 3 }, { 0.9, 0.1, item, 4 } }
    end

    frtest("Farmrouten: Rundweg ohne Kreuzung – Quadrat wird außen herum gelaufen", function(s)
        square(s.nodes, COPPER)
        local r = FR.Build({ map = MAP, line = 186 }, { toWorld = world, speed = 10, travel = function() return 120 end, start = 1, needed = function() return 0 end })
        eq(#r.points, 4)
        eq(math.floor(r.length + 0.5), 3200, "4 × 800 m, keine Diagonale")
        eq(math.floor(r.loop + 0.5), 400, "3200 m × 1,25 / 10 m/s")
        eq(r.travel, 120)
        eq(r.items[COPPER], 4)
        eq(r.value, nil, "ohne Preis kein Wert")
        local warn = table.concat(r.missing, "\n")
        eq(warn:find("Auktionspreis", 1, true) ~= nil, true)
        eq(warn:find("Nur 4 Sammelpunkte", 1, true) ~= nil, true, "unter 5 Punkten ein Hinweis")
    end)

    frtest("Farmrouten: 2-opt verbessert die Nächster-Nachbar-Reihenfolge", function()
        local pts = {}
        for i, xy in ipairs({ { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 }, { 3, 1 }, { 2, 1 }, { 1, 1 }, { 0, 1 }, { 1.4, 0.5 } }) do
            pts[i] = { x = xy[1], y = xy[2], px = xy[1], py = xy[2] }
        end
        local order = FR.Order(pts, 1)
        eq(#order, 9)
        local seen = {}
        for _, p in ipairs(order) do seen[p] = true end
        local n = 0
        for _ in pairs(seen) do n = n + 1 end
        eq(n, 9, "jeder Punkt genau einmal")
        eq(FR.Length(order) < 9.2, true, "kurzer Rundweg: " .. FR.Length(order))
        eq(#FR.Order({ pts[1], pts[2] }), 2)
        eq(FR.Length({ pts[1] }), 0)
    end)

    frtest("Farmrouten: Fertigkeit filtert – zu hoch fällt weg, „nur mit Punkten“ ohne graue", function(s)
        s.nodes[MAP] = { { 0.1, 0.1, COPPER, 1 }, { 0.2, 0.2, TIN, 1 }, { 0.3, 0.3, PEACE, 1 }, { 0.4, 0.4, 999999, 1 } }
        s.skills[186] = 50
        eq(#FR.Points(MAP, { line = 186 }), 1, "Zinn ab 65 geht noch nicht")
        eq(#FR.Points(MAP, { line = 182 }), 1)
        eq(#FR.Points(MAP, {}), 2, "unbekanntes Item nie")
        s.skills[186] = 150
        eq(#FR.Points(MAP, { line = 186 }), 2)
        eq(#FR.Points(MAP, { line = 186, useful = true }), 1, "Kupfer bei 150 grau, Zinn noch grün")
        eq(#FR.Points(MAP, { item = TIN }), 1)
        s.skills[186] = nil
        eq(#FR.Points(MAP, { line = 186 }), 2, "Beruf unbekannt: alles zeigen")
    end)

    frtest("Farmrouten: Wert nur mit Preis und als Annahme, Bedarf → Runden, fehlende Weltkoordinaten offen genannt", function(s)
        square(s.nodes, COPPER)
        s.nodes[MAP][5] = { 0.5, 0.5, TIN, 5 }
        s.prices[tostring(COPPER)] = 100
        local r = FR.Build({ map = MAP, line = 186 }, { toWorld = world, speed = 10, travel = function() return nil end, start = 1,
            needed = function(id) return id == COPPER and 20 or 0 end })
        eq(r.value, 4 * 100 * FR.YIELD)
        eq(r.priced, 1)
        eq(r.needed[COPPER], 20); eq(r.needed[TIN], nil)
        eq(r.loops, 3, "20 / (4 × 2) aufgerundet")
        eq(table.concat(r.missing, "\n"):find("Anreisezeit unbekannt", 1, true) ~= nil, true)
        local lines = table.concat(FR.Lines(r), "\n")
        eq(lines:find("Annahme", 1, true) ~= nil, true)
        eq(lines:find("Noch gebraucht: 20", 1, true) ~= nil, true)
        local r2 = FR.Build({ map = MAP, line = 186 }, { toWorld = function() return nil end, travel = function() return 5 end, needed = function() return 0 end })
        eq(r2.length, nil); eq(r2.loop, nil)
        eq(table.concat(r2.missing, "\n"):find("Weltkoordinaten", 1, true) ~= nil, true)
        local r3 = FR.Build({ map = 42, line = 186 }, {})
        eq(#r3.points, 0); eq(#r3.missing, 1)
    end)

    frtest("Farmrouten: Gebiete nach Punkten, speichern ohne Doppel, löschen, alte Daten bereinigt", function(s)
        square(s.nodes, COPPER)
        s.nodes[12] = { { 0.5, 0.5, COPPER, 1 } }
        local maps = FR.Maps({ line = 186 })
        eq(#maps, 2); eq(maps[1].map, MAP); eq(maps[1].n, 4); eq(maps[1].name, "Zone" .. MAP)
        local r = FR.Save({ map = MAP, line = 186 }, "Kupfer")
        eq(r.name, "Kupfer")
        FR.Save({ map = 12, line = 186 }, "Kupfer")
        eq(#FR.DB().routes, 1); eq(FR.DB().routes[1].map, 12)
        eq(FR.Save({ map = MAP }, "").name, "Zone" .. MAP .. " – alles")
        eq(FR.Save({}, "x"), nil)
        eq(FR.Delete("Kupfer"), true); eq(FR.Delete("Kupfer"), false)
        GuildPrideDB.farmRouteData = { routes = { { name = "ok", map = 5, line = "x" }, { map = "y" }, "kaputt" } }
        ns.StoreRecheck("farmRouteData")
        eq(#FR.DB().routes, 1); eq(FR.DB().routes[1].line, nil); eq(FR.DB().v, 1)
    end)

    frtest("Farmrouten: Wegpunkte, Fenster, Tagesplaner bei Bedarf, Schalter aus", function(s)
        square(s.nodes, COPPER)
        local r = FR.Build({ map = MAP, line = 186 }, { toWorld = world, start = 1, travel = function() return 60 end, needed = function() return 0 end })
        eq(FR.Waypoint(r, 2), true)
        eq(s.wps[1][1], MAP); eq(s.wps[1][4]:find("2/4", 1, true) ~= nil, true)
        eq(FR.Waypoint(r, 9), false)
        FR.Open(true)
        eq(FR.Window():IsShown(), true)
        eq(FR.State.map, MAP)
        FR.Window().next:GetScript("OnClick")()
        eq(FR.State.step, 1)
        FR.Window().line:GetScript("OnClick")(); eq(FR.State.line, 182); eq(FR.State.map, nil, "keine Kräuterpunkte")
        FR.Window().line:GetScript("OnClick")()
        FR.Save({ map = MAP, line = 186 }, "R"); FR.Refresh()
        -- Tagesplaner: Kupfer gebraucht
        local function planned()
            for _, e in ipairs(P.Collect({ now = GetServerTime(), me = { level = 60 } })) do if e.id == "farm:" .. COPPER then return e end end
        end
        eq(planned(), nil, "ohne Bedarf nichts")
        ns.Logistics.SetNeed(Craft.Me(), COPPER, 30)
        local e = planned()
        eq(e ~= nil, true); eq(e.text:find("30", 1, true) ~= nil, true)
        GuildPrideDB.farmRoutes = false
        eq(planned(), nil)
        FR.Open(true)
        eq(s.said[#s.said]:find("aus", 1, true) ~= nil, true)
    end)
end
