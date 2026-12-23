-- GuildPride Talentplaner: Fenster (/gp talente)
-- Links „Meine Builds“ (wählen, neu, kopieren, umbenennen, löschen, als Ziel, Notiz, Export/Import),
-- rechts die Talentbäume der eigenen Klasse aus den Client-Daten: Linksklick setzt im Entwurf einen Punkt,
-- Rechtsklick nimmt ihn zurück. Ungültiges wird verhindert und begründet. Erst „Speichern“ schreibt den Build.
-- Der kleine Punkt oben links an jedem Talent zeigt den Vergleich mit deinen echten Talenten
-- (grün = passt, gelb = fehlt noch, rot = abweichend). Es werden nie Talente im Spiel verteilt.
local ADDON, ns = ...
local L = ns.L
local TP = ns.TalentPlan
if not TP then return end
local D, B = TP.Data, TP.Builds

local win
local edit = { id = nil, draft = nil, dirty = false }
TP.edit = edit

local function Mine() return B.Mine(true) end
local function MyClass() local _, c = UnitClass("player"); return c end
local function Data() return D.For(MyClass()) end
local function Budget(c)
    local max = D.MaxPoints(c)
    local lvl = edit.draft and edit.draft.level
    if lvl then max = math.min(max, TP.PointsAtLevel(lvl)) end
    return max
end

---------------------------------------------------------------------
-- Rückfragen
---------------------------------------------------------------------
StaticPopupDialogs["GUILDPRIDE_TALENT_DELETE"] = {
    text = L["Build \"%s\" wirklich löschen?"],
    button1 = YES, button2 = NO,
    OnAccept = function(_, id) B.Delete(id); if edit.id == id then edit.id, edit.draft, edit.dirty = nil, nil, false end; TP.RefreshPlanner() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
-- Import: langer Text, darum eigene Rückfrage (die einfache Zeile fasst nur 120 Zeichen)
StaticPopupDialogs["GUILDPRIDE_TALENT_IMPORT"] = {
    text = "%s",
    button1 = OKAY or "OK", button2 = CANCEL,
    hasEditBox = true, editBoxWidth = 320, maxLetters = 4000,
    OnShow = function(self) local eb = self.editBox or self.EditBox; eb:SetText(""); eb:SetFocus() end,
    OnAccept = function(self, fn) local eb = self.editBox or self.EditBox; if fn then ns.Try(fn, eb:GetText() or "") end end,
    EditBoxOnEnterPressed = function(eb) local p = eb:GetParent(); if p.data then ns.Try(p.data, eb:GetText() or "") end; p:Hide() end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["GUILDPRIDE_TALENT_DISCARD"] = {
    text = L["Ungespeicherte Änderungen an \"%s\" verwerfen?"],
    button1 = YES, button2 = NO,
    OnAccept = function(_, fn) if fn then fn() end end,   -- Entwurf bleibt „geändert“, bis eine Auswahl ihn ersetzt (TP.Select)
    timeout = 0, whileDead = true, hideOnEscape = true,
}
-- Ungespeichertes erst nach Rückfrage verwerfen
local function Leave(fn)
    if not edit.dirty then fn(); return end
    local ch = Mine()
    local b = ch and edit.id and ch.builds[edit.id]
    ns.Popup("GUILDPRIDE_TALENT_DISCARD", b and b.name or "?", nil, fn)
end

---------------------------------------------------------------------
-- Auswahl
---------------------------------------------------------------------
function TP.Select(id)
    local ch = Mine()
    local b = ch and id and ch.builds[id]
    edit.id = b and id or nil
    edit.draft = b and B.Draft(b) or nil
    edit.dirty = false
    TP.RefreshPlanner()
end
local function EnsureSelection()
    local ch = Mine()
    if edit.id and ch and ch.builds[edit.id] then return end
    local first = ch and (ch.active or (B.List(ch)[1] or {}).id)
    if first then TP.Select(first) else edit.id, edit.draft, edit.dirty = nil, nil, false end
end

---------------------------------------------------------------------
-- Talentknöpfe
---------------------------------------------------------------------
local CMP_COLOR = { ok = { 0.25, 0.9, 0.3 }, todo = { 1, 0.82, 0.1 }, wrong = { 1, 0.25, 0.2 } }

local function Tooltip(btn)
    local c, id = Data(), btn.nodeID
    local n = c and c.nodes[id]
    if not n then return end
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    local shown = n.spell and pcall(GameTooltip.SetSpellByID, GameTooltip, n.spell)
    if not shown then GameTooltip:SetText(D.Name(c, id), 1, 1, 1) end
    local ranks = edit.draft and edit.draft.ranks or {}
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine((L["Im Build: %d/%d"]):format(ranks[id] or 0, n.max), 1, 0.82, 0)
    local cur = TP.lastCurrent
    if cur then GameTooltip:AddLine((L["Bei dir gesetzt: %d/%d"]):format(cur.ranks[id] or 0, n.max), 0.8, 0.8, 0.8) end
    if (n.req or 0) > 0 then GameTooltip:AddLine((L["Benötigt %d Punkte in %s"]):format(n.req, D.TreeName(c, n.tree)), 0.8, 0.8, 0.8) end
    for _, p in ipairs(n.pre) do
        local src = c.nodes[p[1]]
        GameTooltip:AddLine((L["Benötigt %s (%d/%d)"]):format(D.Name(c, p[1]), ranks[p[1]] or 0, src and src.max or 0), 0.8, 0.8, 0.8)
    end
    if n.choice then GameTooltip:AddLine(L["Auswahl-Talent: Welche Wahl, entscheidest du im Talentfenster."], 1, 0.5, 0.3, true) end
    if edit.draft then
        local okA, whyA = B.CanAdd(c, ranks, id, Budget(c))
        if not okA then GameTooltip:AddLine(whyA, 1, 0.4, 0.3, true) end
        GameTooltip:AddLine(L["Linksklick: Punkt dazu · Rechtsklick: Punkt zurück"], 0.5, 0.5, 0.5)
    end
    GameTooltip:Show()
end

local function TalentButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edges = {}
    for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", "h" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "h" }, { "TOPLEFT", "BOTTOMLEFT", "v" }, { "TOPRIGHT", "BOTTOMRIGHT", "v" } }) do
        local t = b:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(1, 1, 1, 1)
        t:SetPoint(p[1], b, p[1]); t:SetPoint(p[2], b, p[2])
        if p[3] == "h" then t:SetHeight(2) else t:SetWidth(2) end
        b.edges[i] = t
    end
    b.rank = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.rank:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -4)
    b.dot = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.dot:SetSize(8, 8); b.dot:SetPoint("TOPLEFT", -2, 2); b.dot:SetColorTexture(1, 1, 1, 1)
    b:SetScript("OnEnter", Tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self, button)
        local c = Data()
        if not (c and edit.draft) then return end
        local ok, why
        if button == "RightButton" then ok, why = B.RemovePoint(c, edit.draft, self.nodeID)
        else ok, why = B.AddPoint(c, edit.draft, self.nodeID, Budget(c)) end
        if ok then edit.dirty = true; TP.RefreshPlanner()
        elseif why then
            if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(why, 1, 0.3, 0.2) end
        end
        if GameTooltip:IsOwned(self) then Tooltip(self) end
    end)
    return b
end

local function SetEdge(b, r, g, bl, a) for _, t in ipairs(b.edges) do t:SetVertexColor(r, g, bl, a or 1) end end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local LEFT_W, TREE_W, TOP = 210, 220, -58

local function Build()
    win = ns.Kit.Window({ name = "GuildPrideTalentPlanner", title = L["Talentplaner"], width = LEFT_W + 3 * TREE_W + 48, height = 600,
        sub = L["Builds planen und speichern. Im Talentfenster markiert GuildPride dann, was passt, was fehlt und was abweicht. Es werden nie Talente verteilt."] })
    TP.win = win
    local K = ns.Kit

    -- Meine Builds
    local left = K.Card(win, L["Meine Builds"])
    left:SetPoint("TOPLEFT", 14, TOP); left:SetSize(LEFT_W, 520)
    win.buildRows = {}
    for i = 1, 10 do
        local r = CreateFrame("Button", nil, left)
        r:SetSize(LEFT_W - 16, 20); r:SetPoint("TOPLEFT", 8, -30 - (i - 1) * 21)
        r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); ns.Paint(r.hl, "glow", 0.18)
        r:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
        r.text = r:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
        r.text:SetPoint("LEFT", 4, 0); r.text:SetPoint("RIGHT", -4, 0); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
        r:SetScript("OnClick", function(self) if self.id and self.id ~= edit.id then Leave(function() TP.Select(self.id) end) end end)
        win.buildRows[i] = r
    end
    win.noBuilds = left:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    win.noBuilds:SetPoint("TOPLEFT", 12, -34); win.noBuilds:SetPoint("RIGHT", -12, 0); win.noBuilds:SetJustifyH("LEFT")
    win.noBuilds:SetText(L["Noch keine Builds. „Neu …“ legt einen an, z. B. Leveling, PvE DPS, PvE Tank, PvP oder Raid."])

    local function Btn(text, col, row, fn)
        local b = K.Button(left, text, (LEFT_W - 22) / 2, fn)
        b:SetPoint("TOPLEFT", 8 + col * ((LEFT_W - 22) / 2 + 6), -250 - row * 28)
        return b
    end
    win.bNew = Btn(L["Neu …"], 0, 0, function()
        Leave(function()
            ns.AskLine(L["Name des Builds (z. B. Leveling, PvE DPS, PvE Tank, PvP, Raid)"], "PvE DPS", function(text)
                local id, why = B.New(text, { level = TP.MAX_LEVEL })
                if id then TP.Select(id) elseif why then print("GuildPride: " .. why) end
            end)
        end)
    end)
    win.bCopy = Btn(L["Duplizieren"], 1, 0, function()
        Leave(function() local id = edit.id and B.Copy(edit.id); if id then TP.Select(id) end end)
    end)
    win.bRename = Btn(L["Umbenennen …"], 0, 1, function()
        local ch = Mine(); local b = ch and edit.id and ch.builds[edit.id]
        if b then ns.AskLine(L["Neuer Name des Builds"], b.name, function(text) B.Rename(edit.id, text); TP.RefreshPlanner() end) end
    end)
    win.bDelete = Btn(L["Löschen"], 1, 1, function()
        local ch = Mine(); local b = ch and edit.id and ch.builds[edit.id]
        if b then ns.Popup("GUILDPRIDE_TALENT_DELETE", b.name, nil, edit.id) end
    end)
    win.bActive = Btn(L["Als Ziel"], 0, 2, function()
        if edit.id then B.SetActive(edit.id); TP.RefreshPlanner() end
    end)
    win.bNote = Btn(L["Notiz …"], 1, 2, function()
        local ch = Mine(); local b = ch and edit.id and ch.builds[edit.id]
        if b then ns.AskLine(L["Beschreibung oder Notiz zum Build"], b.note or "", function(text) B.SetNote(edit.id, text); TP.RefreshPlanner() end) end
    end)
    win.bLevel = Btn(L["Zielstufe …"], 0, 3, function()
        if not edit.draft then return end
        ns.AskLine(L["Für welche Stufe ist der Build? (10–60)"], tostring(edit.draft.level or TP.MAX_LEVEL), function(text)
            local lvl = ns.Bounded(tonumber(text), 10, 100)
            if lvl then edit.draft.level = math.floor(lvl); edit.dirty = true; TP.RefreshPlanner() end
        end)
    end)
    win.bExport = Btn(L["Export"], 1, 3, function()
        local ch = Mine(); local b = ch and edit.id and ch.builds[edit.id]
        local text = b and B.Export(b)
        if text and ns.ShowCopy then ns.ShowCopy(L["Build als Text (zum Weitergeben)"], text)
        elseif text then ns.AskLine(L["Build als Text (zum Weitergeben)"], text, function() end) end
    end)
    win.bImport = Btn(L["Import …"], 0, 4, function()
        Leave(function()
            ns.Popup("GUILDPRIDE_TALENT_IMPORT", L["Build-Text einfügen (GPT1;…)"], nil, function(text)
                local id, err = TP.ImportText(text)
                if id then TP.Select(id) else print("GuildPride: " .. tostring(err)) end
            end)
        end)
    end)
    win.bMarks = Btn("", 1, 4, function()
        if TP.Marks then TP.Marks.SetWanted(not TP.Marks.Wanted()) end
        TP.RefreshPlanner()
    end)
    win.info = left:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    win.info:SetPoint("TOPLEFT", 10, -392); win.info:SetPoint("RIGHT", -10, 0)
    win.info:SetJustifyH("LEFT"); win.info:SetJustifyV("TOP")

    -- Talentbäume
    win.trees = {}
    for i = 1, 3 do
        local card = K.Card(win, "")
        card:SetPoint("TOPLEFT", 14 + LEFT_W + 8 + (i - 1) * (TREE_W + 8), TOP)
        card:SetSize(TREE_W, 420)
        card.buttons = {}
        win.trees[i] = card
    end
    win.missing = win:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
    win.missing:SetPoint("TOPLEFT", 14 + LEFT_W + 24, TOP - 40); win.missing:SetWidth(3 * TREE_W - 20)
    win.missing:SetJustifyH("LEFT")
    win.readNow = K.Button(win, L["Talentdaten jetzt einlesen"], 200, function()
        local _, why = D.Read()
        if why then print("GuildPride: " .. why) end
        TP.RefreshPlanner()
    end)
    win.readNow:SetPoint("TOPLEFT", win.missing, "BOTTOMLEFT", 0, -10)

    -- Status, Vergleich, Speichern
    win.status = win:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    win.status:SetPoint("TOPLEFT", 14 + LEFT_W + 8, TOP - 428); win.status:SetWidth(3 * TREE_W + 16)
    win.status:SetJustifyH("LEFT"); win.status:SetJustifyV("TOP")
    win.bSave = K.Button(win, L["Speichern"], 110, function()
        if edit.id and edit.draft then B.Save(edit.id, edit.draft); edit.dirty = false; TP.RefreshPlanner() end
    end)
    win.bSave:SetPoint("BOTTOMLEFT", 14 + LEFT_W + 8, 14)
    win.bUndo = K.Button(win, L["Verwerfen"], 110, function() if edit.id then TP.Select(edit.id) end end)
    win.bUndo:SetPoint("LEFT", win.bSave, "RIGHT", 6, 0)
    win.bFromCurrent = K.Button(win, L["Meine Talente übernehmen"], 190, function()
        local c = Data()
        local cur = c and D.Current(c)
        if not (cur and edit.draft) then return end
        local d = B.DraftFromCurrent(c, cur)
        edit.draft.ranks, edit.draft.order, edit.dirty = d.ranks, d.order, true
        TP.RefreshPlanner()
    end)
    win.bFromCurrent:SetPoint("LEFT", win.bUndo, "RIGHT", 6, 0)
    win.bClear = K.Button(win, L["Alle Punkte zurück"], 150, function()
        if edit.draft then edit.draft.ranks, edit.draft.order, edit.dirty = {}, {}, true; TP.RefreshPlanner() end
    end)
    win.bClear:SetPoint("LEFT", win.bFromCurrent, "RIGHT", 6, 0)
    win.bCompare = K.Button(win, L["Vergleich …"], 120, function() TP.OpenCompare() end)
    win.bCompare:SetPoint("LEFT", win.bClear, "RIGHT", 6, 0)

    win:SetScript("OnShow", function() TP.RefreshPlanner() end)
    win:SetScript("OnHide", function()
        -- Entwurf bleibt bis zum nächsten Öffnen erhalten; gespeichert wird nur mit „Speichern“
    end)
end

-- Ein Baum
local function PaintTree(card, c, t, cmp)
    local list = c.byTree[t] or {}
    local rows, cols = math.max(1, c.rows[t] or 1), math.max(1, c.cols[t] or 1)
    local cell = math.min(44, math.floor(360 / rows), math.floor((TREE_W - 16) / cols))
    local size = math.max(18, cell - 8)
    local x0 = (TREE_W - cols * cell) / 2
    local ranks = edit.draft and edit.draft.ranks or {}
    local budget = Budget(c)
    local spent = B.Spent(c, ranks, t)
    card.title:SetText(("%s  |cffffd100%d|r"):format(D.TreeName(c, t), spent))
    for i, id in ipairs(list) do
        local n = c.nodes[id]
        local b = card.buttons[i] or TalentButton(card)
        card.buttons[i] = b
        b.nodeID = id
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", card, "TOPLEFT", x0 + (n.col - 1) * cell + (cell - size) / 2, -32 - (n.row - 1) * cell)
        b.icon:SetTexture(n.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local r = ranks[id] or 0
        b.rank:SetText(("%d/%d"):format(r, n.max))
        local canAdd = edit.draft and B.CanAdd(c, ranks, id, budget)
        if r >= n.max then SetEdge(b, 1, 0.82, 0.1); b.icon:SetDesaturated(false); b.rank:SetTextColor(1, 0.82, 0.1)
        elseif r > 0 then SetEdge(b, 0.3, 0.9, 0.3); b.icon:SetDesaturated(false); b.rank:SetTextColor(0.4, 1, 0.4)
        elseif canAdd then SetEdge(b, 0.6, 0.6, 0.6); b.icon:SetDesaturated(false); b.rank:SetTextColor(0.9, 0.9, 0.9)
        else SetEdge(b, 0.25, 0.25, 0.25); b.icon:SetDesaturated(true); b.rank:SetTextColor(0.5, 0.5, 0.5) end
        local s = cmp and cmp.nodes[id]
        local col = s and CMP_COLOR[s.status]
        b.dot:SetShown(col ~= nil)
        if col then b.dot:SetVertexColor(col[1], col[2], col[3]) end
        b:Show()
    end
    for i = #list + 1, #card.buttons do card.buttons[i]:Hide() end
end

local function CompareText(c, cmp, draftBuild, cur)
    if not cmp then return "|cffaaaaaa" .. L["Vergleich mit deinen Talenten: nicht lesbar."] .. "|r" end
    local parts = {
        (L["%d von %d Zielpunkten korrekt"]):format(cmp.correct, cmp.target),
        (L["%d offen"]):format(cmp.missing),
        (cmp.wrong > 0 and "|cffff6050" or "") .. (L["%d abweichend"]):format(cmp.wrong) .. (cmp.wrong > 0 and "|r" or ""),
        (L["Fortschritt %d %%"]):format(cmp.percent),
    }
    local line = L["Vergleich mit deinen Talenten:"] .. " " .. table.concat(parts, " · ")
    local nextId, why = B.Next(c, draftBuild, cur)
    if nextId then line = line .. "\n|cff40ff40" .. (L["Nächster Punkt: %s"]):format(D.Name(c, nextId)) .. "|r"
    elseif why then line = line .. "\n|cffaaaaaa" .. why .. "|r" end
    return line
end

function TP.RefreshPlanner()
    if not (win and win:IsShown()) then return end
    EnsureSelection()
    local ch = Mine()
    local c = Data()
    -- Builds links
    local list = B.List(ch)
    for i, r in ipairs(win.buildRows) do
        local e = list[i]
        r.id = e and e.id
        r:SetShown(e ~= nil)
        if e then
            local mark = (ch.active == e.id) and "|cff40ff40★|r " or ""
            local dirty = (e.id == edit.id and edit.dirty) and " *" or ""
            r.text:SetText(mark .. (e.id == edit.id and "|cffffd100" or "|cffe6e0da") .. e.b.name .. dirty .. "|r")
            r.hl:SetShown(e.id == edit.id)
        end
    end
    win.noBuilds:SetShown(#list == 0)
    local has = edit.draft ~= nil
    for _, b in ipairs({ win.bCopy, win.bRename, win.bDelete, win.bActive, win.bNote, win.bLevel, win.bExport, win.bSave, win.bUndo, win.bFromCurrent, win.bClear, win.bCompare }) do
        b:SetEnabled(has)
    end
    win.bSave:SetEnabled(has and edit.dirty)
    win.bUndo:SetEnabled(has and edit.dirty)
    win.bActive:SetEnabled(has and ch.active ~= edit.id)
    win.bNew:SetEnabled(#list < B.MAX_BUILDS)
    win.bMarks:SetText(TP.Marks and TP.Marks.Wanted() and L["Markierung: an"] or L["Markierung: aus"])

    -- Daten da?
    win.missing:SetShown(c == nil)
    win.readNow:SetShown(c == nil)
    for _, card in ipairs(win.trees) do card:SetShown(c ~= nil) end
    if not c then
        win.missing:SetText((L["Für deine Klasse liegen noch keine Talentdaten vor. Sie kommen direkt aus dem Spiel: Talentfenster einmal öffnen oder „Talentdaten jetzt einlesen“ klicken. Ab Stufe 10 nötig. Grund: %s"]):format(tostring(D.lastProblem or "–")))
        win.status:SetText("")
        win.info:SetText("")
        return
    end
    local cur = D.Current(c)
    TP.lastCurrent = cur
    local b = ch and edit.id and ch.builds[edit.id]
    local draftBuild = edit.draft and { ranks = edit.draft.ranks, order = edit.draft.order, class = ch.class, hash = b and b.hash } or nil
    local cmp = draftBuild and cur and B.Compare(c, draftBuild, cur)
    for t, card in ipairs(win.trees) do
        if t <= #c.trees then PaintTree(card, c, t, cmp) else card:Hide() end
    end

    -- Build-Informationen
    if b then
        local spent = {}
        for t = 1, #c.trees do spent[t] = B.Spent(c, edit.draft.ranks, t) end
        local total = B.Total(c, edit.draft.ranks)
        local className = UnitClass("player")
        local info = {
            "|cffffd100" .. b.name .. (edit.dirty and " *" or "") .. "|r" .. (ch.active == edit.id and ("  |cff40ff40" .. L["(Ziel)"] .. "|r") or ""),
            (L["Klasse: %s"]):format(tostring(className)),
            (L["Deine Stufe: %d · Build für Stufe %d"]):format(ns.Bounded(UnitLevel("player"), 1, 100) or 0, edit.draft.level or TP.MAX_LEVEL),
            (L["Punkte: %s = %d von %d"]):format(table.concat(spent, "/"), total, Budget(c)),
        }
        if b.note then info[#info + 1] = "|cffaaaaaa" .. b.note .. "|r" end
        win.info:SetText(table.concat(info, "\n"))
    else
        win.info:SetText("")
    end

    -- Probleme und Vergleich
    local lines = {}
    if draftBuild then
        local problems = B.Validate(c, draftBuild, Budget(c))
        for i, p in ipairs(problems) do
            if i > 3 then lines[#lines + 1] = (L["… und %d weitere"]):format(#problems - 3); break end
            lines[#lines + 1] = (p.soft and "|cffffb040" or "|cffff6050") .. p.text .. "|r"
        end
        lines[#lines + 1] = CompareText(c, cmp, draftBuild, cur)
    else
        lines[#lines + 1] = "|cffaaaaaa" .. L["Links einen Build wählen oder mit „Neu …“ anlegen."] .. "|r"
    end
    for _, p in ipairs(c.problems or {}) do lines[#lines + 1] = "|cffaaaaaa" .. L["Hinweis zu den Daten:"] .. " " .. p .. "|r" end
    win.status:SetText(table.concat(lines, "\n"))
end

---------------------------------------------------------------------
-- Vergleich als Liste
---------------------------------------------------------------------
local cmpWin
function TP.OpenCompare()
    local c = Data()
    local ch = Mine()
    if not (c and edit.draft) then return end
    if not cmpWin then
        cmpWin = ns.ListWindow({ name = "GuildPrideTalentCompare", title = L["Build-Vergleich"], rows = 18, width = 460,
            sub = L["Zielbuild gegen deine tatsächlich gesetzten Talente."], empty = L["Deine Talente sind gerade nicht lesbar."] })
    end
    local cur = D.Current(c)
    local build = { ranks = edit.draft.ranks, order = edit.draft.order, class = ch.class }
    local cmp = cur and B.Compare(c, build, cur)
    local lines = {}
    if cmp then
        lines[#lines + 1] = (L["Fortschritt: %d %%"]):format(cmp.percent) .. " · " .. (L["%d von %d Zielpunkten korrekt"]):format(cmp.correct, cmp.target)
        local function Section(title, list, color, fmt)
            if #list == 0 then return end
            lines[#lines + 1] = color .. title .. (" (%d)"):format(#list) .. "|r"
            for _, id in ipairs(list) do
                local s = cmp.nodes[id]
                lines[#lines + 1] = "   " .. D.Name(c, id) .. " – " .. fmt(s) .. " |cff888888(" .. D.TreeName(c, c.nodes[id].tree) .. ")|r"
            end
        end
        Section(L["Fehlende Talentpunkte"], cmp.lists.todo, "|cffffd100", function(s) return (L["%d/%d, noch %d"]):format(s.have, s.target, s.target - s.have) end)
        Section(L["Abweichende Talente"], cmp.lists.wrong, "|cffff6050", function(s)
            return s.target > 0 and (L["%d statt %d"]):format(s.have, s.target) or (L["%d/%d, nicht im Zielbuild"]):format(s.have, s.max)
        end)
        Section(L["Korrekte Talente"], cmp.lists.ok, "|cff40ff40", function(s) return ("%d/%d"):format(s.have, s.max) end)
    end
    cmpWin:SetLines(lines)
    cmpWin:Show()
end

---------------------------------------------------------------------
-- Öffnen
---------------------------------------------------------------------
function TP.OpenPlanner(on)
    if not win then Build() end
    if on == nil then on = not win:IsShown() end
    if not on then win:Hide(); return end
    if not Data() then ns.Try(D.Read) end
    win:Show()
    TP.RefreshPlanner()
end

-- Import-Text als neuen Build anlegen (nur eigene Klasse); gibt id oder nil, Grund zurück
function TP.ImportText(text)
    local b, why = B.Import(text)
    if not b then return nil, why end
    if b.class ~= MyClass() then return nil, L["Build gehört zu einer anderen Klasse."] end
    local c = Data()
    if c then
        for id in pairs(b.ranks) do
            if not c.nodes[id] then return nil, L["Build enthält Talente, die es nicht mehr gibt."] end
        end
    end
    return B.New(b.name or L["Import"], b)
end

-- Nach Talentänderungen im Spiel den Vergleich im offenen Planer nachziehen
local oldChanged = TP.Changed
function TP.Changed(why)
    if oldChanged then ns.Try(oldChanged, why) end
    if win and win:IsShown() then TP.RefreshPlanner() end
end

ns.Command({ "talente", "talent", "talents", "talentplaner" }, function(rest)
    rest = strtrim(rest or ""):lower()
    if rest == "diagnose" or rest == "debug" then TP.Diagnose(); return end
    TP.OpenPlanner()
end)

---------------------------------------------------------------------
-- /gp talente diagnose: was der Client liefert (zum Kopieren für Fehlerberichte)
---------------------------------------------------------------------
function TP.Lines()
    local out = {}
    local class = MyClass()
    local c = Data()
    out[#out + 1] = ("Talentplaner · %s · %s"):format(tostring(class), tostring(c and c.build or (GetBuildInfo and select(2, GetBuildInfo())) or "?"))
    if not c then
        out[#out + 1] = "Daten: FEHLT – " .. tostring(D.lastProblem or "?")
    else
        local n, pre, gates, named = 0, 0, 0, 0
        for _, node in pairs(c.nodes) do
            n = n + 1
            if #node.pre > 0 then pre = pre + 1 end
            if (node.req or 0) > 0 then gates = gates + 1 end
            if node.name then named = named + 1 end
        end
        local trees = {}
        for i, t in ipairs(c.trees) do trees[i] = ("%s (%d Reihen, %d Spalten)"):format(D.TreeName(c, i), c.rows[i] or 0, c.cols[i] or 0) end
        out[#out + 1] = ("Daten: Baum %s, %d Talente, %d mit Namen, %d mit Voraussetzung, %d mit Reihen-Sperre, max. %d Punkte"):format(
            tostring(c.tree), n, named, pre, gates, D.MaxPoints(c))
        out[#out + 1] = "Bäume: " .. table.concat(trees, " · ")
        if c.obs then out[#out + 1] = ("Punkte jetzt: %s auf Stufe %s"):format(tostring(c.obs.pts), tostring(c.obs.level)) end
        for _, p in ipairs(c.problems or {}) do out[#out + 1] = "Hinweis: " .. p end
        local cur = D.Current(c)
        out[#out + 1] = cur and ("Verteilung lesbar: %s, frei %s"):format(table.concat(cur.spent, "/"), tostring(cur.free)) or "Verteilung: FEHLT"
    end
    local m = TP.Marks and TP.Marks.state or {}
    out[#out + 1] = ("Talentfenster: %s, %d Knöpfe, %d markiert%s"):format(m.attached and "angebunden" or "nicht geladen", m.buttons or 0, m.marked or 0,
        m.reason and (" – " .. m.reason) or "")
    local build = B.Active()
    out[#out + 1] = build and ("Zielbuild: %s (%d Talente)"):format(build.name, #B.DefaultOrder(c, build.ranks)) or "Zielbuild: keiner"
    return out
end
function TP.Diagnose()
    local lines = TP.Lines()
    if ns.ShowCopy then ns.ShowCopy(L["Talentplaner: Diagnose"], table.concat(lines, "\n"))
    else for _, l in ipairs(lines) do print(l) end end
end
