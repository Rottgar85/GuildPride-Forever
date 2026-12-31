-- GuildPride: gesperrte Instanzen unter „Heute“ (nur lesen). Zeigt, welche Instanz noch gesperrt ist,
-- wie viele Bosse übrig sind und wann der Reset kommt. Schalter „lockInfo“ (Komfort, Standard an).
local ADDON, ns = ...
local L = ns.L

local K = {}
ns.Lockouts = K

-- Gespeicherte Instanzen aus dem Spiel: { name, reset (Sekunden bis zum Reset), difficulty, done, total }.
-- nil, wenn das Spiel diese Liste nicht anbietet.
function K.Read()
    if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then return nil end
    local okN, count = pcall(GetNumSavedInstances)
    if not okN or type(count) ~= "number" then return nil end
    local out = {}
    for i = 1, count do
        -- Rückgaben: Name, Kennung, Reset, Schwierigkeit, gesperrt, verlängert, 3 Felder, Raid, Spielerzahl, Schwierigkeitsname, Bosse, Fortschritt
        local ok, name, _, reset, _, _, _, _, _, _, diffName, numEnc, progress = pcall(GetSavedInstanceInfo, i)
        if ok and type(name) == "string" and name ~= "" then
            out[#out + 1] = {
                name = name,
                reset = tonumber(reset) or 0,
                difficulty = type(diffName) == "string" and diffName ~= "" and diffName or nil,
                total = tonumber(numEnc) or 0,
                done = tonumber(progress) or 0,
            }
        end
    end
    return out
end

-- Eine Zeile für „Heute“
function K.Line(e)
    local parts = { e.name }
    if e.difficulty then parts[#parts + 1] = e.difficulty end
    if e.total > 0 then parts[#parts + 1] = (L["%d von %d Bossen besiegt"]):format(e.done, e.total) end
    if e.reset > 0 then
        local left = ns.QoL and ns.QoL.Duration and ns.QoL.Duration(e.reset) or (math.floor(e.reset / 60) .. " Min.")
        parts[#parts + 1] = (L["Reset in %s"]):format(left)
    end
    return (L["Instanzsperre: %s"]):format(table.concat(parts, " · "))
end

-- Zeilen für „Heute“ (nur wenn der Schalter an ist und das Spiel eine Liste hat)
function K.TodayRows(add)
    if type(GuildPrideDB) ~= "table" or GuildPrideDB.lockInfo == false then return end
    for _, e in ipairs(K.Read() or {}) do add(K.Line(e)) end
end

if ns.Today and ns.Today.EXTRA then
    table.insert(ns.Today.EXTRA, function(add) ns.Try(K.TodayRows, add) end)
end
