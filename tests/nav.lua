-- Tests: Navigation (UI/GuildPrideNav.lua) – Gruppen, Reihenfolge, Auf- und Zuklappen
return function(test, eq, W, ns)
    W.Load("GuildPrideNav.lua")
    local Nav = ns.Nav

    local function Keys(list)
        local out = {}
        for _, it in ipairs(list) do out[#out + 1] = it.key end
        return table.concat(out, ",")
    end
    local function Items(keys)
        local out = {}
        for k in keys:gmatch("[^,]+") do out[#out + 1] = { key = k, defaultOrder = tonumber(k) } end
        return out
    end
    local function None() return nil end

    test("Navigation: jeder bisherige Reiter hat genau einen Platz", function()
        local seen = {}
        for _, g in ipairs(Nav.GROUPS) do
            for _, k in ipairs(g.items) do
                eq(seen[k], nil, "doppelt: " .. k)
                seen[k] = true
            end
        end
        for _, k in ipairs({ "10", "20", "22", "24", "30", "40", "45", "46", "50", "54", "55", "56", "57", "58", "60", "65", "70", "80", "84", "85" }) do
            eq(seen[k], true, "Reiter " .. k)
        end
        for _, e in ipairs(Nav.EXTRA) do eq(seen[e.key], true, "Aufruf " .. e.key) end
    end)

    test("Navigation: ohne eigene Einstellung gilt die Reihenfolge der Gruppen", function()
        eq(Keys(Nav.Arrange(Items("55,30,10,70,60"), None)), "10,70,60,30,55")
    end)

    test("Navigation: alte Reihenfolge gilt innerhalb der Gruppe, Neues behält seinen Platz", function()
        -- früher über alle Reiter nummeriert: Gildeninfo vor Übersicht, Meilensteine ohne eigene Nummer
        local order = { ["70"] = 10, ["30"] = 20, ["10"] = 30 }
        eq(Keys(Nav.Arrange(Items("10,70,60,30"), function(it) return order[it.key] end)), "70,10,60,30")
        eq(Keys(Nav.Arrange(Items("10,70"), function() return "quatsch" end)), "10,70", "kaputte Daten")
    end)

    test("Navigation: unbekannte Seiten gehen nicht verloren", function()
        eq(Keys(Nav.Arrange(Items("77,10,72"), None)), "10,72,77")
    end)

    test("Navigation: Favoriten stehen oben und nirgends doppelt", function()
        local old = GuildPrideDB.uiFavorites
        GuildPrideDB.uiFavorites = nil
        Nav.SetFavorite("55", true); Nav.SetFavorite("30", true)
        local list = Nav.Arrange(Items("55,30,10,70"), None)
        eq(Keys(list), "30,55,10,70"); eq(list[1].group, "fav"); eq(list[3].group, "gilde")
        Nav.SetFavorite("30", false)
        eq(Keys(Nav.Arrange(Items("55,30,10,70"), None)), "55,10,70,30")
        GuildPrideDB.uiFavorites = "kaputt"
        eq(Keys(Nav.Arrange(Items("55,10"), None)), "10,55")
        GuildPrideDB.uiFavorites = old
    end)

    test("Navigation: Gruppen merken sich, ob sie offen sind", function()
        local old = GuildPrideDB.uiNav
        GuildPrideDB.uiNav = nil
        eq(Nav.IsOpen("gilde"), true); eq(Nav.IsOpen("werk"), false); eq(Nav.IsOpen("gibtsnicht"), false)
        Nav.SetOpen("gilde", false); Nav.SetOpen("werk", true); Nav.SetOpen("gibtsnicht", true)
        eq(Nav.IsOpen("gilde"), false); eq(Nav.IsOpen("werk"), true); eq(GuildPrideDB.uiNav.gibtsnicht, nil)
        GuildPrideDB.uiNav = "kaputt"
        eq(Nav.IsOpen("gilde"), true)
        Nav.SetOpen("gilde", false); eq(Nav.IsOpen("gilde"), false)
        GuildPrideDB.uiNav = old
    end)
end
