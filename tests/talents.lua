-- Tests: Talentpunkte je Baum (Core/GuildPrideTalents.lua) – aus tests/run.lua
-- Nachgestellt ist WoW Forever: kein GetTalentTabInfo, dafür C_Traits mit einer Gruppe je Baum.
return function(test, eq, W, ns)
    W.Load("GuildPrideTalents.lua")

    local NAMES = { "C_Traits", "C_ClassTalents", "C_SpecializationInfo", "GetNumTalentTabs", "GetTalentTabInfo", "GetSpecialization",
                    "GetSpecializationRole", "GetPrimaryTalentTree", "UnitClass", "issecretvalue",
                    "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WOW_PROJECT_CAMELOT" }
    -- env.points je Gruppe (Schlüssel = groupID), env.groups = Liste aus dem Spiel
    local function forever(name, fn)
        test(name, function()
            local old = {}
            for _, k in ipairs(NAMES) do old[k] = rawget(_G, k) end
            for _, k in ipairs(NAMES) do rawset(_G, k, nil) end
            local env = { config = 77, points = { [11] = 0, [12] = 0, [13] = 0 },
                          groups = { { groupID = 11, orderIndex = 1, displayName = "Baum A" }, { groupID = 12, orderIndex = 2, displayName = "Baum B" },
                                     { groupID = 13, orderIndex = 3, displayName = "Baum C" } } }
            rawset(_G, "GetSpecialization", false); rawset(_G, "GetSpecializationRole", false); rawset(_G, "GetPrimaryTalentTree", false)
            rawset(_G, "GetNumTalentTabs", false); rawset(_G, "GetTalentTabInfo", false)
            rawset(_G, "C_SpecializationInfo", {})
            rawset(_G, "WOW_PROJECT_MAINLINE", 1); rawset(_G, "WOW_PROJECT_CAMELOT", 99); rawset(_G, "WOW_PROJECT_ID", 99)
            rawset(_G, "UnitClass", function() return "x", env.class or "PRIEST" end)
            rawset(_G, "C_ClassTalents", { GetActiveConfigID = function() return env.config end })
            rawset(_G, "C_Traits", {
                GetConfigInfo = function(c) return c == 77 and { treeIDs = { 5 } } or nil end,
                GetGroupDisplayInfoByTreeID = function(t) return t == 5 and env.groups or nil end,
                GetGroupCurrencyInfo = function(_, ids)
                    local out = {}
                    for i, id in ipairs(ids) do out[i] = { traitNodeGroupID = id, currencyInfos = { { spent = env.points[id] } } } end
                    return out
                end })
            local ok, err = pcall(fn, env)
            for _, k in ipairs(NAMES) do rawset(_G, k, old[k]) end
            if not ok then error(err, 0) end
        end)
    end

    forever("Talente in Forever: Punkte je Baum aus C_Traits", function(env)
        env.points = { [11] = 5, [12] = 0, [13] = 31 }
        local t, src = ns.TalentTrees()
        eq(src, "traits"); eq(#t, 3); eq(t[1].points, 5); eq(t[3].points, 31); eq(t[3].name, "Baum C")
        local best, total = ns.TalentTree()
        eq(best, 3); eq(total, 36)
    end)

    forever("Talente in Forever: Reihenfolge nach orderIndex, nicht nach Liste", function(env)
        env.groups = { env.groups[3], env.groups[1], env.groups[2] }
        env.points = { [11] = 20, [12] = 1, [13] = 2 }
        eq((ns.TalentTree()), 1)
        eq(ns.TalentTrees()[1].name, "Baum A")
    end)

    forever("Talente in Forever: keine Punkte, keine Daten, Fehler und geschützte Werte", function(env)
        eq((ns.TalentTree()), nil, "keine Punkte")
        env.config = nil
        eq(ns.TalentTrees(), nil, "kein Talentsatz")
        env.config = 77
        C_Traits.GetGroupCurrencyInfo = function() error("gesperrt") end
        eq(ns.TalentTrees(), nil, "Fehler wird abgefangen")
        C_Traits.GetGroupCurrencyInfo = function() return { { traitNodeGroupID = 11, currencyInfos = { { spent = 9 } } } } end
        eq(ns.TalentTrees(), nil, "unvollständig: lieber gar nichts")
    end)

    forever("Talente in Forever: Rollenabgleich erkennt die Rolle", function(env)
        env.points = { [11] = 0, [12] = 0, [13] = 12 }
        eq(ns.RoleCheck.TalentRoles("PRIEST"), "D", "Schatten")
        env.points = { [11] = 0, [12] = 12, [13] = 3 }
        eq(ns.RoleCheck.TalentRoles("PRIEST"), "H", "Heilig")
        env.points = { [11] = 4, [12] = 0, [13] = 0 }
        eq(ns.RoleCheck.TalentRoles("PRIEST"), nil, "unter 10 Punkten unsicher")
    end)

    forever("Talente in Forever: Scales nimmt den richtigen Baum statt immer den ersten", function(env)
        local oldScales = ns.Scales
        ns.Scales = nil
        W.Load("GuildPrideScalesCompat.lua")
        local C = ns.Scales.C
        env.points = { [11] = 2, [12] = 0, [13] = 20 }
        local third = C.GetSpecIndex()
        -- ein Client, der immer Spezialisierung 1 meldet, darf das nicht überstimmen
        rawset(_G, "GetSpecialization", function() return 1 end)
        local still = C.GetSpecIndex()
        rawset(_G, "GetSpecialization", false)
        env.points = { [11] = 0, [12] = 0, [13] = 0 }
        local none = C.GetSpecIndex()
        ns.Scales = oldScales
        eq(third, 3); eq(still, 3); eq(none, 1, "ohne Punkte wie bisher")
    end)

    test("Talente: ältere Clients weiter über GetTalentTabInfo", function()
        local oldT, oldN, oldI = rawget(_G, "C_Traits"), rawget(_G, "GetNumTalentTabs"), rawget(_G, "GetTalentTabInfo")
        rawset(_G, "C_Traits", false)
        rawset(_G, "GetNumTalentTabs", function() return 3 end)
        rawset(_G, "GetTalentTabInfo", function(i) return "Baum" .. i, "Symbol", i == 2 and 15 or 1 end)
        local ok, best, total = pcall(ns.TalentTree)
        rawset(_G, "C_Traits", oldT); rawset(_G, "GetNumTalentTabs", oldN); rawset(_G, "GetTalentTabInfo", oldI)
        eq(ok, true); eq(best, 2); eq(total, 17)
    end)
end
