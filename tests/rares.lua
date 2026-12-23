-- Tests: Rares – Sichtungen von anderen (Rares/GuildPrideRaresCore.lua)
return function(test, eq, W, ns)
    test("Rares: unbekannte Gegner von anderen nur begrenzt merken, bekannte immer", function()
        local oldRares, oldDB = ns.Rares, GuildPrideDB.rares
        ns.Rares = { WORLD_BOSSES = { [12397] = true }, RARE_SPAWNS = { [61] = { "Thuros", 1, 1, {} } } }
        W.Load("GuildPrideRaresCore.lua")
        local R = ns.Rares
        GuildPrideDB.rares = { seen = {}, killed = {}, fav = {}, spawns = {}, opts = {} }
        local db = R.DB()
        eq(R.AcceptSighting(900001), true, "neuer Gegner: noch Platz")
        for i = 1, R.MAX_UNKNOWN do db.spawns[800000 + i] = { pts = {} } end
        eq(R.AcceptSighting(900001), false, "voll")
        eq(R.AcceptSighting(800001), true, "schon gemerkt")
        eq(R.AcceptSighting(61), true, "aus der Liste")
        eq(R.AcceptSighting(12397), true, "Weltboss")
        ns.Rares, GuildPrideDB.rares = oldRares, oldDB
    end)

    -- Rare-Teile frisch laden, fn(R) ausführen und danach alles zurücksetzen
    local function WithRares(files, fn)
        local oldRares, oldDB = ns.Rares, GuildPrideDB.rares
        local oldVig, oldMap = C_VignetteInfo, C_Map
        ns.Rares = { WORLD_BOSSES = {}, RARE_SPAWNS = {}, FRESH = 600 }
        GuildPrideDB.rares = { seen = {}, killed = {}, fav = {}, spawns = {}, opts = { enabled = true } }
        local ok, err = pcall(function()
            W.Load("GuildPrideRaresCore.lua")
            fn(ns.Rares, function() for _, f in ipairs(files) do W.Load(f) end end)
        end)
        if ns.Rares.frame then wipe(ns.Rares.frame.events) end
        ns.Rares, GuildPrideDB.rares = oldRares, oldDB
        C_VignetteInfo, C_Map = oldVig, oldMap
        if not ok then error(err, 0) end
    end

    test("Rares: Minikarten-Symbol ohne Position stört die folgenden nicht", function()
        WithRares({ "GuildPrideRaresScanner.lua" }, function(R, load)
            C_Map = { GetBestMapForUnit = function() return 1429 end, GetPlayerMapPosition = function() return nil end }
            C_VignetteInfo = {
                GetVignettes = function() return { "v1", "v2" } end,
                GetVignetteInfo = function(v)
                    return { objectGUID = "Creature-0-1-0-1-" .. (v == "v1" and 101 or 102) .. "-0", name = v }
                end,
                GetVignettePosition = function(v, map)
                    if not map then error("GetVignettePosition ohne Karte", 0) end
                    if v == "v2" then return { GetXY = function() return 0.25, 0.5 end } end
                end,
            }
            R.Send = function() end
            load()
            R.ScanVignettes()
            eq(R.DB().seen[101], nil, "ohne Position kein Eintrag")
            local e = R.DB().seen[102]
            eq(e and e.map, 1429); eq(e and e.x, 0.25)
        end)
    end)

    test("Rares: Name mit Doppelpunkt gilt als derselbe wie ohne", function()
        WithRares({ "GuildPrideRaresComm.lua" }, function(R, load)
            C_Map = { GetMapInfo = function() return { name = "Test" } end }
            load()
            R.AddSighting(14224, "7:XT", 1418, 0.5, 0.5, nil, nil, W.me)
            local function From(who, name)
                W.Fire("CHAT_MSG_ADDON", "GPRare", "S:14224:" .. name .. ":1418:500:500:::" .. W.server .. ":", "CHANNEL", who)
            end
            From("Anna", "7XT")
            local e = R.DB().seen[14224]
            eq(R.stats.dropped, 0); eq(e.reporters.Anna ~= nil, true, "Meldung zählt")
            eq(e.name, "7:XT", "der volle Name bleibt")
            From("Bert", "Anders"); eq(R.stats.dropped, 1, "anderer Name wird weiter verworfen")
        end)
    end)
end
