-- Tests: Palette (UI/GuildPrideTheme.lua) und Baukasten (UI/GuildPrideKit.lua)
return function(test, eq, W, ns)
    W.Load("GuildPrideTheme.lua")
    W.Load("GuildPrideKit.lua")

    local function Lum(c)
        local out = {}
        for i = 1, 3 do
            local v = c[i]
            out[i] = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        end
        return 0.2126 * out[1] + 0.7152 * out[2] + 0.0722 * out[3]
    end
    local function Contrast(a, b)
        local x, y = Lum(a), Lum(b)
        if x < y then x, y = y, x end
        return (x + 0.05) / (y + 0.05)
    end

    test("Palette: die vereinbarten Farben", function()
        for name, hex in pairs({ obsidian = "17191d", steel = "24272d", card = "30343b", gold = "c6a15b", goldLight = "e2c98d",
            parchment = "d7c8a5", good = "527b61", bad = "a84d4d", muted = "92969d" }) do
            eq(ns.Hex[name], "|cff" .. hex, name)
            eq(ns.Theme()[name], ns.Palette[name], "Rolle " .. name)
        end
    end)

    test("Palette: Schrift ist auf jedem Grund lesbar (Kontrast ab 4,5)", function()
        for _, text in ipairs({ "gold", "goldLight", "parchment", "goodText", "badText", "mutedCard" }) do
            for _, bg in ipairs({ "obsidian", "steel", "card" }) do
                eq(Contrast(ns.Palette[text], ns.Palette[bg]) >= 4.5, true, text .. " auf " .. bg)
            end
        end
        for _, bg in ipairs({ "obsidian", "steel" }) do
            eq(Contrast(ns.Palette.muted, ns.Palette[bg]) >= 4.5, true, "muted auf " .. bg)
        end
    end)

    test("Baukasten: Fensterposition merken, Unsinn in den Daten übergehen", function()
        local old = GuildPrideDB.uiWindows
        GuildPrideDB.uiWindows = nil
        eq(ns.Kit.SavedPosition("X"), nil)
        local win = { GetPoint = function() return "TOP", nil, "CENTER", 12, -34 end }
        ns.Kit.SavePosition(win, "X")
        local s = ns.Kit.SavedPosition("X")
        eq(s.p, "TOP"); eq(s.r, "CENTER"); eq(s.x, 12); eq(s.y, -34)
        GuildPrideDB.uiWindows = { X = { p = "QUATSCH", r = "CENTER", x = 1, y = 1 }, Y = "kaputt" }
        eq(ns.Kit.SavedPosition("X"), nil); eq(ns.Kit.SavedPosition("Y"), nil)
        GuildPrideDB.uiWindows = old
    end)

    test("Baukasten: gemerkte Position wird angewendet und nach dem Ziehen gespeichert", function()
        local old = GuildPrideDB.uiWindows
        GuildPrideDB.uiWindows = { X = { p = "LEFT", r = "LEFT", x = 5, y = 6 } }
        local set, drag
        local win = { SetScript = function(_, k, fn) if k == "OnDragStop" then drag = fn end end, ClearAllPoints = function() end,
            SetPoint = function(_, p, _, r, x, y) set = p .. r .. x .. "/" .. y end, StopMovingOrSizing = function() end,
            GetPoint = function() return "CENTER", nil, "CENTER", 1, 2 end }
        ns.Kit.KeepPosition(win, "X")
        eq(set, "LEFTLEFT5/6")
        drag(win)
        eq(GuildPrideDB.uiWindows.X.x, 1)
        GuildPrideDB.uiWindows = old
    end)
end
