-- Tests: Ausrüstung ansehen (Guild/GuildPrideGear.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideGear.lua")
    local G = ns.Gear
    local SEP = ns.SEP
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    local function reset()
        GuildPrideDB.gear = nil
        W.sent = {}
    end
    local worn
    local oldLink, oldClass = GetInventoryItemLink, UnitClass
    local function wear(t)
        worn = t
        GetInventoryItemLink = function(unit, slot)
            local it = worn[slot]
            return it and ("|cffffffff|Hitem:%d:%d::::::::|h[x]|h|r"):format(it[1], it[2] or 0) or nil
        end
        UnitClass = function() return "Krieger", "WARRIOR" end
    end

    test("Ausrüstung: Verpacken und Entpacken, Fremdes wird geprüft", function()
        local items = { [1] = { 100, 0 }, [5] = { 200, 1234 }, [16] = { 300, 0 } }
        local back, n = G.Decode(G.Encode(items))
        eq(n, 3); eq(back[5][1], 200); eq(back[5][2], 1234)
        local bad, m = G.Decode("99=5.0,4=7.0,1=0.0,16=12.0,16=13.0,x")
        eq(m, 1, "Platz 99 und 4 ungültig, ID 0 ungültig, doppelter Platz zählt einmal"); eq(bad[16][1], 12)
    end)

    test("Ausrüstung: eigener Stand wird gelesen, gesendet und auf Anfrage beantwortet", function()
        reset()
        wear({ [1] = { 111, 0 }, [15] = { 222, 55 } })
        local e = G.Snapshot()
        eq(e.own, true); eq(e.i[15][2], 55)
        G.Announce()
        local sent
        for _, m in ipairs(W.sent) do if m.kind == "GEAR" then sent = m end end
        eq(sent ~= nil, true, "beim Einloggen gemeldet")
        W.sent = {}
        W.Receive("Anna", msg("GEARQ", ns.Me()))
        local reply
        for _, m in ipairs(W.sent) do if m.kind == "GEAR" then reply = m end end
        eq(reply ~= nil, true, "Anfrage beantwortet"); eq(reply.target, ns.Normalize("Anna"), "direkt an den Fragenden")
        W.sent = {}
        W.Receive("Anna", msg("GEARQ", "Fremd-Realm"))
        eq(#W.sent, 0, "unbekannter Charakter: keine Antwort")
    end)

    test("Ausrüstung: fremder Stand nur für sich selbst, neuer ersetzt älteren, eigener nie überschrieben", function()
        reset()
        local anna = ns.Normalize("Anna")
        local t = GetServerTime()
        W.Receive("Anna", msg("GEAR", anna, "MAGE", 60, t - 100, "1=10.0"))
        eq(G.Source(anna)[1][1], 10)
        W.Receive("Anna", msg("GEAR", anna, "MAGE", 60, t - 200, "1=11.0"))
        eq(G.Source(anna)[1][1], 10, "älterer Stand zählt nicht")
        W.Receive("Anna", msg("GEAR", anna, "MAGE", 60, t, "1=12.0"))
        eq(G.Source(anna)[1][1], 12)
        local bert = ns.Normalize("Bert")
        W.Receive("Anna", msg("GEAR", bert, "MAGE", 60, t, "1=13.0"))
        eq(G.Source(bert), nil, "Anna darf nicht für Bert melden")
        wear({ [1] = { 111, 0 } }); G.Snapshot()
        W.Receive("Anna", msg("GEAR", ns.Me(), "MAGE", 60, t, "1=14.0"))
        eq(G.Source(ns.Me())[1][1], 111, "eigener Stand bleibt")
        W.Receive("Ohne", msg("GEAR", ns.Normalize("Ohne"), "MAGE", 60, t, ""))
        eq(G.Source(ns.Normalize("Ohne")), nil, "leere Ausrüstung wird verworfen")
    end)

    test("Ausrüstung: Menüeintrag nur für Spieler, Fenster zeigt Plätze", function()
        local ctx = G.ContextName({ name = "Anna", server = "Realm" })
        eq(ctx, ns.Normalize("Anna-Realm"))
        eq(G.ContextName({}), nil); eq(G.ContextName(nil), nil)
        reset()
        local anna = ns.Normalize("Anna")
        W.Receive("Anna", msg("GEAR", anna, "MAGE", 60, GetServerTime(), "1=10.0,5=20.7"))
        local slots = G.Slots(anna)
        eq(#slots, #G.SLOTS); eq(slots[1].link, "item:10"); eq(slots[5].link, "item:20:7", "Verzauberung im Tooltip")
        eq(slots[2].id, nil, "leerer Platz")
        -- die Oberfläche (Theme, Skins) lädt der Testlauf nicht
        ns.Space = ns.Space or { window = 14 }
        local dialog, close, paint = ns.SkinDialog, ns.SkinClose, ns.Paint
        ns.SkinDialog, ns.SkinClose, ns.Paint = dialog or function() end, close or function() end, paint or function(r) return r end
        G.Show(anna)
        ns.SkinDialog, ns.SkinClose, ns.Paint = dialog, close, paint
        local asked
        for _, m in ipairs(W.sent) do if m.kind == "GEARQ" then asked = true end end
        eq(asked, true, "außer Reichweite: Nachfrage an die Gilde, auch bei altem Stand")
    end)

    test("Ausrüstung: geschützte Namen (Schlachtfeld) werden übergangen", function()
        reset()
        local old = issecretvalue
        issecretvalue = function(v) return v == "Geheim" end
        eq(G.ContextName({ name = "Geheim" }), nil)
        eq(G.ContextName({ name = "Anna", server = "Geheim" }), nil)
        local ok, err = pcall(G.Show, "Geheim")
        issecretvalue = old
        eq(ok, true, tostring(err))
        eq(#W.sent, 0, "keine Nachfrage mit geschütztem Namen")
    end)

    GetInventoryItemLink, UnitClass = oldLink, oldClass
end
