-- Tests: Charakter-Zentrale (UI/GuildPrideCharCenter.lua), Talentpunkte je Charakter, Regeln Terminkonflikt und
-- Loot-Hinweise (Core/GuildPrideIntelMore.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    W.Load("GuildPrideCharCenter.lua")
    local I = ns.Intel
    local DAY = 86400

    local function only(id, fn)
        local db = I.DB()
        local oldOff = db.rulesOff
        db.rulesOff = {}
        for _, r in ipairs(I.ruleList) do if r.id ~= id then db.rulesOff[r.id] = true end end
        I.ResetCache()
        local ok, err = pcall(fn)
        db.rulesOff = oldOff or {}
        I.ResetCache()
        if not ok then error(err, 0) end
    end
    local function recs(id, full)
        local out = {}
        for _, r in ipairs(I.Evaluate(GetServerTime(), true, { full = full }).all) do if r.rule.id == id then out[#out + 1] = r end end
        return out
    end

    test("Charakter-Zentrale: Talentpunkte gemerkt, Questbuch-Stand, sortierbar, eingeloggter oben", function()
        local oldTrees, oldInfo, oldSum, oldSort = ns.TalentTrees, GuildPrideDB.twinkInfo, GuildPrideDB.questBookSum, GuildPrideDB.charCenterSort
        local ok, err = pcall(function()
            ns.TalentTrees = function() return { { points = 31 }, { points = 20 }, { points = 0 } }, "traits" end
            GuildPrideDB.twinkInfo = {
                ["Alt-Realm"] = { class = "MAGE", level = 40, money = 500000, rest = 150, t = GetServerTime() - DAY, tal = { 10, 20, 5, "kaputt" } },
                ["Reich-Realm"] = { class = "ROGUE", level = 20, money = 9000000, t = GetServerTime() - 30 * DAY },
            }
            ns.Twinks.Save()
            local me = GuildPrideDB.twinkInfo[ns.Me()]
            eq(table.concat(me.tal, "/"), "31/20/0")
            ns.TalentTrees = function() return nil end
            ns.Twinks.Save()
            eq(table.concat(GuildPrideDB.twinkInfo[ns.Me()].tal, "/"), "31/20/0", "nicht lesbar: alter Stand bleibt")
            GuildPrideDB.questBookSum = { ["Alt-Realm"] = { level = 40, zones = { A = { 5, 10 }, B = { 1, 4 } } } }
            local by = {}
            for _, c in ipairs(I.Characters()) do by[c.name] = c end
            eq(table.concat(by["Alt-Realm"].tal, "/"), "10/20/5/0", "Unsinn wird zu 0")
            eq(by["Alt-Realm"].quests.done, 6); eq(by["Alt-Realm"].quests.total, 14)
            eq(by["Reich-Realm"].quests, nil)
            I.SetCenterSort("money")
            local list = I.CenterList()
            eq(list[1].me, true, "eingeloggter immer oben")
            eq(list[2].name, "Reich-Realm", "dann nach Gold")
            I.SetCenterSort("gibtsnicht")
            eq(GuildPrideDB.charCenterSort, "money", "unbekannte Spalte wird nicht übernommen")
            local cells = I.CenterCells(by["Alt-Realm"])
            eq(cells.tal, "10/20/5/0"); eq(cells.quests, "6/14"); eq(cells.rest, "150 %")
            eq(I.CenterCells(by["Reich-Realm"]).tal, "–")
            local tip = I.CenterTip(by["Reich-Realm"])
            eq(tip[#tip]:find("14 Tage", 1, true) ~= nil, true, "veraltete Daten im Tooltip")
            I.OpenCenter(true); I.RefreshCenter(); I.OpenCenter(false)
        end)
        ns.TalentTrees, GuildPrideDB.twinkInfo, GuildPrideDB.questBookSum, GuildPrideDB.charCenterSort = oldTrees, oldInfo, oldSum, oldSort
        if not ok then error(err, 0) end
    end)

    test("Intelligence-Regeln: Terminkonflikt nur bei eigenen Zusagen, die eng beieinander liegen", function()
        local oldUp = ns.Today.Upcoming
        local ok, err = pcall(function()
            local now, me = GetServerTime(), ns.Me()
            local yes, no = { [me] = { s = "yes" } }, { [me] = { s = "no" } }
            ns.Today.Upcoming = function()
                return { { id = "a", title = "Raid A", t = now + 3600, signups = yes },
                         { id = "b", title = "Raid B", t = now + 2 * 3600, signups = yes },
                         { id = "c", title = "Abgesagt", t = now + 2.5 * 3600, signups = no },
                         { id = "d", title = "Später", t = now + 10 * 3600, signups = yes } }
            end
            only("events.conflict", function()
                local l = recs("events.conflict")
                eq(#l, 1)
                eq(l[1].title:find("Raid A", 1, true) ~= nil, true); eq(l[1].title:find("Raid B", 1, true) ~= nil, true)
                eq(l[1].bucket, "must", "innerhalb von 24 Std.")
            end)
            ns.Today.Upcoming = function() return {} end
            only("events.conflict", function() eq(#recs("events.conflict"), 0) end)
        end)
        ns.Today.Upcoming = oldUp
        if not ok then error(err, 0) end
    end)

    test("Intelligence-Regeln: Loot-Hinweis nur für Offiziere, nur ein zusammengefasster Eintrag", function()
        local oldLS = ns.LootStats
        local ok, err = pcall(function()
            local see = false
            ns.LootStats = { Wanted = function() return true end, CanSee = function() return see end, Open = function() end,
                Analyze = function() return { flags = { { kind = "none", name = "Anna", raids = 6 }, { kind = "high", name = "Bert", n = 5, raids = 2 },
                                                         { kind = "none", name = "Carl", raids = 4 } } } end }
            local isOff = ns.IsOfficer
            ns.IsOfficer = function() return true end
            only("raid.lootflags", function()
                eq(#recs("raid.lootflags", true), 0, "ohne Rechte nichts")
                see = true
                I.ResetCache()
                local l = recs("raid.lootflags", true)
                eq(#l, 1); eq(l[1].title:find("2", 1, true) ~= nil, true)
                eq(l[1].desc:find("Anna", 1, true) ~= nil, true); eq(l[1].desc:find("Bert", 1, true), nil, "nur „nichts bekommen“")
            end)
            ns.IsOfficer = isOff
        end)
        ns.LootStats = oldLS
        if not ok then error(err, 0) end
    end)
end
