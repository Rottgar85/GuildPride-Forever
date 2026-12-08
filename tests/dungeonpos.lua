-- Tests für die Live-Position im Dungeon (Dungeons/GuildPrideDungeonPos.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideDungeonPos.lua")
    local P = ns.DungeonPos
    local w, h = 1365.33, 768
    local F = P.Focal(h, 90)

    -- Pfeile, die eine Kamera an diesem Ort sähe (nur die im Bild, wie im Spiel)
    local function Arrows(cam, noise)
        local list, k = {}, 0
        for _, n in ipairs(P.NODES) do
            local sx, sy = P.Project(cam, n[2], n[3], n[4], w, h)
            if sx and sx > 0 and sx < w and sy > 0 and sy < h then
                k = k + 1
                local e = noise and ((k % 3) - 1) * noise or 0
                list[#list + 1] = { n[2], n[3], n[4], sx + e, sy - e }
            end
        end
        return list
    end

    test("Live-Position: Kartengrenzen passen zu den Dungeon-Ebenen", function()
        local bad = {}
        for key, floors in pairs(P.BOUNDS) do
            local d = ns.Dungeons.Get(key)
            if not d then bad[#bad + 1] = "unbekannt " .. key
            elseif #d.floors ~= #floors then bad[#bad + 1] = key .. " Ebenen " .. #floors .. "/" .. #d.floors end
            for i, b in ipairs(floors) do
                if not (b[3] > b[1] and b[4] > b[2]) then bad[#bad + 1] = key .. i end
                -- Kartenbilder sind 3:2, die Grenzen auch
                local ratio = (b[4] - b[2]) / (b[3] - b[1])
                if math.abs(ratio - 1.5) > 0.02 then bad[#bad + 1] = key .. i .. " Seitenverhältnis " .. ratio end
            end
        end
        eq(#bad, 0, table.concat(bad, ", "))
        eq(P.Supported(ns.Dungeons.Get("dm")), true)
        eq(P.Supported(ns.Dungeons.Get("excav")), true)     -- neue Forever-Dungeons über die Minikarten
        eq(P.Supported(ns.Dungeons.Get("zf")), false)
    end)

    test("Live-Position: Weltort auf die Karte und Ebenenwahl", function()
        -- Ragefire: Ecken der Karte
        local u, v = P.ToMap("rfc", 1, 39.6, 452.9)
        eq(math.abs(u) < 1e-9 and math.abs(v) < 1e-9, true, "links oben")
        u, v = P.ToMap("rfc", 1, -452.9, -286)
        eq(math.abs(u - 1) < 1e-9 and math.abs(v - 1) < 1e-9, true, "rechts unten")
        eq(P.ToMap("zf", 1, 0, 0), nil)
        -- Todesminen: Ebene 1 reicht nicht bis y = -900, nur Ebene 2
        eq(P.FloorFor("dm", 1, -100, -900), 2)
        eq(P.FloorFor("dm", 2, -100, -600), 2)   -- liegt auf beiden: die gezeigte bleibt
        eq(P.FloorFor("dm", 1, 5000, 5000), 1)   -- nirgends: bleibt
        eq(P.FloorFor("lbrs", 3, 0, -400), 3)    -- alle Ebenen gleich groß: bleibt
    end)

    test("Live-Position: Kamera aus den Pfeilen der Flugmeister", function()
        -- in den Todesminen, Blick nach Nordwesten, leicht nach unten
        local cam = { -120, -560, 20, 0.9, -0.25, F }
        local list = Arrows(cam)
        eq(#list >= 3, true, "genug Pfeile im Bild (" .. #list .. ")")
        local c, miss = P.Locate(list, nil, P.Center("dm"), w, h, F)
        eq(miss < 0.05, true, "Fehler " .. miss)
        local err = math.sqrt((c[1] - cam[1]) ^ 2 + (c[2] - cam[2]) ^ 2)
        eq(err < 0.5, true, "Ort auf " .. err .. " m genau")
        eq(math.abs(c[4] - cam[4]) < 1e-3, true, "Blickrichtung")
    end)

    test("Live-Position: auch bei ungenauen Pfeilen", function()
        local cam = { 2400, 900, 60, -2.2, -0.1, F }
        local list = Arrows(cam, 0.5)
        eq(#list >= 3, true, "genug Pfeile im Bild (" .. #list .. ")")
        local c = P.Locate(list, nil, P.Center("rfd"), w, h, F)
        local err = math.sqrt((c[1] - cam[1]) ^ 2 + (c[2] - cam[2]) ^ 2)
        eq(err < 5, true, "Ort auf " .. err .. " m genau")
        -- von der letzten Lösung aus nach einem Schritt
        local moved = { cam[1] + 3, cam[2] - 2, cam[3], cam[4] + 0.05, cam[5], cam[6] }
        local c2 = P.Locate(Arrows(moved), c, P.Center("rfd"), w, h, F)
        eq(math.sqrt((c2[1] - moved[1]) ^ 2 + (c2[2] - moved[2]) ^ 2) < 5, true, "nachgeführt")
    end)

    test("Live-Position: Spieler steht um den Zoom vor der Kamera", function()
        local x, y = P.Player({ 0, 0, 0, 0, 0, F }, 10)
        eq(math.abs(x - 10) < 1e-9 and math.abs(y) < 1e-9, true, "nach Norden")
        x, y = P.Player({ 0, 0, 0, math.pi / 2, 0, F }, 10)
        eq(math.abs(x) < 1e-9 and math.abs(y - 10) < 1e-9, true, "nach Westen")
        -- Ziel rechts im Bild liegt im Osten, wenn man nach Norden schaut
        local sx = P.Project({ 0, 0, 0, 0, 0, F }, 100, -10, 0, w, h)
        eq(sx > w / 2, true, "Osten ist rechts")
    end)

    test("Live-Position: Punkt wird geglättet, Ausreißer zählen nicht", function()
        local st = {}
        local pos
        -- im Stand um 0/0 zitternd, dazwischen eine Fehlrechnung 40 Meter daneben
        for k, x in ipairs({ 1, -1, 2, -2, 40, 1, -1, 0, 1 }) do
            pos = P.Smooth(pos, { x, 0, 0, yaw = 0.1, at = 10 + k / 10 }, 0, st)
        end
        eq(math.abs(pos[1]) <= 1, true, "ruhig " .. pos[1])
        eq(math.abs(pos.yaw - 0.1) < 1e-9, true)
        -- beim Laufen zieht der Punkt nach wenigen Messungen zum neuen Ort (sanft, ohne Sprung)
        for k = 1, 4 do pos = P.Smooth(pos, { 10 + k, 0, 0, yaw = 0, at = 11 + k / 10 }, 7, st) end
        eq(pos[1] > 8 and pos[1] < 14, true, "folgt " .. pos[1])
        -- nach langer Pause zählt die neue Messung allein
        pos = P.Smooth(pos, { 500, 0, 0, yaw = 0, at = 20 }, 0, st)
        eq(pos[1], 500)
    end)

    -- Randpfeile nach dem Kompass-Modell: am linken/rechten Rand, Höhe = K · (T − |Winkel|)
    local MODEL = { 860, math.rad(74), math.rad(40), math.rad(80) }
    local function Edges(cam, noise)
        local list, k = {}, 0
        for _, n in ipairs(P.NODES) do
            local a = P.SideAngle(cam, n[2], n[3], n[4])
            local sx, sy = P.Project(cam, n[2], n[3], n[4], w, h)
            local inside = sx and sx > 0 and sx < w and sy > 0 and sy < h
            if not inside and math.abs(a) > MODEL[3] and math.abs(a) < MODEL[4] then
                local y = h / 2 + MODEL[1] * (MODEL[2] - math.abs(a))
                if y > 12 and y < h - 12 then
                    k = k + 1
                    local e = noise and ((k % 3) - 1) * noise or 0
                    list[#list + 1] = { n[2], n[3], n[4], a < 0 and 12 or w - 12, y + e, edge = true }
                end
            end
        end
        return list
    end

    test("Live-Position: Kompass-Modell der Randpfeile wird gelernt", function()
        local samples = {}
        for k = 1, 20 do
            local a = math.rad(42 + k * 1.5)
            samples[#samples + 1] = { a = a, y = MODEL[1] * (MODEL[2] - a) + ((k % 3) - 1) * 10 }
        end
        local model, sd = P.FitSide(samples)
        eq(math.abs(model[1] - 860) < 30, true, "K " .. model[1])
        eq(math.abs(math.deg(model[2]) - 74) < 1, true, "T " .. math.deg(model[2]))
        eq(sd < 10, true, "Abweichung " .. sd)
        eq(P.FitSide({ { a = 1, y = 0 }, { a = 1.2, y = 50 } }), nil)   -- steigend: kein Kompass
        -- Pfeil links, Ziel rechts: passt nicht
        local cam = { 0, 0, 0, 0, 0, F }
        eq(P.EdgeMiss(cam, 100, -300, 0, 12, h / 2, w, h, MODEL), 60)
        eq(P.EdgeMiss(cam, 100, -300, 0, w / 2, h - 5, w, h, MODEL), nil)  -- oberer Rand: nicht genutzt
    end)

    test("Live-Position: Randpfeile legen den Ort genauer fest", function()
        local cam = { -3700, -2300, 160, 2.4, -0.2, F }
        local img, edges = Arrows(cam, 0.5), Edges(cam, 4)
        eq(#edges >= 4, true, "Randpfeile (" .. #edges .. ")")
        for _, e in ipairs(Edges(cam)) do
            eq(math.abs(P.EdgeMiss(cam, e[1], e[2], e[3], e[4], e[5], w, h, MODEL)) < 1e-6, true, "Randpfeil passt")
        end
        P.side = MODEL
        local guess = { cam[1] + 30, cam[2] - 30, cam[3] + 10, cam[4] + 0.01, cam[5], F }
        local only = P.Solve(img, guess, w, h, F)
        local all = {}
        for _, e in ipairs(img) do all[#all + 1] = e end
        for _, e in ipairs(edges) do all[#all + 1] = e end
        local both = P.Solve(all, guess, w, h, F)
        P.side = nil
        local function Off(c) return math.sqrt((c[1] - cam[1]) ^ 2 + (c[2] - cam[2]) ^ 2) end
        eq(Off(both) < 3, true, "mit Randpfeilen " .. Off(both) .. " m daneben (ohne " .. Off(only) .. " m)")
    end)

    test("Live-Position: beim Laufen läuft der Punkt gleichmäßig mit", function()
        local st, pos = {}, nil
        local worst = 0
        -- 7 m/s nach Norden, Messungen alle 0,1 s mit ±3 m Rauschen
        for k = 0, 40 do
            local t = 10 + k / 10
            local noise = ((k * 7) % 5 - 2) * 1.5
            pos = P.Smooth(pos, { 7 * (t - 10) + noise, noise, 0, yaw = 0, at = t }, k == 0 and 0 or 7, st)
            if k > 15 then worst = math.max(worst, math.abs(pos[1] - 7 * (t - 10))) end
        end
        eq(worst < 2.5, true, "höchstens " .. worst .. " m neben der wahren Lage")
        -- zwischen zwei Messungen läuft der gezeichnete Punkt weiter
        local ahead = P.Predict(pos, st, pos.at + 0.05)
        eq(ahead[1] > pos[1] + 0.2, true, "weitergerechnet")
        eq(P.Predict(pos, {}, pos.at + 0.05), pos)   -- im Stand nicht
    end)

    test("Live-Position: eine falsche Lesung wird aussortiert", function()
        local cam = { -120, -560, 20, 0.9, -0.25, F }
        local list = Arrows(cam)
        eq(#list >= 5, true, "genug Pfeile (" .. #list .. ")")
        list[2][4], list[2][5] = list[2][4] + 40, list[2][5] - 25   -- Pfeil hing noch am vorigen Ziel
        local c, miss = P.Locate(list, nil, P.Center("dm"), w, h, F)
        local before = math.sqrt((c[1] - cam[1]) ^ 2 + (c[2] - cam[2]) ^ 2)
        c, miss = P.Prune(list, c, miss, w, h, F)
        local after = math.sqrt((c[1] - cam[1]) ^ 2 + (c[2] - cam[2]) ^ 2)
        eq(after < 0.5, true, "danach " .. after .. " m (vorher " .. before .. " m)")
        eq(miss < 0.1, true, "Fehler " .. miss)
    end)

    test("Live-Position: vorher verfolgtes Ziel kommt zurück", function()
        local calls = {}
        local pin = { 1, 77 }
        local oldEnum = rawget(_G, "Enum")
        Enum = { SuperTrackingMapPinType = { TaxiNode = 2 } }
        C_SuperTrack = {
            GetSuperTrackedMapPin = function() return pin[1], pin[2] end,
            GetSuperTrackedQuestID = function() return 0 end,
            IsSuperTrackingUserWaypoint = function() return false end,
            SetSuperTrackedMapPin = function(kind, id) pin = { kind, id }; calls[#calls + 1] = kind .. ":" .. id end,
            ClearSuperTrackedMapPin = function() pin = {}; calls[#calls + 1] = "clear" end,
        }
        P.Keep()
        C_SuperTrack.SetSuperTrackedMapPin(2, 13)   -- Messen: Flugmeister Tarrens Mühle
        P.GiveBack()
        eq(table.concat(calls, ","), "2:13,clear,1:77")
        -- verfolgte vorher selbst einen unserer Flugmeister (z. B. nach einem Absturz): nicht zurück
        calls, pin = {}, { 2, 13 }
        P.Keep()
        P.GiveBack()
        eq(table.concat(calls, ","), "clear")
        -- ein anderes Addon hat umgestellt: dessen Ziel bleibt
        calls, pin = {}, { 1, 77 }
        P.Keep()
        P.GiveBack(true)
        eq(#calls, 0)
        C_SuperTrack, Enum = nil, oldEnum
    end)
end
