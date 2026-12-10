-- Tests: Dungeon-Check beim Betreten (Comfort/GuildPrideSupplies.lua, Haltbarkeit/Tränke aus Raid/GuildPrideReady.lua)
return function(test, eq, W, ns)
    if not ns.Supplies then W.Load("GuildPrideSupplies.lua") end
    if not ns.Ready then W.Load("GuildPrideReady.lua") end
    local S, R, L = ns.Supplies, ns.Ready, ns.L
    local function has(list, text)
        for _, t in ipairs(list) do if t == text then return true end end
        return false
    end

    test("Dungeon-Check: was fehlt, kurz und nur mit bekannten Werten", function()
        eq(#S.DungeonProblems({}), 0, "nichts bekannt: nichts melden")
        eq(#S.DungeonProblems(nil), 0)
        eq(#S.DungeonProblems({ broken = 0, low = 80, free = 12, pots = 3, food = 10, level = 30, needs = {} }), 0, "alles dabei")
        local p = S.DungeonProblems({ broken = 2, low = 0, free = 2, pots = 0, food = 0, level = 30, needs = { "Munition 50/200" } })
        eq(#p, 5)
        eq(p[1], (L["%d Teile kaputt – reparieren!"]):format(2), "kaputt statt Prozent")
        eq(has(p, (L["Taschen fast voll (%d frei)"]):format(2)), true)
        eq(has(p, L["keine Tränke dabei"]), true); eq(has(p, L["kein Essen/Trinken dabei"]), true)
        eq(p[5], "Munition 50/200", "Reagenzien aus den Vorrat-Regeln")
        p = S.DungeonProblems({ broken = 0, low = 20, food = 3, pots = 0, level = 10 })
        eq(p[1], (L["Ausrüstung stark beschädigt (%d %%) – reparieren!"]):format(20))
        eq(has(p, L["keine Tränke dabei"]), false, "niedrige Stufe: keine Tränke-Mahnung")
        eq(has(p, (L["nur %d Essen/Trinken dabei"]):format(3)), true)
        eq(#S.DungeonProblems({ low = S.DUR_LOW, free = S.BAG_LOW + 1, food = S.FOOD_MIN }), 0, "Grenzwerte noch in Ordnung")
    end)

    test("Dungeon-Check: einmal je Instanz, nach 30 Minuten wieder", function()
        local last = {}
        eq(S.DungeonDue(nil, last, 100), false, "draußen nie")
        eq(S.DungeonDue(36, last, 100), true)
        last[36] = 100
        eq(S.DungeonDue(36, last, 100 + 60), false); eq(S.DungeonDue(48, last, 160), true, "andere Instanz")
        eq(S.DungeonDue(36, last, 100 + S.REWARN), true)
    end)

    test("Raid-Bereitschaft: Haltbarkeit mit schlechtestem Teil", function()
        local old = GetInventoryItemDurability
        local dur = { [1] = { 50, 100 }, [5] = { 10, 100 }, [7] = { 0, 60 } }
        GetInventoryItemDurability = function(slot) local d = dur[slot]; if d then return d[1], d[2] end end
        local avg, broken, low = R.Durability()
        GetInventoryItemDurability = old
        eq(avg, math.floor(60 / 260 * 100 + 0.5)); eq(broken, 1); eq(low, 0)
    end)

    test("Dungeon-Check: Zustand aus Taschen und Ausrüstung, Meldung beim Betreten nur einmal", function()
        local old = { C_Container, C_Item, IsInInstance, GetInstanceInfo, UnitLevel, ns.Print, R.Durability, R.BagPots, GuildPrideDB.dungeonCheck }
        NUM_BAG_SLOTS = 4
        local bags = { [0] = { { itemID = 1, stackCount = 2 }, { itemID = 2, stackCount = 1 } } }   -- 1 = Essen, 2 = Trank
        C_Container = { GetContainerNumSlots = function(b) return bags[b] and #bags[b] or 0 end,
            GetContainerItemInfo = function(b, s) return bags[b] and bags[b][s] end,
            GetContainerNumFreeSlots = function(b) return b == 0 and 1 or 0, 0 end }
        C_Item = W.Item({ GetItemInfoInstant = function(id) return id, "", "", "", 0, 0, id == 1 and 5 or 1 end })
        UnitLevel = function() return 30 end
        R.Durability = function() return 70, 0, 15 end
        R.BagPots = function() return 0, 0 end
        local said = {}
        ns.Print = function(t) said[#said + 1] = t end
        local ok, err = pcall(function()
            local st = S.DungeonState()
            eq(st.food, 2); eq(st.free, 1); eq(st.pots, 0); eq(st.low, 15); eq(st.broken, 0); eq(st.level, 30)
            -- draußen: nichts
            IsInInstance = function() return false, "none" end
            S.DungeonCheck(); eq(#said, 0)
            -- im Dungeon: einmal
            IsInInstance = function() return true, "party" end
            GetInstanceInfo = function() return "Todesminen", "party", 1, "", 5, 0, false, 36 end
            S.DungeonCheck(); eq(#said, 1)
            eq(said[1]:find(L["Dungeon-Check: "], 1, true) ~= nil, true)
            eq(said[1]:find(L["keine Tränke dabei"], 1, true) ~= nil, true)
            eq(said[1]:find((L["nur %d Essen/Trinken dabei"]):format(2), 1, true) ~= nil, true)
            S.DungeonCheck(); eq(#said, 1, "nicht noch einmal")
            W.Advance(S.REWARN + 1)
            S.DungeonCheck(); eq(#said, 2, "nach 30 Min. wieder")
            -- abgeschaltet: still, von Hand geht es trotzdem
            W.Advance(S.REWARN + 1)
            GuildPrideDB.dungeonCheck = false
            S.DungeonCheck(); eq(#said, 2)
            eq(ns.RunCommand("vorrat"), true); eq(#said, 3, "/gp vorrat prüft von Hand")
            -- alles da: von Hand „alles dabei“
            R.BagPots = function() return 5, 0 end
            R.Durability = function() return 100, 0, 100 end
            bags[0][1].stackCount = 20
            C_Container.GetContainerNumFreeSlots = function() return 10, 0 end
            S.DungeonCheck(true); eq(said[#said], L["Dungeon-Check: alles dabei."])
        end)
        C_Container, C_Item, IsInInstance, GetInstanceInfo, UnitLevel, ns.Print, R.Durability, R.BagPots, GuildPrideDB.dungeonCheck = unpack(old, 1, 9)
        NUM_BAG_SLOTS = nil
        if not ok then error(err, 0) end
    end)
end
