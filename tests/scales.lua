-- Tests: Scales-Item-Vergleich (Scales/GuildPrideScalesCompare.lua) mit Classic-Werten wie in WoW Forever.
-- Nachgestellt werden Fehlurteile, bei denen ein schwächeres Item als stärker galt.
return function(test, eq, W, ns)
    local saved = {}
    local function set(k, v) if saved[k] == nil then saved[k] = { rawget(_G, k) } end rawset(_G, k, v) end

    -- Forever: Classic-Inhalte auf neuem Client
    set("WOW_PROJECT_MAINLINE", 1); set("WOW_PROJECT_CLASSIC", 2); set("WOW_PROJECT_CAMELOT", 99); set("WOW_PROJECT_ID", 99)
    local me = { class = "WARRIOR", level = 60, tree = 2 }
    local items, worn = {}, {}   -- items[id] = { loc, classID, subID, stats }, worn[slot] = id
    local function link(id) return "|cff0070dd|Hitem:" .. id .. "::::::::60|h[Item" .. id .. "]|h|r" end
    local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end
    set("UnitClass", function() return "Krieger", me.class end)
    set("UnitLevel", function() return me.level end)
    set("GetLocale", function() return "deDE" end)
    set("GetSpecialization", nil); set("GetPrimaryTalentTree", nil)
    set("GetNumTalentTabs", function() return 3 end)
    set("GetTalentTabInfo", function(i) return "Baum" .. i, "icon", i == me.tree and 31 or 0 end)
    set("GetSpecializationInfo", nil)
    set("IsEquippableItem", function() return true end)
    set("IsSpellKnown", function() return false end)
    set("GetDetailedItemLevelInfo", function() return 60 end)
    set("GetInventoryItemLink", function(_, slot) return worn[slot] and link(worn[slot]) or nil end)
    set("InCombatLockdown", function() return false end)
    set("C_TooltipInfo", nil)
    set("ScalesDB", { minUpgradePct = 0.5 })
    set("ScalesCharDB", {})
    local oldItem = C_Item
    C_Item = W.Item({
        GetItemInfoInstant = function(l)
            local it = items[idOf(l)]
            if not it then return nil end
            return idOf(l), "", "", it.loc, "", it.classID or 4, it.subID or 4
        end,
        GetItemStats = function(l) local it = items[idOf(l)]; return it and it.stats end,
        GetDetailedItemLevelInfo = function() return 60 end,
    })
    local oldScales = ns.Scales
    ns.Scales = nil
    for _, f in ipairs({ "LocaleEN", "LocaleDE", "Compat", "StatWeights", "ArmorTypes", "Specs", "Stats", "Simulator", "Compare" }) do
        W.Load("GuildPrideScales" .. f .. ".lua")
    end
    local S = ns.Scales
    local function As(class, tree)
        me.class, me.tree = class, tree
        S.Specs.Invalidate()
        S.weights = S.Weights.Get(class, tree)
        S.Sim.last = { value = 100, gearScore = 1000, label = "DPS" }   -- Charakterwerte braucht der Vergleich nicht
        S.Compare.InvalidateBudget()
    end
    local n = 100
    local function Item(loc, stats, classID, subID)
        n = n + 1
        items[n] = { loc = loc, stats = stats, classID = classID, subID = subID }
        return link(n), n
    end
    -- besser(a, b): a ist für die aktive Spezialisierung mehr wert als b
    local function Better(a, b) return S.Compare.ItemScore(a, S.weights) > S.Compare.ItemScore(b, S.weights) end

    test("Scales: Werte eines noch nicht geladenen Items werden nicht als leer gemerkt", function()
        As("WARRIOR", 1)
        local l, id = Item("INVTYPE_FINGER", {})
        eq(next(S.Stats.GetItemStats(l)), nil, "Spiel kennt das Item noch nicht")
        items[id].stats = { ITEM_MOD_STRENGTH_SHORT = 12 }
        eq(S.Stats.GetItemStats(l).STR, 12, "später geladen")
    end)

    test("Scales: Krieger – Waffen-DPS zählt wie in Classic (1 DPS ≈ 14 Angriffskraft)", function()
        As("WARRIOR", 2)
        local fast = Item("INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 46 }, 2, 8)
        local stat = Item("INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40, ITEM_MOD_STRENGTH_SHORT = 25 }, 2, 8)
        eq(Better(fast, stat), true, "6 DPS mehr schlagen 25 Stärke")
    end)

    test("Scales: Krieger – 1 % Krit und Beweglichkeit sind etwas wert", function()
        As("WARRIOR", 1)
        local crit = Item("INVTYPE_FINGER", { ITEM_MOD_CRIT_RATING_SHORT = 2 })
        local str = Item("INVTYPE_FINGER", { ITEM_MOD_STRENGTH_SHORT = 12 })
        eq(Better(crit, str), true, "2 % Krit schlagen 12 Stärke")
        local hit = Item("INVTYPE_FINGER", { ITEM_MOD_HIT_RATING_SHORT = 1 })
        eq(Better(hit, Item("INVTYPE_FINGER", { ITEM_MOD_STRENGTH_SHORT = 5 })), true, "1 % Treffer schlägt 5 Stärke")
        eq(S.Compare.ItemScore(Item("INVTYPE_FEET", { ITEM_MOD_AGILITY_SHORT = 10 }), S.weights) > 4, true, "Beweglichkeit zählt")
    end)

    test("Scales: Magier – Zauberschaden vor Intelligenz, Zauberkrit eigener Wert", function()
        As("MAGE", 2)
        local sp = Item("INVTYPE_HAND", { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 9, ITEM_MOD_SPELL_HEALING_DONE_SHORT = 9 }, 4, 1)
        local int = Item("INVTYPE_HAND", { ITEM_MOD_INTELLECT_SHORT = 12 }, 4, 1)
        eq(Better(sp, int), true, "9 Zauberschaden schlagen 12 Intelligenz")
        local scrit = Item("INVTYPE_NECK", { ITEM_MOD_CRIT_SPELL_RATING_SHORT = 1 })
        eq(Better(scrit, Item("INVTYPE_NECK", { ITEM_MOD_INTELLECT_SHORT = 8 })), true, "1 % Zauberkrit schlägt 8 Intelligenz")
        local fire = Item("INVTYPE_NECK", { ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = 10 })
        eq(S.Compare.ItemScore(fire, S.weights) > 8, true, "Feuerschaden zählt für Feuer")
        eq(S.Compare.ItemScore(Item("INVTYPE_NECK", { ITEM_MOD_HIT_RATING_SHORT = 2 }), S.weights), 0, "Nahkampf-Treffer zählt nicht")
    end)

    test("Scales: Heiler – reine Heilung zählt, Intelligenz und Willenskraft auch", function()
        As("PRIEST", 2)
        local heal = Item("INVTYPE_WAIST", { ITEM_MOD_SPELL_HEALING_DONE_SHORT = 22 }, 4, 1)
        local int = Item("INVTYPE_WAIST", { ITEM_MOD_INTELLECT_SHORT = 8 }, 4, 1)
        eq(Better(heal, int), true, "22 Heilung schlagen 8 Intelligenz")
        local dmg = Item("INVTYPE_WAIST", { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 20 }, 4, 1)
        eq(S.Compare.ItemScore(dmg, S.weights), 0, "reiner Schaden hilft dem Heiler nicht")
    end)

    test("Scales: Vergelter und Jäger haben eigene Werte je Talentbaum", function()
        As("PALADIN", 3)
        eq((S.weights.STR or 0) >= 1 and (S.weights.INT or 0) > 0, true, "Vergelter: Stärke und etwas Intelligenz")
        As("PALADIN", 1)
        eq((S.weights.HEAL or 0) > 0 and (S.weights.STR or 0) == 0, true, "Heilig: Heilung, keine Stärke")
        As("HUNTER", 2)
        local bow = Item("INVTYPE_RANGED", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 30 }, 2, 2)
        local agi = Item("INVTYPE_RANGED", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 25, ITEM_MOD_AGILITY_SHORT = 20 }, 2, 2)
        eq(Better(agi, bow), true, "20 Beweglichkeit schlagen 5 Fernkampf-DPS")
    end)

    test("Scales: Schmuckstücke bekommen wie bei Pawn kein Urteil, Stufe allein macht nichts besser", function()
        As("WARRIOR", 2)
        local cheap = Item("INVTYPE_TRINKET", {}, 4, 0)
        local worn13 = Item("INVTYPE_TRINKET", { ITEM_MOD_STRENGTH_SHORT = 10 }, 4, 0)
        worn[13] = idOf(worn13)
        local verdict, r = S.Compare.Verdict(cheap)
        eq(verdict, nil, "kein Pfeil für Schmuck")
        eq(r and r.trinket, true, "Tooltip weiß, dass Schmuck nicht bewertet wird")
        eq(S.Compare.ItemScore(cheap, S.weights), 0, "ohne Werte keine geschätzten Punkte")
        worn[13] = nil
    end)

    test("Scales: Urteil gegen das angelegte Teil – schwächere Waffe ist kein Upgrade", function()
        As("WARRIOR", 2)
        local _, old = Item("INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 46 }, 2, 8)
        worn[16] = old
        local weaker = Item("INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40, ITEM_MOD_STRENGTH_SHORT = 20 }, 2, 8)
        eq((S.Compare.Verdict(weaker)), "down", "weniger DPS trotz Stärke: schwächer")
        local stronger = Item("INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 50, ITEM_MOD_STRENGTH_SHORT = 10 }, 2, 8)
        eq((S.Compare.Verdict(stronger)), "up")
        worn[16] = nil
    end)

    test("Scales: gesetzte Talentpunkte mehrerer Bäume werden gemischt bewertet", function()
        local oldTrees = ns.TalentTrees
        local function Trees(a, b, c) ns.TalentTrees = function() return { { points = a }, { points = b }, { points = c } }, "traits" end end
        local ok, err = pcall(function()
            me.class = "PALADIN"; S.Specs.Invalidate()
            local heal, prot, ret = S.Weights.Get("PALADIN", 1), S.Weights.Get("PALADIN", 2), S.Weights.Get("PALADIN", 3)
            -- reiner Baum: keine Mischung
            Trees(0, 0, 41); eq(S.Specs.Blend("PALADIN"), nil, "ein Baum: normal")
            -- 31/20: beide zählen nach ihren Punkten, Rolle und Hauptwert vom größeren Baum
            Trees(0, 20, 31)
            local w, key = S.Specs.Blend("PALADIN")
            eq(w ~= nil, true); eq(key, "STR_DPS"); eq(w.role, "DAMAGER"); eq(w.primary, "STR")
            local share = 31 / 51
            eq(math.abs(w.STR - (ret.STR * share + prot.STR * (1 - share))) < 1e-9, true, "Stärke nach Punkten gemischt")
            eq((w.DEF or 0) > 0 and (w.DEF or 0) < prot.DEF, true, "Tank-Werte nur anteilig")
            eq((w.HEAL or 0), 0, "Heilbaum ohne Punkte zählt nicht")
            -- ein paar Punkte in einem Hilfsbaum (unter 20 %) werden ignoriert
            Trees(5, 0, 41); eq(S.Specs.Blend("PALADIN"), nil, "5 von 46 Punkten zählen nicht")
            -- zu wenig Punkte insgesamt
            Trees(3, 3, 3); eq(S.Specs.Blend("PALADIN"), nil, "unter 10 Punkten")
            -- Schalter und von Hand gewählte Spezialisierung
            Trees(0, 20, 31)
            ScalesDB.talentBlend = false; eq(S.Specs.Blend("PALADIN"), nil, "Schalter aus")
            ScalesDB.talentBlend = nil
            ScalesCharDB.specOverride = 1; eq(S.Specs.Blend("PALADIN"), nil, "von Hand gewählt")
            ScalesCharDB.specOverride = nil
            eq(heal ~= nil, true)
            -- Wirkung auf die Wertung: ein Tank-Item ist mit gemischten Punkten mehr wert als mit reinem Vergelter
            local tankItem = Item("INVTYPE_CHEST", { ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 10, ITEM_MOD_DODGE_RATING_SHORT = 10 }, 4, 4)
            local pure = S.Compare.ItemScore(tankItem, ret)
            local mixed = S.Compare.ItemScore(tankItem, w)
            eq(mixed >= pure, true, "Mischung nie schlechter für Tank-Werte als reiner Vergelter")
        end)
        ns.TalentTrees = oldTrees
        eq(ok, true, tostring(err))
    end)

    -- aufräumen
    C_Item = oldItem
    ns.Scales = oldScales
    for k, v in pairs(saved) do rawset(_G, k, v[1]) end
end
