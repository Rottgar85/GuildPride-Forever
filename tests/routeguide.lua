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
end
