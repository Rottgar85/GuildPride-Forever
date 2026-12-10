-- Tests: Gilden-Jahresrückblick (Guild/GuildPrideReview.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Instances then W.Load("GuildPrideInstances.lua") end
    W.Load("GuildPrideReview.lua")
    local R, L = ns.Review, ns.L
    local TABLES = { "log", "history", "album", "attendance", "events", "goals", "goalDefault", "weeklyArchive", "weekly" }

    -- Gildendaten für die Dauer eines Tests leeren und danach zurücklegen
    local function reviewtest(name, fn)
        test(name, function()
            local saved = {}
            for _, k in ipairs(TABLES) do
                local t, copy = ns.GuildTable(k), {}
                for key, v in pairs(t) do copy[key] = v end
                saved[k] = copy
                wipe(t)
            end
            local oldRuns, oldPrint = GuildPrideDB.weeklyRuns, ns.Print
            GuildPrideDB.weeklyRuns = nil
            local ok, err = pcall(fn)
            for _, k in ipairs(TABLES) do
                local t = wipe(ns.GuildTable(k))
                for key, v in pairs(saved[k]) do t[key] = v end
            end
            GuildPrideDB.weeklyRuns, ns.Print = oldRuns, oldPrint
            GuildPrideDB.yearReview = true
            if not ok then error(err, 0) end
        end)
    end
    local function text(lines) return table.concat(lines, "\n") end
    local function has(lines, s) return text(lines):find(s, 1, true) ~= nil end

    reviewtest("Jahresrückblick: ohne Daten steht es da, nichts wird erfunden", function()
        eq(R.Wanted(), true, "ab Werk an")
        local s = R.Compute(date("*t", GetServerTime()).year)
        eq(s.since, nil); eq(s.any, false)
        local lines = R.Lines(s)
        eq(#lines, 1)
        eq(lines[1]:find(L["Noch keine Daten. GuildPride sammelt sie ab jetzt – Meilensteine, Events, Bosse und Wochenziele."], 1, true) ~= nil, true)
        GuildPrideDB.yearReview = false
        local said
        ns.Print = function(t) said = t end
        R.Open()
        eq(said, L["Der Jahresrückblick ist aus (Einstellungen › Gilde)."], "Schalter aus")
    end)

    reviewtest("Jahresrückblick: Zahlen je Jahr und gesamt aus Verlauf, Mitgliedern, Album, Events und Wochenzielen", function()
        local Y = date("*t", GetServerTime()).year
        local tY = os.time({ year = Y, month = 1, day = 2, hour = 12 })
        local tP = os.time({ year = Y - 1, month = 6, day = 1, hour = 12 })
        eq(tY < GetServerTime(), true, "Testzeit liegt im laufenden Jahr")
        local log = ns.GuildTable("log")
        log[1] = { kind = "LEVEL", who = "Anna", value = 60, t = tY }
        log[2] = { kind = "LEVEL", who = "Anna", value = 30, t = tY + 10 }
        log[3] = { kind = "BOSS", who = "Bert", value = "Onyxia", t = tY + 20 }
        log[4] = { kind = "JOIN", who = "Carl", t = tY + 30 }
        log[5] = { kind = "MOUNT", who = "Bert", value = "Pferd", t = tP }
        log[6] = { kind = "WGOAL", who = "Dungeonwoche", value = "Held der Woche: Bert", t = tY + 40 }
        local hist = ns.GuildTable("history")
        hist.Carl = { joins = { tY }, leaves = {}, ranks = {} }
        hist.Dora = { joins = { tP }, leaves = { tY + 5 }, ranks = {} }
        local album = ns.GuildTable("album")
        album[1] = { t = tY, boss = "Onyxia", inst = "Onyxias Hort" }
        album[2] = { t = tP, boss = "Ragnaros", inst = "Geschmolzener Kern" }
        local att = ns.GuildTable("attendance")
        att.a = { title = "Ony", t = tY, yes = {}, present = { "Anna", "Bert" } }
        att.b = { title = "Ony", t = tY + 3600, yes = {}, present = { "Bert" } }
        local events = ns.GuildTable("events")
        events.e1 = { t = tY, title = "Ony", kind = "raid", inst = "ony", signups = {} }
        events.e2 = { t = tY + 86400, title = "Ony 2", kind = "raid", inst = "ony", signups = {} }
        events.e3 = { t = tY, title = "Weg", kind = "raid", inst = "ony", deleted = true }
        local goals = ns.GuildTable("goals")
        goals.g1 = { id = "g1", ver = tY, kind = "wdungeons", target = 10, title = "Dungeonwoche", honors = { { week = tY, name = "Bert", title = "Held der Woche" } } }
        goals.g2 = { id = "g2", ver = tY, kind = "manual", target = 1, title = "Fest", doneAt = tY + 50 }
        ns.GuildTable("weeklyArchive")[tY] = { d = 12, b = 30, n = 3, top = "Anna" }
        ns.GuildTable("weeklyArchive")[tP] = { d = 4, b = 9, n = 1 }
        GuildPrideDB.weeklyRuns = { [Y] = { dm = 3, sfk = 1 }, [Y - 1] = { dm = 1 } }

        local s = R.Compute(Y)
        eq(s.since, tP, "älteste Aufzeichnung"); eq(s.any, true)
        eq(s.milestones, 3); eq(s.levels, 2); eq(s.level60, 1); eq(s.raidBosses, 1); eq(s.mounts, 0)
        eq(s.weeklyGoals, 1); eq(s.goals, 1, "erreichte Gildenziele ohne Wochenziele")
        eq(s.joined, 1); eq(s.left, 1)
        eq(s.albumBosses, 1); eq(s.eventsHeld, 2); eq(s.events, 2, "gelöschte zählen nicht")
        eq(s.weeks, 1); eq(s.dungeons, 12); eq(s.bosses, 30); eq(s.bestWeek.week, tY)
        eq(s.runs.dm, 3); eq(s.runs.sfk, 1)
        local who, n = R.Best(s.byMember); eq(who, "Anna"); eq(n, 2)
        who, n = R.Best(s.present); eq(who, "Bert"); eq(n, 2)
        who, n = R.Best(s.honors); eq(who, "Bert"); eq(n, 1)
        local ony = ns.Instances.Find("raid", "ony").name
        eq(s.insts[ony], 2)
        local lines = R.Lines(s)
        eq(has(lines, (L["Aufzeichnung auf diesem PC seit %s."]):format(date("%d.%m.%Y", tP))), true)
        eq(has(lines, L["Frühere Monate des Jahres fehlen."]), false, "Daten reichen bis ins Vorjahr")
        eq(has(lines, ("%s (%d)"):format("Anna", 2)), true)
        eq(has(lines, ("%s (%d)"):format(ony, 2)), true)
        eq(has(lines, L["keine Daten"]), false)
        -- Vorjahr: Aufzeichnung beginnt im Juni
        s = R.Compute(Y - 1)
        eq(s.milestones, 1); eq(s.mounts, 1); eq(s.joined, 1); eq(s.left, 0); eq(s.dungeons, 4); eq(s.runs.dm, 1)
        lines = R.Lines(s)
        eq(has(lines, L["Frühere Monate des Jahres fehlen."]), true)
        eq(has(lines, L["keine Daten"]), true, "fehlende Werte sind markiert")
        -- vor der Aufzeichnung
        lines = R.Lines(R.Compute(Y - 3))
        eq(has(lines, L["Für dieses Jahr gibt es keine Daten."]), true)
        eq(has(lines, L["In diesem Zeitraum wurde nichts aufgezeichnet."]), true)
        -- alles
        s = R.Compute(nil)
        eq(s.milestones, 4); eq(s.dungeons, 16); eq(s.weeks, 2); eq(s.runs.dm, 4); eq(s.albumBosses, 2)
        who = R.Best(s.byMember); eq(who, "Anna", "Gleichstand: alphabetisch")
        -- volles Protokoll: Hinweis, dass Älteres fehlen kann
        for i = #log + 1, 500 do log[i] = { kind = "JOIN", who = "X" .. i, t = tP + i } end
        lines = R.Lines(R.Compute(Y))
        eq(has(lines, (L["Der Verlauf hält nur die letzten %d Einträge (ältester: %s)."]):format(500, date("%d.%m.%Y", tP))), true)
    end)

    reviewtest("Jahresrückblick: laufende Woche zählt mit, wenn Wochenziele an sind", function()
        if not ns.Weekly then W.Load("GuildPrideWeekly.lua") end
        local Wk = ns.Weekly
        local week = Wk.WeekId()
        Wk.Store("Anna", GetServerTime(), 5, 7)
        local y = date("*t", week).year
        local s = R.Compute(y)
        eq(s.dungeons, 5); eq(s.bosses, 7); eq(s.weeks, 1); eq(s.bestWeek.current, true)
        GuildPrideDB.weeklyGoals = false
        s = R.Compute(y)
        GuildPrideDB.weeklyGoals = true
        eq(s.dungeons, 0, "Wochenziele aus: nur das Archiv")
    end)
end
