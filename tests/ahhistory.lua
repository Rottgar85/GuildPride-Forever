-- Tests: Preisverlauf im Auktionshaus (AuctionHouse/GuildPrideAHHistory.lua, Tagesmedian und Obergrenzen in
-- GuildPrideAHData.lua, Teilen in GuildPrideAHComm.lua) – aus tests/run.lua, nach tests/ah.lua
return function(test, eq, W, ns)
    local AH, L = ns.AH, ns.L
    W.Load("GuildPrideAHHistory.lua")
    local DAY = 86400
    local function Today() return math.floor(W.server / DAY) end
    -- Verlauf direkt setzen: list = { { Tage zurück, Minimum, Median } … }
    local function Hist(key, list)
        local e = AH.Entry(key, true)
        e.hist = {}
        for _, x in ipairs(list) do e.hist[#e.hist + 1] = { d = Today() - x[1], p = x[2], m = x[3] } end
        table.sort(e.hist, function(a, b) return a.d < b.d end)
    end
    local function Opt(k, v) local old = GuildPrideDB[k]; GuildPrideDB[k] = v; return function() GuildPrideDB[k] = old end end

    test("AH-Verlauf: Median – nach Menge gewichtet, Lockangebot und Wucherpreis verschieben ihn kaum", function()
        eq(AH.MedianOf({ 30, 10, 20 }), 20); eq(AH.MedianOf({ 10, 20 }), 15); eq(AH.MedianOf({}), nil); eq(AH.MedianOf(nil), nil)
        eq(AH.WeightedMedian({ 10, 20, 30 }), 20)
        eq(AH.WeightedMedian({ 10, 20, 30 }, { 1, 1, 10 }), 30, "großer Stapel zählt mehr")
        eq(AH.WeightedMedian({ 1, 100, 101, 102, 99999 }, { 1, 5, 5, 5, 1 }), 101, "Ausreißer an beiden Enden")
        eq(AH.WeightedMedian({}), nil); eq(AH.WeightedMedian({ 7 }, { 0 }), 7)
    end)

    test("AH-Verlauf: Tagesmedian wird mit dem Tagesminimum gespeichert und überlebt das Packen", function()
        local t0 = Today() * DAY + 3600
        AH.RecordOwn("50001", 100, 5, t0, 140)
        local h = AH.History("50001")
        eq(#h, 1); eq(h[1].p, 100); eq(h[1].m, 140)
        AH.RecordOwn("50001", 90, 5, t0 + 600, 150)   -- später am Tag: Minimum sinkt, Median vom letzten Scan
        h = AH.History("50001"); eq(h[1].p, 90); eq(h[1].m, 150)
        AH.RecordOwn("50001", 80, 5, t0 + 1200, 80)    -- Median gleich Minimum: nicht extra gespeichert
        eq(AH.History("50001")[1].m, nil)
        AH.RecordOwn("50002", 50, 1, t0 - 2 * DAY, 75)
        AH.RecordOwn("50002", 60, 1, t0 - DAY)          -- ohne Median (z. B. Übersicht: nur ein Preis)
        AH.RecordOwn("50002", 55, 1, t0, 66)
        AH.PackAll()
        eq(type(AH.Store()["50002"]), "string", "gepackt")
        eq(AH.Store()["50002"]:find("|m ", 1, true) ~= nil, true, "Median als eigener Abschnitt")
        h = AH.History("50002")
        eq(#h, 3); eq(h[1].m, 75); eq(h[2].m, nil); eq(h[3].m, 66); eq(h[3].p, 55)
        -- ein einziger Tag gleich dem eigenen Preis: Verlauf entsteht beim Auspacken, Median bleibt
        AH.RecordOwn("50003", 40, 1, t0, 44)
        AH.PackAll()
        h = AH.History("50003"); eq(#h, 1); eq(h[1].p, 40); eq(h[1].m, 44)
    end)

    test("AH-Verlauf: alte Tage verlieren den Median (Verdichtung), höchstens 30 Tage je Gegenstand", function()
        local key = "50010"
        Hist(key, { { 20, 100, 130 }, { 15, 100, 130 }, { 13, 100, 130 }, { 1, 100, 130 } })
        AH.Entry(key).own = { p = 100, q = 1, t = W.server }
        AH.Prune(W.server)
        local h = AH.History(key)
        eq(#h, 4); eq(h[1].m, nil); eq(h[2].m, nil); eq(h[3].m, 130); eq(h[4].m, 130); eq(h[1].p, 100, "Minimum bleibt")
        local t0 = (Today() - 40) * DAY
        for d = 1, 40 do AH.RecordOwn("50011", 100 + d, 1, t0 + d * DAY, 200) end
        eq(#AH.History("50011"), 30)
    end)

    test("AH-Verlauf: Obergrenze insgesamt – wer am längsten nicht gesehen wurde, verliert zuerst den Verlauf", function()
        local items = {
            a = { own = { p = 5, q = 1, t = W.server }, hist = { { d = 100, p = 5 } } },
            b = { hist = { { d = 300, p = 7 } } },
            c = { own = { p = 9, q = 1, t = W.server }, hist = { { d = 200, p = 9 } } },
            d = { hist = { { d = 50, p = 1 } } },
        }
        local found = { { items, "a", 100 }, { items, "b", 300 }, { items, "c", 200 }, { items, "d", 50 } }
        eq(AH.CapHistory(found, 2), 2)
        eq(items.d, nil, "ohne eigenen Preis: ganz weg"); eq(items.a.hist, nil); eq(items.a.own.p, 5, "eigener Preis bleibt")
        eq(items.b.hist[1].p, 7); eq(items.c.hist[1].p, 9)
        eq(AH.CapHistory({ { items, "b", 300 } }, 2), 0, "unter der Grenze: nichts")
        eq(type(AH.HIST_KEYS_MAX), "number"); eq(AH.HIST_KEYS_MAX >= 1000, true)
    end)

    test("AH-Verlauf: Median wird mitgeteilt; ältere Versionen lesen die Tagespreise weiter", function()
        local t = Today()
        local hist = {}
        for i = 9, 0, -1 do hist[#hist + 1] = { d = t - i, p = 1000 + i, m = 1500 + i } end
        local msg = AH.EncodeH("A", "50020", hist)
        eq(#msg <= 250, true)
        -- so liest eine ältere Version: nur „Tag,Preis“
        local old = 0
        for part in msg:match("^H:[AHN]:[%d%.]+:(.+)$"):gmatch("[^;]+") do if part:match("^(%d+),(%d+)$") then old = old + 1 end end
        eq(old >= 7, true, "Tagespreise bleiben lesbar: " .. old)
        local _, key, list = AH.DecodeH(msg)
        eq(key, "50020"); eq(#list, old)
        local withMedian = 0
        for _, h in ipairs(list) do if h.m then withMedian = withMedian + 1; eq(h.m, h.p + 500) end end
        eq(withMedian, 7, "Median für die neuesten 7 Tage")
        eq(list[1].d, t, "neueste zuerst")
        -- Unsinn im Median-Teil wird verworfen
        local _, _, bad = AH.DecodeH("H:A:50020:" .. t .. ",100;" .. t .. ":abc;" .. (t - 99) .. ":5")
        eq(#bad, 1); eq(bad[1].m, nil)
    end)

    test("AH-Verlauf: fremde Tage mit Ausreißerschutz; eigene Tage überschreibt niemand", function()
        local key = "50030"
        Hist(key, { { 5, 100 }, { 4, 110 }, { 3, 90 } })
        local t = Today()
        local added = AH.MergeHistory(key, { { d = t - 2, p = 1 }, { d = t - 1, p = 120, m = 160 }, { d = t, p = 99999 }, { d = t - 3, p = 95 } })
        eq(added, 1, "1c und 99999c sind Ausreißer, Tag 3 hast du selbst")
        local h = AH.History(key)
        eq(#h, 4); eq(h[4].p, 120); eq(h[4].m, 160); eq(h[3].p, 90)
        -- ohne eigenen Verlauf gibt es keinen Maßstab: alles Plausible wird übernommen
        eq(AH.MergeHistory("50031", { { d = t - 1, p = 1, m = 999 } }), 1)
        eq(AH.History("50031")[1].m, nil, "Median mehr als 5-fach über dem Minimum: verworfen")
    end)

    test("AH-Verlauf: üblicher Preis robust gegen Ausreißer, ohne den heutigen Tag, frühestens ab drei Tagen", function()
        local key = "50040"
        Hist(key, { { 1, 100, 130 }, { 2, 110, 140 } })
        eq(AH.HistoryStats(key), nil, "zwei Tage reichen nicht")
        Hist(key, { { 0, 1 }, { 1, 100, 130 }, { 2, 110, 140 }, { 3, 90 }, { 4, 5000 }, { 20, 1 } })
        local s = AH.HistoryStats(key, Today(), Today())
        eq(s.min, 100, "Median der Tagesminima ohne 5000"); eq(s.days, 3); eq(s.outliers, 1)
        eq(s.median, 130, "Median: 130, 140 und 90 (Tag ohne Median zählt mit dem Minimum)")
        eq(AH.HistoryStats(nil), nil)
    end)

    test("AH-Verlauf: Hinweise – Angebot ungewöhnlich billig, eigener Preis ungewöhnlich hoch oder niedrig, abschaltbar", function()
        local key = "50050"
        Hist(key, { { 0, 10 }, { 1, 100, 120 }, { 2, 100, 120 }, { 3, 100, 120 }, { 4, 100, 120 } })
        local kind, pct = AH.OfferHint(key, 55)
        eq(kind, "cheap"); eq(pct, -45)
        eq(AH.OfferHint(key, 61), nil, "über 60 %: normal")
        eq(AH.OfferHint(key, nil), nil); eq(AH.OfferHint("50059", 1), nil, "ohne Verlauf kein Urteil")
        kind, pct = AH.PriceHint(key, 200)
        eq(kind, "high"); eq(pct, 67, "gegen den üblichen Preis 120")
        eq(AH.PriceHint(key, 150), nil)
        kind, pct = AH.PriceHint(key, 40)
        eq(kind, "low"); eq(pct, -60)
        eq(AH.HintText("cheap", -45), "|cff40ff40" .. (L["ungewöhnlich billig (−%d %%)"]):format(45) .. "|r")
        eq(AH.HintText("high", 67):find((L["Ungewöhnlich hoch: +%d %% über dem üblichen Preis"]):format(67), 1, true) ~= nil, true)
        eq(AH.HintText(nil), "")
        local restore = Opt("ahPriceHints", false)
        eq(AH.OfferHint(key, 1), nil); eq(AH.PriceHint(key, 99999), nil)
        restore()
    end)

    test("AH-Verlauf: Preiswarnung beim Einstellen bleibt, auch wenn der Taschen-Hinweis später geladen wird", function()
        local key = "50055"
        Hist(key, { { 1, 100, 120 }, { 2, 100, 120 }, { 3, 100, 120 }, { 4, 100, 120 } })
        W.Load("GuildPrideAHSell.lua")
        eq((AH.PriceHint(key, 40)), "low")
        eq((AH.PriceHint(key, 400)), "high")
        eq(type(AH.SellHint("|Hitem:50055:0:0:0:0:0:0:0|h")), "boolean", "Taschen-Hinweis: nur ja oder nein")
    end)

    test("AH-Verlauf: Diagramm nach Kalendertagen, Farbband im Tooltip, Hinweis bei frischem Billigpreis", function()
        local key = "50060"
        Hist(key, { { 0, 50 }, { 2, 100, 200 }, { 3, 200 }, { 5, 100 }, { 6, 120 } })
        local c = AH.HistoryChart(key, Today(), 14)
        eq(#c.days, 14); eq(c.n, 5); eq(c.lo, 50); eq(c.hi, 200, "Median zählt zum Bereich")
        eq(c.days[14].p, 50, "heute rechts"); eq(c.days[13].p, nil, "gestern leer"); eq(c.days[12].m, 200)
        eq(AH.ChartLevel(50, 50, 200), 0); eq(AH.ChartLevel(200, 50, 200), 1); eq(AH.ChartLevel(7, 7, 7), 0.5); eq(AH.ChartLevel(nil, 1, 2), nil)
        local link = "|Hitem:50060:0:0:0:0:0:0:0|h"
        local strip = AH.TooltipChart(link)
        local n = 0
        for _ in strip:gmatch("|TInterface\\Buttons\\WHITE8X8") do n = n + 1 end
        eq(n, 14)
        eq(strip:find(":70:70:70|t", 1, true) ~= nil, true, "Tage ohne Preis grau")
        eq(strip:find(":64:255:64|t", 1, true) ~= nil, true, "billigster Tag grün")
        eq(strip:find(":255:64:64|t", 1, true) ~= nil, true, "teuerster Tag rot")
        local restore = Opt("colorSafe", true)
        eq(AH.TooltipChart(link):find(":64:255:64|t", 1, true), nil, "Farbenblinde: kein Grün")
        restore()
        eq(AH.TooltipChart("|Hitem:50061:0:0:0:0:0:0:0|h"), nil, "ohne Verlauf nichts")
        restore = Opt("ahTipHistory", false)
        eq(AH.TooltipChart(link), nil)
        restore()
        -- Tooltip-Hinweis: nur mit frischem eigenen Preis
        AH.Entry(key).own = { p = 50, q = 1, t = W.server - 600 }
        local hint = AH.TooltipPriceHint(link)
        eq(hint ~= nil and hint:find(AH.Money(50), 1, true) ~= nil, true)
        AH.Entry(key).own.t = W.server - 7 * 3600
        eq(AH.TooltipPriceHint(link), nil, "alter Preis: kein „gerade“")
        -- im Tooltip-Block: Hinweis gleich sichtbar, Farbband unter den Einzelheiten
        AH.Entry(key).own.t = W.server - 600
        local lines = AH.TooltipBlock({ link = link, count = 1 })
        local sawHint, sawChart = false, false
        for _, l in ipairs(lines or {}) do
            if l[1] == hint then sawHint = not l.more end
            if l[1]:find("WHITE8X8", 1, true) then sawChart = l.more == true end
        end
        eq(sawHint, true, "Hinweis ohne Umschalt"); eq(sawChart, true, "Farbband bei den Einzelheiten")
    end)

    test("AH-Verlauf: Kaufansicht zeigt 14 Tage mit Median-Strich und markiert ungewöhnlich billige Angebote", function()
        local _, win = AH._ModernTab()
        if not (win and win.search and win.search.rows) then error("Auktionshaus-Fenster fehlt (tests/ah.lua)", 0) end
        local key = "50080"
        Hist(key, { { 1, 100, 150 }, { 2, 100 }, { 3, 110, 130 }, { 4, 90 } })
        local offers = { { buyoutAmount = 50, quantity = 1, itemLink = "x" }, { buyoutAmount = 95, quantity = 1 },
                         { buyoutAmount = 300, quantity = 1, containsOwnerItem = true } }
        local oldAH = C_AuctionHouse
        C_AuctionHouse = {
            SendBrowseQuery = function() end, SendSearchQuery = function() end,
            GetItemKeyInfo = function() return { isCommodity = false, itemName = "Test" } end,
            GetNumItemSearchResults = function() return #offers end,
            GetItemSearchResultInfo = function(_, i) return offers[i] end,
        }
        -- Die Test-Rahmen haben keine echten Texturen: geprüft wird, dass die Kaufansicht Verlauf und Urteil abfragt
        local oldChart, oldHint, charts, hints = AH.HistoryChart, AH.OfferHint, {}, {}
        AH.HistoryChart = function(k, today, days)
            local c = oldChart(k, today, days)
            charts[#charts + 1] = { key = k, days = days, n = c.n }
            return c
        end
        AH.OfferHint = function(k, unit, today)
            local kind, pct = oldHint(k, unit, today)
            hints[#hints + 1] = { unit = unit, kind = kind, pct = pct }
            return kind, pct
        end
        local ok, err = pcall(function()
            local row = win.search.rows[1]
            row.entry = { itemKey = { itemID = 50080, itemSuffix = 0 }, key = key, name = "Test", commodity = false }
            row.scripts.OnClick(row)
            eq(#win.search.histBars, 14)
            eq(charts[1].key, key); eq(charts[1].days, 14); eq(charts[1].n, 4)
            eq(#hints >= 2, true, "Urteil für die fremden Angebote (OfferTag muss vor RefreshDetail stehen)")
            eq(hints[1].unit, 50); eq(hints[1].kind, "cheap"); eq(hints[1].pct, -50)
            eq(hints[2].unit, 95); eq(hints[2].kind, nil)
            for _, h in ipairs(hints) do eq(h.unit ~= 300, true, "eigenes Angebot wird nicht beurteilt") end
            win.search.back.scripts.OnClick(win.search.back)
        end)
        AH.HistoryChart, AH.OfferHint = oldChart, oldHint
        C_AuctionHouse = oldAH
        if not ok then error(err, 0) end
    end)

    test("AH-Verlauf: Scans liefern den Median der fremden Angebote", function()
        local me = UnitName("player")
        local res = { ["50070"] = { min = 10, qty = 4, n = 3, offers = {
            { owner = "Anna", count = 1, buyout = 10 }, { owner = "Bert", count = 2, buyout = 60 },
            { owner = "Carl", count = 1, buyout = 40 }, { owner = me, count = 5, buyout = 5 } } } }
        AH.RecordList(res)
        local h = AH.History("50070")
        eq(h[#h].p, 10); eq(h[#h].m, 30, "eigenes Angebot zählt nicht, Stückpreis 30 mit Menge 2")
        eq(AH._OfferMedian({ u = { 5 }, w = { 1 } }), nil, "ein Angebot: kein Median")
        eq(AH._OfferMedian({ u = { 5, 9, 7 }, w = { 1, 1, 1 } }), 7)
    end)
end
