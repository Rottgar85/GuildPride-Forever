-- GuildPride: Reittiere und Haustiere – was dir fehlt (/gp reittiere). Nur lesen, nichts wird gesendet.
-- Die Zahlen kommen aus Blizzards Reittier- und Haustierliste; was das Spiel nicht meldet, wird weggelassen.
local ADDON, ns = ...
local L = ns.L

local C = {}
ns.Collection = C

local function Clean(text)
    if type(text) ~= "string" or ns.IsSecret(text) then return nil end
    local t = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    t = strtrim(t)
    return t ~= "" and t or nil
end

-- Reittiere aus der Blizzard-Liste: { name, collected, source }; nil, wenn das Spiel keine Liste hat.
-- Rückgabewerte von GetMountInfoByID (mit pcall davor): Name r[2], gesammelt r[12];
-- GetMountInfoExtraByID: Quelltext e[4]
function C.ReadMounts()
    local M = C_MountJournal
    if not (M and M.GetMountIDs and M.GetMountInfoByID) then return nil end
    local ok, ids = pcall(M.GetMountIDs)
    if not ok or type(ids) ~= "table" then return nil end
    local out = {}
    for _, id in ipairs(ids) do
        local r = { pcall(M.GetMountInfoByID, id) }
        local name, collected = r[2], r[12]
        if r[1] and type(name) == "string" and not ns.IsSecret(name) and type(collected) == "boolean" then
            local source
            if M.GetMountInfoExtraByID then
                local e = { pcall(M.GetMountInfoExtraByID, id) }
                if e[1] then source = Clean(e[4]) end
            end
            out[#out + 1] = { name = name, collected = collected, source = source }
        end
    end
    return out
end

-- Haustiere: gesammelt und insgesamt; nil, wenn das Spiel nichts meldet
function C.PetCount()
    local P = C_PetJournal
    if not (P and P.GetNumPets) then return nil end
    local ok, total, owned = pcall(P.GetNumPets)
    if ok and type(total) == "number" and type(owned) == "number" and total > 0 then return owned, total end
    return nil
end

-- Fehlende Reittiere, nach Name sortiert (rein, getestet)
function C.Missing(list)
    local out = {}
    for _, m in ipairs(type(list) == "table" and list or {}) do
        if not m.collected then out[#out + 1] = m end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Der Text für das Fenster (rein, getestet)
function C.Text(mounts, pgot, ptotal)
    local lines = {}
    if type(mounts) == "table" then
        local got = 0
        for _, m in ipairs(mounts) do if m.collected then got = got + 1 end end
        lines[#lines + 1] = (L["Reittiere: %d von %d gesammelt"]):format(got, #mounts)
        local missing = C.Missing(mounts)
        if #missing == 0 then
            lines[#lines + 1] = L["Alle Reittiere gesammelt."]
        else
            lines[#lines + 1] = ""
            lines[#lines + 1] = L["Diese Reittiere fehlen dir:"]
            for _, m in ipairs(missing) do
                lines[#lines + 1] = m.source and ("  " .. m.name .. " – " .. m.source) or ("  " .. m.name)
            end
        end
    else
        lines[#lines + 1] = L["Reittier-Liste im Spiel nicht verfügbar."]
    end
    lines[#lines + 1] = ""
    if type(ptotal) == "number" then
        lines[#lines + 1] = (L["Haustiere: %d von %d gesammelt"]):format(pgot or 0, ptotal)
    else
        lines[#lines + 1] = L["Haustier-Liste im Spiel nicht verfügbar."]
    end
    return table.concat(lines, "\n")
end

function C.Show()
    local text = C.Text(C.ReadMounts(), C.PetCount())
    if ns.ShowCopy then ns.ShowCopy(L["Reittiere und Haustiere: was dir fehlt – markieren und kopieren"], text)
    else print(text) end
end

-- Errungenschaften, die dir fehlen: alle Kategorien des Spiels durchgehen (Gildenerfolge nicht)
function C.ReadAchievements()
    if type(GetCategoryList) ~= "function" or type(GetCategoryNumAchievements) ~= "function"
        or type(GetAchievementInfo) ~= "function" then return nil end
    local okC, cats = pcall(GetCategoryList)
    if not okC or type(cats) ~= "table" then return nil end
    local done, total, missing = 0, 0, {}
    for _, cat in ipairs(cats) do
        local okN, n = pcall(GetCategoryNumAchievements, cat)
        for i = 1, (okN and tonumber(n)) or 0 do
            -- Rückgaben: Kennung, Name, Punkte, erreicht, Monat, Tag, Jahr, Beschreibung, Merkmale, Symbol, Belohnung, Gildenerfolg
            local ok, _, name, _, completed, _, _, _, _, _, _, _, isGuild = pcall(GetAchievementInfo, cat, i)
            if ok and type(name) == "string" and not isGuild then
                total = total + 1
                if completed then done = done + 1 else missing[#missing + 1] = name end
            end
        end
    end
    table.sort(missing)
    return done, total, missing
end

function C.AchievementsText(done, total, missing)
    local lines = { (L["Errungenschaften: %d von %d erreicht"]):format(done, total) }
    if #missing == 0 then
        lines[#lines + 1] = L["Alle Errungenschaften erreicht."]
    else
        lines[#lines + 1] = ""
        lines[#lines + 1] = L["Diese Errungenschaften fehlen dir:"]
        for _, name in ipairs(missing) do lines[#lines + 1] = "  " .. name end
    end
    return table.concat(lines, "\n")
end

function C.ShowAchievements()
    local done, total, missing = C.ReadAchievements()
    local text = done and C.AchievementsText(done, total, missing) or L["Errungenschafts-Liste im Spiel nicht verfügbar."]
    if ns.ShowCopy then ns.ShowCopy(L["Errungenschaften, die dir fehlen – markieren und kopieren"], text)
    else ns.Print(text) end
end
ns.Command({ "erfolge" }, C.ShowAchievements)

-- Aussehen (Transmog): je Kategorie, wie viele du schon hast (Namen liefert das Spiel hier nicht)
function C.ReadAppearances()
    local T = C_TransmogCollection
    if type(T) ~= "table" or type(T.GetCategoryAppearances) ~= "function" or type(T.GetCategoryInfo) ~= "function" then
        return nil
    end
    local rows, done, total = {}, 0, 0
    for cat = 1, 60 do
        local okI, info = pcall(T.GetCategoryInfo, cat)
        local okA, list = false, nil
        if okI and type(info) == "table" and type(info.name) == "string" then
            okA, list = pcall(T.GetCategoryAppearances, cat)
        end
        if okA and type(list) == "table" then
            local n, got = 0, 0
            for _, a in pairs(list) do
                if type(a) == "table" then
                    n = n + 1
                    if a.isCollected then got = got + 1 end
                end
            end
            if n > 0 then
                rows[#rows + 1] = { name = info.name, got = got, n = n }
                done, total = done + got, total + n
            end
        end
    end
    return rows, done, total
end

function C.AppearancesText(rows, done, total)
    local lines = { (L["Aussehen: %d von %d gesammelt"]):format(done, total) }
    for _, r in ipairs(rows) do lines[#lines + 1] = ("  %s: %d von %d"):format(r.name, r.got, r.n) end
    return table.concat(lines, "\n")
end

function C.ShowAppearances()
    local rows, done, total = C.ReadAppearances()
    local text = rows and C.AppearancesText(rows, done, total) or L["Aussehen-Liste im Spiel nicht verfügbar."]
    if ns.ShowCopy then ns.ShowCopy(L["Aussehen-Sammlung: Stand je Kategorie – markieren und kopieren"], text)
    else ns.Print(text) end
end
ns.Command({ "aussehen" }, C.ShowAppearances)
