-- Tests: Suche, Pakete, Lesbarkeit
local SEP = "\031"

return function(test, eq, W, ns)
    local oldRoster, oldGuildInfo = W.roster, C_GuildInfo
    W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 } }
    C_GuildInfo = { GuildRoster = function() end, GuildControlGetRankFlags = function(rankOrder) return { [9] = rankOrder <= 2 } end }
    W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
    for _, f in ipairs({ "Search", "Tier", "Readable" }) do W.Load("GuildPride" .. f .. ".lua") end
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end

    test("Suche: findet Mitglieder, Befehle, Einstellungen und Werkzeuge; leere Suche ist leer", function()
        local S = ns.Search
        local oldOpt = ns.SettingOptions
        ns.SettingOptions = { { header = "Kopf" }, { key = "minimap", label = "Minimap-Knopf anzeigen" } }
        eq(#S.Find(""), 0); eq(#S.Find("x"), 0, "ein Zeichen reicht nicht")
        local function has(list, kind, text)
            for _, r in ipairs(list) do if r.kind == kind and r.text:find(text, 1, true) then return true end end
            return false
        end
        eq(has(S.Find("ann"), "member", "Anna"), true)
        eq(has(S.Find("minimap"), "setting", "Minimap"), true)
        eq(has(S.Find("handwerk"), "command", "/gp handwerk"), true)
        eq(#S.Find("gibtesnichtxyz"), 0)
        eq(#S.Find("er") <= 40, true)
        ns.SettingOptions = oldOpt
    end)

    test("Pakete: schalten passend um und lassen den Rest in Ruhe", function()
        local keep = {}
        for k, v in pairs(GuildPrideDB) do keep[k] = v end
        GuildPrideDB.chatFont = 15
        local oldScales = ScalesDB
        ScalesDB = { tooltip = true, bagArrows = true }
        GuildPrideDB.preset, GuildPrideDB.tierOff = nil, nil
        GuildPrideDB.buffFood, GuildPrideDB.craftCard, GuildPrideDB.ahTooltip, GuildPrideDB.ahTab, GuildPrideDB.craftSell = true, true, true, true, true
        eq(ns.ApplyPreset("light"), true)
        eq(GuildPrideDB.preset, "light")
        eq(GuildPrideDB.craftCard, false); eq(GuildPrideDB.ahTooltip, false); eq(GuildPrideDB.memberAlerts, true)
        eq(GuildPrideDB.raidReady, true, "Raid-Werkzeuge gehören zur Gilde"); eq(GuildPrideDB.buffFood, false, "Solo erst ab Medium")
        eq(ScalesDB.tooltip, false, "Item-Vergleich ist solo"); eq(ScalesDB.bagArrows, false)
        eq(ns.DEFAULTS.buffFood, false, "stört die meisten: ab Werk aus"); eq(ns.DEFAULTS.restReminder, false)
        eq(ns.ApplyPreset("medium"), true); eq(GuildPrideDB.raidReady, true); eq(GuildPrideDB.buffFood, true); eq(GuildPrideDB.craftCard, true)
        eq(GuildPrideDB.ahTooltip, false, "Auktionshaus erst bei Max"); eq(ScalesDB.tooltip, true)
        eq(ns.ApplyPreset("max"), true); eq(GuildPrideDB.ahTooltip, true); eq(GuildPrideDB.ahTab, true); eq(GuildPrideDB.craftSell, true)
        eq(GuildPrideDB.chatFont, 15, "Schrift bleibt"); eq(GuildPrideDB.errorShare, keep.errorShare, "Zustimmung bleibt")
        -- alte Namen und deutsche Wörter gehen weiter
        eq(ns.ApplyPreset("guild"), true); eq(GuildPrideDB.preset, "light")
        eq(ns.ApplyPreset("all"), true); eq(GuildPrideDB.preset, "max")
        eq(ns.PresetKey("mittel"), "medium"); eq(ns.PresetKey("raid"), "light"); eq(ns.PresetKey(nil), nil)
        eq(ns.ApplyPreset("quatsch"), false)
        ScalesDB = oldScales
        for k in pairs(GuildPrideDB) do GuildPrideDB[k] = nil end
        for k, v in pairs(keep) do GuildPrideDB[k] = v end
    end)

    test("Tooltip (Minimap, Titan Panel): wer online ist, mit Stufe, Ort und Notiz", function()
        if not ns.OnlineTooltipLines then ns.MEDIA = ns.MEDIA or "Media\\"; W.Load("GuildPrideMinimap.lua") end
        local old = GetGuildRosterInfo
        local list = {
            { "Anna", 60, "Orgrimmar", "Tank", true, "MAGE" },
            { "Bert", 12, "Brachland", "", true, "WARRIOR" },
            { "Carl", 30, "Dun Morogh", "weg", false, "PRIEST" },
            { "Dora", 45, "Tanaris", "Twink von Anna", true, "DRUID" },
        }
        GetGuildRosterInfo = function(i)
            local m = list[i]
            if not m then return nil end
            return m[1], "Rang", 1, m[2], "", m[3], m[4], "", m[5], 0, m[6]
        end
        local oldN = GetNumGuildMembers
        GetNumGuildMembers = function() return #list, 3 end
        local lines = ns.OnlineTooltipLines(10)
        eq(#lines, 3, "nur wer online ist")
        eq(lines[1].left:find("Anna", 1, true) ~= nil, true, "nach Stufe sortiert: 60 zuerst")
        eq(lines[1].left:find("60", 1, true) ~= nil, true, "Stufe")
        eq(lines[1].left:find("Tank", 1, true) ~= nil, true, "Notiz")
        eq(lines[1].right, "Orgrimmar", "Ort rechts")
        eq(lines[3].left:find("Bert", 1, true) ~= nil, true)
        eq(lines[3].left:find("()", 1, true), nil, "leere Notiz: keine Klammern")
        local short = ns.OnlineTooltipLines(2)
        eq(#short, 3, "zwei Zeilen plus „weitere“")
        eq(short[3].left:find("1", 1, true) ~= nil, true, "+1 weitere")
        GetGuildRosterInfo, GetNumGuildMembers = old, oldN
    end)

    test("Stufe wählen (auch in der Tour nach einem Update) schaltet Abgeschaltetes nicht wieder ein", function()
        local keep = {}
        for k, v in pairs(GuildPrideDB) do keep[k] = v end
        local oldScales = ScalesDB
        ScalesDB = { tooltip = false, bagArrows = true }
        GuildPrideDB.preset, GuildPrideDB.tierOff = nil, nil
        -- selbst ausgeschaltet: Messenger, Fenster beim Anflüstern, Angel-Leiste, Rezeptkarte, AH-Tooltip
        GuildPrideDB.whisperEnabled, GuildPrideDB.whisperWindow, GuildPrideDB.craftFish = false, false, false
        GuildPrideDB.craftCard, GuildPrideDB.ahTooltip, GuildPrideDB.craftHints = false, false, true
        eq(ns.ApplyPreset("medium"), true)
        eq(GuildPrideDB.whisperEnabled, false, "Messenger bleibt aus")
        eq(GuildPrideDB.whisperWindow, false, "Fenster beim Anflüstern bleibt aus")
        eq(GuildPrideDB.craftFish, false, "Angel-Leiste bleibt aus")
        eq(GuildPrideDB.craftCard, false, "Rezeptkarte bleibt aus")
        eq(GuildPrideDB.ahTab, false, "Auktionshaus gehört nicht zu Medium")
        eq(ScalesDB.tooltip, false, "Item-Vergleich bleibt, wie er war")
        eq(ns.ApplyPreset("max"), true)
        eq(GuildPrideDB.ahTooltip, false, "war schon vorher aus: bleibt aus")
        eq(GuildPrideDB.whisperEnabled, false)
        -- runter und wieder rauf: nur das kommt zurück, was die Stufe selbst abgeschaltet hat
        eq(ns.ApplyPreset("light"), true)
        eq(GuildPrideDB.craftHints, false, "Light schaltet Handwerk ab")
        eq(ns.ApplyPreset("medium"), true)
        eq(GuildPrideDB.craftHints, true, "zurück, weil Light es abgeschaltet hatte")
        eq(GuildPrideDB.craftCard, false, "selbst abgeschaltet: bleibt aus")
        eq(GuildPrideDB.craftFish, false)
        ScalesDB = oldScales
        for k in pairs(GuildPrideDB) do GuildPrideDB[k] = nil end
        for k, v in pairs(keep) do GuildPrideDB[k] = v end
    end)

    test("Stufe hoch: auch Schalter außerhalb der Listen kommen zurück, alte Schäden heilen beim Einloggen", function()
        local keep, oldScales, oldOpt = {}, ScalesDB, ns.SettingOptions
        for k, v in pairs(GuildPrideDB) do keep[k] = v end
        ScalesDB = {}
        ns.SettingOptions = { { key = "ahTipTrend", tierNeed = "max" }, { key = "ahTipVendor", tierNeed = "max" }, { key = "sellJunk", tierNeed = "solo" } }
        GuildPrideDB.preset, GuildPrideDB.tierOff = nil, nil
        GuildPrideDB.ahTipTrend, GuildPrideDB.ahTipVendor, GuildPrideDB.sellJunk = true, false, true
        ns.ApplyPreset("light")
        eq(GuildPrideDB.ahTipTrend, false); eq(GuildPrideDB.sellJunk, false)
        ns.ApplyPreset("medium")
        eq(GuildPrideDB.sellJunk, true, "gehört wieder dazu"); eq(GuildPrideDB.ahTipTrend, false, "erst bei Max")
        ns.ApplyPreset("max")
        eq(GuildPrideDB.ahTipTrend, true); eq(GuildPrideDB.ahTipVendor, false, "selbst ausgeschaltet: bleibt aus")
        eq(GuildPrideDB.tierOff, nil)
        -- Stand aus 2.80: auf Max, aber noch aus
        GuildPrideDB.ahTipTrend, GuildPrideDB.tierOff = false, { ahTipTrend = true }
        eq(ns.HealTier(), 1); eq(GuildPrideDB.ahTipTrend, true); eq(GuildPrideDB.tierOff, nil)
        GuildPrideDB.ahTipTrend = false
        eq(ns.HealTier(), 0, "danach zählt deine Wahl"); eq(GuildPrideDB.ahTipTrend, false)
        GuildPrideDB.preset, GuildPrideDB.tierOff = "medium", { ahTipTrend = true }
        eq(ns.HealTier(), 0, "Stufe erlaubt es nicht")
        ScalesDB, ns.SettingOptions = oldScales, oldOpt
        for k in pairs(GuildPrideDB) do GuildPrideDB[k] = nil end
        for k, v in pairs(keep) do GuildPrideDB[k] = v end
    end)

    test("Stufe hoch: Schalter, die eine tiefere Stufe abschaltete, kommen zurück (auch wenn du sie nie gesetzt hattest)", function()
        local keep, oldScales = {}, ScalesDB
        for k, v in pairs(GuildPrideDB) do keep[k] = v end
        ScalesDB = {}
        GuildPrideDB.preset, GuildPrideDB.tierOff, GuildPrideDB.tierMarked = nil, nil, nil
        GuildPrideDB.ahTab, GuildPrideDB.ahTooltip, GuildPrideDB.craftSell = nil, nil, nil
        ns.ApplyPreset("light")
        eq(GuildPrideDB.ahTab, false, "Light schaltet Auktionshaus ab")
        ns.ApplyPreset("max")
        eq(GuildPrideDB.ahTab, true, "Max bringt es zurück"); eq(GuildPrideDB.ahTooltip, true); eq(GuildPrideDB.craftSell, true)
        -- Stand aus der Zeit vor dem Fix: Medium hat Max-Schalter schon auf „aus“ gesetzt, ohne Merkzettel
        GuildPrideDB.preset, GuildPrideDB.tierOff, GuildPrideDB.tierMarked = "medium", nil, nil
        GuildPrideDB.ahTab = false
        ns.MigrateTierOff()
        eq(GuildPrideDB.tierMarked, true); eq(GuildPrideDB.tierOff.ahTab, true, "nachgetragen")
        eq(GuildPrideDB.tierOff.buffFood, nil, "Medium-Schalter bleiben unberührt")
        ns.ApplyPreset("max")
        eq(GuildPrideDB.ahTab, true, "nach dem Nachtragen kommt es zurück")
        -- einmal genügt: danach zählt die Wahl wieder
        GuildPrideDB.preset, GuildPrideDB.tierMarked = "medium", true
        GuildPrideDB.ahTab = false
        ns.MigrateTierOff()
        eq(GuildPrideDB.tierOff, nil, "kein zweites Mal")
        ScalesDB = oldScales
        for k in pairs(GuildPrideDB) do GuildPrideDB[k] = nil end
        for k, v in pairs(keep) do GuildPrideDB[k] = v end
    end)

    test("Neue Spieler: ohne Wahl startet das schlanke Medium, Umsteiger bleiben bei Max", function()
        local keep = {}
        for k, v in pairs(GuildPrideDB) do keep[k] = v end
        local oldScales = ScalesDB
        ScalesDB = {}
        GuildPrideDB.preset, GuildPrideDB.tierOff = nil, nil
        eq(ns.ApplyDefaultTier(false), false, "Umsteiger: nichts ändern")
        eq(ns.TierChosen(), false); eq(ns.Tier(), "max", "ohne Wahl gilt weiter Max")
        eq(ns.ApplyDefaultTier(true), true)
        eq(ns.Tier(), "medium"); eq(GuildPrideDB.buffFood, true, "Buff-Food an"); eq(GuildPrideDB.restReminder, true, "Erholung an")
        eq(GuildPrideDB.ahTooltip, false, "Auktionshaus erst bei Max")
        -- schon gewählt: nie überschreiben
        ns.ApplyPreset("light")
        eq(ns.ApplyDefaultTier(true), false); eq(ns.Tier(), "light")
        ScalesDB = oldScales
        for k in pairs(GuildPrideDB) do GuildPrideDB[k] = nil end
        for k, v in pairs(keep) do GuildPrideDB[k] = v end
    end)

    test("Lesbarkeit: Farben nur mit Schalter umsetzen", function()
        GuildPrideDB.colorSafe = nil
        eq(ns.ColorSafe("|cff40ff40ja|r"), "|cff40ff40ja|r")
        GuildPrideDB.colorSafe = true
        eq(ns.ColorSafe("|cff40ff40ja|r |cffFF6060nein|r |cffffd100gold|r"), "|cff56b4e9ja|r |cffe69f00nein|r |cffffd100gold|r")
        GuildPrideDB.colorSafe = nil
    end)

    W.roster, C_GuildInfo = oldRoster, oldGuildInfo
    W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
end
