-- Tests: Attributsuche im Handwerk (Crafting/GuildPrideCraftStats.lua) und Gold-Tooltip (Comfort/GuildPrideTwinks.lua)
return function(test, eq, W, ns)
    W.Load("GuildPrideCraftStats.lua")
    if not ns.Twinks then W.Load("GuildPrideTwinks.lua") end
    local S, T = ns.CraftStats, ns.Twinks

    test("Attributsuche: deutsche und englische Wörter, nur ganze Wörter", function()
        eq(S.Query("Stärke"), "str")
        eq(S.Query("STÄRKE"), "str")
        eq(S.Query("  strength "), "str")
        eq(S.Query("Ausdauer"), "sta")
        eq(S.Query("Zaubermacht"), "sp")
        eq(S.Query("Stärketrank"), nil, "Teilwort ist kein Attribut")
        eq(S.Query("in"), nil)
        eq(S.Query(""), nil)
    end)

    test("Attributsuche: Rezepte nach Beruf, Unbekanntes ehrlich gezählt", function()
        local oldItem, oldCraft, oldDB = C_Item, ns.Craft, ns.GuildTable("crafts")
        local made = { [1] = 101, [2] = 102, [3] = 103 }   -- Rezept 4: Ergebnis unbekannt
        local statsOf = { [101] = { ITEM_MOD_STRENGTH_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 3 },
                          [102] = { ITEM_MOD_INTELLECT_SHORT = 7 } }   -- 103 nicht im Cache
        C_Item = { GetItemStats = function(link) return statsOf[tonumber(link:match("item:(%d+)"))] end,
                   RequestLoadItemDataByID = function() end }
        ns.Craft = { OutputItem = function(id) return made[id] end }
        S.Reset()
        local crafts = ns.GuildTable("crafts")
        local backup = {}
        for k, v in pairs(crafts) do backup[k] = v; crafts[k] = nil end
        local oldMember = ns.IsGuildMember
        ns.IsGuildMember = function() return true end
        crafts["Anna"] = { profs = { { n = "Schmiedekunst", l = 100, m = 150 }, { n = "Lederverarbeitung", l = 50, m = 150 } },
                           rec = { Schmiedekunst = { 1, 2, 4 }, Lederverarbeitung = { 3 } } }
        crafts["Bert"] = { profs = { { n = "Schmiedekunst", l = 10, m = 75 } }, rec = { Schmiedekunst = { 1 } } }
        local groups, unknown, label = ns.Crafts.StatTree("Stärke")
        eq(#groups, 1, "nur Schmiedekunst hat Stärke")
        eq(groups[1].prof, "Schmiedekunst")
        eq(#groups[1].recipes, 1)
        eq(#groups[1].recipes[1].who, 2, "beide Handwerker")
        eq(unknown, 2, "Rezept 3 (Item nicht geladen) und 4 (Ergebnis unbekannt)")
        eq(label, "Stärke")
        local g2 = ns.Crafts.StatTree("Intelligenz")
        eq(g2[1].recipes[1].id, 2)
        eq(ns.Crafts.StatTree("Schmied"), nil, "normale Suche bleibt unberührt")
        -- Item wird nachgeladen
        statsOf[103] = { ITEM_MOD_STRENGTH_SHORT = 1 }
        local g3, unk3 = ns.Crafts.StatTree("Stärke")
        eq(#g3, 2); eq(unk3, 1, "nur Rezept 4 bleibt unbekannt (Wartezeit)")
        for k in pairs(crafts) do crafts[k] = nil end
        for k, v in pairs(backup) do crafts[k] = v end
        ns.IsGuildMember = oldMember
        C_Item, ns.Craft = oldItem, oldCraft
        S.Reset()
    end)

    test("Attributsuche: geladenes Item ohne Werte ist kein unbekanntes", function()
        local oldItem = C_Item
        C_Item = { GetItemStats = function(link) if link == "item:201" then return {} end end,
                   IsItemDataCachedByID = function(id) return id == 201 or id == 202 end,
                   RequestLoadItemDataByID = function() end }
        S.Reset()
        eq(S.ItemHas(201, "str"), false, "leere Werteliste (Trank)")
        eq(S.ItemHas(202, "str"), false, "geladen, Spiel liefert gar nichts")
        eq(S.ItemHas(203, "str"), nil, "noch nicht geladen")
        C_Item = oldItem
        S.Reset()
    end)

    test("Attributsuche: Verzauberungen zählen über den Rezeptnamen", function()
        local oldCraft, oldSpell = ns.Craft, C_Spell
        local names = { [11] = "Armschiene verzaubern - Stärke", [12] = "Umhang verzaubern – Beweglichkeit",
                        [13] = "Enchant Bracer - Strength", [14] = "Trank der Stärke" }
        C_Spell = { GetSpellName = function(id) return names[id] end }
        ns.Craft = { OutputItem = function() return nil end }
        S.Reset()
        eq(S.RecipeHas(11, "str"), true)
        eq(S.RecipeHas(12, "str"), false)
        eq(S.RecipeHas(12, "agi"), true, "auch mit langem Gedankenstrich")
        eq(S.RecipeHas(13, "str"), true, "englischer Client")
        eq(S.RecipeHas(14, "str"), nil, "keine Verzauberung: bleibt unbekannt")
        ns.Craft, C_Spell = oldCraft, oldSpell
        S.Reset()
    end)

    test("Attributsuche: Essen und Elixiere zählen über ihre „Benutzen:“-Zeile", function()
        local oldItem, oldBuffs = C_Item, ns.Buffs
        local tips = {
            [301] = { "Gewürzter Wolfsbraten", "Benutzen: Stellt 552 Gesundheit über 24 Sek. her. Wenn Ihr mindestens 10 Sek. esst, werdet Ihr satt und erhaltet 15 Min. lang +6 Ausdauer und Willenskraft." },
            [302] = { "Elixier des Riesen", "Benutzen: Erhöht Eure Stärke 1 Std. lang um 8." },
            [303] = { "Stärketrank", "Benutzen: Stellt 500 Gesundheit wieder her." },
            [304] = {},                      -- Tooltip noch nicht da
            [305] = { "Monster Omelet", "Use: Restores 874 health. If you eat for at least 10 seconds you will become well fed and gain 12 Stamina and Spirit." },
        }
        C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 0 end,
                   GetItemStats = function() return {} end,
                   IsItemDataCachedByID = function() return true end,
                   RequestLoadItemDataByID = function() end }
        ns.Buffs = { ItemTooltipLines = function(id) return tips[id] end }
        S.Reset()
        eq(S.ItemHas(301, "sta"), true)
        eq(S.ItemHas(301, "spi"), true)
        eq(S.ItemHas(301, "str"), false)
        eq(S.ItemHas(302, "str"), true)
        eq(S.ItemHas(303, "str"), false, "nur der Name enthält das Wort")
        eq(S.ItemHas(304, "sta"), nil)
        eq(S.ItemHas(305, "sta"), true, "englischer Client")
        C_Item, ns.Buffs = oldItem, oldBuffs
        S.Reset()
    end)

    test("Attributsuche: auch in der Rezeptliste des Berufs (/gp handwerk, Rezepte)", function()
        local CW = ns.CraftWindow
        local old, oldDB, oldName = S.RecipeHas, GuildPrideDB, ns.Craft.RecipeName
        GuildPrideDB = { craftAll = { [999] = { [21] = true, [22] = true } } }
        ns.Craft.RecipeName = function(id) return id == 21 and "Kräuterei" or "Ausdauerbrot" end
        S.RecipeHas = function(id, key) return id == 21 and key == "sta" end
        local out = CW.CodexLines(999, "Ausdauer")
        eq(#out, 1); eq(out[1].recipe, 21, "der Wert zählt, nicht der Name")
        eq(#CW.CodexLines(999, "brot"), 1, "normale Suche bleibt")
        S.RecipeHas, GuildPrideDB, ns.Craft.RecipeName = old, oldDB, oldName
    end)

    test("Attributsuche: farbige „Benutzen:“-Zeile zählt auch", function()
        local oldItem, oldBuffs = C_Item, ns.Buffs
        C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 0 end }
        ns.Buffs = { ItemTooltipLines = function() return { "|cff00ff00Benutzen: Erhöht Ausdauer um 4.|r" } end }
        S.Reset()
        eq(S.ItemHas(401, "sta"), true)
        C_Item, ns.Buffs = oldItem, oldBuffs
        S.Reset()
    end)

    test("Gold-Tooltip: alle Charaktere und die Summe, eigenes Gold live", function()
        local oldDB, oldMe, oldMoney = GuildPrideDB, ns.Me, GetMoney
        GuildPrideDB = { twinkInfo = {
            ["Main-R"] = { class = "WARRIOR", level = 60, money = 10000 },
            ["Twink-R"] = { class = "MAGE", level = 30, money = 250000 },
            ["Alt-R"] = { level = 12, money = 5000 },
        } }
        ns.Me = function() return "Main-R" end
        GetMoney = function() return 30000 end
        local lines = {}
        local tt = { AddLine = function(_, t) lines[#lines + 1] = t end,
                     AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "|" .. tostring(r) end }
        eq(T.AddGoldLines(tt), true)
        local all = table.concat(lines, "\n")
        eq(all:find("Twink", 1, true) ~= nil, true)
        eq(all:find("Alt", 1, true) ~= nil, true)
        eq(all:find("Zusammen", 1, true) ~= nil, true)
        eq(lines[#lines - 1]:find("285000", 1, true) ~= nil or lines[#lines - 1]:find("28", 1, true) ~= nil, true, "Summe 28g 50s")
        -- nur der eigene Charakter: Hinweis statt Liste
        GuildPrideDB.twinkInfo = { ["Main-R"] = { level = 60, money = 1 } }
        lines = {}
        eq(T.AddGoldLines(tt), false)
        GuildPrideDB, ns.Me, GetMoney = oldDB, oldMe, oldMoney
    end)
end
