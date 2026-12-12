-- GuildPride: Reiter „Questbuch“ – Questketten je Gebiet mit Haken und eigener To-Do-Liste (/gp questbuch)
-- Logik und Daten: GuildPrideQuestBook.lua. Links die Gebiete, rechts Kacheln: eine je Questkette (Klick öffnet
-- ihre Quests als Kacheln) oder einzelner Quest (Klick setzt den Wegpunkt).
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
    ns.Edge(box, "edge", 0.6)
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
local openChain           -- Schlüssel der geöffneten Kette (nil = Kacheln des Gebiets)
local query = ""          -- Suchtext (ab zwei Zeichen)
local scrollTo            -- Gebiet, das links sichtbar werden soll
local lastMap             -- Karte, für die sich das Buch zuletzt von selbst eingestellt hat
local lastShown           -- was zuletzt zu sehen war (neue Ansicht beginnt oben)
local zoneList, grid
local summary = {}
local refreshing = false

local function Opts()
    local v = B.View()
    local only = (v.only == "open" or v.only == "dungeon") and v.only or nil
    local sort = (v.sort == "xp" or v.sort == "name") and v.sort or nil
    return { hideDone = v.hideDone == true, level = v.level == true, only = only, sort = sort }
end

local title = Text(page, "GPFont_TextBold")
title:SetPoint("TOPLEFT", LEFT_W + 8, -4)
title:SetWidth(RIGHT_W - 170)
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
    if scrollTo then
        for i, z in ipairs(items) do if z.file == scrollTo then zoneList.offset = i - 9 end end
        scrollTo = nil
    end
    zoneList:Set(items, true)

    local rows, chain
    if openChain then
        rows, chain = B.ChainTiles(openChain, me)
        if not chain then openChain = nil end
    end
    local searching = not chain and #query >= 2
    local shown = tostring(openChain or (searching and "?" .. query) or view) .. tostring(ovChar)
    if shown ~= lastShown then grid.offset = 0; lastShown = shown end
    if chain then
        local done, total = B.Count({ chain })
        grid:Set(rows)
        title:SetText(B.Name(chain.name))
        sub:SetText((L["%d von %d Quests erledigt · Klick auf eine Quest setzt den Wegpunkt"]):format(done, total))
    elseif searching then
        local total
        rows, total = B.Search(query, me)
        grid:Set(rows)
        title:SetText(L["Suchen"])
        sub:SetText((L["%d Treffer in allen Gebieten"]):format(total or #rows))
        empty:SetText(L["Nichts gefunden."])
    elseif view == "route" then
        local R = ns.LevelRoute
        rows = R.Rows(me, R.Here())
        grid:Set(rows)
        title:SetText(L["Levelroute"])
        sub:SetText((L["Vorschlag für Stufe %d: passende Gebiete zuerst, darin von Questgeber zu Questgeber"]):format(me.level or 1))
        empty:SetText(L["Gerade passt keine Quest aus dem Questbuch zu deiner Stufe. Dungeons (/gp dungeons) helfen weiter."])
    elseif view == "overview" then
        local key = ovChar or ns.Me()
        local done, total
        rows, done, total = B.OverviewRows(key)
        grid:Set(rows)
        title:SetText(L["Übersicht"])
        sub:SetText((L["%s: %d von %d Quests erledigt"]):format(Ambiguate(key, "none"), done or 0, total or 0))
        empty:SetText(L["Für diesen Charakter gibt es noch keinen Stand. Öffne das Questbuch einmal mit ihm."])
        page.bChar:SetText((L["Charakter: %s"]):format(Ambiguate(key, "none")))
    else
        rows = B.Tiles(view, opts, me)
        grid:Set(rows)
    end
    local plain = not chain and not searching
    local filters = plain and view ~= "overview" and view ~= "route"
    page.bBack:SetShown(chain ~= nil)
    page.bChar:SetShown(plain and view == "overview")
    page.bHide:SetShown(filters)
    page.bLevel:SetShown(filters)
    page.bFilter:SetShown(filters)
    local active = (opts.only and 1 or 0) + (opts.sort and 1 or 0)
    page.bFilter:SetText(active > 0 and (L["Filter (%d)"]):format(active) or L["Filter"])
    page.bNext:SetShown(plain and view == "route")
    page.bTravel:SetShown(plain and view == "route" and ns.Travel ~= nil and ns.Travel.Wanted())
    if chain or searching or view == "overview" or view == "route" then
        -- Titel und Untertitel stehen schon
    elseif view == "todo" then
        title:SetText(L["Meine To-Do-Liste"])
        sub:SetText(L["Zettel rechts setzt Quests oder ganze Ketten hierher. Haken links = erledigt."])
        empty:SetText(pinned > 0 and L["Hier ist nichts offen, was zu deinem Filter passt."] or L["Noch nichts auf deiner Liste. Wähle links ein Gebiet und setze den Zettel hinter eine Quest oder Kette."])
    else
        local done, total = 0, 0
        for _, z in ipairs(summary) do
            if z.file == view then
                title:SetText(z.name)
                done, total = z.done, z.total
            end
        end
        sub:SetText((L["%d von %d Quests erledigt · Klick auf eine Kachel öffnet die Kette"]):format(done, total))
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
    openChain = nil
    page.ClearSearch()
    view = z.overview and "overview" or (z.todo and "todo" or (z.route and "route" or z.file))
    Refresh()
end)
zoneList:SetPoint("TOPLEFT", 0, -4)

---------------------------------------------------------------------
-- Rechte Seite: Kacheln mit Haken und Zettel
---------------------------------------------------------------------
local COLS, LINES, GAP, TILE_H = 2, 6, 6, 53
local ICONS, ICON = 4, 16   -- Belohnungen je Kachel
local TILE_W = (RIGHT_W - 8 - GAP) / COLS
local TICK = "Interface\\Buttons\\UI-CheckBox-Check"
local BOX = "Interface\\Buttons\\UI-CheckBox-Up"
local NOTE = "Interface\\Icons\\INV_Misc_Note_01"
-- Farbe der linken Kante: erledigt, im Questlog, jetzt annehmbar, noch nicht dran
local P = ns.Palette
local EDGE = { done = P.goodText, log = { 0.35, 0.75, 1 }, open = P.gold, wait = P.edge }

local meCache

local function Level(q, me)
    -- rot: noch zu niedrig, grau: weit darunter
    local lvl, req = q and q[2] or 0, q and q[3] or 0
    if req > me.level then return "|cffff6060" end
    if lvl > 0 and lvl < me.level - 8 then return "|cff888888" end
    return "|cffffd100"
end

local function QuestTooltip(self, it)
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
        local at = B.Start(it.id)
        if at and at.map then GameTooltip:AddLine(L["Klick: Wegpunkt zum Start setzen"], 0.5, 0.5, 0.5) end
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
end

-- Kette: ihre Quests in Reihenfolge, erledigte mit Haken
local function ChainTooltip(self, it)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(B.Name(it.c.name), 1, 0.82, 0)
    for i, id in ipairs(it.c.ids) do
        if i > 15 then GameTooltip:AddLine("…", 0.6, 0.6, 0.6); break end
        local q = ns.QuestData and ns.QuestData.q[id]
        local done = B.Done(id)
        GameTooltip:AddLine(("%s%d. [%d] %s%s"):format(done and READY or "", i, q and q[2] or 0, B.Name(id), B.DungeonTag(id, true)),
            done and 0.5 or 0.9, done and 0.5 or 0.9, done and 0.5 or 0.9)
    end
    local others = B.ChainByChars and B.ChainByChars(it.c.key) or {}
    if #others > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Deine anderen Charaktere:"], 1, 0.82, 0)
        for i, o in ipairs(others) do
            if i > 6 then GameTooltip:AddLine("…", 0.6, 0.6, 0.6); break end
            GameTooltip:AddLine((L["%s: %d von %d erledigt"]):format(Ambiguate(o.name, "none"), math.min(o.done, #it.c.ids), #it.c.ids), 0.8, 0.8, 0.8)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Klick: Quests der Kette zeigen"], 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function TileClick(it)
    if it.t == "chain" then
        openChain = it.c.key
        Refresh()
    elseif it.t == "quest" then
        B.ShowStart(it.id)
    elseif it.t == "zone" and (ovChar == nil or ovChar == ns.Me()) then
        view = it.file
        Refresh()
    end
end

local function MakeTile(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(TILE_W, TILE_H)
    local face = r:CreateTexture(nil, "BACKGROUND")
    face:SetAllPoints(); ns.Paint(face, "card")
    ns.Edge(r, "edge", 0.6)
    r.edge = r:CreateTexture(nil, "ARTWORK")
    r.edge:SetPoint("TOPLEFT"); r.edge:SetPoint("BOTTOMLEFT"); r.edge:SetWidth(3)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if ns.Paint then ns.Paint(hl, "glow", 0.12) else hl:SetColorTexture(1, 0.8, 0.4, 0.12) end
    r.hit = CreateFrame("Button", nil, r)
    r.hit:SetSize(22, 22)
    r.hit:SetPoint("TOPLEFT", 5, -1)
    r.box = r.hit:CreateTexture(nil, "ARTWORK")
    r.box:SetSize(16, 16); r.box:SetPoint("CENTER"); r.box:SetTexture(BOX)
    r.tick = r.hit:CreateTexture(nil, "OVERLAY")
    r.tick:SetSize(18, 18); r.tick:SetPoint("CENTER"); r.tick:SetTexture(TICK)
    r.hit:SetScript("OnClick", function()
        local it = r.item
        if not it then return end
        if it.t == "chain" then B.ToggleChain(it.c) elseif it.t == "quest" then B.Toggle(it.id) else return end
        B.Invalidate()
        Refresh()
    end)
    r.pin = CreateFrame("Button", nil, r)
    r.pin:SetSize(20, 22)
    r.pin:SetPoint("TOPRIGHT", -3, -1)
    r.pinIcon = r.pin:CreateTexture(nil, "ARTWORK")
    r.pinIcon:SetSize(14, 14); r.pinIcon:SetPoint("CENTER"); r.pinIcon:SetTexture(NOTE)
    r.pin:SetScript("OnClick", function()
        if not r.item then return end
        B.TogglePinTile(r.item)
        Refresh()
    end)
    r.pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L["Auf meine To-Do-Liste"], 1, 0.82, 0)
        GameTooltip:Show()
    end)
    r.pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.name = Text(r, "GPFont_Text")
    r.name:SetPoint("TOPLEFT", 29, -5); r.name:SetWidth(TILE_W - 54)
    r.line = Text(r)
    r.line:SetTextColor(0.72, 0.69, 0.65)
    r.line:SetPoint("TOPLEFT", 10, -22); r.line:SetWidth(TILE_W - 18)
    r.foot = Text(r)
    r.foot:SetPoint("TOPLEFT", 10, -37); r.foot:SetWidth(TILE_W - 18)
    r.icons = {}
    for i = 1, ICONS do
        local b = CreateFrame("Button", nil, r)
        b:SetSize(ICON, ICON)
        b:SetPoint("BOTTOMRIGHT", -8 - (i - 1) * (ICON + 2), 10)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.up = b:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
        b.up:SetPoint("BOTTOMRIGHT", 4, -3)
        b:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.item)
            local U = ns.Upgrades
            if self.hit and U then GameTooltip:AddLine(U.Note(self.hit), 0.4, 1, 0.4) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function() if r.item then TileClick(r.item) end end)
        r.icons[i] = b
    end
    r.bar = CreateFrame("StatusBar", nil, r)
    r.bar:SetPoint("BOTTOMLEFT", 10, 4); r.bar:SetPoint("BOTTOMRIGHT", -8, 4); r.bar:SetHeight(4)
    r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    local bg = r.bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); ns.Paint(bg, "field")
    r:SetScript("OnClick", function(self) if self.item then TileClick(self.item) end end)
    r:SetScript("OnEnter", function(self)
        local it = self.item
        if not it then return end
        if it.t == "quest" then QuestTooltip(self, it) elseif it.t == "chain" then ChainTooltip(self, it) end
        local Q = ns.GuildQuests
        local guild = Q and Q.ByQuest and B.TileGuild(it, Q.ByQuest()) or {}
        if #guild > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Haben sie gerade auch:"], 1, 0.82, 0)
            for i, w in ipairs(guild) do
                if i > 8 then GameTooltip:AddLine("…", 0.6, 0.6, 0.6); break end
                local g = w.here and 1 or 0.9
                GameTooltip:AddLine("  " .. Ambiguate(w.name, "guild") .. (type(w.zone) == "string" and w.zone ~= "" and (" – " .. w.zone) or ""), w.here and 0.25 or 0.9, g, w.here and 0.25 or 0.9)
            end
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function Edge(r, state)
    local e = EDGE[state]
    r.edge:SetColorTexture(e[1], e[2], e[3], 0.9)
end

local function GuildOf(it)
    local Q = ns.GuildQuests
    return Q and Q.ByQuest and B.TileGuild(it, Q.ByQuest()) or {}
end

local function UpgradeOf(id) return ns.Upgrades and ns.Upgrades.Item(id) end

-- Symbole der Belohnungen unten rechts; die Texte daneben werden schmaler
local function PaintIcons(r, it)
    local list = it.t ~= "zone" and B.TileItems(it, UpgradeOf, ICONS) or {}
    local getIcon = C_Item and C_Item.GetItemIconByID
    for i, b in ipairs(r.icons) do
        local e = list[i]
        b.item, b.hit = e and e.id, e and e.up
        b:SetShown(e ~= nil)
        if e then
            b.tex:SetTexture(getIcon and getIcon(e.id) or 134400)
            b.up:SetText(e.up and ns.Upgrades.ARROW or "")
        end
    end
    local w = TILE_W - 18 - #list * (ICON + 2) - (#list > 0 and 4 or 0)
    r.line:SetWidth(w)
    r.foot:SetWidth(w)
end

local function PaintTile(r, it)
    r.item = it
    r:Show()
    PaintIcons(r, it)
    local zone = it.t == "zone"
    r.hit:SetShown(not zone); r.pin:SetShown(not zone)
    r.name:ClearAllPoints()
    r.name:SetPoint("TOPLEFT", zone and 10 or 29, -5)
    r.pinIcon:SetAlpha(it.pinned and 1 or 0.25)
    r.bar:SetShown(it.t ~= "quest")
    r.foot:SetShown(it.t == "quest")
    if it.t == "quest" then
        local q = ns.QuestData and ns.QuestData.q[it.id]
        local state = B.State(it.id, meCache)
        Edge(r, state)
        r.tick:SetShown(it.done and true or false)
        if it.game then r.tick:SetVertexColor(0.4, 1, 0.4) else r.tick:SetVertexColor(1, 0.82, 0) end
        r.name:SetText((it.done and "|cff888888" or "|cffffffff") .. (it.nr and (it.nr .. ". ") or "") .. B.Name(it.id) .. "|r")
        local start = B.Start(it.id)
        local giver = start and start.name or (B.StartItem(it.id) and (L["Gegenstand %s"]):format((B.ItemText(B.StartItem(it.id)))))
        -- Questgeber steht in einem anderen Gebiet: dazuschreiben (in der Suche: das Gebiet der Quest)
        local away = it.hit and it.zone or (start and start.map and it.c.map and start.map ~= it.c.map and B.MapName(start.map))
        if away then giver = (giver and (giver .. ", ") or "") .. away end
        r.line:SetText(("%s%s %d|r%s"):format(it.done and "" or Level(q, meCache), L["Stufe"], q and q[2] or 0, giver and ("  ·  " .. giver) or ""))
        local finish, guild = B.Finish(it.id), GuildOf(it)
        r.foot:SetText(strtrim((state == "log" and ("|cff66ccff" .. L["im Log"] .. "|r") or "") .. B.DungeonTag(it.id)
            .. (q and q.fv and "  |cff33ccff[F]|r" or "")
            .. (finish and ("  |cffb8b0a6" .. (L["Abgabe: %s"]):format(finish) .. "|r") or "")
            .. (#guild > 0 and ("  |cff40ff40" .. (L["Gilde: %s"]):format(Ambiguate(guild[1].name, "guild") .. (#guild > 1 and (" +" .. #guild - 1) or "")) .. "|r") or "")))
        if it.xp and it.xp > 0 then r.line:SetText(r.line:GetText() .. "  ·  " .. (L["%d Erfahrung"]):format(it.xp)) end
        r:SetAlpha(it.done and 0.65 or 1)
        return
    end
    local done, total = it.done, it.total
    local finished = total > 0 and done >= total
    local color = finished and "|cff40ff40" or "|cffffffff"
    r:SetAlpha(finished and 0.75 or 1)
    r.bar:SetMinMaxValues(0, math.max(1, total)); r.bar:SetValue(done)
    r.bar:SetStatusBarColor(unpack(finished and P.goodText or P.gold))
    if zone then
        Edge(r, finished and "done" or "open")
        r.name:SetText(color .. it.name .. "|r")
        r.line:SetText(("%d/%d  ·  %d%%"):format(done, total, total > 0 and math.floor(done * 100 / total) or 0))
        return
    end
    local next = B.ChainNext(it.c)
    Edge(r, next and B.State(next, meCache) or "done")
    r.tick:SetShown(finished)
    r.tick:SetVertexColor(0.4, 1, 0.4)
    local lo, hi = B.ChainLevels(it.c)
    r.name:SetText(color .. B.Name(it.c.name) .. "|r")
    r.line:SetText(("%d/%d  ·  %s %s%s"):format(done, total, L["Stufe"], lo == hi and tostring(lo) or (lo .. "–" .. hi),
        B.ChainDungeon(it.c) and "  |cffff9933[D]|r" or ""))
    -- nächste Quest, wenn die Kette schon läuft und anders heißt
    if next and done > 0 and B.Name(next) ~= B.Name(it.c.name) then
        r.line:SetText(("%d/%d  ·  |cffe6e0da%s|r"):format(done, total, (L["Weiter: %s"]):format(B.Name(next))))
    end
    if it.xp and it.xp > 0 then r.line:SetText(("%d/%d  ·  %s"):format(done, total, (L["%d Erfahrung"]):format(it.xp))) end
    local guild = GuildOf(it)
    if #guild > 0 then r.line:SetText(r.line:GetText() .. "  |cff40ff40" .. (L["Gilde: %s"]):format(#guild) .. "|r") end
end

grid = CreateFrame("Frame", nil, page)
grid:SetSize(RIGHT_W, ROWS * ROW_H)
grid:SetPoint("TOPLEFT", LEFT_W + 8, -48)
grid.offset, grid.lines, grid.tiles, grid.heads = 0, {}, {}, {}
for i = 1, LINES do
    local y = -(i - 1) * (TILE_H + GAP)
    grid.tiles[i] = {}
    for k = 1, COLS do
        local r = MakeTile(grid)
        r:SetPoint("TOPLEFT", (k - 1) * (TILE_W + GAP), y)
        grid.tiles[i][k] = r
    end
    local h = Text(grid, "GPFont_TextBold")
    h:SetPoint("TOPLEFT", 4, y - TILE_H + 18); h:SetWidth(RIGHT_W - 16)
    grid.heads[i] = h
end

function grid:Paint()
    meCache = meCache or B.Me()
    self.offset = math.max(0, math.min(self.offset, #self.lines - LINES))
    for i = 1, LINES do
        local line = self.lines[i + self.offset]
        self.heads[i]:SetText(line and line.head and ("|cffffd100" .. line.head.text .. "|r") or "")
        for k = 1, COLS do
            local it = line and line[k]
            if it then PaintTile(self.tiles[i][k], it) else self.tiles[i][k].item = nil; self.tiles[i][k]:Hide() end
        end
    end
    if not self.scroll and ns.Craft and ns.Craft.ThinScroll then
        self.scroll = ns.Craft.ThinScroll(page, function(v) self.offset = v; self:Paint() end)
        self.scroll:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, 0)
        self.scroll:SetHeight(LINES * (TILE_H + GAP) - GAP)
    end
    if self.scroll then self.scroll:Update(self.offset, #self.lines, LINES) end
end

function grid:Set(items)
    self.lines = B.TileLines(items, COLS)
    self:Paint()
end
grid:EnableMouseWheel(true)
grid:SetScript("OnMouseWheel", function(self, delta)
    self.offset = self.offset - delta
    self:Paint()
end)

---------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------
page.bBack = Button(page, L["‹ Zurück"], 130, function()
    openChain = nil
    Refresh()
end)
page.bBack:SetPoint("TOPLEFT", LEFT_W + 8, -48 - ROWS * ROW_H - 6)
page.bBack:Hide()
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
-- Filter und Reihenfolge
function B.SetFilter(key, value)
    B.View()[key] = value
    grid.offset = 0
    Refresh()
end
page.bFilter = Button(page, "", 110, function(self)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(self, function(_, root)
        local function add(key, value, label)
            root:CreateRadio(label, function() return Opts()[key] == value end, function() B.SetFilter(key, value) end)
        end
        root:CreateTitle(L["Zeigen"])
        add("only", nil, L["Alle Quests"])
        add("only", "open", L["Nur annehmbare Quests"])
        add("only", "dungeon", L["Nur Dungeonquests"])
        root:CreateDivider()
        root:CreateTitle(L["Reihenfolge"])
        add("sort", nil, L["Nach Stufe"])
        add("sort", "xp", L["Nach Erfahrung"])
        add("sort", "name", L["Nach Name"])
    end)
end)
page.bFilter:SetPoint("LEFT", page.bLevel, "RIGHT", 4, 0)

page.bMore = Button(page, L["Mehr"], 76, function(self)
    local H = ns.QuestHelp
    if not (H and MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(self, function(_, root)
        root:CreateButton(L["Questlog aufräumen"], function() H.OpenLog() end)
        root:CreateButton(L["Abgabe-Runde"], function() H.OpenTurnIn() end)
        root:CreateButton(L["Was bringt die nächste Stufe?"], function() ns.NextLevel.Open() end)
        root:CreateButton(L["Meine Charaktere"], function() ns.Twinks.Open() end)
    end)
end)
page.bMore:SetPoint("TOPLEFT", LEFT_W + 8 + RIGHT_W - 78, -48 - ROWS * ROW_H - 6)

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
page.bChar:SetPoint("TOPLEFT", LEFT_W + 8, -48 - ROWS * ROW_H - 6)
page.bChar:Hide()

-- Suchfeld oben rechts
local search = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
search:SetSize(150, 20)
search:SetPoint("TOPLEFT", LEFT_W + 8 + RIGHT_W - 160, -2)
search:SetAutoFocus(false)
search:SetMaxLetters(40)
local hint = search:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
hint:SetPoint("LEFT", 4, 0)
hint:SetText(L["Suchen …"])
local function SetQuery(text)
    text = strtrim(text or "")
    if text == query then return end
    query, openChain = text, nil
    Refresh()
end
search:SetScript("OnTextChanged", function(self, byUser)
    local text = self:GetText() or ""
    hint:SetShown(text == "")
    if byUser then ns.Debounce("questbookSearch", 0.3, function() SetQuery(search:GetText()) end) end
end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus(); SetQuery(self:GetText()) end)
search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); SetQuery("") end)
search:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Questname, Questgeber oder Dungeon"])
    GameTooltip:Show()
end)
search:SetScript("OnLeave", function() GameTooltip:Hide() end)
function page.ClearSearch()
    query = ""
    search:SetText("")
    search:ClearFocus()
end
function B.SetSearch(text) search:SetText(text or ""); SetQuery(text) end

-- Gebiet, in dem du stehst: beim Öffnen von selbst gewählt, solange du im selben Gebiet bleibst nur einmal
local function GoHere()
    local here = ns.LevelRoute and ns.LevelRoute.Here and ns.LevelRoute.Here()
    local map = here and here.map
    if not map or map == lastMap then return end
    lastMap = map
    for _, z in ipairs(B.Zones()) do
        if z.map == map then
            view, openChain, scrollTo = z.file, nil, z.file
            page.ClearSearch()
            return
        end
    end
end

local explicit = false   -- eine bestimmte Ansicht wurde verlangt (B.ShowView)
page:SetScript("OnShow", function()
    meCache = nil
    B.Invalidate()
    if not explicit then ns.Try(GoHere) end
    -- neue Questlisten aus der Gilde (GroupFinder/GuildPrideGuildQuests.lua)
    if ns.GuildQuests then
        ns.GuildQuests.onChange = function()
            if page:IsShown() then ns.Debounce("questbookGuild", 3, function() if page:IsShown() then ns.Try(grid.Paint, grid) end end) end
        end
    end
    Refresh()
end)

-- Belohnungen, die das Spiel erst laden muss: Kacheln neu zeichnen (Pfeile für Verbesserungen)
local items = CreateFrame("Frame")
ns.RegisterEvents(items, "GET_ITEM_INFO_RECEIVED")
items:SetScript("OnEvent", function()
    if page:IsShown() then ns.Debounce("questbookItems", 1, function() if page:IsShown() then ns.Try(grid.Paint, grid) end end) end
end)

-- Quests, die sich ändern, aktualisieren die Anzeige
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- Stand des Charakters merken, damit er in der Übersicht der anderen auftaucht
        C_Timer.After(45, function() ns.Try(B.Save) end)
        return
    end
    if event == "QUEST_TURNED_IN" or event == "PLAYER_LEVEL_UP" then
        -- auch ohne offene Seite: Stand für Twinks und Intelligence (gebündelt, nie im Kampf)
        ns.Debounce("questbookSave", 20, function()
            if InCombatLockdown() then return end
            B.Invalidate()
            ns.Try(B.Save)
            if ns.Intel and ns.Intel.Touch then ns.Intel.Touch() end
        end)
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
    openChain = nil
    page.ClearSearch()
    explicit = true
    B.Open()
    explicit = false
    Refresh()
end
if ns.Command then
    ns.Command({ "questbuch", "qb" }, function() B.Open() end)
    ns.Command({ "todo" }, function() B.ShowView("todo") end)
end
