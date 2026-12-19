-- Tests: Funkeln über Kräutern und Erzen – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.NodeGlow then W.Load("GuildPrideNodeGlow.lua") end
    local N = ns.NodeGlow
    local function Guid(id) return "GameObject-0-5252-0-14-" .. id .. "-00001A2B3C" end

    test("Funkeln: Vorkommen deiner Berufe, zu hohe rot", function()
        eq(N.ObjectID(Guid(1731)), 1731)
        eq(N.ObjectID("Creature-0-5252-0-14-1731-00001A2B3C"), nil, "Gegner")
        eq(N.ObjectID(nil), nil)
        local skills = { [186] = 70 }
        local function Skill(line) return skills[line] end
        eq(N.ColorFor(1731, Skill) ~= nil, true, "Kupfer")
        eq(N.ColorFor(1732, Skill) ~= nil, true, "Zinn ab 65")
        local red = N.ColorFor(1735, Skill)
        eq(red ~= nil and red[1] == 1 and red[2] < 0.3, true, "Eisen: Fertigkeit zu niedrig, rot")
        eq(N.ColorFor(1618, Skill), nil, "Kräuterkunde fehlt")
        eq(N.ColorFor(32, Skill), nil, "Truhe")
        for id, node in pairs(N.NODES) do eq(node[1] == 182 or node[1] == 186, true, "Beruf zu " .. id) end
        eq(N.Twinkle(0), 0); eq(N.Twinkle(1), 0); eq(N.Twinkle(0.5), 1); eq(N.Twinkle(-1), 0)
    end)

    test("Funkeln: Spieleinstellungen kommen zurück, Fremdes bleibt", function()
        local oldCV, oldFight, oldHeld = C_CVar, InCombatLockdown, ns.CraftFish.SoftHeld
        local old, oldSaved = GuildPrideDB.nodeGlow, GuildPrideDB.nodeGlowSaved
        local cv, fight, held = { SoftTargetInteract = "1", SoftTargetInteractRange = "10", SoftTargetInteractArc = "2",
            nameplateGameObjectMaxDistance = "250" }, false, false
        C_CVar = { GetCVar = function(k) return cv[k] end, SetCVar = function(k, v) cv[k] = v; return true end }
        InCombatLockdown = function() return fight end
        ns.CraftFish.SoftHeld = function() return held end
        GuildPrideDB.nodeGlowSaved = nil

        GuildPrideDB.nodeGlow = false; N.Settle()
        eq(cv.SoftTargetInteract, "1", "aus: nichts angefasst")
        GuildPrideDB.nodeGlow = true; fight = true; N.Settle(); eq(cv.SoftTargetInteract, "1", "Kampf")
        fight = false; held = true; N.Settle(); eq(cv.SoftTargetInteract, "1", "Angel hält die Werte")
        held = false; N.Settle(); N.Settle()
        eq(cv.SoftTargetInteract, "3"); eq(cv.SoftTargetInteractRange, "200")
        eq(cv.nameplateGameObjectMaxDistance, "250", "größerer eigener Wert bleibt")
        cv.SoftTargetInteractRange = "45"
        GuildPrideDB.nodeGlow = false; N.Settle()
        eq(cv.SoftTargetInteract, "1", "zurück"); eq(cv.SoftTargetInteractRange, "45", "inzwischen geändert")
        eq(GuildPrideDB.nodeGlowSaved, nil)

        -- das Spiel nimmt höchstens 60 an: lehnt mehr ab oder kappt es
        for _, clamp in ipairs({ false, true }) do
            cv.SoftTargetInteractRange = "10"
            C_CVar.SetCVar = function(k, v)
                if tonumber(v) > 60 then
                    if not clamp then return false end
                    v = "60"
                end
                cv[k] = v
                return true
            end
            GuildPrideDB.nodeGlow = true; N.Settle(); N.Settle()
            eq(cv.SoftTargetInteractRange, "60", "größter erlaubter Wert")
            GuildPrideDB.nodeGlow = false; N.Settle()
            eq(cv.SoftTargetInteractRange, "10", "zurück")
        end

        C_CVar, InCombatLockdown, ns.CraftFish.SoftHeld = oldCV, oldFight, oldHeld
        GuildPrideDB.nodeGlow, GuildPrideDB.nodeGlowSaved = old, oldSaved
    end)

    test("Funkeln: erscheint an der Plakette und verschwindet mit ihr", function()
        local oldGuid, oldPlate, oldSkill, old = UnitGUID, C_NamePlate, ns.Craft.Skill, GuildPrideDB.nodeGlow
        local guid, plate = Guid(1618), {}
        UnitGUID = function(u) return u == "softinteract" and guid or nil end
        C_NamePlate = { GetNamePlateForUnit = function() return plate end }
        ns.Craft.Skill = function(line) return line == 182 and 20 or nil end
        GuildPrideDB.nodeGlow = true
        local oldQuest = N.IsQuest
        N.IsQuest = function() return false end
        eq(N.Update(), true)
        guid = Guid(1731); eq(N.Update(), false, "Erz ohne Bergbau")
        guid = Guid(1618); plate = nil; eq(N.Update(), false, "keine Plakette")
        plate = {}; GuildPrideDB.nodeGlow = false; eq(N.Update(), false, "Schalter aus")
        N.IsQuest = oldQuest
        UnitGUID, C_NamePlate, ns.Craft.Skill, GuildPrideDB.nodeGlow = oldGuid, oldPlate, oldSkill, old
    end)

    test("Funkeln: Objekte offener Quests blau, auch ohne Beruf", function()
        local oldGuid, oldPlate, oldSkill, oldLog, oldTip, oldEnum = UnitGUID, C_NamePlate, ns.Craft.Skill, C_QuestLog, C_TooltipInfo, Enum
        local guid, related, lines = Guid(2055555), true, {}
        UnitGUID = function() return guid end
        C_NamePlate = { GetNamePlateForUnit = function() return {} end }
        ns.Craft.Skill = function(line) return line == 182 and 20 or nil end
        C_QuestLog = { UnitIsRelatedToActiveQuest = function() return related end }
        C_TooltipInfo = { GetUnit = function() return { lines = lines } end }
        Enum = { TooltipDataLineType = { QuestObjective = 8 } }
        local function Blue() local c = N.Find(); return c ~= nil and c[3] == 1 end
        eq(Blue(), true, "Abfrage des Spiels")
        guid = Guid(1618); eq(Blue(), true, "Quest geht vor Kraut")
        guid = "Creature-0-5252-0-14-299-00001A2B3C"; eq(N.Find(), nil, "Gegner der Quest")
        guid = Guid(2055555); related = false; eq(N.Find(), nil, "keine Quest")
        lines = { { type = 0, leftText = "Kiste" }, { type = 8, leftText = "Kiste: 0/5" } }; eq(Blue(), true, "Questzeile im Tooltip")
        UnitGUID, C_NamePlate, ns.Craft.Skill, C_QuestLog, C_TooltipInfo, Enum = oldGuid, oldPlate, oldSkill, oldLog, oldTip, oldEnum
    end)
end
