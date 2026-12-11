-- Tests: Gildenallianz, Grundgerüst (Speicher, Regeln, Protokoll) – aus tests/run.lua
return function(test, eq, W, ns)
    local SEP = "\031"
    local KEYS = { "GuildId", "Me", "IsGuildMember", "IsOfficer", "IsOfficerName", "Block", "Feature", "Forwarded", "SendAddonMsg", "Queue" }
    local old = {}
    for _, k in ipairs(KEYS) do old[k] = ns[k] end
    local oldGuilds = GuildPrideDB.guilds

    local gid, sends = "Testgilde@Realm", 0
    ns.SendAddonMsg = function() sends = sends + 1; return 0 end
    ns.Queue = function() sends = sends + 1 end
    W.Load("GuildPrideAlliance.lua")
    W.Load("GuildPrideAllianceRules.lua")
    W.Load("GuildPrideAllianceProtocol.lua")
    local A = ns.Alliance
    local R, P = A.Rules, A.Protocol
    local db

    local function fresh()
        gid = "Testgilde@Realm"
        ns.GuildId = function() return gid end
        ns.Me = function() return "Tester" end
        ns.IsGuildMember = function(n) return n == "Tester" or n == "Anna" or n == "Offi" end
        ns.IsOfficer = function() return true end
        ns.IsOfficerName = function(n) return not ns.Forwarded and n == "Offi" end
        ns.Block, ns.Forwarded = nil, nil
        GuildPrideDB.guilds = {}
        db = A.DB()
    end
    -- Partnergilde „bbbbbbbb“ mit zwei Relays, eigene Kennung „aaaaaaaa“
    local function joined()
        fresh()
        db.alliance = { id = "cccccccc", name = "Bund", ver = 1 }
        db.me.gid = "aaaaaaaa"
        A.Put("guilds", "bbbbbbbb", { name = "Partner", state = "active", relays = { "Rela Zwei", "Relb" }, ver = 5 })
    end
    local function event(t)
        local e = { owner = "bbbbbbbb", ver = W.server, t = W.server + 3600, title = "Raid", desc = "", by = "Relb" }
        for k, v in pairs(t or {}) do e[k] = v end
        return e
    end

    -----------------------------------------------------------------
    -- Speicher
    -----------------------------------------------------------------
    test("Allianz: Speicher hat Schema-Version und Freigaben ab Werk aus", function()
        fresh()
        eq(db.schema, A.SCHEMA)
        for _, k in ipairs(A.SHARES) do eq(db.me.shares[k], false, k) end
        for _, k in ipairs({ "guilds", "invites", "events", "signups", "chat", "outbox" }) do eq(type(db[k]), "table", k) end
        eq(db.alliance, nil); eq(db.me.gid, nil)
        eq(A.DB(), db, "immer dieselbe Tabelle")
        eq(GuildPrideDB.guilds[gid].alliance, db)
    end)

    test("Allianz: ohne Gilde kein Speicher, je Gilde getrennt", function()
        fresh()
        db.alliance = { id = "cccccccc" }
        gid = "Andere@Realm"
        eq(A.DB().alliance, nil)
        gid = nil
        eq(A.DB(), nil)
        eq(A.Put("events", "event0001", event()), false)
    end)

    test("Allianz: kaputte Daten werden ersetzt, neueres Schema bleibt unberührt", function()
        fresh()
        db.events, db.me, db.alliance = "kaputt", 5, "x"
        A.DB()
        eq(type(db.events), "table"); eq(db.me.shares.chat, false); eq(db.alliance, nil)
        db.schema = A.SCHEMA + 1
        db.events = "neues Format"
        local d, why = A.DB()
        eq(d, nil); eq(why, "neuer"); eq(db.events, "neues Format")
    end)

    test("Allianz: Schema wird Schritt für Schritt angehoben", function()
        fresh()
        local oldSchema, ran = A.SCHEMA, {}
        A.SCHEMA = 3
        A.MIGRATE[2] = function() ran[#ran + 1] = 2 end
        A.MIGRATE[3] = function() ran[#ran + 1] = 3 end
        A.DB()
        local to = db.schema
        A.SCHEMA, A.MIGRATE[2], A.MIGRATE[3] = oldSchema, nil, nil
        eq(table.concat(ran, ","), "2,3"); eq(to, 3)
    end)

    test("Allianz: Kennungen sind gültig und verschieden", function()
        local seen = {}
        for _ = 1, 200 do
            local id = A.NewId()
            eq(R.Id(id), id); eq(seen[id], nil); seen[id] = true
        end
    end)

    test("Allianz: neuere Fassung gewinnt, Gleichstand entscheidet überall gleich", function()
        joined()
        eq(A.Put("events", "event0001", event({ ver = 100 })), true)
        eq(A.Put("events", "event0001", event({ ver = 99, title = "alt" })), false)
        eq(A.Put("events", "event0001", event({ ver = 100 })), false, "dieselbe noch einmal")
        eq(A.Put("events", "event0001", event({ ver = 100, by = "Zora", title = "z" })), true)
        eq(A.Put("events", "event0001", event({ ver = 100, by = "Anton", title = "a" })), false)
        eq(db.events.event0001.title, "z")
    end)

    test("Allianz: Eigentümer eines Objekts wechselt nie", function()
        joined()
        A.Put("events", "event0001", event({ ver = 100 }))
        eq(A.Put("events", "event0001", event({ ver = 200, owner = "dddddddd" })), false)
        eq(A.Put("events", "event0001", { owner = "dddddddd", ver = 200, deleted = true }), false)
    end)

    test("Allianz: Gelöschtes taucht nicht wieder auf", function()
        joined()
        A.Put("events", "event0001", event({ ver = 100 }))
        A.PutSignup("event0001", "Anna", { owner = "aaaaaaaa", ver = 1, s = "yes" })
        eq(A.Put("events", "event0001", { owner = "bbbbbbbb", ver = 101, by = "Relb", deleted = true }), true)
        eq(db.events.event0001.title, nil); eq(db.signups.event0001, nil)
        eq(A.Put("events", "event0001", event({ ver = 500 })), false)
        eq(A.PutSignup("event0001", "Anna", { owner = "aaaaaaaa", ver = 9, s = "yes" }), false)
        -- Löschung kommt vor dem Event an
        eq(A.Put("events", "event0002", { owner = "bbbbbbbb", ver = W.server, by = "Relb", deleted = true }), true)
        eq(A.Put("events", "event0002", event({ ver = W.server + 1 })), false)
    end)

    test("Allianz: Vergangenes fällt weg und kommt nicht zurück", function()
        joined()
        A.Put("events", "event0001", event())
        A.PutSignup("event0001", "Anna", { owner = "aaaaaaaa", ver = 1, s = "yes" })
        A.Put("events", "event0002", { owner = "bbbbbbbb", ver = W.server, by = "Relb", deleted = true })
        A.Prune(W.server + 8 * 86400)
        eq(db.events.event0001, nil); eq(db.signups.event0001, nil)
        eq(db.events.event0002 ~= nil, true, "Grabstein bleibt 60 Tage")
        A.Prune(W.server + 61 * 86400)
        eq(db.events.event0002, nil)
        eq(A.Put("events", "event0003", event({ t = W.server - 8 * 86400 })), false, "schon vorbei")
        eq(A.Put("events", "event0004", { owner = "bbbbbbbb", ver = W.server - 61 * 86400, deleted = true }), false, "uralter Grabstein")
    end)

    test("Allianz: Speicher ist begrenzt", function()
        joined()
        for i = 1, A.LIMIT.events + 20 do A.Put("events", ("event%04d"):format(i), event()) end
        local n = 0
        for _ in pairs(db.events) do n = n + 1 end
        eq(n, A.LIMIT.events)
        for i = 1, A.LIMIT.signups + 20 do A.PutSignup("event0001", "Spieler" .. i, { owner = "bbbbbbbb", ver = 1, s = "yes" }) end
        n = 0
        for _ in pairs(db.signups.event0001) do n = n + 1 end
        eq(n, A.LIMIT.signups)
        eq(A.Put("quatsch", "event0001", event()), false)
        eq(A.Put("events", "x", event()), false, "ungültige Kennung")
    end)

    test("Allianz: Anmeldung braucht ein Event, neuere gewinnt", function()
        joined()
        eq(A.PutSignup("event0001", "Anna", { owner = "aaaaaaaa", ver = 1, s = "yes" }), false)
        A.Put("events", "event0001", event())
        eq(A.PutSignup("event0001", "Anna", { owner = "aaaaaaaa", ver = 2, s = "yes", r = "TANK" }), true)
        eq(A.PutSignup("event0001", "Anna", { owner = "aaaaaaaa", ver = 1, s = "no" }), false)
        eq(A.PutSignup("event0001", "Anna", { owner = "bbbbbbbb", ver = 3, s = "no" }), false, "fremde Gilde")
        eq(db.signups.event0001.Anna.r, "TANK")
    end)

    test("Allianz: Protokoll für die Fehlersuche ist begrenzt", function()
        fresh()
        for i = 1, A.LIMIT.log + 30 do A.Log("Zeile %d", i) end
        local lines = A.LogLines()
        eq(#lines, A.LIMIT.log)
        eq(lines[#lines]:find("Zeile " .. (A.LIMIT.log + 30), 1, true) ~= nil, true)
    end)

    test("Allianz: erst mit der Testfunktion eingeschaltet", function()
        ns.Feature = nil; eq(A.Enabled(), false)
        ns.Feature = function(k) return k == "alliance" end; eq(A.Enabled(), true)
        ns.Feature = old.Feature
    end)

    -----------------------------------------------------------------
    -- Regeln
    -----------------------------------------------------------------
    test("Allianz-Regeln: nur eingetragene Relays, nur bekannte Arten", function()
        joined()
        eq(R.Accept("EVT", "Rela Zwei", "cccccccc"), "bbbbbbbb")
        eq(R.Accept("EVT", "Relb", "cccccccc"), "bbbbbbbb")
        local function no(want, ...)
            local ok, why = R.Accept(...)
            eq(ok, nil, want); eq(why, want)
        end
        no("fremd", "EVT", "Fremder", "cccccccc")
        no("allianz", "EVT", "Relb", "dddddddd")
        no("art", "DKP", "Relb", "cccccccc")
        no("art", "ALT", "Relb", "cccccccc")
        no("eigen", "EVT", "Anna", "cccccccc")
        db.alliance = nil
        no("allianz", "EVT", "Relb", "cccccccc")
    end)

    test("Allianz-Regeln: keine Art für DKP, Ränge, Notizen und Mitglieder", function()
        for _, k in ipairs({ "DKP", "DRW", "ALT", "CKY", "BLK", "AUS", "EVQ", "NMS", "LEVEL", "MP", "FWD", "RLY", "GPS" }) do
            eq(R.KINDS[k], nil, k)
        end
        for k, r in pairs(R.KINDS) do
            eq(r.pri == 1 or r.pri == 2 or r.pri == 3, true, k)
            eq(r.who == "any", k == "INV", k .. ": nur die Einladung darf von jedem kommen")
        end
    end)

    test("Allianz-Regeln: ausgetretene Gilde wird abgelehnt", function()
        joined()
        A.Put("guilds", "bbbbbbbb", { ver = 6, deleted = true })
        local ok, why = R.Accept("EVT", "Relb", "cccccccc")
        eq(ok, nil); eq(why, "fremd")
        joined()
        db.guilds.bbbbbbbb.state = "invited"
        eq(R.Accept("EVT", "Relb", "cccccccc"), nil, "noch nicht bestätigt")
    end)

    test("Allianz-Regeln: Einladung von Fremden ja, von Gesperrten nein", function()
        fresh()
        eq(R.Accept("INV", "Fremder", "-"), "-")
        ns.Block = { IsBlocked = function(n) return n == "Boeser" and {} or nil end }
        local ok, why = R.Accept("INV", "Boeser", "-")
        eq(ok, nil); eq(why, "gesperrt")
        eq(R.Accept("INV", "Anna", "-"), nil, "eigene Gilde")
    end)

    test("Allianz-Regeln: Antwort auf Einladung nur vom Eingeladenen", function()
        fresh()
        db.alliance = { id = "cccccccc", name = "Bund", ver = 1 }
        db.invites.inv00001 = { who = "Bofi", dir = "out", alliance = "cccccccc", t = W.server }
        eq(R.Accept("ACC", "Bofi", "cccccccc"), "-")
        eq(R.Accept("ACC", "Fremder", "cccccccc"), nil)
        eq(R.Accept("CNF", "Bofi", "cccccccc"), nil, "bestätigen darf nur, wer mich eingeladen hat")
        eq(R.Accept("ACC", "Bofi", "dddddddd"), nil, "andere Allianz")
        eq(R.Accept("EVT", "Bofi", "cccccccc"), nil, "eingeladen ist noch nicht verbunden")
        db.invites.inv00001.dir = "in"
        db.alliance = nil   -- wer eingeladen wird, hat noch keine Allianz
        eq(R.Accept("CNF", "Bofi", "cccccccc"), "-")
        eq(R.Accept("ACC", "Bofi", "cccccccc"), nil)
        db.invites.inv00001.t = W.server - A.INVITE_TTL - 1
        eq(R.Accept("CNF", "Bofi", "cccccccc"), nil, "abgelaufen")
    end)

    test("Allianz-Regeln: Gilde ändert nur Eigenes", function()
        joined()
        eq(R.CanWrite("bbbbbbbb", { owner = "bbbbbbbb" }), true)
        eq(R.CanWrite("bbbbbbbb", { owner = "aaaaaaaa" }), false)
        eq(R.CanWrite("aaaaaaaa", { owner = "aaaaaaaa" }), false, "niemand von außen schreibt für uns")
        eq(R.CanWrite(nil, {}), false); eq(R.CanWrite("bbbbbbbb", nil), false)
    end)

    test("Allianz-Regeln: intern nur direkt vom Offizier oder eigenen Relay", function()
        joined()
        eq(R.FromOfficer("Offi"), true); eq(R.FromOfficer("Anna"), false)
        ns.Forwarded = "Anna"
        eq(R.FromOfficer("Offi"), false); eq(R.FromOwnRelay("Anna"), false)
        ns.Forwarded = nil
        eq(R.FromOwnRelay("Anna"), false)
        db.me.relays = { "Anna", "Weg" }
        eq(R.FromOwnRelay("Anna"), true)
        eq(R.FromOwnRelay("Weg"), false, "nicht mehr in der Gilde")
    end)

    test("Allianz-Regeln: Freigaben gelten nur ausdrücklich", function()
        joined()
        eq(R.Shared("events"), false)
        db.me.shares.events = true; eq(R.Shared("events"), true)
        db.me.shares.events = "ja"; eq(R.Shared("events"), false)
        eq(R.Shared("dkp"), false)
        db.me.shares.dkp = true; eq(R.Shared("dkp"), false, "unbekannte Freigabe")
    end)

    test("Allianz-Regeln: Nachrichtenrate je Absender", function()
        fresh()
        for _ = 1, 3 do eq(R.Allow("a", 3, 30), true) end
        eq(R.Allow("a", 3, 30), false); eq(R.Allow("b", 3, 30), true)
        W.Advance(31)
        eq(R.Allow("a", 3, 30), true)
        for i = 1, 1000 do R.Allow("flut" .. i, 3, 30) end
        eq(R.Allow("neu", 3, 30), false, "Tabelle voll")
        W.Advance(31)
        eq(R.Allow("neu", 3, 30), true)
    end)

    test("Allianz-Regeln: Texte und Namen", function()
        eq(R.Text("Hal|cff00ff00lo\n" .. SEP .. "x", 40), "Halcff00ff00lox")
        eq(R.Text("äöü", 3), "ä", "kein halbes Zeichen")
        eq(R.Text("äöü", 4), "äö"); eq(R.Text("  a  ", 9), "a")
        eq(R.Text(nil, 9), ""); eq(R.Text({}, 9), "")
        eq(R.Name("Reon Strobek"), "Reon Strobek")
        for _, n in ipairs({ "", "a", " Reon", "Reon ", "A|B", "A,B", "A" .. SEP, ("x"):rep(61) }) do eq(R.Name(n), nil, n) end
        eq(R.Name(nil), nil)
        for _, id in ipairs({ "", "kurz", "Gross0000", "a-b-c-d-e", ("a"):rep(25) }) do eq(R.Id(id), nil, id) end
        eq(R.Id(12345678), nil)
    end)

    test("Allianz-Regeln: Event und Anmeldung prüfen", function()
        local e = R.Event({ owner = "bbbbbbbb", ver = tostring(W.server), t = tostring(W.server + 60), title = "R|aid", desc = ("x"):rep(500), by = "Relb", dkp = 5 })
        eq(e.title, "Raid"); eq(#e.desc, 120); eq(e.ver, math.floor(W.server)); eq(e.dkp, nil, "nur bekannte Felder")
        eq(R.Event({ owner = "bbbbbbbb", ver = 2 ^ 40, t = 5, title = "x", by = "Relb" }).ver <= W.server + 300, true, "keine Zukunft")
        for _, k in ipairs({ "owner", "ver", "t", "title", "by" }) do
            local bad = event(); bad[k] = nil
            eq(R.Event(bad), nil, k)
        end
        eq(R.Event("x"), nil)
        eq(R.Signup({ owner = "bbbbbbbb", ver = 1, s = "yes", r = "HEALER" }).r, "HEALER")
        eq(R.Signup({ owner = "bbbbbbbb", ver = 1, s = "yes", r = "BOSS" }).r, nil)
        eq(R.Signup({ owner = "bbbbbbbb", ver = 1, s = "immer" }), nil)
        eq(R.Signup({ owner = "bbbbbbbb", ver = 0, s = "yes" }), nil)
    end)

    -----------------------------------------------------------------
    -- Protokoll
    -----------------------------------------------------------------
    local function pass(asm, sender, list)
        local out
        for _, m in ipairs(list) do out = asm:Add(sender, (P.Decode(m))) or out end
        return out
    end

    test("Allianz-Protokoll: kurze Nachricht hin und zurück", function()
        local list = P.Encode("MSG", "cccccccc", "1a", "hallo", "", 5)
        eq(#list, 1)
        local p = P.Decode(list[1])
        eq(p.kind, "MSG"); eq(p.alliance, "cccccccc"); eq(p.nr, "1a"); eq(p.i, 1); eq(p.n, 1)
        local f = P.Fields(pass(P.NewAssembler(), "Relb", list))
        eq(f[1], "hallo"); eq(f[2], ""); eq(f[3], "5")
    end)

    test("Allianz-Protokoll: lange Nachricht in Teilen, in jeder Reihenfolge", function()
        local text = ("äß€"):rep(100)
        local list = P.Encode("MSG", ("c"):rep(24), P.NewNr(), text, "ende")
        eq(#list > 1, true)
        for _, m in ipairs(list) do eq(#m <= 255, true, "255 Byte") end
        local rev = {}
        for i = #list, 1, -1 do rev[#rev + 1] = list[i]; rev[#rev + 1] = list[i] end   -- rückwärts und doppelt
        local f = P.Fields(pass(P.NewAssembler(), "Relb", rev))
        eq(f[1], text); eq(f[2], "ende")
    end)

    test("Allianz-Protokoll: zu lang, unbekannt oder ungültig wird nicht verpackt", function()
        eq(P.Encode("MSG", "cccccccc", "1", ("x"):rep(5000)), nil)
        eq(P.Encode("DKP", "cccccccc", "1", "x"), nil)
        eq(P.Encode("MSG", "c" .. SEP, "1", "x"), nil)
        eq(P.Encode("MSG", "cccccccc", "", "x"), nil)
        local f = P.Fields(pass(P.NewAssembler(), "Relb", P.Encode("MSG", "cccccccc", "1", "a" .. SEP .. "b", "c")))
        eq(f[1], "a b", "Trennzeichen im Text verschiebt keine Felder"); eq(f[2], "c")
    end)

    test("Allianz-Protokoll: fehlender Teil ergibt nichts, nach einer Minute vergessen", function()
        local asm = P.NewAssembler()
        local list = P.Encode("MSG", "cccccccc", "1", ("x"):rep(600))
        eq(asm:Add("Relb", (P.Decode(list[1]))), nil)
        W.Advance(61)
        for i = 2, #list do eq(asm:Add("Relb", (P.Decode(list[i]))), nil) end
    end)

    test("Allianz-Protokoll: Teile verschiedener Absender mischen sich nicht", function()
        local asm = P.NewAssembler()
        local list = P.Encode("MSG", "cccccccc", "1", ("x"):rep(300))
        eq(#list, 2)
        eq(asm:Add("Relb", (P.Decode(list[1]))), nil)
        eq(asm:Add("Relc", (P.Decode(list[2]))), nil)
    end)

    test("Allianz-Protokoll: Unsinn wird verworfen", function()
        local function bad(want, m) local p, why = P.Decode(m); eq(p, nil, m); eq(why, want, m) end
        local ok = P.Encode("MSG", "cccccccc", "1", "x")[1]
        bad("version", "9" .. ok:sub(2))
        bad("art", (ok:gsub("MSG", "DKP")))
        bad("format", ""); bad("format", "quatsch"); bad("format", ok .. ("x"):rep(260))
        local function raw(i, n, nr) return table.concat({ A.PROTO, "MSG", "cccccccc", nr or "1", i, n, "x" }, SEP) end
        bad("format", raw(0, 1)); bad("format", raw(2, 1)); bad("format", raw(1, 99)); bad("format", raw(1, 0))
        bad("format", raw(1, 1, ("a"):rep(30)))
        bad("format", nil); bad("format", 5)
    end)

    test("Allianz-Protokoll: halbfertige Pakete sind begrenzt", function()
        local asm = P.NewAssembler()
        local function first(sender, nr) return asm:Add(sender, (P.Decode(P.Encode("MSG", "cccccccc", nr, ("x"):rep(300))[1]))) end
        for i = 1, 50 do first("Relb", "n" .. i) end
        eq(asm:Count("Relb"), A.LIMIT.open)
        for s = 1, 50 do for i = 1, 8 do first("S" .. s, "n" .. i) end end
        eq(asm:Count() <= A.LIMIT.openAll, true)
    end)

    test("Allianz-Protokoll: Doppelte erkennen, ohne endlos zu wachsen", function()
        local seen = P.NewSeen(5, 900)
        eq(seen:New("Relb", "1"), true); eq(seen:New("Relb", "1"), false)
        eq(seen:New("Relc", "1"), true, "anderer Absender")
        for i = 1, 20 do seen:New("Relb", "x" .. i) end
        eq(seen:Count(), 5)
        eq(seen:New("Relb", "x20"), false)
        W.Advance(901)
        eq(seen:New("Relb", "x20"), true, "nach Ablauf wieder neu")
        -- dieselbe Kennung zweimal in der Reihe: der alte Platz darf den neuen Eintrag nicht löschen
        for i = 1, 4 do seen:New("Relb", "y" .. i) end
        eq(seen:New("Relb", "x20"), false)
    end)

    test("Allianz-Protokoll: Nachrichtennummern wiederholen sich nicht", function()
        local had = {}
        for _ = 1, 3000 do
            local nr = P.NewNr()
            eq(had[nr], nil); eq(#nr <= 12 and nr:match("^%w+$") ~= nil, true)
            had[nr] = true
        end
    end)

    test("Allianz: das Grundgerüst sendet nichts", function() eq(sends, 0) end)

    for _, k in ipairs(KEYS) do ns[k] = old[k] end
    GuildPrideDB.guilds = oldGuilds
end
