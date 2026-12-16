-- Tests: Verbesserungen an Werkzeugen (Bereitschaft, gebündelte Antworten, Aufräumen, Takt, Befehle)
local SEP = "\031"

return function(test, eq, W, ns)
    local oldRoster, oldGuildInfo = W.roster, C_GuildInfo
    W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 } }
    C_GuildInfo = { GuildRoster = function() end, GuildControlGetRankFlags = function(rankOrder) return { [9] = rankOrder <= 2 } end }
    W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end

    test("Bereitschaft: Item-Art schlägt Namen, Mindestmenge einstellbar", function()
        local R = ns.Ready
        eq(R.KindOf("Komischer Name", 0, 1), "pot"); eq(R.KindOf("Komischer Name", 0, 2), "elix"); eq(R.KindOf("Komischer Name", 0, 3), "elix")
        eq(R.KindOf("Großer Heiltrank", 0, 0), "pot", "Unterart unbekannt: Name"); eq(R.KindOf("Großer Heiltrank", 9, 0), nil, "Rezept (Klasse 9)")
        local s = { dur = 100, broken = 0, food = true, pots = 4, elix = 0, foods = 0 }
        GuildPrideDB.readyMinPots = nil; eq(#R.Problems(s), 0)
        GuildPrideDB.readyMinPots = 5; eq(#R.Problems(s), 1)
        GuildPrideDB.readyMinPots = nil
    end)

    test("Antworten gebündelt: viele Anfragen, eine Antwort je Minute, keine geht verloren", function()
        local old, waiting = C_Timer.After, {}
        C_Timer.After = function(sec, fn) waiting[#waiting + 1] = { sec, fn } end
        local n = 0
        local ok, err = pcall(function()
            for _ = 1, 5 do ns.AnswerSoon("T1", function() n = n + 1 end) end
            eq(#waiting, 1); eq(waiting[1][1] <= 10, true, "erste Antwort bald")
            waiting[1][2](); eq(n, 1)
            W.Advance(5); ns.AnswerSoon("T1", function() n = n + 1 end)
            eq(#waiting, 2); eq(waiting[2][1] >= 50, true, "nächste erst nach der Minute: " .. waiting[2][1])
            waiting[2][2](); eq(n, 2, "aber sie kommt")
            ns.AnswerSoon("T2", function() end); eq(waiting[3][1] <= 10, true, "andere Art unabhängig")
        end)
        C_Timer.After = old
        if not ok then error(err, 0) end
    end)

    test("Aufräumen: gelöschte Einträge nach 60 Tagen weg, lebende bleiben", function()
        local db = { a = { deleted = true, ver = W.server - 61 * 86400 }, b = { deleted = true, ver = W.server - 10 * 86400 }, c = { ver = 5 } }
        eq(ns.PruneDeleted(db), 1); eq(db.a, nil); eq(db.b ~= nil, true); eq(db.c ~= nil, true)
    end)

    test("Gemeinsamer Takt: jede Aufgabe in ihrem Abstand, ein Fehler stört die anderen nicht", function()
        local n, oldEH, caught = 0, geterrorhandler, 0
        geterrorhandler = function() return function() caught = caught + 1 end end
        local on = true
        ns.Every(1, function() if on then error("kaputt") end end)
        ns.Every(3, function() if on then n = n + 1 end end)
        for _ = 1, 9 do ns.Beat() end
        on = false
        geterrorhandler = oldEH
        eq(n, 3); eq(caught, 9)
    end)

    test("Befehle: gemeinsame Liste, Groß/klein egal, Rest wird übergeben, Unbekanntes geht weiter", function()
        local got
        ns.Command({ "probe", "try" }, function(rest) got = rest end)
        eq(ns.RunCommand("Probe Hallo Welt"), true); eq(got, "Hallo Welt")
        eq(ns.RunCommand("try"), true); eq(got, ""); eq(ns.RunCommand("unbekanntxyz"), false); eq(ns.RunCommand(""), false); eq(ns.RunCommand(nil), false)
    end)

    W.roster, C_GuildInfo = oldRoster, oldGuildInfo
    W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
end
