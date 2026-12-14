-- Tests: Sendewarteschlange hat eine Obergrenze (Net/GuildPrideChannel.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    test("Warteschlange: wächst bei Chat-Sperre nicht über die Obergrenze, große Nachrichten bleiben ganz", function()
        -- die echte Datei in einer eigenen ns-Hülle laden (W.ns.Queue ist in den Tests ein Ersatz)
        local cns = setmetatable({}, { __index = ns })
        local oldErr = rawget(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S")
        _G.ERR_CHAT_PLAYER_NOT_FOUND_S = "Spieler %s nicht gefunden."
        local ok, err = pcall(assert(loadfile("Net/GuildPrideChannel.lua")), "GuildPrideForever", cns)
        _G.ERR_CHAT_PLAYER_NOT_FOUND_S = oldErr
        assert(ok, err)
        local Queue, QueueLength = rawget(cns, "Queue"), rawget(cns, "QueueLength")
        eq(type(Queue), "function", "Queue fehlt")
        local old = C_ChatInfo.InChatMessagingLockdown
        C_ChatInfo.InChatMessagingLockdown = function() return true end
        W.Advance(5)                      -- Rest der Warteschlange läuft nicht ab, aber der Start ist bekannt
        local start = QueueLength()
        for i = 1, 800 do Queue("QTEST", nil, i) end
        local n = QueueLength()
        eq(n <= 600 and n >= 590, true, "Länge " .. n)
        -- eine lange Nachricht in Teilen: alle Teile bleiben erhalten, auch über der Grenze
        local before = QueueLength()
        Queue("QBIG", nil, string.rep("x", 1200))
        local parts = QueueLength() - before
        eq(parts >= 2, true, "Teile " .. parts)
        C_ChatInfo.InChatMessagingLockdown = old
        W.Advance(400)
        eq(start >= 0, true)
    end)
end
