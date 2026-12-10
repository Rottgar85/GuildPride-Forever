-- GuildPride: Ein-Klick-Einrichtung nach Spielstil (/gp profil, Einstellungen „Spielstil …“, Tour)
-- Zusätzlich zu den Stufen Light/Medium/Max (Core/GuildPrideTier.lua) schaltet ein Profil passende
-- Funktionen ein oder aus: Leveler, Handwerker, Raider, Gildenleitung.
-- Regeln:
--   • Nur bekannte Schalter (Einstellungen bzw. ns.DEFAULTS, echte An/Aus-Werte); nichts anderes wird
--     angefasst oder zurückgesetzt.
--   • Vorher eine Vorschau „wird eingeschaltet / wird ausgeschaltet“. Was du selbst ausgeschaltet hattest
--     und das Profil wieder einschalten würde, steht dort ausdrücklich dabei – nichts ungefragt.
--   • Danach „Rückgängig“ (GuildPrideDB.profileUndo, eine Stufe).
--   • Was die gewählte Stufe nicht enthält, bleibt unberührt (steht in der Vorschau als Hinweis).
--   • Zustimmungen (Fehler/Nutzung), Discord und das Teilen mit Fremden schaltet kein Profil.
local ADDON, ns = ...
local L = ns.L

local P = {}
ns.Profiles = P

P.LIST = { "leveler", "crafter", "raider", "leader" }
P.NAMES = { leveler = L["Leveler"], crafter = L["Handwerker"], raider = L["Raider"], leader = L["Gildenleitung"] }
P.INFO = {
    leveler = L["Leveln, Levelroute, Reisen, Vorrat und Dungeon-Check an; Raid-Werkzeuge aus"],
    crafter = L["Handwerk, Sammel- und Berufsleiste, Preise und Verkaufs-Berater an; Leveln-Hilfen aus"],
    raider = L["Raid-Bereitschaft, Boss-Notizen, Abklingzeiten, Wünsche und Buff-Food an; Leveln-Hilfen aus"],
    leader = L["Hinweise für die Gilde, Wochenziele, Dashboard, Rückblick und Tagesplaner an; Leisten aus"],
}
P.PROFILES = {
    leveler = { on = { "levelInfo", "levelBar", "levelRoute", "travelTime", "flightTimes", "flightUI", "transitUI", "restReminder",
                       "dungeonCheck", "supplyWarn", "bagWarn", "bagClean", "upgradeFinder", "hearthInfo", "repTrack", "guildQuests",
                       "dungeonMapAuto", "mapNotes" },
                off = { "readyWindow", "bossNotes", "cooldownShare", "profBar" } },
    crafter = { on = { "craftCard", "craftHints", "craftTooltip", "craftBank", "craftNPCMap", "craftTips", "craftTrade", "craftNodes",
                       "craftFish", "craftSell", "profBar", "gatherBar", "ahTooltip", "ahPriceHints", "ahSellHint", "ahMailSummary" },
                off = { "levelBar", "restReminder", "readyWindow", "bossNotes" } },
    raider = { on = { "raidReady", "readyWindow", "bossNotes", "cooldownShare", "wishTooltip", "wishDropHint", "buffFood",
                      "buffFoodReady", "roleCheck", "dungeonCheck", "supplyWarn", "weeklyGoals" },
               off = { "levelBar", "levelRoute", "restReminder", "gatherBar", "profBar" } },
    leader = { on = { "memberAlerts", "popup", "shareMilestones", "welcomePack", "weeklyGoals", "guildDashboard", "yearReview",
                      "dayPlanner", "roleCheck", "raidReady", "whisperEnabled" },
               off = { "levelBar", "gatherBar" } },
}
-- Nie von einem Profil geschaltet (Zustimmung oder Teilen mit Fremden)
P.NEVER = { errorShare = true, questShare = true, usageShare = true, discordBridge = true, discordLinked = true, craftAskServer = true,
    craftAskServerAlways = true, publicLFG = true, mapNotesPublic = true, testFeatures = true }

local ALIAS = { leveler = "leveler", leveln = "leveler", level = "leveler", lvl = "leveler",
    handwerker = "crafter", crafter = "crafter", handwerk = "crafter", crafting = "crafter",
    raider = "raider", raid = "raider", raiden = "raider",
    gildenleitung = "leader", leitung = "leader", leader = "leader", offizier = "leader", officer = "leader", gm = "leader" }
function P.Key(word)
    if type(word) ~= "string" then return nil end
    return ALIAS[strtrim(word):lower()]
end

---------------------------------------------------------------------
-- Schalter
---------------------------------------------------------------------
local function OptionFor(key)
    for _, o in ipairs(ns.SettingOptions or {}) do if o.key == key then return o end end
end

-- Bekannter Schalter? Rückgabe: Eintrag aus den Einstellungen (oder { key }) bzw. nil
function P.Known(key)
    if type(key) ~= "string" or P.NEVER[key] then return nil end
    local o = OptionFor(key)
    if o then
        if o.get or o.set then return nil end   -- eigene Daten (Scales): nicht über GuildPrideDB
        return o
    end
    if ns.DEFAULTS and type(ns.DEFAULTS[key]) == "boolean" then return { key = key } end
    return nil
end

local function Need(o)
    if o.tierNeed then return o.tierNeed end
    local T = ns.TIER_KEYS
    if type(T) == "table" then
        for _, k in ipairs(T.max or {}) do if k == o.key then return "max" end end
        for _, k in ipairs(T.solo or {}) do if k == o.key then return "solo" end end
    end
    return nil
end

-- Wert, wie er gerade wirkt (nie gesetzt = Werkseinstellung)
local function Current(key)
    local v = GuildPrideDB[key]
    if v == nil and ns.DEFAULTS then v = ns.DEFAULTS[key] end
    return v == true
end

-- Kurzer Name eines Schalters für die Vorschau: Text bis zum ersten „:“ oder „(“
function P.Label(o)
    local text = o and o.label or (o and o.key) or "?"
    local short = text:match("^(.-)%s*[:(]") or text
    if short == "" or short:find("^…") then short = text end
    if #short > 70 then short = short:sub(1, 67):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
    return short
end

-- Vorschau: { key, on = { { key, label, wasOff } }, off = { … }, skipped = { { key, label, need } } }
function P.Preview(name)
    local def = P.PROFILES[P.Key(name) or ""]
    if not def or type(GuildPrideDB) ~= "table" then return nil end
    local out = { key = P.Key(name), on = {}, off = {}, skipped = {} }
    local seen = {}
    for _, pair in ipairs({ { def.on, true }, { def.off, false } }) do
        for _, k in ipairs(pair[1]) do
            local o = not seen[k] and P.Known(k)
            seen[k] = true
            if o and Current(k) ~= pair[2] then
                local need = Need(o)
                local e = { key = k, label = P.Label(o) }
                if need and ns.TierAllows and not ns.TierAllows(need) then
                    -- gehört nicht zur Stufe: nicht anfassen (ausschalten ist ohnehin schon erledigt)
                    if pair[2] then e.need = need; out.skipped[#out.skipped + 1] = e end
                elseif pair[2] then
                    -- selbst ausgeschaltet: ab Werk an, jetzt aus, und nicht von der Stufe ausgeschaltet
                    local byTier = type(GuildPrideDB.tierOff) == "table" and GuildPrideDB.tierOff[k]
                    e.wasOff = GuildPrideDB[k] == false and not byTier and not (ns.DEFAULTS and ns.DEFAULTS[k] == false)
                    out.on[#out.on + 1] = e
                else
                    out.off[#out.off + 1] = e
                end
            end
        end
    end
    return out
end

local function SetKey(key, value)
    GuildPrideDB[key] = value
    local o = P.Known(key)
    if o and o.changed then ns.Try(o.changed) end
end

local function Changed()
    if ns.MenuChanged then ns.Try(ns.MenuChanged) end
    if ns.RefreshUI then ns.RefreshUI() end
end

-- Übernehmen; Rückgabe: Vorschau (was geändert wurde) oder nil
function P.Apply(name)
    local pv = P.Preview(name)
    if not pv then return nil end
    local undo = { name = pv.key, prev = GuildPrideDB.profile, t = GetServerTime(), vals = {}, tierOff = {} }
    local function Do(e, value)
        local old = GuildPrideDB[e.key]
        if old == nil then undo.vals[e.key] = "nil" else undo.vals[e.key] = old and true or false end
        if value and type(GuildPrideDB.tierOff) == "table" and GuildPrideDB.tierOff[e.key] then
            GuildPrideDB.tierOff[e.key] = nil
            undo.tierOff[e.key] = true
        end
        SetKey(e.key, value)
    end
    for _, e in ipairs(pv.on) do Do(e, true) end
    for _, e in ipairs(pv.off) do Do(e, false) end
    if type(GuildPrideDB.tierOff) == "table" and next(GuildPrideDB.tierOff) == nil then GuildPrideDB.tierOff = nil end
    GuildPrideDB.profile = pv.key
    if next(undo.vals) then GuildPrideDB.profileUndo = undo end
    Changed()
    return pv
end

function P.CanUndo()
    local u = type(GuildPrideDB) == "table" and GuildPrideDB.profileUndo
    return type(u) == "table" and type(u.vals) == "table" and next(u.vals) ~= nil
end

-- Den letzten Profil-Wechsel zurücknehmen (nur bekannte Schalter, nur An/Aus/nie gesetzt)
function P.Undo()
    if not P.CanUndo() then return false end
    local u = GuildPrideDB.profileUndo
    local n = 0
    for k, v in pairs(u.vals) do
        if P.Known(k) and (v == true or v == false or v == "nil") then
            if v == "nil" then SetKey(k, nil) else SetKey(k, v) end
            n = n + 1
        end
    end
    -- von der Stufe ausgeschaltet gewesen: wieder als „von der Stufe aus“ merken
    if type(u.tierOff) == "table" and next(u.tierOff) then
        GuildPrideDB.tierOff = type(GuildPrideDB.tierOff) == "table" and GuildPrideDB.tierOff or {}
        for k in pairs(u.tierOff) do if P.Known(k) then GuildPrideDB.tierOff[k] = true end end
    end
    GuildPrideDB.profileUndo = nil
    GuildPrideDB.profile = P.PROFILES[u.prev or ""] and u.prev or nil
    Changed()
    return true, n
end

---------------------------------------------------------------------
-- Vorschau als Text und Fenster
---------------------------------------------------------------------
function P.PreviewText(pv)
    if not pv then return "" end
    local lines = { ("|cffffd100%s|r – %s"):format(P.NAMES[pv.key] or pv.key, P.INFO[pv.key] or ""), "" }
    if #pv.on == 0 and #pv.off == 0 then
        lines[#lines + 1] = L["Alles ist schon so eingestellt – nichts zu ändern."]
    end
    if #pv.on > 0 then
        lines[#lines + 1] = ("|cff40ff40" .. L["Wird eingeschaltet (%d):"] .. "|r"):format(#pv.on)
        for _, e in ipairs(pv.on) do
            lines[#lines + 1] = "  • " .. e.label .. (e.wasOff and ("  |cffff9040" .. L["(hattest du ausgeschaltet)"] .. "|r") or "")
        end
    end
    if #pv.off > 0 then
        lines[#lines + 1] = ("|cffff6060" .. L["Wird ausgeschaltet (%d):"] .. "|r"):format(#pv.off)
        for _, e in ipairs(pv.off) do lines[#lines + 1] = "  • " .. e.label end
    end
    if #pv.skipped > 0 then
        local names = {}
        for _, e in ipairs(pv.skipped) do names[#names + 1] = e.label end
        lines[#lines + 1] = "|cff888888" .. (L["Bleibt aus, weil es nicht zu deiner Stufe gehört (/gp stufe): %s"]):format(table.concat(names, ", ")) .. "|r"
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "|cffaaaaaa" .. L["Alles andere bleibt, wie es ist. Danach kannst du es rückgängig machen (/gp profil zurück)."] .. "|r"
    return table.concat(lines, "\n")
end

local dlg
local function Refresh()
    if not dlg then return end
    for _, b in ipairs(dlg.buttons) do b:SetEnabled(b.key ~= dlg.sel) end
    local pv = dlg.sel and P.Preview(dlg.sel)
    if dlg.done then
        dlg.text:SetText(dlg.done)
    elseif pv then
        dlg.text:SetText(P.PreviewText(pv))
    else
        dlg.text:SetText(L["Wähle oben einen Spielstil. Du siehst vorher genau, was ein- und ausgeschaltet wird."])
    end
    dlg.apply:SetEnabled(not dlg.done and pv ~= nil and (#pv.on + #pv.off) > 0)
    dlg.undo:SetEnabled(P.CanUndo())
end

local function Build()
    dlg = CreateFrame("Frame", "GuildPrideProfileDialog", UIParent, "BasicFrameTemplateWithInset")
    dlg:SetSize(500, 470)
    dlg:SetPoint("CENTER", 0, 40)
    dlg:SetFrameStrata("FULLSCREEN_DIALOG")
    dlg:SetMovable(true); dlg:EnableMouse(true)
    dlg:RegisterForDrag("LeftButton")
    dlg:SetScript("OnDragStart", dlg.StartMoving)
    dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
    if UISpecialFrames then tinsert(UISpecialFrames, "GuildPrideProfileDialog") end
    local head = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    head:SetPoint("TOP", 0, -5); head:SetText(L["Einrichtung nach Spielstil"])
    dlg.buttons = {}
    for i, key in ipairs(P.LIST) do
        local b = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
        b:SetSize(112, 24); b:SetPoint("TOPLEFT", 16 + (i - 1) * 118, -34)
        b:SetText(P.NAMES[key]); b.key = key
        b:SetScript("OnClick", function() dlg.sel, dlg.done = key, nil; Refresh() end)
        dlg.buttons[i] = b
    end
    dlg.text = dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dlg.text:SetPoint("TOPLEFT", 20, -70); dlg.text:SetWidth(460)
    dlg.text:SetJustifyH("LEFT"); dlg.text:SetJustifyV("TOP"); dlg.text:SetSpacing(2)
    dlg.apply = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    dlg.apply:SetSize(130, 24); dlg.apply:SetPoint("BOTTOMRIGHT", -16, 12); dlg.apply:SetText(L["Übernehmen"])
    dlg.apply:SetScript("OnClick", function()
        local pv = dlg.sel and P.Apply(dlg.sel)
        if pv then
            dlg.done = ("|cff40ff40" .. L["Profil „%s“ übernommen: %d eingeschaltet, %d ausgeschaltet."] .. "|r"):format(P.NAMES[pv.key], #pv.on, #pv.off)
                .. "\n\n" .. L["Nicht gewollt? „Rückgängig“ stellt alles wieder so ein wie vorher."]
            ns.Print((L["Profil „%s“ übernommen. Rückgängig: /gp profil zurück"]):format(P.NAMES[pv.key]))
        end
        Refresh()
    end)
    dlg.undo = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    dlg.undo:SetSize(130, 24); dlg.undo:SetPoint("RIGHT", dlg.apply, "LEFT", -8, 0); dlg.undo:SetText(L["Rückgängig"])
    dlg.undo:SetScript("OnClick", function()
        if P.Undo() then
            dlg.done = L["Zurückgenommen – alles ist wieder wie vor dem Profil."]
            ns.Print(L["Profil zurückgenommen."])
        end
        Refresh()
    end)
    local cancel = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    cancel:SetSize(110, 24); cancel:SetPoint("BOTTOMLEFT", 16, 12); cancel:SetText(L["Schließen"])
    cancel:SetScript("OnClick", function() dlg:Hide() end)
    if ns.SkinWindow then ns.Try(ns.SkinWindow, dlg) end
end

-- Fenster öffnen; name = Profil vorauswählen (Vorschau), sonst Auswahl
function P.Confirm(name)
    if not dlg then Build() end
    dlg.sel, dlg.done = P.Key(name), nil
    dlg:Show()
    Refresh()
end

-- /gp profil [leveler|handwerker|raider|gildenleitung|zurück]
ns.Command({ "profil", "profile", "spielstil" }, function(rest)
    rest = strtrim(rest or ""):lower()
    if rest == "zurück" or rest == "zurueck" or rest == "undo" then
        if P.Undo() then ns.Print(L["Profil zurückgenommen."]) else ns.Print(L["Nichts zurückzunehmen."]) end
        return
    end
    if rest ~= "" and not P.Key(rest) then
        ns.Print(L["Profile: /gp profil leveler · handwerker · raider · gildenleitung · zurück"])
        return
    end
    P.Confirm(rest ~= "" and rest or nil)
end)
