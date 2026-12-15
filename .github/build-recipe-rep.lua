-- Erzeugt Crafting/GuildPrideCraftRepData.lua: welche Rezepte einen Ruf brauchen (nur Tatsachen).
-- Quelle: Polestar_Codex (pfQuest MIT / QuestieDB, siehe dessen LICENSE-DATA.txt), Rezept-Items mit Rufanforderung.
-- Aufruf (aus dem Addon-Ordner):
--   lua5.1 .github/build-recipe-rep.lua <AddOns-Ordner> > Crafting/GuildPrideCraftRepData.lua
local addons = arg[1] or "../"
local ns = {}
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
local rows, facts = {}, {}
C.Each("recipe", function(id, _, _, status)
    if status == "retired" then return end
    local it = C.Item(id)
    if it and it.repFaction and it.repStanding and (it.spell or 0) > 0 then
        rows[#rows + 1] = { spell = it.spell, item = id, f = it.repFaction, s = it.repStanding, skill = it.reqSkill or 0, rank = it.reqSkillRank or 0 }
        if not facts[it.repFaction] then
            local fc = C.Faction(it.repFaction)
            facts[it.repFaction] = fc and fc.name or ("Faction " .. it.repFaction)
        end
    end
end)
table.sort(rows, function(a, b)
    if a.spell ~= b.spell then return a.spell < b.spell end
    if a.s ~= b.s then return a.s < b.s end
    return a.item < b.item
end)
print("-- AUTO GENERATED (.github/build-recipe-rep.lua) - nicht von Hand ändern.")
print("-- Quelle: Polestar_Codex (pfQuest, MIT; QuestieDB): Rezepte, die einen Ruf brauchen. Nur Tatsachen, keine Texte.")
print("-- recipes[Rezept (Zauber-ID)] = { { Rezept-Item, Fraktion, Stufe (5 Freundlich … 8 Ehrfürchtig), Beruf, nötige Stufe }, … } (mehrere, wenn zwei Items dasselbe Rezept lehren)")
print("local _, ns = ...")
print("ns.CraftRepData = {")
print("  factions = {   -- Fraktion = englischer Name (im Spiel kommt der Name in der Spielsprache)")
local ids = {}
for id in pairs(facts) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do print(('    [%d] = "%s",'):format(id, facts[id]:gsub('"', '\\"'))) end
print("  },")
print("  recipes = {")
local i = 1
while i <= #rows do
    local parts, spell = {}, rows[i].spell
    while i <= #rows and rows[i].spell == spell do
        local r = rows[i]
        parts[#parts + 1] = ("{ %d, %d, %d, %d, %d }"):format(r.item, r.f, r.s, r.skill, r.rank)
        i = i + 1
    end
    print(("    [%d] = { %s },"):format(spell, table.concat(parts, ", ")))
end
print("  },")
print("}")
