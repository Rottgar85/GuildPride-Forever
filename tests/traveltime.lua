-- Tests: Reisezeit-Rechner (Travel/GuildPrideTravelTime.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.FlightData then W.Load("GuildPrideFlightData.lua") end
    if not ns.Flight then W.Load("GuildPrideFlight.lua") end
    if not ns.TransitData then W.Load("GuildPrideTransitData.lua") end
    if not ns.Transit then W.Load("GuildPrideTransit.lua") end
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    W.Load("GuildPrideTravelTime.lua")
    local TT, T, F, L = ns.Travel, ns.Transit, ns.Flight, ns.L
    local function near(a, b, tol) return math.abs(a - b) <= (tol or 0.5) end
    local function node(id, dx) local n = ns.FlightData.nodes[id]; return { c = n[1], x = n[2] + (dx or 0), y = n[3], name = n[4] } end
    local A = { faction = "A", class = "MAGE", now = T.Now() }
    local function opts(extra)
        local o = { faction = "A", class = "MAGE", now = T.Now(), fly = true, boat = true, useHearth = true }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local oldLog, oldTransit = GuildPrideDB.flightLog, GuildPrideDB.transit
    GuildPrideDB.flightLog, GuildPrideDB.transit = {}, nil

    test("Reisezeit: Fraktion der Flugpunkte aus dem Flugnetz, Brücken für beide", function()
        local col = TT.Colors()
        for _, id in ipairs({ 2, 6, 27, 7, 5, 26, 32, 19, 39, 73 }) do eq(col[id], "A", "Allianz " .. id) end
        for _, id in ipairs({ 23, 22, 11, 17, 25, 18, 40, 72, 53 }) do eq(col[id], "H", "Horde " .. id) end
        for _, id in ipairs({ 80, 79, 3242 }) do eq(col[id], "N", "beide " .. id) end
        eq(TT.NodeUsable(2, A), true); eq(TT.NodeUsable(23, A), false); eq(TT.NodeUsable(80, A), true)
        eq(TT.NodeUsable(62, A), false, "Nachthafen nur für Druiden")
        eq(TT.NodeUsable(62, { faction = "A", class = "DRUID" }), true)
        eq(TT.NodeUsable(5, { faction = "A", known = { [2] = true } }), false, "bekannte Flugpunkte gehen vor")
        eq(TT.NodeUsable(2, { faction = "A", known = { [2] = true } }), true)
    end)

    test("Reisezeit: Anleger aus den Fahrplänen, Tiefenbahn grob am Flugmeister, feindliche Orte", function()
        local docks, by = TT.Docks(), {}
        for _, d in ipairs(docks) do by[d.key] = d end
        local n = 0
        for _ in pairs(T.Services()) do n = n + 1 end
        eq(#docks, n * 2, "jede Verbindung zwei Seiten")
        local tram = by["d:tram-stormwind-ironforge|a"]
        eq(tram.rough, true); eq(tram.c, 0); eq(near(tram.x, -8840.6), true)
        local men = by["d:boat-menethil-theramore|a"]
        eq(men.c, 0); eq(near(men.x, -3905.2), true); eq(men.mode, "boat")
        eq(TT.DockHostile(men, "H"), true, "Menethil ist für die Horde feindlich")
        eq(TT.DockHostile(men, "A"), false)
        eq(TT.DockHostile(by["d:boat-bootybay-ratchet|a"], "H"), false, "Beutebucht für beide")
        eq(TT.DockHostile(by["d:boat-bootybay-ratchet|a"], "A"), false)
        eq(TT.DockHostile(by["d:zeppelin-orgrimmar-undercity|a"], "A"), true, "Zeppeline: Horde")
        eq(TT.DockHostile(tram, "H"), true, "Tiefenbahn: Allianz")
        eq(TT.DockHostile(men, nil), false, "ohne Fraktion nichts sperren")
    end)

    test("Reisezeit: Sturmwind → Seenhain fliegt, zu Fuß ist die zweite Wahl", function()
        local start, dest = node(2, 50), node(5, 30)
        dest.name = "Seenhain"
        local res = TT.Plan(start, dest, opts())
        eq(#res.legs, 3)
        eq(res.legs[1].kind, "walk"); eq(res.legs[2].kind, "fly"); eq(res.legs[3].kind, "walk")
        eq(res.legs[2].from.id, 2); eq(res.legs[2].to.id, 5); eq(res.legs[2].measured, false)
        local fly = F.Time({ 2, 5 })
        eq(near(res.total, 50 * TT.DETOUR / TT.WALK + fly + 30 * TT.DETOUR / TT.WALK, 0.01), true, "Summe der Teile: " .. res.total)
        local list = TT.Compare(start, dest, opts())
        eq(#list, 2, "Flug und zu Fuß (gleiche Wege nur einmal)")
        eq(TT.Summary(list[1]), L["zu Fuß"] .. " → " .. L["Flug"] .. " → " .. L["zu Fuß"])
        eq(TT.Summary(list[2]), L["zu Fuß"]); eq(list[2].total > list[1].total, true)
        -- nur Sturmwind bekannt: kein Flug
        local known = TT.Plan(node(2, 50), node(5, 30), opts({ known = { [2] = true } }))
        eq(#known.legs, 1); eq(known.legs[1].kind, "walk")
        -- gemessener Flug zählt
        F.Record({ 2, 5 }, 100)
        res = TT.Plan(node(2, 50), node(5, 30), opts())
        eq(res.legs[2].measured, true); eq(res.legs[2].secs, 100)
        GuildPrideDB.flightLog = {}
    end)

    test("Reisezeit: mehrere Teilflüge werden ein Flug mit „über“", function()
        -- Westfall → Seenhain: direkt gibt es 4→5, über Dunkelhain 4→12→5; die Rechnung nimmt den schnelleren
        GuildPrideDB.flightLog = { ["4-5"] = 900 }   -- direkt gemessen sehr langsam
        local res = TT.Plan(node(4, 10), node(5, 10), opts())
        eq(res.legs[2].kind, "fly"); eq(res.legs[2].to.id, 5)
        eq(#res.legs[2].via, 1); eq(res.legs[2].via[1].id, 12)
        eq(TT.LegText(res.legs[2]):find((L["(über %s)"]):format("Darkshire"), 1, true) ~= nil, true)
        GuildPrideDB.flightLog = {}
    end)

    test("Reisezeit: Sturmwind → Menethil mit der Tiefenbahn, ohne leeren Fußweg am Flugmeister", function()
        GuildPrideDB.transit = nil
        local res = TT.Plan(node(2, 50), node(7, 20), opts())
        local kinds = {}
        for _, leg in ipairs(res.legs) do kinds[#kinds + 1] = leg.kind == "boat" and leg.mode or leg.kind end
        eq(table.concat(kinds, ","), "walk,tram,fly,walk", "Bahn statt Flug nach Eisenschmiede: " .. table.concat(kinds, ","))
        eq(res.legs[2].from.rough, true)
        eq(TT.LegText(res.legs[2]):find(L["Eingang grob"], 1, true) ~= nil, true)
        local horde = TT.Plan(node(11, 50), node(7, 20), opts({ faction = "H" }))
        for _, leg in ipairs(horde and horde.legs or {}) do eq(leg.mode ~= "tram", true, "keine Tiefenbahn für die Horde") end
    end)

    test("Reisezeit: Schiff Menethil → Theramore mit Wartezeit aus dem Fahrplan", function()
        GuildPrideDB.transit = nil
        local s = T.Services()["boat-menethil-theramore"]
        local start = { c = 0, x = -3905.2, y = -585.8 + 7 }         -- 7 yd vor dem Steg
        local dest = { c = 1, x = -4016.4 + 14, y = -4740.6, name = "Theramore" }
        local res = TT.Plan(start, dest, opts({ fly = false }))
        eq(res.legs[2].kind, "boat"); eq(res.legs[2].timed, false)
        eq(near(res.legs[2].secs, s.wait.a + s.ride.a, 0.01), true, "ungemessen: mittlere Wartezeit + Fahrt")
        eq(TT.LegText(res.legs[2]):find(L["Schiff"], 1, true) == 1, true)
        eq(TT.LegText(res.legs[2]):find((L["noch nicht gemessen: Ø %s Wartezeit, Fahrt %s"]):match("^[^:]+"), 1, true) ~= nil, true)
        -- Schiff liegt seit 10 s am Steg: legt in ~50 s ab
        local now = T.Now()
        T.Sighted("path-292", { epoch = now * 1000 - 54297 - 10000, seen = math.floor(now), source = "player" })
        res = TT.Plan(start, dest, opts({ fly = false, now = now }))
        local leg = res.legs[2]
        eq(leg.timed, true)
        -- man ist nach 7 × 1,25 / 7 = 1,25 s am Steg
        eq(near(leg.wait, 50.03 - 1.25, 0.05), true, "Abfahrt: " .. leg.wait)
        eq(near(leg.secs, leg.wait + s.ride.a, 0.05), true)
        eq(near(res.total, 1.25 + leg.secs + 2.5, 0.05), true)
        eq(TT.Plan(start, dest, opts({ fly = false, boat = false })), nil, "anderer Kontinent nur zu Fuß: kein Weg")
        GuildPrideDB.transit = nil
    end)

    test("Reisezeit: Ruhestein – bereit am schnellsten, mit langer Abklingzeit nicht", function()
        local start, dest = node(2, 50), node(5, 30)
        local hearth = { c = dest.c, x = dest.x + 20, y = dest.y, name = "Seenhain", left = 0 }
        local list = TT.Compare(start, dest, opts({ hearth = hearth }))
        eq(list[1].legs[1].kind, "hearth", "bereit: Ruhestein zuerst")
        eq(near(list[1].total, TT.HEARTH_CAST + TT.LOAD + 20 * TT.DETOUR / TT.WALK, 0.01), true)
        eq(list[2].legs[2].kind, "fly", "dazu der Weg ohne Ruhestein")
        eq(TT.LegText(list[1].legs[1]), (L["Ruhestein nach %s"]):format("Seenhain") .. " – " .. L["bereit"])
        hearth.left = 1800
        list = TT.Compare(start, dest, opts({ hearth = hearth }))
        eq(list[1].legs[2].kind, "fly", "30 Min. Abklingzeit: Flug ist schneller")
        local h
        for _, r in ipairs(list) do if r.legs[1].kind == "hearth" then h = r end end
        eq(h ~= nil, true, "Ruhestein bleibt als Vergleich")
        eq(TT.LegText(h.legs[1]):find((L["Abklingzeit noch %s"]):format(TT.Minutes(1800)), 1, true) ~= nil, true)
    end)

    test("Reisezeit: Texte – Minuten, Flug gemessen oder geschätzt, Ergebniszeilen", function()
        eq(TT.Minutes(30), L["unter 1 Min."]); eq(TT.Minutes(90), (L["ca. %d Min."]):format(2))
        eq(TT.Minutes(3720), (L["ca. %d Std. %d Min."]):format(1, 2))
        local to = { kind = "flight", id = 5, name = "Lakeshire, Redridge" }
        eq(TT.LegText({ kind = "fly", to = to, secs = 125, measured = true }), (L["Flug nach %s"]):format("Lakeshire") .. " – " .. (L["%s gemessen"]):format("2:05"))
        eq(TT.LegText({ kind = "fly", to = to, secs = 125 }), (L["Flug nach %s"]):format("Lakeshire") .. " – " .. (L["ca. %s geschätzt"]):format("2:05"))
        eq(TT.LegText({ kind = "walk", to = { kind = "dest", name = "Hans" }, secs = 200 }, 14), (L["Reiten nach %s"]):format("Hans") .. " – " .. TT.Minutes(200))
        local res = TT.Plan(node(2, 50), node(5, 30), opts())
        local lines = TT.ResultLines({ name = "Seenhain" }, { res }, TT.WALK)
        eq(lines[1].text:find((L["Ziel: %s"]):format("Seenhain"), 1, true) ~= nil, true)
        eq(lines[2].res, res); eq(lines[2].text:find(L["schnellster Weg"], 1, true) ~= nil, true)
        eq(#lines, 2 + #res.legs, "Kopf, Weg, je Teil eine Zeile")
        eq(#TT.ResultLines({ name = "X" }, {}), 2, "kein Weg: Hinweis")
    end)

    test("Reisezeit: Wegpunkt zum ersten Ziel, Karte aus Weltkoordinaten", function()
        local oldMap, oldVec, oldN = C_Map, CreateVector2D, ns.CraftNPC
        local asked, wp
        CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
        C_Map = {
            GetMapPosFromWorldPos = function(c, v) asked = { c, v.x, v.y }; return 1429, CreateVector2D(0.4, 0.6) end,
            GetWorldPosFromMapPos = function(map, v) return 0, CreateVector2D(-9000 + v.x * 100, 400 + v.y * 100) end,
        }
        ns.CraftNPC = { Waypoint = function(map, x, y, title) wp = { map, x, y, title } end, OpenMap = function() end }
        local old, said = ns.Print, nil
        ns.Print = function(m) said = m end
        local ok, err = pcall(function()
            local res = TT.Plan(node(2, 50), node(5, 30), opts())
            eq(TT.Waypoint(res), true)
            eq(asked[1], 0); eq(near(asked[2], -8840.6), true, "Flugmeister Sturmwind")
            eq(wp[1], 1429); eq(wp[2], 0.4); eq(wp[4], "Stormwind")
            -- Ziel mit Kartenpunkt (Questgeber): dessen Koordinaten
            local dest = { c = 0, x = -8840.6 + 60, y = 489.7, name = "Hans", map = 1436, mx = 0.25, my = 0.75 }
            res = TT.Plan(node(2, 50), dest, opts())
            eq(#res.legs, 1); TT.Waypoint(res)
            eq(wp[1], 1436); eq(wp[2], 0.25); eq(said, (L["Wegpunkt: %s"]):format("Hans"))
            local c, x, y = TT.ToWorld(1436, 0.5, 0.5)
            eq(c, 0); eq(x, -8950); eq(y, 450)
        end)
        C_Map, CreateVector2D, ns.CraftNPC, ns.Print = oldMap, oldVec, oldN, old
        if not ok then error(err, 0) end
    end)

    test("Reisezeit: Ruhestein-Ort und Flugpunkte werden gelernt", function()
        local oldPos, oldBind = UnitPosition, GetBindLocation
        local oldSlots, oldNum, oldType = F.SlotIDs, NumTaxiNodes, TaxiNodeGetType
        local ok, err = pcall(function()
            UnitPosition = function() return -9400, -2200, 0, 0 end
            GetBindLocation = function() return "Seenhain" end
            GuildPrideDB.hearthSpot = nil
            eq(TT.Hearth(), nil, "Ort unbekannt, deutscher Name passt zu keinem Flugpunkt")
            eq(TT.RecordHearth(), true)
            local h = TT.Hearth()
            eq(h.name, "Seenhain"); eq(h.c, 0); eq(h.x, -9400); eq(h.rough, nil); eq(h.left, 0)
            GetBindLocation = function() return "Lakeshire" end
            h = TT.Hearth()
            eq(h.rough, true, "Bindeort gewechselt: grob über den Flugpunkt"); eq(h.node, 5)
            -- Flugkarte: was sie zeigt, kennt der Charakter
            GuildPrideDB.flightKnown = nil
            eq(TT.Known(), nil)
            F.SlotIDs = function() return { 2, 12, 5 } end
            NumTaxiNodes = function() return 3 end
            TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or (i == 2 and "REACHABLE" or "NONE") end
            eq(TT.LearnTaxi(), 2)
            local k = TT.Known()
            eq(k[2], true); eq(k[12], true); eq(k[5], nil)
            eq(TT.LearnTaxi(), 0, "nichts Neues")
        end)
        UnitPosition, GetBindLocation, F.SlotIDs, NumTaxiNodes, TaxiNodeGetType = oldPos, oldBind, oldSlots, oldNum, oldType
        GuildPrideDB.hearthSpot, GuildPrideDB.flightKnown = nil, nil
        if not ok then error(err, 0) end
    end)

    test("Reisezeit: /gp reise – Fenster mit Zielen, Klick rechnet, Schalter aus", function()
        local oldPos = UnitPosition
        local old, said = ns.Print, nil
        ns.Print = function(m) said = m end
        local ok, err = pcall(function()
            UnitPosition = function() local n = ns.FlightData.nodes[2]; return n[2] + 40, n[3], 0, n[1] end
            eq(TT.Wanted(), true, "ab Werk an")
            eq(ns.RunCommand("reise lakeshire"), true)
            local win = TT.Window()
            eq(win:IsShown(), true)
            eq(#win.lines, 1, "gefiltert: Seenhain")
            eq(win.lines[1]:find("Lakeshire", 1, true) ~= nil, true)
            win.rows[1].scripts.OnMouseUp()
            eq(#win.lines >= 4, true, "Ergebnis: Ziel, Flug, zu Fuß")
            eq(win.lines[2]:find(L["Flug"], 1, true) ~= nil, true)
            TT.Toggle(false); eq(win:IsShown(), false)
            local all = TT.Targets({ faction = "A" })
            local kinds = {}
            for _, t in ipairs(all) do kinds[t.kind] = true end
            eq(kinds.flight and kinds.dock and true, true)
            for _, t in ipairs(all) do eq(t.key ~= "f:23", true, "kein Orgrimmar für die Allianz") end
            UnitPosition = function() return nil end
            eq(TT.Calculate({ c = 0, x = 0, y = 0, name = "X" }), nil)
            eq(said, L["Reisezeit: Hier kennt das Spiel deine Position nicht (Dungeon?)."])
            GuildPrideDB.travelTime = false
            eq(ns.RunCommand("reise"), true)
            eq(said, L["Der Reisezeit-Rechner ist aus (Einstellungen › Komfort)."])
            GuildPrideDB.travelTime = nil
        end)
        UnitPosition, ns.Print = oldPos, old
        if TT.Window() then TT.Window():Hide() end
        if not ok then error(err, 0) end
    end)

    GuildPrideDB.flightLog, GuildPrideDB.transit = oldLog, oldTransit
end
