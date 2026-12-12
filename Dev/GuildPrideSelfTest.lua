-- GuildPride: Selbsttest im Spiel (/gp selbsttest, /gp selftest)
--
-- Prüft in einem echten Client genau die Annahmen über Blizzards Schnittstellen, die sonst nur der
-- Test-Nachbau (tests/wow.lua) kennt, und zeigt das Ergebnis zum Kopieren (ns.ShowCopy):
-- je Prüfpunkt OK, FEHLT (Annahme falsch, eine Funktion arbeitet dann falsch oder gar nicht) oder
-- UNSICHER (hier nicht prüfbar, z. B. Flugkarte nicht offen), dazu die Einzelheiten.
-- Alles nur lesen: kein Senden, kein Klick, kein Gegenstand benutzt. Einzige Ausnahme: ein eigenes,
-- unsichtbares Fenster registriert HEARTHSTONE_BOUND und meldet es gleich wieder ab.
-- Prüfpunkte: ST.checks = { { id, text, fn } … }; fn() → ST.OK | ST.MISSING | ST.UNSURE, Einzelheiten
-- (Text oder Liste von Texten). Weitere Punkte: ns.SelfTest.Add(id, text, fn).
local ADDON, ns = ...
local L = ns.L

local ST = {}
ns.SelfTest = ST
ST.OK, ST.MISSING, ST.UNSURE = "ok", "missing", "unsure"
ST.checks = {}
local RANK = { ok = 1, unsure = 2, missing = 3 }

-- Neuer Prüfpunkt (gleiche id ersetzt den alten)
function ST.Add(id, text, fn)
    if type(id) ~= "string" or type(fn) ~= "function" then return false end
    for _, c in ipairs(ST.checks) do
        if c[1] == id then c[2], c[3] = text, fn; return true end
    end
    ST.checks[#ST.checks + 1] = { id, text, fn }
    return true
end

-- Der schlechtere von zwei Zuständen
function ST.Worst(a, b)
    if not a then return b end
    if not b then return a end
    return (RANK[b] or 2) > (RANK[a] or 2) and b or a
end

---------------------------------------------------------------------
-- Helfer
---------------------------------------------------------------------
local function Secret(v) return ns.IsSecret(v) end

-- Wert unter einem Pfad wie "C_Container.GetContainerNumSlots"
local function Get(path)
    local v = _G
    for part in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
    end
    return v
end
ST.Get = Get

-- Welche Funktionen fehlen?
local function Missing(list)
    local out = {}
    for _, p in ipairs(list) do if type(Get(p)) ~= "function" then out[#out + 1] = p end end
    return out
end
ST.MissingFns = Missing

local function Call(f, ...)
    if type(f) ~= "function" then return false end
    return pcall(f, ...)
end

local function Show(v)
    if v == nil then return "nil" end
    if Secret(v) then return "<secret>" end
    return tostring(v)
end

---------------------------------------------------------------------
-- a) Tränke, Elixiere, Essen: Klasse/Unterklasse aus C_Item.GetItemInfoInstant
-- Annahmen: Raid/GuildPrideReady.lua (Verbrauchbar 0 mit Trank 1, Elixier 2, Fläschchen 3; sonst
-- Name), Comfort/GuildPrideSupplies.lua (Essen & Trinken: 0/5, sonst Nutzungstext im Tooltip oder Name)
---------------------------------------------------------------------
ST.ITEMS = {
    { id = 118, kind = "pot", class = 0, sub = 1 },      -- Schwacher Heiltrank
    { id = 2454, kind = "elix", class = 0, sub = 2 },    -- Elixier der Löwenstärke
    { id = 13510, kind = "elix", class = 0, sub = 3 },   -- Fläschchen der Titanen
    { id = 117, kind = "food", class = 0, sub = 5 },     -- Zähes Dörrfleisch
    { id = 159, kind = "food", class = 0, sub = 5 },     -- Erfrischendes Quellwasser
}
local KIND = { pot = "Trank", elix = "Elixier", food = "Essen/Trinken" }

local function ItemName(id)
    local f = C_Item and C_Item.GetItemNameByID
    local ok, name = Call(f, id)
    if ok and type(name) == "string" and not Secret(name) then return name end
    return nil
end

function ST.CheckItem(e)
    local f = C_Item and C_Item.GetItemInfoInstant
    local ok, _, _, _, _, _, classID, subID = Call(f, e.id)
    local head = ("%d %s: %s/%s (%s %d/%d)"):format(e.id, L[KIND[e.kind]], Show(classID), Show(subID), L["erwartet"], e.class, e.sub)
    if not ok or type(classID) ~= "number" or Secret(classID) or Secret(subID) then
        return ST.UNSURE, head .. " – " .. L["Spiel kennt den Gegenstand nicht"]
    end
    if e.kind == "food" then
        if classID == e.class and subID == e.sub then return ST.OK, head end
        -- Ausweg des Dungeon-Checks: Nutzungstext im Tooltip, sonst der Name (Comfort/GuildPrideSupplies.lua)
        local S = ns.Supplies
        if S and S.FoodKind then
            local okT, tip = Call(S.TipText, e.id)
            if not okT or type(tip) ~= "string" then tip = nil end
            local yes, how = S.FoodKind(classID, subID, not tip and ItemName(e.id) or nil, tip)
            if yes and how == "tip" then return ST.UNSURE, head .. " – " .. L["nur über den Nutzungstext im Tooltip erkannt"] end
            if yes then return ST.UNSURE, head .. " – " .. L["nur über den Namen erkannt (geht nur auf Deutsch und Englisch)"] end
        end
        return ST.MISSING, head .. " – " .. L["Dungeon-Check zählt Essen und Trinken nur mit Unterklasse 5"]
    end
    local R = ns.Ready
    if not (R and R.KindOf) then return ST.UNSURE, head .. " – " .. (L["%s: nicht geladen"]):format("Ready") end
    if R.KindOf(nil, classID, subID) == e.kind then return ST.OK, head end
    if classID ~= 0 then return ST.MISSING, head .. " – " .. L["wird nicht als Trank oder Elixier erkannt"] end
    local name = ItemName(e.id)
    if not name then return ST.UNSURE, head .. " – " .. L["Name noch nicht geladen – gleich noch einmal testen"] end
    if R.KindOf(name, classID, subID) == e.kind then
        return ST.UNSURE, head .. " – " .. L["nur über den Namen erkannt (geht nur auf Deutsch und Englisch)"]
    end
    return ST.MISSING, head .. " – " .. L["wird nicht als Trank oder Elixier erkannt"]
end

local function CheckItems()
    if type(C_Item and C_Item.GetItemInfoInstant) ~= "function" then
        return ST.MISSING, (L["fehlt: %s"]):format("C_Item.GetItemInfoInstant")
    end
    local status, out = nil, {}
    for _, e in ipairs(ST.ITEMS) do
        local s, d = ST.CheckItem(e)
        status = ST.Worst(status, s)
        out[#out + 1] = d
    end
    return status or ST.OK, out
end

---------------------------------------------------------------------
-- b) Taschen und Bank (Comfort/GuildPrideBagClean.lua, Dungeons/GuildPrideUpgrades.lua)
---------------------------------------------------------------------
local HEARTHSTONE, HEARTH_SPELL = 6948, 8690
local CORE_BAG = { "C_Container.GetContainerNumSlots", "C_Container.GetContainerItemInfo", "C_Container.GetContainerNumFreeSlots",
    "C_Container.UseContainerItem", "C_Container.GetItemCooldown", "C_Item.GetItemCount", "C_Item.GetItemInfo" }
local SOFT_BAG = { "C_Container.GetContainerItemQuestInfo", "C_Container.GetContainerItemEquipmentSetInfo" }

local function CheckBags()
    local out, status = {}, ST.OK
    local gone = Missing(CORE_BAG)
    if #gone > 0 then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(gone, ", ")) end
    local soft = Missing(SOFT_BAG)
    if #soft > 0 then
        status = ST.UNSURE
        out[#out + 1] = (L["fehlt: %s"]):format(table.concat(soft, ", ")) .. " – " .. L["Quest-Gegenstände oder Ausrüstungssets erkennt GuildPride dann nicht"]
    end
    local C = C_Container
    local okN, slots = pcall(C.GetContainerNumSlots, 0)
    if not okN or type(slots) ~= "number" or slots <= 0 then
        return ST.MISSING, (L["%s liefert keine Zahl"]):format("GetContainerNumSlots(0)")
    end
    local okF, free = pcall(C.GetContainerNumFreeSlots, 0)
    if not okF or type(free) ~= "number" then status = ST.MISSING; out[#out + 1] = (L["%s liefert keine Zahl"]):format("GetContainerNumFreeSlots(0)") end
    -- erster Gegenstand in den Taschen
    local info, bag, slot
    for b = 0, (NUM_BAG_SLOTS or 4) do
        local okS, n = pcall(C.GetContainerNumSlots, b)
        for s = 1, okS and tonumber(n) or 0 do
            local okI, x = pcall(C.GetContainerItemInfo, b, s)
            if okI and type(x) == "table" and x.itemID then info, bag, slot = x, b, s; break end
        end
        if info then break end
    end
    if not info then
        status = ST.Worst(status, ST.UNSURE)
        out[#out + 1] = L["Taschen leer – nichts zu prüfen"]
    else
        local bad = {}
        for field, kind in pairs({ itemID = "number", stackCount = "number", quality = "number", hyperlink = "string" }) do
            if type(info[field]) ~= kind then bad[#bad + 1] = field end
        end
        table.sort(bad)
        if #bad > 0 then status = ST.MISSING; out[#out + 1] = (L["Feld fehlt: %s"]):format(table.concat(bad, ", "))
        else out[#out + 1] = ("GetContainerItemInfo(%d, %d): itemID %s, isBound %s, hasNoValue %s, isLocked %s"):format(bag, slot,
            Show(info.itemID), Show(info.isBound), Show(info.hasNoValue), Show(info.isLocked)) end
        if #soft == 0 then
            local okE, inSet = pcall(C.GetContainerItemEquipmentSetInfo, bag, slot)
            out[#out + 1] = ("GetContainerItemEquipmentSetInfo: %s"):format(okE and Show(inSet) or L["Fehler"])
            if not okE or (inSet ~= nil and type(inSet) ~= "boolean") then status = ST.Worst(status, ST.UNSURE) end
        end
    end
    -- Anzahl mit Bank (Upgrade-Finder: „liegt schon in Taschen oder Bank“)
    local okA, bags = pcall(C_Item.GetItemCount, HEARTHSTONE)
    local okB, withBank = pcall(C_Item.GetItemCount, HEARTHSTONE, true)
    if okA and okB and type(bags) == "number" and type(withBank) == "number" and withBank >= bags then
        out[#out + 1] = (L["Ruhestein: %d in den Taschen, %d mit Bank"]):format(bags, withBank)
    else
        status = ST.MISSING
        out[#out + 1] = (L["%s liefert keine Zahl"]):format("C_Item.GetItemCount(id, true)")
    end
    return status, out
end

---------------------------------------------------------------------
-- c) Wochenreset (Guild/GuildPrideWeekly.lua, ns.WeekStart)
---------------------------------------------------------------------
local WEEK = 7 * 86400
local function CheckWeekly()
    local f = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
    if type(f) ~= "function" then
        return ST.MISSING, { (L["fehlt: %s"]):format("C_DateAndTime.GetSecondsUntilWeeklyReset"),
            L["ohne die Funktion rechnet GuildPride mit Montag 0 Uhr (UTC)"] }
    end
    local ok, left = pcall(f)
    if not ok or type(left) ~= "number" or Secret(left) then return ST.UNSURE, (L["%s liefert keine Zahl"]):format("GetSecondsUntilWeeklyReset()") end
    if left <= 0 or left > WEEK then return ST.MISSING, (L["Wert außerhalb einer Woche: %s"]):format(Show(left)) end
    local out = { (L["nächster Reset: %s"]):format(date("%a %d.%m. %H:%M", GetServerTime() + left)) }
    if ns.Weekly and ns.Weekly.WeekId then out[#out + 1] = ("Weekly.WeekId: %s"):format(date("%d.%m.%Y %H:%M", ns.Weekly.WeekId())) end
    return ST.OK, out
end

---------------------------------------------------------------------
-- d) Ruhestein (Travel/GuildPrideTravelTime.lua, Comfort/GuildPrideQoL.lua)
---------------------------------------------------------------------
local function CheckHearth()
    local out, status = {}, ST.OK
    ST.probe = ST.probe or CreateFrame("Frame")   -- unsichtbar, nur für diese Probe
    local probe = ST.probe
    local okR = pcall(probe.RegisterEvent, probe, "HEARTHSTONE_BOUND")
    pcall(probe.UnregisterEvent, probe, "HEARTHSTONE_BOUND")
    if okR then out[#out + 1] = "HEARTHSTONE_BOUND: ok"
    else status = ST.MISSING; out[#out + 1] = L["Ereignis HEARTHSTONE_BOUND lässt sich nicht registrieren"] end
    if type(probe.RegisterUnitEvent) ~= "function" then status = ST.MISSING; out[#out + 1] = (L["fehlt: %s"]):format("RegisterUnitEvent") end
    -- Bindeort
    local okB, bind = Call(GetBindLocation)
    if okB and type(bind) == "string" and bind ~= "" and not Secret(bind) then out[#out + 1] = (L["Bindeort: %s"]):format(bind)
    else status = ST.Worst(status, ST.UNSURE); out[#out + 1] = L["kein Bindeort"] end
    -- Ruhestein dabei?
    local okC, n = Call(C_Item and C_Item.GetItemCount, HEARTHSTONE)
    if not (okC and type(n) == "number" and n > 0) then status = ST.Worst(status, ST.UNSURE); out[#out + 1] = L["kein Ruhestein in den Taschen"] end
    -- Abklingzeit
    local okD, start, dur = Call(C_Container and C_Container.GetItemCooldown, HEARTHSTONE)
    if okD and type(start) == "number" and type(dur) == "number" and not Secret(start) and not Secret(dur) then
        local left = ns.QoL and ns.QoL.HearthLeft and ns.QoL.HearthLeft() or 0
        out[#out + 1] = (L["Abklingzeit lesbar (noch %d s)"]):format(math.floor(tonumber(left) or 0))
    else
        status = ST.MISSING
        out[#out + 1] = L["Abklingzeit nicht lesbar"]
    end
    -- Zauber des Ruhesteins: Reisezeit lernt den Ort, wenn UNIT_SPELLCAST_SUCCEEDED Zauber 8690 meldet
    local getSpell = (C_Item and C_Item.GetItemSpell) or rawget(_G, "GetItemSpell")
    local okS, _, spellID = Call(getSpell, HEARTHSTONE)
    if okS and spellID ~= nil and not Secret(spellID) then
        out[#out + 1] = (L["Zauber des Ruhesteins: %s (erwartet 8690)"]):format(Show(spellID))
        if tonumber(spellID) ~= HEARTH_SPELL then status = ST.MISSING end
    else
        status = ST.Worst(status, ST.UNSURE)
        out[#out + 1] = (L["Zauber des Ruhesteins: %s (erwartet 8690)"]):format("?")
    end
    local okI, info = Call(C_Spell and C_Spell.GetSpellInfo, HEARTH_SPELL)
    if okI and type(info) == "table" then out[#out + 1] = ("C_Spell.GetSpellInfo(8690): %s"):format(Show(info.name)) end
    return status, out
end

---------------------------------------------------------------------
-- e) Karte und Weltkoordinaten (Travel/GuildPrideTravelTime.lua, Dungeons/GuildPrideDungeonPos.lua):
-- GetWorldPosFromMapPos(...):GetXY() hat dieselbe Reihenfolge wie UnitPosition (erste Zahl zuerst)
---------------------------------------------------------------------
local TOL = 5   -- Meter
local function XY(v)
    if type(v) ~= "table" or type(v.GetXY) ~= "function" then return nil end
    local ok, x, y = pcall(v.GetXY, v)
    if ok and type(x) == "number" and type(y) == "number" and not Secret(x) and not Secret(y) then return x, y end
end

local function CheckMap()
    local gone = Missing({ "C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "C_Map.GetWorldPosFromMapPos",
        "C_Map.GetMapPosFromWorldPos", "CreateVector2D", "UnitPosition" })
    if #gone > 0 then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(gone, ", ")) end
    local M = C_Map
    local noPos = L["keine Position (Dungeon oder Ladebildschirm?) – draußen wiederholen"]
    local okM, map = pcall(M.GetBestMapForUnit, "player")
    if not okM or type(map) ~= "number" or Secret(map) then return ST.UNSURE, noPos end
    local okP, pos = pcall(M.GetPlayerMapPosition, map, "player")
    local mx, my = XY(okP and pos)
    if not mx then return ST.UNSURE, noPos end
    local okW, cont, world = pcall(M.GetWorldPosFromMapPos, map, pos)
    local wx, wy = XY(okW and world)
    local okU, ux, uy, _, inst = pcall(UnitPosition, "player")
    if not (wx and okU and type(ux) == "number" and type(uy) == "number") or Secret(ux) or Secret(uy) then return ST.UNSURE, noPos end
    local out = { ("map %d (%.3f, %.3f) → world %s (%.1f, %.1f) · UnitPosition (%.1f, %.1f, %s)"):format(map, mx, my, Show(cont), wx, wy, ux, uy, Show(inst)) }
    local status
    local same = math.abs(wx - ux) <= TOL and math.abs(wy - uy) <= TOL
    local swapped = math.abs(wx - uy) <= TOL and math.abs(wy - ux) <= TOL
    if same then status = ST.OK; out[#out + 1] = L["Achsen wie angenommen"]
    elseif swapped then status = ST.MISSING; out[#out + 1] = L["Achsen vertauscht – Reisezeit und Dungeon-Position rechnen falsch"]
    else status = ST.UNSURE; out[#out + 1] = L["Weltkoordinaten passen nicht zur Position"] end
    if inst ~= nil and not Secret(inst) and cont ~= inst then
        status = ST.Worst(status, ST.MISSING)
        out[#out + 1] = (L["Kontinent passt nicht: %s statt %s"]):format(Show(cont), Show(inst))
    end
    -- Rückweg: Welt → Karte
    local okB, _, back = pcall(M.GetMapPosFromWorldPos, cont, world, map)
    local bx, by = XY(okB and back)
    if not (bx and math.abs(bx - mx) < 0.002 and math.abs(by - my) < 0.002) then
        status = ST.Worst(status, ST.UNSURE)
        out[#out + 1] = L["Rückrechnung Welt → Karte weicht ab"]
    end
    return status, out
end

---------------------------------------------------------------------
-- f) Flugkarte (Travel/GuildPrideFlight.lua, Travel/GuildPrideTravelTime.lua)
---------------------------------------------------------------------
local TAXI = { "NumTaxiNodes", "TaxiNodeName", "TaxiNodeGetType", "GetNumRoutes", "TaxiGetNodeSlot", "UnitOnTaxi", "TakeTaxiNode" }
local TYPES = { CURRENT = true, REACHABLE = true, DISTANT = true, NONE = true }
local function CheckTaxi()
    local gone = Missing(TAXI)
    if #gone > 0 then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(gone, ", ")) end
    local out, status = {}, ST.OK
    local extra = Missing({ "GetTaxiMapID", "C_TaxiMap.GetAllTaxiNodes" })
    if #extra > 0 then out[#out + 1] = (L["fehlt: %s"]):format(table.concat(extra, ", ")) .. " – " .. L["Flugpunkte werden am englischen Namen erkannt"] end
    local okN, num = pcall(NumTaxiNodes)
    num = okN and tonumber(num) or 0
    if num <= 0 then
        out[#out + 1] = L["Flugkarte nicht offen – am Flugmeister wiederholen für den vollen Test"]
        return ST.UNSURE, out
    end
    local F = ns.Flight
    local ids = F and F.SlotIDs and select(2, pcall(F.SlotIDs)) or {}
    local known, badType, chained = 0, 0, 0
    local data = ns.FlightData and ns.FlightData.nodes or {}
    for slot = 1, num do
        local id = type(ids) == "table" and ids[slot]
        if id and data[id] then known = known + 1 end
        local okT, kind = pcall(TaxiNodeGetType, slot)
        if not okT or not TYPES[kind] then badType = badType + 1 end
        if okT and kind == "REACHABLE" and F and F.Chain then
            local okC, chain = pcall(F.Chain, slot, ids)
            if okC and type(chain) == "table" then chained = chained + 1 end
        end
    end
    local okName, name = pcall(TaxiNodeName, 1)
    out[#out + 1] = (L["%d von %d Flugpunkten erkannt"]):format(known, num)
    out[#out + 1] = ("TaxiNodeName(1): %s · %s: %d"):format(okName and Show(name) or "?", L["Strecken gelesen"], chained)
    if badType > 0 then status = ST.MISSING; out[#out + 1] = ("TaxiNodeGetType: %d ?"):format(badType) end
    if known < num then status = ST.Worst(status, known == 0 and ST.MISSING or ST.UNSURE) end
    return status, out
end

---------------------------------------------------------------------
-- g) Gruppe, Rollen, Talente (GroupFinder/GuildPrideRoleCheck.lua, Raid/GuildPrideReady.lua)
---------------------------------------------------------------------
local GROUP = { "GetNumGroupMembers", "IsInGroup", "IsInRaid", "UnitIsGroupLeader", "UnitIsGroupAssistant", "UnitFullName",
    "UnitClass", "UnitExists", "GetInventoryItemDurability" }
local function CheckGroup()
    local gone = Missing(GROUP)
    if #gone > 0 then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(gone, ", ")) end
    local out, status = {}, ST.OK
    local okG, inGroup = pcall(IsInGroup)
    local okN, n = pcall(GetNumGroupMembers)
    out[#out + 1] = (L["in einer Gruppe: %s, Mitglieder: %s"]):format(okG and Show(inGroup) or "?", okN and Show(n) or "?")
    if not okN or type(n) ~= "number" then status = ST.MISSING end
    if type(Get("C_PartyInfo.InviteUnit")) ~= "function" and type(rawget(_G, "InviteUnit")) ~= "function" then
        status = ST.MISSING; out[#out + 1] = (L["fehlt: %s"]):format("C_PartyInfo.InviteUnit")
    end
    -- Talente: Form der Rückgabe (Era: Name, Symbol, Punkte …; neuer: ID, Name, Text, Symbol, Punkte …)
    local trees, src
    if ns.TalentTrees then trees, src = ns.TalentTrees() end
    if src == "traits" then
        local parts = {}
        for i, t in ipairs(trees) do parts[i] = ("%d:%d%s"):format(i, t.points, t.name and (" " .. t.name) or "") end
        out[#out + 1] = "C_Traits: " .. table.concat(parts, " · ")
        local okS, spec = pcall(function() return ns.Scales and ns.Scales.C.GetSpecIndex() end)
        out[#out + 1] = "Scales: " .. Show(okS and spec)
    elseif type(rawget(_G, "GetNumTalentTabs")) ~= "function" or type(rawget(_G, "GetTalentTabInfo")) ~= "function" then
        status = ST.Worst(status, ST.UNSURE)
        out[#out + 1] = (L["fehlt: %s"]):format("C_Traits, GetTalentTabInfo") .. " – " .. L["Rolle nur aus Klasse"]
    else
        local okT, tabs = pcall(GetNumTalentTabs)
        local parts = {}
        for i = 1, math.min(3, okT and tonumber(tabs) or 0) do
            local ok, a, _, c, _, e = pcall(GetTalentTabInfo, i)
            local pts = ok and (type(a) == "number" and e or c) or nil
            if type(pts) ~= "number" or Secret(pts) then status = ST.Worst(status, ST.UNSURE) end
            parts[#parts + 1] = ("%d:%s%s"):format(i, type(a) == "number" and "id " or "", Show(pts))
        end
        out[#out + 1] = ("GetTalentTabInfo: %s"):format(#parts > 0 and table.concat(parts, " ") or "-")
        if #parts == 0 then status = ST.Worst(status, ST.UNSURE) end
    end
    -- Talentplaner (2.68): einzelne Talente, Reihen-Sperren, Voraussetzungen, Talentfenster
    local TP = ns.TalentPlan
    if TP and TP.Lines then
        local okL, lines = pcall(TP.Lines)
        if okL and type(lines) == "table" then
            for i = 2, #lines do out[#out + 1] = lines[i] end
            if tostring(lines[2]):find("FEHLT", 1, true) then status = ST.Worst(status, ST.UNSURE) end
        end
    end
    local RC = ns.RoleCheck
    if RC and RC.TalentRoles then
        local _, class = UnitClass("player")
        local ok, roles = pcall(RC.TalentRoles, class)
        out[#out + 1] = (L["Rolle aus Talenten: %s"]):format(ok and Show(roles) or L["Fehler"])
        if not ok then status = ST.MISSING end
    end
    return status, out
end

---------------------------------------------------------------------
-- h) Addon-Nachrichten in Chat-Kanälen (Net/GuildPrideChannel.lua) – nur fragen, nichts senden
---------------------------------------------------------------------
local function CheckChat()
    local gone = Missing({ "C_ChatInfo.SendAddonMessage", "C_ChatInfo.RegisterAddonMessagePrefix" })
    if #gone > 0 then return ST.MISSING, (L["fehlt: %s"]):format(table.concat(gone, ", ")) end
    local out, status = {}, ST.OK
    local okP, reg = Call(C_ChatInfo.IsAddonMessagePrefixRegistered, "GuildPride")
    out[#out + 1] = (L["Präfix registriert: %s"]):format(okP and Show(reg) or "?")
    if okP and reg == false then status = ST.MISSING end
    local soft = Missing({ "C_ChatInfo.InChatMessagingLockdown", "JoinTemporaryChannel", "GetChannelName" })
    if not (Enum and Enum.SendAddonMessageResult) then soft[#soft + 1] = "Enum.SendAddonMessageResult" end
    if #soft > 0 then status = ST.Worst(status, ST.UNSURE); out[#out + 1] = (L["fehlt: %s"]):format(table.concat(soft, ", ")) end
    local function Id(f) local ok, v = Call(f); return ok and tonumber(v) or 0 end
    out[#out + 1] = (L["Kanäle: Gilde %d, offen %d"]):format(Id(ns.DataChannelId), Id(ns.PublicChannelId))
    local heard = ns.ChannelWatch and ns.ChannelWatch.stats and tonumber(ns.ChannelWatch.stats.heard) or 0
    if heard > 0 then
        out[#out + 1] = (L["Kanal-Nachrichten kommen an (%d empfangen)"]):format(heard)
    else
        status = ST.Worst(status, ST.UNSURE)
        out[#out + 1] = L["noch keine Kanal-Nachricht empfangen – in ein paar Minuten wiederholen"]
    end
    return status, out
end

---------------------------------------------------------------------
-- i) Neue Funktionen: Tabelle da, Einstiegsfunktionen da, eine reine Lese-Rechnung läuft
---------------------------------------------------------------------
-- { Name, ns-Tabelle, Einstiegsfunktionen, Probe (nur lesen, true = in Ordnung) }; ist der Schalter
-- (Wanted) aus, steht „aus“ dabei
ST.MODULES = {
    { "Planner", "Planner", { "Toggle", "Collect", "Context" }, function(m) return type(m.Context()) == "table" end },
    { "BagClean", "BagClean", { "Toggle", "Scan", "Classify" }, function(m) return type(m.Classify({}, {})) == "table" end },
    { "LevelRoute", "LevelRoute", { "Next", "Plan", "Here" }, function(m) local h = m.Here(); return h == nil or type(h) == "table" end },
    { "Travel", "Travel", { "Toggle", "Compare", "Plan" }, function(m) return type(m.Colors()) == "table" end },
    { "Upgrades", "Upgrades", { "Result", "Compute", "PrintList" }, function(m) local c = m.Context(); return c == nil or type(c) == "table" end },
    { "AH-Verlauf", "AH", { "HistoryStats", "HistoryChart", "OfferHint", "SellHint" }, function(m) return type(m.HistoryChart(nil)) == "table" end },
    { "Weekly", "Weekly", { "WeekId", "Total", "Rollover" }, function(m) return type(m.WeekId()) == "number" end },
    { "RoleCheck", "RoleCheck", { "Open", "MyInfo", "Assign" }, function(m) return type(m.ClassRoles("WARRIOR")) == "string" end },
    { "Review", "Review", { "Open", "Compute", "Lines" }, function(m) return type(m.Compute(date("*t", GetServerTime()).year)) == "table" end },
}
-- Planungs-Module (eigener Prüfpunkt „planning“)
ST.PLAN_MODULES = {
    { "Lockouts", "Lockouts", { "Open", "ReadAPI", "Rows", "NextResets" }, function(m) return type(m.Chars()) == "table" end },
    { "CraftCooldowns", "CraftCooldowns", { "Open", "List", "Summary" }, function(m) return type(m.List()) == "table" end },
    { "Loadouts", "Loadouts", { "Open", "SaveCurrent", "Compare", "Equip" }, function(m) return type(m.SLOTS) == "table" end },
    { "EventPlan", "EventPlan", { "Open", "Compute", "Rank" }, function(m) return type(m.NextAt(4, 20, GetServerTime())) == "number" end },
    { "Logistics", "Logistics", { "Open", "Plan", "Confirm" }, function(m) return m.ParseMoney("1g") == 10000 end },
    { "FarmRoute", "FarmRoute", { "Open", "Build", "Order" }, function(m) return type(m.Maps({})) == "table" end },
    { "Collections", "Collections", { "Open", "List", "Parse" }, function(m) local n = m.MountCount(); return n == nil or type(n) == "number" end },
    { "LootStats", "LootStats", { "Open", "Analyze", "Report" }, function(m) return type(m.Analyze({ days = 30 }).flags) == "table" end },
}

local function CheckList(list)
    local out, status = {}, ST.OK
    for _, e in ipairs(list) do
        local m = ns[e[2]]
        if type(m) ~= "table" then
            status = ST.MISSING
            out[#out + 1] = (L["%s: nicht geladen"]):format(e[1])
        else
            local gone = {}
            for _, fn in ipairs(e[3]) do if type(m[fn]) ~= "function" then gone[#gone + 1] = fn end end
            local ok, res = true, true
            if #gone == 0 and e[4] then ok, res = pcall(e[4], m) end
            local off = type(m.Wanted) == "function" and m.Wanted() == false
            if #gone > 0 then
                status = ST.MISSING; out[#out + 1] = (L["%s: fehlt %s"]):format(e[1], table.concat(gone, ", "))
            elseif not ok or not res then
                status = ST.MISSING; out[#out + 1] = (L["%s: Fehler: %s"]):format(e[1], tostring(res):sub(1, 160))
            else
                out[#out + 1] = e[1] .. ": ok" .. (off and (" (" .. L["aus"] .. ")") or "")
            end
        end
    end
    return status, table.concat(out, " · ")
end
local function CheckModules() return CheckList(ST.MODULES) end

-- k) Spiel-Funktionen der Planungs-Module (nur gelesen): Raid-Sperren, Reittier- und Haustier-Journal, Resets
local function CheckPlanning()
    local status, mods = CheckList(ST.PLAN_MODULES)
    local out = { mods }
    local function Has(label, ok)
        out[#out + 1] = label .. ": " .. (ok and L["vorhanden"] or L["FEHLT"])
        if not ok and status == ST.OK then status = ST.UNSURE end
    end
    Has("GetNumSavedInstances/GetSavedInstanceInfo", type(GetNumSavedInstances) == "function" and type(GetSavedInstanceInfo) == "function")
    Has("RequestRaidInfo", type(RequestRaidInfo) == "function")
    local J = C_MountJournal
    Has("C_MountJournal.GetMountIDs/GetMountInfoByID", type(J) == "table" and type(J.GetMountIDs) == "function" and type(J.GetMountInfoByID) == "function")
    local Pj = C_PetJournal
    Has("C_PetJournal.GetNumPets / GetNumCompanions", (type(Pj) == "table" and type(Pj.GetNumPets) == "function") or type(GetNumCompanions) == "function")
    Has("C_DateAndTime.GetSecondsUntilDailyReset", type(C_DateAndTime) == "table" and type(C_DateAndTime.GetSecondsUntilDailyReset) == "function")
    Has("C_Item.EquipItemByName", type(C_Item) == "table" and type(C_Item.EquipItemByName) == "function")
    local C = ns.Collections
    if C and C.MountCount then
        local ok, n = pcall(C.MountCount)
        out[#out + 1] = (L["Reittiere gelesen: %s"]):format(ok and n and tostring(n) or "?")
    end
    return status, out
end


---------------------------------------------------------------------
-- j) Gespeicherte Daten: Größe
---------------------------------------------------------------------
local function CheckSaved()
    local Mo = ns.Monitor
    if not (Mo and Mo.Sizes) then return ST.UNSURE, (L["%s: nicht geladen"]):format("Monitor") end
    local res = Mo.Sizes(false)
    local out = Mo.SizeLines(res, 5)
    if res.capped then return ST.UNSURE, out end
    if res.total >= Mo.SV_WARN then out[#out + 1] = L["ungewöhnlich groß"]; return ST.UNSURE, out end
    return ST.OK, out
end

ST.Add("items", L["Tränke, Elixiere, Essen: Gegenstandsklasse und Unterklasse (Dungeon-Check, Raid-Bereitschaft)"], CheckItems)
ST.Add("bags", L["Taschen und Bank: C_Container und C_Item.GetItemCount mit Bank (Taschen aufräumen, Upgrade-Finder)"], CheckBags)
ST.Add("weekly", L["Wochenreset: C_DateAndTime.GetSecondsUntilWeeklyReset (Wochenziele)"], CheckWeekly)
ST.Add("hearth", L["Ruhestein: Ereignis, Bindeort, Abklingzeit, Zauber 8690 (Reisezeit, Komfort)"], CheckHearth)
ST.Add("map", L["Karte: Spielerposition und Achsen der Weltkoordinaten (Reisezeit, Dungeon-Position)"], CheckMap)
ST.Add("taxi", L["Flugkarte: TaxiNodeName und Co. (Flugzeiten, Reisezeit)"], CheckTaxi)
ST.Add("group", L["Gruppe, Rollen, Talente (Rollenabgleich, Raid-Bereitschaft)"], CheckGroup)
ST.Add("chat", L["Addon-Nachrichten im Chat-Kanal (nur Abfrage, nichts gesendet)"], CheckChat)
ST.Add("modules", L["Neue Funktionen geladen und aufrufbar"], CheckModules)
ST.Add("planning", L["Planung: Raid-Sperren, Reittier- und Haustier-Journal, Tagesreset, Ausrüsten (Instanz-IDs, Sammelziele, Sets)"], CheckPlanning)
-- GuildPride Intelligence: geladen, Seite da, eine Auswertung läuft (Zahlen nur zur Info)
ST.INTEL_MODULES = {
    { "Intel", "Intel", { "Evaluate", "Score", "SetStatus", "OpenPage" }, function(m) return type(m.Evaluate(GetServerTime()).list) == "table" end },
    -- Handelsbuch braucht die Auktionsrechnungen im Briefkasten
    { "Tasks", "Tasks", { "Add", "Claim", "List", "Open" }, function(m) return type(m.List(GetServerTime())) == "table" end },
    { "BossPlan", "BossNotes", { "Parse", "Checklist", "OpenChecklist" }, function(m) return #m.Parse("Phase 1: x // [ ] y").checks == 1 end },
    { "TradeBook", "TradeBook", { "ScanMail", "Sum", "Open" }, function() return type(GetInboxInvoiceInfo) == "function" and type(GetInboxHeaderInfo) == "function" end },
}
local function CheckIntel()
    local status, mods = CheckList(ST.INTEL_MODULES)
    local out = { mods }
    local I = ns.Intel
    if I and I.Evaluate then
        local ok, res = pcall(I.Evaluate, GetServerTime(), true)
        if ok and type(res) == "table" then
            out[#out + 1] = (L["%d Regeln aktiv, %d pausiert · berechnet in %.1f ms"]):format(#I.ruleList - #res.skipped, #res.skipped, tonumber(res.ms) or 0)
        end
    end
    return status, out
end
ST.Add("intel", L["GuildPride Intelligence: Regeln, Datenquellen, Auswertung"], CheckIntel)
ST.Add("saved", L["Gespeicherte Daten: Größe (GuildPrideDB, GuildPrideAHDB)"], CheckSaved)

---------------------------------------------------------------------
-- Ausführen und Bericht
---------------------------------------------------------------------
-- Ein Prüfpunkt: status, Einzelheiten (Liste von Texten); ein Fehler in der Prüfung = UNSICHER
function ST.RunOne(c)
    local ok, status, detail = pcall(c[3])
    if not ok then return ST.UNSURE, { (L["Prüfung selbst fehlgeschlagen: %s"]):format(tostring(status):sub(1, 200)) } end
    if not RANK[status] then status = ST.UNSURE end
    if type(detail) == "string" then detail = { detail } elseif type(detail) ~= "table" then detail = {} end
    return status, detail
end

function ST.Run()
    local out = {}
    for _, c in ipairs(ST.checks) do
        local s, d = ST.RunOne(c)
        out[#out + 1] = { id = c[1], text = c[2], status = s, detail = d }
    end
    return out
end

local WORD = { ok = "OK", missing = "FEHLT", unsure = "UNSICHER" }
function ST.Word(status) return status == ST.OK and "OK" or L[WORD[status] or "UNSICHER"] end

function ST.Report(results)
    results = results or ST.Run()
    local version, build, _, toc = GetBuildInfo()
    local n = { ok = 0, missing = 0, unsure = 0 }
    for _, r in ipairs(results) do n[r.status] = (n[r.status] or 0) + 1 end
    local lines = {
        ("%s · GuildPride %s · WoW %s · Build %s · Interface %s · %s · %s (%s) · %s"):format(L["GuildPride-Selbsttest"], tostring(ns.VERSION or "?"),
            tostring(version or "?"), tostring(build or "?"), tostring(toc or "?"), tostring(GetLocale and GetLocale() or "?"),
            ns.IS_FOREVER and "Forever" or "Classic/Retail", tostring(ns.CLIENT_TAG or "?"), date("%d.%m.%Y %H:%M")),
        (L["Ergebnis: %d OK · %d FEHLT · %d UNSICHER"]):format(n.ok, n.missing, n.unsure),
    }
    for _, r in ipairs(results) do
        lines[#lines + 1] = ""
        lines[#lines + 1] = ("[%s] %s – %s"):format(ST.Word(r.status), r.id, tostring(r.text))
        for _, d in ipairs(r.detail) do lines[#lines + 1] = "    " .. tostring(d) end
    end
    return table.concat(lines, "\n"), n
end

function ST.Open()
    local text, n = ST.Report()
    if ns.ShowCopy then ns.ShowCopy(L["Selbsttest – alles markieren, kopieren und uns schicken"], text) else print(text) end
    ns.Print((L["Ergebnis: %d OK · %d FEHLT · %d UNSICHER"]):format(n.ok, n.missing, n.unsure))
end

ns.Command({ "selbsttest", "selftest" }, function() ST.Open() end)
