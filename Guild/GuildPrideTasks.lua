-- GuildPride: Gilden-Aufgabenbrett (/gp aufgaben; Schalter guildTasks)
-- Offiziere legen Aufgaben an (Titel, Beschreibung, Frist, Zahl der Helfer), Mitglieder übernehmen sie und
-- melden sie fertig; abgehakt wird eine Aufgabe nur von einem Offizier. Nichts passiert von selbst: keine Post,
-- kein Gold, kein Loot – das Brett ist eine Absprache.
--   TKO  id · ver · autor · zustand (0 offen, 1 erledigt, 2 gelöscht) · frist (Unix-Zeit, 0 = keine) · plätze (0 = beliebig)
--        · titel · text                                                          (nur Offiziere)
--   TKC  id · ver · zustand (1 übernommen, 2 fertig gemeldet, 0 zurückgezogen)   (nur für sich selbst)
--   TKQ  stand   Anfrage nach dem Einloggen (wie Boss-Notizen und Materialliste; eigene Zusagen immer)
-- Von Offizieren sofort, über andere Mitglieder erst bei zwei gleichen Meldungen. Ältere GuildPride-Versionen
-- kennen die Nachrichten nicht und übergehen sie.
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP

local T = {}
ns.Tasks = T
T.MAX_TASKS, T.TITLE_MAX, T.TEXT_MAX, T.MAX_SLOTS = 40, 60, 300, 40
local DAY = 86400
T.KEEP_DONE = 14 * DAY   -- erledigte Aufgaben stehen noch zwei Wochen da
local STATE = { [0] = "open", [1] = "done", [2] = "deleted" }
local STATE_N = { open = 0, done = 1, deleted = 2 }
local CLAIM = { [0] = "drop", [1] = "take", [2] = "done" }
local CLAIM_N = { drop = 0, take = 1, done = 2 }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function T.Wanted() return Opt("guildTasks") and (not ns.TierAllows or ns.TierAllows("guild")) end
local function DB() return ns.GuildTable("tasks") end           -- [id] = { id, ver, author, state, due, slots, title, text, deleted }
local function Claims() return ns.GuildTable("taskClaims") end  -- [id] = { [Name] = { s, ver } }
local function Me() return ns.Me() end
local function Now() return GetServerTime() end
local function CanManage() return CanEditMOTD and CanEditMOTD() and true or false end
T.CanManage = CanManage
local function Clean(s, max) return strtrim((tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%c|]", " "))):sub(1, max) end
local function Int(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or v % 1 ~= 0 or v < lo or v > hi then return nil end
    return v
end
local function Changed()
    if T.Refresh then T.Refresh() end
    if ns.Intel and ns.Intel.Touch then ns.Intel.Touch() end
end

local function Count()
    local n = 0
    for _, t in pairs(DB()) do if not t.deleted then n = n + 1 end end
    return n
end

---------------------------------------------------------------------
-- Senden / Anwenden
---------------------------------------------------------------------
local function SendTask(t, target)
    ns.Queue("TKO", target, t.id, t.ver, t.author, STATE_N[t.state] or 0, t.due or 0, t.slots or 0, t.title, t.text or "")
end
local function SendClaim(id, target)
    local c = Claims()[id] and Claims()[id][Me()]
    if c then ns.Queue("TKC", target, id, c.ver, CLAIM_N[c.s] or 0) end
end

function T.Apply(id, ver, author, state, due, slots, title, text)
    local t = DB()[id]
    if t and ver <= t.ver then return false end
    if not t and (state == "deleted" or Count() >= T.MAX_TASKS) then return false end
    DB()[id] = { id = id, ver = ver, author = author, state = state, deleted = state == "deleted" or nil,
                 due = due and due > 0 and due or nil, slots = slots and slots > 0 and slots or nil, title = title, text = text ~= "" and text or nil }
    if state == "deleted" then Claims()[id] = nil end
    Changed()
    return true
end
function T.ApplyClaim(id, name, ver, s)
    local t = DB()[id]
    if not t or t.deleted or not CLAIM_N[s] then return false end
    local c = Claims()[id]
    if type(c) ~= "table" then c = {}; Claims()[id] = c end
    if c[name] and ver <= c[name].ver then return false end
    c[name] = { s = s, ver = ver }
    Changed()
    return true
end

ns.On("TKO", function(payload, sender)
    if sender == Me() then return end
    ns.SyncHeard("TKO", sender)
    local a = { strsplit(SEP, payload) }
    local id, ver, author = Clean(a[1], 80), ns.Stamp(a[2]), Clean(a[3], 60)
    local state = STATE[Int(a[4], 0, 2) or -1]
    local due, slots = Int(a[5], 0, 2 ^ 31), Int(a[6], 0, T.MAX_SLOTS)
    local title, text = Clean(a[7], T.TITLE_MAX), Clean(a[8], T.TEXT_MAX)
    if ver == 0 or not state or not due or not slots or title == "" or author == "" then return end
    if id:match("^(.+)%-%d+%-%d+$") ~= author or not ns.IsOfficerName(author) then return end
    if not ns.IsOfficerName(sender) and not ns.Confirmed("TKO\030" .. payload, sender) then return end
    T.Apply(id, ver, author, state, due, slots, title, text)
end)
ns.On("TKC", function(payload, sender)
    -- Zusagen gelten nur direkt vom Spieler selbst, nie weitergeleitet
    if ns.Forwarded or sender == Me() or not ns.IsGuildMember(sender) then return end
    local id, ver, s = strsplit(SEP, payload)
    ver, s = ns.Stamp(ver), CLAIM[Int(s, 0, 2) or -1]
    if ver == 0 or not s then return end
    T.ApplyClaim(Clean(id, 80), sender, ver, s)
end)
ns.On("TKQ", function(payload, sender)
    if sender == Me() then return end
    if payload ~= ns.SyncHash(DB()) then
        ns.SyncAnswer("TKO", function() for _, t in pairs(DB()) do SendTask(t, sender) end end)
    end
    C_Timer.After(20, function()
        ns.AnswerSoon("TKC", function()
            for id, t in pairs(DB()) do if not t.deleted then SendClaim(id, "@CHANNEL") end end
        end)
    end)
end)

---------------------------------------------------------------------
-- Aktionen
---------------------------------------------------------------------
-- Neue Aufgabe (nur Offiziere): Titel, Beschreibung, Frist in Tagen (0/nil = keine), Plätze (0/nil = beliebig)
function T.Add(title, text, days, slots, now)
    title, text = Clean(title, T.TITLE_MAX), Clean(text, T.TEXT_MAX)
    days, slots = tonumber(days) or 0, Int(tonumber(slots) or 0, 0, T.MAX_SLOTS)
    now = now or Now()
    if not CanManage() or title == "" or not slots or days < 0 or days > 365 then return false end
    local id = Me() .. "-" .. now .. "-" .. math.random(1000, 9999)
    local due = days > 0 and math.floor(now + days * DAY) or 0
    if not T.Apply(id, now, Me(), "open", due, slots, title, text) then return false end
    SendTask(DB()[id])
    return true, id
end
-- Zustand ändern (nur Offiziere): "open", "done", "deleted"
function T.SetState(id, state)
    local t = DB()[id]
    if not CanManage() or not t or not STATE_N[state] or t.deleted then return false end
    if not T.Apply(id, math.max(Now(), t.ver + 1), t.author, state, t.due or 0, t.slots or 0, t.title, t.text or "") then return false end
    SendTask(DB()[id])
    return true
end
-- Eigene Zusage: "take", "done" (fertig gemeldet), "drop" (zurückgezogen)
function T.Claim(id, s)
    local t = DB()[id]
    if not t or t.state ~= "open" or not CLAIM_N[s] then return false end
    local old = Claims()[id] and Claims()[id][Me()]
    if s == "take" and not (old and old.s ~= "drop") then
        local free = T.Free(id)
        if free and free <= 0 then return false, L["Alle Plätze sind schon vergeben."] end
    end
    if not T.ApplyClaim(id, Me(), math.max(Now(), ((old and old.ver) or 0) + 1), s) then return false end
    SendClaim(id)
    return true
end

-- Wer hat übernommen (nur aktuelle Gildenmitglieder und ich): { { name, s } }
function T.Helpers(id)
    local out = {}
    for name, c in pairs(Claims()[id] or {}) do
        if type(c) == "table" and c.s ~= "drop" and (name == Me() or ns.IsGuildMember(name)) then out[#out + 1] = { name = name, s = c.s } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
-- Freie Plätze oder nil (beliebig viele)
function T.Free(id)
    local t = DB()[id]
    if not t or not t.slots then return nil end
    return t.slots - #T.Helpers(id)
end
function T.Mine(id)
    local c = Claims()[id] and Claims()[id][Me()]
    return c and c.s ~= "drop" and c.s or nil
end

-- Sichtbare Aufgaben: offene nach Frist, dann erledigte der letzten zwei Wochen
function T.List(now)
    now = now or Now()
    local list = {}
    for id, t in pairs(DB()) do
        if not t.deleted and (t.state == "open" or (tonumber(t.ver) or 0) >= now - T.KEEP_DONE) then
            local helpers = T.Helpers(id)
            local reported = 0
            for _, h in ipairs(helpers) do if h.s == "done" then reported = reported + 1 end end
            list[#list + 1] = { id = id, t = t, helpers = helpers, mine = T.Mine(id), free = T.Free(id), reported = reported,
                                overdue = t.state == "open" and t.due and t.due < now or false }
        end
    end
    table.sort(list, function(a, b)
        if (a.t.state == "open") ~= (b.t.state == "open") then return a.t.state == "open" end
        local da, db = a.t.due or math.huge, b.t.due or math.huge
        if da ~= db then return da < db end
        return a.id < b.id
    end)
    return list
end

---------------------------------------------------------------------
-- Fenster (/gp aufgaben)
---------------------------------------------------------------------
local win
local function Short(n) return Ambiguate(tostring(n), "guild") end
local CLAIM_TEXT = { take = "übernommen", done = "fertig gemeldet" }

local function Selected()
    for _, x in ipairs(win.items or {}) do if x.id == win.selected then return x end end
end

function T.Refresh()
    if not (win and win:IsShown()) then return end
    local now = Now()
    win.items = T.List(now)
    local lines = {}
    for _, x in ipairs(win.items) do
        local t = x.t
        local names = {}
        for i, h in ipairs(x.helpers) do
            if i > 4 then names[#names + 1] = "…"; break end
            names[#names + 1] = Short(h.name) .. (h.s == "done" and " ✓" or "")
        end
        local due = t.due and ((x.overdue and "|cffff6060" or "|cff999999") .. ns.FormatDay(t.due) .. "|r  ") or ""
        local color = t.state == "done" and "|cff40ff40" or (x.id == win.selected and "|cffffd100" or "|cffe6e0da")
        local slots = t.slots and (" |cff999999(" .. (L["%d/%d Plätze"]):format(#x.helpers, t.slots) .. ")|r") or ""
        lines[#lines + 1] = due .. color .. t.title .. "|r" .. slots .. (#names > 0 and ("  |cff999999" .. table.concat(names, ", ") .. "|r") or "")
    end
    win:SetLines(lines)
    local x = win.selected and Selected()
    if x then
        local t = x.t
        local parts = { "|cffffd100" .. t.title .. "|r" }
        if t.text then parts[#parts + 1] = t.text end
        parts[#parts + 1] = "|cff888888" .. (L["von %s"]):format(Short(t.author))
            .. (t.due and (" · " .. (L["bis %s"]):format(ns.FormatDate(t.due, "short"))) or "")
            .. (x.mine and (" · " .. L["du: "] .. L[CLAIM_TEXT[x.mine]]) or "") .. "|r"
        win.body:SetText(table.concat(parts, "\n"))
    else
        win.body:SetText("")
    end
    local mine = x and x.mine
    win.take:SetEnabled(x ~= nil and x.t.state == "open" and not mine)
    win.done:SetEnabled(mine == "take")
    win.drop:SetEnabled(mine ~= nil and x.t.state == "open")
    for _, f in ipairs(win.officer) do f:SetShown(CanManage()) end
end

local function Build()
    win = ns.ListWindow({ name = "GuildPrideTasks", title = L["Aufgabenbrett der Gilde"], rows = 10, width = 580, extra = 130,
        sub = L["Aufgabe wählen und übernehmen. Fertig gemeldet hakt ein Offizier ab. Es passiert nichts von selbst."],
        empty = L["Gerade gibt es keine Aufgaben."] })
    win.officer = {}
    for i, row in ipairs(win.rows) do
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function()
            local x = win.items and win.items[i + win.offset]
            if x then win.selected = x.id; T.Refresh() end
        end)
    end
    win.body = win:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    win.body:SetPoint("TOPLEFT", 14, win.bottomY); win.body:SetWidth(550)
    win.body:SetJustifyH("LEFT"); win.body:SetJustifyV("TOP")
    local function Button(label, w, x, y, fn, officer)
        local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        if ns.SkinButton then ns.SkinButton(b) end
        b:SetSize(w, 22); b:SetPoint("BOTTOMLEFT", x, y); b:SetText(label)
        b:SetScript("OnClick", fn)
        if officer then win.officer[#win.officer + 1] = b end
        return b
    end
    local function Do(s)
        return function()
            local ok, err = T.Claim(win.selected or "", s)
            if not ok and err then ns.Print(err) end
            T.Refresh()
        end
    end
    win.take = Button(L["Ich übernehme"], 130, 14, 44, Do("take"))
    win.done = Button(L["Fertig melden"], 120, 150, 44, Do("done"))
    win.drop = Button(L["Zurückziehen"], 110, 276, 44, Do("drop"))
    Button(L["Neue Aufgabe …"], 130, 14, 14, function()
        ns.AskLine(L["Titel; Beschreibung; Frist in Tagen; Plätze (nur der Titel ist Pflicht)"], "", function(text)
            local title, desc, days, slots = strsplit(";", text)
            local ok = T.Add(title, desc, days and tonumber(strtrim(days)), slots and tonumber(strtrim(slots)))
            if not ok then ns.Print(L["Aufgabe nicht angelegt: Titel fehlt, Frist oder Plätze ungültig, oder schon 40 Aufgaben."]) end
            T.Refresh()
        end)
    end, true)
    Button(L["Abhaken"], 90, 150, 14, function() local x = Selected(); if x then T.SetState(x.id, x.t.state == "done" and "open" or "done") end end, true)
    Button(L["Löschen"], 90, 246, 14, function() local x = Selected(); if x and T.SetState(x.id, "deleted") then win.selected = nil end end, true)
    win:SetScript("OnShow", function() win.offset = 0; T.Refresh() end)
end

function T.Open(on, id)
    if not T.Wanted() then ns.Print(L["Das Aufgabenbrett ist aus (Einstellungen › Gilde)."]); return end
    if not win then Build() end
    if id then win.selected = id end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then T.Refresh() end
end
T.Window = function() return win end

---------------------------------------------------------------------
-- Übersicht „Mein Fortschritt“
---------------------------------------------------------------------
if ns.Widgets then
    ns.Widgets.Register({ key = "tasks", order = 25, label = L["Aufgabenbrett"], wanted = T.Wanted,
        row = function(now)
            local mine, open = 0, 0
            for _, x in ipairs(T.List(now)) do
                if x.t.state == "open" then
                    open = open + 1
                    if x.mine == "take" then mine = mine + 1 end
                end
            end
            if open == 0 then return nil end
            return { text = (L["Aufgabenbrett: %d offen"]):format(open), sub = mine > 0 and (L["%d davon hast du übernommen"]):format(mine) or nil,
                     click = function() T.Open(true) end }
        end })
end

---------------------------------------------------------------------
-- Abgleich nach dem Einloggen
---------------------------------------------------------------------
local ev, asked = CreateFrame("Frame"), false
ns.RegisterEvents(ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
    if asked then return end
    asked = true
    C_Timer.After(52 + math.random() * 30, function()
        if not IsInGuild() or not T.Wanted() then return end
        ns.PruneDeleted(DB())
        ns.Queue("TKQ", nil, ns.SyncHash(DB()))
    end)
end)

ns.Command({ "aufgaben", "tasks", "aufgabenbrett" }, function() T.Open() end)
