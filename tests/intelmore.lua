-- Tests: Handelsbuch (Comfort/GuildPrideTradeBook.lua) und weitere Intelligence-Regeln (Core/GuildPrideIntelMore.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.TradeBook then W.Load("GuildPrideTradeBook.lua") end
    if not ns.QuestBook then W.Load("GuildPrideQuestBook.lua") end
    W.Load("GuildPrideIntelMore.lua")
    local T, I = ns.TradeBook, ns.Intel
    local DAY = 86400

    local function freshBook()
        GuildPrideDB.tradeBook = nil
        ns.StoreRecheck("tradeBook")
    end

    -- Briefkasten: { { Art, Gegenstand, Käufer, Gebot, Geld im Brief, Tage, Menge } }
    local function inbox(mails, fn)
        local old = { rawget(_G, "GetInboxNumItems"), rawget(_G, "GetInboxHeaderInfo"), rawget(_G, "GetInboxInvoiceInfo") }
        rawset(_G, "GetInboxNumItems", function() return #mails end)
        rawset(_G, "GetInboxHeaderInfo", function(i)
            local m = mails[i]
            return nil, nil, "Auktionshaus", "Betreff", m[5] or 0, 0, m[6] or 29.5
        end)
        rawset(_G, "GetInboxInvoiceInfo", function(i)
            local m = mails[i]
            return m[1], m[2], m[3], m[4], m[4], 0, 0, 0, 0, 0, m[7]
        end)
        local ok, err = pcall(fn)
        rawset(_G, "GetInboxNumItems", old[1]); rawset(_G, "GetInboxHeaderInfo", old[2]); rawset(_G, "GetInboxInvoiceInfo", old[3])
        if not ok then error(err, 0) end
    end

    test("Handelsbuch: Beträge lesen – Gold, Silber, Komma, Vorzeichen, Unsinn", function()
        eq(T.ParseMoney("12g 50s"), 125000)
        eq(T.ParseMoney("+12,5"), 125000)
        eq(T.ParseMoney("-3g"), -30000)
        eq(T.ParseMoney("−3g 2c"), -30002)
        eq(T.ParseMoney("80s"), 8000)
        eq(T.ParseMoney("abc"), nil); eq(T.ParseMoney(""), nil); eq(T.ParseMoney("0"), nil); eq(T.ParseMoney(nil), nil)
        eq(T.ParseMoney("99999999999g"), nil, "zu groß")
    end)

    test("Handelsbuch: eigene Buchungen mit Notiz, Summen je Zeitraum und Charakter", function()
        freshBook()
        local now = GetServerTime()
        eq(T.AddManual("+12g Verkauf an Gildenmitglied", now - 2 * DAY), true)
        eq(T.AddManual("-3g 50s Reparatur", now - DAY), true)
        eq(T.AddManual("5g", now - 40 * DAY, "Twink"), true)
        eq((T.AddManual("Reparatur 5g", now)), false, "Betrag muss vorne stehen")
        eq((T.AddManual("", now)), false)
        local db = T.DB()
        eq(#db.e, 3)
        eq(db.e[1].c, "Twink", "nach Zeit sortiert")
        eq(db.e[3].k, "out"); eq(db.e[3].m, 35000); eq(db.e[3].note, "Reparatur"); eq(db.e[3].src, "hand")
        local s = T.Sum(now - 7 * DAY, nil, now)
        eq(s.inc, 120000); eq(s.out, 35000); eq(s.net, 85000); eq(s.n, 2)
        eq(T.Sum(now - 60 * DAY, nil, now).n, 3)
        eq(T.Sum(now - 60 * DAY, "Twink", now).n, 1)
        eq(T.Remove(1), true); eq(#db.e, 2); eq(T.Remove(9), false)
    end)

    test("Handelsbuch: Auktionsrechnungen aus der Post – jede nur einmal, auch bei gleichen Verkäufen", function()
        freshBook()
        local now = GetServerTime()
        local mails = {
            { "seller", "Leinenstoff", "Käufer", 5000, 4750, 29.5, 20 },
            { "seller", "Leinenstoff", "Käufer", 5000, 4750, 29.5, 20 },   -- zweimal genau gleich verkauft
            { "buyer", "Kupfererz", "Verkäufer", 1200, 0, 29.9, 5 },
            { "seller_temp_invoice", "Eisenerz", nil, 800, 0, 29.9, 1 },     -- Zahlung unterwegs: noch nicht
            { nil, nil, nil, 0, 100, 10 },                                    -- normaler Brief
        }
        inbox(mails, function()
            eq(T.ScanMail(now, "Ich"), 3)
            eq(T.ScanMail(now + 60, "Ich"), 0, "nochmal öffnen bucht nichts doppelt")
            table.remove(mails, 1)   -- einer abgeholt
            eq(T.ScanMail(now + 120, "Ich"), 0)
            -- einen Tag später: die alten Briefe haben einen Tag weniger Restzeit, dazu ein gleicher neuer Verkauf
            for _, m in ipairs(mails) do m[6] = (m[6] or 29.5) - 1 end
            mails[#mails + 1] = { "seller", "Leinenstoff", "Käufer", 5000, 4750, 29.99, 20 }
            eq(T.ScanMail(now + DAY, "Ich"), 1)
        end)
        local db = T.DB()
        eq(#db.e, 4)
        local sales, buys = 0, 0
        for _, e in ipairs(db.e) do
            eq(e.src, "mail")
            if e.k == "sale" then sales = sales + 1; eq(e.m, 4750); eq(e.n, 20); eq(e.item, "Leinenstoff")
            else buys = buys + 1; eq(e.m, 1200) end
        end
        eq(sales, 3); eq(buys, 1)
        eq(T.TopItems(now - 30 * DAY, 3)[1].item, "Leinenstoff")
        -- ohne Briefkasten-Funktionen: nichts, kein Fehler
        local old = rawget(_G, "GetInboxInvoiceInfo")
        rawset(_G, "GetInboxInvoiceInfo", false)
        eq(T.ScanMail(now), 0)
        rawset(_G, "GetInboxInvoiceInfo", old)
    end)

    test("Handelsbuch: kaputte Daten bereinigt, Altes fällt weg, Fenster und Übersicht", function()
        local now = GetServerTime()
        GuildPrideDB.tradeBook = { v = 0, e = { "kaputt", { t = now, c = "Ich", k = "sale", m = 100 }, { t = now, c = "Ich", k = "gift", m = 5 },
                                                { t = now - 500 * DAY, c = "Ich", k = "in", m = 1 } },
                                   seen = { x = "kaputt", ["Ich|alt"] = { now - 40 * DAY }, ["Ich|neu"] = { now + 20 * DAY } } }
        ns.StoreRecheck("tradeBook")
        local db = T.DB()
        eq(#db.e, 2); eq(db.seen.x, nil)
        eq(T.Prune(now), 1); eq(#db.e, 1)
        eq(db.seen["Ich|alt"], nil); eq(#db.seen["Ich|neu"], 1)
        local lines = T.Lines(now)
        eq(#lines >= 3, true)
        local row = ns.Widgets and ns.Widgets.Rows(now)
        local found
        for _, r in ipairs(row or {}) do if r.key == "tradebook" then found = r end end
        eq(found ~= nil, true, "Übersicht zeigt das Handelsbuch")
        GuildPrideDB.tradeBook = nil
        ns.StoreRecheck("tradeBook")
        found = nil
        for _, r in ipairs(ns.Widgets.Rows(now)) do if r.key == "tradebook" then found = r end end
        eq(found, nil, "leer: keine Zeile")
        GuildPrideDB.tradeBook = nil
        ns.StoreRecheck("tradeBook")
    end)

    -- Nur eine Regel laufen lassen
    local function only(id, fn)
        local db = I.DB()
        local oldOff = db.rulesOff
        db.rulesOff = {}
        for _, r in ipairs(I.ruleList) do if r.id ~= id then db.rulesOff[r.id] = true end end
        I.ResetCache()
        local ok, err = pcall(fn)
        db.rulesOff = oldOff or {}
        I.ResetCache()
        if not ok then error(err, 0) end
    end
    local function recs(res, id)
        local out = {}
        for _, r in ipairs(res.all or res.list) do if r.rule.id == id then out[#out + 1] = r end end
        return out
    end

    test("Intelligence-Regeln: Questkette fast fertig und Questgebiete für Twinks", function()
        local B = ns.QuestBook
        local oldData, oldMe, oldSum = ns.QuestData, B.Me, GuildPrideDB.questBookSum
        local ok, err = pcall(function()
            ns.QuestData = {
                zones = {
                    { "Talzone", nil, { { 1, 8, false, { 1, 2, 3, 4 } }, { 10, 9, false, { 10, 11, 12 } }, { 20, 10, false, { 20, 21, 22 } } } },
                    { "Bergzone", nil, { { 30, 30, false, { 30, 31, 32 } } } },
                },
                q = { [1] = { "A", 8, 6 }, [2] = { "B", 9, 6 }, [3] = { "C", 9, 6 }, [4] = { "D", 10, 6 },
                      [10] = { "E", 9, 7 }, [11] = { "F", 9, 7 }, [12] = { "G", 10, 7 },
                      [20] = { "H", 10, 8 }, [21] = { "I", 10, 8 }, [22] = { "J", 11, 8 },
                      [30] = { "K", 30, 28 }, [31] = { "L", 30, 28 }, [32] = { "M", 31, 28 } },
            }
            I.ResetQuestZones()
            B.Me = function() return { faction = "A", race = "Human", class = "WARRIOR", level = 10 } end
            GuildPrideDB.questBook = nil
            B.Invalidate()
            B.SetDone(1, true); B.SetDone(2, true); B.SetDone(3, true)   -- Kette 1: noch 1 offen
            B.SetDone(10, true)                                           -- Kette 2: noch 2 offen
            local now = GetServerTime()
            GuildPrideDB.questBookSum = {
                [ns.Me()] = { level = 10, t = now, zones = { Talzone = { 4, 10 } } },
                ["Twink-Realm"] = { level = 9, t = now - DAY, zones = { Talzone = { 0, 10 }, Bergzone = { 0, 3 } } },
                ["Hoch-Realm"] = { level = 60, t = now, zones = { Talzone = { 0, 10 } } },
                ["Kaputt-Realm"] = "kaputt",
            }
            only("quest.almost", function()
                local list = recs(I.Evaluate(now, true, { full = true }), "quest.almost")
                eq(#list, 2)
                eq(list[1].title:find("A", 1, true) ~= nil, true, "die mit weniger offenen Quests zuerst")
                eq(list[1].effort, 10); eq(list[2].effort, 20)
                eq(#recs(I.Evaluate(now, true), "quest.almost"), 0, "schwere Regel: nur bei voller Auswertung")
            end)
            only("quest.twinks", function()
                local list = recs(I.Evaluate(now, true), "quest.twinks")
                eq(#list, 1, "nur der Twink unter der Höchststufe, nicht der eingeloggte, kaputte übersprungen")
                eq(list[1].char, "Twink-Realm")
                eq(list[1].title:find("Talzone", 1, true) ~= nil, true)
                eq(list[1].quality, I.Q.estimate)
            end)
            GuildPrideDB.questBookSum = {}
            only("quest.twinks", function() eq(#recs(I.Evaluate(now, true), "quest.twinks"), 0, "ohne Daten: nichts") end)
        end)
        ns.QuestData, B.Me, GuildPrideDB.questBookSum = oldData, oldMe, oldSum
        GuildPrideDB.questBook = nil
        B.Invalidate(); I.ResetQuestZones()
        if not ok then error(err, 0) end
    end)

    test("Intelligence-Regeln: selbst herstellen nur, wenn es deutlich günstiger ist", function()
        local oldCraft, oldAH, oldLg = ns.Craft, ns.AH, ns.Logistics
        local ok, err = pcall(function()
            local prices = { [10] = 1000, [11] = 1000, [12] = 1000 }
            ns.Craft = { CheapestPrice = function(id)
                if id == 10 then return 500, "craft", 77 end      -- halb so teuer: ja
                if id == 11 then return 900, "craft", 78 end      -- nur 10 % günstiger: nein
                return 1000, "ah" end,
                ItemName = function(id) return "Barren " .. id end, RecipeName = function() return "Schmelzen" end, Chars = function() return {} end }
            ns.AH = { PriceFor = function(k) return prices[k] end, Key = function(id) return id end, Money = function(c) return c .. "c" end }
            ns.Logistics = { Wanted = function() return true end, Chars = function() return { "Ich", "Twink" } end,
                Needs = function(c) return c == "Ich" and { [10] = { n = 40 }, [11] = { n = 40 }, [12] = { n = 40 } } or { [10] = { n = 5 } } end,
                Have = function(c, id) return c == "Ich" and id == 10 and 15 or 0 end }
            only("economy.craft", function()
                local list = recs(I.Evaluate(GetServerTime(), true, { full = true }), "economy.craft")
                eq(#list, 1)
                eq(list[1].title:find("30× Barren 10", 1, true) ~= nil, true, "Bedarf minus Bestand über alle Charaktere")
                eq(list[1].desc:find("Schmelzen", 1, true) ~= nil, true)
                eq(list[1].quality, I.Q.estimate)
                prices[10] = 550   -- spart nur noch 50 × 30 = 1500 Kupfer: zu wenig
                I.ResetCache()
                eq(#recs(I.Evaluate(GetServerTime(), true, { full = true }), "economy.craft"), 0)
            end)
        end)
        ns.Craft, ns.AH, ns.Logistics = oldCraft, oldAH, oldLg
        I.ResetCache()
        if not ok then error(err, 0) end
    end)

    test("Intelligence: Zeitsumme einer Liste", function()
        local min, known, unknown = I.PlanTime({ { effort = 10 }, { effort = 25 }, {}, { effort = "kaputt" } })
        eq(min, 35); eq(known, 2); eq(unknown, 2)
        eq(I.PlanTime(nil), 0)
    end)

    test("Handelsbuch und neue Regeln senden nichts", function()
        local n = #W.sent
        freshBook()
        T.AddManual("+1g Test")
        I.Evaluate(GetServerTime(), true, { full = true })
        eq(#W.sent, n)
        freshBook()
    end)
end
