-- GuildPride: Eingänge der Dungeons und Raids von WoW Forever (Ziele im Reisezeit-Rechner, /gp reise)
-- Nur Fakten, kein fremder Code. Quellen (installierte Addons, nur gelesen):
--   LM  = Leatrix_Maps/Leatrix_Maps_Icons.lua (Dungeon-/Raid-Symbole je Gebietskarte, Forever-Ausgabe)
--   FDJ = ForeverDungeonJournal/Data/DungeonEntrances.lua und Systems/Raids.lua („Dungeon Journal“
--         von Exehn, laut SOURCES.txt im Spiel geprüft)
-- Wo beide Quellen den Eingang kennen, liegen sie höchstens ~2 Kartenprozent auseinander; genommen ist
-- LM, sonst die eine vorhandene Quelle. Abweichungen stehen beim Eintrag. Was keine Quelle belegt, fehlt.
-- { Schlüssel (ns.Instances / ns.DungeonData), Art, Gebietskarte (uiMapID), x, y (0…1)
--   [, faction = "A"|"H": liegt in einer Hauptstadt dieser Fraktion] [, src] }
local _, ns = ...

ns.DungeonEntrances = {
    -- Östliche Königreiche
    { "thanes", "dungeon", 1455, 0.277, 0.479, faction = "A", src = "LM" },   -- FDJ: 43.5/52.0 (Abstieg am Hohen Sitz)
    { "lordaeron", "dungeon", 1458, 0.725, 0.114, faction = "H", src = "LM" }, -- FDJ: Tirisfal 63.4/67.4 (Weg nach Unterstadt)
    { "excav", "dungeon", 1437, 0.478, 0.562, src = "LM+FDJ" },
    { "dalaran", "dungeon", 1416, 0.085, 0.593, src = "LM+FDJ" },
    { "dm", "dungeon", 1436, 0.425, 0.717, src = "LM+FDJ" },
    { "sfk", "dungeon", 1421, 0.448, 0.678, src = "LM+FDJ" },
    { "stocks", "dungeon", 1453, 0.524, 0.700, faction = "A", src = "LM+FDJ" },
    { "gnomer", "dungeon", 1426, 0.243, 0.398, src = "LM+FDJ" },
    { "sm_gy", "dungeon", 1420, 0.848, 0.304, src = "FDJ" },                 -- LM: ein Symbol für das Kloster (82.6/33.8)
    { "sm_lib", "dungeon", 1420, 0.854, 0.324, src = "FDJ" },
    { "sm_arm", "dungeon", 1420, 0.826, 0.338, src = "LM+FDJ" },
    { "sm_cath", "dungeon", 1420, 0.826, 0.338, src = "LM+FDJ" },
    { "ulda", "dungeon", 1418, 0.446, 0.121, src = "LM" },                   -- FDJ: 44.3/12.0
    { "drowned", "dungeon", 1434, 0.213, 0.278, src = "LM" },                -- FDJ: 21.4/27.9
    { "kroldok", "dungeon", 2548, 0.375, 0.373, src = "LM+FDJ" },
    { "st", "dungeon", 1435, 0.699, 0.536, src = "LM" },                     -- FDJ: 69.5/53.5
    -- Schwarzfelsspitze: zwei Wege in den Berg (Sengende Schlucht und Brennende Steppe)
    { "brd", "dungeon", 1427, 0.348, 0.853, src = "LM" },                    -- FDJ: 34.8/84.0
    { "brd", "dungeon", 1428, 0.294, 0.383, src = "LM" },
    { "lbrs", "dungeon", 1427, 0.348, 0.853, src = "LM" },
    { "lbrs", "dungeon", 1428, 0.294, 0.383, src = "LM" },
    { "ubrs", "dungeon", 1427, 0.348, 0.853, src = "LM" },
    { "ubrs", "dungeon", 1428, 0.294, 0.383, src = "LM" },
    { "scholo", "dungeon", 1422, 0.697, 0.732, src = "LM+FDJ" },
    { "strat_live", "dungeon", 1423, 0.278, 0.116, src = "LM" },             -- Haupttor; FDJ: 27.7/10.4
    { "strat", "dungeon", 1423, 0.436, 0.195, src = "LM" },                  -- Dienstboteneingang; FDJ: 41.6/17.1
    -- Kalimdor
    { "rfc", "dungeon", 1454, 0.526, 0.490, faction = "H", src = "LM+FDJ" },
    { "wc", "dungeon", 1413, 0.460, 0.364, src = "LM+FDJ" },
    { "rfk", "dungeon", 1413, 0.429, 0.902, src = "LM+FDJ" },
    { "rfd", "dungeon", 1413, 0.490, 0.939, src = "LM" },                    -- FDJ: 50.0/92.0
    { "bfd", "dungeon", 1440, 0.145, 0.142, src = "LM+FDJ" },
    { "mara", "dungeon", 1443, 0.291, 0.625, src = "LM+FDJ" },
    { "zf", "dungeon", 1446, 0.387, 0.200, src = "LM+FDJ" },
    -- Düsterbruch: Flügel-Eingänge im Inneren (LM); FDJ nennt nur den Haupteingang 59.0/45.0
    { "dmn", "dungeon", 1444, 0.625, 0.249, src = "LM" },
    { "dmw", "dungeon", 1444, 0.603, 0.302, src = "LM" },
    { "dme", "dungeon", 1444, 0.648, 0.302, src = "LM" },
    { "alcaz", "dungeon", 1445, 0.753, 0.141, src = "LM+FDJ" },
    { "blackmaw", "dungeon", 1447, 0.386, 0.332, src = "LM+FDJ" },
    { "shaper", "dungeon", 1449, 0.481, 0.061, src = "LM+FDJ" },
    -- Raids
    { "ony", "raid", 1445, 0.526, 0.768, src = "LM+FDJ" },
    { "hyjal", "raid", 2482, 0.850, 0.330, src = "FDJ" },
    { "barrow", "raid", 2482, 0.700, 0.620, src = "FDJ" },
}
