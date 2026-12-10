-- Tests: Dungeon-Eingänge im Reisezeit-Rechner (Travel/GuildPrideDungeonEntrances.lua,
-- Travel/GuildPrideTravelTime.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Instances then W.Load("GuildPrideInstances.lua") end
    if not ns.DungeonData then W.Load("GuildPrideDungeonData.lua") end
    if not ns.Dungeons then W.Load("GuildPrideDungeons.lua") end
    if not ns.ListWindow then W.Load("GuildPrideListWindow.lua") end
    if not ns.FlightData then W.Load("GuildPrideFlightData.lua") end
    if not ns.Flight then W.Load("GuildPrideFlight.lua") end
    if not ns.TransitData then W.Load("GuildPrideTransitData.lua") end
    if not ns.Transit then W.Load("GuildPrideTransit.lua") end
    if not ns.SelfTest then W.Load("GuildPrideSelfTest.lua") end
    W.Load("GuildPrideDungeonEntrances.lua")
    if not ns.Travel then W.Load("GuildPrideTravelTime.lua") end
    local TT, L, ST = ns.Travel, ns.L, ns.SelfTest

    -- Karte → Welt: jede Karte ein eigener Bereich auf Kontinent 0 (Karte × 10 + Prozent)
    local function withMap(fn)
        local oldMap, oldVec, oldPos, oldPrint = C_Map, CreateVector2D, UnitPosition, ns.Print
        local said = {}
        CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
        C_Map = {
            GetWorldPosFromMapPos = function(map, v) return 0, CreateVector2D(map * 10 + v.x * 100, v.y * 100) end,
            GetMapPosFromWorldPos = function() return nil end,
            GetMapInfo = function(map) return { name = "Zone" .. map } end,
        }
        ns.Print = function(m) said[#said + 1] = m end
        local ok, err = pcall(fn, said)
        C_Map, CreateVector2D, UnitPosition, ns.Print = oldMap, oldVec, oldPos, oldPrint
        if TT.Window() then TT.Window():Hide() end
        if not ok then error(err, 0) end
    end

    test("Dungeon-Eingänge: jeder Eintrag ist eine bekannte Instanz mit Kartenpunkt und Quelle", function()
        local list = ns.DungeonEntrances
        eq(type(list), "table"); eq(#list >= 40, true, "Classic- und Forever-Instanzen")
        local have = {}
        for _, e in ipairs(list) do
            local known = ns.Instances.Find(e[2], e[1]) or (e[2] == "dungeon" and ns.Dungeons.Get(e[1]))
            eq(known ~= nil and known ~= false, true, "unbekannte Instanz: " .. tostring(e[1]))
            eq(type(e[3]), "number", e[1]); eq(e[4] > 0 and e[4] < 1, true, e[1]); eq(e[5] > 0 and e[5] < 1, true, e[1])
            eq(type(e.src), "string", "Quelle fehlt: " .. e[1])
            eq(e.faction == nil or e.faction == "A" or e.faction == "H", true)
            have[e[1]] = true
        end
        -- alle Raids aus der Instanzliste haben einen belegten Eingang
        for _, r in ipairs(ns.Instances.list.raid) do eq(have[r.key], true, "Raid ohne Eingang: " .. r.key) end
        eq(TT.HasEntrance("brd"), true); eq(TT.HasEntrance("gibtsnicht"), false)
    end)

    test("Dungeon-Eingänge: Ziele mit Weltkoordinaten, zwei Wege in den Schwarzfels, feindliche Hauptstädte markiert", function()
        withMap(function()
            local all = TT.Entrances(nil, "A")
            eq(#all, #ns.DungeonEntrances, "alle umgerechnet")
            local brd = TT.Entrances("brd", "A")
            eq(#brd, 2)
            eq(brd[1].name:find("(Zone1427)", 1, true) ~= nil or brd[1].name:find("(Zone1428)", 1, true) ~= nil, true, "Gebiet im Namen: " .. brd[1].name)
            eq(brd[1].kind, "entrance"); eq(brd[1].inst, "brd"); eq(brd[1].c, 0)
            local ony = TT.Entrances("ony", "A")[1]
            eq(ony.kind, "raid"); eq(ony.map, 1445); eq(ony.mx, 0.526)
            eq(ony.x, 14450 + 52.6); eq(ony.name, ns.Instances.Find("raid", "ony").name)
            eq(#TT.Entrances("dm", "A"), 1); eq(TT.Entrances("dm", "A")[1].name:find("(", 1, true), nil, "ein Eingang: ohne Gebiet")
            eq(TT.Entrances("rfc", "A")[1].hostile, true, "Flammenschlund liegt in Orgrimmar")
            eq(TT.Entrances("rfc", "H")[1].hostile, nil)
            eq(TT.Entrances("rfc", nil)[1].hostile, nil, "ohne Fraktion nichts markieren")
            -- in der Zielauswahl
            local kinds = {}
            for _, t in ipairs(TT.Targets({ faction = "A" })) do kinds[t.kind] = (kinds[t.kind] or 0) + 1 end
            eq(kinds.entrance ~= nil and kinds.raid == 3, true, "Eingänge in der Zielauswahl")
            eq(#TT.Filter(TT.Targets({ faction = "A" }), ns.Instances.Find("raid", "ony").name), 1)
        end)
        -- ohne Kartenumrechnung: keine Eingänge, nichts geraten
        eq(#TT.Entrances(nil, "A"), 0)
    end)

    test("Dungeon-Eingänge: „Reisezeit dorthin“ rechnet zum schnelleren Eingang, unbekannte Instanz nicht", function()
        withMap(function(said)
            -- neben dem Eingang in der Brennenden Steppe (Karte 1428, 29.4/38.3)
            UnitPosition = function() return 14280 + 29.4 + 5, 38.3, 0, 0 end
            eq(TT.OpenToDungeon("brd"), true)
            local win = TT.Window()
            eq(win:IsShown(), true)
            eq(win.lines[1]:find("Zone1428", 1, true) ~= nil, true, "Ziel ist der nahe Eingang: " .. tostring(win.lines[1]))
            eq(win.lines[2]:find(L["zu Fuß"], 1, true) ~= nil, true)
            eq(TT.OpenToDungeon("gibtsnicht"), false)
            eq(said[#said], (L["%s: Für diesen Eingang hat GuildPride keine belegten Koordinaten."]):format("gibtsnicht"))
            GuildPrideDB.travelTime = false
            eq(TT.OpenToDungeon("dm"), false)
            eq(said[#said], L["Der Reisezeit-Rechner ist aus (Einstellungen › Komfort)."])
            GuildPrideDB.travelTime = nil
        end)
    end)

    test("Dungeon-Eingänge: Selbsttest meldet, ob die Umrechnung klappt", function()
        local state = TT.EntranceCheck()
        eq(state, ST.MISSING, "ohne C_Map.GetWorldPosFromMapPos")
        withMap(function()
            local s, text = TT.EntranceCheck()
            eq(s, ST.OK); eq(text, (L["%d Eingänge umgerechnet"]):format(#ns.DungeonEntrances))
            local old = C_Map.GetWorldPosFromMapPos
            C_Map.GetWorldPosFromMapPos = function(map, v) if map == 2482 then return nil end return old(map, v) end
            local s2, info = TT.EntranceCheck()
            eq(s2, ST.MISSING); eq(info[1], (L["%d von %d Eingängen ohne Weltkoordinaten"]):format(2, #ns.DungeonEntrances))
            eq(info[2]:find("hyjal (2482)", 1, true) ~= nil, true)
        end)
    end)

    test("Dungeon-Eingänge: alle neuen Texte haben eine englische Übersetzung", function()
        local EN = {}
        local oldLocale = GetLocale
        GetLocale = function() return "enUS" end
        assert(loadfile("Locale/GuildPrideLocale.lua"))("GuildPrideForever", EN)
        GetLocale = oldLocale
        local missing = {}
        for _, key in ipairs({ "Dungeon-Eingang", "Raid-Eingang", "Stadt der anderen Fraktion", "Reisezeit dorthin",
            "%s: Für diesen Eingang hat GuildPride keine belegten Koordinaten.", "%d Eingänge umgerechnet",
            "%d von %d Eingängen ohne Weltkoordinaten", "Reisezeit: Dungeon-Eingänge lassen sich auf die Weltkarte umrechnen",
            "Schnellster Weg zum Eingang: Flug, Schiff, Ruhestein oder zu Fuß (geschätzt)." }) do
            if not EN.HasEnglish(key) then missing[#missing + 1] = key end
        end
        eq(#missing, 0, "ohne Englisch: " .. table.concat(missing, " | "))
    end)
end
