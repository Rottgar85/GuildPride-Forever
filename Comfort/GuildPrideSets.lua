-- GuildPride: Ausrüstungssets per Befehl wechseln (/gp set, /gp set Name). Nur was du selbst angelegt hast.
local ADDON, ns = ...
local L = ns.L

local S = {}
ns.Sets = S

-- Deine Sets: { id, name, equipped }; nil, wenn das Spiel keine Set-Schnittstelle hat
function S.List()
    local E = C_EquipmentSet
    if not (E and E.GetEquipmentSetIDs and E.GetEquipmentSetInfo) then return nil end
    local ok, ids = pcall(E.GetEquipmentSetIDs)
    if not ok or type(ids) ~= "table" then return nil end
    local out = {}
    for _, id in ipairs(ids) do
        -- Rückgabe: Name, Symbol, Nummer, angelegt, …
        local got, name, _, _, equipped = pcall(E.GetEquipmentSetInfo, id)
        if got and type(name) == "string" and not ns.IsSecret(name) then
            out[#out + 1] = { id = id, name = name, equipped = equipped == true }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Das Set zu einem Text (rein, getestet): genau gleich ohne Groß und Klein, sonst der einzige, der so beginnt
function S.Find(list, text)
    text = strtrim(tostring(text or "")):lower()
    if text == "" or type(list) ~= "table" then return nil end
    for _, s in ipairs(list) do if s.name:lower() == text then return s end end
    local hit, n = nil, 0
    for _, s in ipairs(list) do
        if s.name:lower():sub(1, #text) == text then hit, n = s, n + 1 end
    end
    return n == 1 and hit or nil
end

-- /gp set [Name]: ohne Name die Liste, mit Name das Set anlegen
function S.Command(rest)
    local list = S.List()
    if not list then ns.Print(L["Ausrüstungssets sind in diesem Spiel nicht verfügbar."]); return end
    rest = strtrim(rest or "")
    if rest == "" then
        if #list == 0 then ns.Print(L["Du hast noch keine Ausrüstungssets. Lege sie im Charakterfenster an."]); return end
        local names = {}
        for _, s in ipairs(list) do names[#names + 1] = s.name .. (s.equipped and " (" .. L["angelegt"] .. ")" or "") end
        ns.Print((L["Deine Ausrüstungssets: %s · anlegen: /gp set Name"]):format(table.concat(names, ", ")))
        return
    end
    local s = S.Find(list, rest)
    if not s then ns.Print((L["Kein eindeutiges Set „%s“. Alle Sets: /gp set"]):format(rest)); return end
    if s.equipped then ns.Print((L["„%s“ ist schon angelegt."]):format(s.name)); return end
    local ok = pcall(C_EquipmentSet.UseEquipmentSet, s.id)
    if ok then ns.Print((L["Set „%s“ wird angelegt."]):format(s.name))
    else ns.Print(L["Das Set lässt sich gerade nicht anlegen. Probier es außerhalb eines Kampfes."]) end
end
