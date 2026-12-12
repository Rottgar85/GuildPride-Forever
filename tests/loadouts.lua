-- Tests: Ausrüstungssets (Comfort/GuildPrideLoadouts.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideLoadouts.lua")
    local Lo, P = ns.Loadouts, ns.Planner

    local WORN = { [1] = "|Hitem:100:0|h[Helm]|h", [5] = "|Hitem:105:0|h[Brust]|h", [11] = "|Hitem:111:0|h[Ring A]|h",
                   [12] = "|Hitem:112:0|h[Ring B]|h", [16] = "|Hitem:116:0|h[Waffe]|h" }
    local function worn() local t = {}; for k, v in pairs(WORN) do t[k] = v end return t end
    local function lotest(name, fn)
        test(name, function()
            local old = { GuildPrideDB.loadoutData, GetInventoryItemLink, C_Item, InCombatLockdown, ns.Scales, ns.Print, ns.Wish,
                ns.DungeonData, GuildPrideDB.loadouts }
            GuildPrideDB.loadoutData, GuildPrideDB.loadouts = nil, true
            ns.StoreRecheck("loadoutData")
            Lo.ResetFound()
            local bag, equipped = {}, {}
            GetInventoryItemLink = function(_, slot) return WORN[slot] end
            C_Item = W.Item({ GetItemCount = function(id) return bag[id] or 0 end,
                EquipItemByName = function(item, slot) equipped[#equipped + 1] = { item = item, slot = slot } end })
            local said = {}
            ns.Print = function(m) said[#said + 1] = m end
            local ok, err = pcall(fn, { bag = bag, equipped = equipped, said = said })
            GuildPrideDB.loadoutData, GetInventoryItemLink, C_Item, InCombatLockdown, ns.Scales, ns.Print, ns.Wish,
                ns.DungeonData, GuildPrideDB.loadouts = unpack(old, 1, 9)
            ns.StoreRecheck("loadoutData")
            ns.ItemDropsReset()
            if Lo.Window() then Lo.Window():Hide() end
            Lo.State.set = nil
            if not ok then error(err, 0) end
        end)
    end

    lotest("Ausrüstungssets: anlegen, überschreiben, umbenennen, löschen, Grenze", function()
        eq((Lo.SaveCurrent("", "dps")), false)
        local ok, s = Lo.SaveCurrent("Raid", "tank", "Onyxia")
        eq(ok, true); eq(s.role, "tank"); eq(s.boss, "Onyxia"); eq(s.items[1].id, 100); eq(s.items[16].id, 116)
        eq(Lo.SaveCurrent("Raid", "heal"), true)
        eq(#Lo.Sets(), 1, "gleicher Name überschreibt"); eq(Lo.Sets()[1].role, "heal"); eq(Lo.Sets()[1].boss, "Onyxia")
        eq(Lo.SaveCurrent("Zwei", "x"), true); eq(Lo.Find("Zwei").role, "dps", "unbekannte Rolle → Schaden")
        eq(Lo.Rename("Zwei", "Raid"), false, "Name schon vergeben")
        eq(Lo.Rename("Zwei", "PvP-Set"), true); eq(Lo.Find("PvP-Set") ~= nil, true)
        eq(Lo.SetRole("PvP-Set", "pvp"), true); eq(Lo.SetRole("PvP-Set", "quatsch"), false)
        eq(Lo.SetBoss("PvP-Set", " "), true); eq(Lo.Find("PvP-Set").boss, nil)
        eq(Lo.Delete("PvP-Set"), true); eq(Lo.Delete("PvP-Set"), false)
        for i = 1, Lo.MAX_SETS do Lo.SaveCurrent("S" .. i) end
        eq(#Lo.Sets(), Lo.MAX_SETS)
        eq((Lo.SaveCurrent("Zu viel")), false)
        WORN = {}
        eq((Lo.SaveCurrent("Leer")), false, "ohne Ausrüstung kein Set")
        WORN = { [1] = "|Hitem:100:0|h[Helm]|h", [5] = "|Hitem:105:0|h[Brust]|h", [11] = "|Hitem:111:0|h[Ring A]|h",
                 [12] = "|Hitem:112:0|h[Ring B]|h", [16] = "|Hitem:116:0|h[Waffe]|h" }
    end)

    lotest("Ausrüstungssets: Vergleich mit der Ausrüstung – angelegt, in Taschen, fehlt, Ringe getauscht, Fortschritt", function(t)
        Lo.SaveCurrent("Ziel", "dps")
        local s = Lo.Find("Ziel")
        s.items[1] = { id = 200 }   -- anderer Helm, in der Tasche
        s.items[5] = { id = 205 }   -- Brust fehlt
        s.items[11], s.items[12] = { id = 112 }, { id = 111 }   -- Ringe vertauscht
        t.bag[200] = 1
        local c = Lo.Compare(s, worn())
        eq(c.total, 5); eq(c.ok, 1); eq(c.bags, 3); eq(c.missing, 1); eq(c.pct, 80)
        local st = {}
        for _, r in ipairs(c.slots) do st[r.slot] = r.state end
        eq(st[1], "bags"); eq(st[5], "missing"); eq(st[11], "bags"); eq(st[16], "ok"); eq(st[2], "empty")
        eq(Lo.Compare({ items = {} }, worn()).pct, 0)
    end)

    lotest("Ausrüstungssets: Scales-Wert je Rolle, Übersicht mehrerer Sets", function()
        local used = {}
        ns.Scales = { weights = { STR = 1 },
            Specs = { List = function() return { { key = "STR_DPS", weights = { STR = 2 } }, { key = "STR_TANK", weights = { STR = 3 } } } end },
            Compare = { ItemScore = function(_, w) used[#used + 1] = w; return 10 * (w.STR or 0) end } }
        Lo.SaveCurrent("Schaden", "dps"); Lo.SaveCurrent("Tank", "tank"); Lo.SaveCurrent("Heal", "heal")
        eq(Lo.Score(Lo.Find("Schaden")), 100, "5 Teile × 10 × 2")
        eq(Lo.Score(Lo.Find("Tank")), 150)
        eq(Lo.Score(Lo.Find("Heal")), 50, "ohne Heil-Spezialisierung: aktive Gewichte")
        local o = Lo.Overview(worn())
        eq(o[1].set.name, "Tank"); eq(o[3].set.name, "Heal")
        ns.Scales = nil
        eq(Lo.Score(Lo.Find("Tank")), nil, "ohne Scales kein Wert")
    end)

    lotest("Ausrüstungssets: Anlegen nur außerhalb des Kampfes und nur aus den Taschen", function(t)
        Lo.SaveCurrent("Ziel")
        local s = Lo.Find("Ziel")
        s.items[1] = { id = 200, link = "|Hitem:200|h[Neu]|h" }
        s.items[5] = { id = 205 }
        t.bag[200] = 1
        InCombatLockdown = function() return true end
        local ok = Lo.Equip(s, worn())
        eq(ok, false); eq(#t.equipped, 0)
        InCombatLockdown = function() return false end
        local ok2, done, missing = Lo.Equip(s, worn())
        eq(ok2, true); eq(done, 1); eq(missing, 1)
        eq(t.equipped[1].slot, 1); eq(t.equipped[1].item, "|Hitem:200|h[Neu]|h")
        C_Item = W.Item({ GetItemCount = function() return 0 end })
        eq((Lo.Equip(s, worn())), false, "ohne Anlege-Funktion nichts")
    end)

    lotest("Ausrüstungssets: fehlende Teile auf die Wunschliste, Fund wird einmal gemeldet", function(t)
        local wished = {}
        ns.Wish = { Set = function(id, p) if wished[id] then return false end wished[id] = p; return true end }
        Lo.SaveCurrent("Ziel")
        local s = Lo.Find("Ziel")
        s.items[5] = { id = 205, link = "[Brust]" }
        s.items[1] = { id = 201 }
        eq(Lo.WishMissing(s, worn()), 2); eq(wished[205], 1)
        eq(Lo.WishMissing(s, worn()), 0, "nicht doppelt")
        Lo.PrimeFound()
        eq(Lo.CheckFound(), 0)
        t.bag[205] = 1
        eq(Lo.CheckFound(), 1)
        eq(t.said[1]:find("Ziel", 1, true) ~= nil, true)
        eq(Lo.CheckFound(), 0, "nur einmal")
    end)

    lotest("Ausrüstungssets: Migration, Charakterwechsel, ungültige Daten", function()
        GuildPrideDB.loadoutData = { chars = { A = { sets = { { name = "ok", role = "x", items = { [1] = { id = 5 }, [4] = { id = 6 }, [2] = "x" } },
            { name = "" }, "kaputt" } }, B = "x" } }
        ns.StoreRecheck("loadoutData")
        local db = Lo.DB()
        eq(#db.chars.A.sets, 1); eq(db.chars.A.sets[1].role, "dps"); eq(db.chars.A.sets[1].items[4], nil, "Hemd fällt weg")
        eq(db.chars.A.sets[1].items[2], nil); eq(db.chars.B, nil)
        ns.StoreRecheck("loadoutData"); Lo.DB()
        eq(#db.chars.A.sets, 1, "wiederholbar")
        eq(#Lo.Sets("A"), 1); eq(#Lo.Sets(), 0, "eigener Charakter hat eigene Sets")
        local oldMe = W.me
        W.me = "A"
        local n = #Lo.Sets()
        W.me = oldMe
        eq(n, 1)
    end)

    lotest("Ausrüstungssets: Ziel im Dashboard, Boss-Quelle im Tagesplaner, abgeschaltet", function()
        ns.DungeonData = { { key = "dm", name = "Die Todesminen", bosses = { { 1, "Van Cleef", { 205 } } } } }
        ns.ItemDropsReset()
        Lo.SaveCurrent("Ziel")
        Lo.Find("Ziel").items[5] = { id = 205 }
        local row
        for _, r in ipairs(ns.Widgets.Rows()) do if r.key == "loadouts" then row = r end end
        eq(row.text, "Ausrüstungsziel: Ziel – 80 %")
        local found
        for _, e in ipairs(P.Collect({ now = GetServerTime(), me = { level = 60 } })) do if e.id == "loadout:205" then found = e end end
        eq(found ~= nil, true); eq(found.sub:find("Van Cleef", 1, true) ~= nil, true)
        GuildPrideDB.loadouts = false
        for _, r in ipairs(ns.Widgets.Rows()) do eq(r.key ~= "loadouts", true) end
        Lo.Open(true)
        eq(Lo.Window() == nil or not Lo.Window():IsShown(), true)
        GuildPrideDB.loadouts = true
        Lo.Open(true); Lo.State.set = "Ziel"; Lo.Refresh(); Lo.Open(false)
    end)
end
