-- Tests: Berufs-Abklingzeiten (Crafting/GuildPrideCraftCooldowns.lua, zentrale Liste in GuildPrideCraftMini.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.CraftMini then W.Load("GuildPrideCraftMini.lua") end
    W.Load("GuildPrideCraftCooldowns.lua")
    local CD, Mini, Craft, P = ns.CraftCooldowns, ns.CraftMini, ns.Craft, ns.Planner

    local function cdtest(name, fn)
        test(name, function()
            local chars = GuildPrideDB.craftChars
            local saved = {}
            for k, v in pairs(chars) do saved[k] = v end
            wipe(chars)
            chars[Craft.Me()] = {}
            chars.Twink = {}
            local ok, err = pcall(fn, chars)
            wipe(chars)
            for k, v in pairs(saved) do chars[k] = v end
            if CD.Window() then CD.Window():Hide() end
            CD.State.line, CD.State.char = nil, nil
            if not ok then error(err, 0) end
        end)
    end

    cdtest("Berufs-Abklingzeiten: Eingabe prüfen – bekannte Arten, eigene Arten, Grenzen", function()
        local key, name, sec = CD.Parse("Transmutieren; 20")
        eq(key, "transmute"); eq(name, nil); eq(sec, 72000)
        key = CD.Parse("mooncloth;1,5")
        eq(key, "mooncloth")
        eq(select(3, CD.Parse("mooncloth;1,5")), 5400)
        key, name = CD.Parse("Eigenes Rezept; 3")
        eq(key, "c:eigenes rezept"); eq(name, "Eigenes Rezept")
        eq(CD.Parse(""), nil); eq(CD.Parse("Transmutieren"), nil); eq(CD.Parse("Transmutieren; 999"), nil)
        eq(CD.Parse(nil), nil)
    end)

    cdtest("Berufs-Abklingzeiten: Berechnung – automatisch vor manuell, bereit, nächste, Filter", function(chars)
        local now = math.floor(GetServerTime())
        chars.Twink.cd = { mooncloth = now + 3600 }
        eq(CD.AddManual("Twink", "Mondstoff; 10", now), true)
        eq(CD.AddManual("Twink", "Transmutieren; 0", now), true)
        eq(CD.AddManual(Craft.Me(), "Salzstreuer; 2", now), true)
        local list = CD.List()
        eq(#list, 3, "manueller Mondstoff verdeckt nicht den gelesenen")
        local moon
        for _, c in ipairs(list) do if c.key == "mooncloth" then moon = c end end
        eq(moon.src, "auto"); eq(moon.readyAt, now + 3600)
        eq(list[1].key, "transmute"); eq(list[1].ready, true); eq(list[1].src, "manual"); eq(list[1].line, 171)
        local ready, nxt = CD.Summary(now)
        eq(ready, 1); eq(nxt.key, "mooncloth")
        eq(#CD.List({ line = 165 }), 1); eq(#CD.List({ char = "Twink" }), 2); eq(#CD.List({ char = "Twink", line = 165 }), 0)
        local lines, chs = CD.Choices()
        eq(#lines, 3); eq(#chs, 2)
        local text = CD.Lines(CD.List(), now)
        eq(text[1]:find("bereit", 1, true) ~= nil, true)
        -- vorhandene Nutzer der zentralen Liste sehen manuelle Einträge mit
        eq(#Mini.CooldownList(), 3)
    end)

    cdtest("Berufs-Abklingzeiten: manuelle Einträge ersetzen statt doppeln, Grenze, löschen", function(chars)
        local now = math.floor(GetServerTime())
        CD.AddManual("Twink", "Transmutieren; 5", now)
        CD.AddManual("Twink", "Transmutieren; 6", now)
        local n = 0
        for _ in pairs(chars.Twink.cdm) do n = n + 1 end
        eq(n, 1); eq(chars.Twink.cdm.transmute.at, now + 6 * 3600)
        for i = 1, CD.MAX_MANUAL + 2 do CD.AddManual("Twink", "Eigen" .. i .. "; 1", now) end
        n = 0
        for _ in pairs(chars.Twink.cdm) do n = n + 1 end
        eq(n, CD.MAX_MANUAL)
        eq(CD.RemoveManual("Twink", "transmute"), true)
        eq(CD.RemoveManual("Twink", "transmute"), false)
        eq(CD.AddManual("Neu", "Mondstoff; 1", now), true, "unbekannter Twink wird angelegt")
    end)

    cdtest("Berufs-Abklingzeiten: kaputte Daten stören nicht, Lesen behält manuelle Einträge", function(chars)
        local now = math.floor(GetServerTime())
        chars.Twink.cdm = { transmute = "kaputt", mooncloth = { at = "x" }, salt = { at = now + 10 } }
        chars.Kaputt = "x"
        local list = CD.List()
        eq(#list, 1); eq(list[1].key, "salt")
        chars.Kaputt = nil
        local e = Craft.MyEntry()
        e.cdm = { salt = { at = now + 99 } }
        local oldKnown, oldSpellKnown, oldCount = IsPlayerSpell, IsSpellKnown, Craft.Count
        IsPlayerSpell, IsSpellKnown, Craft.Count = function() return false end, function() return false end, function() return 0 end
        Mini.ReadCooldowns()
        IsPlayerSpell, IsSpellKnown, Craft.Count = oldKnown, oldSpellKnown, oldCount
        eq(e.cdm.salt.at, now + 99, "automatisches Lesen löscht Manuelles nicht")
    end)

    cdtest("Berufs-Abklingzeiten: Hinweis bei bereit, Tagesplaner und Widget", function(chars)
        local now = math.floor(GetServerTime())
        CD.AddManual("Twink", "Mondstoff; 0", now)
        local rows = ns.Widgets.Rows(now)
        local found
        for _, r in ipairs(rows) do if r.key == "craftcd" then found = r end end
        eq(found.text, "Berufs-Abklingzeiten: 1 bereit")
        local list = P.Collect({ now = now, me = { level = 60 } })
        local n = 0
        for _, e in ipairs(list) do if e.id == "craftcd:Twink:mooncloth" then n = n + 1; eq(e.char, "Twink") end end
        eq(n, 1)
        P.charFilter = Craft.Me()
        n = 0
        for _, e in ipairs(P.Collect({ now = now, me = { level = 60 } })) do if e.id == "craftcd:Twink:mooncloth" then n = n + 1 end end
        P.charFilter = nil
        eq(n, 0, "nur dieser Charakter")
        chars.Twink.cdm = nil
        eq(ns.Widgets.Rows(now)[1] == nil or ns.Widgets.Rows(now)[1].key ~= "craftcd", true, "ohne Abklingzeiten kein Widget")
    end)

    cdtest("Berufs-Abklingzeiten: Fenster mit Filtern", function(chars)
        local now = math.floor(GetServerTime())
        chars.Twink.cd = { mooncloth = now + 60 }
        CD.Open(true)
        eq(CD.Window():IsShown(), true)
        CD.Refresh()
        CD.Open(false)
        eq(CD.Window():IsShown(), false)
    end)
end
