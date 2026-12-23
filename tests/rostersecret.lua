-- Tests: geschützte Werte in der Gildenliste, Event-Notiz, Anwesenheit und Kanalschlüssel ohne Realm
return function(test, eq, W, ns)
    -- Geschützter Wert: type() sagt „string“, aber Vergleichen, Rechnen, Verketten und Methoden stürzen ab
    local function Bad() error("geschützter Wert benutzt", 2) end
    local SECRET = setmetatable({}, { __index = Bad, __concat = Bad, __lt = Bad, __le = Bad, __add = Bad, __unm = Bad, __len = Bad, __call = Bad })
    local realType = type

    -- fn mit geschützten Werten in der Gildenliste ausführen, danach alles zurücksetzen (auch nach Fehlern)
    local function WithSecrets(rows, fn)
        local oldInfo, oldRoster, oldSecret = GetGuildRosterInfo, W.roster, rawget(_G, "issecretvalue")
        W.roster = rows
        GetGuildRosterInfo = function(i)
            local m = rows[i]
            if not m then return nil end
            return m.name, m.rank or "Rang", m.rankIndex or 3, m.level or 60, "Krieger", m.zone or "Zone", m.note or "", "",
                m.online ~= false, 0, "WARRIOR"
        end
        issecretvalue = function(v) return rawequal(v, SECRET) end
        type = function(v) if rawequal(v, SECRET) then return "string" end return realType(v) end
        local ok, err = pcall(fn)
        type = realType
        rawset(_G, "issecretvalue", oldSecret)
        GetGuildRosterInfo, W.roster = oldInfo, oldRoster
        if not ok then error(err, 0) end
    end

    -- echte Datei in einer eigenen Hülle laden; Frames und Dialoge kommen danach wieder weg
    local function LoadOwn(path, x)
        local n, dialogs = #W.frames, {}
        for k, v in pairs(StaticPopupDialogs) do dialogs[k] = v end
        local handlers, fns, slash, oldTicker = {}, {}, SlashCmdList.GUILDPRIDE, C_Timer.NewTicker
        C_Timer.NewTicker = function(_, fn) fns[#fns + 1] = fn end
        x.On = function(kind, fn) handlers[kind] = fn end
        x.OnRoster = function() end
        local own = setmetatable(x, { __index = function(_, k) local v = ns[k]; if v == nil then v = W.magic end return v end })
        local ok, err = pcall(assert(loadfile(path)), "GuildPrideForever", own)
        SlashCmdList.GUILDPRIDE, C_Timer.NewTicker = slash, oldTicker
        local new = {}
        for k, v in pairs(StaticPopupDialogs) do if dialogs[k] ~= v then new[k] = v end end
        for k in pairs(new) do StaticPopupDialogs[k] = dialogs[k] end
        for i = #W.frames, n + 1, -1 do
            for _, fn in pairs(W.frames[i].scripts) do fns[#fns + 1] = fn end
            W.frames[i] = nil
        end
        assert(ok, err)
        return own, handlers, new, fns   -- fns: Zeitgeber und Frame-Skripte
    end
    -- lokale Funktion einer Datei über die Upvalues finden
    local function Local(fn, name, seen)
        seen = seen or {}
        if seen[fn] then return end
        seen[fn] = true
        local i = 1
        while true do
            local n, v = debug.getupvalue(fn, i)
            if not n then return end
            if n == name then return v end
            if realType(v) == "function" and debug.getinfo(v, "S").what == "Lua" then
                local hit = Local(v, name, seen)
                if hit then return hit end
            end
            i = i + 1
        end
    end
    local function Channel()
        return LoadOwn("Net/GuildPrideChannel.lua", {
            FullName = ns.Normalize, AddonUsers = {}, ChannelWatch = false, NetSent = false })
    end
    local ANNA = ns.Normalize("Anna")

    test("Geschützte Namen: Mitgliederliste und Gildennamen im Fenster", function()
        local f = assert(io.open("UI/GuildPrideUI.lua", "rb"))
        local code = f:read("*a"):gsub("\r", ""):match("(local function GuildNames.-)\nlocal function ClubData")
        f:close()
        local chunk = assert(loadstring(code .. "\nreturn GuildNames, GuildData"))
        setfenv(chunk, setmetatable({ ns = ns, FullName = ns.Normalize, LastOnline = function() end,
            LastOnlineHours = function() return 0 end }, { __index = _G }))
        local GuildNames, GuildData = chunk()
        WithSecrets({ { name = SECRET }, { name = "Anna", level = SECRET } }, function()
            local set, n = GuildNames(), 0
            for _ in pairs(set) do n = n + 1 end
            eq(n, 1); eq(set[ANNA], true)
            local data, total = GuildData(true)
            eq(total, 1); eq(#data, 1); eq(data[1].full, ANNA)
            eq(data[1].level, nil, "geschützte Stufe wird nicht weitergegeben")
        end)
    end)

    test("Geschützte Namen: Suche über alles", function()
        local x = LoadOwn("UI/GuildPrideSearch.lua", { TierAllows = function() return false end, SettingOptions = {}, UIParts = false })
        local Find = x.Search.Find
        WithSecrets({ { name = SECRET, note = "Annas Twink" }, { name = "Anna", note = SECRET, zone = SECRET, level = SECRET } }, function()
            local n, text = 0, nil
            for _, r in ipairs(Find("anna")) do if r.kind == "member" then n = n + 1; text = r.text end end
            eq(n, 1); eq(text:find("Anna", 1, true), 1)
        end)
    end)

    test("Geschützte Namen: Ersteller eines Events anflüstern", function()
        local x = Channel()
        WithSecrets({ { name = SECRET, rankIndex = 0 }, { name = "Anna", rankIndex = 1 } }, function()
            local told = {}
            x.TellCreator(ANNA, function(who) told[#told + 1] = who end)
            eq(table.concat(told, ","), ANNA)
        end)
    end)
    test("Geschützte Namen: Gildenleitung anflüstern", function()
        local x = Channel()
        WithSecrets({ { name = SECRET, rankIndex = 0 }, { name = "Anna", rankIndex = 1 } }, function()
            local told = {}
            x.TellLeaders(function(who) told[#told + 1] = who end)
            eq(table.concat(told, ","), ANNA)
        end)
    end)
    test("Geschützte Namen: Weiterleiter für Ränge ohne Gildenchat", function()
        local _, _, _, fns = Channel()
        local Relays
        for _, fn in ipairs(fns) do Relays = Relays or Local(fn, "Relays") end
        assert(Relays, "Relays nicht gefunden")
        WithSecrets({ { name = SECRET }, { name = "Anna" } }, function()
            local list = Relays()
            eq(#list, 1); eq(list[1], ANNA)
        end)
    end)
    test("Geschützte Namen: Anfrage nach dem Kanalschlüssel", function()
        local _, on = Channel()
        local store = assert(Local(on.CKQ, "KeyStore"), "KeyStore nicht gefunden")()
        assert(store, "kein Schlüsselspeicher")
        local oldK, oldV, oldAfter, oldRandom, sent = store.k, store.v, C_Timer.After, math.random, 0
        store.k, store.v = "schluessel", W.server
        C_Timer.After = function() sent = sent + 1 end
        math.random = function() return 0 end
        local ok, err = pcall(WithSecrets, { { name = SECRET }, { name = "Anna" } }, function() on.CKQ("1", ANNA) end)
        store.k, store.v, C_Timer.After, math.random = oldK, oldV, oldAfter, oldRandom
        assert(ok, err)
        eq(sent, 1, "Antwort geplant")
    end)

    test("Geschützte Stufe: die Gildenliste wird trotzdem verarbeitet", function()
        local before, last = #W.swallowed, nil
        ns.OnRoster(function(list) last = {}; for _, m in ipairs(list) do last[m.full] = m.level or "leer" end end)
        local errors
        local ok, err = pcall(WithSecrets, { { name = "Tester" }, { name = "Anna", level = SECRET }, { name = "Bert", level = 41 } }, function()
            W.Advance(100)
            W.Fire("GUILD_ROSTER_UPDATE")
            errors = #W.swallowed - before
        end)
        local first = W.swallowed[before + 1]
        for i = #W.swallowed, before + 1, -1 do W.swallowed[i] = nil end
        W.Advance(100); W.Fire("GUILD_ROSTER_UPDATE")
        assert(ok, err)
        eq(errors, 0, tostring(first):sub(1, 200))
        eq(ns.IsGuildMember("Anna"), true)
    end)

    -- Kalender: die ganze Datei mit eigenem Speicher
    local function Events()
        local db, sent = { events = {}, attendance = {} }, {}
        local net = { SendEvent = function(e) sent[#sent + 1] = e.ver end, SendDelete = function() end, SendSign = function() end }
        local _, _, dialogs, fns = LoadOwn("Events/GuildPrideEvents.lua", {
            GuildTable = function(k) db[k] = db[k] or {}; return db[k] end, EventsNet = net, Discord = false,
            RefreshUI = function() end, OnMemberOnline = function() end })
        return db, sent, dialogs.GUILDPRIDE_EVENT_NOTE, fns
    end
    local function Save(dialog, e, text) dialog.OnAccept({ editBox = { GetText = function() return text end } }, e) end

    test("Event-Notiz: in derselben Sekunde nach einer anderen Änderung gespeichert", function()
        local db, sent, dialog = Events()
        local e = { id = "Tester-1-1", ver = W.server, title = "Raid", desc = "", t = W.server + 9000, creator = "Tester", signups = {} }
        db.events[e.id] = e
        Save(dialog, e, "Treffpunkt Ironforge")
        eq(e.note, "Treffpunkt Ironforge"); eq(e.ver, W.server + 1); eq(sent[1], W.server + 1)
    end)

    test("Event-Notiz: ein inzwischen gelöschtes Event bleibt gelöscht", function()
        local db, sent, dialog = Events()
        local e = { id = "Tester-1-2", ver = W.server - 50, title = "Raid", desc = "", t = W.server + 9000, creator = "Tester", signups = {}, deleted = true }
        db.events[e.id] = e
        Save(dialog, e, "zu spät")
        eq(e.deleted, true); eq(#sent, 0, "nichts geschickt")
    end)

    test("Anwesenheit: ohne Realm zählt der Name ohne Bindestrich am Ende", function()
        local db, _, _, fns = Events()
        local tick = fns[1]   -- der einzige Zeitgeber der Datei
        local e = { id = "Tester-1-3", ver = 1, title = "Raid", desc = "", t = W.server - 700, creator = ns.Me(),
            signups = { [ANNA] = { s = "yes", v = 1 } } }
        db.events[e.id] = e
        local old = { IsInGroup, GetNumGroupMembers, UnitFullName, GetNormalizedRealmName, GetRealmName }
        IsInGroup = function() return true end
        GetNumGroupMembers = function() return 3 end
        UnitFullName = function(unit)
            if unit == "party1" then return "Anna", "" elseif unit == "party2" then return "Bert", "Beispiel" end
            return "Tester", ""
        end
        GetNormalizedRealmName, GetRealmName = function() return "" end, function() return "" end
        local ok, err = pcall(tick)
        IsInGroup, GetNumGroupMembers, UnitFullName, GetNormalizedRealmName, GetRealmName = unpack(old, 1, 5)
        assert(ok, err)
        local rec = assert(db.attendance[e.id .. ":" .. e.t], "nichts erfasst")
        table.sort(rec.present)
        eq(table.concat(rec.present, ","), "Anna,Bert Beispiel,Tester")
    end)

    test("Kanalschlüssel: leerer Realm von GetGuildInfo wird durch den eigenen ersetzt", function()
        local _, on = Channel()
        local GuildKey = assert(Local(on.CKQ, "GuildKey"), "GuildKey nicht gefunden")
        local old = GetGuildInfo
        GetGuildInfo = function() return "Testgilde", "Rang", 3, "" end
        local ok, guild, realm = pcall(GuildKey)
        GetGuildInfo = old
        assert(ok, guild)
        eq(guild, "Testgilde"); eq(realm, ns.RealmName(true)); eq(realm ~= "", true)
    end)
end
