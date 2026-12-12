-- GuildPride: Twink-Logistik für Material und Gold (/gp logistik; Schalter logistics, ab Medium)
-- Führt zusammen, was GuildPride schon je Charakter weiß:
--   Bestand:  craftChars[Name].items (Taschen + Bank, Crafting/GuildPrideCraftCore.lua; eingeloggt: live)
--   Bedarf:   Item-Tracker je Charakter (craftTrack[Name], Crafting/GuildPrideCraftTracker.lua) und eigener Bedarf hier
-- und rechnet daraus: fehlende Menge, Überschuss anderer Charaktere und Transferempfehlungen
-- („32× Magiestoff von B an A, danach fehlen noch 8“). Übernommene Empfehlungen werden offene Lieferungen; erledigt
-- sind sie NUR, wenn du es bestätigst (GuildPride verschickt nie selbst Post). Kommt die Ware beim Empfänger an,
-- zeigt GuildPride „vermutlich angekommen“ – bestätigen musst du trotzdem. Goldbewegungen trägst du selbst ein.
-- Am Briefkasten erinnert der Chat an offene Lieferungen des eingeloggten Charakters.
-- Gespeichert: GuildPrideDB.logisticsData = { v = 1, needs = { [Name] = { [itemID] = Menge } },
--   transfers = { { id, from, to, item, n, t, base, state = "open" | "done" | "cancelled", doneAt } },
--   gold = { { from, to, c (Kupfer), t, note } }, prio = { [Beruf] = Rang } }
local ADDON, ns = ...
local L = ns.L
local Craft = ns.Craft

local Lg = {}
ns.Logistics = Lg
Lg.VERSION = 1
Lg.MAX_TRANSFERS, Lg.MAX_GOLD, Lg.MAX_NEEDS = 200, 200, 100

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function Lg.Wanted() return Opt("logistics") and (not ns.TierAllows or ns.TierAllows("solo")) end
local Num = ns.Bounded

---------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------
local STATES = { open = true, done = true, cancelled = true }
function Lg.Migrate(t)
    t.needs = type(t.needs) == "table" and t.needs or {}
    for name, list in pairs(t.needs) do
        if type(name) ~= "string" or type(list) ~= "table" then t.needs[name] = nil
        else
            for id, n in pairs(list) do
                if not Num(id, 1, 2 ^ 31) or not Num(n, 1, 100000) then list[id] = nil end
            end
        end
    end
    t.transfers = type(t.transfers) == "table" and t.transfers or {}
    local seen = {}
    for i = #t.transfers, 1, -1 do
        local x = t.transfers[i]
        if type(x) ~= "table" or type(x.from) ~= "string" or type(x.to) ~= "string" or not Num(x.item, 1) or not Num(x.n, 1)
            or not STATES[x.state] or (x.id and seen[x.id]) then
            table.remove(t.transfers, i)
        else
            x.id = x.id or ("m" .. i .. "-" .. tostring(x.t or 0))
            seen[x.id] = true
        end
    end
    ns.Trim(t.transfers, Lg.MAX_TRANSFERS)
    t.gold = type(t.gold) == "table" and t.gold or {}
    for i = #t.gold, 1, -1 do
        local g = t.gold[i]
        if type(g) ~= "table" or type(g.from) ~= "string" or type(g.to) ~= "string" or not Num(g.c, 1) then table.remove(t.gold, i) end
    end
    ns.Trim(t.gold, Lg.MAX_GOLD)
    t.prio = type(t.prio) == "table" and t.prio or {}
end
function Lg.DB() return ns.Store("logisticsData", Lg.VERSION, Lg.Migrate) end

local function Me() return Craft and Craft.Me and Craft.Me() or ns.Me() end

-- Bestand eines Charakters: eingeloggt live, sonst der gemerkte Stand
function Lg.Have(char, id)
    if char == Me() and Craft and Craft.Count then
        local bags, bank = Craft.Count(id)
        return (bags or 0) + (bank or 0)
    end
    local e = Craft and Craft.Chars()[char]
    return type(e) == "table" and type(e.items) == "table" and tonumber(e.items[id]) or 0
end

-- Bedarf eines Charakters: Tracker (Rezepte × Zutaten, Einzelziele) + eigener Bedarf hier
-- → { [itemID] = { n, line } } (line = Beruf, soweit bekannt)
function Lg.Needs(char)
    local out = {}
    local function Add(id, n, line)
        id, n = tonumber(id), tonumber(n)
        if not id or not n or n <= 0 then return end
        local x = out[id] or { n = 0 }
        x.n = x.n + n
        x.line = x.line or line
        out[id] = x
    end
    local track = type(GuildPrideDB) == "table" and type(GuildPrideDB.craftTrack) == "table" and GuildPrideDB.craftTrack[char]
    local known = Craft and type(Craft.Chars()[char]) == "table" and Craft.Chars()[char].known or {}
    if type(track) == "table" then
        for recipe, crafts in pairs(type(track.recipes) == "table" and track.recipes or {}) do
            local line
            for l, set in pairs(type(known) == "table" and known or {}) do if type(set) == "table" and set[recipe] then line = l end end
            for _, r in ipairs(Craft.Reagents and Craft.Reagents(recipe) or {}) do Add(r[1], r[2] * (tonumber(crafts) or 0), line) end
        end
        for id, goal in pairs(type(track.items) == "table" and track.items or {}) do Add(id, goal) end
    end
    for id, n in pairs(Lg.DB().needs[char] or {}) do Add(id, n) end
    return out
end

-- Eigener Bedarf von Hand: "Item; Menge" (Item als Link, Nummer oder Name eines bekannten Items)
function Lg.SetNeed(char, id, n)
    id, n = Num(id, 1, 2 ^ 31), Num(n, 0, 100000)
    if not id or not n then return false end
    local needs = Lg.DB().needs
    needs[char] = needs[char] or {}
    if n == 0 then needs[char][id] = nil
    else
        local count = 0
        for _ in pairs(needs[char]) do count = count + 1 end
        if not needs[char][id] and count >= Lg.MAX_NEEDS then return false end
        needs[char][id] = math.floor(n)
    end
    if not next(needs[char]) then needs[char] = nil end
    return true
end

function Lg.ParseItem(text)
    if type(text) ~= "string" then return nil end
    local id = tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
    if id then return id end
    local want = strtrim(text):lower()
    if want == "" then return nil end
    -- Name: unter den Beständen aller Charaktere suchen
    for _, e in pairs(Craft and Craft.Chars() or {}) do
        for item in pairs(type(e) == "table" and type(e.items) == "table" and e.items or {}) do
            if Craft.ItemName(item):lower() == want then return item end
        end
    end
    return nil
end

---------------------------------------------------------------------
-- Rechnen
---------------------------------------------------------------------
-- Alle Charaktere mit Bestand oder Bedarf
function Lg.Chars()
    local out, seen = {}, {}
    local function Add(n) if type(n) == "string" and not seen[n] then seen[n] = true; out[#out + 1] = n end end
    for n in pairs(Craft and Craft.Chars() or {}) do Add(n) end
    for n in pairs(Lg.DB().needs) do Add(n) end
    if type(GuildPrideDB) == "table" and type(GuildPrideDB.craftTrack) == "table" then
        for n in pairs(GuildPrideDB.craftTrack) do Add(n) end
    end
    table.sort(out)
    return out
end

-- Offene Lieferungen: unterwegs zu [Name][Item], reserviert bei [Name][Item]
function Lg.Pending()
    local incoming, outgoing = {}, {}
    for _, x in ipairs(Lg.DB().transfers) do
        if x.state == "open" then
            incoming[x.to] = incoming[x.to] or {}
            incoming[x.to][x.item] = (incoming[x.to][x.item] or 0) + x.n
            outgoing[x.from] = outgoing[x.from] or {}
            outgoing[x.from][x.item] = (outgoing[x.from][x.item] or 0) + x.n
        end
    end
    return incoming, outgoing
end

-- Rang eines Berufs für die Reihenfolge (eigene Wahl, sonst Beruf vor „ohne Beruf“)
function Lg.Prio(line)
    if not line then return 1000 end
    return tonumber(Lg.DB().prio[line]) or 500
end

-- → Liste { to, item, need, have, missing, incoming, line, from = { { name, n } }, buy = Rest } nach Beruf und Menge
function Lg.Plan()
    local chars = Lg.Chars()
    local incoming, outgoing = Lg.Pending()
    local needs = {}
    for _, c in ipairs(chars) do needs[c] = Lg.Needs(c) end
    -- Überschuss je Charakter und Item (abzüglich eigenem Bedarf und schon zugesagter Lieferungen)
    local free = {}
    local function Free(c, id)
        free[c] = free[c] or {}
        if free[c][id] == nil then
            local own = needs[c][id] and needs[c][id].n or 0
            free[c][id] = math.max(0, Lg.Have(c, id) - own - ((outgoing[c] or {})[id] or 0))
        end
        return free[c][id]
    end
    local rows = {}
    for _, c in ipairs(chars) do
        for id, x in pairs(needs[c]) do
            local have = Lg.Have(c, id)
            local inc = (incoming[c] or {})[id] or 0
            local missing = x.n - have - inc
            if missing > 0 then rows[#rows + 1] = { to = c, item = id, need = x.n, have = have, incoming = inc, missing = missing, line = x.line } end
        end
    end
    table.sort(rows, function(a, b)
        local pa, pb = Lg.Prio(a.line), Lg.Prio(b.line)
        if pa ~= pb then return pa < pb end
        if a.missing ~= b.missing then return a.missing > b.missing end
        if a.to ~= b.to then return a.to < b.to end
        return a.item < b.item
    end)
    for _, r in ipairs(rows) do
        r.from, r.buy = {}, r.missing
        local donors = {}
        for _, c in ipairs(chars) do
            if c ~= r.to and Free(c, r.item) > 0 then donors[#donors + 1] = c end
        end
        table.sort(donors, function(a, b) return Free(a, r.item) > Free(b, r.item) end)
        for _, c in ipairs(donors) do
            if r.buy <= 0 then break end
            local give = math.min(Free(c, r.item), r.buy)
            free[c][r.item] = free[c][r.item] - give
            r.buy = r.buy - give
            r.from[#r.from + 1] = { name = c, n = give }
        end
    end
    return rows
end

-- Überschuss: was ein Charakter hat und niemand braucht → { { char, item, n } } (größte zuerst)
function Lg.Surplus(min)
    min = min or 1
    local chars, need = Lg.Chars(), {}
    for _, c in ipairs(chars) do
        for id, x in pairs(Lg.Needs(c)) do need[id] = (need[id] or 0) + x.n end
    end
    local out = {}
    for _, c in ipairs(chars) do
        local e = Craft and Craft.Chars()[c]
        for id, n in pairs(type(e) == "table" and type(e.items) == "table" and e.items or {}) do
            n = tonumber(n) or 0
            if need[id] and n >= min then out[#out + 1] = { char = c, item = id, n = n } end
        end
    end
    table.sort(out, function(a, b) return a.n > b.n end)
    return out
end

---------------------------------------------------------------------
-- Lieferungen
---------------------------------------------------------------------
local seq = 0
function Lg.AddTransfer(from, to, item, n, now)
    item, n = Num(item, 1, 2 ^ 31), Num(n, 1, 100000)
    if type(from) ~= "string" or type(to) ~= "string" or from == to or not item or not n then return nil end
    now = math.floor(now or GetServerTime())
    local db = Lg.DB()
    -- Dieselbe offene Lieferung nicht doppelt
    for _, x in ipairs(db.transfers) do
        if x.state == "open" and x.from == from and x.to == to and x.item == item then
            x.n = math.floor(n)
            return x
        end
    end
    seq = seq + 1
    local x = { id = now .. "-" .. seq, from = from, to = to, item = item, n = math.floor(n), t = now, base = Lg.Have(to, item), state = "open" }
    db.transfers[#db.transfers + 1] = x
    ns.Trim(db.transfers, Lg.MAX_TRANSFERS)
    return x
end

-- Empfehlung übernehmen: alle Spender einer Zeile werden offene Lieferungen
function Lg.Accept(row, now)
    local n = 0
    for _, f in ipairs(row.from or {}) do
        if Lg.AddTransfer(f.name, row.to, row.item, f.n, now) then n = n + 1 end
    end
    return n
end

local function ById(id)
    for _, x in ipairs(Lg.DB().transfers) do if x.id == id then return x end end
end
function Lg.Confirm(id, now)
    local x = ById(id)
    if not x or x.state ~= "open" then return false end
    x.state, x.doneAt = "done", math.floor(now or GetServerTime())
    return true
end
function Lg.Cancel(id)
    local x = ById(id)
    if not x or x.state ~= "open" then return false end
    x.state = "cancelled"
    return true
end

-- Vermutlich angekommen: Empfänger hat jetzt mindestens base + n (nur Hinweis, nie automatisch erledigt)
function Lg.Arrived(x)
    return x.state == "open" and Lg.Have(x.to, x.item) >= (x.base or 0) + x.n
end

function Lg.OpenTransfers(char)
    local out = {}
    for _, x in ipairs(Lg.DB().transfers) do
        if x.state == "open" and (not char or x.from == char or x.to == char) then out[#out + 1] = x end
    end
    return out
end

---------------------------------------------------------------------
-- Gold (nur von Hand)
---------------------------------------------------------------------
-- "Von; An; Gold; Notiz" (Gold als 12g 50s, 12.5 oder 1250s)
function Lg.ParseMoney(s)
    if type(s) ~= "string" then return nil end
    s = strtrim(s):lower()
    local g, sv, c = tonumber(s:match("(%d+)%s*g")), tonumber(s:match("(%d+)%s*s")), tonumber(s:match("(%d+)%s*c"))
    if g or sv or c then return (g or 0) * 10000 + (sv or 0) * 100 + (c or 0) end
    local n = tonumber((s:gsub(",", ".")))
    return n and n > 0 and math.floor(n * 10000 + 0.5) or nil
end

function Lg.AddGold(text, now)
    if type(text) ~= "string" then return false, L["Eingabe fehlt."] end
    local from, to, amount, note = strsplit(";", text)
    from, to = strtrim(from or ""), strtrim(to or "")
    local c = Lg.ParseMoney(amount)
    if from == "" or to == "" or from == to then return false, L["Von und An müssen zwei Charaktere sein."] end
    if not c or c <= 0 or c > 10 ^ 11 then return false, L["Betrag fehlt (z. B. 12g 50s)."] end
    local db = Lg.DB()
    db.gold[#db.gold + 1] = { from = ns.Clean(from, 48), to = ns.Clean(to, 48), c = c, t = math.floor(now or GetServerTime()),
                              note = note and strtrim(note) ~= "" and ns.Clean(strtrim(note), 60) or nil }
    ns.Trim(db.gold, Lg.MAX_GOLD)
    return true
end

-- Summe je Charakter (rein: + erhalten, − abgegeben) und Goldstand aus der Twink-Übersicht
function Lg.GoldBalance()
    local out = {}
    for _, g in ipairs(Lg.DB().gold) do
        out[g.from] = (out[g.from] or 0) - g.c
        out[g.to] = (out[g.to] or 0) + g.c
    end
    return out
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { view = "plan" }
local function Name(n) return Ambiguate(n, "none") end
local function Item(id) return Craft and Craft.ItemName and Craft.ItemName(id) or ("#" .. id) end
local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or ("%dg"):format(math.floor(c / 10000)) end

function Lg.PlanLines()
    local lines, rows = {}, {}
    local G = ns.CraftGuides
    for _, r in ipairs(Lg.Plan()) do
        local prof = r.line and G and G.Name and G.Name(r.line) or nil
        lines[#lines + 1] = ("|cfff0c88c%s|r  %s: %s %d · %s %d%s · %s |cffff9040%d|r%s"):format(Name(r.to), Item(r.item), L["Bedarf"], r.need,
            L["vorhanden"], r.have, r.incoming > 0 and (" · " .. (L["unterwegs %d"]):format(r.incoming)) or "", L["fehlt"], r.missing,
            prof and ("  |cff888888" .. prof .. "|r") or "")
        rows[#rows + 1] = { tip = Item(r.item) }
        for _, f in ipairs(r.from) do
            lines[#lines + 1] = ("   |cff40ff40→|r " .. L["Empfehlung: %d× von %s an %s übertragen"]):format(f.n, Name(f.name), Name(r.to))
            local row = r
            rows[#rows + 1] = { tip = L["Klick: als offene Lieferung übernehmen"], click = function() Lg.Accept(row); Lg.Refresh() end }
        end
        if r.buy > 0 then
            local price = ns.AH and ns.AH.PriceFor and ns.AH.PriceFor(tostring(r.item))
            lines[#lines + 1] = ("   |cff888888" .. L["danach fehlen noch %d (farmen oder kaufen%s)"] .. "|r"):format(r.buy,
                price and (", ~" .. Money(price * r.buy)) or "")
            rows[#rows + 1] = {}
        end
    end
    if #lines == 0 then lines[1] = L["Kein offener Materialbedarf. Bedarf kommt aus dem Item-Tracker jedes Charakters oder von Hand („Bedarf …“)."]; rows[1] = {} end
    return lines, rows
end

function Lg.TransferLines()
    local lines, rows = {}, {}
    for i = #Lg.DB().transfers, 1, -1 do
        local x = Lg.DB().transfers[i]
        if #lines >= 60 then break end
        local st = x.state == "open" and (Lg.Arrived(x) and ("|cff40ff40" .. L["vermutlich angekommen"] .. "|r") or ("|cffffd100" .. L["offen"] .. "|r"))
            or x.state == "done" and ("|cff888888" .. L["erledigt"] .. "|r") or ("|cff666666" .. L["abgebrochen"] .. "|r")
        lines[#lines + 1] = ("%s  %d× %s  %s → %s  %s"):format(ns.FormatDay(x.t), x.n, Item(x.item), Name(x.from), Name(x.to), st)
        local id = x.id
        rows[#rows + 1] = x.state == "open" and { tip = L["Klick: als erledigt bestätigen · Rechtsklick: abbrechen"],
            click = function() Lg.Confirm(id); Lg.Refresh() end, right = function() Lg.Cancel(id); Lg.Refresh() end } or {}
    end
    if #lines == 0 then lines[1] = L["Noch keine Lieferungen."]; rows[1] = {} end
    return lines, rows
end

function Lg.GoldLines()
    local lines, rows = {}, {}
    local tw = type(GuildPrideDB) == "table" and type(GuildPrideDB.twinkInfo) == "table" and GuildPrideDB.twinkInfo or {}
    local total = 0
    for _, e in pairs(tw) do if type(e) == "table" and tonumber(e.money) then total = total + e.money end end
    lines[1] = "|cffffd100" .. (L["Gold aller Charaktere (Stand vom letzten Einloggen): %s"]):format(Money(total)) .. "|r"
    rows[1] = {}
    for name, c in pairs(Lg.GoldBalance()) do
        lines[#lines + 1] = ("   %s  %s%s|r"):format(Name(name), c >= 0 and "|cff40ff40+" or "|cffff6060−", Money(math.abs(c)))
        rows[#rows + 1] = {}
    end
    for i = #Lg.DB().gold, math.max(1, #Lg.DB().gold - 40), -1 do
        local g = Lg.DB().gold[i]
        lines[#lines + 1] = ("%s  %s → %s  %s%s"):format(ns.FormatDay(g.t), Name(g.from), Name(g.to), Money(g.c), g.note and ("  |cff888888" .. g.note .. "|r") or "")
        rows[#rows + 1] = {}
    end
    return lines, rows
end

local VIEW_LABEL = { plan = "Bedarf und Empfehlungen", transfers = "Lieferungen", gold = "Gold" }
function Lg.Refresh()
    if not (win and win:IsShown()) then return end
    local lines, rows
    if state.view == "transfers" then lines, rows = Lg.TransferLines()
    elseif state.view == "gold" then lines, rows = Lg.GoldLines()
    else lines, rows = Lg.PlanLines() end
    win.list = rows
    win:SetLines(lines)
    win.view:SetText(L[VIEW_LABEL[state.view]])
    win.need:SetShown(state.view == "plan")
    win.gold:SetShown(state.view == "gold")
end

function Lg.Open(on)
    if not Lg.Wanted() then ns.Print(L["Twink-Logistik ist aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideLogistics", title = L["Twink-Logistik"], rows = 18, width = 640, extra = 44,
            sub = L["Bedarf aus dem Item-Tracker jedes Charakters, Bestände vom letzten Einloggen. GuildPride verschickt nichts selbst."] })
        win.view = ns.WinButton(win, L["Bedarf und Empfehlungen"], 170)
        win.need = ns.WinButton(win, L["Bedarf …"], 90, win.view)
        win.gold = ns.WinButton(win, L["Gold eintragen …"], 130, win.view)
        win.view:SetScript("OnClick", function()
            state.view = (state.view == "plan" and "transfers") or (state.view == "transfers" and "gold") or "plan"
            win.offset = 0; Lg.Refresh()
        end)
        win.need:SetScript("OnClick", function()
            ns.AskLine(L["Bedarf eintragen: Charakter; Item (Link, Nummer oder Name); Menge (0 löscht)"], Me() .. "; ", function(text)
                local char, item, n = strsplit(";", text)
                local id = Lg.ParseItem(item or "")
                if not (char and strtrim(char) ~= "" and id and Lg.SetNeed(strtrim(char), id, tonumber(strtrim(n or "")))) then
                    ns.Print(L["Bitte so eingeben: Charakter; Item; Menge"])
                end
                Lg.Refresh()
            end)
        end)
        win.gold:SetScript("OnClick", function()
            ns.AskLine(L["Goldbewegung: Von; An; Betrag (z. B. 12g 50s); Notiz"], "", function(text)
                local ok, err = Lg.AddGold(text)
                if not ok then ns.Print(err) end
                Lg.Refresh()
            end)
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; Lg.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then Lg.Refresh() end
end
Lg.Window = function() return win end
Lg.State = state

---------------------------------------------------------------------
-- Briefkasten, Dashboard, Tagesplaner
---------------------------------------------------------------------
function Lg.MailReminder()
    if not Lg.Wanted() then return 0 end
    local mine = {}
    for _, x in ipairs(Lg.OpenTransfers()) do if x.from == Me() then mine[#mine + 1] = x end end
    for i, x in ipairs(mine) do
        if i > 3 then break end
        ns.Print((L["Offene Lieferung: %d× %s an %s"]):format(x.n, Item(x.item), Name(x.to)))
    end
    return #mine
end

if ns.Widgets then
    ns.Widgets.Register({ key = "logistics", order = 40, label = L["Offene Materialtransfers"], wanted = Lg.Wanted,
        row = function()
            local open, arrived = Lg.OpenTransfers(), 0
            for _, x in ipairs(open) do if Lg.Arrived(x) then arrived = arrived + 1 end end
            if #open == 0 then return nil end
            return { text = (L["Materialtransfers: %d offen"]):format(#open),
                     sub = arrived > 0 and (L["%d vermutlich angekommen – bitte bestätigen"]):format(arrived) or nil,
                     click = function() state.view = "transfers"; Lg.Open(true) end }
        end })
end

if ns.AddPlannerSource then
    ns.AddPlannerSource("logistics", function(add)
        if not Lg.Wanted() then return end
        for i, x in ipairs(Lg.OpenTransfers()) do
            if i > 4 then break end
            add({ id = "transfer:" .. x.id, prio = x.from == Me() and 24 or 46, kind = "today", char = x.from,
                  text = (L["Materialien übertragen: %d× %s an %s"]):format(x.n, Item(x.item), Name(x.to)),
                  sub = (L["von %s · am Briefkasten verschicken, dann bestätigen"]):format(Name(x.from)),
                  click = function() state.view = "transfers"; Lg.Open(true) end })
        end
    end, "solo", L["Twink-Logistik"])
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "MAIL_SHOW")
ev:SetScript("OnEvent", function()
    if type(GuildPrideDB) == "table" then C_Timer.After(1, function() ns.Try(Lg.MailReminder) end) end
end)

ns.Command({ "logistik", "logistics", "lieferungen" }, function() Lg.Open() end)
