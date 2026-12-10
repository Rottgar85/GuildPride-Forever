-- Tests: Tagesplaner „Was mache ich heute?“ (Comfort/GuildPridePlanner.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    if not ns.Today then W.Load("GuildPrideToday.lua") end
    W.Load("GuildPridePlanner.lua")
    local P, L = ns.Planner, ns.L
    local function has(list, text)
        for _, e in ipairs(list) do if e.text:find(text, 1, true) then return e end end
        return nil
    end
    local function Only(keys)
        local out = {}
        for _, s in ipairs(P.SOURCES) do if keys[s[1]] then out[#out + 1] = s end end
        return out
    end
    -- Nur bestimmte Quellen laufen lassen; ns-Felder für die Dauer ersetzen
    local function plantest(name, keys, fn)
        test(name, function()
            local oldSources, saved = P.SOURCES, {}
            for _, k in ipairs({ "QuestBook", "DungeonData", "Dungeons", "DungeonQuests", "Craft", "CraftGuides", "CraftNPC",
                "CraftTrack", "Goals", "Rares", "TierAllows" }) do saved[k] = { ns[k] } end
            local events = ns.GuildTable("events")
            local keepE = {}
            for k, v in pairs(events) do keepE[k] = v end
            wipe(events)
            if keys then P.SOURCES = Only(keys) end
            local ok, err = pcall(fn, { now = math.floor(W.server), me = { level = 20, faction = "A", class = "MAGE" }, map = 1436 }, events)
            P.SOURCES = oldSources
            for k, v in pairs(saved) do ns[k] = v[1] end
            wipe(events)
            for k, v in pairs(keepE) do events[k] = v end
            if not ok then error(err, 0) end
        end)
    end

    plantest("Tagesplaner: sortiert nach Dringlichkeit, Gleichrangiges bleibt in Reihenfolge; kaputte Quelle stört nicht", nil, function(ctx)
        P.SOURCES = {
            { "a", function(add) add({ prio = 50, text = "spät" }); add({ prio = 10, text = "früh" }); add({ prio = 50, text = "spät 2" }) end },
            { "kaputt", function() error("kaputt", 0) end },
            { "b", function(add) add({ prio = 30, text = "mitte" }); add({ text = 5 }); add("Unsinn") end },
            { "solo", function(add) add({ prio = 1, text = "nur ab Medium" }) end, "solo" },
        }
        local n = #W.swallowed
        local list = P.Collect(ctx)
        eq(#W.swallowed, n + 1, "Fehler wurde abgefangen"); W.swallowed[#W.swallowed] = nil
        eq(#list, 5); eq(list[1].text, "nur ab Medium"); eq(list[2].text, "früh"); eq(list[3].text, "mitte")
        eq(list[4].text, "spät"); eq(list[5].text, "spät 2")
        ns.TierAllows = function(need) return need == nil end   -- Light
        list = P.Collect(ctx)
        eq(#W.swallowed, n + 1); W.swallowed[#W.swallowed] = nil
        eq(#list, 4, "Light: keine Solo-Quellen"); eq(list[1].text, "früh")
        eq(#P.Lines(list), 4)
        eq(P.Lines({ { kind = "quest", text = "A", sub = "B" } })[1]:find("A  |cff999999B|r", 1, true) ~= nil, true, "Zusatz grau dahinter")
    end)

    plantest("Tagesplaner: Events der Woche – bald und unbeantwortet ganz oben, Heute-Zeilen ohne doppelte Events",
        { events = true, today = true }, function(ctx, events)
        events.a = { id = "a", title = "Raid bald", t = ctx.now + 3600, signups = {} }
        events.b = { id = "b", title = "Raid zugesagt", t = ctx.now + 7200, signups = { [ns.Me()] = { s = "yes" } } }
        events.c = { id = "c", title = "Später", t = ctx.now + 3 * 86400, signups = {} }
        events.d = { id = "d", title = "Zu weit", t = ctx.now + 8 * 86400, signups = {} }
        events.e = { id = "e", title = "Gelöscht", t = ctx.now + 60, deleted = true }
        local oldMail = HasNewMail
        HasNewMail = function() return true end
        local list = P.Collect(ctx)
        HasNewMail = oldMail
        eq(#list, 4, "drei Events und die Post")
        eq(list[1].text:find("Raid bald", 1, true) ~= nil, true); eq(list[1].prio, 8)
        eq(list[2].text:find("Raid zugesagt", 1, true) ~= nil, true); eq(list[2].prio, 12)
        eq(list[3].kind, "today"); eq(list[3].text, L["Neue Post im Briefkasten"])
        eq(list[4].text:find("Später", 1, true) ~= nil, true); eq(list[4].prio, 50)
        eq(has(list, "Zu weit"), nil); eq(has(list, "Gelöscht"), nil)
        eq(type(list[1].click), "function")
        -- die Heute-Zeilen selbst enthalten das Event, der Planer nicht doppelt
        eq(#ns.Today.Lines(), 2); eq(#ns.Today.Lines({ events = true }), 0)
    end)

    plantest("Tagesplaner: Questbuch – gemerkte Kette vor dem Gebiet, im Log weitermachen, nicht verfügbare fehlen",
        { quests = true }, function(ctx)
        local done, log, avail, shown = { [1] = true }, { [2] = true }, { [11] = true, [21] = true, [22] = true }, nil
        local chainA = { key = "A", name = 1, ids = { 1, 2, 3 } }
        local chainB = { key = "B", name = 10, ids = { 10, 11 } }
        local chainC = { key = "C", name = 20, ids = { 21 } }
        local chainHigh = { key = "H", name = 30, ids = { 31 }, high = true }
        ns.QuestBook = {
            Done = function(id) return done[id] == true or id == 10 end,
            InLog = function(id) return log[id] == true end,
            Available = function(id) return avail[id] == true end,
            Name = function(id) return "Q" .. id end,
            LevelFits = function(c) return not c.high end,
            ShowStart = function(id) shown = id end,
            Rows = function(view)
                eq(view, "todo")
                return { { t = "chain", c = chainA }, { t = "quest", id = 2, c = chainA },   -- Zeile der Kette selbst: übersprungen
                         { t = "quest", id = 22, c = chainC, zone = "Wald" } }               -- einzelne gemerkte Quest
            end,
            Zones = function() return { { map = 1436, chains = { chainA, chainB, chainC, chainHigh } }, { map = 1, chains = { { ids = { 99 } } } } } end,
        }
        local list = P.Collect(ctx)
        eq(#list, 3, "höchstens drei Quests")
        eq(list[1].text, (L["Quest weitermachen: %s"]):format("Q2")); eq(list[1].prio, 25)
        eq(list[2].text, (L["Quest annehmen: %s"]):format("Q22")); eq(list[2].prio, 25)
        eq(list[3].text, (L["Quest annehmen: %s"]):format("Q11")); eq(list[3].prio, 30, "Gebiet nach der eigenen Liste")
        eq(list[1].sub, (L["Kette: %s"]):format("Q1"))
        list[3].click(); eq(shown, 11, "Klick setzt den Wegpunkt zum Start")
        ctx.map = nil
        eq(#P.Collect(ctx), 2, "ohne Gebiet nur die eigene Liste")
    end)

    plantest("Tagesplaner: Dungeons zur Stufe – mit Quests im Log zuerst, höchstens zwei", { dungeons = true }, function(ctx)
        ns.DungeonData = { { key = "dm", name = "Deadmines", min = 17, max = 21 }, { key = "wc", name = "Wailing", min = 17, max = 24 },
                           { key = "sfk", name = "Shadowfang", min = 18, max = 23 }, { key = "zf", name = "Zul", min = 42, max = 46 } }
        local opened
        ns.Dungeons = { Name = function(d) return d.name end, Open = function(k) opened = k end }
        ns.DungeonQuests = {
            ForDungeon = function(d) return d.key == "sfk" and { 1, 2, 3 } or {} end,
            State = function(id) return id == 1 and "log" or (id == 2 and "done" or nil) end,
        }
        local list = P.Collect(ctx)
        eq(#list, 2)
        eq(list[1].text, (L["Dungeon: %s (%d–%d)"]):format("Shadowfang", 18, 23)); eq(list[1].prio, 32)
        eq(list[1].sub, (L["%d Quests im Questlog, %d noch offen"]):format(1, 1))
        eq(list[2].text:find("Wailing", 1, true) ~= nil, true, "dann der, der am besten zur Stufe passt")
        eq(list[2].prio, 38)
        list[1].click(); eq(opened, "sfk")
        ns.DungeonData = nil
        eq(#P.Collect(ctx), 0, "ohne Daten nichts")
    end)

    plantest("Tagesplaner: Berufe – Rang-Limit, fehlendes Rezept, nächster Guide-Schritt, Tracker", { craft = true }, function(ctx)
        local steps = { [197] = { from = 50, to = 75, spell = 2000, count = 10 }, [164] = { from = 40, to = 60, spell = 3000, count = 20 } }
        local mapLine
        ns.Craft = {
            MyEntry = function() return { known = { [197] = { [1] = true }, [164] = { [3000] = true } } } end,
            MyProfessions = function()
                return { { line = 186, skill = 75, max = 75, name = "Bergbau" }, { line = 197, skill = 60, max = 150, name = "Schneiderei" },
                         { line = 164, skill = 50, max = 150, name = "Schmiedekunst" }, { line = 185, skill = 300, max = 300, name = "Kochen" } }
            end,
            CurrentStep = function(line) return steps[line] end,
            RecipeName = function(id) return "R" .. id end,
        }
        ns.CraftGuides = { Remaining = function() return 5 end }
        ns.CraftNPC = { ShowOnMap = function(line) mapLine = line end }
        ns.CraftTrack = { IsEmpty = function() return false end, Missing = function() return {}, 2 end }
        local list = P.Collect(ctx)
        eq(#list, 4)
        eq(list[1].text, (L["%s am Limit (%d/%d): nächsten Rang beim Lehrer lernen"]):format("Bergbau", 75, 75)); eq(list[1].prio, 36)
        eq(list[2].text, (L["%s %d/%d: Rezept fehlt – %s"]):format("Schneiderei", 60, 150, "R2000"))
        eq(list[3].text, (L["%s %d/%d: %s bis %d"]):format("Schmiedekunst", 50, 150, "R3000", 60))
        eq(list[3].sub, (L["noch etwa %d-mal herstellen"]):format(5))
        eq(list[4].text, (L["Tracker: %d Zutaten fehlen noch"]):format(2))
        eq(has(list, "Kochen"), nil, "fertig gelernte Berufe fehlen")
        list[2].click(); eq(mapLine, 197, "Klick zeigt Lehrer und Händler")
        ns.Craft.MyEntry = function() return {} end
        eq(P.Collect(ctx)[2].text:find("bis 75", 1, true) ~= nil, true, "Rezepte nie gelesen: Guide-Schritt statt „fehlt“")
    end)

    plantest("Tagesplaner: Gildenziele – nur offene, höchstens zwei", { goals = true }, function(ctx)
        ns.Goals = {
            List = function() return { { title = "Eins", target = 10, p = 3 }, { title = "Fertig", target = 5, p = 5, doneAt = 1 },
                                       { title = "Zwei", target = 4, p = 1 }, { title = "Drei", target = 4, p = 0 } } end,
            Progress = function(g) return g.p end,
        }
        local list = P.Collect(ctx)
        eq(#list, 2); eq(list[1].text, (L["Gildenziel: %s – %d/%d"]):format("Eins", 3, 10)); eq(list[2].text:find("Zwei", 1, true) ~= nil, true)
    end)

    plantest("Tagesplaner: Rares – frische Sichtung oben, bekannte Fundorte zur Stufe, Getötete fehlen", { rares = true }, function(ctx)
        local wp
        ns.CraftNPC = { Waypoint = function(map, x, y) wp = { map, x, y } end }
        local db = { seen = {
                [1] = { name = "Frisch", map = 1436, x = 0.5, y = 0.4, t = ctx.now - 120 },
                [2] = { name = "Alt", map = 1436, x = 0.1, y = 0.1, t = ctx.now - 3 * 3600 },
                [3] = { name = "Tot", map = 1436, x = 0.1, y = 0.1, t = ctx.now - 60, dead = ctx.now - 30 },
                [4] = { name = "Woanders", map = 1, x = 0.1, y = 0.1, t = ctx.now - 60 } },
            killed = { [12] = ctx.now - 60 } }
        ns.Rares = { DB = function() return db end, Enabled = function() return true end,
            RARE_SPAWNS = { [10] = { "Passt", 0, 21, { [1436] = "x" } }, [11] = { "Elite", 1, 19, { [1436] = "x" } },
                            [12] = { "Gerade getötet", 0, 20, { [1436] = "x" } }, [13] = { "Zu hoch", 0, 30, { [1436] = "x" } },
                            [14] = { "Anderes Gebiet", 0, 20, { [1] = "x" } }, [1] = { "Frisch", 0, 20, { [1436] = "x" } } },
            StaticPoints = function() return { [10] = { { 1, 0.9, 0.9 }, { 1436, 0.25, 0.75 } }, [11] = {} } end }
        local list = P.Collect(ctx)
        eq(#list, 3)
        eq(list[1].text, (L["Rare gesehen: %s (vor %d Min.)"]):format("Frisch", 2)); eq(list[1].prio, 18)
        eq(list[2].text, (L["Rare im Gebiet: %s (Stufe %d)"]):format("Passt", 21), "gleich weit weg: kleinere Nummer zuerst")
        eq(list[3].text, (L["Rare-Elite im Gebiet: %s (Stufe %d)"]):format("Elite", 19))
        list[1].click(); eq(wp[1], 1436); eq(wp[2], 0.5)
        list[2].click(); eq(wp[2], 0.25, "Fundort auf dieser Karte")
        wp = nil; list[3].click(); eq(wp, nil, "ohne Fundort kein Wegpunkt")
        ns.Rares.Enabled = function() return false end
        eq(#P.Collect(ctx), 0, "Rare-Scanner aus: nichts")
    end)

    test("Tagesplaner: /gp heute öffnet und schließt das Fenster, leer ohne Absturz", function()
        local oldSources = P.SOURCES
        P.SOURCES = {}
        eq(ns.RunCommand("heute"), true)
        local win = P.Window()
        eq(win ~= nil and win:IsShown(), true)
        eq(#win.lines, 0)
        P.Toggle(); eq(win:IsShown(), false)
        P.SOURCES = oldSources
        eq(P.Wanted(), true, "ab Werk an")
    end)
end
