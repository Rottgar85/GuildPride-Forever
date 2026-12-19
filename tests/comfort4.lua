-- Tests: schnell plündern, Beschwörung/Wiederbelebung annehmen, Kamera – aus tests/run.lua
return function(test, eq, W, ns)
    local Q = ns.QoL

    -- Globale und Schalter für einen Test setzen, danach alles zurück (auch nach einem Fehler)
    local function With(globals, opts, fn)
        local oldG, oldO = {}, {}
        for k, v in pairs(globals) do oldG[k] = { rawget(_G, k) }; rawset(_G, k, v) end
        for k, v in pairs(opts) do oldO[k] = { GuildPrideDB[k] }; GuildPrideDB[k] = v end
        local ok, err = pcall(fn)
        for k, v in pairs(oldG) do rawset(_G, k, v[1]) end
        for k, v in pairs(oldO) do GuildPrideDB[k] = v[1] end
        if not ok then error(err, 0) end
    end

    test("Schnell plündern: nur mit Schalter und automatischem Plündern, von hinten, gesperrte Plätze nicht", function()
        local got, t, master, locked = {}, 1000, false, nil
        With({ GetTime = function() return t end, GetNumLootItems = function() return 3 end,
            LootSlot = function(i) got[#got + 1] = i end,
            GetLootSlotInfo = function(i) return 1, "x", 1, nil, 1, i == locked end,
            GetLootMethod = function() return master and "master" or "group" end,
            C_PartyInfo = {}, IsModifiedClick = function() return false end,
            GetCVarBool = function() return true end }, { fastLoot = false }, function()
            local function Open(auto) got = {}; t = t + 5; W.Fire("LOOT_READY", auto); return table.concat(got, ",") end
            eq(Open(true), "", "Schalter aus")
            GuildPrideDB.fastLoot = true
            eq(Open(true), "3,2,1"); eq(Open(false), "", "automatisches Plündern aus")
            eq(Open(nil), "3,2,1", "Spiel sagt nichts: Einstellung zählt")
            IsModifiedClick = function() return true end
            eq(Open(nil), "", "Taste kehrt um"); IsModifiedClick = function() return false end
            locked = 2; eq(Open(true), "3,1"); locked = nil
            master = true; eq(Open(true), "", "Plündermeister verteilt selbst"); master = false
            eq(Open(true), "3,2,1"); W.Fire("LOOT_READY", true); eq(#got, 3, "dieselbe Leiche nicht doppelt")
        end)
    end)

    test("/gp qol passt immer auf den Bildschirm (768 hoch), sonst wird gescrollt", function()
        eq(Q.MenuListHeight(5, 768), 120)
        eq(70 + Q.MenuListHeight(60, 768) < 700, true)
        eq(70 + Q.MenuListHeight(60, nil) < 700, true)
    end)

    test("Sammelpunkte werden schon bei LOOT_READY gemerkt (sonst ist die Beute beim schnellen Plündern weg)", function()
        local Ga, seen = ns.CraftGather, 0
        With({ GetNumLootItems = function() seen = seen + 1; return 0 end, IsFishingLoot = function() return false end },
            { fastLoot = false }, function()
            eq(type(Ga.OnLoot), "function")
            W.Fire("LOOT_READY", true); eq(seen >= 1, true)
        end)
    end)

    test("Beschwörung annehmen: nicht im Kampf, nicht mit Umschalt, nicht wenn Teleport gesperrt ist", function()
        local taken, fight, shift, can, hidden = 0, false, false, true, nil
        With({ C_SummonInfo = { ConfirmSummon = function() taken = taken + 1 end,
                GetSummonConfirmSummoner = function() return "Anna" end, GetSummonConfirmAreaName = function() return "Westfall" end },
            UnitAffectingCombat = function() return fight end, InCombatLockdown = function() return fight end,
            IsShiftKeyDown = function() return shift end, PlayerCanTeleport = function() return can end,
            StaticPopup_Hide = function(w) hidden = w end }, { acceptSummon = false }, function()
            W.Fire("CONFIRM_SUMMON"); eq(taken, 0, "Schalter aus")
            GuildPrideDB.acceptSummon = true
            fight = true; W.Fire("CONFIRM_SUMMON"); eq(taken, 0, "Kampf"); fight = false
            shift = true; W.Fire("CONFIRM_SUMMON"); eq(taken, 0, "Umschalt"); shift = false
            can = false; W.Fire("CONFIRM_SUMMON"); eq(taken, 0, "gesperrt"); can = true
            eq(hidden, nil, "die Frage bleibt stehen")
            W.Fire("CONFIRM_SUMMON"); eq(taken, 1); eq(hidden, "CONFIRM_SUMMON")
        end)
    end)

    test("Wiederbelebung annehmen: nicht wenn der Helfer kämpft, erst nach der Wartezeit, nur dasselbe Angebot", function()
        local taken, fight, delay, offer, hard, timers = 0, false, 0, "Anna", false, {}
        With({ AcceptResurrect = function() taken = taken + 1 end, ResurrectGetOfferer = function() return offer end,
            GetCorpseRecoveryDelay = function() return delay end, IsShiftKeyDown = function() return false end,
            UnitAffectingCombat = function(u) return u == "Anna" and fight end, InCombatLockdown = function() return false end,
            C_GameRules = { IsHardcoreActive = function() return hard end } }, { acceptRes = false }, function()
            local oldAfter = C_Timer.After
            C_Timer.After = function(_, f) timers[#timers + 1] = f end
            local ok, err = pcall(function()
                W.Fire("RESURRECT_REQUEST", "Anna"); eq(taken, 0, "Schalter aus")
                GuildPrideDB.acceptRes = true
                fight = true; W.Fire("RESURRECT_REQUEST", "Anna"); eq(taken, 0, "Helfer im Kampf"); fight = false
                hard = true; W.Fire("RESURRECT_REQUEST", "Anna"); eq(taken, 0, "Hardcore"); hard = false
                W.Fire("RESURRECT_REQUEST", "Anna"); eq(taken, 1)
                delay = 20; W.Fire("RESURRECT_REQUEST", "Anna"); eq(taken, 1, "Wartezeit läuft"); eq(#timers, 1)
                offer, delay = "Bert", 0; timers[1](); eq(taken, 1, "anderes Angebot")
                offer, delay, timers = "Anna", 20, {}; W.Fire("RESURRECT_REQUEST", "Anna")
                delay, fight = 0, true; timers[1](); eq(taken, 1, "inzwischen Kampf"); fight = false
                timers[1](); eq(taken, 2)
            end)
            C_Timer.After = oldAfter
            if not ok then error(err, 0) end
        end)
    end)

    test("Kamera: weiter herauszoomen, beim Ausschalten kommt der alte Wert zurück, fremde Werte bleiben", function()
        local v = "2"
        With({ C_CVar = { GetCVar = function() return v end, SetCVar = function(_, n) v = tostring(n) end } },
            { cameraFar = false, cameraFarSaved = false }, function()
            GuildPrideDB.cameraFarSaved = nil
            Q.ApplyCamera(); eq(v, "2", "aus: nichts anfassen")
            GuildPrideDB.cameraFar = true; Q.ApplyCamera(); eq(v, "2.6")
            Q.ApplyCamera(); GuildPrideDB.cameraFar = false; Q.ApplyCamera(); eq(v, "2", "alter Wert, auch nach zweimal")
            GuildPrideDB.cameraFar = true; Q.ApplyCamera(); v = "1.5"; GuildPrideDB.cameraFar = false
            Q.ApplyCamera(); eq(v, "1.5", "selbst umgestellt: so lassen")
            v = "2.6"; GuildPrideDB.cameraFar = true; Q.ApplyCamera(); GuildPrideDB.cameraFar = false
            Q.ApplyCamera(); eq(v, "2.6", "war schon so")
            v = "2"; GuildPrideDB.cameraFar = true
            C_CVar.SetCVar = function() end; Q.ApplyCamera(); eq(GuildPrideDB.cameraFarSaved, nil, "Spiel nimmt es nicht an")
        end)
    end)
end
