-- GuildPride: Leistungs-Monitor (/gp leistung; Warnung abschaltbar: perfWarn, Einstellungen › Allgemein)
--
-- Teure Rechnungen werden immer mitgemessen: zwei Zeitstempel (debugprofilestop) je Aufruf, nie in
-- OnUpdate oder Ereignissen, die jedes Bild kommen. Gemessen wird nur, was in M.WATCH steht
-- (Upgrade-Finder, Reisezeit, Preisverlauf, Tagesplaner, Jahresrückblick, Quest-Route, Taschen
-- aufräumen); die Funktion bekommt beim Einloggen eine Hülle, Ergebnis und Fehler bleiben gleich.
-- Andere Teile hängen eigene Rechnungen mit ns.Monitor.Watch(tabelle, "Feld", "Name") an.
--   M.calc[Name] = { n = Aufrufe, ms = zusammen, last = zuletzt, max = am längsten }
-- Braucht eine Rechnung über M.SLOW_MS (50 ms) am Stück, kommt einmal je Sitzung ein Hinweis im Chat.
-- Speicher je Teil: WoW nennt nur den Speicher des ganzen Addons. Je Teil wird darum aus der Zahl
-- der gespeicherten Einträge geschätzt (M.Sizes; je Schlüssel von GuildPrideDB, die Gildendaten je
-- Art, die übrigen gespeicherten Tabellen im Ganzen). Beim Einloggen wird das einmal in kleinen
-- Häppchen gezählt; sind es ungewöhnlich viele (M.SV_WARN), kommt einmal ein Hinweis.
-- Die Messung der Ereignisse (/gp leistung start … stopp) liegt in Core/GuildPride.lua (ns.Perf).
local ADDON, ns = ...
local L = ns.L

local M = {}
ns.Monitor = M
M.SLOW_MS = 50              -- ab so vielen ms am Stück: Hinweis
M.SV_WARN = 300000          -- so viele gespeicherte Einträge zusammen sind ungewöhnlich viel
M.COUNT_CAP = 500000        -- höchstens so viele Einträge zählen (danach: „mindestens“)
M.CHUNK = 5000              -- Einträge je Häppchen beim Zählen im Hintergrund
M.BYTES = 50                -- grob: Speicher je Eintrag (Schlüssel, Wert, Verwaltung)
M.MAX_KEYS = 40             -- höchstens so viele verschiedene Messpunkte
M.calc = {}

-- { Tabelle in ns, Funktion, Name (deutscher Schlüssel für L) }
M.WATCH = {
    { "Upgrades", "Compute", "Upgrade-Finder" },
    { "Travel", "Compare", "Reisezeit" },
    { "AH", "HistoryStats", "Preisverlauf" },
    { "Planner", "Collect", "Tagesplaner" },
    { "Review", "Compute", "Jahresrückblick" },
    { "LevelRoute", "Plan", "Quest-Route" },
    { "BagClean", "Suggestions", "Taschen aufräumen" },
    { "QuestBook", "Search", "Questbuch: Suche" },
    { "QuestBook", "Tiles", "Questbuch: Kacheln" },
    { "QuestHelp", "Pinned", "Questgeber in der Nähe" },
    { "NextLevel", "Summary", "Nächste Stufe" },
}

local function WarnOn() return type(GuildPrideDB) == "table" and GuildPrideDB.perfWarn ~= false end
M.WarnOn = WarnOn

---------------------------------------------------------------------
-- Messen
---------------------------------------------------------------------
local warned = {}
function M.ResetWarnings() warned = {} end

function M.Slow(key, ms)
    if warned.calc or not WarnOn() then return false end
    warned.calc = true
    ns.Print((L["Leistung: „%s“ hat %d ms am Stück gerechnet. GuildPride warnt nur einmal je Sitzung – mehr mit /gp leistung, abschalten unter Einstellungen › Allgemein."])
        :format(L[key], math.floor(ms + 0.5)))
    return true
end

local keys = 0
function M.Record(key, ms)
    if type(key) ~= "string" or type(ms) ~= "number" then return end
    local d = M.calc[key]
    if not d then
        if keys >= M.MAX_KEYS then return end
        d = { n = 0, ms = 0, last = 0, max = 0 }
        M.calc[key] = d
        keys = keys + 1
    end
    d.n, d.ms, d.last = d.n + 1, d.ms + ms, ms
    if ms > d.max then d.max = ms end
    if ms >= M.SLOW_MS then M.Slow(key, ms) end
end
function M.Reset() M.calc = {}; keys = 0 end

local function Done(key, t0, ...)
    pcall(M.Record, key, debugprofilestop() - t0)
    return ...
end
-- Hülle um fn: misst jeden Aufruf, gibt alles unverändert zurück (Fehler laufen durch, ohne Messung)
function M.Wrap(key, fn)
    return function(...)
        if type(debugprofilestop) ~= "function" then return fn(...) end
        return Done(key, debugprofilestop(), fn(...))
    end
end

local wrapped = setmetatable({}, { __mode = "k" })   -- Hülle → ursprüngliche Funktion
function M.IsWatched(fn) return wrapped[fn] ~= nil end
function M.Original(fn) return wrapped[fn] or fn end

-- tbl[field] messen lassen (nur einmal); true, wenn die Hülle neu gesetzt wurde
function M.Watch(tbl, field, key)
    if type(tbl) ~= "table" or type(field) ~= "string" then return false end
    local fn = tbl[field]
    if type(fn) ~= "function" or wrapped[fn] then return false end
    local w = M.Wrap(key or field, fn)
    wrapped[w] = fn
    tbl[field] = w
    return true
end

-- Alle aus M.WATCH; Rückgabe: was fehlt ("Upgrades.Compute", …)
function M.WatchAll()
    local missing = {}
    for _, w in ipairs(M.WATCH) do
        local tbl = ns[w[1]]
        local fn = type(tbl) == "table" and tbl[w[2]]
        if type(fn) ~= "function" then missing[#missing + 1] = w[1] .. "." .. w[2]
        else M.Watch(tbl, w[2], w[3]) end
    end
    return missing
end

-- Die längsten zuerst: { { key, n, ms, last, max } }
function M.CalcList()
    local list = {}
    for k, d in pairs(M.calc) do list[#list + 1] = { key = k, n = d.n, ms = d.ms, last = d.last, max = d.max } end
    table.sort(list, function(a, b)
        if a.max ~= b.max then return a.max > b.max end
        if a.ms ~= b.ms then return a.ms > b.ms end
        return a.key < b.key
    end)
    return list
end

function M.CalcLines(max)
    local out = {}
    for i, e in ipairs(M.CalcList()) do
        if max and i > max then break end
        out[#out + 1] = (e.max >= M.SLOW_MS and "(!) " or "") ..
            (L["%s – zuletzt %.1f ms, am längsten %.1f ms, %d×, zusammen %.0f ms"]):format(L[e.key], e.last, e.max, e.n, e.ms)
    end
    return out
end

---------------------------------------------------------------------
-- Gespeicherte Daten zählen
---------------------------------------------------------------------
-- Einträge in t (alle Ebenen, jede Tabelle nur einmal). budget = { left, since, yield }:
-- gezählt wird höchstens budget.left; mit yield wird zwischen zwei Tabellen pausiert
-- (nie mitten in einer, damit sich die Tabelle dazwischen ändern darf).
local function CountIn(t, seen, budget)
    if type(t) ~= "table" or seen[t] then return 0 end
    seen[t] = true
    local n, stack = 0, { t }
    while #stack > 0 and budget.left > 0 do
        local cur = table.remove(stack)
        local here = 0
        for _, v in pairs(cur) do
            here = here + 1
            if type(v) == "table" and not seen[v] then seen[v] = true; stack[#stack + 1] = v end
        end
        n = n + here
        budget.left = budget.left - here
        budget.since = budget.since + here
        if budget.yield and budget.since >= M.CHUNK then
            budget.since = 0
            coroutine.yield()
        end
    end
    return n
end

local function Keys(t)
    local n = 0
    if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
    return n
end
M.Keys = Keys

-- Schlüssel einer Tabelle als Liste (beim Zählen in Häppchen wird über die Liste gegangen, nicht über die Tabelle)
local function KeyList(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
    return out
end

M.OTHER = { "GuildPrideAHDB", "GuildPrideRaresDB", "GuildPrideBackupDB", "ScalesDB", "ScalesCharDB" }

-- { total, capped, dbKeys, ahKeys, parts = { { name, n } … } (größte zuerst) }
function M.Sizes(yield)
    local budget = { left = M.COUNT_CAP, since = 0, yield = yield }
    local seen, parts, byName = {}, {}, {}
    local function Add(name, n)
        if n <= 0 then return end
        if not byName[name] then byName[name] = { name = name, n = 0 }; parts[#parts + 1] = byName[name] end
        byName[name].n = byName[name].n + n
    end
    local db = rawget(_G, "GuildPrideDB")
    if type(db) == "table" then
        seen[db] = true
        for _, k in ipairs(KeyList(db)) do
            local v = db[k]
            if k == "guilds" and type(v) == "table" then
                seen[v] = true
                -- Gildendaten je Art über alle Gilden
                for _, id in ipairs(KeyList(v)) do
                    local g = v[id]
                    if type(g) == "table" and not seen[g] then
                        seen[g] = true
                        for _, field in ipairs(KeyList(g)) do
                            Add("GuildPrideDB.guilds." .. tostring(field), 1 + CountIn(g[field], seen, budget))
                        end
                    end
                end
            else
                Add("GuildPrideDB." .. tostring(k), 1 + CountIn(v, seen, budget))
            end
            if budget.left <= 0 then break end
        end
    end
    for _, name in ipairs(M.OTHER) do
        local t = rawget(_G, name)
        if type(t) == "table" and budget.left > 0 then Add(name, CountIn(t, seen, budget)) end
    end
    table.sort(parts, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    local total = 0
    for _, p in ipairs(parts) do total = total + p.n end
    return { total = total, capped = budget.left <= 0, parts = parts,
             dbKeys = Keys(rawget(_G, "GuildPrideDB")), ahKeys = Keys(rawget(_G, "GuildPrideAHDB")) }
end

function M.KB(n) return math.floor((tonumber(n) or 0) * M.BYTES / 1024 + 0.5) end

-- Im Hintergrund zählen (Häppchen alle 0,05 s); onDone(Ergebnis)
local scanning = false
function M.Scan(onDone)
    if scanning then return false end
    scanning = true
    local co = coroutine.create(function() return M.Sizes(true) end)
    local function Step()
        local ok, res = coroutine.resume(co)
        if not ok then scanning = false; return end   -- Daten haben sich beim Zählen geändert: ein andermal
        if coroutine.status(co) == "dead" then
            scanning = false
            M.lastSizes = res
            if onDone then ns.Try(onDone, res) end
        else
            C_Timer.After(0.05, Step)
        end
    end
    Step()
    return true
end

-- Einmal je Sitzung: ungewöhnlich viele gespeicherte Einträge
function M.CheckSize(res)
    if type(res) ~= "table" or (res.total or 0) < M.SV_WARN or warned.sv or not WarnOn() then return false end
    warned.sv = true
    local top = res.parts and res.parts[1]
    ns.Print((L["Leistung: GuildPride speichert ungewöhnlich viel (%d Einträge, am meisten in %s). Das verlängert Laden und Ausloggen. Mehr mit /gp leistung, Warnung abschalten unter Einstellungen › Allgemein."])
        :format(res.total, top and top.name or "?"))
    return true
end

---------------------------------------------------------------------
-- Bericht (/gp leistung)
---------------------------------------------------------------------
function M.MemoryKB()
    local update = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or rawget(_G, "UpdateAddOnMemoryUsage")
    local memory = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or rawget(_G, "GetAddOnMemoryUsage")
    if type(memory) ~= "function" then return nil end
    local ok, kb = pcall(function()
        if type(update) == "function" then update() end
        return memory(ADDON)
    end)
    if ok and type(kb) == "number" and not ns.IsSecret(kb) then return kb end
    return nil
end

function M.SizeLines(res, max)
    local out = {}
    res = res or M.Sizes(false)
    out[#out + 1] = (L["GuildPrideDB: %d Schlüssel · GuildPrideAHDB: %d Schlüssel"]):format(res.dbKeys or 0, res.ahKeys or 0)
    out[#out + 1] = (L["Einträge zusammen: %s%d (≈ %d KB, geschätzt)"]):format(res.capped and "> " or "", res.total, M.KB(res.total))
    for i, p in ipairs(res.parts) do
        if i > (max or 15) then break end
        out[#out + 1] = "  " .. (L["%s: %d Einträge (≈ %d KB)"]):format(p.name, p.n, M.KB(p.n))
    end
    return out
end

function M.Text()
    local version, build, _, toc = GetBuildInfo()
    local lines = { ("%s · GuildPride %s · WoW %s (%s, %s) · %s"):format(L["GuildPride-Leistung"], tostring(ns.VERSION or "?"),
        tostring(version or "?"), tostring(build or "?"), tostring(toc or "?"), date("%d.%m.%Y %H:%M")) }
    local function Add(t) lines[#lines + 1] = t end
    local kb = M.MemoryKB()
    if kb then Add((L["Speicher (ganzes Addon): %.1f MB"]):format(kb / 1024)) end
    Add("")
    Add("== " .. L["Rechnungen, die längste zuerst (immer gemessen)"] .. " ==")
    local calc = M.CalcLines(30)
    if #calc == 0 then Add(L["Noch nichts gerechnet."]) end
    for _, l in ipairs(calc) do Add(l) end
    Add((L["(!) = länger als %d ms am Stück"]):format(M.SLOW_MS))
    Add("")
    Add("== " .. L["Gespeicherte Daten (geschätzt aus der Zahl der Einträge)"] .. " ==")
    for _, l in ipairs(M.SizeLines(nil, 15)) do Add(l) end
    Add("")
    Add("== " .. L["Ereignisse und Nachrichten (/gp leistung start … stopp)"] .. " ==")
    local P = ns.Perf
    if P and next(P.data) then
        Add((L["Gemessen: %d Sek.%s"]):format(math.floor(GetTime() - (P.since or GetTime())), P.on and L[" (läuft noch)"] or ""))
        for _, l in ipairs(P.Lines(30)) do Add(l) end
    else
        Add(L["Noch keine Messung. Starten mit /gp leistung start."])
    end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------
-- Einloggen: Hüllen setzen, später einmal die gespeicherten Daten zählen
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    ns.Try(M.WatchAll)
    C_Timer.After(90, function()
        if WarnOn() then M.Scan(M.CheckSize) end
    end)
end)
