-- Tests: Gilden-Wochenziele (Guild/GuildPrideWeekly.lua, Guild/GuildPrideGoals.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideWeekly.lua")
    local Wk, G, L = ns.Weekly, ns.Goals, ns.L
    local SEP = "\031"
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    -- zuletzt verschickte Nachricht dieser Art
    local function has(kind)
        for i = #W.sent, 1, -1 do if W.sent[i].kind == kind then return W.sent[i] end end
        return nil
    end
    local function entry(name)
        for _, e in ipairs(Wk.Entries()) do if e.name == name then return e end end
        return nil
    end
    -- Instanz und Spielfunktionen für die Dauer eines Tests ersetzen
    local function weektest(name, fn)
        test(name, function()
            -- mitten in einer Woche anfangen (Tests rücken die Uhr bis zu 91 Min. vor)
            local left = Wk.WeekId() + 7 * 86400 - GetServerTime()
            if left < 4 * 86400 then W.Advance(left + 86400) end
            -- die Gildenliste vom Anfang (frühere Tests tauschen sie aus)
            -- und Rangrechte wie in tests/wow.lua (Rang 0 und 1 sind Offiziere); 61 s: Rang-Zwischenspeicher neu
            local oldRoster, oldGuildInfo = W.roster, C_GuildInfo
            W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 }, { "Ohne", 3 } }
            C_GuildInfo = { GuildRoster = function() end, GuildControlGetRankFlags = function(rankOrder) return { [9] = rankOrder <= 2 } end }
            W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
            local old = { IsInInstance, GetInstanceInfo, GuildPrideDB.weeklyMine, GuildPrideDB.weeklyRuns, W.canMotd, ns.Bank, ns.Discord }
            local kind = "party"
            IsInInstance = function() return kind ~= nil, kind end
            GetInstanceInfo = function() return "Die Todesminen", kind or "none", 1, "", 5, 0, false, 36 end
            GuildPrideDB.weeklyMine, GuildPrideDB.weeklyRuns, ns.Discord = nil, nil, nil
            Wk.ResetSession()
            local goals, keep = ns.GuildTable("goals"), {}
            for id, g in pairs(goals) do keep[id] = g end
            wipe(goals)
            wipe(ns.GuildTable("weekly")); wipe(ns.GuildTable("weeklyArchive")); wipe(ns.GuildTable("goalDefault"))
            local ok, err = pcall(fn, function(k) kind = k end)
            IsInInstance, GetInstanceInfo, GuildPrideDB.weeklyMine, GuildPrideDB.weeklyRuns, W.canMotd, ns.Bank, ns.Discord = unpack(old, 1, 7)
            GuildPrideDB.weeklyGoals = true
            wipe(goals)
            for id, g in pairs(keep) do goals[id] = g end
            local log = ns.GuildLog()
            for i = #log, 1, -1 do if log[i].kind == "WGOAL" then table.remove(log, i) end end
            wipe(ns.GuildTable("weekly")); wipe(ns.GuildTable("weeklyArchive")); wipe(ns.GuildTable("goalDefault"))
            Wk.ResetSession()
            W.roster, C_GuildInfo = oldRoster, oldGuildInfo
            W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
            if not ok then error(err, 0) end
        end)
    end

    weektest("Wochenziele: Bosse zählen, ein Dungeonlauf beim ersten Boss, dieselbe Instanz höchstens einmal in 90 Min.", function(setKind)
        eq(Wk.Wanted(), true, "ab Werk an")
        W.sent = {}
        local boss, run = Wk.OnEncounter(1, "Rhahk'Zor", 1)
        eq(boss, true); eq(run, true)
        eq((Wk.OnEncounter(1, "Rhahk'Zor", 1)), false, "doppelt gemeldet")
        boss, run = Wk.OnEncounter(2, "Gilnid", 1)
        eq(boss, true); eq(run, false, "derselbe Lauf")
        eq((Wk.OnEncounter(3, "Smite", 0)), false, "Wipe zählt nicht")
        W.Advance(91 * 60)
        boss, run = Wk.OnEncounter(4, "Rhahk'Zor", 1)
        eq(boss, true); eq(run, true, "nach 90 Min. ein neuer Lauf")
        setKind("raid")
        boss, run = Wk.OnEncounter(5, "Onyxia", true)
        eq(boss, true); eq(run, false, "Raidboss: Boss, kein Dungeonlauf")
        setKind(nil)
        eq((Wk.OnEncounter(6, "Draußen", 1)), false, "außerhalb von Instanzen nichts")
        local m = Wk.Mine()
        eq(m.d, 2); eq(m.b, 4)
        local s = has("GWC")
        eq(s ~= nil, true, "Stand an die Gilde")
        eq(s.target, nil)
        eq(s.msg, msg("GWC", Wk.WeekId(), m.ver, 2, 4, 0))   -- 0 = keine geteilten Materialien
        local runs = 0
        for _, n in pairs(GuildPrideDB.weeklyRuns[date("*t", GetServerTime()).year]) do runs = runs + n end
        eq(runs, 2, "eigene Läufe für den Jahresrückblick")
        eq(Wk.Total("d"), 2); eq(Wk.Total("b"), 4)
        eq(Wk.MineText(), (L["Diese Woche (noch %d Tage): dein Beitrag %d Dungeonläufe, %d Bosse"]):format(Wk.DaysLeft(), 2, 4))
        GuildPrideDB.weeklyGoals = false
        setKind("party")
        eq((Wk.OnEncounter(7, "Cookie", 1)), false, "Schalter aus: nichts zählt")
        eq(Wk.Total("d"), 0)
    end)

    weektest("Wochenziele: Beiträge nur direkt von Mitgliedern, begrenzt; alte Stände, andere Wochen und Weiterleitungen verworfen", function()
        local week = Wk.WeekId()
        W.Receive("Anna", msg("GWC", week, W.server, 3, 5))
        eq(entry("Anna").d, 3); eq(entry("Anna").b, 5)
        W.Receive("Anna", msg("GWC", week, W.server - 100, 9, 9))
        eq(entry("Anna").d, 3, "älterer Stand überschreibt nicht")
        W.Receive("Fremd", msg("GWC", week, W.server, 9, 9), "WHISPER")
        eq(entry("Fremd"), nil, "kein Mitglied")
        W.Receive("Bert", msg("FWD", "Carl", "77", msg("GWC", week, W.server, 9, 9)))
        eq(entry("Carl"), nil, "weitergeleitet")
        W.Receive("Bert", msg("GWC", week, W.server, 999, 99999))
        eq(entry("Bert").d, 100, "Obergrenze Dungeonläufe"); eq(entry("Bert").b, 500, "Obergrenze Bosse")
        W.Receive("Bert", msg("GWC", week, W.server, 7, 2))
        eq(entry("Bert").d, 2, "nie mehr Dungeonläufe als Bosse")
        W.Receive("Carl", msg("GWC", week - 7 * 86400, W.server, 4, 4))
        eq(entry("Carl"), nil, "andere Woche")
        W.Receive("Carl", msg("GWC", week, week - 86400, 4, 4))
        eq(entry("Carl"), nil, "Stand aus der Vorwoche")
        W.Receive("Carl", msg("GWC", week, "x", 4, 4))
        W.Receive("Carl", msg("GWC", week, W.server, "viel", 4))
        eq(entry("Carl"), nil, "Unsinn verworfen")
        eq(Wk.Total("d"), 5); eq(Wk.Total("b"), 7)
        local top = Wk.Top("b", 2)
        eq(#top, 2); eq(top[1].name, "Anna"); eq(top[2].name, "Bert")
        -- Anfrage: nur wer etwas hat, antwortet; Dauer-Anfragen bremst die Anfragen-Sperre
        W.sent = {}
        W.Receive("Anna", msg("GWQ", week))
        eq(has("GWC"), nil, "ohne eigene Beiträge keine Antwort")
        GetInstanceInfo = function() return "Burg", "party", 1, "", 5, 0, false, 33 end
        Wk.OnEncounter(11, "Boss", 1)
        W.sent = {}
        W.Receive("Bert", msg("GWQ", week))
        eq(has("GWC") ~= nil, true, "Antwort mit eigenem Stand")
        W.sent = {}
        W.Fire("CHAT_MSG_ADDON", "GuildPride", msg("GWQ", week) .. SEP .. "2", "GUILD", "Bert")
        eq(has("GWC"), nil, "zweite Anfrage gleich danach: gesperrt")
        GuildPrideDB.weeklyGoals = false
        W.Receive("Carl", msg("GWC", week, W.server, 4, 4))
        GuildPrideDB.weeklyGoals = true
        eq(entry("Carl"), nil, "Schalter aus: nichts angenommen")
    end)

    weektest("Wochenziele: Vorgabe ohne Offiziersziel, Ehrentitel, Verlauf und Meldung, neue Woche beginnt neu", function()
        local d = G.Default()
        eq(d ~= nil, true, "Vorgabe da"); eq(d.kind, "wdungeons"); eq(d.target, 10)
        local inList
        for _, g in ipairs(G.List()) do if g.default then inList = g end end
        eq(inList, d)
        local week = Wk.WeekId()
        W.Receive("Anna", msg("GWC", week, W.server, 4, 8))
        eq(G.Progress(d), 4); eq(d.doneAt, nil)
        local printed, popup = {}, nil
        local oldPrint, oldPopup, oldOpt = ns.Print, ns.ShowMilestonePopup, GuildPrideDB.popup
        ns.Print = function(t) printed[#printed + 1] = t end
        ns.ShowMilestonePopup = function(who, text) popup = { who, text } end
        GuildPrideDB.popup = true
        W.Receive("Bert", msg("GWC", week, W.server, 6, 6))
        ns.Print, ns.ShowMilestonePopup, GuildPrideDB.popup = oldPrint, oldPopup, oldOpt
        eq(G.Progress(d), 10); eq(d.doneWeek, week); eq(d.doneAt ~= nil, true)
        eq(#d.honors, 1); eq(d.honors[1].name, "Bert", "die meisten Dungeonläufe"); eq(d.honors[1].title, L["Held der Woche"])
        eq(popup and popup[1], d.title, "Meilenstein-Meldung")
        eq(popup[2], (L["Wochenziel geschafft! Ehrentitel „%s“: %s"]):format(L["Held der Woche"], "Bert"))
        eq(#printed >= 1 and printed[1]:find(L["Gildenziel erreicht:"], 1, true) ~= nil, true, "Meldung im Chat")
        local logged
        for _, e in ipairs(ns.GuildLog()) do if e.kind == "WGOAL" and e.who == d.title then logged = e end end
        eq(logged ~= nil, true, "Eintrag im Verlauf")
        eq(ns.LogText(logged), (L["Wochenziel geschafft – %s"]):format(L["Held der Woche"] .. ": Bert"))
        eq(ns.MilestoneMatch(logged, "guild"), true, "unter Gilde im Verlauf")
        G.CheckDone()
        eq(#d.honors, 1, "nur einmal je Woche")
        eq(G.WeekNote(d), (L["Ehrentitel „%s“: %s"]):format(L["Held der Woche"], "Bert"))
        -- neue Woche: Ziel offen, Vorwoche im Archiv
        W.Advance(7 * 86400)
        G.CheckDone()
        eq(d.doneAt, nil, "neue Woche, neues Glück"); eq(G.Progress(d), 0)
        local arch = Wk.Archive()[week]
        eq(arch ~= nil, true, "Vorwoche archiviert")
        eq(arch.d, 10); eq(arch.b, 14); eq(arch.n, 2); eq(arch.top, "Bert")
        eq(entry("Anna"), nil, "Einzelwerte der Vorwoche weg")
    end)

    weektest("Wochenziele: nur Offiziere legen fest, mit Ehrentitel; Vorgabe weicht; Gold nur mit Gildenbank", function()
        local goals = ns.GuildTable("goals")
        W.Receive("Offi", msg("GOL", "Offi-5-5", W.server, "wbosses", 30, 0, 0, 0, "Bossjagd", "Bossjäger mit einem viel zu langen Ehrentitel"))
        local g = goals["Offi-5-5"]
        eq(g ~= nil, true); eq(g.reward, ("Bossjäger mit einem viel zu langen Ehrentitel"):sub(1, 30), "gekürzt"); eq(G.IsWeekly(g), true)
        eq(G.Default(), nil, "Vorgabe weicht dem Ziel der Gildenleitung")
        eq(G.Describe(g), (L["Wochenziel: %d Bosse"]):format(30))
        W.Receive("Anna", msg("GOL", "Anna-5-5", W.server, "wbosses", 30, 0, 0, 0, "Falsch", "Ich"))
        eq(goals["Anna-5-5"], nil, "Ziel eines Nicht-Offiziers nie")
        W.Receive("Anna", msg("GOL", "Offi-6-6", W.server, "wbosses", 30, 0, 0, 0, "Auch falsch", "Ich"))
        eq(goals["Offi-6-6"], nil, "Mitglied allein")
        W.Receive("Offi", msg("GOL", "Offi-7-7", W.server, "manual", 5, 0, 0, 0, "Ohne", "Titel"))
        eq(goals["Offi-7-7"].reward, nil, "Ehrentitel nur bei Wochenzielen")
        goals["Offi-7-7"] = nil
        -- Tagesplaner: Wochenziel mit Restzeit
        if not ns.Planner then W.Load("GuildPridePlanner.lua") end
        local rows = {}
        for _, s in ipairs(ns.Planner.SOURCES) do
            if s[1] == "goals" then s[2](function(e) rows[#rows + 1] = e end, {}) end
        end
        local row
        for _, e in ipairs(rows) do if e.text:find("Bossjagd", 1, true) then row = e end end
        eq(row ~= nil, true, "Zeile im Tagesplaner")
        eq(row.text, (L["Wochenziel: %s – %d/%d"]):format("Bossjagd", 0, 30)); eq(row.prio, 44)
        eq(row.sub:find((L["noch %d Tage"]):format(Wk.DaysLeft()), 1, true) ~= nil, true)
        -- Gold: ohne Gildenbank nicht anlegbar
        W.canMotd = true
        W.sent = {}
        eq(G.Create("Kasse", "wbank", 100, 0, "Schatzmeister"), false, "keine Gildenbank")
        local deposits = { { kind = "deposit", amount = 250000, t = W.server - 60 }, { kind = "withdraw", amount = 90000, t = W.server - 30 },
                           { kind = "deposit", amount = 990000, t = Wk.WeekId() - 3600 }, { kind = "deposit", item = "Erz", count = 5, t = W.server } }
        ns.Bank = { Available = function() return true end, Entries = function() return deposits end }
        eq(Wk.BankGold(), 25, "nur Gold-Einzahlungen dieser Woche")
        eq(G.Create("Kasse", "wbank", 100, 0, "Schatzmeister"), true)
        local bank
        for _, x in pairs(goals) do if x.kind == "wbank" then bank = x end end
        eq(G.Progress(bank), 25); eq(bank.reward, "Schatzmeister")
        local sent = has("GOL")
        eq(sent ~= nil and sent.msg:find("Schatzmeister", 1, true) ~= nil, true, "Ehrentitel wird mitgeschickt")
        deposits[#deposits + 1] = { kind = "deposit", amount = 800000, t = W.server }
        G.BankRead()
        eq(G.Progress(bank), 100, "Offizier liest das Protokoll: Stand steigt")
        W.Advance(7 * 86400)
        eq(G.Progress(bank), 0, "Stand der Vorwoche gilt nicht mehr")
        W.canMotd = false
        G.BankRead()
        eq(G.Progress(bank), 0, "Mitglieder setzen keinen Stand")
    end)
end
