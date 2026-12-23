-- Tests für die Notizzettel auf der Karte (aus tests/run.lua aufgerufen)
return function(test, eq, W, ns)
    local oldMap = C_Map
    C_Map = { GetMapInfo = function(id) return id == 1429 and { mapType = 3 } or nil end }
    W.Load("GuildPrideZettel.lua")
    local Z = ns.Zettel
    local SEP = "\031"
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    local function count()
        local n = 0
        for _ in pairs(GuildPrideDB.zettel or {}) do n = n + 1 end
        return n
    end
    local function chan(sender, m)
        W.Advance(1)
        ns.OnZettelPublic(m, ns.Normalize(sender))   -- wie in GuildPride.lua
    end

    test("Zettel: Gildenzettel über den Gildenkanal, blau, mit Unterschrift", function()
        GuildPrideDB.zettel = {}
        W.Receive("Anna", msg("ZTG", 3, 1429, 4123, 6650, W.server, "Hier liegt Kupfer"))
        local n = GuildPrideDB.zettel["g:Anna#3"]
        eq(n ~= nil, true, "angenommen")
        eq(n.guild, true); eq(n.by, "Anna"); eq(n.text, "Hier liegt Kupfer")
        eq(math.floor(n.x * 10000 + 0.5), 4123)
        -- Abreißen geht nur für den Schreiber selbst
        W.Receive("Bert", msg("ZTX", 3))
        eq(GuildPrideDB.zettel["g:Anna#3"] ~= nil, true, "Fremder kann nicht abreißen")
        W.Receive("Anna", msg("ZTX", 3))
        eq(GuildPrideDB.zettel["g:Anna#3"], nil, "Schreiberin reißt ab")
    end)

    test("Zettel: offener Kanal, weiß, geprüft und begrenzt", function()
        GuildPrideDB.zettel = {}
        chan("Fremd", msg("ZTP", ns.CLIENT_TAG, 1, 1429, 100, 200, W.server, "Vorsicht, Elite!"))
        eq(GuildPrideDB.zettel["p:Fremd#1"] ~= nil, true)
        eq(GuildPrideDB.zettel["p:Fremd#1"].guild, nil, "nicht blau")
        chan("Fremd", msg("ZTP", "X", 2, 1429, 100, 200, W.server, "andere Spielversion"))
        chan("Fremd", msg("ZTP", ns.CLIENT_TAG, 3, 9999, 100, 200, W.server, "unbekannte Karte"))
        chan("Fremd", msg("ZTP", ns.CLIENT_TAG, 4, 1429, 100, 200, W.server, "|||"))
        chan("Fremd", msg("ZTP", ns.CLIENT_TAG, 5, 1429, 100, 200, W.server - 8 * 86400, "zu alt"))
        eq(count(), 1, "Unsinn verworfen")
        eq(GuildPrideDB.zettel["p:Fremd#1"].text, "Vorsicht, Elite!")
        for i = 10, 20 do chan("Spam", msg("ZTP", ns.CLIENT_TAG, i, 1429, 1, 1, W.server, "x" .. i)) end
        eq(count(), 1 + 5, "höchstens 5 fremde Zettel je Absender")
    end)

    test("Zettel: eigener Zettel wird verschickt, Gilde und offen getrennt", function()
        GuildPrideDB.zettel = {}
        W.sent = {}
        local oldChan = ns.PublicChannelId
        ns.PublicChannelId = function() return 7 end
        local kg = Z.Write(1429, 0.5, 0.25, "Treffpunkt Raid", true)
        local kp = Z.Write(1429, 0.1, 0.1, "Für alle", false)
        eq(kg ~= kp and kg ~= nil and kp ~= nil, true)
        while Z.SendNext() do end
        eq(#W.sent, 2)
        eq(W.sent[1].kind, "ZTG"); eq(W.sent[1].target, "@CHANNEL")
        eq(W.sent[2].kind, "ZTP"); eq(W.sent[2].target, "@PUBLIC")
        eq(W.sent[1].msg:find("Treffpunkt Raid", 1, true) ~= nil, true)
        eq(#W.sent[2].msg <= 255, true)
        W.sent = {}
        eq(Z.Tear(kp), true)
        while Z.SendNext() do end
        eq(W.sent[1].kind, "ZTD")
        ns.PublicChannelId = oldChan
    end)

    test("Zettel: Unterschrift mit Vor- und Nachname", function()
        GuildPrideDB.zettel = {}
        local oldF, oldMe = ns.IS_FOREVER, W.me
        ns.IS_FOREVER = true
        W.Receive("Anna-Eichenherz", msg("ZTG", 1, 1429, 1, 1, W.server, "Gruß"))
        eq(GuildPrideDB.zettel["g:Anna Eichenherz#1"].by, "Anna Eichenherz")
        chan("Bert-Steinfaust", msg("ZTP", ns.CLIENT_TAG, 1, 1429, 1, 1, W.server, "Hallo"))
        eq(GuildPrideDB.zettel["p:Bert Steinfaust#1"].by, "Bert Steinfaust")
        local oldFull = UnitFullName
        UnitFullName = function() return "Tester", "Langbart" end
        local k = Z.Write(1429, 0.5, 0.5, "Mein Zettel", true)
        eq(GuildPrideDB.zettel[k].by, "Tester Langbart", "eigener Zettel mit Nachnamen")
        UnitFullName, ns.IS_FOREVER, W.me = oldFull, oldF, oldMe
        GuildPrideDB.zettel = {}
    end)

    test("Zettel: Text wird auf 140 Byte gekürzt, ohne Umlaute zu zerschneiden", function()
        local s = Z.Cut(("ä"):rep(100), 140)
        eq(#s, 140); eq(s, ("ä"):rep(70))
        eq(#Z.Cut(("ä"):rep(100), 139), 138)
    end)

    test("Zettel: ausgeschaltet nimmt nichts an", function()
        GuildPrideDB.zettel = {}
        GuildPrideDB.mapNotes = false
        W.Receive("Anna", msg("ZTG", 9, 1429, 1, 1, W.server, "aus"))
        chan("Fremd2", msg("ZTP", ns.CLIENT_TAG, 9, 1429, 1, 1, W.server, "aus"))
        eq(count(), 0)
        GuildPrideDB.mapNotes = nil
    end)

    test("Zettel: Abgleich in der Gilde – Mitglied reicht bekannten Zettel weiter", function()
        GuildPrideDB.zettel, GuildPrideDB.zettelGone = {}, {}
        W.Receive("Anna", msg("ZTG", 4, 1429, 100, 100, W.server, "Erz hier"))
        W.sent = {}
        W.Receive("Bert", msg("ZTQ", 1))          -- Bert fragt beim Einloggen
        while Z.SendNext() do end
        local relay
        for _, s in ipairs(W.sent) do if s.kind == "ZTR" then relay = s end end
        eq(relay ~= nil, true, "Annas Zettel weitergereicht")
        eq(relay.target, "@CHANNEL")
        eq(relay.msg:find("Anna" .. SEP .. "4" .. SEP, 1, true) ~= nil, true, "mit Schreiberin")
        -- Empfänger: Zettel von Carl, weitergereicht durch Bert
        GuildPrideDB.zettel = {}
        W.Receive("Bert", msg("ZTR", "Carl", 9, 1429, 200, 200, W.server, "Treffpunkt"))
        local n = GuildPrideDB.zettel["g:Carl#9"]
        eq(n ~= nil and n.by, "Carl", "unterschrieben von Carl, nicht von Bert")
        -- abgerissen bleibt abgerissen, auch wenn ihn jemand weiterreicht
        W.Receive("Carl", msg("ZTX", 9))
        W.Receive("Bert", msg("ZTR", "Carl", 9, 1429, 200, 200, W.server - 5, "Treffpunkt"))
        eq(GuildPrideDB.zettel["g:Carl#9"], nil, "kommt nicht wieder")
    end)

    test("Zettel: Weitergabe im offenen Kanal braucht zwei Fremde oder ein Gildenmitglied", function()
        GuildPrideDB.zettel, GuildPrideDB.zettelGone = {}, {}
        local T = W.server
        local function relay(from, author, num, text)
            chan(from, msg("ZTS", ns.CLIENT_TAG, author, num, 1429, 300, 300, T, text))
        end
        relay("Fremd1", "Opfer", 1, "Gefälscht")
        eq(GuildPrideDB.zettel["p:Opfer#1"], nil, "ein Fremder allein reicht nicht")
        relay("Fremd2", "Opfer", 1, "Gefälscht")
        eq(GuildPrideDB.zettel["p:Opfer#1"] ~= nil, true, "zwei verschiedene bestätigen")
        relay("Anna", "Wanderer", 2, "Gruß")
        eq(GuildPrideDB.zettel["p:Wanderer#2"] ~= nil, true, "Gildenmitglied gilt sofort")
    end)

    test("Zettel: ausblenden, Spieler ausblenden, nur Gilde zeigen", function()
        GuildPrideDB.zettel, GuildPrideDB.zettelGone, GuildPrideDB.zettelMuted = {}, {}, {}
        local T = W.server
        chan("Laut", msg("ZTP", ns.CLIENT_TAG, 1, 1429, 1, 1, T, "eins"))
        chan("Laut", msg("ZTP", ns.CLIENT_TAG, 2, 1429, 1, 1, W.server, "zwei"))
        eq(Z.Hide("p:Laut#1"), true)
        eq(GuildPrideDB.zettel["p:Laut#1"], nil)
        chan("Laut", msg("ZTP", ns.CLIENT_TAG, 1, 1429, 1, 1, T, "eins"))
        eq(GuildPrideDB.zettel["p:Laut#1"], nil, "ausgeblendeter kommt nicht wieder")
        eq(Z.Mute("Laut"), true)
        eq(GuildPrideDB.zettel["p:Laut#2"], nil, "alle vom Spieler weg")
        chan("Laut", msg("ZTP", ns.CLIENT_TAG, 3, 1429, 1, 1, W.server, "drei"))
        eq(GuildPrideDB.zettel["p:Laut#3"], nil, "künftige auch nicht")
        Z.Unmute("Laut")
        GuildPrideDB.mapNotesPublic = false
        chan("Leise", msg("ZTP", ns.CLIENT_TAG, 1, 1429, 1, 1, W.server, "hallo"))
        eq(GuildPrideDB.zettel["p:Leise#1"], nil, "Zettel für alle aus")
        W.Receive("Anna", msg("ZTG", 7, 1429, 1, 1, W.server, "Gilde geht"))
        eq(GuildPrideDB.zettel["g:Anna#7"] ~= nil, true, "Gildenzettel weiter da")
        GuildPrideDB.mapNotesPublic = nil
    end)

    test("Zettel: Zeichen zählen Umlaute einfach", function()
        eq(Z.Chars("Grüße"), 5)
        eq(Z.Chars(""), 0)
    end)

    test("Zettel: ferne Zettel werden höchstens einmal je Sekunde gerechnet, nahe sofort richtig", function()
        local oldPos, oldSize, oldMini, oldOffset = C_Map.GetPlayerMapPosition, C_Map.GetMapWorldSize, Minimap, Z.Offset
        C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end
        C_Map.GetMapWorldSize = function() return 10000, 10000 end
        Minimap = { GetWidth = function() return 140 end, GetZoom = function() return 0 end, GetFrameLevel = function() return 1 end }
        GuildPrideDB.zettel = {}
        for i = 1, 100 do
            GuildPrideDB.zettel["p:Fern#" .. i] = { map = 1429, x = 0.1, y = 0.1, t = W.server, sender = "Fern" .. i, text = "x" }
        end
        local near = { map = 1429, x = 0.505, y = 0.5, t = W.server, sender = "Nah", text = "x" }   -- 50 Yards entfernt
        GuildPrideDB.zettel["p:Nah#1"] = near
        local calls = 0
        Z.Offset = function(n) calls = calls + 1; return oldOffset(n) end
        Z.ForgetNear()
        local ok, err = pcall(function()
            for _ = 1, 5 do Z.UpdateMinimap(); W.Advance(0.1) end
            eq(calls <= 110, true, "Rechnungen: " .. calls)
            eq(Z.Near()["p:Nah#1"], near); eq(Z.Near()["p:Fern#1"], nil)
            -- weiter weg ist er wieder scharf, gelöscht ist er weg
            Z.armed["p:Nah#1"] = false
            W.Advance(2); Z.Near(); eq(Z.armed["p:Nah#1"], true, "wieder scharf")
            GuildPrideDB.zettel["p:Nah#1"] = nil
            Z.ForgetNear(); eq(Z.Near()["p:Nah#1"], nil)
        end)
        Z.Offset = oldOffset
        C_Map.GetPlayerMapPosition, C_Map.GetMapWorldSize, Minimap = oldPos, oldSize, oldMini
        GuildPrideDB.zettel = {}
        if not ok then error(err, 0) end
    end)

    test("Zettel: geschützte Position zählt als keine Position", function()
        local SECRET = {}
        local oldPos, oldSize, oldBest, oldSecret, oldOpen, oldPrint = C_Map.GetPlayerMapPosition, C_Map.GetMapWorldSize,
            C_Map.GetBestMapForUnit, issecretvalue, Z.OpenWriter, ns.Print
        local px, map, opened, said = SECRET, 1429, 0, 0
        C_Map.GetPlayerMapPosition = function() return { GetXY = function() return px, px end } end
        C_Map.GetMapWorldSize = function() return 1000, 1000 end
        C_Map.GetBestMapForUnit = function() return map end
        issecretvalue = function(v) return rawequal(v, SECRET) end
        Z.OpenWriter = function() opened = opened + 1 end
        ns.Print = function() said = said + 1 end
        local ok, err = pcall(function()
            local n = { map = 4711, x = 0.5, y = 0.5 }   -- eigene Karte: Größen werden gemerkt
            W.Advance(5); eq(Z.Offset(n), nil)
            Z.WriteHere(); eq(opened, 0, "kein Zettel an geschützter Stelle"); eq(said, 1)
            map = SECRET; Z.WriteHere(); eq(opened, 0); eq(said, 2)
            map, px = 1429, 0.4
            W.Advance(5); eq(math.floor(Z.Offset(n) + 0.5), 100)
            Z.WriteHere(); eq(opened, 1)
        end)
        C_Map.GetPlayerMapPosition, C_Map.GetMapWorldSize, C_Map.GetBestMapForUnit = oldPos, oldSize, oldBest
        issecretvalue, Z.OpenWriter, ns.Print = oldSecret, oldOpen, oldPrint
        if not ok then error(err, 0) end
    end)

    -- Gildenpunkte auf der Weltkarte (Map/GuildPrideMap.lua): Quelle der Punkte abfangen
    local function withMap(fn)
        local old = { ns.AddMapSource, SlashCmdList.GUILDPRIDE, ns.IS_FOREVER, W.roster, GetGuildRosterInfo, issecretvalue,
            UnitExists, UnitFullName, ns.MapShareChanged, ns.MapShowChanged, GuildPrideDB.mapShow }
        local pins
        ns.AddMapSource = function(f) pins = f end
        GuildPrideDB.mapShow = nil
        local ok, err = pcall(function()
            W.Load("GuildPrideMap.lua")
            fn(function()
                W.Advance(3)
                local who = {}
                for _, p in ipairs(pins(100)) do
                    local pin = {}
                    pcall(p.enter, pin)
                    who[#who + 1] = pin.who
                    who[pin.who] = pin
                end
                table.sort(who)
                return who
            end)
        end)
        ns.AddMapSource, SlashCmdList.GUILDPRIDE, ns.IS_FOREVER, W.roster, GetGuildRosterInfo, issecretvalue,
            UnitExists, UnitFullName, ns.MapShareChanged, ns.MapShowChanged, GuildPrideDB.mapShow = unpack(old, 1, 11)
        W.Fire("GUILD_ROSTER_UPDATE")
        if not ok then error(err, 0) end
    end

    test("Karte: Gruppenmitglied mit gleichem Vornamen blendet anderes Gildenmitglied nicht aus", function()
        withMap(function(shown)
            ns.IS_FOREVER = true
            W.roster = { { "Reon Strobek", 3 }, { "Reon Anders", 3 } }
            W.Fire("GUILD_ROSTER_UPDATE")
            W.Receive("Reon Strobek", msg("POS", 100, 500, 500, 1))
            W.Receive("Reon Anders", msg("POS", 100, 400, 400, 2))
            eq(#shown(), 2, "ohne Gruppe beide")
            UnitExists = function(u) return u == "party1" end
            UnitFullName = function(u) if u == "party1" then return "Reon", "Strobek" end return W.me, "" end
            local who = shown()
            eq(#who, 1); eq(who[1], "Reon Anders")
        end)
    end)

    test("Karte: geschützte Namen und Zonen in der Gildenliste", function()
        withMap(function(shown)
            local SECRET = {}
            W.roster = { { "Anna", 3 }, { "Bert", 3 } }
            W.Fire("GUILD_ROSTER_UPDATE")
            W.Receive("Anna", msg("POS", 100, 500, 500, 1))
            issecretvalue = function(v) return rawequal(v, SECRET) end
            GetGuildRosterInfo = function(i) return i == 1 and "Anna" or SECRET, "R", 3, 20, "K", SECRET, "", "", true, 0, "MAGE" end
            local who = shown()
            eq(#who, 1); eq(who[who[1]].zone, nil, "geschützte Zone nicht anzeigen"); eq(who[who[1]].level, 20)
        end)
    end)

    test("Gruppensuche: Filter-Knopf hängt nicht am sicheren Such-Knopf (der ist im Kampf geparkt)", function()
        local oldCreate, oldGF, oldSecure = CreateFrame, ns.GroupFinder, ns.SecureClickButton
        local secure, filter = oldCreate(), nil
        ns.SecureClickButton = function() return secure end
        CreateFrame = function(kind, ...)
            local f = oldCreate(kind, ...)
            f.SetPoint = function(self, ...) local t = rawget(self, "points") or {}; self.points = t; t[#t + 1] = { ... } end
            if kind == "Button" and not filter then filter = f end
            return f
        end
        local n = #W.frames
        ns.GroupFinder = { page = oldCreate(), BROWSER = true, DungeonFilter = function() end, LIST_BAR_Y = -88 }
        local ok, err = pcall(W.Load, "GuildPrideHelpBrowser.lua")
        CreateFrame, ns.GroupFinder, ns.SecureClickButton = oldCreate, oldGF, oldSecure
        for i = #W.frames, n + 1, -1 do W.frames[i].events = {} end
        if not ok then error(err, 0) end
        eq(filter ~= nil and #filter.points, 1)
        eq(rawequal(filter.points[1][2], secure), false)
    end)

    C_Map = oldMap
end
