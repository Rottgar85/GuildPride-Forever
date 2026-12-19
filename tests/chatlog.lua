-- Tests: Chatverlauf zum Kopieren (Comfort/GuildPrideChatLog.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    if not ns.ChatLog then W.Load("GuildPrideChatLog.lua") end
    if not ns.PlainText then
        ns.GoldFrame = ns.GoldFrame or function() end
        ns.NewScroll = ns.NewScroll or function(p) return CreateFrame("ScrollFrame", nil, p) end
        W.Load("GuildPrideCopy.lua")
    end
    local C = ns.ChatLog
    local function Count() return #C.List() end
    local function Last() return C.List()[Count()] end
    local function Reset(opts)
        C.Clear()
        GuildPrideDB.chatHistory = nil
        GuildPrideDB.chatLog, GuildPrideDB.chatLogKeep, GuildPrideDB.chatLogWhisper = true, true, false
        for k, v in pairs(opts or {}) do GuildPrideDB[k] = v end
    end

    test("Chatverlauf: Webadressen werden anklickbar, vorhandene Links und der übrige Text bleiben", function()
        local item = "|cff0070dd|Hitem:1:0|h[www.Schwert.de]|h|r"
        local out = C.Linkify("Schau (https://example.org/a?b=1%20c) und " .. item .. " an.")
        eq(out:find("|Haddon:GuildPride:url:https://example.org/a?b=1%20c|h", 1, true) ~= nil, true)
        eq(out:find(item, 1, true) ~= nil, true, "Itemlink unverändert")
        eq(ns.PlainText(out), "Schau (https://example.org/a?b=1%20c) und [www.Schwert.de] an.")
        eq(C.Linkify("kein Link hier"), "kein Link hier")
        eq(select(2, C.Linkify("www.a.de, www.a.de"):gsub("|Haddon", "")), 2, "zweimal dieselbe Adresse")
    end)

    test("Chatverlauf: merkt Nachrichten mit Art, Schalter aus merkt nichts", function()
        Reset()
        W.Fire("CHAT_MSG_GUILD", "Hallo", "Anna"); eq(Last().text, "Hallo"); eq(Last().who, "Anna"); eq(Last().k, "guild")
        W.Fire("CHAT_MSG_WHISPER_INFORM", "na", "Bert"); eq(Last().k, "whisper"); eq(Last().out, true)
        local n = Count()
        GuildPrideDB.chatLog = false; W.Fire("CHAT_MSG_GUILD", "x", "Anna"); eq(Count(), n)
    end)

    test("Chatverlauf: geschützte Nachrichten und GuildPride-Kanäle kommen nicht hinein", function()
        Reset()
        local old = ns.IsSecret
        local oldG = rawget(_G, "issecretvalue")
        issecretvalue = function(v) return v == "geheim" end
        W.Fire("CHAT_MSG_PARTY", "geheim", "Anna"); W.Fire("CHAT_MSG_PARTY", "offen", "geheim")
        rawset(_G, "issecretvalue", oldG); ns.IsSecret = old
        eq(Count(), 0)
        W.Fire("CHAT_MSG_CHANNEL", "GPV1", "Anna", "", "5. " .. ns.AH.CHANNEL, "", "", 0, 5, ns.AH.CHANNEL); eq(Count(), 0)
        W.Fire("CHAT_MSG_CHANNEL", "wts", "Anna", "", "2. Handel", "", "", 0, 2, "Handel"); eq(Count(), 1)
        eq(C.Plain(Last()):find("[Handel] Anna: wts", 1, true) ~= nil, true)
    end)

    test("Chatverlauf: „kein Spieler online“ kommt nicht hinein, andere Systemmeldungen schon", function()
        Reset()
        local old = rawget(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S")
        ERR_CHAT_PLAYER_NOT_FOUND_S = "Momentan ist kein Spieler mit dem Namen '%s' online."
        -- die echte Funktion aus der Netzdatei, in einer eigenen ns-Hülle geladen
        local cns, oldFn = setmetatable({}, { __index = ns }), rawget(ns, "NotFoundName")
        assert(pcall(assert(loadfile("Net/GuildPrideChannel.lua")), "GuildPrideForever", cns))
        ns.NotFoundName = rawget(cns, "NotFoundName")
        eq(ns.NotFoundName("Momentan ist kein Spieler mit dem Namen 'Max Muster' online."), "Max Muster")
        W.Fire("CHAT_MSG_SYSTEM", "Momentan ist kein Spieler mit dem Namen 'Max Muster' online.")
        W.Fire("CHAT_MSG_SYSTEM", "Max Muster ist jetzt online.")
        rawset(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S", old); ns.NotFoundName = oldFn
        eq(Count(), 1); eq(Last().text, "Max Muster ist jetzt online.")
    end)

    test("Chatverlauf: Filter und Suche", function()
        Reset()
        W.Fire("CHAT_MSG_GUILD", "Wer kommt nach Todesminen?", "Anna")
        W.Fire("CHAT_MSG_RAID", "los", "Bert"); W.Fire("CHAT_MSG_SYSTEM", "Todesminen-Gruppe voll")
        eq(#C.Filter("all", ""), 3); eq(#C.Filter("guild", ""), 1); eq(#C.Filter("group", ""), 1)
        eq(#C.Filter("all", "TODESMINEN"), 2); eq(#C.Filter("guild", "bert"), 0); eq(#C.Filter("all", "bert"), 1, "auch Namen")
        eq(#C.Filter("all", "%d["), 0, "Sonderzeichen sind Text")
    end)

    test("Chatverlauf: nach dem Ausloggen nur Erlaubtes speichern, Flüstern nur mit Schalter", function()
        Reset()
        local M = ns.Messenger   -- das Messenger-Fenster ist hier nur nachgebaut
        local oldRefresh = M and M.Refresh
        if M then M.Refresh = function() end end
        W.Fire("CHAT_MSG_GUILD", "bleibt", "Anna"); W.Fire("CHAT_MSG_WHISPER", "privat", "Bert")
        W.Fire("CHAT_MSG_SYSTEM", "Meldung"); W.Fire("CHAT_MSG_BN_WHISPER", "echt", "|Kq1|k")
        if M then M.Refresh = oldRefresh end
        C.Save()
        local s = GuildPrideDB.chatHistory[ns.Me()]
        eq(#s, 1); eq(s[1].text, "bleibt")
        GuildPrideDB.chatLogWhisper = true; C.Save(); eq(#GuildPrideDB.chatHistory[ns.Me()], 2, "BNet nie: der Name gilt nur bis zum Ausloggen")
        C.Clear(); C.Load(); eq(Count(), 2); eq(C.List()[1].text, "bleibt")
        GuildPrideDB.chatLogKeep = false; C.Save(); eq(GuildPrideDB.chatHistory, nil, "Schalter aus löscht")
        eq(ns.Cleanup.RELEARN.chatHistory, true, "nie in die Datensicherung")
    end)

    test("Chatverlauf: Altes und zu viel fällt weg, kaputte Daten stören nicht", function()
        Reset()
        local now = GetServerTime()
        GuildPrideDB.chatHistory = { [ns.Me()] = { { t = now - 8 * 86400, k = "guild", who = "A", text = "alt" }, "kaputt", { t = "x" },
            { t = now - 60, k = "guild", who = "A", text = "neu" } }, Twink = { { t = now - 9 * 86400, k = "guild", text = "alt" } } }
        W.Fire("CHAT_MSG_GUILD", "danach", "Anna")
        C.Load(); eq(Count(), 2); eq(C.List()[1].text, "neu", "Gespeichertes steht vor Neuem")
        eq(GuildPrideDB.chatHistory.Twink, nil, "Twink ohne frische Zeilen")
        for i = 1, 1200 do W.Fire("CHAT_MSG_GUILD", "n" .. i, "Anna") end
        eq(Count() <= 1000, true); eq(Last().text, "n1200")
        C.Save(); eq(#GuildPrideDB.chatHistory[ns.Me()], 300)
        Reset()
    end)

    test("Chatverlauf: Klick auf Adresse und Uhrzeit öffnet das Kopierfenster", function()
        Reset()
        local old, head, got = ns.ShowCopy, nil, nil
        ns.ShowCopy = function(h, t) head, got = h, t end
        W.Fire("CHAT_MSG_GUILD", "siehe www.example.org", "Anna")
        C.Click("addon:GuildPride:url:www.example.org"); eq(got, "www.example.org"); eq(type(head), "string")
        C.Click("addon:GuildPride:line:" .. Last().id); eq(got:find("Anna: siehe www.example.org", 1, true) ~= nil, true)
        ns.ShowCopy = old
        Reset()
    end)
end
