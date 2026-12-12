-- Tests: Twink-Logistik (Crafting/GuildPrideLogistics.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideLogistics.lua")
    local Lg, Craft, P = ns.Logistics, ns.Craft, ns.Planner

    local ITEM, CLOTH = 4338, 2589
    local function lgtest(name, fn)
        test(name, function()
            local old = { GuildPrideDB.logisticsData, GuildPrideDB.craftChars, GuildPrideDB.craftTrack, GuildPrideDB.logistics,
                Craft.Count, ns.Print }
            GuildPrideDB.logisticsData, GuildPrideDB.logistics = nil, true
            ns.StoreRecheck("logisticsData")
            GuildPrideDB.craftChars, GuildPrideDB.craftTrack = {}, {}
            local live = {}
            Craft.Count = function(id) return live[id] or 0, 0 end
            local said = {}
            ns.Print = function(m) said[#said + 1] = m end
            local ok, err = pcall(fn, { chars = GuildPrideDB.craftChars, live = live, said = said, me = Craft.Me() })
            GuildPrideDB.logisticsData, GuildPrideDB.craftChars, GuildPrideDB.craftTrack, GuildPrideDB.logistics,
                Craft.Count, ns.Print = unpack(old, 1, 6)
            ns.StoreRecheck("logisticsData")
            if Lg.Window() then Lg.Window():Hide() end
            Lg.State.view = "plan"
            if not ok then error(err, 0) end
        end)
    end

    lgtest("Twink-Logistik: Bedarf 40, Twink B hat 32 → Empfehlung 32 von B, danach fehlen 8", function(s)
        s.chars.A = { items = {} }
        s.chars.B = { items = { [ITEM] = 32 } }
        eq(Lg.SetNeed("A", ITEM, 40), true)
        local plan = Lg.Plan()
        eq(#plan, 1)
        local r = plan[1]
        eq(r.to, "A"); eq(r.item, ITEM); eq(r.need, 40); eq(r.have, 0); eq(r.missing, 40)
        eq(#r.from, 1); eq(r.from[1].name, "B"); eq(r.from[1].n, 32); eq(r.buy, 8)
        local lines = Lg.PlanLines()
        local all = table.concat(lines, "\n")
        eq(all:find("32", 1, true) ~= nil, true); eq(all:find("8", 1, true) ~= nil, true)
    end)

    lgtest("Twink-Logistik: Spender behalten ihren eigenen Bedarf, mehrere Spender, Tracker zählt mit", function(s)
        s.chars.A = { items = { [CLOTH] = 5 } }
        s.chars.B = { items = { [CLOTH] = 30 } }
        s.chars.C = { items = { [CLOTH] = 12 } }
        GuildPrideDB.craftTrack.A = { items = { [CLOTH] = 40 } }
        Lg.SetNeed("B", CLOTH, 20)          -- B braucht selbst 20 → 10 frei
        local plan = Lg.Plan()
        local rA
        for _, r in ipairs(plan) do if r.to == "A" then rA = r end end
        eq(rA.missing, 35)
        eq(#rA.from, 2)
        eq(rA.from[1].name, "C"); eq(rA.from[1].n, 12)
        eq(rA.from[2].name, "B"); eq(rA.from[2].n, 10)
        eq(rA.buy, 13)
        -- B hat genug für sich selbst: keine Zeile für B
        for _, r in ipairs(plan) do eq(r.to ~= "B", true) end
    end)

    lgtest("Twink-Logistik: übernommene Lieferung wird nicht doppelt angelegt und senkt den Bedarf", function(s)
        s.chars.A = { items = {} }
        s.chars.B = { items = { [ITEM] = 32 } }
        Lg.SetNeed("A", ITEM, 40)
        local now = math.floor(GetServerTime())
        eq(Lg.Accept(Lg.Plan()[1], now), 1)
        eq(Lg.Accept({ to = "A", item = ITEM, from = { { name = "B", n = 32 } } }, now), 1)
        eq(#Lg.OpenTransfers(), 1, "keine doppelte Lieferung")
        local r = Lg.Plan()[1]
        eq(r.incoming, 32); eq(r.missing, 8)
        eq(#r.from, 0, "B hat nichts mehr frei – reserviert"); eq(r.buy, 8)
        eq(Lg.AddTransfer("A", "A", ITEM, 3), nil, "nicht an sich selbst")
        eq(Lg.AddTransfer("A", "B", ITEM, 0), nil)
    end)

    lgtest("Twink-Logistik: erledigt nur durch Bestätigung – Ankunft ist nur ein Hinweis, abbrechen", function(s)
        s.chars.A = { items = {} }
        s.chars.B = { items = { [ITEM] = 32 } }
        local x = Lg.AddTransfer("B", "A", ITEM, 20)
        eq(x.state, "open"); eq(x.base, 0)
        eq(Lg.Arrived(x), false)
        s.chars.A.items[ITEM] = 20
        eq(Lg.Arrived(x), true)
        eq(x.state, "open", "nie automatisch erledigt")
        eq(Lg.Confirm(x.id), true); eq(x.state, "done"); eq(type(x.doneAt), "number")
        eq(Lg.Confirm(x.id), false, "zweimal geht nicht")
        local y = Lg.AddTransfer("B", "A", CLOTH, 5)
        eq(Lg.Cancel(y.id), true); eq(y.state, "cancelled"); eq(Lg.Cancel(y.id), false)
        eq(#Lg.OpenTransfers(), 0)
        eq(Lg.Confirm("gibtsnicht"), false)
    end)

    lgtest("Twink-Logistik: eingeloggter Charakter zählt live, Briefkasten erinnert nur an eigene Lieferungen", function(s)
        s.chars[s.me] = { items = { [ITEM] = 1 } }
        s.live[ITEM] = 50
        eq(Lg.Have(s.me, ITEM), 50)
        Lg.AddTransfer(s.me, "A", ITEM, 10)
        Lg.AddTransfer("B", "A", ITEM, 10)
        eq(Lg.MailReminder(), 1)
        eq(#s.said, 1)
        eq(s.said[1]:find("10", 1, true) ~= nil, true)
    end)

    lgtest("Twink-Logistik: Gold von Hand – Beträge lesen, Fehler, Bilanz", function()
        eq(Lg.ParseMoney("12g 50s"), 125000)
        eq(Lg.ParseMoney("12,5"), 125000)
        eq(Lg.ParseMoney("1250s"), 125000)
        eq(Lg.ParseMoney("3c"), 3)
        eq(Lg.ParseMoney("abc"), nil); eq(Lg.ParseMoney(""), nil); eq(Lg.ParseMoney(nil), nil)
        eq(Lg.AddGold("Anna; Bert; 10g; Reitstufe"), true)
        eq(Lg.AddGold("Bert; Carl; 2g 50s"), true)
        eq((Lg.AddGold("Anna; Anna; 5g")), false)
        eq((Lg.AddGold("Anna; Bert; nix")), false)
        eq((Lg.AddGold(nil)), false)
        local b = Lg.GoldBalance()
        eq(b.Anna, -100000); eq(b.Bert, 75000); eq(b.Carl, 25000)
        eq(Lg.DB().gold[1].note, "Reitstufe")
    end)

    lgtest("Twink-Logistik: alte und kaputte Daten werden bereinigt, neuere Versionen bleiben unberührt", function()
        GuildPrideDB.logisticsData = { needs = { A = { [ITEM] = 5, [0] = 3, x = "y" }, [5] = {} },
            transfers = { { from = "A", to = "B", item = ITEM, n = 2, state = "open" }, "kaputt",
                          { from = "A", to = "B", item = ITEM, n = 2, state = "komisch" },
                          { id = "x", from = "A", to = "B", item = ITEM, n = 1, state = "done" },
                          { id = "x", from = "A", to = "B", item = ITEM, n = 1, state = "done" } },
            gold = { { from = "A", to = "B", c = 5 }, { from = "A", c = 5 } } }
        ns.StoreRecheck("logisticsData")
        local db = Lg.DB()
        eq(db.v, 1)
        eq(db.needs.A[ITEM], 5); eq(db.needs.A[0], nil); eq(db.needs.A.x, nil); eq(db.needs[5], nil)
        eq(#db.transfers, 2, "nur gültige, ohne doppelte Nummern")
        eq(type(db.transfers[1].id), "string")
        eq(#db.gold, 1)
        -- zweiter Lauf ändert nichts
        ns.StoreRecheck("logisticsData")
        eq(#Lg.DB().transfers, 2)
        -- neuere Version: nicht anfassen
        GuildPrideDB.logisticsData = { v = 9, transfers = "zukunft" }
        ns.StoreRecheck("logisticsData")
        eq(Lg.DB().transfers, "zukunft")
    end)

    lgtest("Twink-Logistik: Bedarf setzen, löschen, Item erkennen", function(s)
        s.chars.B = { items = { [ITEM] = 3 } }
        eq(Lg.SetNeed("A", ITEM, 5), true)
        eq(Lg.SetNeed("A", ITEM, 0), true)
        eq(Lg.DB().needs.A, nil, "leerer Charakter verschwindet")
        eq(Lg.SetNeed("A", "x", 5), false); eq(Lg.SetNeed("A", ITEM, -1), false)
        eq(Lg.ParseItem("|cffffffff|Hitem:4338::|h[Magiestoff]|h|r"), ITEM)
        eq(Lg.ParseItem(" 4338 "), ITEM)
        eq(Lg.ParseItem(Craft.ItemName(ITEM)), ITEM)
        eq(Lg.ParseItem("unbekannt"), nil); eq(Lg.ParseItem(nil), nil)
    end)

    lgtest("Twink-Logistik: Dashboard-Baustein und Tagesplaner zeigen offene Lieferungen, Schalter aus = nichts", function(s)
        s.chars.A = { items = {} }
        local function widget()
            for _, r in ipairs(ns.Widgets.Rows(GetServerTime())) do if r.key == "logistics" then return r end end
        end
        local function planned(id)
            for _, e in ipairs(P.Collect({ now = GetServerTime(), me = { level = 60 } })) do if e.id == id then return e end end
        end
        eq(widget(), nil, "ohne Lieferungen keine Zeile")
        local x = Lg.AddTransfer("B", "A", ITEM, 4)
        eq(widget() ~= nil, true)
        eq(widget().text:find("1", 1, true) ~= nil, true)
        s.chars.A.items[ITEM] = 4
        eq(widget().sub ~= nil, true, "vermutlich angekommen")
        local e = planned("transfer:" .. x.id)
        eq(e ~= nil, true, "Tagesplaner kennt die Lieferung"); eq(e.char, "B")
        GuildPrideDB.logistics = false
        eq(widget(), nil); eq(planned("transfer:" .. x.id), nil)
        eq(#Lg.DB().transfers, 1, "Schalter aus löscht nichts")
        GuildPrideDB.logistics = true
        -- Fenster in allen drei Ansichten
        Lg.Open(true)
        local views = {}
        for _ = 1, 3 do Lg.Window().view:GetScript("OnClick")(); views[#views + 1] = Lg.State.view end
        eq(table.concat(views, ","), "transfers,gold,plan")
    end)
end
