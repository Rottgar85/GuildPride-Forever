-- GuildPride: Talentpunkte je Baum (Rollenabgleich, Scales, Upgrade-Finder, Selbsttest)
-- WoW Forever hat kein GetNumTalentTabs/GetTalentTabInfo (Selbsttest vom 10.12.2026); die Punkte stehen
-- in C_Traits: jeder Baum ist dort eine Gruppe mit eigener Währung. Ältere Clients: GetTalentTabInfo.
local ADDON, ns = ...

local function Num(v)
    if ns.IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end
local function Call(tbl, name, ...)
    local fn = type(tbl) == "table" and tbl[name]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok and not ns.IsSecret(v) then return v end
    return nil
end

-- Talentsatz (configID) der aktiven Spezialisierung; auch vom Talentplaner (Talents/) genutzt
function ns.TalentConfigID()
    local config = Num(Call(rawget(_G, "C_ClassTalents"), "GetActiveConfigID"))
    if not config then
        local S = rawget(_G, "C_SpecializationInfo")
        local group = Num(Call(S, "GetActiveSpecGroup"))
        config = group and Num(Call(S, "GetCombatConfigIDForSpecGroup", group))
    end
    return config
end

local function FromTraits()
    local T = rawget(_G, "C_Traits")
    local config = ns.TalentConfigID()
    local info = config and Call(T, "GetConfigInfo", config)
    local tree = type(info) == "table" and type(info.treeIDs) == "table" and Num(info.treeIDs[1])
    local groups = tree and Call(T, "GetGroupDisplayInfoByTreeID", tree)
    if type(groups) ~= "table" then return nil end

    local out, ids, byId, ordered = {}, {}, {}, true
    for _, g in ipairs(groups) do
        local id = type(g) == "table" and Num(g.groupID)
        if id then
            local name = g.displayName
            if ns.IsSecret(name) or type(name) ~= "string" or name == "" then name = nil end
            local e = { name = name, order = Num(g.orderIndex), pos = #out + 1 }
            if not e.order then ordered = false end
            out[#out + 1], ids[#ids + 1], byId[id] = e, id, e
        end
    end
    if #out == 0 then return nil end
    local spent = Call(T, "GetGroupCurrencyInfo", config, ids)
    if type(spent) ~= "table" then return nil end
    for _, s in ipairs(spent) do
        local id = type(s) == "table" and Num(s.traitNodeGroupID)
        local cur = id and type(s.currencyInfos) == "table" and s.currencyInfos[1]
        if id and byId[id] then byId[id].points = type(cur) == "table" and Num(cur.spent) or nil end
    end
    for _, e in ipairs(out) do if not e.points then return nil end end
    if ordered then
        table.sort(out, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.pos < b.pos end)
    end
    return out
end

local function FromTabs()
    if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
    local okN, n = pcall(GetNumTalentTabs)
    local out = {}
    for i = 1, math.min(3, okN and Num(n) or 0) do
        -- Era: (Name, Symbol, Punkte, …); neuere Classic-Clients: (ID, Name, Text, Symbol, Punkte, …)
        local ok, a, b, c, _, e = pcall(GetTalentTabInfo, i)
        local new = ok and type(a) == "number"
        local pts = ok and Num(new and e or c)
        if not pts then return nil end
        local name = new and b or a
        out[i] = { points = pts, name = type(name) == "string" and name or nil }
    end
    return #out > 0 and out or nil
end

-- { { points, name }, … } in der Reihenfolge des Talentfensters, dazu "traits" oder "tabs"; nil = nicht lesbar
function ns.TalentTrees()
    local out = FromTraits()
    if out then return out, "traits" end
    out = FromTabs()
    if out then return out, "tabs" end
    return nil
end

-- Baum mit den meisten Punkten und die Punkte insgesamt; nil = nicht lesbar oder noch keine Punkte
function ns.TalentTree()
    local trees = ns.TalentTrees()
    local best, most, total = nil, 0, 0
    for i, t in ipairs(trees or {}) do
        total = total + t.points
        if t.points > most then best, most = i, t.points end
    end
    return best, total
end
