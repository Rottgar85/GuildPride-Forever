-- GuildPride: Instanz-IDs und Resets (/gp ids; Schalter lockouts, Freigabe lockoutShare, Erinnerung lockoutRemind)
-- Liest die gespeicherten Instanzen des eingeloggten Charakters (RequestRaidInfo → UPDATE_INSTANCE_INFO →
-- GetSavedInstanceInfo / GetSavedInstanceEncounterInfo, alle in Forever 1.60.1 vorhanden) und merkt sie je
-- Charakter. Ablauf = Lesezeit + Restzeit aus dem Spiel; Twinks zeigen den Stand vom letzten Einloggen.
-- Was das Spiel nicht liefert, lässt sich von Hand eintragen (Quelle „manuell“). Reset-Zyklen einzelner
-- Raids werden NICHT angenommen: Countdowns kommen nur aus dem Spiel (Sperre, Tages- und Wochenreset).
-- Verfügbar = Raid oder Dungeon aus Dungeons/GuildPrideInstances.lua, für den die Stufe reicht und der
-- keine gültige Sperre hat. Charaktere aus der Twink-Übersicht (Comfort/GuildPrideTwinks.lua) stehen mit drin.
-- Gespeichert: GuildPrideDB.lockoutData = { v = 1, chars = { [Name] = { t, level, class, guild, list = {…}, manual = {…} } } }
--   Eintrag: { n, key, kind, diff, size, exp, enc, prog, ext, bosses = { { n, k } }, src = "api" | "manual", note }
-- Gilde (nur mit Schalter lockoutShare, ab Werk aus): LKO an die Gilde = eigene Charaktere dieser Gilde mit
-- Stufe, Klasse und gesperrten Raids; Ausschalten sendet eine leere Liste (Empfänger löschen dann alles).
-- LKQ fragt nach (Offiziersansicht). GuildTable("lockouts")[Absender] = { ver, t, chars = { { name, level, class, raids = { [key] = exp } } } }
--   LKO  1 · ver · Name,Stufe,KLASSE,key:ablauf+key:ablauf · …  (höchstens 10 Charaktere, je 6 Raids)
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP or "\031"

local Lk = {}
ns.Lockouts = Lk
Lk.VERSION, Lk.PROTO = 1, "1"
Lk.MAX_CHARS, Lk.MAX_ENTRIES, Lk.MAX_MANUAL, Lk.MAX_BOSSES = 60, 40, 30, 20
Lk.MAX_SHARE_CHARS, Lk.MAX_SHARE_RAIDS, Lk.MAX_SENDERS = 10, 6, 500
local MAX_LEFT = 31 * 86400   -- länger gilt keine Sperre

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
local function OptOn(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] == true end
function Lk.Wanted() return Opt("lockouts") end
function Lk.Sharing() return Lk.Wanted() and OptOn("lockoutShare") end
local Secret = function(v) return ns.IsSecret and ns.IsSecret(v) end
local Num = ns.Bounded

---------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------
local function ValidEntry(e)
    return type(e) == "table" and type(e.n) == "string" and e.n ~= "" and type(e.exp) == "number"
        and (e.kind == "raid" or e.kind == "dungeon")
end

local function CleanList(list, max)
    if type(list) ~= "table" then return {} end
    for i = #list, 1, -1 do if not ValidEntry(list[i]) then table.remove(list, i) end end
    while #list > max do table.remove(list, 1) end
    return list
end

-- Migration: fehlende Felder ergänzen, Kaputtes entfernen; mehrfach ausführbar
function Lk.Migrate(t)
    t.chars = type(t.chars) == "table" and t.chars or {}
    for name, c in pairs(t.chars) do
        if type(name) ~= "string" or type(c) ~= "table" then
            t.chars[name] = nil
        else
            c.list = CleanList(c.list, Lk.MAX_ENTRIES)
            c.manual = CleanList(c.manual, Lk.MAX_MANUAL)
            c.t = Num(c.t, 0) or 0
        end
    end
end
function Lk.DB() return ns.Store("lockoutData", Lk.VERSION, Lk.Migrate) end

-- Instanz aus der GuildPride-Liste zu einem Namen aus dem Spiel (oder Schlüssel)
local function Match(name, kind)
    local I = ns.Instances
    if not I then return nil end
    if type(name) == "string" then
        local x = I.Find(kind or "raid", name:lower()) or I.Find("dungeon", name:lower()) or I.Find("raid", name:lower())
        if x then return x end
        return I.ByZone(name)
    end
end
Lk.Match = Match

---------------------------------------------------------------------
-- Aus dem Spiel lesen
---------------------------------------------------------------------
-- → Liste der gültigen Sperren, nil wenn das Spiel die Funktionen nicht hat
function Lk.ReadAPI(now)
    if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then return nil end
    local ok, n = pcall(GetNumSavedInstances)
    n = ok and Num(n, 0, 200)
    if not n then return nil end
    local out = {}
    for i = 1, n do
        local ok2, name, id, reset, _, locked, extended, _, isRaid, maxPlayers, diffName, numEnc, encProg = pcall(GetSavedInstanceInfo, i)
        local left = ok2 and Num(reset, 1, MAX_LEFT)
        if left and type(name) == "string" and not Secret(name) and locked == true then
            local inst = Match(name, isRaid and "raid" or "dungeon")
            local e = {
                n = ns.Clean(name, 60), key = inst and inst.key or nil,
                kind = (isRaid == true and "raid") or (inst and inst.kind) or "dungeon",
                diff = type(diffName) == "string" and not Secret(diffName) and ns.Clean(diffName, 30) or nil,
                size = Num(maxPlayers, 1, 80), exp = math.floor(now + left),
                enc = Num(numEnc, 0, 40), prog = Num(encProg, 0, 40), ext = extended == true or nil,
                id = Num(id, 0), src = "api",
            }
            if e.enc and e.enc > 0 and type(GetSavedInstanceEncounterInfo) == "function" then
                e.bosses = {}
                for j = 1, math.min(e.enc, Lk.MAX_BOSSES) do
                    local ok3, boss, _, killed = pcall(GetSavedInstanceEncounterInfo, i, j)
                    if ok3 and type(boss) == "string" and not Secret(boss) then
                        e.bosses[#e.bosses + 1] = { n = ns.Clean(boss, 40), k = killed == true or nil }
                    end
                end
            end
            out[#out + 1] = e
            if #out >= Lk.MAX_ENTRIES then break end
        end
    end
    return out
end

-- Eigenen Stand merken
function Lk.Save(now)
    now = math.floor(now or GetServerTime())
    local list = Lk.ReadAPI(now)
    if not list then return false end
    local me = ns.Me()
    if type(me) ~= "string" then return false end
    local chars = Lk.DB().chars
    local c = chars[me]
    if type(c) ~= "table" then
        -- Platz schaffen: der am längsten nicht gesehene Charakter fällt weg
        local n, oldest, oldestT = 0, nil, math.huge
        for name, x in pairs(chars) do
            n = n + 1
            if (x.t or 0) < oldestT then oldest, oldestT = name, x.t or 0 end
        end
        if n >= Lk.MAX_CHARS and oldest then chars[oldest] = nil end
        c = { manual = {} }
        chars[me] = c
    end
    local level = Num(UnitLevel and UnitLevel("player"), 1, 100)
    local class = UnitClass and select(2, UnitClass("player"))
    c.t, c.list = now, list
    c.level = level or c.level
    c.class = type(class) == "string" and not Secret(class) and class or c.class
    c.guild = ns.GuildId and ns.GuildId() or nil
    -- Manuelle Einträge, die das Spiel jetzt selbst meldet, sind überholt
    for i = #c.manual, 1, -1 do
        local m = c.manual[i]
        for _, e in ipairs(list) do
            if (m.key and m.key == e.key) or m.n == e.n then table.remove(c.manual, i); break end
        end
    end
    if Lk.Changed then ns.Try(Lk.Changed) end
    return true
end

---------------------------------------------------------------------
-- Manuell eintragen: "Instanz; Stunden bis Reset; Notiz"
---------------------------------------------------------------------
function Lk.ParseManual(text)
    if type(text) ~= "string" then return nil, L["Eingabe fehlt."] end
    local name, hours, note = strsplit(";", text)
    name = strtrim(name or "")
    hours = tonumber(strtrim((hours or ""):gsub(",", ".")))
    if name == "" then return nil, L["Instanz fehlt."] end
    if not hours or hours <= 0 or hours > 31 * 24 then return nil, L["Stunden bis zum Reset: 1 bis 744."] end
    local inst = Match(name)
    return { n = inst and inst.name or ns.Clean(name, 60), key = inst and inst.key or nil,
             kind = inst and inst.kind or "raid", hours = hours, note = note and ns.Clean(strtrim(note), 60) or nil }
end

function Lk.AddManual(char, text, now)
    now = now or GetServerTime()
    local e, err = Lk.ParseManual(text)
    if not e then return false, err end
    char = char or ns.Me()
    local chars = Lk.DB().chars
    local c = chars[char]
    if type(c) ~= "table" then c = { t = 0, list = {}, manual = {} }; chars[char] = c end
    -- dieselbe Instanz ersetzt den alten Eintrag (kein Doppel)
    for i = #c.manual, 1, -1 do
        if (e.key and c.manual[i].key == e.key) or c.manual[i].n == e.n then table.remove(c.manual, i) end
    end
    if #c.manual >= Lk.MAX_MANUAL then table.remove(c.manual, 1) end
    c.manual[#c.manual + 1] = { n = e.n, key = e.key, kind = e.kind, exp = math.floor(now + e.hours * 3600), note = e.note, src = "manual" }
    if Lk.Changed then ns.Try(Lk.Changed) end
    return true
end

function Lk.RemoveManual(char, n)
    local c = Lk.DB().chars[char]
    if type(c) ~= "table" then return false end
    for i = #c.manual, 1, -1 do
        if c.manual[i].n == n then table.remove(c.manual, i); return true end
    end
    return false
end

---------------------------------------------------------------------
-- Auswertung (ohne Fenster prüfbar)
---------------------------------------------------------------------
-- Untere Stufe aus "13–18" / "60"
local function MinLevel(s) return tonumber(tostring(s or ""):match("^(%d+)")) end
local function MaxLevel(s) return tonumber(tostring(s or ""):match("(%d+)%D*$")) end

-- Alle Charaktere: aus den Sperren und aus der Twink-Übersicht → { { name, level, class, c } } nach Name
function Lk.Chars()
    local out, seen = {}, {}
    for name, c in pairs(Lk.DB().chars) do
        seen[name] = true
        out[#out + 1] = { name = name, level = c.level, class = c.class, c = c }
    end
    local tw = type(GuildPrideDB) == "table" and type(GuildPrideDB.twinkInfo) == "table" and GuildPrideDB.twinkInfo or {}
    for name, t in pairs(tw) do
        if type(name) == "string" and type(t) == "table" and not seen[name] then
            out[#out + 1] = { name = name, level = Num(t.level, 1, 100), class = t.class, c = nil }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Gültige Sperren eines Charakters (Spiel vor manuell) → Liste, [key/name] = Eintrag
function Lk.Active(c, now)
    local out, by = {}, {}
    if type(c) ~= "table" then return out, by end
    for _, src in ipairs({ c.list or {}, c.manual or {} }) do
        for _, e in ipairs(src) do
            local id = e.key or e.n
            if ValidEntry(e) and e.exp > now and not by[id] then
                by[id] = e
                out[#out + 1] = e
            end
        end
    end
    table.sort(out, function(a, b) return a.exp < b.exp end)
    return out, by
end

-- Noch verfügbare Instanzen für eine Stufe (kind: "raid", "dungeon" oder nil = beide)
function Lk.Free(level, by, kind)
    local I, out = ns.Instances, {}
    if not (I and I.list) then return out end
    for _, k in ipairs({ "raid", "dungeon" }) do
        if not kind or kind == k then
            for _, x in ipairs(I.list[k] or {}) do
                local lo, hi = MinLevel(x.level), MaxLevel(x.level)
                local fits = level and lo and level >= lo and (k == "raid" or not hi or level <= hi + 5)
                if fits and not (by and by[x.key]) then out[#out + 1] = x end
            end
        end
    end
    return out
end

-- Bosse als Text "2/5"
function Lk.Progress(e)
    if e.bosses and #e.bosses > 0 then
        local k = 0
        for _, b in ipairs(e.bosses) do if b.k then k = k + 1 end end
        return k, #e.bosses
    end
    if e.enc and e.enc > 0 then return e.prog or 0, e.enc end
    return nil
end

-- Zeilen fürs Fenster. f = { kind = nil|"raid"|"dungeon", char = nil|Name, show = "all"|"saved"|"free" }
function Lk.Rows(f, now)
    f, now = f or {}, now or GetServerTime()
    local rows = {}
    for _, ch in ipairs(Lk.Chars()) do
        if not f.char or f.char == ch.name then
            local active, by = Lk.Active(ch.c, now)
            local mine = {}
            if f.show ~= "free" then
                for _, e in ipairs(active) do
                    if not f.kind or f.kind == e.kind then mine[#mine + 1] = { state = e.src == "manual" and "manual" or "saved", e = e } end
                end
            end
            if f.show ~= "saved" then
                for _, x in ipairs(Lk.Free(ch.level, by, f.kind)) do mine[#mine + 1] = { state = "free", inst = x } end
            end
            if #mine > 0 or f.char then
                rows[#rows + 1] = { head = true, name = ch.name, level = ch.level, class = ch.class, seen = ch.c and ch.c.t or nil }
                for _, r in ipairs(mine) do r.name = ch.name; rows[#rows + 1] = r end
            end
        end
    end
    return rows
end

-- Nächste Resets: { { name, e, left } } (früheste zuerst), dazu Tages- und Wochenreset aus dem Spiel
function Lk.NextResets(now, n)
    now = now or GetServerTime()
    local out = {}
    for _, ch in ipairs(Lk.Chars()) do
        for _, e in ipairs((Lk.Active(ch.c, now))) do out[#out + 1] = { name = ch.name, e = e, left = e.exp - now } end
    end
    table.sort(out, function(a, b) return a.left < b.left end)
    while n and #out > n do table.remove(out) end
    return out, ns.DailyResetIn(), ns.WeeklyResetIn()
end

-- Bald ablaufende, nicht fertige Sperren (für Erinnerung und Tagesplaner): innerhalb von within Sekunden
function Lk.Expiring(now, within)
    local out = {}
    for _, r in ipairs((Lk.NextResets(now))) do
        local k, n = Lk.Progress(r.e)
        if r.left <= within and k and n and k < n then out[#out + 1] = { name = r.name, e = r.e, left = r.left, k = k, n = n } end
    end
    return out
end

---------------------------------------------------------------------
-- Gilde: freiwillig teilen
---------------------------------------------------------------------
local function GuildDB() return ns.GuildTable("lockouts") end

-- Eigene Charaktere dieser Gilde mit Stufe, Klasse und gesperrten Raids
function Lk.ShareList(now)
    local gid, out = ns.GuildId and ns.GuildId(), {}
    if not gid then return out end
    for _, ch in ipairs(Lk.Chars()) do
        local c = ch.c
        if c and c.guild == gid and #out < Lk.MAX_SHARE_CHARS then
            local raids = {}
            for _, e in ipairs((Lk.Active(c, now))) do
                if e.kind == "raid" and e.key and #raids < Lk.MAX_SHARE_RAIDS then raids[#raids + 1] = e.key .. ":" .. e.exp end
            end
            local name = ch.name:gsub("[,%s]", "")
            out[#out + 1] = ("%s,%d,%s,%s"):format(name, c.level or 0, tostring(c.class or ""):gsub("[^A-Z]", ""), table.concat(raids, "+"))
        end
    end
    return out
end

local myVer = 0
function Lk.Send(target, withdraw)
    if not IsInGuild() or type(GuildPrideDB) ~= "table" then return end
    if not withdraw and not Lk.Sharing() then return end
    local now = math.floor(GetServerTime())
    myVer = math.max(now, myVer + 1)
    local list = withdraw and {} or Lk.ShareList(now)
    ns.Queue("LKO", target, Lk.PROTO, myVer, unpack(list))
end

-- Eine Charakterzeile prüfen → { name, level, class, raids } oder nil
function Lk.DecodeChar(s, now)
    if type(s) ~= "string" or #s > 200 then return nil end
    local name, level, class, raids = s:match("^([^,%s]+),(%d+),([A-Z]*),(.*)$")
    level = Num(level, 1, 100)
    if not name or #name > 48 or not level then return nil end
    local out, n = { name = name, level = level, class = class ~= "" and class or nil, raids = {} }, 0
    for key, exp in (raids or ""):gmatch("([%w_]+):(%d+)") do
        exp = Num(exp, now - 60, now + MAX_LEFT)
        if exp and ns.Instances and ns.Instances.Find("raid", key) and n < Lk.MAX_SHARE_RAIDS then
            out.raids[key] = exp
            n = n + 1
        end
    end
    return out
end

ns.On("LKO", function(payload, sender)
    if sender == ns.Me() or ns.Forwarded or not ns.IsGuildMember(sender) then return end
    local parts = { strsplit(SEP, payload or "") }
    if parts[1] ~= Lk.PROTO then return end   -- neuere Protokolle: nicht raten
    local now = GetServerTime()
    local ver = Num(parts[2], 1, now + 300)
    if not ver or #parts > 2 + Lk.MAX_SHARE_CHARS then return end
    local db = GuildDB()
    local old = db[sender]
    if type(old) == "table" and (old.ver or 0) >= ver then return end
    local chars = {}
    for i = 3, #parts do
        local c = Lk.DecodeChar(parts[i], now)
        if c then chars[#chars + 1] = c end
    end
    if #chars == 0 then db[sender] = nil; if Lk.Changed then ns.Try(Lk.Changed) end return end   -- zurückgezogen
    if type(old) ~= "table" then
        local n = 0
        for _ in pairs(db) do n = n + 1 end
        if n >= Lk.MAX_SENDERS then return end
    end
    db[sender] = { ver = ver, t = now, chars = chars }
    if Lk.Changed then ns.Try(Lk.Changed) end
end)

ns.On("LKQ", function(_, sender)
    if sender == ns.Me() or not Lk.Sharing() then return end
    ns.AnswerSoon("LKO", function() Lk.Send() end)
end)

-- Offiziere: geteilte Charaktere, die für einen Raid frei sind (Stufe reicht, keine Sperre bis at)
-- → { { owner, name, level, class } }
function Lk.GuildFree(key, at)
    local I = ns.Instances
    local inst = I and I.Find("raid", key)
    local out = {}
    if not inst then return out end
    local lo, now = MinLevel(inst.level) or 1, GetServerTime()
    at = at or now
    for owner, rec in pairs(GuildDB()) do
        if type(rec) == "table" and type(rec.chars) == "table" and now - (rec.t or 0) <= 8 * 86400 and ns.IsGuildMember(owner) then
            for _, c in ipairs(rec.chars) do
                local exp = c.raids and c.raids[key]
                if (c.level or 0) >= lo and not (exp and exp > at) then
                    out[#out + 1] = { owner = owner, name = c.name, level = c.level, class = c.class }
                end
            end
        end
    end
    table.sort(out, function(a, b) if a.owner ~= b.owner then return a.owner < b.owner end return a.name < b.name end)
    return out
end

-- Geplante Raid-Events der nächsten 14 Tage mit freien geteilten Charakteren
function Lk.PlannedRaids(now)
    now = now or GetServerTime()
    local out = {}
    for _, e in pairs(ns.GuildTable("events")) do
        if type(e) == "table" and not e.deleted and e.kind == "raid" and type(e.inst) == "string" and type(e.t) == "number"
            and e.t > now and e.t <= now + 14 * 86400 then
            local free, owners = Lk.GuildFree(e.inst, e.t), {}
            local nOwners = 0
            for _, f in ipairs(free) do if not owners[f.owner] then owners[f.owner] = true; nOwners = nOwners + 1 end end
            out[#out + 1] = { e = e, free = free, players = nOwners }
        end
    end
    table.sort(out, function(a, b) return a.e.t < b.e.t end)
    return out
end

-- Alte Gildendaten wegräumen (älter als 8 Tage oder kein Mitglied mehr)
function Lk.PruneGuild(now)
    now = now or GetServerTime()
    local db, n = GuildDB(), 0
    for owner, rec in pairs(db) do
        if type(rec) ~= "table" or now - (tonumber(rec.t) or 0) > 8 * 86400 then db[owner] = nil; n = n + 1 end
    end
    return n
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { view = "mine", kind = nil, char = nil, show = "all", raid = nil }
local KIND_LABEL = { [false] = "Alle Instanzen", raid = "Nur Raids", dungeon = "Nur Dungeons" }
local SHOW_LABEL = { all = "Gespeichert und frei", saved = "Nur gespeicherte", free = "Nur verfügbare" }

local function Colored(class, text)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return type(c) == "table" and type(c.colorStr) == "string" and ("|c%s%s|r"):format(c.colorStr, text) or ("|cfff0c88c%s|r"):format(text)
end

function Lk.Lines(rows, now)
    local lines, list = {}, {}
    for _, r in ipairs(rows) do
        local text, entry
        if r.head then
            local seen = r.seen and r.seen > 0 and ("  |cff888888" .. (L["Stand: %s"]):format(ns.FormatDay(r.seen, true)) .. "|r") or ""
            text = Colored(r.class, Ambiguate(r.name, "none")) .. (r.level and ("  |cff999999" .. (L["Stufe %d"]):format(r.level) .. "|r") or "") .. seen
            entry = {}
        elseif r.state == "free" then
            text = ("   |cff40ff40%s|r  %s  |cff888888%s|r"):format(L["frei"], r.inst.name, r.inst.kind == "raid" and L["Raid"] or L["Dungeon"])
            entry = { tip = r.inst.name }
        else
            local e = r.e
            local k, n = Lk.Progress(e)
            local prog = k and (" · " .. (L["%d/%d Bosse"]):format(k, n)) or ""
            local src = r.state == "manual" and ("  |cffffb040" .. L["(manuell)"] .. "|r") or ""
            text = ("   |cffff9040%s|r  %s%s  |cffaaaaaa%s%s|r%s"):format(L["gespeichert"], e.n, e.diff and (" (" .. e.diff .. ")") or "",
                L["Reset in "] .. ns.Countdown(e.exp - now), prog, src)
            local more = {}
            for _, b in ipairs(e.bosses or {}) do more[#more + 1] = (b.k and "|cffff6060✗|r " or "|cff40ff40○|r ") .. b.n end
            if e.note then more[#more + 1] = e.note end
            if r.state == "manual" then more[#more + 1] = L["Rechtsklick: manuellen Eintrag löschen"] end
            local who, name = r.name, e.n
            entry = { tip = e.n, tipMore = more, right = r.state == "manual" and function()
                Lk.RemoveManual(who, name); Lk.Refresh() end or nil }
        end
        lines[#lines + 1] = text
        list[#list + 1] = entry
    end
    return lines, list
end

-- Offiziersansicht: frei für jeden Raid, dann geplante Raid-Events
function Lk.GuildLines(now)
    local lines, I = {}, ns.Instances
    for _, x in ipairs(I and I.list and I.list.raid or {}) do
        local free = Lk.GuildFree(x.key, now)
        local names = {}
        for i, f in ipairs(free) do
            if i > 12 then names[#names + 1] = "…"; break end
            names[#names + 1] = Colored(f.class, Ambiguate(f.name, "none"))
        end
        lines[#lines + 1] = ("|cffffd100%s|r  %s"):format(x.name, (L["%d Charaktere frei"]):format(#free))
        if #names > 0 then lines[#lines + 1] = "   " .. table.concat(names, ", ") end
    end
    local planned = Lk.PlannedRaids(now)
    if #planned > 0 then
        lines[#lines + 1] = "|cffffd100" .. L["Geplante Raids"] .. "|r"
        for _, p in ipairs(planned) do
            lines[#lines + 1] = ("   %s · %s · %s"):format(ns.Clean(p.e.title, 40), ns.FormatDate(p.e.t, "short"),
                (L["%d Spieler mit freiem Charakter (nur geteilte Daten)"]):format(p.players))
        end
    end
    if #lines == 0 then lines[1] = L["Noch keine geteilten Instanz-IDs. Mitglieder teilen sie nur, wenn sie es selbst einschalten."] end
    return lines
end

function Lk.Refresh()
    if not (win and win:IsShown()) then return end
    local now = GetServerTime()
    local officer = ns.IsOfficer and ns.IsOfficer()
    if state.view == "guild" and not officer then state.view = "mine" end
    local daily, weekly = ns.DailyResetIn(), ns.WeeklyResetIn()
    local parts = {}
    if daily then parts[#parts + 1] = L["Tagesreset in "] .. ns.Countdown(daily) end
    if weekly then parts[#parts + 1] = L["Wochenreset in "] .. ns.Countdown(weekly) end
    win.sub:SetText(table.concat(parts, " · ") .. (#parts > 0 and "  ·  " or "") .. L["Rechtsklick auf manuelle Einträge löscht sie."])
    if state.view == "guild" then
        win.list = {}
        win:SetLines(Lk.GuildLines(now))
    else
        local lines, list = Lk.Lines(Lk.Rows({ kind = state.kind, char = state.char, show = state.show }, now), now)
        win.list = list
        win:SetLines(lines)
    end
    local mine = state.view ~= "guild"
    for _, b in ipairs({ win.kind, win.char, win.show, win.add }) do b:SetShown(mine) end
    win.kind:SetText(L[KIND_LABEL[state.kind or false]])
    win.char:SetText(state.char and Ambiguate(state.char, "none") or L["Alle Charaktere"])
    win.show:SetText(L[SHOW_LABEL[state.show]])
    win.guild:SetShown(officer and true or false)
    win.guild:SetText(mine and L["Gilde"] or L["Meine Charaktere"])
end

local function NextChar()
    local list = Lk.Chars()
    if not state.char then state.char = list[1] and list[1].name; return end
    for i, c in ipairs(list) do
        if c.name == state.char then state.char = list[i + 1] and list[i + 1].name or nil; return end
    end
    state.char = nil
end

function Lk.Open(on)
    if not Lk.Wanted() then ns.Print(L["Instanz-IDs sind aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideLockouts", title = L["Instanz-IDs und Resets"], rows = 18, width = 600, extra = 44,
            empty = L["Noch keine Daten. Einmal einloggen genügt; Twinks erscheinen, sobald du sie gespielt hast."] })
        win.kind = ns.WinButton(win, L["Alle Instanzen"], 110)
        win.char = ns.WinButton(win, L["Alle Charaktere"], 120, win.kind)
        win.show = ns.WinButton(win, L["Gespeichert und frei"], 140, win.char)
        win.add = ns.WinButton(win, L["Manuell …"], 90, win.show)
        win.guild = ns.WinButton(win, L["Gilde"], 90, win.add)
        win.kind:SetScript("OnClick", function()
            state.kind = (state.kind == nil and "raid") or (state.kind == "raid" and "dungeon") or nil
            win.offset = 0; Lk.Refresh()
        end)
        win.char:SetScript("OnClick", function() NextChar(); win.offset = 0; Lk.Refresh() end)
        win.show:SetScript("OnClick", function()
            state.show = (state.show == "all" and "saved") or (state.show == "saved" and "free") or "all"
            win.offset = 0; Lk.Refresh()
        end)
        win.add:SetScript("OnClick", function()
            local who = state.char or ns.Me()
            ns.AskLine((L["Sperre für %s eintragen: Instanz; Stunden bis Reset; Notiz"]):format(Ambiguate(who or "?", "none")), "", function(text)
                local ok, err = Lk.AddManual(who, text)
                if not ok then ns.Print(err) end
                Lk.Refresh()
            end)
        end)
        win.guild:SetScript("OnClick", function()
            state.view = state.view == "guild" and "mine" or "guild"
            if state.view == "guild" and IsInGuild() then ns.Queue("LKQ", nil, Lk.PROTO) end
            win.offset = 0; Lk.Refresh()
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function()
            win.offset = 0
            if RequestRaidInfo then pcall(RequestRaidInfo) end
            Lk.Refresh()
        end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then Lk.Refresh() end
end
Lk.Window = function() return win end
Lk.State = state
Lk.Changed = function() Lk.Refresh(); if ns.RefreshUI then ns.RefreshUI() end end

---------------------------------------------------------------------
-- Erinnerung, Dashboard, Tagesplaner
---------------------------------------------------------------------
function Lk.Remind(now)
    if not (Lk.Wanted() and OptOn("lockoutRemind")) then return 0 end
    local list = Lk.Expiring(now or GetServerTime(), 86400)
    for i, r in ipairs(list) do
        if i > 3 then break end
        ns.Print((L["%s: %s setzt in %s zurück – %d von %d Bossen offen."]):format(Ambiguate(r.name, "none"), r.e.n,
            ns.Countdown(r.left), r.n - r.k, r.n))
    end
    return #list
end

if ns.Widgets then
    ns.Widgets.Register({ key = "lockouts", order = 10, label = L["Instanzstatus und nächste Resets"], wanted = Lk.Wanted,
        row = function(now)
            local list, _, weekly = Lk.NextResets(now, 1)
            local saved = 0
            for _, ch in ipairs(Lk.Chars()) do saved = saved + #(Lk.Active(ch.c, now)) end
            local nxt = list[1]
            local sub = nxt and (L["nächster Reset: %s (%s) in %s"]):format(nxt.e.n, Ambiguate(nxt.name, "none"), ns.Countdown(nxt.left))
                or (weekly and (L["Wochenreset in "] .. ns.Countdown(weekly))) or nil
            return { text = (L["Instanz-IDs: %d gespeichert"]):format(saved), sub = sub, click = function() Lk.Open(true) end }
        end })
end

if ns.AddPlannerSource then
    ns.AddPlannerSource("lockouts", function(add, ctx)
        if not Lk.Wanted() then return end
        for i, r in ipairs(Lk.Expiring(ctx.now, 2 * 86400)) do
            if i > 3 then break end
            add({ id = "lockout:" .. r.name .. ":" .. (r.e.key or r.e.n), prio = r.left <= 86400 and 15 or 35, kind = "dungeon", char = r.name,
                  text = (L["Instanz-ID nutzen: %s – %d von %d Bossen offen"]):format(r.e.n, r.n - r.k, r.n),
                  sub = (L["%s · Reset in %s"]):format(Ambiguate(r.name, "none"), ns.Countdown(r.left)),
                  click = function() Lk.Open(true) end })
        end
    end, nil, L["Instanz-IDs vor dem Reset"])
end

---------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "UPDATE_INSTANCE_INFO", "ENCOUNTER_END", "PLAYER_REGEN_ENABLED")
local askAfterFight = false
ev:SetScript("OnEvent", function(_, event)
    if type(GuildPrideDB) ~= "table" or not Lk.Wanted() then return end
    if event == "PLAYER_LOGIN" then
        C_Timer.After(15, function()
            if RequestRaidInfo then pcall(RequestRaidInfo) end
            C_Timer.After(5, function()
                ns.Try(Lk.Remind)
                ns.Try(Lk.PruneGuild)
                if Lk.Sharing() then Lk.Send() end
            end)
        end)
    elseif event == "UPDATE_INSTANCE_INFO" then
        ns.Debounce("lockoutsRead", 1, function()
            local before = Lk.Sharing() and table.concat(Lk.ShareList(GetServerTime()), ";")
            ns.Try(Lk.Save)
            if before and before ~= table.concat(Lk.ShareList(GetServerTime()), ";") then Lk.Send() end
        end)
    elseif event == "ENCOUNTER_END" then
        askAfterFight = true
    elseif event == "PLAYER_REGEN_ENABLED" and askAfterFight then
        askAfterFight = false
        ns.Debounce("lockoutsAsk", 5, function() if RequestRaidInfo then pcall(RequestRaidInfo) end end)
    end
end)

ns.Command({ "ids", "lockouts", "resets", "sperren" }, function() Lk.Open() end)
