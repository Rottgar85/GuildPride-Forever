-- GuildPride: Reiter „Questbuch“ – Questketten je Gebiet mit Haken und eigener To-Do-Liste (/gp questbuch)
-- Logik und Daten: GuildPrideQuestBook.lua. Links die Gebiete, rechts die Ketten und Quests.
-- Haken links = erledigt (vom Spiel oder von dir), Zettel rechts = auf meine Liste.
local _, ns = ...
local L = ns.L
local B = ns.QuestBook
if not (ns.AddTab and B) then return end

local ROWS, ROW_H, LEFT_W, RIGHT_W = 16, 22, 200, 470

local page = ns.AddTab(L["Questbuch"], 54)

local function Text(parent, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GPFont_TextSmall")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Back(frame, alpha)
    local t = frame:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    if ns.DarkBg then ns.DarkBg(t, alpha or 0.45) else t:SetColorTexture(0, 0, 0, alpha or 0.45) end
end

local function Button(parent, label, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(label)
    if ns.SkinButton then ns.SkinButton(b) end
    b:SetScript("OnClick", fn)
    return b
end

-- Liste mit Mausrad
local function List(parent, width, count, paint, click)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(width, count * ROW_H)
    Back(box)
    box.rows, box.items, box.offset = {}, {}, 0
    for i = 1, count do
        local r = CreateFrame("Button", nil, box)
        r:SetSize(width, ROW_H)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        r.mark = r:CreateTexture(nil, "BORDER")
        r.mark:SetAllPoints()
        if ns.Paint then ns.Paint(r.mark, "glow", 0.18) else r.mark:SetColorTexture(1, 0.8, 0.4, 0.18) end
        r.mark:Hide()
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        if ns.Paint then ns.Paint(hl, "glow", 0.10) else hl:SetColorTexture(1, 0.8, 0.4, 0.1) end
        r.text = Text(r)
        r.text:SetPoint("LEFT", 6, 0)
        r.text:SetPoint("RIGHT", -4, 0)
        r:SetScript("OnClick", function(self) if self.item and click then click(self.item, self) end end)
        box.rows[i] = r
    end
    function box:Paint()
        self.offset = math.max(0, math.min(self.offset, #self.items - count))
        for i = 1, count do
            local r, item = self.rows[i], self.items[i + self.offset]
            r.item = item
            r:SetShown(item ~= nil)
            if item then paint(r, item) end
        end
    end
    function box:Set(items, keepPlace)
        self.items = items
        if not keepPlace then self.offset = 0 end
        self:Paint()
    end
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta * 3
        self:Paint()
    end)
    return box
end

---------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------
local view = "todo"       -- Gebietsdatei, "todo" oder "overview"
local ovChar            -- Charakter in der Übersicht (nil = ich)
local folded = {}         -- Kettenschlüssel → eingeklappt (nur diese Sitzung)
local zoneList, rowList
local summary = {}
local refreshing = false

local function Opts()
    local v = B.View()
    return { hideDone = v.hideDone == true, level = v.level == true }
end

local title = Text(page, "GPFont_TextBold")
title:SetPoint("TOPLEFT", LEFT_W + 8, -4)
title:SetWidth(RIGHT_W)
if ns.Paint then ns.Paint(title, "heading") end
local sub = Text(page, "GPFont_MutedSmall")
sub:SetPoint("TOPLEFT", LEFT_W + 8, -22)
sub:SetWidth(RIGHT_W)

local empty = page:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
empty:SetPoint("TOPLEFT", LEFT_W + 20, -80)
empty:SetWidth(RIGHT_W - 30)
empty:SetJustifyH("LEFT")
empty:SetWordWrap(true)

-- Levelroute (GuildPrideLevelRoute.lua): eigener Eintrag links, wenn der Schalter an ist
local function RouteOn() return ns.LevelRoute ~= nil and ns.LevelRoute.Wanted() end

local function Refresh()
    if refreshing or not page:IsShown() then return end
    refreshing = true
    local opts, me = Opts(), B.Me()
    local list, pinned = B.Summary(me)
    summary = list
    ns.Try(B.Save, me)
    if view == "route" and not RouteOn() then view = "todo" end
    local items = { { overview = true }, { todo = true, n = pinned } }
    if RouteOn() then items[#items + 1] = { route = true } end
    for _, z in ipairs(list) do items[#items + 1] = z end
    zoneList:Set(items, true)

    local rows
    if view == "route" then
        local R = ns.LevelRoute
        rows = R.Rows(me, R.Here())
        rowList:Set(rows, true)
        title:SetText(L["Levelroute"])
        sub:SetText((L["Vorschlag für Stufe %d: passende Gebiete zuerst, darin von Questgeber zu Questgeber"]):format(me.level or 1))
        empty:SetText(L["Gerade passt keine Quest aus dem Questbuch zu deiner Stufe. Dungeons (/gp dungeons) helfen weiter."])
    elseif view == "overview" then
        local key = ovChar or ns.Me()
        local done, total
        rows, done, total = B.OverviewRows(key)
        rowList:Set(rows, true)
        title:SetText(L["Übersicht"])
        sub:SetText((L["%s: %d von %d Quests erledigt"]):format(Ambiguate(key, "none"), done or 0, total or 0))
        empty:SetText(L["Für diesen Charakter gibt es noch keinen Stand. Öffne das Questbuch einmal mit ihm."])
        page.bChar:SetText((L["Charakter: %s"]):format(Ambiguate(key, "none")))
    else
        rows = B.Rows(view, opts, me, folded)
        rowList:Set(rows, true)
    end
    page.bChar:SetShown(view == "overview")
    page.bHide:SetShown(view ~= "overview" and view ~= "route")
    page.bLevel:SetShown(view ~= "overview" and view ~= "route")
    page.bNext:SetShown(view == "route")
    page.bTravel:SetShown(view == "route" and ns.Travel ~= nil and ns.Travel.Wanted())
    if view == "overview" or view == "route" then
        -- Titel und Untertitel stehen schon
    elseif view == "todo" then
        title:SetText(L["Meine To-Do-Liste"])
        sub:SetText(L["Zettel rechts setzt Quests oder ganze Ketten hierher. Haken links = erledigt."])
        empty:SetText(L["Noch nichts auf deiner Liste. Wähle links ein Gebiet und setze den Zettel hinter eine Quest oder Kette."])
    else
        local done, total = 0, 0
        for _, z in ipairs(summary) do
            if z.file == view then
                title:SetText(z.name)
                done, total = z.done, z.total
            end
        end
        sub:SetText((L["%d von %d Quests erledigt · Klick auf eine Kette klappt sie ein"]):format(done, total))
        empty:SetText(L["Hier ist nichts offen, was zu deinem Filter passt."])
    end
    empty:SetShown(#rows == 0)
    page.bHide:SetText(Opts().hideDone and L["Erledigtes: aus"] or L["Erledigtes: an"])
    page.bLevel:SetText(Opts().level and L["Nur passende Stufe"] or L["Alle Stufen"])
    refreshing = false
end
ns.QuestBook.Refresh = Refresh

---------------------------------------------------------------------
-- Linke Spalte: Gebiete
---------------------------------------------------------------------
local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "
zoneList = List(page, LEFT_W, ROWS + 3, function(r, z)
    if z.overview then
        r.text:SetText("|cffffd100" .. L["Übersicht"] .. "|r")
        r.mark:SetShown(view == "overview")
    elseif z.todo then
        r.text:SetText(("|cffffd100%s|r  |cff888888(%d)|r"):format(L["Meine To-Do-Liste"], z.n))
        r.mark:SetShown(view == "todo")
    elseif z.route then
        r.text:SetText("|cffffd100" .. L["Levelroute"] .. "|r")
        r.mark:SetShown(view == "route")
    else
        local finished = z.total > 0 and z.done >= z.total
        local color = finished and "|cff40ff40" or "|cffe6e0da"
        r.text:SetText(("%s%s%s|r  |cff888888%d/%d|r"):format(finished and READY or "", color, z.name, z.done, z.total))
        r.mark:SetShown(view == z.file)
    end
end, function(z)
    view = z.overview and "overview" or (z.todo and "todo" or (z.route and "route" or z.file))
    Refresh()
end)
zoneList:SetPoint("TOPLEFT", 0, -4)

---------------------------------------------------------------------
-- Rechte Spalte: Ketten und Quests mit Haken und Zettel
---------------------------------------------------------------------
local TICK = "Interface\\Buttons\\UI-CheckBox-Check"
local BOX = "Interface\\Buttons\\UI-CheckBox-Up"
local NOTE = "Interface\\Icons\\INV_Misc_Note_01"

local function Level(q, me)
    -- rot: noch zu niedrig, grau: weit darunter
    local lvl, req = q and q[2] or 0, q and q[3] or 0
    if req > me.level then return "|cffff6060" end
    if lvl > 0 and lvl < me.level - 8 then return "|cff888888" end
    return "|cffffd100"
end

local meCache
local function MakeRow(r)
    if r.box then return end
    r.box = r:CreateTexture(nil, "ARTWORK")
    r.box:SetSize(16, 16)
    r.box:SetTexture(BOX)
    r.tick = r:CreateTexture(nil, "OVERLAY")
    r.tick:SetSize(18, 18)
    r.tick:SetTexture(TICK)
    r.tick:SetPoint("CENTER", r.box)
    r.hit = CreateFrame("Button", nil, r)
    r.hit:SetSize(22, ROW_H)
    r.hit:SetPoint("LEFT", 2, 0)
    r.hit:SetScript("OnClick", function(self)
        local it = self:GetParent().item
        if not it then return end
        if it.t == "chain" then B.ToggleChain(it.c) elseif it.t == "quest" then B.Toggle(it.id) end
        B.Invalidate()
        Refresh()
    end)
    r.box:SetPoint("CENTER", r.hit)
    r.pin = CreateFrame("Button", nil, r)
    r.pin:SetSize(22, ROW_H)
    r.pin:SetPoint("RIGHT", -2, 0)
    r.pinIcon = r.pin:CreateTexture(nil, "ARTWORK")
    r.pinIcon:SetSize(16, 16)
    r.pinIcon:SetPoint("CENTER")
    r.pinIcon:SetTexture(NOTE)
    r.pin:SetScript("OnClick", function(self)
        local it = self:GetParent().item
        if not it then return end
        if it.t == "chain" then B.TogglePin("chain", it.c.key) else B.TogglePin("quest", it.id) end
        Refresh()
    end)
    r.pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L["Auf meine To-Do-Liste"], 1, 0.82, 0)
        GameTooltip:Show()
    end)
    r.pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.text:ClearAllPoints()
    r.text:SetPoint("LEFT", 28, 0)
    r.text:SetPoint("RIGHT", -28, 0)
    r:SetScript("OnEnter", function(self)
        local it = self.item
        if not (it and it.t == "quest") then return end
        local q = ns.QuestData and ns.QuestData.q[it.id]
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(B.Name(it.id), 1, 0.82, 0)
        if B.IsDungeon(it.id) then
            local names = B.Dungeons(it.id)
            GameTooltip:AddLine("[D] " .. (#names > 0 and (L["Dungeonquest: %s"]):format(table.concat(names, ", ")) or L["Dungeonquest"]), 1, 0.6, 0.2, true)
        end
        if q and q.fv then GameTooltip:AddLine("[F] " .. L["Neu in WoW Forever"], 0.2, 0.8, 1) end
        if q and q[2] and q[2] > 0 then
            GameTooltip:AddLine((L["Stufe %d (ab Stufe %d)"]):format(q[2], q[3] or 0), 0.9, 0.9, 0.9)
        end
        GameTooltip:AddLine((L["Kette: %s"]):format(B.Name(it.c.name)), 0.7, 0.7, 0.7)
        if it.zone then GameTooltip:AddLine(it.zone, 0.7, 0.7, 0.7) end
        local start = B.StartText(it.id)
        GameTooltip:AddLine(" ")
        if start then
            GameTooltip:AddLine((L["Start: %s"]):format(start), 0.8, 0.9, 1)
            GameTooltip:AddLine(L["Klick: Wegpunkt zum Start setzen"], 0.5, 0.5, 0.5)
        else
            GameTooltip:AddLine(L["Start unbekannt"], 0.6, 0.6, 0.6)
        end
        local xp, copper, reps = B.Reward(it.id, meCache and meCache.level or 1)
        if xp > 0 or copper > 0 or #reps > 0 or #B.Items(it.id) > 0 or #select(2, B.Items(it.id)) > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine((L["Belohnung auf Stufe %d:"]):format(meCache and meCache.level or 1), 1, 0.82, 0)
            if xp > 0 then GameTooltip:AddLine((L["%d Erfahrung"]):format(xp), 0.9, 0.9, 0.9) end
            if copper > 0 and ns.AH and ns.AH.Money then GameTooltip:AddLine(ns.AH.Money(copper), 1, 1, 1) end
            for _, r in ipairs(reps) do
                GameTooltip:AddLine((L["%+d Ruf bei %s"]):format(r[2], B.FactionName(r[1])), 0.7, 0.9, 0.7)
            end
        end
        local fixed, choice = B.Items(it.id)
        for _, group in ipairs({ { fixed, L["Gegenstände:"] }, { choice, L["Zur Wahl:"] } }) do
            if #group[1] > 0 then
                GameTooltip:AddLine(group[2], 0.8, 0.8, 0.8)
                for _, itemId in ipairs(group[1]) do GameTooltip:AddLine("  " .. B.ItemText(itemId), 1, 1, 1) end
            end
        end
        if it.game then GameTooltip:AddLine(L["Das Spiel kennt sie als erledigt."], 0.4, 1, 0.4)
        elseif B.InLog(it.id) then GameTooltip:AddLine(L["Im Questlog."], 0.4, 0.8, 1) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

rowList = List(page, RIGHT_W, ROWS, function(r, it)
    MakeRow(r)
    meCache = meCache or B.Me()
    local plain = it.t == "head" or it.t == "zone"
    r.pin:SetShown(not plain)
    r.hit:SetShown(not plain)
    r.box:SetShown(it.t ~= "head")
    r.box:ClearAllPoints()
    r.box:SetPoint("CENTER", r, "LEFT", 13, 0)
    if it.t == "zone" then
        local finished = it.total > 0 and it.done >= it.total
        r.tick:SetShown(finished)
        r.tick:SetVertexColor(0.4, 1, 0.4)
        r.text:SetPoint("LEFT", 28, 0)
        r.text:SetText(("%s%s|r  |cff888888%d/%d · %d%%|r"):format(finished and "|cff40ff40" or "|cffe6e0da", it.name, it.done, it.total,
            it.total > 0 and math.floor(it.done * 100 / it.total) or 0))
        return
    end
    r.tick:SetShown(it.t ~= "head" and (it.t == "chain" and it.done >= it.total or it.t == "quest" and it.done) or false)
    if it.t == "head" then
        r.text:SetText("|cffffd100" .. it.text .. "|r")
        r.text:SetPoint("LEFT", 6, 0)
        return
    end
    r.text:SetPoint("LEFT", 28, 0)
    r.pinIcon:SetAlpha(it.pinned and 1 or 0.25)
    if it.t == "chain" then
        local finished = it.done >= it.total
        r.tick:SetVertexColor(0.4, 1, 0.4)
        r.text:SetText(("%s%s %s|r%s  |cff888888(%d/%d) · %s %d|r"):format(
            finished and "|cff40ff40" or "|cffffffff", it.folded and "+" or "-", B.Name(it.c.name),
            B.ChainDungeon(it.c) and "  |cffff9933[D]|r" or "", it.done, it.total, L["Stufe"], it.c.lvl))
    else
        local q = ns.QuestData and ns.QuestData.q[it.id]
        if it.game then r.tick:SetVertexColor(0.4, 1, 0.4) else r.tick:SetVertexColor(1, 0.82, 0) end
        local name = B.Name(it.id)
        if it.done then
            r.text:SetText("    |cff888888" .. name .. B.DungeonTag(it.id, false, true) .. "|r")
        else
            r.text:SetText(("    %s[%d]|r %s%s%s%s"):format(Level(q, meCache), q and q[2] or 0, name,
                B.DungeonTag(it.id),
                q and q.fv and "  |cff33ccff[F]|r" or "",
                B.InLog(it.id) and ("  |cff66ccff" .. L["im Log"] .. "|r") or ""))
        end
    end
end, function(it)
    if it.t == "chain" then
        folded[it.c.key] = not folded[it.c.key] or nil
        Refresh()
    elseif it.t == "quest" then
        B.ShowStart(it.id)
    elseif it.t == "zone" and (ovChar == nil or ovChar == ns.Me()) then
        view = it.file
        Refresh()
    end
end)
rowList:SetPoint("TOPLEFT", LEFT_W + 8, -48)

---------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------
page.bHide = Button(page, "", 130, function()
    local v = B.View()
    v.hideDone = not v.hideDone or nil
    Refresh()
end)
page.bHide:SetPoint("TOPLEFT", LEFT_W + 8, -48 - ROWS * ROW_H - 6)
page.bLevel = Button(page, "", 130, function()
    local v = B.View()
    v.level = not v.level or nil
    Refresh()
end)
page.bLevel:SetPoint("LEFT", page.bHide, "RIGHT", 4, 0)

-- Levelroute: Wegpunkt zum nächsten Questgeber, Reisezeit dorthin (Travel/GuildPrideTravelTime.lua)
page.bNext = Button(page, L["Nächster Questgeber"], 160, function()
    if ns.LevelRoute then ns.LevelRoute.ShowNext() end
end)
page.bNext:SetPoint("TOPLEFT", LEFT_W + 8, -48 - ROWS * ROW_H - 6)
page.bNext:Hide()
page.bTravel = Button(page, L["Reisezeit dorthin"], 160, function()
    local s = ns.LevelRoute and ns.LevelRoute.Next(nil, nil, 1)[1]
    if s and ns.Travel and ns.Travel.OpenToMap then
        ns.Travel.OpenToMap(s.map, s.x, s.y, (s.giver or "?") .. ": " .. B.Name(s.id))
    elseif ns.LevelRoute then
        ns.LevelRoute.ShowNext()
    end
end)
page.bTravel:SetPoint("LEFT", page.bNext, "RIGHT", 4, 0)
page.bTravel:Hide()

page.bChar = Button(page, "", 200, function(self)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(self, function(_, root)
        for _, c in ipairs(B.Characters()) do
            root:CreateButton(Ambiguate(c.key, "none") .. (c.sum.level and ("  (" .. c.sum.level .. ")") or ""), function()
                ovChar = c.key
                Refresh()
            end)
        end
    end)
end)
page.bChar:SetPoint("TOPRIGHT", page, "TOPRIGHT", -4, -2)
page.bChar:Hide()

page:SetScript("OnShow", function() meCache = nil; B.Invalidate(); Refresh() end)

-- Quests, die sich ändern, aktualisieren die Anzeige
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- Stand des Charakters merken, damit er in der Übersicht der anderen auftaucht
        C_Timer.After(45, function() ns.Try(B.Save) end)
        return
    end
    if not page:IsShown() then return end
    ns.Debounce("questbook", 1, function()
        meCache = nil
        B.Invalidate()
        ns.Try(Refresh)
    end)
end)

---------------------------------------------------------------------
-- /gp questbuch
---------------------------------------------------------------------
function B.Open()
    ns.OpenTab(page)
end
-- Ansicht wählen und öffnen ("route", "todo", "overview" oder eine Gebietsdatei)
function B.ShowView(v)
    view = v or "todo"
    B.Open()
    Refresh()
end
if ns.Command then
    ns.Command({ "questbuch", "qb", "todo" }, function() B.Open() end)
end
