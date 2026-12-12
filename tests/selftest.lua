-- Tests: Selbsttest im Spiel (Dev/GuildPrideSelfTest.lua) und Leistungs-Monitor (Dev/GuildPrideMonitor.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Ready then W.Load("GuildPrideReady.lua") end
    if not ns.DiagReport then W.Load("GuildPrideDiag.lua") end
    W.Load("GuildPrideMonitor.lua")
    W.Load("GuildPrideSelfTest.lua")
    local M, ST, L = ns.Monitor, ns.SelfTest, ns.L

    -- Globale für die Dauer eines Tests ersetzen (nil = gibt es nicht) und danach zurücklegen
    local function with(globals, fn)
        local old = {}
        for k, v in pairs(globals) do old[k] = { rawget(_G, k) }; rawset(_G, k, v ~= false and v or nil) end
        local ok, err = pcall(fn)
        for k, v in pairs(old) do rawset(_G, k, v[1]) end
        if not ok then error(err, 0) end
    end
    local function Vec(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
    local function Find(id) for _, c in ipairs(ST.checks) do if c[1] == id then return c end end end
    local function Run(id) return ST.RunOne(Find(id)) end
    local function Has(detail, s) return table.concat(detail, "\n"):find(s, 1, true) ~= nil end

    ---------------------------------------------------------------------
    -- Leistungs-Monitor
    ---------------------------------------------------------------------
    test("Leistung: Hülle misst Dauer, gibt alles unverändert zurück, Fehler laufen ohne Messung durch", function()
        local t = 0
        with({ debugprofilestop = function() return t end }, function()
            M.Reset()
            local mod = { Calc = function(a, b) t = t + 12; return a + b, "x" end, Boom = function() error("kaputt") end }
            local orig = mod.Calc
            eq(M.Watch(mod, "Calc", "Upgrade-Finder"), true)
            eq(M.Watch(mod, "Calc", "Upgrade-Finder"), false, "nur einmal")
            eq(M.IsWatched(mod.Calc), true); eq(M.Original(mod.Calc), orig)
            local a, b = mod.Calc(2, 3)
            eq(a, 5); eq(b, "x")
            t = t + 1000   -- Zeit zwischen den Aufrufen zählt nicht
            mod.Calc(1, 1)
            local d = M.calc["Upgrade-Finder"]
            eq(d.n, 2); eq(d.last, 12); eq(d.max, 12); eq(d.ms, 24)
            M.Watch(mod, "Boom", "Boom")
            local ok, err = pcall(mod.Boom)
            eq(ok, false); eq(tostring(err):find("kaputt", 1, true) ~= nil, true)
            eq(M.calc.Boom, nil, "kein Messwert bei Fehler")
            eq(M.Watch(mod, "Fehlt", "x"), false); eq(M.Watch(nil, "Calc"), false)
        end)
        with({ debugprofilestop = false }, function()
            local mod = { F = function() return 7 end }
            M.Watch(mod, "F", "Ohne")
            eq(mod.F(), 7, "ohne Zeitmesser einfach durchreichen"); eq(M.calc.Ohne, nil)
        end)
        M.Reset()
    end)

    test("Leistung: über 50 ms am Stück einmal je Sitzung warnen, abschaltbar; Liste die längste zuerst; begrenzt", function()
        local said, oldPrint, oldWarn = {}, ns.Print, GuildPrideDB.perfWarn
        ns.Print = function(s) said[#said + 1] = s end
        local ok, err = pcall(function()
            M.Reset(); M.ResetWarnings()
            GuildPrideDB.perfWarn = false
            M.Record("Reisezeit", 80); eq(#said, 0, "abgeschaltet")
            M.ResetWarnings(); M.Reset()
            GuildPrideDB.perfWarn = true
            M.Record("Reisezeit", 30); eq(#said, 0, "unter 50 ms")
            M.Record("Reisezeit", 51); eq(#said, 1)
            eq(said[1]:find(L["Reisezeit"], 1, true) ~= nil, true); eq(said[1]:find("51", 1, true) ~= nil, true)
            M.Record("Reisezeit", 90); M.Record("Preisverlauf", 70); M.Record("Tagesplaner", 2)
            eq(#said, 1, "kein Spam")
            local list = M.CalcList()
            eq(list[1].key, "Reisezeit"); eq(list[2].key, "Preisverlauf"); eq(list[3].key, "Tagesplaner")
            local lines = M.CalcLines()
            eq(lines[1]:sub(1, 4), "(!) "); eq(lines[3]:find("(!)", 1, true), nil)
            eq(#M.CalcLines(2), 2)
            for i = 1, 100 do M.Record("k" .. i, 1) end
            local n = 0
            for _ in pairs(M.calc) do n = n + 1 end
            eq(n, M.MAX_KEYS, "höchstens so viele Messpunkte")
            M.Record(nil, 5); M.Record("x", "y")   -- Unsinn: nichts passiert
        end)
        ns.Print, GuildPrideDB.perfWarn = oldPrint, oldWarn
        M.Reset(); M.ResetWarnings()
        if not ok then error(err, 0) end
    end)

    test("Leistung: alle teuren Rechnungen (Upgrade-Finder, Reisezeit, Preisverlauf, Planer, Rückblick, Route) werden gemessen", function()
        local missing = M.WatchAll()
        eq(table.concat(missing, ", "), "")
        for _, w in ipairs(M.WATCH) do
            local tbl = ns[w[1]]
            eq(M.IsWatched(tbl[w[2]]), true, w[1] .. "." .. w[2])
        end
        local keys = {}
        for _, w in ipairs(M.WATCH) do keys[w[1]] = true end
        for _, k in ipairs({ "Upgrades", "Travel", "AH", "Planner", "Review", "LevelRoute" }) do eq(keys[k], true, k) end
        -- Ergebnisse bleiben gleich (Planer rechnet mit Hülle wie ohne)
        eq(type(ns.Planner.Collect(ns.Planner.Context())), "table")
        eq(#M.WatchAll(), 0, "zweites Mal: nichts doppelt")
        -- zurück auf die ursprünglichen Funktionen (andere Tests ersetzen sie)
        for _, w in ipairs(M.WATCH) do local tbl = ns[w[1]]; tbl[w[2]] = M.Original(tbl[w[2]]) end
        M.Reset()
    end)

    local function fakeDB(fn)
        local shared = { 1, 2 }
        local db = { a = 1, b = { 1, 2, 3 }, c = { x = { 1, 2 }, y = shared, z = shared },
                     guilds = { g1 = { events = { 1, 2 }, log = {} }, g2 = { events = { 1 } } } }
        local oldOther, oldCap, oldChunk, oldWarn = M.OTHER, M.COUNT_CAP, M.CHUNK, M.SV_WARN
        M.OTHER = { "GuildPrideAHDB" }
        local ok, err = pcall(with, { GuildPrideDB = db, GuildPrideAHDB = { realm = { { 1, 2 }, 3 } } }, fn)
        M.OTHER, M.COUNT_CAP, M.CHUNK, M.SV_WARN = oldOther, oldCap, oldChunk, oldWarn
        M.ResetWarnings()
        if not ok then error(err, 0) end
    end

    test("Leistung: gespeicherte Daten je Teil zählen (Gildendaten je Art, jede Tabelle einmal), begrenzt", function()
        fakeDB(function()
            local r = M.Sizes(false)
            local by = {}
            for _, p in ipairs(r.parts) do by[p.name] = p.n end
            eq(by["GuildPrideDB.a"], 1); eq(by["GuildPrideDB.b"], 4); eq(by["GuildPrideDB.c"], 8, "geteilte Tabelle nur einmal")
            eq(by["GuildPrideDB.guilds.events"], 5, "über alle Gilden"); eq(by["GuildPrideDB.guilds.log"], 1)
            eq(by["GuildPrideAHDB"], 5); eq(by["GuildPrideDB.guilds"], nil)
            eq(r.total, 24); eq(r.capped, false); eq(r.dbKeys, 4); eq(r.ahKeys, 1)
            eq(r.parts[1].name, "GuildPrideDB.c")
            local lines = M.SizeLines(r, 3)
            eq(#lines, 5)
            eq(lines[1], (L["GuildPrideDB: %d Schlüssel · GuildPrideAHDB: %d Schlüssel"]):format(4, 1))
            eq(M.KB(2048), 100)
            M.COUNT_CAP = 5
            r = M.Sizes(false)
            eq(r.capped, true); eq(r.total < 24, true)
            eq(M.SizeLines(r)[2]:find("> ", 1, true) ~= nil, true, "„mindestens“")
        end)
    end)

    test("Leistung: Zählen im Hintergrund in Häppchen; einmal warnen, wenn ungewöhnlich viel gespeichert ist", function()
        fakeDB(function()
            local queue, said, oldAfter, oldPrint = {}, {}, C_Timer.After, ns.Print
            C_Timer.After = function(_, fn) queue[#queue + 1] = fn end
            ns.Print = function(s) said[#said + 1] = s end
            local ok, err = pcall(function()
                M.CHUNK = 2
                local got
                eq(M.Scan(function(res) got = res end), true)
                eq(got, nil, "noch nicht fertig"); eq(#queue > 0, true, "Häppchen")
                eq(M.Scan(), false, "läuft schon")
                local steps = 0
                while #queue > 0 do steps = steps + 1; table.remove(queue, 1)() end
                eq(steps > 1, true); eq(got.total, 24); eq(M.lastSizes, got)
                M.SV_WARN = 1000
                eq(M.CheckSize(got), false, "klein")
                M.SV_WARN = 10
                GuildPrideDB.perfWarn = false
                eq(M.CheckSize(got), false, "abgeschaltet"); eq(#said, 0)
                GuildPrideDB.perfWarn = nil
                eq(M.CheckSize(got), true); eq(M.CheckSize(got), false, "einmal je Sitzung")
                eq(#said, 1); eq(said[1]:find("GuildPrideDB.c", 1, true) ~= nil, true)
            end)
            C_Timer.After, ns.Print = oldAfter, oldPrint
            if not ok then error(err, 0) end
        end)
    end)

    test("Leistung: /gp leistung zeigt Rechnungen, Daten und Ereignisse zum Kopieren", function()
        local shown, oldCopy = nil, ns.ShowCopy
        ns.ShowCopy = function(head, text) shown = { head, text } end
        local ok, err = pcall(function()
            M.Reset(); M.Record("Quest-Route", 3)
            SlashCmdList.GUILDPRIDE("leistung")
            eq(shown and shown[1], L["Leistung – alles markieren, kopieren und uns schicken"])
            eq(shown[2]:find(L["Rechnungen, die längste zuerst (immer gemessen)"], 1, true) ~= nil, true)
            eq(shown[2]:find(L["Quest-Route"], 1, true) ~= nil, true)
            eq(shown[2]:find(L["Gespeicherte Daten (geschätzt aus der Zahl der Einträge)"], 1, true) ~= nil, true)
            eq(shown[2]:find(L["Noch keine Messung. Starten mit /gp leistung start."], 1, true) ~= nil, true)
            eq(ns.DiagReport():find("Rechnungen (Leistungs-Monitor)", 1, true) ~= nil, true, "auch in /gp diag")
        end)
        ns.ShowCopy = oldCopy
        M.Reset()
        if not ok then error(err, 0) end
    end)

    ---------------------------------------------------------------------
    -- Selbsttest
    ---------------------------------------------------------------------
    test("Selbsttest: Prüfpunkte als Tabelle { id, text, fn }, anhängbar; Fehler in einer Prüfung = UNSICHER", function()
        local n = #ST.checks
        eq(n >= 10, true)
        local ids = {}
        for _, c in ipairs(ST.checks) do ids[#ids + 1] = c[1]; eq(type(c[2]), "string"); eq(type(c[3]), "function") end
        eq(table.concat(ids, ","), "items,bags,weekly,hearth,map,taxi,group,chat,modules,planning,intel,saved")
        eq(ST.Add("probe", "Probe", function() return ST.OK, "gut" end), true)
        eq(#ST.checks, n + 1)
        eq(ST.Add("probe", "Probe 2", function() error("kaputt") end), true)
        eq(#ST.checks, n + 1, "gleiche id ersetzt"); eq(ST.checks[n + 1][2], "Probe 2")
        eq(ST.Add(nil, "x", function() end), false); eq(ST.Add("x", "x", nil), false)
        local s, d = Run("probe")
        eq(s, ST.UNSURE); eq(d[1]:find("kaputt", 1, true) ~= nil, true)
        ST.checks[n + 1][3] = function() return "quatsch" end
        eq((Run("probe")), ST.UNSURE, "unbekannter Zustand")
        eq(ST.Worst(ST.OK, ST.UNSURE), ST.UNSURE); eq(ST.Worst(ST.MISSING, ST.UNSURE), ST.MISSING); eq(ST.Worst(nil, ST.OK), ST.OK)
        local text, counts = ST.Report({ { id = "a", text = "A", status = ST.OK, detail = { "eins" } },
                                         { id = "b", text = "B", status = ST.MISSING, detail = {} },
                                         { id = "c", text = "C", status = ST.UNSURE, detail = { "zwei" } } })
        eq(counts.ok, 1); eq(counts.missing, 1); eq(counts.unsure, 1)
        eq(text:find("Interface 16001", 1, true) ~= nil, true, "Interface-Version")
        eq(text:find("Build 1", 1, true) ~= nil, true); eq(text:find("Forever", 1, true) ~= nil, true)
        eq(text:find("[OK] a – A", 1, true) ~= nil, true)
        eq(text:find("[" .. L["FEHLT"] .. "] b – B", 1, true) ~= nil, true)
        eq(text:find("[" .. L["UNSICHER"] .. "] c – C", 1, true) ~= nil, true)
        eq(text:find("    zwei", 1, true) ~= nil, true)
        table.remove(ST.checks, n + 1)
    end)

    test("Selbsttest a): Trank/Elixier/Essen – Klasse und Unterklasse wie angenommen, sonst Name oder FEHLT", function()
        local cls = { [118] = { 0, 1 }, [2454] = { 0, 2 }, [13510] = { 0, 3 }, [117] = { 0, 5 }, [159] = { 0, 5 } }
        local names = {}
        local item = W.Item({ GetItemInfoInstant = function(id) local e = cls[id]; if e then return id, "t", "s", "", 1, e[1], e[2] end end,
                               GetItemNameByID = function(id) return names[id] end })
        with({ C_Item = item }, function()
            local s, d = Run("items")
            eq(s, ST.OK, table.concat(d, " | ")); eq(#d, 5)
            -- Era-Daten: Tränke nur „Verbrauchbar“ (0/0) → am Namen erkannt, aber unsicher
            cls[118] = { 0, 0 }
            s, d = Run("items"); eq(s, ST.UNSURE); eq(Has(d, L["Name noch nicht geladen – gleich noch einmal testen"]), true)
            names[118] = "Schwacher Heiltrank"
            s, d = Run("items"); eq(s, ST.UNSURE); eq(Has(d, L["nur über den Namen erkannt (geht nur auf Deutsch und Englisch)"]), true)
            names[118] = "Poción de sanación menor"   -- Spanisch: der Name hilft nicht
            s = Run("items"); eq(s, ST.MISSING)
            cls[118] = { 0, 1 }
            -- Essen ohne Unterklasse 5: der Dungeon-Check zählt es nicht
            cls[117] = { 0, 0 }
            s, d = Run("items"); eq(s, ST.MISSING); eq(Has(d, L["Dungeon-Check zählt Essen und Trinken nur mit Unterklasse 5"]), true)
            -- … aber am Namen (Deutsch/Englisch) erkennt ihn der Dungeon-Check trotzdem: nur unsicher
            names[117] = "Zähes Dörrfleisch"
            s, d = Run("items"); eq(s, ST.UNSURE); eq(Has(d, L["nur über den Namen erkannt (geht nur auf Deutsch und Englisch)"]), true)
            names[117] = nil
            cls[117] = { 0, 5 }
            cls[2454] = nil
            s, d = Run("items"); eq(s, ST.UNSURE); eq(Has(d, L["Spiel kennt den Gegenstand nicht"]), true)
        end)
        with({ C_Item = W.Item({ GetItemInfoInstant = false }) }, function()
            local s, d = Run("items"); eq(s, ST.MISSING); eq(Has(d, "C_Item.GetItemInfoInstant"), true)
        end)
    end)

    test("Selbsttest b): Taschen, Ausrüstungssets und GetItemCount mit Bank", function()
        local bag = { [0] = { [3] = { itemID = 6948, stackCount = 1, quality = 1, hyperlink = "|Hitem:6948|h", isLocked = false, hasNoValue = true } } }
        local cont = { GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
            GetContainerItemInfo = function(b, s) return bag[b] and bag[b][s] end,
            GetContainerNumFreeSlots = function() return 15, 0 end, UseContainerItem = function() error("nie benutzen") end,
            GetItemCooldown = function() return 0, 0, 1 end, GetContainerItemQuestInfo = function() return {} end,
            GetContainerItemEquipmentSetInfo = function() return false, "" end }
        local item = W.Item({ GetItemCount = function(_, bank) return bank and 2 or 1 end })
        with({ C_Container = cont, C_Item = item, NUM_BAG_SLOTS = 4 }, function()
            local s, d = Run("bags")
            eq(s, ST.OK, table.concat(d, " | "))
            eq(Has(d, (L["Ruhestein: %d in den Taschen, %d mit Bank"]):format(1, 2)), true)
            eq(Has(d, "GetContainerItemEquipmentSetInfo: false"), true)
            cont.GetContainerItemEquipmentSetInfo = nil
            s, d = Run("bags"); eq(s, ST.UNSURE); eq(Has(d, L["Quest-Gegenstände oder Ausrüstungssets erkennt GuildPride dann nicht"]), true)
            cont.GetContainerItemEquipmentSetInfo = function() return false end
            bag[0][3].hyperlink = nil
            s, d = Run("bags"); eq(s, ST.MISSING); eq(Has(d, (L["Feld fehlt: %s"]):format("hyperlink")), true)
            bag[0][3] = nil
            s, d = Run("bags"); eq(s, ST.UNSURE); eq(Has(d, L["Taschen leer – nichts zu prüfen"]), true)
            item.GetItemCount = function(_, bank) if bank ~= nil then error("zu viele Argumente") end return 1 end
            s = Run("bags"); eq(s, ST.MISSING, "Bank-Parameter geht nicht")
        end)
        with({ C_Container = { GetContainerNumSlots = function() return 16 end } }, function()
            local s, d = Run("bags"); eq(s, ST.MISSING); eq(Has(d, "C_Container.GetContainerItemInfo"), true)
        end)
    end)

    test("Selbsttest c): Wochenreset – vorhanden, in einer Woche, sonst Montag 0 Uhr", function()
        with({ C_DateAndTime = false }, function()
            local s, d = Run("weekly"); eq(s, ST.MISSING); eq(Has(d, L["ohne die Funktion rechnet GuildPride mit Montag 0 Uhr (UTC)"]), true)
        end)
        local left = 3600
        with({ C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return left end } }, function()
            local s, d = Run("weekly"); eq(s, ST.OK, table.concat(d, " | "))
            left = 0; eq((Run("weekly")), ST.MISSING)
            left = 8 * 86400; eq((Run("weekly")), ST.MISSING)
            left = "x"; eq((Run("weekly")), ST.UNSURE)
        end)
    end)

    test("Selbsttest d): Ruhestein – Ereignis, Bindeort, Abklingzeit, Zauber 8690; nur gelesen", function()
        local registered = {}
        local oldProbe = ST.probe
        ST.probe = { RegisterEvent = function(_, e) if W.unknownEvents[e] then error("unknown event") end registered[e] = true end,
                     UnregisterEvent = function(_, e) registered[e] = nil end, RegisterUnitEvent = function() end }
        local spell = 8690
        local ok, err = pcall(with, {
            GetBindLocation = function() return "Goldhain" end,
            C_Container = { GetItemCooldown = function() return 0, 0, 1 end },
            C_Item = W.Item({ GetItemCount = function() return 1 end, GetItemSpell = function() return "Ruhestein", spell end }),
            C_Spell = { GetSpellInfo = function(id) return { name = "Ruhestein", spellID = id } end },
        }, function()
            local s, d = Run("hearth")
            eq(s, ST.OK, table.concat(d, " | "))
            eq(next(registered), nil, "Ereignis gleich wieder abgemeldet")
            eq(Has(d, (L["Bindeort: %s"]):format("Goldhain")), true)
            spell = 1234
            s, d = Run("hearth"); eq(s, ST.MISSING); eq(Has(d, (L["Zauber des Ruhesteins: %s (erwartet 8690)"]):format("1234")), true)
            spell = 8690
            W.unknownEvents.HEARTHSTONE_BOUND = true
            s, d = Run("hearth"); eq(s, ST.MISSING); eq(Has(d, L["Ereignis HEARTHSTONE_BOUND lässt sich nicht registrieren"]), true)
            W.unknownEvents.HEARTHSTONE_BOUND = nil
            GetBindLocation = function() return "" end
            s = Run("hearth"); eq(s, ST.UNSURE, "kein Bindeort")
        end)
        ST.probe = oldProbe
        if not ok then error(err, 0) end
    end)

    test("Selbsttest e): Karte – Achsen von GetWorldPosFromMapPos wie UnitPosition, Rückweg, ohne Position UNSICHER", function()
        local ux, uy, pos = -8950, 425, Vec(0.5, 0.25)
        local map = { GetBestMapForUnit = function() return 1429 end,
            GetPlayerMapPosition = function() return pos end,
            GetWorldPosFromMapPos = function(_, v) return 0, Vec(-9000 + v.x * 100, 400 + v.y * 100) end,
            GetMapPosFromWorldPos = function(_, v, m) return m, Vec((v.x + 9000) / 100, (v.y - 400) / 100) end }
        with({ C_Map = map, CreateVector2D = Vec, UnitPosition = function() return ux, uy, 0, 0 end }, function()
            local s, d = Run("map")
            eq(s, ST.OK, table.concat(d, " | ")); eq(Has(d, L["Achsen wie angenommen"]), true)
            ux, uy = 425, -8950
            s, d = Run("map"); eq(s, ST.MISSING); eq(Has(d, L["Achsen vertauscht – Reisezeit und Dungeon-Position rechnen falsch"]), true)
            ux, uy = 0, 0
            s = Run("map"); eq(s, ST.UNSURE)
            pos = nil
            s, d = Run("map"); eq(s, ST.UNSURE); eq(Has(d, L["keine Position (Dungeon oder Ladebildschirm?) – draußen wiederholen"]), true)
        end)
        with({ C_Map = map, CreateVector2D = false }, function()
            eq((Run("map")), ST.MISSING)
        end)
    end)

    test("Selbsttest f): Flugkarte – Funktionen da; offen: Flugpunkte erkannt; zu: UNSICHER", function()
        local num = 0
        local oldFlight, oldData = ns.Flight, ns.FlightData
        ns.FlightData = { nodes = { [2] = { 0, 1, 1, "Stormwind" }, [6] = { 0, 2, 2, "Ironforge" } } }
        ns.Flight = { SlotIDs = function() return { [1] = 2, [2] = 6 } end, Chain = function() return { 2, 6 } end }
        local ok, err = pcall(with, { NumTaxiNodes = function() return num end, TaxiNodeName = function() return "Stormwind" end,
            TaxiNodeGetType = function(slot) return slot == 1 and "CURRENT" or "REACHABLE" end, GetNumRoutes = function() return 1 end,
            TaxiGetNodeSlot = function() return 1 end, UnitOnTaxi = function() return false end, TakeTaxiNode = function() error("nie fliegen") end,
            GetTaxiMapID = function() return 1415 end, C_TaxiMap = { GetAllTaxiNodes = function() return {} end } }, function()
            local s, d = Run("taxi")
            eq(s, ST.UNSURE); eq(Has(d, L["Flugkarte nicht offen – am Flugmeister wiederholen für den vollen Test"]), true)
            num = 2
            s, d = Run("taxi"); eq(s, ST.OK, table.concat(d, " | ")); eq(Has(d, (L["%d von %d Flugpunkten erkannt"]):format(2, 2)), true)
            ns.Flight.SlotIDs = function() return {} end
            s = Run("taxi"); eq(s, ST.MISSING, "kein Flugpunkt erkannt")
            TaxiNodeName = nil
            s, d = Run("taxi"); eq(s, ST.MISSING); eq(Has(d, "TaxiNodeName"), true)
        end)
        ns.Flight, ns.FlightData = oldFlight, oldData
        if not ok then error(err, 0) end
    end)

    test("Selbsttest g): Gruppe, Rollen, Talente – beide Formen von GetTalentTabInfo", function()
        local era = true
        with({ GetNumGroupMembers = function() return 0 end, IsInGroup = function() return false end, IsInRaid = function() return false end,
            UnitIsGroupLeader = function() return false end, UnitIsGroupAssistant = function() return false end, UnitFullName = function() return "Tester", "" end,
            UnitClass = function() return "Krieger", "WARRIOR" end, UnitExists = function() return false end, GetInventoryItemDurability = function() return 1, 1 end,
            C_PartyInfo = { InviteUnit = function() error("nie einladen") end }, GetNumTalentTabs = function() return 3 end,
            GetTalentTabInfo = function(i)
                local pts = ({ 5, 0, 31 })[i]
                if era then return "Baum" .. i, "icon", pts end
                return 100 + i, "Baum" .. i, "Text", "icon", pts
            end, GetSpecialization = false }, function()
            local s, d = Run("group")
            eq(s, ST.OK, table.concat(d, " | ")); eq(Has(d, "GetTalentTabInfo: 1:5 2:0 3:31"), true)
            eq(Has(d, (L["Rolle aus Talenten: %s"]):format("T")), true, "Krieger, Schutz")
            era = false
            s, d = Run("group"); eq(s, ST.OK); eq(Has(d, "3:id 31"), true)
            GetTalentTabInfo = nil
            s = Run("group"); eq(s, ST.UNSURE, "Rolle nur aus der Klasse")
            GetNumGroupMembers = nil
            s = Run("group"); eq(s, ST.MISSING)
        end)
    end)

    test("Selbsttest h): Addon-Nachrichten im Kanal – nur gefragt, nichts gesendet", function()
        local sent = 0
        local oldWatch, oldData, oldPublic = ns.ChannelWatch, ns.DataChannelId, ns.PublicChannelId
        ns.ChannelWatch = { stats = { heard = 4 } }
        ns.DataChannelId, ns.PublicChannelId = function() return 5 end, function() return 6 end
        local ok, err = pcall(with, { C_ChatInfo = { SendAddonMessage = function() sent = sent + 1 end, RegisterAddonMessagePrefix = function() end,
                IsAddonMessagePrefixRegistered = function() return true end, InChatMessagingLockdown = function() return false end },
            JoinTemporaryChannel = function() error("nie beitreten") end, GetChannelName = function() return 0 end,
            Enum = { SendAddonMessageResult = { Success = 0 } } }, function()
            local s, d = Run("chat")
            eq(s, ST.OK, table.concat(d, " | ")); eq(sent, 0, "nichts gesendet")
            eq(Has(d, (L["Kanäle: Gilde %d, offen %d"]):format(5, 6)), true)
            ns.ChannelWatch.stats.heard = 0
            s, d = Run("chat"); eq(s, ST.UNSURE); eq(Has(d, L["noch keine Kanal-Nachricht empfangen – in ein paar Minuten wiederholen"]), true)
            C_ChatInfo.IsAddonMessagePrefixRegistered = function() return false end
            eq((Run("chat")), ST.MISSING, "Präfix fehlt")
            C_ChatInfo.SendAddonMessage = nil
            s, d = Run("chat"); eq(s, ST.MISSING); eq(Has(d, "C_ChatInfo.SendAddonMessage"), true)
        end)
        ns.ChannelWatch, ns.DataChannelId, ns.PublicChannelId = oldWatch, oldData, oldPublic
        if not ok then error(err, 0) end
    end)

    test("Selbsttest i): neue Funktionen geladen, Einstiegsfunktionen da, Lese-Probe läuft", function()
        local s, d = Run("modules")
        eq(s, ST.OK, table.concat(d, " | "))
        for _, name in ipairs({ "Planner", "BagClean", "LevelRoute", "Travel", "Upgrades", "AH-Verlauf", "Weekly", "RoleCheck", "Review" }) do
            eq(Has(d, name .. ": ok"), true, name)
        end
        local oldReview, oldRoute = ns.Review, ns.LevelRoute.Plan
        ns.Review = nil
        s, d = Run("modules"); eq(s, ST.MISSING); eq(Has(d, (L["%s: nicht geladen"]):format("Review")), true)
        ns.Review = oldReview
        ns.LevelRoute.Plan = nil
        s, d = Run("modules"); eq(s, ST.MISSING); eq(Has(d, (L["%s: fehlt %s"]):format("LevelRoute", "Plan")), true)
        ns.LevelRoute.Plan = oldRoute
        local oldColors = ns.Travel.Colors
        ns.Travel.Colors = function() error("kaputt") end
        s, d = Run("modules"); eq(s, ST.MISSING); eq(Has(d, "kaputt"), true)
        ns.Travel.Colors = oldColors
        local oldWanted = GuildPrideDB.yearReview
        GuildPrideDB.yearReview = false
        s, d = Run("modules"); eq(s, ST.OK); eq(Has(d, "Review: ok (" .. L["aus"] .. ")"), true)
        GuildPrideDB.yearReview = oldWanted
    end)

    test("Selbsttest j): gespeicherte Daten – Schlüssel von GuildPrideDB und GuildPrideAHDB, ungewöhnlich groß = UNSICHER", function()
        fakeDB(function()
            local s, d = Run("saved")
            eq(s, ST.OK); eq(d[1], (L["GuildPrideDB: %d Schlüssel · GuildPrideAHDB: %d Schlüssel"]):format(4, 1))
            M.SV_WARN = 10
            s, d = Run("saved"); eq(s, ST.UNSURE); eq(Has(d, L["ungewöhnlich groß"]), true)
            M.SV_WARN, M.COUNT_CAP = 1000, 3
            eq((Run("saved")), ST.UNSURE, "Zählung abgebrochen")
        end)
    end)

    test("Selbsttest: /gp selbsttest zeigt den Bericht zum Kopieren, nichts hängt", function()
        local shown, said, oldCopy, oldPrint = nil, nil, ns.ShowCopy, ns.Print
        ns.ShowCopy = function(head, text) shown = { head, text } end
        ns.Print = function(s) said = s end
        local ok, err = pcall(function()
            eq(ns.RunCommand("selbsttest"), true)
            eq(shown and shown[1], L["Selbsttest – alles markieren, kopieren und uns schicken"])
            for _, c in ipairs(ST.checks) do eq(shown[2]:find("] " .. c[1] .. " – ", 1, true) ~= nil, true, c[1]) end
            eq(said:find("OK", 1, true) ~= nil, true)
            shown = nil
            eq(ns.RunCommand("selftest"), true); eq(shown ~= nil, true, "englischer Befehl")
        end)
        ns.ShowCopy, ns.Print = oldCopy, oldPrint
        if not ok then error(err, 0) end
    end)

    test("Selbsttest und Leistung: jeder neue Text hat eine englische Übersetzung", function()
        local EN, oldLocale = {}, GetLocale
        GetLocale = function() return "enUS" end
        local ok, err = pcall(function() assert(loadfile("Locale/GuildPrideLocale.lua"))("GuildPrideForever", EN) end)
        GetLocale = oldLocale
        eq(ok, true, tostring(err))
        local missing = {}
        for _, path in ipairs({ "Dev/GuildPrideSelfTest.lua", "Dev/GuildPrideMonitor.lua" }) do
            local f = assert(io.open(path, "rb"))
            local text = f:read("*a")
            f:close()
            for key in text:gmatch('L%["(.-)"%]') do
                if not EN.HasEnglish(key) then missing[#missing + 1] = key end
            end
        end
        for _, w in ipairs(M.WATCH) do if not EN.HasEnglish(w[3]) then missing[#missing + 1] = w[3] end end
        for _, key in ipairs({ "Trank", "Elixier", "Essen/Trinken", "FEHLT", "UNSICHER",
            "Leistung: einmal im Chat warnen, wenn GuildPride über 50 ms am Stück rechnet oder sehr viel speichert (/gp leistung)",
            "Selbsttest: liefert das Spiel, was GuildPride braucht?", "Leistung: die teuersten Rechnungen und gespeicherten Daten" }) do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        eq(#missing, 0, "ohne Englisch: " .. table.concat(missing, " | "))
        eq(ns.DEFAULTS.perfWarn, true, "Warnung ab Werk an")
        local found
        for _, o in ipairs(ns.SettingOptions or {}) do if o.key == "perfWarn" then found = true end end
        eq(found ~= nil or ns.SettingOptions == nil, true, "Schalter in den Einstellungen")
        local cmds = {}
        for _, c in ipairs(ns.Search and ns.Search.COMMANDS or {}) do cmds[c[1]] = true end
        eq(ns.Search == nil or (cmds.selbsttest and cmds.leistung) == true, true, "in /gp hilfe und der Suche")
    end)
end
