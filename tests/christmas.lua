-- Tests: Weihnachtsgeschenke am 24. Dezember (UI/GuildPrideChristmas.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideChristmas.lua")
    local C = ns.Christmas

    test("Weihnachten: nur am 24. Dezember (Ortszeit)", function()
        eq(C.IsEve({ year = 2026, month = 12, day = 24 }), true)
        eq(C.IsEve({ year = 2026, month = 12, day = 23 }), false)
        eq(C.IsEve({ year = 2026, month = 11, day = 24 }), false)
        eq(C.IsEve({ year = 2027, month = 12, day = 25 }), false)
    end)

    test("Weihnachten: Gruß einmal im Jahr, nur wenn der Schalter an ist", function()
        local oldDB, oldPrint, printed = GuildPrideDB, ns.Print, {}
        ns.Print = function(text) printed[#printed + 1] = text end
        GuildPrideDB = { christmasGreet = true }
        local ok, err = pcall(function()
            eq(C.Greet({ year = 2026, month = 12, day = 24 }), true, "am 24. Dezember gegrüßt")
            eq(C.Greet({ year = 2026, month = 12, day = 24 }), false, "nicht zweimal im selben Jahr")
            eq(#printed, 1)
            eq(C.Greet({ year = 2027, month = 12, day = 24 }), true, "nächstes Jahr wieder")
            GuildPrideDB.christmasGreet = false
            eq(C.Greet({ year = 2028, month = 12, day = 24 }), false, "Schalter aus")
            GuildPrideDB.christmasGreet = true
            eq(C.Greet({ year = 2028, month = 12, day = 23 }), false, "anderer Tag")
        end)
        ns.Print, GuildPrideDB = oldPrint, oldDB
        if not ok then error(err, 0) end
    end)

    test("Weihnachten: Gruß im Neuigkeiten-Fenster nur am 24. Dezember und abschaltbar", function()
        local oldDB = GuildPrideDB
        GuildPrideDB = { christmasNews = true }
        local n = C.News({ year = 2026, month = 12, day = 24 })
        eq(n ~= nil, true, "am 24. Dezember vorhanden")
        eq(type(n.de) == "table" and #n.de >= 1, true, "deutscher Text")
        eq(C.News({ year = 2026, month = 12, day = 23 }), nil, "am Tag davor nicht")
        GuildPrideDB.christmasNews = false
        eq(C.News({ year = 2026, month = 12, day = 24 }), nil, "Schalter aus")
        GuildPrideDB = oldDB
    end)
end
