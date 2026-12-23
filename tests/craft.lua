-- Tests für das Handwerk (Guides, Tracker, Rezeptkarte, Fenster-Inhalte) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideCraftGuides.lua")
    W.Load("GuildPrideCraftCore.lua")
    W.Load("GuildPrideCraftTracker.lua")
    W.Load("GuildPrideCraftCard.lua")
    W.Load("GuildPrideCraftWindow.lua")
    local G, Craft, Track, Card, Win = ns.CraftGuides, ns.Craft, ns.CraftTrack, ns.CraftCard, ns.CraftWindow

    -- Spiel-Funktionen für die Tests: feste Bestände, Namen
    local stock = {}
    local oldCItem = C_Item
    C_Item = W.Item({ GetItemCount = function(id) return stock[id] or 0 end })
    local oldSpell = C_Spell
    C_Spell = { GetSpellName = function(id) return "Rezept" .. id end }

    test("Handwerk: jeder Guide ist lückenlos 1–300 und sortiert", function()
        for _, line in ipairs(G.ORDER) do
            local steps = G.Steps(line)
            eq(#steps > 0, true, G.Name(line) .. " hat Schritte")
            eq(steps[#steps].to, 300, G.Name(line) .. " endet bei 300")
            for i = 2, #steps do
                eq(steps[i].from >= steps[i - 1].from, true, G.Name(line) .. " sortiert")
                eq(steps[i].from <= steps[i - 1].to, true, G.Name(line) .. " ohne Lücke bei " .. steps[i].from)
            end
        end
    end)

    test("Berufe lesen: Sammelberufe im deutschen Client (Fertigkeitenliste) und Berufsleiste", function()
        local oldP, oldPI, oldN, oldI, oldDB = GetProfessions, GetProfessionInfo, GetNumSkillLines, GetSkillLineInfo, GuildPrideDB
        GuildPrideDB = {}
        GetProfessions, GetProfessionInfo = nil, nil
        local lines = {
            { "Berufe", true }, { "Kräuterkunde", false, 112, 150 }, { "Kürschnerei", false, 75, 75 },
            { "Sekundäre Fertigkeiten", true }, { "Angeln", false, 40, 150 }, { "Bergbau", false, 1, 75 },
            { "Waffenfertigkeiten", true }, { "Schwerter", false, 50, 50 },
        }
        GetNumSkillLines = function() return #lines end
        GetSkillLineInfo = function(i)
            local l = lines[i]
            return l[1], l[2], true, l[3], 0, 0, l[4]
        end
        local profs = Craft.ReadProfessions()
        eq(profs[182].skill, 112); eq(profs[182].max, 150)
        eq(profs[393].skill, 75); eq(profs[356].skill, 40); eq(profs[186].max, 75)
        local list = ns.ProfBar.List(profs)
        eq(#list, 4, "Schwerter ist kein Beruf")
        eq(list[1].line, 186); eq(list[2].line, 182); eq(list[3].line, 393); eq(list[4].line, 356)
        eq(ns.ProfBar.Text(list[2]), "Kräuterkunde 112/150")
        GetProfessions, GetProfessionInfo, GetNumSkillLines, GetSkillLineInfo, GuildPrideDB = oldP, oldPI, oldN, oldI, oldDB
    end)

    test("Handwerk: aktueller Schritt und Rest", function()
        local steps = G.Steps(164)
        local i = G.CurrentIndex(steps, 0); eq(steps[i].spell, 2660)
        i = G.CurrentIndex(steps, 30); eq(steps[i].spell, 3320, "bei 30 schon der nächste")
        eq(G.CurrentIndex(steps, 300), nil, "fertig")
        local s = steps[G.CurrentIndex(steps, 15)]
        eq(G.Remaining(s, 15), 17, "Hälfte geschafft")
        eq(G.Remaining(s, 0), 32)
    end)

    test("Handwerk: Ränge", function()
        local r, n = G.Rank(75); eq(r.max, 75); eq(n.max, 150); eq(n.learnAt, 50)
        r, n = G.Rank(300); eq(r.max, 300); eq(n, nil)
    end)

    test("Handwerk: Tracker zählt Zutaten × Herstellungen", function()
        GuildPrideDB.craftReagents = { [2660] = { made = 1, r = { { 2835, 1 } } }, [3320] = { made = 1, r = { { 2836, 2 } } } }
        Track.Clear()
        Track.AddRecipe(2660, 10)
        Track.AddRecipe(3320, 3)
        Track.AddItem(2770, 20)
        local need = Track.Needs()
        eq(need[2835], 10); eq(need[2836], 6); eq(need[2770], 20)
        stock[2835] = 4; stock[2836] = 6
        local miss = Track.Missing()
        eq(miss[2835], 6); eq(miss[2836], nil, "genug da"); eq(miss[2770], 20)
        local lines = Track.Lines()
        eq(lines[1].head, true)
        Track.SetRecipe(2660, 0)
        eq(Track.Needs()[2835], nil, "Rezept entfernt")
        Track.Clear()
        eq(Track.IsEmpty(), true)
    end)

    test("Handwerk: Rezeptkarte zeigt Zutaten mit Bestand und Guide", function()
        GuildPrideDB.craftReagents = { [2660] = { made = 1, r = { { 2835, 1 } } } }
        GuildPrideDB.craftChars = { [Craft.Me()] = { profs = { [164] = { skill = 10, max = 75 } }, known = {}, items = {} },
                                    ["Twink"] = { profs = {}, known = { [164] = { [2660] = true } }, items = { [2835] = 7 } } }
        stock[2835] = 3
        local lines = Card.Lines(2660, 5, 164)
        local all = table.concat(lines, "\n")
        eq(all:find("Rezept2660", 1, true) ~= nil, true, "Name")
        eq(all:find("Guide:", 1, true) ~= nil, true, "Guide-Schritt")
        eq(all:find("3/5", 1, true) ~= nil, true, "Bestand/Bedarf")
        eq(all:find("Twinks 7", 1, true) ~= nil, true, "Twink-Bestand")
        eq(all:find("Twinks: Twink", 1, true) ~= nil, true, "Twink kennt das Rezept")
    end)

    test("Handwerk: Fenster – Berufsliste, Guide-Zeilen, Kopf", function()
        local list = Win.ProfList()
        eq(list[1].line, 164, "eigener Beruf zuerst"); eq(list[1].mine, true)
        eq(#list, #G.ORDER)
        local lines, cur = Win.GuideLines(164)
        eq(cur, 1); eq(lines[1].current, true)
        local head = Win.Header(164)
        eq(head:find("10 / 75", 1, true) ~= nil, true)
        local _, note = Win.Header(185)
        eq(note ~= nil, true, "Kochen hat einen Rang-Hinweis")
        local alts = Win.AltLines()
        eq(#alts, 2)
    end)

    W.Load("GuildPrideCraftExtras.lua")
    local X = ns.CraftExtras

    test("Handwerk: Schritt abhaken springt weiter, Spiel-Abgleich markiert", function()
        local me = Craft.Me()
        GuildPrideDB.craftChars[me].profs[164].skill = 10
        local s = Craft.CurrentStep(164); eq(s.spell, 2660)
        Craft.ToggleSkip(164, s)
        eq(Craft.CurrentStep(164).spell, 3320, "übersprungen")
        local lines = Win.GuideLines(164)
        eq(lines[1].done, true); eq(lines[2].current, true)
        Craft.ToggleSkip(164, s)
        eq(Craft.CurrentStep(164).spell, 2660, "wieder da")
        GuildPrideDB.craftAll = { [164] = { [2660] = true } }
        eq(Craft.InGame(164, 2660), true); eq(Craft.InGame(164, 3320), false); eq(Craft.InGame(171, 1), nil)
        eq(Win.GuideLines(164)[2].text:find("nicht in deinem Spiel", 1, true) ~= nil, true)
        GuildPrideDB.craftAll = nil
    end)

    test("Handwerk: Route bis zum Rangende – Rezepte und fehlende Zutaten", function()
        GuildPrideDB.craftReagents = { [2660] = { made = 1, r = { { 2835, 1 } } }, [3320] = { made = 1, r = { { 2836, 2 } } } }
        stock[2835] = 0; stock[2836] = 0
        local recipes, items, unknown = Craft.RouteNeeds(164, 75, 10)
        eq(recipes[2660], G.Remaining(G.Steps(164)[1], 10))
        eq(recipes[3320], 42)
        eq(unknown, 0, "alle Zutaten bekannt (Guide-Daten)")
        eq(recipes[2661], 10, "Kupferkettengürtel")
        local byId = {}
        for _, it in ipairs(items) do byId[it.id] = it end
        eq(byId[2836].need, 84)
        eq(byId[2835].have, 7, "Twink zählt mit")
        Track.Clear()
        local n, target = Win.TrackRoute(164)
        eq(target, 75); eq(n >= 2, true)
        eq(Track.DB().recipes[3320], 42)
        Track.Clear()
    end)

    test("Handwerk: Rezeptfarbe aus verschiedenen Feldern", function()
        eq(Craft.DifficultyOf({ relativeDifficulty = 0 }), "orange")
        eq(Craft.DifficultyOf({ relativeDifficulty = 1 }), "yellow")
        eq(Craft.DifficultyOf({ difficulty = "optimal" }), "orange")
        eq(Craft.DifficultyOf({ skillType = "Trivial" }), "gray")
        eq(Craft.DifficultyOf({ difficulty = "easy" }), "green")
        eq(Craft.DifficultyOf({}), nil)
    end)

    test("Handwerk: jedes Guide-Rezept hat Zutaten", function()
        for line, steps in pairs(G.STEPS) do
            for _, s in ipairs(steps) do
                eq(G.REAGENTS[s[3]] ~= nil, true, G.Name(line) .. " Rezept " .. s[3])
            end
        end
    end)

    test("Handwerk: Anleitung – Menge, Zutaten, Bestand, Fehlendes", function()
        GuildPrideDB.craftReagents = {}
        stock[2835] = 10
        local lines, cur, total = Win.InstructionLines(164)
        eq(lines[1].current, true)
        eq(lines[1].text:find("23× ", 1, true) ~= nil, true, "noch 23 bei Stufe 10: " .. lines[1].text)
        eq(lines[2].item, 2835)
        eq(lines[2].text:find("23×", 1, true) ~= nil, true, "23 Steine")
        eq(lines[2].text:find("hast 17, fehlt 6", 1, true) ~= nil, true, "du 10 + Twink 7")
        eq(total > 300, true, "Herstellungen bis 300")
        -- Kasten „Als Nächstes“: nur der aktuelle Schritt mit seinen Zutaten
        local now = Win.NowLines(164)
        eq(now[1].current, true, "beginnt mit dem Schritt")
        eq(now[2].item, 2835, "dann die Zutat")
        for _, l in ipairs(now) do eq(l.step, now[1].step, "kein anderer Schritt") end
    end)

    test("Handwerk: dünne Scrollleiste nur, wenn die Liste länger ist als Platz", function()
        local oldCF = CreateFrame
        local function Obj()
            local o = { shown = true }
            return setmetatable(o, { __index = function(_, k)
                if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
                if k == "Hide" then return function(self) self.shown = false end end
                if k == "SetMinMaxValues" then return function(self, a, b) self.min, self.max = a, b end end
                if k == "SetValue" then return function(self, v) self.value = v end end
                if k == "GetHeight" then return function() return 190 end end
                if k == "SetScript" then return function(self, n, f) self[n] = f end end
                if k == "CreateTexture" then return function() return Obj() end end
                return function() end
            end })
        end
        CreateFrame = function() return Obj() end
        local got
        local s = Craft.ThinScroll({}, function(v) got = v end)
        CreateFrame = oldCF
        eq(s.shown, false, "erst unsichtbar")
        s:Update(0, 8, 10)
        eq(s.shown, false, "passt alles hinein")
        s:Update(5, 30, 10)
        eq(s.shown, true); eq(s.max, 20); eq(s.value, 5)
        s.OnValueChanged(s, 7.4)
        eq(got, 7, "Ziehen blättert")
        got = nil
        s.updating = true; s.OnValueChanged(s, 3); s.updating = false
        eq(got, nil, "eigenes Setzen löst nichts aus")
    end)

    test("Handwerk: Rezept zeigt, was es herstellt, und hat ein Bild", function()
        GuildPrideDB.craftReagents[99123] = { made = 2, out = 2862, r = { { 2835, 1 } } }
        local out, made = Craft.OutputItem(99123)
        eq(out, 2862); eq(made, 2)
        eq(Craft.RecipeIcon(99123), Craft.ItemIcon(2862), "Bild des hergestellten Items")
        eq(Win.RowIcon({ item = 2835 }), Craft.ItemIcon(2835))
        eq(Win.RowIcon({ recipe = 99123 }), Craft.ItemIcon(2862))
        eq(Win.RowIcon({ text = "x" }), nil, "Textzeile ohne Bild")
        eq(Win.Icon("abc"):find("|Tabc:16:16", 1, true) ~= nil, true)
        GuildPrideDB.craftReagents[99123] = nil
    end)

    test("Handwerk: Tracker stellt nacheinander her – Zwischenprodukte zuerst, zählt runter", function()
        local oldTS, oldOpen, oldAll = C_TradeSkillUI, Craft.OpenLine, GuildPrideDB.craftAll
        local crafted
        C_TradeSkillUI = {
            GetRecipeInfo = function(id) return { learned = true, numAvailable = id == 99201 and 3 or 0 } end,
            CraftRecipe = function(id, n) crafted = { id, n } end,
        }
        Craft.OpenLine = function() return 164 end
        GuildPrideDB.craftAll = { [164] = { [99201] = true, [99202] = true } }
        GuildPrideDB.craftReagents[99201] = { made = 1, out = 99301, r = { { 2772, 1 } } }   -- Barren schmelzen
        GuildPrideDB.craftReagents[99202] = { made = 1, out = 99302, r = { { 99301, 2 } } }  -- braucht die Barren
        Track.Clear()
        Track.AddRecipe(99202, 2)
        Track.AddRecipe(99201, 4)
        local order = Track.CraftOrder()
        eq(order[1], 99201, "Zwischenprodukt zuerst")
        local id, n = Track.NextCraft()
        eq(id, 99201); eq(n, 3, "nur so viele, wie Zutaten da sind")
        eq(Track.CraftNext(), true)
        eq(crafted[1], 99201); eq(crafted[2], 3)
        for _ = 1, 4 do Track.Crafted(99201) end
        eq(Track.DB().recipes[99201], nil, "fertig – aus dem Tracker")
        eq(Track.Crafted(12345), false, "anderer Zauber zählt nicht")
        local none, why = Track.NextCraft()
        eq(none, nil); eq(why:find("fehlen", 1, true) ~= nil, true, why)
        -- Forever: Spiel meldet numAvailable 0, Taschen reichen aber → Knopf geht trotzdem
        Track.AddRecipe(99202, 1)
        stock[99301] = 4
        id, n = Track.NextCraft()
        eq(id, 99202, "Taschen zählen, wenn numAvailable 0 ist"); eq(n, 2, "4 Barren reichen für 2")
        stock[99301] = 0
        -- noch nicht gelernt → eigener Grund
        C_TradeSkillUI.GetRecipeInfo = function() return { learned = false, numAvailable = 0 } end
        local _, why3 = Track.NextCraft()
        eq(why3:find("Lehrer", 1, true) ~= nil, true, why3)
        Track.CraftDiag()
        Craft.OpenLine = function() return nil end
        local _, why2 = Track.NextCraft()
        eq(why2:find("Berufsfenster", 1, true) ~= nil, true)
        Track.Clear()
        GuildPrideDB.craftReagents[99201] = nil; GuildPrideDB.craftReagents[99202] = nil
        C_TradeSkillUI, Craft.OpenLine, GuildPrideDB.craftAll = oldTS, oldOpen, oldAll
    end)

    test("Handwerk: Menü „Mehr …“ – Ansichten und Fenster", function()
        local modes, actions = {}, {}
        for _, e in ipairs(Win.MENU) do
            if e.mode then modes[e.mode] = true end
            if e.action then actions[e.action] = true end
        end
        eq(modes.codex and modes.profit and modes.guild, true, "alle Ansichten erreichbar")
        eq(modes.prof, nil, "Leveln ist das Fenster selbst")
        eq(actions.tracker and actions.mini, true)
        local opened
        local oldToggle = Track.Toggle
        Track.Toggle = function() opened = true end
        Win.MenuPick({ action = "tracker" })
        Track.Toggle = oldToggle
        eq(opened, true, "Tracker geht auf")
    end)

    test("Handwerk: Fenster baut sich und wechselt alle vier Reiter ohne Fehler", function()
        local ok, err = pcall(function()
            Win.Show(164, "prof")
            for _, m in ipairs({ "codex", "profit", "guild", "prof" }) do Win.SetMode(m) end
            Win.Show(185)   -- Beruf, den du nicht hast
        end)
        eq(ok, true, tostring(err))
    end)

    test("Handwerk: Hinweise bei Schritt geschafft und Rang-Limit", function()
        local notes = X.ProgressNotes(164, 29, 30, 75)
        eq(#notes, 1)
        eq(notes[1]:find("Rezept3320", 1, true) ~= nil, true, "nennt den nächsten Schritt")
        notes = X.ProgressNotes(164, 69, 71, 75)
        local limit = false
        for _, t in ipairs(notes) do if t:find("Limit", 1, true) then limit = true end end
        eq(limit, true, "fast am Limit")
        eq(#X.ProgressNotes(164, 30, 30, 75), 0, "nichts passiert")
    end)

    test("Handwerk: Gewinnliste und Item-Tooltip", function()
        local oldAH = ns.AH
        ns.AH = { Key = function(id) return id end,
                  PriceFor = function(id) return ({ [2835] = 10, [2862] = 100 })[id] end,
                  Money = function(c) return c .. "c" end }
        GuildPrideDB.craftReagents = { [2660] = { made = 1, out = 2862, r = { { 2835, 1 } } } }
        GuildPrideDB.craftChars[Craft.Me()].known = { [164] = { [2660] = true } }
        local list = X.ProfitList()
        eq(#list, 1); eq(list[1].v.profit, 85, "100 × 0,95 − 10")
        eq(#Win.ProfitLines(), 1)
        Craft.Changed()
        local tip = X.TooltipLines(2835)
        local all = ""
        for _, l in ipairs(tip) do all = all .. l[1] .. l[2] end
        eq(all:find("Twink 7", 1, true) ~= nil, true, "Bestand des Twinks")
        eq(all:find("Guide braucht noch", 1, true) ~= nil, true, "Guide-Bedarf")
        ns.AH = oldAH
    end)

    W.Load("GuildPrideCraftMats.lua")
    W.Load("GuildPrideCraftBank.lua")
    W.Load("GuildPrideCraftMini.lua")
    W.Load("GuildPrideCraftAsk.lua")
    local Mats, Bank, Mini, Ask = ns.CraftMats, ns.CraftBank, ns.CraftMini, ns.CraftAsk

    test("Handwerk: Rezept-Tooltip nennt, wer es in der Gilde kann (Verzeichnis und Antworten)", function()
        local db = ns.GuildTable("crafts")
        local saved, oldMember, oldAns = {}, ns.IsGuildMember, GuildPrideDB.craftAsk
        for k, v in pairs(db) do saved[k] = v end
        wipe(db)
        ns.IsGuildMember = function(n) return n ~= "Fremd" end
        db["Bert"] = { v = 1, profs = { { n = "Schmiedekunst", l = 200, m = 225 } }, rec = { Schmiedekunst = { 2660, 3320 } } }
        db["Anna"] = { v = 1, profs = { { n = "Schmiedekunst", l = 100, m = 150 } }, rec = { Schmiedekunst = { 2660 } } }
        db["Fremd"] = { v = 1, profs = {}, rec = { Schmiedekunst = { 2660 } } }
        db[Craft.Me()] = { v = 1, profs = {}, rec = { Schmiedekunst = { 2660 } } }
        ns.Crafts.ForgetWho()
        local who = ns.Crafts.WhoKnows(2660)
        eq(#who, 2, "ohne dich und Nicht-Mitglieder"); eq(who[1], "Anna"); eq(who[2], "Bert")
        eq(#ns.Crafts.WhoKnows(999), 0)
        -- gemerkte Antwort von „Gilde fragen“: Twink kommt dazu, doppelter Name nicht
        GuildPrideDB.craftAsk = { { q = "kup", who = "Bert", char = "Bert", id = 2660, t = 1 },
                                  { q = "kup", who = "Cleo", char = "Cleotwink", id = 2660, t = 2 },
                                  { q = "kup", who = "Twink", char = "Twink", id = 2660, t = 3 } }
        local list = Ask.WhoKnows(2660)
        eq(#list, 3, "Anna, Bert, Cleo (Twink) – eigener Twink nicht")
        eq(list[3].name, "Cleo"); eq(list[3].char, "Cleotwink")
        local text = Ask.WhoText(2660, 2)
        eq(text:find("Anna", 1, true) ~= nil, true); eq(text:find("(+1)", 1, true) ~= nil, true)
        eq(Ask.WhoText(999), nil)
        -- neue Daten: Verzeichnis neu
        db["Dora"] = { v = 1, profs = {}, rec = { Schmiedekunst = { 3320 } } }
        eq(#ns.Crafts.WhoKnows(3320), 1, "noch zwischengespeichert")
        ns.Crafts.ForgetWho()
        eq(#ns.Crafts.WhoKnows(3320), 2)
        wipe(db)
        for k, v in pairs(saved) do db[k] = v end
        ns.IsGuildMember, GuildPrideDB.craftAsk = oldMember, oldAns
        ns.Crafts.ForgetWho()
    end)

    test("Handwerk: Herkunft der Materialien", function()
        eq(Mats.Origin(2835) ~= nil, true, "Grober Stein")
        eq(Mats.Origin(2447):find("1+", 1, true) ~= nil, true, "Kraut mit Stufe")
        eq(Mats.Origin(999999), nil)
    end)

    test("Handwerk: Kosten bis Rangende, Schrittkosten, herstellbar", function()
        local oldAH = ns.AH
        ns.AH = { Key = function(id) return id end, PriceFor = function(id) return ({ [2835] = 5 })[id] end }
        GuildPrideDB.craftReagents = {}
        stock[2835] = 0; stock[2836] = 0
        local cost, unknown = Craft.RouteCost(164, 30, 10)
        local _, items = Craft.RouteNeeds(164, 30, 10)
        local miss = 0
        for _, it in ipairs(items) do if it.id == 2835 then miss = it.missing end end
        eq(cost, miss * 5, "fehlende Steine × Preis")
        eq(unknown, 0)
        eq(Craft.StepCost(2660, 10), 50)
        stock[2835] = 7
        eq(Craft.CanCraft(2660), 7); eq(Craft.CanCraft(3320), 3)
        ns.AH = oldAH
    end)

    test("Handwerk: Bank holt, was fehlt; Twink-Post rechnet den Bedarf des Twinks", function()
        GuildPrideDB.craftTrack = nil
        local wanted = Bank.Wanted()
        eq(wanted[2835] ~= nil, true, "Guide braucht Steine")
        local altNeed = Bank.AltNeeds("Twink")
        eq(next(altNeed), nil, "Twink hat keinen Beruf")
        GuildPrideDB.craftChars["Twink"].profs = { [164] = { skill = 1, max = 75 } }
        altNeed = Bank.AltNeeds("Twink")
        eq(altNeed[2835] ~= nil and altNeed[2835] > 0, true, "Twink braucht Steine (abzüglich seiner 7)")
        local targets = Bank.AltTargets()
        eq(#targets, 1); eq(targets[1].items[2835], math.min(altNeed[2835], 7), "nur was du dabei hast")
        GuildPrideDB.craftChars["Twink"].profs = {}
    end)

    test("Handwerk: Postfach-Name für Twinks ist der volle Name (Vorname Nachname)", function()
        eq(Bank.MailName("Anna-Bert", { mailName = "Anna Bert" }), "Anna Bert", "gespeicherter voller Name")
        eq(Bank.MailName("Anna-Bert", { mailName = "Anna" }), "Anna Bert", "nur Vorname gespeichert: aus dem Schlüssel")
        eq(Bank.MailName("Anna-Bert", {}), "Anna Bert", "ohne Angabe: aus dem Schlüssel")
        eq(Bank.MailName("Twink", {}), "Twink", "ohne Nachnamen bleibt der Name")
    end)

    test("Handwerk: Statistik und Kompaktansicht", function()
        GuildPrideDB.craftLog = nil
        Mini.Record(164, 10, 13)
        eq(Mini.TodayGain(164), 3)
        eq(Mini.PerHour(164) ~= nil, true)
        local lines = Mini.Lines()
        eq(lines[1].text:find("+3", 1, true) ~= nil, true, "Heute +3")
        eq(lines[2].text:find("kannst", 1, true) ~= nil or lines[2].text:find("Zutaten fehlen", 1, true) ~= nil, true)
    end)

    test("Handwerk: Abklingzeiten aller Charaktere", function()
        local now = GetServerTime()
        GuildPrideDB.craftChars["Twink"].cd = { mooncloth = now - 5, transmute = now + 7200 }
        local list = Mini.CooldownList()
        eq(#list, 2); eq(list[1].ready, true); eq(list[2].ready, false)
        eq(Mini.Left(30 * 60), "30 Min.")
        GuildPrideDB.craftChars["Twink"].cd = nil
    end)

    test("Handwerk: Abklingzeiten werden im Kampf nicht gelesen, danach einmal nachgeholt", function()
        local oldRead, oldCombat, reads = Mini.ReadCooldowns, InCombatLockdown, 0
        Mini.ReadCooldowns = function() reads = reads + 1 end
        InCombatLockdown = function() return true end
        for _ = 1, 20 do W.Fire("SPELL_UPDATE_COOLDOWN") end
        eq(reads, 0, "im Kampf nichts lesen")
        InCombatLockdown = function() return false end
        W.Fire("PLAYER_REGEN_ENABLED")
        eq(reads, 1, "nach dem Kampf einmal")
        W.Fire("PLAYER_REGEN_ENABLED")
        eq(reads, 1, "ohne neues Ereignis nichts")
        Mini.ReadCooldowns, InCombatLockdown = oldRead, oldCombat
    end)

    test("Handwerk: geschützte Abklingzeiten (Kampf) stürzen nicht ab und behalten alte Werte", function()
        local oldSecret, oldCSpell, oldKnown = issecretvalue, C_Spell, IsPlayerSpell
        local SECRET = setmetatable({}, { __lt = function() error("secret compare") end,
            __le = function() error("secret compare") end })
        issecretvalue = function(v) return v == SECRET end
        IsPlayerSpell = function(id) return id == 18560 end
        C_Spell = { GetSpellCooldown = function() return { startTime = SECRET, duration = SECRET } end }
        local e = Craft.MyEntry()
        e.cd = { mooncloth = 12345 }
        Mini.ReadCooldowns()
        eq(e.cd.mooncloth, 12345, "alter Wert bleibt")
        issecretvalue, C_Spell, IsPlayerSpell = oldSecret, oldCSpell, oldKnown
        e.cd = nil
    end)

    test("Handwerk: Gilde fragen – Antwort mit eigenem Charakter, gemerkt beim Fragenden", function()
        GuildPrideDB.craftChars[Craft.Me()].known = { [164] = { [2660] = true } }
        local hits = Ask.MyMatches("ezept26")
        eq(#hits >= 1, true, "Rezept2660 passt")
        W.sent = {}
        W.Receive("Anna", "CWQ:Rezept26")
        local reply
        for _, s in ipairs(W.sent) do if s.kind == "CWA" then reply = s end end
        eq(reply ~= nil, true, "geantwortet"); eq(reply.target, "Anna")
        GuildPrideDB.craftAsk = nil
        W.Receive("Bert", "CWA:Rezept26\031Bertie\0312660")
        local found = Ask.Find("rezept26")
        eq(#found, 1); eq(found[1].who, "Bert"); eq(found[1].char, "Bertie")
        local guild = Win.GuildLines("rezept26")
        eq(guild[1].text:find("Bert", 1, true) ~= nil, true, "Antwort steht im Gilde-Bereich")
    end)

    W.Load("GuildPrideCraftVendor.lua")
    test("Handwerk: Händler verkauft, was im Tracker fehlt – passende Menge, Bündel, Gold", function()
        local V = ns.CraftVendor
        local saved = { GetMerchantNumItems, GetMerchantItemID, GetMerchantItemInfo, GetMerchantItemMaxStack, BuyMerchantItem, GetMoney, C_MerchantFrame, UnitName, GetZoneText }
        -- Händler: [1] Grober Faden 2320 einzeln 10c, [2] Leere Phiole 3371 im 5er-Bündel für 20c
        local goods = { { 2320, 10, 1 }, { 3371, 20, 5 } }
        local bought = {}
        C_MerchantFrame = nil
        GetMerchantNumItems = function() return #goods end
        GetMerchantItemID = function(i) return goods[i][1] end
        GetMerchantItemInfo = function(i) return "x", 1, goods[i][2], goods[i][3], -1 end
        GetMerchantItemMaxStack = function() return 20 end
        BuyMerchantItem = function(i, n) bought[#bought + 1] = { i, n } end
        local money = 1000
        GetMoney = function() return money end
        UnitName = function(u) return u == "npc" and "Händlerin" or W.me end
        GetZoneText = function() return "Sturmwind" end
        stock[2320] = 0; stock[3371] = 1
        Track.Clear()
        Track.AddItem(2320, 25)   -- 25 Faden fehlen
        Track.AddItem(3371, 8)    -- 7 Phiolen fehlen → zwei 5er-Bündel
        V.open = true
        local list, total = V.Buyable()
        eq(#list, 2)
        local by = {}
        for _, b in ipairs(list) do by[b.id] = b end
        eq(by[2320].buy, 25); eq(by[3371].buy, 10, "aufgerundet auf ganze Bündel")
        eq(total, 25 * 10 + 10 * 4)
        local n = V.BuyAll()
        eq(n, 2)
        local count = { [1] = 0, [2] = 0 }
        for _, b in ipairs(bought) do count[b[1]] = count[b[1]] + (b[1] == 2 and 1 or b[2]) end
        eq(count[1], 25, "25 Faden in Stapeln"); eq(count[2], 2, "zwei Bündel")
        money = 10; bought = {}
        eq(V.BuyAll(), 0, "zu wenig Gold"); eq(#bought, 0)
        V.Remember()
        eq(V.Where(2320):find("Händlerin", 1, true) ~= nil, true, "Händler gemerkt")
        V.open = false
        Track.Clear()
        GetMerchantNumItems, GetMerchantItemID, GetMerchantItemInfo, GetMerchantItemMaxStack, BuyMerchantItem, GetMoney, C_MerchantFrame, UnitName, GetZoneText = unpack(saved)
    end)

    W.Load("GuildPrideCraftNPCs.lua")
    W.Load("GuildPrideCraftTips.lua")
    W.Load("GuildPrideCraftGather.lua")
    W.Load("GuildPrideCraftFish.lua")
    local NPC, Tips, Gather, Fish = ns.CraftNPC, ns.CraftTips, ns.CraftGather, ns.CraftFish

    test("Handwerk: Lehrer auf der Karte nach Fraktion, bester Lehrer, Guide-Händler", function()
        local a = NPC.ForLine(164, "A")
        local h = NPC.ForLine(164, "H")
        local hasBrikkA, hasSaruA = false, false
        for _, n in ipairs(a) do
            if n.name == "Brikk Keencraft" then hasBrikkA = true end
            if n.name == "Saru Steelfury" then hasSaruA = true end
        end
        eq(hasBrikkA, true, "neutraler Lehrer für Allianz"); eq(hasSaruA, false, "Horde-Lehrer nicht für Allianz")
        eq(#h > 0, true)
        eq(NPC.TitleRank("Artisan Blacksmith"), 3); eq(NPC.TitleRank("Journeyman Tailor"), 1)
        eq(NPC.GuideVendors(164)["Magnus Frostwake"], true)
        eq(NPC.GuideVendors(165)["Leonard Porter"], true, "Name ohne (A)")
        for _, line in ipairs(G.ORDER) do eq(#(NPC.TRAINERS[line] or {}) > 0, true, G.Name(line) .. " hat Lehrer") end
    end)

    test("Handwerk: Lehrer stehen auf den Forever-Karten, nicht auf den Classic-Positionen", function()
        local at = {}
        for _, list in pairs(NPC.TRAINERS) do for _, t in ipairs(list) do at[t[6]] = t end end
        eq(at["Betty Quin"][4], 53.2); eq(at["Betty Quin"][5], 73.7)
        eq(at["Dane Lindgren"][4], 64); eq(at["Dane Lindgren"][5], 36.9)
    end)

    W.Load("GuildPrideCraftRepData.lua"); W.Load("GuildPrideCraftSourceData.lua")
    W.Load("GuildPrideCraftVendorRepData.lua")
    W.Load("GuildPrideCraftSources.lua")
    local Src = ns.CraftSource

    test("Handwerk: Rufanforderung je Rezept (Daten aus Polestar Codex)", function()
        local D = ns.CraftRepData
        eq(type(D.recipes), "table")
        local n = 0
        for spell, r in pairs(D.recipes) do
            n = n + 1
            eq(type(spell), "number"); eq(#r >= 1, true)
            for _, o in ipairs(r) do
                eq(#o, 5)
                eq(D.factions[o[2]] ~= nil, true, "Fraktion " .. o[2] .. " hat einen Namen")
                eq(o[3] >= 4 and o[3] <= 8, true, "Stufe 4–8")
            end
        end
        eq(n > 150, true, "über 150 Rezepte mit Ruf")
        -- Weisheit der Holzschlundfeste (Schneiderei): Holzschlundfeste, Ehrfürchtig
        local r = Src.Rep(23662)[1]
        eq(r.faction, 576); eq(r.standing, 6); eq(r.item, 19215)
        -- Forever: zwei Items lehren dasselbe Rezept (Argentumdämmerung ODER Thoriumbruderschaft)
        local two = Src.Rep(25081)
        eq(#two, 2); eq(two[1].standing <= two[2].standing, true, "leichteste Stufe zuerst")
        eq(Src.RepText(25081):find(" / ", 1, true) ~= nil, true)
        eq(Src.Rep(2660), nil, "Rezept ohne Ruf")
        eq(Src.RepText(2660), nil)
        eq(Src.RepText(23662):find(r.name, 1, true) ~= nil, true)
    end)

    test("Handwerk: Bezugsquelle außerhalb der Route – kein erfundener Lehrer", function()
        -- Seidenreagenzientasche: Muster bei den Zentauren in Desolace und als Questbelohnung, nie beim Lehrer
        local bag = Src.For(197, { spell = 1257412 }, "A")
        local molkar, quest
        for _, s in ipairs(bag) do
            eq(s.kind ~= "trainer", true, "kein Lehrer")
            if s.kind == "vendor" and s.name == "Molkar" then molkar = s end
            if s.kind == "quest" then quest = s end
        end
        eq(molkar.map, 1443); eq(quest.quest, 92814); eq(quest.name, "Molkar")
        eq(Src.Text(quest):find("Molkar", 1, true) ~= nil, true)
        eq(molkar.rep.faction, 92); eq(molkar.rep.standing, 6)
        -- nur Händler der eigenen Fraktion; sonst die andere mit Hinweis
        local D = ns.CraftSourceData
        D.npcs[-1], D.npcs[-2] = { "Hordler", "H", 1454, 10, 20 }, { "Allianzler", "A", 1453, 30, 40 }
        D.npcs[999999901], D.npcs[999999902] = D.npcs[-1], D.npcs[-2]
        D.recipes[-1] = "1;v999999901,999999902"
        local l = Src.For(197, { spell = -1 }, "A")
        eq(#l, 1); eq(l[1].name, "Allianzler"); eq(l[1].fac, nil)
        D.recipes[-1] = "1;v999999901"
        l = Src.For(197, { spell = -1 }, "A")
        eq(#l, 1); eq(l[1].name, "Hordler"); eq(l[1].fac, "H")
        -- Weltbeute, seltene Beute, Truhen, unbekannt: Text ohne Ort
        for text, kind in pairs({ ["1;w10-63"] = "world", ["1;w0-0"] = "world", ["1;o"] = "chest", ["1"] = "unknown" }) do
            D.recipes[-1] = text
            l = Src.For(197, { spell = -1 }, "A")
            eq(#l, 1, text); eq(l[1].kind, kind); eq(type(Src.Text(l[1])), "string")
        end
        -- auch beim Lehrer: Lehrer zuerst
        D.recipes[-1] = "1;v999999902;t"
        l = Src.For(197, { spell = -1 }, "A")
        eq(#l, 2); eq(l[1].kind, "trainer"); eq(l[2].kind, "vendor")
        D.recipes[-1], D.npcs[-1], D.npcs[-2], D.npcs[999999901], D.npcs[999999902] = nil, nil, nil, nil, nil
        -- Daten: alle Verweise auflösbar, jede Quelle hat einen Text
        for spell, text in pairs(D.recipes) do
            for ids in text:gmatch(";[vd]([%d,]+)") do
                for id in ids:gmatch("%d+") do eq(D.npcs[tonumber(id)] ~= nil, true, spell .. ": NPC " .. id) end
            end
            for _, s in ipairs(Src.For(197, { spell = spell }, "H")) do eq(Src.Text(s) ~= "", true) end
        end
    end)

    test("Handwerk: Ruf je Händler (Zentauren, Händlergunst, Hyjal)", function()
        local by = {}
        for _, s in ipairs(Src.For(197, { spell = 1257412 }, "A")) do if s.kind == "vendor" then by[s.name] = s end end
        eq(by.Molkar.rep.faction, 92); eq(by.Molkar.rep.standing, 6)
        eq(by.Gorhak.rep.faction, 93); eq(by.Gorhak.rep.standing, 8)
        eq(Src.Text(by.Gorhak):find(by.Gorhak.rep.label, 1, true) ~= nil, true)
        -- bei Alchemie ist es umgekehrt
        eq(Src.VendorRep("Molkar", 250979).standing, 8); eq(Src.VendorRep("Gorhak", 250979).standing, 6)
        -- Schritt der Route: Ruf nach Namen des Händlers
        eq(Src.For(197, { spell = 1, pattern = 254118, vendor = "Mivin Shadowweave (A) / Jim'bek (H)" }, "H")[1].rep.faction, 2587)
        -- Hyjal: Quest oder Spezialisierung
        local trousers, grips = Src.VendorRep("Aisarra Nightmeadow", 273952), Src.VendorRep("Aisarra Nightmeadow", 273953)
        eq(trousers.standing, 5); eq(trousers.quest, 96344)
        eq(grips.standing, 0); eq(grips.spec, "gloves")
        eq(Src.VendorRepText(trousers) ~= Src.VendorRepText(grips), true)
        eq(Src.VendorRep("Molkar", 1), nil); eq(Src.VendorRep("Niemand", 253974), nil)
        -- Anzahl je Händler wie in der Quelle
        local want = { Molkar = 12, Gorhak = 12, Kania = 2, ["Dala Fairmaw"] = 4, ["Aisarra Nightmeadow"] = 72,
            ["Apothecary Durelle"] = 20, ["Gor'mak"] = 33, ["Aza'bek"] = 3, Beneris = 30, Fizzlefuse = 21, Pawani = 45, ["Jim'bek"] = 31,
            ["Nina Surefire"] = 20, ["Stondry Darkhammer"] = 33, ["Kalsey Sanden"] = 3, Alynsia = 30, ["Fritz Fizzle"] = 21,
            ["Daniel Stitchsong"] = 45, ["Mivin Shadowweave"] = 31 }
        -- jedes Rezept mit Ruf kommt in den Quellen beim selben Händler vor
        local D, sold = ns.CraftSourceData, {}
        for _, text in pairs(D.recipes) do
            for part in text:gmatch("[^|]+") do
                local item = tonumber(part:match("^%d+"))
                for npc in (part:match(";v([%d,]+)") or ""):gmatch("%d+") do
                    local name = D.npcs[tonumber(npc)][1]
                    if Src.VendorRep(name, item) then sold[name] = (sold[name] or 0) + 1 end
                end
            end
        end
        for name in pairs(ns.CraftVendorRep.vendors) do eq(sold[name], want[name], name) end
    end)

    test("Handwerk: Bezugsquelle je Schritt – Lehrer, Händler nach Fraktion, gelernter Ort, Drop", function()
        local v = Src.VendorNames("Ulthir (A) / Algernon (H)")
        eq(#v, 2); eq(v[1].name, "Ulthir"); eq(v[1].fac, "A"); eq(v[2].name, "Algernon"); eq(v[2].fac, "H")
        eq(Src.VendorNames("Pexmit")[1].fac, nil)
        -- Rezept ohne Bauplan: Lehrer
        local list = Src.For(164, { spell = 2660, from = 1, to = 30 }, "A")
        eq(#list, 1); eq(list[1].kind, "trainer"); eq(type(list[1].map), "number")
        -- Bauplan mit zwei Händlern: nur der eigenen Fraktion
        local step = { spell = 17553, pattern = 13477, vendor = "Ulthir (A) / Algernon (H)" }
        list = Src.For(171, step, "A")
        eq(#list, 1); eq(list[1].name, "Ulthir"); eq(list[1].kind, "vendor"); eq(list[1].map, 1457)
        list = Src.For(171, step, "H")
        eq(#list, 1); eq(list[1].name, "Algernon")
        -- neutraler Händler für beide
        eq(Src.For(164, { spell = 10013, pattern = 8030 }, "H")[1].name, "Magnus Frostwake")
        -- Bauplan ohne feste Liste: Namen aus dem Guide, Ort im Spiel gelernt
        local saved = { Src.PATTERNS[13477], Src.DROPS[13477] }
        Src.PATTERNS[13477] = nil
        list = Src.For(171, step, "H")
        eq(list[1].name, "Algernon"); eq(list[1].map, nil, "Ort unbekannt")
        GuildPrideDB.craftNPCSeen = { Algernon = { map = 1458, x = 0.4, y = 0.6, line = 171 } }
        list = Src.For(171, step, "H")
        eq(list[1].map, 1458); eq(list[1].x, 0.4)
        -- Drop zusätzlich
        Src.DROPS[13477] = { { "Testgegner", 1434, 30, 40 } }
        list = Src.For(171, step, "A")
        eq(#list, 2); eq(list[2].kind, "drop"); eq(list[2].y, 0.4)
        eq(Src.Text(list[2]):find("Testgegner", 1, true) ~= nil, true)
        Src.PATTERNS[13477], Src.DROPS[13477] = saved[1], saved[2]
        GuildPrideDB.craftNPCSeen = nil
        -- Händler in einer Instanz: Ort als Text, wandernder Händler mit Hinweis
        local brd = Src.For(333, { spell = 25127, pattern = 20754 }, "A")
        eq(#brd, 2); eq(brd[2].place ~= nil, true); eq(brd[2].map, nil)
        local pex = Src.For(164, { spell = 1252365, pattern = 251468 }, "A")[1]
        eq(pex.move, true); eq(Src.Text(pex):find(ns.L["wechselt den Platz"], 1, true) ~= nil, true)
        -- Sammel-Schritt hat keine Quelle
        eq(#Src.For(186, { from = 1, to = 65, text = "Kupfer" }, "A"), 0)
        eq(Src.StepFor(164, 2660).from, 1)
    end)

    test("Handwerk: jeder Guide-Händler hat eine Bezugsquelle, Händler-Daten gültig", function()
        for line, steps in pairs(G.STEPS) do
            for _, s in ipairs(steps) do
                if s[5] then
                    eq(#Src.VendorNames(s[6]) > 0, true, G.Name(line) .. " " .. s[3] .. " hat Händler")
                end
            end
        end
        for line, steps in pairs(G.STEPS) do
            for _, s in ipairs(steps) do
                if s[5] then eq(Src.PATTERNS[s[5]] ~= nil, true, "Händlerliste für Bauplan " .. s[5]) end
            end
        end
        for item, rows in pairs(Src.PATTERNS) do
            for _, r in ipairs(rows) do
                eq(type(r[1]) == "string" and (r[2] == "A" or r[2] == "H" or r[2] == "N"), true, "Händler " .. item)
                if r[3] then
                    eq(type(r[3]) == "number" and r[4] >= 0 and r[4] <= 100 and r[5] >= 0 and r[5] <= 100, true, r[1])
                else
                    eq(type(r.place), "table", r[1] .. " ohne Karte braucht einen Ort")
                end
            end
        end
        for item, list in pairs(Src.DROPS) do
            for _, d in ipairs(list) do eq(type(d[1]) == "string" and type(d[2]) == "number", true, "Drop " .. item) end
        end
    end)

    test("Handwerk: Händlergunst je Kiste im Tooltip – leer, versiegelt, Stapel, unbekannt", function()
        eq(Tips.CrateFavor(248682), 5, "weiße Lehrlingskiste")
        eq(select(2, Tips.CrateFavor(248682)), false, "noch leer")
        eq(Tips.CrateFavor(248713), 40, "grüne Fachmannskiste")
        eq(Tips.CrateFavor(248768), 20, "versiegelt weiß Fachmann")
        eq(select(2, Tips.CrateFavor(248768)), true, "versiegelt")
        eq(Tips.CrateFavor(2589), nil, "Leinenstoff ist keine Kiste")
        -- alle Kisten haben eine Zahl oder sind bewusst „unbekannt“ (false)
        for id, v in pairs(Tips.CRATES) do
            eq(v.favor == false or (type(v.favor) == "number" and v.favor > 0), true, "Kiste " .. id)
        end
        local lines = Tips.CrateLines(248705, 3)
        eq(#lines >= 1, true)
        eq(lines[1][2]:find("20", 1, true) ~= nil, true, "20 je Kiste")
        eq(lines[1][2]:find("60", 1, true) ~= nil, true, "Stapel 3 = 60")
        eq(Tips.CrateLines(248705, 1)[1][2]:find("60", 1, true), nil, "einzeln ohne Summe")
        eq(Tips.CrateLines(248769, 1)[1][2], ns.L["noch unbekannt"], "Elite: Wert unbekannt")
        eq(Tips.CrateLines(248549, 1)[1][2], "5–40", "unbeschriftete Kiste: Spanne")
        eq(#Tips.CrateLines(2589, 1), 0)
        -- über den gemeinsamen Tooltip
        local b = ns.Tip.Build({ id = 248702, count = 1 })
        local found = false
        for _, l in ipairs(b.lines) do if l[1]:find(ns.L["Händlergunst"], 1, true) then found = true end end
        eq(found, true, "Zeile im GuildPride-Tooltip")
    end)

    test("Handwerk: Bauplan-Status je Charakter, Rezeptname aus Itemname", function()
        eq(Tips.RecipeNameOf("Pläne: Ebenholzklinge"), "Ebenholzklinge")
        GuildPrideDB.craftChars[Craft.Me()].profs[164] = { skill = 250, max = 300 }
        GuildPrideDB.craftChars["Twink"].profs = { [164] = { skill = 100, max = 150 } }
        GuildPrideDB.craftChars["Twink"].known = { [164] = { [10013] = true } }
        local st = Tips.PatternStatus(164, 10013, 257)
        local by = {}
        for _, s in ipairs(st) do by[s.name] = s.state end
        eq(by["Twink"], "known"); eq(by[Craft.Me()], "skill", "250 < 257")
        st = Tips.PatternStatus(164, 10013, 200)
        for _, s in ipairs(st) do by[s.name] = s.state end
        eq(by[Craft.Me()], "can")
        GuildPrideDB.craftChars["Twink"].profs = {}
        GuildPrideDB.craftChars[Craft.Me()].profs[164] = { skill = 10, max = 75 }
    end)

    test("Handwerk: Handels-Chat erkennt Anfragen und was du herstellen kannst", function()
        eq(Tips.IsRequest("LF Schmied für [Ebenholzklinge]"), true)
        eq(Tips.IsRequest("WTS Kupfererz"), false)
        GuildPrideDB.craftReagents = { [2660] = { made = 1, out = 2862, r = { { 2835, 1 } } } }
        GuildPrideDB.craftChars[Craft.Me()].known = { [164] = { [2660] = true } }
        local id, who = Tips.CanMake("suche |Hitem:2862::::|h[Wetzstein]|h")
        eq(id, 2862); eq(who[1], Craft.Me())
        eq(Tips.RecipeForItem(2862), 2660)
    end)

    test("Handwerk: Alt-Klick auf Rezept-Link trackt", function()
        Track.Clear()
        eq(Tips.TrackLink("enchant:2660"), true)
        eq(Track.DB().recipes[2660], 1)
        eq(Tips.TrackLink("item:2862"), true, "Item → Rezept")
        eq(Track.DB().recipes[2660], 2)
        Track.Clear()
    end)

    test("Handwerk: Sammelpunkte – Farbe, doppelte, grau → nächste Stufe", function()
        eq(Gather.Color(65, 50), "red"); eq(Gather.Color(65, 70), "orange"); eq(Gather.Color(65, 100), "yellow")
        eq(Gather.Color(65, 150), "green"); eq(Gather.Color(65, 170), "gray")
        GuildPrideDB.craftNodes = {}
        eq(Gather.Record(1429, 0.5, 0.5, 2770), true)
        eq(Gather.Record(1429, 0.501, 0.502, 2770), false, "gleiches Vorkommen")
        eq(Gather.Record(1429, 0.6, 0.5, 2770), true)
        eq(Gather.Record(1429, 0.6, 0.5, 99999), false, "kein Sammel-Item")
        local byID = C_Item.GetItemNameByID
        C_Item.GetItemNameByID = function() return nil end
        eq(Gather.GrayHint(2770, 110), nil, "Name noch nicht geladen: kein #id im Chat")
        C_Item.GetItemNameByID = function(id) return "Item" .. id end
        eq(Gather.GrayHint(2770, 110) ~= nil, true, "Kupfer grau ab 101")
        eq(Gather.GrayHint(2770, 50), nil)
        eq(Gather.NextTier(186, 110), 2771, "Zinn; seltenes Silber wird nicht empfohlen")
        C_Item.GetItemNameByID = byID
    end)

    test("Handwerk: Rezepte für Händlergunst – je Beruf, Preis, Händler deiner Fraktion, Suche", function()
        W.Load("GuildPrideCraftFavor.lua")
        local F = ns.CraftFavor
        local all = 0
        for _, line in ipairs(F.ORDER) do
            local list = F.RECIPES[line]
            eq(type(list) == "table" and #list > 0, true, G.Name(line) .. " hat Gunst-Rezepte")
            for i = 2, #list do eq(list[i][2] >= list[i - 1][2], true, G.Name(line) .. " nach Fertigkeit sortiert") end
            eq(F.Vendor(line, "Alliance") ~= nil and F.Vendor(line, "Horde") ~= nil, true, G.Name(line) .. ": Händler beider Fraktionen")
            all = all + #list
        end
        eq(all, 314, "alle Rezepte von Wowhead (Stand 2026-12-09)")
        local line, e = F.Find(251365)
        eq(line, 164); eq(e[2], 45); eq(e[3], 30)
        eq(F.Total(185), 30 + 30 + 30 + 60 + 60 + 90, "Kochen zusammen")
        -- Zeilen: Händler (Allianz im Testgerüst), Summe, dann die Rezepte
        local lines = F.Lines(164, "", 100)
        eq(lines[1].text:find("Stondry Darkhammer", 1, true) ~= nil, true, "Allianz-Händler")
        eq(lines[2].text:find(tostring(F.Total(164)), 1, true) ~= nil, true, "Summe genannt")
        eq(#lines, 2 + #F.RECIPES[164])
        eq(lines[3].id, F.RECIPES[164][1][1])
        eq(lines[3].text:find("|cff40c040", 1, true) ~= nil, true, "lernbar mit 100: grün")
        eq(lines[#lines].text:find("|cff808080", 1, true) ~= nil, true, "noch zu hoch: grau")
        eq(lines[3].text:find("30", 1, true) ~= nil, true, "Preis in der Zeile")
        -- Suche über den Namen
        local hits = F.Lines(164, "hammer", 100)
        eq(#hits, 2 + 3, "drei Schmiedehämmer")
        eq(#F.Lines(164, "gibtsnicht", 100), 3, "leer: ein Hinweis")
    end)

    test("Handwerk: Angel-Leiste und Sammelpunkte bleiben aus, wenn man sie abschaltet", function()
        -- Früher lagen Fänge und Punkte unter dem Schalter-Namen: der erste Fang schaltete wieder ein
        GuildPrideDB.craftFish, GuildPrideDB.craftNodes = false, false
        Fish.session = {}
        Fish.Record(6291, 1)
        Gather.Record(1429, 0.3, 0.3, 2770)
        eq(GuildPrideDB.craftFish, false, "Angel-Leiste bleibt aus")
        eq(GuildPrideDB.craftNodes, false, "Sammelpunkte bleiben aus")
        eq(type(GuildPrideDB.craftFishStats), "table")
        eq(type(GuildPrideDB.craftNodeList), "table")
        -- alte Daten unter dem Schalter-Namen ziehen um, der Schalter wird wieder ein Schalter
        GuildPrideDB.craftFishStats, GuildPrideDB.craftNodeList = nil, nil
        GuildPrideDB.craftFish = { total = { [6291] = 7 } }
        GuildPrideDB.craftNodes = { [1429] = { { 0.1, 0.1, 2770, 1 } } }
        ns.MigrateSwitchData(GuildPrideDB)
        eq(GuildPrideDB.craftFish, true); eq(GuildPrideDB.craftNodes, true)
        eq(GuildPrideDB.craftFishStats.total[6291], 7)
        eq(#GuildPrideDB.craftNodeList[1429], 1)
        eq(Fish.Stats().total[6291], 7)
        GuildPrideDB.craftFish, GuildPrideDB.craftNodes = true, true
        GuildPrideDB.craftFishStats, GuildPrideDB.craftNodeList = nil, nil
    end)

    test("Handwerk: Angeln – bester Köder, Fang zählen", function()
        stock[6530] = 2; stock[6529] = 5
        eq(Fish.BestLure(), 6530, "Nachtkriecher vor Glänzendem Tand")
        Fish.session = {}
        GuildPrideDB.craftFishStats = nil
        Fish.Record(6291, 3)
        W.itemInfo[6291] = { quality = 1, bindType = 0, classID = 7, sellPrice = 4 }   -- Rohe Brassbarbe: 4 Kupfer beim Händler
        local v, n = Fish.SessionValue()
        eq(n, 3)
        eq(v, 12, "Händlerpreis zählt, auch ohne AH-Preis")
        W.itemInfo[6291] = nil
        eq(Fish.Stats().total[6291], 3)
        stock[6530] = 0; stock[6529] = 0
    end)

    test("Handwerk: Angeln – wo beißt was (feste Liste plus eigene Fänge)", function()
        GuildPrideDB.craftFishStats = nil
        Fish.session = {}
        local saved = Fish.ZONES
        Fish.ZONES = { [6291] = { 1429, 1426, ord = 1 }, [6289] = { 1436, ord = 2, note = "night" } }
        Fish.Record(6303, 2, 1411)          -- nicht in der Liste, aber selbst gefangen
        Fish.Record(6291, 1, 1436)
        Fish.Record(6291, 4, 1436)
        local z = Fish.ZonesOf(6291)
        eq(z[1].map, 1436, "eigener Fang zuerst"); eq(z[1].caught, 5); eq(#z, 3)
        local here = Fish.Here(1436)
        eq(here[1], 6291, "nach Reihenfolge sortiert"); eq(here[2], 6289)
        eq(Fish.Here(1411)[1], 6303)
        eq(#Fish.Here(9999), 0)
        eq(Fish.IsFish(6303), true); eq(Fish.IsFish(2589), false)
        eq(Fish.NoteText(6289), ns.L["nur nachts"])
        eq(#Fish.AllFish(), 3)
        local lines, ids = Fish.ListLines()
        eq(#lines, 3); eq(#ids, 3)
        eq(Fish.ShowFish(6291), true)
        eq(Fish.mapFish, 6291)
        eq(Fish.ShowFish(12345), false, "unbekannter Fisch")
        Fish.Record(6291, 1, nil)            -- ohne Gebiet: nur gezählt
        eq(Fish.Stats().total[6291], 6)
        Fish.ZONES, Fish.mapFish = saved, nil
        GuildPrideDB.craftFishStats = nil
    end)

    test("Handwerk: Angeln – unbekannte Fischnamen werden nachgeladen statt #ID", function()
        local Craft = ns.Craft
        local origName, origReq = Craft.ItemName, C_Item.RequestLoadItemDataByID
        local known, asked = {}, {}
        Craft.ItemName = function(id) return known[id] or ("#" .. id) end
        C_Item.RequestLoadItemDataByID = function(id) asked[#asked + 1] = id end
        Fish.pending = {}
        local n = Fish.Name(6291)
        eq(n:find("#", 1, true), nil, "keine ID im Text")
        eq(asked[1], 6291, "Daten angefordert"); eq(Fish.pending[6291], true)
        known[6291] = "Rohe Brassbarbe"
        eq(Fish.OnItemInfo(6291), true, "angeforderter Fisch frischt auf")
        eq(Fish.pending[6291], nil)
        eq(Fish.OnItemInfo(2589), false, "fremdes Item: nichts tun")
        eq(Fish.Name(6291), "Rohe Brassbarbe")
        -- Vorladen fordert nur, was fehlt
        asked = {}
        Fish.Preload()
        local hit = {}
        for _, id in ipairs(asked) do hit[id] = true end
        eq(hit[6291], nil, "bekannter Fisch nicht angefordert"); eq(hit[6303], true)
        local lines = Fish.ListLines()
        for _, l in ipairs(lines) do eq(l:find("#%d"), nil, "Liste ohne #ID") end
        Craft.ItemName, C_Item.RequestLoadItemDataByID = origName, origReq
        Fish.pending = {}
    end)

    test("Handwerk: Angeln – Fischliste ist gültig", function()
        for id, z in pairs(Fish.ZONES) do
            eq(type(id) == "number" and #z > 0, true, "Fisch " .. tostring(id) .. " hat Gebiete")
            for _, m in ipairs(z) do eq(type(m), "number") end
            eq(z.note == nil or Fish.NOTES[z.note] ~= nil, true, "Hinweis bekannt")
        end
    end)

    test("Handwerk: Angeln – Fang aus der Beute-Chatzeile, nur direkt nach dem Angeln", function()
        LOOT_ITEM_SELF = "Ihr erhaltet Beute: %s."
        LOOT_ITEM_SELF_MULTIPLE = "Ihr erhaltet Beute: %sx%d."
        LOOT_ITEM_PUSHED_SELF = "Ihr bekommt einen Gegenstand: %s."
        LOOT_ITEM_PUSHED_SELF_MULTIPLE = "Ihr bekommt einen Gegenstand: %sx%d."
        local link = "|cffffffff|Hitem:6291::::::::20:::::|h[Rohe Brassbarbe]|h|r"
        local id, n = Fish.ParseLoot("Ihr erhaltet Beute: " .. link .. "x3.")
        eq(id, 6291); eq(n, 3)
        id, n = Fish.ParseLoot("Ihr erhaltet Beute: " .. link .. ".")
        eq(id, 6291); eq(n, 1)
        eq(Fish.ParseLoot("Thrall erhält Beute: " .. link .. "."), nil, "fremde Beute zählt nicht")
        Fish.fishUntil = 0
        eq(Fish.FromFishing(), false)
        Fish.fishUntil = GetTime() + 5
        eq(Fish.FromFishing(), true)
        W.Advance(6)
        eq(Fish.FromFishing(), false, "Zeitfenster abgelaufen")
    end)

    test("Handwerk: Angel-Taste – Tasten und Maustasten richtig benannt", function()
        eq(Fish.KeyName("F"), "F")
        eq(Fish.KeyName("F", true, true, true), "ALT-CTRL-SHIFT-F", "Blizzard-Reihenfolge")
        eq(Fish.KeyName("Button4"), "BUTTON4")
        eq(Fish.KeyName("MiddleButton", true), "SHIFT-BUTTON3")
        eq(Fish.KeyName("LeftButton"), nil, "linke Maustaste tabu")
        eq(Fish.KeyName("RightButton"), nil)
        eq(Fish.KeyName("LSHIFT", true), nil, "nur Umschalt wartet weiter")
        eq(Fish.KeyName("ESCAPE"), false, "Esc bricht ab")
        eq(Fish.IsFishing(7620), true)
        eq(Fish.IsFishing(18248), true, "höherer Rang")
        GuildPrideDB.craftFishKey = "F"
        eq(Fish.Key(), "F")
        GuildPrideDB.craftFishKey = nil
        eq(Fish.Key(), nil)
    end)

    W.Load("GuildPrideCraftSell.lua")
    local Sell = ns.CraftSell
    test("Handwerk: Verkaufs-Berater – Händler, AH, nachsehen oder behalten", function()
        local oldAH = ns.AH
        ns.AH = { Key = function(id) return id end,
            PriceFor = function(id) return ({ [90002] = 5000, [90003] = 110, [90004] = 5000, [90007] = 900 })[id] end }
        ns.AH.Money = function(c)
            local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
            local o = {}
            if g > 0 then o[#o + 1] = g .. "g" end
            if s > 0 then o[#o + 1] = s .. "s" end
            if k > 0 or #o == 0 then o[#o + 1] = k .. "c" end
            return table.concat(o, " ")
        end
        W.itemInfo[90001] = { quality = 0, bindType = 0, classID = 15, sellPrice = 30 }   -- grau
        W.itemInfo[90002] = { quality = 1, bindType = 0, classID = 7, sellPrice = 100 }   -- AH viel besser
        W.itemInfo[90003] = { quality = 1, bindType = 0, classID = 7, sellPrice = 100 }   -- AH kaum besser
        W.itemInfo[90004] = { quality = 3, bindType = 1, classID = 4, sellPrice = 800 }   -- seelengebunden
        W.itemInfo[90005] = { quality = 2, bindType = 2, classID = 2, sellPrice = 400 }   -- grün, kein AH-Preis
        W.itemInfo[90006] = { quality = 1, bindType = 1, classID = 12, sellPrice = 0 }    -- Quest
        W.itemInfo[90007] = { quality = 1, bindType = 0, classID = 7, sellPrice = 10 }    -- Tracker braucht 3
        eq(Sell.Advice(90001, 4).verdict, "vendor", "grau zum Händler")
        eq(Sell.Advice(90001, 4).vendor, 120)
        local a = Sell.Advice(90002, 2)
        eq(a.verdict, "ah"); eq(a.ah, 9500, "5 % Gebühr abgezogen")
        eq(Sell.Advice(90003, 1).verdict, "vendor", "AH lohnt nicht")
        eq(Sell.Advice(90004, 1).verdict, "vendor", "gebunden geht nicht ins AH")
        eq(Sell.Advice(90005, 1).verdict, "check")
        eq(Sell.Advice(90005, 1, true).verdict, "vendor", "in der Tasche gebunden")
        eq(Sell.Advice(90006, 1).verdict, "keep", "Quest behalten")
        Track.Clear()
        Track.AddItem(90007, 3)
        eq(Sell.Advice(90007, 2).verdict, "keep", "Tracker braucht alles")
        local b = Sell.Advice(90007, 10)
        eq(b.keep, 3); eq(b.sell, 7); eq(b.verdict, "ah", "Überschuss ins AH")
        eq(b.ah, math.floor(900 * 0.95 * 7 + 0.5))
        -- Tooltip: eine klare Empfehlung in Großbuchstaben, darunter Preise und Unterschied
        Track.Clear()
        local function Lines(id, bound, link) local h, d = Sell.TooltipLines(id, bound, link); return h or "", d or "" end
        local h, d = Lines(90006); eq(h:find("BEHALTEN", 1, true) ~= nil, true); eq(d:find("Quest", 1, true) ~= nil, true)
        h = Lines(90001); eq(h:find("HÄNDLER", 1, true) ~= nil, true); eq(h:find("AUKTIONSHAUS", 1, true), nil)
        h, d = Lines(90002); eq(h:find("AUKTIONSHAUS", 1, true) ~= nil, true); eq(h:find("HÄNDLER", 1, true), nil)
        eq(d:find("+46s 50c", 1, true) ~= nil, true, "Unterschied nach Gebühr: " .. d)
        h, d = Lines(90003); eq(h:find("HÄNDLER", 1, true) ~= nil, true); eq(d:find("nur +4c", 1, true) ~= nil, true, "AH bringt kaum mehr: " .. d)
        h = Lines(90005); eq(h:find("NACHSEHEN", 1, true) ~= nil, true)
        h, d = Lines(90005, true); eq(h:find("HÄNDLER", 1, true) ~= nil, true, "gebunden"); eq(d:find("Auktionshaus", 1, true), nil)
        -- Farbmarke in den Taschen: nur mit Schalter, gleiche Empfehlung wie im Tooltip
        GuildPrideDB.bagMarks = nil; eq(Sell.BagMark("item:90001:"), nil)
        GuildPrideDB.bagMarks = true
        eq(Sell.BagMark("item:90001:"), "vendor"); eq(Sell.BagMark("item:90002:"), "ah"); eq(Sell.BagMark("item:90006:"), "keep"); eq(Sell.BagMark("item:90005:"), "check")
        eq(Sell.BagMark(nil), nil); eq(Sell.BagMark("spell:1"), nil)
        W.itemInfo[90001].quality = 2; eq(Sell.BagMark("item:90001:"), "vendor", "kurz gemerkt")
        W.itemInfo[90001].quality = 0
        GuildPrideDB.bagMarks = nil
        -- ohne jeden Wert (Ruhestein): behalten; angelegt: behalten; besser als dein Teil: behalten
        W.itemInfo[90008] = { quality = 1, bindType = 1, classID = 15, sellPrice = 0 }
        h, d = Lines(90008); eq(h:find("BEHALTEN", 1, true) ~= nil, true); eq(d:find("kein Verkaufswert", 1, true) ~= nil, true)
        local oldItem, oldScales = C_Item, ns.Scales
        C_Item = setmetatable({ IsEquippedItem = function(id) return id == 90004 end }, { __index = oldItem })
        h, d = Lines(90004); eq(h:find("BEHALTEN", 1, true) ~= nil, true); eq(d:find("angelegt", 1, true) ~= nil, true)
        C_Item = oldItem
        ns.Scales = { Compare = { Verdict = function() return "up" end } }
        h, d = Lines(90005, false, "item:90005"); eq(h:find("BEHALTEN", 1, true) ~= nil, true); eq(d:find("besser", 1, true) ~= nil, true)
        ns.Scales = oldScales
        W.itemInfo[90008] = nil
        eq(GetItemInfo, nil, "wie in Forever: kein globales GetItemInfo")
        eq(ns.CraftFish.ItemValue(90001), 30)
        for id = 90001, 90007 do W.itemInfo[id] = nil end
        ns.AH = oldAH
    end)

    test("Handwerk: Lexikon zeigt alle Rezepte, wer sie kann, Filter fehlende", function()
        GuildPrideDB.craftAll = { [164] = { [2660] = true, [99001] = true } }
        GuildPrideDB.craftChars[Craft.Me()].known = { [164] = { [2660] = true } }
        local all = Win.CodexLines(164, "", false)
        eq(#all >= #G.STEPS[164] - 5, true, "Guide-Rezepte dabei")
        local miss = Win.CodexLines(164, "", true)
        for _, l in ipairs(miss) do eq(l.recipe ~= 2660, true, "gelerntes fehlt nicht") end
        local hit = Win.CodexLines(164, "rezept99001", false)
        eq(#hit, 1)
        GuildPrideDB.craftAll = nil
    end)

    test("Handwerk: günstigster Weg – selbst herstellen schlägt kaufen", function()
        local oldAH = ns.AH
        ns.AH = { Key = function(id) return id end, PriceFor = function(id) return ({ [2840] = 100, [2770] = 20 })[id] end }
        GuildPrideDB.craftVendor = nil
        GuildPrideDB.craftReagents = { [2657] = { made = 1, out = 2840, r = { { 2770, 1 } } } }   -- Kupfer schmelzen
        GuildPrideDB.craftChars[Craft.Me()].known = { [186] = { [2657] = true } }
        local p, how, via = Craft.CheapestPrice(2840)
        eq(p, 20); eq(how, "craft"); eq(via, 2657)
        GuildPrideDB.craftChars[Craft.Me()].known = {}
        p, how = Craft.CheapestPrice(2840)
        eq(p, 100); eq(how, "ah", "kann keiner schmelzen")
        GuildPrideDB.craftVendor = { [2840] = { p = 50 } }
        p, how = Craft.CheapestPrice(2840)
        eq(p, 50); eq(how, "vendor")
        GuildPrideDB.craftVendor = nil
        ns.AH = oldAH
    end)

    test("Handwerk: günstigste Route – Daten passen zusammen", function()
        W.Load("GuildPrideCraftSkillData.lua")
        W.Load("GuildPrideCraftRouteData.lua")
        W.Load("GuildPrideCraftRoute.lua")
        local n = 0
        for line, list in pairs(ns.CraftRouteData.lines) do
            eq(G.STEPS[line] ~= nil, true, "Beruf " .. line)
            for id, e in pairs(list) do
                n = n + 1
                local d = ns.RecipeSkillData.spells[id]
                eq(type(d) == "table" and #d == 5, true, "Stufen: " .. id)
                eq(#e[4] >= 2 and #e[4] % 2 == 0, true, "Zutaten: " .. id)
            end
        end
        eq(n > 300, true, "Rezepte: " .. n)
    end)

    test("Handwerk: günstigste Route – Versuche je Punkt", function()
        local R = ns.CraftRoute
        local d = { 25, 25, 45, 65, 85 }
        eq(R.Tries(d, 24), nil); eq(R.Tries(d, 25), 1); eq(R.Tries(d, 45) > 1, true)
        eq(R.Tries(d, 65), 4); eq(R.Tries(d, 85), nil, "grau"); eq(R.Tries(d, 5, 1), 1, "Startrezept")
    end)

    test("Handwerk: günstigste Route – Preise entscheiden, Standard bleibt sonst", function()
        local R, oldAH, oldCheap = ns.CraftRoute, ns.AH, GuildPrideDB.craftCheap
        local price = {}
        ns.AH = { Key = function(id) return id end, PriceFor = function(id) return price[id] end, Money = tostring }
        GuildPrideDB.craftReagents, GuildPrideDB.craftVendor, GuildPrideDB.craftAll = {}, nil, nil
        local ok, err = pcall(function()
            -- ausgeschaltet oder ohne jeden Preis: Standardroute
            R.Set(false)
            eq(#G.Steps(164), #G.StandardSteps(164))
            R.Set(true)
            eq(#G.Steps(164), #G.StandardSteps(164), "ohne Preise")
            eq(R.Summary(164):find(G.Name(164), 1, true) ~= nil, true)
            -- jede Route ist lückenlos und jeder Schritt bringt Punkte
            for id = 1, 25000 do price[id] = 100 end
            R.Invalidate()
            for _, line in ipairs({ 164, 165, 171, 197, 202, 333, 185, 129 }) do
                local steps = G.Steps(line)
                eq(steps[1].from, 1); eq(steps[#steps].to, 300, "Ende " .. line)
                for i = 2, #steps do eq(steps[i].from, steps[i - 1].to, line .. " ohne Lücke bei " .. steps[i].from) end
                for _, s in ipairs(steps) do
                    if s.spell then eq(s.count >= 1, true); eq(s.to > s.from, true) end
                end
            end
            -- teures Kupfer, billige Steine: der Weg geht über die Steine, und umgekehrt
            local function spellAt(line, k)
                for _, s in ipairs(G.Steps(line)) do if k >= s.from and k < s.to then return s.spell end end
            end
            price[2835], price[2840] = 1, 100000; R.Invalidate()
            eq(spellAt(164, 30), 2660, "Wetzstein: ein Stein, 1,3 Versuche")
            eq(spellAt(164, 40), 3320, "Schleifstein: zwei Steine, ein Versuch")
            price[2835], price[2840] = 100000, 1; R.Invalidate()
            eq(spellAt(164, 30) ~= 2660 and spellAt(164, 40) ~= 3320, true)
            -- Werkzeug-Schritte der Standardroute bleiben
            eq(spellAt(333, 100), 7795)
            eq(spellAt(333, 10), nil, "entzaubern")
            -- nie teurer als die Standardroute
            local _, info = R.Compute(171)
            eq(info.priced > 0, true)
            if info.standard and info.priced == info.points then eq(info.cost <= info.standard * 1.02 + 20000, true) end
            -- Sammelberufe: unverändert
            eq(R.Steps(186), nil); eq(#G.Steps(186) > 0, true)
        end)
        R.Set(oldCheap)
        ns.AH = oldAH
        if not ok then error(err, 0) end
    end)

    test("Angeln: geschützte Chat-Nachricht über Beute wird übergangen", function()
        local SECRET = {}
        local oldSecret = issecretvalue
        issecretvalue = function(v) return v == SECRET end
        local ok, err = pcall(W.Fire, "CHAT_MSG_LOOT", SECRET)
        issecretvalue = oldSecret
        eq(ok, true, tostring(err))
    end)

    test("Angeln: Leiste lässt sich im Kampf nicht verschieben (sichere Knöpfe darin)", function()
        local F = ns.CraftFish
        local old = { CreateFrame, InCombatLockdown, F.HasPole, GuildPrideDB.craftFish, GuildPrideDB.craftFishPos }
        local bar, combat, starts, stops = nil, false, 0, 0
        CreateFrame = function(kind, name, ...)
            local f = old[1](kind, name, ...)
            if name == "GuildPrideFishBar" then
                bar = f
                f.StartMoving = function() starts = starts + 1 end
                f.StopMovingOrSizing = function() stops = stops + 1 end
                f.GetPoint = function() return "CENTER", nil, "CENTER", 10, 20 end
            end
            return f
        end
        InCombatLockdown = function() return combat end
        F.HasPole = function() return true end
        GuildPrideDB.craftFish = true
        local ok, err = pcall(function()
            F.Update()
            eq(bar ~= nil, true, "Leiste gebaut")
            local start, stop = bar:GetScript("OnDragStart"), bar:GetScript("OnDragStop")
            start(bar); stop(bar)
            eq(starts, 1, "außerhalb des Kampfes"); eq(stops, 1); eq(GuildPrideDB.craftFishPos[3], 10)
            combat = true
            start(bar); stop(bar)
            eq(starts, 1, "im Kampf kein Ziehen"); eq(stops, 1, "im Kampf auch kein Loslassen")
            -- Kampf beginnt beim Ziehen: vor der Sperre anhalten und Platz merken
            combat = false
            GuildPrideDB.craftFishPos = nil
            start(bar)
            F.OnEvent(nil, "PLAYER_REGEN_DISABLED")
            eq(stops, 2, "Ziehen beendet"); eq(GuildPrideDB.craftFishPos[4], 20)
            combat = true
            stop(bar)
            eq(stops, 2, "Loslassen danach tut nichts")
        end)
        combat = false
        F.HasPole = function() return false end
        F.Update()
        CreateFrame, InCombatLockdown, F.HasPole, GuildPrideDB.craftFish, GuildPrideDB.craftFishPos = unpack(old, 1, 5)
        if not ok then error(err, 0) end
    end)

    C_Item, C_Spell = oldCItem, oldSpell
    GuildPrideDB.craftChars, GuildPrideDB.craftReagents, GuildPrideDB.craftTrack = nil, nil, nil
end
