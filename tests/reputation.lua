-- Tests: Ruf-Planer (Comfort/GuildPrideReputation.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    if not ns.SelfTest then W.Load("GuildPrideSelfTest.lua") end
    if not ns.Planner then W.Load("GuildPridePlanner.lua") end
    W.Load("GuildPrideReputation.lua")
    local R, P, L, ST = ns.Rep, ns.Planner, ns.L, ns.SelfTest

    -- Fraktionen wie C_Reputation.GetFactionDataByIndex sie liefert
    local FACTIONS = {
        { name = "Allianz", isHeader = true, factionID = 469 },
        { name = "Sturmwind", factionID = 72, reaction = 5, currentStanding = 3500, currentReactionThreshold = 3000, nextReactionThreshold = 9000 },
        { name = "Eisenschmiede", factionID = 47, reaction = 8, currentStanding = 42999, currentReactionThreshold = 42000, nextReactionThreshold = 42999 },
        { name = "Andere", isHeader = true, isCollapsed = true, factionID = 1169 },
        { name = "Holzschlundfeste", factionID = 576, reaction = 2, currentStanding = -20000, currentReactionThreshold = -6000, nextReactionThreshold = -3000 },
        { name = "Kaputt", factionID = 1, reaction = 9, currentStanding = 0, currentReactionThreshold = 0, nextReactionThreshold = 1 },
    }
    local QUESTS = { q = {
        [10] = { "Viel Ruf", 20, 15, rep = { 72, 250 } },
        [11] = { "Wenig Ruf", 20, 15, rep = { 72, 50, 47, 25 } },
        [12] = { "Minus", 20, 15, rep = { 72, -100 } },
        [13] = { "Im Log", 20, 15, rep = { 72, 10 } },
        [14] = { "Erledigt", 20, 15, rep = { 72, 500 } },
        [15] = { "Dungeon", 22, 18, rep = { 72, 75 } },
    } }

    local function reptest(name, fn)
        test(name, function()
            local old = { C_Reputation, ns.QuestData, ns.QuestBook, ns.DungeonQuestData, ns.Print, GuildPrideDB.repTracked,
                GuildPrideDB.repPlanner, GuildPrideDB.preset, ns.Planner.SOURCES }
            local said = {}
            C_Reputation = {
                GetNumFactions = function() return #FACTIONS end,
                GetFactionDataByIndex = function(i) return FACTIONS[i] end,
            }
            ns.QuestData = QUESTS
            ns.DungeonQuestData = { inst = { dm = { 15 } }, q = {} }
            ns.QuestBook = {
                Me = function() return { level = 20, faction = "A" } end,
                InLog = function(id) return id == 13 end,
                Available = function(id) return id ~= 14 and id ~= 13 end,
                Name = function(id) return QUESTS.q[id][1] end,
                ShowStart = function(id) said[#said + 1] = "start:" .. id end,
            }
            ns.Print = function(m) said[#said + 1] = m end
            GuildPrideDB.repTracked, GuildPrideDB.repPlanner, GuildPrideDB.preset = nil, nil, nil
            R.Reindex()
            local ok, err = pcall(fn, said)
            C_Reputation, ns.QuestData, ns.QuestBook, ns.DungeonQuestData, ns.Print, GuildPrideDB.repTracked,
                GuildPrideDB.repPlanner, GuildPrideDB.preset, ns.Planner.SOURCES = unpack(old, 1, 9)
            R.Reindex()
            if R.Window() then R.Window():Hide() end
            if not ok then error(err, 0) end
        end)
    end

    reptest("Ruf-Planer: Fraktionen lesen – Gruppen ohne Ruf und kaputte Werte fehlen, eingeklappte Gruppe gemeldet", function()
        local list, collapsed = R.Read()
        eq(#list, 3); eq(list[1].name, "Sturmwind"); eq(list[2].id, 47); eq(list[3].reaction, 2)
        eq(collapsed, true)
        -- geschützte Werte zählen nicht
        local oldSecret = ns.IsSecret
        ns.IsSecret = function(v) return v == 3500 end
        eq(#R.Read(), 2, "geschützter Stand"); ns.IsSecret = oldSecret
        -- ohne C_Reputation: alte Schnittstelle
        C_Reputation = nil
        local oldNum, oldInfo = GetNumFactions, GetFactionInfo
        GetNumFactions = function() return 2 end
        GetFactionInfo = function(i)
            if i == 1 then return "Kopf", "", 4, 0, 1, 0, false, false, true, false, false, false, false, 1 end
            return "Darnassus", "", 6, 9000, 21000, 12000, false, false, false, false, false, false, false, 69
        end
        local ok, err = pcall(function()
            local old = R.Read()
            eq(#old, 1); eq(old[1].id, 69); eq(old[1].cur, 12000); eq(old[1].hi, 21000)
        end)
        GetNumFactions, GetFactionInfo = oldNum, oldInfo
        if not ok then error(err, 0) end
        C_Reputation = nil
        eq(#R.Read(), 0, "gar keine Schnittstelle: leer, kein Fehler")
    end)

    reptest("Ruf-Planer: Stand, Rest bis zur nächsten Stufe, höchste Stufe", function()
        local list = R.Read()
        local p = R.Progress(list[1])
        eq(p.have, 500); eq(p.span, 6000); eq(p.left, 5500); eq(p.pct, 8); eq(p.next, L["Wohlwollend"])
        eq(R.ProgressText(list[1]), (L["%d/%d (%d %%) · noch %d bis %s"]):format(500, 6000, 8, 5500, L["Wohlwollend"]))
        eq(R.Progress(list[2]).top, true); eq(R.ProgressText(list[2]), L["höchste Stufe"])
        eq(R.Progress(list[3]).left, 3000, "Feindselig: bis Unfreundlich")
        eq(R.StandingName(1), L["Hasserfüllt"]); eq(R.StandingName(8), L["Ehrfürchtig"]); eq(R.StandingName(nil), "?")
        local oldLabel = FACTION_STANDING_LABEL5
        FACTION_STANDING_LABEL5 = "Friendly"
        eq(R.StandingName(5), "Friendly", "Name vom Spiel geht vor")
        FACTION_STANDING_LABEL5 = oldLabel
    end)

    reptest("Ruf-Planer: verfolgen – je Charakter, höchstens 8, abwählen räumt auf", function(said)
        eq(R.TrackedCount(), 0); eq(GuildPrideDB.repTracked, nil, "nichts gespeichert, solange nichts verfolgt wird")
        eq(R.SetTracked(72, true), true); eq(R.IsTracked(72), true)
        eq(type(GuildPrideDB.repTracked[ns.Me()]), "table")
        for id = 100, 106 do eq(R.SetTracked(id, true), true) end
        eq(R.TrackedCount(), 8)
        local ok, why = R.SetTracked(999, true)
        eq(ok, false); eq(why, "full")
        eq(R.ToggleTracked(999), false)
        eq(said[#said], (L["Ruf-Planer: Du verfolgst schon %d Fraktionen – erst eine abwählen."]):format(8))
        eq(R.SetTracked(72, true), true, "schon verfolgt: bleibt")
        for id = 100, 106 do R.SetTracked(id, false) end
        eq(R.ToggleTracked(72), true); eq(R.IsTracked(72), false)
        eq(GuildPrideDB.repTracked[ns.Me()], nil, "leere Liste entfernt")
        eq(R.SetTracked("x", true), false)
    end)

    reptest("Ruf-Planer: Wege zum Ruf – offene Quests mit Ruf, Questlog zuerst, Dungeon markiert", function()
        local w = R.Ways(72, { level = 20, faction = "A" })
        eq(w.count, 4, "ohne negative und erledigte"); eq(w.sum, 250 + 50 + 10 + 75)
        eq(w.list[1].id, 13); eq(w.list[1].inLog, true)
        eq(w.list[2].id, 10); eq(w.list[3].id, 15); eq(w.list[3].dungeon, "dm"); eq(w.list[4].id, 11)
        eq(#R.Ways(72, nil, 2).list, 2); eq(R.Ways(72, nil, 2).count, 4)
        eq(R.Ways(47).count, 1); eq(R.Ways(999).count, 0); eq(R.Ways(nil).count, 0)
        ns.QuestBook = nil
        eq(R.Ways(72).count, 0, "ohne Questbuch: nichts")
    end)

    reptest("Ruf-Planer: im Tagesplaner nur verfolgte Fraktionen, mit Rest und offenen Quests", function()
        local rows = {}
        local function add(e) rows[#rows + 1] = e end
        R.PlannerRows(add, { me = { level = 20, faction = "A" } })
        eq(#rows, 0, "nichts verfolgt")
        R.SetTracked(72, true); R.SetTracked(47, true); R.SetTracked(12345, true)
        R.PlannerRows(add, { me = { level = 20, faction = "A" } })
        eq(#rows, 2, "unbekannte Fraktion fehlt")
        eq(rows[1].text, (L["Ruf: %s – %s, noch %d bis %s"]):format("Sturmwind", L["Freundlich"], 5500, L["Wohlwollend"]))
        eq(rows[1].sub, (L["%d offene Quests mit Ruf (zusammen +%d)"]):format(4, 385)); eq(rows[1].kind, "rep")
        eq(rows[2].text, (L["Ruf: %s – %s (höchste Stufe)"]):format("Eisenschmiede", L["Ehrfürchtig"])); eq(rows[2].sub, nil)
        -- über den Tagesplaner
        P.SOURCES = { (function() for _, s in ipairs(P.SOURCES) do if s[1] == "rep" then return s end end end)() }
        eq(P.SOURCES[1] ~= nil, true, "Quelle „rep“ im Tagesplaner")
        local list = P.Collect({ now = W.server, me = { level = 20, faction = "A" } })
        eq(#list, 2); eq(P.Lines(list)[1]:find("Sturmwind", 1, true) ~= nil, true)
        list[1].click()
        eq(R.Window():IsShown(), true, "Klick öffnet den Ruf-Planer")
        GuildPrideDB.repPlanner = false
        rows = {}
        R.PlannerRows(add, {})
        eq(#rows, 0, "Schalter aus")
        GuildPrideDB.repPlanner, GuildPrideDB.preset = nil, "light"
        R.PlannerRows(add, {})
        eq(#rows, 0, "Light: nicht dabei")
    end)

    reptest("Ruf-Planer: Fenster – Liste, Klick zeigt Wege, verfolgen, Quest-Klick setzt Wegpunkt, /gp ruf", function(said)
        eq(ns.RunCommand("ruf"), true)
        local win = R.Window()
        eq(win:IsShown(), true)
        eq(win.lines[1]:find(L["Alle Fraktionen – Klick zeigt Wege zum Ruf"], 1, true) ~= nil, true)
        eq(win.lines[2]:find("Sturmwind", 1, true) ~= nil, true)
        eq(win.lines[#win.lines]:find(L["Eingeklappte Gruppen im Ruf-Fenster des Spiels fehlen hier – dort aufklappen."], 1, true) ~= nil, true)
        win.rows[2].scripts.OnMouseUp()
        eq(win.lines[1]:find("Sturmwind", 1, true) ~= nil, true, "Ansicht der Fraktion")
        eq(win.lines[3]:find(L["Nicht verfolgt"], 1, true) ~= nil, true)
        eq(win.lines[5]:find("Im Log", 1, true) ~= nil, true); eq(win.lines[5]:find(L["im Questlog"], 1, true) ~= nil, true)
        eq(win.lines[7]:find((L["Dungeon: %s"]):format(ns.Dungeons and ns.Dungeons.Get("dm") and ns.Dungeons.Name(ns.Dungeons.Get("dm")) or "dm"), 1, true) ~= nil, true)
        win.track.scripts.OnClick()
        eq(R.IsTracked(72), true); eq(win.lines[3]:find(L["Verfolgt: steht im Tagesplaner"], 1, true) ~= nil, true)
        win.rows[6].scripts.OnMouseUp()
        eq(said[#said], "start:10", "Quest-Klick: Wegpunkt zum Questgeber")
        win.back.scripts.OnClick()
        eq(win.lines[1]:find((L["Verfolgt (%d/%d) – im Tagesplaner"]):format(1, 8), 1, true) ~= nil, true)
        -- Teil des Namens öffnet die Fraktion
        eq(ns.RunCommand("ruf eisen"), true)
        eq(win.lines[1]:find("Eisenschmiede", 1, true) ~= nil, true)
        eq(win.lines[2]:find(L["höchste Stufe"], 1, true) ~= nil, true)
        eq(#win.lines, 3, "höchste Stufe: keine Wege")
        eq(ns.RunCommand("ruf quatsch"), true)
        local found = false
        for _, m in ipairs(said) do if m == (L["Ruf-Planer: keine Fraktion „%s“ gefunden."]):format("quatsch") then found = true end end
        eq(found, true)
        GuildPrideDB.repPlanner = false
        R.Open()
        eq(said[#said], L["Der Ruf-Planer ist aus (Einstellungen › Komfort)."])
    end)

    reptest("Ruf-Planer: Selbsttest, Schalter, Stufe, Befehl in Suche und Hilfe", function()
        local s, text = R.SelfCheck()
        eq(s, ST.OK); eq(text:find("Sturmwind", 1, true) ~= nil, true)
        C_Reputation = { GetNumFactions = function() return 0 end, GetFactionDataByIndex = function() end }
        eq((R.SelfCheck()), ST.UNSURE)
        C_Reputation = nil
        eq((R.SelfCheck()), ST.MISSING)
        eq(ns.DEFAULTS.repPlanner, true)
        local solo = {}
        for _, k in ipairs(ns.TIER_KEYS.solo) do solo[k] = true end
        eq(solo.repPlanner, true, "ab Medium")
        eq(ns.TIER_CMDS.ruf, "solo")
    end)

    test("Ruf-Planer: alle Texte haben eine englische Übersetzung", function()
        local EN = {}
        local oldLocale = GetLocale
        GetLocale = function() return "enUS" end
        assert(loadfile("Locale/GuildPrideLocale.lua"))("GuildPrideForever", EN)
        GetLocale = oldLocale
        local missing = {}
        local f = assert(io.open("Comfort/GuildPrideReputation.lua", "rb"))
        local text = f:read("*a")
        f:close()
        for key in text:gmatch('L%["(.-)"%]') do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        for _, key in ipairs({ "Ruf-Planer: Stand und Rest bis zur nächsten Stufe, Quests mit Ruf; verfolgte Fraktionen im Tagesplaner (/gp ruf)",
            "Ruf-Planer: Stand, Rest bis zur nächsten Stufe, Quests mit Ruf" }) do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        eq(#missing, 0, "ohne Englisch: " .. table.concat(missing, " | "))
    end)
end
