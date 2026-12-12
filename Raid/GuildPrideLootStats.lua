-- GuildPride: Raid-Loot-Analyse (/gp lootanalyse; Schalter lootStats; nur Offiziere)
-- Wertet aus, was GuildPride ohnehin schon führt – es kommt nichts Neues dazu und es wird nichts gesendet:
--   Beute:       GuildTable("loot") = { { t, who, item, q, inst } } (Raid/GuildPrideLoot.lua, ab selten)
--   DKP:         GuildTable("dkp")  = { [id] = { d, r, by, t, n = {Namen}, x = storniert, k = "decay" } } (Raid/GuildPrideDKP.lua)
--   Anwesenheit: GuildTable("attendance") = { [key] = { t, present = {Namen} } } (Events/GuildPrideEvents.lua)
-- Daraus: Beute je Spieler, Slot, Klasse, Instanz und Zeitraum, Beute je Raid-Teilnahme, DKP ausgegeben/verdient
-- und Hinweise auf Ungleichgewichte (viel mehr als der Durchschnitt, regelmäßig da und nichts bekommen, Beute ohne
-- DKP-Abzug, derselbe Slot mehrfach). Hinweise sind Anlass zum Nachsehen, kein Urteil – es gibt keine automatische
-- Lootvergabe und keine Änderung an DKP oder Loot. Bericht zum Kopieren für Discord/Forum.
local ADDON, ns = ...
local L = ns.L

local LS = {}
ns.LootStats = LS
LS.DAY = 86400
LS.PERIODS = { 30, 90, 0 }      -- Tage, 0 = alles
LS.RATIO_HIGH = 2               -- Beute je Raid ≥ 2× Median → Hinweis
LS.MIN_RAIDS = 3                -- ab so vielen Teilnahmen zählt „nichts bekommen“
local TWO_SLOTS = { INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_WEAPON = true }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function LS.Wanted() return Opt("lootStats") and (not ns.TierAllows or ns.TierAllows("guild")) end
function LS.CanSee() return (CanEditMOTD and CanEditMOTD()) and true or false end
local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end

---------------------------------------------------------------------
-- Nachschlagen
---------------------------------------------------------------------
-- Slot eines Items (INVTYPE_…) oder nil (kein Ausrüstungsteil / unbekannt)
function LS.Slot(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f then return nil end
    local ok, _, _, _, loc = pcall(f, id)
    if not ok or type(loc) ~= "string" or loc == "" or Secret(loc) then return nil end
    if loc == "INVTYPE_ROBE" then loc = "INVTYPE_CHEST" end
    return loc
end
function LS.SlotName(loc)
    if not loc then return L["kein Ausrüstungsteil"] end
    local g = _G[loc]
    return type(g) == "string" and g ~= "" and g or loc:gsub("^INVTYPE_", ""):lower()
end

-- Klasse je Name aus der Gildenliste → function(name) → CLASS oder nil
function LS.ClassLookup()
    local class = {}
    if GetNumGuildMembers and GetGuildRosterInfo then
        local ok, n = pcall(GetNumGuildMembers)
        for i = 1, ok and tonumber(n) or 0 do
            local okI, name, _, _, _, _, _, _, _, _, _, file = pcall(GetGuildRosterInfo, i)
            if okI and type(name) == "string" and not Secret(name) and type(file) == "string" then
                class[ns.Normalize and ns.Normalize(name) or name] = file
            end
        end
    end
    return function(name) return class[name] end
end

---------------------------------------------------------------------
-- Auswerten
---------------------------------------------------------------------
-- filter = { days (0/nil = alles), inst, now }; opts = { loot, dkp, attendance, class = function, slot = function } (für Tests)
function LS.Analyze(filter, opts)
    filter, opts = filter or {}, opts or {}
    local now = math.floor(filter.now or GetServerTime())
    local since = (filter.days and filter.days > 0) and (now - filter.days * LS.DAY) or 0
    local loot = opts.loot or ns.GuildTable("loot")
    local book = opts.dkp or ns.GuildTable("dkp")
    local att = opts.attendance or ns.GuildTable("attendance")
    local classOf = opts.class or LS.ClassLookup()
    local slotOf = opts.slot or LS.Slot

    local r = { total = 0, players = {}, bySlot = {}, byClass = {}, byInst = {}, raids = 0, insts = {}, since = since, now = now, flags = {} }
    local function P(name)
        local p = r.players[name]
        if not p then
            p = { name = name, n = 0, items = {}, slots = {}, raids = 0, spent = 0, earned = 0, class = classOf(name) }
            r.players[name] = p
        end
        return p
    end
    local function In(t) t = tonumber(t); return t and t >= since and t <= now + 300 end

    for _, e in ipairs(type(loot) == "table" and loot or {}) do
        if type(e) == "table" and type(e.who) == "string" and tonumber(e.item) and In(e.t) then
            if e.inst then r.insts[e.inst] = true end
            if not filter.inst or e.inst == filter.inst then
                local p = P(e.who)
                local slot = slotOf(e.item)
                p.n = p.n + 1
                p.items[#p.items + 1] = { t = e.t, item = e.item, q = e.q, inst = e.inst, slot = slot }
                if slot then p.slots[slot] = (p.slots[slot] or 0) + 1 end
                local sk = slot or "-"
                r.bySlot[sk] = (r.bySlot[sk] or 0) + 1
                local ck = p.class or "?"
                r.byClass[ck] = (r.byClass[ck] or 0) + 1
                local ik = e.inst or "?"
                r.byInst[ik] = (r.byInst[ik] or 0) + 1
                r.total = r.total + 1
            end
        end
    end
    -- Anwesenheit (alle Raids/Termine im Zeitraum; nach Instanz lässt sich nicht trennen)
    for _, rec in pairs(type(att) == "table" and att or {}) do
        if type(rec) == "table" and In(rec.t) and type(rec.present) == "table" then
            r.raids = r.raids + 1
            for _, name in ipairs(rec.present) do
                if type(name) == "string" then local p = P(name); p.raids = p.raids + 1 end
            end
        end
    end
    -- DKP (ohne Stornos und Verfall)
    r.dkpUsed = false
    for _, tx in pairs(type(book) == "table" and book or {}) do
        if type(tx) == "table" and not tx.x and tx.k ~= "decay" and In(tx.t) and type(tx.n) == "table" and tonumber(tx.d) then
            for _, name in ipairs(tx.n) do
                if type(name) == "string" then
                    local p = P(name)
                    if tx.d < 0 then p.spent = p.spent - tx.d; r.dkpUsed = true else p.earned = p.earned + tx.d end
                end
            end
        end
    end
    -- Wer weder Beute noch Teilnahme hat (nur DKP), bleibt drin, zählt aber nicht für Mittelwerte
    LS.Flags(r)
    return r
end

local function Median(list)
    if #list == 0 then return nil end
    table.sort(list)
    local m = math.floor((#list + 1) / 2)
    return #list % 2 == 1 and list[m] or (list[m] + list[m + 1]) / 2
end

-- Hinweise → r.flags = { { kind, name, text-Werte … } }
function LS.Flags(r)
    local ratios, raidCounts = {}, {}
    for _, p in pairs(r.players) do
        if p.raids > 0 then
            p.ratio = p.n / p.raids
            ratios[#ratios + 1] = p.ratio
            raidCounts[#raidCounts + 1] = p.raids
        end
    end
    r.medianRatio, r.medianRaids = Median(ratios), Median(raidCounts)
    local flags = {}
    local names = {}
    for name in pairs(r.players) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local p = r.players[name]
        if p.ratio and r.medianRatio and r.medianRatio > 0 and p.n >= 3 and p.ratio >= LS.RATIO_HIGH * r.medianRatio then
            flags[#flags + 1] = { kind = "high", name = name, n = p.n, raids = p.raids, ratio = p.ratio }
        end
        if p.n == 0 and p.raids >= math.max(LS.MIN_RAIDS, math.floor((r.medianRaids or 0) / 2)) then
            flags[#flags + 1] = { kind = "none", name = name, raids = p.raids }
        end
        if r.dkpUsed and p.n >= 2 and p.spent == 0 then
            flags[#flags + 1] = { kind = "nodkp", name = name, n = p.n }
        end
        for slot, c in pairs(p.slots) do
            if c >= (TWO_SLOTS[slot] and 3 or 2) then flags[#flags + 1] = { kind = "slot", name = name, slot = slot, n = c } end
        end
    end
    r.flags = flags
    return flags
end

---------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------
local function Short(n) return Ambiguate(n, "guild") end
local function ClassName(c)
    local t = c and (LOCALIZED_CLASS_NAMES_MALE or {})[c]
    return type(t) == "string" and t or c or "?"
end

function LS.FlagText(f)
    if f.kind == "high" then
        return (L["%s: %d Teile bei %d Teilnahmen – deutlich über dem Schnitt"]):format(Short(f.name), f.n, f.raids)
    elseif f.kind == "none" then
        return (L["%s: %d Teilnahmen, noch nichts bekommen"]):format(Short(f.name), f.raids)
    elseif f.kind == "nodkp" then
        return (L["%s: %d Teile ohne DKP-Abzug im Zeitraum"]):format(Short(f.name), f.n)
    elseif f.kind == "slot" then
        return (L["%s: %d× %s"]):format(Short(f.name), f.n, LS.SlotName(f.slot))
    end
    return "?"
end

local function Sorted(map)
    local out = {}
    for k, v in pairs(map) do out[#out + 1] = { k = k, v = v } end
    table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end return tostring(a.k) < tostring(b.k) end)
    return out
end

-- view: "players" | "slots" | "classes" | "insts" | "flags"
function LS.Lines(r, view)
    local lines = {}
    local function Add(s) lines[#lines + 1] = s end
    local period = r.since > 0 and (L["seit %s"]):format(ns.FormatDay(r.since)) or L["gesamter Verlauf"]
    Add(("|cffffd100%s|r  %s · %s · %s"):format(L["Loot-Analyse"], period, (L["%d Teile"]):format(r.total), (L["%d erfasste Raids"]):format(r.raids)))
    if view == "slots" then
        for _, e in ipairs(Sorted(r.bySlot)) do Add(("   %s  %d"):format(e.k == "-" and L["kein Ausrüstungsteil"] or LS.SlotName(e.k), e.v)) end
    elseif view == "classes" then
        for _, e in ipairs(Sorted(r.byClass)) do Add(("   %s  %d"):format(e.k == "?" and L["unbekannt"] or ClassName(e.k), e.v)) end
    elseif view == "insts" then
        for _, e in ipairs(Sorted(r.byInst)) do Add(("   %s  %d"):format(e.k == "?" and L["unbekannt"] or e.k, e.v)) end
    elseif view == "flags" then
        Add("|cff888888" .. L["Hinweise sind Anlass zum Nachsehen, kein Urteil. Zählt nur, was GuildPride gesehen hat."] .. "|r")
        if r.raids == 0 then Add("|cffff9040" .. L["Keine Anwesenheit im Zeitraum erfasst – Beute je Raid lässt sich nicht berechnen."] .. "|r") end
        for _, f in ipairs(r.flags) do Add("   " .. LS.FlagText(f)) end
        if #r.flags == 0 then Add("   " .. L["Keine Auffälligkeiten."]) end
    else
        local list = {}
        for _, p in pairs(r.players) do if p.n > 0 or p.raids > 0 then list[#list + 1] = p end end
        table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
        Add("|cff888888" .. L["Spieler · Teile · Teilnahmen · Teile je Raid · DKP ausgegeben/verdient"] .. "|r")
        for _, p in ipairs(list) do
            Add(("   %s  %d · %d · %s · %d/%d"):format(Short(p.name), p.n, p.raids, p.ratio and ("%.2f"):format(p.ratio) or "–", p.spent, p.earned))
        end
    end
    if r.total == 0 then Add(L["Im Zeitraum keine Beute erfasst. Der Loot-Verlauf zählt ab Qualität „selten“."]) end
    return lines
end

function LS.Report(r)
    local out = {}
    for _, view in ipairs({ "players", "flags", "slots", "classes", "insts" }) do
        for i, line in ipairs(LS.Lines(r, view)) do
            if i > 1 or view == "players" then out[#out + 1] = (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        end
        out[#out + 1] = ""
    end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { period = 1, view = "players", inst = nil }
local VIEWS = { "players", "flags", "slots", "classes", "insts" }
local VIEW_LABEL = { players = "Spieler", flags = "Hinweise", slots = "Slots", classes = "Klassen", insts = "Instanzen" }

function LS.Current()
    return LS.Analyze({ days = LS.PERIODS[state.period], inst = state.inst })
end

function LS.Refresh()
    if not (win and win:IsShown()) then return end
    local r = LS.Current()
    win:SetLines(LS.Lines(r, state.view))
    local days = LS.PERIODS[state.period]
    win.period:SetText(days > 0 and (L["%d Tage"]):format(days) or L["alles"])
    win.view:SetText(L[VIEW_LABEL[state.view]])
    win.inst:SetText(state.inst or L["alle Instanzen"])
end

function LS.Open(on)
    if not LS.Wanted() then ns.Print(L["Die Loot-Analyse ist aus (Einstellungen › Planung)."]); return end
    if not LS.CanSee() then ns.Print(L["Die Loot-Analyse sehen nur Offiziere."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideLootStats", title = L["Loot-Analyse"], rows = 18, width = 600, extra = 44,
            sub = L["Nur Auswertung – GuildPride vergibt keinen Loot und ändert keine DKP."] })
        win.view = ns.WinButton(win, L["Spieler"], 100)
        win.period = ns.WinButton(win, L["alles"], 80, win.view)
        win.inst = ns.WinButton(win, L["alle Instanzen"], 160, win.period)
        win.report = ns.WinButton(win, L["Bericht"], 80, win.inst)
        win.view:SetScript("OnClick", function()
            for i, v in ipairs(VIEWS) do if v == state.view then state.view = VIEWS[i % #VIEWS + 1]; break end end
            win.offset = 0; LS.Refresh()
        end)
        win.period:SetScript("OnClick", function() state.period = state.period % #LS.PERIODS + 1; win.offset = 0; LS.Refresh() end)
        win.inst:SetScript("OnClick", function()
            local list = {}
            for k in pairs(LS.Analyze({ days = LS.PERIODS[state.period] }).insts) do list[#list + 1] = k end
            table.sort(list)
            local nxt
            if not state.inst then nxt = list[1]
            else for i, k in ipairs(list) do if k == state.inst then nxt = list[i + 1]; break end end end
            state.inst = nxt
            win.offset = 0; LS.Refresh()
        end)
        win.report:SetScript("OnClick", function() if ns.ShowCopy then ns.ShowCopy(L["Loot-Analyse"], LS.Report(LS.Current())) end end)
        win:SetScript("OnShow", function() win.offset = 0; LS.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then LS.Refresh() end
end
LS.Window = function() return win end
LS.State = state

local cached
function LS.ResetCache() cached = nil end
if ns.Widgets then
    ns.Widgets.Register({ key = "lootstats", order = 80, label = L["Loot-Hinweise (Offiziere)"],
        wanted = function() return LS.Wanted() and LS.CanSee() end,
        row = function(now)
            -- höchstens einmal pro Minute rechnen (die Übersicht frischt öfter auf)
            if not cached or now - cached.at >= 60 or now < cached.at then cached = { at = now, r = LS.Analyze({ days = 30, now = now }) } end
            local r = cached.r
            if #r.flags == 0 then return nil end
            return { text = (L["Loot-Analyse: %d Hinweise (30 Tage)"]):format(#r.flags), sub = LS.FlagText(r.flags[1]),
                     click = function() state.view, state.period = "flags", 1; LS.Open(true) end }
        end })
end

ns.Command({ "lootanalyse", "lootstats", "lootstatistik" }, function() LS.Open() end)
