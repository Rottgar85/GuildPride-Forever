-- GuildPride Handwerk: Ruf, den ein Händler für ein Rezept verlangt (WoW Forever)
-- Nur Händler, deren Rufstufe nicht am Rezept-Item steht (sonst: GuildPrideCraftRepData.lua).
-- Derselbe Bauplan kann je Händler eine andere Fraktion und Stufe brauchen (Gelkis/Magram).
-- Daten: Wowhead Forever, Händlerlisten, Stand 2026-12-16, eigene Zusammenstellung.
-- [Händler] = { Fraktion, { Stufe, Rezept-Items, quest = nötige Quest, spec = nötige Spezialisierung }, … }
-- Stufe: 5 Freundlich … 8 Ehrfürchtig, 0 = „mehr als Freundlich“ (genaue Stufe unbekannt).
-- Items: „a-b“ = von a bis b, „a-b/2“ = jedes zweite.
local ADDON, ns = ...

local ALCHEMY = { { 5, "250369 250371 250377 250383 250997" },
    { 6, "250364 250365 250372-250374 250379 250384 250386 250387 250981 250987 250993-250995 250998" } }
local SMITH = { { 5, "251418-251422 251428-251432 285290" },
    { 6, "251413-251417 251423-251427 251433-251437 251447-251449 251465 251466 251471 285291" } }
local COOK = { { 5, "249888 249889" }, { 6, "249890" } }
local ENCHANT = { { 5, "249493-249496 249502-249510" },
    { 6, "249525 249526 249529 249530 249532 249534-249539 274393 274394 274398 274399 274401 289560" } }
local ENGINEER = { { 5, "264209 264211 280321-280323 280325-280328 285286" },
    { 6, "264216 264217 264220-264222 264232 264234 264235 264237 285287 285288" } }
local LEATHER = { { 5, "252834 252836-252842 252848-252852 252900-252903" },
    { 6, "252853-252857 252860-252864 252872-252876 252904-252907 252910-252913 252922-252925 252941" } }
local TAILOR = { { 5, "254024-254032/2 254036 254050-254072/2 254080-254092/2" }, { 6, "254108-254118/2" } }
-- Zentauren: je Clan sind andere Berufe billiger
local ARCANE = "249486 249489 252833 253974 254682 274491"   -- Verzauberkunst, Lederverarbeitung, Schneiderei
local CRAFT = "250979 250985 251390 251458 269901 269903"    -- Alchemie, Schmiedekunst, Ingenieurskunst

ns.CraftVendorRep = {
    factions = {   -- englischer Name, falls das Spiel keinen liefert
        [92] = "Gelkis Clan Centaur", [93] = "Magram Clan Centaur", [609] = "Cenarion Circle",
        [2586] = "Azeroth Commerce Authority", [2587] = "Durotar Supply and Logistics",
        [2747] = "Barkskin Burrow", [2765] = "Guardians of Hyjal",
    },
    vendors = {
        ["Molkar"] = { 92, { 6, ARCANE }, { 8, CRAFT } },
        ["Gorhak"] = { 93, { 6, CRAFT }, { 8, ARCANE } },
        ["Kania"] = { 609, { 5, "234271 234272" } },
        ["Dala Fairmaw"] = { 2747, { 5, "274415" }, { 6, "254134 274424" }, { 8, "13517" } },
        ["Aisarra Nightmeadow"] = { 2765,
            { 5, "273952-274016/4 276542", quest = 96344 },
            { 0, "273953-274017/4 276543", spec = "gloves" },
            { 0, "273954-274018/4 276544", spec = "shoulders" },
            { 0, "273955-274019/4 276545", spec = "boots" } },
        -- Händlergunst: Horde im Brachland, Allianz im Rotkammgebirge
        ["Apothecary Durelle"] = { 2587, unpack(ALCHEMY) }, ["Nina Surefire"] = { 2586, unpack(ALCHEMY) },
        ["Gor'mak"] = { 2587, unpack(SMITH) }, ["Stondry Darkhammer"] = { 2586, unpack(SMITH) },
        ["Aza'bek"] = { 2587, unpack(COOK) }, ["Kalsey Sanden"] = { 2586, unpack(COOK) },
        ["Beneris"] = { 2587, unpack(ENCHANT) }, ["Alynsia"] = { 2586, unpack(ENCHANT) },
        ["Fizzlefuse"] = { 2587, unpack(ENGINEER) }, ["Fritz Fizzle"] = { 2586, unpack(ENGINEER) },
        ["Pawani"] = { 2587, unpack(LEATHER) }, ["Daniel Stitchsong"] = { 2586, unpack(LEATHER) },
        ["Jim'bek"] = { 2587, unpack(TAILOR) }, ["Mivin Shadowweave"] = { 2586, unpack(TAILOR) },
    },
}
