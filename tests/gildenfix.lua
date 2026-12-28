-- Tests für Discord-Brücke, Verlauf, Mitglieder, Gildeninfo, Gildenchat und Flüstern – aus tests/run.lua
return function(test, eq, W, ns)
    local magic = W.magic
    -- Datei in einem eigenen Namensraum laden: over ersetzt Teile von ns (false = gibt es nicht),
    -- globals ersetzt Globale. Danach ist alles wie vorher, auch die Ereignis-Frames sind weg.
    local function Isolated(over, globals, fn)
        local realNs, count, oldDB, oldSlash = W.ns, #W.frames, GuildPrideDB, SlashCmdList.GUILDPRIDE
        local stores, old = {}, {}
        over.L = over.L or realNs.L
        over.GuildTable = over.GuildTable or function(k) stores[k] = stores[k] or {}; return stores[k] end
        over.On = over.On or function() end
        -- Gildenlisten-Hooks sammeln: stores.Roster() ruft sie so auf, wie Core es bei einer Änderung täte
        local rosterHooks = {}
        over.OnRoster = over.OnRoster or function(fn) rosterHooks[#rosterHooks + 1] = fn end
        over.Print = over.Print or function() end
        stores.Roster = function() W.Fire("GUILD_ROSTER_UPDATE"); for _, fn in ipairs(rosterHooks) do fn({}) end end
        local box = setmetatable(over, { __index = function(_, k)
            local v = realNs[k]
            if v == nil then return magic end
            return v
        end })
        for k, v in pairs(globals) do old[k] = { rawget(_G, k) }; rawset(_G, k, v) end
        W.ns, GuildPrideDB = box, {}
        local ok, err = pcall(fn, box, stores)
        W.ns, GuildPrideDB, SlashCmdList.GUILDPRIDE = realNs, oldDB, oldSlash
        for k, v in pairs(old) do rawset(_G, k, v[1]) end
        for i = #W.frames, count + 1, -1 do wipe(W.frames[i].events); table.remove(W.frames, i) end
        if not ok then error(err, 0) end
    end
    -- Frames, die sich gesetzte Texte und hinzugefügte Zeilen merken
    local function Recorder()
        local rec, real = { texts = {}, lines = {}, buttons = {} }, CreateFrame
        function rec.Has(part)
            for _, t in pairs(rec.texts) do if type(t) == "string" and t:find(part, 1, true) then return true end end
            return false
        end
        function rec.Create(...)
            local f = real(...)
            f.level, f.shown = 1, false
            f.Show = function(self) self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
            f.SetText = function(self, t) rec.texts[self] = t; if type(t) == "string" then rec.buttons[t] = self end end
            f.GetText = function(self) return rec.texts[self] or "" end
            f.CreateFontString = function()
                local fs = setmetatable({}, { __index = function() return magic end })
                fs.SetText = function(self, t) rec.texts[self] = t end
                fs.GetStringHeight = function() return 10 end
                return fs
            end
            f.AddMessage = function(_, t) rec.lines[#rec.lines + 1] = t end
            f.Clear = function() wipe(rec.lines) end
            f.IsVisible = function(self) return self:IsShown() end
            return f
        end
        return rec
    end

    -----------------------------------------------------------------
    -- Discord
    -----------------------------------------------------------------
    local function WithDiscord(fn)
        local ctl = { ok = false, sent = {}, tried = 0 }
        Isolated({
            SendChat = function(text)
                ctl.tried = ctl.tried + 1
                if ctl.ok then ctl.sent[#ctl.sent + 1] = text end
                return ctl.ok
            end,
            ChatLocked = function() return ctl.locked == true end,
            IsOfficerName = function() return false end,
        }, { C_Club = false, C_GuildInfo = {} }, function(box)
            GuildPrideDB.discordBridge, GuildPrideDB.discordLinked = true, true
            W.Load("GuildPrideDiscord.lua")
            fn(box.Discord, ctl)
        end)
    end

    test("Discord: abgelehnte Zeile bleibt in der Warteschlange und geht später raus", function()
        WithDiscord(function(D, ctl)
            D.Post("Neues Event #aaaaa: Ony", true)
            eq(ctl.tried, 1); eq(#D.Pending(), 1, "nicht verloren")
            D.Flush()
            eq(ctl.tried, 1, "nicht bei jedem Tastendruck neu versuchen")
            ctl.ok = true
            W.Advance(20); D.Flush()
            eq(#ctl.sent, 1, "nachgeholt"); eq(#D.Pending(), 0)
            W.Advance(20); D.Flush()
            eq(#ctl.sent, 1, "nur einmal")
        end)
    end)

    test("Discord: dauerhaft abgelehnte Zeile hängt nicht ewig, Chat-Sperre zählt nicht als Versuch", function()
        WithDiscord(function(D, ctl)
            ctl.locked = true
            D.Post("Neues Event #bbbbb: Ony", true)
            for _ = 1, 20 do W.Advance(20); D.Flush() end
            eq(ctl.tried, 0, "gesperrt: gar nicht erst versuchen"); eq(#D.Pending(), 1)
            ctl.locked = false
            for _ = 1, 20 do W.Advance(20); D.Flush() end
            eq(ctl.tried, 5, "Versuche"); eq(#D.Pending(), 0, "danach aufgegeben")
        end)
    end)

    -----------------------------------------------------------------
    -- Verlauf
    -----------------------------------------------------------------
    local function WithHistory(fn)
        local list = {}   -- { Name, Rangname, Rangnummer }
        Isolated({}, {
            GetNumGuildMembers = function() return #list end,
            GetGuildRosterInfo = function(i) local m = list[i]; if m then return m[1], m[2], m[3] end end,
        }, function(box, stores)
            W.Load("GuildPrideHistory.lua")
            local function Scan() W.Advance(31); stores.Roster() end
            fn(box, list, Scan, stores)
        end)
    end

    test("Verlauf: Beförderung, Abstieg und umbenannter Rang aus der Gildenliste", function()
        WithHistory(function(box, list, Scan)
            list[1] = { "Anna", "Mitglied", 3 }
            Scan()
            local function Last()
                local rows = {}
                box.HistoryTooltip({ AddLine = function() end, AddDoubleLine = function(_, _, t) rows[#rows + 1] = t end }, "Anna")
                return table.concat(rows, "|")
            end
            list[1] = { "Anna", "Veteran", 2 }; Scan()
            eq(Last(), "befördert zu Veteran")
            W.Advance(7200)
            list[1] = { "Anna", "Anwärter", 4 }; Scan()
            eq(Last(), "degradiert zu Anwärter|befördert zu Veteran")
            W.Advance(7200)
            list[1] = { "Anna", "Neuling", 4 }; Scan()
            eq(Last(), "Rang: Neuling|degradiert zu Anwärter|befördert zu Veteran", "Rang nur umbenannt: neutral")
        end)
    end)

    test("Verlauf: das Ereignisprotokoll ergänzt eine unbekannte Richtung", function()
        WithHistory(function(box, list, Scan)
            list[1] = { "Anna", "Mitglied" }   -- ohne Rangnummer: Richtung unbekannt
            Scan()
            list[1] = { "Anna", "Veteran" }; Scan()
            eq(box.HistoryOf("Anna").ranks[1][3], nil, "unbekannt ist nicht degradiert")
            rawset(_G, "GetNumGuildEvents", function() return 1 end)
            rawset(_G, "GetGuildEventInfo", function() return "promote", "Gm", "Anna", "Veteran", 0, 0, 0, 0 end)
            W.Fire("GUILD_EVENT_LOG_UPDATE")
            rawset(_G, "GetNumGuildEvents", nil); rawset(_G, "GetGuildEventInfo", nil)
            eq(#box.HistoryOf("Anna").ranks, 1); eq(box.HistoryOf("Anna").ranks[1][3], true)
        end)
    end)

    test("Verlauf: Teillisten tragen niemanden als ausgetreten ein, echte Austritte schon", function()
        WithHistory(function(box, list, Scan)
            local function Members(n) wipe(list); for i = 1, n do list[i] = { "M" .. i, "Mitglied", 3 } end end
            local function Gone() local c = 0; for i = 1, 20 do if box.HistoryOf("M" .. i).left then c = c + 1 end end return c end
            Members(20); Scan(); eq(Gone(), 0)
            Members(10); Scan(); eq(Gone(), 0, "erste Teilliste")
            Scan(); eq(Gone(), 0, "zweite Teilliste")
            Members(19); Scan(); eq(Gone(), 1, "ein echter Austritt")
            -- bleibt die Liste lange gleich kurz, sind wirklich viele gegangen
            Members(10); Scan(); W.Advance(700); Scan()
            eq(Gone(), 10, "große Austrittswelle nach zehn Minuten anerkannt")
        end)
    end)

    -----------------------------------------------------------------
    -- Mitglieder verwalten
    -----------------------------------------------------------------
    local function WithManage(globals, fn)
        local rec = Recorder()
        globals.CreateFrame = rec.Create
        globals.RAID_CLASS_COLORS = { WARRIOR = { r = 1, g = 1, b = 1 } }
        globals.CanViewOfficerNote = function() return false end
        globals.C_GuildInfo = globals.C_GuildInfo or { CanViewOfficerNote = function() return false end }
        Isolated({
            MembersPage = rec.Create("Frame"), RankSince = false, HistoryLine = false,
            SlashCmd = function(_, e) return e end,
            SecureMacroButton = function() return rec.Create("Button") end,
            FullName = function(n) return n end,
            CanEditMemberNote = function() return false end,
            Absence = { Until = function() return "24.12.", "Urlaub" end },
        }, globals, function(box)
            W.Load("GuildPrideManage.lua")
            fn(box, rec, { name = "Zora", full = "Zora", guild = true, online = true, level = 60, rank = "Mitglied",
                rankIndex = 3, class = "WARRIOR", zone = "Sturmwind" })
        end)
    end

    test("Mitgliederfenster: Abmeldung zeigt auch den Grund", function()
        WithManage({}, function(box, rec, m)
            box.ShowMemberPanel(m)
            eq(rec.Has("abgemeldet bis 24.12."), true)
            eq(rec.Has("(Urlaub)"), true, "Grund")
        end)
    end)

    test("Mitgliederfenster: Recht auf Offiziersnotizen auch über die alte Funktion", function()
        WithManage({ C_GuildInfo = {} }, function(box, rec, m)
            m.officerNote = "zuverlässig"
            CanViewOfficerNote = function() return true end
            box.ShowMemberPanel(m)
            eq(rec.Has("zuverlässig"), true)
        end)
    end)

    test("Mitglieder: Anflüstern geht auch ohne die alte Chat-Funktion", function()
        local told, menu = {}, {}
        local util = { SendTell = function(n) told[#told + 1] = n end }
        WithManage({ ChatFrame_SendTell = false, ChatFrameUtil = util, MenuUtil = false }, function(box, rec, m)
            box.MemberMenu(nil, m)
            eq(#told, 1, "ohne Menü direkt")
            box.ShowMemberPanel(m)
            rec.buttons["Anflüstern"].scripts.OnClick()
            eq(#told, 2, "Knopf im Fenster")
            MenuUtil = { CreateContextMenu = function(_, gen)
                gen(nil, setmetatable({ CreateButton = function(_, t, f) menu[t] = f; return magic end }, { __index = function() return magic end }))
            end }
            box.Communities = function() return {} end
            box.MemberMenu(nil, m)
            menu["Anflüstern"]()
            eq(#told, 3, "Menüeintrag"); eq(told[3], "Zora")
            -- gar keine Funktion da: kein Fehler
            ChatFrameUtil = false
            menu["Anflüstern"]()
            eq(#told, 3)
        end)
    end)

    test("Systemmeldung: der eigene Beitritt wird auch mit Nachnamen erkannt", function()
        local joined = {}
        local toasts, logs = 0, function() end
        Isolated({ HistoryRejoinText = false, HistoryJoin = function(n) joined[#joined + 1] = n end, HistoryLeave = false,
            GoldFrame = function() end, AddLog = function() toasts = toasts + 1; logs() end, RotateChannelKey = false }, {
            ERR_GUILD_JOIN_S = "%s ist der Gilde beigetreten.", ERR_GUILD_LEAVE_S = "%s hat die Gilde verlassen.",
            ERR_GUILD_REMOVE_SS = "%s wurde von %s entfernt.",
            UnitName = function() return "Reon" end, UnitFullName = function() return "Reon", "Strobek" end,
        }, function()
            W.Load("GuildPrideMembers.lua")
            W.Fire("CHAT_MSG_SYSTEM", "Reon-Strobek ist der Gilde beigetreten.")
            eq(joined[1], "Reon Strobek"); eq(toasts, 0, "ich selbst: kein Hinweis")
            W.Fire("CHAT_MSG_SYSTEM", "Reon Strobek ist der Gilde beigetreten.")
            eq(toasts, 0, "auch in der anderen Schreibweise")
            W.Fire("CHAT_MSG_SYSTEM", "Reon Anders ist der Gilde beigetreten.")
            eq(toasts, 1, "anderer Spieler: Hinweis")
        end)
    end)

    -----------------------------------------------------------------
    -- Gildeninfo
    -----------------------------------------------------------------
    test("Gildeninfo: beim Start noch leer gilt nicht als gelesen und später nicht als geändert", function()
        local info, prints, rec = "", 0, Recorder()
        local page = rec.Create("Frame")
        Isolated({ AddTab = function() return page end, NewScroll = function() return rec.Create("ScrollFrame") end,
            DarkBg = function() end, AttachBlizzardGuild = function() end, GuildFrame = rec.Create("Frame"),
            GuildTextLocked = function() return false end, Print = function() prints = prints + 1 end },
            { CreateFrame = rec.Create, GetGuildInfoText = function() return info end, CanEditGuildInfo = function() return false end },
            function(_, stores)
                W.Load("GuildPrideRules.lua")
                prints = 0
                stores.Roster()
                page:Refresh()
                info = "Raid am Mittwoch"
                stores.Roster(); stores.Roster()
                eq(prints, 0, "Text kam nur später an")
                info = "Raid am Freitag"
                stores.Roster()
                eq(prints, 1, "echte Änderung")
                -- früher gespeicherter leerer Stand: ebenfalls kein Fehlalarm
                stores.info.seen = "0:0"
                page.scripts.OnShow()
                stores.Roster()
                eq(prints, 1, "alter leerer Stand")
            end)
    end)

    -----------------------------------------------------------------
    -- Gildenchat ohne C_Club
    -----------------------------------------------------------------
    test("Gildenchat ohne Community-Schnittstelle: Klasse wird gemerkt, geschützte Kennung stört nicht", function()
        local rec, asked = Recorder(), {}
        Isolated({ CommunityPage = rec.Create("Frame"), ChatPane = rec.Create("Frame"), HideBridgeLine = false, NameMark = false }, {
            C_Club = false, CreateFrame = rec.Create, issecretvalue = function(v) return v == "geheim" end,
            GetPlayerInfoByGUID = function(g) asked[#asked + 1] = g; return "Magier", "MAGE" end,
        }, function(_, stores)
            W.Load("GuildPrideChat.lua")
            local function Say(text, guid) W.Fire("CHAT_MSG_GUILD", text, "Anna", "", "", "", "", 0, 0, "", 0, 1, guid) end
            Say("hallo", "Player-1")
            eq(#stores.chat.GUILD, 1); eq(stores.chat.GUILD[1].class, "MAGE")
            Say("nochmal", "geheim")
            eq(#stores.chat.GUILD, 2, "Nachricht bleibt"); eq(stores.chat.GUILD[2].class, nil)
            for _, g in ipairs(asked) do eq(g, "Player-1", "geschützte Kennung nicht abfragen") end
        end)
    end)

    -----------------------------------------------------------------
    -- Flüstern
    -----------------------------------------------------------------
    test("Flüstern: auch in einer vollen Unterhaltung erscheint die neue Zeile", function()
        local rec = Recorder()
        Isolated({ Queue = function() end }, { CreateFrame = rec.Create }, function(box)
            W.Load("GuildPrideMessenger.lua"); W.Load("GuildPrideWhisper.lua"); W.Load("GuildPrideMessengerUI.lua")
            local Wh, M = box.Whisper, box.Messenger
            for i = 1, 200 do Wh.Add("Zora", "Zeile " .. i, false) end
            M.Open("W:" .. Wh.Key("Zora"))
            eq(#rec.lines, 200)
            Wh.Add("Zora", "ganz neu", false)   -- gleiche Sekunde, gleiche Anzahl
            eq(#Wh.Conv(Wh.Key("Zora")), 200)
            eq(rec.lines[#rec.lines]:find("ganz neu", 1, true) ~= nil, true, "neue Zeile sichtbar")
            -- Flüstern in einer anderen Unterhaltung baut den Verlauf nicht neu auf
            rec.lines[#rec.lines + 1] = "Marke"
            Wh.Add("Anna", "hi", false)
            eq(rec.lines[#rec.lines], "Marke", "andere Unterhaltung")
        end)
    end)

    -----------------------------------------------------------------
    -- Tooltip
    -----------------------------------------------------------------
    test("Tooltip-Zeichen: geschützte Einheiten und Antworten werfen keinen Fehler", function()
        local post, lines, reads, answer = nil, 0, 0, true
        Isolated({ IS_GERMAN = true }, {
            TooltipDataProcessor = { AddTooltipPostCall = function(_, f) post = f end },
            Enum = { TooltipDataType = { Unit = 2 } }, GetColoredName = false, ChatFrameUtil = false,
            issecretvalue = function(v) return v == "geheim" end,
            UnitIsPlayer = function()
                if answer == "Fehler" then error("Secret values are only allowed during untainted execution", 0) end
                return answer
            end,
            UnitFullName = function() reads = reads + 1; return "Gm", "" end,
        }, function(box)
            W.Load("GuildPrideMarks.lua")
            box.IsMarked = function() return true end
            local tip = { GetUnit = function() return "x", "mouseover" end, AddLine = function() lines = lines + 1 end }
            post(tip); eq(lines, 1, "Spieler")
            reads = 0
            answer = "geheim"; post(tip); eq(reads, 0, "geschützte Antwort nicht auswerten"); eq(lines, 1)
            answer = "Fehler"; post(tip); eq(lines, 1)
        end)
    end)
end
