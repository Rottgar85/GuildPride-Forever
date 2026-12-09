-- Tests für das Questbuch (Quests/GuildPrideQuestBook.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideQuestData.lua")
    W.Load("GuildPrideQuestBook.lua")
    local B = ns.QuestBook
    local real = ns.QuestData

    test("Questbuch: echte Daten sind vollständig und jede Quest hat Name und Stufe", function()
        eq(#real.zones >= 15, true, "Gebiete: " .. #real.zones)
        local bad, chains = {}, 0
        for _, z in ipairs(real.zones) do
            if type(z[1]) ~= "string" then bad[#bad + 1] = "Gebiet" end
            for _, c in ipairs(z[3]) do
                chains = chains + 1
                if type(c[1]) ~= "number" or type(c[2]) ~= "number" or #c[4] == 0 then bad[#bad + 1] = "Kette " .. tostring(c[1]) end
                for _, id in ipairs(c[4]) do
                    local q = real.q[id]
                    if not q then bad[#bad + 1] = "Quest " .. id
                    elseif type(q[1]) ~= "string" or type(q[2]) ~= "number" or type(q[3]) ~= "number" then bad[#bad + 1] = "Daten " .. id end
                end
            end
        end
        eq(#bad, 0, table.concat(bad, ", "))
        eq(chains >= 250, true, "Ketten: " .. chains)
    end)

    test("Questbuch: echte Daten haben Start-NPC mit Koordinaten, Erfahrung und Ruf", function()
        local withStart, withXp, bad = 0, 0, {}
        for id, q in pairs(real.q) do
            if q.s then
                if type(q.s[1]) ~= "string" then bad[#bad + 1] = "Start " .. id end
                if q.s[2] and q.s[2] > 0 then
                    withStart = withStart + 1
                    if type(q.s[3]) ~= "number" or q.s[3] < 0 or q.s[3] > 100 or q.s[4] < 0 or q.s[4] > 100 then bad[#bad + 1] = "Ort " .. id end
                end
            end
            if q.xp then
                withXp = withXp + 1
                if type(real.xpPool[q.xp]) ~= "string" then bad[#bad + 1] = "XP " .. id end
            end
            if q.g and type(real.goldPool[q.g]) ~= "string" then bad[#bad + 1] = "Gold " .. id end
            if q.rep and #q.rep % 2 ~= 0 then bad[#bad + 1] = "Ruf " .. id end
        end
        eq(#bad, 0, table.concat(bad, ", "))
        eq(withStart >= 800, true, "Quests mit Karte: " .. withStart)
        eq(withXp >= 850, true, "Quests mit Erfahrung: " .. withXp)
        -- Wowhead-Auszug: Belohnungsgegenstände vorhanden, keine Quest mit Stufe 0 unter den Gebieten mit Auszug
        local withItems = 0
        for _, q in pairs(real.q) do if q.it or q.ch then withItems = withItems + 1 end end
        eq(withItems >= 100, true, "Quests mit Gegenständen: " .. withItems)
        eq(real.q[6].ch[1], 6076)   -- „Kopfgeld auf Garrick Schleichfuß“: Wahl aus drei Gegenständen
        -- neue Forever-Quests (Nummer ab 80000) tragen das Forever-Zeichen, alte nicht
        local fvN = 0
        for id, q in pairs(real.q) do if q.fv then fvN = fvN + 1; eq(id >= 80000, true, "fv nur ab 80000: " .. id) end end
        eq(fvN >= 1000, true, "Forever-Quests: " .. fvN)
        eq(real.q[6].fv, nil)
        eq(real.q[81730].fv, 1)   -- Duskwood-Auftrag aus Polestar_QuestDB
        eq(#real.zones >= 40, true, "Gebiete: " .. #real.zones)
        eq(real.q[91723][2], 8)     -- Stufe aus Wowhead ergänzt (BtWQuests hatte 0)
        -- Gebiet eines Start-NPCs liegt auf der Karte seines Gebiets (hier: „Der Vormarsch der Defias“ in Westfall)
        local b = real.q[783]
        eq(b.s[1], "Deputy Willem"); eq(b.s[2], 1429)
    end)

    local me = { faction = "A", race = "Human", class = "WARRIOR", level = 10 }
    ns.QuestData = {
        xpPool = { "5,10,20" },
        goldPool = { "1,5,6,7,8" },
        zones = {
            { "Testtal", nil, {
                { 1, 1, "A", { 1, 2, 3 } },
                { 4, 5, "H", { 4, 5 } },
                { 6, 20, false, { 6, 7, 8 } },
            } },
            { "Leer", nil, { { 9, 1, "H", { 9 } } } },
        },
        q = {
            [1] = { "Eins", 1, 1, s = { "Hans", 1436, 56.2, 47.5, 99 }, xp = 1, g = 1, rep = { 72, 25, 47, -5 }, it = { 6948 }, ch = { 1, 2 } }, [2] = { "Zwei", 2, 1 }, [3] = { "Drei", 3, 1 },
            [4] = { "Horde", 6, 5 }, [5] = { "Horde2", 7, 5 },
            [6] = { "Hoch", 20, 18 }, [7] = { "Klasse", 20, 18, "cMAGE" }, [8] = { "Krieger", 20, 18, "rHuman+cWARRIOR" },
            [9] = { "Nur Horde", 1, 1 },
        },
    }

    test("Questbuch: Einschränkungen nach Fraktion, Volk und Klasse", function()
        eq(B.Allowed(nil, me), true)
        eq(B.Allowed(false, me), true)
        eq(B.Allowed("A", me), true)
        eq(B.Allowed("H", me), false)
        eq(B.Allowed("rHuman", me), true)
        eq(B.Allowed("rOrc", me), false)
        eq(B.Allowed("rHuman+cWARRIOR", me), true)
        eq(B.Allowed("rHuman+cMAGE", me), false)
    end)

    test("Questbuch: Gebiete und Ketten nur für mich, Quests nach Klasse gefiltert", function()
        local zones = B.Zones(me)
        eq(#zones, 1)
        eq(zones[1].file, "Testtal")
        eq(#zones[1].chains, 2)   -- die Hordenkette fehlt
        local hoch = zones[1].chains[2]
        eq(table.concat(hoch.ids, ","), "6,8")   -- der Magier-Teil fehlt
        eq(zones[1].chains[1].lvl, 1)
    end)

    local oldLog, flagged = C_QuestLog, {}
    C_QuestLog = { IsQuestFlaggedCompleted = function(id) return flagged[id] == true end }
    local function fresh()
        GuildPrideDB.questBook = nil
        GuildPrideDB.questBookView = nil
        B.Invalidate()
        flagged = {}
    end

    test("Questbuch: abhaken von Hand, Spiel-Stand zählt mit, Zähler stimmen", function()
        fresh()
        local zones = B.Zones(me)
        local c = zones[1].chains[1]
        eq(B.Done(1), false)
        B.Toggle(1)
        eq(B.Done(1), true)
        flagged = { [2] = true }
        B.Invalidate()
        eq(B.Done(2), true)
        B.Toggle(2)            -- was das Spiel weiß, bleibt abgehakt
        eq(B.Done(2), true)
        local done, total = B.Count({ c })
        eq(done, 2); eq(total, 3)
        eq(B.ChainDone(c), false)
        B.ToggleChain(c)       -- alles Offene abhaken
        eq(B.ChainDone(c), true)
        B.ToggleChain(c)       -- alles Abgehakte von Hand zurücknehmen; Spiel-Stand bleibt
        eq(B.Done(1), false); eq(B.Done(2), true)
        fresh()
    end)

    test("Questbuch: Zeilen im Gebiet, Ausblenden und Einklappen", function()
        fresh()
        local rows = B.Rows("Testtal", {}, me, {})
        eq(#rows, 2 + 3 + 2)   -- 2 Ketten, 5 Quests
        eq(rows[1].t, "chain"); eq(rows[2].t, "quest"); eq(rows[2].id, 1)
        local c = rows[1].c
        eq(#B.Rows("Testtal", {}, me, { [c.key] = true }), 2 + 2)   -- erste Kette eingeklappt: 3 Quests weniger
        for _, id in ipairs(c.ids) do B.SetDone(id, true) end
        eq(#B.Rows("Testtal", { hideDone = true }, me, {}), 1 + 2)  -- fertige Kette weg
        eq(#B.Rows("Testtal", { level = true }, me, {}), 1 + 3)     -- Stufe-20-Kette zu hoch für Stufe 10
        fresh()
    end)

    test("Questbuch: eigene Liste mit ganzen Ketten und einzelnen Quests", function()
        fresh()
        eq(#B.Rows("todo", {}, me, {}), 0)
        local c = B.Zones(me)[1].chains[1]
        B.TogglePin("chain", c.key)
        eq(B.Pinned("chain", c.key), true)
        B.TogglePin("quest", 6)
        B.TogglePin("quest", 1)    -- steckt schon in der gemerkten Kette: nicht doppelt
        local rows = B.Rows("todo", {}, me, {})
        local kinds = {}
        for _, r in ipairs(rows) do kinds[#kinds + 1] = r.t end
        eq(table.concat(kinds, ","), "chain,quest,quest,quest,head,quest")
        eq(rows[#rows].id, 6)
        B.TogglePin("quest", 6)
        eq(B.Pinned("quest", 6), false)
        local list, n = B.Summary(me)
        eq(n, 2)   -- Kette und Quest 1
        eq(list[1].total, 5)
        fresh()
    end)

    test("Questbuch: Questgeber auf der Karte (echte Daten)", function()
        local oldLog, oldData = C_QuestLog, ns.QuestData
        ns.QuestData = real
        C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end }
        local me = { faction = "A", race = "Human", class = "WARRIOR", level = 27 }
        local list = B.MapGivers(1431, me)
        eq(#list > 5, true, "Geber: " .. #list)
        local found
        for _, g in ipairs(list) do
            eq(g.x >= 0 and g.x <= 1 and g.y >= 0 and g.y <= 1, true)
            if g.name == "Field Captain Palandar" then found = g end
        end
        eq(found ~= nil, true)
        eq(#found.quests >= 1, true)
        eq(B.Available(81730, me), true)
        -- zu niedrige Stufe: nichts
        eq(B.Available(81730, { faction = "A", race = "Human", class = "WARRIOR", level = 5 }), false)
        eq(#B.MapGivers(999999, me), 0)
        eq(B.MapPinsOn(), true)
        C_QuestLog = oldLog
        ns.QuestData = oldData
    end)

    test("Questbuch: Belohnung je Stufe und Startpunkt", function()
        local xp, gold, reps = B.Reward(1, 5)
        eq(xp, 10); eq(gold, 8)           -- Stufe 5: erster Wert (Reihe beginnt bei Stufe 5)
        xp, gold = B.Reward(1, 6)
        eq(xp, 20); eq(gold, 8)
        xp, gold = B.Reward(1, 2)
        eq(xp, 10); eq(gold, 6)           -- unter dem Anfang der Erfahrungsreihe: erster Wert
        xp, gold = B.Reward(1, 40)
        eq(xp, 0); eq(gold, 8)            -- über der Reihe: keine Erfahrung mehr, Gold bleibt beim letzten Wert
        eq(#reps, 2); eq(reps[2][1], 47); eq(reps[2][2], -5)
        eq(select(1, B.Reward(2, 5)), 0)  -- Quest ohne Belohnungsdaten
        local fixed, choice = B.Items(1)
        eq(#fixed, 1); eq(fixed[1], 6948); eq(#choice, 2)
        eq(#B.Items(2), 0)
        eq(type((B.ItemText(6948))), "string")   -- ohne Itemdaten: Platzhalter statt Fehler
        local s = B.Start(1)
        eq(s.name, "Hans"); eq(s.map, 1436); eq(s.x, 56.2); eq(s.object, false); eq(s.id, 99)
        ns.QuestNames = { q = { [1] = "Eins auf Deutsch" }, n = { [99] = "Hans der Deutsche" } }
        eq(B.Name(1), "Eins auf Deutsch"); eq(B.Start(1).name, "Hans der Deutsche")
        eq(B.Name(2), "Zwei")   -- ohne Übersetzung: englischer Name
        ns.QuestNames = nil
        eq(B.Start(2), nil)
        local waypoint
        ns.CraftNPC = { Waypoint = function(map, x, y) waypoint = { map, x, y } end, OpenMap = function() end }
        eq(B.ShowStart(1), true)
        eq(waypoint[1], 1436); eq(math.abs(waypoint[2] - 0.562) < 1e-6, true)
        eq(B.ShowStart(2), false)         -- kein Startpunkt bekannt: nur Hinweis im Chat
    end)

    test("Questbuch: Übersicht je Charakter wird gemerkt", function()
        fresh()
        B.SetDone(1, true); B.SetDone(2, true)
        B.Save(me)
        local chars = B.Characters()
        eq(#chars, 1); eq(chars[1].key, ns.Me())
        local rows, done, total = B.OverviewRows(ns.Me())
        eq(#rows, 1); eq(rows[1].t, "zone"); eq(rows[1].file, "Testtal")
        eq(done, 2); eq(total, 5)
        local oldMe = ns.Me
        ns.Me = function() return "Zweiter-Realm" end
        B.Save(me)
        ns.Me = oldMe
        eq(#B.Characters(), 2)
        eq(B.Characters()[1].key, ns.Me())   -- der eigene steht vorn
        eq(#B.OverviewRows("Unbekannt"), 0)
        GuildPrideDB.questBookSum = nil
        fresh()
    end)

    test("Questbuch: Daten je Charakter, nicht gemischt", function()
        fresh()
        B.SetDone(1, true)
        local oldMe = ns.Me
        ns.Me = function() return "Anderer-Realm" end
        eq(B.Done(1), false)
        ns.Me = oldMe
        eq(B.Done(1), true)
        fresh()
    end)

    C_QuestLog = oldLog
    ns.QuestData = real
end
