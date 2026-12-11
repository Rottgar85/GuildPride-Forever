-- Tests: Gildenallianz, Verbindung zwischen Gilden – aus tests/run.lua (nach alliance)
-- Nachgebautes Netz: jeder Spieler lädt die Allianz-Dateien in einen eigenen Namensraum. Geflüstertes
-- und Gildennachrichten laufen über eine gemeinsame Leitung, die verlieren und verdoppeln kann.
return function(test, eq, W, ns)
    local SEP = "\031"
    local FILES = { "", "Rules", "Protocol", "Net", "Guilds", "Chat", "Events" }
    local frames, oldDialogs = #W.frames, {}
    for k, v in pairs(StaticPopupDialogs) do oldDialogs[k] = v end

    -- die echte Datumsfunktion des Kalenders (Events/GuildPrideEvents.lua braucht sonst das ganze Fenster)
    local file = assert(io.open("Events/GuildPrideEvents.lua", "rb"))
    local code = file:read("*a"):gsub("\r", ""):match("(local function ParseDay.-)\nlocal function UpcomingEvents")
    file:close()
    local chunk = assert(loadstring(code .. "\nreturn ParseDate"))
    setfenv(chunk, setmetatable({ time = function(t) return t and os.time(t) or GetServerTime() end }, { __index = _G }))
    local ParseDate = chunk()

    local function World()
        local w = { list = {}, bus = {}, sent = {}, double = false }

        function w:Add(name, guild, officer)
            local c = { name = name, guild = guild, officer = officer, online = true, enabled = true, db = {}, prints = {}, popups = {}, on = {} }
            local x = setmetatable({}, { __index = ns })
            c.ns = x
            local function mate(n)
                for _, o in ipairs(w.list) do if o.guild == c.guild and o.name == n then return o end end
            end
            x.GuildId = function() return c.guild end
            x.GuildTable = function(f) c.db[f] = c.db[f] or {}; return c.db[f] end
            x.Feature = function() return c.enabled end
            x.Me = function() return c.name end
            x.Normalize = function(n) return n end
            x.IsGuildMember = function(n) return mate(n) ~= nil end
            x.IsOfficer = function() return c.officer end
            x.IsOfficerName = function(n) local m = mate(n); return not x.Forwarded and m ~= nil and m.officer == true end
            x.RosterList = function()
                local out = {}
                for _, o in ipairs(w.list) do if o.guild == c.guild then out[#out + 1] = { full = o.name, name = o.name, online = o.online } end end
                return out
            end
            x.Block = { IsBlocked = function() return nil end }
            x.ChatLocked = function() return c.locked or false end
            x.AnswerSoon = function(_, fn) fn() end
            x.Try = function(fn, ...) fn(...); return true end   -- Fehler sollen auffallen
            x.Print = function(t) c.prints[#c.prints + 1] = t end
            x.Popup = function(which, _, _, data) c.popups[#c.popups + 1] = { which = which, id = data } end
            x.On = function(kind, fn) c.on[kind] = fn end
            x.Every, x.Command, x.RefreshUI = function() end, function() end, function() end
            x.EventsX = { ParseDate = ParseDate }
            x.FormatDate = function() return "" end
            x.Queue = function(kind, _, ...)
                local f = { ... }
                for i = 1, select("#", ...) do f[i] = tostring(f[i]) end
                w.bus[#w.bus + 1] = { from = c, kind = kind, payload = table.concat(f, SEP) }
            end
            x.SendAddonMsg = function(prefix, msg, channel, to)
                eq(prefix, "GPAlly"); eq(channel, "WHISPER"); eq(#msg <= 255, true)
                w.sent[#w.sent + 1] = { from = c.name, to = to, msg = msg }
                w.bus[#w.bus + 1] = { from = c, to = to, msg = msg }
                return 0
            end
            local keep = W.ns
            W.ns = x
            for _, f in ipairs(FILES) do W.Load("GuildPrideAlliance" .. f .. ".lua") end
            W.ns = keep
            c.A, c.G, c.N, c.C, c.E = x.Alliance, x.Alliance.Guilds, x.Alliance.Net, x.Alliance.Chat, x.Alliance.Events
            c.chat = {}
            c.C.Show = function(line) c.chat[#c.chat + 1] = line end
            c.G.GuildName = function() return guild end
            c.D = function() return c.A.DB() end
            w.list[#w.list + 1] = c
            return c
        end

        function w:Deliver()
            local guard = 0
            while #self.bus > 0 do
                guard = guard + 1
                assert(guard < 5000, "Nachrichtenschleife")
                local m = table.remove(self.bus, 1)
                if m.from.online and not (self.drop and self.drop(m)) then
                    for _ = 1, (self.double and m.msg) and 2 or 1 do
                        for _, c in ipairs(self.list) do
                            if c.online and m.msg and c.name:lower() == m.to:lower() then
                                c.N.Receive(m.msg, m.from.name, "WHISPER")
                            elseif c.online and m.kind and c ~= m.from and c.guild == m.from.guild and c.on[m.kind] then
                                c.on[m.kind](m.payload, m.from.name)
                            end
                        end
                    end
                end
            end
        end

        function w:Run(seconds)
            for i = 1, math.ceil(seconds / 1.2) do
                W.Advance(1.2)
                for _, c in ipairs(self.list) do
                    if c.online then
                        c.N.Tick()
                        if i % 4 == 0 then c.N.Beat(); c.C.Flush() end
                        if i % 12 == 0 then c.G.Retry() end
                        if i % 500 == 0 then c.E.Clean(); c.E.DigestAll() end
                    end
                end
                self:Deliver()
            end
        end
        return w
    end

    local function gid(c) return c.D().me.gid end
    local function ok(a, why) if not a then error(tostring(why), 2) end end
    local function said(c, text)
        for _, l in ipairs(c.prints) do if l:find(text, 1, true) then return true end end
        return false
    end
    -- Zwei Gilden mit je einem Offizier und einem Mitglied, verbunden
    local function connected(w)
        w = w or World()
        local a, b = w:Add("Adele", "Adler", true), w:Add("Bofi", "Baeren", true)
        local am, bm = w:Add("Anna", "Adler"), w:Add("Bert", "Baeren")
        ok(a.G.Create("Bund"))
        ok(a.G.Invite("Bofi")); w:Run(30)
        ok(b.G.Accept()); w:Run(60)
        ok(a.G.Confirm()); w:Run(180)
        return w, a, b, am, bm
    end
    local function up(a, b) return a.N.IsOnline(gid(b)) and b.N.IsOnline(gid(a)) end

    test("Allianz-Netz: einladen, annehmen, bestätigen, verbunden", function()
        local w = World()
        local a, b = w:Add("Adele", "Adler", true), w:Add("Bofi", "Baeren", true)
        ok(a.G.Create("Bund"))
        ok(a.G.Invite("bofi"), "Kleinschreibung ist egal")
        w:Run(10)
        eq(b.popups[1].which, "GUILDPRIDE_ALLIANCE_INVITE")
        eq(b.D().alliance, nil, "noch nichts angenommen")
        ok(b.G.Accept(b.popups[1].id)); w:Run(10)
        eq(a.popups[1].which, "GUILDPRIDE_ALLIANCE_CONFIRM")
        eq(next(a.D().guilds), nil, "noch nicht bestätigt"); eq(b.D().alliance, nil)
        ok(a.G.Confirm(a.popups[1].id)); w:Run(90)
        eq(a.D().alliance.id, b.D().alliance.id); eq(b.D().alliance.name, "Bund")
        eq(gid(a) ~= gid(b), true)
        eq(up(a, b), true)
        eq(a.D().guilds[gid(b)].name, "Baeren"); eq(b.D().guilds[gid(a)].name, "Adler")
        for _, c in ipairs({ a, b }) do for _, k in ipairs(c.A.SHARES) do eq(c.D().me.shares[k], false, "geteilt wird nichts") end end
        eq(a.A.Rules.Accept("EVT", "Bofi", a.D().alliance.id), gid(b))
    end)

    test("Allianz-Netz: einfache Mitglieder erfahren Allianz und Verbindung", function()
        local _, a, b, am, bm = connected()
        eq(am.D().alliance.id, a.D().alliance.id); eq(gid(am), gid(a)); eq(gid(bm), gid(b))
        eq(am.D().guilds[gid(b)].name, "Baeren")
        eq(am.N.IsOnline(gid(b)), true); eq(bm.N.IsOnline(gid(a)), true)
        eq(am.G.StatusLines()[4]:find("Baeren", 1, true) ~= nil, true)
    end)

    test("Allianz-Netz: klappt auch mit verlorenen und doppelten Nachrichten", function()
        local w, n = World(), 0
        w.double = true
        w.drop = function(m) if not m.msg then return false end n = n + 1; return n % 3 == 0 end
        local _, a, b = connected(w)
        w:Run(120)
        eq(up(a, b), true)
        eq(#b.popups, 1, "Einladung nur einmal gezeigt"); eq(#a.popups, 1)
    end)

    test("Allianz-Netz: ohne Offiziersrang geht nichts", function()
        local w = World()
        local a, b, am = w:Add("Adele", "Adler", true), w:Add("Bert", "Baeren"), w:Add("Anna", "Adler")
        eq(am.G.Create("X"), nil); eq(am.D().alliance, nil)
        ok(a.G.Create("Bund")); w:Run(5)
        eq(am.G.Invite("Bert"), nil); eq(am.G.Leave(), nil); eq(am.G.AddRelay("Anna"), nil)
        ok(a.G.Invite("Bert")); w:Run(30)
        eq(#b.popups, 0); eq(next(b.D().invites), nil)
    end)

    test("Allianz-Netz: Zusage und Bestätigung von Fremden zählen nicht", function()
        local w = World()
        local a, b, x = w:Add("Adele", "Adler", true), w:Add("Bofi", "Baeren", true), w:Add("Xaver", "Xen", true)
        ok(a.G.Create("Bund")); ok(a.G.Invite("Bofi")); w:Run(10)
        local id, all = next(a.D().invites), a.D().alliance.id
        x.N.Send("Adele", "ACC", all, { id, "xxxxxxxxx", "Xen", 5, "Xaver" })
        x.N.Send("Bofi", "CNF", all, { id, gid(a), "Adler", 5, "Xaver", "Bund" })
        x.N.Send("Adele", "GLD", all, { "Xen", 5, "Xaver" })
        x.N.Send("Adele", "BYE", all, {})
        w:Run(30)
        eq(#a.popups, 0); eq(b.D().alliance, nil); eq(next(a.D().guilds), nil)
        -- der echte Einlader bestätigt, ohne dass B angenommen hat
        a.N.Send("Bofi", "CNF", all, { id, gid(a), "Adler", 5, "Adele", "Bund" })
        w:Run(10)
        eq(b.D().alliance, nil, "ohne eigenes Ja keine Allianz")
    end)

    test("Allianz-Netz: Zusage mit fremden oder eigenen Relays wird verworfen", function()
        local w, a = connected()
        local c = w:Add("Cora", "Chor", true)
        ok(a.G.Invite("Cora")); w:Run(10)
        local id
        for k, i in pairs(a.D().invites) do if i.who == "Cora" then id = k end end
        local all = a.D().alliance.id
        for _, relays in ipairs({ "Cora,Bofi", "Cora,Anna", "Dora", "" }) do
            c.N.Send("Adele", "ACC", all, { id, "ccccccccc", "Chor", 5, relays }); w:Run(5)
            eq(a.D().invites[id].state, "sent", relays)
        end
        c.N.Send("Adele", "ACC", all, { id, "ccccccccc", "Chor", 5, "Cora" }); w:Run(5)
        eq(a.D().invites[id].state, "accepted")
    end)

    test("Allianz-Netz: Ablehnen und nicht erreichbar", function()
        local w = World()
        local a, b = w:Add("Adele", "Adler", true), w:Add("Bofi", "Baeren", true)
        ok(a.G.Create("Bund")); ok(a.G.Invite("Bofi")); w:Run(10)
        b.G.Decline(b.popups[1].id); w:Run(10)
        eq(next(a.D().invites), nil); eq(said(a, "abgelehnt"), true)
        ok(a.G.Invite("Niemand")); w:Run(120)
        eq(next(a.D().invites), nil); eq(said(a, "hat nicht geantwortet"), true)
        eq(a.G.Invite("Adele"), nil, "ich selbst"); eq(a.N.QueueLength(), 0)
    end)

    test("Allianz-Netz: Bestätigung wird nachgeholt, wenn die andere Seite kurz weg war", function()
        local w = World()
        local a, b = w:Add("Adele", "Adler", true), w:Add("Bofi", "Baeren", true)
        ok(a.G.Create("Bund")); ok(a.G.Invite("Bofi")); w:Run(10)
        ok(b.G.Accept()); w:Run(20)
        b.online = false
        ok(a.G.Confirm()); w:Run(300)
        eq(b.D().alliance, nil); eq(a.N.IsOnline(a.D().invites[next(a.D().invites)].gid), false)
        b.online = true; w:Run(800)
        eq(b.D().alliance ~= nil, true); eq(up(a, b), true)
    end)

    test("Allianz-Netz: offline erkannt, kommt von selbst wieder", function()
        local w, a, b, am = connected()
        b.online = false; w:Run(300)
        eq(a.N.IsOnline(gid(b)), false)
        w:Run(60); eq(am.N.IsOnline(gid(b)), false, "auch beim Mitglied")
        b.online = true; w:Run(700)
        eq(up(a, b), true); w:Run(60); eq(am.N.IsOnline(gid(b)), true)
    end)

    test("Allianz-Netz: zweiter Relay übernimmt", function()
        local w, a, b, _, bm = connected()
        ok(b.G.AddRelay("bert")); w:Run(60)
        eq(table.concat(a.D().guilds[gid(b)].relays, ","), "Bofi,Bert", "A kennt den neuen Relay")
        eq(table.concat(bm.D().me.relays, ","), "Bofi,Bert")
        b.online = false; w:Run(900)
        eq(a.N.IsOnline(gid(bm)), true); eq(a.N.PeerName(gid(bm)), "Bert")
        eq(b.G.RemoveRelay("Niemand"), nil)
    end)

    test("Allianz-Netz: nur ein Relay je Gilde fragt nach", function()
        local w, a, b, am = connected()
        ok(a.G.AddRelay("Anna")); w:Run(700)
        local before = #w.sent
        w:Run(600)
        local pings = 0
        for i = before + 1, #w.sent do
            if w.sent[i].from == "Anna" and w.sent[i].msg:find(SEP .. "HB" .. SEP, 1, true) and w.sent[i].msg:sub(-1) == "p" then pings = pings + 1 end
        end
        eq(am.N.IsRelay(), true); eq(am.N.Acting(), false); eq(a.N.Acting(), true)
        eq(pings, 0)
        eq(up(a, b), true)
        eq(#w.sent - before < 120, true, "Ruhe auf der Leitung: " .. (#w.sent - before))
    end)

    test("Allianz-Netz: nicht alle Relays entfernbar, fremde Namen nicht eintragbar", function()
        local _, a = connected()
        eq(a.G.RemoveRelay("Adele"), nil); eq(a.G.AddRelay("Bofi"), nil); eq(a.G.AddRelay("Adele"), nil)
    end)

    test("Allianz-Netz: trennen, danach wieder verbinden", function()
        local w, a, b, am, bm = connected()
        eq(a.G.Disconnect("Unbekannt"), nil)
        ok(a.G.Disconnect("baeren")); w:Run(30)
        for _, c in ipairs({ a, b, am, bm }) do eq(#c.G.StatusLines(), 4, c.name) end
        eq(b.A.Rules.Accept("EVT", "Adele", b.D().alliance.id), nil); eq(a.A.Rules.Accept("EVT", "Bofi", a.D().alliance.id), nil)
        eq(said(b, "getrennt"), true)
        W.Advance(120)
        ok(a.G.Invite("Bofi")); w:Run(30); ok(b.G.Accept()); w:Run(30); ok(a.G.Confirm()); w:Run(180)
        eq(up(a, b), true)
        eq(am.D().guilds[gid(b)].deleted, nil); eq(bm.D().guilds[gid(a)].deleted, nil)
    end)

    test("Allianz-Netz: verlassen räumt die ganze Gilde auf", function()
        local w, a, b, am = connected()
        a.D().me.shares.events = true
        ok(a.G.Leave()); w:Run(30)
        for _, c in ipairs({ a, am }) do
            eq(c.D().alliance, nil, c.name); eq(next(c.D().guilds), nil); eq(c.D().me.shares.events, false)
        end
        eq(b.D().alliance ~= nil, true); eq(b.A.Rules.PeerOf("Adele"), nil)
        eq(a.G.Leave(), nil)
    end)

    test("Allianz-Netz: drei Gilden, jede mit jeder verbindbar", function()
        local w, a, b = connected()
        local c = w:Add("Cora", "Chor", true)
        ok(a.G.Invite("Cora")); w:Run(30); ok(c.G.Accept()); w:Run(30); ok(a.G.Confirm()); w:Run(120)
        eq(up(a, c), true); eq(c.N.IsOnline(gid(b)), false)
        ok(b.G.Invite("Cora")); w:Run(30); ok(c.G.Accept()); w:Run(30); ok(b.G.Confirm()); w:Run(120)
        eq(up(b, c), true); eq(up(a, b), true)
        -- fremde Einladung in eine andere Allianz
        local x = w:Add("Xaver", "Xen", true)
        ok(x.G.Create("Andere")); ok(x.G.Invite("Bofi")); w:Run(30)
        eq(b.popups[#b.popups].which == "GUILDPRIDE_ALLIANCE_INVITE" and #b.popups == 2, false, "in Allianz: nicht gefragt")
    end)

    test("Allianz-Netz: in der Gilde zählen nur Offiziere und eigene Relays", function()
        local w, a, b, am = connected()
        local ver = am.D().me.ver + 50
        local function gac(from) am.on.GAC(table.concat({ ver, "eeeeeeeee", "Falsch", "fffffffff", "Boeser", "111" }, SEP), from) end
        W.Advance(100)
        gac("Anna2"); gac("Bofi"); eq(am.D().alliance.name, "Bund")
        am.ns.Forwarded = "Anna2"; gac("Adele"); eq(am.D().alliance.name, "Bund", "weitergeleitet")
        am.ns.Forwarded = nil
        local n = w:Add("Nina", "Adler")
        local function gag(from, id, relays) am.on.GAG(table.concat({ id, ver + 40, "Neu", relays, "0" }, SEP), from) end
        W.Advance(200)
        gag("Nina", gid(b), "Boeser"); eq(am.D().guilds[gid(b)].name, "Baeren")
        ok(a.G.AddRelay("Nina")); w:Run(20)
        gag("Nina", "ggggggggg", "Boeser"); eq(am.D().guilds.ggggggggg, nil, "Relay legt keine Gilde an")
        gag("Nina", gid(a), "Boeser"); eq(am.D().guilds[gid(a)], nil, "die eigene Gilde steht nie in der Liste")
        gag("Adele", gid(b), "Anna"); eq(am.D().guilds[gid(b)].name, "Baeren", "eigenes Mitglied ist kein fremder Relay")
        eq(n ~= nil, true)
    end)

    test("Allianz-Netz: wer später kommt, fragt nach und bekommt den Stand", function()
        local w, a, b = connected()
        local n = w:Add("Nina", "Adler")
        eq(n.D().alliance, nil)
        n.G.Ask(); w:Run(10)
        eq(n.D().alliance.id, a.D().alliance.id); eq(n.D().guilds[gid(b)].name, "Baeren")
        local before = #w.bus
        W.Advance(30); n.G.Ask(); local count = 0
        w.drop = function(m) if (m.kind == "GAC" or m.kind == "GAG") and m.from == a then count = count + 1 end end
        w:Deliver()
        eq(count, 0, "gleicher Stand: keine Antwort"); eq(before, 0)
    end)

    test("Allianz-Netz: abgeschaltet sendet und empfängt nichts", function()
        local w, a, b = connected()
        b.enabled = false
        local sent = #w.sent
        for i = 1, 3 do a.N.Send("Bofi", "HB", a.D().alliance.id, { "p", i }) end
        local x = w:Add("Xaver", "Xen", true)
        x.enabled = false
        a.N.Send("Xaver", "INV", a.D().alliance.id, { "iiiiiiiii", "Bund", "Adler", gid(a) })
        w:Run(20)
        for i = sent + 1, #w.sent do eq(w.sent[i].from == "Adele", true) end
        eq(#x.popups, 0)
    end)

    test("Allianz-Netz: sucht eine Gilde der Reihe nach über alle Relays", function()
        local w, a, b, _, bm = connected()
        ok(b.G.AddRelay("Bert")); w:Run(60)
        b.online, bm.online = false, false
        local sent, to = #w.sent, {}
        w:Run(600)
        for i = sent + 1, #w.sent do to[w.sent[i].to] = true end
        eq(to.Bofi and to.Bert, true)
        sent = #w.sent; w:Run(1200)
        eq(#w.sent - sent < 20, true, "immer seltener: " .. (#w.sent - sent))
    end)

    test("Allianz-Netz: Einladungsflut von Fremden wird gebremst", function()
        local w = World()
        local b, x = w:Add("Bofi", "Baeren", true), w:Add("Xaver", "Xen", true)
        local all = x.A.NewId()
        for _ = 1, 40 do x.N.Send("Bofi", "INV", all, { x.A.NewId(), "Bund", "Xen", x.A.NewId() }) end
        w:Run(50)
        eq(#b.popups <= 2, true)
        local acks = 0
        for _, m in ipairs(w.sent) do if m.from == "Bofi" then acks = acks + 1 end end
        eq(acks <= 8, true, "Quittungen: " .. acks)
    end)

    test("Allianz-Netz: Chat-Sperre hält die Warteschlange an", function()
        local w, a = connected()
        w:Run(30)
        a.locked = true
        local sent = #w.sent
        a.N.Send("Bofi", "HB", a.D().alliance.id, { "p" }); w:Run(60)
        for i = sent + 1, #w.sent do eq(w.sent[i].from ~= "Adele", true) end
        eq(a.N.QueueLength() > 0, true)
        a.locked = false; w:Run(10); eq(a.N.QueueLength(), 0)
    end)

    test("Allianz-Netz: wichtige Nachrichten zuerst, Warteschlange begrenzt", function()
        local w, a = connected()
        w:Run(30)
        local all, failed = a.D().alliance.id, 0
        a.locked = true
        a.N.Send("Bofi", "DIG", all, { "x" }); a.N.Send("Bofi", "MSG", all, { "x" }); a.N.Send("Bofi", "HB", all, { "p" })
        a.locked = false
        local sent = #w.sent
        for _ = 1, 3 do W.Advance(1.2); a.N.Tick() end
        local order = {}
        for i = sent + 1, #w.sent do order[#order + 1] = w.sent[i].msg:match("^%d" .. SEP .. "(%u+)") end
        eq(table.concat(order, ","), "HB,MSG,DIG")
        for _ = 1, 260 do a.N.Send("Bofi", "MSG", all, { "x" }, function(good) if not good then failed = failed + 1 end end) end
        eq(a.N.QueueLength(), 200); eq(failed, 60)
    end)

    test("Allianz-Netz: Befehl zeigt Stand und nimmt Aktionen an", function()
        local w = World()
        local a = w:Add("Adele", "Adler", true)
        a.G.Command(""); eq(said(a, "keiner Allianz"), true)
        a.G.Command("gründen Mein Bund"); eq(a.D().alliance.name, "Mein Bund")
        a.G.Command("GRUENDEN x"); eq(said(a, "schon in einer Allianz"), true)
        a.G.Command(""); eq(said(a, "Mein Bund") or said(a, "Allianz „%s“"), true)
        a.G.Command("relay weg Adele"); eq(said(a, "letzte Relay"), true)
        a.G.Command("log"); a.G.Command("unsinn")
        a.G.Command("verlassen"); eq(a.popups[1].which, "GUILDPRIDE_ALLIANCE_LEAVE")
    end)

    -------------------------------------------------------------- Nachrichten
    local function seen(c, text)
        local n = 0
        for _, l in ipairs(c.chat) do if l:find(text, 1, true) then n = n + 1 end end
        return n
    end
    local function chatting()
        local w, a, b, am, bm = connected()
        ok(a.G.SetShare("chat", true)); ok(b.G.SetShare("chat", true))
        w:Run(60)
        return w, a, b, am, bm
    end

    test("Allianz-Chat: Mitglied schreibt, beide Gilden lesen es genau einmal", function()
        local w, a, b, am, bm = chatting()
        ok(am.C.Say("Hallo |cffff0000Bund|r!")); w:Run(40)
        for _, c in ipairs({ a, b, am, bm }) do eq(seen(c, "Hallo Bund!"), 1, c.name) end
        eq(seen(bm, "<Adler>"), 1); eq(seen(bm, "[Anna]"), 1)
        ok(b.C.Say("Hab |cff0070dd|Hitem:19019::::|h[Donnerzorn]|h|r da")); w:Run(40); eq(seen(am, ": Hab [Donnerzorn] da|r"), 1)
        ok(b.C.Say("Servus")); w:Run(40)
        for _, c in ipairs({ a, b, am, bm }) do eq(seen(c, "Servus"), 1, c.name) end
        eq(next(a.D().outbox), nil); eq(next(b.D().outbox), nil)
    end)

    test("Allianz-Chat: ab Werk aus, nur Offiziere schalten ein", function()
        local w, a, b, am, bm = connected()
        eq(a.C.Say("x"), nil); eq(am.C.Say("x"), nil)
        eq(am.G.SetShare("chat", true), nil)
        -- ein verändertes Addon schickt es trotzdem: der Relay gibt es nicht hinaus
        am.ns.Queue("GAM", nil, am.A.NewId(), gid(am), math.floor(GetServerTime()), "Anna", "geheim")
        w:Run(60); eq(seen(b, "geheim"), 0); eq(seen(a, "geheim"), 0)
        ok(a.G.SetShare("chat", true)); w:Run(10)
        eq(am.A.Rules.Shared("chat"), true); ok(am.C.Say("jetzt")); w:Run(30)
        eq(seen(bm, "jetzt"), 1, "Ankommendes wird auch ohne eigene Freigabe gezeigt")
        eq(bm.C.Say("y"), nil)
        ok(a.C.Say("noch da"))
        ok(a.G.SetShare("chat", false)); w:Run(5)
        a.D().outbox.zzzzzzzzz = { id = "zzzzzzzzz", t = math.floor(GetServerTime()), by = "Adele", text = "spaet", to = { [gid(b)] = true } }
        w:Run(60); eq(seen(b, "spaet"), 0, "Freigabe zurückgenommen"); eq(next(a.D().outbox), nil)
    end)

    test("Allianz-Chat: wird nach einer Pause in richtiger Reihenfolge nachgeliefert", function()
        local w, a, b, am, bm = chatting()
        b.online, bm.online = false, false
        w:Run(400)
        for i = 1, 4 do ok(am.C.Say("Nr" .. i)); W.Advance(6) end
        eq(said(am, "nachgeliefert"), true)
        w:Run(400)
        b.online, bm.online = true, true
        w:Run(900)
        eq(#b.chat, 4)
        for i = 1, 4 do eq(b.chat[i]:find("Nr" .. i, 1, true) ~= nil, true, b.chat[i]); eq(seen(bm, "Nr" .. i), 1) end
        eq(b.chat[1]:find("%(%d%d:%d%d%)") ~= nil, true, "mit Uhrzeit")
        eq(next(a.D().outbox), nil)
    end)

    local function sentBy(w, from, name)
        local n = 0
        for i = from + 1, #w.sent do
            if w.sent[i].msg:find(SEP .. "MSG" .. SEP, 1, true) and (not name or w.sent[i].from == name) then n = n + 1 end
        end
        return n
    end

    test("Allianz-Chat: bricht die Verbindung beim Zustellen ab, geht nichts verloren", function()
        local w, a, b = chatting()
        b.online = false
        local before = #w.sent
        for i = 1, 3 do ok(a.C.Say("Ab" .. i)); W.Advance(1) end
        w:Run(45)
        eq(sentBy(w, before) <= 3, true, "eine nach der anderen")
        w:Run(120)
        b.online = true; w:Run(900)
        eq(#b.chat, 3)
        for i = 1, 3 do eq(b.chat[i]:find("Ab" .. i, 1, true) ~= nil, true, b.chat[i]) end
    end)

    test("Allianz-Chat: nur der zuständige Relay sendet", function()
        local w, a, b, am = chatting()
        ok(a.G.AddRelay("Anna")); w:Run(700)
        b.N.Send("Anna", "HB", b.D().alliance.id, { "p" }); w:Run(10)   -- auch Anna kennt jetzt einen Weg
        eq(am.N.PeerName(gid(b)), "Bofi")
        local before = #w.sent
        ok(am.C.Say("einmal")); w:Run(40)
        eq(sentBy(w, before, "Anna"), 0); eq(sentBy(w, before, "Adele"), 1); eq(seen(b, "einmal"), 1)
    end)

    test("Allianz-Chat: nach 24 Stunden verfällt er", function()
        local w, a, b = chatting()
        b.online = false; w:Run(300)
        ok(a.C.Say("alt")); W.Advance(86500)
        b.online = true; w:Run(900)
        eq(seen(b, "alt"), 0); eq(next(a.D().outbox), nil)
    end)

    test("Allianz-Chat: verlorene und doppelte Nachrichten", function()
        local w, a, b, am, bm = chatting()
        local n = 0
        w.double = true
        w.drop = function(m) if not m.msg then return false end n = n + 1; return n % 3 == 0 end
        for i = 1, 5 do ok(am.C.Say("Los" .. i)); w:Run(20) end
        w:Run(400)
        for i = 1, 5 do eq(seen(b, "Los" .. i), 1); eq(seen(bm, "Los" .. i), 1) end
        eq(next(a.D().outbox), nil)
    end)

    test("Allianz-Chat: fällt der Relay aus, stellt der zweite zu", function()
        local w, a, b, am = chatting()
        ok(a.G.AddRelay("Anna")); w:Run(700)
        b.online = false; w:Run(300)
        ok(a.C.Say("wichtig")); w:Run(20)
        eq(next(am.D().outbox) ~= nil, true)
        a.online = false; b.online = true; w:Run(1500)
        eq(seen(b, "wichtig"), 1); eq(next(am.D().outbox), nil)
        a.online = true; w:Run(900)
        eq(seen(b, "wichtig"), 1, "nicht doppelt"); eq(next(a.D().outbox), nil)
    end)

    test("Allianz-Chat: zugestellt ist zugestellt, auch beim zweiten Relay", function()
        local w, a, _, am = chatting()
        ok(a.G.AddRelay("Anna")); w:Run(60)
        ok(a.C.Say("eins")); w:Deliver()
        eq(next(am.D().outbox) ~= nil, true)
        w:Run(40); eq(next(am.D().outbox), nil)
    end)

    test("Allianz-Chat: nichts wird an eine dritte Gilde weitergereicht", function()
        local w, a, b = chatting()
        local c = w:Add("Cora", "Chor", true)
        ok(a.G.Invite("Cora")); w:Run(30); ok(c.G.Accept()); w:Run(30); ok(a.G.Confirm()); w:Run(120)
        ok(b.C.Say("nur fuer A")); w:Run(60)
        eq(seen(a, "nur fuer A"), 1); eq(seen(c, "nur fuer A"), 0)
        ok(a.C.Say("an alle")); w:Run(60)
        eq(seen(b, "an alle"), 1); eq(seen(c, "an alle"), 1)
    end)

    test("Allianz-Chat: Fälschungen werden verworfen", function()
        local w, a, b, am, bm = chatting()
        local x = w:Add("Xaver", "Xen", true)
        local now = math.floor(GetServerTime())
        x.N.Send("Adele", "MSG", a.D().alliance.id, { x.A.NewId(), now, "Bofi", "fremd" })
        -- Mitglied gibt sich als anderes aus, oder eine Nachricht der Partnergilde vor
        am.ns.Queue("GAM", nil, am.A.NewId(), gid(a), now, "Adele", "falsch")
        am.ns.Queue("GAM", nil, am.A.NewId(), gid(b), now, "Bofi", "falsch")
        -- Relay der Partnergilde mit unbrauchbaren Werten
        for _, f in ipairs({ { "x", now, "Bofi", "kaputt" }, { b.A.NewId(), now - 90000, "Bofi", "kaputt" },
            { b.A.NewId(), now, "Bo|Hx", "kaputt" }, { b.A.NewId(), now, "Bofi", "" }, {} }) do b.N.Send("Adele", "MSG", b.D().alliance.id, f) end
        w:Run(60)
        eq(table.concat(a.chat), ""); eq(table.concat(am.chat), ""); eq(next(a.D().outbox), nil)
        -- weitergeleitet (FWD)
        a.ns.Forwarded = "Nina"; a.on.GAM(table.concat({ am.A.NewId(), gid(a), now, "Anna", "umweg" }, SEP), "Anna"); a.ns.Forwarded = nil
        eq(#a.chat, 0)
        -- übergroßer Text wird gekürzt, Codes fallen weg
        b.N.Send("Adele", "MSG", b.D().alliance.id, { b.A.NewId(), math.floor(GetServerTime()), "Bofi", "|Hitem:1|h[Boese]|h" .. ("z"):rep(600) })
        w:Run(30)
        eq(#a.chat, 1); eq(a.D().chat[1].text:find("|", 1, true), nil); eq(#a.D().chat[1].text <= 200, true); eq(a.D().chat[1].owner, gid(b))
    end)

    test("Allianz-Chat: Hinweise, Grenzen, gesperrt, stumm", function()
        local w, a, b, am = chatting()
        eq(am.C.Say("  "), nil)
        am.locked = true; eq(am.C.Say("x"), nil); am.locked = false
        a.online = false; eq(am.C.Say("x"), nil, "kein Relay online"); a.online = true
        for i = 1, 5 do ok(am.C.Say("f" .. i)) end
        eq(am.C.Say("f6"), nil, "Flut"); w:Run(60)
        eq(#b.chat, 5)
        local old = GuildPrideDB.allianceChatMuted
        b.C.ToggleMute()
        local ok1, err = pcall(function()
            ok(a.C.Say("leise")); w:Run(30)
        end)
        GuildPrideDB.allianceChatMuted = old
        ok(ok1, err)
        eq(seen(b, "leise"), 0); eq(b.D().chat[#b.D().chat].text, "leise")
        a.ns.Block.IsBlocked = function() return {} end
        ok(b.C.Say("Gesperrter")); w:Run(30); eq(seen(a, "Gesperrter"), 0); eq(seen(am, "Gesperrter"), 1)
        for i = 1, 230 do b.D().chat[i] = { id = "alt", owner = "alt", t = 1, by = "Bofi", text = "alt" } end
        ok(b.C.Say("neu")); eq(#b.D().chat, 200)
    end)

    test("Allianz-Chat: abgeschaltet oder Allianz verlassen: nichts mehr", function()
        local w, a, b, am = chatting()
        am.enabled = false
        am.on.GAM(table.concat({ a.A.NewId(), gid(a), math.floor(GetServerTime()), "Adele", "aus" }, SEP), "Adele"); eq(#am.chat, 0)
        ok(a.C.Say("weg")); ok(a.G.Leave()); w:Run(60)
        eq(next(a.D().outbox), nil); eq(#a.D().chat, 0); eq(a.C.Say("x"), nil)
        eq(b.C.Say("y"), nil, "B ist mit niemandem mehr verbunden")
    end)

    test("Allianz-Chat: Befehle", function()
        local _, a = connected()
        a.G.Command("chat"); eq(said(a, "Noch keine"), true)
        a.G.Command("chat an"); eq(a.D().me.shares.chat, true)
        a.C.Say("eins"); local n = #a.chat; a.G.Command("chat"); eq(#a.chat, n + 1)
        a.G.Command("CHAT AUS"); eq(a.D().me.shares.chat, false)
    end)

    -------------------------------------------------------------- Events
    local function soon() return math.floor(GetServerTime()) + 86400 * 2 end
    local function planning()
        local w, a, b, am, bm = connected()
        for _, c in ipairs({ a, b }) do ok(c.G.SetShare("events", true)); ok(c.G.SetShare("signups", true)) end
        w:Run(90)
        return w, a, b, am, bm
    end
    local function make(c, title)
        local good, id = c.E.Create(soon(), title or "Raid", "Treff am Tor")
        ok(good, id)
        return id
    end
    local function sign(c, id, name) return (c.D().signups[id] or {})[name or c.name] end

    test("Allianz-Event: anlegen, alle in beiden Gilden sehen es", function()
        local w, a, b, am, bm = planning()
        local id = make(a, "Ra|cffff0000id"); w:Run(40)
        for _, c in ipairs({ a, b, am, bm }) do
            local e = c.D().events[id]
            eq(e ~= nil, true, c.name); eq(e.title, "Racffff0000id"); eq(e.desc, "Treff am Tor"); eq(e.owner, gid(a)); eq(#c.E.List(), 1)
        end
        eq(said(bm, "Neues Allianz-Event"), true); eq(said(a, "Neues Allianz-Event"), false)
    end)

    test("Allianz-Event: Anmeldung mit Rolle, ändern und absagen", function()
        local w, a, b, am, bm = planning()
        local id = make(a); w:Run(40)
        ok(bm.E.SignUp(id, "yes", "TANK")); ok(am.E.SignUp(id, "maybe", "HEALER")); w:Run(40)
        for _, c in ipairs({ a, b, am, bm }) do
            eq(sign(c, id, "Bert").s, "yes", c.name); eq(sign(c, id, "Bert").r, "TANK"); eq(sign(c, id, "Bert").owner, gid(b))
            eq(sign(c, id, "Anna").s, "maybe"); eq(sign(c, id, "Anna").owner, gid(a))
        end
        eq(said(a, "Bert <Baeren>"), true, "der Ersteller erfährt es")
        ok(bm.E.SignUp(id, "yes")); eq(sign(bm, id).r, "TANK", "Rolle bleibt")
        ok(bm.E.SignUp(id, "no", "TANK")); w:Run(40)
        eq(sign(a, id, "Bert").s, "no"); eq(sign(a, id, "Bert").r, nil)
        local s = am.E.Signups(id)
        eq(#s.yes, 0); eq(#s.maybe, 1); eq(s.no[1].guild, "Baeren")
        eq(bm.E.SignUp(id, "immer"), nil); eq(bm.E.SignUp("xxxxxxxxx", "yes"), nil); eq(bm.E.SignUp(nil, "yes"), nil)
    end)

    test("Allianz-Event: ändern und löschen, nur durch Offiziere der eigenen Gilde", function()
        local w, a, b, am = planning()
        local id = make(a); w:Run(40)
        ok(b.E.SignUp(id, "yes", "HEALER")); w:Run(20)
        eq(am.E.Create(soon(), "x"), nil); eq(am.E.Delete(id), nil); eq(am.E.Edit(id, soon(), "x"), nil)
        eq(b.E.Delete(id), nil); eq(b.E.Edit(id, soon(), "x"), nil)
        ok(a.E.Edit(id, soon() + 3600, "Neuer Titel")); w:Run(40)
        eq(b.D().events[id].title, "Neuer Titel"); eq(b.D().events[id].desc, "Treff am Tor"); eq(sign(a, id, "Bofi").s, "yes", "Anmeldung bleibt")
        ok(a.E.Delete(id)); w:Run(40)
        for _, c in ipairs({ a, b, am }) do eq(#c.E.List(), 0, c.name); eq(c.D().events[id].deleted, true) end
        eq(said(b, "abgesagt"), true)
        eq(b.E.SignUp(id, "yes"), nil)
    end)

    test("Allianz-Event: ab Werk aus, Freigaben wirken getrennt", function()
        local w, a, b, am, bm = connected()
        eq(a.E.Create(soon(), "x"), nil)
        ok(a.G.SetShare("events", true)); w:Run(10)
        local id = make(a); w:Run(40)
        eq(#b.E.List(), 1, "Ankommendes wird gezeigt")
        eq(bm.E.SignUp(id, "yes"), nil, "B gibt Anmeldungen nicht frei")
        -- ein verändertes Addon versucht es trotzdem
        bm.ns.Queue("GAS", nil, gid(bm), id, ("Bert,y,T,%d"):format(GetServerTime())); w:Run(60)
        eq(sign(a, id, "Bert"), nil)
        ok(am.E.SignUp(id, "yes"), "beim eigenen Event geht es"); w:Run(60)
        eq(sign(a, id, "Anna").s, "yes"); eq(sign(b, id, "Anna"), nil, "aber es bleibt in der Gilde")
        ok(a.G.SetShare("signups", true)); w:Run(60)
        eq(sign(b, id, "Anna").s, "yes", "nachgereicht")
        ok(a.G.SetShare("events", false)); ok(a.E.Edit(id, soon(), "intern")); w:Run(700)
        eq(b.D().events[id].title, "Raid")
    end)

    test("Allianz-Event: Abgleich nach einer Pause", function()
        local w, a, b, am, bm = planning()
        local gone, kept = make(a, "Faellt aus"), make(a, "Bleibt"); w:Run(40)
        ok(bm.E.SignUp(kept, "maybe")); w:Run(40)
        b.online, bm.online = false, false
        w:Run(400)
        ok(a.E.Delete(gone)); ok(a.E.Edit(kept, soon(), "Geaendert"))
        local new = make(a, "Neu")
        w:Run(10); ok(am.E.SignUp(new, "yes", "TANK")); w:Run(60)
        b.online = true
        w:Run(900)
        eq(b.D().events[gone].deleted, true); eq(b.D().events[kept].title, "Geaendert"); eq(b.D().events[new].title, "Neu")
        eq(sign(b, new, "Anna").r, "TANK"); eq(sign(b, kept, "Bert").s, "maybe")
        -- das einfache Mitglied kommt später und fragt nach
        bm.online = true; bm.E.Ask(); w:Run(60)
        eq(bm.D().events[gone].deleted, true); eq(bm.D().events[new].title, "Neu"); eq(sign(bm, new, "Anna").r, "TANK")
    end)

    test("Allianz-Event: wer sich verbindet, bekommt gleich alles", function()
        local w, a, b = planning()
        b.online = false; w:Run(400)
        local id = make(a); w:Run(5)
        b.online = true
        local n = 0
        repeat w:Run(6); n = n + 1 until a.N.IsOnline(gid(b)) or n > 150
        w:Run(48)
        eq(b.D().events[id] ~= nil, true)
    end)

    test("Allianz-Event: gleicher Stand überträgt nichts", function()
        local w, a, b = planning()
        for i = 1, 4 do local id = make(a, "E" .. i); w:Run(10); ok(b.E.SignUp(id, "yes")) end
        w:Run(2000)
        local from, n, all = #w.sent, 0, 0
        w:Run(3000)
        for i = from + 1, #w.sent do
            local kind = w.sent[i].msg:match("^%d" .. SEP .. "(%u+)")
            if kind == "EVT" or kind == "SGN" or kind == "IDX" then n = n + 1 elseif kind == "DIG" then all = all + 1 end
        end
        eq(n, 0); eq(all > 0 and all <= 14, true, "Prüfwerte: " .. all)
        -- eine Änderung überträgt nur sie
        from = #w.sent
        ok(a.E.Edit(a.E.List()[1].id, soon(), "anders")); w:Run(1500)
        n = 0
        for i = from + 1, #w.sent do if w.sent[i].msg:find(SEP .. "EVT" .. SEP, 1, true) then n = n + 1 end end
        eq(n, 1)
    end)

    test("Allianz-Event: verlorene und doppelte Nachrichten heilen von selbst", function()
        local w, a, b, _, bm = planning()
        local n = 0
        w.double = true
        w.drop = function(m) if not m.msg then return false end n = n + 1; return n % 3 == 0 end
        local id = make(a, "Wackelig"); ok(a.E.SignUp(id, "yes")); w:Run(1500)
        ok(bm.E.SignUp(id, "yes", "HEALER")); w:Run(1500)
        eq(b.D().events[id].title, "Wackelig"); eq(sign(b, id, "Adele").s, "yes"); eq(sign(a, id, "Bert").r, "HEALER")
    end)

    test("Allianz-Event: war kein Relay da, holt er es nach", function()
        local w, a, b, am = planning()
        local id = make(a); w:Run(40)
        a.online = false
        ok(am.E.SignUp(id, "yes", "TANK")); w:Run(30)
        eq(sign(b, id, "Anna"), nil)
        a.online = true; a.E.Ask(); w:Run(900)
        eq(sign(a, id, "Anna").s, "yes"); eq(sign(b, id, "Anna").s, "yes")
    end)

    test("Allianz-Event: viele Anmeldungen kommen alle an", function()
        local w, a, b, am = planning()
        local id = make(a); w:Run(40)
        local ver, names = math.floor(GetServerTime()), {}
        for i = 1, 60 do
            local x = "Spielername" .. i
            w:Add(x, "Adler"); names[i] = x
            a.D().signups[id] = a.D().signups[id] or {}
            a.D().signups[id][x] = { owner = gid(a), ver = ver, s = "yes", r = "DAMAGER" }
        end
        am.E.Ask(); w:Run(1500)
        eq(#b.E.Signups(id).yes, 60); eq(#am.E.Signups(id).yes, 60)
    end)

    test("Allianz-Event: drei Gilden, jede schickt nur Eigenes", function()
        local w, a, b = planning()
        local c = w:Add("Cora", "Chor", true)
        ok(a.G.Invite("Cora")); w:Run(30); ok(c.G.Accept()); w:Run(30); ok(a.G.Confirm()); w:Run(120)
        ok(c.G.SetShare("signups", true)); w:Run(20)
        local ida, idb = make(a, "VonA"), make(b, "VonB"); w:Run(60)
        eq(c.D().events[ida].title, "VonA"); eq(c.D().events[idb], nil, "B und C sind nicht verbunden")
        ok(c.E.SignUp(ida, "yes")); w:Run(60)
        eq(sign(a, ida, "Cora").s, "yes"); eq(sign(b, ida, "Cora"), nil)
        -- C fragt A nach Events und Anmeldungen von B: A gibt sie nicht heraus
        ok(b.E.SignUp(ida, "yes")); w:Run(40)
        eq(sign(a, ida, "Bofi").s, "yes")
        local from = #w.sent
        c.N.Send("Adele", "GET", a.D().alliance.id, { ida .. ";" .. idb }); w:Run(40)
        local got = 0
        for i = from + 1, #w.sent do
            local m = w.sent[i]
            if m.to == "Cora" then
                got = got + 1
                eq(m.msg:find("VonB", 1, true), nil); eq(m.msg:find("Bofi", 1, true), nil)
            end
        end
        eq(got > 0, true); eq(sign(c, ida, "Bofi"), nil); eq(c.D().events[idb], nil)
    end)

    test("Allianz-Event: Fälschungen werden verworfen", function()
        local w, a, b, am, bm = planning()
        local id, idb = make(a), make(b, "VonB"); w:Run(60)
        local now, all = math.floor(GetServerTime()) + 5, a.D().alliance.id
        W.Advance(10)
        -- die Partnergilde ändert, löscht oder besetzt fremdes
        b.N.Send("Adele", "EVT", all, { id, now, soon(), "Bofi", "gekapert", "", 0 })
        b.N.Send("Adele", "EVT", all, { id, now, soon(), "Bofi", "", "", 1 })
        b.N.Send("Adele", "SGN", all, { id, ("Anna,n,,%d;Bert,x,T,%d;kaputt;Bert,y,T,0"):format(now, now) })
        b.N.Send("Adele", "EVT", all, { "x", now, soon(), "Bofi", "t", "", 0 })
        b.N.Send("Adele", "EVT", all, { b.A.NewId(), now, "", "Bofi", "ohneZeit", "", 0 })
        b.N.Send("Adele", "IDX", all, { "1", id .. ",d,5,0.0;" .. ("!"):rep(50) })
        b.N.Send("Adele", "GET", all, { "nichtda00;" .. idb })
        local x = w:Add("Xaver", "Xen", true)
        x.N.Send("Adele", "EVT", all, { x.A.NewId(), now, soon(), "Xaver", "fremd", "", 0 })
        w:Run(60)
        eq(a.D().events[id].title, "Raid"); eq(a.D().events[id].deleted, nil); eq(a.D().signups[id], nil); eq(#a.E.List(), 2)
        -- in der eigenen Gilde: ein Mitglied gibt sich als Offizier, Relay oder anderer Spieler aus
        local function gae(from, g, eid) a.on.GAE(table.concat({ g, eid, now, soon(), "Adele", "falsch", "", "0" }, SEP), from) end
        gae("Anna", gid(a), id); gae("Anna", gid(b), idb); gae("Bofi", gid(a), id)
        am.on.GAE(table.concat({ "zzzzzzzzz", "zzzzzzzz1", now, soon(), "Adele", "unbekannte Gilde", "", "0" }, SEP), "Adele")
        eq(a.D().events[id].title, "Raid"); eq(a.D().events[idb].title, "VonB"); eq(#am.E.List(), 2)
        a.on.GAS(table.concat({ gid(a), id, ("Adele,n,,%d"):format(now) }, SEP), "Anna")
        a.on.GAS(table.concat({ gid(b), id, ("Bert,n,,%d"):format(now) }, SEP), "Anna")
        a.on.GAS(table.concat({ gid(a), id, ("Bert,n,,%d"):format(now) }, SEP), "Bert")
        am.on.GAS(table.concat({ gid(b), id, ("Anna,n,,%d"):format(now) }, SEP), "Adele")
        eq(am.D().signups[id], nil, "unser Mitglied gehört nie zu einer anderen Gilde")
        eq(a.D().signups[id], nil)
        a.ns.Forwarded = "Nina"; a.on.GAS(table.concat({ gid(a), id, ("Anna,y,T,%d"):format(now) }, SEP), "Anna"); a.ns.Forwarded = nil
        eq(a.D().signups[id], nil)
        eq(bm.D().events[id].title, "Raid")
    end)

    test("Allianz-Event: eine Gilde kann den Speicher nicht füllen", function()
        local w, a, b = planning()
        for i = 1, 60 do b.N.Send("Adele", "EVT", a.D().alliance.id, { b.A.NewId(), math.floor(GetServerTime()), soon(), "Bofi", "Flut" .. i, "", 0 }) end
        w:Run(200)
        eq(#a.E.List() <= 40, true, #a.E.List())
        local good = 0
        for i = 1, 30 do if a.E.Create(soon(), "E" .. i) then good = good + 1 end end
        eq(good, 20)
    end)

    test("Allianz-Event: Trennen und Vergangenes räumt auf", function()
        local w, a, b = planning()
        local id, idb = make(a), make(b, "VonB"); w:Run(60)
        ok(b.E.SignUp(id, "yes")); w:Run(30)
        ok(a.G.Disconnect("Baeren")); w:Run(30)
        eq(#a.E.List(), 1, "nur noch unseres"); eq(#a.E.Signups(id).yes, 0)
        a.E.Clean(); eq(a.D().events[idb], nil); eq(sign(a, id, "Bofi"), nil)
        W.Advance(2 * 86400); eq(#a.E.List(), 1, "läuft gerade"); eq(a.E.SignUp(id, "yes"), nil, "hat begonnen")
        W.Advance(86400); eq(#a.E.List(), 0); eq(a.E.SignUp(id, "yes"), nil)
        W.Advance(8 * 86400); a.E.Clean(); eq(a.D().events[id], nil)
    end)

    test("Allianz-Event: Grabstein verschwindet nach dem Termin", function()
        local w, a = planning()
        local id = make(a); ok(a.E.Delete(id)); w:Run(5)
        a.E.Clean(); eq(a.D().events[id].deleted, true)
        W.Advance(10 * 86400); a.E.Clean(); eq(a.D().events[id], nil)
    end)

    test("Allianz-Event: Erinnerung genau einmal", function()
        local _, a = planning()
        local id = make(a); ok(a.E.SignUp(id, "yes"))
        a.E.Remind(); eq(said(a, "Allianz-Event in"), false)
        W.Advance(86400 * 2 - 600); a.E.Remind(); a.E.Remind()
        local n = 0
        for _, l in ipairs(a.prints) do if l:find("Allianz-Event in", 1, true) then n = n + 1 end end
        eq(n, 1)
    end)

    test("Allianz-Event: Befehle", function()
        local w, a, b, _, bm = planning()
        local d = date("*t", soon())
        local day = ("%02d.%02d.%d"):format(d.day, d.month, d.year)
        a.G.Command("event neu " .. day .. " 20:00 Molten Core"); w:Run(40)
        eq(a.E.List()[1].e.title, "Molten Core")
        eq(date("%H:%M", a.E.List()[1].e.t), "20:00")
        bm.G.Command("event"); eq(said(bm, "Molten Core"), true)
        bm.G.Command("event ja 1 heiler"); w:Run(30)
        local id = a.E.List()[1].id
        eq(sign(a, id, "Bert").r, "HEALER")
        a.G.Command("events 1"); eq(said(a, "Bert <Baeren>"), true)
        a.G.Command("event ändern 1 " .. day .. " 21:30 Spaeter"); w:Run(30); eq(b.E.List()[1].e.title, "Spaeter")
        for _, t in ipairs({ "event neu", "event neu morgen 20 x", "event neu 01.01.2020 20:00 alt", "event ändern", "event ja", "event ja 9", "event 9", "event quatsch", "event löschen 7", "events", "anmeldungen" }) do a.G.Command(t) end
        eq(#a.E.List(), 1)
        a.G.Command("event löschen 1"); w:Run(30); eq(#b.E.List(), 0)
        a.G.Command("events aus"); eq(a.D().me.shares.events, false); a.G.Command("anmeldungen aus"); eq(a.D().me.shares.signups, false)
        bm.G.Command("events an"); eq(said(bm, "Nur Offiziere"), true)
        a.enabled = false; eq(#a.E.List(), 0)
    end)

    -- Fenster und Rückfragen der nachgebauten Spieler wieder entfernen
    for i = #W.frames, frames + 1, -1 do W.frames[i] = nil end
    for k in pairs(StaticPopupDialogs) do StaticPopupDialogs[k] = oldDialogs[k] end
end
