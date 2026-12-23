-- Tests: Upgrade-Finder (Dungeons/GuildPrideUpgrades.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Dungeons then W.Load("GuildPrideDungeonData.lua"); W.Load("GuildPrideDungeons.lua") end
    W.Load("GuildPrideUpgrades.lua")
    local U, L = ns.Upgrades, ns.L

    -- Testdaten: Dungeon „low“ (10–15), „mid“ (18–24), „high“ (30–35), „old“ (1–5)
    local function Data()
        return {
            { key = "low", min = 10, max = 15, bosses = { { 1, "Eber", { 101, 102 } }, { 2, "Hexe", { 103 } } } },
            { key = "mid", min = 18, max = 24, bosses = { { 3, "Riese", { 104, 105, 106, 107 } }, { 4, "Drache", { 101, 108 } } },
              rares = { { 9, { 120 } } }, trash = { 121 } },
            { key = "high", min = 30, max = 35, bosses = { { 5, "Lich", { 109 } } } },
            { key = "old", min = 1, max = 5, bosses = { { 6, "Ratte", { 110 } } } },
        }
    end
    -- items[id] = { loaded, minLevel, equipLoc, r = Scales-Ergebnis }
    local function Ctx(items, extra)
        local ctx = { level = 20, requested = {},
            info = function(id)
                local it = items[id]
                if not it or it.loaded == false then return false end
                return true, "item:" .. id, it.min or 1, it.loc or "INVTYPE_HEAD"
            end,
            evaluate = function(link) local it = items[tonumber(link:match("item:(%d+)"))]; return it and it.r end,
            owned = function(id) return items[id] and items[id].owned or false end,
        }
        ctx.request = function(id) ctx.requested[#ctx.requested + 1] = id end
        for k, v in pairs(extra or {}) do ctx[k] = v end
        return ctx
    end
    local function R(slot, delta, pct, more)
        local r = { slot = slot, delta = delta, pct = pct, armor = "ok" }
        for k, v in pairs(more or {}) do r[k] = v end
        return r
    end
    local function ids(list) local t = {}; for i, h in ipairs(list) do t[i] = h.id end; return table.concat(t, ",") end

    test("Upgrade-Finder: nur echte Verbesserungen von Bossen aus Dungeons zur Stufe", function()
        local items = {
            [101] = { r = R(1, 20, 25) },                        -- Kopf +25 %, droppt in low und mid
            [102] = { r = R(1, 0.5, 30) },                       -- zu wenig Punkte
            [103] = { r = R(5, 10, 2) },                         -- unter 3 %
            [104] = { loc = "INVTYPE_TRINKET", r = R(13, 50, 50) }, -- Schmuck: bewertet Scales nicht
            [105] = { r = R(7, 30, 40, { armor = "wrong" }) },   -- Rüstung unter deiner Art
            [106] = { r = R(16, 40, 60), min = 24 },             -- 4 Stufen über dir: zu früh
            [107] = { r = R(16, 30, 35), min = 22 },             -- 2 Stufen darüber: „bald“
            [108] = { r = R(8, 12, 100, { empty = true }) },     -- leerer Platz
            [109] = { r = R(1, 99, 99) },                        -- Dungeon zu hoch
            [110] = { r = R(1, 99, 99) },                        -- Dungeon zu weit unter dir
            [120] = { r = R(1, 99, 99) }, [121] = { r = R(1, 99, 99) },   -- seltene Gegner und Trash zählen nicht
        }
        local res = U.Compute(Data(), Ctx(items))
        eq(res.count, 3); eq(res.pending, 0)
        eq(res.byItem[101] ~= nil, true); eq(res.byItem[107].soon, true); eq(res.byItem[107].minLevel, 22)
        eq(res.byItem[108].empty, true)
        for _, id in ipairs({ 102, 103, 104, 105, 106, 109, 110, 120, 121 }) do eq(res.byItem[id], nil, "kein Upgrade: " .. id) end
        -- Plätze in der Reihenfolge des Charakterfensters: Kopf, Füße, Waffenhand
        local slots = {}
        for i, s in ipairs(res.slots) do slots[i] = s.slot end
        eq(table.concat(slots, ","), "1,8,16")
        -- 101 droppt bei zwei Bossen: eine Zeile, die Quelle, die besser zur Stufe passt, zuerst
        local h = res.byItem[101]
        eq(#h.sources, 2); eq(h.sources[1].dungeon.key, "mid"); eq(h.sources[1].entry, 2); eq(h.sources[2].dungeon.key, "low")
        eq(res.byBoss["mid:2"], 2, "Drache: 101 und 108"); eq(res.byBoss["low:1"], 1); eq(res.byBoss["low:2"], nil)
        eq(res.byBoss["mid:1"], 1, "Riese: nur 107")
    end)

    test("Upgrade-Finder: Scales-Schwelle zählt, wenn sie höher ist; Taschen und Bank zählen nicht", function()
        local items = { [101] = { r = R(1, 20, 6) }, [104] = { r = R(5, 20, 12) }, [105] = { r = R(7, 20, 30), owned = true } }
        eq(U.Compute(Data(), Ctx(items)).count, 2)
        local res = U.Compute(Data(), Ctx(items, { minPct = 10 }))
        eq(res.count, 1); eq(res.byItem[104] ~= nil, true)
        eq(U.Compute(Data(), Ctx(items, { usable = function(id) return id ~= 104 end })).byItem[104], nil, "Klasse kann es nicht tragen")
    end)

    test("Upgrade-Finder: je Platz die drei besten, stärkste zuerst", function()
        local data = { { key = "a", min = 18, max = 22, bosses = { { 1, "A", { 201, 202, 203, 204, 205 } } } } }
        local items = {}
        for i, d in ipairs({ 10, 50, 30, 40, 20 }) do items[200 + i] = { r = R(1, d, d) } end
        local res = U.Compute(data, Ctx(items))
        eq(#res.slots, 1); eq(ids(res.slots[1].items), "202,204,203")
        eq(res.byItem[201], nil); eq(res.byBoss["a:1"], 3)
        eq(ids(U.Best(res, 1)), "202")
    end)

    test("Upgrade-Finder: fehlende Item-Daten werden nachgeladen und gezählt, nicht als „kein Upgrade“ gewertet", function()
        local data = { { key = "a", min = 18, max = 22, bosses = { { 1, "A", { 101, 104, 105 } }, { 2, "B", { 101 } } } } }
        local items = { [101] = { loaded = false }, [104] = { loaded = false }, [105] = { r = R(7, 10, 10) } }
        local ctx = Ctx(items)
        local res = U.Compute(data, ctx)
        eq(res.pending, 2, "101 zählt einmal, auch bei zwei Bossen"); eq(res.count, 1); eq(table.concat(ctx.requested, ","), "101,104")
        local old = U.MAX_REQUESTS
        U.MAX_REQUESTS = 1
        ctx = Ctx(items)
        U.Compute(data, ctx)
        eq(#ctx.requested, 1, "nicht zu viele Anfragen auf einmal")
        U.MAX_REQUESTS = old
        eq(U.Compute(Data(), nil).count, 0); eq(U.Compute(nil, Ctx({})).count, 0)
    end)

    test("Upgrade-Finder: Zeilen, Texte und Tooltip", function()
        local items = { [101] = { r = R(1, 20, 24.6) }, [108] = { r = R(8, 12, 100, { empty = true }) }, [107] = { r = R(16, 9, 9), min = 22 } }
        local res = U.Compute(Data(), Ctx(items))
        local rows = U.Rows(res)
        eq(#rows, 3); eq(rows[1].id, 101); eq(rows[1].dungeon.key, "mid"); eq(rows[1].entry, 2); eq(rows[1].source.name, "Drache")
        eq(rows[1].note, (L["+%d %%"]):format(25) .. " · " .. U.SlotName(1))
        eq(rows[2].note:find(L["Platz leer"], 1, true) == 1, true)
        eq(rows[3].note:find((L["ab Stufe %d"]):format(22), 1, true) ~= nil, true)
        eq(U.TooltipText(res.byItem[101]), (L["Upgrade für dich: +%d %% gegenüber deinem Teil (%s)"]):format(25, U.SlotName(1)))
        eq(U.TooltipText(res.byItem[108]), (L["Upgrade für dich: %s ist leer"]):format(U.SlotName(8)))
        eq(U.SlotName(99), "?"); eq(U.Note(nil), ""); eq(#U.Rows(nil), 0); eq(#U.Best(nil, 2), 0)
        eq(U.EmptyText({ ready = false }), L["Der Item-Vergleich (Scales) ist noch nicht bereit – gleich noch einmal öffnen."])
        eq(U.EmptyText({ pending = 2 }), L["Die Beute wird noch vom Spiel geladen – gleich noch einmal öffnen."])
        eq(U.Summary(res):find((L["%d Items laden noch"]):format(1), 1, true), nil)
        eq(U.Summary({ count = 2, pending = 1 }):find((L["%d Items laden noch"]):format(1), 1, true) ~= nil, true)
    end)

    test("Upgrade-Finder: im Spiel mit Scales – Ergebnis gemerkt, nach Ausrüstungswechsel neu, Schalter und Stufe", function()
        local old = { ns.Scales, C_Item, ns.DungeonData, UnitLevel, UnitClass, ns.Dungeons.Matches, GuildPrideDB.upgradeFinder,
            GuildPrideDB.preset, ns.Print, ns.Dungeons.OpenUpgrades }
        local evals, said = 0, {}
        local loot = { [301] = { "INVTYPE_HEAD", 12 }, [302] = { "INVTYPE_TRINKET", 12 }, [303] = { "INVTYPE_FEET", 40 }, [304] = { "INVTYPE_LEGS", 12 } }
        ns.DungeonData = { { key = "t", name = "Test", min = 10, max = 16, bosses = { { 7, "Boss", { 301, 302, 303, 304 } } }, rares = {}, trash = {} } }
        ns.Scales = { weights = {}, Compare = { Evaluate = function(link)
            evals = evals + 1
            local id = tonumber(link:match("item:(%d+)"))
            if id == 304 then error("kaputt") end
            return { slot = id == 301 and 1 or 8, delta = 10, pct = 20, armor = "ok" }
        end } }
        C_Item = W.Item({ GetItemInfo = function(id)
            local x = loot[id]
            if not x then return nil end
            return "Beute" .. id, "|Hitem:" .. id .. "|h[Beute" .. id .. "]|h", 2, 15, x[2], "", "", 1, x[1]
        end, GetItemCount = function() return 0 end })
        UnitLevel = function() return 12 end
        UnitClass = function() return "Magier", "MAGE" end
        ns.Dungeons.Matches = function() return true end
        ns.Print = function(t) said[#said + 1] = t end
        local ok, err = pcall(function()
            GuildPrideDB.upgradeFinder, GuildPrideDB.preset = nil, nil
            U.Invalidate()
            local res = U.Result()
            local got = {}
            for id in pairs(res.byItem) do got[#got + 1] = id end
            table.sort(got)
            eq(res.ready, true); eq(table.concat(got, ","), "301", "nur der Helm: Schmuck nie, 303 zu hohe Stufe, 304 Fehler im Vergleich")
            eq(U.Hit(301).slot, 1); eq(U.Hit(302), nil); eq(U.BossCount("t", 1), 1); eq(U.BossCount("t", 2), 0)
            local n = evals
            U.Result(); U.Hit(301)
            eq(evals, n, "gemerkt, nicht neu gerechnet")
            W.Fire("GET_ITEM_INFO_RECEIVED", 999)
            U.Result(); eq(evals, n, "Item-Daten ohne fehlende Beute: nichts neu")
            W.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
            U.Result(); eq(evals > n, true, "neue Ausrüstung: neu gerechnet")
            -- Tagesplaner: eine Zeile mit Boss und Dungeon
            local rows = {}
            U.PlannerRows(function(e) rows[#rows + 1] = e end)
            eq(#rows, 1); eq(rows[1].kind, "upgrade"); eq(rows[1].text:find("Beute301", 1, true) ~= nil, true)
            eq(rows[1].sub, (L["%s in %s"]):format("Boss", ns.Dungeons.Name(ns.DungeonData[1])))
            -- /gp upgrades liste: in den Chat; ohne Fenster auch
            said = {}
            eq(ns.RunCommand("upgrades liste"), true)
            eq(said[1], (L["Upgrades für dich (%d):"]):format(1)); eq(said[2]:find("Beute301", 1, true) ~= nil, true)
            local opened = 0
            ns.Dungeons.OpenUpgrades = function() opened = opened + 1 end
            ns.RunCommand("upgrades"); eq(opened, 1)
            -- ohne Scales-Gewichte: nicht bereit
            ns.Scales.weights = nil
            U.Invalidate()
            eq(U.Result().ready, false); eq(U.Hit(301), nil)
            ns.Scales.weights = {}
            -- Schalter aus: nichts, auch kein Befehl
            GuildPrideDB.upgradeFinder = false
            eq(U.Wanted(), false); eq(U.Hit(301), nil); eq(U.BossCount("t", 1), 0)
            rows = {}; U.PlannerRows(function(e) rows[#rows + 1] = e end); eq(#rows, 0)
            said = {}; ns.RunCommand("upgrades"); eq(said[1], L["Der Upgrade-Finder ist aus (Einstellungen › Komfort)."]); eq(opened, 1)
            -- Light: gehört zu Medium
            GuildPrideDB.upgradeFinder, GuildPrideDB.preset = nil, "light"
            eq(U.Wanted(), false); eq((ns.TierCommandOK("upgrades")), false)
            GuildPrideDB.preset = "medium"
            eq(U.Wanted(), true)
        end)
        ns.Scales, C_Item, ns.DungeonData, UnitLevel, UnitClass, ns.Dungeons.Matches, GuildPrideDB.upgradeFinder,
            GuildPrideDB.preset, ns.Print, ns.Dungeons.OpenUpgrades = unpack(old, 1, 10)
        U.Invalidate()
        if not ok then error(err, 0) end
    end)

    test("Upgrade-Finder: Beute, die nie lädt, löst keine Dauerschleife aus", function()
        local old = { ns.Scales, C_Item, ns.DungeonData, UnitLevel, UnitClass, ns.Dungeons.Matches, GuildPrideDB.upgradeFinder,
            GuildPrideDB.preset, U.Compute }
        local loaded, asked, computes = { [301] = true }, {}, 0
        ns.DungeonData = { { key = "t", name = "Test", min = 10, max = 16, bosses = { { 7, "Boss", { 301, 302, 303 } } } } }
        ns.Scales = { weights = {}, Compare = { Evaluate = function(link)
            return { slot = link:find("item:301", 1, true) and 1 or 8, delta = 10, pct = 20, armor = "ok" }
        end } }
        C_Item = W.Item({ GetItemInfo = function(id)
            if not loaded[id] then return nil end
            return "Beute" .. id, "|Hitem:" .. id .. "|h[x]|h", 2, 15, 12, "", "", 1, "INVTYPE_HEAD"
        end, GetItemCount = function() return 0 end,
            RequestLoadItemDataByID = function(id) asked[id] = (asked[id] or 0) + 1 end })
        UnitLevel = function() return 12 end
        UnitClass = function() return "Magier", "MAGE" end
        ns.Dungeons.Matches = function() return true end
        U.Compute = function(...) computes = computes + 1; return old[9](...) end
        local ok, err = pcall(function()
            GuildPrideDB.upgradeFinder, GuildPrideDB.preset = nil, nil
            U.Invalidate()
            eq(U.Result().pending, 2); eq(computes, 1)
            -- fremder Gegenstand: nichts neu
            W.Fire("GET_ITEM_INFO_RECEIVED", 999, true)
            U.Result(); eq(computes, 1, "fremder Gegenstand rechnet nicht neu")
            -- 302 gibt es nicht: jede Anfrage wird wieder mit „fehlgeschlagen“ beantwortet
            for _ = 1, 20 do W.Fire("GET_ITEM_INFO_RECEIVED", 302, false); U.Result() end
            eq(computes, 2, "nur einmal neu gerechnet"); eq(asked[302], 1, "nur einmal angefragt")
            eq(U.Result().pending, 1, "302 gilt nicht mehr als „lädt noch“")
            -- 303 kommt an: neu gerechnet, Treffer da
            loaded[303] = true
            W.Fire("GET_ITEM_INFO_RECEIVED", 303, true)
            eq(U.Result().byItem[303] ~= nil, true); eq(computes, 3); eq(U.Result().pending, 0)
            -- 302 lädt doch noch: beim nächsten Rechnen dabei
            loaded[302] = true
            W.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
            eq(U.Result().byItem[302] ~= nil, true)
        end)
        ns.Scales, C_Item, ns.DungeonData, UnitLevel, UnitClass, ns.Dungeons.Matches, GuildPrideDB.upgradeFinder,
            GuildPrideDB.preset, U.Compute = unpack(old, 1, 9)
        U.Invalidate()
        if not ok then error(err, 0) end
    end)

    test("Upgrade-Finder und Preisverlauf: jeder neue Text hat eine englische Übersetzung", function()
        local EN, oldLocale = {}, GetLocale
        GetLocale = function() return "enUS" end
        local ok, err = pcall(function() assert(loadfile("Locale/GuildPrideLocale.lua"))("GuildPrideForever", EN) end)
        GetLocale = oldLocale
        eq(ok, true, tostring(err))
        local files = { "Dungeons/GuildPrideUpgrades.lua", "AuctionHouse/GuildPrideAHHistory.lua" }
        local missing = {}
        for _, path in ipairs(files) do
            local f = assert(io.open(path, "rb"))
            local text = f:read("*a")
            f:close()
            for key in text:gmatch('L%["(.-)"%]') do
                if not EN.HasEnglish(key) then missing[#missing + 1] = key end
            end
        end
        for _, key in ipairs({ "Upgrades für dich", "Upgrade-Finder: beste Dungeon-Beute für dich", "Preisverlauf (14 Tage)",
            "Upgrade-Finder: welcher Dungeon-Boss Verbesserungen für deine Ausrüstung droppt (Dungeon-Fenster, Tagesplaner, /gp upgrades)",
            "Hinweis, wenn ein Angebot ungewöhnlich billig oder dein eigener Preis ungewöhnlich hoch ist (nach dem Preisverlauf)",
            "Balken: Tagestiefstpreis · weißer Strich: Median der Angebote · leer: kein Preis an dem Tag",
            "Aus deinen Suchen und den Preisen, die andere GuildPride-Spieler teilen.", "üblich: %s (Tiefstpreis %s)" }) do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        eq(#missing, 0, "ohne Englisch: " .. table.concat(missing, " | "))
    end)
end
