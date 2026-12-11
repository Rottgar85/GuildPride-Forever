-- Tests: Karten der Übersicht (UI/GuildPrideOverview.lua) – Events, Bewerbungen, Hinweise
return function(test, eq, W, ns)
    W.Load("GuildPrideOverview.lua")
    local O, L = ns.Overview, ns.L

    -- Gildendaten für die Dauer eines Tests leeren und danach zurücklegen
    local function with(key, fn)
        local t, keep = ns.GuildTable(key), {}
        for id, v in pairs(t) do keep[id] = v end
        wipe(t)
        local ok, err = pcall(fn, t)
        wipe(t)
        for id, v in pairs(keep) do t[id] = v end
        if not ok then error(err, 0) end
    end

    test("Übersicht: die nächsten Events mit eigener Antwort, Kaputtes und Vergangenes nicht", function()
        with("events", function(ev)
            local now, me = GetServerTime(), ns.Me()
            ev.a = { t = now + 300, title = "Spaet", signups = { [me] = { s = "no" } } }
            ev.b = { t = now + 100, title = "Frueh", signups = { [me] = { s = "yes" }, X = { s = "yes" }, Y = { s = "maybe" }, Z = "kaputt" } }
            ev.c = { t = now + 200, title = "Offen" }
            ev.d = { t = now - 5, title = "Vorbei" }
            ev.e = { t = now + 50, title = "Weg", deleted = true }
            ev.f = { t = now + 60, title = 7 }
            ev.g = "kaputt"
            local rows, total = O.EventRows(now, 2)
            eq(#rows, 2); eq(total, 3)
            eq(rows[1].title, "Frueh"); eq(rows[1].yes, 2); eq(rows[1].state, "good")
            eq(rows[2].title, "Offen"); eq(rows[2].yes, 0); eq(rows[2].text, L["noch offen"])
            eq(O.EventRows(now, 9)[3].state, "bad")
        end)
    end)

    test("Übersicht: nur neue Bewerbungen, neueste zuerst", function()
        with("apps", function(apps)
            apps.a = { name = "Alt", t = 10, status = "new" }
            apps.b = { name = "Neu", t = 20, status = "new" }
            apps.c = { name = "Erledigt", t = 30, status = "accepted" }
            apps.d = "kaputt"
            apps.e = { t = 5, status = "new" }
            local rows, total = O.AppRows(1)
            eq(#rows, 1); eq(total, 2); eq(rows[1].name, "Neu")
        end)
    end)

    test("Übersicht: Hinweise aus dem Menü, ohne Bewerbungen und Ausgeblendetes", function()
        local items = { { key = "messenger", badge = "(2)" }, { key = "30" }, { key = "apps", badge = "(1)" }, { key = "80", badge = "(1)" }, { key = "50", badge = "(Neu)" } }
        local rows = O.NoticeRows(items, function(it) return it.key == "50" end)
        eq(#rows, 1); eq(rows[1].key, "messenger")
    end)
end
