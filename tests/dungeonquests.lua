-- Tests für die Quests je Dungeon (Dungeons/GuildPrideDungeonQuests.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideDungeonQuestData.lua")
    W.Load("GuildPrideDungeonQuests.lua")
    local Q = ns.DungeonQuests
    local real = ns.DungeonQuestData

    test("Dungeon-Quests: Daten passen zu den Dungeons und sind vollständig", function()
        local keys = {}
        for _, d in ipairs(ns.DungeonData) do keys[d.key] = true end
        local bad = {}
        for key, ids in pairs(real.inst) do
            if not keys[key] then bad[#bad + 1] = "Dungeon " .. key end
            for _, id in ipairs(ids) do if not real.q[id] then bad[#bad + 1] = "Quest " .. id end end
        end
        for id, q in pairs(real.q) do
            if type(q[1]) ~= "string" or q[1] == "" then bad[#bad + 1] = "Name " .. id end
            if q.side and q.side ~= "A" and q.side ~= "H" then bad[#bad + 1] = "Seite " .. id end
            if q.s and (type(q.s[1]) ~= "string" or type(q.s[2]) ~= "number") then bad[#bad + 1] = "Start " .. id end
            for _, p in ipairs(q.pre or {}) do if type(p) ~= "number" then bad[#bad + 1] = "Vorquest " .. id end end
        end
        eq(#bad, 0, table.concat(bad, ", "))
        local n = 0
        for _, d in ipairs(ns.DungeonData) do if #(real.inst[d.key] or {}) > 0 then n = n + 1 end end
        eq(n >= 28, true, "fast jeder Dungeon hat Quests (" .. n .. ")")
    end)

    test("Dungeon-Quests: Todesminen – Die Bruderschaft der Defias hat ihre Vorquest aus Westfall", function()
        local chain = Q.Chain(166, "A", "WARRIOR")
        eq(chain[#chain], 166)
        eq(chain[#chain - 1], 155)
        eq(chain[1], 65)   -- die ganze Westfall-Reihe ab „Die Bruderschaft der Defias“ (Teil 1)
        local s = Q.Get(166).s
        eq(s[1], "Gryan Stoutmantle")
        eq(s[2], 1436)   -- Westfall
        eq(Q.Get(373).item, "An Unsent Letter")   -- beginnt mit einem Gegenstand
    end)

    -- eigene kleine Daten für die Regeln
    ns.DungeonQuestData = {
        inst = { dm = { 3, 4, 5, 6 } },
        q = {
            [1] = { "Anfang Allianz", 10, 8, side = "A", s = { "Hans", 1436, 56.2, 47.6 } },
            [2] = { "Anfang Horde", 10, 8, side = "H", s = { "Grunz", 1413, 50, 50 } },
            [3] = { "Mitte", 20, 15, pre = { 1, 2 }, one = true, item = "Brief" },
            [4] = { "Ende", 22, 18, pre = { 3 }, s = { "Irgendwer", 0 } },
            [5] = { "Nur Krieger", 18, 15, cls = "WARRIOR,PALADIN" },
            [6] = { "Nur Horde", 15, 12, side = "H" },
        },
    }

    test("Dungeon-Quests: Reihe nimmt bei „eine davon“ die Vorquest deiner Fraktion", function()
        eq(table.concat(Q.Chain(4, "A", "MAGE"), ","), "1,3,4")
        eq(table.concat(Q.Chain(4, "H", "MAGE"), ","), "2,3,4")
        eq(table.concat(Q.Chain(1, "A", "MAGE"), ","), "1")
    end)

    test("Dungeon-Quests: Liste nach Fraktion und Klasse gefiltert, nach Stufe sortiert", function()
        eq(table.concat(Q.ForDungeon({ key = "dm" }, "A", "MAGE"), ","), "3,4")
        eq(table.concat(Q.ForDungeon({ key = "dm" }, "A", "WARRIOR"), ","), "5,3,4")
        eq(table.concat(Q.ForDungeon({ key = "dm" }, "H", "MAGE"), ","), "6,3,4")
        eq(#Q.ForDungeon({ key = "gibtsnicht" }, "A", "MAGE"), 0)
    end)

    test("Dungeon-Quests: ohne Angabe zählt die eigene Klasse", function()
        local old = UnitClass
        UnitClass = function() return "Magier", "MAGE" end
        local mage = table.concat(Q.ForDungeon({ key = "dm" }, "A"), ",")
        UnitClass = function() return "Krieger", "WARRIOR" end
        local warrior = table.concat(Q.ForDungeon({ key = "dm" }, "A"), ",")
        UnitClass = false   -- fehlt die Abfrage, wird nicht nach Klasse gefiltert
        local ok, none = pcall(Q.ForDungeon, { key = "dm" }, "A")
        UnitClass = old
        eq(mage, "3,4", "Magier sieht keine Kriegerquest")
        eq(warrior, "5,3,4")
        eq(ok, true, tostring(none)); eq(table.concat(none, ","), "5,3,4")
    end)

    test("Dungeon-Quests: Startpunkt als Text und ohne Karte", function()
        eq(Q.StartText(1):find("Hans", 1, true) ~= nil, true)
        eq(Q.StartText(1):find("56.2, 47.6", 1, true) ~= nil, true)
        eq(Q.StartText(3):find("Brief", 1, true) ~= nil, true)
        eq(Q.StartText(4), "Irgendwer")          -- Ort unbekannt
        eq(Q.StartText(6):find("unbekannt", 1, true) ~= nil, true)
        eq(Q.ShowStart(4), false)                -- ohne Ort kein Wegpunkt
    end)

    test("Dungeon-Quests: Dalaran hat vier je Fraktion, nicht die ganze Stadt", function()
        local n = { A = 0, H = 0 }
        for _, id in ipairs(real.inst.dalaran) do
            local side = real.q[id].side
            n[side] = n[side] + 1
        end
        eq(n.A, 4); eq(n.H, 4)
    end)

    ns.DungeonQuestData = real
end
