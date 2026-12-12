-- GuildPride: Boss-Strategien – Phasen, Rollen und Checkliste in den Boss-Notizen (Raid/GuildPrideBossNotes.lua)
-- Kein neues Nachrichtenformat: Die Gliederung steckt als Zeilen im Text der Notiz (BOS, höchstens 600 Zeichen),
-- ältere GuildPride-Versionen zeigen denselben Text einfach als Fließtext. Erkannt werden Zeilen wie
--   „Phase 1: …“ / „P2: …“                 Phasen in Reihenfolge
--   „Tank: …“, „Heiler: …“, „Schaden: …“    Aufgaben je Rolle (auch Heal/DD/DPS/Healer/Damage)
--   „Achtung: …“                           Warnung
--   „[ ] Feuerresistenz“ / „- [ ] …“        Punkt der Checkliste vor dem Pull
-- Die Haken der Checkliste setzt jeder für sich (nur auf diesem PC, GuildPrideDB.bossChecks); ändert ein
-- Offizier die Notiz, beginnen die Haken dieser Notiz von vorn. Nichts davon wird gesendet.
local ADDON, ns = ...
local L = ns.L
local B = ns.BossNotes
if not B then return end

local ROLE_WORDS = {
    tank = "TANK", tanks = "TANK",
    heiler = "HEALER", heal = "HEALER", heals = "HEALER", healer = "HEALER", healers = "HEALER", heilung = "HEALER",
    schaden = "DAMAGER", dd = "DAMAGER", dps = "DAMAGER", damage = "DAMAGER", nahkampf = "DAMAGER", fernkampf = "DAMAGER",
}
local WARN_WORDS = { achtung = true, warnung = true, warning = true, wichtig = true }
B.ROLE_LABEL = { TANK = "Tank", HEALER = "Heiler", DAMAGER = "Schaden" }

-- Text einer Notiz → { phases = { { n, text } }, roles = { [Rolle] = { Texte } }, warn = { }, checks = { }, other = { } }
function B.Parse(text)
    local out = { phases = {}, roles = {}, warn = {}, checks = {}, other = {} }
    for line in (B.Show(text) .. "\n"):gmatch("([^\n]*)\n") do
        line = strtrim(line)
        if line ~= "" then
            local check = line:match("^%-?%s*%[[ xX]?%]%s*(.+)$")
            local head, rest = line:match("^([^:]+):%s*(.*)$")
            local word = head and strtrim(head):lower()
            local phase = word and (word:match("^phase%s*(%d+)$") or word:match("^p(%d+)$"))
            if check then
                out.checks[#out.checks + 1] = check
            elseif phase then
                if rest ~= "" then out.phases[#out.phases + 1] = { n = tonumber(phase), text = rest } end
            elseif word and ROLE_WORDS[word] then
                if rest ~= "" then
                    local r = ROLE_WORDS[word]
                    out.roles[r] = out.roles[r] or {}
                    table.insert(out.roles[r], rest)
                end
            elseif word and WARN_WORDS[word] then
                if rest ~= "" then out.warn[#out.warn + 1] = rest end
            else
                out.other[#out.other + 1] = line
            end
        end
    end
    table.sort(out.phases, function(a, b) return a.n < b.n end)
    return out
end

-- Eigene Rolle: aus den Event-Anmeldungen (GuildPrideDB.role), sonst unbekannt
function B.MyRole()
    local r = type(GuildPrideDB) == "table" and GuildPrideDB.role
    return B.ROLE_LABEL[r or ""] and r or nil
end

-- Lesbare Fassung mit Farben; die eigene Rolle hervorgehoben
function B.Format(e, role)
    local p = B.Parse(e.text)
    if #p.phases == 0 and not next(p.roles) and #p.warn == 0 and #p.checks == 0 then return B.Show(e.text) end
    role = role or B.MyRole()
    local lines = {}
    for _, w in ipairs(p.warn) do lines[#lines + 1] = "|cffff6060" .. L["Achtung:"] .. "|r " .. w end
    for _, ph in ipairs(p.phases) do lines[#lines + 1] = ("|cffffd100" .. L["Phase %d:"] .. "|r %s"):format(ph.n, ph.text) end
    for _, r in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
        for _, t in ipairs(p.roles[r] or {}) do
            local mine = r == role
            lines[#lines + 1] = (mine and "|cff40ff40» " or "|cffbbbbbb") .. L[B.ROLE_LABEL[r]] .. ":|r " .. t
        end
    end
    for _, o in ipairs(p.other) do lines[#lines + 1] = o end
    if #p.checks > 0 then
        local done = B.ChecksDone(e)
        local n = 0
        for i in ipairs(p.checks) do if done[i] then n = n + 1 end end
        lines[#lines + 1] = ("|cff999999" .. L["Checkliste: %d von %d abgehakt (Knopf „Checkliste“)"] .. "|r"):format(n, #p.checks)
    end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------
-- Haken der Checkliste (nur lokal, je Notiz und Fassung)
---------------------------------------------------------------------
local function Checks()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.bossChecks) ~= "table" then GuildPrideDB.bossChecks = {} end
    return GuildPrideDB.bossChecks
end
function B.ChecksDone(e)
    local c = Checks()[e.id]
    if type(c) ~= "table" or c.ver ~= e.ver then return {} end
    return c
end
function B.ToggleCheck(e, i)
    local all = Checks()
    local c = all[e.id]
    if type(c) ~= "table" or c.ver ~= e.ver then c = { ver = e.ver }; all[e.id] = c end
    c[i] = (not c[i]) and true or nil
    return c[i] == true
end
-- Haken gelöschter oder unbekannter Notizen entfernen
function B.PruneChecks()
    local db = ns.GuildTable("bossnotes")
    for id in pairs(Checks()) do
        local e = db[id]
        if not e or e.deleted then Checks()[id] = nil end
    end
end

-- Alle offenen Punkte einer Instanz: { { e, i, text, done } }
function B.Checklist(key)
    local out = {}
    for _, e in ipairs(B.For(key)) do
        local done = B.ChecksDone(e)
        for i, t in ipairs(B.Parse(e.text).checks) do out[#out + 1] = { e = e, i = i, text = t, done = done[i] == true } end
    end
    return out
end
function B.ChecklistOpen(key)
    local n = 0
    for _, x in ipairs(B.Checklist(key)) do if not x.done then n = n + 1 end end
    return n
end

---------------------------------------------------------------------
-- Fenster „Checkliste“
---------------------------------------------------------------------
local cwin, ckey
function B.RefreshChecklist()
    if not (cwin and cwin:IsShown()) then return end
    local inst = B.Find(ckey)
    cwin.title:SetText(L["Checkliste"] .. (inst and (": " .. inst.name) or ""))
    local lines, rows = {}, {}
    for _, x in ipairs(B.Checklist(ckey)) do
        lines[#lines + 1] = (x.done and "|cff40ff40[x]|r |cff888888" or "|cffffd100[ ]|r |cffe6e0da") .. x.text .. "|r  |cff777777(" .. x.e.boss .. ")|r"
        rows[#rows + 1] = { click = function() B.ToggleCheck(x.e, x.i); B.RefreshChecklist(); if B.Refresh then B.Refresh() end end }
    end
    cwin.list = rows
    cwin:SetLines(lines)
end
function B.OpenChecklist(key)
    if not cwin then
        cwin = ns.ListWindow({ name = "GuildPrideBossChecklist", title = L["Checkliste"], rows = 12, width = 480,
            sub = L["Vor dem Pull: Klick hakt ab. Die Haken bleiben auf diesem PC."],
            empty = L["Die Boss-Notizen dieser Instanz haben keine Checkliste. Offiziere schreiben Zeilen wie „[ ] Feuerresistenz“."] })
        ns.ClickableRows(cwin, function() return cwin.list end)
        cwin:SetScript("OnShow", function() cwin.offset = 0; B.RefreshChecklist() end)
    end
    ckey = key or B.Here() or ckey
    cwin:Show()
    B.RefreshChecklist()
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN")
ev:SetScript("OnEvent", function() C_Timer.After(90, function() ns.Try(B.PruneChecks) end) end)
