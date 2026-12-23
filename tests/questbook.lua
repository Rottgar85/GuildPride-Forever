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
        eq(real.q[81730], nil, "Reste der Saison der Entdeckungen gibt es in Forever nicht")
        eq(real.q[84147], nil)
        -- nichts Namenloses, keine Platzhalter, nur Quests aus der Liste der verfügbaren
        local available = dofile(".github/quest-available.lua")
        for id, q in pairs(real.q) do
            eq(q[1] ~= "?" and q[1] ~= "REUSEME" and not q[1]:find("UNUSED", 1, true), true, "Name: " .. id)
            eq(available[id] ~= nil, true, "in Forever verfügbar: " .. id .. " " .. q[1])
            for part in (q[4] or ""):gmatch("[^+]+") do
                if part:sub(1, 1) == "c" then eq(part:sub(2), available[id] ~= "" and available[id] or part:sub(2), "Klasse: " .. id) end
            end
            if available[id] ~= "" then eq((q[4] or ""):find("c" .. available[id], 1, true) ~= nil, true, "Klasse fehlt: " .. id) end
        end
        eq(#real.zones >= 40, true, "Gebiete: " .. #real.zones)
        eq(real.q[91723][2], 8)     -- Stufe aus Wowhead ergänzt (BtWQuests hatte 0)
        -- Gebiet eines Start-NPCs liegt auf der Karte seines Gebiets (hier: „Der Vormarsch der Defias“ in Westfall)
        local b = real.q[783]
        eq(b.s[1], "Deputy Willem"); eq(b.s[2], 1429)
    end)

    test("Questbuch: auch klassische Quests in den Gebieten ohne BtWQuests-Datei", function()
        for _, map in ipairs({ 1434, 1446, 1440, 1423, 1444, 1417 }) do
            local old, seen = 0, {}
            for _, z in ipairs(real.zones) do
                if z[2] == map then
                    for _, c in ipairs(z[3]) do
                        for _, id in ipairs(c[4]) do
                            if id < 80000 then old = old + 1 end
                            eq(seen[id], nil, "doppelt: " .. id); seen[id] = true
                        end
                    end
                end
            end
            eq(old >= 30, true, "klassische Quests auf Karte " .. map .. ": " .. old)
        end
        for id, q in pairs(real.q) do   -- Vorquests sind Nummern, nie die Quest selbst
            for _, pid in ipairs(q.p or {}) do eq(pid ~= id, true) end
            for _, pid in ipairs(q.pa or {}) do eq(pid ~= id, true) end
        end
    end)

    test("Questbuch: Vorquests aus anderen Ketten und mehrere Völker", function()
        local oldData, oldLog = ns.QuestData, C_QuestLog
        local done = {}
        C_QuestLog = { IsQuestFlaggedCompleted = function(id) return done[id] == true end }
        ns.QuestData = { xpPool = {}, goldPool = {}, zones = { { "X", nil, { { 1, 1, false, { 1 } }, { 2, 1, false, { 2 } }, { 3, 1, false, { 3 } } } } },
            q = { [1] = { "Eine", 5, 1, p = { 70, 71 } }, [2] = { "Alle", 5, 1, pa = { 70, 71 } }, [3] = { "Volk", 5, 1, "rDwarf/Gnome" } } }
        local who = { faction = "A", race = "Gnome", class = "MAGE", level = 5 }
        B.Invalidate()
        eq(B.Available(1, who), false); eq(B.Available(2, who), false); eq(B.Available(3, who), true)
        eq(B.Available(3, { faction = "A", race = "Human", class = "MAGE", level = 5 }), false)
        done = { [71] = true }; B.Invalidate()
        eq(B.Available(1, who), true); eq(B.Available(2, who), false)
        done = { [70] = true, [71] = true }; B.Invalidate()
        eq(B.Available(2, who), true)
        ns.QuestData, C_QuestLog = oldData, oldLog
        B.Invalidate()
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

    test("Questbuch: Quests für mehrere Klassen", function()
        eq(B.Allowed("A+cMAGE/PRIEST", { faction = "A", class = "PRIEST" }), true)
        eq(B.Allowed("A+cMAGE/PRIEST", { faction = "A", class = "ROGUE" }), false)
        eq(B.Allowed("A+cMAGE/PRIEST", { faction = "H", class = "MAGE" }), false)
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

    test("Questbuch: Kacheln je Kette, einzelne Quests direkt, Reihen mit Überschriften", function()
        fresh()
        local magier = { faction = "A", race = "Orc", class = "ROGUE", level = 20 }   -- von Kette 6 bleibt nur Quest 6
        local tiles = B.Tiles("Testtal", {}, magier)
        eq(#tiles, 2)
        eq(tiles[1].t, "chain"); eq(tiles[1].total, 3)
        eq(tiles[2].t, "quest"); eq(tiles[2].id, 6); eq(tiles[2].single, true)
        -- Kette öffnen
        local quests, c = B.ChainTiles(tiles[1].c.key, me)
        eq(#quests, 3); eq(quests[2].id, 2); eq(quests[2].nr, 2); eq(c.key, tiles[1].c.key)
        eq(B.ChainTiles("gibt:es:nicht", me), nil)
        eq(B.ChainNext(c), 1); B.SetDone(1, true); eq(B.ChainNext(c), 2)
        local lo, hi = B.ChainLevels(c); eq(lo, 1); eq(hi, 3)
        eq(B.State(1, me), "done"); eq(B.State(2, me), "open"); eq(B.State(3, me), "wait", "Vorgänger fehlt")
        -- Reihen
        local lines = B.TileLines({ { t = "quest" }, { t = "quest" }, { t = "quest" }, { t = "head" }, { t = "quest" } }, 2)
        eq(#lines, 4); eq(#lines[1], 2); eq(#lines[2], 1); eq(lines[3].head ~= nil, true); eq(#lines[4], 1)
        -- merken: eine einzelne Quest als Kette gemerkt lässt sich wieder abwählen
        B.TogglePin("chain", tiles[2].c.key)
        B.TogglePinTile(tiles[2]); eq(B.Pinned("chain", tiles[2].c.key), false); eq(B.Pinned("quest", 6), false)
        B.TogglePinTile(tiles[2]); eq(B.Pinned("quest", 6), true)
        fresh()
    end)

    test("Questbuch: dieselbe Quest steht in einem Gebiet nur einmal", function()
        fresh()
        local old = ns.QuestData
        ns.QuestData = { zones = { { "X", nil, { { 1, 1, false, { 1, 2 } }, { 3, 2, false, { 3, 2 } }, { 2, 3, false, { 2 } } } } }, q = old.q }
        local z = B.Zones(me)[1]
        eq(#z.chains, 2); eq(#z.chains[2].ids, 1); eq(z.chains[2].ids[1], 3)
        ns.QuestData = old
    end)

    test("Questbuch: Suche nach Name, Questgeber und mehreren Wörtern", function()
        fresh()
        eq(B.Lower("ÄRGER Über ЁЖ ЯМА É"), "ärger über ёж яма é")
        local hits = B.Search("zwei", me)
        eq(#hits, 1); eq(hits[1].id, 2); eq(hits[1].t, "quest")
        eq(B.Search("HANS", me)[1].id, 1)
        eq(B.Search("eins hans", me)[1].id, 1)
        eq(#B.Search("eins zwei", me), 0); eq(#B.Search("  ", me), 0)
        eq(#B.Search("horde", me), 0, "Quests der anderen Fraktion nicht")
        local oldMax = B.MAX_HITS; B.MAX_HITS = 2
        local few, total = B.Search("e", me); eq(#few, 2); eq(total > 2, true)
        B.MAX_HITS = oldMax
    end)

    test("Questbuch: Questgeber lernen, nur wo er fehlt", function()
        fresh()
        GuildPrideDB.questLearned = nil
        local here = { map = 1431, x = 0.5, y = 0.2512 }
        eq(B.LearnStart(2, "Eva", "Creature-0-1-2-3-265-000", here), true)
        local s = B.Start(2)
        eq(s.name, "Eva"); eq(s.map, 1431); eq(s.x, 50); eq(s.y, 25.1); eq(s.id, 265); eq(s.object, false)
        eq(B.LearnStart(1, "Wer anders", "Creature-0-1-2-3-4-5", here), false, "Ort schon bekannt")
        eq(B.LearnStart(3, "Uwe", "Player-1-ABC", here), false, "geteilt von Mitspielern zählt nicht")
        eq(B.LearnStart(3, "Eva", "Creature-0-1-2-3-4-5", { map = 1 }), false, "ohne Position nicht")
        eq(B.LearnStart(12345, "Eva", "Creature-0-1-2-3-4-5", here), false)
        GuildPrideDB.questLearned = nil
        eq(B.Start(2), nil)
    end)

    test("Questbuch: Belohnungen der Kachel, Verbesserungen zuerst", function()
        fresh()
        local it = { t = "quest", id = 1 }
        local up = function(id) return id == 6948 and { pct = 10 } or nil end
        local list = B.TileItems(it, up)
        eq(#list, 3); eq(list[1].id, 6948); eq(list[1].up.pct, 10); eq(list[2].id, 1)
        eq(#B.TileItems(it, up, 2), 2)
        eq(B.TileItems({ t = "quest", id = 1, done = true }, up)[1].up, nil, "erledigt: kein Pfeil")
        local c = B.Zones(me)[1].chains[1]
        eq(#B.TileItems({ t = "chain", c = c }, up), 3)
        B.SetDone(1, true); eq(#B.TileItems({ t = "chain", c = c }, up), 0)
        fresh()
    end)

    test("Questbuch: gemerkte Ketten ziehen mit um, wenn sich ihr Gebiet ändert", function()
        fresh()
        B.Mine().pinC["Altes:2"] = true; B.Mine().pinC["Altes:999"] = true
        B.FixPins()
        eq(B.Pinned("chain", "Testtal:1"), true); eq(B.Pinned("chain", "Altes:2"), false); eq(B.Pinned("chain", "Altes:999"), false)
        fresh()
    end)

    test("Questbuch: echte Daten – Gebiete berichtigt, keine Kette doppelt, Fraktionen ohne Widerspruch", function()
        local at = {}
        for _, z in ipairs(real.zones) do
            for _, c in ipairs(z[3]) do
                local key = z[1] .. ":" .. table.concat(c[4], ",")
                eq(at[key], nil, "doppelt: " .. key); at[key] = true
                for _, id in ipairs(c[4]) do
                    at[id] = at[id] or {}; at[id][z[1]] = true
                    local t = "+" .. (real.q[id][4] or "") .. "+"
                    if c[3] == "A" then eq(t:find("+H+", 1, true), nil, "Fraktion " .. id) end
                    if c[3] == "H" then eq(t:find("+A+", 1, true), nil, "Fraktion " .. id) end
                end
            end
        end
        eq(at[333].ElwynnForest, nil); eq(at[333].Map1453, true)        -- Harlan steht in Sturmwind
        eq(at[232].TirisfalGlades, nil); eq(at[232].Map1458, true)      -- Apotheker Zinge in Unterstadt
        local n = 0
        for _, q in pairs(real.q) do if q.s and q.s[2] > 0 then n = n + 1 end; if q.si then eq(q.s, nil) end end
        eq(n >= 3700, true, "Quests mit Ort: " .. n)
    end)

    test("Questbuch: Filter (annehmbar, Dungeon) und Reihenfolge (Erfahrung, Name)", function()
        fresh()
        local old = ns.QuestData
        ns.QuestData = { xpPool = { [98] = "1,100", [99] = "1,300" }, goldPool = {}, zones = { { "X", nil, {
            { 11, 1, false, { 11 } }, { 12, 2, false, { 12, 13 } }, { 14, 3, false, { 14 } } } } },
            q = { [11] = { "Mitte", 8, 1 }, [12] = { "Zebra", 9, 1, xp = 98 }, [13] = { "Zebra 2", 9, 1, xp = 99 }, [14] = { "Äpfel", 10, 60, xp = 99 } } }
        local who = { faction = "A", race = "Human", class = "WARRIOR", level = 1 }
        local function ids(opts)
            local t = {}
            for _, it in ipairs(B.Tiles("X", opts, who)) do t[#t + 1] = it.t == "chain" and it.c.name or it.id end
            return table.concat(t, ",")
        end
        eq(ids({}), "11,12,14")
        eq(ids({ only = "open" }), "11,12", "14 erst ab Stufe 60")
        eq(ids({ only = "dungeon" }), "")
        eq(ids({ sort = "xp" }), "12,14,11", "Kette zählt zusammen")
        eq(ids({ sort = "name" }), "11,12,14")
        B.SetDone(12, true); B.SetDone(13, true)
        eq(ids({ sort = "xp" }), "14,11,12", "Erledigtes bringt nichts mehr")
        -- Überschrift ohne Kacheln verschwindet
        B.TogglePin("quest", 14)
        eq(#B.Tiles("todo", { only = "open" }, who), 0); eq(#B.Tiles("todo", { sort = "name" }, who), 2)
        ns.QuestData = old
        fresh()
    end)

    test("Questbuch: Abgabe bei gleichnamigen Quests, Gilde je Kachel", function()
        eq(B.Finish(1), nil)
        local old, oldNames = ns.QuestData, ns.QuestNames
        ns.QuestData, ns.QuestNames = real, nil
        eq(B.Finish(135), "Master Mathias Shaw"); eq(B.Finish(102), nil, "eigener Name: nicht nötig")
        ns.QuestNames = { q = {}, n = { [332] = "Meister Mathias Shaw" } }
        eq(B.Finish(135), "Meister Mathias Shaw")
        ns.QuestData, ns.QuestNames = old, oldNames
        local by = { [1] = { { name = "Anna" } }, [2] = { { name = "Anna" }, { name = "Bert" } }, [3] = false }
        eq(#B.TileGuild({ t = "quest", id = 1 }, by), 1); eq(#B.TileGuild({ t = "quest", id = 3 }, by), 0)
        eq(#B.TileGuild({ t = "chain", c = { ids = { 1, 2, 3 } } }, by), 2); eq(#B.TileGuild({ t = "zone" }, by), 0)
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
            if g.name == "Commander Althea Ebonlocke" then found = g end
        end
        eq(found ~= nil, true)
        eq(#found.quests >= 1, true)
        eq(B.Available(56, me), true)
        -- zu niedrige Stufe: nichts
        eq(B.Available(56, { faction = "A", race = "Human", class = "WARRIOR", level = 5 }), false)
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

    test("Questbuch: Dungeonquests sind markiert (Daten und Spiel-Kennzeichen)", function()
        local oldData, oldD, oldTag, oldZone = ns.DungeonQuestData, ns.Dungeons, C_QuestLog.GetQuestTagInfo, rawget(_G, "GetRealZoneText")
        local ok, err = pcall(function()
            W.Load("GuildPrideDungeonQuestData.lua")
            local n = 0
            for id in pairs(real.q) do if #B.Dungeons(id) > 0 then n = n + 1 end end
            eq(n >= 60, true, "Dungeonquests im Questbuch: " .. n)

            local list = { dm = { key = "dm", map = 36, n = "Todesminen" }, zf = { key = "zf", map = 209, n = "Zul'Farrak" },
                a1 = { key = "a1", map = 189, n = "Kloster: Friedhof" }, a2 = { key = "a2", map = 189, n = "Kloster: Bibliothek" },
                rfd = { key = "rfd", map = 129, n = "Hügel" } }
            ns.Dungeons = { Get = function(k) return list[k] end, Name = function(d) return d.n end }
            ns.DungeonQuestData = { q = {}, inst = { dm = { 1, 9 }, zf = { 2, 9 }, a2 = { 3 }, a1 = { 3 }, rfd = { 9 } } }
            C_QuestLog.GetQuestTagInfo = function(id) return id == 5 and { tagID = 81 } or (id == 6 and { tagID = 62 }) or nil end
            rawset(_G, "GetRealZoneText", false)
            eq(B.IsDungeon(1), true); eq(B.DungeonText(1), "Todesminen")
            eq(table.concat(B.Dungeons(3), "|"), "Kloster", "Flügel einer Instanz nur einmal")
            eq(#B.Dungeons(9), 3); eq(B.DungeonText(9), ns.L["mehrere Dungeons"])
            eq(B.IsDungeon(5), true, "das Spiel nennt sie Dungeonquest"); eq(B.DungeonText(5), nil)
            eq(B.IsDungeon(6), false, "Schlachtzug"); eq(B.IsDungeon(4), false)
            eq(B.DungeonTag(4), ""); eq(B.DungeonTag(1):find("[D] Todesminen", 1, true) ~= nil, true)
            eq(B.DungeonTag(5):find("[D]", 1, true) ~= nil, true)
            eq(B.ChainDungeon({ ids = { 4, 1 } }), true); eq(B.ChainDungeon({ ids = { 4, 6 } }), false)
            C_QuestLog.GetQuestTagInfo = function() error("gesperrt") end
            eq(B.IsDungeon(4), false, "Fehler wird abgefangen")
        end)
        ns.DungeonQuestData, ns.Dungeons, C_QuestLog.GetQuestTagInfo = oldData, oldD, oldTag
        rawset(_G, "GetRealZoneText", oldZone)
        if not ok then error(err, 0) end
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
        -- angefangene Ketten werden mit gemerkt (für den Tooltip und Intelligence)
        eq(GuildPrideDB.questBookSum[ns.Me()].ch["Testtal:1"], 2)
        eq(GuildPrideDB.questBookSum[ns.Me()].faction, "A")
        eq(#B.ChainByChars("Testtal:1"), 0, "der eingeloggte Charakter zählt nicht als „anderer“")
        local oldMe = ns.Me
        ns.Me = function() return "Zweiter-Realm" end
        B.SetDone(1, true)
        B.Save(me)
        ns.Me = oldMe
        eq(#B.Characters(), 2)
        local others = B.ChainByChars("Testtal:1")
        eq(#others, 1); eq(others[1].name, "Zweiter-Realm"); eq(others[1].done, 1); eq(others[1].level, 10)
        eq(#B.ChainByChars("Gibt:es:nicht"), 0)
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
    test("Questbuch: Ketten werden je Fraktion, Volk und Klasse nur einmal berechnet", function()
        local old = ns.QuestData
        local function data() return { xpPool = {}, goldPool = {}, zones = { { "X", nil, { { 1, 1, false, { 1 } }, { 2, 1, "cMAGE", { 2 } } } } },
            q = { [1] = { "a", 1, 1 }, [2] = { "b", 1, 1 } } } end
        ns.QuestData = data()
        local mage = { faction = "A", race = "Human", class = "MAGE", level = 5 }
        local first = B.Zones(mage)
        eq(#first[1].chains, 2)
        eq(B.Zones({ faction = "A", race = "Human", class = "MAGE", level = 6 })[1].chains == first[1].chains, true, "andere Stufe: dieselben Ketten")
        eq(#B.Zones({ faction = "A", race = "Human", class = "ROGUE", level = 5 })[1].chains, 1, "andere Klasse")
        eq(#B.Zones({ level = 5 })[1].chains, 2, "Klasse unbekannt")
        eq(#B.Zones(mage)[1].chains, 2, "wieder Magier")
        ns.QuestData = data()
        ns.QuestData.zones[1][3][2] = nil
        eq(#B.Zones(mage)[1].chains, 1, "neue Daten")
        ns.QuestData = old
    end)

    test("Questbuch: gerade abgegeben zählt sofort, auch wenn das Spiel noch „offen“ meldet", function()
        local old = C_QuestLog
        C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end }
        B.Invalidate()
        eq(B.Done(990001), false)
        W.Fire("QUEST_TURNED_IN", 990001)
        eq(B.Done(990001), true)
        B.Invalidate()
        eq(B.Done(990001), true, "bleibt nach dem Neulesen")
        W.Fire("QUEST_ACCEPTED", 990001)
        eq(B.Done(990001), false, "wiederholbare Quest neu angenommen")
        C_QuestLog = old
        B.Invalidate()
    end)

    ns.QuestData = real
end
