-- Tests: Levelroute im Questbuch (Quests/GuildPrideLevelRoute.lua) und Anbindung an den Tagesplaner – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.QuestData then W.Load("GuildPrideQuestData.lua") end
    if not ns.QuestBook then W.Load("GuildPrideQuestBook.lua") end
    W.Load("GuildPrideLevelRoute.lua")
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    if not ns.Planner then W.Load("GuildPridePlanner.lua") end
    local R, B, L = ns.LevelRoute, ns.QuestBook, ns.L
    local real = ns.QuestData

    local fake = {
        xpPool = {}, goldPool = {},
        zones = {
            { "Wald", 100, {
                { 1, 10, "A", { 1, 2, 3 } },   -- 1 erledigt: 2 ist dran, 3 kommt danach
                { 4, 11, false, { 4 } },
                { 5, 12, "H", { 5 } },         -- nur Horde
                { 6, 20, false, { 6 } },       -- zu hoch
                { 7, 11, false, { 7 } },       -- schon im Log
            } },
            { "Berg", 200, {
                { 10, 11, false, { 10, 11 } },
                { 12, 30, false, { 12 } },
            } },
            { "Grau", 300, { { 20, 2, false, { 20 } } } },   -- längst grau
        },
        q = {
            [1] = { "Eins", 10, 8, s = { "Anna", 100, 50, 50, 1 } }, [2] = { "Zwei", 10, 8, s = { "Anna", 100, 50, 50, 1 } },
            [3] = { "Drei", 12, 10 }, [4] = { "Vier", 11, 9, s = { "Bert", 100, 20, 20, 2 } }, [5] = { "Horde", 12, 10 },
            [6] = { "Hoch", 20, 18 }, [7] = { "Log", 11, 9, s = { "Carl", 100, 90, 90, 3 } },
            [10] = { "Berg1", 11, 9, s = { "Dora", 200, 20, 20, 4 } }, [11] = { "Berg2", 12, 10 }, [12] = { "Berg hoch", 30, 28 },
            [20] = { "Grau", 2, 1 },
        },
    }
    local me = { faction = "A", race = "Human", class = "WARRIOR", level = 11 }
    local AWAY = { map = 999 }   -- woanders, ohne echte Position

    -- Mit Testdaten und eigenem Questlog laufen lassen, danach alles zurück
    local function routetest(name, fn, data)
        test(name, function()
            local oldLog, oldData, oldBook = C_QuestLog, ns.QuestData, GuildPrideDB.questBook
            ns.QuestData = data or fake
            GuildPrideDB.questBook = nil
            C_QuestLog = { IsQuestFlaggedCompleted = function(id) return data == nil and id == 1 end,
                           GetLogIndexForQuestID = function(id) return (data == nil and id == 7) and 3 or nil end }
            B.Invalidate()
            local ok, err = pcall(fn)
            C_QuestLog, ns.QuestData, GuildPrideDB.questBook = oldLog, oldData, oldBook
            B.Invalidate()
            if not ok then error(err, 0) end
        end)
    end

    test("Levelroute: Quest passt von Stufe-5 bis Stufe+3, unbekannte Stufe nie", function()
        eq(R.Fits(11, 11), true); eq(R.Fits(6, 11), true); eq(R.Fits(5, 11), false)
        eq(R.Fits(14, 11), true); eq(R.Fits(15, 11), false); eq(R.Fits(0, 11), false); eq(R.Fits(nil, 11), false)
    end)

    routetest("Levelroute: Stufenfenster aus den Queststufen, nächste Schritte je Kette", function()
        local zones = B.Zones(me)
        local wald
        for _, z in ipairs(zones) do if z.file == "Wald" then wald = z end end
        local lo, hi = R.Window(wald)
        eq(lo, 10); eq(hi, 12, "Ausreißer (Stufe 20) zählt nicht ins Fenster")
        eq(R.Window({ chains = {} }), nil)
        local steps, extra = R.ZoneSteps(wald, me)
        local ids = {}
        for _, s in ipairs(steps) do ids[#ids + 1] = s.id end
        table.sort(ids)
        eq(table.concat(ids, ","), "2,4,7", "erledigte 1 übersprungen, Horde und zu Hohes fehlen")
        eq(extra, 1, "3 kommt nach 2")
        for _, s in ipairs(steps) do
            if s.id == 7 then eq(s.inLog, true) end
            if s.id == 2 then eq(s.giver, "Anna"); eq(s.map, 100); eq(math.abs(s.x - 0.5) < 1e-9, true) end
        end
    end)

    routetest("Levelroute: passendstes Gebiet zuerst, darin von Geber zu Geber, Graues fehlt", function()
        local plan = R.Plan(me, AWAY)
        eq(#plan, 2, "Grau hat nichts")
        eq(plan[1].file, "Wald"); eq(plan[2].file, "Berg")
        eq(plan[1].lo, 10); eq(plan[1].here, false)
        local order = {}
        for _, s in ipairs(plan[1].steps) do order[#order + 1] = s.id end
        eq(table.concat(order, ","), "2,4,7", "ab der niedrigsten Quest immer zum nächsten Geber")
        -- im Gebiet unterwegs: ab der eigenen Position
        plan = R.Plan(me, { map = 100, x = 0.85, y = 0.85 })
        order = {}
        for _, s in ipairs(plan[1].steps) do order[#order + 1] = s.id end
        eq(table.concat(order, ","), "7,2,4"); eq(plan[1].here, true)
        eq(plan[1].score > R.Plan(me, AWAY)[1].score, true, "wer schon da ist, bekommt Vorrang")
        -- nächste Questgeber: was schon im Log ist, zählt nicht
        local nxt = R.Next(me, { map = 100, x = 0.85, y = 0.85 }, 3)
        eq(#nxt, 3); eq(nxt[1].id, 2); eq(nxt[2].id, 4); eq(nxt[3].id, 10, "dann das nächste Gebiet")
        eq(nxt[1].zone, "Wald"); eq(nxt[1].giver, "Anna"); eq(nxt[1].lvl, 10)
        eq(#R.Next(me, AWAY), 1, "ohne Zahl: einer")
    end)

    routetest("Levelroute: Fraktion, erledigte Ketten und Stufe zählen", function()
        local horde = { faction = "H", race = "Orc", class = "WARRIOR", level = 11 }
        local ids = {}
        for _, s in ipairs(R.Plan(horde, AWAY)[1].steps) do ids[#ids + 1] = s.id end
        table.sort(ids)
        eq(table.concat(ids, ","), "4,5,7", "Hordenkette statt Allianzkette")
        B.SetDone(2, true)
        local after = {}
        for _, s in ipairs(R.Next(me, AWAY, 5)) do after[#after + 1] = s.id end
        eq(table.concat(after, ","), "4,3,10", "nach 2 ist 3 dran (ohne Ort: hinter den Gebern auf der Karte)")
        B.SetDone(3, true); B.SetDone(4, true)
        eq(R.Next(me, AWAY, 1)[1].id, 10, "Wald ohne offene Quests: Berg")
        eq(#R.Plan({ faction = "A", race = "Human", class = "WARRIOR", level = 40 }, AWAY), 0, "Stufe 40: alles zu niedrig")
    end)

    routetest("Levelroute: Zeilen fürs Questbuch – Überschrift je Gebiet, dann die Quests", function()
        local rows = R.Rows(me, AWAY)
        eq(#rows, 1 + 3 + 1 + 1)
        eq(rows[1].t, "head"); eq(rows[1].text:find("Wald", 1, true) ~= nil, true)
        eq(rows[1].text:find((L["Quests Stufe %d–%d"]):format(10, 12), 1, true) ~= nil, true)
        eq(rows[2].t, "quest"); eq(rows[2].id, 2); eq(rows[2].zone, "Wald"); eq(rows[2].route, true)
        eq(rows[5].t, "head"); eq(rows[6].id, 10)
    end)

    routetest("Levelroute: echte Daten – Mensch Stufe 12 bekommt passende, annehmbare Quests", function()
        local human = { faction = "A", race = "Human", class = "WARRIOR", level = 12 }
        local plan = R.Plan(human, AWAY)
        eq(#plan >= 2, true, "Gebiete: " .. #plan)
        local steps = 0
        for _, z in ipairs(plan) do
            eq(z.lo ~= nil and z.lo <= z.hi, true)
            for _, s in ipairs(z.steps) do
                steps = steps + 1
                eq(R.Fits(s.lvl, 12), true, "Stufe passt: " .. s.id)
                eq(B.Available(s.id, human), true, "annehmbar: " .. s.id)
            end
        end
        eq(steps >= 5, true, "Schritte: " .. steps)
        for i = 2, #plan do eq(plan[i - 1].score >= plan[i].score, true, "nach Wertung sortiert") end
        local orc = R.Plan({ faction = "H", race = "Orc", class = "WARRIOR", level = 12 }, AWAY)
        eq(#orc >= 1, true)
        eq(orc[1].file ~= plan[1].file, true, "Horde bekommt andere Gebiete: " .. tostring(orc[1].file))
    end, real)

    test("Levelroute: Tagesplaner zeigt die nächsten Questgeber der Route, ohne Route die Ketten im Gebiet", function()
        local P = ns.Planner
        local oldSources, oldBook, oldRoute = P.SOURCES, ns.QuestBook, ns.LevelRoute
        local shown
        ns.QuestBook = {
            Rows = function() return {} end, Done = function() return false end, InLog = function() return false end,
            Available = function() return true end, Name = function(id) return "Q" .. id end,
            LevelFits = function() return true end, ShowStart = function(id) shown = id end,
            Zones = function() return { { map = 1436, chains = { { key = "K", name = 30, ids = { 31 } } } } } end,
        }
        local wanted = true
        ns.LevelRoute = { Wanted = function() return wanted end,
            Next = function(_, _, n) eq(n, 3); return { { id = 11, lvl = 12, giver = "Hans", zone = "Wald" }, { id = 12, lvl = 13, zone = "Wald" } } end }
        for _, s in ipairs(oldSources) do if s[1] == "quests" then P.SOURCES = { s } end end
        local ok, err = pcall(function()
            local ctx = { now = W.server, me = { level = 12, faction = "A" }, map = 1436 }
            local list = P.Collect(ctx)
            eq(#list, 2)
            eq(list[1].text, (L["Levelroute: %s"]):format("Q11")); eq(list[1].prio, 30)
            eq(list[1].sub, (L["%s · Stufe %d · %s"]):format("Wald", 12, "Hans"))
            eq(list[2].sub, (L["%s · Stufe %d · %s"]):format("Wald", 13, "?"), "ohne Geber: ?")
            list[1].click(); eq(shown, 11, "Klick setzt den Wegpunkt zum Questgeber")
            wanted = false
            list = P.Collect(ctx)
            eq(#list, 1); eq(list[1].text, (L["Quest annehmen: %s"]):format("Q31"), "Route aus: Ketten im Gebiet wie bisher")
        end)
        P.SOURCES, ns.QuestBook, ns.LevelRoute = oldSources, oldBook, oldRoute
        if not ok then error(err, 0) end
    end)

    routetest("Levelroute: /gp route, Schalter aus, kein passender Schritt", function()
        local old, said = ns.Print, {}
        ns.Print = function(m) said[#said + 1] = m end
        local ok, err = pcall(function()
            eq(R.Wanted(), true, "ab Werk an")
            eq(ns.RunCommand("route"), true)
            eq(said[#said], L["Levelroute: gerade keine passende Quest – schau ins Questbuch (/gp questbuch)."],
                "ohne Questbuch-Fenster: Wegpunkt; ohne Position und Stufe 1 passt nichts")
            GuildPrideDB.levelRoute = false
            eq(ns.RunCommand("levelroute"), true)
            eq(said[#said], L["Die Levelroute ist aus (Einstellungen › Komfort)."])
            GuildPrideDB.levelRoute = nil
            eq((ns.TierCommandOK("route")), true)
            local oldPreset = GuildPrideDB.preset
            GuildPrideDB.preset = "light"
            eq((ns.TierCommandOK("route")), false, "Light: gehört zu Medium")
            GuildPrideDB.preset = oldPreset
        end)
        ns.Print = old
        if not ok then error(err, 0) end
    end, { zones = {}, q = {} })

    test("Levelroute: geschützte Koordinaten zählen als unbekannt", function()
        local oldMap, oldSecret = C_Map, issecretvalue
        local x = 0.123
        C_Map = { GetBestMapForUnit = function() return 100 end, GetMapInfo = function() return { mapType = 3 } end,
            GetPlayerMapPosition = function() return { GetXY = function() return x, 0.5 end } end }
        issecretvalue = function(v) return v == 0.123 end
        local a = R.Here()
        x = 0.4
        local b = R.Here()
        C_Map, issecretvalue = oldMap, oldSecret
        eq(a.map, 100); eq(a.x, nil, "geschützt"); eq(a.y, nil)
        eq(b.x, 0.4); eq(b.y, 0.5)
    end)
end
