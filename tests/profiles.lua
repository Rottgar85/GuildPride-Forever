-- Tests: Profile nach Spielstil (UI/GuildPrideProfiles.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.ApplyPreset then W.Load("GuildPrideTier.lua") end
    W.Load("GuildPrideProfiles.lua")
    local P, L = ns.Profiles, ns.L

    local KEYS = {}
    for _, def in pairs(P.PROFILES) do
        for _, list in ipairs({ def.on, def.off }) do for _, k in ipairs(list) do KEYS[k] = true end end
    end
    local function with(fn)
        local old = { preset = GuildPrideDB.preset, tierOff = GuildPrideDB.tierOff, profile = GuildPrideDB.profile, undo = GuildPrideDB.profileUndo }
        for k in pairs(KEYS) do old[k] = { GuildPrideDB[k] } end
        local ok, err = pcall(fn)
        for k in pairs(KEYS) do GuildPrideDB[k] = old[k][1] end
        GuildPrideDB.preset, GuildPrideDB.tierOff, GuildPrideDB.profile, GuildPrideDB.profileUndo = old.preset, old.tierOff, old.profile, old.undo
        if not ok then error(err, 0) end
    end
    local function find(list, key)
        for _, e in ipairs(list) do if e.key == key then return e end end
    end

    test("Profile: nur bekannte An/Aus-Schalter, nie Zustimmungen oder Teilen mit Fremden", function()
        for k in pairs(KEYS) do
            eq(P.Known(k) ~= nil, true, "unbekannter Schalter im Profil: " .. k)
            eq(type(ns.DEFAULTS[k]), "boolean", k)
            eq(P.NEVER[k], nil, "Profil schaltet " .. k)
        end
        for _, k in ipairs({ "craftAskServer", "errorShare", "usageShare", "publicLFG", "mapNotesPublic", "chatFont", "scale", "gibtsnicht" }) do
            eq(P.Known(k), nil, k)
        end
        for _, def in pairs(P.PROFILES) do
            local on = {}
            for _, k in ipairs(def.on) do on[k] = true end
            for _, k in ipairs(def.off) do eq(on[k], nil, "an und aus zugleich: " .. k) end
        end
        eq(P.Key("Handwerker"), "crafter"); eq(P.Key(" LEITUNG "), "leader"); eq(P.Key("raid"), "raider"); eq(P.Key("leveln"), "leveler")
        eq(P.Key("quatsch"), nil); eq(P.Key(nil), nil); eq(P.Preview("quatsch"), nil)
        for _, key in ipairs(P.LIST) do eq(type(P.NAMES[key]), "string"); eq(type(P.INFO[key]), "string"); eq(P.PROFILES[key] ~= nil, true) end
    end)

    test("Profile: Vorschau zeigt Ein/Aus, selbst Ausgeschaltetes extra, nichts ändert sich vor dem Übernehmen", function()
        with(function()
            GuildPrideDB.preset, GuildPrideDB.tierOff = "max", nil
            for k in pairs(KEYS) do GuildPrideDB[k] = ns.DEFAULTS[k] end
            GuildPrideDB.bossNotes = false             -- selbst ausgeschaltet
            GuildPrideDB.cooldownShare = nil           -- nie gesetzt: wirkt wie ab Werk (an)
            local pv = P.Preview("raider")
            eq(GuildPrideDB.bossNotes, false, "Vorschau ändert nichts")
            local e = find(pv.on, "bossNotes"); eq(e ~= nil, true); eq(e.wasOff, true, "ausdrücklich markiert")
            eq(find(pv.on, "cooldownShare"), nil, "schon an (ab Werk)")
            e = find(pv.on, "buffFood"); eq(e ~= nil, true); eq(e.wasOff, false, "ab Werk aus: nicht als „hattest du aus“")
            eq(find(pv.off, "levelBar") ~= nil, true)
            eq(find(pv.off, "profBar"), nil, "schon aus")
            local text = P.PreviewText(pv)
            eq(text:find(L["(hattest du ausgeschaltet)"], 1, true) ~= nil, true)
            eq(text:find((L["Wird eingeschaltet (%d):"]):format(#pv.on), 1, true) ~= nil, true)
            eq(text:find((L["Wird ausgeschaltet (%d):"]):format(#pv.off), 1, true) ~= nil, true)
            -- von der Stufe ausgeschaltet: nicht als „selbst aus“
            GuildPrideDB.tierOff = { bossNotes = true }
            eq(find(P.Preview("raider").on, "bossNotes").wasOff, false)
        end)
    end)

    test("Profile: Übernehmen ändert genau die Vorschau, Rückgängig stellt alles wieder her", function()
        with(function()
            GuildPrideDB.preset, GuildPrideDB.tierOff, GuildPrideDB.profileUndo = "max", { craftSell = true }, nil
            for k in pairs(KEYS) do GuildPrideDB[k] = ns.DEFAULTS[k] end
            GuildPrideDB.craftSell, GuildPrideDB.levelBar, GuildPrideDB.restReminder = false, true, nil
            local before = {}
            for k in pairs(KEYS) do before[k] = { GuildPrideDB[k] } end
            local pv = P.Preview("crafter")
            local applied = P.Apply("crafter")
            eq(#applied.on, #pv.on); eq(#applied.off, #pv.off)
            for k in pairs(KEYS) do
                local want = before[k][1]
                if find(pv.on, k) then want = true elseif find(pv.off, k) then want = false end
                eq(GuildPrideDB[k], want, "nur die Vorschau: " .. k)
            end
            eq(GuildPrideDB.craftSell, true); eq(GuildPrideDB.levelBar, false)
            eq(GuildPrideDB.tierOff, nil, "eingeschaltet: nicht mehr „von der Stufe aus“")
            eq(GuildPrideDB.profile, "crafter"); eq(P.CanUndo(), true)
            eq(#P.Preview("crafter").on + #P.Preview("crafter").off, 0, "zweimal: nichts mehr zu tun")
            local ok = P.Undo()
            eq(ok, true)
            for k in pairs(KEYS) do eq(GuildPrideDB[k], before[k][1], "zurück: " .. k) end
            eq(GuildPrideDB.restReminder, nil, "nie gesetzt bleibt nie gesetzt")
            eq(GuildPrideDB.tierOff and GuildPrideDB.tierOff.craftSell, true, "Stufen-Merker zurück")
            eq(GuildPrideDB.profile, nil); eq(P.CanUndo(), false); eq(P.Undo(), false)
            -- nichts zu tun: kein Rückgängig-Eintrag
            P.Apply("crafter"); P.Undo()
            for k in pairs(KEYS) do GuildPrideDB[k] = nil end
            for _, k in ipairs(P.PROFILES.crafter.on) do GuildPrideDB[k] = true end
            for _, k in ipairs(P.PROFILES.crafter.off) do GuildPrideDB[k] = false end
            P.Apply("crafter"); eq(P.CanUndo(), false)
        end)
    end)

    test("Profile: was nicht zur Stufe gehört, bleibt unberührt und steht als Hinweis da", function()
        with(function()
            GuildPrideDB.preset, GuildPrideDB.tierOff = "light", nil
            for k in pairs(KEYS) do GuildPrideDB[k] = false end
            local pv = P.Preview("crafter")
            eq(find(pv.on, "craftCard"), nil, "Medium-Schalter nicht in Light")
            eq(find(pv.skipped, "craftCard") ~= nil, true)
            eq(find(pv.skipped, "ahTooltip").need, "max")
            P.Apply("crafter")
            eq(GuildPrideDB.craftCard, false); eq(GuildPrideDB.ahTooltip, false)
            eq(P.PreviewText(P.Preview("crafter")):find("/gp stufe", 1, true) ~= nil, true)
            pv = P.Preview("leader")
            eq(find(pv.on, "guildDashboard") ~= nil, true, "Gilden-Schalter gibt es in jeder Stufe")
        end)
    end)

    test("Profile: /gp profil öffnet die Vorschau, „zurück“ nimmt zurück, unbekannte Namen helfen", function()
        with(function()
            local said, opened = {}, {}
            local oldPrint, oldConfirm = ns.Print, P.Confirm
            ns.Print = function(t) said[#said + 1] = t end
            P.Confirm = function(name) opened[#opened + 1] = name or "-" end
            local ok, err = pcall(function()
                eq(ns.RunCommand("profil raider"), true); eq(opened[1], "raider")
                eq(ns.RunCommand("profil"), true); eq(opened[2], "-")
                ns.RunCommand("profil quatsch"); eq(#opened, 2, "unbekannt: nichts öffnen"); eq(said[#said]:find("gildenleitung", 1, true) ~= nil, true)
                GuildPrideDB.profileUndo = nil
                ns.RunCommand("profil zurück"); eq(said[#said], L["Nichts zurückzunehmen."])
                GuildPrideDB.preset = "max"
                P.Apply("leader")
                ns.RunCommand("profil zurueck"); eq(said[#said], L["Profil zurückgenommen."])
            end)
            ns.Print, P.Confirm = oldPrint, oldConfirm
            if not ok then error(err, 0) end
            -- das Fenster selbst baut sich ohne Fehler
            GuildPrideDB.preset = "max"
            P.Confirm("leader"); P.Confirm()
        end)
    end)
end
