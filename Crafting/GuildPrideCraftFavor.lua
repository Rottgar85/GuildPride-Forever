-- GuildPride Handwerk: Rezepte für Händlergunst (WoW Forever)
-- Alle Baupläne, Muster, Formeln und Rezepte, die die Berufs-Händler gegen Händlergunst verkaufen,
-- je Beruf mit Fertigkeit und Preis. Fenster: Knopf „Händlergunst“ im Reiter Handwerk, /gp gunst.
-- Händler: Horde im Brachland, Allianz im Rotkammgebirge (dort, wo die Versorgungskisten abgegeben werden).
-- Daten: Wowhead Forever, Währung „Merchant's Favor“ (currency=3402), Stand 2026-12-09, eigene Zusammenstellung.
local ADDON, ns = ...
local L = ns.L

local F = {}
ns.CraftFavor = F

-- Reihenfolge der Berufe im Fenster (Skill-Line-IDs)
F.ORDER = { 164, 165, 171, 197, 202, 333, 185 }

-- Händler je Beruf und Fraktion: { Name, Karte, x, y }
F.VENDORS = {
    [164] = { Horde = { "Gor'mak", 1413, 49.8, 29.6 },            Alliance = { "Stondry Darkhammer", 1433, 10.4, 74.4 } },
    [165] = { Horde = { "Pawani", 1413, 49.6, 29.6 },             Alliance = { "Daniel Stitchsong", 1433, 10, 72.4 } },
    [171] = { Horde = { "Apothecary Durelle", 1413, 49.8, 29.4 }, Alliance = { "Nina Surefire", 1433, 10.8, 72.4 } },
    [197] = { Horde = { "Jim'bek", 1413, 49.6, 29.4 },            Alliance = { "Mivin Shadowweave", 1433, 10, 72.4 } },
    [202] = { Horde = { "Fizzlefuse", 1413, 49.8, 29.6 },         Alliance = { "Fritz Fizzle", 1433, 10.4, 74.2 } },
    [333] = { Horde = { "Beneris", 1413, 49.6, 29.8 },            Alliance = { "Alynsia", 1433, 11.2, 71.4 } },
    [185] = { Horde = { "Aza'bek", 1413, 49.6, 29.4 },            Alliance = { "Kalsey Sanden", 1433, 10.8, 72.4 } },
}

-- Rezepte je Beruf: { Item-ID, Fertigkeit, Händlergunst, englischer Name (bis der Name im Spiel geladen ist) }
F.RECIPES = {
    [164] = {
        { 251365, 45, 30, "Plans: Veteran's Chain Belt" },
        { 251366, 45, 30, "Plans: Guard's Chain Belt" },
        { 251367, 45, 30, "Plans: Protector's Chain Belt" },
        { 251368, 45, 30, "Plans: Acolyte's Chain Belt" },
        { 251369, 45, 30, "Plans: Crusader's Chain Belt" },
        { 251360, 80, 30, "Plans: Veteran's Gloves" },
        { 251361, 80, 30, "Plans: Guard's Gloves" },
        { 251362, 80, 30, "Plans: Protector's Gloves" },
        { 251363, 80, 30, "Plans: Acolyte's Gloves" },
        { 251364, 80, 30, "Plans: Crusader's Gloves" },
        { 251355, 85, 30, "Plans: Veteran's Boots" },
        { 251356, 85, 30, "Plans: Guard's Boots" },
        { 251357, 85, 30, "Plans: Protector's Boots" },
        { 251358, 85, 30, "Plans: Acolyte's Boots" },
        { 251359, 85, 30, "Plans: Crusader's Boots" },
        { 251380, 95, 30, "Plans: Veteran's Silvered Chain Helm" },
        { 251381, 95, 30, "Plans: Guard's Silvered Chain Helm" },
        { 251382, 95, 30, "Plans: Protector's Silvered Chain Helm" },
        { 251383, 95, 30, "Plans: Acolyte's Silvered Chain Helm" },
        { 251384, 95, 30, "Plans: Crusader's Silvered Chain Helm" },
        { 251370, 110, 30, "Plans: Veteran's Silvered Chain Shirt" },
        { 251371, 110, 30, "Plans: Guard's Silvered Chain Shirt" },
        { 251372, 110, 30, "Plans: Protector's Silvered Chain Shirt" },
        { 251373, 110, 30, "Plans: Acolyte's Silvered Chain Shirt" },
        { 251374, 110, 30, "Plans: Crusader's Silvered Chain Shirt" },
        { 285289, 110, 30, "Plans: Cracked Blacksmith Hammer" },
        { 251375, 125, 30, "Plans: Veteran's Silvered Chain Leggings" },
        { 251376, 125, 30, "Plans: Guard's Silvered Chain Leggings" },
        { 251377, 125, 30, "Plans: Protector's Silvered Chain Leggings" },
        { 251378, 125, 30, "Plans: Acolyte's Silvered Chain Leggings" },
        { 251379, 125, 30, "Plans: Crusader's Silvered Chain Leggings" },
        { 251418, 175, 60, "Plans: Officer's Gauntlet" },
        { 251419, 175, 60, "Plans: Sentinel's Gauntlet" },
        { 251420, 175, 60, "Plans: Warder's Gauntlet" },
        { 251421, 175, 60, "Plans: Prefect's Gauntlet" },
        { 251422, 175, 60, "Plans: Justicar's Gauntlet" },
        { 285290, 195, 60, "Plans: Mithril Blacksmith Hammer" },
        { 251428, 210, 60, "Plans: Officer's Pauldrons" },
        { 251429, 210, 60, "Plans: Sentinel's Pauldrons" },
        { 251430, 210, 60, "Plans: Warder's Pauldrons" },
        { 251431, 210, 60, "Plans: Prefect's Pauldrons" },
        { 251432, 210, 60, "Plans: Justicar's Pauldrons" },
        { 251433, 225, 90, "Plans: Officer's Wristguard" },
        { 251434, 225, 90, "Plans: Sentinel's Wristguard" },
        { 251435, 225, 90, "Plans: Warder's Wristguard" },
        { 251436, 225, 90, "Plans: Prefect's Wristguard" },
        { 251437, 225, 90, "Plans: Justicar's Wristguards" },
        { 251413, 240, 90, "Plans: Officer's Sabatons" },
        { 251414, 240, 90, "Plans: Sentinel's Sabatons" },
        { 251415, 240, 90, "Plans: Warder's Sabatons" },
        { 251416, 240, 90, "Plans: Prefect's Sabatons" },
        { 251417, 240, 90, "Plans: Justicar's Sabatons" },
        { 251423, 250, 90, "Plans: Officer's Waistguard" },
        { 251424, 250, 90, "Plans: Sentinel's Waistguard" },
        { 251425, 250, 90, "Plans: Warder's Waistguard" },
        { 251426, 250, 90, "Plans: Prefect's Waistguard" },
        { 251427, 250, 90, "Plans: Justicar's Waistguard" },
        { 251465, 250, 90, "Plans: Thorium Greatmace" },
        { 251466, 250, 90, "Plans: Thorium Cestus" },
        { 285291, 270, 90, "Plans: Arcanite Blacksmith Hammer" },
        { 251447, 300, 120, "Plans: Enriched Thorium Breastplate" },
        { 251448, 300, 120, "Plans: Enriched Thorium Leggings" },
        { 251449, 300, 120, "Plans: Enriched Thorium Helm" },
        { 251471, 300, 120, "Plans: Legionite Glaive" },
    },
    [165] = {
        { 252765, 60, 30, "Pattern: Brawler's Leather Belt" },
        { 252766, 60, 30, "Pattern: Trapper's Leather Belt" },
        { 252767, 60, 30, "Pattern: Defender's Leather Belt" },
        { 252768, 60, 30, "Pattern: Totemic Leather Belt" },
        { 252769, 60, 30, "Pattern: Stormrider's Leather Belt" },
        { 252770, 60, 30, "Pattern: Wisdom's Leather Belt" },
        { 252777, 75, 30, "Pattern: Brawler's Leather Gloves" },
        { 252778, 75, 30, "Pattern: Trapper's Leather Gloves" },
        { 252779, 75, 30, "Pattern: Defender's Leather Gloves" },
        { 252780, 75, 30, "Pattern: Totemic Leather Gloves" },
        { 252781, 75, 30, "Pattern: Stormrider's Leather Gloves" },
        { 252782, 75, 30, "Pattern: Wisdom's Leather Gloves" },
        { 252786, 85, 30, "Pattern: Brawler's Leather Boots" },
        { 252787, 85, 30, "Pattern: Trapper's Leather Boots" },
        { 252788, 85, 30, "Pattern: Defender's Leather Boots" },
        { 252789, 85, 30, "Pattern: Totemic Leather Boots" },
        { 252790, 85, 30, "Pattern: Stormrider's Leather Boots" },
        { 252791, 85, 30, "Pattern: Wisdom's Leather Boots" },
        { 252798, 100, 30, "Pattern: Brawler's Leather Hood" },
        { 252799, 100, 30, "Pattern: Trapper's Leather Hood" },
        { 252800, 100, 30, "Pattern: Defender's Leather Hood" },
        { 252801, 100, 30, "Pattern: Totemic Leather Hood" },
        { 252802, 100, 30, "Pattern: Stormrider's Leather Hood" },
        { 252803, 100, 30, "Pattern: Wisdom's Leather Hood" },
        { 252805, 110, 30, "Pattern: Brawler's Leather Tunic" },
        { 252806, 110, 30, "Pattern: Trapper's Leather Tunic" },
        { 252807, 110, 30, "Pattern: Defender's Leather Tunic" },
        { 252808, 110, 30, "Pattern: Totemic Leather Tunic" },
        { 252809, 110, 30, "Pattern: Stormrider's Leather Tunic" },
        { 252810, 110, 30, "Pattern: Wisdom's Leather Tunic" },
        { 252820, 125, 30, "Pattern: Brawler's Leather Legguards" },
        { 252821, 125, 30, "Pattern: Trapper's Leather Legguards" },
        { 252822, 125, 30, "Pattern: Defender's Leather Kilt" },
        { 252823, 125, 30, "Pattern: Totemic Leather Leggings" },
        { 252824, 125, 30, "Pattern: Stormrider's Leather Kilt" },
        { 252825, 125, 30, "Pattern: Wisdom's Leather Leggings" },
        { 252836, 175, 60, "Pattern: Prowler's Leather Gloves" },
        { 252837, 175, 60, "Pattern: Skulker's Leather Gloves" },
        { 252838, 175, 60, "Pattern: Stalker's Leather Gloves" },
        { 252839, 175, 60, "Pattern: Warden's Leather Gloves" },
        { 252840, 175, 60, "Pattern: Skirmisher's Leather Gloves" },
        { 252841, 175, 60, "Pattern: Skycaller's Leather Gloves" },
        { 252842, 175, 60, "Pattern: Mender's Leather Gloves" },
        { 252834, 185, 60, "Pattern: Forceful Thick Armor Kit" },
        { 252848, 210, 60, "Pattern: Prowler's Leather Shoulders" },
        { 252849, 210, 60, "Pattern: Skulker's Leather Shoulder" },
        { 252850, 210, 60, "Pattern: Warden's Leather Shoulders" },
        { 252851, 210, 60, "Pattern: Skycaller's Leather Shoulders" },
        { 252852, 210, 60, "Pattern: Mender's Leather Shoulders" },
        { 252900, 210, 60, "Pattern: Stalker's Mail Shoulders" },
        { 252901, 210, 60, "Pattern: Skycaller's Mail Shoulders" },
        { 252902, 210, 60, "Pattern: Skirmisher's Mail Shoulders" },
        { 252903, 210, 60, "Pattern: Mender's Mail Shoulders" },
        { 252853, 225, 90, "Pattern: Prowler's Leather Bracers" },
        { 252854, 225, 90, "Pattern: Skulker's Leather Bracers" },
        { 252855, 225, 90, "Pattern: Warden's Leather Bracers" },
        { 252856, 225, 90, "Pattern: Skycaller's Leather Bracers" },
        { 252857, 225, 90, "Pattern: Mender's Leather Bracers" },
        { 252904, 225, 90, "Pattern: Stalker's Mail Bracers" },
        { 252905, 225, 90, "Pattern: Skycaller's Mail Bracers" },
        { 252906, 225, 90, "Pattern: Skirmisher's Mail Bracers" },
        { 252907, 225, 90, "Pattern: Mender's Mail Bracers" },
        { 252860, 235, 90, "Pattern: Prowler's Leather Boots" },
        { 252861, 235, 90, "Pattern: Skulker's Leather Boots" },
        { 252862, 235, 90, "Pattern: Warden's Leather Boots" },
        { 252863, 235, 90, "Pattern: Skycaller's Leather Boots" },
        { 252864, 235, 90, "Pattern: Mender's Leather Boots" },
        { 252910, 235, 90, "Pattern: Stalker's Mail Sabatons" },
        { 252911, 235, 90, "Pattern: Skycaller's Mail Sabatons" },
        { 252912, 235, 90, "Pattern: Skirmisher's Mail Sabatons" },
        { 252913, 235, 90, "Pattern: Mender's Mail Sabatons" },
        { 252941, 235, 90, "Pattern: Mystic Rugged Armor Kit" },
        { 252872, 250, 90, "Pattern: Prowler's Leather Waistguard" },
        { 252873, 250, 90, "Pattern: Skulker's Leather Waistguard" },
        { 252874, 250, 90, "Pattern: Warden's Leather Waistguard" },
        { 252875, 250, 90, "Pattern: Skycaller's Leather Waistguard" },
        { 252876, 250, 90, "Pattern: Mender's Leather Waistguard" },
        { 252922, 250, 90, "Pattern: Stalker's Mail Belt" },
        { 252923, 250, 90, "Pattern: Skycaller's Mail Belt" },
        { 252924, 250, 90, "Pattern: Skirmisher's Mail Belt" },
        { 252925, 250, 90, "Pattern: Mender's Mail Belt" },
    },
    [171] = {
        { 250381, 65, 45, "Recipe: Elixir of Lesser Spirit" },
        { 250376, 75, 45, "Recipe: Lesser Mageblood Elixir" },
        { 250367, 95, 45, "Recipe: Lesser Cleric's Elixir" },
        { 250388, 95, 45, "Recipe: Elixir of Lesser Intellect" },
        { 250378, 120, 45, "Recipe: Lesser Arcane Elixir" },
        { 250990, 130, 45, "Recipe: Mender's Potion" },
        { 250978, 135, 45, "Recipe: Spellblasting Potion" },
        { 250984, 140, 45, "Recipe: Frenzy Potion" },
        { 250383, 165, 120, "Recipe: Elixir of Greater Spirit" },
        { 250377, 175, 120, "Recipe: Greater Mageblood Elixir" },
        { 250369, 195, 120, "Recipe: Greater Cleric's Elixir" },
        { 250371, 200, 120, "Recipe: Elixir of Greater Fortitude" },
        { 250997, 245, 120, "Recipe: Dragonfire Potion" },
        { 250365, 250, 180, "Recipe: Elixir of the Phalanx" },
        { 250995, 265, 180, "Recipe: Caustic Smog Potion" },
        { 250364, 275, 180, "Recipe: Elixir of Cunning" },
        { 250374, 275, 180, "Recipe: Elixir of Sages" },
        { 250384, 275, 180, "Recipe: Elixir of the Whale" },
        { 250386, 275, 180, "Recipe: Elixir of Ferocity" },
        { 250994, 275, 180, "Recipe: Potion of Venomous Blood" },
        { 250373, 280, 180, "Recipe: Elixir of the Owl" },
        { 250993, 280, 180, "Recipe: Major Mender's Potion" },
        { 250998, 280, 180, "Recipe: Potion of Elemental Purging" },
        { 250372, 285, 180, "Recipe: Elixir of Wicked Regeneration" },
        { 250379, 285, 180, "Recipe: Elixir of Nature Power" },
        { 250981, 285, 180, "Recipe: Major Spellblasting Potion" },
        { 250987, 290, 240, "Recipe: Major Frenzy Potion" },
        { 250387, 300, 240, "Recipe: Elixir of the Grizzly" },
    },
    [197] = {
        { 253890, 60, 30, "Pattern: Pristine Boots" },
        { 253892, 60, 30, "Pattern: Silky Boots" },
        { 253894, 60, 30, "Pattern: Flame Boots" },
        { 253896, 60, 30, "Pattern: Shadow Boots" },
        { 253898, 60, 30, "Pattern: Pearly Boots" },
        { 253900, 60, 30, "Pattern: Shining Boots" },
        { 253914, 75, 30, "Pattern: Pristine Gloves" },
        { 253916, 75, 30, "Pattern: Silky Gloves" },
        { 253918, 75, 30, "Pattern: Flame Gloves" },
        { 253920, 75, 30, "Pattern: Shadow Gloves" },
        { 253922, 75, 30, "Pattern: Pearly Gloves" },
        { 253924, 75, 30, "Pattern: Shining Gloves" },
        { 253926, 85, 30, "Pattern: Pristine Sash" },
        { 253928, 85, 30, "Pattern: Silky Sash" },
        { 253930, 85, 30, "Pattern: Flame Sash" },
        { 253932, 85, 30, "Pattern: Shadow Sash" },
        { 253934, 85, 30, "Pattern: Pearly Sash" },
        { 253936, 85, 30, "Pattern: Shining Sash" },
        { 253950, 100, 30, "Pattern: Pristine Circlet" },
        { 253952, 100, 30, "Pattern: Silky Circlet" },
        { 253954, 100, 30, "Pattern: Flame Circlet" },
        { 253956, 100, 30, "Pattern: Shadow Circlet" },
        { 253958, 100, 30, "Pattern: Pearly Circlet" },
        { 253960, 100, 30, "Pattern: Shining Circlet" },
        { 253962, 110, 30, "Pattern: Pristine Gown" },
        { 253964, 110, 30, "Pattern: Silky Gown" },
        { 253966, 110, 30, "Pattern: Flame Gown" },
        { 253968, 110, 30, "Pattern: Shadow Gown" },
        { 253970, 110, 30, "Pattern: Pearly Gown" },
        { 253972, 110, 30, "Pattern: Shining Gown" },
        { 253988, 125, 30, "Pattern: Pristine Leggings" },
        { 253990, 125, 30, "Pattern: Silky Leggings" },
        { 253992, 125, 30, "Pattern: Flame Leggings" },
        { 253994, 125, 30, "Pattern: Shadow Leggings" },
        { 253996, 125, 30, "Pattern: Pearly Leggings" },
        { 253998, 125, 30, "Pattern: Shining Leggings" },
        { 254024, 165, 60, "Pattern: Frothing Handwraps" },
        { 254026, 165, 60, "Pattern: Fiery Handwraps" },
        { 254028, 165, 60, "Pattern: Black Handwraps" },
        { 254030, 165, 60, "Pattern: Golden Handwraps" },
        { 254032, 165, 60, "Pattern: Radiant Handwraps" },
        { 254036, 190, 60, "Pattern: Mageweave Reagent Bag" },
        { 254050, 195, 60, "Pattern: Nethergeld Shoulders" },
        { 254052, 195, 60, "Pattern: Netherfroth Shoulders" },
        { 254054, 195, 60, "Pattern: Netherflame Shoulders" },
        { 254056, 195, 60, "Pattern: Netherpearl Shoulders" },
        { 254058, 195, 60, "Pattern: Nethershine Shoulders" },
        { 254060, 195, 60, "Pattern: Netherlight Shoulders" },
        { 254062, 205, 60, "Pattern: Nethergeld Cuffs" },
        { 254064, 205, 60, "Pattern: Netherfroth Cuffs" },
        { 254066, 205, 60, "Pattern: Netherflame Cuffs" },
        { 254068, 205, 60, "Pattern: Netherpearl Cuffs" },
        { 254070, 205, 60, "Pattern: Nethershine Cuffs" },
        { 254072, 205, 60, "Pattern: Netherlight Cuffs" },
        { 254080, 215, 60, "Pattern: Runecloth Reagent Bag" },
        { 254082, 215, 60, "Pattern: Gilded Waistcord" },
        { 254084, 215, 60, "Pattern: Frothing Waistcord" },
        { 254086, 215, 60, "Pattern: Fiery Waistcord" },
        { 254088, 215, 60, "Pattern: Black Waistcord" },
        { 254090, 215, 60, "Pattern: Golden Waistcord" },
        { 254092, 215, 60, "Pattern: Radiant Waistcord" },
        { 254108, 235, 90, "Pattern: Gilded Sandals" },
        { 254110, 235, 90, "Pattern: Frothing Sandals" },
        { 254112, 235, 90, "Pattern: Fiery Sandals" },
        { 254114, 235, 90, "Pattern: Black Sandals" },
        { 254116, 235, 90, "Pattern: Golden Sandals" },
        { 254118, 235, 90, "Pattern: Radiant Sandals" },
    },
    [202] = {
        { 264201, 25, 45, "Schematic: SAF-T Tabs" },
        { 264202, 25, 45, "Schematic: SAF-T Dynamite" },
        { 264203, 55, 45, "Schematic: SAF-T Copper Bomb" },
        { 285285, 85, 45, "Schematic: Satchel of Copper Bombs" },
        { 264204, 100, 45, "Schematic: EZ-Thro Wrap" },
        { 264205, 130, 45, "Schematic: EZ-Thro Copper Bomb XL" },
        { 264206, 145, 45, "Schematic: No Slip SAF-T Padding" },
        { 285286, 165, 180, "Schematic: Satchel of Bronze Bombs" },
        { 264209, 175, 180, "Schematic: SAF-T Bell" },
        { 280321, 175, 180, "Schematic: Whimsical Waistwrap" },
        { 280322, 175, 180, "Schematic: Gizmo Girdle" },
        { 280323, 175, 180, "Schematic: Clanking Cord" },
        { 264211, 190, 180, "Schematic: EZ-Thro Fireproof Fuse" },
        { 280325, 200, 180, "Schematic: Floppy Goggles" },
        { 280326, 200, 180, "Schematic: Bent Goggles" },
        { 280327, 200, 180, "Schematic: Stuckbutton Goggles" },
        { 280328, 200, 180, "Schematic: Dented Goggles" },
        { 264216, 225, 270, "Schematic: Emergency Field Cloak" },
        { 264217, 225, 270, "Schematic: Compact Critter Carrier" },
        { 285287, 230, 270, "Schematic: Satchel of Iron Bombs" },
        { 264220, 250, 270, "Schematic: SAF-T Disposable Parachute" },
        { 264221, 250, 270, "Schematic: Gnomish Army Knife" },
        { 264222, 275, 270, "Schematic: Loot-A-Rang" },
        { 285288, 285, 270, "Schematic: Satchel of Dark Iron Bombs" },
        { 264232, 300, 360, "Schematic: Ultrasafe Rechargeable Battery" },
        { 264234, 300, 360, "Schematic: Gnomish Poultryizer" },
        { 264235, 300, 360, "Schematic: Ultralight Goblin Glider" },
        { 264237, 300, 360, "Schematic: Stealthman 52" },
    },
    [333] = {
        { 249476, 130, 45, "Formula: Mystic Mushroom" },
        { 249477, 130, 45, "Formula: Tenets of the Silver Hand" },
        { 249478, 130, 45, "Formula: Polished Driftwood Icon" },
        { 249479, 140, 45, "Formula: Enchant Weapon - Insight" },
        { 249480, 140, 45, "Formula: Enchant Weapon - Recovery" },
        { 249481, 140, 45, "Formula: Enchant Weapon - Revelation" },
        { 249482, 140, 45, "Formula: Glimmering Staff" },
        { 249483, 140, 45, "Formula: Soulstaff" },
        { 249484, 140, 45, "Formula: Orb of Mystic Insight" },
        { 249485, 140, 45, "Formula: Orb of Souls" },
        { 249493, 210, 120, "Formula: Talons of Wrath" },
        { 249494, 210, 120, "Formula: Libram of Invocation" },
        { 249495, 210, 120, "Formula: Totem of Ancestral Protection" },
        { 249496, 210, 120, "Formula: Enchant Necklace - Strength" },
        { 249502, 210, 120, "Formula: Enchant Necklace - Spell Power" },
        { 249503, 210, 120, "Formula: Enchant Necklace - Healing Power" },
        { 249504, 210, 120, "Formula: Enchant Necklace - Agility" },
        { 249505, 210, 120, "Formula: Enchant Necklace - Deflection" },
        { 249506, 220, 120, "Formula: Radiant Staff" },
        { 249507, 220, 120, "Formula: Dreamstaff" },
        { 249508, 220, 120, "Formula: Truesilver Conduit" },
        { 249509, 220, 120, "Formula: Twisting Essence Jar" },
        { 249510, 220, 120, "Formula: Enchant Chest - Absorption" },
        { 249537, 275, 180, "Formula: Brilliant Wand" },
        { 289560, 280, 180, "Formula: Enchant Boots - Speed" },
        { 249525, 300, 240, "Formula: Enchant 2H Weapon - Mighty Spell Power" },
        { 249526, 300, 240, "Formula: Enchant 2H Weapon - Mighty Healing Power" },
        { 249529, 300, 240, "Formula: Idol of the Dream" },
        { 249530, 300, 240, "Formula: Libram of Holy Alacrity" },
        { 249532, 300, 240, "Formula: Totem of Thunder" },
        { 249534, 300, 240, "Formula: Enchant Gloves - Arcane Power" },
        { 249535, 300, 240, "Formula: Enchant Gloves - Natural Power" },
        { 249536, 300, 240, "Formula: Enchant Gloves - Holy Power" },
        { 249538, 300, 240, "Formula: Enchant Bracer - Superior Intellect" },
        { 249539, 300, 240, "Formula: Enchant Bracer - Superior Deflection" },
        { 274393, 300, 240, "Formula: Enchant Off Hand - Wisdom" },
        { 274394, 300, 240, "Formula: Enchant 2H Weapon - Spellblasting" },
        { 274398, 300, 240, "Formula: Enchant Gloves - Superior Strength" },
        { 274399, 300, 240, "Formula: Enchant Cloak - Agility" },
        { 274401, 300, 240, "Formula: Enchant Bracer - Greater Spellpower" },
    },
    [185] = {
        { 249885, 25, 30, "Recipe: Venomous Smoothie" },
        { 249886, 100, 30, "Recipe: Slimy Smoothie" },
        { 249887, 125, 30, "Recipe: Mrrggl Smrrthle" },
        { 249888, 180, 60, "Recipe: Calcified Smoothie" },
        { 249889, 200, 60, "Recipe: Spicy Smoothie" },
        { 249890, 250, 90, "Recipe: Wicked Smoothie" },
    },
}

local function Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return (f == "Horde" or f == "Alliance") and f or nil
end

-- Händler deines Berufs für deine Fraktion (ohne Fraktion: Allianz)
function F.Vendor(line, faction)
    local v = F.VENDORS[line]
    return v and v[faction or Faction() or "Alliance"] or nil
end

-- Beruf und Eintrag eines Rezept-Items; nil, wenn es nicht für Gunst zu haben ist
local byItem
function F.Find(itemID)
    if not byItem then
        byItem = {}
        for line, list in pairs(F.RECIPES) do
            for _, e in ipairs(list) do byItem[e[1]] = { line, e } end
        end
    end
    local hit = byItem[tonumber(itemID) or 0]
    if hit then return hit[1], hit[2] end
end

-- Alles zusammen, was ein Beruf an Gunst kostet
function F.Total(line)
    local sum = 0
    for _, e in ipairs(F.RECIPES[line] or {}) do sum = sum + e[3] end
    return sum
end

-- Name im Spiel (deine Sprache), solange er nicht geladen ist der englische
local asked = {}
function F.Name(e)
    local f = (C_Item and C_Item.GetItemNameByID) or (C_Item and C_Item.GetItemInfo)
    local n = f and f(e[1])
    if type(n) == "string" and n ~= "" then return n end
    if not asked[e[1]] and C_Item and C_Item.RequestLoadItemDataByID then
        asked[e[1]] = true
        pcall(C_Item.RequestLoadItemDataByID, e[1])
    end
    return e[4]
end

-- Deine Fertigkeit im Beruf (nil = du hast ihn nicht)
local function MySkill(line)
    for _, p in ipairs(ns.Craft and ns.Craft.MyProfessions and ns.Craft.MyProfessions() or {}) do
        if p.line == line then return tonumber(p.skill) end
    end
end

-- Zeilen für das Fenster: Händler, Summe, dann je Rezept „(Fertigkeit) Name  ·  Preis“.
-- Fertigkeit grün = kannst du schon lernen, grau = noch nicht. skill: für Tests, sonst deine Fertigkeit.
function F.Lines(line, text, skill)
    skill = skill or MySkill(line)
    local out = {}
    local v = F.Vendor(line)
    local zone = v and ns.CraftNPC and ns.CraftNPC.ZoneName and ns.CraftNPC.ZoneName(v[2]) or ""
    out[1] = { text = v and (L["Händler: %s, %s (%.1f, %.1f) – Strg-Klick: Wegpunkt"]):format(v[1], zone, v[3], v[4]) or "", vendor = v }
    out[2] = { text = (L["%d Rezepte, zusammen %d Händlergunst"]):format(#(F.RECIPES[line] or {}), F.Total(line)) }
    local q = strtrim(text or ""):lower()
    for _, e in ipairs(F.RECIPES[line] or {}) do
        local name = F.Name(e)
        if q == "" or name:lower():find(q, 1, true) or e[4]:lower():find(q, 1, true) then
            local color = (skill and skill >= e[2]) and "40c040" or "808080"
            local rep = v and ns.CraftSource and ns.CraftSource.VendorRep(v[1], e[1])
            out[#out + 1] = { id = e[1], text = ("   |cff%s(%d)|r %s  ·  |cffffd100%d|r %s"):format(color, e[2], name, e[3], L["Gunst"])
                .. (rep and ("  ·  |cffff9933" .. rep.label .. "|r") or "") }
        end
    end
    if #out == 2 then out[3] = { text = "|cff999999" .. L["Nichts gefunden."] .. "|r" } end
    return out
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
function F.Refresh()
    if not win or not win:IsShown() then return end
    local G = ns.CraftGuides
    win.list = F.Lines(win.line, win.search:GetText())
    local lines = {}
    for i, l in ipairs(win.list) do lines[i] = l.text end
    for _, b in ipairs(win.profs) do
        b.icon:SetDesaturated(b.line ~= win.line)
        b.icon:SetAlpha(b.line == win.line and 1 or 0.6)
    end
    win.title:SetText(L["Rezepte für Händlergunst"] .. ": " .. (G and G.Name(win.line) or ""))
    win:SetLines(lines)
end

local function Build()
    local G = ns.CraftGuides
    win = ns.ListWindow({ name = "GuildPrideCraftFavor", title = L["Rezepte für Händlergunst"], rows = 18, width = 560, top = -92,
        sub = L["Was die Berufs-Händler gegen Händlergunst verkaufen. Zahl in Klammern: nötige Fertigkeit (grün = kannst du schon lernen)."] })
    win.profs = {}
    for i, line in ipairs(F.ORDER) do
        local b = CreateFrame("Button", nil, win)
        b:SetSize(28, 28); b:SetPoint("TOPLEFT", 16 + (i - 1) * 34, -58)
        b.line = line
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints(); b.icon:SetTexture(ns.CraftWindow and ns.CraftWindow.ICONS[line] or "Interface\\Icons\\INV_Misc_QuestionMark")
        b:SetScript("OnClick", function() win.line, win.offset = line, 0; F.Refresh() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(G and G.Name(line) or "")
            GameTooltip:AddLine((L["%d Rezepte, zusammen %d Händlergunst"]):format(#F.RECIPES[line], F.Total(line)), 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        win.profs[i] = b
    end
    win.search = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    win.search:SetSize(180, 20); win.search:SetPoint("TOPRIGHT", -18, -62); win.search:SetAutoFocus(false); win.search:SetMaxLetters(40)
    win.search:SetScript("OnTextChanged", function() win.offset = 0; F.Refresh() end)
    win.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    for i, row in ipairs(win.rows) do
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            local r = win.list and win.list[i + win.offset]
            if not (r and r.id) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.id) else GameTooltip:SetText(r.text) end
            GameTooltip:AddLine(L["Shift-Klick: in den Chat"], 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:SetScript("OnMouseUp", function()
            local r = win.list and win.list[i + win.offset]
            if not r then return end
            local v = r.vendor
            if v and IsControlKeyDown() and ns.CraftNPC and ns.CraftNPC.Waypoint then
                ns.CraftNPC.Waypoint(v[2], v[3], v[4], v[1])
                return
            end
            if r.id and IsShiftKeyDown() then
                local link = C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(r.id))
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            end
        end)
    end
    win.line = F.ORDER[1]
    win:SetScript("OnShow", function() win.offset = 0; F.Refresh() end)
    -- Namen kommen nach und nach vom Server: dann neu zeichnen (gebündelt)
    win:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    win:SetScript("OnEvent", function()
        if ns.Debounce then ns.Debounce("craftFavorNames", 0.3, F.Refresh) else F.Refresh() end
    end)
end

function F.Open()
    if not win then
        Build()
        -- zuerst dein eigener Beruf, wenn er Gunst-Rezepte hat
        for _, p in ipairs(ns.Craft and ns.Craft.MyProfessions and ns.Craft.MyProfessions() or {}) do
            if F.RECIPES[p.line] then win.line = p.line; break end
        end
    end
    win:SetShown(not win:IsShown())
end

if ns.Command then ns.Command({ "gunst", "favor" }, function() F.Open() end) end
