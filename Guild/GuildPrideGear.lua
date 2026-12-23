-- GuildPride: Ausrüstung ansehen (Rechtsklick-Menü › „Ausrüstung ansehen“, /gp ausruestung [Name])
-- Zeigt die aktuell getragene Ausrüstung eines Charakters, je Charakter (auch Twinks):
--   · in Reichweite: live per Inspektion (nichts wird gespeichert oder gesendet)
--   · sonst: der geteilte Stand mit Zeitstempel. Jeder GuildPride-Spieler meldet seine getragene Ausrüstung
--     beim Einloggen und nach Änderungen; wer einen Charakter nicht kennt, fragt kurz nach (GEARQ).
-- Nachrichten:
--   GEAR   Name · Klasse · Stufe · Zeit · Teile ("Platz=ID.Verzauberung,…")   nur für den Absender selbst
--          oder dessen verknüpfte Twinks (gleicher Main laut Charakter-Verknüpfung)
--   GEARQ  Name   Anfrage; der Besitzer (auch von einem Twink aus) antwortet mit dem letzten Stand
-- Das Menü hängt über Menu.ModifyMenu (kein Taint wie bei Eingriffen in UnitPopup); fehlt die API, gibt es
-- den Befehl trotzdem.
local ADDON, ns = ...
local L = ns.L
local SEP = ns.SEP

local G = {}
ns.Gear = G

-- Plätze (Classic-Zählung); Hemd (4) und Wappenrock (19) zählen nicht zur Ausrüstung.
-- { Platz, Name, Platzname des Spiels (leeres Symbol), Seite im Fenster: L links, R rechts, B unten }
G.SLOTS = {
    { 1, "Kopf", "HeadSlot", "L" }, { 2, "Hals", "NeckSlot", "L" }, { 3, "Schulter", "ShoulderSlot", "L" },
    { 15, "Rücken", "BackSlot", "L" }, { 5, "Brust", "ChestSlot", "L" }, { 9, "Handgelenke", "WristSlot", "L" },
    { 10, "Hände", "HandsSlot", "R" }, { 6, "Taille", "WaistSlot", "R" }, { 7, "Beine", "LegsSlot", "R" },
    { 8, "Füße", "FeetSlot", "R" }, { 11, "Ring 1", "Finger0Slot", "R" }, { 12, "Ring 2", "Finger1Slot", "R" },
    { 13, "Schmuck 1", "Trinket0Slot", "R" }, { 14, "Schmuck 2", "Trinket1Slot", "R" },
    { 16, "Haupthand", "MainHandSlot", "B" }, { 17, "Nebenhand", "SecondaryHandSlot", "B" },
    { 18, "Fernkampf", "RangedSlot", "B" },
}
local VALID = {}
for _, s in ipairs(G.SLOTS) do VALID[s[1]] = true end

local MAX_OTHERS = 300          -- fremde Charaktere, die gemerkt werden
local MAX_AGE = 60 * 86400      -- ältere fremde Stände fliegen raus
local ASK_GAP = 20              -- Sekunden zwischen zwei Nachfragen nach demselben Charakter

local function Store()
    if type(GuildPrideDB) ~= "table" then return {} end
    GuildPrideDB.gear = GuildPrideDB.gear or {}
    return GuildPrideDB.gear
end

---------------------------------------------------------------------
-- Lesen und Verpacken
---------------------------------------------------------------------
local function ParseLink(link)
    if type(link) ~= "string" then return nil end
    local id = tonumber(link:match("item:(%d+)"))
    if not id or id <= 0 then return nil end
    return id, tonumber(link:match("item:%d+:(%d+)")) or 0
end

-- { [Platz] = { id, verzauberung } } der getragenen Ausrüstung einer Einheit
local function ReadItems(unit)
    local items, n = {}, 0
    for _, s in ipairs(G.SLOTS) do
        local link = GetInventoryItemLink(unit, s[1])
        if not (ns.IsSecret and ns.IsSecret(link)) then
            local id, ench = ParseLink(link)
            if id then items[s[1]] = { id, ench }; n = n + 1 end
        end
    end
    return items, n
end
G.ReadItems = ReadItems

function G.Encode(items)
    local out = {}
    for _, s in ipairs(G.SLOTS) do
        local it = items[s[1]]
        if it then out[#out + 1] = ("%d=%d.%d"):format(s[1], it[1], it[2] or 0) end
    end
    return table.concat(out, ",")
end

function G.Decode(text)
    local items, n = {}, 0
    for slot, id, ench in tostring(text or ""):gmatch("(%d+)=(%d+)%.(%d+)") do
        slot, id, ench = tonumber(slot), tonumber(id), tonumber(ench)
        if VALID[slot] and id > 0 and id < 10000000 and ench < 100000 and not items[slot] then
            items[slot] = { id, ench }; n = n + 1
        end
    end
    return items, n
end

---------------------------------------------------------------------
-- Eigener Stand
---------------------------------------------------------------------
local lastSent
function G.Snapshot()
    if InCombatLockdown and InCombatLockdown() then return nil, "combat" end
    local items, n = ReadItems("player")
    if n == 0 then return nil end
    local _, class = UnitClass("player")
    local e = { c = type(class) == "string" and class or "", l = UnitLevel("player") or 0,
                t = GetServerTime(), own = true, i = items }
    Store()[ns.Me()] = e
    return e
end

local function Send(full, target)
    local e = Store()[full]
    if not (e and e.own) then return end
    ns.Queue("GEAR", target, full, e.c or "", e.l or 0, e.t or 0, G.Encode(e.i))
end

-- Eigenen Stand lesen und der Gilde melden (beim Einloggen)
function G.Announce()
    local e = G.Snapshot()
    if e and IsInGuild() then lastSent = G.Encode(e.i); Send(ns.Me()) end
end

local pending
local function Changed()
    if pending then return end
    pending = true
    C_Timer.After(30, function()
        pending = nil
        local e, why = G.Snapshot()
        if why == "combat" then Changed() return end
        if not e or not IsInGuild() then return end
        local code = G.Encode(e.i)
        if code ~= lastSent then lastSent = code; Send(ns.Me()) end
    end)
end

-- Neue Mitglieder fragen beim Einloggen alle; wer meldet, bekommt meinen Stand direkt
ns.On("REQ", function(_, sender)
    if sender ~= ns.Me() and Store()[ns.Me()] then Send(ns.Me(), sender) end
end)

---------------------------------------------------------------------
-- Fremder Stand
---------------------------------------------------------------------
local function Prune()
    local s, now, list = Store(), GetServerTime(), {}
    for name, e in pairs(s) do
        if not e.own then
            if (e.t or 0) < now - MAX_AGE then s[name] = nil else list[#list + 1] = name end
        end
    end
    if #list > MAX_OTHERS then
        table.sort(list, function(a, b) return (s[a].t or 0) > (s[b].t or 0) end)
        for i = MAX_OTHERS + 1, #list do s[list[i]] = nil end
    end
end

ns.On("GEAR", function(payload, sender)
    if sender == ns.Me() or not ns.IsGuildMember(sender) then return end
    local name, class, level, t, code = strsplit(SEP, payload)
    name = ns.Normalize(ns.Clean(name or "", 60) )
    if not name or name == "" or name == ns.Me() then return end
    -- nur für sich selbst oder verknüpfte Twinks (gleicher Main)
    if name ~= sender and ns.MainOf(name) ~= ns.MainOf(sender) then return end
    local s = Store()
    local cur = s[name]
    if cur and cur.own then return end
    local stamp = ns.Stamp(t)
    if stamp == 0 then stamp = GetServerTime() end
    if cur and (cur.t or 0) >= stamp then return end
    local items, n = G.Decode(code)
    if n == 0 then return end
    class = tostring(class or "")
    if not class:match("^%u+$") or #class > 16 then class = "" end
    s[name] = { c = class, l = ns.Num(level, 0, 200) or 0, t = stamp, i = items }
    if G.OnData then G.OnData(name) end
end)

ns.On("GEARQ", function(payload, sender)
    if sender == ns.Me() or not ns.IsGuildMember(sender) then return end
    local name = ns.Normalize(ns.Clean(payload or "", 60))
    local e = name and Store()[name]
    if e and e.own then Send(name, sender) end
end)

local askedAt = {}
function G.Ask(full)
    local now = GetTime()
    if askedAt[full] and now - askedAt[full] < ASK_GAP then return false end
    askedAt[full] = now
    if not IsInGuild() then return false end
    ns.Queue("GEARQ", nil, full)
    return true
end

---------------------------------------------------------------------
-- Ansicht
---------------------------------------------------------------------
local win, cur   -- cur = { name, unit, live = { items, t } }

local function ItemInfo(id)
    local name, _, quality
    if C_Item and C_Item.GetItemInfo then name, _, quality = C_Item.GetItemInfo(id) end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return name, quality
end

-- Was gezeigt wird: live (Inspektion) vor gemerktem Stand
function G.Source(full)
    if cur and cur.name == full and cur.live then return cur.live.items, cur.live.t, true end
    local e = Store()[full]
    if e then return e.i, e.t, false, e end
end

-- Je Platz (Reihenfolge G.SLOTS): { id, ench, link, quality }, leerer Platz = {}; nil ohne Daten
function G.Slots(full)
    local items = G.Source(full)
    if not items then return nil end
    local out = {}
    for i, s in ipairs(G.SLOTS) do
        local it = items[s[1]]
        if it then
            local _, q = ItemInfo(it[1])
            local ench = it[2] or 0
            out[i] = { id = it[1], ench = ench, quality = q,
                       link = ench > 0 and ("item:%d:%d"):format(it[1], ench) or ("item:%d"):format(it[1]) }
        else
            out[i] = {}
        end
    end
    return out
end

local function Status(full)
    local items, t, live, e = G.Source(full)
    if live then return L["Live angesehen – in Reichweite."] end
    if items then
        local who = e and e.own and L["eigener Charakter"] or L["geteilt"]
        return (L["Stand vom %s (%s)"]):format(ns.FormatDate and ns.FormatDate(t, "short") or tostring(t), who)
    end
    return L["Noch keine Daten – ich frage die Gilde. Der Charakter muss GuildPride haben und online sein."]
end

---------------------------------------------------------------------
-- Fenster wie beim Betrachten: Plätze links und rechts, Waffen unten, Figur in der Mitte
---------------------------------------------------------------------
local WIDTH, SIZE, STEP, TOP = 380, 36, 40, -60

local function ItemIcon(id)
    local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return f and f(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function EmptyIcon(slotName)
    local ok, _, tex = pcall(GetInventorySlotInfo, slotName)
    return ok and tex or "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
end

local function SlotButton(parent, s)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(SIZE, SIZE)
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    -- kleines grünes Quadrat: verzaubert
    b.ench = b:CreateTexture(nil, "OVERLAY")
    b.ench:SetSize(7, 7); b.ench:SetPoint("BOTTOMRIGHT", -3, 3)
    b.ench:SetColorTexture(0.25, 1, 0.25)
    b.empty = EmptyIcon(s[3])
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then GameTooltip:SetHyperlink(self.link) else GameTooltip:SetText(L[s[2]]) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function PaintSlot(b, it)
    b.link = it and it.link or nil
    local c = it and it.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
    if type(c) == "table" and type(c.r) == "number" then
        b.border:SetColorTexture(c.r, c.g, c.b, 1)
    else
        b.border:SetColorTexture(0.3, 0.3, 0.3, 1)
    end
    b.icon:SetTexture(it and it.id and ItemIcon(it.id) or b.empty)
    b.ench:SetShown(it ~= nil and (it.ench or 0) > 0)
end

-- Figur nur, wenn das Spiel den Charakter gerade sieht
local function PaintModel()
    local unit = cur.name == ns.Me() and "player" or cur.unit
    local shown = false
    if unit and UnitExists and UnitExists(unit) and (not UnitIsVisible or UnitIsVisible(unit)) then
        shown = pcall(win.model.SetUnit, win.model, unit)
    end
    win.model:SetShown(shown)
    win.noModel:SetShown(not shown)
end

function G.Refresh()
    if not (win and win:IsShown() and cur) then return end
    local slots = G.Slots(cur.name)
    for i = 1, #G.SLOTS do PaintSlot(win.slots[i], slots and slots[i]) end
    local e = Store()[cur.name]
    local classFile = (e and e.c) ~= "" and e and e.c or nil
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    local nm = Ambiguate(cur.name, "none")
    win.title:SetText(color and ("|c" .. (type(color.colorStr) == "string" and color.colorStr or "ffffffff") .. nm .. "|r") or nm)
    local lvl = e and e.l and e.l > 0 and (" · " .. (L["Stufe %d"]):format(e.l)) or ""
    win.sub:SetText(Status(cur.name) .. lvl)
    PaintModel()
end

local function Build()
    local height = -TOP + 8 * STEP + STEP + 42
    win = ns.Kit.Window({ name = "GuildPrideGear", title = L["Ausrüstung"], width = WIDTH, height = height })
    win.slots = {}
    local nL, nR, nB = 0, 0, 0
    for i, s in ipairs(G.SLOTS) do
        local b = SlotButton(win, s)
        if s[4] == "L" then
            b:SetPoint("TOPLEFT", 16, TOP - nL * STEP); nL = nL + 1
        elseif s[4] == "R" then
            b:SetPoint("TOPRIGHT", -16, TOP - nR * STEP); nR = nR + 1
        else
            b:SetPoint("TOP", (nB - 1) * STEP, TOP - 8 * STEP); nB = nB + 1
        end
        win.slots[i] = b
    end
    win.model = CreateFrame("DressUpModel", nil, win)
    win.model:SetPoint("TOPLEFT", 60, TOP)
    win.model:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", -60, TOP - 8 * STEP + 4)
    win.noModel = win:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
    win.noModel:SetPoint("LEFT", win, "TOPLEFT", 66, TOP - 4 * STEP)
    win.noModel:SetPoint("RIGHT", win, "TOPRIGHT", -66, TOP - 4 * STEP)
    win.noModel:SetText(L["Figur nur in Sichtweite."])
    win.again = ns.WinButton(win, L["Aktualisieren"], 130, nil, 16, TOP - 9 * STEP - 6)
    win.again:SetScript("OnClick", function() if cur then G.Show(cur.name, cur.unit, true) end end)
    win:SetScript("OnShow", function() G.Refresh() end)
end

-- Ist der Charakter gerade als Einheit greifbar (Ziel, Fokus, Gruppe, Raid …)?
-- Im Schlachtfeld sind Angaben zu Einheiten geschützt: erst prüfen, dann vergleichen
local function IsPlayer(unit)
    local v = UnitIsPlayer(unit)
    return not ns.IsSecret(v) and v and true or false
end

local function SameGUID(unit, guid)
    local x = UnitGUID(unit)
    return not ns.AnySecret(x, guid) and x == guid
end

function G.FindUnit(full)
    if not UnitExists then return nil end
    local units = { "target", "focus", "mouseover" }
    for i = 1, 4 do units[#units + 1] = "party" .. i end
    for i = 1, 40 do units[#units + 1] = "raid" .. i end
    for _, u in ipairs(units) do
        if UnitExists(u) == true and IsPlayer(u) and G.ContextName({ unit = u }) == full then return u end
    end
end

-- Live-Inspektion: nur wenn die Einheit noch da und in Reichweite ist
local function TryInspect(unit)
    if not unit or not UnitExists or not UnitExists(unit) or not IsPlayer(unit) then return false end
    if not (CanInspect and CanInspect(unit)) then return false end
    if CheckInteractDistance and not CheckInteractDistance(unit, 1) then return false end
    -- Blizzards Betrachten-Fenster zeigt jemand anderen: dessen Daten nicht wegnehmen
    local blizz = InspectFrame
    if blizz and blizz:IsShown() == true and blizz.unit and not SameGUID(blizz.unit, UnitGUID(unit)) then return false end
    return pcall(NotifyInspect, unit)
end

function G.Show(full, unit, refresh)
    if ns.IsSecret(full) then return end
    full = ns.Normalize(full or "")
    if not full or full == "" then return end
    if unit and not (UnitExists(unit) and G.ContextName({ unit = unit }) == full) then unit = nil end
    unit = unit or G.FindUnit(full)
    cur = { name = full, unit = unit }
    if full == ns.Me() then G.Snapshot() end
    if not win then Build() end
    win:Show()
    local started = (full ~= ns.Me()) and TryInspect(unit)
    if not started and full ~= ns.Me() then G.Ask(full) end
    G.Refresh()
end

G.OnData = function(name) if cur and cur.name == name then G.Refresh() end end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_EQUIPMENT_CHANGED", "INSPECT_READY", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED" }) do
    pcall(f.RegisterEvent, f, e)
end
local refreshSoon
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        Prune()
        C_Timer.After(25, G.Announce)
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_REGEN_ENABLED" then
        if event == "PLAYER_EQUIPMENT_CHANGED" or lastSent then Changed() end
    elseif event == "INSPECT_READY" then
        -- arg1 = GUID des inspizierten Spielers
        if not (cur and cur.unit and UnitExists(cur.unit) and not ns.IsSecret(arg1) and SameGUID(cur.unit, arg1)) then return end
        local items, n = ReadItems(cur.unit)
        if n > 0 then cur.live = { items = items, t = GetServerTime() } end
        -- kein ClearInspectPlayer: sonst verliert das normale Betrachten-Fenster seine Ausrüstung
        G.Refresh()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if win and win:IsShown() and not refreshSoon then
            refreshSoon = true
            C_Timer.After(0.5, function() refreshSoon = nil; G.Refresh() end)
        end
    end
end)

---------------------------------------------------------------------
-- Rechtsklick-Menü
---------------------------------------------------------------------
local TAGS = {
    "MENU_UNIT_PLAYER", "MENU_UNIT_SELF", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_ENEMY_PLAYER",
    "MENU_UNIT_FRIEND", "MENU_UNIT_FRIEND_OFFLINE", "MENU_UNIT_GUILD", "MENU_UNIT_GUILD_OFFLINE",
    "MENU_UNIT_CHAT_ROSTER", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS",
    "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_COMMUNITIES_MEMBER",
}

-- Name-Realm aus den Daten des Menüs (Name und Server, sonst die Einheit)
function G.ContextName(ctx)
    if type(ctx) ~= "table" then return nil end
    local name, server, unit = ctx.name, ctx.server, ctx.unit
    if unit and UnitExists and UnitExists(unit) then
        if not IsPlayer(unit) then return nil end
        if not ns.IsSecret(name) and (not name or name == "") then name, server = UnitName(unit) end
    end
    if ns.AnySecret(name, server) then return nil end
    if type(name) ~= "string" or name == "" then return nil end
    if type(server) == "string" and server ~= "" and not name:find("-", 1, true) then name = name .. "-" .. server end
    -- Leerzeichen nur im Server entfernen: In Forever steht eines zwischen Vor- und Nachname
    local who, realm = name:match("^([^%-]+)%-(.+)$")
    if who then name = who .. "-" .. realm:gsub("%s", "") end
    return ns.Normalize(strtrim(name))
end

local hooked
local function HookMenus()
    if hooked or not (Menu and Menu.ModifyMenu) then return end
    hooked = true
    for _, tag in ipairs(TAGS) do
        pcall(Menu.ModifyMenu, tag, function(_, root, ctx)
            local full = G.ContextName(ctx)
            if not full then return end
            local unit = ctx.unit
            root:CreateButton(L["Ausrüstung ansehen"], function() G.Show(full, unit) end)
        end)
    end
end
HookMenus()
if not hooked then
    local h = CreateFrame("Frame")
    h:RegisterEvent("PLAYER_LOGIN")
    h:SetScript("OnEvent", HookMenus)
end

ns.Command({ "ausruestung", "ausrüstung", "gear" }, function(arg)
    arg = strtrim(arg or "")
    if arg ~= "" then G.Show(arg) return end
    -- ohne Namen: das Ziel (live, wenn in Reichweite), sonst man selbst
    if UnitExists("target") and IsPlayer("target") then
        G.Show(GetUnitName("target", true), "target")
    else
        G.Show(ns.Me())
    end
end)
