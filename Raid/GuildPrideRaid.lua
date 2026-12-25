-- GuildPride: Raid-Zusammenfassung (/gp raid)
-- Instanz, Dauer, Bosse und Spieler werden mitgeschrieben; "/gp raid" schickt die Zeile an Discord.
-- Wer in der Gruppe ist, steht in Raid.GroupNames (auch für die Wunschliste).
local ADDON, ns = ...
local L = ns.L

local Raid = {}
ns.Raid = Raid

local Secret = ns.IsSecret
local function CanManage() return CanEditMOTD and CanEditMOTD() end
local function Clean(s, max) return (tostring(s or ""):gsub("[%c|]", "")):sub(1, max or 60) end

-- Alle im Raid bzw. in der Gruppe (inkl. mir)
function Raid.GroupNames()
    local names = {}
    local function add(unit)
        if not UnitExists(unit) then return end
        local n, s = UnitFullName(unit)
        if not n or Secret(n) then return end
        if Secret(s) then s = nil end
        names[#names + 1] = ns.Normalize((s and s ~= "") and (n .. "-" .. s) or n)
    end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do add("raid" .. i) end
    else
        add("player")
        for i = 1, GetNumSubgroupMembers() do add("party" .. i) end
    end
    return names
end

---------------------------------------------------------------------
-- Raid-Zusammenfassung
---------------------------------------------------------------------
local function Session() return GuildPrideDB and GuildPrideDB.raidSession end

local function CheckInstance()
    if not GuildPrideDB then return end
    local inside, kind = IsInInstance()
    if not inside or kind ~= "raid" then return end
    local zone = GetInstanceInfo()
    if not zone or Secret(zone) then return end
    local s = Session()
    -- Neue Instanz oder älter als 8 Stunden: neue Sitzung
    if not s or s.zone ~= zone or GetServerTime() - (s.start or 0) > 8 * 3600 then
        GuildPrideDB.raidSession = { zone = zone, start = GetServerTime(), bosses = {}, players = {} }
    end
end

local function AddPlayers()
    local s = Session()
    if not s then return end
    for _, n in ipairs(Raid.GroupNames()) do s.players[n] = true end
end

local rf = CreateFrame("Frame")
rf:RegisterEvent("PLAYER_ENTERING_WORLD")
rf:RegisterEvent("ZONE_CHANGED_NEW_AREA")
rf:RegisterEvent("GROUP_ROSTER_UPDATE")
rf:RegisterEvent("ENCOUNTER_END")
rf:SetScript("OnEvent", function(_, event, ...)
    if event == "ENCOUNTER_END" then
        local _, name, _, _, success = ...
        local s = Session()
        if s and success == 1 and name and not Secret(name) then
            for _, b in ipairs(s.bosses) do if b == name then return end end
            s.bosses[#s.bosses + 1] = name
            AddPlayers()
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        -- kommt im Raid sehr oft hintereinander: gebündelt
        ns.Debounce("raidPlayers", 2, AddPlayers)
    else
        CheckInstance()
        AddPlayers()
    end
end)

function Raid.SendSummary()
    if not CanManage() then ns.Print(L["Nur Offiziere dürfen die Zusammenfassung senden."]); return end
    local s = Session()
    if not s then ns.Print(L["Kein Raid mitgeschrieben. Die Zusammenfassung beginnt beim Betreten einer Raid-Instanz."]); return end
    AddPlayers()
    local mins = math.floor((GetServerTime() - s.start) / 60)
    local n = 0
    for _ in pairs(s.players) do n = n + 1 end
    local DE = ns.IS_GERMAN
    local bosses = table.concat(s.bosses, ", ")
    local line = ("Raid: %s · %d:%02d · %d %s%s · %d %s"):format(Clean(s.zone, 40), math.floor(mins / 60), mins % 60,
        #s.bosses, DE and "Bosse" or "bosses", #s.bosses > 0 and (": " .. bosses) or "", n, DE and "Spieler" or "players")
    if #line > 240 then
        line = ("Raid: %s · %d:%02d · %d %s · %d %s"):format(Clean(s.zone, 40), math.floor(mins / 60), mins % 60,
            #s.bosses, DE and "Bosse" or "bosses", n, DE and "Spieler" or "players")
    end
    if ns.Discord then ns.Discord.Post(line, true) end
    ns.Print(L["Raid-Zusammenfassung gesendet."])
    GuildPrideDB.raidSession = nil
end

local slash = SlashCmdList.GUILDPRIDE
SlashCmdList.GUILDPRIDE = function(arg)
    local a = strtrim(arg or ""):lower()
    if a == "raid" then return Raid.SendSummary() end
    return slash(arg)
end
