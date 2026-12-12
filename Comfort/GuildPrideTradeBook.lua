-- GuildPride: Handelsbuch (/gp handelsbuch; Schalter tradeBook, ab Medium)
-- Merkt, was du handelst, mit Herkunft je Eintrag:
--   Post:  Auktionsrechnungen im Briefkasten (GetInboxInvoiceInfo, in Forever vorhanden) – „seller“ = Verkauf
--          (Erlös nach Gebühr), „buyer“ = Kauf (Gebot). „seller_temp_invoice“ (Zahlung noch unterwegs) zählt erst,
--          wenn das Geld da ist. Gelesen wird nur, solange der Briefkasten offen ist; GuildPride nimmt nichts heraus.
--   Hand:  eigene Buchungen („+12g Notiz“ / „-3g 50s Reparatur“), z. B. Handel per Handelsfenster.
-- Derselbe Brief wird nur einmal gebucht: Merkmal (Art, Gegenstand, Menge, Gegenüber, Betrag) plus Ablaufzeit
-- des Briefs (±3 Std.). Nichts wird gesendet.
-- Gespeichert: GuildPrideDB.tradeBook = { v = 1, e = { { t, c, k = "sale"|"buy"|"in"|"out", m (Kupfer, ≥ 0), item, n, who,
--              note, src = "mail"|"hand" } }, seen = { [Merkmal] = { Ablauf, … } } }
local ADDON, ns = ...
local L = ns.L

local T = {}
ns.TradeBook = T
T.VERSION, T.MAX = 1, 2000
local DAY = 86400
local KEEP = 400 * DAY     -- Einträge älter als gut ein Jahr fallen weg
local TOL = 3 * 3600       -- Ablaufzeit eines Briefs schwankt mit der Anzeige der Resttage
local KINDS = { sale = 1, buy = -1, ["in"] = 1, out = -1 }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function T.Wanted() return Opt("tradeBook") and (not ns.TierAllows or ns.TierAllows("solo")) end
local Num = ns.Bounded

---------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------
function T.Migrate(t)
    t.e = type(t.e) == "table" and t.e or {}
    t.seen = type(t.seen) == "table" and t.seen or {}
    for i = #t.e, 1, -1 do
        local e = t.e[i]
        if type(e) ~= "table" or not KINDS[e.k] or not Num(e.m, 0) or not Num(e.t, 1) or type(e.c) ~= "string" then
            table.remove(t.e, i)
        end
    end
    for fp, list in pairs(t.seen) do
        if type(fp) ~= "string" or type(list) ~= "table" then t.seen[fp] = nil end
    end
    table.sort(t.e, function(a, b) return a.t < b.t end)
    ns.Trim(t.e, T.MAX)
end
function T.DB() return ns.Store("tradeBook", T.VERSION, T.Migrate) end

-- Alte Einträge und gemerkte Briefe, die längst abgelaufen sind, entfernen
function T.Prune(now)
    now = now or GetServerTime()
    local db = T.DB()
    local cut = 0
    while db.e[cut + 1] and db.e[cut + 1].t < now - KEEP do cut = cut + 1 end
    for _ = 1, cut do table.remove(db.e, 1) end
    for fp, list in pairs(db.seen) do
        for i = #list, 1, -1 do if (tonumber(list[i]) or 0) < now - DAY then table.remove(list, i) end end
        if #list == 0 then db.seen[fp] = nil end
    end
    return cut
end

local function Insert(e)
    local db = T.DB()
    -- nach Zeit sortiert halten (Post kann älter sein als die letzte Hand-Buchung)
    local i = #db.e
    while i > 0 and db.e[i].t > e.t do i = i - 1 end
    table.insert(db.e, i + 1, e)
    ns.Trim(db.e, T.MAX)
end

-- Betrag aus Text: "12g 50s", "12,5", "-3g" → Kupfer (mit Vorzeichen) oder nil
function T.ParseMoney(s)
    if type(s) ~= "string" then return nil end
    s = strtrim(s)
    local sign = 1
    if s:sub(1, 1) == "-" or s:sub(1, 3) == "−" then
        sign = -1
        s = s:gsub("^%-", ""):gsub("^−", "")
    elseif s:sub(1, 1) == "+" then
        s = s:sub(2)
    end
    s = strtrim(s):lower()
    local g, sv, c = tonumber(s:match("(%d+)%s*g")), tonumber(s:match("(%d+)%s*s")), tonumber(s:match("(%d+)%s*c"))
    local v
    if g or sv or c then v = (g or 0) * 10000 + (sv or 0) * 100 + (c or 0)
    else
        local n = tonumber((s:gsub(",", ".")))
        v = n and math.floor(n * 10000 + 0.5) or nil
    end
    if not v or v <= 0 or v > 10 ^ 11 then return nil end
    return sign * v
end

-- Buchung von Hand: "+12g Notiz", "-3g 50s Reparatur" (Betrag vorne, der Rest ist die Notiz)
function T.AddManual(text, now, char)
    if type(text) ~= "string" or strtrim(text) == "" then return false, L["Eingabe fehlt."] end
    -- Vorne stehen die Wörter des Betrags (Ziffern, g/s/c, Vorzeichen), der Rest ist die Notiz
    local words, amount, note = {}, {}, {}
    for w in strtrim(text):gmatch("%S+") do words[#words + 1] = w end
    for i, w in ipairs(words) do
        if #note == 0 and w:find("%d") and not w:gsub("−", "-"):find("[^%d%.,gscGSC%+%-]") then
            amount[#amount + 1] = w
        else
            note[#note + 1] = w
            if i == 1 then break end
        end
    end
    local m = T.ParseMoney(table.concat(amount, " "))
    if not m then return false, L["Betrag fehlt (z. B. +12g 50s Verkauf an Gildenmitglied)."] end
    note = table.concat(note, " ")
    local e = { t = math.floor(now or GetServerTime()), c = char or ns.Me(), k = m > 0 and "in" or "out", m = math.abs(m), src = "hand",
                note = note and note ~= "" and ns.Clean(note, 60) or nil }
    Insert(e)
    return true, e
end

-- Eintrag löschen (Index in T.DB().e)
function T.Remove(i)
    local db = T.DB()
    if not db.e[i] then return false end
    table.remove(db.e, i)
    return true
end

---------------------------------------------------------------------
-- Briefkasten lesen
---------------------------------------------------------------------
-- Ein Brief: { k, m, item, n, who, exp } oder nil
function T.ReadMail(i, now)
    if not (GetInboxHeaderInfo and GetInboxInvoiceInfo) then return nil end
    local okH, _, _, _, _, money, _, days = pcall(GetInboxHeaderInfo, i)
    if not okH then return nil end
    local ok, kind, item, who, bid, _, deposit, consignment, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
    if not ok or (kind ~= "seller" and kind ~= "buyer") then return nil end
    if ns.IsSecret and (ns.IsSecret(item) or ns.IsSecret(who) or ns.IsSecret(money)) then return nil end
    days = Num(days, 0, 31)
    if not days then return nil end
    local m
    if kind == "seller" then
        m = Num(money, 1)
        if not m then   -- Geld noch nicht im Brief: aus der Rechnung rechnen (Gebot + Pfand − Gebühr)
            local b = Num(bid, 1)
            m = b and math.max(0, b + (Num(deposit, 0) or 0) - (Num(consignment, 0) or 0)) or nil
        end
    else
        m = Num(bid, 1)
    end
    if not m or m <= 0 then return nil end
    return { k = kind == "seller" and "sale" or "buy", m = math.floor(m), item = type(item) == "string" and ns.Clean(item, 60) or nil,
             n = Num(count, 1, 10000) or 1, who = type(who) == "string" and ns.Clean(who, 48) or nil,
             exp = math.floor((now or GetServerTime()) + days * DAY) }
end

local function Mark(x) return table.concat({ x.k, x.item or "?", x.n, x.who or "?", x.m }, "|") end

-- Alle Briefe ansehen und Neues buchen; gibt die Zahl neuer Einträge zurück
function T.ScanMail(now, char)
    if not (GetInboxNumItems and GetInboxHeaderInfo and GetInboxInvoiceInfo) then return 0 end
    now = now or GetServerTime()
    char = char or ns.Me()
    local db = T.DB()
    local used, added = {}, 0
    local n = Num((GetInboxNumItems()), 0, 1000) or 0
    for i = 1, n do
        local x = T.ReadMail(i, now)
        if x then
            local fp = char .. "|" .. Mark(x)
            local list = db.seen[fp]
            local hit
            for j, exp in ipairs(list or {}) do
                if not (used[fp] and used[fp][j]) and math.abs((tonumber(exp) or 0) - x.exp) <= TOL then hit = j; break end
            end
            if hit then
                used[fp] = used[fp] or {}
                used[fp][hit] = true
            else
                list = list or {}
                db.seen[fp] = list
                list[#list + 1] = x.exp
                used[fp] = used[fp] or {}
                used[fp][#list] = true
                -- Verkaufszeit unbekannt: Briefe von Auktionen bleiben 30 Tage, also Ablauf − 30 Tage, höchstens jetzt
                Insert({ t = math.min(now, x.exp - 30 * DAY), c = char, k = x.k, m = x.m, item = x.item, n = x.n, who = x.who, src = "mail" })
                added = added + 1
            end
        end
    end
    return added
end

---------------------------------------------------------------------
-- Auswertung
---------------------------------------------------------------------
-- Summen ab einem Zeitpunkt: { inc, out, sales, buys, n }; char = nil → alle Charaktere
function T.Sum(since, char, now)
    local s = { inc = 0, out = 0, sales = 0, buys = 0, n = 0 }
    now = now or GetServerTime()
    for _, e in ipairs(T.DB().e) do
        if e.t >= since and e.t <= now + DAY and (not char or e.c == char) then
            s.n = s.n + 1
            if KINDS[e.k] > 0 then s.inc = s.inc + e.m else s.out = s.out + e.m end
            if e.k == "sale" then s.sales = s.sales + 1 elseif e.k == "buy" then s.buys = s.buys + 1 end
        end
    end
    s.net = s.inc - s.out
    return s
end

-- Was am meisten einbringt: { { item, m, n } } absteigend (nur Verkäufe aus der Post)
function T.TopItems(since, max)
    local by = {}
    for _, e in ipairs(T.DB().e) do
        if e.k == "sale" and e.item and e.t >= since then
            local x = by[e.item] or { item = e.item, m = 0, n = 0 }
            x.m, x.n = x.m + e.m, x.n + (e.n or 1)
            by[e.item] = x
        end
    end
    local out = {}
    for _, x in pairs(by) do out[#out + 1] = x end
    table.sort(out, function(a, b) if a.m ~= b.m then return a.m > b.m end return a.item < b.item end)
    while #out > (max or 5) do table.remove(out) end
    return out
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { mine = false }
local function Money(c) return ns.AH and ns.AH.Money and ns.AH.Money(c) or ("%dg"):format(math.floor((c or 0) / 10000)) end
local function Signed(c)
    if c >= 0 then return "|cff40ff40+" .. Money(c) .. "|r" end
    return "|cffff6060−" .. Money(-c) .. "|r"
end
local function Short(n) return Ambiguate and Ambiguate(tostring(n), "none") or tostring(n) end
local KIND_TEXT = { sale = "Verkauft", buy = "Gekauft", ["in"] = "Einnahme", out = "Ausgabe" }

function T.Lines(now)
    now = now or GetServerTime()
    local lines, rows = {}, {}
    local char = state.mine and ns.Me() or nil
    local function Head(label, since)
        local s = T.Sum(since, char, now)
        lines[#lines + 1] = ("|cffffd100%s|r  %s  ·  %s %s  ·  %s %s"):format(label, Signed(s.net),
            L["Einnahmen"], Money(s.inc), L["Ausgaben"], Money(s.out))
        rows[#rows + 1] = {}
    end
    Head(L["Letzte 7 Tage:"], now - 7 * DAY)
    Head(L["Letzte 30 Tage:"], now - 30 * DAY)
    local top = T.TopItems(now - 30 * DAY, 3)
    if #top > 0 then
        local parts = {}
        for _, x in ipairs(top) do parts[#parts + 1] = ("%s (%s)"):format(x.item, Money(x.m)) end
        lines[#lines + 1] = "|cff999999" .. L["Bestseller (30 Tage):"] .. "|r " .. table.concat(parts, ", ")
        rows[#rows + 1] = {}
    end
    local db = T.DB()
    for i = #db.e, 1, -1 do
        local e = db.e[i]
        if not char or e.c == char then
            local what = L[KIND_TEXT[e.k]]
            if e.item then what = what .. " " .. ((e.n or 1) > 1 and (e.n .. "× ") or "") .. e.item end
            if e.who then what = what .. " · " .. Short(e.who) end
            if e.note then what = what .. " · |cff888888" .. e.note .. "|r" end
            lines[#lines + 1] = ("|cff999999%s|r  %s  %s  %s %s"):format(ns.FormatDay(e.t), Short(e.c),
                Signed(KINDS[e.k] * e.m), what, e.src == "hand" and ("|cff666666(" .. L["von Hand"] .. ")|r") or "")
            local idx = i
            rows[#rows + 1] = { tip = L["Herkunft: "] .. (e.src == "hand" and L["eigene Buchung"] or L["Auktionsrechnung im Briefkasten"]),
                tipMore = { L["Shift + Rechtsklick: Eintrag löschen"] },
                right = function()
                    if IsShiftKeyDown and IsShiftKeyDown() and T.Remove(idx) then T.Refresh() end
                end }
        end
    end
    return lines, rows
end

function T.Refresh()
    if not (win and win:IsShown()) then return end
    local lines, rows = T.Lines()
    win.list = rows
    win:SetLines(lines)
    win.mine:SetText(state.mine and L["Nur dieser Charakter"] or L["Alle Charaktere"])
end

function T.Open(on)
    if not T.Wanted() then ns.Print(L["Das Handelsbuch ist aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideTradeBook", title = L["Handelsbuch"], rows = 18, width = 620, extra = 44,
            sub = L["Auktionsverkäufe und -käufe aus dem Briefkasten und eigene Buchungen. Bleibt auf diesem PC."],
            empty = L["Noch nichts gebucht. Öffne den Briefkasten oder trage etwas ein."] })
        win.add = ns.WinButton(win, L["Buchung …"], 110)
        win.mine = ns.WinButton(win, L["Alle Charaktere"], 150, win.add)
        win.add:SetScript("OnClick", function()
            ns.AskLine(L["Betrag und Notiz, z. B. „+12g Verkauf an Gildenmitglied“ oder „-3g 50s Reparatur“"], "", function(text)
                local ok, err = T.AddManual(text)
                if not ok then ns.Print(err) end
                T.Refresh()
            end)
        end)
        win.mine:SetScript("OnClick", function() state.mine = not state.mine; T.Refresh() end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; T.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then T.Refresh() end
end
T.Window = function() return win end
T.State = state

---------------------------------------------------------------------
-- Übersicht „Mein Fortschritt“
---------------------------------------------------------------------
if ns.Widgets then
    ns.Widgets.Register({ key = "tradebook", order = 45, label = L["Handelsbuch"], wanted = T.Wanted,
        row = function(now)
            local s = T.Sum(now - 7 * DAY, nil, now)
            if s.n == 0 then return nil end
            return { text = (L["Handel (7 Tage): %s"]):format(Signed(s.net)),
                     sub = (L["%d Verkäufe, %d Käufe"]):format(s.sales, s.buys), click = function() T.Open(true) end }
        end })
end

---------------------------------------------------------------------
-- Ereignisse: nur solange der Briefkasten offen ist
---------------------------------------------------------------------
local mailOpen = false
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if type(GuildPrideDB) ~= "table" or not T.Wanted() then return end
    if event == "PLAYER_LOGIN" then
        C_Timer.After(20, function() ns.Try(T.Prune) end)
    elseif event == "MAIL_SHOW" then
        mailOpen = true
    elseif event == "MAIL_CLOSED" then
        mailOpen = false
    elseif mailOpen then
        ns.Debounce("tradeBookMail", 1, function()
            if not mailOpen then return end
            local ok, n = ns.Try(T.ScanMail)
            if ok and n and n > 0 then
                T.Refresh()
                if ns.Intel and ns.Intel.Touch then ns.Intel.Touch() end
            end
        end)
    end
end)

ns.Command({ "handelsbuch", "tradebook", "ledger" }, function() T.Open() end)
