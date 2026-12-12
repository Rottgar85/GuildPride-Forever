-- Tests: GuildPride Intelligence (Core/GuildPrideIntel.lua, Core/GuildPrideIntelRules.lua, UI/GuildPrideIntelUI.lua) – aus tests/run.lua
-- Regel-Engine, Bewertung, fehlende Quellen, abgeschaltete Module, Doppel, Status, Migration, große Datenmengen,
-- kaputte gespeicherte Daten, keine Kommunikation, verschiedene Charakterzahlen, fehlende Spiel-Funktionen.
return function(test, eq, W, ns)
    if not ns.Store then W.Load("GuildPrideModules.lua") end
    for _, f in ipairs({ { "Planner", "GuildPridePlanner.lua" }, { "Today", "GuildPrideToday.lua" }, { "Twinks", "GuildPrideTwinks.lua" },
                         { "Stock", "GuildPrideStock.lua" }, { "Ready", "GuildPrideReady.lua" }, { "BossNotes", "GuildPrideBossNotes.lua" },
                         { "Logistics", "GuildPrideLogistics.lua" }, { "Instances", "GuildPrideInstances.lua" } }) do
        if not ns[f[1]] then W.Load(f[2]) end
    end
    W.Load("GuildPrideIntel.lua")
    W.Load("GuildPrideIntelRules.lua")
    local I = ns.Intel
    local DAY = 86400

    -- Nur die Testregeln/-module laufen lassen; alles danach wiederherstellen
    local function engine(name, fn)
        test(name, function()
            local saved = { I.rules, I.ruleList, I.modules, I.moduleList, I.adapters, GuildPrideDB.intelData, GuildPrideDB.intel }
            I.rules, I.ruleList, I.modules, I.moduleList, I.adapters = {}, {}, {}, {}, {}
            GuildPrideDB.intelData, GuildPrideDB.intel = nil, nil
            ns.StoreRecheck("intelData"); I.ResetCache()
            local ok, err = pcall(fn)
            I.rules, I.ruleList, I.modules, I.moduleList, I.adapters, GuildPrideDB.intelData, GuildPrideDB.intel =
                saved[1], saved[2], saved[3], saved[4], saved[5], saved[6], saved[7]
            ns.StoreRecheck("intelData"); I.ResetCache()
            if not ok then error(err, 0) end
        end)
    end
    local function keys(res) local t = {} for _, r in ipairs(res.list) do t[#t + 1] = r.full end return table.concat(t, ",") end

    engine("Intelligence: Regel-Engine – feste Reihenfolge, keine Doppel, kaputte Regel stört die anderen nicht", function()
        local now = GetServerTime()
        I.RegisterRule({ id = "zz.b", base = 30, eval = function(_, emit)
            emit({ key = 1, title = "B1" }); emit({ key = 1, title = "B1 doppelt" }); emit({ key = 2, title = "B2" })
        end })
        I.RegisterRule({ id = "zz.a", base = 30, eval = function(_, emit) emit({ key = 1, title = "A1" }) end })
        I.RegisterRule({ id = "zz.kaputt", eval = function() error("kaputt", 0) end })
        eq(I.RegisterRule({ id = "zz.a", eval = function() end }), false, "gleiche ID nur einmal")
        eq(I.RegisterRule({ id = "böse id;", eval = function() end }), false, "nur einfache IDs")
        eq(I.RegisterRule({ id = "zz.x" }), false, "ohne Funktion keine Regel")
        local n = #W.swallowed
        local res = I.Evaluate(now, true)
        eq(keys(res), "zz.a:1,zz.b:1,zz.b:2", "gleiche Punkte: nach Schlüssel")
        eq(#res.problems, 1, "Fehler wird gemeldet")
        eq(#W.swallowed > n, true)
        eq(keys(I.Evaluate(now, true)), keys(res), "gleiche Daten, gleiches Ergebnis")
        for i = #W.swallowed, n + 1, -1 do W.swallowed[i] = nil end
    end)

    engine("Intelligence: Bewertung – Frist, Nutzen, Datenqualität und Stufen mit Gründen", function()
        local now = GetServerTime()
        local r = { base = 20 }
        local s, b, why = I.Score({ title = "x", due = now + 3600 }, r, now)
        eq(s, 60); eq(b, "must"); eq(why[1]:find("Frist") ~= nil, true)
        b = select(2, I.Score({ title = "x", due = now + 3600, quality = I.Q.stale }, r, now))
        eq(b ~= "must", true, "veraltete Daten nie „Muss heute“")
        b = select(2, I.Score({ title = "x", due = now + 3600, quality = I.Q.unknown }, r, now))
        eq(b ~= "must", true, "unbekannte Daten nie „Muss heute“")
        s, b = I.Score({ title = "x", benefit = 3, ready = true }, r, now)
        eq(s, 45); eq(b, "recommended", "ohne Frist nicht „heute“")
        s, b = I.Score({ title = "x", effort = 90 }, { base = 5 }, now)
        eq(s, 0); eq(b, "optional")
        s = I.Score({ title = "x", benefit = 99, effort = -5 }, r, now)
        eq(s, 20, "ungültige Werte zählen nicht")
        s, b, why = I.Score({ title = "x", quality = I.Q.estimate, benefit = 2 }, r, now)
        eq(s, 25); eq(b, "later"); eq(table.concat(why, ","):find("Schätzung") ~= nil, true)
    end)

    engine("Intelligence: fehlende Datenquelle und abgeschaltete oder fehlende Module pausieren nur ihre Regeln", function()
        local now = GetServerTime()
        local present, wanted = true, true
        I.RegisterModule({ key = "zmod", label = "Z", present = function() return present end, wanted = function() return wanted end })
        I.RegisterModule({ key = "zdep", label = "D", deps = { "zmod" } })
        I.RegisterModule({ key = "zkreis1", deps = { "zkreis2" } }); I.RegisterModule({ key = "zkreis2", deps = { "zkreis1" } })
        eq(I.RegisterModule({ key = "zmod" }), false)
        I.RegisterAdapter({ key = "zdata", module = "zmod", label = "ZD", get = function() return { 1, 2, 3 } end })
        I.RegisterAdapter({ key = "zbad", label = "kaputt", get = function() error("weg", 0) end })
        local got
        I.RegisterRule({ id = "zz.uses", module = "zdep", sources = { "zdata" }, eval = function(ctx, emit)
            got = ctx.get("zdata"); emit({ key = "k", title = "T" })
        end })
        I.RegisterRule({ id = "zz.nosrc", sources = { "gibtsnicht" }, eval = function(_, emit) emit({ key = "k", title = "N" }) end })
        I.RegisterRule({ id = "zz.bad", sources = { "zbad" }, eval = function(ctx, emit) if ctx.get("zbad") == nil then emit({ key = "k", title = "leer" }) end end })
        local n = #W.swallowed
        local res = I.Evaluate(now, true)
        eq(keys(res), "zz.bad:k,zz.uses:k"); eq(#got, 3)
        eq(#res.skipped, 1); eq(res.skipped[1].rule.id, "zz.nosrc")
        eq(#res.problems, 1, "Lesefehler wird gemeldet, Regel bekommt nil")
        for i = #W.swallowed, n + 1, -1 do W.swallowed[i] = nil end
        eq(I.ModuleState("zkreis1"), "deps", "Kreis in Abhängigkeiten endet")
        wanted = false
        eq(I.ModuleState("zmod"), "disabled"); eq(I.ModuleState("zdep"), "deps")
        eq(I.Evaluate(now, true).list[1].full, "zz.bad:k")
        wanted, present = true, false
        eq(I.ModuleState("zmod"), "missing")
        present = true
        I.SetModuleOn("zmod", false)
        eq(I.ModuleState("zmod"), "off"); eq(#I.Evaluate(now).list, 1, "Touch: neu gerechnet")
        I.SetModuleOn("zmod", true)
        I.SetRuleOn("zz.uses", false)
        eq(keys(I.Evaluate(now)), "zz.bad:k"); eq(I.RuleOn("zz.uses"), false)
        GuildPrideDB.intel = false
        eq(#I.Evaluate(now, true).list, 0, "Hauptschalter aus: nichts")
        for i = #W.swallowed, n + 1, -1 do W.swallowed[i] = nil end   -- absichtlicher Lesefehler „weg“
    end)

    engine("Intelligence: Status – erledigt und ignoriert bleiben weg, bis sich die Lage ändert; verschoben kommt wieder", function()
        local now = GetServerTime()
        local need = 5
        I.RegisterRule({ id = "zz.s", eval = function(_, emit)
            emit({ key = "a", title = "A", fp = tostring(need) }); emit({ key = "b", title = "B" }); emit({ key = "c", title = "C" })
        end })
        local res = I.Evaluate(now, true)
        local a, b, c = res.list[1], res.list[2], res.list[3]
        eq(I.SetStatus(a, "done", now), true); eq(I.SetStatus(b, "ignored", now), true); eq(I.SetStatus(c, "later", now), true)
        eq(I.SetStatus(a, "kaputt", now), false)
        res = I.Evaluate(now)
        eq(#res.list, 0); eq(res.hidden.done, 1); eq(res.hidden.ignored, 1); eq(res.hidden.later, 1)
        need = 7   -- Lage geändert: „A“ ist wieder offen
        I.Touch()
        res = I.Evaluate(now)
        eq(keys(res), "zz.s:a"); eq(GuildPrideDB.intelData.status["zz.s:a"], nil)
        res = I.Evaluate(now + DAY + 1, true)
        eq(keys(res), "zz.s:a,zz.s:c", "verschoben: nach einem Tag zurück")
        I.SetStatus(res.list[1], nil, now)
        eq(GuildPrideDB.intelData.status["zz.s:a"], nil)
    end)

    engine("Intelligence: nicht mehr relevant – gezählt, nach 14 Tagen vergessen; Speicher begrenzt", function()
        local now = GetServerTime()
        local on = true
        I.RegisterRule({ id = "zz.o", eval = function(_, emit) if on then emit({ key = "x", title = "X" }) end end })
        I.SetStatus(I.Evaluate(now, true).list[1], "done", now)
        on = false
        eq(I.Evaluate(now, true).obsolete, 1)
        I.Evaluate(now + 15 * DAY, true)
        eq(GuildPrideDB.intelData.status["zz.o:x"], nil, "alter Status weg")
        local st = I.DB().status
        for i = 1, I.MAX_STATUS + 50 do st["zz.o:" .. i] = { s = "done", fp = "f", t = now + i } end
        I.Prune(now + 1)
        local n = 0
        for _ in pairs(st) do n = n + 1 end
        eq(n, I.MAX_STATUS); eq(st["zz.o:1"], nil, "älteste fliegen raus"); eq(st["zz.o:" .. (I.MAX_STATUS + 50)] ~= nil, true)
    end)

    engine("Intelligence: Migration – kaputte Daten bereinigt, wiederholbar, neuere Version bleibt unberührt", function()
        GuildPrideDB.intelData = { v = 0, status = { ["ok:1"] = { s = "done", fp = "a", t = 5 }, ["bad:1"] = { s = "lösch", t = 5 },
            ["bad:2"] = "text", [3] = { s = "done", t = 1 }, ["bad:3"] = { s = "done", t = "x" }, ["ok:2"] = { s = "later", t = 5, untilT = "?" } },
            rulesOff = { a = true, b = "ja" }, modulesOff = "kaputt" }
        ns.StoreRecheck("intelData")
        local db = I.DB()
        eq(db.v, 1); eq(db.status["ok:1"].s, "done"); eq(db.status["bad:1"], nil); eq(db.status["bad:2"], nil)
        eq(db.status[3], nil); eq(db.status["bad:3"], nil); eq(db.status["ok:2"].untilT, nil)
        eq(db.rulesOff.a, true); eq(db.rulesOff.b, nil); eq(type(db.modulesOff), "table")
        ns.StoreRecheck("intelData")
        I.DB()
        eq(GuildPrideDB.intelData.status["ok:1"].s, "done", "zweiter Lauf ändert nichts")
        GuildPrideDB.intelData = { v = 9, status = "von später" }
        ns.StoreRecheck("intelData")
        eq(I.DB().status, "von später", "neuere Version nicht anfassen")
        GuildPrideDB.intelData = "Unsinn"
        ns.StoreRecheck("intelData")
        eq(type(I.DB().status), "table")
    end)

    engine("Intelligence: große Datenmengen – höchstens 25 je Regel, schnell, und Zwischenspeicher bis zur Änderung", function()
        local now, calls = GetServerTime(), 0
        I.RegisterRule({ id = "zz.big", eval = function(_, emit)
            calls = calls + 1
            for i = 1, 5000 do emit({ key = i, title = "R" .. i, benefit = i % 4 }) end
        end })
        local t0 = os.clock()
        local res = I.Evaluate(now, true)
        eq(#res.list, I.MAX_PER_RULE); eq(os.clock() - t0 < 1, true, "unter einer Sekunde")
        I.Evaluate(now + 10); I.Evaluate(now + 20)
        eq(calls, 1, "zwischengespeichert")
        I.Touch(); I.Evaluate(now + 30)
        eq(calls, 2)
        I.Evaluate(now + 30 + I.TTL)
        eq(calls, 3, "nach TTL neu (Fristen laufen)")
        local oldCombat = InCombatLockdown
        InCombatLockdown = function() return true end
        I.Touch(); I.Evaluate(now + 200)
        eq(calls, 3, "im Kampf nicht rechnen")
        InCombatLockdown = oldCombat
    end)

    engine("Intelligence: leichte und volle Auswertung, kein Kreis über den Tagesplaner", function()
        local now, heavy, inner = GetServerTime(), 0, nil
        I.RegisterRule({ id = "zz.heavy", heavy = true, eval = function(_, emit) heavy = heavy + 1; emit({ key = 1, title = "H" }) end })
        I.RegisterRule({ id = "zz.loop", eval = function(_, emit)
            inner = I.Evaluate(now, true)   -- Aufruf während der Auswertung: kein Kreis
            emit({ key = 1, title = "L" })
        end })
        local res = I.Evaluate(now, true)
        eq(heavy, 0); eq(keys(res), "zz.loop:1"); eq(type(inner.list), "table")
        res = I.Evaluate(now, nil, { full = true })
        eq(heavy, 1); eq(#res.list, 2)
        I.Evaluate(now)
        eq(heavy, 1, "leichte Abfrage nimmt das frische volle Ergebnis")
    end)

    engine("Intelligence: unbekannte Werte bleiben unbekannt", function()
        local now = GetServerTime()
        eq(I.Known(nil), nil); eq(I.Known("x"), nil); eq(I.Known(0), 0)
        eq(I.AgeQuality(nil, now), I.Q.unknown)
        eq(I.AgeQuality(now - 20 * DAY, now), I.Q.stale)
        eq(I.AgeQuality(now - DAY, now), I.Q.fact)
    end)

    -- Fachregeln mit echten Modulen
    local function rules(name, fn)
        test(name, function()
            local old = { GuildPrideDB.twinkInfo, GuildPrideDB.craftChars, GuildPrideDB.intelData, ns.GuildTable("events"), W.canMotd,
                          GuildPrideDB.logisticsData, ns.Ready.Status, GuildPrideDB.lockoutData }
            GuildPrideDB.twinkInfo, GuildPrideDB.intelData = {}, nil
            ns.Ready.Status = function() return { dur = 100, pots = 1, elix = 1, foods = 1 } end   -- Taschen im Nachbau leer
            ns.StoreRecheck(); I.ResetCache()
            local ok, err = pcall(fn)
            GuildPrideDB.twinkInfo, GuildPrideDB.craftChars, GuildPrideDB.intelData = old[1], old[2], old[3]
            local ev = ns.GuildTable("events"); wipe(ev); for k, v in pairs(old[4]) do ev[k] = v end
            W.canMotd, GuildPrideDB.logisticsData, ns.Ready.Status, GuildPrideDB.lockoutData = old[5], old[6], old[7], old[8]
            ns.StoreRecheck(); I.ResetCache()
            if not ok then error(err, 0) end
        end)
    end
    local function only(res, rule)
        local out = {}
        for _, r in ipairs(res.all) do if r.rule.id == rule then out[#out + 1] = r end end
        return out
    end

    rules("Intelligence-Regeln: Post läuft ab, Ruhebonus, veraltete Daten – mit 0, 1 und 60 Charakteren", function()
        local now = GetServerTime()
        eq(#only(I.Evaluate(now, true), "mail.expiring"), 0, "keine Charaktere")
        GuildPrideDB.twinkInfo["Zweit"] = { class = "MAGE", level = 30, rest = 150, t = now - 3600, mail = { n = 2, exp = now + DAY } }
        local res = I.Evaluate(now, true)
        local m = only(res, "mail.expiring")
        eq(#m, 1); eq(m[1].bucket, "must"); eq(m[1].char, "Zweit")
        eq(#only(res, "rest.full"), 1)
        for i = 1, 60 do GuildPrideDB.twinkInfo["Alt" .. i] = { level = 10, t = now - 40 * DAY, mail = { n = 1, exp = now + 2 * DAY } } end
        I.Touch()
        res = I.Evaluate(now, true)
        m = only(res, "mail.expiring")
        eq(#m, I.MAX_PER_RULE, "begrenzt")
        local stale = 0
        for _, r in ipairs(m) do if r.quality == I.Q.stale then stale = stale + 1; eq(r.bucket ~= "must", true) end end
        eq(stale > 0, true, "alte Daten als veraltet markiert")
        eq(#I.Characters(now) >= 61, true)
    end)

    rules("Intelligence-Regeln: Rollenlücken (Offiziere) mit unbekannten Rollen als Schätzung, Raid-Vorbereitung", function()
        local now = GetServerTime()
        local me = ns.Me()
        local ev = ns.GuildTable("events")
        ev.r1 = { id = "r1", title = "Ony", t = now + 2 * 3600, kind = "raid", inst = "ony", creator = "Gm", ver = 1,
                  signups = { [me] = { s = "yes", r = "DAMAGER" }, Anna = { s = "yes", r = "HEALER" }, Bert = { s = "yes" }, Carl = { s = "no", r = "TANK" } } }
        W.canMotd = false
        I.Touch()
        eq(#only(I.Evaluate(now, true), "raid.roles"), 0, "nur Offiziere oder Ersteller")
        W.canMotd = true
        local oldOff = ns.IsOfficer
        ns.IsOfficer = function() return true end
        ns.Ready.Status = function() return { dur = 30, pots = 0, elix = 0, foods = 2 } end
        I.Touch()
        local res = I.Evaluate(now, true)
        ns.IsOfficer = oldOff
        local r = only(res, "raid.roles")[1]
        eq(r ~= nil, true); eq(r.quality, I.Q.estimate, "Bert ohne Rolle")
        eq(r.desc:find("3", 1, true) ~= nil, true, "3 Zusagen")
        local p = only(res, "raid.prep")[1]
        eq(p ~= nil, true); eq(p.bucket, "must"); eq(p.desc:find("30", 1, true) ~= nil, true)
        eq(p.desc:find("Buff", 1, true), nil, "Buff-Food ist da")
        ev.r1.signups[me].s = "no"
        I.Touch()
        eq(#only(I.Evaluate(now, true), "raid.prep"), 0, "ohne Zusage keine Vorbereitung")
    end)

    rules("Intelligence-Regeln: Material für die Gilde und Material von Twinks (Logistik)", function()
        local now = GetServerTime()
        GuildPrideDB.craftChars = { [ns.Me()] = { t = now, profs = {}, known = {}, items = { [2589] = 3 } },
                                    Zweit = { t = now - DAY, profs = {}, known = {}, items = { [2589] = 40, [2592] = 12 } } }
        local oldList = ns.Stock.List
        ns.Stock.List = function() return { { id = "s1", item = 2592, qty = 20, open = 10 } } end
        ns.Logistics.SetNeed(ns.Me(), 2589, 20)
        I.Touch()
        local res = I.Evaluate(now, true)
        ns.Stock.List = oldList
        local g = only(res, "guild.stock")[1]
        eq(g ~= nil, true); eq(g.char, "Zweit"); eq(g.ready, true)
        local t = only(res, "economy.transfer")[1]
        eq(t ~= nil, true); eq(t.char, ns.Me()); eq(t.title:find("Zweit", 1, true) ~= nil, true, t.title)
    end)

    rules("Intelligence: sendet nichts und legt nur intelData an", function()
        local before, keysBefore = #W.sent, {}
        for k in pairs(GuildPrideDB) do keysBefore[k] = true end
        I.Evaluate(GetServerTime(), true, { full = true })
        eq(#W.sent, before, "keine Addon-Nachricht")
        for k in pairs(GuildPrideDB) do
            if not keysBefore[k] then eq(k == "intelData" or k == "plannerOff" or k == "plannerDone", true, "neuer Schlüssel " .. tostring(k)) end
        end
    end)

    rules("Intelligence: fehlende Spiel-Funktionen und Module – keine Fehler, Regeln pausieren", function()
        local saved = { ns.Ready, ns.Stock, C_DateAndTime, debugprofilestop }
        ns.Ready, ns.Stock, C_DateAndTime, debugprofilestop = nil, nil, {}, nil
        I.Touch()
        local n = #W.swallowed
        local res = I.Evaluate(GetServerTime(), true)
        ns.Ready, ns.Stock, C_DateAndTime, debugprofilestop = saved[1], saved[2], saved[3], saved[4]
        eq(#W.swallowed, n, "kein Fehler")
        local paused = {}
        for _, s in ipairs(res.skipped) do paused[s.rule.id] = true end
        eq(paused["raid.prep"], true); eq(paused["guild.stock"], true)
        eq(I.ModuleState("ready"), "on")
    end)

    test("Intelligence: Tagesplaner-Quelle bringt Querverbindungen, nicht die Brücke selbst", function()
        local P = ns.Planner
        local oldSources, oldTwinks, oldStatus = P.SOURCES, GuildPrideDB.twinkInfo, ns.Ready.Status
        ns.Ready.Status = function() return { dur = 100, pots = 1, elix = 1, foods = 1 } end
        P.SOURCES = { { "probe", function(add) add({ id = "p1", prio = 10, kind = "craft", text = "Probe" }) end } }
        local now = GetServerTime()
        GuildPrideDB.twinkInfo = { Zweit = { level = 20, t = now, mail = { n = 1, exp = now + 3600 } } }
        I.ResetCache()
        local list = P.Collect({ now = now, me = { level = 60 } })
        local probe, mail = 0, 0
        for _, e in ipairs(list) do
            if e.text == "Probe" then probe = probe + 1 end
            if e.id == "intel:mail.expiring:Zweit" then mail = mail + 1 end
        end
        eq(probe, 1, "Planer-Zeile nur einmal"); eq(mail, 1)
        local res = I.Evaluate(now, true, { full = true })
        local bridged
        for _, r in ipairs(res.all) do if r.rule.id == "planner.bridge" and r.title == "Probe" then bridged = r end end
        eq(bridged ~= nil, true); eq(bridged.bucket, "must"); eq(bridged.area, "personal")
        P.SOURCES, GuildPrideDB.twinkInfo, ns.Ready.Status = oldSources, oldTwinks, oldStatus
        I.ResetCache()
    end)
end
