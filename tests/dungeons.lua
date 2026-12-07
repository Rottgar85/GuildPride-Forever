-- Tests für den Reiter „Dungeons“ (aus tests/run.lua aufgerufen)
return function(test, eq, W, ns)
    W.Load("GuildPrideInstances.lua")
    ns.DungeonData = nil
    W.Load("GuildPrideDungeonData.lua")
    -- Seite mit nachgebauter Liste bauen, damit auch das Zeichnen läuft
    local function FS() return setmetatable({ SetText = function(self, t) self.text = t end }, { __index = W.magic }) end
    ns.AddTab = function() return CreateFrame("Frame") end
    ns.CreateList = function()
        local l = { rows = {} }
        function l:GetRow(i)
            self.rows[i] = self.rows[i] or setmetatable({ left = FS(), mid = FS(), right = FS(), EnableMouse = function() end,
                SetScript = function(r, k, fn) r[k] = fn end }, { __index = W.magic })
            return self.rows[i]
        end
        function l:Finish(n) self.count = n end
        return l
    end
    W.Load("GuildPrideDungeons.lua")
    local D = ns.Dungeons

    local inInst, zone, kind, mapID = false, "", "none", nil
    IsInInstance = function() return inInst end
    GetInstanceInfo = function() return zone, kind end
    C_Map = { GetBestMapForUnit = function() return mapID end }
    local opened, setTo = 0, nil
    WorldMapFrame = { shown = false, IsShown = function(self) return self.shown end,
        SetMapID = function(_, id) setTo = id end }
    OpenWorldMap = function() opened = opened + 1; WorldMapFrame.shown = true end
    local function Enter(z, k, id) inInst, zone, kind, mapID = true, z, k, id end
    local function Leave() inInst, zone, kind, mapID = false, "", "none", nil; WorldMapFrame.shown = false end

    test("Dungeons: Liste hat Dungeons vor Raids, Schlüssel wie bei den Boss-Notizen", function()
        local all = D.All()
        eq(all[1].key, "rfc")
        eq(D.Key(all[#all]), "r:ony")
        eq(D.Key(D.Find("dungeon", nil) or all[1]), "rfc")
        eq(D.Find("r:ony").name ~= nil, true)
        eq(D.Find("dm") ~= nil, true)
        eq(D.Find("nix"), nil)
    end)

    test("Dungeons: ohne Daten keine Bosse, mit Daten Boss und Loot", function()
        eq(#D.Bosses("dm"), 0)
        ns.DungeonData.dm = { map = 4711, bosses = { { name = "Rhahk'Zor", loot = { 5187 } } } }
        eq(#D.Bosses("dm"), 1)
        eq(D.BossName(D.Bosses("dm")[1]), "Rhahk'Zor")
        eq(D.MapID("dm"), 4711, "Karten-ID aus den Daten")
        ns.DungeonData.dm = nil
    end)

    test("Dungeons: Instanz erkannt, draußen und in Städten nichts", function()
        Leave(); eq(D.Here(), nil)
        Enter("The Deadmines", "party", 100); eq(D.Here(), "dm")
        Enter("Die Todesminen", "party", 100); eq(D.Here(), "dm", "deutscher Name")
        Enter("Onyxia's Lair", "raid", 101); eq(D.Here(), "r:ony")
        Enter("Eastern Kingdoms", "none", 102); eq(D.Here(), nil)
        Enter("Unbekannt", "party", 103); eq(D.Here(), nil)
        Leave()
    end)

    test("Dungeons: Karte geht beim Betreten genau einmal auf und wird gemerkt", function()
        GuildPrideDB = GuildPrideDB or {}
        GuildPrideDB.dungeonMapAuto = nil
        GuildPrideDB.dungeonMaps = nil
        opened = 0
        Enter("The Deadmines", "party", 1581)
        D.OnZone()
        eq(opened, 1, "Karte geöffnet")
        eq(setTo, 1581, "auf der Karte des Dungeons")
        eq(GuildPrideDB.dungeonMaps.dm, 1581, "gemerkt")
        D.OnZone(); eq(opened, 1, "nicht noch einmal")
        Leave()
        eq(D.MapID("dm"), 1581, "auch von draußen")
        D.OnZone()
        Enter("The Deadmines", "party", 1581); D.OnZone()
        eq(opened, 2, "nach dem Verlassen wieder")
        Leave(); D.OnZone()
    end)

    test("Dungeons: jeder Dungeon bekommt seine eigene Karte", function()
        GuildPrideDB.dungeonMaps = nil
        Enter("Wailing Caverns", "party", 1583); D.OnZone(); Leave(); D.OnZone()
        Enter("Shadowfang Keep", "party", 1584); D.OnZone()
        eq(setTo, 1584)
        eq(GuildPrideDB.dungeonMaps.wc, 1583)
        eq(GuildPrideDB.dungeonMaps.sfk, 1584)
        Leave(); D.OnZone()
    end)

    test("Dungeons: abschaltbar, und im Kampf öffnet sich nichts", function()
        GuildPrideDB.dungeonMapAuto = false
        opened = 0
        Enter("Maraudon", "party", 1590); D.OnZone()
        eq(opened, 0, "aus")
        Leave(); D.OnZone()
        GuildPrideDB.dungeonMapAuto = true
        local old = InCombatLockdown
        InCombatLockdown = function() return true end
        Enter("Maraudon", "party", 1590); D.OnZone()
        eq(opened, 0, "im Kampf")
        InCombatLockdown = old
        D.OnZone(); eq(opened, 1, "nach dem Kampf")
        Leave(); D.OnZone()
    end)

    test("Dungeons: Knopf ohne bekannte Karte öffnet nichts", function()
        GuildPrideDB.dungeonMaps = nil
        opened = 0
        eq(D.OpenMap("brd"), false)
        eq(opened, 0)
    end)

    test("Dungeons: Seite zeichnet Liste, Bosse und Loot ohne Fehler", function()
        Leave(); D.OnZone()
        ns.DungeonData.dm = { bosses = { { name = "Rhahk'Zor", note = "Tür", loot = { 5187, 5201 } }, { name = "Edwin", loot = {} } } }
        local page = ns.DungeonsPage
        page:Refresh()
        eq(page.Refresh ~= nil, true)
        Enter("The Deadmines", "party", 1581)
        D.Refresh("dm")
        page:Refresh()
        ns.DungeonData.dm = nil
        page:Refresh()
        Leave()
    end)

    test("Dungeons: Reiter und Befehle gehören ab Medium dazu", function()
        W.Load("GuildPrideTier.lua")
        eq(ns.TIER_TABS["56"], "solo")
        eq(ns.TIER_CMDS.dungeons, "solo")
        eq(ns.TIER_CMDS.dungeonkarte, "solo")
        local found
        for _, k in ipairs(ns.TIER_KEYS.solo) do if k == "dungeonMapAuto" then found = true end end
        eq(found, true, "Schalter gehört zur Stufe")
    end)
end
