-- Tests: Materialziele (Einzahlungen von Hand, Guild/GuildPrideWeekly.lua und Guild/GuildPrideGoals.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    local Wk, G, L = ns.Weekly, ns.Goals, ns.L

    local function matstest(name, fn)
        test(name, function()
            local old = { GuildPrideDB.weeklyMine, GuildPrideDB.matGoals, GuildPrideDB.weeklyGoals }
            GuildPrideDB.weeklyMine = nil
            ns.GuildTable("weekly")[ns.Me()] = nil   -- eigener Stand aus früheren Tests
            GuildPrideDB.matGoals = nil
            GuildPrideDB.weeklyGoals = nil
            local ok, err = pcall(fn)
            GuildPrideDB.weeklyMine, GuildPrideDB.matGoals, GuildPrideDB.weeklyGoals = old[1], old[2], old[3]
            if not ok then error(err, 0) end
        end)
    end

    matstest("Materialien: Einzahlung wird gezählt, ungültige Zahlen nicht", function()
        eq(Wk.Donate(0), false)
        eq(Wk.Donate("viel"), false)
        eq(Wk.Donate(nil), false)
        eq(Wk.Donate(40), true)
        eq(Wk.Donate(2), true)
        local me
        for _, e in ipairs(Wk.Entries()) do if e.name == ns.Me() then me = e end end
        eq(me ~= nil, true)
        eq(me.m, 42)
    end)

    matstest("Materialien: ohne eingeschaltete Wochenziele wird nichts gemeldet", function()
        GuildPrideDB.weeklyGoals = false
        eq(Wk.Donate(5), false)
    end)

    matstest("Materialien: Teilen ist standardmäßig aus und nur mit eigenem Schalter an", function()
        eq(Wk.Shares(), false)
        GuildPrideDB.matGoals = true
        eq(Wk.Shares(), true)
        GuildPrideDB.matGoals = false
        eq(Wk.Shares(), false)
    end)

    matstest("Materialien: Ziel nennt die Art und die Zahl", function()
        eq(G.Describe({ kind = "mats", target = 100 }), L["Wochenziel: %d Materialien in die Gildenbank"]:format(100))
        eq(G.IsWeekly({ kind = "mats" }), true)
    end)

    matstest("Materialien: alte Nachrichten ohne Feld zählen als 0 und bleiben gültig", function()
        eq(Wk.Store(ns.Me(), math.floor(W.server) + 1000000, 1, 1), true)
        local me
        for _, e in ipairs(Wk.Entries()) do if e.name == ns.Me() then me = e end end
        eq(me.m, 0)
    end)
end
