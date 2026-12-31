-- Tests: Ausnahmeliste fürs Verkaufen, Pausen-Erinnerung, Reittiere und Haustiere, Namens-Hinweis,
-- Ausrüstungssets, „Wo liegt X?“ und Löschen im Messenger – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideCollection.lua")
    W.Load("GuildPrideSets.lua")
    W.Load("GuildPrideItemFinder.lua")
    if not ns.Whisper then W.Load("GuildPrideWhisper.lua") end
    local Q, C, S, F = ns.QoL, ns.Collection, ns.Sets, ns.ItemFinder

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

    test("Plunder: Ausnahmeliste lässt Gegenstände liegen, ohne Liste wie bisher", function()
        local items = {
            { bag = 0, slot = 1, quality = 0, price = 10, count = 1, itemID = 100 },
            { bag = 0, slot = 2, quality = 0, price = 20, count = 1, itemID = 200 },
        }
        local list, total = Q.JunkList(items, { [100] = "Krempel" })
        eq(#list, 1); eq(list[1].itemID, 200); eq(total, 20)
        eq(#Q.JunkList(items, nil), 2, "ohne Liste")
    end)

    test("/gp behalten: Gegenstand merken, Liste ordnen, per Klick wieder freigeben", function()
        local old = GuildPrideDB.sellKeep
        GuildPrideDB.sellKeep = nil
        local link = "|cff9d9d9d|Hitem:100::::::::20:::::|h[Grauer Krempel]|h|r"
        local id, name = Q.KeepParse(link)
        eq(id, 100); eq(name, "Grauer Krempel")
        eq(Q.KeepParse("kein Link"), nil)
        Capture(function() Q.KeepCommand(link) end)
        eq(GuildPrideDB.sellKeep[100], "Grauer Krempel")
        Capture(function() Q.KeepCommand("|Hitem:101::::|h[Kiste]|h") end)
        Q.KeepRefresh()
        eq(GuildPrideDB.sellKeep[101], "Kiste", "zweiter Gegenstand")
        -- die Liste ist nach Name geordnet: Grauer Krempel zuerst, dann Kiste
        local out = Capture(function() Q.KeepRemoveAt(2) end)
        eq(GuildPrideDB.sellKeep[101], nil, "Kiste ist weg"); eq(GuildPrideDB.sellKeep[100], "Grauer Krempel")
        eq(out[1]:find("Kiste", 1, true) ~= nil, true, "Meldung nennt den Gegenstand")
        local usage = Capture(function() Q.KeepCommand("kein Gegenstand") end)
        eq(usage[1]:find("/gp behalten", 1, true) ~= nil, true, "ohne Link: Hilfe")
        -- ohne Fenster: die Liste als Zeilen
        local oldWin = ns.ListWindow
        ns.ListWindow = nil
        local shown = Capture(function() Q.KeepCommand("") end)
        ns.ListWindow = oldWin
        eq(shown[1]:find("Grauer Krempel", 1, true) ~= nil, true, "Liste nennt den Gegenstand")
        Q.KeepRemoveAt(1)
        eq(GuildPrideDB.sellKeep, nil, "leer: ganz weg")
        GuildPrideDB.sellKeep = old
    end)

    test("Pausen-Erinnerung: Zeile nach zwei Stunden am Stück, Abwesend setzt neu, nur mit Schalter", function()
        local oldTime, oldAfk, oldOpt = GetTime, UnitIsAFK, GuildPrideDB.playBreak
        local t, afk = 1000, false
        GetTime = function() return t end
        UnitIsAFK = function() return afk end
        local ok, err = pcall(function()
            GuildPrideDB.playBreak = true
            eq(Q.BreakDue(7200, 0, Q.BREAK_SEC), true); eq(Q.BreakDue(7199, 0, Q.BREAK_SEC), false)
            eq(Q.BreakDue(nil, 0, Q.BREAK_SEC), false, "ohne Zeit nichts")
            Q.BreakTick()                                                   -- startet die Zeit
            t = 1000 + 7199
            eq(#Capture(function() Q.BreakTick() end), 0, "noch nicht")
            t = 1000 + 7200
            eq(#Capture(function() Q.BreakTick() end), 1, "nach zwei Stunden")
            t = 1000 + 7200 + 60; afk = true
            eq(#Capture(function() Q.BreakTick() end), 0, "abwesend: keine Zeile")
            afk = false; t = t + 7199
            eq(#Capture(function() Q.BreakTick() end), 0, "Zeit ab der Abwesenheit neu")
            t = t + 1
            eq(#Capture(function() Q.BreakTick() end), 1, "wieder zwei Stunden")
            GuildPrideDB.playBreak = false; t = t + 99999
            eq(#Capture(function() Q.BreakTick() end), 0, "Schalter aus: still")
        end)
        GetTime, UnitIsAFK, GuildPrideDB.playBreak = oldTime, oldAfk, oldOpt
        if not ok then error(err, 0) end
    end)

    test("Reittiere: fehlende nach Name sortiert, Quelle nur wenn das Spiel eine nennt", function()
        local oldM, oldP = C_MountJournal, C_PetJournal
        local names, got = { "Zebra", "Apfel", "Birne", "Maus" }, { true, false, true, false }
        C_MountJournal = {
            GetMountIDs = function() return { 1, 2, 3, 4 } end,
            -- Rückgaben wie im Spiel: Name, Zauber, Symbol, aktiv, nutzbar, Quelle, Favorit, Fraktion, Fraktion-Nr., ausblenden, gesammelt, Nummer
            GetMountInfoByID = function(id)
                return names[id], 0, 0, false, true, 1, false, nil, nil, false, got[id], id
            end,
            -- Rückgaben: Anzeige, Beschreibung, Quelle, …
            GetMountInfoExtraByID = function(id)
                if id == 2 then return 0, "", "|cffffd000Drop|r: Schlossvorhaben", false, 0, 0 end
                return 0, "", nil, false, 0, 0
            end,
        }
        C_PetJournal = { GetNumPets = function() return 10, 3 end }
        local ok, err = pcall(function()
            local list = C.ReadMounts()
            eq(#list, 4)
            local miss = C.Missing(list)
            eq(#miss, 2); eq(miss[1].name, "Apfel"); eq(miss[2].name, "Maus")
            eq(miss[1].source, "Drop: Schlossvorhaben", "Farbcodes weg"); eq(miss[2].source, nil)
            local owned, total = C.PetCount()
            eq(owned, 3); eq(total, 10)
            local text = C.Text(list, owned, total)
            eq(text:find("Reittiere: 2 von 4 gesammelt", 1, true) ~= nil, true)
            eq(text:find("  Apfel – Drop: Schlossvorhaben", 1, true) ~= nil, true)
            eq(text:find("\n  Maus", 1, true) ~= nil, true, "ohne Quelle nur der Name")
            eq(text:find("Haustiere: 3 von 10 gesammelt", 1, true) ~= nil, true)
        end)
        C_MountJournal, C_PetJournal = oldM, oldP
        if not ok then error(err, 0) end
    end)

    test("Reittiere und Haustiere: ohne Spiel-Liste ehrlich sagen, was fehlt", function()
        local oldM, oldP = C_MountJournal, C_PetJournal
        C_MountJournal, C_PetJournal = {}, {}   -- leer: das Spiel meldet diese Listen nicht
        local ok, err = pcall(function()
            eq(C.ReadMounts(), nil); eq(C.PetCount(), nil)
            local text = C.Text(nil, nil, nil)
            eq(text:find("nicht verfügbar", 1, true) ~= nil or text:find("not available", 1, true) ~= nil, true)
        end)
        C_MountJournal, C_PetJournal = oldM, oldP
        if not ok then error(err, 0) end
    end)

    test("Namens-Hinweis: ganzes Wort, ohne Groß und Klein; eigene Zeilen nie; höchstens alle 10 Sekunden", function()
        eq(Q.NameIn("Hallo Anna, wie gehts", "Anna"), true)
        eq(Q.NameIn("Annabelle ist da", "Anna"), false, "nur ganze Wörter")
        eq(Q.NameIn("hi ANNA!", "anna"), true)
        eq(Q.NameIn("Anna-Bert", "Anna"), true, "Bindestrich trennt")
        eq(Q.NameIn("", "anna"), false); eq(Q.NameIn("Anna", ""), false)
        local oldMe, oldOpt, oldSound, oldTime = ns.Me, GuildPrideDB.nameAlert, GuildPrideDB.sound, GetTime
        local t = 5000
        GetTime = function() return t end
        ns.Me = function() return "Anna Beispiel" end
        GuildPrideDB.nameAlert, GuildPrideDB.sound = true, nil
        local ok, err = pcall(function()
            eq(#Capture(function() Q.NameHint("CHAT_MSG_GUILD", "Anna ist da", "Bert") end), 1, "genannt")
            eq(#Capture(function() Q.NameHint("CHAT_MSG_GUILD", "Anna schon wieder", "Bert") end), 0, "zu schnell")
            eq(#Capture(function() Q.NameHint("CHAT_MSG_GUILD", "Anna ist da", "Anna Beispiel") end), 0, "eigene Zeile")
            eq(#Capture(function() Q.NameHint("CHAT_MSG_WHISPER", "Anna", "Bert") end), 0, "Flüstern nicht hier")
            t = t + 10
            eq(#Capture(function() Q.NameHint("CHAT_MSG_PARTY", "Anna, komm", "Carl") end), 1, "nach zehn Sekunden")
            GuildPrideDB.nameAlert = false; t = t + 60
            eq(#Capture(function() Q.NameHint("CHAT_MSG_PARTY", "Anna", "Carl") end), 0, "Schalter aus")
        end)
        ns.Me, GuildPrideDB.nameAlert, GuildPrideDB.sound, GetTime = oldMe, oldOpt, oldSound, oldTime
        if not ok then error(err, 0) end
    end)

    test("Ausrüstungssets: Liste, eindeutiger Name, schon angelegt, Hinweis ohne Schnittstelle", function()
        local used = nil
        local fake = {
            GetEquipmentSetIDs = function() return { 7, 3 } end,
            GetEquipmentSetInfo = function(id)
                if id == 7 then return "Tank", 0, 7, false end
                return "Heiler", 0, 3, true
            end,
            UseEquipmentSet = function(id) used = id end,
        }
        With({ C_EquipmentSet = fake }, function()
            local list = S.List()
            eq(#list, 2); eq(list[1].name, "Heiler"); eq(list[1].equipped, true)
            eq(S.Find(list, "tank").id, 7, "ohne Groß und Klein")
            eq(S.Find(list, "He").id, 3, "eindeutiger Anfang")
            eq(S.Find(list, "x"), nil); eq(S.Find(list, ""), nil)
            Capture(function() S.Command("Tank") end)
            eq(used, 7, "angelegt")
            used = nil
            local out = Capture(function() S.Command("Heiler") end)
            eq(used, nil, "schon angelegt: nichts"); eq(out[1]:find("Heiler", 1, true) ~= nil, true)
            local listed = Capture(function() S.Command("") end)
            eq(listed[1]:find("Tank", 1, true) ~= nil, true, "Liste nennt beide")
        end)
        With({ C_EquipmentSet = {} }, function()
            eq(S.List(), nil)
            local out = Capture(function() S.Command("Tank") end)
            eq(out[1] ~= nil, true, "meldet sich")
        end)
    end)

    test("Wo liegt X?: Taschen merken, suchen (Teil, ohne Groß und Klein), Stand in Worten", function()
        local oldOpt, oldLocs, oldMe = GuildPrideDB.itemFind, GuildPrideDB.itemLocs, ns.Me
        GuildPrideDB.itemFind, GuildPrideDB.itemLocs = true, nil
        ns.Me = function() return "Anna Beispiel" end
        local fake = {
            GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
            GetContainerItemInfo = function(bag, slot)
                if bag == 0 and slot == 1 then
                    return { itemID = 2589, stackCount = 5, hyperlink = "|cffffffff|Hitem:2589::::|h[Leinenstoff]|h|r" }
                end
                return nil
            end,
        }
        local ok, err = pcall(function()
            With({ C_Container = fake, NUM_BAG_SLOTS = 4 }, function() F.Save("bags") end)
            eq(GuildPrideDB.itemLocs.chars["Anna Beispiel"].bags.items[2589], 5)
            eq(GuildPrideDB.itemLocs.names[2589], "Leinenstoff")
            local rows = F.Search(GuildPrideDB.itemLocs.chars, GuildPrideDB.itemLocs.names, "LEIN")
            eq(#rows, 1); eq(rows[1].count, 5); eq(rows[1].where, "bags")
            eq(#F.Search(GuildPrideDB.itemLocs.chars, GuildPrideDB.itemLocs.names, "Seide"), 0)
            eq(F.Ago(120), "vor 2 Min.", "Minuten"); eq(F.Ago(7200), "vor 2 Std.", "Stunden")
            eq(F.Ago(3 * 86400), "vor 3 Tagen", "Tage")
            local out = Capture(function() F.Command("leinen") end)
            eq(out[1]:find("5 × Leinenstoff", 1, true) ~= nil, true)
            eq(out[1]:find("Anna Beispiel", 1, true) ~= nil, true)
            local none = Capture(function() F.Command("Seide") end)
            eq(none[1]:find("Seide", 1, true) ~= nil, true, "nichts gefunden")
            GuildPrideDB.itemFind = false
            eq(#Capture(function() F.Command("leinen") end), 1, "Schalter aus: ein Hinweis")
        end)
        ns.Me = oldMe
        GuildPrideDB.itemFind, GuildPrideDB.itemLocs = oldOpt, oldLocs
        if not ok then error(err, 0) end
    end)

    test("Messenger: alle Flüsterunterhaltungen auf einmal löschen", function()
        local oldWhispers = GuildPrideDB.whispers
        GuildPrideDB.whispers = nil
        local Wh = ns.Whisper
        eq(Wh.HasAny(), false, "am Anfang leer")
        Wh.Add("Bert", "hallo", false)
        Wh.Add("Carl", "du", true)
        eq(Wh.HasAny(), true)
        eq(Wh.DeleteAll(), 2, "zwei Unterhaltungen")
        eq(#Wh.Conversations(), 0, "alle weg"); eq(Wh.UnreadTotal(), 0)
        eq(Wh.DeleteAll(), 0, "nichts mehr zu löschen")
        GuildPrideDB.whispers = oldWhispers
    end)
end
