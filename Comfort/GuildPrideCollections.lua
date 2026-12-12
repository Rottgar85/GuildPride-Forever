-- GuildPride: Sammelziele (/gp sammlung; Schalter collections, ab Medium)
-- Eigene Ziele mit Fortschritt – automatisch, wo das Spiel es verrät, sonst von Hand:
--   mount   ein bestimmtes Reittier    automatisch: C_MountJournal.GetMountIDs/GetMountInfoByID (isCollected)
--   mounts  Anzahl Reittiere            automatisch: dieselben Funktionen (gesammelte zählen)
--   pets    Anzahl Haustiere            automatisch: C_PetJournal.GetNumPets (besessene), sonst GetNumCompanions("CRITTER")
--   rep     Ruf bei einer Fraktion      automatisch: Ruf-Planer (ns.Rep.Read, C_Reputation)
--   item    Gegenstand × Menge          automatisch: Taschen + Bank (C_Item.GetItemCount), Quelle aus den Dungeon-Daten
--   manual  alles andere (Erfolge, Spielzeug, Titel …): Fortschritt trägst du selbst ein
-- Automatisch gelesen wird nur beim Einloggen und wenn die Liste angezeigt wird – nicht im Hintergrund. Gilt ein
-- Ziel für einen anderen Charakter, steht der zuletzt gelesene Stand mit Datum da. Fehlt eine Funktion im Spiel,
-- heißt das Ziel „nicht lesbar“ und kann von Hand geführt werden. Nichts wird gesendet.
-- Gespeichert: GuildPrideDB.collectionData = { v = 1, seq, goals = { { id, kind, ref, target, name, char, have, t, last, lastT, doneAt } } }
local ADDON, ns = ...
local L = ns.L

local Col = {}
ns.Collections = Col
Col.VERSION = 1
Col.MAX_GOALS = 60
Col.KINDS = { mount = true, mounts = true, pets = true, rep = true, item = true, manual = true }
local MAX_MOUNTS = 3000

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function Col.Wanted() return Opt("collections") and (not ns.TierAllows or ns.TierAllows("solo")) end
local function Me() return ns.Me() end
local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end
local Num = ns.Bounded

---------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------
function Col.Migrate(t)
    t.goals = type(t.goals) == "table" and t.goals or {}
    t.seq = tonumber(t.seq) or 0
    local seen = {}
    for i = #t.goals, 1, -1 do
        local g = t.goals[i]
        if type(g) ~= "table" or not Col.KINDS[g.kind] or type(g.name) ~= "string" or not Num(g.target, 1, 10 ^ 7) then
            table.remove(t.goals, i)
        else
            if not g.id or seen[g.id] then t.seq = t.seq + 1; g.id = t.seq end
            seen[g.id] = true
            g.have = Num(g.have, 0, 10 ^ 7)
            g.last = Num(g.last, 0, 10 ^ 7)
            if type(g.char) ~= "string" then g.char = nil end
        end
    end
    for _, g in ipairs(t.goals) do if type(g.id) == "number" and g.id > t.seq then t.seq = g.id end end
    ns.Trim(t.goals, Col.MAX_GOALS)
end
function Col.DB() return ns.Store("collectionData", Col.VERSION, Col.Migrate) end

---------------------------------------------------------------------
-- Spiel lesen (alles mit pcall; nil = nicht lesbar)
---------------------------------------------------------------------
local function MountIDs()
    local J = C_MountJournal
    if not (J and J.GetMountIDs and J.GetMountInfoByID) then return nil end
    local ok, ids = pcall(J.GetMountIDs)
    return ok and type(ids) == "table" and ids or nil
end
local function MountInfo(id)
    local ok, name, _, icon, _, _, _, _, _, _, _, collected = pcall(C_MountJournal.GetMountInfoByID, id)
    if not ok or type(name) ~= "string" or Secret(name) then return nil end
    return name, collected == true, icon
end

-- Gesammelte Reittiere → Zahl oder nil
function Col.MountCount()
    local ids = MountIDs()
    if not ids then return nil end
    local n = 0
    for i, id in ipairs(ids) do
        if i > MAX_MOUNTS then break end
        local name, collected = MountInfo(id)
        if name and collected then n = n + 1 end
    end
    return n
end

-- Reittier per Nummer oder Name → id, name (nil, wenn das Spiel es nicht kennt)
function Col.FindMount(text)
    local ids = MountIDs()
    if not ids or type(text) ~= "string" then return nil end
    local want = strtrim(text):lower()
    local num = tonumber(want)
    for i, id in ipairs(ids) do
        if i > MAX_MOUNTS then break end
        local name = MountInfo(id)
        if name and (id == num or name:lower() == want) then return id, name end
    end
    return nil
end

function Col.MountCollected(id)
    if not MountIDs() then return nil end
    local name, collected = MountInfo(id)
    if not name then return nil end
    return collected
end

-- Besessene Haustiere → Zahl oder nil
function Col.PetCount()
    local P = C_PetJournal
    if P and P.GetNumPets then
        local ok, _, owned = pcall(P.GetNumPets)
        if ok and type(owned) == "number" and not Secret(owned) then return owned end
    end
    if GetNumCompanions then
        local ok, n = pcall(GetNumCompanions, "CRITTER")
        if ok and type(n) == "number" and not Secret(n) then return n end
    end
    return nil
end

local function Faction(id)
    local R = ns.Rep
    if not (R and R.Read) then return nil end
    for _, f in ipairs((R.Read())) do if f.id == id then return f end end
    return nil
end
function Col.FindFaction(text)
    local R = ns.Rep
    if not (R and R.Read) or type(text) ~= "string" then return nil end
    local want = strtrim(text):lower()
    local num = tonumber(want)
    for _, f in ipairs((R.Read())) do
        if f.id == num or f.name:lower() == want then return f.id, f.name end
    end
    return nil
end
-- Stufe als Zahl 1–8 oder Name („Ehrfürchtig“, „Exalted“)
function Col.ParseStanding(text)
    local n = tonumber(text)
    if n then return n >= 1 and n <= 8 and math.floor(n) or nil end
    local want = strtrim(text or ""):lower()
    local R = ns.Rep
    for i = 1, 8 do
        if R and R.StandingName and R.StandingName(i):lower() == want then return i end
    end
    return nil
end

local function ItemCount(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return nil end
    local ok, n = pcall(f, id, true)
    return ok and type(n) == "number" and not Secret(n) and n or nil
end

local function ItemName(id)
    local Craft = ns.Craft
    return Craft and Craft.ItemName and Craft.ItemName(id) or ("#" .. id)
end

---------------------------------------------------------------------
-- Ziele anlegen
---------------------------------------------------------------------
-- Eingabe → goal oder nil, Fehler. Formen (Deutsch oder Englisch):
--   "Reittier: Name"  "Reittiere: 50"  "Haustiere: 30"  "Ruf: Fraktion; Stufe"  "Item: Link/Nummer; Menge"  "Text; Ziel"
local PREFIX = { reittier = "mount", mount = "mount", reittiere = "mounts", mounts = "mounts", haustiere = "pets", pets = "pets",
                 ruf = "rep", rep = "rep", reputation = "rep", item = "item", gegenstand = "item" }
function Col.Parse(text)
    if type(text) ~= "string" or strtrim(text) == "" then return nil, L["Eingabe fehlt."] end
    local head, rest = text:match("^%s*([^:;]-)%s*:%s*(.-)%s*$")
    local kind = head and PREFIX[head:lower()]
    if not kind then
        local name, target = strsplit(";", text)
        name = ns.Clean(strtrim(name or ""), 60)
        target = Num(strtrim(target or "1"), 1, 10 ^ 7)
        if name == "" or not target then return nil, L["Ziel bitte so: Text; Anzahl"] end
        return { kind = "manual", name = name, target = math.floor(target), have = 0 }
    end
    if kind == "mounts" or kind == "pets" then
        local n = Num(rest, 1, 10000)
        if not n then return nil, L["Anzahl fehlt."] end
        return { kind = kind, target = math.floor(n), name = (kind == "mounts" and L["%d Reittiere"] or L["%d Haustiere"]):format(n) }
    end
    if kind == "mount" then
        local id, name = Col.FindMount(rest)
        if not id then return nil, L["Dieses Reittier kennt das Spiel nicht (oder das Reittier-Journal ist hier nicht lesbar). Als eigenes Ziel eintragen: Text; 1"] end
        return { kind = "mount", ref = id, target = 1, name = name }
    end
    if kind == "rep" then
        local fname, standing = strsplit(";", rest)
        local id, name = Col.FindFaction(fname)
        if not id then return nil, L["Diese Fraktion steht nicht in deinem Ruf-Fenster (eingeklappte Gruppen aufklappen)."] end
        local st = Col.ParseStanding(standing or "8")
        if not st then return nil, L["Stufe als Zahl 1–8 oder Name, z. B. Ehrfürchtig."] end
        local R = ns.Rep
        return { kind = "rep", ref = id, target = st, name = ("%s: %s"):format(name, R.StandingName(st)) }
    end
    -- item
    local item, n = strsplit(";", rest)
    local id = tonumber((item or ""):match("item:(%d+)") or (item or ""):match("^%s*(%d+)%s*$"))
    if not id and ns.Logistics and ns.Logistics.ParseItem then id = ns.Logistics.ParseItem(item) end
    n = Num(strtrim(n or "1"), 1, 10 ^ 6)
    if not id or not n then return nil, L["Item als Link oder Nummer, dann ; Menge."] end
    return { kind = "item", ref = id, target = math.floor(n), name = ItemName(id) }
end

function Col.Add(text, char, now)
    local g, err = Col.Parse(text)
    if not g then return nil, err end
    local db = Col.DB()
    for _, x in ipairs(db.goals) do
        if x.kind == g.kind and x.ref == g.ref and x.name == g.name and (x.char or Me()) == (char or Me()) then
            x.target = g.target
            return x, nil, true
        end
    end
    if #db.goals >= Col.MAX_GOALS then return nil, L["Höchstens 60 Sammelziele."] end
    db.seq = db.seq + 1
    g.id, g.char, g.t = db.seq, char or Me(), math.floor(now or GetServerTime())
    db.goals[#db.goals + 1] = g
    return g
end

local function ById(id)
    for i, g in ipairs(Col.DB().goals) do if g.id == id then return g, i end end
end
function Col.Remove(id)
    local _, i = ById(id)
    if not i then return false end
    table.remove(Col.DB().goals, i)
    return true
end
-- Fortschritt von Hand (nur für eigene Ziele; automatische lassen sich nicht überschreiben)
function Col.SetManual(id, have)
    local g = ById(id)
    have = Num(have, 0, 10 ^ 7)
    if not g or g.kind ~= "manual" or not have then return false end
    g.have = math.floor(have)
    return true
end

---------------------------------------------------------------------
-- Fortschritt
---------------------------------------------------------------------
-- Live lesen (nur für den eingeloggten Charakter) → Zahl oder nil
function Col.Read(g)
    if g.kind == "manual" then return g.have or 0 end
    if g.kind == "mounts" then return Col.MountCount() end
    if g.kind == "pets" then return Col.PetCount() end
    if g.kind == "mount" then
        local c = Col.MountCollected(g.ref)
        if c == nil then return nil end
        return c and 1 or 0
    end
    if g.kind == "rep" then
        local f = Faction(g.ref)
        return f and f.reaction or nil
    end
    if g.kind == "item" then return ItemCount(g.ref) end
    return nil
end

-- → { have, target, done, auto, stale (Zeit des gemerkten Stands, wenn nicht live), unreadable }
function Col.Status(g, now)
    now = now or GetServerTime()
    local s = { target = g.target, auto = g.kind ~= "manual" }
    local live = (g.char or Me()) == Me() or g.kind == "manual"
    local have = live and Col.Read(g) or nil
    if have ~= nil and g.kind ~= "manual" then g.last, g.lastT = have, math.floor(now) end
    if have == nil and g.last ~= nil then have, s.stale = g.last, g.lastT end
    s.unreadable = have == nil
    s.have = have or 0
    s.done = have ~= nil and have >= g.target
    if s.done and not g.doneAt then g.doneAt = math.floor(now); s.new = true end
    if not s.done and g.doneAt and live and not s.unreadable then g.doneAt = nil end
    return s
end

-- Alle Ziele mit Stand; filter: { open = true, char = Name }
function Col.List(filter, now)
    filter = filter or {}
    local out = {}
    for _, g in ipairs(Col.DB().goals) do
        if not filter.char or (g.char or Me()) == filter.char then
            local s = Col.Status(g, now)
            if not (filter.open and s.done) then out[#out + 1] = { goal = g, status = s } end
        end
    end
    table.sort(out, function(a, b)
        if a.status.done ~= b.status.done then return not a.status.done end
        local pa, pb = a.status.have / a.status.target, b.status.have / b.status.target
        if pa ~= pb then return pa > pb end
        return a.goal.id < b.goal.id
    end)
    return out
end

-- Beim Einloggen: erreichte Ziele melden
function Col.Check(now)
    if not Col.Wanted() then return 0 end
    local n = 0
    for _, g in ipairs(Col.DB().goals) do
        if (g.char or Me()) == Me() then
            local s = Col.Status(g, now)
            if s.new then n = n + 1; ns.Print((L["Sammelziel erreicht: %s"]):format(g.name)) end
        end
    end
    return n
end

---------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------
local KIND_LABEL = { mount = "Reittier", mounts = "Reittiere", pets = "Haustiere", rep = "Ruf", item = "Gegenstand", manual = "eigenes Ziel" }

function Col.ProgressText(g, s)
    if s.unreadable then return "|cffff9040" .. L["nicht lesbar"] .. "|r" end
    local text
    if g.kind == "rep" then
        local R = ns.Rep
        local f = (g.char or Me()) == Me() and Faction(g.ref)
        text = s.done and L["erreicht"] or (f and R.ProgressText(f)) or R.StandingName(s.have)
    elseif g.kind == "mount" then text = s.done and L["gesammelt"] or L["fehlt"]
    else text = ("%d/%d"):format(math.min(s.have, s.target), s.target) end
    if s.stale then text = text .. "  |cff888888" .. (L["(Stand vom %s)"]):format(ns.FormatDay(s.stale)) .. "|r" end
    return text
end

function Col.Lines(list)
    local lines, rows = {}, {}
    for _, e in ipairs(list) do
        local g, s = e.goal, e.status
        local mark = s.done and "|cff40ff40✓|r " or "   "
        local who = (g.char or Me()) ~= Me() and ("  |cff888888" .. Ambiguate(g.char, "none") .. "|r") or ""
        lines[#lines + 1] = ("%s%s  |cff888888[%s]|r  %s%s"):format(mark, g.name, L[KIND_LABEL[g.kind]], Col.ProgressText(g, s), who)
        local id, manual = g.id, g.kind == "manual"
        local tipMore = g.kind == "item" and ns.ItemDropText and ns.ItemDropText(g.ref) or nil
        rows[#rows + 1] = {
            tip = manual and L["Klick: Fortschritt eintragen · Rechtsklick: löschen"] or L["Rechtsklick: löschen"],
            tipMore = tipMore,
            click = manual and function()
                ns.AskLine((L["Fortschritt für %s (Ziel %d):"]):format(g.name, g.target), tostring(g.have or 0), function(text)
                    if not Col.SetManual(id, tonumber(text)) then ns.Print(L["Bitte eine Zahl eingeben."]) end
                    Col.Refresh()
                end)
            end or nil,
            right = function() Col.Remove(id); Col.Refresh() end,
        }
    end
    if #lines == 0 then
        lines[1] = L["Noch keine Sammelziele. „Ziel hinzufügen …“ – z. B. Reittiere: 50 · Ruf: Thoriumbruderschaft; Ehrfürchtig · Item: 12345; 10"]
        rows[1] = {}
    end
    return lines, rows
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { open = false }

function Col.Refresh()
    if not (win and win:IsShown()) then return end
    local list = Col.List({ open = state.open })
    local lines, rows = Col.Lines(list)
    local mounts, pets = Col.MountCount(), Col.PetCount()
    table.insert(lines, 1, "|cffffd100" .. (L["Gesammelt: %s Reittiere · %s Haustiere"]):format(mounts and tostring(mounts) or "?", pets and tostring(pets) or "?")
        .. "|r  |cff888888" .. L["(? = in diesem Spiel nicht lesbar)"] .. "|r")
    table.insert(rows, 1, {})
    win.list = rows
    win:SetLines(lines)
    win.filter:SetText(state.open and L["nur offene"] or L["alle"])
end

function Col.Open(on)
    if not Col.Wanted() then ns.Print(L["Sammelziele sind aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideCollections", title = L["Sammelziele"], rows = 18, width = 580, extra = 44,
            sub = L["Automatisch, wo das Spiel es verrät – sonst trägst du den Fortschritt selbst ein."] })
        win.add = ns.WinButton(win, L["Ziel hinzufügen …"], 140)
        win.filter = ns.WinButton(win, L["alle"], 100, win.add)
        win.add:SetScript("OnClick", function()
            ns.AskLine(L["Neues Ziel: Reittier: Name · Reittiere: 50 · Haustiere: 30 · Ruf: Fraktion; Stufe · Item: Link; Menge · oder Text; Anzahl"], "",
                function(text)
                    local g, err = Col.Add(text)
                    if not g then ns.Print(err) end
                    Col.Refresh()
                end)
        end)
        win.filter:SetScript("OnClick", function() state.open = not state.open; win.offset = 0; Col.Refresh() end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; Col.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then Col.Refresh() end
end
Col.Window = function() return win end
Col.State = state

---------------------------------------------------------------------
-- Dashboard, Tagesplaner, Einloggen
---------------------------------------------------------------------
if ns.Widgets then
    ns.Widgets.Register({ key = "collections", order = 60, label = L["Sammelziele"], wanted = Col.Wanted,
        row = function(now)
            local all = Col.List({ char = Me() }, now)
            if #all == 0 then return nil end
            local done, nxt = 0, nil
            for _, e in ipairs(all) do
                if e.status.done then done = done + 1 elseif not nxt and not e.status.unreadable then nxt = e end
            end
            return { text = (L["Sammelziele: %d/%d erreicht"]):format(done, #all),
                     sub = nxt and ("%s · %s"):format(nxt.goal.name, Col.ProgressText(nxt.goal, nxt.status)) or nil,
                     click = function() Col.Open(true) end }
        end })
end

if ns.AddPlannerSource then
    ns.AddPlannerSource("collections", function(add, ctx)
        if not Col.Wanted() then return end
        local n = 0
        for _, e in ipairs(Col.List({ char = Me(), open = true }, ctx and ctx.now)) do
            if n >= 2 then break end
            if not e.status.unreadable then
                n = n + 1
                add({ id = "collect:" .. e.goal.id, prio = 72, kind = "goal", char = e.goal.char,
                      text = (L["Sammelziel: %s"]):format(e.goal.name), sub = Col.ProgressText(e.goal, e.status),
                      click = function() Col.Open(true) end })
            end
        end
    end, "solo", L["Sammelziele"])
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    if type(GuildPrideDB) == "table" then C_Timer.After(12, function() ns.Try(Col.Check) end) end
end)

ns.Command({ "sammlung", "sammlungen", "collections" }, function() Col.Open() end)
