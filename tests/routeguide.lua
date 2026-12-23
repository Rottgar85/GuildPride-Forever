-- Tests: Levelroute-Pfad und Routen-Automatik (Quests/GuildPrideRouteGuide.lua, GuildPrideRouteUI.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.QuestData then W.Load("GuildPrideQuestData.lua") end
    if not ns.QuestBook then W.Load("GuildPrideQuestBook.lua") end
    if not ns.LevelRoute then W.Load("GuildPrideLevelRoute.lua") end
    W.Load("GuildPrideRouteGuide.lua")
    local G, B, L = ns.RouteGuide, ns.QuestBook, ns.L

    local fake = {
        xpPool = {}, goldPool = {},
        zones = {
            { "Wald", 100, {
                { 1, 10, "A", { 1, 2, 3 } },   -- 1 erledigt: 2 ist dran, 3 kommt danach
                { 4, 11, false, { 4 } },
                { 5, 12, "H", { 5 } },         -- nur Horde
                { 6, 20, false, { 6 } },       -- zu hoch: gesperrt
                { 7, 11, false, { 7 } },       -- schon im Log
            } },
            { "Berg", 200, { { 10, 11, false, { 10, 11 } } } },
        },
        q = {
            [1] = { "Eins", 10, 8, s = { "Anna", 100, 50, 50, 1 } }, [2] = { "Zwei", 10, 8, s = { "Anna", 100, 50, 50, 1 } },
            [3] = { "Drei", 12, 10 }, [4] = { "Vier", 11, 9, s = { "Bert", 100, 20, 20, 2 } }, [5] = { "Horde", 12, 10 },
            [6] = { "Hoch", 20, 18 }, [7] = { "Log", 11, 9, s = { "Carl", 100, 90, 90, 3 } },
            [10] = { "Berg1", 11, 9, s = { "Dora", 200, 20, 20, 4 } }, [11] = { "Berg2", 12, 10 },
        },
    }
    local me = { faction = "A", race = "Human", class = "WARRIOR", level = 11 }
    local AWAY = { map = 999 }

    local function gtest(name, fn)
        test(name, function()
            local oldLog, oldData, oldBook = C_QuestLog, ns.QuestData, GuildPrideDB.questBook
            local oldRG, oldAuto, oldQoL = GuildPrideDB.routeGuide, GuildPrideDB.routeAuto, GuildPrideDB.autoQuest
            ns.QuestData = fake
            GuildPrideDB.questBook, GuildPrideDB.routeGuide, GuildPrideDB.routeAuto, GuildPrideDB.autoQuest = nil, nil, nil, nil
            C_QuestLog = { IsQuestFlaggedCompleted = function(id) return id == 1 end,
                           GetLogIndexForQuestID = function(id) return id == 7 and 3 or nil end,
                           IsComplete = function(id) return id == 7 and G.fakeComplete == true end }
            local oldMe = B.Me
            B.Me = function() return me end
            B.Invalidate(); G.Forget()
            local ok, err = pcall(fn)
            B.Me = oldMe
            C_QuestLog, ns.QuestData, GuildPrideDB.questBook = oldLog, oldData, oldBook
            GuildPrideDB.routeGuide, GuildPrideDB.routeAuto, GuildPrideDB.autoQuest = oldRG, oldAuto, oldQoL
            G.fakeComplete = nil
            B.Invalidate(); G.Forget()
            if not ok then error(err, 0) end
        end)
    end

    gtest("Levelroute-Pfad: Zustände, Fokus, gesperrte Quests mit Grund, Fortschritt", function()
        local info = G.Build(me, AWAY)
        local st = {}
        for _, n in ipairs(info.nodes) do st[n.id] = n.state end
        eq(st[2], "next"); eq(st[4], "next"); eq(st[7], "active", "im Log")
        eq(st[3], "locked", "kommt erst nach 2"); eq(st[6], "locked", "Stufe 20 ist zu hoch")
        eq(st[5], nil, "Horde fehlt")
        eq(st[1], nil, "Erledigtes zeigt der Pfad nur, wenn es über die Route erledigt wurde")
        eq(info.focus.id, 2, "die logisch nächste Quest")
        eq(info.next, 2); eq(info.zone.name ~= nil, true)
        for _, n in ipairs(info.nodes) do
            if n.id == 6 then eq(n.reason, (L["ab Stufe %d"]):format(18)) end
            if n.id == 3 then eq(n.reason ~= nil, true) end
        end
        eq(info.done >= 1, true); eq(info.percent, math.floor(info.done * 100 / info.total))
        -- 2 abgeschlossen: die Route springt zu 3 weiter
        B.SetDone(2, true)
        info = G.Build(me, AWAY)
        eq(info.focus.id ~= 2, true)
        local ids = {}
        for _, n in ipairs(info.nodes) do ids[n.id] = n.state end
        eq(ids[3], "next", "Vorgänger erledigt: Folgequest frei")
        eq(ids[2], nil)
    end)

    gtest("Levelroute-Pfad: fertige Quest zum Abgeben hat Vorrang, erledigte über die Route bleiben sichtbar", function()
        G.fakeComplete = true
        eq(G.Build(me, AWAY).focus.id, 7, "abgeben vor annehmen")
        B.SetDone(2, true)
        G.Mine().recent = { 2 }
        local info = G.Build(me, AWAY)
        eq(info.nodes[1].id, 2); eq(info.nodes[1].state, "done", "grüner Haken")
    end)

    gtest("Levelroute-Pfad: nichts passt – nur gesperrte Quests, kein Absturz", function()
        local info = G.Build({ faction = "A", race = "Human", class = "WARRIOR", level = 1 }, AWAY)
        eq(info.empty, true); eq(info.focus, nil)
        eq(#info.nodes >= 1, true)
        for _, n in ipairs(info.nodes) do eq(n.state, "locked") end
    end)

    gtest("Routen-Automatik: nimmt nur Quests der Route an, nur wenn eingeschaltet, nie mit Umschalt", function()
        local accepted, qid = {}, 0
        local oldQ, oldA, oldShift = GetQuestID, AcceptQuest, IsShiftKeyDown
        GetQuestID = function() return qid end
        AcceptQuest = function() accepted[#accepted + 1] = qid end
        IsShiftKeyDown = function() return false end
        local ok, err = pcall(function()
            qid = 2; W.Fire("QUEST_DETAIL"); eq(#accepted, 0, "Automatik ab Werk aus")
            G.SetAuto(true)
            W.Fire("QUEST_DETAIL"); eq(accepted[1], 2, "Quest der Route")
            qid = 12; W.Fire("QUEST_DETAIL"); eq(#accepted, 1, "Quest, die nicht zur Route gehört")
            qid = 6; W.Fire("QUEST_DETAIL"); eq(#accepted, 1, "zu hohe Quest")
            qid = 1; W.Fire("QUEST_DETAIL"); eq(#accepted, 1, "Erledigtes nie wieder")
            qid = 4
            IsShiftKeyDown = function() return true end
            W.Fire("QUEST_DETAIL"); eq(#accepted, 1, "Umschalt unterdrückt")
            IsShiftKeyDown = function() return false end
            GuildPrideDB.autoQuest = true
            W.Fire("QUEST_DETAIL"); eq(G.Mine().acc[4], nil, "die allgemeine Quest-Automatik macht es schon")
            GuildPrideDB.autoQuest = nil
            W.Fire("QUEST_DETAIL"); eq(accepted[2], 4)
            eq(G.Mine().acc[2], true); eq(G.Mine().acc[4], true, "gemerkt für die Abgabe")
        end)
        GetQuestID, AcceptQuest, IsShiftKeyDown = oldQ, oldA, oldShift
        if not ok then error(err, 0) end
    end)

    gtest("Routen-Automatik: Abgabe, Belohnungswahl, Zähler, Stufenaufstieg", function()
        local done, qid, choices = {}, 7, 0
        local old = { GetQuestID, CompleteQuest, IsQuestCompletable, GetQuestMoneyToGet, GetQuestReward, GetNumQuestChoices, IsShiftKeyDown }
        IsShiftKeyDown = function() return false end
        GetQuestID = function() return qid end
        CompleteQuest = function() done[#done + 1] = "complete" end
        IsQuestCompletable = function() return true end
        GetQuestMoneyToGet = function() return 0 end
        GetQuestReward = function(i) done[#done + 1] = i or 0 end
        GetNumQuestChoices = function() return choices end
        local said, oldPrint = {}, ns.Print
        ns.Print = function(m) said[#said + 1] = m end
        local ok, err = pcall(function()
            G.SetAuto(true)
            eq(G.IsRouteQuest(7), true, "7 ist im Log und gehört zur Route"); eq(G.AutoOn(), true)
            W.Fire("QUEST_PROGRESS"); eq(done[1], "complete")
            W.Fire("QUEST_COMPLETE"); eq(done[2], 0, "keine Wahl: abgeben")
            choices = 3
            W.Fire("QUEST_COMPLETE"); eq(#done, 2, "mehrere Belohnungen ohne Bewertung: du wählst")
            qid = 12; choices = 0
            W.Fire("QUEST_PROGRESS"); eq(#done, 2, "fremde Quest bleibt in Ruhe")
            -- Abschluss zählt genau einmal je Meldung und merkt sich die Quest
            G.Mine().acc[7] = true
            local seen = {}
            G.OnChange(function(kind, id) seen[#seen + 1] = kind .. ":" .. tostring(id) end)
            W.Fire("QUEST_TURNED_IN", 7)
            eq(G.Mine().turned, 1); eq(G.Mine().acc[7], nil); eq(G.Mine().recent[1], 7)
            eq(seen[#seen], "done:7")
            W.Fire("QUEST_TURNED_IN", 99999)
            eq(G.Mine().turned, 1, "unbekannte Quest zählt nicht")
            for _, f in ipairs(W.frames) do   -- nur unser Fenster (andere Module reagieren auch auf die Stufe)
                if f.events.PLAYER_LEVEL_UP and f.events.GOSSIP_SHOW and f.events.QUEST_TURNED_IN then f.scripts.OnEvent(f, "PLAYER_LEVEL_UP", 12) end
            end
            eq(#said >= 1, true, "Hinweis auf neue Quests")
            W.Fire("QUEST_ACCEPTED", 7)   -- spätere Tests führen Quest 7 wieder im Log
        end)
        GetQuestID, CompleteQuest, IsQuestCompletable, GetQuestMoneyToGet, GetQuestReward, GetNumQuestChoices, IsShiftKeyDown = unpack(old, 1, 7)
        ns.Print = oldPrint
        if not ok then error(err, 0) end
    end)


    test("Levelroute-Pfeil: Richtung relativ zur Blickrichtung, unabhängig von der Achsenlage", function()
        -- Welt wie im Spiel: erste Koordinate nach Norden, zweite nach Westen; Osten = (0, -1), Süden = (-1, 0)
        local e1, e2 = { 0, -1 }, { -1, 0 }
        local function near(a, b) return math.abs(a - b) < 1e-9 end
        local a, d = G.Bearing(0, 0, 100, 0, e1, e2, 0)
        eq(near(a, 0), true, "Ziel im Norden, Blick nach Norden: geradeaus"); eq(near(d, 100), true)
        a = G.Bearing(0, 0, 0, -100, e1, e2, 0)
        eq(near(a, -math.pi / 2), true, "Ziel im Osten: nach rechts (im Uhrzeigersinn)")
        a = G.Bearing(0, 0, 0, 100, e1, e2, 0)
        eq(near(a, math.pi / 2), true, "Ziel im Westen: nach links")
        a = G.Bearing(0, 0, -100, 0, e1, e2, 0)
        eq(near(math.abs(a), math.pi), true, "Ziel im Süden: hinter dir")
        a = G.Bearing(0, 0, 100, 0, e1, e2, math.pi / 2)
        eq(near(a, -math.pi / 2), true, "Blick nach Westen, Ziel im Norden: rechts")
        -- andere Achsenlage (x nach Osten, y nach Süden): gleiche Antworten
        a = G.Bearing(0, 0, 100, 0, { 1, 0 }, { 0, 1 }, 0)
        eq(near(a, -math.pi / 2), true, "Ziel im Osten")
        eq(G.Bearing(0, 0, 1, 1, { 0, 0 }, { 0, 1 }, 0), nil, "kaputte Achsen: nichts")
    end)

    gtest("Levelroute-Weg: Flugmeister und Anleger als Schritte, Anweisung und Ziel des Pfeils", function()
        local old = ns.Travel
        local fm = { kind = "flight", name = "Sturmwind", c = 0, x = 10, y = 20 }
        local dock = { kind = "dock", name = "Menethil", c = 0, x = 30, y = 40 }
        local dest = { kind = "dest", name = "Anna", c = 1, x = 50, y = 60, map = 100, mx = 0.5, my = 0.5 }
        local plan = { legs = { { kind = "walk", to = fm, secs = 60 }, { kind = "fly", to = dest, secs = 300 } }, total = 400 }
        ns.Travel = { Wanted = function() return true end, Start = function() return { c = 0, x = 0, y = 0 } end,
            ToWorld = function(map, x, y) return 1, x * 100, y * 100 end, Options = function() return {} end,
            Compare = function() return { plan } end, LegText = function(leg) return leg.kind .. ">" .. leg.to.name end,
            Summary = function() return "zu Fuß → Flug" end, PlaceName = function(p) return p.name end, Minutes = function() return "ca. 7 Min." end }
        local ok, err = pcall(function()
            local info = G.Build(me, AWAY)
            local g = G.Guide(info.focus)
            eq(#g.travel.steps, 2); eq(g.travel.steps[1], "walk>Sturmwind"); eq(g.travel.steps[2], "fly>Anna")
            eq(g.text, (L["Zum Flugmeister: %s"]):format("Sturmwind")); eq(g.aim.x, 10, "Pfeil zum Flugmeister")
            plan.legs = { { kind = "walk", to = dock, secs = 60 }, { kind = "boat", mode = "zeppelin", to = dest, secs = 300 } }
            g = G.Guide(info.focus)
            eq(g.text, (L["Zum Anleger (%s): %s"]):format(L["Zeppelin"], "Menethil")); eq(g.aim.y, 40)
            plan.legs = { { kind = "fly", to = dest, secs = 300 } }
            g = G.Guide(info.focus)
            eq(g.aim, nil, "schon am Flugmeister: nur die Anweisung"); eq(g.text, (L["Flug nehmen: %s"]):format("Anna"))
            plan.legs = { { kind = "hearth", to = fm, secs = 10 } }
            eq(G.Guide(info.focus).text, (L["Ruhestein benutzen: %s"]):format("Sturmwind"))
            plan.legs = { { kind = "walk", to = dest, secs = 60 } }
            g = G.Guide(info.focus)
            eq(g.travel, nil, "ein Fußweg braucht keine Wegbeschreibung"); eq(g.text, (L["Gehe zu: %s"]):format("Anna"))
            ns.Travel.Wanted = function() return false end
            g = G.Guide(info.focus)
            eq(g.aim ~= nil, true, "ohne Reisezeit-Rechner: direkt zum Questgeber")
        end)
        ns.Travel = old
        if not ok then error(err, 0) end
    end)

    gtest("Levelroute: Stationen je Questgeber, Brief mit Zählern, Überspringen und Rückgängig", function()
        local info = G.Build(me, AWAY)
        local stops = G.Stops(info.nodes)
        eq(#stops >= 2, true); eq(stops[1].kind, "accept")
        eq(stops[1].name, "Anna", "Anna: Quest 2"); eq(stops[1].nodes[1].id, 2)
        G.ResetStops()
        local k, n = G.StopNumber(stops)
        eq(k, 1); eq(n, #stops)
        G.StopNumber({ stops[2], stops[1] }); local k2 = G.StopNumber({ stops[2] })
        eq(k2, 2, "erste Station gewechselt: eine besucht")
        G.ResetStops()
        local oldLog = C_QuestLog.GetQuestObjectives
        C_QuestLog.GetQuestObjectives = function() return { { text = "Wolf: 3/8", numFulfilled = 3, numRequired = 8, finished = false },
            { text = "Fell: 1/1", numFulfilled = 1, numRequired = 1, finished = true } } end
        local lines = G.Brief(info)
        local text = table.concat(lines, "\n")
        eq(text:find("Wolf: 3/8", 1, true) ~= nil, true, "Zähler der Aufgaben im Log")
        eq(text:find(L["Im Questlog"], 1, true) ~= nil, true); eq(text:find("Anna", 1, true) ~= nil, true)
        eq(text:find((L["Danach: %s – %s"]):format("Bert", "Vier"), 1, true) ~= nil, true, "übernächste Station")
        C_QuestLog.GetQuestObjectives = oldLog
        -- überspringen
        eq(G.CanUnskip(), false)
        eq(G.Skip({ 2 }), true); eq(G.Skip({ 2 }), false, "zweimal gibt es nicht")
        eq(G.IsSkipped(2), true)
        local ids = {}
        for _, nd in ipairs(G.Build(me, AWAY).nodes) do ids[nd.id] = true end
        eq(ids[2], nil, "übersprungene Quest fehlt im Pfad")
        eq(G.RouteSet(me)[2], nil, "und in der Automatik")
        eq(G.CanUnskip(), true); eq(G.Unskip(), 1); eq(G.IsSkipped(2), false)
        eq(G.Unskip(), 0, "nichts mehr zurückzunehmen")
        ids = {}
        for _, nd in ipairs(G.Build(me, AWAY).nodes) do ids[nd.id] = true end
        eq(ids[2], true, "wieder da")
    end)

    test("Levelroute: Erfahrung pro Stunde und Zeit bis zur nächsten Stufe", function()
        eq(G.Rate(0, 600), nil); eq(G.Rate(500, 30), nil, "zu kurz gemessen")
        eq(G.Rate(500, 600), 3000)
        eq(G.Eta(1500, 3000), 1800); eq(G.Eta(0, 3000), nil); eq(G.Eta(100, nil), nil)
        eq(G.Duration(30), L["unter 1 Min."]); eq(G.Duration(1800), (L["ca. %d Min."]):format(30))
        eq(G.Duration(5400), (L["ca. %d Std. %d Min."]):format(1, 30)); eq(G.Duration(nil), nil)
    end)

    gtest("Levelroute: als erledigt markieren, Rückgängig, einzelne Automatik-Schalter, Dungeon-Quests optional", function()
        eq(G.MarkDone({ 2 }), true); eq(B.Done(2), true)
        eq(G.MarkDone({ 2 }), false, "schon erledigt")
        eq(G.MarkDone({ 1 }), false, "was das Spiel kennt, bleibt unberührt")
        eq(G.Skip({ 4 }), true)
        eq(G.Unskip(), 1); eq(G.IsSkipped(4), false, "zuletzt Übersprungenes zuerst zurück")
        eq(G.Unskip(), 1); eq(B.Done(2), false, "Abhaken zurückgenommen")
        eq(B.Done(1), true, "vom Spiel erledigt bleibt erledigt")
        -- Schalter
        eq(G.AutoPart("Accept"), false, "Hauptschalter aus")
        G.SetAuto(true)
        eq(G.AutoPart("Accept"), true); eq(G.AutoPart("Turnin"), true)
        GuildPrideDB.routeAutoAccept = false
        eq(G.AutoPart("Accept"), false); eq(G.AutoPart("Reward"), true)
        local accepted, qid = 0, 2
        local oldQ, oldA, oldShift = GetQuestID, AcceptQuest, IsShiftKeyDown
        GetQuestID = function() return qid end
        AcceptQuest = function() accepted = accepted + 1 end
        IsShiftKeyDown = function() return false end
        W.Fire("QUEST_DETAIL")
        GetQuestID, AcceptQuest, IsShiftKeyDown = oldQ, oldA, oldShift
        GuildPrideDB.routeAutoAccept = nil
        eq(accepted, 0, "Annehmen einzeln aus")
        -- Dungeon-Quests: markiert und nie von der Automatik angenommen
        local oldDungeon = B.IsDungeon
        B.IsDungeon = function(id) return id == 4 end
        G.Forget()
        local info = G.Build(me, AWAY)
        for _, nd in ipairs(info.nodes) do eq(nd.optional, nd.id == 4, "Quest " .. nd.id) end
        eq(G.RouteSet(me)[4], nil, "Dungeon-Quest bleibt dir überlassen"); eq(G.RouteSet(me)[2], true)
        local lines = table.concat(G.Brief(info), "\n")
        B.IsDungeon = oldDungeon
        G.Forget()
        eq(type(lines), "string")
    end)

    gtest("Levelroute-Flugkarte: Zielflugpunkt aus dem Reiseweg, Platz auf der Flugkarte", function()
        W.Load("GuildPrideRouteTaxi.lua")
        local X = ns.RouteTaxi
        local old, oldFlight = ns.Travel, ns.Flight
        local fm = { kind = "flight", id = 5, name = "Orgrimmar", c = 1, x = 10, y = 20 }
        local dest = { kind = "dest", name = "Anna", c = 1, x = 50, y = 60, map = 100, mx = 0.5, my = 0.5 }
        local plan = { legs = { { kind = "walk", to = { kind = "flight", id = 2, name = "Sturmwind", c = 0, x = 1, y = 1 }, secs = 30 },
                                { kind = "fly", to = fm, secs = 300 }, { kind = "walk", to = dest, secs = 60 } }, total = 400 }
        ns.Travel = { Wanted = function() return true end, Start = function() return { c = 0, x = 0, y = 0 } end,
            ToWorld = function(_, x, y) return 1, x * 100, y * 100 end, Options = function() return {} end,
            Compare = function() return { plan } end, LegText = function(leg) return leg.kind end,
            Summary = function() return "x" end, PlaceName = function(p) return p.name end, Minutes = function() return "" end }
        ns.Flight = { SlotIDs = function() return { [3] = 2, [7] = 5 } end, ShortName = function(n) return n end }
        local ok, err = pcall(function()
            local id, name = X.Target()
            eq(id, 5); eq(name, "Orgrimmar", "erster Flug der Route")
            eq(X.Slot(5), 7); eq(X.Slot(99), nil, "nicht erreichbar")
            plan.legs = { { kind = "walk", to = dest, secs = 60 } }
            eq(X.Target(), nil, "kein Flug: keine Markierung")
        end)
        ns.Travel, ns.Flight = old, oldFlight
        if not ok then error(err, 0) end
    end)

    gtest("Levelroute: Questgebiet der Aufgaben – aus dem Spiel, nie geraten; erst annehmen, wenn der Geber nah ist", function()
        local oldT, oldTr = ns.Transit, ns.Travel
        local pos = { 0, 0 }
        ns.Transit = { Position = function() return pos[1], pos[2], nil, 1 end }
        ns.Travel = { Wanted = function() return false end, ToWorld = function(_, x, y) return 1, x * 1000, y * 1000 end }
        local Q = C_QuestLog
        local ok, err = pcall(function()
            -- 1) GetNextWaypoint kennt das Gebiet von Quest 7 (im Log)
            Q.GetNextWaypoint = function(id) if id == 7 then return 100, 0.2, 0.2 end end
            G.Forget()
            local info = G.Build(me, AWAY)
            local n7
            for _, nd in ipairs(info.nodes) do if nd.id == 7 then n7 = nd end end
            eq(n7.spot.mx, 0.2)
            eq(info.focus.id, 7, "Geber von 2 ist weit weg: erst zum Questgebiet von 7")
            local t = G.Target(n7)
            eq(t.objective, true); eq(t.map, 100)
            eq(G.Guide(n7).text, (L["Questgebiet: %s"]):format(n7.name))
            -- 2) am Geber (Quest 2 bei 50/50 Prozent): erst annehmen
            pos = { 500, 500 }
            eq(G.Build(me, AWAY).focus.id, 2, "Geber in der Nähe: erst annehmen")
            -- 3) das Spiel kennt keinen Ort: kein Pfeil, ehrlicher Text, Geber bleibt das Ziel
            pos = { 0, 0 }
            Q.GetNextWaypoint = function() return nil end
            Q.GetQuestsOnMap = function() return {} end
            G.Forget()
            info = G.Build(me, AWAY)
            eq(info.focus.id, 2, "ohne bekannten Ort bleibt der nächste Geber das Ziel")
            for _, nd in ipairs(info.nodes) do if nd.id == 7 then n7 = nd end end
            eq(n7.spot, nil)
            local g = G.Guide(n7)
            eq(g.aim, nil, "nie auf einen geratenen Ort zeigen")
            eq(g.text:find("Aufgaben erledigen", 1, true) ~= nil, true, "ehrlicher Text")
            -- 4) Quest-Punkte der Karte
            Q.GetNextWaypoint = nil
            Q.GetQuestsOnMap = function(map) if map == 100 then return { { questID = 7, x = 0.3, y = 0.4, mapID = 100 } } end return {} end
            G.Forget()
            local spot = G.ObjectiveSpot(7)
            eq(spot.mx, 0.3); eq(spot.my, 0.4); eq(spot.map, 100)
            eq(G.ObjectiveSpot(4), nil, "Quest ohne Punkt")
        end)
        Q.GetNextWaypoint, Q.GetQuestsOnMap = nil, nil
        ns.Transit, ns.Travel = oldT, oldTr
        if not ok then error(err, 0) end
    end)

    -- Fenster im Test: Schrift- und Texthöhen sind dort das „Alles-Objekt“, hier dürfen sie in Rechnungen stehen
    local function withWindows(fn)
        local mt = getmetatable(W.magic)
        local ops = { __add = function() return 14 end, __sub = function() return 14 end, __mul = function() return 14 end,
                      __div = function() return 14 end, __lt = function() return false end, __le = function() return false end }
        for k, f in pairs(ops) do mt[k] = f end
        local ok, err = pcall(fn)
        for k in pairs(ops) do mt[k] = nil end
        if not ok then error(err, 0) end
    end

    -- Zwei gleich gute Gebiete: der eigene Standort entscheidet
    local two = {
        xpPool = {}, goldPool = {},
        zones = { { "Wald", 100, { { 21, 11, false, { 21 } } } }, { "Berg", 200, { { 22, 11, false, { 22 } } } } },
        q = { [21] = { "WaldQ", 11, 9, s = { "Wanda", 100, 50, 50, 1 } }, [22] = { "BergQ", 11, 9, s = { "Bernd", 200, 50, 50, 2 } } },
    }
    local function at(map, fn)
        local R = ns.LevelRoute
        local old = R.Here
        R.Here = function() return map and { map = map, x = 0.5, y = 0.5 } or nil end
        local ok, err = pcall(fn, function(m) map = m end)
        R.Here = old
        if not ok then error(err, 0) end
    end

    gtest("Levelroute: ohne übergebene Position zählt der eigene Standort (Schrittfenster, Pfeil, Flugkarte)", function()
        ns.QuestData = two
        at(100, function(go)
            eq(G.Build(nil, nil).focus.id, 21, "im ersten Gebiet")
            go(200)
            local info = G.Build(nil, nil)
            eq(info.focus.id, 22, "im zweiten Gebiet"); eq(info.zone.here, true)
            eq(ns.LevelRoute.Plan(me, nil)[1].map, 200)
            eq(G.Build(me, { map = 100 }).focus.id, 21, "übergebene Position gilt weiter")
        end)
    end)

    gtest("Levelroute: Pfadfenster folgt dem Gebietswechsel", function()
        ns.QuestData = two
        if not ns.RouteUI then W.Load("GuildPrideRouteUI.lua") end
        local U = ns.RouteUI
        local oldSkin = { ns.SkinDialog, ns.SkinClose, ns.SkinButton, ns.NewScroll }
        local function Nop() end
        ns.SkinDialog, ns.SkinClose, ns.SkinButton, ns.NewScroll = Nop, Nop, Nop, CreateFrame
        local ok, err = pcall(withWindows, function()
            at(100, function(go)
                U.Open(true)
                eq(U.Window().focus.id, 21)
                go(200); U.Refresh()
                eq(U.Window().focus.id, 22, "nach dem Wechsel")
                go(nil); U.Refresh()
                eq(U.Window().focus.id, 22, "Standort kurz unbekannt: der letzte gilt")
                U.Open(false)
            end)
        end)
        ns.SkinDialog, ns.SkinClose, ns.SkinButton, ns.NewScroll = unpack(oldSkin, 1, 4)
        if not ok then error(err, 0) end
    end)

    gtest("Levelroute: Überspringen und Erledigt bei geschlossenem Fenster nehmen die aktuelle Station", function()
        ns.QuestData = two
        if not ns.RouteStep then W.Load("GuildPrideRouteStep.lua") end
        local S, oldPrint, said = ns.RouteStep, ns.Print, {}
        ns.Print = function(m) said[#said + 1] = m end
        local ok, err = pcall(withWindows, function()
            at(100, function(go)
                S.Open(true); S.Open(false)
                go(200)
                eq(S.Command("überspringen"), true)
                eq(G.IsSkipped(21), false, "alte Station bleibt"); eq(G.IsSkipped(22), true, "aktuelle Station")
                eq(said[#said]:find("Bernd", 1, true) ~= nil, true)
                G.Unskip()
                S.Command("erledigt")
                eq(B.Done(21), false); eq(B.Done(22), true)
                G.Unskip()
            end)
        end)
        ns.Print = oldPrint
        if not ok then error(err, 0) end
    end)

    gtest("Levelroute-Pfad: von mehreren möglichen Vorquests reicht eine", function()
        ns.QuestData = { xpPool = {}, goldPool = {}, zones = {},
            q = { [1] = { "Eins", 10, 8 }, [31] = { "Andere", 10, 8 }, [32] = { "Folge", 20, 5, p = { 31, 1 } }, [33] = { "Offen", 20, 5, p = { 31 } } } }
        eq(G.Reason(32, me), (L["empfohlen ab Stufe %d"]):format(20), "1 ist erledigt: nur die Stufe fehlt")
        eq(G.Reason(33, me), (L["erst: %s"]):format("Andere"), "keine erledigt")
    end)

    gtest("Routen-Automatik: ohne Belohnungswahl wird 0 übergeben, nie nichts", function()
        local old = { GetQuestID, GetQuestReward, GetNumQuestChoices, IsShiftKeyDown }
        local got = {}
        GetQuestID, IsShiftKeyDown = function() return 7 end, function() return false end
        GetQuestReward = function(...) got[#got + 1] = { ... } end
        GetNumQuestChoices = function() return 0 end
        G.SetAuto(true)
        W.Fire("QUEST_COMPLETE")
        GetNumQuestChoices = function() return 1 end
        W.Fire("QUEST_COMPLETE")
        GetQuestID, GetQuestReward, GetNumQuestChoices, IsShiftKeyDown = unpack(old, 1, 4)
        eq(#got, 2); eq(got[1][1], 0); eq(got[2][1], 1)
    end)
end
