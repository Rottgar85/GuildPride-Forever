-- Liest Boss-Drops aus Polestars Codex (GPL-3.0) mit dessen eigenem Dekoder. Aufgerufen von build-dungeons.py:
--   lua5.1 .github/polestar-loot.lua <AddOns-Ordner> <NPC-Liste, eine Nummer je Zeile>
-- Truhen stehen in der Liste als negative Objektnummer.
-- Ausgabe je Zeile: NPC, Item, Chance in Prozent, Qualität, Zahl aller NPCs (bei Truhen: aller Truhen), die das Item hergeben
local addons, wanted = arg[1], {}
for line in io.lines(arg[2]) do wanted[tonumber(line) or 0] = true end

local ns = {}
Polestar = ns
assert(loadfile(addons .. "/Polestar/Lookup/Codex.lua"))("Polestar", ns)
local C = ns.Codex
for line in io.lines(addons .. "/Polestar_Codex/Polestar_Codex.toc") do
    local file = line:gsub("\r", ""):gsub("\\", "/")
    if file:match("%.lua$") and not file:match("^#") then
        -- manche Dateien gehören zu anderen Teilen von Polestar und brechen hier ohne Folgen ab
        pcall(assert(loadfile(addons .. "/Polestar_Codex/" .. file)), "Polestar_Codex", {})
    end
end

for _, kind in ipairs({ "item", "mount", "pet", "recipe", "tabard" }) do
    C.Each(kind, function(id, _, _, status)
        if status == "retired" then return end
        local item = C.Item(id)
        local drops, npcs = {}, 0
        for _, s in ipairs(item and item.sources or {}) do
            if s.type == "drop" and s.npc then drops[#drops + 1] = { from = s.npc, chance = s.chance }; npcs = npcs + 1
            elseif s.type == "object" and s.object then drops[#drops + 1] = { from = -s.object, chance = s.chance } end
        end
        for _, s in ipairs(drops) do
            if wanted[s.from] then
                print(("%d %d %s %d %d"):format(s.from, id, tonumber(s.chance) or 0, item.quality or 0, s.from > 0 and npcs or #drops - npcs))
            end
        end
    end)
end
