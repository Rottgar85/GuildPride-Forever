-- GuildPride: Event-Auswertung (nur Offiziere) aus der erfassten Anwesenheit
-- Verlässlichkeit je Spieler, Serie, gute und schwache Wochentage, Verlauf über die Monate.
-- Raid-Anwesenheit (Schalter attendanceStats): Ansicht „Mitglieder“ mit Rangliste je Mitglied –
-- Quote (da / zugesagt), Pünktlichkeit, Absagen, Abmeldungen –, Filter „nur Raids“ und Monat,
-- Verlauf über die Monate und Export als Text. Die Zusatzdaten (Absagen, Abmeldungen, Nachzügler,
-- Instanz) schreibt GuildPrideEvents.lua beim Erfassen über E.Enrich; ältere Einträge haben sie nicht
-- und zählen dort nicht mit. Pünktlich = bei der ersten Erfassung (10 Min. nach Beginn) oder höchstens
-- E.LATE_MIN Minuten nach Beginn in der Gruppe.
-- Nur lokale Daten (GuildTable("attendance"), höchstens E.MAX_RECORDS Events), nichts wird verschickt.
local ADDON, ns = ...
local L = ns.L

local E = {}
ns.EventStats = E
E.MAX_RECORDS = 500     -- erfasste Events je Gilde (älteste fallen weg)
E.MAX_AWAY = 40         -- gemerkte Abmeldungen je Event
E.LATE_MIN = 10         -- ab so vielen Minuten nach Beginn gilt man als zu spät

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function E.Detail() return Opt("attendanceStats") end
local function Officer() return CanEditMOTD and CanEditMOTD() and true or false end

local function Valid(rec)
    return type(rec) == "table" and type(rec.t) == "number" and type(rec.yes) == "table" and type(rec.present) == "table"
end

function E.Compute(records)
    local list = {}
    for _, rec in pairs(records or {}) do if Valid(rec) then list[#list + 1] = rec end end
    table.sort(list, function(a, b) return a.t < b.t end)
    local players, weekdays, months, monthAt = {}, {}, {}, {}
    local function P(name)
        local p = players[name]
        if not p then p = { name = name, yes = 0, came = 0, present = 0, streak = 0 }; players[name] = p end
        return p
    end
    for _, rec in ipairs(list) do
        local here, said = {}, {}
        for _, n in ipairs(rec.present) do here[n] = true; P(n).present = P(n).present + 1 end
        for _, n in ipairs(rec.yes) do
            if not said[n] then
                said[n] = true
                local p = P(n)
                p.yes = p.yes + 1
                if here[n] then p.came, p.streak = p.came + 1, p.streak + 1 else p.streak = 0 end
            end
        end
        local d = date("*t", rec.t)
        local w = weekdays[d.wday] or { n = 0, sum = 0 }
        w.n, w.sum = w.n + 1, w.sum + #rec.present
        w.avg = w.sum / w.n
        weekdays[d.wday] = w
        local key = ("%04d-%02d"):format(d.year, d.month)
        local m = monthAt[key]
        if not m then m = { key = key, n = 0, sum = 0 }; monthAt[key] = m; months[#months + 1] = m end
        m.n, m.sum = m.n + 1, m.sum + #rec.present
        m.avg = m.sum / m.n
    end
    local out = {}
    for _, p in pairs(players) do
        p.quote = p.yes > 0 and p.came / p.yes or -1
        out[#out + 1] = p
    end
    table.sort(out, function(a, b)
        if a.quote ~= b.quote then return a.quote > b.quote end
        if a.came ~= b.came then return a.came > b.came end
        if a.present ~= b.present then return a.present > b.present end
        return a.name < b.name
    end)
    return { events = #list, players = out, weekdays = weekdays, months = months }
end

local DAYS = { L["Sonntag"], L["Montag"], L["Dienstag"], L["Mittwoch"], L["Donnerstag"], L["Freitag"], L["Samstag"] }

function E.Lines(records)
    local s = E.Compute(records)
    if s.events == 0 then
        return { L["Noch keine Anwesenheit erfasst. Das passiert 10 Min. nach Beginn eines Events von selbst."] }
    end
    local lines = { "|cffffd100" .. L["Wochentage (Spieler im Schnitt)"] .. "|r" }
    -- Montag zuerst
    for _, i in ipairs({ 2, 3, 4, 5, 6, 7, 1 }) do
        local w = s.weekdays[i]
        if w then lines[#lines + 1] = ("   %s: %.1f  |cff888888(%s)|r"):format(DAYS[i], w.avg, (L["%d Events"]):format(w.n)) end
    end
    lines[#lines + 1] = "|cffffd100" .. L["Monate (Spieler im Schnitt)"] .. "|r"
    for i = #s.months, math.max(1, #s.months - 5), -1 do
        local m = s.months[i]
        lines[#lines + 1] = ("   %s: %.1f  |cff888888(%s)|r"):format(m.key, m.avg, (L["%d Events"]):format(m.n))
    end
    lines[#lines + 1] = "|cffffd100" .. L["Spieler (da / zugesagt, Serie)"] .. "|r"
    for _, p in ipairs(s.players) do
        local who = Ambiguate(p.name, "guild")
        if p.yes > 0 then
            local q = math.floor(p.quote * 100 + 0.5)
            local col = q >= 75 and "|cff40ff40" or (q >= 50 and "|cffffd100" or "|cffff6060")
            lines[#lines + 1] = ("   %s  %s%d/%d (%d %%)|r%s"):format(who, col, p.came, p.yes, q,
                p.streak >= 3 and ("  |cff8cc8ff" .. (L["%d in Folge"]):format(p.streak) .. "|r") or "")
        else
            lines[#lines + 1] = ("   |cff999999%s  %s|r"):format(who, (L["%d× ohne Zusage da"]):format(p.present))
        end
    end
    return lines
end

---------------------------------------------------------------------
-- Raid-Anwesenheit: Zusatzdaten beim Erfassen, Speicher begrenzen
---------------------------------------------------------------------
local function Day(t) return tonumber(date("%Y%m%d", t)) end

-- rec = neuer Anwesenheits-Eintrag, e = Event (signups, kind, inst, t)
function E.Enrich(rec, e)
    rec.no, rec.away, rec.late = {}, {}, {}
    for name, s in pairs(type(e.signups) == "table" and e.signups or {}) do
        if type(s) == "table" and s.s == "no" then rec.no[#rec.no + 1] = name end
    end
    rec.kind, rec.inst = e.kind, e.inst
    local A = ns.Absence
    if A and A.List and type(e.t) == "number" then
        local day, seen = Day(e.t), {}
        for _, a in ipairs(A.List(nil, true) or {}) do
            if #rec.away >= E.MAX_AWAY then break end
            if type(a.who) == "string" and a.from and a.to and a.from <= day and a.to >= day and not seen[a.who] then
                seen[a.who] = true
                rec.away[#rec.away + 1] = a.who
            end
        end
    end
    return rec
end

-- Höchstens E.MAX_RECORDS Einträge: die ältesten fallen weg. Rückgabe: Zahl der entfernten
function E.Prune(records)
    if type(records) ~= "table" then return 0 end
    local list = {}
    for k, rec in pairs(records) do list[#list + 1] = { k = k, t = type(rec) == "table" and tonumber(rec.t) or 0 } end
    if #list <= E.MAX_RECORDS then return 0 end
    table.sort(list, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return tostring(a.k) < tostring(b.k)
    end)
    local n = #list - E.MAX_RECORDS
    for i = 1, n do records[list[i].k] = nil end
    return n
end

---------------------------------------------------------------------
-- Raid-Anwesenheit: Auswertung je Mitglied
-- opts = { raid = true (nur Raids), month = "JJJJ-MM" (nur dieser Monat) }
---------------------------------------------------------------------
local function MonthKey(t) local d = date("*t", t); return ("%04d-%02d"):format(d.year, d.month) end
E.MonthKey = MonthKey

local function Set(list)
    local s = {}
    for _, n in ipairs(type(list) == "table" and list or {}) do if type(n) == "string" then s[n] = true end end
    return s
end

function E.Members(records, opts)
    opts = opts or {}
    local players, monthsSeen, months, n = {}, {}, {}, 0
    local function P(name)
        local p = players[name]
        if not p then
            p = { name = name, yes = 0, came = 0, present = 0, timed = 0, late = 0, no = 0, away = 0, months = {} }
            players[name] = p
        end
        return p
    end
    local function M(p, key)
        local m = p.months[key]
        if not m then m = { yes = 0, came = 0, late = 0, no = 0 }; p.months[key] = m end
        return m
    end
    for _, rec in pairs(records or {}) do
        if Valid(rec) and (not opts.raid or rec.kind == "raid") then
            local key = MonthKey(rec.t)
            if not monthsSeen[key] then monthsSeen[key] = true; months[#months + 1] = key end
            if not opts.month or opts.month == key then
                n = n + 1
                local here, yes = Set(rec.present), Set(rec.yes)
                local late = type(rec.late) == "table" and rec.late or nil
                for name in pairs(here) do P(name).present = P(name).present + 1 end
                for name in pairs(yes) do
                    local p = P(name)
                    local m = M(p, key)
                    p.yes, m.yes = p.yes + 1, m.yes + 1
                    if here[name] then
                        p.came, m.came = p.came + 1, m.came + 1
                        if late then
                            p.timed = p.timed + 1
                            if (tonumber(late[name]) or 0) > E.LATE_MIN then p.late, m.late = p.late + 1, m.late + 1 end
                        end
                    end
                end
                for name in pairs(Set(rec.no)) do
                    local p = P(name)
                    p.no = p.no + 1
                    M(p, key).no = M(p, key).no + 1
                end
                for name in pairs(Set(rec.away)) do P(name).away = P(name).away + 1 end
            end
        end
    end
    table.sort(months)
    local out = {}
    for _, p in pairs(players) do
        p.quote = p.yes > 0 and p.came / p.yes or -1
        p.punct = p.timed > 0 and (p.timed - p.late) / p.timed or nil
        out[#out + 1] = p
    end
    table.sort(out, function(a, b)
        if a.quote ~= b.quote then return a.quote > b.quote end
        if a.came ~= b.came then return a.came > b.came end
        if a.no ~= b.no then return a.no < b.no end
        return a.name < b.name
    end)
    return { events = n, players = out, months = months }
end

local function Pct(x) return math.floor(x * 100 + 0.5) end
local function QuoteColor(q) return q >= 75 and "|cff40ff40" or (q >= 50 and "|cffffd100" or "|cffff6060") end

-- Verlauf: die letzten max Monate mit Zusagen, „MM/JJ da/zugesagt“
local function History(p, max)
    local keys = {}
    for k, m in pairs(p.months) do if m.yes > 0 then keys[#keys + 1] = k end end
    table.sort(keys)
    local parts = {}
    for i = math.max(1, #keys - max + 1), #keys do
        local k, m = keys[i], p.months[keys[i]]
        parts[#parts + 1] = ("%s/%s %d/%d"):format(k:sub(6, 7), k:sub(3, 4), m.came, m.yes)
    end
    return table.concat(parts, " · ")
end
E.History = History

local function Filter(opts)
    local f = opts and opts.raid and L["nur Raids"] or L["alle Events"]
    return f .. " · " .. (opts and opts.month or L["alle Monate"])
end

function E.MemberLines(records, opts)
    local s = E.Members(records, opts)
    if s.events == 0 then
        return { opts and opts.raid and L["Keine Raids in diesem Zeitraum. Raids erkennt GuildPride an Events mit Raid-Instanz (ab Erfassung mit Raid-Anwesenheit)."]
            or L["Noch keine Anwesenheit erfasst. Das passiert 10 Min. nach Beginn eines Events von selbst."] }
    end
    local lines = { "|cffffd100" .. (L["%d Events (%s) · Rang · da/zugesagt · pünktlich · Absagen · abgemeldet"]):format(s.events, Filter(opts)) .. "|r" }
    local rank = 0
    for _, p in ipairs(s.players) do
        local who = Ambiguate(p.name, "guild")
        if p.yes > 0 then
            rank = rank + 1
            local q = Pct(p.quote)
            local punct = p.punct and ((L["pünktlich %d %%"]):format(Pct(p.punct))) or L["pünktlich ?"]
            local hist = not (opts and opts.month) and History(p, 3) or ""
            lines[#lines + 1] = ("%d. %s  %s%d/%d (%d %%)|r · %s · %s · %s%s"):format(rank, who, QuoteColor(q), p.came, p.yes, q, punct,
                (L["%d Absagen"]):format(p.no), (L["%d× abgemeldet"]):format(p.away), hist ~= "" and ("  |cff888888" .. hist .. "|r") or "")
        end
    end
    -- ohne Zusage: nur dabei, abgesagt oder abgemeldet
    for _, p in ipairs(s.players) do
        if p.yes == 0 then
            lines[#lines + 1] = ("   |cff999999%s  %s · %s · %s|r"):format(Ambiguate(p.name, "guild"), (L["%d× ohne Zusage da"]):format(p.present),
                (L["%d Absagen"]):format(p.no), (L["%d× abgemeldet"]):format(p.away))
        end
    end
    return lines
end

-- Export als Text (ns.ShowCopy): Rangliste und Verlauf je Monat
function E.ExportText(records, opts)
    local s = E.Members(records, opts)
    local out = { (L["GuildPride Raid-Anwesenheit (%s), %d Events, Stand %s"]):format(Filter(opts), s.events, date("%d.%m.%Y", GetServerTime())),
        L["Rang; Name; da; zugesagt; Quote %; pünktlich %; Absagen; abgemeldet; Verlauf (Monat da/zugesagt)"] }
    local rank = 0
    for _, p in ipairs(s.players) do
        if p.yes > 0 or p.no > 0 or p.away > 0 then
            if p.yes > 0 then rank = rank + 1 end
            out[#out + 1] = ("%s; %s; %d; %d; %s; %s; %d; %d; %s"):format(p.yes > 0 and tostring(rank) or "-", Ambiguate(p.name, "guild"),
                p.came, p.yes, p.yes > 0 and tostring(Pct(p.quote)) or "-", p.punct and tostring(Pct(p.punct)) or "-", p.no, p.away, History(p, 12))
        end
    end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { view = "overview", raid = false, month = nil }

local function Records() return ns.GuildTable("attendance") end

function E.Refresh()
    if not (win and win:IsShown()) then return end
    local detail = E.Detail()
    if not detail then state.view = "overview" end
    local opts = { raid = state.raid, month = state.month }
    if state.view == "members" then
        win.title:SetText(L["Raid-Anwesenheit"])
        win:SetLines(E.MemberLines(Records(), opts))
    else
        win.title:SetText(L["Event-Auswertung"])
        win:SetLines(E.Lines(Records()))
    end
    local members = state.view == "members"
    win.view:SetShown(detail)
    win.view:SetText(members and L["Übersicht"] or L["Mitglieder"])
    for _, b in ipairs({ win.kind, win.prev, win.month, win.next, win.export }) do b:SetShown(detail and members) end
    win.kind:SetText(state.raid and L["Nur Raids"] or L["Alle Events"])
    win.month:SetText(state.month or L["Alle Monate"])
end

-- Monat weiterschalten: dir = -1 (früher) oder 1 (später); nach dem letzten: alle Monate
function E.StepMonth(months, cur, dir)
    if #months == 0 then return nil end
    local at
    for i, k in ipairs(months) do if k == cur then at = i end end
    if not at then return dir < 0 and months[#months] or nil end
    local i = at + dir
    if i < 1 then return months[1] end
    return months[i]
end

local function Button(label, w, anchor)
    local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    b:SetSize(w, 22); b:SetText(label)
    if anchor then b:SetPoint("LEFT", anchor, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 14, win.bottomY) end
    if ns.SkinButton then ns.Try(ns.SkinButton, b) end
    return b
end

function E.Export()
    if not Officer() then ns.Print(L["Die Event-Auswertung sehen nur Offiziere."]); return end
    ns.ShowCopy(L["Raid-Anwesenheit exportieren"], E.ExportText(Records(), { raid = state.raid, month = state.month }))
end

-- view: nil (umschalten), "overview" oder "members"
function E.Open(view)
    if not Officer() then ns.Print(L["Die Event-Auswertung sehen nur Offiziere."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideEventStats", title = L["Event-Auswertung"], rows = 18, width = 640, extra = 44,
            sub = L["Aus der erfassten Anwesenheit auf diesem PC (nur Offiziere, nichts wird gesendet). Mausrad blättert."] })
        win.view = Button(L["Mitglieder"], 100)
        win.kind = Button(L["Alle Events"], 100, win.view)
        win.prev = Button("<", 28, win.kind)
        win.month = Button(L["Alle Monate"], 100, win.prev)
        win.next = Button(">", 28, win.month)
        win.export = Button(L["Export"], 90, win.next)
        win.view:SetScript("OnClick", function() state.view = state.view == "members" and "overview" or "members"; win.offset = 0; E.Refresh() end)
        win.kind:SetScript("OnClick", function() state.raid = not state.raid; win.offset = 0; E.Refresh() end)
        local function Step(dir)
            local months = E.Members(Records(), { raid = state.raid }).months
            state.month = E.StepMonth(months, state.month, dir)
            win.offset = 0
            E.Refresh()
        end
        win.prev:SetScript("OnClick", function() Step(-1) end)
        win.next:SetScript("OnClick", function() Step(1) end)
        win.month:SetScript("OnClick", function() state.month = nil; win.offset = 0; E.Refresh() end)
        win.export:SetScript("OnClick", E.Export)
        win:SetScript("OnShow", function() win.offset = 0; E.Refresh() end)
    end
    if view then
        state.view = view
        win:Show()
        E.Refresh()
        return
    end
    win:SetShown(not win:IsShown())
    if win:IsShown() then E.Refresh() end
end
E.Window = function() return win end

ns.Command({ "auswertung", "stats" }, function() E.Open() end)
-- /gp anwesenheit: gleich die Ansicht „Mitglieder“ (Raid-Anwesenheit)
ns.Command({ "anwesenheit", "attendance", "teilnahme" }, function()
    if not E.Detail() then ns.Print(L["Die Raid-Anwesenheit ist aus (Einstellungen › Gilde)."]); return end
    E.Open("members")
end)
