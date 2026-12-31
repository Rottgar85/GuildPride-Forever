-- Tests: Ruhezeit, Schnellantworten, Instanzsperren unter „Heute“, Taschen aufräumen,
-- Stufenfoto, Errungenschaften und Aussehen – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Lockouts then W.Load("GuildPrideLockouts.lua") end
    if not ns.Supplies then W.Load("GuildPrideSupplies.lua") end
    if not ns.QoL then W.Load("GuildPrideQoL.lua") end
    if not ns.QuickReplies then W.Load("GuildPrideMessengerUI.lua") end
    local Q = ns.QoL

    -- Ausgaben von ns.Print einsammeln, danach alles zurück (auch nach einem Fehler)
    local function Capture(fn)
        local out, old = {}, ns.Print
        ns.Print = function(s) out[#out + 1] = tostring(s) end
        local ok, err = pcall(fn)
        ns.Print = old
        if not ok then error(err, 0) end
        return out
    end

    -- Globale für einen Test setzen, danach alles zurück
    local function With(globals, fn)
        local keys, old = {}, {}
        for k, v in pairs(globals) do keys[#keys + 1] = k; old[k] = { rawget(_G, k) }; rawset(_G, k, v) end
        local ok, err = pcall(fn)
        for _, k in ipairs(keys) do rawset(_G, k, old[k][1]) end
        if not ok then error(err, 0) end
    end

    test("Ruhezeit: 22 bis 7 Uhr, auch über Mitternacht; gleiche Stunden heißen aus", function()
        eq(ns.QuietAt(23, 22, 7), true); eq(ns.QuietAt(0, 22, 7), true); eq(ns.QuietAt(6, 22, 7), true)
        eq(ns.QuietAt(22, 22, 7), true, "22 Uhr gehört dazu")
        eq(ns.QuietAt(7, 22, 7), false, "7 Uhr nicht mehr")
        eq(ns.QuietAt(12, 22, 7), false)
        eq(ns.QuietAt(10, 9, 11), true); eq(ns.QuietAt(11, 9, 11), false)
        eq(ns.QuietAt(13, 13, 13), false, "gleiche Stunden: aus")
        eq(ns.QuietAt(nil, 22, 7), false, "ohne Stunde nichts")
    end)

    test("Ruhezeit: Warntöne schweigen nur mit Schalter und nur nachts", function()
        local old = { sound = GuildPrideDB.sound, quiet = GuildPrideDB.quietHours, from = GuildPrideDB.quietFrom,
            to = GuildPrideDB.quietTo, hour = ns.NowHour }
        GuildPrideDB.sound, GuildPrideDB.quietFrom, GuildPrideDB.quietTo = true, 22, 7
        ns.NowHour = function() return 23 end
        GuildPrideDB.quietHours = false
        eq(ns.SoundOn(), true, "Schalter aus: Ton geht auch nachts")
        eq(ns.InQuiet(), false)
        GuildPrideDB.quietHours = true
        eq(ns.InQuiet(), true)
        eq(ns.SoundOn(), false, "nachts still")
        ns.NowHour = function() return 12 end
        eq(ns.SoundOn(), true, "mittags wieder")
        GuildPrideDB.sound = false
        eq(ns.SoundOn(), false, "Sounds aus")
        GuildPrideDB.sound, GuildPrideDB.quietHours = old.sound, old.quiet
        GuildPrideDB.quietFrom, GuildPrideDB.quietTo, ns.NowHour = old.from, old.to, old.hour
    end)

    test("/gp ruhe: zeigt, setzt und lehnt unsinnige Stunden ab", function()
        local old = { from = GuildPrideDB.quietFrom, to = GuildPrideDB.quietTo, on = GuildPrideDB.quietHours }
        GuildPrideDB.quietHours = false
        local shown = Capture(function() Q.QuietCommand("") end)
        eq(shown[1]:find("22", 1, true) ~= nil, true, "Standard 22")
        eq(shown[1]:find("aus", 1, true) ~= nil, true, "ist aus")
        local set = Capture(function() Q.QuietCommand("23 6") end)
        eq(GuildPrideDB.quietFrom, 23); eq(GuildPrideDB.quietTo, 6)
        eq(set[1]:find("23", 1, true) ~= nil, true)
        eq(#set, 2, "Hinweis: der Schalter ist noch aus")
        eq(#Capture(function() Q.QuietCommand("24 1") end), 1, "Stunde 24 ist zu viel")
        eq(GuildPrideDB.quietFrom, 23, "unverändert")
        eq(#Capture(function() Q.QuietCommand("abc") end), 1, "Hilfe")
        GuildPrideDB.quietFrom, GuildPrideDB.quietTo, GuildPrideDB.quietHours = old.from, old.to, old.on
    end)

    test("Schnellantworten: Standard, hinzufügen, entfernen und die Grenze von vier", function()
        local old = GuildPrideDB.quickReplies
        GuildPrideDB.quickReplies = nil
        eq(#ns.QuickReplies(), 3, "Standard sind drei")
        Capture(function() ns.RunCommand("antwort Bis später") end)
        eq(#GuildPrideDB.quickReplies, 4, "drei Standard plus eine neue")
        eq(GuildPrideDB.quickReplies[4], "Bis später")
        local full = Capture(function() ns.RunCommand("antwort Noch eine") end)
        eq(#GuildPrideDB.quickReplies, 4, "Grenze: vier")
        eq(full[1]:find("Höchstens", 1, true) ~= nil, true)
        Capture(function() ns.RunCommand("antwort weg 1") end)
        eq(#GuildPrideDB.quickReplies, 3)
        eq(GuildPrideDB.quickReplies[1], "Im Kampf, ich melde mich gleich.", "Nummern rutschen nach")
        eq(#Capture(function() ns.RunCommand("antwort weg 9") end), 1, "keine Nummer 9")
        eq(#GuildPrideDB.quickReplies, 3)
        eq(#Capture(function() ns.RunCommand("antwort " .. ("x"):rep(61)) end), 1, "zu lang")
        eq(#GuildPrideDB.quickReplies, 3)
        GuildPrideDB.quickReplies = old
    end)

    test("Instanzsperren: Zeile mit Schwierigkeit, Bossen und Reset; Schalter aus heißt keine Zeile", function()
        local saves = {
            { "Schattenlabyrinth", 1, 18000, 2, true, false, 0, false, 5, "Heroisch", 6, 2 },
            { "Kloster", 2, 900, 1, true, false, 0, false, 5, "Normal", 0, 0 },
        }
        local old = GuildPrideDB.lockInfo
        With({ GetNumSavedInstances = function() return #saves end,
               GetSavedInstanceInfo = function(i) return unpack(saves[i]) end }, function()
            local list = ns.Lockouts.Read()
            eq(#list, 2); eq(list[1].name, "Schattenlabyrinth"); eq(list[1].difficulty, "Heroisch")
            eq(list[1].done, 2); eq(list[1].total, 6)
            local line = ns.Lockouts.Line(list[1])
            eq(line:find("Instanzsperre: Schattenlabyrinth", 1, true) ~= nil, true)
            eq(line:find("2 von 6 Bossen besiegt", 1, true) ~= nil, true)
            eq(line:find("Reset in", 1, true) ~= nil, true)
            local rows = {}
            ns.Lockouts.TodayRows(function(t) rows[#rows + 1] = t end)
            eq(#rows, 2, "beide Sperren unter Heute")
            GuildPrideDB.lockInfo = false
            rows = {}
            ns.Lockouts.TodayRows(function(t) rows[#rows + 1] = t end)
            eq(#rows, 0, "Schalter aus")
        end)
        GuildPrideDB.lockInfo = old
        local none = ns.Lockouts.Read()
        eq(none == nil or #none == 0, true, "ohne Spiel-Liste nichts")
    end)

    test("Taschen aufräumen: nie im Kampf, meldet fehlende Schnittstelle, Knopf nur mit Schalter", function()
        local sorted = 0
        With({ C_Container = { SortBags = function() sorted = sorted + 1 end },
               InCombatLockdown = function() return true end }, function()
            local out = Capture(function() ns.RunCommand("aufraeumen") end)
            eq(sorted, 0, "im Kampf nicht")
            eq(out[1]:find("Kampf", 1, true) ~= nil, true)
        end)
        With({ C_Container = { SortBags = function() sorted = sorted + 1 end },
               InCombatLockdown = function() return false end }, function()
            Capture(function() ns.RunCommand("aufraeumen") end)
            eq(sorted, 1, "außerhalb des Kampfes geht es")
        end)
        With({ C_Container = {}, InCombatLockdown = function() return false end }, function()
            local out = Capture(function() ns.RunCommand("aufraeumen") end)
            eq(out[1]:find("nicht verfügbar", 1, true) ~= nil, true, "Schnittstelle fehlt")
        end)
        local popups = {}
        local oldPopup = ns.Popup
        ns.Popup = function(which, text) popups[#popups + 1] = { which = which, text = text } end
        local oldBag = GuildPrideDB.bagSort
        With({ C_Container = { SortBags = function() end }, InCombatLockdown = function() return false end }, function()
            GuildPrideDB.bagSort = false
            eq(ns.Supplies.OfferSort(3), false, "Schalter aus: kein Knopf")
            GuildPrideDB.bagSort = true
            eq(ns.Supplies.OfferSort(3), true, "Schalter an: Knopf")
            eq(popups[1].which, "GUILDPRIDE_BAG_SORT")
            eq(popups[1].text:find("3", 1, true) ~= nil, true, "nennt die freien Plätze")
            eq(type(StaticPopupDialogs["GUILDPRIDE_BAG_SORT"].OnAccept), "function")
        end)
        ns.Popup = oldPopup
        GuildPrideDB.bagSort = oldBag
    end)

    test("Stufenfoto: nur mit Schalter, drei Sekunden nach dem Aufstieg", function()
        local shots, timer = 0, nil
        With({ Screenshot = function() shots = shots + 1 end,
               C_Timer = { After = function(sec, fn) timer = { sec = sec, fn = fn } end } }, function()
            GuildPrideDB.levelShot = false
            Q.LevelShot()
            eq(timer, nil, "aus: keine Zeit gestellt")
            GuildPrideDB.levelShot = true
            Q.LevelShot()
            eq(timer.sec, 3); eq(shots, 0, "erst nach der Zeit")
            timer.fn()
            eq(shots, 1, "ein Bild")
        end)
        GuildPrideDB.levelShot = nil
    end)

    test("Errungenschaften: fehlende nach Name, Gildenerfolge nicht gezählt", function()
        local cats = { 10, 20 }
        local data = {
            [10] = { { 1, "Zebra", 0, false, false }, { 2, "Apfel", 0, true, false }, { 3, "Gildenerfolg", 0, false, true } },
            [20] = { { 4, "Birne", 0, false, false } },
        }
        With({ GetCategoryList = function() return cats end,
               GetCategoryNumAchievements = function(c) return #data[c] end,
               GetAchievementInfo = function(c, i)
                   local r = data[c][i]
                   return r[1], r[2], r[3], r[4], nil, nil, nil, nil, nil, nil, nil, r[5]
               end }, function()
            local done, total, missing = ns.Collection.ReadAchievements()
            eq(done, 1); eq(total, 3, "ohne den Gildenerfolg")
            eq(#missing, 2); eq(missing[1], "Birne"); eq(missing[2], "Zebra")
            local text = ns.Collection.AchievementsText(done, total, missing)
            eq(text:find("1 von 3 erreicht", 1, true) ~= nil, true)
            eq(text:find("  Zebra", 1, true) ~= nil, true)
        end)
        local none = ns.Collection.ReadAchievements()
        eq(none == nil, true, "ohne Spiel-Liste nichts")
    end)

    test("Aussehen: je Kategorie gezählt, ohne Spiel-Liste nichts", function()
        local cats = { [1] = { name = "Rüstung" }, [2] = { name = "Waffen" } }
        local apps = { [1] = { [11] = { isCollected = true }, [12] = { isCollected = false } },
                       [2] = { [21] = { isCollected = true } } }
        With({ C_TransmogCollection = { GetCategoryInfo = function(c) return cats[c] end,
                                        GetCategoryAppearances = function(c) return apps[c] or {} end } }, function()
            local rows, done, total = ns.Collection.ReadAppearances()
            eq(#rows, 2); eq(done, 2); eq(total, 3)
            eq(rows[1].name, "Rüstung"); eq(rows[1].got, 1); eq(rows[1].n, 2)
            local text = ns.Collection.AppearancesText(rows, done, total)
            eq(text:find("Aussehen: 2 von 3 gesammelt", 1, true) ~= nil, true)
        end)
        eq(ns.Collection.ReadAppearances() == nil, true, "ohne Spiel-Liste nichts")
    end)
end
