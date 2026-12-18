-- Tests für den Chat im Gildenfenster (Guild/GuildPrideChat.lua) – aus tests/run.lua
return function(test, eq, W, ns)
    local GUILD_STREAM = 5
    -- Chat mit nachgebautem C_Club laden; liefert die gezeigten Zeilen und das Nachrichten-Ereignis
    local function Load(messages, server)
        local shown, frames, days = {}, {}, {}
        local ctl = { offset = 0, inserted = {}, focus = false, days = days, hooks = {} }
        local oldHook, oldUtil, oldInsert = hooksecurefunc, rawget(_G, "ChatFrameUtil"), rawget(_G, "ChatEdit_InsertLink")
        hooksecurefunc = function(a, b, c)
            if b == "SetScrollOffset" then ctl.scrolled = c else ctl.hooks[#ctl.hooks + 1] = c or b end
        end
        ChatFrameUtil, ChatEdit_InsertLink = { InsertLink = function() end }, function() end
        local oldCreate, oldClub, oldEnum = CreateFrame, C_Club, rawget(_G, "Enum")
        local oldPage, oldPane, oldDB, oldMark = ns.CommunityPage, ns.ChatPane, GuildPrideDB, ns.NameMark
        CreateFrame = function(kind, ...)
            local f = oldCreate(kind, ...)
            f.IsVisible = function() return true end
            if kind == "ScrollingMessageFrame" then
                f.AddMessage = function(_, text)
                    if not text:find("––––", 1, true) then shown[#shown + 1] = text else days[#days + 1] = text end
                    if ctl.offset > 0 then ctl.offset = ctl.offset + 1 end
                end
                f.Clear = function() wipe(shown); wipe(days) end
                f.GetScrollOffset = function() return ctl.offset end
                f.SetScrollOffset = function(_, n) ctl.offset = n; ctl.scrolled() end
                f.ScrollToBottom = function(self) self:SetScrollOffset(0) end
            end
            if kind == "Button" then
                f.SetText = function(_, text) if text:find("Neue Nachrichten", 1, true) then ctl.label = text end end
            end
            if kind == "EditBox" then
                f.HasFocus = function() return ctl.focus end
                f.Insert = function(_, link) ctl.inserted[#ctl.inserted + 1] = link end
            end
            frames[#frames + 1] = f
            return f
        end
        C_Club = {
            GetGuildClubId = function() return 1 end,
            GetStreams = function() return { { streamType = GUILD_STREAM, streamId = 9 } } end,
            GetMessageRanges = function() return server and { {} } or {} end,
            GetMessagesInRange = function() return server end,
            GetMessageInfo = function(_, _, id) return messages[id] end,
        }
        Enum = { ClubStreamType = { Guild = GUILD_STREAM, Officer = 6 }, ClubType = { BattleNet = 0 } }
        GuildPrideDB, ns.NameMark = {}, nil
        ns.CommunityPage, ns.ChatPane = CreateFrame("Frame"), CreateFrame("Frame")
        W.Load("GuildPrideChat.lua")
        local function Added(id)
            for _, f in ipairs(frames) do
                if f.events.CLUB_MESSAGE_ADDED then f.scripts.OnEvent(f, "CLUB_MESSAGE_ADDED", 1, 9, id) end
            end
        end
        return shown, Added, function()
            for _, f in ipairs(frames) do wipe(f.events) end
            CreateFrame, C_Club, Enum, GuildPrideDB = oldCreate, oldClub, oldEnum, oldDB
            hooksecurefunc, ChatFrameUtil, ChatEdit_InsertLink = oldHook, oldUtil, oldInsert
            ns.CommunityPage, ns.ChatPane, ns.NameMark = oldPage, oldPane, oldMark
        end, ctl
    end
    local function Message(text, epoch, position)
        return { content = text, messageId = { epoch = epoch, position = position }, author = { name = "Anna Beispiel" } }
    end

    test("Chat: zweimal gemeldete Nachricht mit geschütztem Text erscheint nur einmal", function()
        local t = W.server * 1000000
        local shown, Added, Done = Load({
            a = Message("|Kq1|k", t, 1), a2 = Message("|Kq2|k", t, 1),   -- dieselbe Nachricht, neuer Platzhalter
            b = Message("|Kq3|k", t, 2),                                  -- gleiche Zeit, andere Nachricht
            c = Message("|Kq4|k", t + 1000000, 1),
        })
        local ok, err = pcall(function()
            Added("a"); Added("a2")
            eq(#shown, 1, "doppelt gemeldet")
            Added("b"); Added("c"); Added("c")
            eq(#shown, 3, "verschiedene Nachrichten desselben Absenders bleiben")
        end)
        Done()
        if not ok then error(err, 0) end
    end)

    test("Chat: doppelte Nachricht im Klartext erscheint weiter nur einmal", function()
        local t = W.server * 1000000
        local shown, Added, Done = Load({ a = Message("hallo", t, 1), b = Message("tschüss", t, 2) })
        local ok, err = pcall(function()
            Added("a"); Added("a"); Added("b")
            eq(#shown, 2)
        end)
        Done()
        if not ok then error(err, 0) end
    end)

    test("Chat: Trennzeilen für Heute, Gestern und ältere Tage", function()
        local now, d = W.server, 86400
        local server = { Message("alt", (now - 5 * d) * 1000000, 1), Message("gestern", (now - d) * 1000000, 1),
            Message("heute", now * 1000000, 1), Message("auch heute", now * 1000000, 2) }
        local shown, _, Done, ctl = Load({}, server)
        local ok, err = pcall(function()
            ns.ChatRefresh()
            eq(#shown, 4)
            eq(#ctl.days, 3, "ein Strich je Tag")
            eq(ctl.days[1]:find(ns.FormatDay(now - 5 * d), 1, true) ~= nil, true)
            eq(ctl.days[2]:find("Gestern", 1, true) ~= nil, true)
            eq(ctl.days[3]:find("Heute", 1, true) ~= nil, true)
        end)
        Done()
        if not ok then error(err, 0) end
    end)

    test("Chat: wer hochblättert, behält seine Stelle beim Auffrischen und bei neuen Nachrichten", function()
        local t = W.server * 1000000
        local server = {}
        for i = 1, 20 do server[i] = Message("Zeile " .. i, t - (40 - i) * 1000000, 1) end
        local neu = Message("neu", t, 1)
        local shown, Added, Done, ctl = Load({ neu = neu }, server)
        local ok, err = pcall(function()
            ns.ChatRefresh()
            eq(ctl.offset, 0, "beim Öffnen unten")
            ctl.offset = 6
            ns.ChatRefresh()
            eq(ctl.offset, 6, "Auffrischen springt nicht")
            server[21] = neu
            Added("neu")
            eq(ctl.offset, 7, "gleiche Zeile, eine mehr darunter")
            ns.ChatRefresh()
            eq(ctl.offset, 7, "live Gezeigtes zählt nicht doppelt")
            eq(ctl.label, "Neue Nachrichten (1)")
            server[22] = Message("vom Server", t + 10 * 1000000, 1)
            ns.ChatRefresh()
            eq(ctl.offset, 8, "erst beim Auffrischen dazugekommen")
            eq(#shown, 22)
            eq(ctl.label, "Neue Nachrichten (2)", "der Zähler übersteht das Auffrischen")
        end)
        Done()
        if not ok then error(err, 0) end
    end)

    test("Chat: Umschalt-Klick fügt den Link einmal ein, aber nur mit Cursor im Feld", function()
        local _, _, Done, ctl = Load({})
        local ok, err = pcall(function()
            eq(#ctl.hooks, 2, "alte und neue Blizzard-Funktion")
            for _, fn in ipairs(ctl.hooks) do fn("[Item]") end
            eq(#ctl.inserted, 0, "kein Cursor im Feld")
            ctl.focus = true
            for _, fn in ipairs(ctl.hooks) do fn("[Item]") end
            eq(#ctl.inserted, 1, "beide Funktionen, ein Klick")
            W.Advance(1)
            ctl.hooks[1]("[Item]")
            eq(#ctl.inserted, 2, "zweiter Klick")
        end)
        Done()
        if not ok then error(err, 0) end
    end)
end
