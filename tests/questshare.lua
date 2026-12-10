-- Tests: Questbelohnungen mit allen teilen – aus tests/run.lua (nach questhelp)
return function(test, eq, W, ns)
    W.Load("GuildPrideQuestShare.lua")
    local S, B = ns.QuestShare, ns.QuestBook
    local real = ns.QuestData
    local SEP = "\031"
    local oldOn, oldId = ns.PublicDataOn, ns.PublicChannelId

    local function fresh()
        ns.QuestData = { xpPool = { [70] = "1,50" }, goldPool = {}, zones = {},
            q = { [1] = { "a", 10, 1, xp = 70, g = nil, it = { 9 } }, [2] = { "b", 10, 1 }, [3] = { "c", 10, 1 } } }
        GuildPrideDB.questShared, GuildPrideDB.questRewards, GuildPrideDB.questShare = nil, nil, nil
        W.Load("GuildPrideQuestShare.lua")   -- Stimmen und Takte vergessen
        S = ns.QuestShare
        ns.PublicDataOn = function() return true end
        ns.PublicChannelId = function() return 5 end
        W.sent = {}
        W.Advance(3600)
    end
    local function hear(sender, list, tag) ns.OnQuestSharePublic("QRS:" .. (tag or ns.CLIENT_TAG) .. SEP .. list, sender) end

    test("Questbelohnungen teilen: empfangen füllt nur Lücken", function()
        fresh()
        hear("Fremd", "2:100:50:5:7.6:o;1:999:::4:o")
        local xp, gold = B.Reward(2, 10)
        eq(xp, 100); eq(gold, 50)
        local it, ch = B.Items(2)
        eq(it[1], 5); eq(#ch, 2); eq(ch[1], 6)
        eq(B.Reward(1, 1), 50, "bekannte Erfahrung bleibt")
        eq(B.Items(1)[1], 9, "bekannte Gegenstände bleiben")
        hear("Fremd", "3:10::::o", "R"); eq(S.Get(3), nil, "andere Spielversion")
        hear(ns.Me(), "3:10::::o"); eq(S.Get(3), nil, "eigene Nachricht")
    end)

    test("Questbelohnungen teilen: Unsinn wird verworfen", function()
        fresh()
        for _, t in ipairs({ "99:10::::o", "2:99999999::::o", "2:0::::o", "2::99999999:::o", "2:::1.2.3.4.5.6.7.8.9::o", "2:::5.5::o", "2:::0::o", "2:abc::::o", "2:10::::x", "quatsch", "" }) do
            hear("Fremd", t)
            eq(S.Get(2), nil, t); eq(S.Get(99), nil, t)
        end
        ns.OnQuestSharePublic("QRS:" .. ns.CLIENT_TAG .. SEP .. "2:10::::o|cffff0000", "Fremd"); eq(S.Get(2), nil, "Farbcodes")
        ns.OnQuestSharePublic("QRS:" .. ns.CLIENT_TAG .. SEP .. "2:10::::o", "Böse|r"); eq(S.Get(2), nil, "ungültiger Name")
        -- Dauerfeuer: nach 30 Nachrichten ist Schluss
        for _ = 1, 30 do hear("Spam", "quatsch") end
        hear("Spam", "2:10::::o"); eq(S.Get(2), nil)
        -- Gegenstand, den das Spiel nicht kennt
        local old = C_Item
        C_Item = W.Item({ GetItemInfoInstant = function(id) return id ~= 777 and id or nil end })
        hear("Fremd", "2:::777::o"); eq(S.Get(2), nil)
        C_Item = old
    end)

    test("Questbelohnungen teilen: die Mehrheit gilt, selbst Gesehenes immer", function()
        fresh()
        hear("Falsch", "2:9000::::o")
        eq(B.Reward(2, 10), 9000, "erste Angabe sofort sichtbar")
        hear("Falsch", "2:9000::::o"); hear("Falsch", "2:9000::::o")
        hear("Anna", "2:100::::o"); hear("Bert", "2:100::::o")
        eq(B.Reward(2, 10), 100, "zwei Spieler schlagen einen, auch wenn er wiederholt")
        for i = 1, 5 do hear("Weiter" .. i, "2:9000::::") end
        eq(B.Reward(2, 10), 100, "Weitergegebenes zählt nicht als Stimme")
        B.LearnReward(2, { xp = 80 }); eq(B.Reward(2, 10), 100, "geminderte eigene Erfahrung zählt nicht")
        B.LearnReward(2, { xp = 120, full = true }); eq(B.Reward(2, 10), 120, "selbst gesehen")
    end)

    test("Questbelohnungen teilen: senden nur nach dem Ja", function()
        fresh()
        B.LearnReward(2, { xp = 100, money = 5, it = { 8, 5 }, full = true })
        eq(S.Send(), false, "noch nicht gefragt"); eq(#W.sent, 0)
        GuildPrideDB.questShare = false
        eq(S.Send(), false, "nein"); eq(#W.sent, 0)
        GuildPrideDB.questShare = true
        eq(S.Send(), true); eq(#W.sent, 1); eq(W.sent[1].target, "@PUBLIC")
        eq(W.sent[1].msg, "QRS:" .. ns.CLIENT_TAG .. SEP .. "2:100:5:5.8::o")
        eq(S.Send(), false, "nicht gleich noch einmal")
        W.Advance(1900); eq(S.Send(), true, "nach einer halben Stunde wieder")
        -- hat es gerade jemand anders geschickt, bleibt es still
        W.Advance(1900); hear("Anna", "2:100:5:5.8::o"); eq(S.Send(), false)
        -- geminderte Erfahrung geht nicht hinaus
        W.sent = {}
        B.LearnReward(3, { xp = 30, money = 7 }); eq(S.Send(), true)
        eq(W.sent[1].msg, "QRS:" .. ns.CLIENT_TAG .. SEP .. "3::7:::o")
        -- Gehörtes wird ohne „o“ weitergegeben
        fresh(); GuildPrideDB.questShare = true
        hear("Anna", "2:100::::o"); W.Advance(1900); S.Send()
        eq(W.sent[1].msg, "QRS:" .. ns.CLIENT_TAG .. SEP .. "2:100::::")
    end)

    test("Questbelohnungen teilen: jede Nachricht bleibt unter 255 Byte", function()
        fresh()
        GuildPrideDB.questShare = true
        for id = 100, 180 do
            ns.QuestData.q[id] = { "x", 10, 1 }
            B.LearnReward(id, { xp = 12345, money = 98765, it = { 123451, 123452 }, ch = { 123453, 123454, 123455, 123456 }, full = true })
        end
        local n = 0
        while S.Send() do n = n + 1; if n > 100 then break end end
        eq(n > 1 and n <= 81, true, "Nachrichten: " .. n)
        for _, m in ipairs(W.sent) do eq(#m.msg <= 255, true); eq(m.target, "@PUBLIC") end
        -- alles kommt beim Empfänger an
        local msgs = {}
        for i, m in ipairs(W.sent) do msgs[i] = m.msg end
        local data = ns.QuestData
        fresh(); ns.QuestData = data
        local got = 0
        for i, m in ipairs(msgs) do ns.OnQuestSharePublic(m, "Sender" .. i) end
        for id = 100, 180 do local r = S.Get(id); if r and r.xp == 12345 and #r.ch == 4 then got = got + 1 end end
        eq(got, 81)
    end)

    test("Questbelohnungen teilen: gefragt wird einmal, und erst wenn es etwas gibt", function()
        fresh()
        local old, shown, oldTier = StaticPopup_Show, 0, ns.TierAllows
        StaticPopup_Show = function(name) if name == "GUILDPRIDE_QUEST_SHARE" then shown = shown + 1 end end
        ns.TierAllows = function() return true end
        eq(S.Ask(), false, "nichts zu teilen")
        B.LearnReward(2, { xp = 100, full = true })
        eq(S.Ask(), true); eq(S.Ask(), false); eq(shown, 1)
        StaticPopupDialogs.GUILDPRIDE_QUEST_SHARE.OnCancel(nil, nil, "timeout"); eq(GuildPrideDB.questShare, nil, "Escape ist kein Nein")
        StaticPopupDialogs.GUILDPRIDE_QUEST_SHARE.OnCancel(nil, nil, "clicked"); eq(GuildPrideDB.questShare, false)
        StaticPopup_Show, ns.TierAllows = old, oldTier
    end)

    GuildPrideDB.questShared, GuildPrideDB.questRewards, GuildPrideDB.questShare = nil, nil, nil
    ns.PublicDataOn, ns.PublicChannelId = oldOn, oldId
    ns.QuestData = real
    W.sent = {}
end
