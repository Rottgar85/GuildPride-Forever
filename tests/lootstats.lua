-- Tests: Raid-Loot-Analyse (Raid/GuildPrideLootStats.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideLootStats.lua")
    local LS = ns.LootStats
    local DAY = 86400
    local SLOTS = { [1] = "INVTYPE_HEAD", [2] = "INVTYPE_HEAD", [3] = "INVTYPE_FINGER", [4] = "INVTYPE_FINGER", [5] = "INVTYPE_CHEST",
                    [6] = "INVTYPE_TRINKET" }
    local CLASS = { Anna = "PRIEST", Bert = "WARRIOR", Carl = "MAGE", Dora = "ROGUE" }
    local NOW = 1800000000

    local function opts(loot, dkp, att)
        return { loot = loot, dkp = dkp or {}, attendance = att or {}, class = function(n) return CLASS[n] end,
                 slot = function(id) return SLOTS[id] end }
    end
    local function raids(n, names, ago)
        local out = {}
        for i = 1, n do out["e" .. i] = { t = NOW - (ago or 0) - i * DAY, present = names } end
        return out
    end
    local function find(flags, kind, name)
        for _, f in ipairs(flags) do if f.kind == kind and f.name == name then return f end end
    end

    test("Loot-Analyse: Beute je Spieler, Slot, Klasse, Instanz und Zeitraum", function()
        local loot = {
            { t = NOW - 2 * DAY, who = "Anna", item = 1, q = 4, inst = "Geschmolzener Kern" },
            { t = NOW - 3 * DAY, who = "Anna", item = 5, q = 4, inst = "Geschmolzener Kern" },
            { t = NOW - 4 * DAY, who = "Bert", item = 3, q = 4, inst = "Onyxias Hort" },
            { t = NOW - 60 * DAY, who = "Carl", item = 6, q = 4, inst = "Geschmolzener Kern" },
            { t = NOW - 5 * DAY, who = "Carl", item = 99, q = 3 },
            "kaputt", { t = "x", who = "Anna", item = 1 }, { t = NOW - DAY, who = 5, item = 1 },
        }
        local r = LS.Analyze({ days = 30, now = NOW }, opts(loot))
        eq(r.total, 4)
        eq(r.players.Anna.n, 2); eq(r.players.Bert.n, 1); eq(r.players.Carl.n, 1)
        eq(r.bySlot.INVTYPE_HEAD, 1); eq(r.bySlot["-"], 1, "Unbekanntes Item: kein Ausrüstungsteil")
        eq(r.byClass.PRIEST, 2); eq(r.byInst["Geschmolzener Kern"], 2); eq(r.byInst["?"], 1)
        local all = LS.Analyze({ now = NOW }, opts(loot))
        eq(all.total, 5)
        local mc = LS.Analyze({ now = NOW, inst = "Geschmolzener Kern" }, opts(loot))
        eq(mc.total, 3); eq(mc.players.Bert, nil)
        eq(mc.insts["Onyxias Hort"], true, "Instanzliste ungefiltert für die Auswahl")
    end)

    test("Loot-Analyse: Anwesenheit und DKP – Stornos und Verfall zählen nicht", function()
        local dkp = {
            a = { d = -50, r = "Helm", t = NOW - DAY, n = { "Anna" } },
            b = { d = 10, r = "Boss", t = NOW - DAY, n = { "Anna", "Bert" } },
            c = { d = -30, r = "storniert", t = NOW - DAY, n = { "Bert" }, x = true },
            d = { d = -5, r = "Verfall", t = NOW - DAY, n = { "Bert" }, k = "decay" },
            e = "kaputt",
        }
        local r = LS.Analyze({ now = NOW }, opts({}, dkp, raids(4, { "Anna", "Bert" })))
        eq(r.raids, 4)
        eq(r.players.Anna.raids, 4)
        eq(r.players.Anna.spent, 50); eq(r.players.Anna.earned, 10)
        eq(r.players.Bert.spent, 0); eq(r.players.Bert.earned, 10)
        eq(r.dkpUsed, true)
    end)

    test("Loot-Analyse: Hinweise – viel über dem Schnitt, nichts bekommen, ohne DKP, Slot doppelt", function()
        local loot = {}
        local function give(who, item, n)
            for i = 1, n do loot[#loot + 1] = { t = NOW - i * 3600, who = who, item = item, q = 4, inst = "MC" } end
        end
        give("Anna", 5, 1); give("Anna", 1, 2); give("Anna", 6, 3)        -- 6 Teile, Kopf 2×, Schmuck 3×
        give("Bert", 3, 1); give("Carl", 4, 1)
        local att = raids(6, { "Anna", "Bert", "Carl", "Dora" })
        local dkp = { a = { d = -20, t = NOW - DAY, n = { "Bert" } } }
        local r = LS.Analyze({ now = NOW }, opts(loot, dkp, att))
        eq(find(r.flags, "high", "Anna") ~= nil, true, "6 bei 6 Raids gegen Median")
        eq(find(r.flags, "high", "Bert"), nil)
        eq(find(r.flags, "none", "Dora") ~= nil, true)
        eq(find(r.flags, "nodkp", "Anna") ~= nil, true); eq(find(r.flags, "nodkp", "Bert"), nil)
        local slots = {}
        for _, f in ipairs(r.flags) do if f.kind == "slot" then slots[f.slot] = f.n end end
        eq(slots.INVTYPE_HEAD, 2); eq(slots.INVTYPE_TRINKET, 3)
        eq(slots.INVTYPE_FINGER, nil, "zwei Ringe sind normal")
        for _, f in ipairs(r.flags) do eq(type(LS.FlagText(f)), "string") end
        -- ohne Anwesenheit keine Quoten-Hinweise
        local r2 = LS.Analyze({ now = NOW }, opts(loot, {}, {}))
        eq(find(r2.flags, "high", "Anna"), nil); eq(find(r2.flags, "nodkp", "Anna"), nil, "DKP nicht genutzt")
        local text = table.concat(LS.Lines(r2, "flags"), "\n")
        eq(text:find("Keine Anwesenheit", 1, true) ~= nil, true)
    end)

    test("Loot-Analyse: Ansichten und Bericht ohne Farbcodes, leere Daten", function()
        local loot = { { t = NOW - DAY, who = "Anna", item = 1, q = 4, inst = "MC" } }
        local r = LS.Analyze({ now = NOW }, opts(loot, {}, raids(2, { "Anna" })))
        for _, v in ipairs({ "players", "flags", "slots", "classes", "insts" }) do eq(#LS.Lines(r, v) >= 2, true, v) end
        local rep = LS.Report(r)
        eq(rep:find("|c", 1, true), nil); eq(rep:find("Anna", 1, true) ~= nil, true)
        local empty = LS.Analyze({ now = NOW }, opts({}, {}, {}))
        eq(empty.total, 0); eq(#empty.flags, 0)
        eq(table.concat(LS.Lines(empty, "players"), "\n"):find("keine Beute", 1, true) ~= nil, true)
    end)

    test("Loot-Analyse: nur für Offiziere, Schalter aus, Fenster, nichts wird verändert", function()
        local oldMotd, oldPrint, oldSwitch, oldCopy = CanEditMOTD, ns.Print, GuildPrideDB.lootStats, ns.ShowCopy
        local said, copied = {}, nil
        ns.ShowCopy = function(_, text) copied = text end
        ns.Print = function(m) said[#said + 1] = m end
        local ok, err = pcall(function()
            local loot = ns.GuildTable("loot")
            local before = #loot
            CanEditMOTD = function() return false end
            LS.Open(true)
            eq(said[#said]:find("Offiziere", 1, true) ~= nil, true)
            eq(LS.Window() == nil or not LS.Window():IsShown(), true)
            CanEditMOTD = function() return true end
            GuildPrideDB.lootStats = false
            LS.Open(true)
            eq(said[#said]:find("aus", 1, true) ~= nil, true)
            GuildPrideDB.lootStats = true
            LS.Open(true)
            eq(LS.Window():IsShown(), true)
            for _ = 1, 5 do LS.Window().view:GetScript("OnClick")() end
            eq(LS.State.view, "players")
            LS.Window().period:GetScript("OnClick")(); eq(LS.State.period, 2)
            LS.Window().inst:GetScript("OnClick")()
            LS.Window().report:GetScript("OnClick")()
            eq(type(copied), "string")
            eq(#ns.GuildTable("loot"), before, "Analyse schreibt nichts")
            LS.Window():Hide()
        end)
        CanEditMOTD, ns.Print, GuildPrideDB.lootStats, ns.ShowCopy = oldMotd, oldPrint, oldSwitch, oldCopy
        LS.State.view, LS.State.period, LS.State.inst = "players", 1, nil
        if not ok then error(err, 0) end
    end)
end
