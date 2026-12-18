-- Tests: gemeinsamer Unterbau (Core/GuildPrideModules.lua)
-- und Talentpunkte je Charakter – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Store then W.Load("GuildPrideModules.lua") end

    test("Unterbau: versionierte Tabelle legt an, migriert einmal je Sitzung und lässt neuere Daten in Ruhe", function()
        GuildPrideDB.testStore = nil
        ns.StoreRecheck("testStore")
        local runs = 0
        local function mig(t) runs = runs + 1; t.list = type(t.list) == "table" and t.list or {} end
        local t = ns.Store("testStore", 2, mig)
        eq(t.v, 2); eq(type(t.list), "table"); eq(runs, 1)
        ns.Store("testStore", 2, mig); eq(runs, 1, "nur einmal je Sitzung")
        ns.StoreRecheck("testStore")
        t.list[1] = "x"
        ns.Store("testStore", 2, mig); eq(runs, 2); eq(#t.list, 1, "Migration doppelt nichts")
        GuildPrideDB.testStore = { v = 9, keep = true }
        ns.StoreRecheck("testStore")
        eq(ns.Store("testStore", 2, mig).v, 9, "neuere Version bleibt")
        eq(runs, 2)
        GuildPrideDB.testStore = "kaputt"
        ns.StoreRecheck("testStore")
        eq(type(ns.Store("testStore", 2, mig)), "table", "ungültige Daten ersetzt")
        GuildPrideDB.testStore = nil
        local oldDB = GuildPrideDB
        GuildPrideDB = nil
        eq(ns.Store("testStore", 2, mig).v, 2, "ohne SavedVariables: Wegwerf-Tabelle")
        GuildPrideDB = oldDB
    end)

    test("Unterbau: Zahl in Grenzen", function()
        eq(ns.Bounded("5", 1, 10), 5); eq(ns.Bounded(11, 1, 10), nil); eq(ns.Bounded("x"), nil); eq(ns.Bounded(0 / 0), nil)
    end)

    test("Twinks: Talentpunkte gemerkt, nicht lesbar lässt den alten Stand stehen", function()
        local oldTrees, oldInfo = ns.TalentTrees, GuildPrideDB.twinkInfo
        local ok, err = pcall(function()
            GuildPrideDB.twinkInfo = {}
            ns.TalentTrees = function() return { { points = 31 }, { points = 20 }, { points = 0 } }, "traits" end
            ns.Twinks.Save()
            eq(table.concat(GuildPrideDB.twinkInfo[ns.Me()].tal, "/"), "31/20/0")
            ns.TalentTrees = function() return nil end
            ns.Twinks.Save()
            eq(table.concat(GuildPrideDB.twinkInfo[ns.Me()].tal, "/"), "31/20/0")
        end)
        ns.TalentTrees, GuildPrideDB.twinkInfo = oldTrees, oldInfo
        if not ok then error(err, 0) end
    end)

    test("Twinks: Gold überlebt das Ausloggen (Forever meldet dort 0)", function()
        local oldMoney, oldInfo, oldSeen = GetMoney, GuildPrideDB.twinkInfo, ns.Twinks.moneySeen
        local ok, err = pcall(function()
            GuildPrideDB.twinkInfo = {}
            ns.Twinks.moneySeen = nil
            GetMoney = function() return 83721 end
            ns.Twinks.Save()
            eq(GuildPrideDB.twinkInfo[ns.Me()].money, 83721)
            GetMoney = function() return 0 end
            ns.Twinks.Save(true)
            eq(GuildPrideDB.twinkInfo[ns.Me()].money, 83721, "beim Ausloggen nicht überschreiben")
            ns.Twinks.Save()
            eq(GuildPrideDB.twinkInfo[ns.Me()].money, 83721, "0 ohne Geldänderung ist unsicher")
            ns.Twinks.moneySeen = true
            ns.Twinks.Save()
            eq(GuildPrideDB.twinkInfo[ns.Me()].money, 0, "nach echter Geldänderung gilt auch 0")
        end)
        GetMoney, GuildPrideDB.twinkInfo, ns.Twinks.moneySeen = oldMoney, oldInfo, oldSeen
        if not ok then error(err, 0) end
    end)
end
