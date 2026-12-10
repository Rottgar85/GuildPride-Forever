-- Tests: Raid-Anwesenheit in der Event-Auswertung (Events/GuildPrideEventStats.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    if not ns.EventStats then W.Load("GuildPrideEventStats.lua") end
    local E, L = ns.EventStats, ns.L

    local function T(y, m, d, h) return os.time({ year = y, month = m, day = d, hour = h or 20 }) end
    -- Testdaten: drei Raids im Oktober/November, ein normales Event, ein alter Eintrag ohne Zusatzdaten
    local function Records()
        return {
            a = { title = "Ony 1", t = T(2026, 10, 7), kind = "raid", inst = "ony", yes = { "Anna", "Bert", "Carl" },
                  present = { "Anna", "Bert", "Dora" }, no = { "Emil" }, away = { "Carl" }, late = { Bert = 25 } },
            b = { title = "Ony 2", t = T(2026, 11, 4), kind = "raid", inst = "ony", yes = { "Anna", "Bert", "Carl" },
                  present = { "Anna", "Bert", "Carl" }, no = {}, away = {}, late = { Carl = 8 } },
            c = { title = "Ony 3", t = T(2026, 11, 11), kind = "raid", inst = "ony", yes = { "Anna", "Carl", "Emil" },
                  present = { "Anna" }, no = { "Bert" }, away = { "Carl" }, late = {} },
            d = { title = "Angeln", t = T(2026, 11, 12), yes = { "Bert" }, present = { "Bert" }, no = {}, away = {}, late = {} },
            old = { title = "Alt", t = T(2026, 9, 1), yes = { "Anna" }, present = {} },
            bad = { title = "Kaputt" },
        }
    end
    local function find(s, name) for _, p in ipairs(s.players) do if p.name == name then return p end end end

    test("Raid-Anwesenheit: je Mitglied Quote, Pünktlichkeit, Absagen, Abmeldungen und Monate", function()
        local s = E.Members(Records())
        eq(s.events, 5, "kaputter Eintrag zählt nicht")
        eq(table.concat(s.months, ","), "2026-09,2026-10,2026-11")
        local anna, bert, carl, emil, dora = find(s, "Anna"), find(s, "Bert"), find(s, "Carl"), find(s, "Emil"), find(s, "Dora")
        eq(anna.yes, 4); eq(anna.came, 3); eq(anna.timed, 3, "alter Eintrag ohne late-Liste: Pünktlichkeit unbekannt"); eq(anna.late, 0)
        eq(anna.punct, 1)
        eq(bert.yes, 3); eq(bert.came, 3); eq(bert.late, 1, "25 Min. zu spät"); eq(bert.no, 1)
        eq(math.floor(bert.punct * 100 + 0.5), 67)
        eq(carl.came, 1); eq(carl.late, 0, "8 Min.: noch pünktlich"); eq(carl.away, 2)
        eq(emil.yes, 1); eq(emil.came, 0); eq(emil.no, 1); eq(emil.punct, nil)
        eq(dora.yes, 0); eq(dora.present, 1); eq(dora.quote, -1)
        eq(bert.months["2026-11"].yes, 2); eq(bert.months["2026-11"].came, 2); eq(bert.months["2026-11"].no, 1)
        -- Rangliste: Quote, dann wie oft da, dann weniger Absagen
        eq(s.players[1].name, "Bert"); eq(s.players[2].name, "Anna"); eq(s.players[3].name, "Carl")
        eq(E.History(anna, 2), "10/26 1/1 · 11/26 2/2")
        eq(E.History(anna, 12), "09/26 0/1 · 10/26 1/1 · 11/26 2/2")
    end)

    test("Raid-Anwesenheit: Filter nur Raids und Monat", function()
        local s = E.Members(Records(), { raid = true })
        eq(s.events, 3); eq(find(s, "Bert").yes, 2, "Angeln zählt nicht"); eq(table.concat(s.months, ","), "2026-10,2026-11")
        s = E.Members(Records(), { raid = true, month = "2026-11" })
        eq(s.events, 2); eq(find(s, "Anna").yes, 2); eq(find(s, "Bert").no, 1)
        eq(table.concat(s.months, ","), "2026-10,2026-11", "Monatsliste unabhängig vom gewählten Monat")
        eq(E.Members({}, { raid = true }).events, 0)
        eq(E.StepMonth(s.months, nil, -1), "2026-11"); eq(E.StepMonth(s.months, "2026-11", -1), "2026-10")
        eq(E.StepMonth(s.months, "2026-10", -1), "2026-10", "früher geht nicht"); eq(E.StepMonth(s.months, "2026-11", 1), nil, "danach: alle")
        eq(E.StepMonth(s.months, nil, 1), nil); eq(E.StepMonth({}, nil, -1), nil)
    end)

    test("Raid-Anwesenheit: Zeilen und Export als Text", function()
        local lines = E.MemberLines(Records(), { raid = true })
        eq(lines[1]:find((L["%d Events (%s) · Rang · da/zugesagt · pünktlich · Absagen · abgemeldet"]):format(3, L["nur Raids"] .. " · " .. L["alle Monate"]), 1, true) ~= nil, true)
        eq(lines[2]:find("1. Anna", 1, true) == 1, true, "gleiche Quote: öfter da zuerst – " .. lines[2])
        eq(lines[3]:find("2. Bert", 1, true) == 1, true, lines[3])
        eq(lines[3]:find((L["pünktlich %d %%"]):format(50), 1, true) ~= nil, true)
        eq(lines[3]:find((L["%d Absagen"]):format(1), 1, true) ~= nil, true)
        local last = lines[#lines]
        eq(last:find("Dora", 1, true) ~= nil, true, "ohne Zusage am Ende")
        eq(E.MemberLines({}, { raid = true })[1]:find(L["Keine Raids in diesem Zeitraum."], 1, true) == 1, true)
        local text = E.ExportText(Records(), { month = "2026-11" })
        eq(text:find("|c", 1, true), nil, "nur lesbarer Text")
        local rows = {}
        for l in text:gmatch("[^\n]+") do rows[#rows + 1] = l end
        eq(rows[1]:find("2026-11", 1, true) ~= nil, true)
        eq(rows[2], L["Rang; Name; da; zugesagt; Quote %; pünktlich %; Absagen; abgemeldet; Verlauf (Monat da/zugesagt)"])
        eq(rows[3], "1; Anna; 2; 2; 100; 100; 0; 0; 11/26 2/2")
        local hasEmil
        for _, r in ipairs(rows) do if r:find("Emil", 1, true) then hasEmil = r end end
        eq(hasEmil, "4; Emil; 0; 1; 0; -; 0; 0; 11/26 0/1")
    end)

    test("Raid-Anwesenheit: Erfassen mit Absagen, Abmeldungen, Instanz; Speicher begrenzt", function()
        local oldAbs = ns.Absence
        ns.Absence = { List = function() return {
            { who = "Carl", from = 20261103, to = 20261110 },
            { who = "Dora", from = 20261201, to = 20261205 },
            { who = "Carl", from = 20261104, to = 20261104 },
        } end }
        local ok, err = pcall(function()
            local e = { t = T(2026, 11, 4), kind = "raid", inst = "ony",
                signups = { Anna = { s = "yes" }, Bert = { s = "no" }, Emil = { s = "maybe" } } }
            local rec = E.Enrich({ t = e.t, yes = { "Anna" }, present = { "Anna" } }, e)
            eq(#rec.no, 1); eq(rec.no[1], "Bert")
            eq(#rec.away, 1, "nur wer an dem Tag abgemeldet ist, jeder einmal"); eq(rec.away[1], "Carl")
            eq(rec.kind, "raid"); eq(rec.inst, "ony"); eq(type(rec.late), "table")
        end)
        ns.Absence = oldAbs
        if not ok then error(err, 0) end
        local recs = {}
        for i = 1, E.MAX_RECORDS + 5 do recs["k" .. i] = { t = 1000 + i, yes = {}, present = {} } end
        eq(E.Prune(recs), 5)
        local n = 0
        for _ in pairs(recs) do n = n + 1 end
        eq(n, E.MAX_RECORDS); eq(recs.k1, nil, "die ältesten fallen weg"); eq(recs["k" .. (E.MAX_RECORDS + 5)] ~= nil, true)
        eq(E.Prune(recs), 0)
        eq(E.Detail(), true, "ab Werk an"); eq(ns.DEFAULTS.attendanceStats, true)
        local guild = {}
        for _, k in ipairs(ns.TIER_KEYS.guild) do guild[k] = true end
        eq(guild.attendanceStats, true, "schon ab Light")
    end)

    test("Raid-Anwesenheit: Fenster nur für Offiziere, Ansicht Mitglieder, Export ins Kopierfenster", function()
        local att = ns.GuildTable("attendance")
        local keep = {}
        for k, v in pairs(att) do keep[k] = v end
        wipe(att)
        for k, v in pairs(Records()) do att[k] = v end
        local oldPrint, oldCopy, oldMotd = ns.Print, ns.ShowCopy, W.canMotd
        local said, copied = {}, nil
        ns.Print = function(m) said[#said + 1] = m end
        ns.ShowCopy = function(head, text) copied = { head, text } end
        local ok, err = pcall(function()
            W.canMotd = false
            E.Open()
            eq(said[#said], L["Die Event-Auswertung sehen nur Offiziere."])
            E.Export()
            eq(copied, nil, "Export nur für Offiziere")
            W.canMotd = true
            eq(ns.RunCommand("anwesenheit"), true)
            local win = E.Window()
            eq(win:IsShown(), true); eq(win.export:IsShown(), true)
            eq(win.lines[2]:find("1. Bert", 1, true) == 1, true, "Mitglieder: Rangliste")
            win.kind.scripts.OnClick()
            eq(win.lines[1]:find(L["nur Raids"], 1, true) ~= nil, true)
            win.prev.scripts.OnClick()
            eq(win.lines[1]:find("2026-11", 1, true) ~= nil, true, "letzter Monat")
            win.export.scripts.OnClick()
            eq(copied[1], L["Raid-Anwesenheit exportieren"]); eq(copied[2]:find("2026-11", 1, true) ~= nil, true)
            win.month.scripts.OnClick()
            eq(win.lines[1]:find(L["alle Monate"], 1, true) ~= nil, true)
            win.view.scripts.OnClick()
            eq(win.lines[1], "|cffffd100" .. L["Wochentage (Spieler im Schnitt)"] .. "|r", "zurück zur Übersicht")
            eq(win.export:IsShown(), false)
            -- Schalter aus: nur die Übersicht
            GuildPrideDB.attendanceStats = false
            win.view.scripts.OnClick()
            eq(win.view:IsShown(), false); eq(win.lines[1], "|cffffd100" .. L["Wochentage (Spieler im Schnitt)"] .. "|r")
            eq(ns.RunCommand("anwesenheit"), true)
            eq(said[#said], L["Die Raid-Anwesenheit ist aus (Einstellungen › Gilde)."])
            GuildPrideDB.attendanceStats = nil
            win:Hide()
        end)
        ns.Print, ns.ShowCopy, W.canMotd = oldPrint, oldCopy, oldMotd
        GuildPrideDB.attendanceStats = nil
        wipe(att)
        for k, v in pairs(keep) do att[k] = v end
        if not ok then error(err, 0) end
    end)

    test("Raid-Anwesenheit: alle neuen Texte haben eine englische Übersetzung", function()
        local EN = {}
        local oldLocale = GetLocale
        GetLocale = function() return "enUS" end
        assert(loadfile("Locale/GuildPrideLocale.lua"))("GuildPrideForever", EN)
        GetLocale = oldLocale
        local missing = {}
        local f = assert(io.open("Events/GuildPrideEventStats.lua", "rb"))
        local text = f:read("*a")
        f:close()
        for key in text:gmatch('L%["(.-)"%]') do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        for _, key in ipairs({ "Raid-Anwesenheit: Teilnahme, Pünktlichkeit und Absagen je Mitglied und Monat erfassen und auswerten (nur Offiziere, /gp auswertung)",
            "Raid-Anwesenheit je Mitglied und Monat (Offiziere)" }) do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        eq(#missing, 0, "ohne Englisch: " .. table.concat(missing, " | "))
    end)
end
