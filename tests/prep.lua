-- Tests: Raid-Vorbereitung (Raid/GuildPridePrep.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Prep then W.Load("GuildPridePrep.lua") end
    local P = ns.Prep
    local function find(res, key)
        for _, g in ipairs(res.groups) do if g.key == key then return g end end
    end
    local function has(g, part)
        for _, r in ipairs(g and g.rows or {}) do if r.text:find(part, 1, true) then return r end end
    end

    test("Raid-Vorbereitung: nächstes Event, Verbrauchsgüter, Handwerker (online zuerst), Materialbedarf", function()
        eq(type(P), "table", "ns.Prep fehlt")
        local now = GetServerTime()
        local me = ns.Me()
        local events, crafts, roster = ns.GuildTable("events"), ns.GuildTable("crafts"), ns.GuildTable("craftsRoster")
        local oldEv, oldCr, oldRo = {}, {}, {}
        for k, v in pairs(events) do oldEv[k] = v end
        for k, v in pairs(crafts) do oldCr[k] = v end
        for k, v in pairs(roster) do oldRo[k] = v end
        local oldStatus, oldRoster, oldNeeds, oldHave, oldIsMember = ns.Ready.Status, ns.RosterList, ns.Logistics.Needs, ns.Logistics.Have, ns.IsGuildMember
        local ok, err = pcall(function()
            wipe(events); wipe(crafts); wipe(roster)
            -- kein Event: Liste trotzdem da
            local res = P.Build(now)
            eq(res.event, nil)
            -- zwei Events: das mit Zusage gewinnt, auch wenn es später liegt
            events.a = { id = "a", title = "Früh", t = now + 3600, kind = "raid", inst = "ony", signups = {} }
            events.b = { id = "b", title = "Spät", t = now + 2 * 86400, kind = "raid", inst = "mc", signups = { [me] = { s = "yes" } } }
            events.c = { id = "c", title = "Party", t = now + 600, kind = "social", signups = {} }
            res = P.Build(now)
            eq(res.event and res.event.id, "b"); eq(res.signed, true)
            events.b.signups[me].s = "no"
            res = P.Build(now)
            eq(res.event and res.event.id, "a", "ohne Zusage: das nächste Gruppen-Event, Party zählt nicht"); eq(res.signed, false)

            -- Verbrauchsgüter fehlen, Handwerker mit Berufen, einer online
            ns.Ready.Status = function() return { dur = 30, broken = 0, pots = 0, elix = 0, foods = 0 } end
            ns.IsGuildMember = function(n) return n == "Anna" or n == "Bert" or n == "Carl" or n == "Dora" end
            crafts.Anna = { profs = { { n = "Alchemie", l = 150, m = 300 } }, rec = {} }
            crafts.Bert = { profs = { { n = "Alchemy", l = 300, m = 300 } }, rec = {} }
            roster.Carl = { { n = "Kochkunst", l = 200 } }
            roster.Dora = { { n = "Schmiedekunst", l = 300 } }
            ns.RosterList = function() return { { full = "Anna", online = true }, { full = "Bert", online = false } } end
            ns.Logistics.Needs = function() return { [2589] = { n = 20 } } end
            ns.Logistics.Have = function() return 5 end
            res = P.Build(now)
            local cons = find(res, "cons")
            eq(has(cons, "Haltbarkeit 30") ~= nil, true); eq(has(cons, "Haltbarkeit 30").ok, false)
            eq(has(cons, "0 Tränke").ok, false)
            local cr = find(res, "crafters")
            eq(cr ~= nil, true, "Handwerker-Abschnitt fehlt")
            local pots = has(cr, "Tränke und Elixiere")
            eq(pots.text:find("Anna", 1, true) < pots.text:find("Bert", 1, true), true, "online zuerst")
            eq(has(cr, "Buff-Food").text:find("Carl", 1, true) ~= nil, true)
            eq(pots.text:find("Dora", 1, true), nil, "Schmied macht keine Tränke")
            local mats = find(res, "mats")
            eq(has(mats, "5 von 20") ~= nil, true)
            eq(res.open >= 5, true, "offene Punkte: " .. res.open)

            -- alles da: keine Handwerker-Zeilen, nichts offen bei Verbrauchsgütern
            ns.Ready.Status = function() return { dur = 100, broken = 0, pots = 3, elix = 1, foods = 5 } end
            ns.Logistics.Needs = function() return {} end
            res = P.Build(now)
            eq(find(res, "crafters"), nil)
            for _, r in ipairs(find(res, "cons").rows) do eq(r.ok, true, r.text) end
            -- Fehler in einem Modul bricht die Liste nicht
            ns.Ready.Status = function() error("kaputt") end
            res = P.Build(now)
            eq(find(res, "gear") ~= nil, true)
        end)
        ns.Ready.Status, ns.RosterList, ns.Logistics.Needs, ns.Logistics.Have, ns.IsGuildMember = oldStatus, oldRoster, oldNeeds, oldHave, oldIsMember
        wipe(events); wipe(crafts); wipe(roster)
        for k, v in pairs(oldEv) do events[k] = v end
        for k, v in pairs(oldCr) do crafts[k] = v end
        for k, v in pairs(oldRo) do roster[k] = v end
        if not ok then error(err, 0) end
    end)
end
