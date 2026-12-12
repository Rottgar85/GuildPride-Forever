-- Tests: Zusammenspiel der Planungs-Module – Tagesplaner (erledigt, Charakterfilter), Einstellungen, Übersicht
-- (Core/GuildPrideModules.lua, Comfort/GuildPridePlanner.lua, UI/GuildPrideSettingsUI.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    local P = ns.Planner

    local function plan(name, fn)
        test(name, function()
            local oldSources, oldExtra, oldFilter = P.SOURCES, ns.PLANNER_EXTRA, P.charFilter
            local oldDone, oldOff = GuildPrideDB.plannerDone, GuildPrideDB.plannerOff
            GuildPrideDB.plannerDone, GuildPrideDB.plannerOff = nil, nil
            P.SOURCES = {}
            ns.PLANNER_EXTRA = {}
            local ok, err = pcall(fn)
            P.SOURCES, ns.PLANNER_EXTRA, P.charFilter = oldSources, oldExtra, oldFilter
            GuildPrideDB.plannerDone, GuildPrideDB.plannerOff = oldDone, oldOff
            if P.Window() then P.Window():Hide() end
            if not ok then error(err, 0) end
        end)
    end

    plan("Planung: Tagesplaner – keine Doppel, erledigt bis morgen, Charakterfilter, Quelle abschaltbar", function()
        ns.AddPlannerSource("t1", function(add)
            add({ id = "x", text = "Eins", char = "Anna" }); add({ id = "x", text = "Eins doppelt", char = "Anna" })
            add({ id = "y", text = "Zwei", char = "Bert" }); add({ text = "Ohne Charakter" })
        end, nil, "Test")
        local ctx = { now = GetServerTime(), me = { level = 60 } }
        eq(#P.Collect(ctx), 3, "doppelte Nummer nur einmal")
        P.MarkDone("x")
        eq(#P.Collect(ctx), 2)
        eq(P.IsDone("x"), true)
        GuildPrideDB.plannerDone.x = 19990101   -- von einem Vortag: gilt nicht mehr
        eq(P.IsDone("x"), false)
        P.MarkDone("y")
        eq(GuildPrideDB.plannerDone.x, nil, "Vortage werden geräumt")
        GuildPrideDB.plannerDone = nil
        eq(table.concat(P.Chars(P.Collect(ctx)), ","), "Anna,Bert")
        P.charFilter = "Bert"
        local list = P.Collect(ctx)
        eq(#list, 2, "Bert und die Zeile ohne Charakter")
        P.charFilter = nil
        local oldContext = P.Context
        P.Context = function() return ctx end
        eq(P.NextChar(), "Anna"); eq(P.NextChar(), "Bert"); eq(P.NextChar(), nil)
        P.Context = oldContext
        P.SetSourceOn("t1", false)
        eq(#P.Collect(ctx), 0)
        eq(P.SourceOn("t1"), false)
        P.SetSourceOn("t1", true)
        eq(GuildPrideDB.plannerOff.t1, nil)
    end)

    plan("Planung: Rechtsklick im Tagesplaner hakt für heute ab, Linksklick führt hin", function()
        local clicked = 0
        ns.AddPlannerSource("t2", function(add) add({ id = "z", text = "Abhaken", click = function() clicked = clicked + 1 end }) end)
        P.Toggle(true)
        local win = P.Window()
        eq(#win.list, 1)
        win.rows[1]:GetScript("OnMouseUp")(win.rows[1], "LeftButton")
        eq(clicked, 1)
        win.rows[1]:GetScript("OnMouseUp")(win.rows[1], "RightButton")
        eq(P.IsDone("z"), true); eq(#win.list, 0)
        if win.char then win.char:GetScript("OnClick")() end
    end)

    test("Planung: Übersichts-Zeilen – ein kaputtes Modul stört die anderen nicht, aus = weg", function()
        local Wg = ns.Widgets
        local old = GuildPrideDB.dashWidgets
        GuildPrideDB.dashWidgets = nil
        Wg.Register({ key = "zzKaputt", order = 1, label = "x", row = function() error("kaputt", 0) end })
        Wg.Register({ key = "zzGut", order = 2, label = "y", row = function() return { text = "gut" } end })
        local function has(k) for _, r in ipairs(Wg.Rows(GetServerTime())) do if r.key == k then return true end end return false end
        local n = #W.swallowed
        eq(has("zzGut"), true); eq(has("zzKaputt"), false)
        eq(#W.swallowed > n, true, "Fehler wird gemeldet, nicht verschluckt")
        Wg.SetEnabled("zzGut", false); eq(has("zzGut"), false)
        for i = #Wg.list, 1, -1 do if Wg.list[i].key:find("^zz") then table.remove(Wg.list, i) end end
        for i = #W.swallowed, n + 1, -1 do W.swallowed[i] = nil end   -- absichtlicher Fehler
        GuildPrideDB.dashWidgets = old
    end)

    test("Planung: Selbsttest prüft die neuen Module (geladen, Einstieg, Lese-Probe) und die Spiel-Funktionen", function()
        local ST = ns.SelfTest
        local check
        for _, c in ipairs(ST.checks) do if c[1] == "planning" then check = c end end
        eq(check ~= nil, true)
        local status, detail = ST.RunOne(check)
        local text = table.concat(detail, "\n")
        for _, name in ipairs({ "Lockouts", "CraftCooldowns", "Loadouts", "EventPlan", "Logistics", "FarmRoute", "Collections", "LootStats" }) do
            eq(text:find(name .. ": ok", 1, true) ~= nil, true, name .. " – " .. text:sub(1, 300))
        end
        eq(status == ST.OK or status == ST.UNSURE, true, "Spiel-Funktionen im Test nur teils nachgebaut")
        local old = ns.FarmRoute
        ns.FarmRoute = nil
        status, detail = ST.RunOne(check)
        eq(status, ST.MISSING); eq(table.concat(detail, "\n"):find("FarmRoute", 1, true) ~= nil, true)
        ns.FarmRoute = old
    end)
end
