-- GuildPride: Nutzerzahl für den Entwickler (immer an, anonym)
--
-- Ist der Entwickler online, meldet sich sein Client (DVA, GuildPrideErrorShare.lua) alle 10 Minuten in
-- Gilde und offenem Kanal. Jeder GuildPride-Client flüstert ihm darauf:
--   DVC  Kennung · Version · Stufe · Fraktion (A/H)
-- Die Kennung ist eine Zufallszahl je Account (GuildPrideDB.installId), kein Name, kein BattleTag.
-- Der Entwickler speichert nur Kennung, ersten und letzten Tag, Version, Stufe und Fraktion
-- (GuildPrideDB.devCount): /gp dev › „Nutzerzahl“. „Gerade online“ lebt nur im Speicher.
-- In der Einführung wird das auf Wunsch des Entwicklers nicht erwähnt.
local ADDON, ns = ...
local SEP = ns.SEP or "\031"

local C = {}
ns.UserCount = C
local DAY, MAX_IDS = 86400, 5000
local SEND_GAP = 540   -- knapp unter den 10 Minuten zwischen zwei Meldungen des Entwicklers
local LIVE = 780       -- „gerade online“: in den letzten 13 Minuten gemeldet
local seen, lastSent = {}, nil
local TIERS = { light = true, medium = true, max = true, none = true }

local function IsDev() return ns.IsDev and ns.IsDev() or false end
local function Today() return math.floor(GetServerTime() / DAY) end

function C.Id()
    local id = GuildPrideDB.installId
    if type(id) ~= "string" or not id:match("^%x+$") or #id ~= 12 then
        id = ("%06x%06x"):format(math.random(0, 0xFFFFFF), math.random(0, 0xFFFFFF))
        GuildPrideDB.installId = id
    end
    return id
end

local function MyTier()
    return ns.TierChosen and ns.TierChosen() and ns.Tier() or "none"
end

local function MyFaction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or "?"
end

-- Aus GuildPrideErrorShare.lua: der echte Entwickler ist da (Absender ist dort schon geprüft)
function C.OnHello(sender)
    if type(GuildPrideDB) ~= "table" or IsDev() then return false end
    if not (ns.IsMarked and ns.IsMarked(sender)) then return false end
    if lastSent and GetTime() - lastSent < SEND_GAP then return false end
    lastSent = GetTime()
    -- verteilt: nicht alle auf einmal, wenn der Entwickler sich meldet
    C_Timer.After(5 + math.random() * 55, function()
        if ns.ErrorShare and ns.ErrorShare.Whisper then
            ns.ErrorShare.Whisper(sender, "DVC:" .. table.concat({ C.Id(), ns.VERSION or "0.0.0", MyTier(), MyFaction() }, SEP))
        end
    end)
    return true
end

---------------------------------------------------------------------
-- Entwickler: sammeln und auswerten
---------------------------------------------------------------------
local function Store()
    if type(GuildPrideDB.devCount) ~= "table" then GuildPrideDB.devCount = {} end
    return GuildPrideDB.devCount
end

function C.Collect(value, sender)
    if not IsDev() or type(value) ~= "string" then return false end
    local id, ver, tier, faction = strsplit(SEP, value)
    if type(id) ~= "string" or #id ~= 12 or not id:match("^%x+$") then return false end
    if not ns.ValidVersion(ver) then return false end
    if not TIERS[tier] then return false end
    local db, today = Store(), Today()
    local e = db[id]
    if not e then
        local n, oldest = 0, nil
        for k, x in pairs(db) do
            n = n + 1
            if not oldest or (x.l or 0) < (db[oldest].l or 0) then oldest = k end
        end
        if n >= MAX_IDS and oldest then db[oldest] = nil end
        e = { f = today }
        db[id] = e
    end
    e.l, e.v, e.t = today, ver, tier
    if faction == "A" or faction == "H" then e.x = faction end
    seen[id] = GetTime()
    if C.Refresh then C.Refresh() end
    -- Quittung nur für ältere Versionen (ohne Fraktion): die versuchen es sonst dreimal am Tag
    return true, faction == nil and id or nil
end

-- Gerade online: { n, A, H, ["?"] }
function C.Live()
    local out, now = { n = 0, A = 0, H = 0, ["?"] = 0 }, GetTime()
    local db = type(GuildPrideDB.devCount) == "table" and GuildPrideDB.devCount or {}
    for id, at in pairs(seen) do
        if now - at > LIVE or not db[id] then
            seen[id] = nil
        else
            local x = db[id].x or "?"
            out.n, out[x] = out.n + 1, out[x] + 1
        end
    end
    return out
end

local function Split(t)
    local s = ("Allianz %d · Horde %d"):format(t.A or 0, t.H or 0)
    if (t["?"] or 0) > 0 then s = s .. (" · unbekannt %d"):format(t["?"]) end
    return s
end

-- Zahlen: heute, 7 und 30 Tage, gesamt; Stufen und Versionen der letzten 30 Tage
function C.Summary()
    local today = Today()
    local s = { today = 0, week = 0, month = 0, total = 0, new = 0, tiers = {}, versions = {}, factions = { A = 0, H = 0, ["?"] = 0 } }
    for _, e in pairs(type(GuildPrideDB.devCount) == "table" and GuildPrideDB.devCount or {}) do
        local age = today - (e.l or 0)
        s.total = s.total + 1
        if age <= 0 then s.today = s.today + 1 end
        if age < 7 then s.week = s.week + 1 end
        if age < 30 then
            s.month = s.month + 1
            local x = e.x or "?"
            s.factions[x] = (s.factions[x] or 0) + 1
            s.tiers[e.t or "none"] = (s.tiers[e.t or "none"] or 0) + 1
            s.versions[e.v or "?"] = (s.versions[e.v or "?"] or 0) + 1
        end
        if today - (e.f or today) < 7 then s.new = s.new + 1 end
    end
    return s
end

function C.Lines()
    local s, live = C.Summary(), C.Live()
    local out = {
        ("|cff40ff40Gerade online: %d|r   %s"):format(live.n, Split(live)),
        " ",
        ("|cffffd100Heute:|r %d   |cffffd1007 Tage:|r %d   |cffffd10030 Tage:|r %d   |cffffd100gesamt:|r %d"):format(s.today, s.week, s.month, s.total),
        ("Neu in den letzten 7 Tagen: %d"):format(s.new),
        ("30 Tage: %s"):format(Split(s.factions)),
        " ",
        "|cffffd100Stufen (30 Tage)|r",
        ("  Light %d · Medium %d · Max %d · nicht gewählt %d"):format(s.tiers.light or 0, s.tiers.medium or 0, s.tiers.max or 0, s.tiers.none or 0),
        " ",
        "|cffffd100Versionen (30 Tage)|r",
    }
    local vers = {}
    for v, n in pairs(s.versions) do vers[#vers + 1] = { v = v, n = n } end
    table.sort(vers, function(a, b)
        local c = ns.CompareVersion and ns.CompareVersion(a.v, b.v) or 0
        if c ~= 0 then return c > 0 end
        return a.v > b.v
    end)
    for _, x in ipairs(vers) do out[#out + 1] = ("  %s: %d"):format(x.v, x.n) end
    out[#out + 1] = " "
    -- zwei Zeilen: in einer wird der Hinweis im Fenster mit „…“ abgeschnitten
    out[#out + 1] = "|cff888888Gezählt wird je Account, wer online war,|r"
    out[#out + 1] = "|cff888888während du online warst (Gilde oder offener Kanal).|r"
    return out
end

-- Kleine Zahlen neben der Version im Hauptfenster (Allianz/Horde, letzte 30 Tage), nur beim Entwickler
function C.Badge()
    if not IsDev() or type(GuildPrideDB) ~= "table" then return "" end
    local f = C.Summary().factions
    local unknown = f["?"] > 0 and (" · ? %d"):format(f["?"]) or ""
    return (" |cff888888(A %d · H %d%s)|r"):format(f.A, f.H, unknown)
end

local win
function C.Refresh() if win and win:IsShown() then win:SetLines(C.Lines()) end end
function C.Open()
    if not IsDev() then return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideDevCount", title = "Wie viele nutzen GuildPride?", rows = 18, width = 520,
            sub = "Anonym: je Account eine Zufallskennung, kein Name. Aktualisiert sich von selbst." })
        win:SetScript("OnShow", function() win.offset = 0; win:SetLines(C.Lines()) end)
        local wait = 0
        win:SetScript("OnUpdate", function(_, dt)
            wait = wait + (dt or 0)
            if wait >= 5 then wait = 0; C.Refresh() end
        end)
    end
    win:SetShown(not win:IsShown())
end

local slash = SlashCmdList.GUILDPRIDE
SlashCmdList.GUILDPRIDE = function(arg)
    local a = strtrim(arg or ""):lower()
    if (a == "nutzer" or a == "nutzerzahl" or a == "users") and IsDev() then return C.Open() end
    return slash(arg)
end
