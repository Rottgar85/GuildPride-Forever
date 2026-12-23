-- GuildPride: Upgrade-Finder (/gp upgrades; Eintrag „Upgrades für dich“ im Dungeon-Fenster; Schalter upgradeFinder)
-- Welcher Dungeon-Boss droppt für diesen Charakter eine echte Verbesserung? Grundlage:
--   Beute je Boss (GuildPrideDungeonData.lua) und der Item-Vergleich von Scales (Stat-Gewichte der
--   aktiven Spezialisierung, Vergleich gegen das angelegte Teil: GuildPrideScalesCompare.lua).
-- Qualität vor Menge – gezählt wird nur, was
--   · ein Boss droppt (keine seltenen Gegner, kein Zufalls-Trash),
--   · aus einem Dungeon zu deiner Stufe kommt (höchstens 3 Stufen darüber, nicht weit darunter),
--   · deine Klasse tragen kann (Rüstungsart, Waffentyp, Schild; keine Rüstung unter deiner Art),
--   · höchstens 3 Stufen über deiner liegt,
--   · nicht schon in Taschen oder Bank liegt,
--   · mindestens 3 % mehr Punkte bringt als das angelegte Teil (bzw. die Scales-Schwelle, wenn höher).
-- Schmuckstücke bewertet Scales nicht (wie Pawn) – darum hier auch nicht. Je Platz die drei besten.
-- Nichts wird gespeichert; das Ergebnis wird bei Bedarf neu berechnet (Ausrüstung, Stufe, Taschen).
local ADDON, ns = ...
local L = ns.L

local U = {}
ns.Upgrades = U

U.AHEAD = 3        -- Dungeon und Item: höchstens so viele Stufen über deiner
U.BEHIND = 12      -- Dungeons, deren Höchststufe weiter unter deiner liegt, bleiben außen vor
U.MIN_PCT = 3      -- mindestens so viel Prozent besser als das angelegte Teil
U.MIN_DELTA = 1    -- und mindestens so viele Punkte
U.PER_SLOT = 3     -- je Ausrüstungsplatz höchstens so viele Treffer
U.MAX_REQUESTS = 40   -- Items, die je Durchgang beim Spiel nachgeladen werden

U.ARROW = "|TInterface\\AddOns\\GuildPrideForever\\Media\\Scales\\ArrowUp:14:14:0:0|t"

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function U.Wanted() return Opt("upgradeFinder") and (not ns.TierAllows or ns.TierAllows("solo")) end

-- Inventarplätze in der Reihenfolge des Charakterfensters: Blizzard-Name, sonst eigener Text
local SLOTS = {
    { 1, "HEADSLOT", "Kopf" }, { 2, "NECKSLOT", "Hals" }, { 3, "SHOULDERSLOT", "Schultern" }, { 15, "BACKSLOT", "Rücken" },
    { 5, "CHESTSLOT", "Brust" }, { 9, "WRISTSLOT", "Handgelenke" }, { 10, "HANDSSLOT", "Hände" }, { 6, "WAISTSLOT", "Taille" },
    { 7, "LEGSSLOT", "Beine" }, { 8, "FEETSLOT", "Füße" }, { 11, "FINGER0SLOT", "Finger" }, { 12, "FINGER1SLOT", "Finger" },
    { 16, "MAINHANDSLOT", "Waffenhand" }, { 17, "SECONDARYHANDSLOT", "Schildhand" }, { 18, "RANGEDSLOT", "Distanz" },
}
local ORDER, SLOT_INFO = {}, {}
for i, s in ipairs(SLOTS) do ORDER[s[1]] = i; SLOT_INFO[s[1]] = s end

function U.SlotName(slot)
    local s = SLOT_INFO[slot]
    if not s then return "?" end
    local name = _G[s[2]]
    return type(name) == "string" and name ~= "" and name or L[s[3]]
end

---------------------------------------------------------------------
-- Rechnen (rein, getestet)
---------------------------------------------------------------------
-- ctx = { level, minPct,
--   usable(id)   → kann die Klasse es überhaupt tragen? (ohne Item-Daten, vor dem Nachladen)
--   info(id)     → geladen?, Link, Mindeststufe, equipLoc
--   owned(id)    → liegt schon in Taschen/Bank?
--   evaluate(link) → Scales-Ergebnis { slot, delta, pct, empty, armor, unusable, same, equippedLink } oder nil
--   request(id)  → beim Spiel nachladen
--   failed(id)   → Spiel hat schon vergeblich geantwortet? (dann nicht noch einmal anfragen) }
-- → { slots = { { slot, name, items = { hit … } } }, byItem = { [id] = hit }, byBoss = { ["key:n"] = Anzahl },
--     count, pending, waiting = { [id] = true } (lädt noch) }
-- hit = { id, link, slot, delta, pct, empty, minLevel, soon, sources = { { dungeon, entry, npc, name } } }
local function Judge(id, ctx, level, thresh, out)
    if ctx.usable and not ctx.usable(id) then return false end
    local loaded, link, minLevel, equipLoc = ctx.info(id)
    if not loaded then
        if ctx.failed and ctx.failed(id) then return false end
        out.pending = out.pending + 1
        if out.waiting then out.waiting[id] = true end
        if ctx.request and out.requested < U.MAX_REQUESTS then
            out.requested = out.requested + 1
            ctx.request(id)
        end
        return false
    end
    minLevel = tonumber(minLevel) or 0
    if equipLoc == "INVTYPE_TRINKET" or minLevel > level + U.AHEAD then return false end
    if ctx.owned and ctx.owned(id) then return false end
    local r = ctx.evaluate(link or ("item:" .. id))
    if type(r) ~= "table" or r.unusable or r.same or r.armor == "wrong" or r.trinket then return false end
    local delta, pct = tonumber(r.delta), tonumber(r.pct)
    if not (delta and pct and r.slot and ORDER[r.slot]) then return false end
    if delta < U.MIN_DELTA or pct < thresh then return false end
    return { id = id, link = link, slot = r.slot, delta = delta, pct = pct, empty = r.empty and true or false,
             minLevel = minLevel, soon = minLevel > level, sources = {} }
end

function U.Compute(data, ctx)
    local out = { slots = {}, byItem = {}, byBoss = {}, count = 0, pending = 0, requested = 0, waiting = {} }
    if type(ctx) ~= "table" or not (ctx.info and ctx.evaluate) then return out end
    local level = tonumber(ctx.level) or 1
    local thresh = math.max(U.MIN_PCT, tonumber(ctx.minPct) or 0)
    local seen, hits = {}, {}
    for _, d in ipairs(data or {}) do
        if type(d) == "table" and d.min and d.max and d.min <= level + U.AHEAD and d.max >= level - U.BEHIND then
            for n, b in ipairs(d.bosses or {}) do
                for _, id in ipairs(type(b[3]) == "table" and b[3] or {}) do
                    local hit = seen[id]
                    if hit == nil then
                        hit = Judge(id, ctx, level, thresh, out)
                        seen[id] = hit
                        if hit then hits[#hits + 1] = hit end
                    end
                    if hit then hit.sources[#hit.sources + 1] = { dungeon = d, entry = n, npc = b[1], name = b[2] } end
                end
            end
        end
    end
    -- je Platz die besten; je Item zuerst die Quelle, die am besten zur Stufe passt
    local bySlot = {}
    for _, h in ipairs(hits) do
        bySlot[h.slot] = bySlot[h.slot] or {}
        table.insert(bySlot[h.slot], h)
        table.sort(h.sources, function(a, b)
            local da = math.abs((a.dungeon.min + a.dungeon.max) / 2 - level)
            local db = math.abs((b.dungeon.min + b.dungeon.max) / 2 - level)
            if da ~= db then return da < db end
            if a.dungeon.key ~= b.dungeon.key then return a.dungeon.key < b.dungeon.key end
            return a.entry < b.entry
        end)
    end
    for slot, list in pairs(bySlot) do
        table.sort(list, function(a, b)
            if a.delta ~= b.delta then return a.delta > b.delta end
            return a.id < b.id
        end)
        local keep = {}
        for i = 1, math.min(U.PER_SLOT, #list) do
            local h = list[i]
            keep[i] = h
            out.byItem[h.id] = h
            out.count = out.count + 1
            for _, s in ipairs(h.sources) do
                local k = s.dungeon.key .. ":" .. s.entry
                out.byBoss[k] = (out.byBoss[k] or 0) + 1
            end
        end
        out.slots[#out.slots + 1] = { slot = slot, name = U.SlotName(slot), items = keep }
    end
    table.sort(out.slots, function(a, b) return ORDER[a.slot] < ORDER[b.slot] end)
    return out
end

-- Kurzer Text zu einem Treffer: „+12 % · Kopf · ab Stufe 32“
function U.Note(h)
    if type(h) ~= "table" then return "" end
    local parts = { h.empty and L["Platz leer"] or (L["+%d %%"]):format(math.floor(h.pct + 0.5)), U.SlotName(h.slot) }
    if h.soon then parts[#parts + 1] = (L["ab Stufe %d"]):format(h.minLevel) end
    return table.concat(parts, " · ")
end

-- Zeilen für die Trefferliste im Dungeon-Fenster (Form wie D.Search: id, dungeon, entry, source)
function U.Rows(res)
    local rows = {}
    for _, s in ipairs(type(res) == "table" and res.slots or {}) do
        for _, h in ipairs(s.items) do
            local src = h.sources[1]
            if src then
                rows[#rows + 1] = { id = h.id, dungeon = src.dungeon, entry = src.entry, upgrade = h,
                                    source = { npc = src.npc, name = src.name }, note = U.Note(h) }
            end
        end
    end
    return rows
end

-- Die besten Treffer über alle Plätze (je Platz nur der beste), stärkste zuerst
function U.Best(res, n)
    local list = {}
    for _, s in ipairs(type(res) == "table" and res.slots or {}) do
        if s.items[1] then list[#list + 1] = s.items[1] end
    end
    table.sort(list, function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.id < b.id
    end)
    local out = {}
    for i = 1, math.min(n or #list, #list) do out[i] = list[i] end
    return out
end

---------------------------------------------------------------------
-- Spiel: Daten von Scales und vom Client
---------------------------------------------------------------------
-- Geschützter Aufruf, der alle Rückgabewerte weiterreicht (GetItemInfo liefert über zehn)
local function Pass(ok, ...) if ok then return ... end end
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    return Pass(pcall(f, ...))
end

local failed = {}   -- Beute, die das Spiel nicht liefern konnte (gilt bis zum Neuladen)

-- nil, solange Scales (Item-Vergleich) noch keine Gewichte hat
function U.Context()
    local S = ns.Scales
    local Cmp = S and S.Compare
    if not (Cmp and Cmp.Evaluate and type(S.weights) == "table") then return nil end
    local I = C_Item
    if not (I and I.GetItemInfo) then return nil end
    local _, class = UnitClass("player")
    local level = tonumber((UnitLevel("player"))) or 1
    local D = ns.Dungeons
    return {
        level = level,
        minPct = type(ScalesDB) == "table" and tonumber(ScalesDB.minUpgradePct) or nil,
        usable = function(id)
            if not (D and D.Matches and type(class) == "string") then return true end
            return Call(D.Matches, id, class) == true
        end,
        info = function(id)
            local name, link, _, _, minLevel, _, _, _, equipLoc = Call(I.GetItemInfo, id)
            if type(name) ~= "string" or ns.IsSecret(name) then return false end
            return true, link, minLevel, equipLoc
        end,
        owned = function(id)
            local n = I.GetItemCount and Call(I.GetItemCount, id, true)
            return type(n) == "number" and not ns.IsSecret(n) and n > 0
        end,
        evaluate = function(link) return (Call(Cmp.Evaluate, link)) end,
        request = function(id) if I.RequestLoadItemDataByID then Call(I.RequestLoadItemDataByID, id) end end,
        failed = function(id) return failed[id] end,
    }
end

local cache, dirty = nil, true
local single, tries = {}, {}   -- Gegenstand -> Treffer oder false; wie oft vergeblich gefragt
U.onChange = nil   -- function(): Dungeon-Fenster neu zeichnen (GuildPrideDungeonUI.lua)

-- Ergebnis (zwischengespeichert, bis sich Ausrüstung, Stufe oder Taschen ändern); ready = false ohne Scales
function U.Result()
    if cache and not dirty then return cache end
    local ctx = U.Context()
    if not ctx then
        return { slots = {}, byItem = {}, byBoss = {}, count = 0, pending = 0, ready = false }
    end
    cache = U.Compute(ns.DungeonData, ctx)
    cache.ready = true
    dirty = false
    return cache
end

function U.Invalidate()
    dirty = true
    single, tries = {}, {}
    if U.onChange then ns.Debounce("upgradesChanged", 1, function() ns.Try(U.onChange) end) end
end

-- Einzelprüfung ohne Schalter „Upgrade-Finder“ (für Handwerksanfragen, Crafting/GuildPrideCraftReq.lua):
-- Treffer oder nil, dazu: lädt das Spiel den Gegenstand noch? (dann später noch einmal fragen)
function U.Check(id, minPct)
    local ctx = U.Context()
    if not ctx then return nil, false end
    local out = { pending = 0, requested = 0 }
    local thresh = math.max(U.MIN_PCT, tonumber(minPct) or tonumber(ctx.minPct) or 0)
    local hit = Judge(id, ctx, ctx.level, thresh, out)
    return hit or nil, out.pending > 0
end

function U.Hit(id) return U.Wanted() and U.Result().byItem[id] or nil end
-- Ein beliebiger Gegenstand (z. B. Questbelohnung): Treffer oder nil. Lädt ihn das Spiel noch, später noch einmal fragen.
function U.Item(id)
    if not U.Wanted() then return nil end
    if single[id] ~= nil then return single[id] or nil end
    local ctx = U.Context()
    if not ctx then return nil end
    local out = { pending = 0, requested = 0 }
    local hit = Judge(id, ctx, ctx.level, math.max(U.MIN_PCT, tonumber(ctx.minPct) or 0), out)
    if out.pending > 0 then
        tries[id] = (tries[id] or 0) + 1
        if tries[id] >= 4 then single[id] = false end
        return nil
    end
    single[id] = hit or false
    return hit or nil
end
function U.BossCount(key, n)
    if not U.Wanted() then return 0 end
    return U.Result().byBoss[tostring(key) .. ":" .. tostring(n)] or 0
end

-- Text, wenn die Liste leer ist
function U.EmptyText(res)
    if type(res) ~= "table" or res.ready == false then
        return L["Der Item-Vergleich (Scales) ist noch nicht bereit – gleich noch einmal öffnen."]
    end
    if (res.pending or 0) > 0 then return L["Die Beute wird noch vom Spiel geladen – gleich noch einmal öffnen."] end
    return L["Gerade droppt in Dungeons zu deiner Stufe nichts, das deine Ausrüstung deutlich verbessert."]
end

-- Untertitel der Liste
function U.Summary(res)
    if type(res) ~= "table" or res.ready == false then return "" end
    local text = (L["%d Verbesserungen · Vergleich mit deiner Ausrüstung (Scales) · Klick zeigt den Boss"]):format(res.count or 0)
    if (res.pending or 0) > 0 then text = text .. " · " .. (L["%d Items laden noch"]):format(res.pending) end
    return text
end

-- Zeile im Tooltip eines Beute-Items
function U.TooltipText(h)
    if type(h) ~= "table" then return nil end
    local text = h.empty and (L["Upgrade für dich: %s ist leer"]):format(U.SlotName(h.slot))
        or (L["Upgrade für dich: +%d %% gegenüber deinem Teil (%s)"]):format(math.floor(h.pct + 0.5), U.SlotName(h.slot))
    if h.soon then text = text .. " · " .. (L["ab Stufe %d"]):format(h.minLevel) end
    return text
end

---------------------------------------------------------------------
-- Tagesplaner (Comfort/GuildPridePlanner.lua): die zwei stärksten Upgrades
---------------------------------------------------------------------
function U.PlannerRows(add)
    if not U.Wanted() then return end
    local D = ns.Dungeons
    for _, h in ipairs(U.Best(U.Result(), 2)) do
        local src = h.sources[1]
        local name = ns.ItemInfo(h.id)
        local boss = D and D.BossName and D.BossName(src.npc, src.name) or src.name or "?"
        add({ prio = 39, kind = "upgrade",
              text = (L["Upgrade: %s – %s"]):format(type(name) == "string" and name or ("#" .. h.id), U.Note(h)),
              sub = (L["%s in %s"]):format(tostring(boss), D and D.Name and D.Name(src.dungeon) or src.dungeon.key),
              click = function() if D and D.ShowHit then D.ShowHit(U.Rows({ slots = { { items = { h } } } })[1]) end end })
    end
end

---------------------------------------------------------------------
-- /gp upgrades [liste]
---------------------------------------------------------------------
function U.PrintList()
    local res = U.Result()
    if res.ready == false or res.count == 0 then ns.Print(U.EmptyText(res)); return end
    local D = ns.Dungeons
    ns.Print((L["Upgrades für dich (%d):"]):format(res.count))
    for _, s in ipairs(res.slots) do
        local h, src = s.items[1], s.items[1].sources[1]
        local _, link = ns.ItemInfo(h.id)
        local boss = D and D.BossName and D.BossName(src.npc, src.name) or src.name or "?"
        ns.Print(("  %s: %s %s – %s, %s"):format(s.name, type(link) == "string" and link or ("#" .. h.id), U.Note(h),
            tostring(boss), D and D.Name and D.Name(src.dungeon) or src.dungeon.key))
    end
end

ns.Command({ "upgrades", "upgrade", "verbesserungen" }, function(rest)
    if not U.Wanted() then ns.Print(L["Der Upgrade-Finder ist aus (Einstellungen › Komfort)."]); return end
    rest = strtrim(rest or ""):lower()
    if rest == "liste" or rest == "list" or rest == "chat" then return U.PrintList() end
    local D = ns.Dungeons
    if D and D.OpenUpgrades then D.OpenUpgrades() else U.PrintList() end
end)

-- Neu rechnen, wenn sich Ausrüstung, Stufe, Spezialisierung oder Taschen ändern oder Item-Daten eintreffen
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "BAG_UPDATE_DELAYED", "CHARACTER_POINTS_CHANGED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED")
ev:SetScript("OnEvent", function(_, event, id)
    if event == "GET_ITEM_INFO_RECEIVED" then
        -- nur für Beute, auf die wir warten (sonst kommt das Ereignis zu oft)
        if type(id) ~= "number" or not (cache and cache.waiting[id]) or failed[id] then return end
        -- Antwort ohne Daten: nicht noch einmal anfragen, sonst beginnt mit jeder Antwort alles von vorn
        local name = Call(C_Item and C_Item.GetItemInfo, id)
        if type(name) ~= "string" or ns.IsSecret(name) then failed[id] = true end
    end
    U.Invalidate()
end)
