-- Tests: Terminvorschläge (Events/GuildPrideEventPlan.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideEventPlan.lua")
    local EP = ns.EventPlan
    local WEEK = 7 * 86400

    -- Zeitpunkt in der Vergangenheit an Wochentag/Stunde (wday 1 = Sonntag), weeks Wochen zurück
    local function at(wday, hour, weeks)
        local now = math.floor(GetServerTime())
        return EP.NextAt(wday, hour, now) - (weeks + 1) * WEEK
    end
    local function rec(t, present, yes) return { t = t, present = present, yes = yes or present } end

    test("Terminvorschläge: Termin je Wochentag und Stunde, nächster Zeitpunkt liegt in der Zukunft", function()
        local now = math.floor(GetServerTime())
        local t = EP.NextAt(4, 20, now)
        eq(t > now, true); eq(t - now <= WEEK, true)
        local d = date("*t", t)
        eq(d.wday, 4); eq(d.hour, 20); eq(d.min, 0)
        local key, wday, hour = EP.Slot(t)
        eq(key, 420); eq(wday, 4); eq(hour, 20)
    end)

    test("Terminvorschläge: Prognose aus Anwesenheit – geglättet, verlässliche Termine vorn, kaputte Daten ignoriert", function()
        local now = math.floor(GetServerTime())
        local records = {
            rec(at(4, 20, 1), { "Anna", "Bert", "Carl", "Dora" }), rec(at(4, 20, 2), { "Anna", "Bert", "Carl" }),
            rec(at(4, 20, 3), { "Anna", "Bert", "Carl", "Dora" }),
            rec(at(7, 15, 1), { "Anna" }), rec(at(7, 15, 2), { "Anna", "Bert" }),
            "kaputt", { t = "x", present = {} }, { t = now + 3600, present = { "Zukunft" } },
        }
        local data = EP.Collect(records, now)
        eq(data.events, 5, "kaputte und zukünftige Einträge fehlen")
        eq(data.players.Zukunft, nil)
        eq(data.slots[420].n, 3); eq(data.slots[715].n, 2)
        -- Anna: immer da → 1
        eq(EP.Chance(data.players.Anna, 420), 1)
        -- Dora: 2 von 3 am Mittwoch, nie am Samstag; Gesamtquote 2/5
        local dora = EP.Chance(data.players.Dora, 715)
        eq(dora > 0 and dora < 0.4, true, "Samstag: geglättet zur Gesamtquote hin, nicht 0")
        local rows = EP.Rank(data, {})
        eq(rows[1].key, 420); eq(rows[1].conf, "mid"); eq(rows[2].conf, "low")
        eq(rows[1].expect > rows[2].expect, true)
        eq(rows[1].avgPast, 11 / 3)
        eq(#EP.Rank(EP.Collect({}, now), {}), 0, "ohne Daten keine Vorschläge")
    end)

    test("Terminvorschläge: Tanks und Heiler – Termine mit zu wenig Rollen rutschen nach hinten", function()
        local now = math.floor(GetServerTime())
        local records = {}
        for w = 1, 4 do
            records[#records + 1] = rec(at(2, 20, w), { "Tank", "Heil", "Dd1" })
            records[#records + 1] = rec(at(6, 21, w), { "Dd1", "Dd2", "Dd3", "Dd4", "Dd5" })
        end
        local data = EP.Collect(records, now)
        local roles = { Tank = "TD", Heil = "HD" }
        local rows = EP.Rank(data, { roles = function(n) return roles[n] or "D" end, need = { TANK = 1, HEALER = 1 } })
        eq(rows[1].key, 220, "weniger Spieler, aber Tank und Heiler")
        eq(rows[1].short.tank, false); eq(rows[2].short.tank, true); eq(rows[2].short.heal, true)
        eq(rows[1].tanks > 0.8 and rows[1].tanks < 0.9, true, "4 von 4 am Termin, geglättet")
        rows = EP.Rank(data, { roles = function(n) return roles[n] or "D" end })
        eq(rows[1].key, 621, "ohne Rollenbedarf: mehr Spieler zuerst")
    end)

    test("Terminvorschläge: Überschneidungen mit Events und Abmeldungen", function()
        local now = math.floor(GetServerTime())
        local t = EP.NextAt(5, 20, now)
        local events = { a = { t = t + 3600, title = "Nah" }, b = { t = t + 5 * 3600, title = "Weit" }, c = { t = t, deleted = true }, d = "x" }
        local day = tonumber(date("%Y%m%d", t))
        local away = { { who = "Anna", from = day, to = day }, { who = "Anna", from = day - 1, to = day + 1 }, { who = "Bert", from = day + 1, to = day + 2 } }
        local c = EP.Conflicts(t, events, away)
        eq(#c.events, 1); eq(c.events[1].title, "Nah"); eq(c.away, 1, "Anna nur einmal, Bert an einem anderen Tag")
    end)

    test("Terminvorschläge: nur Offiziere, nur Anzeige – Events bleiben unverändert, Klick füllt nur das Fenster vor", function()
        local events = ns.GuildTable("events")
        local before = 0
        for _ in pairs(events) do before = before + 1 end
        local att = ns.GuildTable("attendance")
        local keep = {}
        for k, v in pairs(att) do keep[k] = v end
        wipe(att)
        for w = 1, 3 do att["x" .. w] = rec(at(4, 20, w), { "Anna", "Bert" }) end
        local oldMotd, oldPrint, oldShow = W.canMotd, ns.Print, ns.ShowCreateDialog
        local said, shown = {}, nil
        ns.Print = function(m) said[#said + 1] = m end
        ns.ShowCreateDialog = function(p) shown = p end
        W.canMotd = false
        EP.Open(true)
        eq(said[#said], "Terminvorschläge sehen nur Offiziere.")
        eq(EP.Best(), nil)
        W.canMotd = true
        EP.Open(true)
        eq(EP.Window():IsShown(), true)
        local r = EP.Best()
        eq(r ~= nil, true); eq(r.key, 420)
        EP.CreateAt(r.at)
        eq(shown.t, r.at)
        EP.State.size = 40; EP.Refresh(); EP.State.size = nil
        local rows
        for _, x in ipairs(ns.Widgets.Rows()) do if x.key == "eventplan" then rows = x end end
        eq(rows ~= nil, true); eq(rows.text:find("Mittwoch 20:00", 1, true) ~= nil, true)
        GuildPrideDB.eventPlan = false
        EP.Open(true)
        eq(said[#said], "Terminvorschläge sind aus (Einstellungen › Planung).")
        GuildPrideDB.eventPlan = true
        local after = 0
        for _ in pairs(events) do after = after + 1 end
        eq(after, before, "keine Events angelegt oder verändert")
        EP.Window():Hide()
        W.canMotd, ns.Print, ns.ShowCreateDialog = oldMotd, oldPrint, oldShow
        wipe(att)
        for k, v in pairs(keep) do att[k] = v end
    end)
end
