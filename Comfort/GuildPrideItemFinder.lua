-- GuildPride: „Wo liegt X?“ (/gp wo Name). Merkt, was in Taschen und Bank jedes Charakters liegt, wenn du
-- dort warst. Nur auf deinem Rechner gespeichert, nichts wird gesendet. Der Stand ist immer der Zeitpunkt,
-- zu dem du dort zuletzt warst.
local ADDON, ns = ...
local L = ns.L

local F = {}
ns.ItemFinder = F

local function On() return type(GuildPrideDB) == "table" and GuildPrideDB.itemFind == true end

-- Daten: GuildPrideDB.itemLocs.chars[Charakter][„bags“ | „bank“] = { items = {[id] = Anzahl}, t = Zeit }
--        GuildPrideDB.itemLocs.names[id] = Name (für die Suche)
local function DB()
    GuildPrideDB.itemLocs = type(GuildPrideDB.itemLocs) == "table" and GuildPrideDB.itemLocs or {}
    local db = GuildPrideDB.itemLocs
    db.chars = type(db.chars) == "table" and db.chars or {}
    db.names = type(db.names) == "table" and db.names or {}
    return db
end

-- Anzahl der Taschen aus dem Spiel; was keine Zahl ist, zählt wie der Standard
local function Slots(v, default) v = tonumber(v); return v or default end
local function BagList()
    local t = {}
    for b = 0, Slots(NUM_BAG_SLOTS, 4) do t[#t + 1] = b end
    return t
end
local function BankList()
    local t = { -1 }   -- Hauptbank
    local first = Slots(NUM_BAG_SLOTS, 4)
    for b = first + 1, first + Slots(NUM_BANKBAGSLOTS, 7) do t[#t + 1] = b end
    return t
end

-- Zählt je Gegenstand, was in diesen Behältern liegt; merkt die Namen dazu (names[id] = Name).
-- Gibt nil zurück, wenn das Spiel keine Taschen-Schnittstelle hat.
function F.Scan(bags, names)
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    local out = {}
    for _, bag in ipairs(bags or {}) do
        for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
            local info = C.GetContainerItemInfo(bag, slot)
            local id = type(info) == "table" and info.itemID or nil
            if type(id) == "number" and not ns.IsSecret(id) then
                local n = info.stackCount
                n = (type(n) == "number" and not ns.IsSecret(n)) and n or 1
                out[id] = (out[id] or 0) + n
                local link = info.hyperlink
                if names and not names[id] and type(link) == "string" and not ns.IsSecret(link) then
                    names[id] = link:match("%[(.-)%]")
                end
            end
        end
    end
    return out
end

-- Taschen („bags“) oder Bank („bank“) dieses Charakters speichern. Nur mit eingeschaltetem Schalter.
function F.Save(where)
    if not On() then return end
    local db = DB()
    local items = F.Scan(where == "bank" and BankList() or BagList(), db.names)
    if not items then return end
    local me = ns.Me()
    if type(me) ~= "string" then return end
    db.chars[me] = type(db.chars[me]) == "table" and db.chars[me] or {}
    db.chars[me][where] = { items = items, t = time and time() or 0 }
end

-- Treffer (rein, getestet): chars wie oben, names[id] = Name. Teiltreffer ohne Groß und Klein.
function F.Search(chars, names, text)
    local needle = strtrim(tostring(text or "")):lower()
    local out = {}
    if needle == "" or type(chars) ~= "table" or type(names) ~= "table" then return out end
    for who, rec in pairs(chars) do
        for _, where in ipairs({ "bags", "bank" }) do
            local snap = type(rec) == "table" and rec[where] or nil
            if type(snap) == "table" and type(snap.items) == "table" then
                for id, count in pairs(snap.items) do
                    local name = names[id]
                    if type(name) == "string" and name:lower():find(needle, 1, true) then
                        out[#out + 1] = { who = who, where = where, name = name, count = count, t = snap.t or 0 }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.who < b.who
    end)
    return out
end

-- „vor 5 Min.“, „vor 3 Std.“, „vor 2 Tagen“ (rein, getestet)
function F.Ago(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    if sec < 3600 then return (L["vor %d Min."]):format(math.max(1, math.floor(sec / 60))) end
    if sec < 86400 then return (L["vor %d Std."]):format(math.floor(sec / 3600)) end
    return (L["vor %d Tagen"]):format(math.floor(sec / 86400))
end

-- /gp wo Name: Zeilen ausgeben
function F.Command(rest)
    if not On() then ns.Print(L["Die Gegenstands-Merkliste ist aus. Einstellungen › Komfort: „Gegenstands-Merkliste“."]); return end
    rest = strtrim(rest or "")
    if rest == "" then ns.Print(L["Wo liegt was? /gp wo Name des Gegenstands (ein Teil des Namens genügt)."]); return end
    local db = DB()
    local rows = F.Search(db.chars, db.names, rest)
    if #rows == 0 then
        ns.Print((L["„%s“ habe ich in keinem Charakter gesehen. Gemerkt wird nur, wo du zuletzt warst."]):format(rest))
        return
    end
    local now = time and time() or 0
    local where = { bags = L["Taschen"], bank = L["Bank"] }
    for i, r in ipairs(rows) do
        if i > 30 then ns.Print(L["Mehr als 30 Treffer. Den Namen genauer eingeben."]); break end
        ns.Print((L["%d × %s: %s, %s (%s)"]):format(r.count, r.name, r.who, where[r.where] or r.where, F.Ago(now - r.t)))
    end
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if not On() then return end
    if event == "BAG_UPDATE_DELAYED" then
        ns.Debounce("itemLocs", 3, function() ns.Try(F.Save, "bags") end)
    elseif event == "BANKFRAME_OPENED" then
        ns.Try(F.Save, "bank")
    elseif event == "PLAYER_LOGIN" then
        C_Timer.After(8, function() ns.Try(F.Save, "bags") end)
    end
end)
