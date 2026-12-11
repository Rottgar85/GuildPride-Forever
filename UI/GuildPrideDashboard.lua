-- GuildPride: Gilden-Dashboard auf der Übersicht (Schalter guildDashboard, ab Werk an)
-- Die drei Kacheln oben auf der Übersicht (UI/GuildPrideUI.lua) zeigen die wichtigsten Zahlen der Woche
-- und führen per Klick zur passenden Seite:
--   1  Mitglieder online                                   → Gilde & Chat
--   2  nächstes Event; „offen“ = Events der nächsten 7 Tage ohne deine Antwort → Events
--   3  Wochenziel (Guild/GuildPrideGoals.lua, Guild/GuildPrideWeekly.lua)        → Ziele
-- Kein eigenes Fenster und keine neue Zeile: dieselben Kacheln, nur mit anderen Zahlen. Aus (oder
-- Wochenziele aus): die Kacheln wie früher (Meilensteine diese Woche), nicht klickbar.
local ADDON, ns = ...
local L = ns.L

local D = {}
ns.Dashboard = D

local WEEK = 7 * 86400
local TIP_EVENTS = 3

function D.Wanted() return type(GuildPrideDB) == "table" and GuildPrideDB.guildDashboard ~= false end

-- Text auf n Zeichen kürzen, ohne ein UTF-8-Zeichen zu zerschneiden
local function Short(s, n)
    s = tostring(s or "")
    local out, i = {}, 0
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        i = i + 1
        if i > n then return table.concat(out) .. "…" end
        out[i] = ch
    end
    return s
end
D.Short = Short

---------------------------------------------------------------------
-- Inhalte (ohne Fenster prüfbar): { value, label, key (Reiter), tip = { Zeilen } }
---------------------------------------------------------------------
function D.Members()
    local total, online = GetNumGuildMembers()
    return { value = ("%d / %d"):format(tonumber(online) or 0, tonumber(total) or 0), label = L["MITGLIEDER ONLINE"], key = "members",
        tip = { L["Mitglieder online"], L["Klick: Mitgliederliste"] } }
end

function D.Events(now)
    now = now or GetServerTime()
    local me = ns.Me()
    local nextE, open, soon = nil, 0, {}
    for _, e in pairs(ns.GuildTable("events")) do
        if type(e) == "table" and type(e.title) == "string" and not e.deleted and type(e.t) == "number" and e.t > now then
            if not nextE or e.t < nextE.t then nextE = e end
            if e.t <= now + WEEK then
                soon[#soon + 1] = e
                local s = type(e.signups) == "table" and e.signups[me]
                if not (type(s) == "table" and s.s) then open = open + 1 end
            end
        end
    end
    table.sort(soon, function(a, b) return a.t < b.t end)
    local label = nextE and (L["NÄCHSTES EVENT: "] .. Short(nextE.title, 16):upper()) or L["NÄCHSTES EVENT"]
    if open > 0 then label = label .. "  ·  " .. (L["%d OFFEN"]):format(open) end
    local tip = { L["Events der nächsten 7 Tage"] }
    for i = 1, math.min(TIP_EVENTS, #soon) do
        local e = soon[i]
        local s = type(e.signups) == "table" and e.signups[me]
        local answered = type(s) == "table" and s.s
        tip[#tip + 1] = ("%s  %s  %s"):format(ns.FormatDate(e.t, "short"), Short(e.title, 30),
            answered and ("|cff40ff40" .. L["beantwortet"] .. "|r") or ("|cffff9040" .. L["noch offen"] .. "|r"))
    end
    if #soon == 0 then tip[#tip + 1] = "|cff888888" .. L["keine"] .. "|r" end
    tip[#tip + 1] = L["Klick: Events"]
    return { value = nextE and ns.FormatDate(nextE.t, "short") or "–", label = label, key = "30", tip = tip, open = open, count = #soon }
end

-- Wochenziel: das erste offene Wochenziel der Gildenleitung (sonst die Vorgabe); nil = Wochenziele aus
function D.Weekly()
    local G, W = ns.Goals, ns.Weekly
    if not (W and W.Wanted and W.Wanted() and G and G.List and G.IsWeekly and G.Progress) then return nil end
    local goal
    for _, g in ipairs(G.List()) do
        if G.IsWeekly(g) then goal = g; break end
    end
    if not goal or (tonumber(goal.target) or 0) <= 0 then return nil end
    local p = G.Progress(goal)
    local pct = math.floor(p / goal.target * 100 + 0.5)
    local tip = { goal.title or "", G.Describe and G.Describe(goal) or "" }
    local note = G.WeekNote and G.WeekNote(goal) or ""
    if note ~= "" then tip[#tip + 1] = note end
    if W.MineText then tip[#tip + 1] = W.MineText() end
    tip[#tip + 1] = L["Klick: Ziele"]
    return { value = ("%d / %d"):format(p, goal.target), label = L["WOCHENZIEL: "] .. Short(goal.title, 14):upper() .. (" (%d %%)"):format(pct),
        key = "65", tip = tip, pct = pct }
end

---------------------------------------------------------------------
-- Kacheln
---------------------------------------------------------------------
function D.Open(key)
    if key == "members" then
        if ns.MembersPage and ns.OpenTab then GuildPrideDB.listView = true; ns.OpenTab(ns.MembersPage); return true end
        return false
    end
    local tabs = ns.UIParts and ns.UIParts.tabs
    if not (tabs and ns.OpenTab) then return false end
    for id, t in pairs(tabs) do
        if type(t) == "table" and t.key == key then ns.OpenTab({ tabId = id }); return true end
    end
    return false
end

-- Zustand je Kachel hier, nicht als Feld am Blizzard-Frame: { hover = Textur, info = Inhalt oder nil }
local state = setmetatable({}, { __mode = "k" })
function D.Info(tile) local s = state[tile]; return s and s.info end

local function Hook(tile)
    if state[tile] then return state[tile] end
    local s = {}
    state[tile] = s
    s.hover = tile:CreateTexture(nil, "ARTWORK")
    s.hover:SetAllPoints()
    s.hover:SetColorTexture(1, 0.82, 0.4, 0.08)
    s.hover:Hide()
    -- längere Beschriftungen nicht über die Kachel hinaus (einzeilig)
    tile.label:SetWidth(180)
    if tile.label.SetWordWrap then tile.label:SetWordWrap(false) end
    tile:SetScript("OnEnter", function(self)
        local info = s.info
        if not info then return end
        s.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        for i, line in ipairs(info.tip or {}) do
            if i == 1 then GameTooltip:AddLine(line, 1, 0.82, 0) else GameTooltip:AddLine(line, 1, 1, 1, true) end
        end
        GameTooltip:Show()
    end)
    tile:SetScript("OnLeave", function() s.hover:Hide(); GameTooltip:Hide() end)
    tile:SetScript("OnMouseUp", function(_, button)
        local info = s.info
        if info and button == "LeftButton" then D.Open(info.key) end
    end)
    return s
end

local function Set(tile, info)
    local s = info and Hook(tile) or state[tile]
    if not s then return end   -- nie angefasst: bleibt, wie die Übersicht sie gebaut hat
    s.info = info
    if info then
        tile.value:SetText(info.value)
        tile.label:SetText(info.label)
    else
        s.hover:Hide()
    end
    tile:EnableMouse(info ~= nil)
end

-- Nach dem Auffrischen der Übersicht: Kacheln füllen (aus: nur die dritte Beschriftung zurück)
function D.Apply(page)
    local tiles = page and page.tiles
    if not tiles or not tiles[3] then return end
    if not D.Wanted() then
        for _, t in ipairs(tiles) do Set(t, nil) end
        tiles[3].label:SetText(L["MEILENSTEINE DIESE WOCHE"])
        return
    end
    Set(tiles[1], D.Members())
    Set(tiles[2], D.Events())
    local week = D.Weekly()
    Set(tiles[3], week)
    if not week then tiles[3].label:SetText(L["MEILENSTEINE DIESE WOCHE"]) end
end

local page = ns.OverviewPage
if page and type(page.Refresh) == "function" and page.tiles then
    local orig = page.Refresh
    page.Refresh = function(self, ...)
        orig(self, ...)
        ns.Try(D.Apply, self)
    end
end
