-- Erzeugt Crafting/GuildPrideCraftSourceData.lua: woher die Rezept-Items (Baupläne, Muster …) kommen (nur Tatsachen).
-- Quelle: Polestar_Codex (siehe dessen LICENSE-DATA.txt). Nur Rezepte, die in GuildPrideCraftSkillData.lua stehen.
-- Aufruf (aus dem Addon-Ordner):
--   lua5.1 .github/build-recipe-sources.lua <AddOns-Ordner> > Crafting/GuildPrideCraftSourceData.lua
local addons = arg[1] or "../"
local ns, own = {}, {}
Polestar = ns
assert(loadfile(addons .. "/Polestar/Lookup/Codex.lua"))("Polestar", ns)
local C = ns.Codex
for line in io.lines(addons .. "/Polestar_Codex/Polestar_Codex.toc") do
    local file = line:gsub("\r", ""):gsub("\\", "/")
    if file:match("%.lua$") and not file:match("^#") then
        local f = loadfile(addons .. "/Polestar_Codex/" .. file)
        if f then pcall(f, "Polestar_Codex", {}) end
    end
end
assert(loadfile("Crafting/GuildPrideCraftSkillData.lua"))("GuildPrideForever", own)

-- fehlen in den Skill-Daten oder ohne Rezept in der Quelle: [Rezept-Item] = Rezept (Wowhead Forever)
local EXTRA = { [254682] = 12063, [274491] = 1294289, [234271] = 1213607, [234272] = 1213610 }

local VENDORS, DROPS, MIN_CHANCE = 8, 3, 1
local npcs = {}
local function Npc(id)
    local n = id and C.Npc(id)
    if not n or not n.name then return false end
    local s = n.spawns and n.spawns[1]
    npcs[id] = ("{ %q, %q%s }"):format(n.name, n.faction or "N", s and s.map and s.x and (", %d, %.1f, %.1f"):format(s.map, s.x, s.y) or "")
    return true
end
local function List(tag, ids, max)
    local out = {}
    for _, id in ipairs(ids) do if #out < max then out[#out + 1] = id end end
    return #out > 0 and (";" .. tag .. table.concat(out, ",")) or ""
end

local recipes = {}
C.Each("recipe", function(id, _, _, status)
    if status == "retired" then return end
    local it = C.Item(id)
    local spell = it and (EXTRA[id] or it.spell) or 0
    if spell <= 0 or not (EXTRA[id] or own.RecipeSkillData.spells[spell]) then return end
    local v, q, d, seen, world, other, rare = {}, {}, {}, {}, nil, false, false
    for _, x in ipairs(it.sources or {}) do
        if x.type == "vendor" or x.type == "rep" then
            if x.npc and not seen[x.npc] and Npc(x.npc) then seen[x.npc] = true; v[#v + 1] = x.npc end
        elseif x.type == "quest" then
            local quest = C.Quest(x.quest)
            local giver = quest and quest.start and quest.start.npc and quest.start.npc[1]
            q[#q + 1] = x.quest .. (giver and Npc(giver) and (":" .. giver) or "")
        elseif x.type == "drop" then
            if (x.chance or 0) >= MIN_CHANCE then d[#d + 1] = x else rare = true end
        elseif x.type == "world" then world = (x.minLevel or 0) .. "-" .. (x.maxLevel or 0)
        elseif x.type == "object" or x.type == "container" then other = true end
    end
    -- nur Beute unter 1 %: keine einzelnen Gegner nennen, „seltene Beute“ (w0-0)
    if rare and not world and #v + #q + #d == 0 then world = "0-0" end
    table.sort(v); table.sort(q)
    table.sort(d, function(a, b) if a.chance ~= b.chance then return a.chance > b.chance end return a.npc < b.npc end)
    local drops = {}
    -- Weltbeute fällt überall ein wenig: einzelne Gegner nur ohne Weltbeute nennen
    if not world then for _, x in ipairs(d) do if #drops < DROPS and Npc(x.npc) then drops[#drops + 1] = x.npc end end end
    local text = id .. List("v", v, VENDORS) .. List("q", q, 3) .. List("d", drops, DROPS)
        .. (world and (";w" .. world) or "") .. (other and ";o" or "") .. (C.RecipeTrainers(spell) and ";t" or "")
    recipes[spell] = recipes[spell] and (recipes[spell] .. "|" .. text) or text
end)

local function Keys(t) local k = {} for id in pairs(t) do k[#k + 1] = id end table.sort(k) return k end
print("-- AUTO GENERATED (.github/build-recipe-sources.lua) - nicht von Hand ändern.")
print("-- Quelle: Polestar_Codex (Forever-Aufzeichnungen, pfQuest, QuestieDB). Nur Tatsachen, keine Texte.")
print("-- npcs[ID] = { Name, Fraktion (A/H/N), Karte, x, y (Prozent) }")
print("-- recipes[Rezept (Zauber-ID)] = \"Rezept-Item;v Händler;q Quest:Questgeber;d Gegner;w Weltbeute Stufe (0-0 = seltene Beute);o Kisten/Behälter;t auch beim Lehrer\"")
print("-- (nur das Item = Herkunft unbekannt; mehrere Items mit | getrennt). Rezepte, die hier fehlen, haben kein Rezept-Item.")
print("local _, ns = ...")
print("ns.CraftSourceData = {")
print("  npcs = {")
for _, id in ipairs(Keys(npcs)) do print(("    [%d] = %s,"):format(id, npcs[id])) end
print("  },")
print("  recipes = {")
for _, s in ipairs(Keys(recipes)) do print(("    [%d] = %q,"):format(s, recipes[s])) end
print("  },")
print("}")
