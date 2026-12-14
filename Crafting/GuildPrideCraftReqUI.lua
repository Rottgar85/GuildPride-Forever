-- GuildPride Handwerk: Fenster und Hinweis für Handwerksanfragen (/gp handwerksanfragen)
-- Logik und Nachrichten: GuildPrideCraftReq.lua. Hier nur die Anzeige:
--   Hinweisfenster bei einer neuen Anfrage (Item, Spieler, Stufe, Beruf, Rezept, Material, Annehmen/Ablehnen)
--   Liste „An dich“ (Anfragen, angenommene Aufträge) und „Von dir“ (deine eigenen Anfragen) mit Knöpfen
-- GuildPride bewegt nie Gegenstände, Gold oder Material: „Fertig“ meldest du selbst.
local ADDON, ns = ...
local L = ns.L
local R = ns.CraftReq

local function Short(n) return Ambiguate and Ambiguate(tostring(n or "?"), "guild") or tostring(n) end
local COLORS = { new = "|cffffd100", asking = "|cffffd100", open = "|cffffd100", accepted = "|cff66ccff", working = "|cff66ccff",
                 done = "|cff40ff40", declined = "|cffff6060", taken = "|cff888888", closed = "|cff888888", cancelled = "|cff888888" }

-- Material eines Rezepts: „2× Eisenbarren, 1× Leder“ (aus dem Zutaten-Cache, sonst leer)
local function Materials(recipe)
    local Craft = ns.Craft
    local list = Craft and Craft.KnownReagents and Craft.KnownReagents(recipe)
    if type(list) ~= "table" or #list == 0 then return nil end
    local parts = {}
    for i, r in ipairs(list) do
        if i > 6 then parts[#parts + 1] = "…"; break end
        local id, n = tonumber(r[1]), tonumber(r[2]) or 1
        if id then parts[#parts + 1] = ("%d× %s"):format(n, R.ItemName(id)) end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

local function JobText(job)
    local lines = {
        (L["%s ist Stufe %d und könnte %s gebrauchen."]):format(Short(job.who), job.lvl or 0, R.ItemLink(job.item)),
        (L["Beruf: %s"]):format(job.prof or "?") .. "  ·  " .. (L["Rezept: %s"]):format((ns.Crafts and ns.Crafts.RecipeName and ns.Crafts.RecipeName(job.recipe)) or ("#" .. tostring(job.recipe))),
    }
    local mats = Materials(job.recipe)
    if mats then lines[#lines + 1] = (L["Material: %s"]):format(mats) end
    lines[#lines + 1] = "|cff888888" .. (L["Angefragt: %s"]):format(ns.FormatDate and ns.FormatDate(job.t or 0, "short") or tostring(job.t)) .. "|r"
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------
-- Hinweisfenster
---------------------------------------------------------------------
local pop
local function Popup()
    if pop then return pop end
    pop = ns.Kit.Window({ name = "GuildPrideCraftReqPopup", title = L["Handwerksanfrage"], width = 470, height = 215,
        sub = L["Du kannst es herstellen. GuildPride bewegt nie Gegenstände oder Gold."] })
    pop.icon = pop:CreateTexture(nil, "ARTWORK")
    pop.icon:SetSize(40, 40); pop.icon:SetPoint("TOPLEFT", 16, -60)
    pop.body = pop:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    pop.body:SetPoint("TOPLEFT", pop.icon, "TOPRIGHT", 12, 2); pop.body:SetPoint("RIGHT", -16, 0)
    pop.body:SetJustifyH("LEFT"); pop.body:SetJustifyV("TOP")
    pop.hit = CreateFrame("Frame", nil, pop)
    pop.hit:SetAllPoints(pop.icon); pop.hit:EnableMouse(true)
    pop.hit:SetScript("OnEnter", function()
        if pop.job and GameTooltip then GameTooltip:SetOwner(pop.hit, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(pop.job.item); GameTooltip:Show() end
    end)
    pop.hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pop.yes = ns.Kit.Button(pop, L["Annehmen"], 120, function()
        if pop.key then
            local ok, why = R.Accept(pop.key)
            if not ok and why == "send" then ns.Print(L["Handwerksanfrage: Der Auftraggeber ist gerade nicht erreichbar."]) end
        end
        pop:Hide()
    end)
    pop.yes:SetPoint("BOTTOMLEFT", 16, 16)
    pop.no = ns.Kit.Button(pop, L["Ablehnen"], 120, function() if pop.key then R.Decline(pop.key) end; pop:Hide() end)
    pop.no:SetPoint("LEFT", pop.yes, "RIGHT", 8, 0)
    pop.later = ns.Kit.Button(pop, L["Später"], 100, function() pop:Hide() end)
    pop.later:SetPoint("LEFT", pop.no, "RIGHT", 8, 0)
    return pop
end

function R.ShowPopup(key, job)
    if InCombatLockdown and InCombatLockdown() then return false end
    if not (ns.Kit and ns.Kit.Window and ns.SkinDialog) then return false end   -- Oberfläche noch nicht geladen
    local p = Popup()
    p.key, p.job = key, job
    p.icon:SetTexture((ns.AH and ns.AH.ItemIcon and ns.AH.ItemIcon(job.item)) or 134400)
    p.body:SetText(JobText(job))
    p:Show()
    return true
end

R.onNew = function(key, job) R.ShowPopup(key, job) end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win

local function Entries()
    local out = {}
    for _, e in ipairs(R.JobList()) do out[#out + 1] = { kind = "job", id = e.key, job = e.job } end
    for _, e in ipairs(R.OwnList()) do out[#out + 1] = { kind = "own", id = e.oid, rec = e.rec } end
    return out
end

local function Selected()
    for _, x in ipairs(win.items or {}) do if x.id == win.selected then return x end end
end

function R.Refresh()
    if not (win and win:IsShown()) then return end
    win.items = Entries()
    local lines = {}
    for _, x in ipairs(win.items) do
        local color, text, who, item, st
        if x.kind == "job" then
            st = x.job.st; who = Short(x.job.who); item = x.job.item
            text = L["An dich"]
        else
            st = x.rec.st; who = x.rec.by and Short(x.rec.by) or "–"; item = x.rec.item
            text = L["Von dir"]
        end
        color = COLORS[st] or "|cffe6e0da"
        lines[#lines + 1] = ("%s%s|r  |cff999999[%s]|r  %s  |cff999999%s|r"):format(
            color, R.StateText(st, x.kind == "own"), text, R.ItemName(item), x.kind == "job" and (L["von %s"]):format(who) or (L["Hersteller: %s"]):format(who))
    end
    win:SetLines(lines)
    local x = win.selected and Selected()
    if x then
        if x.kind == "job" then
            win.body:SetText(JobText(x.job))
        else
            local r = x.rec
            local sent = 0
            for _ in pairs(r.sent or {}) do sent = sent + 1 end
            win.body:SetText((L["Du brauchst %s (Stufe %d)."]):format(R.ItemLink(r.item), r.lvl or 0) .. "\n"
                .. (L["Status: %s"]):format(R.StateText(r.st, true)) .. (r.by and ("  ·  " .. (L["Hersteller: %s"]):format(Short(r.by))) or "")
                .. "\n|cff888888" .. (L["Angefragt: %s"]):format(ns.FormatDate and ns.FormatDate(r.t or 0, "short") or tostring(r.t))
                .. "  ·  " .. (L["%d Handwerker gefragt"]):format(sent) .. "|r")
        end
    else
        win.body:SetText("")
    end
    local job = x and x.kind == "job" and x.job
    local rec = x and x.kind == "own" and x.rec
    win.accept:SetEnabled(job and job.st == "new" or false)
    win.decline:SetEnabled(job and (job.st == "new" or job.st == "asking") or false)
    win.working:SetEnabled(job and job.st == "accepted" or false)
    win.done:SetEnabled(job and (job.st == "accepted" or job.st == "working") or false)
    win.give:SetEnabled(job and (job.st == "accepted" or job.st == "working") or false)
    win.cancel:SetEnabled(rec and (rec.st == "open" or rec.st == "accepted" or rec.st == "working" or rec.st == "declined") or false)
end
R.onChange = R.Refresh

local function Build()
    win = ns.ListWindow({ name = "GuildPrideCraftReq", title = L["Handwerksanfragen"], rows = 9, width = 640, extra = 150,
        sub = L["Anfragen an dich und deine eigenen. Der Auftraggeber vergibt jeden Auftrag nur einmal."],
        empty = L["Keine Handwerksanfragen."] })
    for i, row in ipairs(win.rows) do
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function()
            local x = win.items and win.items[i + win.offset]
            if x then win.selected = x.id; R.Refresh() end
        end)
        row:SetScript("OnEnter", function()
            local x = win.items and win.items[i + win.offset]
            if x and GameTooltip then
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(x.job and x.job.item or x.rec.item)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    win.body = win:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    win.body:SetPoint("TOPLEFT", 14, win.bottomY); win.body:SetWidth(610)
    win.body:SetJustifyH("LEFT"); win.body:SetJustifyV("TOP")
    local function Button(label, w, x, y, fn)
        local b = ns.Kit.Button(win, label, w, fn)
        b:SetHeight(22); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", x, y)
        return b
    end
    local function Do(fn)
        return function()
            local x = win.selected and Selected()
            if x then fn(x) end
            R.Refresh()
        end
    end
    win.accept = Button(L["Annehmen"], 100, 14, 44, Do(function(x) if x.kind == "job" then
        local ok, why = R.Accept(x.id)
        if not ok and why == "send" then ns.Print(L["Handwerksanfrage: Der Auftraggeber ist gerade nicht erreichbar."]) end
    end end))
    win.decline = Button(L["Ablehnen"], 100, 120, 44, Do(function(x) if x.kind == "job" then R.Decline(x.id) end end))
    win.working = Button(L["In Bearbeitung"], 130, 226, 44, Do(function(x) if x.kind == "job" then R.Report(x.id, "working") end end))
    win.done = Button(L["Fertig"], 90, 362, 44, Do(function(x) if x.kind == "job" then R.Report(x.id, "done") end end))
    win.give = Button(L["Abgeben"], 90, 458, 44, Do(function(x) if x.kind == "job" then R.Report(x.id, "give") end end))
    win.cancel = Button(L["Anfrage abbrechen"], 150, 14, 14, Do(function(x) if x.kind == "own" then R.Cancel(x.id) end end))
    Button(L["Jetzt suchen"], 130, 170, 14, function() ns.Try(R.Run, tonumber((UnitLevel("player"))) or 1, true) end)
    win:SetScript("OnShow", function() win.offset = 0; R.Refresh() end)
end

function R.Open(on)
    if not win then Build() end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then R.Refresh() end
end
function R.Window() return win end
