-- GuildPride: Ausrüstungssets (/gp sets; Schalter loadouts, ab Medium)
-- Eigene Sets je Charakter: aus der aktuellen Ausrüstung speichern, umbenennen, löschen, Rolle (Tank, Heilung,
-- Schaden, PvP) und Boss/Notiz. Je Set: Vergleich mit der angelegten Ausrüstung, fehlende Teile (weder angelegt
-- noch in Taschen/Bank), Fortschritt in Prozent und Wert nach Scales (Gewichte der Spezialisierung zur Rolle).
-- Fehlende Teile lassen sich auf die Wunschliste setzen (Raid/GuildPrideWishlist.lua); taucht ein fehlendes Teil
-- in den Taschen auf, sagt der Chat Bescheid. Quelle eines fehlenden Teils: Boss-Drops aus den Dungeon-Daten.
-- Anlegen nur per Klick, nie im Kampf, nur aus den Taschen (C_Item.EquipItemByName, in Forever vorhanden).
-- Gespeichert: GuildPrideDB.loadoutData = { v = 1, chars = { [Name] = { sets = { { name, role, boss, t, items = { [Platz] = { id, link } } } } } } }
local ADDON, ns = ...
local L = ns.L

local Lo = {}
ns.Loadouts = Lo
Lo.VERSION, Lo.MAX_SETS = 1, 20
-- Plätze in Anzeige-Reihenfolge (ohne Hemd und Wappenrock)
Lo.SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local SLOT_OK = {}
for _, s in ipairs(Lo.SLOTS) do SLOT_OK[s] = true end
Lo.ROLES = { "dps", "tank", "heal", "pvp" }
local ROLE_LABEL = { dps = "Schaden", tank = "Tank", heal = "Heilung", pvp = "PvP" }

local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
function Lo.Wanted() return Opt("loadouts") and (not ns.TierAllows or ns.TierAllows("solo")) end
local Secret = function(v) return ns.IsSecret and ns.IsSecret(v) end

local function ItemID(link)
    if type(link) == "number" then return link end
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

---------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------
local function ValidSet(s)
    return type(s) == "table" and type(s.name) == "string" and s.name ~= "" and type(s.items) == "table"
end
function Lo.Migrate(t)
    t.chars = type(t.chars) == "table" and t.chars or {}
    for name, c in pairs(t.chars) do
        if type(name) ~= "string" or type(c) ~= "table" then
            t.chars[name] = nil
        else
            c.sets = type(c.sets) == "table" and c.sets or {}
            for i = #c.sets, 1, -1 do
                local s = c.sets[i]
                if not ValidSet(s) then
                    table.remove(c.sets, i)
                else
                    s.role = ROLE_LABEL[s.role] and s.role or "dps"
                    for slot, it in pairs(s.items) do
                        if not SLOT_OK[slot] or type(it) ~= "table" or not ns.Bounded(it.id, 1, 2 ^ 31) then s.items[slot] = nil end
                    end
                end
            end
            while #c.sets > Lo.MAX_SETS do table.remove(c.sets, 1) end
        end
    end
end
function Lo.DB() return ns.Store("loadoutData", Lo.VERSION, Lo.Migrate) end
function Lo.Sets(char)
    char = char or ns.Me()
    local chars = Lo.DB().chars
    if type(chars[char]) ~= "table" then chars[char] = { sets = {} } end
    return chars[char].sets
end
function Lo.Find(name, char)
    for i, s in ipairs(Lo.Sets(char)) do if s.name == name then return s, i end end
end

---------------------------------------------------------------------
-- Ausrüstung lesen
---------------------------------------------------------------------
-- Angelegte Teile: { [Platz] = Link }
function Lo.Worn()
    local out = {}
    if type(GetInventoryItemLink) ~= "function" then return out end
    for _, slot in ipairs(Lo.SLOTS) do
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        if ok and type(link) == "string" and not Secret(link) then out[slot] = link end
    end
    return out
end

-- Besitzt der Charakter das Teil (Taschen und Bank)?
function Lo.Owned(id)
    local I = C_Item
    if not (I and I.GetItemCount) then return false end
    local ok, n = pcall(I.GetItemCount, id, true)
    return ok and type(n) == "number" and not Secret(n) and n > 0
end

---------------------------------------------------------------------
-- Anlegen, umbenennen, löschen
---------------------------------------------------------------------
local function CleanName(name) return ns.Clean(strtrim(tostring(name or "")), 40) end

-- Aktuelle Ausrüstung als Set speichern (gleicher Name: überschreiben)
function Lo.SaveCurrent(name, role, boss, worn)
    name = CleanName(name)
    if name == "" then return false, L["Name fehlt."] end
    role = ROLE_LABEL[role] and role or "dps"
    worn = worn or Lo.Worn()
    local items = {}
    for slot, link in pairs(worn) do
        local id = ItemID(link)
        if id and SLOT_OK[slot] then items[slot] = { id = id, link = #link < 300 and link or nil } end
    end
    if not next(items) then return false, L["Keine Ausrüstung gefunden."] end
    local sets = Lo.Sets()
    local s = Lo.Find(name)
    if not s then
        if #sets >= Lo.MAX_SETS then return false, (L["Höchstens %d Sets je Charakter."]):format(Lo.MAX_SETS) end
        s = { name = name }
        sets[#sets + 1] = s
    end
    s.role, s.items, s.t = role, items, GetServerTime()
    s.boss = boss and ns.Clean(boss, 60) or s.boss
    return true, s
end

function Lo.Rename(old, new)
    new = CleanName(new)
    local s = Lo.Find(old)
    if not s or new == "" then return false end
    if new ~= old and Lo.Find(new) then return false end
    s.name = new
    return true
end

function Lo.Delete(name)
    local _, i = Lo.Find(name)
    if not i then return false end
    table.remove(Lo.Sets(), i)
    return true
end

function Lo.SetRole(name, role)
    local s = Lo.Find(name)
    if not s or not ROLE_LABEL[role] then return false end
    s.role = role
    return true
end

function Lo.SetBoss(name, boss)
    local s = Lo.Find(name)
    if not s then return false end
    boss = ns.Clean(strtrim(boss or ""), 60)
    s.boss = boss ~= "" and boss or nil
    return true
end

---------------------------------------------------------------------
-- Vergleich (rein, ohne Spiel prüfbar über worn/owned)
---------------------------------------------------------------------
-- → { slots = { { slot, want, have, state = "ok" | "bags" | "missing" | "empty" } }, total, ok, bags, missing, pct }
function Lo.Compare(set, worn, owned)
    worn, owned = worn or Lo.Worn(), owned or Lo.Owned
    local out = { slots = {}, total = 0, ok = 0, bags = 0, missing = 0 }
    for _, slot in ipairs(Lo.SLOTS) do
        local want = set.items[slot]
        local have = worn[slot]
        local row = { slot = slot, want = want, have = have }
        if want then
            out.total = out.total + 1
            local haveId = ItemID(have)
            if haveId == want.id then
                row.state = "ok"; out.ok = out.ok + 1
            elseif owned(want.id) or (slot == 11 and ItemID(worn[12]) == want.id) or (slot == 12 and ItemID(worn[11]) == want.id)
                or (slot == 13 and ItemID(worn[14]) == want.id) or (slot == 14 and ItemID(worn[13]) == want.id) then
                row.state = "bags"; out.bags = out.bags + 1
            else
                row.state = "missing"; out.missing = out.missing + 1
            end
        else
            row.state = "empty"
        end
        out.slots[#out.slots + 1] = row
    end
    out.pct = out.total > 0 and math.floor((out.ok + out.bags) * 100 / out.total + 0.5) or 0
    return out
end

-- Scales-Gewichte zur Rolle (Spezialisierung mit passendem Schlüssel, sonst die aktive)
function Lo.Weights(role)
    local S = ns.Scales
    if not (S and type(S.weights) == "table") then return nil end
    local want = role == "tank" and "TANK" or role == "heal" and "HEAL" or role == "dps" and "DPS" or nil
    if want and S.Specs and S.Specs.List then
        local ok, list = pcall(S.Specs.List)
        if ok and type(list) == "table" then
            for _, sp in ipairs(list) do
                if type(sp.key) == "string" and sp.key:sub(-#want) == want and type(sp.weights) == "table" then return sp.weights end
            end
        end
    end
    return S.weights
end

-- Wert eines Sets nach Scales (nil ohne Scales)
function Lo.Score(set, weights)
    local S = ns.Scales
    local Cmp = S and S.Compare
    weights = type(weights) == "table" and weights or Lo.Weights(set.role)
    if not (Cmp and Cmp.ItemScore and weights) then return nil end
    local total = 0
    for slot, it in pairs(set.items) do
        local link = it.link or ("item:" .. it.id)
        local ok, v = pcall(Cmp.ItemScore, link, weights, slot == 17)
        if ok and type(v) == "number" then total = total + v end
    end
    return math.floor(total + 0.5)
end

-- Alle Sets nebeneinander: { { set, cmp, score } } (bester Wert zuerst)
function Lo.Overview(worn, owned)
    local out = {}
    for _, s in ipairs(Lo.Sets()) do
        out[#out + 1] = { set = s, cmp = Lo.Compare(s, worn, owned), score = Lo.Score(s) }
    end
    table.sort(out, function(a, b)
        if (a.score or -1) ~= (b.score or -1) then return (a.score or -1) > (b.score or -1) end
        return a.set.name < b.set.name
    end)
    return out
end

-- Fehlende Teile auf die Wunschliste (Stufe normal). → Anzahl neu gesetzt
function Lo.WishMissing(set, worn, owned)
    local W = ns.Wish
    if not (W and W.Set) then return 0 end
    local n = 0
    for _, r in ipairs(Lo.Compare(set, worn, owned).slots) do
        if r.state == "missing" and W.Set(r.want.id, 1) then n = n + 1 end
    end
    return n
end

---------------------------------------------------------------------
-- Anlegen (nur außerhalb des Kampfes, nur aus den Taschen)
---------------------------------------------------------------------
function Lo.Equip(set, worn, owned)
    if InCombatLockdown and InCombatLockdown() then return false, L["Im Kampf kann GuildPride nichts anlegen."] end
    local equip = (C_Item and C_Item.EquipItemByName) or _G.EquipItemByName
    if type(equip) ~= "function" then return false, L["Das Spiel bietet kein Anlegen für Addons."] end
    local cmp = Lo.Compare(set, worn, owned)
    local done, missing = 0, 0
    for _, r in ipairs(cmp.slots) do
        if r.state == "bags" then
            local ok = pcall(equip, r.want.link or r.want.id, r.slot)
            if ok then done = done + 1 end
        elseif r.state == "missing" then
            missing = missing + 1
        end
    end
    return true, done, missing
end

---------------------------------------------------------------------
-- Gefundene fehlende Teile melden
---------------------------------------------------------------------
local found = {}   -- [itemID] = true: schon gemeldet (diese Sitzung)
function Lo.CheckFound(owned)
    if not Lo.Wanted() then return 0 end
    owned = owned or Lo.Owned
    local worn, n = Lo.Worn(), 0
    for _, s in ipairs(Lo.Sets()) do
        for _, it in pairs(s.items) do
            if not found[it.id] then
                local wornNow = false
                for _, link in pairs(worn) do if ItemID(link) == it.id then wornNow = true end end
                if wornNow then
                    found[it.id] = true   -- schon angelegt: nicht melden
                elseif owned(it.id) then
                    found[it.id] = true
                    n = n + 1
                    ns.Print((L["Gefunden: %s für dein Set „%s“."]):format(it.link or ("item:" .. it.id), s.name))
                end
            end
        end
    end
    return n
end
-- Beim Einloggen: was schon da ist, nicht melden
function Lo.PrimeFound(owned)
    owned = owned or Lo.Owned
    for _, s in ipairs(Lo.Sets()) do
        for _, it in pairs(s.items) do if owned(it.id) then found[it.id] = true end end
    end
end
function Lo.ResetFound() wipe(found) end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local state = { set = nil }
local COLOR = { ok = "|cff40ff40", bags = "|cffffd100", missing = "|cffff6060", empty = "|cff666666" }
local STATE_TEXT = { ok = "angelegt", bags = "in Taschen/Bank", missing = "fehlt", empty = "–" }

local function SlotName(slot)
    local U = ns.Upgrades
    return U and U.SlotName and U.SlotName(slot) or tostring(slot)
end

function Lo.Lines(now)
    local lines, rows = {}, {}
    local list = Lo.Overview()
    if not state.set then
        for _, o in ipairs(list) do
            local s, c = o.set, o.cmp
            lines[#lines + 1] = ("|cfff0c88c%s|r  |cff999999%s%s|r  %d %%  (%d/%d)%s"):format(s.name, L[ROLE_LABEL[s.role]],
                s.boss and (" · " .. s.boss) or "", c.pct, c.ok + c.bags, c.total,
                o.score and ("  |cff8cc8ff" .. (L["Scales %d"]):format(o.score) .. "|r") or "")
            local name = s.name
            rows[#rows + 1] = { tip = s.name, tipMore = { (L["%d angelegt · %d in Taschen/Bank · %d fehlen"]):format(c.ok, c.bags, c.missing),
                L["Klick: Set öffnen"] }, click = function() state.set = name; Lo.Refresh() end }
        end
        return lines, rows
    end
    local s = Lo.Find(state.set)
    if not s then state.set = nil; return Lo.Lines(now) end
    local c = Lo.Compare(s)
    lines[1] = ("|cffffd100%s|r  %s · %d %%"):format(s.name, L[ROLE_LABEL[s.role]], c.pct)
    rows[1] = { tip = L["Klick: zurück zur Übersicht"], click = function() state.set = nil; Lo.Refresh() end }
    for _, r in ipairs(c.slots) do
        if r.state ~= "empty" then
            local src = r.state == "missing" and ns.ItemDropText(r.want.id)
            lines[#lines + 1] = ("   %s  %s%s|r  %s%s"):format(SlotName(r.slot), COLOR[r.state], L[STATE_TEXT[r.state]],
                r.want.link or ("item:" .. r.want.id), src and ("  |cff888888" .. src .. "|r") or "")
            rows[#rows + 1] = { link = r.want.link or ("item:" .. r.want.id) }
        end
    end
    return lines, rows
end

function Lo.Refresh()
    if not (win and win:IsShown()) then return end
    local lines, rows = Lo.Lines(GetServerTime())
    win.list = rows
    win:SetLines(lines)
    local inSet = state.set ~= nil
    for _, b in ipairs({ win.equip, win.wish, win.role, win.rename, win.del }) do b:SetShown(inSet) end
    win.save:SetText(inSet and L["Neu speichern"] or L["Aktuelle speichern …"])
    local s = inSet and Lo.Find(state.set)
    if s then win.role:SetText(L[ROLE_LABEL[s.role]]) end
end

local function Report(ok, a, b)
    if not ok then ns.Print(a); return end
    ns.Print((L["Angelegt: %d Teile. Fehlen: %d."]):format(a or 0, b or 0))
end

function Lo.Open(on)
    if not Lo.Wanted() then ns.Print(L["Ausrüstungssets sind aus (Einstellungen › Planung)."]); return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideLoadouts", title = L["Ausrüstungssets"], rows = 18, width = 600, extra = 44,
            sub = L["Sets je Charakter, Vergleich mit deiner Ausrüstung und Scales-Wert. Klick öffnet ein Set."],
            empty = L["Noch keine Sets. „Aktuelle speichern …“ legt eins aus deiner Ausrüstung an."] })
        win.save = ns.WinButton(win, L["Aktuelle speichern …"], 140)
        win.equip = ns.WinButton(win, L["Anlegen"], 80, win.save)
        win.wish = ns.WinButton(win, L["Fehlende wünschen"], 130, win.equip)
        win.role = ns.WinButton(win, L["Schaden"], 80, win.wish)
        win.rename = ns.WinButton(win, L["Umbenennen"], 90, win.role)
        win.del = ns.WinButton(win, L["Löschen"], 70, win.rename)
        win.save:SetScript("OnClick", function()
            if state.set then
                local s = Lo.Find(state.set)
                local ok, err = Lo.SaveCurrent(state.set, s and s.role, s and s.boss)
                if not ok then ns.Print(err) end
                Lo.Refresh()
                return
            end
            ns.AskLine(L["Name des Sets; Boss oder Notiz (optional)"], "", function(text)
                local name, boss = strsplit(";", text)
                local ok, res = Lo.SaveCurrent(name, "dps", boss and strtrim(boss) ~= "" and strtrim(boss) or nil)
                if not ok then ns.Print(res) else state.set = res.name end
                Lo.Refresh()
            end)
        end)
        win.equip:SetScript("OnClick", function()
            local s = Lo.Find(state.set or "")
            if s then Report(Lo.Equip(s)) end
            C_Timer.After(1, Lo.Refresh)
        end)
        win.wish:SetScript("OnClick", function()
            local s = Lo.Find(state.set or "")
            if s then ns.Print((L["%d fehlende Teile auf die Wunschliste gesetzt."]):format(Lo.WishMissing(s))) end
        end)
        win.role:SetScript("OnClick", function()
            local s = Lo.Find(state.set or "")
            if not s then return end
            for i, r in ipairs(Lo.ROLES) do
                if r == s.role then Lo.SetRole(s.name, Lo.ROLES[i % #Lo.ROLES + 1]); break end
            end
            Lo.Refresh()
        end)
        win.rename:SetScript("OnClick", function()
            local old = state.set
            if not old then return end
            local s = Lo.Find(old)
            ns.AskLine(L["Neuer Name; Boss oder Notiz"], old .. (s and s.boss and ("; " .. s.boss) or ""), function(text)
                local name, boss = strsplit(";", text)
                if Lo.Rename(old, name) then state.set = CleanName(name) end
                Lo.SetBoss(state.set, boss)
                Lo.Refresh()
            end)
        end)
        win.del:SetScript("OnClick", function()
            if state.set and Lo.Delete(state.set) then state.set = nil end
            Lo.Refresh()
        end)
        ns.ClickableRows(win, function() return win.list end)
        win:SetScript("OnShow", function() win.offset = 0; Lo.Refresh() end)
    end
    if on == nil then on = not win:IsShown() end
    win:SetShown(on)
    if on then Lo.Refresh() end
end
Lo.Window = function() return win end
Lo.State = state

---------------------------------------------------------------------
-- Dashboard und Tagesplaner
---------------------------------------------------------------------
-- Set, an dem gerade gearbeitet wird: das mit dem höchsten Fortschritt unter 100 %
function Lo.Goal(worn, owned)
    local best
    for _, o in ipairs(Lo.Overview(worn, owned)) do
        if o.cmp.missing > 0 and (not best or o.cmp.pct > best.cmp.pct) then best = o end
    end
    return best
end

if ns.Widgets then
    ns.Widgets.Register({ key = "loadouts", order = 30, label = L["Ausrüstungsziele"], wanted = Lo.Wanted,
        row = function()
            if #Lo.Sets() == 0 then return nil end
            local g = Lo.Goal()
            if not g then return { text = L["Ausrüstungsziele: alle Sets vollständig"], click = function() Lo.Open(true) end } end
            return { text = (L["Ausrüstungsziel: %s – %d %%"]):format(g.set.name, g.cmp.pct),
                     sub = (L["%d Teile fehlen"]):format(g.cmp.missing), click = function() state.set = g.set.name; Lo.Open(true) end }
        end })
end

if ns.AddPlannerSource then
    ns.AddPlannerSource("loadouts", function(add)
        if not Lo.Wanted() then return end
        local g = Lo.Goal()
        if not g then return end
        local n = 0
        for _, r in ipairs(g.cmp.slots) do
            local src = r.state == "missing" and ns.ItemDropText(r.want.id)
            if src and n < 2 then
                n = n + 1
                add({ id = "loadout:" .. r.want.id, prio = 41, kind = "upgrade", char = ns.Me(),
                      text = (L["Fehlendes Teil farmen: %s"]):format(r.want.link or ("item:" .. r.want.id)),
                      sub = (L["Set „%s“ · %s"]):format(g.set.name, src),
                      click = function() state.set = g.set.name; Lo.Open(true) end })
            end
        end
    end, "solo", L["Ausrüstungssets"])
end

---------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED")
ev:SetScript("OnEvent", function(_, event)
    if type(GuildPrideDB) ~= "table" or not Lo.Wanted() then return end
    if event == "PLAYER_LOGIN" then
        C_Timer.After(12, function() ns.Try(Lo.PrimeFound) end)
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.Debounce("loadoutsFound", 3, function() if not InCombatLockdown() then ns.Try(Lo.CheckFound) end end)
    end
    if win and win:IsShown() then ns.Debounce("loadoutsWin", 1, function() ns.Try(Lo.Refresh) end) end
end)

ns.Command({ "sets", "loadouts", "ausruestung", "ausrüstung" }, function() Lo.Open() end)
