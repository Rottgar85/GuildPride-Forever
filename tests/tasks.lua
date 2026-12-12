-- Tests: Aufgabenbrett (Guild/GuildPrideTasks.lua), Boss-Strategien (Raid/GuildPrideBossPlan.lua) und ihre
-- Intelligence-Regeln (Core/GuildPrideIntelMore.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.BossNotes then W.Load("GuildPrideBossNotes.lua") end
    W.Load("GuildPrideBossPlan.lua")
    W.Load("GuildPrideTasks.lua")
    local T, B, I = ns.Tasks, ns.BossNotes, ns.Intel
    local SEP = ns.SEP
    local DAY = 86400
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    local oldGuildInfo = C_GuildInfo
    local function fresh()
        C_GuildInfo = { GuildRoster = function() end, GuildControlGetRankFlags = function(rankOrder) return { [9] = rankOrder <= 2 } end }
        W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 }, { "Ohne", 3 } }
        W.Advance(61); W.Fire("GUILD_ROSTER_UPDATE")
        local g = ns.GuildTable("tasks"); for k in pairs(g) do g[k] = nil end
        local c = ns.GuildTable("taskClaims"); for k in pairs(c) do c[k] = nil end
    end
    local function kinds()
        local k = {}
        for _, m in ipairs(W.sent) do k[m.kind] = (k[m.kind] or 0) + 1 end
        return k
    end

    -----------------------------------------------------------------
    -- Aufgabenbrett
    -----------------------------------------------------------------
    test("Aufgabenbrett: nur Offiziere legen an; Frist, Plätze und Text werden geprüft", function()
        fresh()
        W.canMotd = false
        eq((T.Add("Kräuter sammeln")), false, "Mitglied darf nicht")
        W.canMotd = true
        W.sent = {}
        local ok, id = T.Add("Kräuter sammeln", "20 Friedensblumen für Tränke", 3, 2)
        eq(ok, true); eq(W.sent[1].kind, "TKO")
        eq((T.Add("", "x")), false, "ohne Titel")
        eq((T.Add("Zu lang", "", 400)), false, "Frist über ein Jahr")
        eq((T.Add("Zu viele", "", 1, 99)), false, "zu viele Plätze")
        eq((T.Add("|cffff0000Rot|r ohne Farbe")), true)
        W.canMotd = false
        local list = T.List()
        eq(#list, 2)
        eq(list[1].id, id, "mit Frist zuerst")
        eq(list[1].t.slots, 2); eq(list[1].t.due ~= nil, true); eq(list[1].free, 2)
        eq(list[2].t.title, "Rot ohne Farbe")
        eq(list[2].free, nil, "ohne Plätze: beliebig viele")
    end)

    test("Aufgabenbrett: übernehmen, Plätze voll, fertig melden, zurückziehen – jeder nur für sich", function()
        local id = T.List()[1].id
        W.sent = {}
        eq(T.Claim(id, "take"), true); eq(W.sent[1].kind, "TKC")
        eq(T.List()[1].mine, "take")
        W.Receive("Anna", msg("TKC", id, W.server, "1"))
        eq(#T.List()[1].helpers, 2); eq(T.List()[1].free, 0)
        -- niemand übernimmt für andere, auch nicht weitergeleitet
        W.Receive("Carl", msg("FWD", "Bert", "z1", msg("TKC", id, W.server, "1"))); eq(#T.List()[1].helpers, 2)
        W.Receive("Anna", msg("TKC", id, W.server - 100, "0")); eq(#T.List()[1].helpers, 2, "ältere Meldung zählt nicht")
        W.Receive("Anna", msg("TKC", "gibtsnicht", W.server, "1"))
        W.Receive("Anna", msg("TKC", id, W.server + 1, "7")); eq(#T.List()[1].helpers, 2, "unbekannter Zustand")
        -- Plätze voll: ein Dritter kann nicht mehr (hier: ich ziehe zurück und versuche erneut, nachdem Bert kam)
        W.Advance(5)
        eq(T.Claim(id, "drop"), true); eq(T.List()[1].mine, nil)
        W.Receive("Bert", msg("TKC", id, W.server, "1"))
        W.Advance(5)
        local ok, err = T.Claim(id, "take")
        eq(ok, false); eq(type(err), "string")
        W.Advance(5)
        W.Receive("Anna", msg("TKC", id, W.server, "2"))
        eq(T.List()[1].reported, 1)
        eq(T.Claim(id, "quatsch"), false)
    end)

    test("Aufgabenbrett: Offizier hakt ab und löscht; fremde Aufgaben nur von Offizieren", function()
        local id = T.List()[1].id
        eq(T.SetState(id, "done"), false, "Mitglied darf nicht abhaken")
        W.canMotd = true
        eq(T.SetState(id, "done"), true)
        eq(T.List()[#T.List()].t.state, "done", "erledigte stehen hinten")
        eq(T.Claim(id, "take"), false, "erledigt: nicht mehr übernehmen")
        eq(T.SetState(id, "deleted"), true)
        eq(#T.List(), 1); eq(ns.GuildTable("taskClaims")[id], nil, "Zusagen gelöschter Aufgaben weg")
        eq(T.SetState(id, "open"), false, "gelöscht bleibt gelöscht")
        W.canMotd = false
        local n = #T.List()
        W.Receive("Anna", msg("TKO", "Anna-1-1", W.server, "Anna", "0", "0", "0", "Unfug", "")); eq(#T.List(), n, "Anna ist kein Offizier")
        local fake = msg("TKO", "Anna-2-1", W.server, "Anna", "0", "0", "0", "Unfug", "")
        W.Receive("Anna", fake); W.Receive("Bert", fake); eq(#T.List(), n, "auch nicht zu zweit")
        W.Receive("Offi", msg("TKO", "Bert-1-1", W.server, "Bert", "0", "0", "0", "Falscher Autor", "")); eq(#T.List(), n, "Autor passt nicht zur ID")
        W.Receive("Offi", msg("TKO", "Offi-1-1", W.server, "Offi", "0", "0", "3", "Bank sortieren", "Fach 2")); eq(#T.List(), n + 1)
        W.Receive("Offi", msg("TKO", "Offi-2-1", W.server, "Offi", "9", "0", "0", "Zustand kaputt", "")); eq(#T.List(), n + 1)
        W.Receive("Offi", msg("TKO", "Offi-3-1", W.server, "Offi", "0", "0", "0", "", "ohne Titel")); eq(#T.List(), n + 1)
    end)

    test("Aufgabenbrett: Abgleich schickt Aufgaben und eigene Zusagen; gleicher Stand bleibt still", function()
        local id
        for _, x in ipairs(T.List()) do if x.t.title == "Bank sortieren" then id = x.id end end
        eq(T.Claim(id, "take"), true)
        W.sent = {}
        W.Receive("Bert", msg("TKQ", ns.SyncHash(ns.GuildTable("tasks"))))
        eq(kinds().TKO, nil, "gleicher Stand: keine Aufgaben")
        W.sent = {}
        W.Receive("Bert", msg("TKQ", "anders"))
        local k = kinds()
        eq((k.TKO or 0) > 0, true); eq(k.TKC, 1)
    end)

    test("Aufgabenbrett: Fenster, Übersicht und Schalter", function()
        local now = GetServerTime()
        local row
        for _, r in ipairs(ns.Widgets.Rows(now)) do if r.key == "tasks" then row = r end end
        eq(row ~= nil, true); eq(row.text:find("offen", 1, true) ~= nil, true)
        T.Open(true); T.Refresh(); T.Open(false)
        GuildPrideDB.guildTasks = false
        row = nil
        for _, r in ipairs(ns.Widgets.Rows(now)) do if r.key == "tasks" then row = r end end
        eq(row, nil, "aus: keine Zeile")
        GuildPrideDB.guildTasks = nil
    end)

    -----------------------------------------------------------------
    -- Boss-Strategien
    -----------------------------------------------------------------
    test("Boss-Strategien: Phasen, Rollen, Warnung und Checkliste aus dem Text", function()
        local p = B.Parse("Phase 2: Feuer ausweichen // P1: Tank dreht // Tank: an die Wand // Heiler: verteilen // DD: Adds zuerst"
            .. " // Healer: auch Englisch // Achtung: Atem! // [ ] Feuerresistenz // - [x] Tränke // Sonstiges")
        eq(#p.phases, 2); eq(p.phases[1].n, 1); eq(p.phases[2].text, "Feuer ausweichen")
        eq(#p.roles.TANK, 1); eq(#p.roles.HEALER, 2); eq(p.roles.DAMAGER[1], "Adds zuerst")
        eq(p.warn[1], "Atem!")
        eq(#p.checks, 2); eq(p.checks[2], "Tränke")
        eq(p.other[1], "Sonstiges")
        local plain = B.Parse("Einfach nur Text ohne Gliederung")
        eq(#plain.phases + #plain.checks, 0); eq(plain.other[1], "Einfach nur Text ohne Gliederung")
        eq(B.Format({ id = "x", ver = 1, text = "Einfach nur Text" }), "Einfach nur Text", "alte Notizen bleiben wie sie sind")
        GuildPrideDB.role = "HEALER"
        local f = B.Format({ id = "x", ver = 1, text = "Tank: A // Heiler: B" })
        eq(f:find("» ", 1, true) ~= nil, true, "eigene Rolle hervorgehoben")
        GuildPrideDB.role = nil
        -- der englische Vorlagetext wird genauso erkannt
        local en = B.Parse("Phase 1: a // Tank: b // Healer: c // Damage: d // Warning: e // [ ] Potions")
        eq(#en.phases, 1); eq(#en.roles.HEALER, 1); eq(#en.roles.DAMAGER, 1); eq(#en.warn, 1); eq(#en.checks, 1)
    end)

    test("Boss-Strategien: Checkliste je Instanz, Haken lokal, neue Fassung beginnt von vorn", function()
        W.canMotd = true
        eq(B.Save(nil, "r:ony", "Onyxia Plan", "Phase 1: Tank dreht\n[ ] Feuerresistenz\n[ ] Tränke"), true)
        W.canMotd = false
        local e
        for _, x in ipairs(B.For("r:ony")) do if x.boss == "Onyxia Plan" then e = x end end
        local n0 = B.ChecklistOpen("r:ony")
        eq(n0 >= 2, true)
        W.sent = {}
        eq(B.ToggleCheck(e, 1), true)
        eq(#W.sent, 0, "Haken werden nicht gesendet")
        eq(B.ChecklistOpen("r:ony"), n0 - 1)
        B.OpenChecklist("r:ony"); B.RefreshChecklist()
        -- Offizier ändert die Notiz: Haken dieser Notiz gelten nicht mehr
        W.canMotd = true; W.Advance(5)
        eq(B.Save(e.id, "r:ony", "Onyxia Plan", "[ ] Feuerresistenz\n[ ] Tränke\n[ ] Buff-Food"), true)
        W.canMotd = false
        eq(B.ChecklistOpen("r:ony"), n0 + 1)
        GuildPrideDB.bossChecks["weg-1-1"] = { ver = 1, true }
        B.PruneChecks()
        eq(GuildPrideDB.bossChecks["weg-1-1"], nil, "Haken unbekannter Notizen aufgeräumt")
    end)

    -----------------------------------------------------------------
    -- Intelligence-Regeln
    -----------------------------------------------------------------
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

    test("Intelligence-Regeln: Aufgabenbrett – meine Aufgaben, Helfer gesucht, fertig gemeldet (Offiziere)", function()
        fresh()
        W.canMotd = true
        local _, a = T.Add("Mine", "", 1, 0)
        local _, b = T.Add("Sucht Helfer", "Text", 0, 0)
        local _, c = T.Add("Gemeldet", "", 0, 0)
        W.canMotd = false
        T.Claim(a, "take")
        W.Receive("Anna", msg("TKC", c, W.server, "1")); W.Advance(1); W.Receive("Anna", msg("TKC", c, W.server, "2"))
        only("guild.task.mine", function()
            local l = recs("guild.task.mine")
            eq(#l, 1); eq(l[1].title:find("Mine", 1, true) ~= nil, true); eq(l[1].due ~= nil, true)
        end)
        only("guild.task.help", function()
            local l = recs("guild.task.help")
            eq(#l, 1); eq(l[1].title:find("Sucht Helfer", 1, true) ~= nil, true)
        end)
        only("guild.task.review", function()
            eq(#recs("guild.task.review"), 0, "Mitglied sieht es nicht")
            W.canMotd = true
            local isOff = ns.IsOfficer
            ns.IsOfficer = function() return true end
            local l = recs("guild.task.review")
            ns.IsOfficer = isOff
            W.canMotd = false
            eq(#l, 1); eq(l[1].title:find("Gemeldet", 1, true) ~= nil, true)
        end)
        fresh()
    end)

    test("Intelligence-Regeln: Checkliste vor dem Raid mit Zusage", function()
        local oldUp = ns.Today.Upcoming
        local ok, err = pcall(function()
            local now = GetServerTime()
            ns.Today.Upcoming = function()
                return { { id = "e1", kind = "raid", inst = "ony", title = "Onyxia", t = now + 3600, signups = { [ns.Me()] = { s = "yes", r = "TANK" } } } }
            end
            only("raid.checklist", function()
                local l = recs("raid.checklist")
                eq(#l, 1); eq(l[1].title:find("Onyxia", 1, true) ~= nil, true)
                ns.Today.Upcoming = function()
                    return { { id = "e1", kind = "raid", inst = "ony", title = "Onyxia", t = now + 3600, signups = { [ns.Me()] = { s = "no" } } } }
                end
                I.ResetCache()
                eq(#recs("raid.checklist"), 0, "ohne Zusage nichts")
            end)
        end)
        ns.Today.Upcoming = oldUp
        C_GuildInfo = oldGuildInfo
        if not ok then error(err, 0) end
    end)
end
