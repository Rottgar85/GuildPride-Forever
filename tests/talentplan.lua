-- Tests: Talentplaner (Talents/) – aus tests/run.lua
-- Nachgestellt ist WoW Forever 1.60.1: ein C_Traits-Baum je Klasse, drei Talentbäume als Knotengruppen,
-- Reihen-Sperre als Bedingung (spentAmountRequired), Voraussetzung als Kante; Talentfenster
-- PlayerSpellsFrame.TalentsFrame mit Knöpfen (GetNodeID) wie in Blizzards Forever-Code.
return function(test, eq, W, ns)
    local NAMES = { "C_Traits", "C_ClassTalents", "C_SpecializationInfo", "C_Spell", "UnitClass", "UnitLevel", "PlayerSpellsFrame" }
    local env

    -- Baum: Waffen (11), Furor (12), Schutz (13); Knoten { Gruppe, x, y, max, Bedingungen, Kanten }
    local NODES = {
        [101] = { 11, 100, 100, 5 },
        [102] = { 11, 200, 100, 3, nil, { { targetNode = 104, type = 3 } } },
        [103] = { 11, 100, 200, 5, { 900 } },
        [104] = { 11, 200, 200, 2, { 900 } },
        [105] = { 11, 100, 300, 1, { 901 } },
        [201] = { 12, 1000, 100, 5 },
        [202] = { 12, 1000, 200, 3, { 902 } },
        [301] = { 13, 2000, 100, 5 },
    }
    local NAME = { [101] = "Taktiker", [102] = "Verbessertes Heldenhaftes", [103] = "Abgrund", [104] = "Tiefe Wunden",
                   [105] = "Weitreichend", [201] = "Grausamkeit", [202] = "Wutanfall", [301] = "Schildmeister" }

    local function install()
        env = { config = 77, ranks = {}, free = 10, level = 40, class = "WARRIOR" }
        rawset(_G, "UnitClass", function() return "Krieger", env.class end)
        rawset(_G, "UnitLevel", function() return env.level end)
        rawset(_G, "C_SpecializationInfo", {})
        rawset(_G, "C_ClassTalents", { GetActiveConfigID = function() return env.config end })
        rawset(_G, "C_Spell", { GetSpellName = function(id) return NAME[id - 5000] end, GetSpellTexture = function() return 1234 end })
        rawset(_G, "C_Traits", {
            GetConfigInfo = function(c) return (c == 77 or c == 78) and { treeIDs = { 500 } } or nil end,
            GetGroupDisplayInfoByTreeID = function(t)
                return t == 500 and { { groupID = 12, orderIndex = 2, displayName = "Furor" }, { groupID = 11, orderIndex = 1, displayName = "Waffen" },
                                      { groupID = 13, orderIndex = 3, displayName = "Schutz" } } or nil
            end,
            GetTreeNodes = function(t)
                if t ~= 500 then return nil end
                local ids = {}
                for id in pairs(NODES) do ids[#ids + 1] = id end
                table.sort(ids)
                ids[#ids + 1] = 999   -- unsichtbarer Knoten
                return ids
            end,
            GetNodeInfo = function(config, id)
                local n = NODES[id]
                if id == 999 then return { ID = 999, isVisible = false, groupIDs = { 11 }, maxRanks = 1 } end
                if not n then return { ID = 0 } end
                local ranks = config == 78 and (env.ranks2 or {}) or env.ranks
                return { ID = id, posX = n[2], posY = n[3], maxRanks = n[4], groupIDs = { n[1] }, entryIDs = { id + 1000 },
                         conditionIDs = n[5] or {}, visibleEdges = n[6] or {}, isVisible = true, ranksPurchased = ranks[id] or 0, type = 0 }
            end,
            GetEntryInfo = function(_, entry) return { definitionID = entry + 1000, conditionIDs = {} } end,
            GetDefinitionInfo = function(def) return { spellID = def - 2000 + 5000 - 0 } end,
            GetConditionInfo = function(_, cid)
                local need = ({ [900] = 5, [901] = 10, [902] = 5 })[cid]
                return need and { isGate = true, spentAmountRequired = need, traitCurrencyID = 1 } or nil
            end,
            GetNodeCost = function() return { { ID = 1, amount = 1 } } end,
            GetTreeCurrencyInfo = function()
                local spent = 0
                for _, r in pairs(env.ranks) do spent = spent + r end
                return { { traitCurrencyID = 1, quantity = env.free, spent = spent, maxQuantity = 51 } }
            end,
            GetTreeHash = function() return { 1, 2, 3 } end,
        })
    end
    -- Definition: spellID = Knoten + 5000 (entry = Knoten + 1000, definition = Knoten + 2000)
    local function run(name, fn)
        test(name, function()
            local old = {}
            for _, k in ipairs(NAMES) do old[k] = rawget(_G, k) end
            local oldMe = ns.Me
            install()
            GuildPrideDB.talentData, GuildPrideDB.talentPlans = nil, nil
            ns.StoreRecheck("talentData"); ns.StoreRecheck("talentPlans")
            local ok, err = pcall(fn)
            for _, k in ipairs(NAMES) do rawset(_G, k, old[k]) end
            ns.Me = oldMe
            if not ok then error(err, 0) end
        end)
    end

    install()
    W.Load("GuildPrideModules.lua")
    W.Load("GuildPrideTalentData.lua")
    W.Load("GuildPrideTalentBuilds.lua")
    W.Load("GuildPrideTalentMarks.lua")
    W.Load("GuildPrideTalentPlanner.lua")
    local TP = ns.TalentPlan
    local D, B, M = TP.Data, TP.Builds, TP.Marks

    run("Talentplaner: Daten kommen aus dem Client (Bäume, Reihen, Sperren, Voraussetzungen, Namen)", function()
        local c = D.Read()
        eq(c ~= nil, true)
        eq(#c.trees, 3); eq(c.trees[1].name, "Waffen", "Reihenfolge nach orderIndex"); eq(c.trees[2].name, "Furor")
        eq(c.nodes[999], nil, "unsichtbare Knoten fehlen")
        eq(c.nodes[101].tree, 1); eq(c.nodes[201].tree, 2); eq(c.nodes[301].tree, 3)
        eq(c.nodes[101].row, 1); eq(c.nodes[103].row, 2); eq(c.nodes[105].row, 3)
        eq(c.nodes[101].col, 1); eq(c.nodes[102].col, 2)
        eq(c.nodes[103].req, 5); eq(c.nodes[105].req, 10); eq(c.nodes[101].req, 0)
        eq(#c.nodes[104].pre, 1); eq(c.nodes[104].pre[1][1], 102); eq(c.nodes[104].pre[1][2], "all")
        eq(c.nodes[101].name, "Taktiker"); eq(c.nodes[101].max, 5)
        eq(D.MaxPoints(c), 51); eq(c.hash, "1.2.3"); eq(c.class, "WARRIOR")
        eq(GuildPrideDB.talentData.classes.WARRIOR ~= nil, true, "gespeichert")
    end)

    -- So verhält sich der echte Client: Die Sperre nennt nur die NOCH fehlenden Punkte, und maxQuantity
    -- sind die bisher verdienten Punkte, nicht die Höchstzahl
    run("Talentplaner: Reihen-Sperre 5 je Reihe und 51 Punkte, auch wenn schon Punkte verteilt sind", function()
        local T = C_Traits
        T.GetConditionInfo = function() return { isGate = true, spentAmountRequired = 0, traitCurrencyID = 1 } end
        T.GetTreeCurrencyInfo = function() return { { traitCurrencyID = 1, quantity = 0, spent = 31, maxQuantity = 31 } } end
        local c = D.Read()
        eq(c.nodes[101].req, 0); eq(c.nodes[103].req, 5); eq(c.nodes[105].req, 10); eq(c.nodes[202].req, 5)
        eq(D.MaxPoints(c), 51)
    end)

    run("Talentplaner: leicht versetzte Knoten bleiben in ihrer Reihe, leere Spalten bleiben frei", function()
        local a, b = NODES[102], NODES[105]
        NODES[102] = { 11, 300, 90, 3 }                 -- etwas höher als die Nachbarn, Spalte 2 bleibt leer
        NODES[105] = { 11, 100, 300, 1 }
        local ok, err = pcall(function()
            local c = D.Read()
            eq(c.nodes[102].row, 1); eq(c.nodes[103].row, 2); eq(c.nodes[105].row, 3)
            eq(c.nodes[101].col, 1); eq(c.nodes[104].col, 2); eq(c.nodes[102].col, 3)
            eq(c.cols[1], 4, "vier Spalten wie im Talentfenster")
        end)
        NODES[102], NODES[105] = a, b
        if not ok then error(err, 0) end
    end)

    run("Talentplaner: ohne Talentsatz keine Daten und ein klarer Grund", function()
        env.config = nil
        local c, why = D.Read()
        eq(c, nil); eq(type(why), "string")
        eq(D.For("WARRIOR"), nil)
        eq(M.Status().why ~= nil, true, "Markierung sagt, warum nicht")
    end)

    run("Talentplaner: Build anlegen, speichern, nach /reload wieder da, Ziel wechseln", function()
        D.Read()
        local id = B.New("PvE DPS")
        eq(id, "b1"); eq(B.Mine().active, "b1", "erster Build wird Ziel")
        local d = B.Draft(B.Mine().builds[id])
        local c = D.For("WARRIOR")
        for _ = 1, 5 do eq((B.AddPoint(c, d, 101, 51)), true) end
        eq(B.Save(id, d), true)
        local id2 = B.New("PvE DPS")
        eq(B.Mine().builds[id2].name, "PvE DPS (2)", "Name eindeutig")
        eq(B.SetActive(id2), true); eq(B.Active().name, "PvE DPS (2)")
        -- /reload: Speicher neu prüfen (Migration läuft erneut, nichts geht verloren)
        ns.StoreRecheck("talentPlans"); ns.StoreRecheck("talentData")
        local ch = B.Mine()
        eq(ch.builds.b1.ranks[101], 5); eq(#ch.builds.b1.order, 5); eq(ch.active, "b2")
        eq(B.Rename("b1", "Raid"), true); eq(ch.builds.b1.name, "Raid")
        local copy = B.Copy("b1"); eq(ch.builds[copy].ranks[101], 5); eq(ch.builds[copy].name, "Raid (Kopie)")
        eq(B.Delete("b2"), true); eq(ch.active, nil, "gelöschtes Ziel ist kein Ziel mehr")
    end)

    run("Talentplaner: Regeln beim Verteilen – Höchstrang, Reihen-Sperre, Voraussetzung, Punkte", function()
        local c = D.Read()
        local d = { ranks = {}, order = {} }
        local ok, why = B.AddPoint(c, d, 103, 51)
        eq(ok, false); eq(why:find("5", 1, true) ~= nil, true, "Reihe 2 braucht 5 Punkte")
        for _ = 1, 5 do B.AddPoint(c, d, 101, 51) end
        eq((B.AddPoint(c, d, 101, 51)), false, "Höchstrang")
        eq((B.AddPoint(c, d, 103, 51)), true, "jetzt frei")
        eq((B.AddPoint(c, d, 104, 51)), false, "Voraussetzung fehlt")
        for _ = 1, 3 do B.AddPoint(c, d, 102, 51) end
        eq((B.AddPoint(c, d, 104, 51)), true)
        -- Zurücknehmen: 102 hält 104, 101 hält die Reihen-Sperre
        eq((B.RemovePoint(c, d, 102)), false, "104 hängt an 102")
        eq((B.RemovePoint(c, d, 104)), true)
        eq((B.RemovePoint(c, d, 102)), true)
        eq((B.RemovePoint(c, d, 101)), true, "noch 5 Punkte über Reihe 2 (4 + 2)")
        eq((B.RemovePoint(c, d, 101)), true, "4 Punkte in Reihe 1 reichen nicht mehr? 3 + 2 = 5 ok")
        eq((B.RemovePoint(c, d, 101)), false, "Reihe 2 braucht 5 darüber")
        eq(B.OrderFits(d.ranks, d.order), true, "Reihenfolge passt immer zu den Rängen")
        -- Budget
        local e = { ranks = {}, order = {} }
        for _ = 1, 2 do B.AddPoint(c, e, 201, 2) end
        eq((B.AddPoint(c, e, 201, 2)), false, "Punkte für die Stufe aufgebraucht")
        eq(TP.PointsAtLevel(30), 21); eq(TP.PointsAtLevel(5), 0); eq(TP.PointsAtLevel(80), 51)
    end)

    run("Talentplaner: Vergleich grün/gelb/rot wie im Beispiel (A 5/5, B 1/3, C 2/0, D 0/2)", function()
        local c = D.Read()
        local build = { ranks = { [101] = 5, [102] = 3, [104] = 2 }, order = {} }
        build.order = B.DefaultOrder(c, build.ranks)
        local cur = { ranks = { [101] = 5, [102] = 1, [103] = 2 }, free = 2 }
        local r = B.Compare(c, build, cur)
        eq(r.nodes[101].status, "ok"); eq(r.nodes[102].status, "todo"); eq(r.nodes[103].status, "wrong"); eq(r.nodes[104].status, "todo")
        eq(r.nodes[201], nil, "nicht relevant: neutral")
        eq(r.target, 10); eq(r.correct, 6); eq(r.missing, 4); eq(r.wrong, 1); eq(r.wrongPts, 2); eq(r.percent, 60)
        eq(#r.lists.todo, 2); eq(r.lists.todo[1], 102, "nach Reihe und Spalte")
        eq(B.NodeStatus(2, 3), "wrong", "zu viele Punkte sind auch abweichend")
        eq(B.NodeStatus(0, 0), nil)
    end)

    run("Talentplaner: nächster Punkt nur, wenn seine Voraussetzungen erfüllt sind", function()
        local c = D.Read()
        -- Reihenfolge absichtlich ungünstig: 104 zuerst (braucht 102 voll und 5 Punkte)
        local build = { ranks = { [104] = 2, [102] = 3, [101] = 5 }, order = { 104, 104, 102, 102, 102, 101, 101, 101, 101, 101 } }
        eq(B.OrderFits(build.ranks, build.order), true)
        local cur = { ranks = {} }
        eq((B.Next(c, build, cur)), 102, "104 ist gesperrt, 102 geht")
        cur.ranks = { [102] = 3, [101] = 5 }
        eq((B.Next(c, build, cur)), 104)
        cur.ranks = { [102] = 3, [101] = 5, [104] = 2 }
        local id, why = B.Next(c, build, cur)
        eq(id, nil); eq(why, nil, "fertig")
        -- nur Gesperrtes übrig
        local only = { ranks = { [105] = 1 }, order = { 105 } }
        id, why = B.Next(c, only, { ranks = {} })
        eq(id, nil); eq(type(why), "string", "Grund, warum nichts geht")
    end)

    run("Talentplaner: ungültige Builds werden erkannt, kaputte Daten beim Laden bereinigt", function()
        local c = D.Read()
        local bad = { ranks = { [103] = 5, [777] = 1, [301] = 9 }, class = "WARRIOR" }
        local p = B.Validate(c, bad)
        local kinds = {}
        for _, x in ipairs(p) do kinds[x.kind] = true end
        eq(kinds.gate, true); eq(kinds.unknown, true); eq(kinds.max, true)
        eq(B.Broken(p), true)
        eq(B.Broken(B.Validate(c, { ranks = { [101] = 5 }, hash = "anders" })), false, "geänderte Daten sind nur ein Hinweis")
        -- Speicher mit Unsinn
        GuildPrideDB.talentPlans = { v = 1, chars = {
            ["Tester"] = { class = "WARRIOR", active = "weg", builds = {
                ok = { name = "Gut|cffff0000", ranks = { [101] = 2, ["x"] = 3, [102] = -1, [103] = 1.5 }, order = { 101, 101 } },
                kaputt = "nein",
                [5] = { name = "Zahl als Schlüssel" } } },
            [7] = "kein Charakter" } }
        ns.StoreRecheck("talentPlans")
        local ch = B.Chars().Tester
        eq(B.Chars()[7], nil)
        eq(ch.builds.kaputt, nil); eq(ch.builds[5], nil); eq(ch.active, nil, "Ziel zeigt ins Leere → entfernt")
        local ok = ch.builds.ok
        eq(ok.ranks[101], 2); eq(ok.ranks[102], nil); eq(ok.ranks.x, nil); eq(ok.ranks[103], nil)
        eq(ok.name:find("|", 1, true), nil, "keine Farbcodes im Namen")
    end)

    run("Talentplaner: Export/Import nur mit Zahlen, fremde Klasse und Unsinn abgelehnt", function()
        local c = D.Read()
        local id = B.New("PvP")
        local d = { ranks = {}, order = {} }
        for _ = 1, 5 do B.AddPoint(c, d, 101, 51) end
        for _ = 1, 3 do B.AddPoint(c, d, 102, 51) end
        B.Save(id, d)
        local text = B.Export(B.Mine().builds[id])
        eq(text:sub(1, 13), "GPT1;WARRIOR;")
        local back = B.Import(text)
        eq(back.ranks[101], 5); eq(back.ranks[102], 3); eq(#back.order, 8); eq(back.name, "PvP")
        local nid = TP.ImportText(text)
        eq(B.Mine().builds[nid].ranks[102], 3)
        eq((B.Import("return os.exit()")), nil)
        eq((B.Import("GPT1;WARRIOR;60;X;101:5;101,101);os.exit()")), nil)
        eq((TP.ImportText((text:gsub("WARRIOR", "MAGE")))), nil, "andere Klasse")
        eq((TP.ImportText("GPT1;WARRIOR;60;X;4242:1;4242")), nil, "unbekanntes Talent")
        eq((B.Import(("GPT1;WARRIOR;60;X;" .. ("1:1,"):rep(900)))), nil, "zu lang")
    end)

    run("Talentplaner: anderer Charakter hat eigene Builds", function()
        D.Read()
        B.New("Leveling")
        ns.Me = function() return "Zweiter-Realm" end
        eq(B.Mine(), nil, "noch nichts")
        B.New("Heilung")
        eq(B.Active().name, "Heilung")
        ns.Me = function() return "Tester" end
        eq(B.Active().name, "Leveling")
    end)

    -- Talentfenster nachbauen
    local function fakeFrame()
        local tf = { scripts = {}, shown = false, inspect = false, config = 77, level = 100, buttons = {} }
        function tf:HookScript(k, fn) local o = self.scripts[k]; self.scripts[k] = o and function(...) o(...); fn(...) end or fn end
        function tf:IsVisible() return self.shown end
        function tf:IsShown() return self.shown end
        function tf:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
        function tf:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
        function tf:IsInspecting() return self.inspect end
        function tf:GetConfigID() return self.config end
        function tf:GetFrameLevel() return self.level end
        function tf:GetParent() return nil end
        function tf:EnumerateAllTalentButtons()
            local i = 0
            return function() i = i + 1; return self.buttons[i] end
        end
        for id in pairs(NODES) do
            tf.buttons[#tf.buttons + 1] = { id = id, GetNodeID = function(b) return b.id end, IsShown = function() return true end,
                                            GetFrameLevel = function() return 110 end }
        end
        return tf
    end
    local function marked()
        local out = {}
        for _, f in ipairs(M.marks) do if f.shown then out[f.nodeID] = f.status .. (f.badgeText ~= "" and (" " .. f.badgeText) or "") end end
        return out
    end

    local tf = fakeFrame()
    run("Talentplaner: Markierung im Talentfenster – grün, gelb, rot, neutral, aktualisiert sich", function()
        D.Read()
        rawset(_G, "PlayerSpellsFrame", { TalentsFrame = tf })
        eq(M.Attach(), true)   -- im Spiel bei ADDON_LOADED „Blizzard_PlayerSpells“
        eq(M.state.attached, true)
        local id = B.New("PvE DPS")
        B.Save(id, { ranks = { [101] = 5, [102] = 3, [104] = 2 }, order = { 101, 101, 101, 101, 101, 102, 102, 102, 104, 104 } })
        env.ranks = { [101] = 5, [102] = 1, [103] = 2 }
        tf:Show()
        local m = marked()
        eq(m[101], "ok"); eq(m[102], "todo +2"); eq(m[103], "wrong x"); eq(m[104], "todo +2"); eq(m[201], nil)
        eq(M.state.marked, 4)
        -- Talent gesetzt → Ereignis → neu markiert
        env.ranks[102] = 3
        W.Fire("TRAIT_NODE_CHANGED", 102)
        eq(marked()[102], "ok")
        -- Zu und wieder auf: alles wieder da, nichts doppelt
        tf:Hide()
        eq(next(marked()), nil, "beim Schließen alles weg")
        tf:Show(); tf:Hide(); tf:Show()
        eq(marked()[101], "ok"); eq(M.state.marked, 4)
        local n = 0
        for _ in pairs(marked()) do n = n + 1 end
        eq(n, 4, "keine doppelten Rahmen")
        -- Fortschritt
        local st = M.Status()
        eq(st.cmp.correct, 8); eq(st.cmp.missing, 2); eq(st.cmp.wrong, 1); eq(st.next, 104)
        local text = M.Line(st)
        eq(text:find("8 von 10", 1, true) ~= nil, true); eq(text:find("Tiefe Wunden", 1, true) ~= nil, true)
        -- Inspizieren: keine Markierung
        tf.inspect = true; M.Update()
        eq(next(marked()), nil)
        tf.inspect = false
        -- ausgeschaltet
        M.SetWanted(false); eq(next(marked()), nil)
        M.SetWanted(true); eq(marked()[101], "ok")
        -- zweiter Talentsatz im Fenster: dessen Verteilung zählt
        tf.config, env.ranks2 = 78, { [101] = 5 }
        M.Update()
        eq(marked()[102], "todo +3"); eq(marked()[103], nil)
        tf.config = 77
        tf:Hide()
    end)

    run("Talentplaner: ohne Zielbuild, andere Klasse oder fehlende Daten keine Markierung", function()
        rawset(_G, "PlayerSpellsFrame", { TalentsFrame = tf })
        D.Read()
        env.ranks = { [101] = 5 }
        tf:Show()
        eq(next(marked()), nil, "ohne Build")
        eq(M.Status().why ~= nil, true)
        local id = B.New("X")
        B.Save(id, { ranks = { [101] = 5 }, order = { 101, 101, 101, 101, 101 } })
        M.Update(); eq(marked()[101], "ok")
        -- anderer Charakter einer anderen Klasse: keine Daten für MAGE → nichts markiert, Hinweis
        env.class = "MAGE"
        ns.Me = function() return "Magier-Realm" end
        local id2 = B.New("Feuer")
        eq(B.Mine().builds[id2].class, "MAGE")
        GuildPrideDB.talentData.classes.MAGE = nil
        local oldRead = D.Read
        M.Update()
        eq(next(marked()), nil); eq(M.Status().why ~= nil, true, "fehlende Daten: Hinweis statt falscher Farbe")
        D.Read = oldRead
        tf:Hide()
    end)

    run("Talentplaner: Stufe passt nicht zum Build", function()
        rawset(_G, "PlayerSpellsFrame", { TalentsFrame = tf })
        D.Read()
        env.level, env.free, env.ranks = 15, 1, { [101] = 5 }
        local id = B.New("Endgame")
        local ranks = { [101] = 5, [102] = 3, [103] = 5, [104] = 2, [201] = 5 }
        B.Save(id, { ranks = ranks, order = B.DefaultOrder(D.For("WARRIOR"), ranks) })
        local st = M.Status()
        eq(st.levelNote ~= nil, true)
        eq(st.levelNote:find("20", 1, true) ~= nil, true, "Build braucht 20 Punkte")
    end)

    run("Talentplaner: Stand je Charakter", function()
        D.Read()
        env.ranks, env.free = { [101] = 5, [102] = 1, [103] = 2 }, 3
        local id = B.New("PvE Tank")
        B.Save(id, { ranks = { [101] = 5, [102] = 3, [104] = 2 }, order = { 101, 101, 101, 101, 101, 102, 102, 102, 104, 104 } })
        local snap = B.Snapshot()
        eq(snap.build, "PvE Tank"); eq(snap.todo, 4); eq(snap.wrong, 1); eq(snap.pct, 60)
    end)

    run("Talentplaner: Diagnose nennt, was der Client liefert", function()
        D.Read()
        local lines = TP.Lines()
        eq(lines[2]:find("Daten: Baum 500, 8 Talente, 8 mit Namen, 1 mit Voraussetzung, 4 mit Reihen-Sperre, max. 51 Punkte", 1, true) ~= nil, true, lines[2])
        eq(lines[#lines], "Zielbuild: keiner")
    end)
end
