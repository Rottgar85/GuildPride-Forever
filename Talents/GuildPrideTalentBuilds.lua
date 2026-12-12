-- GuildPride Talentplaner: Builds speichern, prüfen und mit der echten Verteilung vergleichen
-- Ein Build gehört zu einem Charakter (Name-Realm) und dessen Klasse. Er besteht nur aus Zahlen:
-- Ränge je Talentknoten und die Reihenfolge, in der die Punkte gesetzt wurden. Nichts davon wird ausgeführt;
-- Import liest nur Zahlen und einen Namen. Das Addon verteilt NIE selbst Talentpunkte.
--   B.Chars() / B.Mine()               Speicher aller Charaktere / des eingeloggten Charakters
--   B.New(name) · B.Rename · B.Copy · B.Delete · B.SetActive · B.Save(id, entwurf)
--   B.Validate(c, build) → Probleme    B.CanAdd / B.CanRemove(c, ränge, knoten) → ok, Grund
--   B.Compare(c, build, aktuell) → { status je Knoten, Summen, Prozent }     B.Next(c, build, aktuell) → Knoten, Grund
--   B.Export(build) / B.Import(text)   Textform „GPT1;KLASSE;Stufe;Name;Knoten:Rang,…;Knoten,Knoten,…“
-- Gespeichert: GuildPrideDB.talentPlans = { v = 1, chars = { [Charakter] = { class, active, nextId,
--              builds = { [id] = { name, class, level, note, ranks = { [Knoten] = Rang }, order = { Knoten … }, hash, t } },
--              snap = { pts, ok, todo, wrong, free, build, t } } } }
local ADDON, ns = ...
local L = ns.L
local TP = ns.TalentPlan
if not TP then return end
local D = TP.Data
local B = {}
TP.Builds = B

B.MAX_BUILDS = 20
B.MAX_NAME = 40
B.MAX_NOTE = 300
B.TEMPLATES = { "Leveling", "PvE DPS", "PvE Tank", "PvP", "Raid", L["Eigener Build"] }

local function Num(v) return ns.Bounded(v) end
local function Clean(s, max)
    if type(s) ~= "string" then return nil end
    s = s:gsub("[%c|;]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then return nil end
    return s:sub(1, max)
end
B.Clean = Clean

---------------------------------------------------------------------
-- Speicher und Migration
---------------------------------------------------------------------
-- Ränge und Reihenfolge: nur Zahlen, Reihenfolge passt zu den Rängen (sonst neu aus den Rängen)
local function CleanRanks(ranks)
    local out = {}
    for id, r in pairs(type(ranks) == "table" and ranks or {}) do
        id, r = tonumber(id), ns.Bounded(r, 1, 10)
        if id and id > 0 and id == math.floor(id) and r and r == math.floor(r) then out[id] = r end
    end
    return out
end
function B.OrderFits(ranks, order)
    if type(order) ~= "table" then return false end
    local seen = {}
    for _, id in ipairs(order) do
        if type(id) ~= "number" then return false end
        seen[id] = (seen[id] or 0) + 1
    end
    for id, r in pairs(ranks) do if seen[id] ~= r then return false end end
    for id in pairs(seen) do if not ranks[id] then return false end end
    return true
end
-- Reihenfolge ohne Angabe: Baum, Reihe, Spalte (mit Daten), sonst nach Knoten-ID
function B.DefaultOrder(c, ranks)
    local ids = {}
    for id in pairs(ranks) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b)
        local na, nb = c and c.nodes[a], c and c.nodes[b]
        if na and nb then
            if na.tree ~= nb.tree then return na.tree < nb.tree end
            if na.row ~= nb.row then return na.row < nb.row end
            if na.col ~= nb.col then return na.col < nb.col end
        elseif na or nb then return na ~= nil end
        return a < b
    end)
    local order = {}
    for _, id in ipairs(ids) do for _ = 1, ranks[id] do order[#order + 1] = id end end
    return order
end

function B.CleanBuild(b, class)
    if type(b) ~= "table" then return nil end
    local out = { name = Clean(b.name, B.MAX_NAME) or L["Unbenannt"], class = type(b.class) == "string" and b.class or class,
                  level = ns.Bounded(b.level, 1, 100), note = Clean(b.note, B.MAX_NOTE), hash = type(b.hash) == "string" and b.hash or nil,
                  t = ns.Bounded(b.t, 0) }
    out.ranks = CleanRanks(b.ranks)
    local order = {}
    for _, id in ipairs(type(b.order) == "table" and b.order or {}) do if type(id) == "number" then order[#order + 1] = id end end
    out.order = B.OrderFits(out.ranks, order) and order or B.DefaultOrder(D.For(out.class), out.ranks)
    return out
end

function B.Migrate(t)
    if type(t.chars) ~= "table" then t.chars = {} end
    for key, ch in pairs(t.chars) do
        if type(key) ~= "string" or type(ch) ~= "table" then t.chars[key] = nil
        else
            if type(ch.builds) ~= "table" then ch.builds = {} end
            local n = 0
            for id, b in pairs(ch.builds) do
                local clean = type(id) == "string" and #id <= 12 and B.CleanBuild(b, ch.class)
                if clean then ch.builds[id] = clean; n = n + 1 else ch.builds[id] = nil end
            end
            if ch.active ~= nil and not ch.builds[ch.active] then ch.active = nil end
            ch.nextId = math.max(ns.Bounded(ch.nextId, 1) or 1, n + 1)
            if ch.snap ~= nil and type(ch.snap) ~= "table" then ch.snap = nil end
        end
    end
end
function B.DB() return ns.Store("talentPlans", 1, B.Migrate) end
function B.Chars() return B.DB().chars end

function B.Mine(create)
    local me = ns.Me and ns.Me()
    if type(me) ~= "string" then return nil end
    local all = B.Chars()
    local ch = all[me]
    if not ch and create then
        local _, class = UnitClass("player")
        ch = { class = class, builds = {}, nextId = 1 }
        all[me] = ch
    end
    if ch then
        local _, class = UnitClass("player")
        if type(class) == "string" then ch.class = class end
    end
    return ch, me
end

-- Builds sortiert nach Name: { { id, b } }
function B.List(ch)
    local out = {}
    for id, b in pairs(ch and ch.builds or {}) do out[#out + 1] = { id = id, b = b } end
    table.sort(out, function(a, b)
        if a.b.name ~= b.b.name then return a.b.name:lower() < b.b.name:lower() end
        return a.id < b.id
    end)
    return out
end
function B.Active(ch)
    ch = ch or B.Mine()
    if not ch or not ch.active then return nil end
    return ch.builds[ch.active], ch.active
end

local function Count(ch) local n = 0; for _ in pairs(ch.builds) do n = n + 1 end; return n end
local function UniqueName(ch, name, skip)
    local base, i = name, 2
    local function Taken(n) for id, b in pairs(ch.builds) do if id ~= skip and b.name == n then return true end end end
    while Taken(name) do name = ("%s (%d)"):format(base, i); i = i + 1 end
    return name
end

function B.New(name, from)
    local ch = B.Mine(true)
    if not ch then return nil, L["Charakter unbekannt."] end
    if Count(ch) >= B.MAX_BUILDS then return nil, (L["Höchstens %d Builds je Charakter."]):format(B.MAX_BUILDS) end
    local id = "b" .. ch.nextId
    ch.nextId = ch.nextId + 1
    local c = D.For(ch.class)
    local b = B.CleanBuild(from or {}, ch.class)
    b.name = UniqueName(ch, Clean(name, B.MAX_NAME) or b.name, nil)
    b.class = ch.class
    b.t = time()
    b.hash = b.hash or (c and c.hash)
    ch.builds[id] = b
    if not ch.active then ch.active = id end
    return id, b
end
function B.Rename(id, name)
    local ch = B.Mine()
    local b = ch and ch.builds[id]
    name = Clean(name, B.MAX_NAME)
    if not (b and name) then return false end
    b.name = UniqueName(ch, name, id)
    return true
end
function B.SetNote(id, note)
    local ch = B.Mine()
    local b = ch and ch.builds[id]
    if not b then return false end
    b.note = Clean(note, B.MAX_NOTE)
    return true
end
function B.Copy(id)
    local ch = B.Mine()
    local b = ch and ch.builds[id]
    if not b then return nil end
    return B.New((L["%s (Kopie)"]):format(b.name), b)
end
function B.Delete(id)
    local ch = B.Mine()
    if not (ch and ch.builds[id]) then return false end
    ch.builds[id] = nil
    if ch.active == id then ch.active = nil end
    return true
end
function B.SetActive(id)
    local ch = B.Mine()
    if not ch or (id ~= nil and not ch.builds[id]) then return false end
    ch.active = id
    if TP.Changed then ns.Try(TP.Changed, "active") end
    return true
end
-- Entwurf übernehmen: { ranks, order, level }
function B.Save(id, draft)
    local ch = B.Mine()
    local b = ch and ch.builds[id]
    if not (b and type(draft) == "table") then return false end
    b.ranks = CleanRanks(draft.ranks)
    b.order = B.OrderFits(b.ranks, draft.order) and { unpack(draft.order) } or B.DefaultOrder(D.For(b.class), b.ranks)
    b.level = ns.Bounded(draft.level, 1, 100) or b.level
    local c = D.For(b.class)
    b.hash = c and c.hash or b.hash
    b.t = time()
    if TP.Changed then ns.Try(TP.Changed, "save") end
    return true
end

---------------------------------------------------------------------
-- Regeln: Punkte, Reihen-Sperre, Voraussetzungen
---------------------------------------------------------------------
-- Punkte je Baum; above = nur Reihen oberhalb von row
function B.Spent(c, ranks, tree, aboveRow)
    local n = 0
    for id, r in pairs(ranks) do
        local node = c.nodes[id]
        if node and node.tree == tree and (not aboveRow or node.row < aboveRow) then n = n + r * (node.cost or 1) end
    end
    return n
end
function B.Total(c, ranks)
    local n = 0
    for id, r in pairs(ranks) do
        local node = c and c.nodes[id]
        n = n + r * (node and node.cost or 1)
    end
    return n
end

-- Fehlt eine Voraussetzung? Gibt den ersten fehlenden Knoten zurück (oder nil)
function B.MissingPre(c, ranks, id)
    local node = c.nodes[id]
    if not node or #node.pre == 0 then return nil end
    local anyList, anyOk = {}, false
    for _, p in ipairs(node.pre) do
        local src = c.nodes[p[1]]
        local full = src and (ranks[p[1]] or 0) >= src.max
        if p[2] == "any" then
            anyList[#anyList + 1] = p[1]
            if full then anyOk = true end
        elseif not full then
            return p[1]
        end
    end
    if #anyList > 0 and not anyOk then return anyList[1] end
    return nil
end
-- Reihen-Sperre erfüllt? (Punkte im selben Baum in den Reihen darüber)
function B.GateOk(c, ranks, id)
    local node = c.nodes[id]
    if not node or (node.req or 0) <= 0 then return true end
    return B.Spent(c, ranks, node.tree, node.row) >= node.req
end

-- Darf ein Punkt dazu? budget = Punkte, die der Build höchstens haben darf
function B.CanAdd(c, ranks, id, budget)
    local node = c and c.nodes[id]
    if not node then return false, L["Talent unbekannt"] end
    if (ranks[id] or 0) >= node.max then return false, L["Höchster Rang erreicht"] end
    if budget and B.Total(c, ranks) + (node.cost or 1) > budget then return false, (L["Keine Punkte mehr frei (%d)"]):format(budget) end
    if not B.GateOk(c, ranks, id) then
        return false, (L["Benötigt %d Punkte in %s"]):format(node.req, D.TreeName(c, node.tree))
    end
    local miss = B.MissingPre(c, ranks, id)
    if miss then
        local src = c.nodes[miss]
        return false, (L["Benötigt %s (%d/%d)"]):format(D.Name(c, miss), ranks[miss] or 0, src and src.max or 0)
    end
    return true
end

-- Probleme eines Builds: { { id, kind = "unknown" | "max" | "gate" | "pre" | "budget" | "class" | "hash", text } }
function B.Validate(c, build, budget)
    local out = {}
    if not c then
        out[1] = { kind = "nodata", text = L["Keine Talentdaten für diese Klasse."] }
        return out
    end
    local ranks = build.ranks or {}
    for id, r in pairs(ranks) do
        local node = c.nodes[id]
        if not node then
            out[#out + 1] = { id = id, kind = "unknown", text = (L["Unbekanntes Talent %s"]):format(tostring(id)) }
        elseif r > node.max then
            out[#out + 1] = { id = id, kind = "max", text = (L["%s: Rang %d über dem Höchstrang %d"]):format(D.Name(c, id), r, node.max) }
        else
            if not B.GateOk(c, ranks, id) then
                out[#out + 1] = { id = id, kind = "gate", text = (L["%s: benötigt %d Punkte in %s"]):format(D.Name(c, id), node.req, D.TreeName(c, node.tree)) }
            end
            local miss = B.MissingPre(c, ranks, id)
            if miss then
                out[#out + 1] = { id = id, kind = "pre", text = (L["%s: benötigt %s voll"]):format(D.Name(c, id), D.Name(c, miss)) }
            end
        end
    end
    budget = budget or D.MaxPoints(c)
    local total = B.Total(c, ranks)
    if total > budget then out[#out + 1] = { kind = "budget", text = (L["%d Punkte, erlaubt sind %d"]):format(total, budget) } end
    if build.class and c.class and build.class ~= c.class then out[#out + 1] = { kind = "class", text = L["Build gehört zu einer anderen Klasse."] } end
    if build.hash and c.hash and build.hash ~= c.hash then
        out[#out + 1] = { kind = "hash", soft = true, text = L["Die Talentdaten haben sich seit dem Speichern geändert – Build bitte prüfen."] }
    end
    table.sort(out, function(a, b) return (a.text or "") < (b.text or "") end)
    return out
end
-- Nur harte Probleme zählen (Hinweis „Daten geändert“ ist weich)
function B.Broken(problems)
    for _, p in ipairs(problems or {}) do if not p.soft then return true end end
    return false
end

-- Darf ein Punkt weg? Nur wenn danach nichts kaputt ist, was vorher heil war
function B.CanRemove(c, ranks, id)
    if not c or (ranks[id] or 0) <= 0 then return false, L["Kein Punkt gesetzt"] end
    local before = {}
    for _, p in ipairs(B.Validate(c, { ranks = ranks }, math.huge)) do before[(p.id or 0) .. p.kind] = true end
    local after = {}
    for k, v in pairs(ranks) do after[k] = v end
    after[id] = after[id] - 1
    if after[id] <= 0 then after[id] = nil end
    for _, p in ipairs(B.Validate(c, { ranks = after }, math.huge)) do
        if not before[(p.id or 0) .. p.kind] then return false, (L["Andere Talente hängen davon ab: %s"]):format(D.Name(c, p.id)) end
    end
    return true
end

-- Entwurf bearbeiten (Planer): Punkt dazu / weg, Reihenfolge mitführen
function B.AddPoint(c, draft, id, budget)
    local ok, why = B.CanAdd(c, draft.ranks, id, budget)
    if not ok then return false, why end
    draft.ranks[id] = (draft.ranks[id] or 0) + 1
    draft.order[#draft.order + 1] = id
    return true
end
function B.RemovePoint(c, draft, id)
    local ok, why = B.CanRemove(c, draft.ranks, id)
    if not ok then return false, why end
    draft.ranks[id] = draft.ranks[id] - 1
    if draft.ranks[id] <= 0 then draft.ranks[id] = nil end
    for i = #draft.order, 1, -1 do
        if draft.order[i] == id then table.remove(draft.order, i); break end
    end
    return true
end
function B.Draft(build)
    local d = { ranks = {}, order = {}, level = build and build.level }
    for k, v in pairs(build and build.ranks or {}) do d.ranks[k] = v end
    for i, v in ipairs(build and build.order or {}) do d.order[i] = v end
    return d
end
-- Entwurf aus der aktuellen Verteilung (Reihenfolge: Baum, Reihe, Spalte)
function B.DraftFromCurrent(c, cur)
    local d = { ranks = {}, order = {} }
    for id, r in pairs(cur and cur.ranks or {}) do if c.nodes[id] then d.ranks[id] = math.min(r, c.nodes[id].max) end end
    d.order = B.DefaultOrder(c, d.ranks)
    return d
end

---------------------------------------------------------------------
-- Vergleich Zielbuild ↔ tatsächliche Verteilung
---------------------------------------------------------------------
-- Status je Knoten: "ok" (grün), "todo" (gelb, fehlt noch), "wrong" (rot, anders verteilt), nil (neutral)
B.OK, B.TODO, B.WRONG = "ok", "todo", "wrong"
function B.NodeStatus(target, current)
    target, current = target or 0, current or 0
    if current > target then return B.WRONG end
    if current < target then return B.TODO end
    if target > 0 then return B.OK end
    return nil
end

-- Gibt nil zurück, wenn ohne Daten oder Verteilung nichts Sicheres zu sagen ist
function B.Compare(c, build, cur)
    if not (c and build and cur) then return nil end
    local r = { nodes = {}, target = 0, correct = 0, missing = 0, wrongPts = 0, wrong = 0, done = 0, open = 0, unknown = 0,
                lists = { ok = {}, todo = {}, wrong = {} } }
    local seen = {}
    local function One(id)
        if seen[id] then return end
        seen[id] = true
        local node = c.nodes[id]
        local t, have = build.ranks[id] or 0, cur.ranks[id] or 0
        if not node then
            if t > 0 then r.unknown = r.unknown + 1 end
            return
        end
        local s = B.NodeStatus(t, have)
        r.target = r.target + t
        r.correct = r.correct + math.min(t, have)
        if s then r.nodes[id] = { status = s, target = t, have = have, max = node.max } end
        if s == B.OK then r.done = r.done + 1; table.insert(r.lists.ok, id)
        elseif s == B.TODO then r.missing = r.missing + (t - have); r.open = r.open + 1; table.insert(r.lists.todo, id)
        elseif s == B.WRONG then r.wrongPts = r.wrongPts + (have - t); r.wrong = r.wrong + 1; table.insert(r.lists.wrong, id) end
    end
    for id in pairs(build.ranks) do One(id) end
    for id in pairs(cur.ranks) do One(id) end
    r.percent = r.target > 0 and math.floor(r.correct / r.target * 100 + 0.5) or 0
    r.free = cur.free
    local function ByPlace(a, b)
        local na, nb = c.nodes[a], c.nodes[b]
        if na.tree ~= nb.tree then return na.tree < nb.tree end
        if na.row ~= nb.row then return na.row < nb.row end
        return na.col < nb.col
    end
    for _, list in pairs(r.lists) do table.sort(list, ByPlace) end
    return r
end

-- Nächster sinnvoller Punkt nach der Reihenfolge des Builds, nur wenn seine Voraussetzungen in der
-- tatsächlichen Verteilung erfüllt sind. Rückgabe: Knoten (oder nil), Grund/Hinweis
function B.Next(c, build, cur)
    if not (c and build and cur) then return nil end
    local order = B.OrderFits(build.ranks, build.order) and build.order or B.DefaultOrder(c, build.ranks)
    local seen, blocked = {}, nil
    for _, id in ipairs(order) do
        seen[id] = (seen[id] or 0) + 1
        local node = c.nodes[id]
        if node and (cur.ranks[id] or 0) < seen[id] then
            -- dieser Punkt fehlt noch
            if B.GateOk(c, cur.ranks, id) and not B.MissingPre(c, cur.ranks, id) then
                return id, nil
            end
            if not blocked then
                local _, why = B.CanAdd(c, cur.ranks, id)
                blocked = { id = id, why = why }
            end
        end
    end
    if blocked then return nil, (L["%s ist noch gesperrt: %s"]):format(D.Name(c, blocked.id), tostring(blocked.why)) end
    return nil, nil
end

---------------------------------------------------------------------
-- Stand je Charakter (für Charakter-Zentrale und Intelligence)
---------------------------------------------------------------------
function B.Snapshot()
    local ch = B.Mine()
    if not ch then return nil end
    local c = D.For(ch.class)
    local cur = c and D.Current(c)
    local build = B.Active(ch)
    if not cur then return ch.snap end
    local total = 0
    for _, s in ipairs(cur.spent) do total = total + s end
    local snap = { pts = total, free = cur.free, t = time(), level = ns.Bounded(UnitLevel("player"), 1, 100) }
    local cmp = build and B.Compare(c, build, cur)
    if cmp then
        snap.build, snap.ok, snap.todo, snap.wrong, snap.pct = build.name, cmp.correct, cmp.missing, cmp.wrong, cmp.percent
        snap.target = cmp.target
    end
    ch.snap = snap
    return snap
end

---------------------------------------------------------------------
-- Export / Import (nur Zahlen und ein Name; es wird nie Code ausgeführt)
---------------------------------------------------------------------
function B.Export(b)
    if not b then return nil end
    local parts = {}
    local ids = {}
    for id in pairs(b.ranks) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do parts[#parts + 1] = id .. ":" .. b.ranks[id] end
    local order = {}
    for i, id in ipairs(b.order or {}) do order[i] = tostring(id) end
    return ("GPT1;%s;%d;%s;%s;%s"):format(b.class or "?", b.level or 0, (Clean(b.name, B.MAX_NAME) or ""), table.concat(parts, ","), table.concat(order, ","))
end

-- Text → Build-Tabelle (ungeprüft gegen Talentdaten) oder nil, Grund
function B.Import(text)
    if type(text) ~= "string" or #text > 4000 then return nil, L["Text zu lang oder leer."] end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    local class, level, name, ranks, order = text:match("^GPT1;([%u]+);(%d+);([^;]*);([%d:,]*);([%d,]*)$")
    if not class then return nil, L["Das ist kein GuildPride-Talentbuild (GPT1)."] end
    local b = { class = class, level = ns.Bounded(tonumber(level), 1, 100), name = Clean(name, B.MAX_NAME), ranks = {}, order = {} }
    local n = 0
    for id, r in ranks:gmatch("(%d+):(%d+)") do
        n = n + 1
        if n > 200 then return nil, L["Zu viele Talente."] end
        b.ranks[tonumber(id)] = tonumber(r)
    end
    for id in order:gmatch("%d+") do
        if #b.order >= 400 then break end
        b.order[#b.order + 1] = tonumber(id)
    end
    return B.CleanBuild(b, class)
end
