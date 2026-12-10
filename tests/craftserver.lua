-- Tests: serverweite Handwerksanfrage (Crafting/GuildPrideCraftAsk.lua) – aus tests/run.lua
-- Sicherheitsregeln: falscher Absender, zu lange Nachricht, Zeichen, Stempel, Rate, Fremdquelle, Weiterleitung
return function(test, eq, W, ns)
    local Ask, Craft = ns.CraftAsk, ns.Craft
    local SEP = "\031"
    local function msg(kind, ...) return kind .. ":" .. table.concat({ ... }, SEP) end
    local NAMES = { [2660] = "Grober Wetzstein", [3320] = "Kupferkettengürtel", [3115] = "Kupferkettenweste" }

    local saved = {}
    local whispered, printed = {}, {}
    local function setup()
        saved = { ns.PublicChannelId, ns.HAS_PUBLIC_LFG, ns.PUBLIC_VIA_CHAT, ns.IsPublicChannel, ns.QueuePublicTo, C_Spell, ns.Block,
                  ns.Print, GuildPrideDB.craftChars, C_Timer.After }
        ns.HAS_PUBLIC_LFG, ns.PUBLIC_VIA_CHAT = true, false
        ns.PublicChannelId = function() return 7 end
        ns.IsPublicChannel = function(localID) return localID == 7 end
        ns.QueuePublicTo = function(to, kind, ...) whispered[#whispered + 1] = { to = to, kind = kind, args = { ... } } end
        ns.Print = function(s) printed[#printed + 1] = s end
        ns.Block = { IsBlocked = function(n) return n == "Boese Fremdrealm" end }
        C_Spell = { GetSpellName = function(id) return NAMES[id] or ("Rezept" .. id) end }
        -- du kannst Gürtel und Wetzstein, dein Twink die Weste (die verrät eine Antwort an Fremde nie)
        GuildPrideDB.craftChars = { [Craft.Me()] = { known = { [164] = { [2660] = true, [3320] = true } } },
                                    Twinky = { known = { [164] = { [3115] = true } } } }
        GuildPrideDB.craftAskServer, GuildPrideDB.craftAskServerAlways = true, nil
        GuildPrideDB.craftAskPublic, GuildPrideDB.craftAskWish = nil, nil
        Ask.ResetSession()
        wipe(whispered); wipe(printed); W.sent = {}
        W.Advance(120)
    end
    local function teardown()
        ns.PublicChannelId, ns.HAS_PUBLIC_LFG, ns.PUBLIC_VIA_CHAT, ns.IsPublicChannel, ns.QueuePublicTo, C_Spell, ns.Block,
            ns.Print, GuildPrideDB.craftChars, C_Timer.After = unpack(saved, 1, 10)
        GuildPrideDB.craftAskServer, GuildPrideDB.craftAskServerAlways, GuildPrideDB.craftAskPublic, GuildPrideDB.craftAskWish = false, false, nil, nil
        Ask.ResetSession()
    end
    local function run(fn)
        setup()
        local ok, err = pcall(fn)
        teardown()
        if not ok then error(err, 0) end
    end
    local function chan(sender, m) W.Advance(1); W.Fire("CHAT_MSG_ADDON", "GuildPride", m, "CHANNEL", sender, "", 0, 7, "GPLFGF") end
    local function whisper(sender, m) W.Advance(1); W.Fire("CHAT_MSG_ADDON", "GuildPride", m, "WHISPER", sender) end
    local function sentKinds(kind)
        local out = {}
        for _, s in ipairs(W.sent) do if s.kind == kind then out[#out + 1] = s end end
        return out
    end
    local function question(q, stamp) return msg("CXQ", ns.CLIENT_TAG, stamp or W.server, q) end
    local function answer(q, ids, wish, stamp) return msg("CXA", ns.CLIENT_TAG, stamp or W.server, q, ids, wish or "") end

    test("Serverweite Handwerksanfrage: ab Werk aus; Gilde zuerst, erst nach 20 s ohne Antwort an den Server", function()
        eq(ns.DEFAULTS.craftAskServer, false, "Opt-in"); eq(ns.DEFAULTS.craftAskServerAlways, false)
        run(function()
            local timers = {}
            C_Timer.After = function(sec, fn) timers[#timers + 1] = { sec, fn } end
            GuildPrideDB.craftAskServer = false
            eq(Ask.Ask("Kupfer"), true)
            eq(#sentKinds("CWQ"), 1, "Gilde gefragt"); eq(#timers, 0, "ohne Schalter nie an den Server")
            -- Schalter an: Gilde zuerst, Server erst nach 20 s
            GuildPrideDB.craftAskServer = true
            W.Advance(21); W.sent = {}
            eq(Ask.Ask("Kupfer"), true)
            eq(#sentKinds("CWQ"), 1); eq(#sentKinds("CXQ"), 0, "noch nicht serverweit")
            eq(#timers, 1); eq(timers[1][1], Ask.SERVER_WAIT)
            timers[1][2]()
            local q = sentKinds("CXQ")
            eq(#q, 1, "niemand aus der Gilde: Server gefragt"); eq(q[1].target, "@PUBLIC")
            local f = { strsplit(SEP, q[1].msg:match("^CXQ:(.*)$")) }
            eq(f[1], ns.CLIENT_TAG); eq(math.abs(tonumber(f[2]) - W.server) < 1, true); eq(f[3], "Kupfer"); eq(#f, 3, "nur Kennung, Zeit, Frage")
            -- Antwort aus der Gilde: kein Server
            W.Advance(61); W.sent = {}; timers = {}
            Ask.Ask("Wetzstein")
            W.Receive("Anna", msg("CWA", "Wetzstein", "Anna", 2660))
            timers[1][2]()
            eq(#sentKinds("CXQ"), 0, "Gilde hat geantwortet")
            -- „immer auch serverweit“: sofort, aber höchstens einmal pro Minute
            GuildPrideDB.craftAskServerAlways = true
            W.Advance(61); W.sent = {}
            Ask.Ask("Gürtel")
            eq(#sentKinds("CWQ"), 1); eq(#sentKinds("CXQ"), 1, "gleich serverweit")
            W.Advance(21)
            Ask.Ask("Weste")
            eq(#sentKinds("CXQ"), 1, "eine Anfrage je Minute")
            -- Classic-Weg (Chatnachricht) oder ohne offenen Kanal: nie serverweit
            W.Advance(61); W.sent = {}
            ns.PUBLIC_VIA_CHAT = true
            Ask.Ask("Weste"); eq(#sentKinds("CXQ"), 0, "Chat-Weg")
            ns.PUBLIC_VIA_CHAT = false; ns.PublicChannelId = function() return nil end
            W.Advance(61); Ask.Ask("Weste"); eq(#sentKinds("CXQ"), 0, "kein Kanal")
        end)
    end)

    test("Serverweite Handwerksanfrage: Antworten nur mit Schalter, nur der eingeloggte Charakter, gebündelt und begrenzt", function()
        run(function()
            local timers = {}
            C_Timer.After = function(sec, fn) timers[#timers + 1] = { sec, fn } end
            GuildPrideDB.craftAskWish = "Trinkgeld |cffff0000 1g|r"
            eq(#Ask.MyMatches("kupfer", true, 3), 1, "eigenes Rezept gefunden")
            eq(ns.IsPublicChannel(7), true)
            chan("Fremd Fremdrealm", question("kupfer"))
            eq(#timers, 1, "gebündelt: eine geplante Antwort"); eq(timers[1][1] <= 10, true)
            timers[1][2]()
            eq(#whispered, 1); local w = whispered[1]
            eq(w.to, "Fremd Fremdrealm"); eq(w.kind, "CXA")
            eq(#w.args, 5, "Kennung, Zeit, Frage, Rezepte, Wunsch – keine Gilde, kein Account")
            eq(w.args[3], "kupfer"); eq(w.args[4], "3320", "nur der eingeloggte Charakter, nicht der Twink")
            eq(w.args[5]:find("|", 1, true), nil, "Wunsch ohne Codes"); eq(#w.args[5] <= Ask.WISH_MAX, true)
            for _, a in ipairs(w.args) do eq(tostring(a):find("Testgilde", 1, true), nil, "kein Gildenname") end
            -- derselbe Fragende innerhalb einer Minute: keine zweite Antwort
            timers = {}
            chan("Fremd Fremdrealm", question("wetzstein"))
            eq(#timers, 0, "eine Frage je Spieler und Minute")
            -- viele Fremde auf einmal: höchstens 5 Antworten in einem Bündel
            for i = 1, 8 do chan("Viele" .. i .. " Fremdrealm", question("kupfer")) end
            eq(#timers, 1, "ein Bündel"); wipe(whispered)
            timers[1][2]()
            eq(#whispered, 5, "Bündel begrenzt")
            -- ohne eigenen Schalter: nie antworten
            GuildPrideDB.craftAskServer = false; timers = {}; wipe(whispered)
            chan("Neu Fremdrealm", question("kupfer"))
            eq(#timers, 0, "ohne Schalter keine Antwort")
            -- kein passendes Rezept: nichts
            GuildPrideDB.craftAskServer = true
            chan("Neu2 Fremdrealm", question("mithril"))
            eq(#timers, 0)
        end)
    end)

    test("Serverweite Handwerksanfrage: falscher Absender, Länge, Zeichen, Stempel und Weg werden verworfen", function()
        run(function()
            local A = ns.OnCraftAskPublic
            local good = question("kupfer")
            eq(A(good, "Ok Fremdrealm", "CHANNEL"), true, "gültig")
            eq(A(good, "Bo|cff Fremdrealm", "CHANNEL"), false, "Name mit Code")
            eq(A(good, "Zwei  Worte", "CHANNEL"), false, "Name mit doppeltem Leerzeichen")
            eq(A(good, " Vorne Leer", "CHANNEL"), false, "Leerzeichen vorn")
            eq(A(good, "Komma,Name", "CHANNEL"), false, "Komma")
            eq(A(good, ("x"):rep(61), "CHANNEL"), false, "Name zu lang")
            eq(A(good, Craft.Me(), "CHANNEL"), false, "du selbst")
            eq(A(good, "Anna", "CHANNEL"), false, "Gildenmitglied fragt über die Gilde")
            eq(A(good, "Boese Fremdrealm", "CHANNEL"), false, "Blockliste")
            eq(A(question(("k"):rep(30) .. ("u"):rep(200)), "Lang Fremdrealm", "CHANNEL"), false, "zu lang")
            eq(A(question("ku|cffff0000pfer"), "Code Fremdrealm", "CHANNEL"), false, "Farbcode")
            eq(A(question("ku\npfer"), "Zeile Fremdrealm", "CHANNEL"), false, "Steuerzeichen")
            eq(A(msg("CXQ", "R", W.server, "kupfer"), "Retail Fremdrealm", "CHANNEL"), false, "andere Spielversion")
            eq(A(question("kupfer", W.server - 1000), "Alt Fremdrealm", "CHANNEL"), false, "alter Stempel")
            eq(A(question("kupfer", "abc"), "Kaputt Fremdrealm", "CHANNEL"), false, "kein Stempel")
            eq(A(question("ku"), "Kurz Fremdrealm", "CHANNEL"), false, "Frage zu kurz")
            eq(A(good .. SEP .. "x", "Mehr Fremdrealm", "CHANNEL"), false, "zusätzliches Feld")
            eq(A(good, "Weg Fremdrealm", "WHISPER"), false, "Frage nur im offenen Kanal")
            eq(A(answer("kupfer", "3320"), "Weg2 Fremdrealm", "CHANNEL"), false, "Antwort nur per Flüstern")
            eq(A("CXZ:" .. ns.CLIENT_TAG, "Art Fremdrealm", "CHANNEL"), false, "unbekannte Art")
            -- Rate: derselbe Fremde nur einmal je Minute
            eq(A(question("wetzstein"), "Ok Fremdrealm", "CHANNEL"), false, "zweite Frage in der Minute")
            W.Advance(61)
            eq(A(question("wetzstein"), "Ok Fremdrealm", "CHANNEL"), true, "nach einer Minute wieder")
        end)
    end)

    test("Serverweite Handwerksanfrage: Antworten nur zur eigenen offenen Frage, nie weitergeleitet, begrenzt", function()
        run(function()
            local A = ns.OnCraftAskPublic
            -- nicht gefragt: Fremdquelle
            whisper("Fremd Fremdrealm", answer("kupfer", "3320"))
            eq(#Ask.ServerAnswers(), 0, "ohne eigene Frage nichts")
            eq(Ask.AskServer("Kupfer"), true)
            eq(ns.OnCraftAskPublic(answer("Kupfer", "3320", "|cffffd100Mats|r"), "Code Fremdrealm", "WHISPER"), false, "Wunsch mit Code")
            whisper("Fremd Fremdrealm", answer("Kupfer", "3320,3115", "Mats bitte, Trinkgeld 1g und noch viel mehr~"))
            local list = Ask.FindServer("")
            eq(#list, 2, "zwei Rezepte gemerkt"); eq(list[1].who, "Fremd Fremdrealm")
            local wish = list[1].wish
            eq(wish:find("|", 1, true), nil, "Wunsch bereinigt"); eq(#wish <= Ask.WISH_MAX, true, "Wunsch kurz: " .. wish)
            eq(#printed > 0 and printed[#printed]:find("Fremd", 1, true) ~= nil, true, "Hinweis im Chat")
            eq(A(answer("kupfer", "3320"), "Fremd Fremdrealm", "WHISPER"), false, "je Fremdem eine Antwort")
            eq(A(answer("mithril", "3320"), "Anders Fremdrealm", "WHISPER"), false, "andere Frage")
            eq(A(answer("kupfer", "abc"), "Zahl Fremdrealm", "WHISPER"), false, "keine Zahl")
            eq(A(answer("kupfer", "1,2,3,4"), "Viel Fremdrealm", "WHISPER"), false, "zu viele Rezepte")
            eq(A(answer("kupfer", "0"), "Null Fremdrealm", "WHISPER"), false, "ungültiges Rezept")
            eq(A(answer("kupfer", ""), "Leer Fremdrealm", "WHISPER"), false, "kein Rezept")
            eq(A(answer("kupfer", "3320", "Gold", W.server - 1000), "Alt2 Fremdrealm", "WHISPER"), false, "alter Stempel")
            -- weitergeleitet (FWD über die Gilde) oder über die Gilde statt per Flüstern: nie angenommen
            W.Receive("Bert", msg("FWD", "Weiter Fremdrealm", "7", answer("kupfer", "2660")))
            W.Receive("Bert", answer("kupfer", "2660"))
            for _, a in ipairs(Ask.ServerAnswers()) do
                eq(a.who ~= "Weiter Fremdrealm" and a.who ~= "Bert", true, "weitergeleitet oder Gilde: " .. tostring(a.who))
            end
            -- höchstens SERVER_PER_Q Antworten je Frage
            for i = 1, 20 do A(answer("kupfer", "2660"), "Antw" .. i .. " Fremdrealm", "WHISPER") end
            local who = {}
            for _, a in ipairs(Ask.ServerAnswers()) do who[a.who] = true end
            local n = 0
            for _ in pairs(who) do n = n + 1 end
            eq(n, Ask.SERVER_PER_Q, "Antworten je Frage begrenzt")
            eq(#Ask.ServerAnswers() <= Ask.SERVER_KEEP, true, "Speicher begrenzt")
            -- Fenster: als „vom Server“ markiert, Klick flüstert nur an (kein Gildenauftrag)
            local lines = ns.CraftWindow.GuildLines("")
            local row
            for _, l in ipairs(lines) do if l.row and l.row.server then row = l end end
            eq(row ~= nil, true, "Zeile vom Server"); eq(row.text:find(ns.L["Vom Server"], 1, true) ~= nil, true)
            -- Frage abgelaufen
            W.Advance(181)
            eq(A(answer("kupfer", "2660"), "Spaet Fremdrealm", "WHISPER"), false, "nach 3 Minuten nichts mehr")
            -- nach einem Tag vergessen
            W.Advance(86401)
            eq(#Ask.ServerAnswers(), 0, "nach einem Tag weg")
        end)
    end)

    test("Serverweite Handwerksanfrage: Wunsch kurz, ohne Codes, UTF-8 heil; /gp wunschtext; Selbsttest", function()
        run(function()
            eq(Ask.CleanWish(("ä"):rep(20)), ("ä"):rep(12), "nicht mitten im Zeichen abgeschnitten")
            eq(Ask.CleanWish("|cffff0000Rot|r~\031x"), "cffff0000Rot r x")
            eq(Ask.CleanWish(nil), "")
            eq(ns.RunCommand("wunschtext Trinkgeld 1g"), true)
            eq(GuildPrideDB.craftAskWish, "Trinkgeld 1g")
            ns.RunCommand("wunschtext")
            eq(GuildPrideDB.craftAskWish, "Trinkgeld 1g", "ohne Text nur zeigen")
            ns.RunCommand("wunschtext aus")
            eq(GuildPrideDB.craftAskWish, nil)
            local ST = ns.SelfTest or { OK = "ok", MISSING = "missing", UNSURE = "unsure" }
            local had, send = ns.SelfTest, C_ChatInfo.SendAddonMessage
            ns.SelfTest = ST
            C_ChatInfo.SendAddonMessage = function() error("Selbsttest sendet nie") end
            local s = Ask.SelfCheck(); eq(s, ST.OK)
            ns.PublicChannelId = function() return nil end
            s = Ask.SelfCheck(); eq(s, ST.UNSURE, "Kanal fehlt")
            ns.PUBLIC_VIA_CHAT = true
            s = Ask.SelfCheck(); eq(s, ST.MISSING, "Chat-Weg")
            C_ChatInfo.SendAddonMessage = nil
            s = Ask.SelfCheck(); eq(s, ST.MISSING, "ohne SendAddonMessage")
            ns.SelfTest, C_ChatInfo.SendAddonMessage = had, send
        end)
    end)
end
