-- Tests: Quest-Helfer, nächste Stufe, Charakter-Überblick – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideQuestHelp.lua")
    W.Load("GuildPrideNextLevel.lua")
    W.Load("GuildPrideTwinks.lua")
    local H, N, T, B = ns.QuestHelp, ns.NextLevel, ns.Twinks, ns.QuestBook
    local real = ns.QuestData

    test("Questlog: grau, zu schwer, Gruppe, fertig", function()
        eq(H.GreyLevel(5), 0); eq(H.GreyLevel(20), 13); eq(H.GreyLevel(50), 39); eq(H.GreyLevel(60), 51)
        eq(H.Kind({ level = 13 }, 20), "grey"); eq(H.Kind({ level = 14 }, 20), "ok")
        eq(H.Kind({ level = 13, complete = true }, 20), "done", "Fertiges nie vorschlagen")
        eq(H.Kind({ level = 13, trivial = false }, 20), "ok", "Angabe des Spiels zählt")
        eq(H.Kind({ level = 25 }, 20), "hard"); eq(H.Kind({ level = 22, group = 3 }, 20), "group"); eq(H.Kind({ level = 22, dungeon = true }, 20), "group")
        local s = H.Sort({ { id = 1, level = 20 }, { id = 2, level = 5 }, { id = 3, level = 30 } }, 20)
        eq(s[1].id, 2); eq(s[2].id, 3); eq(s[3].id, 1)
    end)

    test("Questlog: Abbrechen trifft nie eine andere Quest", function()
        local old, log, sel, gone = C_QuestLog, { [5] = 1, [6] = 2 }, 6, nil
        C_QuestLog = { GetLogIndexForQuestID = function(id) return log[id] end, SetSelectedQuest = function(id) sel = id end, GetSelectedQuest = function() return sel end,
            SetAbandonQuest = function() end, AbandonQuest = function() gone = sel end, CanAbandonQuest = function() return true end }
        eq(H.Abandon(99), false, "nicht im Log"); eq(gone, nil)
        eq(H.Abandon(5), true); eq(gone, 5); eq(sel, 6, "alte Auswahl wiederhergestellt")
        gone = nil
        C_QuestLog.SetSelectedQuest = function() end
        eq(H.Abandon(5), false, "Auswahl hat nicht geklappt"); eq(gone, nil)
        C_QuestLog = old
    end)

    test("Abgabe-Runde: Orte zusammenfassen, immer zum nächsten", function()
        local old = B.End
        local ends = { [1] = { name = "A", id = 10, map = 5, x = 10, y = 10 }, [2] = { name = "A", id = 10, map = 5, x = 10, y = 10 },
                       [3] = { name = "B", id = 11, map = 5, x = 80, y = 80 }, [4] = { name = "C", id = 12, map = 7, x = 1, y = 1 } }
        B.End = function(id) return ends[id] end
        local function q(id, done) return { id = id, complete = done ~= false } end
        local stops, unknown = H.Stops({ q(4), q(1), q(2), q(3), q(9), q(1, false) })
        B.End = old
        eq(#stops, 3); eq(#unknown, 1); eq(unknown[1], 9)
        local order = H.Order(stops, { map = 5, x = 0.9, y = 0.9 }, function() end)
        eq(order[1].name, "B"); eq(order[2].name, "A"); eq(#order[2].quests, 2); eq(order[3].name, "C", "andere Karte zuletzt")
        -- mit Weltkoordinaten zählt die echte Entfernung, ein anderer Kontinent kommt zuletzt
        local world = function(map, x) if map == 7 then return 1, 0, 0 end return 0, x * 100, 0 end
        order = H.Order(stops, { map = 5, x = 0, y = 0 }, world)
        eq(order[1].name, "A"); eq(order[2].name, "B"); eq(order[3].name, "C")
        eq(#H.Order({}, nil, world), 0)
        eq(H.Order(stops, nil, world)[1] ~= nil, true, "Position unbekannt")
    end)

    test("Abgabe-Runde: echte Daten kennen fast alle Abgabeorte", function()
        local old = ns.QuestData
        ns.QuestData = real
        local n, all = 0, 0
        for id in pairs(real.q) do
            all = all + 1
            local p = B.End(id)
            if p and p.map then
                n = n + 1
                assert(p.x >= 0 and p.x <= 100 and p.y >= 0 and p.y <= 100 and type(p.name) == "string", "Quest " .. id)
            end
        end
        ns.QuestData = old
        eq(n / all > 0.8, true, n .. " von " .. all)
    end)

    test("Belohnungen dazulernen: füllt nur Lücken", function()
        local old = ns.QuestData
        ns.QuestData = { xpPool = { [77] = "1,50" }, goldPool = {}, zones = {}, q = { [1] = { "a", 1, 1, xp = 77, it = { 9 } }, [2] = { "b", 1, 1 } } }
        GuildPrideDB.questRewards = nil
        eq(B.LearnReward(1, { xp = 999, it = { 5 } }), false, "alles bekannt")
        eq(B.Reward(1, 1), 50)
        eq(B.LearnReward(2, { xp = 100, money = 30, it = { 5 }, ch = { 6, 7 } }), true)
        local xp, gold = B.Reward(2, 1)
        eq(xp, 100); eq(gold, 30)
        local it, ch = B.Items(2)
        eq(it[1], 5); eq(#ch, 2)
        eq(B.LearnReward(2, { xp = 40, money = 30 }), false, "später weniger Erfahrung: der höhere Wert bleibt")
        eq(B.Reward(2, 1), 100)
        eq(B.LearnReward(3, { xp = 1 }), false, "unbekannte Quest")
        local it1 = B.Items(1); eq(it1[1], 9)
        GuildPrideDB.questRewards = nil
        ns.QuestData = old
    end)

    test("Belohnungen dazulernen: volle Erfahrung und Höchststufe", function()
        local old = ns.QuestData
        ns.QuestData = { q = { [1] = { "a", 20, 1 } } }
        eq(H.Seen(1, 100, 5, 25).full, true); eq(H.Seen(1, 100, 5, 26).full, false)
        eq(next(H.Seen(1, 100, 5, 60)), nil); eq(next(H.Seen(2, 100, 5, 20)), nil)
        ns.QuestData = old
    end)

    test("Beste Belohnung: Verbesserung vor Händlerpreis", function()
        eq(H.Best({ { sell = 5 } }), nil, "keine Wahl")
        local i, k = H.Best({ { sell = 5 }, { sell = 9 }, { sell = 0 } }); eq(i, 2); eq(k, "sell")
        i, k = H.Best({ { sell = 500 }, { up = { pct = 4 }, sell = 1 }, { up = { pct = 12 }, sell = 1 } }); eq(i, 3); eq(k, "up")
        eq(H.Best({ { sell = 0 }, { sell = 0 } }), nil)
    end)

    test("Hinweis beim Vorbeilaufen: nur in Reichweite und einmal", function()
        local list = { { name = "A", quests = { 1 }, d = 200 }, { name = "B", quests = { 2, 3 }, d = 20 } }
        local dist = function(g) return g.d end
        eq(H.Near(list, {}, dist).name, "B")
        eq(H.Near(list, { [2] = true }, dist).name, "B", "Quest 3 ist noch neu")
        eq(H.Near(list, { [2] = true, [3] = true }, dist), nil)
        eq(H.Near(list, {}, function() end), nil, "Position unbekannt")
    end)

    test("Nächste Stufe: Zauber vom Lehrer in beiden Schreibweisen des Clients", function()
        local oI, oN, oC, oT, oL = GetTrainerServiceInfo, GetNumTrainerServices, GetTrainerServiceCost, IsTradeskillTrainer, GetTrainerServiceLevelReq
        GuildPrideDB.trainerSpells = nil
        GetNumTrainerServices = function() return 3 end
        GetTrainerServiceCost = function() return 1200 end
        GetTrainerServiceLevelReq = false
        IsTradeskillTrainer = function() return false end
        GetTrainerServiceInfo = function(i)
            if i == 1 then return "Kopf", "header" end
            return "Feuerball", i == 2 and "used" or "unavailable", 135812, i * 4
        end
        eq(N.LearnTrainer("MAGE"), 2)
        local list, known = N.Spells(12, "MAGE")
        eq(#list, 1); eq(list[1].cost, 1200); eq(known, true)
        GetTrainerServiceLevelReq = function() return 20 end
        GetTrainerServiceInfo = function() return "Frostblitz", "Rang 3", "available" end
        N.LearnTrainer("MAGE")
        eq(N.Spells(20, "MAGE")[1].name, "Frostblitz (Rang 3)")
        IsTradeskillTrainer = function() return true end
        eq(N.LearnTrainer("ROGUE"), 0, "Berufslehrer zählt nicht")
        local none, k2 = N.Spells(20, "ROGUE"); eq(#none, 0); eq(k2, false)
        local line = N.Line({ level = 20, spells = { { cost = 1 } }, cost = 1, dungeons = { "X" }, quests = {} })
        eq(line:find("20", 1, true) ~= nil and line:find("X", 1, true) ~= nil, true)
        eq(N.Line({ level = 20, spells = {}, cost = 0, dungeons = {}, quests = {} }), nil)
        GetTrainerServiceInfo, GetNumTrainerServices, GetTrainerServiceCost, IsTradeskillTrainer, GetTrainerServiceLevelReq = oI, oN, oC, oT, oL
        GuildPrideDB.trainerSpells = nil
    end)

    test("Nächste Stufe: neue Quests nur ab genau dieser Stufe", function()
        local old, oldLog = ns.QuestData, C_QuestLog
        C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end }
        ns.QuestData = { xpPool = {}, goldPool = {}, zones = { { "X", nil, { { 11, 1, false, { 11 } }, { 12, 1, false, { 12 } }, { 13, 1, "H", { 13 } } } } },
            q = { [11] = { "a", 20, 20 }, [12] = { "b", 20, 19 }, [13] = { "c", 20, 20 } } }
        B.Invalidate()
        local l = N.Quests(20, { faction = "A", race = "Human", class = "MAGE", level = 12 })
        eq(#l, 1); eq(l[1].id, 11)
        ns.QuestData, C_QuestLog = old, oldLog
        B.Invalidate()
    end)

    test("Charaktere: Post, Reihenfolge, Gold zusammen", function()
        local m = T.MailInfo({ { days = 20, value = true }, { days = 2.5, value = true }, { days = 0.5 } }, 1000)
        eq(m.n, 2); eq(m.exp, 1000 + 216000)
        eq(T.MailInfo({ { days = 1 } }, 0), nil, "leere Briefe zählen nicht")
        eq(T.MailText({ n = 1, exp = 10 }, 20), nil, "schon abgelaufen")
        local old = GuildPrideDB.twinkInfo
        GuildPrideDB.twinkInfo = { [ns.Me()] = { level = 10, money = 5 }, ["Anna-R"] = { level = 40, money = 7, mail = { n = 1, exp = 1000 + 86400 } }, ["Bert-R"] = { level = 50, money = 1 } }
        local list, gold = T.List()
        eq(list[1].key, ns.Me()); eq(list[2].key, "Bert-R"); eq(list[3].key, "Anna-R"); eq(gold, 13)
        local rows = {}
        T.TodayRows(function(t) rows[#rows + 1] = t end, 1000)
        eq(#rows, 1)
        eq(type(T.Line("Anna-R", list[3].e, 1000, { { name = "Bergbau", skill = 75 } })), "string")
        GuildPrideDB.twinkInfo = old
    end)
end
