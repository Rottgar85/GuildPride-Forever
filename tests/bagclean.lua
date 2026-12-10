-- Tests: Taschen aufräumen (Comfort/GuildPrideBagClean.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    W.Load("GuildPrideBagClean.lua")
    local myEvents = W.frames[#W.frames]   -- der Ereignis-Rahmen der Datei
    local BC, L = ns.BagClean, ns.L
    local function ids(list) local t = {}; for i, it in ipairs(list) do t[i] = it.id end; return table.concat(t, ",") end

    test("Aufräumen: nötige Verzauberkunst je Gegenstandsstufe", function()
        eq(BC.DisenchantSkill(5), 1); eq(BC.DisenchantSkill(20), 1); eq(BC.DisenchantSkill(21), 25); eq(BC.DisenchantSkill(25), 25)
        eq(BC.DisenchantSkill(26), 50); eq(BC.DisenchantSkill(60), 200); eq(BC.DisenchantSkill(65), 225); eq(BC.DisenchantSkill(nil), 1)
        eq(BC.DisenchantSkill(500), 300, "nie über 300")
    end)

    test("Aufräumen: Graues verkaufen, Gutes und Geschütztes nie, Entzaubern, Gilde und Bank", function()
        local items = {
            { id = 1, quality = 0, price = 10, count = 3 },                                  -- Schrott
            { id = 2, quality = 0, price = 0 },                                              -- Schrott ohne Preis: nichts
            { id = 3, quality = 0, price = 50, count = 1, quest = true },                    -- Quest: nie
            { id = 4, quality = 2, price = 900, classID = 4, ilvl = 24 },                    -- grüne Rüstung: entzaubern (25)
            { id = 5, quality = 2, price = 900, classID = 4, ilvl = 40 },                    -- zu hoch für Stufe 50
            { id = 6, quality = 3, price = 5000, classID = 2, ilvl = 22, set = true },       -- im Ausrüstungsset: nie
            { id = 7, quality = 1, price = 20, classID = 7, count = 5 },                     -- Handwerkswaren, keiner braucht sie
            { id = 8, quality = 1, price = 20, classID = 7, count = 5 },                     -- Guide braucht sie
            { id = 9, quality = 1, price = 30, classID = 7 },                                -- Gilde sammelt
            { id = 10, quality = 0, price = 99, count = 1 },                                 -- Schrott, aber geschützt
            { id = 11, quality = 1, price = 40, classID = 15 },                              -- Weißes, Berater sagt Händler (AH bekannt)
            { id = 12, quality = 1, price = 40, classID = 15 },                              -- Weißes, Berater sagt AH
            { id = 13, quality = 1, price = 40, classID = 15, bound = true },                -- gebunden: nie verkaufen
            { id = 14, quality = 0, price = 5, locked = true },                              -- gesperrt
            { id = 15, quality = 2, price = 900, classID = 4, ilvl = 22, upgrade = true },   -- Verbesserung: nie
            { id = 16, quality = 2, price = 900, classID = 15 },                             -- grün, kein Gerät: nichts
            { id = 17, quality = 5, price = 900, classID = 2, ilvl = 22 },                   -- legendär: nicht entzaubern
        }
        local ctx = { keep = { [10] = true }, deSkill = 50, stock = { [9] = 20 }, wanted = { [8] = 10 },
            advice = function(id) if id == 11 then return { verdict = "vendor", ah = 30, reason = "AH bringt kaum mehr" } end
                                  if id == 13 then return { verdict = "vendor", ah = 30 } end
                                  return { verdict = "ah", ah = 900 } end }
        local g, total = BC.Classify(items, ctx)
        eq(ids(g.sell), "11,1", "Wertvolles zuerst: 40 vor 30")
        eq(total, 10 * 3 + 40)
        eq(ids(g.de), "4"); eq(g.de[1].reason, (L["Entzaubern (Verzauberkunst %d)"]):format(25))
        eq(ids(g.guild), "9"); eq(g.guild[1].reason, (L["Gilde sammelt das: noch %d gesucht"]):format(20))
        eq(ids(g.bank), "7"); eq(ids(g.kept), "10")
        for _, list in pairs(g) do
            for _, it in ipairs(list) do eq(list ~= g.sell or (it.quality or 0) <= 1, true, "nie Grünes zum Verkauf: " .. it.id) end
        end
        -- ohne eigene Verzauberkunst: Twink, aber nur Handelbares
        local g2 = BC.Classify({ { id = 20, quality = 2, classID = 4, ilvl = 24 }, { id = 21, quality = 2, classID = 4, ilvl = 24, bound = true } },
            { deAlt = "Zauberine" })
        eq(ids(g2.de), "20"); eq(g2.de[1].reason, (L["Twink %s kann es entzaubern"]):format("Zauberine"))
        -- ohne Bedarfsliste keine Bank-Vorschläge, ohne Berater kein Weißes zum Verkauf
        local g3 = BC.Classify({ { id = 7, quality = 1, price = 20, classID = 7 }, { id = 11, quality = 1, price = 40, classID = 15 } }, {})
        eq(#g3.bank, 0); eq(#g3.sell, 0)
        eq(#BC.Classify(nil, nil).sell, 0)
    end)

    test("Aufräumen: Zeilen mit Überschriften, Summe, Geschützte nur auf Wunsch", function()
        local g = { sell = { { id = 1, price = 10, count = 2 } }, de = {}, guild = { { id = 9 } }, bank = {}, kept = { { id = 10 } } }
        local rows = BC.Rows(g, 20, false)
        eq(#rows, 4)
        eq(rows[1].head:find(L["Verkaufen"], 1, true) ~= nil, true); eq(rows[1].head:find(BC.Money(20), 1, true) ~= nil, true)
        eq(rows[2].action, "sell"); eq(rows[3].head:find(L["In die Gildenbank"], 1, true) ~= nil, true); eq(rows[4].action, "guild")
        rows = BC.Rows(g, 20, true)
        eq(#rows, 6); eq(rows[6].action, "kept")
        eq(#BC.Rows({ sell = {}, de = {}, guild = {}, bank = {}, kept = {} }, 0, true), 0)
        eq(BC.RowText({ item = { id = 1, name = "Kram", quality = 0, count = 3, price = 10, reason = "Schrott" }, action = "sell" })
            :find("Kram|r ×3  " .. BC.Money(30), 1, true) ~= nil, true)
    end)

    test("Aufräumen: Schutzliste an und aus", function()
        local old = GuildPrideDB.bagCleanKeep
        GuildPrideDB.bagCleanKeep = nil
        eq(BC.IsKept(5), false)
        eq(BC.ToggleKeep(5), true); eq(BC.IsKept(5), true); eq(GuildPrideDB.bagCleanKeep[5], true)
        eq(BC.ToggleKeep(5), false); eq(BC.IsKept(5), false); eq(GuildPrideDB.bagCleanKeep[5], nil)
        eq(BC.ToggleKeep(nil), nil); eq(BC.IsKept(nil), false)
        BC.ToggleKeep(6); ns.RunCommand("aufraeumen schutz leeren"); eq(BC.IsKept(6), false)
        GuildPrideDB.bagCleanKeep = old
    end)

    test("Aufräumen: Taschen lesen, verkaufen nur auf Klick am Händler und nur, wenn der Gegenstand noch dort liegt", function()
        local old = { C_Container, ns.Print, InCombatLockdown, ns.Craft, ns.Stock, ns.CraftBank, ns.CraftSell, ns.Scales }
        NUM_BAG_SLOTS = 0
        W.itemInfo[501] = { quality = 0, bindType = 0, classID = 15, sellPrice = 25 }
        W.itemInfo[502] = { quality = 2, bindType = 1, classID = 4, sellPrice = 800 }
        W.itemInfo[503] = { quality = 1, bindType = 0, classID = 12, sellPrice = 0 }
        local slots = { { itemID = 501, stackCount = 4, quality = 0 }, { itemID = 502, stackCount = 1, quality = 2, isBound = true },
                        { itemID = 503, stackCount = 1, quality = 1 } }
        local used, said = {}, {}
        C_Container = { GetContainerNumSlots = function() return #slots end, GetContainerItemInfo = function(_, s) return slots[s] end,
            GetContainerItemQuestInfo = function(_, s) return { isQuestItem = s == 3 } end,
            UseContainerItem = function(b, s) used[#used + 1] = b .. ":" .. s end }
        ns.Print = function(t) said[#said + 1] = t end
        ns.Craft = { Skill = function(line) if line == 333 then return 30, 75 end end }
        ns.Stock, ns.CraftBank, ns.CraftSell, ns.Scales = nil, nil, nil, nil
        local ok, err = pcall(function()
            local items = BC.Scan()
            eq(#items, 3); eq(items[1].price, 25); eq(items[2].bound, true); eq(items[3].quest, true); eq(items[1].count, 4)
            local g = BC.Suggestions()
            eq(ids(g.sell), "501"); eq(ids(g.de), "502", "eigene Verzauberkunst reicht (Stufe 1)")
            local it = g.sell[1]
            -- Händler zu: nichts
            eq(BC.Sell(it), false); eq(#used, 0); eq(said[#said], L["Verkaufen geht nur, solange ein Händler offen ist."])
            myEvents.scripts.OnEvent(myEvents, "MERCHANT_SHOW")
            eq(BC.MerchantOpen(), true)
            -- im Kampf: nichts
            InCombatLockdown = function() return true end
            eq(BC.Sell(it), false); eq(#used, 0)
            InCombatLockdown = function() return false end
            -- Grünes nie, Geschütztes nie
            eq(BC.Sell(g.de[1]), false); eq(#used, 0)
            BC.ToggleKeep(501); eq(BC.Sell(it), false); eq(#used, 0); BC.ToggleKeep(501)
            -- Platz hat sich geändert: nichts verkaufen
            slots[1] = { itemID = 999, stackCount = 1, quality = 0 }
            eq(BC.Sell(it), false); eq(#used, 0); eq(said[#said], L["Der Gegenstand liegt nicht mehr dort – Liste neu geladen."])
            slots[1] = { itemID = 501, stackCount = 4, quality = 0 }
            eq(BC.Sell(it), true); eq(used[1], "0:1", "genau dieser Platz")
            -- Fenster: Verkaufen-Knopf nur an Verkaufszeilen, solange der Händler offen ist
            BC.Toggle(true)
            local win = BC.Window()
            eq(win:IsShown(), true)
            eq(win.rows[2].sell:IsShown(), true, "Zeile 2 = Schrott"); eq(win.rows[4].sell:IsShown(), false, "Zeile 4 = Entzaubern")
            eq(win.rows[1].keep:IsShown(), false, "Überschrift ohne Knopf")
            win.rows[2].sell.scripts.OnClick(win.rows[2].sell); eq(#used, 2)
            win.rows[2].keep.scripts.OnClick(win.rows[2].keep); eq(BC.IsKept(501), true, "Schützen-Knopf")
            eq(win.entries[2].item.id, 502, "geschützt: aus der Liste verschwunden")
            BC.ToggleKeep(501)
            myEvents.scripts.OnEvent(myEvents, "MERCHANT_CLOSED")
            eq(BC.MerchantOpen(), false); eq(win.rows[2].sell:IsShown(), false, "Händler zu: Knopf weg")
            myEvents.scripts.OnEvent(myEvents, "PLAYER_REGEN_DISABLED"); eq(win:IsShown(), false, "Kampf schließt")
            eq(ns.RunCommand("aufraeumen"), true); eq(win:IsShown(), true); BC.Toggle(false)
        end)
        C_Container, ns.Print, InCombatLockdown, ns.Craft, ns.Stock, ns.CraftBank, ns.CraftSell, ns.Scales = unpack(old, 1, 8)
        NUM_BAG_SLOTS = nil
        W.itemInfo[501], W.itemInfo[502], W.itemInfo[503] = nil, nil, nil
        if not ok then error(err, 0) end
    end)

    test("Aufräumen: Twink mit Verzauberkunst, Materialliste der Gilde und Bedarf aus dem Guide", function()
        local old = { ns.Craft, ns.Stock, ns.CraftBank, IsInGuild }
        ns.Craft = { Skill = function() return nil end, Me = function() return "Ich" end,
            Chars = function() return { Ich = { profs = { [333] = { skill = 1 } } }, Zauberine = { profs = { [333] = { skill = 100 } } } } end }
        ns.Stock = { List = function() return { { item = 9, open = 3 }, { item = 8, open = 0 } } end }
        ns.CraftBank = { Wanted = function() return { [7] = 2 } end }
        IsInGuild = function() return true end
        local ok, err = pcall(function()
            local ctx = BC.Context()
            eq(ctx.deSkill, nil); eq(ctx.deAlt, "Zauberine", "nicht der eigene Charakter")
            eq(ctx.stock[9], 3); eq(ctx.stock[8], nil, "fertig gesammelt zählt nicht")
            eq(ctx.wanted[7], 2)
            ns.CraftBank = { Wanted = function() error("kaputt", 0) end }
            eq(BC.Context().wanted, nil, "Fehler im Guide: keine Bank-Vorschläge statt Absturz")
        end)
        ns.Craft, ns.Stock, ns.CraftBank, IsInGuild = unpack(old, 1, 4)
        if not ok then error(err, 0) end
    end)
end
