-- Tests: Questfortschritt im Tooltip, Flugmeister und Beute bestätigen – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.QuestTip then W.Load("GuildPrideQuestTip.lua") end
    local T, Q = ns.QuestTip, ns.QoL

    test("Questtooltip: Gegner zu Zielen finden, in beiden Schreibweisen", function()
        local pattern = T.Pattern("%s getötet: %d/%d")
        eq(T.Name("Schattentatzenpanther getötet: 3/10", pattern), "Schattentatzenpanther")
        eq(T.Name("Wolf-Alpha (alt) slain: 1/2", T.Pattern("%1$s slain: %2$d/%3$d")), "Wolf-Alpha (alt)", "Sonderzeichen, nummerierte Platzhalter")
        eq(T.Pattern(nil), nil)
        local quests = { { title = "Pantherjagd", objectives = {
            { text = "Schattentatzenpanther getötet: 3/10", type = "monster", numFulfilled = 3, numRequired = 10 },
            { text = "Tiger getötet: 5/5", type = "monster", finished = true, numFulfilled = 5, numRequired = 5 },
            { text = "Tigerfell: 0/5", type = "item", numFulfilled = 0, numRequired = 5 } } } }
        for _, p in ipairs({ pattern, false }) do
            local index = T.Index(quests, p or nil)
            local hit = T.Find(index, "Schattentatzenpanther")
            eq(#hit, 1); eq(hit[1].have, 3); eq(hit[1].need, 10); eq(hit[1].title, "Pantherjagd")
            eq(#T.Find(index, "Schatten"), 0, "nur ganze Namen")
            eq(#T.Find(index, "Tiger"), 0, "fertig")
            eq(#T.Find(index, "Tigerfell"), 0, "Gegenstand")
        end
        local index = T.Index({ { title = "x", objectives = { { text = "2/8 Kobold slain", type = "monster" } } } }, nil)
        eq(T.Find(index, "Kobold")[1].have, 2, "Zähler vorn, ohne Zahlenfelder")
    end)

    test("Questtooltip: steht es schon da, kommt nichts dazu", function()
        local oldLog, oldFmt = C_QuestLog, rawget(_G, "QUEST_MONSTERS_KILLED")
        C_QuestLog = { GetNumQuestLogEntries = function() return 2 end,
            GetInfo = function(i) return i == 1 and { isHeader = true, title = "Gebiet" } or { title = "Jagd", questID = 7 } end,
            GetQuestObjectives = function() return { { text = "Wolf getötet: 1/4", type = "monster", numFulfilled = 1, numRequired = 4 } } end }
        QUEST_MONSTERS_KILLED = "%s getötet: %d/%d"
        local line, added = "Stufe 5", {}
        GPTestTipTextLeft2 = { GetText = function() return line end }
        local tip = { GetName = function() return "GPTestTip" end, NumLines = function() return 2 end,
            AddDoubleLine = function(_, a, b) added[#added + 1] = a .. " " .. b end }
        T.Forget()
        T.Draw(tip, "Wolf"); eq(added[1], "Jagd 1/4")
        line = "- Wolf getötet: 1/4"
        T.Draw(tip, "Wolf"); eq(#added, 1, "vom Spiel schon gezeigt")
        C_QuestLog, QUEST_MONSTERS_KILLED, GPTestTipTextLeft2 = oldLog, oldFmt, nil
        T.Forget()
    end)

    test("Flugmeister: nur eine eindeutige Flug-Option ohne Quests wird übersprungen", function()
        local taxi, talk = { icon = 132057, gossipOptionID = 11 }, { icon = 132053, gossipOptionID = 12 }
        eq(Q.TaxiOption({ taxi }, 0), 11); eq(Q.TaxiOption({ talk, taxi }, 0), 11)
        eq(Q.TaxiOption({ taxi }, 1), nil, "Quest am Flugmeister"); eq(Q.TaxiOption({ talk }, 0), nil)
        eq(Q.TaxiOption({ taxi, { icon = 132057, gossipOptionID = 13 } }, 0), nil, "nicht eindeutig"); eq(Q.TaxiOption(nil, 0), nil)
    end)

    test("Beute bestätigen: nur mit Schalter und nur allein", function()
        local oldConfirm, oldHide, oldGroup = rawget(_G, "ConfirmLootSlot"), rawget(_G, "StaticPopup_Hide"), IsInGroup
        local old, got, group = GuildPrideDB.bindConfirm, {}, false
        ConfirmLootSlot = function(slot) got[#got + 1] = slot end
        StaticPopup_Hide = function() end
        IsInGroup = function() return group end
        GuildPrideDB.bindConfirm = false; W.Fire("LOOT_BIND_CONFIRM", 1); eq(#got, 0, "Schalter aus")
        GuildPrideDB.bindConfirm = true; group = true; W.Fire("LOOT_BIND_CONFIRM", 1); eq(#got, 0, "Gruppe")
        group = false; W.Fire("LOOT_BIND_CONFIRM", 3); eq(got[1], 3)
        ConfirmLootSlot, StaticPopup_Hide, IsInGroup, GuildPrideDB.bindConfirm = oldConfirm, oldHide, oldGroup, old
    end)
end
