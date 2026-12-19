-- Tests: Funde der Gesamtprüfung vom 19.12.2026 (Angel-Einstellungen, Berufe, Bieterrunde, Links …)
return function(test, eq, W, ns)
    test("Angeln: geliehene Spieleinstellungen kommen beim Ausloggen zurück", function()
        local F = ns.CraftFish
        local oldCV, oldFight = C_CVar, InCombatLockdown
        local cv = { SoftTargetInteract = "1", SoftTargetInteractRange = "10", SoftTargetInteractArc = "0" }
        C_CVar = { GetCVar = function(k) return cv[k] end, SetCVar = function(k, v) cv[k] = v; return true end }
        InCombatLockdown = function() return false end
        F.SoftOn()
        eq(cv.SoftTargetInteractRange, "30", "Angel ausgerüstet")
        F.OnEvent(nil, "PLAYER_LOGOUT")
        eq(cv.SoftTargetInteract, "1"); eq(cv.SoftTargetInteractRange, "10"); eq(cv.SoftTargetInteractArc, "0")
        eq(F.SoftHeld(), false)
        C_CVar, InCombatLockdown = oldCV, oldFight
    end)

    test("Angeln: von früheren Versionen liegen gebliebene Werte einmalig auf Standard", function()
        local F = ns.CraftFish
        local oldCV, oldFight, oldFlag = C_CVar, InCombatLockdown, GuildPrideDB.fishSoftFixed
        local cv = { SoftTargetInteract = "3", SoftTargetInteractRange = "30", SoftTargetInteractArc = "2" }
        C_CVar = { GetCVar = function(k) return cv[k] end, SetCVar = function(k, v) cv[k] = v; return true end,
                   GetCVarDefault = function(k) return k == "SoftTargetInteractRange" and "10" or "0" end }
        local fight = true
        InCombatLockdown = function() return fight end
        GuildPrideDB.fishSoftFixed = nil
        F.RepairSoft(); eq(cv.SoftTargetInteract, "3", "im Kampf nicht"); eq(GuildPrideDB.fishSoftFixed, nil)
        fight = false
        F.RepairSoft(); eq(cv.SoftTargetInteract, "0"); eq(cv.SoftTargetInteractRange, "10")
        cv.SoftTargetInteract, cv.SoftTargetInteractRange, cv.SoftTargetInteractArc = "3", "30", "2"
        F.RepairSoft(); eq(cv.SoftTargetInteract, "3", "nur einmal")
        GuildPrideDB.fishSoftFixed = nil
        cv.SoftTargetInteractRange = "45"
        F.RepairSoft(); eq(cv.SoftTargetInteract, "3", "eigene Werte bleiben")
        C_CVar, InCombatLockdown, GuildPrideDB.fishSoftFixed = oldCV, oldFight, oldFlag
    end)

    test("Handwerk: Nebenberufe auch mit nur einem Hauptberuf", function()
        local oldP, oldPI, oldDB = GetProfessions, GetProfessionInfo, GuildPrideDB
        GuildPrideDB = {}
        local info = { [7] = { "Bergbau", 60, 75, 186 }, [4] = { "Angeln", 30, 75, 356 }, [5] = { "Erste Hilfe", 10, 75, 129 } }
        GetProfessions = function() return 7, nil, nil, 4, nil, 5 end
        GetProfessionInfo = function(i) local p = info[i]; return p[1], 1, p[2], p[3], 0, 0, p[4] end
        local profs = ns.Craft.ReadProfessions()
        eq(profs[186] and profs[186].skill, 60); eq(profs[356] and profs[356].skill, 30, "Angeln")
        eq(profs[129] and profs[129].skill, 10, "Erste Hilfe")
        eq(#ns.Crafts.ReadProfessions(), 3, "Gildenliste der Berufe")
        GetProfessions, GetProfessionInfo, GuildPrideDB = oldP, oldPI, oldDB
    end)

    test("Bieterrunde: nur aus der eigenen Gruppe, eine laufende eigene bleibt", function()
        if not ns.Raid then W.Load("GuildPrideRaid.lua") end
        local R, oldIn, oldDKP, oldOff = ns.Raid, IsInGroup, ns.DKP, ns.IsOfficerName
        local group = { ns.Me() }
        IsInGroup = function() return true end
        ns.IsOfficerName = function() return true end
        ns.DKP = { GroupNames = function() return group end, Of = function() return 100 end }
        -- 61 s: W.Receive stellt die Uhr 31 s vor
        local function Auc(id) W.Receive("Anna", table.concat({ "AUC:" .. id, "Schwert", "10", tostring(GetServerTime() + 61), "Anna" }, "\031")) end
        Auc("111110"); eq(R.Current(), nil, "Offizier aus einem anderen Raid")
        group[2] = ns.Normalize("Anna")
        Auc("111111"); eq(R.Current() and R.Current().id, "111111")
        R.Current().by, R.Current().id = ns.Me(), "222222"
        Auc("333332"); eq(R.Current().id, "222222", "eigene Runde läuft")
        R.Current().ends = GetServerTime() - 60
        Auc("333333"); eq(R.Current().id, "333333", "abgelaufene blockiert nicht")
        W.Receive("Anna", table.concat({ "AUE:333333", "", "0", "Schwert" }, "\031")); eq(R.Current(), nil)
        IsInGroup, ns.DKP, ns.IsOfficerName = oldIn, oldDKP, oldOff
    end)

    test("Ausrüstung: Rechtsklick-Menü behält das Leerzeichen zwischen Vor- und Nachname", function()
        eq(ns.Gear.ContextName({ name = "Reon Strobek" }), ns.Normalize("Reon Strobek"))
        eq(ns.Gear.ContextName({ name = "Anna", server = "Die Aldor" }), ns.Normalize("Anna-DieAldor"))
    end)

    test("Offene Dungeons: auch eine geleerte Liste wird auf Nachfrage geschickt", function()
        local key
        for _, k in ipairs({ "dm", "sfk", "rfc", "vc", "wc" }) do if ns.Needs.Find(k) then key = k; break end end
        eq(key ~= nil, true)
        ns.Needs.Set(key, true); ns.Needs.Set(key, false)
        W.Advance(120); W.sent = {}
        W.Receive("Anna", "DNQ:1"); W.Advance(120)
        local got
        for _, m in ipairs(W.sent) do if m.kind == "DND" then got = m end end
        eq(got ~= nil, true, "sonst bleibt der alte Stand bei anderen stehen")
    end)

    test("/gp einladen: Vor- und Nachname kommen vollständig an", function()
        local old, got = ns.InviteToGuild, nil
        ns.InviteToGuild = function(name) got = name end
        SlashCmdList.GUILDPRIDE("einladen Reon Strobek "); eq(got, "Reon Strobek")
        SlashCmdList.GUILDPRIDE("invite Anna"); eq(got, "Anna")
        got = nil
        SlashCmdList.GUILDPRIDE("einladen"); eq(got, nil, "ohne Namen")
        ns.InviteToGuild = old
    end)

    test("Bewerbung: !info beantwortet denselben Spieler höchstens einmal je Minute", function()
        local old, M = ns.RecruitOpen, ns.Messenger
        local oldRefresh = M and M.Refresh
        if M then M.Refresh = function() end end   -- Fenster gibt es im Testgerüst nicht wirklich
        ns.RecruitOpen = function() return true end
        W.whispers = {}
        W.Whisper("Neugier", "!info")
        local n = #W.whispers
        eq(n > 0, true)
        W.Whisper("Neugier", "!info"); eq(#W.whispers, n, "gleich nochmal")
        W.server = W.server + 61
        W.Whisper("Neugier", "!info"); eq(#W.whispers, 2 * n, "nach einer Minute")
        ns.RecruitOpen = old
        if M then M.Refresh = oldRefresh end
    end)

    test("Links: Einfügen und Mithören mit alter und neuer Chat-Funktion", function()
        local oldHook, oldUtil, oldInsert = hooksecurefunc, rawget(_G, "ChatFrameUtil"), rawget(_G, "ChatEdit_InsertLink")
        hooksecurefunc = function(a, b, c)
            local t, k, fn = a, b, c
            if type(a) == "string" then t, k, fn = _G, a, b end
            local was = t[k]
            t[k] = function(...) was(...); fn(...) end
        end
        local sent = {}
        ChatEdit_InsertLink = nil
        ChatFrameUtil = { InsertLink = function(l) sent[#sent + 1] = l end }
        rawset(_G, "ChatEdit_InsertLink", false)
        local heard = 0
        ns.OnLink(function() heard = heard + 1 end)
        ns.InsertLink("a"); eq(sent[1], "a", "neue Funktion"); eq(heard, 1)
        -- beide Funktionen, die alte ruft die neue: nur einmal hören
        ChatEdit_InsertLink = function(l) ChatFrameUtil.InsertLink(l) end
        heard = 0
        ns.OnLink(function() heard = heard + 10 end)
        W.Advance(1)
        ChatEdit_InsertLink("b"); eq(heard, 11, "je Zuhörer einmal")
        ChatFrameUtil = false
        local got
        ChatEdit_InsertLink = function(l) got = l end
        ns.InsertLink("c"); eq(got, "c", "alte Funktion")
        hooksecurefunc = oldHook; rawset(_G, "ChatFrameUtil", oldUtil); rawset(_G, "ChatEdit_InsertLink", oldInsert)
    end)
end
