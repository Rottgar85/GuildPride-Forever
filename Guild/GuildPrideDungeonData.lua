-- GuildPride: Daten für den Reiter „Dungeons“: Bosse und ihr Loot je Instanz.
-- Schlüssel wie bei den Boss-Notizen: Dungeons "dm", Raids "r:ony" (siehe GuildPrideInstances.lua).
--
--   ["dm"] = {
--       map = 1581,                       -- uiMapID der Dungeon-Karte (optional; ohne sie merkt sich das Addon
--                                         --  die Karte beim ersten Besuch, /gp dungeonkarte id zeigt sie an)
--       bosses = {
--           { name = "Rhahk'Zor", de = "Rhahk'Zor",   -- de ist optional (sonst gilt name)
--             loot = { 5187, 5201 },                  -- Item-IDs; Namen, Symbole und Tooltips liefert das Spiel
--             note = "kurzer Hinweis" },              -- optional
--       },
--   },
--
-- Instanzen ohne Eintrag erscheinen in der Liste ohne Bosse („Noch keine Daten“).
local _, ns = ...

ns.DungeonData = {
}
