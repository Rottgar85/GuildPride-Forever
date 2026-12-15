-- Tests: automatische Handwerksanfragen (Crafting/GuildPrideCraftReq.lua, …ReqUI.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Messenger then W.Load("GuildPrideMessenger.lua"); W.Load("GuildPrideMessengerUI.lua") end
    if not ns.Upgrades then
        if not ns.Dungeons then W.Load("GuildPrideDungeonData.lua"); W.Load("GuildPrideDungeons.lua") end
        W.Load("GuildPrideUpgrades.lua")
    end
    W.Load("GuildPrideCraftReq.lua")
    W.Load("GuildPrideCraftReqUI.lua")
    local R, M, AH, L = ns.CraftReq, ns.Messenger, ns.AH, ns.L
    local SEP = ns.SEP
    local RECIPE_BREAST, RECIPE_HELM, RECIPE_BELT = 111, 222, 333
    local ITEM = { [RECIPE_BREAST] = 5001, [RECIPE_HELM] = 5002, [RECIPE_BELT] = 5003 }
    local counter = 0
    local old = {}

    local function N(n) return ns.Normalize(n) end
    local function wipeTable(t) for k in pairs(t) do t[k] = nil end end
    local function fresh()
        wipeTable(ns.GuildTable("craftReqOwn")); wipeTable(ns.GuildTable("craftReqJobs"))
        wipeTable(ns.GuildTable("crafts")); wipeTable(ns.GuildTable("orders")); wipeTable(ns.GuildTable("orderTakes"))
        wipeTable(M.DB().convs); wipeTable(M.DB().outbox); wipeTable(M.DB().seen)
        GuildPrideDB.craftReqDone = nil
        GuildPrideDB.craftReqAuto, GuildPrideDB.craftReqReceive, GuildPrideDB.craftReqUpgrades = nil, nil, nil
        GuildPrideDB.craftReqEvery, GuildPrideDB.craftReqDays = nil, nil
        W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 }, { "Ohne", 3 } }
        W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
        W.sent = {}
    end
    -- Handwerker ins Verzeichnis: Beruf, Stufe, Rezepte
    local function Crafter(name, prof, level, ids)
        ns.GuildTable("crafts")[N(name)] = { v = 1, profs = { { n = prof, l = level, m = 300 } }, rec = { [prof] = ids } }
    end
    -- Nachrichten des Messengers aus W.sent: { target, text }
    local function messages()
        local out = {}
        for _, x in ipairs(W.sent) do
            if x.kind == "NMS" or x.kind == "NMR" then
                local f = { strsplit(SEP, x.msg:match("^%u+:(.*)$")) }
                out[#out + 1] = { kind = x.kind, target = x.target, id = f[1], to = f[2], text = f[4] or "" }
            end
        end
        return out
    end
    local function markOf(text) return text:match("{HW1:([%w:]+)}") end
    local function receive(sender, mark, text)
        counter = counter + 1
        local me = ns.MainOf(ns.Me())
        W.Receive(sender, "NMS:hw" .. counter .. "x" .. SEP .. me .. SEP .. W.server .. SEP .. (text or "Text") .. " {HW1:" .. mark .. "}")
    end
    local function setup()
        old = { C_Item = C_Item, C_TradeSkillUI = C_TradeSkillUI, Check = ns.Upgrades.Check, Context = ns.Upgrades.Context, Print = ns.Print }
        C_Item = W.Item({ GetItemInfoInstant = function(id) return id, "Armor", "Plate", "INVTYPE_CHEST" end })
        C_TradeSkillUI = { GetRecipeSchematic = function(id) return { outputItemID = ITEM[id] } end }
        ns.Upgrades.Context = function() return { level = 40 } end
        ns.Upgrades.Check = function(id)
            local hits = { [5001] = { slot = 5, delta = 30, pct = 40 }, [5002] = { slot = 1, delta = 12, pct = 15 },
                           [5003] = { slot = 6, delta = 3, pct = 4, soon = true } }
            return hits[id], false
        end
        ns.Print = function() end
    end
    local function restore()
        C_Item, C_TradeSkillUI, ns.Upgrades.Check, ns.Upgrades.Context, ns.Print = old.C_Item, old.C_TradeSkillUI, old.Check, old.Context, old.Print
    end

    test("Handwerksanfragen: nur echte Verbesserungen, nur Handwerker mit Rezept und Beruf, Gildenauftrag + Nachricht", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST, RECIPE_HELM })
            Crafter("Bert", "Schmiedekunst", 250, { RECIPE_BREAST })
            Crafter("Carl", "Schneiderei", 0, { RECIPE_BREAST })              -- Beruf nicht mehr gelernt: keine Anfrage
            Crafter("Ohne", "Schmiedekunst", 300, { RECIPE_BELT })            -- Item erst später tragbar (soon)
            Crafter("Fremd", "Schmiedekunst", 300, { RECIPE_BREAST })         -- nicht in der Gilde
            Crafter("Tester", "Schmiedekunst", 300, { RECIPE_BREAST })        -- ich selbst
            GuildPrideDB.craftReqEvery = 5
            eq(R.OnLevelUp(40), true, "Stufe 40 ist ein Vielfaches von 5")
            W.Advance(11); W.Advance(1); W.Advance(1); W.Advance(1); W.Advance(1); W.Advance(1)
            local own = R.OwnList()
            eq(#own, 2, "Brustplatte und Helm, nicht der Gürtel")
            local byItem = {}
            for _, e in ipairs(own) do byItem[e.rec.item] = e end
            eq(byItem[5001] ~= nil and byItem[5002] ~= nil, true)
            eq(byItem[5001].rec.st, "open")
            -- Anna und Bert für die Brustplatte, nur Anna für den Helm; Carl nie
            local to = {}
            for _, m in ipairs(messages()) do
                local mark = markOf(m.text)
                if mark and mark:find("^Q:") and m.kind == "NMS" then to[#to + 1] = ns.Normalize(m.target or "?") .. "|" .. mark:match("^Q:%w+:(%d+)") end
            end
            table.sort(to)
            eq(table.concat(to, ","), N("Anna") .. "|5001," .. N("Anna") .. "|5002," .. N("Bert") .. "|5001")
            -- der Auftrag steht in den Gildenaufträgen
            local orders = AH.Orders()
            eq(#orders, 2); eq(orders[1].mine, true)
            eq(orders[1].req ~= nil, true, "Zustand für die Statusspalte")
            -- gleiche Stufe noch einmal: keine Doppelten
            GuildPrideDB.craftReqDone = nil
            W.sent = {}
            R.OnLevelUp(40); W.Advance(11); W.Advance(1); W.Advance(1)
            eq(#R.OwnList(), 2, "keine doppelten Anfragen")
            eq(#messages(), 0, "auch keine neuen Nachrichten")
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: Gegenstände, die beim Aufheben gebunden sind, werden nie angefragt", function()
        fresh(); setup()
        local ok, err = pcall(function()
            C_Item = W.Item({ GetItemInfoInstant = function(id) return id, "Armor", "Plate", "INVTYPE_CHEST" end,
                GetItemInfo = function(id)
                    local bind = id == 5001 and 1 or 2   -- Brustplatte BoP, Helm BoE
                    return "Item" .. id, "|Hitem:" .. id .. "|h[Item" .. id .. "]|h", 2, 40, 1, "", "", 1, "", 0, 0, 0, 0, bind
                end })
            eq(R.IsSoulbound(5001), true); eq(R.IsSoulbound(5002), false)
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST, RECIPE_HELM })
            GuildPrideDB.craftReqEvery = 5
            R.OnLevelUp(40)
            local own = R.OwnList()
            eq(#own, 1, "nur der Helm")
            eq(own[1].rec.item, 5002)
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: jeder Handwerker mit dem Rezept bekommt die Anfrage persönlich (nicht nur acht)", function()
        fresh(); setup()
        local ok, err = pcall(function()
            local names = {}
            for i = 1, 14 do names[i] = "Hand" .. i end
            local roster = { { "Tester", 3 } }
            for _, n in ipairs(names) do roster[#roster + 1] = { n, 3 } end
            W.roster = roster; W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
            local crafters = {}
            for _, n in ipairs(names) do
                Crafter(n, "Schmiedekunst", 300, { RECIPE_BREAST })
                crafters[#crafters + 1] = { name = N(n), main = ns.MainOf(N(n)), prof = "Schmiedekunst", level = 300, recipe = RECIPE_BREAST }
            end
            W.sent = {}
            local order = R.Create({ item = 5001, hit = { slot = 5 }, crafters = crafters }, 40)
            eq(order ~= nil, true)
            local n = 0
            for _, m in ipairs(messages()) do if m.kind == "NMS" and (markOf(m.text) or ""):find("^Q:") then n = n + 1 end end
            eq(n, 14, "alle 14 persönlich angeschrieben")
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: Schalter, Stufen-Takt und Ausschluss eigener Twinks", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST })
            GuildPrideDB.craftReqAuto = false
            eq(R.OnLevelUp(40), false, "aus: nichts")
            GuildPrideDB.craftReqAuto = nil
            eq(R.OnLevelUp(41), false, "nicht jede Stufe")
            eq(R.OnLevelUp(5), false, "unter Stufe 10")
            GuildPrideDB.craftReqEvery = 1
            eq(R.OnLevelUp(41), true, "jede Stufe, wenn so gewählt")
            -- Annas Charakter gehört zu meinem Main: keine Anfrage an mich selbst
            local oldMain = ns.MainOf
            ns.MainOf = function(n) if n == N("Anna") or n == ns.Me() then return "Hauptmann" end return oldMain(n) end
            GuildPrideDB.craftReqDone = nil
            W.Advance(11); W.Advance(1); W.Advance(1)
            local before = #R.OwnList()
            wipeTable(ns.GuildTable("craftReqOwn")); wipeTable(ns.GuildTable("orders"))
            R.OnLevelUp(42); W.Advance(11); W.Advance(1); W.Advance(1)
            ns.MainOf = oldMain
            eq(#R.OwnList(), 0, "Twink-Handwerker zählt nicht (vorher " .. before .. ")")
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: Annahme – der Besitzer vergibt nur einmal, der Zweite bekommt „vergeben“", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST })
            Crafter("Bert", "Schmiedekunst", 250, { RECIPE_BREAST })
            local order = R.Create({ item = 5001, hit = { slot = 5 }, crafters = {
                { name = N("Anna"), main = ns.MainOf(N("Anna")), prof = "Schmiedekunst", level = 300, recipe = RECIPE_BREAST },
                { name = N("Bert"), main = ns.MainOf(N("Bert")), prof = "Schmiedekunst", level = 250, recipe = RECIPE_BREAST } } }, 40)
            eq(order ~= nil, true)
            local oid = order.id
            W.sent = {}
            receive("Bert", "A:" .. oid)
            local rec = R.Own()[oid]
            eq(rec.st, "accepted"); eq(rec.by, N("Bert"))
            eq(AH.Orders()[1].by, N("Bert"), "im Gildenauftrag eingetragen")
            local sentMarks = {}
            for _, m in ipairs(messages()) do sentMarks[#sentMarks + 1] = ns.Normalize(m.target or "?") .. ":" .. (markOf(m.text) or "") end
            local joined = table.concat(sentMarks, " ")
            eq(joined:find(N("Bert") .. ":Y:" .. oid, 1, true) ~= nil, true, "Bert bekommt die Bestätigung")
            eq(joined:find(N("Anna") .. ":C:" .. oid .. ":t", 1, true) ~= nil, true, "Anna erfährt: schon vergeben")
            -- Anna war schneller unterwegs: ihre Annahme kommt zu spät
            W.sent = {}
            receive("Anna", "A:" .. oid)
            eq(rec.by, N("Bert"), "bleibt bei Bert")
            local sentToAnna
            for _, m in ipairs(messages()) do if markOf(m.text) == "N:" .. oid then sentToAnna = m end end
            eq(sentToAnna ~= nil, true, "Anna bekommt ein Nein")
            -- Bert wiederholt: dieselbe Bestätigung, kein Doppeltes
            receive("Bert", "A:" .. oid)
            eq(rec.st, "accepted")
            -- unbekannter Auftrag: Nein, kein Fehler
            W.sent = {}
            receive("Anna", "A:zzzz9")
            local nein = 0
            for _, m in ipairs(messages()) do if m.kind == "NMS" and markOf(m.text) == "N:zzzz9" then nein = nein + 1 end end
            eq(nein, 1, "ein Nein, kein Fehler")
            -- Zustände: in Arbeit, fertig – nur vom Hersteller
            receive("Anna", "S:" .. oid .. ":d")
            eq(rec.st, "accepted", "Anna ist nicht zuständig")
            receive("Bert", "S:" .. oid .. ":w"); eq(rec.st, "working")
            receive("Bert", "S:" .. oid .. ":d"); eq(rec.st, "done")
            eq(#AH.Orders(), 0, "fertig: Gildenauftrag verschwindet")
            eq(R.StateText("done", true), L["Fertiggestellt"])
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: Ablehnen, alle lehnen ab, Abgeben macht den Auftrag wieder frei", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST })
            Crafter("Bert", "Schmiedekunst", 250, { RECIPE_BREAST })
            local order = R.Create({ item = 5001, hit = { slot = 5 }, crafters = {
                { name = N("Anna"), main = ns.MainOf(N("Anna")), prof = "Schmiedekunst", level = 300, recipe = RECIPE_BREAST },
                { name = N("Bert"), main = ns.MainOf(N("Bert")), prof = "Schmiedekunst", level = 250, recipe = RECIPE_BREAST } } }, 40)
            local oid, rec = order.id, R.Own()[order.id]
            receive("Anna", "D:" .. oid)
            eq(rec.st, "open", "Bert kann noch")
            receive("Bert", "D:" .. oid)
            eq(rec.st, "declined", "alle haben abgelehnt")
            eq(#AH.Orders(), 1, "Gildenauftrag bleibt für alle Hersteller")
            -- Anna überlegt es sich anders und nimmt an
            receive("Anna", "A:" .. oid)
            eq(rec.st, "accepted"); eq(rec.byMain, ns.MainOf(N("Anna")))
            -- Anna gibt wieder ab
            receive("Anna", "S:" .. oid .. ":g")
            eq(rec.st, "open"); eq(rec.by, nil); eq(AH.Orders()[1].by, nil)
            -- Besitzer löscht den Auftrag: Anfrage abgebrochen
            AH.RemoveOrder(oid)
            eq(rec.st, "cancelled")
            eq(R.StateText("cancelled", true), L["Abgebrochen"])
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: Frist – offene Anfragen schließen sich nach den eingestellten Tagen", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST })
            local order = R.Create({ item = 5001, hit = { slot = 5 }, crafters = {
                { name = N("Anna"), main = ns.MainOf(N("Anna")), prof = "Schmiedekunst", level = 300, recipe = RECIPE_BREAST } } }, 40)
            local rec = R.Own()[order.id]
            R.Expire(W.server + 2 * 86400); eq(rec.st, "open", "nach 2 Tagen noch offen")
            R.Expire(W.server + 4 * 86400); eq(rec.st, "cancelled", "nach 3 Tagen geschlossen")
            eq(#AH.Orders(), 0)
            -- 0 Tage = nie
            local o2 = R.Create({ item = 5002, hit = { slot = 1 }, crafters = {
                { name = N("Anna"), main = ns.MainOf(N("Anna")), prof = "Schmiedekunst", level = 300, recipe = RECIPE_HELM } } }, 40)
            GuildPrideDB.craftReqDays = 0
            R.Expire(W.server + 20 * 86400)
            eq(R.Own()[o2.id].st, "open", "nie schließen")
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: der Handwerker – prüft Rezept, keine Doppelten, Annehmen, Ablehnen, fertig melden", function()
        fresh(); setup()
        local ok, err = pcall(function()
            local me = N("Tester")
            Crafter("Tester", "Schmiedekunst", 300, { RECIPE_BREAST })
            local popped
            local oldPop = R.onNew
            R.onNew = function(key, job) popped = job end
            -- Anna fragt: ich kann das Rezept
            receive("Anna", "Q:ab12:5001:" .. RECIPE_BREAST .. ":40")
            local jobs = R.JobList()
            eq(#jobs, 1); eq(jobs[1].job.st, "new"); eq(jobs[1].job.prof, "Schmiedekunst")
            eq(popped and popped.item, 5001, "Hinweis wird gezeigt")
            -- derselbe Auftrag noch einmal (z. B. nachgeliefert): keine zweite Anfrage
            receive("Anna", "Q:ab12:5001:" .. RECIPE_BREAST .. ":40")
            eq(#R.JobList(), 1)
            -- Rezept, das ich nicht kann, oder falscher Gegenstand: still verworfen
            receive("Anna", "Q:cd34:5002:" .. RECIPE_HELM .. ":40"); eq(#R.JobList(), 1, "Rezept unbekannt")
            receive("Anna", "Q:ef56:5002:" .. RECIPE_BREAST .. ":40"); eq(#R.JobList(), 1, "Rezept passt nicht zum Gegenstand")
            receive("Anna", "Q:!!:5002:" .. RECIPE_BREAST .. ":40"); eq(#R.JobList(), 1, "ungültiger Auftrag")
            receive("Ohne", "Q:gh78:5001:" .. RECIPE_BREAST .. ":40"); eq(#R.JobList(), 2, "auch Mitglieder ohne Besonderheit dürfen fragen")
            -- Empfang aus
            GuildPrideDB.craftReqReceive = false
            receive("Bert", "Q:ij90:5001:" .. RECIPE_BREAST .. ":40"); eq(#R.JobList(), 2, "Empfang aus")
            GuildPrideDB.craftReqReceive = nil
            -- Annehmen: wartet auf den Besitzer
            local key
            for _, e in ipairs(R.JobList()) do if e.job.oid == "ab12" then key = e.key end end
            W.sent = {}
            eq(R.Accept(key), true)
            eq(R.Jobs()[key].st, "asking")
            local mark
            for _, m in ipairs(messages()) do mark = markOf(m.text) or mark end
            eq(mark, "A:ab12")
            eq((R.Accept(key)), false, "nicht zweimal")
            -- Bestätigung vom Besitzer
            receive("Anna", "Y:ab12")
            eq(R.Jobs()[key].st, "accepted")
            -- in Arbeit, fertig
            eq(R.Report(key, "working"), true); eq(R.Jobs()[key].st, "working")
            eq(R.Report(key, "done"), true); eq(R.Jobs()[key].st, "done")
            eq(R.Report(key, "give"), false, "fertig bleibt fertig")
            -- Ablehnen
            local key2
            for _, e in ipairs(R.JobList()) do if e.job.oid == "gh78" then key2 = e.key end end
            eq(R.Decline(key2), true); eq(R.Jobs()[key2].st, "declined")
            -- „vergeben“ nach dem Annehmen
            receive("Anna", "Q:kl12:5001:" .. RECIPE_BREAST .. ":40")
            local key3
            for _, e in ipairs(R.JobList()) do if e.job.oid == "kl12" then key3 = e.key end end
            R.Accept(key3)
            receive("Anna", "N:kl12")
            eq(R.Jobs()[key3].st, "taken"); eq(R.StateText("taken", false), L["Abgebrochen"])
            R.onNew = oldPop
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: offline-Handwerker bekommen die Anfrage über den Messenger (NMR), Text bleibt lesbar", function()
        fresh(); setup()
        local ok, err = pcall(function()
            W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3, 60, false }, { "Bert", 3 } }
            W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST })
            W.sent = {}
            R.Create({ item = 5001, hit = { slot = 5 }, crafters = {
                { name = N("Anna"), main = ns.MainOf(N("Anna")), prof = "Schmiedekunst", level = 300, recipe = RECIPE_BREAST } } }, 40)
            local stored
            for _, m in ipairs(messages()) do if m.kind == "NMR" then stored = m end end
            eq(stored ~= nil, true, "für den Offline-Handwerker aufbewahren lassen")
            eq(#M.Conv(ns.MainOf(N("Anna"))), 0, "kein Steuertext im eigenen Verlauf")
            -- Anzeige: Steuerzeichen weg, übersetzt
            local shown = M.Shown("Irgendwas {HW1:Q:ab12:5001:111:40}", "Anna")
            eq(shown:find("{HW1", 1, true), nil)
            eq(shown:find("40", 1, true) ~= nil, true)
            eq(M.Shown("Hallo {HW1:S:ab12:w}", "Anna"), "Hallo", "andere Steuerarten ohne Marke")
            eq(M.Shown("Normaler Text", "Anna"), "Normaler Text")
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: klassisches Annehmen in den Gildenaufträgen gilt auch für die Anfrage", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Anna", "Schmiedekunst", 300, { RECIPE_BREAST })
            local order = R.Create({ item = 5001, hit = { slot = 5 }, crafters = {
                { name = N("Anna"), main = ns.MainOf(N("Anna")), prof = "Schmiedekunst", level = 300, recipe = RECIPE_BREAST } } }, 40)
            local rec = R.Own()[order.id]
            -- Carl nimmt den Auftrag im Fenster Gildenaufträge an (ORA)
            W.Receive("Carl", "ORA:" .. ns.Me() .. SEP .. order.id .. SEP .. "1")
            eq(rec.st, "accepted"); eq(rec.by, N("Carl"))
            -- Anna kommt zu spät
            receive("Anna", "A:" .. order.id)
            eq(rec.by, N("Carl"))
            W.Receive("Carl", "ORA:" .. ns.Me() .. SEP .. order.id .. SEP .. "0")
            eq(rec.st, "open")
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: Fenster und Hinweis öffnen ohne Fehler", function()
        fresh(); setup()
        local ok, err = pcall(function()
            Crafter("Tester", "Schmiedekunst", 300, { RECIPE_BREAST })
            receive("Anna", "Q:win1:5001:" .. RECIPE_BREAST .. ":40")
            R.Open(true)
            eq(R.Window() ~= nil, true)
            R.Refresh()
            eq(#R.Window().lines, 1)
            R.Open(false)
        end)
        restore()
        eq(ok, true, tostring(err))
    end)

    test("Handwerksanfragen: privater Auftrag wird nie an die Gilde gesendet, bleibt aber in der eigenen Liste", function()
        local o = AH.AddOrder("2870", 1, true)
        W.sent = {}
        AH.AddOrder("2871", 1)
        local ord
        for _, m in ipairs(W.sent) do if m.kind == "ORD" then ord = m end end
        eq(ord ~= nil, true, "Sendung")
        local txt = table.concat(ord, "|") .. tostring(ord.payload or "")
        eq(txt:find(o.id, 1, true) == nil, true, "privater Auftrag nicht gesendet")
        local seen = false
        for _, x in ipairs(AH.Orders()) do if x.id == o.id then seen = true end end
        eq(seen, true, "für mich sichtbar")
        W.sent = {}
        eq(AH.SetOrderPrivate(o.id, false), true)
        eq(AH.SetOrderPrivate(o.id, false), false)
        AH.RemoveOrder(o.id)
    end)

    test("Handwerksanfragen: Befehle stufen und tage", function()
        fresh()
        local said = {}
        local oldPrint = ns.Print
        ns.Print = function(t) said[#said + 1] = t end
        local ok, err = pcall(function()
            SlashCmdList.GUILDPRIDE("handwerksanfragen stufen 10")
            eq(R.Every(), 10)
            SlashCmdList.GUILDPRIDE("handwerksanfragen stufen 99")
            eq(R.Every(), 10, "ungültig: bleibt")
            SlashCmdList.GUILDPRIDE("handwerksanfragen tage 7")
            eq(R.Days(), 7)
            SlashCmdList.GUILDPRIDE("handwerksanfragen tage 0")
            eq(R.Days(), 0)
            GuildPrideDB.craftReqEvery, GuildPrideDB.craftReqDays = nil, nil
            eq(R.Every(), 5); eq(R.Days(), 3, "Standardwerte")
        end)
        ns.Print = oldPrint
        eq(ok, true, tostring(err))
    end)
end
