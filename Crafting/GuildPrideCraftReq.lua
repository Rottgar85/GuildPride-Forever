-- GuildPride Handwerk: automatische Handwerksanfragen beim Levelaufstieg (/gp handwerksanfragen)
-- Wer eine Stufe erreicht, bei der er neue Ausrüstung brauchen kann, bekommt von GuildPride Vorschläge: nur
-- Gegenstände, die ein Gildenmitglied laut Handwerker-Verzeichnis herstellen kann und die laut Scales
-- (Upgrade-Finder-Vergleich) eine echte Verbesserung gegenüber dem Angelegten sind. Jeder Handwerker mit dem
-- Rezept bekommt eine persönliche Nachricht (Messenger, auch offline) und kann annehmen oder ablehnen.
--
-- Kein eigenes Netzwerk: alles läuft über den Messenger (NMS/NMR/NMF/NMA) und die Gildenaufträge (ORD/ORA).
-- Die Steuerdaten stehen als Zeichenfolge {HW1:Art:Felder} am Ende des Nachrichtentextes. Der Messenger gibt
-- jede empfangene Nachricht an den Filter R.OnMessage; der übersetzt den Text für den Empfänger (R.Render).
--   Q  auftrag · gegenstand · rezept · stufe   Besitzer → Handwerker (sichtbar: die eigentliche Anfrage)
--   A  auftrag                                  Handwerker → Besitzer: „ich übernehme“
--   D  auftrag                                  Handwerker → Besitzer: „ich lehne ab“
--   Y  auftrag / N  auftrag                     Besitzer → Handwerker: bestätigt / schon vergeben oder geschlossen
--   S  auftrag · w|d|g                          Handwerker → Besitzer: in Arbeit / fertig / abgegeben
--   C  auftrag · t|x                            Besitzer → Handwerker: von anderem übernommen / geschlossen
-- Der Besitzer entscheidet: nur er vergibt einen Auftrag, so übernehmen nie zwei denselben. Der Auftrag selbst
-- steht in den Gildenaufträgen (AuctionHouse/GuildPrideAHOrders.lua); die Übernahme wird dort wie immer
-- (ORA) bekannt gemacht. GuildPride bewegt nie Gegenstände, Gold oder Material.
-- Gespeichert je Gilde: craftReqOwn[auftrag] = eigene Anfrage, craftReqJobs[besitzer·auftrag] = Anfrage an dich
local ADDON, ns = ...
local L = ns.L

local R = {}
ns.CraftReq = R

R.MIN_LEVEL = 10           -- darunter keine automatischen Anfragen
R.EVERY = 5                -- ab Werk: bei jeder 5. Stufe
R.DAYS = 3                 -- ab Werk: nach 3 Tagen ohne Annahme schließen
R.MAX_ITEMS = 3            -- Gegenstände je Levelaufstieg
R.MAX_CRAFTERS = 60        -- Handwerker je Gegenstand: praktisch jeder, nur eine Sicherung gegen Riesengilden
R.MAX_PER_CRAFTER = 3      -- offene Anfragen von dir an denselben Handwerker
R.MAX_JOBS = 40            -- Anfragen an dich, die gemerkt werden
R.PRUNE = 14 * 86400       -- erledigte und geschlossene Einträge so lange behalten
local RETRY_COOL = 3 * 86400   -- derselbe Gegenstand nach Abbruch erst nach so langer Zeit wieder
local MARK = "{HW1:%s}"

local function Now() return GetServerTime() end
local function Me() return ns.Me() end
local function MainOf(n) return ns.MainOf and ns.MainOf(n) or n end
local function Opt(key) return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false end
local function NumOpt(key, default, lo, hi)
    local v = type(GuildPrideDB) == "table" and tonumber(GuildPrideDB[key])
    if not v then return default end
    return math.max(lo, math.min(hi, math.floor(v)))
end
function R.Wanted() return Opt("craftReqAuto") end
function R.Every() return NumOpt("craftReqEvery", R.EVERY, 1, 20) end
function R.Days() return NumOpt("craftReqDays", R.DAYS, 0, 30) end

local function Own() return ns.GuildTable("craftReqOwn") end
local function Jobs() return ns.GuildTable("craftReqJobs") end
local function JobKey(ownerMain, oid) return ownerMain .. "\030" .. oid end
R.Own, R.Jobs = Own, Jobs

local function ValidOid(s) return type(s) == "string" and #s >= 2 and #s <= 16 and s:match("^%w+$") ~= nil end

local function ItemName(id)
    local n = ns.AH and ns.AH.ItemName and ns.AH.ItemName(id)
    return (type(n) == "string" and n ~= "" and n) or ("#" .. tostring(id))
end
local function ItemLink(id)
    local I = C_Item
    local link
    if I and I.GetItemInfo then
        local _, l = I.GetItemInfo(id)   -- nur der zweite Rückgabewert ist der Link
        link = l
    end
    if type(link) == "string" and not (ns.IsSecret and ns.IsSecret(link)) then return link end
    return ItemName(id)
end
R.ItemName, R.ItemLink = ItemName, ItemLink
local function Short(n) return Ambiguate and Ambiguate(tostring(n or "?"), "guild") or tostring(n) end

---------------------------------------------------------------------
-- Zustände
---------------------------------------------------------------------
-- Eigene Anfrage: open, accepted, working, done, declined, cancelled
-- Anfrage an dich: new, asking, accepted, working, done, declined, taken, closed
local OWN_TEXT = { open = "Offen", accepted = "Angenommen", working = "In Bearbeitung", done = "Fertiggestellt",
                   declined = "Abgelehnt", cancelled = "Abgebrochen" }
local JOB_TEXT = { new = "Offen", asking = "Offen", accepted = "Angenommen", working = "In Bearbeitung", done = "Fertiggestellt",
                   declined = "Abgelehnt", taken = "Abgebrochen", closed = "Abgebrochen" }
function R.StateText(st, own)
    local key = (own and OWN_TEXT or JOB_TEXT)[st]
    return key and L[key] or tostring(st or "?")
end
local function Live(st) return st == "open" or st == "accepted" or st == "working" or st == "declined" end

function R.Changed()
    if R.onChange then ns.Try(R.onChange) end
    if ns.AH and ns.AH.OrdersChanged then ns.Try(ns.AH.OrdersChanged) end
end

-- Zustand der eigenen Anfrage zu einem Gildenauftrag (für die Statusspalte), sonst nil
function R.StatusOf(oid)
    local rec = Own()[oid]
    if not rec then return nil end
    return { st = rec.st, by = rec.by, text = R.StateText(rec.st, true) }
end

---------------------------------------------------------------------
-- Senden (Messenger)
---------------------------------------------------------------------
local function Cut(s, n) s = tostring(s or ""); return #s > n and s:sub(1, n) or s end
local function SendTo(main, text, kind, ...)
    local M = ns.Messenger
    if not (M and M.Send) or not main then return false end
    local mark = MARK:format(table.concat({ kind, ... }, ":"))
    return M.Send(main, Cut(text, 300) .. " " .. mark, { silent = true }) ~= nil
end

local function Parse(text)
    local body = type(text) == "string" and text:match("{HW1:([%w:]+)}")
    if not body then return nil end
    local f = { strsplit(":", body) }
    return f[1], f
end
function R.Strip(text) return (tostring(text or ""):gsub("%s*{HW1:[%w:]*}", "")) end

local function Say(text, sound)
    ns.Print(text)
    if sound and Opt("craftReqSound") and GuildPrideDB and GuildPrideDB.sound ~= false and PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then
        PlaySound(SOUNDKIT.TELL_MESSAGE)
    end
end

---------------------------------------------------------------------
-- Rezepte: wer kann was herstellen?
---------------------------------------------------------------------
local function CraftsDB() return ns.GuildTable("crafts") end

-- Welches Item stellt ein Rezept her? Aus dem Zutaten-Cache oder dem Rezeptschema des Spiels – nie geraten
local outCache = {}
local function OutputOf(rid)
    local c = outCache[rid]
    if c ~= nil then return c or nil end
    local out
    local cache = type(GuildPrideDB) == "table" and type(GuildPrideDB.craftReagents) == "table" and GuildPrideDB.craftReagents[rid]
    out = type(cache) == "table" and tonumber(cache.out) or nil
    if not out then
        local T = C_TradeSkillUI
        if T and T.GetRecipeSchematic then
            local ok, sch = pcall(T.GetRecipeSchematic, rid, false)
            out = ok and type(sch) == "table" and tonumber(sch.outputItemID) or nil
        end
    end
    if out then outCache[rid] = out end
    return out
end
R.OutputOf = OutputOf

-- Welcher meiner Charaktere (Verzeichnis) kennt das Rezept? → Name, Beruf
local function MyRecipe(rid)
    local me = Me()
    local mine = MainOf(me)
    for name, e in pairs(CraftsDB()) do
        if type(e) == "table" and type(e.rec) == "table" and (name == me or MainOf(name) == mine) then
            for prof, ids in pairs(e.rec) do
                for _, x in ipairs(type(ids) == "table" and ids or {}) do
                    if tonumber(x) == rid then return name, prof end
                end
            end
        end
    end
    return nil
end
R.MyRecipe = MyRecipe

local function Blocked(name)
    if ns.CraftAsk and ns.CraftAsk.Blocked then return ns.CraftAsk.Blocked(name) end
    return ns.Block and ns.Block.IsBlocked and ns.Block.IsBlocked(name) or false
end

local function OnlineMain(main)
    local M = ns.Messenger
    return M and M.OnlineChars and #M.OnlineChars(main) > 0 or false
end

-- Anfragen, die du an einen Handwerker (Main) offen hast
local function OpenWith(main)
    local n = 0
    for _, rec in pairs(Own()) do
        if (rec.st == "open" or rec.st == "accepted" or rec.st == "working") and rec.sent and rec.sent[main] == "open" then n = n + 1 end
    end
    return n
end

-- Gibt es schon eine laufende (oder gerade erst gescheiterte) Anfrage für diesen Gegenstand?
local function HasRecent(item, now)
    for _, rec in pairs(Own()) do
        if rec.item == item then
            if Live(rec.st) and rec.st ~= "declined" then return true end
            if now - (rec.t or 0) < RETRY_COOL then return true end
        end
    end
    return false
end

---------------------------------------------------------------------
-- Gegenstände finden (in Stücken, damit nichts ruckelt)
---------------------------------------------------------------------
local function Chunked(list, per, fn, done)
    local i = 1
    local function Step()
        local stop = math.min(#list, i + per - 1)
        while i <= stop do fn(list[i], i); i = i + 1 end
        if i <= #list then C_Timer.After(0.05, Step) else done() end
    end
    Step()
end

-- Beim Aufheben gebunden (oder Questgegenstand): lässt sich nicht für andere herstellen und übergeben
local BIND_PICKUP, BIND_QUEST = 1, 4
function R.IsSoulbound(id)
    local I = C_Item
    if not (I and I.GetItemInfo) then return false end
    local ok, r = pcall(function() return select(14, I.GetItemInfo(id)) end)
    local bind = ok and tonumber(r)
    return bind == BIND_PICKUP or bind == BIND_QUEST
end

local running = false
function R.Running() return running end

-- Prüft die Gilde: { { item, hit, crafters = { {name, main, prof, level, recipe, online} } } } an done(list, note)
-- minPct: nur echte Verbesserungen ab so viel Prozent; Handwerker: laut Verzeichnis mit Rezept (kennt er es, hat er die Stufe)
function R.Find(minPct, done)
    local U = ns.Upgrades
    if not (U and U.Check and U.Context and U.Context()) then done({}, "noscales"); return end
    wipe(outCache)
    local me, myMain = Me(), MainOf(Me())
    -- 1. Rezept → Handwerker (nur Mitglieder, nicht du und deine Twinks, keine Blockierten)
    local byRecipe, names = {}, {}
    for name, e in pairs(CraftsDB()) do
        if type(e) == "table" and name ~= me and MainOf(name) ~= myMain and ns.IsGuildMember(name) then names[#names + 1] = name end
    end
    table.sort(names)
    Chunked(names, 10, function(name)
        local e = CraftsDB()[name]
        if Blocked(name) then return end
        local levels = {}
        for _, p in ipairs(e.profs or {}) do levels[p.n] = tonumber(p.l) or 0 end
        for prof, ids in pairs(type(e.rec) == "table" and e.rec or {}) do
            if (levels[prof] or 0) > 0 then   -- hat den Beruf wirklich (Fertigkeit > 0)
                for _, x in ipairs(type(ids) == "table" and ids or {}) do
                    local rid = tonumber(x)
                    if rid then
                        local list = byRecipe[rid]
                        if not list then list = {}; byRecipe[rid] = list end
                        list[#list + 1] = { name = name, prof = prof, level = levels[prof] }
                    end
                end
            end
        end
    end, function()
        -- 2. Rezept → Gegenstand (nur was das Spiel selbst verrät, nur anziehbare Dinge)
        local rids = {}
        for rid in pairs(byRecipe) do rids[#rids + 1] = rid end
        table.sort(rids)
        local items, order = {}, {}
        Chunked(rids, 150, function(rid)
            local out = OutputOf(rid)
            if not out then return end
            local I = C_Item
            if I and I.GetItemInfoInstant then
                local ok, _, _, _, equipLoc = pcall(I.GetItemInfoInstant, out)
                if ok and (type(equipLoc) ~= "string" or equipLoc == "" or equipLoc == "INVTYPE_TRINKET" or equipLoc == "INVTYPE_BAG") then return end
            end
            local it = items[out]
            if not it then it = { item = out, recipes = {} }; items[out] = it; order[#order + 1] = it end
            it.recipes[#it.recipes + 1] = rid
        end, function()
            -- 3. Scales-Vergleich: nur echte Verbesserungen für dich (der Spieleclient lädt Items nach: bis zu 3 Durchgänge)
            local hits, pending = {}, {}
            local function Judge(list, nextFn)
                local still = {}
                Chunked(list, 40, function(it)
                    local hit, wait = U.Check(it.item, minPct)
                    if hit and not hit.soon and not R.IsSoulbound(it.item) then it.hit = hit; hits[#hits + 1] = it
                    elseif wait then still[#still + 1] = it end
                end, function() nextFn(still) end)
            end
            local function Round(list, n)
                if #list == 0 then pending = {} end
                Judge(list, function(still)
                    if #still > 0 and n < 3 then C_Timer.After(2, function() Round(still, n + 1) end); return end
                    -- 4. Handwerker je Gegenstand
                    local out = {}
                    for _, it in ipairs(hits) do
                        local seen, crafters = {}, {}
                        for _, rid in ipairs(it.recipes) do
                            for _, c in ipairs(byRecipe[rid] or {}) do
                                local main = MainOf(c.name)
                                if not seen[main] then
                                    seen[main] = true
                                    crafters[#crafters + 1] = { name = c.name, main = main, prof = c.prof, level = c.level, recipe = rid,
                                                                online = OnlineMain(main) }
                                end
                            end
                        end
                        if #crafters > 0 then
                            table.sort(crafters, function(a, b)
                                if a.online ~= b.online then return a.online end
                                if a.level ~= b.level then return a.level > b.level end
                                return a.name < b.name
                            end)
                            out[#out + 1] = { item = it.item, hit = it.hit, crafters = crafters }
                        end
                    end
                    table.sort(out, function(a, b)
                        if a.hit.delta ~= b.hit.delta then return a.hit.delta > b.hit.delta end
                        return a.item < b.item
                    end)
                    done(out, #still > 0 and "pending" or nil)
                end)
            end
            Round(order, 1)
        end)
    end)
end

---------------------------------------------------------------------
-- Anfragen stellen (Besitzer)
---------------------------------------------------------------------
local function QuestionText(lvl, item, prof)
    return (L["Handwerksanfrage: %s ist Stufe %d und könnte „%s“ gebrauchen. Du kannst es herstellen (%s). Annehmen unter /gp handwerksanfragen."])
        :format(Short(Me()), lvl, Cut(ItemName(item), 40), Cut(prof or "?", 30))
end

-- Eine Anfrage für einen Gegenstand erstellen: Gildenauftrag anlegen, Handwerker benachrichtigen
function R.Create(entry, level)
    local AH = ns.AH
    if not (AH and AH.AddOrder) then return nil, "orders" end
    local now = Now()
    if HasRecent(entry.item, now) then return nil, "dup" end
    -- Handwerker auswählen: nicht überlastet, am besten online
    local picked = {}
    for _, c in ipairs(entry.crafters) do
        if #picked >= R.MAX_CRAFTERS then break end
        if OpenWith(c.main) < R.MAX_PER_CRAFTER then picked[#picked + 1] = c end
    end
    if #picked == 0 then return nil, "busy" end
    local order, why = AH.AddOrder(tostring(entry.item), 1, true)
    if not order then return nil, why or "order" end
    local rec = { item = entry.item, lvl = level, t = now, st = "open", sent = {}, chars = {}, slot = entry.hit and entry.hit.slot }
    Own()[order.id] = rec
    for _, c in ipairs(picked) do
        if SendTo(c.main, QuestionText(level, entry.item, c.prof), "Q", order.id, tostring(entry.item), tostring(c.recipe), tostring(level)) then
            rec.sent[c.main] = "open"
            rec.chars[c.main] = c.name
        end
    end
    if next(rec.sent) == nil then
        -- niemand erreichbar: Auftrag wird öffentlich, damit ihn die Gilde sehen kann
        rec.st = "declined"
        if AH.SetOrderPrivate then AH.SetOrderPrivate(order.id, false) end
    end
    R.Changed()
    return order, rec
end

-- Nach einem Levelaufstieg (oder von Hand): Vorschläge ermitteln und Anfragen stellen. report(text) für Meldungen
function R.Run(level, manual)
    if running then return false end
    if not IsInGuild() then return false end
    running = true
    local minPct = Opt("craftReqUpgrades") and 10 or nil   -- „nur echte Verbesserungen“: ab 10 %, sonst Scales-Schwelle (3 %)
    R.Find(minPct, function(list, note)
        running = false
        local made, names = 0, {}
        local slots = {}
        for _, entry in ipairs(list) do
            if made >= R.MAX_ITEMS then break end
            local slot = entry.hit and entry.hit.slot
            if not (slot and slots[slot]) then   -- je Platz nur der beste
                local order = R.Create(entry, level)
                if order then
                    made = made + 1
                    if slot then slots[slot] = true end
                    names[#names + 1] = ItemLink(entry.item)
                end
            end
        end
        if made > 0 then
            Say((L["Handwerksanfragen gestellt (%d): %s. Stand: /gp handwerksanfragen"]):format(made, table.concat(names, ", ")))
        elseif manual then
            Say(note == "noscales" and L["Handwerksanfragen: Der Item-Vergleich (Scales) ist noch nicht bereit."]
                or L["Handwerksanfragen: Gerade gibt es keinen herstellbaren Gegenstand, der dich verbessert und den ein Gildenmitglied herstellen kann."])
        end
        if R.onChange then ns.Try(R.onChange) end
    end)
    return true
end

-- Levelaufstieg: nur bei jeder n-ten Stufe, nie zweimal für dieselbe Stufe
function R.OnLevelUp(level)
    level = tonumber(level)
    if not level or level < R.MIN_LEVEL or not R.Wanted() or not IsInGuild() then return false end
    if level % R.Every() ~= 0 then return false end
    if type(GuildPrideDB) ~= "table" then return false end
    GuildPrideDB.craftReqDone = type(GuildPrideDB.craftReqDone) == "table" and GuildPrideDB.craftReqDone or {}
    if (GuildPrideDB.craftReqDone[Me()] or 0) >= level then return false end
    GuildPrideDB.craftReqDone[Me()] = level
    C_Timer.After(10, function() if R.Wanted() then ns.Try(R.Run, level, false) end end)
    return true
end

---------------------------------------------------------------------
-- Antworten des Besitzers
---------------------------------------------------------------------
local function TellOthers(rec, oid, except, reason)
    for main, s in pairs(rec.sent or {}) do
        if main ~= except and s == "open" then
            SendTo(main, L["Handwerksanfrage erledigt."], "C", oid, reason)
            rec.sent[main] = reason == "t" and "taken" or "closed"
        end
    end
end

local function AssignTo(rec, oid, char, main)
    rec.st, rec.by, rec.byMain, rec.byT = "accepted", char, main, Now()
    rec.sent = rec.sent or {}
    rec.sent[main] = "open"
    if ns.AH and ns.AH.SetOrderTaker then ns.AH.SetOrderTaker(oid, char) end
    TellOthers(rec, oid, main, "t")
end

local function OnAccept(oid, author, from)
    local rec = Own()[oid]
    if not rec then SendTo(from, L["Handwerksanfrage nicht gefunden."], "N", oid); return true end
    if rec.st == "done" or rec.st == "cancelled" then SendTo(from, L["Handwerksanfrage ist geschlossen."], "N", oid); return true end
    if rec.byMain and rec.byMain ~= from then SendTo(from, L["Schon vergeben."], "N", oid); return true end
    if not rec.byMain then
        AssignTo(rec, oid, author, from)
        Say((L["%s übernimmt deine Handwerksanfrage: %s."]):format(Short(author), ItemLink(rec.item)), true)
    end
    SendTo(from, L["Du stellst es her."], "Y", oid)
    R.Changed()
    return true
end

local function OnDecline(oid, author, from)
    local rec = Own()[oid]
    if not rec or rec.byMain == from then return true end
    if rec.sent and rec.sent[from] == "open" then rec.sent[from] = "declined" end
    if Opt("craftReqTellDecline") then
        Say((L["%s lehnt deine Handwerksanfrage ab: %s."]):format(Short(author), ItemName(rec.item)))
    end
    if rec.st == "open" then
        local anyOpen = false
        for _, s in pairs(rec.sent or {}) do if s == "open" then anyOpen = true end end
        if not anyOpen then
            rec.st = "declined"
            Say((L["Niemand hat deine Handwerksanfrage angenommen: %s. Der Gildenauftrag bleibt offen."]):format(ItemName(rec.item)))
        end
    end
    R.Changed()
    return true
end

local function OnState(oid, kind, author, from)
    local rec = Own()[oid]
    if not rec or rec.byMain ~= from then return true end
    if kind == "w" and rec.st == "accepted" then
        rec.st = "working"
        Say((L["%s arbeitet an deiner Handwerksanfrage: %s."]):format(Short(author), ItemName(rec.item)))
    elseif kind == "d" and (rec.st == "accepted" or rec.st == "working") then
        rec.st, rec.doneT = "done", Now()
        Say((L["%s hat fertig gestellt: %s. Schau in deine Post oder frag nach dem Handel."]):format(Short(author), ItemLink(rec.item)), true)
        if ns.AH and ns.AH.RemoveOrder then ns.AH.RemoveOrder(oid) end
    elseif kind == "g" and (rec.st == "accepted" or rec.st == "working") then
        -- Handwerker gibt ab: Auftrag wird wieder frei, die anderen Handwerker fragen wir erneut
        rec.st, rec.by, rec.byMain = "open", nil, nil
        rec.sent[from] = "declined"
        if ns.AH and ns.AH.SetOrderTaker then ns.AH.SetOrderTaker(oid, nil) end
        for main, s in pairs(rec.sent) do
            if s == "taken" then
                local c = rec.chars and rec.chars[main]
                local rid = c and R.RecipeOf and R.RecipeOf(c, rec.item)
                SendTo(main, L["Handwerksanfrage wieder offen."], "Q", oid, tostring(rec.item), tostring(rid or 0), tostring(rec.lvl or 1))
                rec.sent[main] = "open"
            end
        end
        Say((L["%s hat deine Handwerksanfrage abgegeben: %s. Sie ist wieder offen."]):format(Short(author), ItemName(rec.item)))
    end
    R.Changed()
    return true
end

-- Rezept eines Handwerkers (Name) für einen Gegenstand
function R.RecipeOf(name, item)
    local e = CraftsDB()[name]
    for _, ids in pairs(type(e) == "table" and type(e.rec) == "table" and e.rec or {}) do
        for _, x in ipairs(type(ids) == "table" and ids or {}) do
            if OutputOf(tonumber(x)) == item then return tonumber(x) end
        end
    end
    return nil
end

-- Ein anderer hat den Auftrag klassisch angenommen (Gildenaufträge › Annehmen) bzw. wieder abgegeben
function R.OrderTaken(oid, sender)
    local rec = Own()[oid]
    if not rec or not Live(rec.st) or rec.byMain then return end
    AssignTo(rec, oid, sender, MainOf(sender))
    R.Changed()
end
function R.OrderReleased(oid, sender)
    local rec = Own()[oid]
    if not rec or rec.byMain ~= MainOf(sender) or (rec.st ~= "accepted" and rec.st ~= "working") then return end
    rec.st, rec.by, rec.byMain = "open", nil, nil
    R.Changed()
end

-- Du löschst den Auftrag in den Gildenaufträgen: die Anfrage ist abgebrochen
function R.OrderRemoved(oid)
    local rec = Own()[oid]
    if not rec or rec.st == "done" or rec.st == "cancelled" then return end
    rec.st = "cancelled"
    TellOthers(rec, oid, nil, "x")
    if rec.byMain then SendTo(rec.byMain, L["Handwerksanfrage abgebrochen."], "C", oid, "x") end
    R.Changed()
end

-- Eigene Anfrage abbrechen (Fenster): löscht auch den Gildenauftrag
function R.Cancel(oid)
    local rec = Own()[oid]
    if not rec or not Live(rec.st) then return false end
    if ns.AH and ns.AH.RemoveOrder and ns.AH.RemoveOrder(oid) then return true end
    R.OrderRemoved(oid)
    return true
end

-- Nach der Frist (ab Werk 3 Tage) schließen sich offene Anfragen von selbst
-- Aufträge aus älteren Versionen (2.72 bis 2.76) waren für die Gilde sichtbar: jetzt privat machen
function R.HidePublic()
    if not (ns.AH and ns.AH.SetOrderPrivate) then return end
    for oid, rec in pairs(Own()) do
        if rec.st ~= "declined" then ns.AH.SetOrderPrivate(oid, true) end
    end
end

function R.Expire(now)
    now = now or Now()
    local days = R.Days()
    local own = Own()
    for oid, rec in pairs(own) do
        if days > 0 and (rec.st == "open" or rec.st == "declined") and now - (rec.t or 0) > days * 86400 then
            if ns.AH and ns.AH.RemoveOrder and ns.AH.RemoveOrder(oid) then
                -- RemoveOrder → OrderRemoved hat die Anfrage abgebrochen
            else
                R.OrderRemoved(oid)
            end
            if rec.st == "cancelled" then rec.expired = true end
        end
        if (rec.st == "done" or rec.st == "cancelled") and now - (rec.t or 0) > R.PRUNE then own[oid] = nil end
    end
    local jobs = Jobs()
    for key, job in pairs(jobs) do
        if days > 0 and (job.st == "new" or job.st == "asking") and now - (job.t or 0) > days * 86400 + 86400 then job.st = "closed" end
        if (job.st == "done" or job.st == "closed" or job.st == "taken" or job.st == "declined") and now - (job.t or 0) > R.PRUNE then jobs[key] = nil end
    end
end

---------------------------------------------------------------------
-- Der Handwerker (Empfänger)
---------------------------------------------------------------------
local function PendingJobs()
    local n = 0
    for _, j in pairs(Jobs()) do if j.st == "new" or j.st == "asking" then n = n + 1 end end
    return n
end

-- Anfrage an dich: Liste, neueste zuerst. { key, job }
function R.JobList()
    local out = {}
    for key, j in pairs(Jobs()) do out[#out + 1] = { key = key, job = j } end
    table.sort(out, function(a, b)
        if (a.job.t or 0) ~= (b.job.t or 0) then return (a.job.t or 0) > (b.job.t or 0) end
        return a.key < b.key
    end)
    return out
end
function R.OwnList()
    local out = {}
    for oid, r in pairs(Own()) do out[#out + 1] = { oid = oid, rec = r } end
    table.sort(out, function(a, b)
        if (a.rec.t or 0) ~= (b.rec.t or 0) then return (a.rec.t or 0) > (b.rec.t or 0) end
        return a.oid < b.oid
    end)
    return out
end

local function OnQuestion(f, author, from, t)
    local oid, item, rid, lvl = f[2], tonumber(f[3]), tonumber(f[4]), tonumber(f[5])
    if not (ValidOid(oid) and item and item >= 1 and item <= 9999999 and rid and rid >= 1 and rid <= 2000000) then return true end
    lvl = ns.Num and ns.Num(lvl, 1, 90) or lvl
    if not lvl then return true end
    if not Opt("craftReqReceive") or from == MainOf(Me()) or Blocked(author) then return true end
    -- nur wer das Rezept wirklich kann (laut eigenem Verzeichnis), und es muss zum Gegenstand passen
    local who, prof = MyRecipe(rid)
    if not who then return true end
    local out = OutputOf(rid)
    if out and out ~= item then return true end
    local jobs = Jobs()
    local key = JobKey(from, oid)
    local old = jobs[key]
    if old and old.st ~= "taken" and old.st ~= "closed" then return true end   -- keine Doppelten
    if not old and PendingJobs() >= R.MAX_JOBS then return true end
    local n = 0
    for _ in pairs(jobs) do n = n + 1 end
    if not old and n >= R.MAX_JOBS * 2 then
        -- ältesten erledigten Eintrag verwerfen
        local oldestKey, oldestT
        for k, j in pairs(jobs) do
            if j.st ~= "new" and j.st ~= "asking" and j.st ~= "accepted" and j.st ~= "working" and (not oldestT or (j.t or 0) < oldestT) then oldestKey, oldestT = k, j.t or 0 end
        end
        if oldestKey then jobs[oldestKey] = nil else return true end
    end
    local job = { owner = from, who = author, oid = oid, item = item, recipe = rid, lvl = lvl, prof = prof, char = who,
                  t = math.min(tonumber(t) or Now(), Now()), st = "new" }
    jobs[key] = job
    R.Changed()
    if R.onNew then ns.Try(R.onNew, key, job) end
    Say((L["Handwerksanfrage von %s: %s (Stufe %d). Du kannst es herstellen. /gp handwerksanfragen"]):format(Short(author), ItemLink(item), lvl), true)
    return true   -- die Chatzeile genügt; der Verlauf im Messenger bleibt frei vom Steuertext
end

local function FindJob(oid, from) return Jobs()[JobKey(from, oid)] end

-- Annehmen: der Besitzer entscheidet (Antwort Y oder N)
function R.Accept(key)
    local job = Jobs()[key]
    if not job or (job.st ~= "new") then return false end
    job.st = "asking"
    if not SendTo(job.owner, (L["Handwerksanfrage: %s übernimmt %s."]):format(Short(Me()), Cut(ItemName(job.item), 40)), "A", job.oid) then
        job.st = "new"
        return false, "send"
    end
    R.Changed()
    return true
end

function R.Decline(key)
    local job = Jobs()[key]
    if not job or (job.st ~= "new" and job.st ~= "asking") then return false end
    job.st = "declined"
    SendTo(job.owner, (L["Handwerksanfrage: %s lehnt ab."]):format(Short(Me())), "D", job.oid)
    R.Changed()
    return true
end

-- Status melden: "working", "done" oder "give" (Auftrag abgeben)
function R.Report(key, what)
    local job = Jobs()[key]
    if not job then return false end
    local code
    if what == "working" and job.st == "accepted" then job.st, code = "working", "w"
    elseif what == "done" and (job.st == "accepted" or job.st == "working") then job.st, code = "done", "d"
    elseif what == "give" and (job.st == "accepted" or job.st == "working") then job.st, code = "closed", "g"
    else return false end
    SendTo(job.owner, (L["Handwerksanfrage: %s meldet Stand zu %s."]):format(Short(Me()), Cut(ItemName(job.item), 40)), "S", job.oid, code)
    if code == "g" and ns.AH and ns.AH.TakeOrder then ns.AH.TakeOrder(job.who, job.oid, false) end
    R.Changed()
    return true
end

local function OnReply(kind, f, author, from)
    local oid = f[2]
    if not ValidOid(oid) then return true end
    local job = FindJob(oid, from)
    if not job then return true end
    if kind == "Y" and job.st == "asking" then
        job.st = "accepted"
        -- im Gildenauftrag eintragen (ORA, wie bei „Annehmen“ dort)
        if ns.AH and ns.AH.TakeOrder then ns.AH.TakeOrder(job.who, job.oid, true) end
        Say((L["Du stellst %s für %s her. Fertig melden: /gp handwerksanfragen"]):format(ItemLink(job.item), Short(job.who)))
    elseif kind == "N" and (job.st == "asking" or job.st == "new") then
        job.st = "taken"
        Say((L["Die Handwerksanfrage für %s ist schon vergeben oder geschlossen."]):format(ItemName(job.item)))
    elseif kind == "C" and (job.st == "new" or job.st == "asking") then
        job.st = (f[3] == "t") and "taken" or "closed"
    elseif kind == "C" and (job.st == "accepted" or job.st == "working") and f[3] == "x" then
        job.st = "closed"
        Say((L["%s hat die Handwerksanfrage zurückgezogen: %s."]):format(Short(job.who), ItemName(job.item)))
    end
    R.Changed()
    return true
end

---------------------------------------------------------------------
-- Messenger-Filter und Anzeige
---------------------------------------------------------------------
function R.OnMessage(text, author, from, t)
    local kind, f = Parse(text)
    if not kind then return false end
    if kind == "Q" then return OnQuestion(f, author, from, t) end
    local oid = f[2]
    if not ValidOid(oid) then return true end
    if kind == "A" then return OnAccept(oid, author, from) end
    if kind == "D" then return OnDecline(oid, author, from) end
    if kind == "S" and (f[3] == "w" or f[3] == "d" or f[3] == "g") then return OnState(oid, f[3], author, from) end
    if kind == "Y" or kind == "N" or kind == "C" then return OnReply(kind, f, author, from) end
    return true
end

-- Text für den Empfänger in seiner Sprache (Messenger-Verlauf, Benachrichtigung)
function R.Render(text, author)
    local kind, f = Parse(text)
    if not kind then return text end
    if kind == "Q" then
        local item, lvl = tonumber(f[3]), tonumber(f[5])
        if item and lvl then
            return (L["Handwerksanfrage von %s: %s (Stufe %d). /gp handwerksanfragen"]):format(Short(author or "?"), ItemName(item), lvl)
        end
    end
    return R.Strip(text)
end

local function Install()
    local M = ns.Messenger
    if not (M and M.AddFilter) then return end
    M.AddFilter(R.OnMessage)
    local prev = M.Display
    M.Display = function(text, author)
        if type(text) == "string" and text:find("{HW1:", 1, true) then return R.Render(text, author) end
        if prev then return prev(text, author) end
        return text
    end
end
Install()

---------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD")
local swept = false
ev:SetScript("OnEvent", function(_, event, level)
    if event == "PLAYER_LEVEL_UP" then
        ns.Try(R.OnLevelUp, level)
    elseif not swept then
        swept = true
        C_Timer.After(45, function() if IsInGuild() then ns.Try(R.HidePublic); ns.Try(R.Expire) end end)
    end
end)

-- /gp handwerksanfragen            Fenster
-- /gp handwerksanfragen suche      jetzt nach herstellbaren Verbesserungen suchen (ohne auf die Stufe zu warten)
-- /gp handwerksanfragen stufen N   bei jeder N-ten Stufe (1–20)
-- /gp handwerksanfragen tage N     nach N Tagen schließen (0 = nie)
ns.Command({ "handwerksanfragen", "handwerksanfrage", "craftreq" }, function(rest)
    local word, arg = strtrim(rest or ""):lower():match("^(%S*)%s*(%S*)")
    if word == "suche" or word == "search" or word == "jetzt" then
        if not R.Run(tonumber((UnitLevel("player"))) or 1, true) then ns.Print(L["Handwerksanfragen: Die Suche läuft schon oder du bist in keiner Gilde."]) end
    elseif word == "stufen" or word == "levels" then
        local n = tonumber(arg)
        if not n or n < 1 or n > 20 then ns.Print((L["Handwerksanfragen: aktuell bei jeder %d. Stufe. Ändern: /gp handwerksanfragen stufen 1–20"]):format(R.Every())); return end
        GuildPrideDB.craftReqEvery = math.floor(n)
        ns.Print((L["Handwerksanfragen: ab jetzt bei jeder %d. Stufe."]):format(math.floor(n)))
    elseif word == "tage" or word == "days" then
        local n = tonumber(arg)
        if not n or n < 0 or n > 30 then ns.Print((L["Handwerksanfragen: schließen nach %d Tagen (0 = nie). Ändern: /gp handwerksanfragen tage 0–30"]):format(R.Days())); return end
        GuildPrideDB.craftReqDays = math.floor(n)
        ns.Print((L["Handwerksanfragen: schließen ab jetzt nach %d Tagen (0 = nie)."]):format(math.floor(n)))
    else
        if R.Open then R.Open() end
    end
end)

-- Selbsttest: Voraussetzungen der Funktion
function R.SelfCheck()
    local ST = ns.SelfTest
    local U = ns.Upgrades
    if not (ns.Messenger and ns.Messenger.AddFilter) then return ST.MISSING, (L["fehlt: %s"]):format("Messenger") end
    if not (ns.AH and ns.AH.AddOrder) then return ST.MISSING, (L["fehlt: %s"]):format("Gildenaufträge") end
    if not (U and U.Check) then return ST.MISSING, (L["fehlt: %s"]):format("Upgrade-Vergleich") end
    local T = C_TradeSkillUI
    if not (T and T.GetRecipeSchematic) then
        return ST.UNSURE, L["Das Spiel verrät nicht, was ein Rezept herstellt – nur bekannte Rezepte (Zutaten-Cache) zählen"]
    end
    return ST.OK, (L["Schalter: %s"]):format(R.Wanted() and L["an"] or L["aus"])
end
if ns.SelfTest and ns.SelfTest.Add then
    ns.SelfTest.Add("craftreq", L["Handwerksanfragen beim Levelaufstieg: Messenger, Gildenaufträge, Item-Vergleich"], R.SelfCheck)
end
