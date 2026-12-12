-- Tests: Instanz-IDs und Resets (Dungeons/GuildPrideLockouts.lua) und gemeinsamer Unterbau
-- (Core/GuildPrideModules.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Store then W.Load("GuildPrideModules.lua") end
    if not ns.Instances then W.Load("GuildPrideInstances.lua") end
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    if not ns.Planner then W.Load("GuildPridePlanner.lua") end
    W.Load("GuildPrideLockouts.lua")
    local Lk, P, SEP = ns.Lockouts, ns.Planner, "\031"
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    local function last(kind)
        for i = #W.sent, 1, -1 do if W.sent[i].kind == kind then return W.sent[i] end end
    end

    -- Gespeicherte Instanzen wie GetSavedInstanceInfo sie liefert
    local SAVED
    local function lockouts(name, fn)
        test(name, function()
            local old = { GetNumSavedInstances, GetSavedInstanceInfo, GetSavedInstanceEncounterInfo, UnitLevel, UnitClass,
                GuildPrideDB.lockoutData, GuildPrideDB.twinkInfo, GuildPrideDB.lockoutShare, GuildPrideDB.lockoutRemind, ns.Print,
                C_DateAndTime, W.canMotd, W.roster, C_GuildInfo }
            W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 }, { "Ohne", 3 } }
            C_GuildInfo = { GuildRoster = function() end, GuildControlGetRankFlags = function(rankOrder) return { [9] = rankOrder <= 2 } end }
            W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
            SAVED = {
                { "Onyxias Hort", 77, 3 * 86400, 9, true, false, 0, true, 40, "40 Spieler", 1, 1,
                  bosses = { { "Onyxia", true } } },
                { "Hyjalgipfel", 78, 5 * 3600, 9, true, false, 0, true, 20, "20 Spieler", 5, 2,
                  bosses = { { "Eins", true }, { "Zwei", true }, { "Drei" }, { "Vier" }, { "Fünf" } } },
                { "Alter Eintrag", 1, 0, 9, false, false, 0, true, 40, "", 0, 0 },          -- abgelaufen
                { "Barrow Deeps", 79, 2 * 86400, 9, true, false, 0, true, 10, "10 Spieler", 0, 0 },
            }
            GetNumSavedInstances = function() return #SAVED end
            GetSavedInstanceInfo = function(i) local s = SAVED[i]; return unpack(s, 1, 12) end
            GetSavedInstanceEncounterInfo = function(i, j)
                local b = SAVED[i].bosses and SAVED[i].bosses[j]
                if b then return b[1], nil, b[2] == true, false end
            end
            UnitLevel = function() return 60 end
            UnitClass = function() return "Krieger", "WARRIOR" end
            C_DateAndTime = { GetSecondsUntilDailyReset = function() return 3600 end, GetSecondsUntilWeeklyReset = function() return 2 * 86400 end }
            local said = {}
            ns.Print = function(m) said[#said + 1] = m end
            GuildPrideDB.lockoutData, GuildPrideDB.twinkInfo, GuildPrideDB.lockoutShare, GuildPrideDB.lockoutRemind = nil, nil, nil, nil
            ns.StoreRecheck("lockoutData")
            wipe(ns.GuildTable("lockouts"))
            local ok, err = pcall(fn, said)
            GetNumSavedInstances, GetSavedInstanceInfo, GetSavedInstanceEncounterInfo, UnitLevel, UnitClass,
                GuildPrideDB.lockoutData, GuildPrideDB.twinkInfo, GuildPrideDB.lockoutShare, GuildPrideDB.lockoutRemind, ns.Print,
                C_DateAndTime, W.canMotd, W.roster, C_GuildInfo = unpack(old, 1, 14)
            W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
            ns.StoreRecheck("lockoutData")
            if Lk.Window() then Lk.Window():Hide() end
            if not ok then error(err, 0) end
        end)
    end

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

    test("Unterbau: Countdown, Grenzen, Kürzen", function()
        eq(ns.Countdown(0), "jetzt"); eq(ns.Countdown(59), "1 Min.")
        eq(ns.Countdown(3 * 3600 + 600), "3 Std. 10 Min."); eq(ns.Countdown(2 * 86400 + 5 * 3600), "2 T. 5 Std.")
        eq(ns.Bounded("5", 1, 10), 5); eq(ns.Bounded(11, 1, 10), nil); eq(ns.Bounded("x"), nil); eq(ns.Bounded(0 / 0), nil)
        local l = { 1, 2, 3, 4 }
        eq(ns.Trim(l, 2), 2); eq(l[1], 3)
    end)

    test("Unterbau: Widgets ein- und ausblendbar, kaputtes Widget stört nicht", function()
        local W2 = ns.Widgets
        W2.Register({ key = "t1", order = 1, row = function() return { text = "eins" } end })
        W2.Register({ key = "t2", order = 2, row = function() error("kaputt") end })
        W2.Register({ key = "t3", order = 3, row = function() return nil end })
        local function has(key) for _, r in ipairs(W2.Rows()) do if r.key == key then return true end end return false end
        eq(has("t1"), true); eq(has("t2"), false); eq(has("t3"), false)
        W2.SetEnabled("t1", false); eq(has("t1"), false); eq(GuildPrideDB.dashWidgets.t1, false)
        W2.SetEnabled("t1", true); eq(has("t1"), true)
        for i = #W2.list, 1, -1 do if W2.list[i].key:match("^t%d$") then table.remove(W2.list, i) end end
        W.swallowed = {}
    end)

    lockouts("Instanz-IDs: aus dem Spiel lesen – nur gültige Sperren, Bosse, Ablaufzeit, Zuordnung zur Instanz", function()
        local now = math.floor(GetServerTime())
        eq(Lk.Save(now), true)
        local c = GuildPrideDB.lockoutData.chars[ns.Me()]
        eq(#c.list, 3, "abgelaufener Eintrag fehlt")
        local ony = c.list[1]
        eq(ony.key, "ony"); eq(ony.kind, "raid"); eq(ony.exp, now + 3 * 86400); eq(ony.src, "api")
        eq(#c.list[2].bosses, 5); eq(c.list[2].bosses[2].k, true)
        eq(c.level, 60); eq(c.class, "WARRIOR")
        eq(select(1, Lk.Progress(c.list[2])), 2)
        eq(select(2, Lk.Progress(c.list[2])), 5)
        eq(Lk.Progress(c.list[3]), nil, "ohne Bosse keine Angabe")
        eq(GuildPrideDB.lockoutData.v, 1)
    end)

    lockouts("Instanz-IDs: ohne API nichts (kein Fehler), kaputte und geheime Werte werden übersprungen", function()
        GetNumSavedInstances = nil
        eq(Lk.ReadAPI(GetServerTime()), nil)
        eq(Lk.Save(), false)
        GetNumSavedInstances = function() return 2 end
        GetSavedInstanceInfo = function(i) if i == 1 then error("weg") end return nil end
        eq(#Lk.ReadAPI(GetServerTime()), 0)
        local oldSecret = ns.IsSecret
        ns.IsSecret = function(v) return v == "Onyxias Hort" end
        GetNumSavedInstances = function() return #SAVED end
        GetSavedInstanceInfo = function(i) return unpack(SAVED[i], 1, 12) end
        local list = Lk.ReadAPI(GetServerTime())
        ns.IsSecret = oldSecret
        eq(#list, 2, "geheimer Name übersprungen")
    end)

    lockouts("Instanz-IDs: Reset-Berechnung, nächste Resets, frei je Stufe und Filter", function()
        local now = math.floor(GetServerTime())
        Lk.Save(now)
        GuildPrideDB.twinkInfo = { Twink = { level = 35, class = "MAGE" }, Klein = { level = 10 } }
        local nxt, daily, weekly = Lk.NextResets(now)
        eq(nxt[1].e.n, "Hyjalgipfel"); eq(nxt[1].left, 5 * 3600)
        eq(daily, 3600); eq(weekly, 2 * 86400)
        W.Advance(6 * 3600)
        eq(#Lk.NextResets(GetServerTime()), 2, "Hyjal ist zurückgesetzt")
        local _, by = Lk.Active(GuildPrideDB.lockoutData.chars[ns.Me()], GetServerTime())
        eq(by.hyjal, nil); eq(by.ony ~= nil, true)
        local free = Lk.Free(60, by, "raid")
        eq(#free, 1); eq(free[1].key, "hyjal")
        eq(#Lk.Free(35, {}, "raid"), 0, "Stufe 35: kein Raid")
        local dung = Lk.Free(35, {}, "dungeon")
        local keys = {}
        for _, x in ipairs(dung) do keys[x.key] = true end
        eq(keys.ulda, true); eq(keys.rfc, nil, "zu niedrig"); eq(keys.scholo, nil, "zu hoch")
        -- Zeilen: Twinks aus der Twink-Übersicht stehen mit drin, Filter wirken
        local rows = Lk.Rows({ kind = "raid", show = "free" }, GetServerTime())
        local heads = {}
        for _, r in ipairs(rows) do if r.head then heads[#heads + 1] = r.name end end
        eq(table.concat(heads, ","), "Tester")
        rows = Lk.Rows({ char = "Twink", kind = "dungeon" }, GetServerTime())
        eq(rows[1].head, true); eq(rows[1].name, "Twink"); eq(#rows > 1, true)
        eq(#Lk.Rows({ char = "Klein", kind = "raid" }), 1, "nur Kopfzeile")
        local lines = Lk.Lines(Lk.Rows({}, GetServerTime()), GetServerTime())
        eq(#lines > 3, true)
    end)

    lockouts("Instanz-IDs: manuell eintragen, ersetzen, Spiel hat Vorrang, löschen", function()
        local now = math.floor(GetServerTime())
        eq((Lk.AddManual("Twink", "", now)), false)
        eq((Lk.AddManual("Twink", "Onyxia", now)), false, "Stunden fehlen")
        eq((Lk.AddManual("Twink", "Onyxias Hort; 0", now)), false)
        eq(Lk.AddManual("Twink", "Onyxias Hort; 48; halb", now), true)
        eq(Lk.AddManual("Twink", "Onyxias Hort; 24", now), true)
        local c = GuildPrideDB.lockoutData.chars.Twink
        eq(#c.manual, 1, "derselbe Raid ersetzt"); eq(c.manual[1].exp, now + 24 * 3600); eq(c.manual[1].key, "ony")
        eq(Lk.AddManual(ns.Me(), "Onyxias Hort; 10", now), true)
        Lk.Save(now)
        eq(#GuildPrideDB.lockoutData.chars[ns.Me()].manual, 0, "Spiel meldet ihn selbst: manueller Eintrag weg")
        eq(Lk.AddManual("Twink", "Eigene Instanz; 5,5", now), true)
        eq(c.manual[2].exp, now + 5.5 * 3600); eq(c.manual[2].kind, "raid")
        local rows = Lk.Rows({ char = "Twink", show = "saved" }, now)
        eq(rows[2].state, "manual")
        eq(Lk.RemoveManual("Twink", "Eigene Instanz"), true)
        eq(#c.manual, 1)
    end)

    lockouts("Instanz-IDs: Migration räumt kaputte Daten auf und ist wiederholbar", function()
        GuildPrideDB.lockoutData = { chars = { Gut = { list = { { n = "A", exp = 5, kind = "raid" }, { n = 3 } }, manual = "x" },
            [5] = {}, Kaputt = "x" } }
        ns.StoreRecheck("lockoutData")
        local db = Lk.DB()
        eq(db.v, 1); eq(#db.chars.Gut.list, 1); eq(type(db.chars.Gut.manual), "table"); eq(db.chars.Kaputt, nil); eq(db.chars[5], nil)
        ns.StoreRecheck("lockoutData")
        Lk.DB()
        eq(#db.chars.Gut.list, 1, "zweimal: nichts doppelt")
    end)

    lockouts("Instanz-IDs: Charakterwechsel – jeder Charakter behält seinen Stand", function()
        local now = math.floor(GetServerTime())
        Lk.Save(now)
        local oldMe = W.me
        W.me = "Zweit"
        SAVED = { { "Onyxias Hort", 90, 86400, 9, true, false, 0, true, 40, "", 1, 0 } }
        ns.StoreRecheck("lockoutData")
        local ok, err = pcall(Lk.Save, now)
        W.me = oldMe
        if not ok then error(err) end
        local chars = GuildPrideDB.lockoutData.chars
        eq(#chars.Tester.list, 3); eq(#chars.Zweit.list, 1)
        eq(#Lk.Chars(), 2)
    end)

    lockouts("Instanz-IDs: Erinnerung vor dem Reset nur mit Schalter und nur für unfertige Sperren", function(said)
        Lk.Save(GetServerTime())
        eq(Lk.Remind(), 0, "ab Werk aus")
        GuildPrideDB.lockoutRemind = true
        eq(Lk.Remind(), 1)
        eq(said[#said]:find("Hyjalgipfel", 1, true) ~= nil, true)
        eq(said[#said]:find("3 von 5", 1, true) ~= nil, true)
    end)

    lockouts("Instanz-IDs: Tagesplaner und Widget – keine Doppelten, erledigt, abschaltbar, Filter nach Charakter", function()
        Lk.Save(GetServerTime())
        local ctx = { now = GetServerTime(), me = { level = 60 } }
        local function count(list, pat)
            local n = 0
            for _, e in ipairs(list) do if e.text:find(pat, 1, true) then n = n + 1 end end
            return n
        end
        local old = P.SOURCES
        P.SOURCES = { { "dup", function(add) add({ id = "lockout:Tester:hyjal", text = "Instanz-ID nutzen: doppelt" }) end } }
        local list = P.Collect(ctx)
        eq(count(list, "Instanz-ID nutzen"), 1, "gleiche id nur einmal")
        P.SOURCES = {}
        list = P.Collect(ctx)
        eq(count(list, "Hyjalgipfel"), 1)
        P.MarkDone("lockout:Tester:hyjal")
        eq(count(P.Collect(ctx), "Hyjalgipfel"), 0, "heute erledigt")
        GuildPrideDB.plannerDone = nil
        P.SetSourceOn("lockouts", false)
        eq(count(P.Collect(ctx), "Hyjalgipfel"), 0, "Quelle aus")
        P.SetSourceOn("lockouts", true)
        P.charFilter = "Anderer"
        eq(count(P.Collect(ctx), "Hyjalgipfel"), 0, "Filter: anderer Charakter")
        P.charFilter = nil
        P.SOURCES = old
        local rows = ns.Widgets.Rows(GetServerTime())
        local found
        for _, r in ipairs(rows) do if r.key == "lockouts" then found = r end end
        eq(found ~= nil, true); eq(found.text, "Instanz-IDs: 3 gespeichert")
        eq(found.sub:find("Hyjalgipfel", 1, true) ~= nil, true)
        GuildPrideDB.lockoutData = nil
        GuildPrideDB.lockoutDataOff = nil
    end)

    lockouts("Instanz-IDs: Gilde – nur mit Zustimmung, nur Charaktere dieser Gilde, Rückzug löscht", function()
        local now = math.floor(GetServerTime())
        Lk.Save(now)
        GuildPrideDB.lockoutData.chars.Fremd = { t = now, level = 60, class = "MAGE", guild = "Andere@Realm", list = {}, manual = {} }
        W.sent = {}
        Lk.Send()
        eq(last("LKO"), nil, "ohne Zustimmung nichts")
        GuildPrideDB.lockoutShare = true
        Lk.Send()
        local m = last("LKO")
        eq(m ~= nil, true)
        eq(m.msg:find("Fremd", 1, true), nil, "Twink einer anderen Gilde bleibt privat")
        eq(m.msg:find("Tester,60,WARRIOR,", 1, true) ~= nil, true, m.msg)
        eq(m.msg:find("ony:", 1, true) ~= nil, true)
        eq(m.msg:find("barrow:", 1, true) ~= nil, true)
        eq(#m.msg < 255, true)
        -- Empfangen von Anna
        W.Receive("Anna", (m.msg:gsub("Tester,", "Annachar,")))
        local rec = ns.GuildTable("lockouts").Anna
        eq(rec ~= nil, true); eq(rec.chars[1].name, "Annachar"); eq(rec.chars[1].raids.ony ~= nil, true)
        local free = Lk.GuildFree("hyjal")
        eq(#free, 0, "Hyjal: Annas Sperre gilt noch")
        free = Lk.GuildFree("hyjal", GetServerTime() + 6 * 3600)
        eq(#free, 1, "nach dem Reset frei"); eq(free[1].owner, "Anna"); eq(free[1].class, "WARRIOR")
        eq(#Lk.GuildFree("ony"), 0)
        eq(#Lk.GuildFree("ony", GetServerTime() + 4 * 86400), 1, "zum Event nach dem Reset wieder frei")
        -- Rückzug
        W.Receive("Anna", msg("LKO", "1", tostring(GetServerTime() + 5)))
        eq(ns.GuildTable("lockouts").Anna, nil)
        GuildPrideDB.lockoutShare = false
        W.sent = {}
        Lk.Send(nil, true)
        eq(last("LKO").msg, msg("LKO", "1", tostring(select(2, strsplit(SEP, last("LKO").msg:sub(5))))))
    end)

    lockouts("Instanz-IDs: Kommunikationsfehler – fremde Version, Unsinn, Nichtmitglieder und Weiterleitungen werden ignoriert", function()
        local now = math.floor(GetServerTime())
        local good = "Bertchar,60,PRIEST,ony:" .. (now + 86400)
        W.Receive("Fremder", msg("LKO", "1", tostring(now), good))
        eq(ns.GuildTable("lockouts").Fremder, nil, "kein Mitglied")
        W.Receive("Bert", msg("LKO", "2", tostring(now), good))
        eq(ns.GuildTable("lockouts").Bert, nil, "neueres Protokoll")
        W.Receive("Bert", msg("LKO", "1", "x", good))
        eq(ns.GuildTable("lockouts").Bert, nil, "kaputte Version")
        W.Receive("Bert", msg("LKO", "1", tostring(now), "Böse,999,X,", "Ok,60,MAGE,unbekannt:" .. (now + 10) .. "+ony:9999999999+ony:" .. (now + 5000)))
        local rec = ns.GuildTable("lockouts").Bert
        eq(#rec.chars, 1, "Stufe 999 verworfen"); eq(rec.chars[1].raids.unbekannt, nil); eq(rec.chars[1].raids.ony, now + 5000)
        W.Receive("Bert", msg("LKO", "1", tostring(now - 100), "Alt,60,MAGE,"))
        eq(ns.GuildTable("lockouts").Bert.chars[1].name, "Ok", "ältere Version ändert nichts")
        local parts = { "1", tostring(now + 200) }
        for i = 1, 12 do parts[#parts + 1] = "C" .. i .. ",60,MAGE," end
        W.Receive("Bert", msg("LKO", unpack(parts)))
        eq(ns.GuildTable("lockouts").Bert.chars[1].name, "Ok", "zu viele Charaktere: ganz verworfen")
        -- Weiterleitung über ein anderes Mitglied wird nicht angenommen
        W.Receive("Carl", msg("FWD", "Anna", "123", msg("LKO", "1", tostring(now + 300), good)))
        eq(ns.GuildTable("lockouts").Anna, nil)
        -- alte Daten fallen weg
        ns.GuildTable("lockouts").Bert.t = now - 9 * 86400
        eq(Lk.PruneGuild(now), 1)
        eq(W.swallowed[1], nil, "kein Fehler beim Empfang: " .. tostring(W.swallowed[1]))
    end)

    lockouts("Instanz-IDs: Anfrage – nur wer teilt, antwortet", function()
        Lk.Save(GetServerTime())
        W.sent = {}
        W.Receive("Anna", msg("LKQ", "1"))
        eq(last("LKO"), nil)
        GuildPrideDB.lockoutShare = true
        W.Receive("Anna", msg("LKQ", "1"))
        eq(last("LKO") ~= nil, true)
    end)

    lockouts("Instanz-IDs: abgeschaltet – kein Fenster, kein Widget, keine Planer-Zeile, kein Senden", function(said)
        Lk.Save(GetServerTime())
        GuildPrideDB.lockoutShare, GuildPrideDB.lockoutRemind = true, true
        GuildPrideDB.lockouts = false
        W.sent = {}
        Lk.Send()
        eq(last("LKO"), nil)
        eq(Lk.Remind(), 0)
        Lk.Open(true)
        eq(Lk.Window() == nil or not Lk.Window():IsShown(), true)
        eq(said[#said], "Instanz-IDs sind aus (Einstellungen › Planung).")
        for _, r in ipairs(ns.Widgets.Rows()) do eq(r.key ~= "lockouts", true) end
        local n = 0
        for _, e in ipairs(P.Collect({ now = GetServerTime(), me = { level = 60 } })) do if e.id and e.id:find("^lockout:") then n = n + 1 end end
        eq(n, 0)
        eq(type(GuildPrideDB.lockoutData), "table", "Schalter und Daten getrennt")
        GuildPrideDB.lockouts = true
        Lk.Open(true)
        eq(Lk.Window():IsShown(), true, "Fenster geht auf")
    end)
end
