-- Tests: Gilden-Dashboard auf der Übersicht (UI/GuildPrideDashboard.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Weekly then W.Load("GuildPrideWeekly.lua") end
    W.Load("GuildPrideDashboard.lua")
    local D, L = ns.Dashboard, ns.L
    local DAY = 86400

    local function Text()
        local t = { text = "" }
        function t:SetText(s) self.text = s end
        function t:SetWidth() end
        return t
    end
    local function Page()
        local page = { tiles = {} }
        for i = 1, 3 do
            local f = CreateFrame("Frame")
            f.value, f.label = Text(), Text()
            function f:EnableMouse(on) self.mouse = on end
            page.tiles[i] = f
        end
        return page
    end
    -- Gildendaten für die Dauer eines Tests leeren und danach zurücklegen
    local function with(fn)
        local saved = {}
        for _, k in ipairs({ "events", "goals", "goalDefault", "weekly" }) do
            local t, keep = ns.GuildTable(k), {}
            for id, v in pairs(t) do keep[id] = v end
            wipe(t); saved[k] = keep
        end
        local oldDash, oldWeekly = GuildPrideDB.guildDashboard, GuildPrideDB.weeklyGoals
        local ok, err = pcall(fn)
        for k, keep in pairs(saved) do
            local t = ns.GuildTable(k)
            wipe(t)
            for id, v in pairs(keep) do t[id] = v end
        end
        GuildPrideDB.guildDashboard, GuildPrideDB.weeklyGoals = oldDash, oldWeekly
        if not ok then error(err, 0) end
    end

    test("Dashboard: Events der nächsten 7 Tage, offen = ohne deine Antwort, gelöschte und alte zählen nicht", function()
        with(function()
            local now, ev, me = GetServerTime(), ns.GuildTable("events"), ns.Me()
            ev.a = { t = now + DAY, title = "Raid Molten Core", signups = { [me] = { s = 1 } } }
            ev.b = { t = now + 2 * DAY, title = "Dungeonabend" }
            ev.c = { t = now + 3 * DAY, title = "Gelöscht", deleted = true }
            ev.d = { t = now - DAY, title = "Vorbei" }
            ev.e = { t = now + 10 * DAY, title = "Später" }
            ev.f = { t = now + 4 * DAY, title = 5 }   -- kaputter Eintrag
            ev.g = "kaputt"
            local e = D.Events(now)
            eq(e.count, 2, "zwei in den nächsten 7 Tagen"); eq(e.open, 1, "eins ohne Antwort")
            eq(e.key, "30")
            eq(e.label:find(L["NÄCHSTES EVENT: "] .. "RAID MOLTEN COR", 1, true) ~= nil, true, e.label)
            eq(e.label:find((L["%d OFFEN"]):format(1), 1, true) ~= nil, true)
            eq(#e.tip, 1 + 2 + 1, "Überschrift, zwei Events, Klick")
            wipe(ev)
            e = D.Events(now)
            eq(e.value, "–"); eq(e.label, L["NÄCHSTES EVENT"]); eq(e.open, 0)
        end)
    end)

    test("Dashboard: Wochenziel aus den Gildenzielen (sonst Vorgabe), aus mit den Wochenzielen", function()
        with(function()
            GuildPrideDB.weeklyGoals = true
            local w = D.Weekly()
            eq(w ~= nil, true, "Vorgabe der Wochenziele")
            eq(w.value, "0 / 10"); eq(w.key, "65"); eq(w.pct, 0)
            eq(w.label:find(L["WOCHENZIEL: "], 1, true) == 1, true)
            ns.GuildTable("goals").x = { id = "x", ver = GetServerTime(), kind = "wbosses", target = 4, title = "Bossjagd", progress = 0 }
            w = D.Weekly()
            eq(w.value, "0 / 4"); eq(w.label:find("BOSSJAGD", 1, true) ~= nil, true)
            GuildPrideDB.weeklyGoals = false
            eq(D.Weekly(), nil)
        end)
    end)

    test("Dashboard: Kacheln klickbar zur passenden Seite, abschaltbar (dann wie früher)", function()
        with(function()
            GuildPrideDB.weeklyGoals, GuildPrideDB.guildDashboard = true, nil
            eq(D.Wanted(), true, "ab Werk an")
            local opened = {}
            local oldOpen, oldParts, oldMembers = ns.OpenTab, ns.UIParts, ns.MembersPage
            ns.OpenTab = function(p) opened[#opened + 1] = p end
            ns.UIParts = { tabs = { { key = "30" }, { key = "65" } } }
            ns.MembersPage = { tabId = 9 }
            local ok, err = pcall(function()
                local page = Page()
                D.Apply(page)
                local t = page.tiles
                eq(t[1].value.text, ("%d / %d"):format(select(2, GetNumGuildMembers()), (GetNumGuildMembers())))
                eq(t[1].mouse, true); eq(t[3].value.text, "0 / 10")
                t[1].scripts.OnMouseUp(t[1], "LeftButton"); eq(opened[1], ns.MembersPage)
                t[2].scripts.OnMouseUp(t[2], "LeftButton"); eq(opened[2].tabId, 1, "Events")
                t[3].scripts.OnMouseUp(t[3], "LeftButton"); eq(opened[3].tabId, 2, "Ziele")
                t[3].scripts.OnMouseUp(t[3], "RightButton"); eq(#opened, 3, "nur Linksklick")
                t[2].scripts.OnEnter(t[2]); t[2].scripts.OnLeave(t[2])
                eq(D.Open("gibtsnicht"), false)
                -- Wochenziele aus: dritte Kachel wie früher, nicht klickbar
                GuildPrideDB.weeklyGoals = false
                D.Apply(page)
                eq(t[3].label.text, L["MEILENSTEINE DIESE WOCHE"]); eq(t[3].mouse, false); eq(t[1].mouse, true)
                -- Dashboard aus: nichts klickbar
                GuildPrideDB.weeklyGoals, GuildPrideDB.guildDashboard = true, false
                D.Apply(page)
                for i = 1, 3 do eq(t[i].mouse, false, "Kachel " .. i) end
                eq(t[3].label.text, L["MEILENSTEINE DIESE WOCHE"])
                local fresh = Page()
                D.Apply(fresh)
                eq(rawget(fresh.tiles[1], "mouse"), nil, "aus: Kacheln gar nicht erst angefasst")
                eq(D.Info(fresh.tiles[1]), nil); eq(D.Info(t[1]), nil)
                D.Apply(nil); D.Apply({})
            end)
            ns.OpenTab, ns.UIParts, ns.MembersPage = oldOpen, oldParts, oldMembers
            if not ok then error(err, 0) end
        end)
    end)

    test("Dashboard: Kürzen ohne UTF-8 zu zerschneiden", function()
        eq(D.Short("Dörrfleisch", 3), "Dör…"); eq(D.Short("abc", 3), "abc"); eq(D.Short(nil, 3), "")
    end)
end
