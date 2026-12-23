-- GuildPride Auktionshaus: Preis-Speicher und Preisvorschlag
-- Gespeichert in GuildPrideAHDB[Realm][Seite][Schlüssel]:
--   own  = { p, q, t }                    jüngster eigener Scan (Stückpreis in Kupfer)
--   srv  = { p, q, t, from = { [Name] = p }, seen = { [Name] = t } }   jüngster Wert vom Server
--   hist = { { d, p, m }, … }             Tagesminimum p je Tag, höchstens 30 (eigene Scans; Tage ohne
--                                         eigenen Scan auch von anderen GuildPride-Spielern, AH.MergeHistory),
--                                         m = Median der Angebote des letzten Scans am Tag (nur, wenn er über
--                                         dem Minimum liegt; nur die letzten 14 Tage, ältere werden verdichtet)
-- Obergrenzen: 30 Tage je Gegenstand, Verlauf für höchstens AH.HIST_KEYS_MAX Gegenstände insgesamt
-- (beim Aufräumen verliert zuerst den Verlauf, was am längsten nicht mehr gesehen wurde).
-- Seit 2.42 liegt ein Eintrag gepackt als Text da (spart Speicher und Ladezeit), zum Beispiel
--   "2|o 2s 7 1njchs|s 32 4 1njchs|f Anna=32@1njchs|h g12:3c 2:2s"   (Zahlen zur Basis 36, Zeiten ab T0,
--   Tage als Abstand zum vorigen; ein einziger Tag, der dem eigenen Preis gleicht, steht nicht extra da)
-- Einträge der ersten Fassung ("1|…", bis 2.43) bleiben lesbar.
-- Beim ersten Zugriff (AH.Entry) wird er wieder zur Tabelle, beim Ausloggen und nach dem
-- Einloggen (in Häppchen) gepackt. Tabellen aus älteren Versionen bleiben lesbar.
local ADDON, GP = ...
GP.AH = GP.AH or {}
local AH = GP.AH

local DAY = 86400
local OWN_FRESH = 3600          -- eigener Preis gilt als frisch für den Vorschlag
local SRV_MAX_AGE = 7 * DAY
local OWN_MAX_AGE = 30 * DAY
local SUFFIX_MAX_AGE = 14 * DAY   -- zufällig verzauberte Gegenstände ("ID.Suffix"): selten zweimal gleich
local MAX_FROM = 5
local MAX_HIST = 30   -- bis 2.37: 7
local MEDIAN_DAYS = 14          -- Tagesmedian nur so lange behalten (Verdichtung)
local OUTLIER = 5               -- fremde Tagespreise, die mehr als 5-fach vom eigenen Verlauf abweichen, zählen nicht
AH.HIST_KEYS_MAX = 6000         -- Verlauf für höchstens so viele Gegenstände (alle Realms und Seiten)
local SPREAD = 1.25             -- Serverpreise höchstens 25 % auseinander

local side
local FACTION = { Alliance = "A", Horde = "H" }

function AH.Side()
    return side or FACTION[(UnitFactionGroup("player"))] or "N"
end
function AH.SetSide(s) side = s end

function AH.Key(itemID, suffixID)
    itemID, suffixID = tonumber(itemID), tonumber(suffixID)
    if not itemID then return nil end
    if suffixID and suffixID ~= 0 then return itemID .. "." .. suffixID end
    return tostring(itemID)
end

-- item:ID:Verzauberung:Edelstein1-4:Suffix:…
function AH.KeyFromLink(link)
    if type(link) ~= "string" then return nil end
    local body = link:match("item:([%-%d:]+)")
    if not body then return nil end
    local f, i = {}, 0
    for v in (body .. ":"):gmatch("([^:]*):") do i = i + 1; f[i] = v end
    return AH.Key(f[1], f[7])
end

-- Seit Blizzards Hotfix vom 20.11.2026 fehlt oft der Realm-Name: dann der zuletzt bekannte
-- (GP.RealmName, GuildPride.lua); was solange unter „“ oder „?“ lag, kommt dazu
local function Realm()
    local r = GP.RealmName and GP.RealmName(true)
    if type(r) ~= "string" or r == "" then r = GetNormalizedRealmName and GetNormalizedRealmName() end
    if type(r) ~= "string" or r == "" then r = GetRealmName and GetRealmName() end
    return type(r) == "string" and r ~= "" and r or "?"
end
AH.Realm = Realm

-- Packen und Auspacken
local T0 = 1700000000
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function Num(v)
    if not v then return "-" end
    if v < 0 or v ~= math.floor(v) or v > 2 ^ 52 then return "~" .. ("%.14g"):format(v) end
    if v == 0 then return "0" end
    local out = ""
    while v > 0 do
        local r = v % 36
        out = DIGITS:sub(r + 1, r + 1) .. out
        v = (v - r) / 36
    end
    return out
end
local function Read(x)
    if x:sub(1, 1) == "~" then return tonumber(x:sub(2)) end
    return tonumber(x, 36)
end
local function Time(t) return t and Num(t - T0) or "-" end
local function ReadTime(x)
    local v = Read(x)
    return v and v + T0
end
local function OwnDay(o) return math.floor(o.t / DAY) end
local function Pack(e)
    local out = { "2" }
    local o, s, hist = e.own, e.srv, e.hist
    if o then out[#out + 1] = "o " .. Num(o.p) .. " " .. Num(o.q) .. " " .. Time(o.t) end
    if s then
        out[#out + 1] = "s " .. Num(s.p) .. " " .. Num(s.q) .. " " .. Time(s.t)
        local f = {}
        for name, p in pairs(s.from or {}) do
            f[#f + 1] = name:gsub("[|;=@%c]", "") .. "=" .. Num(p) .. "@" .. Time(s.seen and s.seen[name])
        end
        if #f > 0 then out[#out + 1] = "f " .. table.concat(f, ";") end
    end
    if hist and #hist > 0 then
        local same = o and #hist == 1 and hist[1].d == OwnDay(o) and hist[1].p == o.p
        if not same then
            local h, last = {}, 0
            for i, d in ipairs(hist) do h[i] = Num(d.d - last) .. ":" .. Num(d.p); last = d.d end
            out[#out + 1] = "h " .. table.concat(h, " ")
        end
        -- Tagesmedian: eigener Abschnitt, ältere Versionen überspringen ihn
        local m, last = {}, 0
        for _, d in ipairs(hist) do
            if d.m and d.m > d.p then m[#m + 1] = Num(d.d - last) .. ":" .. Num(d.m); last = d.d end
        end
        if #m > 0 then out[#out + 1] = "m " .. table.concat(m, " ") end
    elseif o then
        out[#out + 1] = "n x"      -- eigener Preis ohne Tagesverlauf
    end
    return table.concat(out, "|")
end
local function Unpack(text)
    local e, v = {}, text:sub(1, 2)
    if v ~= "1|" and v ~= "2|" then return e end
    local n, t = tonumber, tonumber
    if v == "2|" then n, t = Read, ReadTime end
    local bare = v == "1|"
    local medians   -- [Tag] = Median (Abschnitt "m")
    for kind, body in text:gmatch("|(%a) ([^|]*)") do
        if kind == "o" or kind == "s" then
            local p, q, at = body:match("^(%S+) (%S+) (%S+)$")
            if p then p, q, at = n(p), n(q), t(at) end
            if kind == "o" and p and at then e.own = { p = p, q = q or 0, t = at }
            elseif kind == "s" and at then e.srv = { p = p, q = q or 0, t = at, from = {}, seen = {} } end
        elseif kind == "f" and e.srv then
            for name, p, seen in body:gmatch("([^;=]+)=([^;@]+)@([^;]+)") do
                e.srv.from[name], e.srv.seen[name] = n(p), t(seen)
            end
        elseif kind == "h" then
            local h, last = {}, 0
            for d, p in body:gmatch("([%w~]+):(%S+)") do
                d, p = n(d), n(p)
                if d and p then
                    if v == "2|" then d = d + last; last = d end
                    h[#h + 1] = { d = d, p = p }
                end
            end
            if #h > 0 then e.hist = h end
        elseif kind == "m" and v == "2|" then
            local last = 0
            medians = medians or {}
            for d, p in body:gmatch("([%w~]+):(%S+)") do
                d, p = n(d), n(p)
                if d and p then d = d + last; last = d; medians[d] = p end
            end
        elseif kind == "n" then
            bare = true
        end
    end
    if not bare and not e.hist and e.own then e.hist = { { d = OwnDay(e.own), p = e.own.p } } end
    if medians and e.hist then
        for _, h in ipairs(e.hist) do
            local m = medians[h.d]
            if m and m > h.p then h.m = m end
        end
    end
    return e
end
local function UnpackSides(realm)
    for _, items in pairs(realm) do
        if type(items) == "table" then
            for key, e in pairs(items) do if type(e) == "string" then items[key] = Unpack(e) end end
        end
    end
end

function AH.Store()
    if type(GuildPrideAHDB) ~= "table" then GuildPrideAHDB = {} end
    local r = Realm()
    GuildPrideAHDB[r] = GuildPrideAHDB[r] or {}
    if r ~= "?" and GP.MergeSaved then
        for _, old in ipairs({ "", "?" }) do
            if type(GuildPrideAHDB[old]) == "table" then
                UnpackSides(GuildPrideAHDB[r]); UnpackSides(GuildPrideAHDB[old])
                GP.MergeSaved(GuildPrideAHDB[r], GuildPrideAHDB[old])
                GuildPrideAHDB[old] = nil
            end
        end
    end
    local s = AH.Side()
    GuildPrideAHDB[r][s] = GuildPrideAHDB[r][s] or {}
    return GuildPrideAHDB[r][s]
end

local function Entry(key, create)
    local st = AH.Store()
    local e = st[key]
    if type(e) == "string" then e = Unpack(e); st[key] = e end
    if not e and create then e = {}; st[key] = e end
    return e
end
AH.Entry = Entry

-- Median einer Zahlenliste (nil bei leerer Liste)
function AH.MedianOf(list)
    local v = {}
    for _, x in ipairs(list or {}) do if type(x) == "number" then v[#v + 1] = x end end
    if #v == 0 then return nil end
    table.sort(v)
    local m = math.floor((#v + 1) / 2)
    if #v % 2 == 1 then return v[m] end
    return math.floor((v[m] + v[m + 1]) / 2 + 0.5)
end

-- Median der Angebote, gewichtet nach Stückzahl (units[i] Stückpreis, weights[i] Menge).
-- Ein einzelnes Lockangebot oder ein Wucherpreis verschiebt ihn kaum.
function AH.WeightedMedian(units, weights)
    local n = type(units) == "table" and #units or 0
    if n == 0 then return nil end
    local idx, total = {}, 0
    local function W(i) return math.max(1, tonumber(weights and weights[i]) or 1) end
    for i = 1, n do idx[i] = i; total = total + W(i) end
    table.sort(idx, function(a, b) return units[a] < units[b] end)
    local acc = 0
    for _, i in ipairs(idx) do
        acc = acc + W(i)
        if acc * 2 >= total then return units[i] end
    end
    return units[idx[n]]
end

-- m (optional): Median der Angebote dieses Scans
function AH.RecordOwn(key, p, q, t, m)
    if not key or not p or p < 1 then return end
    local e = Entry(key, true)
    if e.own and e.own.t and e.own.t > t then return end
    -- Kurz nacheinander gemeldet: das Minimum zählt. Die Menge wird ersetzt, nicht addiert: das Spiel meldet
    -- dasselbe Ergebnis oft mehrmals. Mehrere Seiten einer Suche zählt der Aufrufer zusammen.
    if e.own and t - e.own.t < 120 then
        e.own = { p = math.min(p, e.own.p), q = q or 0, t = t }
    else
        e.own = { p = p, q = q or 0, t = t }
    end
    m = tonumber(m)
    if m then m = math.floor(m) end
    local d = math.floor(t / DAY)
    e.hist = e.hist or {}
    local last = e.hist[#e.hist]
    if last and last.d == d then
        if p < last.p then last.p = p end
        if m then last.m = m > last.p and m or nil end
    elseif not last or last.d < d then
        e.hist[#e.hist + 1] = { d = d, p = p, m = m and m > p and m or nil }
        while #e.hist > MAX_HIST do table.remove(e.hist, 1) end
    end
end

-- Tagespreise anderer GuildPride-Spieler übernehmen: nur Tage, an denen du selbst nichts
-- gesehen hast (deine eigenen Werte überschreibt niemand). list = { { d, p, m }, … }.
-- Ausreißerschutz: mit mindestens 3 eigenen Tagen zählt kein Preis, der mehr als 5-fach davon abweicht.
-- Gibt die Zahl neuer Tage zurück.
function AH.MergeHistory(key, list)
    if not key or type(list) ~= "table" then return 0 end
    local today = math.floor(GetServerTime() / DAY)
    local e = Entry(key, true)
    e.hist = e.hist or {}
    local have, added, prices = {}, 0, {}
    for _, h in ipairs(e.hist) do have[h.d] = true; prices[#prices + 1] = h.p end
    local ref = #prices >= 3 and AH.MedianOf(prices) or nil
    for _, h in ipairs(list) do
        local d, p, m = tonumber(h.d), tonumber(h.p), tonumber(h.m)
        local sane = p and (not ref or (p <= ref * OUTLIER and p * OUTLIER >= ref))
        if d and p and p >= 1 and sane and d <= today and d > today - MAX_HIST and not have[d] then
            p = math.floor(p)
            m = m and math.floor(m)
            e.hist[#e.hist + 1] = { d = d, p = p, m = m and m > p and m <= p * OUTLIER and m or nil }
            have[d], added = true, added + 1
        end
    end
    table.sort(e.hist, function(a, b) return a.d < b.d end)
    while #e.hist > MAX_HIST do table.remove(e.hist, 1) end
    if #e.hist == 0 then e.hist = nil end
    return added
end

function AH.RecordServer(key, p, q, t, sender)
    if not key or not p or not sender then return false end
    local now = GetServerTime()
    if t > now then t = now end          -- Zeit aus der Zukunft: auf jetzt kürzen
    local e = Entry(key, true)
    local s = e.srv
    if not s then s = {}; e.srv = s end
    s.from = s.from or {}
    s.seen = s.seen or {}
    -- Jeder Absender zählt unabhängig vom Zeitstempel; „seen“ ist die Empfangszeit
    s.from[sender] = p
    s.seen[sender] = now
    -- höchstens 5 Absender: den am längsten nicht gehörten entfernen
    local count, oldest, oldestT = 0, nil, nil
    for name in pairs(s.from) do
        count = count + 1
        local st = s.seen[name] or 0
        if not oldestT or st < oldestT then oldest, oldestT = name, st end
    end
    if count > MAX_FROM and oldest and oldest ~= sender then s.from[oldest] = nil; s.seen[oldest] = nil end
    if s.t and t < s.t then return false end
    s.p, s.q, s.t = p, q or 0, t
    -- Preisalarm auch mit Preisen anderer GuildPride-Spieler, wenn du nicht selbst am Auktionshaus bist
    -- (dort melden die eigenen Suchergebnisse)
    if AH.CheckAlerts and not (AH.IsOpen and AH.IsOpen()) then
        local id = tonumber(tostring(key):match("^(%d+)"))
        if id then AH.CheckAlerts({ { itemID = id, min = p } }, true) end
    end
    return true
end

-- Median der Absenderpreise: ein einzelner Ausreißer steuert den Preis nicht
local function Median(from)
    local v = {}
    for _, p in pairs(from or {}) do v[#v + 1] = p end
    if #v == 0 then return nil end
    table.sort(v)
    local m = math.floor((#v + 1) / 2)
    if #v % 2 == 1 then return v[m] end
    return math.floor((v[m] + v[m + 1]) / 2 + 0.5)
end

-- Wie viele GuildPride-Spieler haben einen Preis gemeldet? (für den Tooltip)
function AH.SenderCount(key)
    local e = key and Entry(key)
    local n = 0
    for _ in pairs(e and e.srv and e.srv.from or {}) do n = n + 1 end
    return n
end

function AH.ServerConfirmed(key)
    local e = Entry(key)
    local s = e and e.srv
    if not s or not s.from then return nil end
    local n, sum, lo, hi = 0, 0, nil, nil
    for _, p in pairs(s.from) do
        n, sum = n + 1, sum + p
        lo = (not lo or p < lo) and p or lo
        hi = (not hi or p > hi) and p or hi
    end
    if n < 2 or hi > lo * SPREAD then return nil end
    return math.floor(sum / n + 0.5)
end

function AH.PriceFor(key)
    local e = key and Entry(key)
    if not e then return nil end
    local o, s = e.own, e.srv
    if o and (not s or o.t >= s.t) then return o.p, o.t, "own" end
    if s and s.p then return Median(s.from) or s.p, s.t, "srv" end
    return nil
end

-- Preisverlauf: Tagestiefstwerte (und, wo bekannt, Tagesmedian m), älteste zuerst
function AH.History(key)
    local e = key and Entry(key)
    local out = {}
    for _, h in ipairs(e and e.hist or {}) do out[#out + 1] = { d = h.d, p = h.p, m = h.m } end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

-- Tagespreise nach Tag `since` (nil = alle)
function AH.HistorySince(key, since)
    local out = {}
    for _, h in ipairs(AH.History(key)) do
        if not since or h.d > since then out[#out + 1] = h end
    end
    return out
end

function AH.Suggest(key, freshForeignMin, now)
    if freshForeignMin then return math.max(1, freshForeignMin - 1), "fresh" end
    local e = key and Entry(key)
    if not e then return nil end
    now = now or GetServerTime()
    if e.own and now - e.own.t < OWN_FRESH then return e.own.p, "own" end
    local srv = AH.ServerConfirmed(key)
    if srv then return srv, "server" end
    if e.own then return e.own.p, "old" end
    local h = e.hist and e.hist[#e.hist]
    if h then return h.p, "old" end
    return nil
end

-- Einen Eintrag aufräumen; gepackte bleiben gepackt, mit pack = true werden auch Tabellen gepackt.
-- Gibt den letzten Tag des Verlaufs zurück (nil ohne Verlauf) – für die Obergrenze in CapHistory.
local function PruneEntry(items, key, now, pack)
    local e = items[key]
    local packed = type(e) == "string"
    if packed then e = Unpack(e) end
    if type(e) ~= "table" then items[key] = nil; return end
    if e.srv and now - (e.srv.t or 0) > SRV_MAX_AGE then e.srv = nil end
    local maxAge = tostring(key):find(".", 1, true) and SUFFIX_MAX_AGE or OWN_MAX_AGE
    if e.own and now - (e.own.t or 0) > maxAge then e.own = nil end
    if e.hist then
        local oldMedian = math.floor(now / DAY) - MEDIAN_DAYS
        for i = #e.hist, 1, -1 do
            local h = e.hist[i]
            if now - h.d * DAY > maxAge then table.remove(e.hist, i)
            elseif h.m and h.d <= oldMedian then h.m = nil end   -- Verdichtung: alte Tage nur mit Minimum
        end
        if #e.hist == 0 then e.hist = nil end
    end
    if not e.own and not e.srv and not e.hist then items[key] = nil; return end
    if packed or pack then items[key] = Pack(e) end
    return e.hist and e.hist[#e.hist].d or nil
end

-- Obergrenze für den Verlauf insgesamt: found = { { items, key, letzterTag }, … }.
-- Wer am längsten nicht gesehen wurde, verliert zuerst den Verlauf (eigener Preis bleibt).
-- Gibt die Zahl der gekürzten Einträge zurück.
local function CapHistory(found, max)
    max = tonumber(max) or AH.HIST_KEYS_MAX
    if #found <= max then return 0 end
    table.sort(found, function(a, b)
        if a[3] ~= b[3] then return a[3] < b[3] end
        return tostring(a[2]) < tostring(b[2])
    end)
    local cut = #found - max
    for i = 1, cut do
        local items, key = found[i][1], found[i][2]
        local e = items[key]
        local packed = type(e) == "string"
        if packed then e = Unpack(e) end
        if type(e) == "table" then
            e.hist = nil
            if not e.own and not e.srv then items[key] = nil
            else items[key] = packed and Pack(e) or e end
        end
    end
    return cut
end
AH.CapHistory = CapHistory

-- Alle Einträge aller Realms und Seiten: { items, key }, …
local function AllKeys()
    local list = {}
    for _, sides in pairs(type(GuildPrideAHDB) == "table" and GuildPrideAHDB or {}) do
        if type(sides) == "table" then
            for _, items in pairs(sides) do
                if type(items) == "table" then
                    for key in pairs(items) do list[#list + 1] = { items, key } end
                end
            end
        end
    end
    return list
end

function AH.Prune(now)
    now = now or GetServerTime()
    local found = {}
    for _, a in ipairs(AllKeys()) do
        local last = PruneEntry(a[1], a[2], now)
        if last then found[#found + 1] = { a[1], a[2], last } end
    end
    return CapHistory(found)
end

function AH.PackAll()
    for _, a in ipairs(AllKeys()) do
        local e = a[1][a[2]]
        if type(e) == "table" then a[1][a[2]] = Pack(e) end
    end
end

-- Nach dem Einloggen: aufräumen und packen, je 0,1 s nur ein Häppchen (kein Ruckler)
local BATCH = 300
function AH.PackSoon()
    local list, i, now, found = AllKeys(), 0, GetServerTime(), {}
    local function Step()
        for _ = 1, BATCH do
            i = i + 1
            local a = list[i]
            if not a then CapHistory(found); return end
            if a[1][a[2]] ~= nil then
                local last = PruneEntry(a[1], a[2], now, true)
                if last then found[#found + 1] = { a[1], a[2], last } end
            end
        end
        C_Timer.After(0.1, Step)
    end
    Step()
end

-- Kleiner Ereignis-Verteiler für den Auktionshaus-Teil
local handlers = {}
AH.frame = CreateFrame("Frame")
AH.frame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then geterrorhandler()(err) end
    end
end)
-- Unbekannte Events (altes vs. neues Auktionshaus je nach Client) still überspringen
function AH.Listen(event, fn)
    if not handlers[event] then
        if not pcall(AH.frame.RegisterEvent, AH.frame, event) then return false end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
    return true
end

-- Item-Daten: neuere Clients (WoW Forever) haben nur noch C_Item.*, ältere die globalen Funktionen
function AH.ItemInfo(item)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if f and item then return f(item) end
end
function AH.ItemInfoInstant(item)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if f and item then return f(item) end
end
function AH.ItemIcon(item)
    if not item then return nil end
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(item) end
    return GetItemIcon and GetItemIcon(item) or nil
end
function AH.ItemName(item) return (AH.ItemInfo(item)) end

-- Rezepte (Baupläne, Muster, Formeln): „Fertigkeit 225 · ab Stufe 45“ für die Ergebnisliste.
-- Fertigkeit aus den Skill-Daten (Crafting/GuildPrideCraftSkill.lua). Rezepte selbst verlangen keine
-- Charakterstufe, wohl aber der Berufsrang für diese Fertigkeit (Geselle 10, Experte 20, Fachmann 35,
-- CraftGuides.RANKS); verlangt das Item selbst mehr, gilt das. Rot, solange du die Stufe nicht hast.
-- Ruf: aus dem Tooltip des Spiels („Benötigt Fraktion – Wohlwollend“), rot, wenn er dir noch fehlt.
-- nil, wenn es kein Rezept ist.
local RECIPE_CLASS = 9

-- Charakterstufe für den Rang, der diese Fertigkeit erlaubt
function AH.RecipeLevel(skill)
    local G = GP.CraftGuides
    if not (skill and G and G.RANKS) then return nil end
    for _, r in ipairs(G.RANKS) do
        if skill <= r.max then return r.level, r end
    end
end

-- Ruf-Bedingung aus den Tooltip-Daten: Text, fehlt er dir noch? (nil = keine oder noch nicht geladen)
local repCache = {}
function AH.RecipeRep(itemID)
    if repCache[itemID] == false then return nil end
    local T = C_TooltipInfo
    if not (T and T.GetItemByID) then return nil end
    local ok, data = pcall(T.GetItemByID, itemID)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines == 0 then return nil end
    local fmt = type(ITEM_REQ_REPUTATION) == "string" and ITEM_REQ_REPUTATION or "Requires %s - %s"
    local pat = "^" .. fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
    local text, missing = false, false
    for _, l in ipairs(data.lines) do
        local s = l.leftText
        if type(s) == "string" and not GP.IsSecret(s) then
            local faction, standing = s:match(pat)
            if faction then
                text = (GP.L["Ruf: %s – %s"]):format(faction, standing)
                local c = l.leftColor
                missing = type(c) == "table" and (tonumber(c.r) or 0) > 0.9 and (tonumber(c.g) or 1) < 0.3 or false
                break
            end
        end
    end
    if not text then repCache[itemID] = false end   -- mit Ruf jedes Mal neu lesen: die Farbe ändert sich, wenn du ihn erreichst
    return text or nil, missing
end

function AH.RecipeText(itemID)
    itemID = tonumber(itemID)
    if not itemID then return nil end
    local K = GP.RecipeSkill
    local skill = K and K.Item and K.Item(itemID)
    local _, _, _, _, minLevel, _, _, _, _, _, _, classID = AH.ItemInfo(itemID)
    if not skill and classID ~= RECIPE_CLASS then return nil end
    local parts = {}
    if skill then parts[#parts + 1] = "|cffffd100" .. (GP.L["Fertigkeit %d"]):format(skill) .. "|r" end
    local level = AH.RecipeLevel(skill)
    if type(minLevel) == "number" and minLevel > (level or 1) then level = minLevel end
    if level and level > 1 then
        local mine = UnitLevel and UnitLevel("player") or 0
        local color = (type(mine) == "number" and mine >= level) and "ffffff" or "ff4040"
        parts[#parts + 1] = "|cff" .. color .. (GP.L["ab Stufe %d"]):format(level) .. "|r"
    end
    local rep, missing = AH.RecipeRep(itemID)
    if rep then parts[#parts + 1] = "|cff" .. (missing and "ff4040" or "ffffff") .. rep .. "|r" end
    return #parts > 0 and table.concat(parts, " · ") or nil
end

-- Geldbetrag mit Münz-Symbolen. WoW Forever hat kein globales GetCoinTextureString mehr.
local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
function AH.Money(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    local fns = { C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString, GetCoinTextureString, GetMoneyString }
    for i = 1, 3 do
        local f = fns[i]
        if type(f) == "function" then
            local ok, s = pcall(f, copper)
            if ok and type(s) == "string" then return s end
        end
    end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local out = {}
    if g > 0 then out[#out + 1] = g .. COIN:format("Gold") end
    if s > 0 then out[#out + 1] = s .. COIN:format("Silver") end
    if c > 0 or #out == 0 then out[#out + 1] = c .. COIN:format("Copper") end
    return table.concat(out, " ")
end

-- Neues Auktionshaus (C_AuctionHouse, wie Retail) – WoW Forever nutzt dieses
function AH.IsModern()
    if IsUsingLegacyAuctionClient and IsUsingLegacyAuctionClient() then return false end
    return C_AuctionHouse ~= nil and C_AuctionHouse.SendBrowseQuery ~= nil
end

-- Preise teilen ist Pflicht für alle (kein Schalter mehr in den Einstellungen)
local FORCED = { ahShare = true }
function AH.Opt(k)
    if FORCED[k] then return true end
    return GuildPrideDB and GuildPrideDB[k]
end
function AH.Print(msg) if GP.Print then GP.Print(msg) else print("GuildPride: " .. tostring(msg)) end end

AH.Listen("PLAYER_LOGIN", function() C_Timer.After(15, AH.PackSoon) end)
AH.Listen("PLAYER_LOGOUT", function() AH.PackAll() end)
