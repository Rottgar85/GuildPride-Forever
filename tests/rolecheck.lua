-- Tests: Gruppen-Rollenabgleich (GroupFinder/GuildPrideRoleCheck.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.Needs then W.Load("GuildPrideNeeds.lua") end
    if not ns.TalentTree then W.Load("GuildPrideTalents.lua") end
    W.Load("GuildPrideRoleCheck.lua")
    local RC, L = ns.RoleCheck, ns.L
    local SEP = "\031"
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    local function last(kind)
        for i = #W.sent, 1, -1 do if W.sent[i].kind == kind then return W.sent[i] end end
        return nil
    end

    -- Spielfunktionen für die Dauer eines Tests ersetzen; party = { { name, class } }, tabs = Talentpunkte je Baum
    local NAMES = { "UnitClass", "UnitFullName", "UnitName", "IsInRaid", "IsInGroup", "UnitExists", "UnitIsGroupLeader",
                    "GetNumTalentTabs", "GetTalentTabInfo", "C_PartyInfo", "InviteUnit", "UnitInParty", "UnitInRaid" }
    local function roletest(name, fn)
        test(name, function()
            -- die Gildenliste vom Anfang (frühere Tests tauschen sie aus)
            local oldRoster = W.roster
            W.roster = { { "Tester", 3 }, { "Gm", 0 }, { "Offi", 1 }, { "Anna", 3 }, { "Bert", 3 }, { "Carl", 3 }, { "Ohne", 3 } }
            W.Advance(2); W.Fire("GUILD_ROSTER_UPDATE")
            local old = {}
            for i, k in ipairs(NAMES) do old[i] = _G[k] end
            local oldMine, oldRole, oldPrint = GuildPrideDB.myRoles, GuildPrideDB.role, ns.Print
            local env = { class = "PALADIN", party = {}, tabs = { 0, 0, 0 }, modern = false, leader = false }
            local function Unit(u)
                if u == "player" then return W.me, env.class end
                local i = tonumber((u or ""):match("^party(%d)$") or "")
                local p = i and env.party[i]
                if p then return p[1], p[2] end
                return nil
            end
            UnitClass = function(u) local _, c = Unit(u); return c and "x" or nil, c end
            UnitFullName = function(u) return (Unit(u)), "" end
            UnitName = function(u) return (Unit(u)) end
            IsInRaid = function() return false end
            IsInGroup = function() return #env.party > 0 end
            UnitExists = function(u) return Unit(u) ~= nil end
            UnitIsGroupLeader = function() return env.leader end
            GetNumTalentTabs = function() return 3 end
            GetTalentTabInfo = function(i)
                if env.modern then return 100 + i, "Baum", "", 0, env.tabs[i] end
                return "Baum", "Symbol", env.tabs[i]
            end
            env.invited = {}
            C_PartyInfo = { InviteUnit = function(n) env.invited[#env.invited + 1] = n end }
            UnitInParty = function(n) for _, p in ipairs(env.party) do if p[1] == n then return true end end return false end
            UnitInRaid = function() return false end
            GuildPrideDB.myRoles, GuildPrideDB.role = nil, nil
            wipe(ns.GuildTable("roles"))
            RC.ResetSent()
            local ok, err = pcall(fn, env)
            for i, k in ipairs(NAMES) do _G[k] = old[i] end
            GuildPrideDB.myRoles, GuildPrideDB.role, ns.Print = oldMine, oldRole, oldPrint
            GuildPrideDB.roleCheck, GuildPrideDB.roleCheckAuto = true, true
            wipe(ns.GuildTable("roles"))
            RC.ResetSent()
            W.roster = oldRoster
            W.Advance(2); W.Fire("GUILD_ROSTER_UPDATE")
            if not ok then error(err, 0) end
        end)
    end

    roletest("Rollenabgleich: eigene Rolle selbst angegeben, aus Talenten (beide Formate) oder nur aus der Klasse", function(env)
        eq(RC.Wanted(), true, "ab Werk an")
        local i = RC.MyInfo()
        eq(i.roles, "THD", "keine Talente: alles, was die Klasse kann"); eq(i.sure, false); eq(i.src, "class")
        env.tabs = { 31, 5, 0 }
        i = RC.MyInfo()
        eq(i.roles, "H"); eq(i.sure, true); eq(i.src, "talent")
        env.modern, env.tabs = true, { 0, 0, 21 }
        eq(RC.MyInfo().roles, "D", "neueres Format: Vergeltung")
        env.tabs = { 3, 4, 0 }
        GuildPrideDB.role = "TANK"
        i = RC.MyInfo()
        eq(i.roles, "T", "unter 10 Punkten: Rolle aus den Events"); eq(i.src, "self")
        GuildPrideDB.role = "HEALER"
        env.class = "WARRIOR"
        eq(RC.MyInfo().roles, "TD", "Event-Rolle passt nicht zur Klasse")
        env.class, env.modern, env.tabs = "DRUID", false, { 0, 31, 0 }
        GuildPrideDB.role = nil
        i = RC.MyInfo()
        eq(i.roles, "TD", "Wilder Kampf: Tank oder Schaden"); eq(i.sure, false)
        eq(RC.SetMine("T"), true)
        i = RC.MyInfo()
        eq(i.roles, "T"); eq(i.sure, true); eq(i.src, "self")
        eq(GuildPrideDB.myRoles[ns.Me()].r, "T", "je Charakter gespeichert")
        env.class, env.tabs = "PRIEST", { 0, 0, 0 }
        eq(RC.SetMine("T"), false, "Priester tanken nicht")
        eq(RC.SetMine("X"), false)
        eq(RC.MyInfo().roles, "HD", "gespeicherte Rolle passt nicht mehr zur Klasse")
        eq(RC.SetMine(nil), true, "zurück auf automatisch")
        eq(GuildPrideDB.myRoles[ns.Me()].r, nil)
    end)

    roletest("Rollenabgleich: Rolle nur direkt vom Mitglied, passend zur Klasse; Weiterleitungen, alte Stände und Unsinn verworfen", function()
        local db = ns.GuildTable("roles")
        W.Receive("Anna", msg("GRL", W.server, "T", "s"))
        eq(db.Anna.r, "T")
        local i = RC.Info("Anna", "WARRIOR")
        eq(i.roles, "T"); eq(i.sure, true); eq(i.src, "self")
        W.Receive("Anna", msg("GRL", W.server - 500, "D", "t"))
        eq(db.Anna.r, "T", "älterer Stand überschreibt nicht")
        W.Receive("Bert", msg("GRL", W.server, "DT", "t"))
        eq(db.Bert.r, "TD", "sortiert"); eq(RC.Info("Bert", "WARRIOR").sure, false, "zwei Rollen: unsicher")
        W.Receive("Carl", msg("GRL", W.server, "H", "s"))
        eq(RC.Info("Carl", "MAGE").roles, "D", "Magier heilen nicht – Meldung zählt nicht")
        eq(RC.Info("Carl", "MAGE").src, "class")
        W.Receive("Fremd", msg("GRL", W.server, "T", "s"), "WHISPER")
        eq(db.Fremd, nil, "kein Mitglied")
        W.Receive("Bert", msg("FWD", "Ohne", "88", msg("GRL", W.server, "H", "s")))
        eq(db.Ohne, nil, "weitergeleitet")
        W.Receive("Gm", msg("GRL", W.server, "Q", "s"))
        W.Receive("Gm", msg("GRL", W.server, "THDT", "s"))
        W.Receive("Gm", msg("GRL", W.server, "T", "x"))
        eq(db.Gm, nil, "Unsinn verworfen")
        W.Receive("Gm", msg("GRL", W.server + 99999, "T", "s"))
        eq(db.Gm.ver, GetServerTime() + 300, "Zukunfts-Stempel gekappt")
        db.Gm = nil
        GuildPrideDB.roleCheck = false
        W.Receive("Gm", msg("GRL", W.server, "T", "s"))
        eq(db.Gm, nil, "Schalter aus: nichts angenommen")
        GuildPrideDB.roleCheck = true
        -- Ohne Meldung: Event-Anmeldung als Heiler (unsicher), sonst Klasse
        local events = ns.GuildTable("events")
        events["test-rc"] = { t = W.server, title = "Test", signups = { Dora = { r = "HEALER", v = W.server } } }
        i = RC.Info("Dora", "PRIEST")
        eq(i.roles, "H"); eq(i.sure, false); eq(i.src, "event")
        events["test-rc"] = nil
        eq(RC.Info("Emil", "ROGUE").sure, true, "Schurke: nur Schaden, sicher")
    end)

    roletest("Rollenabgleich: eigene Rolle teilen, nur bei Änderung; Antwort auf Anfrage", function(env)
        W.sent = {}
        RC.Send()
        eq(last("GRL"), nil, "nur aus der Klasse: nichts zu teilen")
        env.tabs = { 31, 0, 0 }
        RC.Send()
        local s = last("GRL")
        eq(s ~= nil, true); eq(s.target, nil)
        eq(s.msg:match("^GRL:%d+\031H\031t$") ~= nil, true, s.msg)
        W.sent = {}
        RC.Send()
        eq(last("GRL"), nil, "unverändert: kein zweites Mal")
        RC.SetMine("T")
        eq(last("GRL").msg:match("\031T\031s$") ~= nil, true, "neue Rolle wird geteilt")
        W.sent = {}
        W.Receive("Anna", msg("GRQ", "1"))
        eq(last("GRL") ~= nil, true, "Antwort auf die Anfrage")
        W.sent = {}
        W.Fire("CHAT_MSG_ADDON", "GuildPride", msg("GRQ", "2"), "GUILD", "Anna")
        eq(last("GRL"), nil, "Anfragen-Sperre")
        GuildPrideDB.roleCheck = false
        RC.ResetSent()
        RC.Send()
        eq(last("GRL"), nil, "Schalter aus: nichts gesendet")
    end)

    roletest("Rollenabgleich: fehlende Rollen der Gruppe, Unsicheres markiert, passende Mitglieder online", function(env)
        env.tabs = { 31, 0, 0 }                                    -- ich: Heilig-Paladin
        env.party = { { "Bert", "WARRIOR" }, { "Carl", "MAGE" } }
        W.Receive("Bert", msg("GRL", W.server, "T", "s"))
        local st = RC.State()
        eq(#st.members, 3)
        eq(st.missing.T, 0); eq(st.missing.H, 0); eq(st.missing.D, 2); eq(st.open, 2); eq(st.code, "D")
        eq(st.members[1].role, "H"); eq(st.members[2].role, "T"); eq(st.members[3].role, "D")
        eq(st.members[3].unsure, false, "Magier: sicher Schaden")
        local names = {}
        for _, c in ipairs(st.candidates) do names[c.name] = c end
        eq(names.Bert, nil, "schon in der Gruppe"); eq(names[ns.Me()], nil, "ich nicht")
        eq(names.Anna ~= nil, true, "Anna passt")
        eq(names.Anna.role, "D")
        local lines = RC.Lines(st)
        local text, rows = {}, 0
        for _, l in ipairs(lines) do text[#text + 1] = l.text; if l.cand then rows = rows + 1 end end
        text = table.concat(text, "\n")
        eq(text:find((L["Deine Gruppe (%d/5)"]):format(3), 1, true) ~= nil, true)
        eq(text:find(L["Fehlt:"], 1, true) ~= nil, true)
        eq(rows, #st.candidates, "jede Zeile mit Kandidat hat Knöpfe")
        -- Druide ohne Angabe: flexibel, fehlt der Tank, wird er Tank – mit Fragezeichen
        env.party = { { "Bert", "DRUID" }, { "Carl", "MAGE" } }
        wipe(ns.GuildTable("roles"))
        st = RC.State()
        eq(st.members[2].role, "T"); eq(st.members[2].unsure, true)
        eq(st.missing.T, 0)
        text = {}
        for _, l in ipairs(RC.Lines(st)) do text[#text + 1] = l.text end
        eq(table.concat(text, "\n"):find(L["Mit ? markiert: Rolle nur aus Klasse, Event oder Talenten abgeleitet – kurz nachfragen."], 1, true) ~= nil, true)
        -- verteilen: sichere zuerst
        local m = { { info = { roles = "TD", sure = false } }, { info = { roles = "T", sure = true } }, { info = { roles = "HD", sure = false } } }
        local miss, open = RC.Assign(m, 5)
        eq(m[1].role, "D"); eq(m[2].role, "T"); eq(m[3].role, "H")
        eq(miss.T, 0); eq(miss.H, 0); eq(miss.D, 2); eq(open, 2); eq(RC.MissingCode(miss), "D")
        miss = RC.Assign({}, 5)
        eq(RC.MissingCode(miss), "THD", "allein: alles fehlt")
        -- volle Gruppe, Schlachtzug
        env.party = { { "Anna", "WARRIOR" }, { "Bert", "PRIEST" }, { "Carl", "MAGE" }, { "Dora", "ROGUE" } }
        st = RC.State()
        eq(st.open, 0); eq(#st.candidates, 0)
        IsInRaid = function() return true end
        st = RC.State()
        eq(st.raid, true); eq(RC.Lines(st)[1].text, L["Im Schlachtzug gibt es keinen Rollenabgleich – dafür ist die Raid-Aufstellung da."])
    end)

    roletest("Rollenabgleich: Einladen nur auf Klick und nur mit Recht; Fenster öffnet von selbst nur, wenn gewollt", function(env)
        local said = {}
        ns.Print = function(t) said[#said + 1] = t end
        eq(RC.CanInvite(), true, "allein darf man einladen")
        eq(#env.invited, 0, "nichts von selbst")
        eq(RC.Invite("Anna"), true); eq(env.invited[1], "Anna")
        env.party = { { "Bert", "WARRIOR" } }
        eq(RC.CanInvite(), false, "in fremder Gruppe nicht")
        eq(RC.Invite("Carl"), false); eq(#env.invited, 1)
        eq(said[#said], L["Nur die Gruppenleitung kann einladen."])
        env.leader = true
        eq(RC.CanInvite(), true, "Gruppenleitung")
        C_PartyInfo = {}
        InviteUnit = function(n) env.invited[#env.invited + 1] = "alt:" .. n end
        eq(RC.Invite("Carl"), true); eq(env.invited[2], "alt:Carl", "älterer Client")
        -- von selbst öffnen
        local opened
        local oldOpen = RC.Open
        RC.Open = function(d) opened = d or true end
        env.party = {}
        local dm = { name = "Die Todesminen", min = 1, max = 60 }
        eq(RC.AutoOpen(nil), false, "ohne Dungeon nie")
        GuildPrideDB.roleCheckAuto = false
        eq(RC.AutoOpen(dm), false, "Schalter aus")
        GuildPrideDB.roleCheckAuto = true
        local okAuto = RC.AutoOpen(dm)
        RC.Open = oldOpen
        eq(okAuto, opened ~= nil, "öffnet, wenn Rollen fehlen und jemand passt")
        GuildPrideDB.roleCheck = false
        eq(RC.AutoOpen(dm), false, "Rollenabgleich aus")
    end)
end
