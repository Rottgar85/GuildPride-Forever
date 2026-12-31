-- Default stat weights per archetype. Values are "points per 1 stat", primary stat = 1.0.
-- They are starting points; users can override them in ScalesDB.customWeights.
local ADDON, GP = ...
-- Scales läuft in GuildPride in einem eigenen Unter-Namensraum (GP.Scales)
GP.Scales = GP.Scales or {}
local ns = GP.Scales
local C = ns.C

local W = {}
ns.Weights = W

W.archetypes = {
  STR_DPS  = { role = "DAMAGER", primary = "STR", STR = 1.00, CRIT = .42, HASTE = .45, MASTERY = .40, VERS = .38, HIT = .60, EXP = .50, AP = .45, WDPS = 3.0, STA = .02, ARMOR = 0 },
  AGI_DPS  = { role = "DAMAGER", primary = "AGI", AGI = 1.00, CRIT = .44, HASTE = .42, MASTERY = .40, VERS = .38, HIT = .60, EXP = .45, AP = .45, WDPS = 2.0, STA = .02, ARMOR = 0 },
  INT_DPS  = { role = "DAMAGER", primary = "INT", INT = 1.00, CRIT = .43, HASTE = .46, MASTERY = .40, VERS = .38, HIT = .70, SP = .85, SPI = .05, STA = .02, ARMOR = 0 },
  INT_HEAL = { role = "HEALER",  primary = "INT", INT = 1.00, CRIT = .38, HASTE = .44, MASTERY = .40, VERS = .36, SP = .90, HEAL = .90, SPI = .45, MP5 = .80, STA = .03, ARMOR = 0 },
  STR_TANK = { role = "TANK",    primary = "STR", STR = .80, STA = 1.00, ARMOR = .10, DODGE = .55, PARRY = .55, BLOCK = .40, DEF = .70, HASTE = .45, MASTERY = .50, VERS = .55, CRIT = .25, HIT = .35, EXP = .45, WDPS = 1.0 },
  AGI_TANK = { role = "TANK",    primary = "AGI", AGI = .90, STA = 1.00, ARMOR = .12, DODGE = .60, DEF = .70, HASTE = .40, MASTERY = .45, VERS = .55, CRIT = .25, HIT = .35, EXP = .45, AP = .20 },
}

-- Retail spec order.
local retail = {
  WARRIOR = { "STR_DPS", "STR_DPS", "STR_TANK" },
  PALADIN = { "INT_HEAL", "STR_TANK", "STR_DPS" },
  HUNTER  = { "AGI_DPS", "AGI_DPS", "AGI_DPS" },
  ROGUE   = { "AGI_DPS", "AGI_DPS", "AGI_DPS" },
  PRIEST  = { "INT_HEAL", "INT_HEAL", "INT_DPS" },
  DEATHKNIGHT = { "STR_TANK", "STR_DPS", "STR_DPS" },
  SHAMAN  = { "INT_DPS", "AGI_DPS", "INT_HEAL" },
  MAGE    = { "INT_DPS", "INT_DPS", "INT_DPS" },
  WARLOCK = { "INT_DPS", "INT_DPS", "INT_DPS" },
  MONK    = { "AGI_TANK", "INT_HEAL", "AGI_DPS" },
  DRUID   = { "INT_DPS", "AGI_DPS", "AGI_TANK", "INT_HEAL" },
  DEMONHUNTER = { "AGI_DPS", "AGI_TANK", "INT_DPS" },
  EVOKER  = { "INT_DPS", "INT_HEAL", "INT_DPS" },
}
-- Classic talent tree order (Era / Cata / Mists differ only where noted).
local classic = {
  WARRIOR = { "STR_DPS", "STR_DPS", "STR_TANK" },
  PALADIN = { "INT_HEAL", "STR_TANK", "STR_DPS" },
  HUNTER  = { "AGI_DPS", "AGI_DPS", "AGI_DPS" },
  ROGUE   = { "AGI_DPS", "AGI_DPS", "AGI_DPS" },
  PRIEST  = { "INT_HEAL", "INT_HEAL", "INT_DPS" },
  DEATHKNIGHT = { "STR_TANK", "STR_DPS", "STR_DPS" },
  SHAMAN  = { "INT_DPS", "AGI_DPS", "INT_HEAL" },
  MAGE    = { "INT_DPS", "INT_DPS", "INT_DPS" },
  WARLOCK = { "INT_DPS", "INT_DPS", "INT_DPS" },
  MONK    = { "AGI_TANK", "INT_HEAL", "AGI_DPS" },
  -- Mists hat 4 Druiden-Spezialisierungen. Classic hat 3 Talentbäume (Forever hat zwar GetSpecialization,
  -- aber nur 3 klassische Bäume). Der Bär-Tank steckt im Wildkampf-Baum (Baum 2): darum ist er die vierte
  -- Spezialisierung, die nur von Hand gewählt wird (/scales spec 4). Die Talentpunkte zeigen immer den Baum.
  DRUID   = (GetSpecialization and not C.isForever and { "INT_DPS", "AGI_DPS", "AGI_TANK", "INT_HEAL" }) or { "INT_DPS", "AGI_DPS", "INT_HEAL", "AGI_TANK" },
}
W.specMap = C.isRetail and retail or classic

function W.GetArchetypeKey(class, specIndex)
  local list = W.specMap[class] or {}
  return list[specIndex] or list[1] or "STR_DPS"
end

-- Classic-Inhalte (WoW Forever, Classic Era): eigene Werte je Klasse und Talentbaum, wie Pawn es macht.
-- Einheit wie GetItemStats sie dort liefert: Attribute, Angriffskraft, Zauberschaden je Punkt,
-- Krit/Treffer/Ausweichen/Parieren/Blocken je 1 % („Anlegen: … um 1 %“), Waffen-DPS je Schadenspunkt
-- pro Sekunde (MDPS Nahkampf, RDPS Fernkampf und Zauberstab). Richtwerte aus bekannten Classic-
-- Umrechnungen (1 Waffen-DPS ≈ 14 Angriffskraft, 1 % Krit ≈ 20–30 Angriffskraft …), gerundet.
-- Eigene Tabelle, kein Pawn-Code (dessen Lizenz verbietet Bearbeitungen).
-- Schulschaden (FIRE, FROST …) zählt nur für Zauber der Schule; SP = „Schaden und Heilung“.
local DPS = { STA = .1, ARMOR = .005, SPI = .05 }
local function spec(base, t)
  local out = {}
  for k, v in pairs(base) do out[k] = v end
  for k, v in pairs(t) do out[k] = v end
  return out
end
local CASTER = { STA = .1, ARMOR = .005, RDPS = 1.5 }   -- Zauberstab
local HEALER = { STA = .1, ARMOR = .005, RDPS = .8 }
-- Forever (Method, Feral-Bär, Ausdauer = 1): Rüstung 0,24 je Punkt. Expertise ca. 23 je %; für Nahkampf
-- gilt: Expertise je % ca. 41 Stärke bzw. 36 Beweglichkeit. Den Deckel (6,5 %) rechnet Scales noch nicht.
local TANK = { ARMOR = .24, STA = 1, EXP = 23 }
W.classicSpecs = {
  WARRIOR = {
    spec(DPS, { role = "DAMAGER", primary = "STR", STR = 1, AGI = .65, AP = .5, CRIT = 10.7, HIT = 13.9, MDPS = 6.4, RDPS = .3, EXP = 41 }),
    spec(DPS, { role = "DAMAGER", primary = "STR", STR = 1, AGI = .6, AP = .5, CRIT = 8, HIT = 7, MDPS = 5.2, RDPS = .3, EXP = 41 }),
    spec(TANK, { role = "TANK", primary = "STR", STR = .35, AGI = .6, AP = .1, DEF = 1.2, DODGE = 8, PARRY = 7, BLOCK = 5,
      BLOCKVAL = .2, HIT = 4, CRIT = 2, MDPS = 2.5, RDPS = .2 }),
  },
  PALADIN = {
    spec(HEALER, { role = "HEALER", primary = "INT", INT = 1, SPI = .3, MP5 = 1.3, HEAL = .55, SCRIT = 4 }),
    spec(TANK, { role = "TANK", primary = "STR", STR = .3, AGI = .5, INT = .4, DEF = 1.2, DODGE = 7, PARRY = 6, BLOCK = 5,
      BLOCKVAL = .2, SP = .4, HOLY = .4, MP5 = 1, MDPS = 2 }),
    spec(DPS, { role = "DAMAGER", primary = "STR", STR = 1, AGI = .6, INT = .3, AP = .45, CRIT = 7, HIT = 8, MDPS = 5.3,
      SP = .2, HOLY = .2, MP5 = .8, EXP = 41 }),
  },
  HUNTER = {
    spec(DPS, { role = "DAMAGER", primary = "AGI", AGI = 1, INT = .8, STR = .05, AP = .45, RAP = .5, CRIT = 7, HIT = 9, MP5 = 2.4, RDPS = 2.4, MDPS = .75 }),
    spec(DPS, { role = "DAMAGER", primary = "AGI", AGI = 1, INT = .9, STR = .05, AP = .5, RAP = .55, CRIT = 6, HIT = 9, MP5 = 2.4, RDPS = 2.6, MDPS = .75 }),
    -- Überleben (Icy Veins): Waffen-DPS, Treffer, Kritisch, Beweglichkeit, Angriffskraft; Verhältnisse nach Method.
    spec(DPS, { role = "DAMAGER", primary = "AGI", AGI = 1, INT = .8, STR = .05, AP = .5, RAP = .55, CRIT = 9.4, HIT = 12.2, MP5 = 2.4, RDPS = 5.6, MDPS = 1 }),
  },
  ROGUE = {
    -- Expertise je % 36 Beweglichkeit (Method). Feingefühl (Subtlety): Waffen-DPS, Expertise, Treffer (Icy Veins).
    spec(DPS, { role = "DAMAGER", primary = "AGI", AGI = 1, STR = .5, AP = .45, CRIT = 8, HIT = 9, MDPS = 3, RDPS = .2, EXP = 36 }),
    spec(DPS, { role = "DAMAGER", primary = "AGI", AGI = 1, STR = .5, AP = .45, CRIT = 8, HIT = 9, MDPS = 3, RDPS = .2, EXP = 36 }),
    spec(DPS, { role = "DAMAGER", primary = "AGI", AGI = 1, STR = .5, AP = .45, CRIT = 8, HIT = 12.2, MDPS = 5.6, RDPS = .2, EXP = 36 }),
  },
  PRIEST = {
    spec(HEALER, { role = "HEALER", primary = "INT", INT = 1, SPI = .5, MP5 = 1.2, HEAL = .7, SCRIT = 3 }),
    spec(HEALER, { role = "HEALER", primary = "INT", INT = 1, SPI = .7, MP5 = 1.35, HEAL = .8, SCRIT = 2.5 }),
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, SHADOW = 1, INT = .2, SPI = .2, MP5 = 1, SCRIT = 6, SHIT = 9 }),
  },
  SHAMAN = {
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, NATURE = 1, FIRE = .3, FROST = .2, INT = .3, SPI = .1, MP5 = 1.1, SCRIT = 8, SHIT = 8 }),
    spec(DPS, { role = "DAMAGER", primary = "STR", STR = 1, AGI = .85, INT = .3, AP = .5, CRIT = 9, HIT = 7, MDPS = 3,
      SP = .3, NATURE = .3, MP5 = .8, EXP = 41 }),
    spec(HEALER, { role = "HEALER", primary = "INT", INT = 1, SPI = .6, MP5 = 1.3, HEAL = .9, SCRIT = 4 }),
  },
  MAGE = {
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, ARCANE = .9, FROST = .5, FIRE = .1, INT = .45, SPI = .5, MP5 = 1.1, SCRIT = 6, SHIT = 8 }),
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, FIRE = .95, FROST = .3, ARCANE = .15, INT = .44, SPI = .07, MP5 = .9, SCRIT = 7.5, SHIT = 9 }),
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, FROST = .95, ARCANE = .15, FIRE = .05, INT = .37, SPI = .06, MP5 = .8, SCRIT = 5.5, SHIT = 11 }),
  },
  WARLOCK = {
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, SHADOW = .9, FIRE = .35, INT = .4, SPI = .1, MP5 = 1, SCRIT = 3.5, SHIT = 11, STA = .15 }),
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, SHADOW = .8, FIRE = .8, INT = .4, SPI = .5, MP5 = 1, SCRIT = 6, SHIT = 11, STA = .15 }),
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, SHADOW = .95, FIRE = .25, INT = .35, SPI = .25, MP5 = .65, SCRIT = 8, SHIT = 14, STA = .15 }),
  },
  DRUID = {
    spec(CASTER, { role = "DAMAGER", primary = "INT", SP = 1, ARCANE = .65, NATURE = .45, INT = .4, SPI = .35, MP5 = .6, SCRIT = 5.5, SHIT = 10 }),
    -- Katze: Waffen-DPS zählt in Gestalt nicht
    spec(DPS, { role = "DAMAGER", primary = "AGI", STR = 1.45, AGI = 1, AP = .6, CRIT = 6, HIT = 6, INT = .1, ARMOR = .02, STA = .15, MDPS = 0, EXP = 36 }),
    spec(HEALER, { role = "HEALER", primary = "INT", INT = 1, SPI = .85, MP5 = .6, HEAL = 1.2, SCRIT = 3 }),
    -- Bär (Forever, Method: EP des Feral-Bären, Ausdauer = 1). Waffen-DPS zählt laut Quelle; ohne Parieren und Blocken.
    spec(TANK, { role = "TANK", primary = "AGI", STR = .56, AGI = .64, AP = .25, HIT = 7.8, CRIT = 6, HASTE = 5.1, DODGE = 2, DEF = 1.8, MDPS = 3.6 }),
  },
}
-- Prozentwerte („+1 % Krit“) liefern nur Classic Era und Forever; TBC bis Mists rechnen mit Wertungen.
W.useClassic = C.isForever or C.isVanilla

function W.Get(class, specIndex)
  local key = W.GetArchetypeKey(class, specIndex)
  local custom = ScalesDB and ScalesDB.customWeights and ScalesDB.customWeights[class .. specIndex]
  local classic = W.useClassic and W.classicSpecs[class] and W.classicSpecs[class][specIndex]
  return custom or classic or W.archetypes[key], key
end
