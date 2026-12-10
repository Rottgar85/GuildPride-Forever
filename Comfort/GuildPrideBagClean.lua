-- GuildPride: Taschen aufräumen (/gp aufraeumen, Knopf „Aufräumen“ am Händler; Schalter bagClean)
-- Ein Fenster mit Vorschlägen – nichts passiert von allein:
--   Verkaufen:   Graues mit Händlerpreis; Weißes nur, wenn der Verkaufs-Berater (GuildPrideCraftSell.lua)
--                „Händler“ sagt und ein AH-Preis bekannt ist. Am Händler hat jede Zeile einen Knopf
--                „Verkaufen“ – ein Klick verkauft genau diesen Stapel (Rückkauf beim Händler geht).
--   Entzaubern:  grüne bis lila Waffen und Rüstung, wenn deine Verzauberkunst reicht (sonst: welcher
--                Twink entzaubern kann; nur Handelbares)
--   Gildenbank:  was die Materialliste der Gilde noch sucht (GuildPrideStock.lua)
--   Eigene Bank: Handwerkswaren, die gerade weder Tracker noch Guide brauchen (wie „Mats einlagern“)
-- Nie vorgeschlagen: Quest-Gegenstände, Teile eines Ausrüstungssets, gesperrte Plätze, Verbesserungen
-- (Scales) und alles auf deiner Schutzliste. Grün und besser und Gebundenes wird nie zum Verkauf vorgeschlagen.
-- Gespeichert: GuildPrideDB.bagCleanKeep = { [itemID] = true } (Schutzliste, für alle Charaktere)
local ADDON, ns = ...
local L = ns.L

local BC = {}
ns.BagClean = BC

local ENCHANTING = 333
local WEAPON, ARMOR, TRADE, QUEST = 2, 4, 7, 12

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function BC.Wanted() return Opt("bagClean") end

---------------------------------------------------------------------
-- Schutzliste
---------------------------------------------------------------------
local function Keep()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.bagCleanKeep) ~= "table" then GuildPrideDB.bagCleanKeep = {} end
    return GuildPrideDB.bagCleanKeep
end
BC.Keep = Keep
function BC.IsKept(id) return id ~= nil and Keep()[id] == true end
function BC.ToggleKeep(id)
    if not id then return end
    local k = Keep()
    k[id] = not k[id] or nil
    return k[id] == true
end

---------------------------------------------------------------------
-- Rechnen (rein, getestet)
---------------------------------------------------------------------
-- Nötige Verzauberkunst für eine Gegenstandsstufe (Classic, grob): bis 20 → 1, dann je 5 Stufen +25
function BC.DisenchantSkill(ilvl)
    ilvl = tonumber(ilvl) or 0
    if ilvl <= 20 then return 1 end
    return math.min(300, 25 * math.ceil((ilvl - 20) / 5))
end

-- items: { { bag, slot, id, name, quality, price, count, bound, classID, ilvl, quest, set, noValue, locked, upgrade } }
-- ctx: { keep = { [id] = true }, deSkill = Stufe oder nil, deAlt = Name oder nil,
--        stock = { [id] = noch gesucht }, wanted = { [id] = Menge } oder nil (dann keine Bank-Vorschläge),
--        advice = function(id, count, bound) → { verdict, ah, reason } oder nil }
-- → { sell, de, guild, bank, kept }, Summe der Verkaufsvorschläge in Kupfer
function BC.Classify(items, ctx)
    ctx = ctx or {}
    local keep = ctx.keep or {}
    local out = { sell = {}, de = {}, guild = {}, bank = {}, kept = {} }
    local total = 0
    local function Put(list, it, reason)
        it.reason = reason
        list[#list + 1] = it
    end
    for _, it in ipairs(items or {}) do
        local q, price, count = tonumber(it.quality) or 1, tonumber(it.price) or 0, tonumber(it.count) or 1
        local gear = it.classID == WEAPON or it.classID == ARMOR
        if not it.id or it.locked then
            -- gesperrt (wird gerade bewegt): nichts
        elseif keep[it.id] then
            Put(out.kept, it, L["auf deiner Schutzliste"])
        elseif it.quest or it.classID == QUEST or it.set or it.upgrade then
            -- Quest, Ausrüstungsset, Verbesserung: nie vorschlagen
        elseif q == 0 and price > 0 and not it.noValue then
            Put(out.sell, it, L["Schrott"])
            total = total + price * count
        elseif (ctx.stock or {})[it.id] and (ctx.stock[it.id] or 0) > 0 then
            Put(out.guild, it, (L["Gilde sammelt das: noch %d gesucht"]):format(ctx.stock[it.id]))
        elseif gear and q >= 2 and q <= 4 and ctx.deSkill and ctx.deSkill >= BC.DisenchantSkill(it.ilvl) then
            Put(out.de, it, (L["Entzaubern (Verzauberkunst %d)"]):format(BC.DisenchantSkill(it.ilvl)))
        elseif gear and q >= 2 and q <= 4 and ctx.deAlt and not it.bound then
            Put(out.de, it, (L["Twink %s kann es entzaubern"]):format(ctx.deAlt))
        elseif q == 1 and not it.bound and price > 0 and not it.noValue and ctx.advice then
            local a = ctx.advice(it.id, count, it.bound)
            if type(a) == "table" and a.verdict == "vendor" and a.ah then
                Put(out.sell, it, a.reason or L["AH bringt kaum mehr"])
                total = total + price * count
            elseif it.classID == TRADE and ctx.wanted and not ctx.wanted[it.id] then
                Put(out.bank, it, L["Handwerkswaren – an der Bank „Mats einlagern“"])
            end
        elseif it.classID == TRADE and q <= 1 and ctx.wanted and not ctx.wanted[it.id] then
            Put(out.bank, it, L["Handwerkswaren – an der Bank „Mats einlagern“"])
        end
    end
    -- Wertvolles zuerst
    local function ByValue(a, b)
        local va, vb = (tonumber(a.price) or 0) * (tonumber(a.count) or 1), (tonumber(b.price) or 0) * (tonumber(b.count) or 1)
        if va ~= vb then return va > vb end
        if a.id ~= b.id then return a.id < b.id end
        if a.bag ~= b.bag then return (a.bag or 0) < (b.bag or 0) end
        return (a.slot or 0) < (b.slot or 0)
    end
    for _, list in pairs(out) do table.sort(list, ByValue) end
    return out, total
end

-- Zeilen fürs Fenster: Überschriften und Einträge { head = Text } | { item, action = "sell"|"de"|"guild"|"bank"|"kept" }
local SECTIONS = { { "sell", "Verkaufen" }, { "de", "Entzaubern" }, { "guild", "In die Gildenbank" }, { "bank", "In die eigene Bank" } }
function BC.Rows(groups, total, showKept)
    local rows = {}
    for _, s in ipairs(SECTIONS) do
        local list = groups[s[1]] or {}
        if #list > 0 then
            local head = L[s[2]] .. (" (%d)"):format(#list)
            if s[1] == "sell" and (total or 0) > 0 then head = head .. " – " .. (L["zusammen %s"]):format(BC.Money(total)) end
            rows[#rows + 1] = { head = head }
            for _, it in ipairs(list) do rows[#rows + 1] = { item = it, action = s[1] } end
        end
    end
    if showKept and #(groups.kept or {}) > 0 then
        rows[#rows + 1] = { head = L["Geschützt"] .. (" (%d)"):format(#groups.kept) }
        for _, it in ipairs(groups.kept) do rows[#rows + 1] = { item = it, action = "kept" } end
    end
    return rows
end

function BC.Money(c)
    if ns.AH and ns.AH.Money then return ns.AH.Money(c) end
    return ("%dg %ds %dc"):format(math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end

---------------------------------------------------------------------
-- Spiel: Taschen lesen
---------------------------------------------------------------------
local Secret = ns.IsSecret
local function Call(f, ...)
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end

function BC.Scan()
    local out, C = {}, C_Container
    local info = C_Item and C_Item.GetItemInfo
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo and info) then return out end
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, tonumber((Call(C.GetContainerNumSlots, bag))) or 0 do
            local x = Call(C.GetContainerItemInfo, bag, slot)
            if type(x) == "table" and x.itemID and not Secret(x.itemID) then
                local name, _, quality, ilvl, _, _, _, _, _, icon, price, classID, _, bindType = info(x.hyperlink or x.itemID)
                local q = Call(C.GetContainerItemQuestInfo, bag, slot)
                local inSet = Call(C.GetContainerItemEquipmentSetInfo, bag, slot)
                local bound = x.isBound
                if bound == nil then bound = bindType == 1 or bindType == 4 end
                out[#out + 1] = { bag = bag, slot = slot, id = x.itemID, link = x.hyperlink, name = name or x.itemName,
                    icon = x.iconFileID or icon, quality = x.quality or quality, price = price or 0, count = x.stackCount or 1,
                    bound = bound and true or false, classID = classID, ilvl = ilvl, noValue = x.hasNoValue, locked = x.isLocked,
                    quest = type(q) == "table" and (q.isQuestItem or (q.questID or 0) > 0) or false, set = inSet and true or false }
            end
        end
    end
    return out
end

local function IsUpgrade(link)
    local Cmp = ns.Scales and ns.Scales.Compare
    if not (link and Cmp and Cmp.Verdict) then return false end
    local ok, v = pcall(Cmp.Verdict, link)
    return ok and v == "up"
end

function BC.Context()
    local ctx = { keep = Keep() }
    local Craft = ns.Craft
    if Craft and Craft.Skill then ctx.deSkill = Call(Craft.Skill, ENCHANTING) end
    if not ctx.deSkill and Craft and Craft.Chars then
        local me = Craft.Me and Craft.Me()
        for name, e in pairs(Craft.Chars()) do
            if name ~= me and type(e) == "table" and type(e.profs) == "table" and e.profs[ENCHANTING] then ctx.deAlt = Ambiguate(name, "short"); break end
        end
    end
    if ns.Stock and ns.Stock.List and IsInGuild and IsInGuild() then
        local ok, list = pcall(ns.Stock.List)
        ctx.stock = {}
        for _, s in ipairs(ok and type(list) == "table" and list or {}) do
            if s.item and (s.open or 0) > 0 then ctx.stock[s.item] = s.open end
        end
    end
    if ns.CraftBank and ns.CraftBank.Wanted then
        local ok, want = pcall(ns.CraftBank.Wanted)
        if ok and type(want) == "table" then ctx.wanted = want end
    end
    if ns.CraftSell and ns.CraftSell.Advice then
        ctx.advice = function(id, count, bound) local a = Call(ns.CraftSell.Advice, id, count, bound); return a end
    end
    return ctx
end

function BC.Suggestions()
    local items = BC.Scan()
    for _, it in ipairs(items) do
        if (it.classID == WEAPON or it.classID == ARMOR) and (it.quality or 0) >= 1 then it.upgrade = IsUpgrade(it.link) end
    end
    return BC.Classify(items, BC.Context())
end

---------------------------------------------------------------------
-- Verkaufen: nur auf Klick, nur am Händler, nur wenn genau dieser Gegenstand noch dort liegt
---------------------------------------------------------------------
local merchantOpen = false
function BC.MerchantOpen() return merchantOpen end

function BC.Sell(it)
    local C = C_Container
    if type(it) ~= "table" then return false end
    if InCombatLockdown() then ns.Print(L["Im Kampf nicht möglich."]); return false end
    if not merchantOpen then ns.Print(L["Verkaufen geht nur, solange ein Händler offen ist."]); return false end
    if BC.IsKept(it.id) or (tonumber(it.quality) or 0) >= 2 then return false end
    local x = C and C.GetContainerItemInfo and Call(C.GetContainerItemInfo, it.bag, it.slot)
    if type(x) ~= "table" or x.itemID ~= it.id or x.isLocked then
        ns.Print(L["Der Gegenstand liegt nicht mehr dort – Liste neu geladen."])
        if BC.Refresh then BC.Refresh() end
        return false
    end
    if not C.UseContainerItem then return false end
    return (pcall(C.UseContainerItem, it.bag, it.slot))
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local showKept = false
local COLOR = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }

local function RowText(r)
    if r.head then return "|cffffd100" .. r.head .. "|r" end
    local it = r.item
    local icon = it.icon and ("|T" .. tostring(it.icon) .. ":14:14:0:0|t ") or ""
    local name = ("|c%s%s|r"):format(COLOR[tonumber(it.quality) or 1] or COLOR[1], tostring(it.name or ("#" .. tostring(it.id))))
    local count = (tonumber(it.count) or 1) > 1 and (" ×%d"):format(it.count) or ""
    local value = r.action == "sell" and (tonumber(it.price) or 0) > 0 and ("  " .. BC.Money(it.price * (tonumber(it.count) or 1))) or ""
    return ("%s%s%s%s  |cff999999%s|r"):format(icon, name, count, value, it.reason or "")
end
BC.RowText = RowText

local function PaintButtons()
    if not win then return end
    for i, row in ipairs(win.rows) do
        local r = win.entries and win.entries[i + win.offset]
        local it = r and r.item
        row.sell:SetShown(it ~= nil and r.action == "sell" and merchantOpen)
        row.keep:SetShown(it ~= nil)
        if it then row.keep:SetText(r.action == "kept" and L["Freigeben"] or L["Schützen"]) end
    end
end

function BC.Refresh()
    if not (win and win:IsShown()) then return end
    local groups, total = BC.Suggestions()
    win.entries = BC.Rows(groups, total, showKept)
    local lines = {}
    for i, r in ipairs(win.entries) do lines[i] = RowText(r) end
    win.sub:SetText(merchantOpen and L["Am Händler: „Verkaufen“ verkauft genau diesen Stapel. Nichts geht von allein."]
        or L["Vorschläge – verkaufen kannst du am Händler mit einem Klick je Eintrag."])
    win:SetLines(lines)
end

local function Build()
    win = ns.ListWindow({ name = "GuildPrideBagClean", title = L["Taschen aufräumen"], rows = 16, width = 640, extra = 50,
        empty = L["Nichts zum Aufräumen – deine Taschen sind ordentlich."] })
    local basePaint = win.Paint
    function win:Paint() basePaint(self); PaintButtons() end
    for i, row in ipairs(win.rows) do
        row.text:SetPoint("RIGHT", -150, 0)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            local r = win.entries and win.entries[i + win.offset]
            local it = r and r.item
            if not it then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if it.bag and it.slot then GameTooltip:SetBagItem(it.bag, it.slot) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        local function Small(label, w)
            local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            b:SetSize(w, 18); b:SetText(label)
            if ns.SkinButton then ns.Try(ns.SkinButton, b) end
            return b
        end
        row.keep = Small(L["Schützen"], 72); row.keep:SetPoint("RIGHT", -2, 0)
        row.sell = Small(L["Verkaufen"], 72); row.sell:SetPoint("RIGHT", row.keep, "LEFT", -4, 0)
        row.keep:SetScript("OnClick", function()
            local r = win.entries and win.entries[i + win.offset]
            if r and r.item then BC.ToggleKeep(r.item.id); BC.Refresh() end
        end)
        row.sell:SetScript("OnClick", function()
            local r = win.entries and win.entries[i + win.offset]
            if r and r.item and r.action == "sell" then BC.Sell(r.item) end
        end)
        row.keep:Hide(); row.sell:Hide()
    end
    local cb = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
    cb:SetSize(22, 22); cb:SetPoint("TOPLEFT", 12, win.bottomY)
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0); fs:SetText(L["Geschützte zeigen"])
    cb:SetScript("OnClick", function(self) showKept = self:GetChecked() and true or false; BC.Refresh() end)
    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", fs, "RIGHT", 16, 0); hint:SetPoint("RIGHT", win, "RIGHT", -14, 0); hint:SetJustifyH("LEFT")
    hint:SetText(L["Quest-Gegenstände, Ausrüstungssets und Verbesserungen schlägt GuildPride nie vor."])
    win:SetScript("OnShow", function() win.offset = 0 end)
end

function BC.Toggle(on)
    if type(GuildPrideDB) ~= "table" then return end
    if not win then Build() end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then BC.Refresh() end
end
BC.Window = function() return win end

-- Knopf am Händlerfenster
local merchantBtn
local function MerchantButton()
    if not MerchantFrame then return end
    if not merchantBtn then
        merchantBtn = CreateFrame("Button", "GuildPrideBagCleanButton", MerchantFrame, "UIPanelButtonTemplate")
        merchantBtn:SetSize(100, 22); merchantBtn:SetText(L["Aufräumen"])
        merchantBtn:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 4, -30)
        if ns.SkinButton then ns.Try(ns.SkinButton, merchantBtn) end
        merchantBtn:SetScript("OnClick", function() BC.Toggle() end)
        merchantBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(L["Taschen aufräumen"], 1, 0.82, 0)
            GameTooltip:AddLine(L["Vorschläge zum Verkaufen, Entzaubern und Einlagern – du klickst jeden Verkauf selbst."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        merchantBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    merchantBtn:SetShown(BC.Wanted() and (not ns.TierAllows or ns.TierAllows("solo")))
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_SHOW" then
        merchantOpen = true
        ns.Try(MerchantButton)
        ns.Try(BC.Refresh)
    elseif event == "MERCHANT_CLOSED" then
        merchantOpen = false
        ns.Try(BC.Refresh)
    elseif event == "PLAYER_REGEN_DISABLED" then
        if win then win:Hide() end
    elseif win and win:IsShown() then
        ns.Debounce("bagClean", 0.3, function() ns.Try(BC.Refresh) end)
    end
end)

ns.Command({ "aufraeumen", "aufräumen", "taschen", "bags", "bagclean" }, function(rest)
    rest = strtrim(rest or ""):lower()
    if rest == "schutz leeren" or rest == "clear" then
        if type(GuildPrideDB) == "table" then GuildPrideDB.bagCleanKeep = {} end
        ns.Print(L["Schutzliste geleert."])
        BC.Refresh()
        return
    end
    BC.Toggle()
end)
