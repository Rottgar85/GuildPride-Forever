-- Tests für die Buff-Food- und Erholungs-Erinnerung (aus tests/run.lua aufgerufen)
return function(test, eq, W, ns)
    W.Load("GuildPrideBuffs.lua")
    local B = ns.Buffs

    test("Buff-Food: englischer Tooltip, Ausdauer und Willenskraft", function()
        local s = B.ParseFood({ "Tender Wolf Steak", "Requires Level 40",
            "Use: Restores 1392 health over 27 sec. Must remain seated while eating. If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min." })
        eq(s.sta, 12, "Ausdauer"); eq(s.spi, 12, "Willenskraft"); eq(s.hp5, nil, "Heilung davor zählt nicht")
    end)

    test("Buff-Food: deutscher Tooltip mit Zeit vor dem Wert", function()
        local s = B.ParseFood({ "Benutzen: Stellt im Verlauf von 27 Sek. 1392 Punkt(e) Gesundheit wieder her. Ihr müsst beim Essen sitzen bleiben. Wenn Ihr mindestens 10 Sek. mit Essen verbringt, werdet Ihr satt und erhaltet 15 Min. lang 20 Stärke." })
        eq(s.str, 20, "Stärke"); eq(s.hp5, nil, "Gesundheit vor „satt“ zählt nicht")
    end)

    test("Buff-Food: „Satt“ in Anführungszeichen", function()
        local s = B.ParseFood({ "Benutzen: Wenn Ihr mindestens 10 Sek. mit Essen verbringt, erhaltet Ihr den Effekt „Satt“ und 15 Min. lang 12 Ausdauer und Willenskraft." })
        eq(s and s.sta, 12, "Ausdauer"); eq(s and s.spi, 12, "Willenskraft")
        s = B.ParseFood({ "Benutzen: ... werdet Ihr 'Satt' und erhaltet 15 Min. lang 10 Beweglichkeit." })
        eq(s and s.agi, 10, "einfache Anführungszeichen")
    end)

    test("Buff-Food: Mana alle 5 Sek. und kein Buff-Food", function()
        local s = B.ParseFood({ "Use: ... you will become well fed and gain 8 Mana every 5 seconds for 10 min." })
        eq(s.mp5, 8, "Mana/5")
        eq(B.ParseFood({ "Use: Restores 874 health over 27 sec." }), nil, "normales Essen")
        eq(B.ParseFood({ "Ein Sattel aus Leder", "Benutzen: Sattelt das Pferd." }), nil, "„Sattel“ ist nicht satt")
        eq(B.ParseFood({ "Satt und zufrieden" }), nil, "nur die Benutzen-Zeile zählt")
    end)

    test("Buff-Food: Krieger nimmt Stärke, Magier Mana", function()
        local list = {
            { id = 1, score = B.Score({ sta = 12, spi = 12 }, "WARRIOR") },
            { id = 2, score = B.Score({ str = 20 }, "WARRIOR") },
            { id = 3, score = B.Score({ mp5 = 8 }, "WARRIOR") },
        }
        eq(B.Sort(list)[1].id, 2, "Krieger")
        list = {
            { id = 1, score = B.Score({ sta = 12, spi = 12 }, "MAGE") },
            { id = 2, score = B.Score({ str = 20 }, "MAGE") },
            { id = 3, score = B.Score({ mp5 = 8 }, "MAGE") },
        }
        eq(B.Sort(list)[1].id, 3, "Magier")
        eq(B.Sort(list)[3].id, 2, "Stärke für Magier zuletzt")
    end)

    test("Buff-Food: gleiche Punkte -> größerer Stapel zuerst", function()
        local list = { { id = 5, score = 10, count = 2 }, { id = 9, score = 10, count = 7 } }
        eq(B.Sort(list)[1].id, 9)
        eq(B.StatText({ sta = 12, spi = 12 }), "+12 Ausdauer, +12 Willenskraft")
    end)

    test("Buff-Food: nur der Buff „Satt“ zählt, nicht andere Buffs mit Essens-Symbol", function()
        local oldAuras, oldSpell = C_UnitAuras, C_Spell
        local auras = {}
        C_Spell = { GetSpellName = function(id) return id == 19705 and "Satt" or nil end }
        C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
        auras = { { name = "Essen", icon = 136000, spellId = 433 },
                  { name = "Mondfrucht-Leckerei", icon = 136000, spellId = 12345 } }
        eq((B.ReadAuras()), false, "Essen/andere Buffs mit gleichem Symbol sind nicht satt")
        auras = { { name = "Satt", icon = 136000, spellId = 19705 } }
        eq((B.ReadAuras()), true, "Satt")
        auras = { { name = "Well Fed", icon = 136000, spellId = 19706 } }
        eq((B.ReadAuras()), true, "englischer Client")
        C_UnitAuras, C_Spell = oldAuras, oldSpell
    end)

    test("Buff-Food: Rezepte sind kein Essen (nur hergestelltes Essen zählt)", function()
        -- Rezept-Tooltip enthält unten den Tooltip des fertigen Essens
        eq(B.ParseFood({ "Rezept: Gebratener Raptorschenkel", "Benötigt Kochkunst (165)",
            "Benutzen: Lehrt Euch, wie man einen Gebratenen Raptorschenkel kocht.", "",
            "Gebratener Raptorschenkel",
            "Benutzen: Wenn Ihr mindestens 10 Sek. mit Essen verbringt, erhaltet Ihr den Effekt „Satt“ und 15 Min. lang 12 Ausdauer und Willenskraft." }),
            nil, "deutsches Rezept")
        eq(B.ParseFood({ "Recipe: Cooked Glossy Mightfish", "Use: Teaches you how to cook Cooked Glossy Mightfish.",
            "Cooked Glossy Mightfish", "Use: ... you will become well fed and gain 10 Stamina for 10 min." }),
            nil, "englisches Rezept")
        eq(B.IsRecipe(9), true); eq(B.IsRecipe(0), false); eq(B.IsRecipe(nil), false)
    end)

    test("Buff-Food: Vorwarnung kurz bevor „Satt“ ausläuft, Restzeit aus dem Buff", function()
        eq(B.NeedFood(false, nil), true, "nicht satt")
        eq(B.NeedFood(true, nil), false, "satt ohne Restzeit")
        eq(B.NeedFood(true, 600), false, "noch 10 Min.")
        eq(B.NeedFood(true, 90), true, "nur noch 90 Sek.")
        eq(B.NeedFood(true, 240, 300), true, "Bereitschaftscheck: weniger als 5 Min.")
        eq(B.NeedFood(nil, nil), false, "unbekannt (Kampf)")
        local oldAuras, oldSpell = C_UnitAuras, C_Spell
        C_Spell = { GetSpellName = function(id) return id == 19705 and "Satt" or nil end }
        local t = GetTime()
        C_UnitAuras = { GetAuraDataByIndex = function(_, i)
            return i == 1 and { name = "Satt", icon = 136000, spellId = 19705, expirationTime = t + 100 } or nil end }
        local fed, _, _, left = B.ReadAuras()
        eq(fed, true); eq(math.floor(left + 0.5), 100, "Restzeit in Sek.")
        C_UnitAuras, C_Spell = oldAuras, oldSpell
    end)

    test("Buff-Food: Schalter „nur in Instanzen und Gruppen“", function()
        local oldInst, oldGroup = IsInInstance, IsInGroup
        local inst, typ, grp = false, "none", false
        IsInInstance = function() return inst, typ end
        IsInGroup = function() return grp end
        GuildPrideDB.buffFoodGroupOnly = nil
        eq(B.FoodHere(), true, "ohne Schalter überall")
        GuildPrideDB.buffFoodGroupOnly = true
        eq(B.FoodHere(), false, "allein in der Welt")
        grp = true; eq(B.FoodHere(), true, "in der Gruppe")
        grp = false; inst, typ = true, "raid"; eq(B.FoodHere(), true, "im Schlachtzug")
        GuildPrideDB.buffFoodGroupOnly = nil
        IsInInstance, IsInGroup = oldInst, oldGroup
    end)

    -- Gemeinsame Ersatz-Daten: Gegenstände und Tooltips nach ID
    local TIPS = {
        [100] = { "Raptorschenkel", "Benutzen: ... erhaltet Ihr den Effekt „Satt“ und 15 Min. lang 12 Ausdauer und Willenskraft." },
        [101] = { "Würziges Brot", "Benutzen: ... erhaltet Ihr den Effekt „Satt“ und 15 Min. lang 6 Ausdauer und Willenskraft." },
        [200] = { "Brot", "Benutzen: Stellt 243 Gesundheit wieder her." },
        [300] = { "Kupfererz" },
    }
    local function WithItems(fn)
        local oldItem, oldTip = C_Item, C_TooltipInfo
        C_Item = { GetItemInfoInstant = function(id) if TIPS[id] then return id, "", "", "", 1, id == 300 and 7 or 0, 0 end end }
        C_TooltipInfo = { GetItemByID = function(id)
            local lines = {}
            for _, l in ipairs(TIPS[id] or {}) do lines[#lines + 1] = { leftText = l } end
            return { lines = lines }
        end }
        local ok, err = pcall(fn)
        C_Item, C_TooltipInfo = oldItem, oldTip
        if not ok then error(err, 0) end
    end

    test("Buff-Food: Werte eines Gegenstands nach ID (nur Verbrauchsgüter mit „Satt“)", function()
        WithItems(function()
            eq(B.FoodStatsByID(100).sta, 12)
            eq(B.FoodStatsByID(200), nil, "normales Brot")
            eq(B.FoodStatsByID(300), nil, "kein Verbrauchsgut")
        end)
    end)

    test("Buff-Food: kein Essen dabei – bestes kochbares Satt-Essen und Bestand der Twinks", function()
        local oldCraft = ns.Craft
        ns.Craft = {
            Me = function() return "Ich" end,
            MyEntry = function() return { known = { [185] = { [1] = true, [2] = true, [3] = true } } } end,
            CanCraft = function(r) return ({ [1] = 2, [2] = 5, [3] = 0 })[r] end,
            OutputItem = function(r) return ({ [1] = 100, [2] = 101, [3] = 100 })[r] end,
            Chars = function() return {
                Ich = { items = { [101] = 3 } },
                Twink = { items = { [100] = 12, [200] = 40, [300] = 5 } },
                Zweit = { items = { [101] = 4 } },
            } end,
        }
        WithItems(function()
            local c = B.BestCookable("WARRIOR")
            eq(c.id, 100, "Raptorschenkel ist besser als Brot"); eq(c.n, 2, "2-mal kochbar"); eq(c.recipe, 1)
            local alts = B.AltFood("WARRIOR")
            eq(#alts, 2, "nur Twinks mit Buff-Food, nicht ich")
            eq(alts[1].name, "Twink"); eq(alts[1].id, 100); eq(alts[1].n, 12)
            eq(alts[2].name, "Zweit"); eq(alts[2].id, 101)
        end)
        ns.Craft = nil
        eq(B.BestCookable("WARRIOR"), nil, "ohne Handwerks-Modul")
        eq(#B.AltFood("WARRIOR"), 0)
        ns.Craft = oldCraft
    end)

    test("Buff-Food: Bereitschaftscheck erinnert, wenn „Satt“ fehlt oder bald ausläuft", function()
        local oldAuras, oldSpell = C_UnitAuras, C_Spell
        C_Spell = { GetSpellName = function(id) return id == 19705 and "Satt" or nil end }
        local auras = {}
        C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
        GuildPrideDB.buffFood, GuildPrideDB.buffFoodReady = true, true
        eq(B.ReadyCheckNeedsFood(), true, "nicht satt")
        auras = { { name = "Satt", icon = 1, spellId = 19705, expirationTime = GetTime() + 900 } }
        eq(B.ReadyCheckNeedsFood(), false, "noch 15 Min. satt")
        auras = { { name = "Satt", icon = 1, spellId = 19705, expirationTime = GetTime() + 200 } }
        eq(B.ReadyCheckNeedsFood(), true, "unter 5 Min.")
        GuildPrideDB.buffFoodReady = false
        eq(B.ReadyCheckNeedsFood(), false, "Schalter aus")
        GuildPrideDB.buffFood, GuildPrideDB.buffFoodReady = nil, nil
        C_UnitAuras, C_Spell = oldAuras, oldSpell
    end)

    test("Buff-Fenster: von Hand geöffnet (/gp buff) bleibt offen, bis X – auch wenn die Erinnerung aus ist", function()
        local oldAuras, oldSpell, oldCont = C_UnitAuras, C_Spell, C_Container
        C_Spell = { GetSpellName = function() return nil end }
        C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
        C_Container = { GetContainerNumSlots = function() return 0 end }
        GuildPrideDB.buffFood, GuildPrideDB.restReminder = false, false
        -- einfache Fenster-Attrappen: sichtbar/unsichtbar und Ebene, der Rest tut nichts
        local oldCF = CreateFrame
        CreateFrame = function()
            local f = {}
            function f:Show() self.shown = true end
            function f:Hide() self.shown = false end
            function f:SetShown(v) self.shown = v and true or false end
            function f:IsShown() return self.shown and true or false end
            function f:GetFrameLevel() return 1 end
            return setmetatable(f, { __index = function() return UIParent end })
        end
        local oldDead, oldTaxi = UnitIsDeadOrGhost, UnitOnTaxi
        UnitIsDeadOrGhost, UnitOnTaxi = function() return false end, function() return false end
        local oldSlots = NUM_BAG_SLOTS
        NUM_BAG_SLOTS = 4
        local ok, err = pcall(B.Open, "food")
        CreateFrame = oldCF
        if not ok then error(err, 0) end
        eq(B.Window():IsShown(), true, "offen")
        B.Check()
        eq(B.Window():IsShown(), true, "Prüfung schließt das Fenster nicht")
        B.Close()
        eq(B.Window():IsShown(), false, "X schließt es")
        B.Check()
        eq(B.Window():IsShown(), false, "bleibt zu (Erinnerung aus)")
        GuildPrideDB.buffFood, GuildPrideDB.restReminder = nil, nil
        NUM_BAG_SLOTS = oldSlots
        C_UnitAuras, C_Spell, C_Container = oldAuras, oldSpell, oldCont
        UnitIsDeadOrGhost, UnitOnTaxi = oldDead, oldTaxi
    end)

    test("Buff-Fenster: Größe ziehen (60–200 %), obere linke Ecke bleibt, Größe wird gemerkt", function()
        local oldAuras, oldSpell, oldCont = C_UnitAuras, C_Spell, C_Container
        C_Spell = { GetSpellName = function() return nil end }
        C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
        C_Container = { GetContainerNumSlots = function() return 0 end }
        local oldCF = CreateFrame
        CreateFrame = function()
            local f = {}
            function f:Show() self.shown = true end
            function f:Hide() self.shown = false end
            function f:SetShown(v) self.shown = v and true or false end
            function f:IsShown() return self.shown and true or false end
            function f:GetFrameLevel() return 1 end
            return setmetatable(f, { __index = function() return UIParent end })
        end
        local oldDead, oldTaxi = UnitIsDeadOrGhost, UnitOnTaxi
        UnitIsDeadOrGhost, UnitOnTaxi = function() return false end, function() return false end
        local oldSlots = NUM_BAG_SLOTS
        NUM_BAG_SLOTS = 4
        local ok, err = pcall(B.Open, "food")
        CreateFrame = oldCF
        if not ok then error(err, 0) end
        -- Maße und Lage: Attrappe, die sich merkt, was gesetzt wurde
        local w = B.Window()
        local scale, anchor = 1, nil
        w.GetScale = function() return scale end
        w.SetScale = function(_, v) scale = v end
        w.GetLeft = function() return 100 end
        w.GetTop = function() return 500 end
        w.ClearAllPoints = function() end
        w.SetPoint = function(_, point, _, _, x, y) anchor = { point, x, y } end
        B.SetScale(5)
        eq(scale, 2, "höchstens 200 %")
        eq(GuildPrideDB.buffWinScale, 2, "gemerkt")
        B.SetScale(0.1)
        eq(scale, 0.6, "mindestens 60 %")
        eq(GuildPrideDB.buffWinScale, 0.6, "gemerkt")
        -- von 60 % auf 125 %: die Ecke oben links bleibt stehen (Lage 100/500 · 0,6 · 1/1,25)
        B.SetScale(1.25)
        eq(anchor[1], "TOPLEFT", "Ankerpunkt")
        eq(math.floor(anchor[2] + 0.5), 48, "Ecke links bleibt")
        eq(math.floor(anchor[3] + 0.5), 240, "Ecke oben bleibt")
        B.SetScale(1)
        eq(scale, 1, "Rechtsklick: zurück auf 100 %")
        eq(GuildPrideDB.buffWinScale, 1, "gemerkt")
        GuildPrideDB.buffWinScale = nil
        NUM_BAG_SLOTS = oldSlots
        C_UnitAuras, C_Spell, C_Container = oldAuras, oldSpell, oldCont
        UnitIsDeadOrGhost, UnitOnTaxi = oldDead, oldTaxi
    end)

    test("Buff-Fenster: Schlafsack und Lagerfeuer einzeln abschaltbar, Fenster fixierbar", function()
        local oldGT, oldLevel, oldMax = GetTime, UnitLevel, GetMaxPlayerLevel
        local oldAuras, oldSpell, oldCont = C_UnitAuras, C_Spell, C_Container
        local oldDead, oldTaxi = UnitIsDeadOrGhost, UnitOnTaxi
        local oldSlots = NUM_BAG_SLOTS
        C_Spell = { GetSpellName = function() return nil end }
        C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
        C_Container = { GetContainerNumSlots = function() return 0 end }
        UnitIsDeadOrGhost, UnitOnTaxi = function() return false end, function() return false end
        NUM_BAG_SLOTS = 4
        UnitLevel = function() return 10 end
        GetMaxPlayerLevel = function() return 60 end
        GuildPrideDB.buffFood, GuildPrideDB.restReminder = false, true
        B.Open("food"); B.Close()
        -- ab jetzt sind alle Ruhezeiten vorbei
        GetTime = function() return 1e9 end
        GuildPrideDB.restBag = false
        B.Check()
        eq(B.Slot("bag"):IsShown(), false, "Schlafsack aus")
        eq(B.Slot("fire"):IsShown(), true, "Lagerfeuer noch an")
        GuildPrideDB.restBag, GuildPrideDB.restFire = nil, false
        B.Check()
        eq(B.Slot("bag"):IsShown(), true, "Schlafsack wieder an")
        eq(B.Slot("fire"):IsShown(), false, "Lagerfeuer aus")
        GuildPrideDB.restFire = nil
        -- fixiert: die Größe lässt sich nicht ändern; entsperrt wieder
        local w = B.Window()
        local before = w:GetScale()
        B.SetLocked(true)
        eq(GuildPrideDB.buffWinLocked, true, "fixiert")
        B.SetScale(1.5)
        eq(w:GetScale(), before, "fixiert: keine Größenänderung")
        B.SetLocked(false)
        eq(GuildPrideDB.buffWinLocked, nil, "entsperrt")
        B.SetScale(1.5)
        eq(w:GetScale(), 1.5, "entsperrt: wieder änderbar")
        B.SetScale(1)
        GuildPrideDB.buffFood, GuildPrideDB.restReminder = nil, nil
        GuildPrideDB.restBag, GuildPrideDB.restFire = nil, nil
        GetTime, UnitLevel, GetMaxPlayerLevel = oldGT, oldLevel, oldMax
        NUM_BAG_SLOTS = oldSlots
        C_UnitAuras, C_Spell, C_Container = oldAuras, oldSpell, oldCont
        UnitIsDeadOrGhost, UnitOnTaxi = oldDead, oldTaxi
    end)

    test("Buff-Fenster: Vorwarnung, Ruhezeit, Deckkraft, Lage zurücksetzen, Ton und Kompakt-Symbol", function()
        local oldGT, oldLevel, oldMax = GetTime, UnitLevel, GetMaxPlayerLevel
        local oldAuras, oldSpell, oldCont = C_UnitAuras, C_Spell, C_Container
        local oldDead, oldTaxi = UnitIsDeadOrGhost, UnitOnTaxi
        local oldSlots, oldPlay, oldKit = NUM_BAG_SLOTS, PlaySound, SOUNDKIT
        local oldSound = GuildPrideDB.sound
        C_Spell = { GetSpellName = function() return nil end }
        C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
        C_Container = { GetContainerNumSlots = function() return 0 end }
        UnitIsDeadOrGhost, UnitOnTaxi = function() return false end, function() return false end
        NUM_BAG_SLOTS = 4
        UnitLevel = function() return 10 end
        GetMaxPlayerLevel = function() return 60 end
        local played = {}
        PlaySound = function(id) played[#played + 1] = id end
        SOUNDKIT = { READY_CHECK = 8960 }
        GuildPrideDB.buffFood, GuildPrideDB.restReminder, GuildPrideDB.sound = false, true, true
        local t0 = 1000
        GetTime = function() return t0 end

        -- Vorwarnung: 1, 2 (Standard) oder 5 Minuten vor dem Ablauf von „Satt“
        eq(B.NeedFood(true, 240), false, "Standard 2 Min.: 4 Min. übrig noch nicht")
        GuildPrideDB.buffWarnMin = 5
        eq(B.NeedFood(true, 240), true, "5 Min.: schon warnen")
        GuildPrideDB.buffWarnMin = 1
        eq(B.NeedFood(true, 90), false, "1 Min.: 90 Sek. übrig noch nicht")
        GuildPrideDB.buffWarnMin = nil
        eq(B.NeedFood(true, 90), true, "Standard: 90 Sek. übrig warnen")

        -- Ruhezeit nach dem X: 10 Min. statt 30
        B.Open("food")
        GuildPrideDB.buffSnoozeMin = 10
        B.Close()
        GetTime = function() return t0 + 11 * 60 end
        B.Check()
        eq(B.Slot("bag"):IsShown(), true, "10 Min. Ruhe vorbei: Schlafsack wieder da")
        GuildPrideDB.buffSnoozeMin = nil
        B.Close()
        GetTime = function() return t0 + 22 * 60 end
        B.Check()
        eq(B.Slot("bag"):IsShown(), false, "Standard 30 Min.: noch ruhig")

        -- Deckkraft und Lage: Attrappen, die sich merken, was gesetzt wurde
        local w = B.Window()
        local mini = B.Mini()
        local alpha, anchor = nil, nil
        w.SetAlpha = function(_, v) alpha = v end
        w.ClearAllPoints = function() end
        w.SetPoint = function(_, point, _, rel, x, y) anchor = { point, rel, x, y } end
        mini.SetAlpha = function() end
        mini.SetScale = function() end
        B.SetAlpha(0.6)
        eq(alpha, 0.6, "Deckkraft am Fenster")
        eq(GuildPrideDB.buffWinAlpha, 0.6, "Deckkraft gemerkt")
        GuildPrideDB.buffWinPos = { point = "TOPLEFT", rel = "BOTTOMLEFT", x = 50, y = 300 }
        B.ResetPos()
        eq(GuildPrideDB.buffWinPos, nil, "Lage vergessen")
        eq(anchor[1], "CENTER", "wieder in der Mitte")
        eq(anchor[3], 0, "Mitte x")
        eq(anchor[4], 120, "Mitte y")

        -- Ton: wenn das Fenster von selbst erscheint, nicht beim Öffnen von Hand
        played = {}
        GetTime = function() return 3e9 end
        B.Check()
        eq(#played, 1, "erscheint von selbst: ein Ton")
        B.Check()
        eq(#played, 1, "schon offen: kein weiterer Ton")
        B.Close()
        B.Open("food")
        eq(#played, 1, "von Hand geöffnet: kein Ton")
        B.Close()
        GuildPrideDB.sound = false
        GetTime = function() return 4e9 end
        B.Check()
        eq(#played, 1, "Sounds abspielen aus: kein Ton")
        B.Close()
        GuildPrideDB.sound = true

        -- Kompakt: nur ein Symbol; Klick (Öffnen) zeigt das ganze Fenster
        GuildPrideDB.buffCompact = true
        GetTime = function() return 6e9 end
        B.Check()
        eq(mini:IsShown(), true, "Symbol zu sehen")
        eq(B.Window():IsShown(), false, "Fenster zu")
        eq(#played, 2, "Symbol erscheint: Ton")
        B.Open("food")
        eq(B.Window():IsShown(), true, "Klick öffnet das Fenster")
        eq(mini:IsShown(), false, "Symbol weg, wenn das Fenster offen ist")
        B.Close()

        -- aufräumen
        GuildPrideDB.buffFood, GuildPrideDB.restReminder, GuildPrideDB.sound = nil, nil, oldSound
        GuildPrideDB.buffWarnMin, GuildPrideDB.buffSnoozeMin, GuildPrideDB.buffWinAlpha = nil, nil, nil
        GuildPrideDB.buffWinPos, GuildPrideDB.buffCompact, GuildPrideDB.buffWinScale = nil, nil, nil
        GetTime, UnitLevel, GetMaxPlayerLevel = oldGT, oldLevel, oldMax
        PlaySound, SOUNDKIT = oldPlay, oldKit
        NUM_BAG_SLOTS = oldSlots
        C_UnitAuras, C_Spell, C_Container = oldAuras, oldSpell, oldCont
        UnitIsDeadOrGhost, UnitOnTaxi = oldDead, oldTaxi
    end)

    test("Buff-Fenster: Höhe lässt unten Platz für den Griff, /gp rast info nennt die neuen Schalter", function()
        local oldAuras, oldSpell, oldCont = C_UnitAuras, C_Spell, C_Container
        local oldDead, oldTaxi = UnitIsDeadOrGhost, UnitOnTaxi
        local oldSlots, oldLevel, oldMax = NUM_BAG_SLOTS, UnitLevel, GetMaxPlayerLevel
        C_Spell = { GetSpellName = function() return nil end }
        C_UnitAuras = { GetAuraDataByIndex = function() return nil end }
        C_Container = { GetContainerNumSlots = function() return 0 end }
        UnitIsDeadOrGhost, UnitOnTaxi = function() return false end, function() return false end
        NUM_BAG_SLOTS = 4
        UnitLevel = function() return 10 end
        GetMaxPlayerLevel = function() return 60 end
        local w = B.Window()
        local height
        w.SetSize = function(_, wd, ht) height = ht end
        local ok, err = pcall(B.Open, "food")
        if not ok then error(err, 0) end
        eq(height, 36 + 44 + 68, "Höhe: Symbole, Text darunter und 16 Pixel Platz für den Griff")

        GuildPrideDB.restBag, GuildPrideDB.buffCompact = false, true
        local lines = {}
        local oldPrint = ns.Print
        ns.Print = function(s) lines[#lines + 1] = s end
        B.Info()
        ns.Print = oldPrint
        local found = false
        for _, l in ipairs(lines) do
            if l:find("Schlafsack nein, Lagerfeuer ja, nur Symbol ja", 1, true) then found = true end
        end
        eq(found, true, "Schalter in der Ausgabe")
        GuildPrideDB.restBag, GuildPrideDB.buffCompact = nil, nil
        B.Close()

        NUM_BAG_SLOTS = oldSlots
        UnitLevel, GetMaxPlayerLevel = oldLevel, oldMax
        C_UnitAuras, C_Spell, C_Container = oldAuras, oldSpell, oldCont
        UnitIsDeadOrGhost, UnitOnTaxi = oldDead, oldTaxi
    end)
end
