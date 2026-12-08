-- Tests für die Skill-Stufen der Rezepte (Crafting/GuildPrideCraftSkill.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideCraftSkillData.lua")
    W.Load("GuildPrideCraftSkill.lua")
    local K = ns.RecipeSkill

    test("Skill-Stufen: Daten für alle Herstellungsberufe vorhanden und plausibel", function()
        local n, bad = 0, {}
        for id, s in pairs(ns.RecipeSkillData.spells) do
            n = n + 1
            if type(id) ~= "number" or type(s) ~= "table" or #s ~= 5 or s[1] < 1 or s[1] > 400 then bad[#bad + 1] = tostring(id) end
        end
        eq(n > 2000, true, "über 2000 Rezepte")
        eq(#bad, 0, "kaputte Einträge: " .. table.concat(bad, ","))
        local items = 0
        for _, v in pairs(ns.RecipeSkillData.items) do if type(v) == "number" then items = items + 1 end end
        eq(items > 1500, true, "über 1500 Rezept-Gegenstände")
    end)

    test("Skill-Stufen: Zahlen und Text eines Rezepts", function()
        -- Sulfuronhammer (Schmiedekunst): 300, orange 300, gelb 325, grün 337, grau 350
        eq(K.Learn(21161), 300)
        eq(K.Colors(21161), "|cffff8040300|r |cffffff00325|r |cff40c040337|r |cff808080350|r")
        eq(K.Line(21161), "Fertigkeit 300:  |cffff8040300|r |cffffff00325|r |cff40c040337|r |cff808080350|r")
        -- ohne Orange (0): nur die Farben, die es gibt
        eq(K.Colors(16991), "|cffffff00300|r |cff40c040305|r |cff808080315|r")
        eq(K.Learn(999999999), nil)
        eq(K.Line(nil), nil)
        eq(K.Tag(21161), " |cff888888(300)|r")
        eq(K.Tag(nil, 2881), " |cff888888(55)|r")   -- Pläne: Runenverzierte Kupferbrustplatte (Forever: 55)
        eq(K.Tag(nil, 1), "")
    end)

    test("Skill-Stufen: Tooltip eines Rezept-Zaubers bekommt die Zeile genau einmal", function()
        local lines = {}
        local tip = { AddLine = function(_, t) lines[#lines + 1] = t end, Show = function() end }
        K.AddToTooltip(tip, 21161)
        K.AddToTooltip(tip, 21161)
        eq(#lines, 1)
        eq(lines[1]:find("Fertigkeit 300", 1, true) ~= nil, true)
        K.AddToTooltip(tip, 12345678)   -- unbekannt: nichts
        eq(#lines, 1)
        local old = GuildPrideDB
        GuildPrideDB = { craftTips = false }
        tip.gpSkillID = nil
        K.AddToTooltip(tip, 21161)       -- Schalter aus: nichts
        eq(#lines, 1)
        GuildPrideDB = old
    end)
end
