-- GuildPride Intelligence: weitere Regeln (2.65) – Quests über Twinks, Herstellen statt Kaufen, Handelsbuch
-- Wie Core/GuildPrideIntelRules.lua: hier wird nur gelesen, was die Fachmodule schon führen.
--   Questbuch:   GuildPrideDB.questBookSum (je Charakter: Gebiete erledigt/gesamt, angefangene Ketten),
--                für den eingeloggten Charakter live aus ns.QuestBook
--   Handwerk:    Craft.CheapestPrice (Händler, Auktion oder selbst herstellen), Bedarf aus der Twink-Logistik
--   Handelsbuch: ns.TradeBook (nur Anzeige und Adapter, keine Regel, die etwas verkauft)
-- Lädt nach GuildPrideIntelRules.lua.
local ADDON, ns = ...
local L = ns.L
local I = ns.Intel
if not I then return end

local DAY = 86400
local function Tbl(v) return type(v) == "table" and v or {} end
local function Short(name) return Ambiguate and Ambiguate(tostring(name), "none") or tostring(name) end
local function W(name) return function() local m = ns[name]; return m ~= nil and (not m.Wanted or m.Wanted()) end end

I.RegisterModule({ key = "quests", label = L["Questbuch"], area = "personal", present = function() return ns.QuestBook ~= nil and ns.QuestData ~= nil end })
I.RegisterModule({ key = "tradebook", label = L["Handelsbuch"], area = "economy", present = function() return ns.TradeBook ~= nil end, wanted = W("TradeBook") })

I.RegisterAdapter({ key = "questbook", module = "quests", label = L["Questbuch"], get = function() return ns.QuestBook end })
I.RegisterAdapter({ key = "questsums", module = "quests", label = L["Questbuch (alle Charaktere)"],
    get = function() return Tbl(type(GuildPrideDB) == "table" and GuildPrideDB.questBookSum) end })
I.RegisterAdapter({ key = "tradebook", module = "tradebook", label = L["Handelsbuch"], get = function() return ns.TradeBook end })

---------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------
I.QUEST_MAX_LEVEL = 60

-- Eingeloggter Charakter: Kette angefangen, höchstens zwei Quests offen, Stufe passt, keine Dungeonquest
I.RegisterRule({ id = "quest.almost", module = "quests", area = "personal", base = 15, heavy = true, sources = { "questbook" },
    name = L["Questkette fast fertig"], desc = L["Eine angefangene Questkette des eingeloggten Charakters braucht nur noch eine oder zwei Quests."],
    eval = function(ctx, emit)
        local B = ctx.get("questbook")
        local me = B.Me()
        local found = {}
        for _, z in ipairs(B.Zones(me)) do
            for _, c in ipairs(z.chains) do
                local total = #c.ids
                if total >= 3 then
                    local d = 0
                    for _, id in ipairs(c.ids) do if B.Done(id) then d = d + 1 end end
                    local left = total - d
                    if d > 0 and left >= 1 and left <= 2 and B.LevelFits(c, me) and not B.ChainDungeon(c) then
                        found[#found + 1] = { c = c, zone = z.name, d = d, total = total, left = left }
                    end
                end
            end
        end
        table.sort(found, function(a, b)
            if a.left ~= b.left then return a.left < b.left end
            if a.c.lvl ~= b.c.lvl then return a.c.lvl < b.c.lvl end
            return a.c.key < b.c.key
        end)
        for i = 1, math.min(5, #found) do
            local f = found[i]
            emit({ key = f.c.key, char = ctx.me, effort = 10 * f.left, benefit = 1, fp = tostring(f.d),
                   title = (L["Questkette fast fertig: %s"]):format(tostring(B.Name(f.c.name))),
                   desc = (L["%s · noch %d von %d Quests"]):format(tostring(f.zone), f.left, f.total),
                   open = function() if B.ShowView then B.ShowView(f.c.file) end end })
        end
    end })

-- Zonenstufen aus den Questdaten: Gebietsdatei → { Kettenstufen }
local zoneLevels
function I.QuestZoneLevels()
    if zoneLevels then return zoneLevels end
    zoneLevels = {}
    local D = ns.QuestData
    for _, z in ipairs(type(D) == "table" and Tbl(D.zones) or {}) do
        local list = {}
        for _, c in ipairs(Tbl(z[3])) do if tonumber(c[2]) then list[#list + 1] = c[2] end end
        zoneLevels[z[1]] = list
    end
    return zoneLevels
end
function I.ResetQuestZones() zoneLevels = nil end

-- Andere Charaktere unter der Höchststufe: Gebiet mit den meisten offenen Quests, deren Ketten zur Stufe passen
-- (Stand vom letzten Einloggen des Twinks; „passt“ = Kette beginnt höchstens 3 Stufen darunter bis 2 darüber)
I.RegisterRule({ id = "quest.twinks", module = "quests", area = "personal", base = 10, sources = { "questsums" },
    name = L["Questgebiete für Twinks"], desc = L["Für einen anderen Charakter: ein Gebiet mit vielen offenen Quests in passender Stufe."],
    eval = function(ctx, emit)
        local sums = ctx.get("questsums")
        local levels = I.QuestZoneLevels()
        local names = {}
        for name in pairs(sums) do if name ~= ctx.me then names[#names + 1] = name end end
        table.sort(names)
        local n = 0
        for _, name in ipairs(names) do
            local sum = sums[name]
            local lvl = type(sum) == "table" and ns.Bounded(sum.level, 1, 100)
            if lvl and lvl < I.QUEST_MAX_LEVEL and type(sum.zones) == "table" and n < 20 then
                n = n + 1
                local best
                for file, e in pairs(sum.zones) do
                    local open = type(e) == "table" and (tonumber(e[2]) or 0) - (tonumber(e[1]) or 0) or 0
                    local fit = 0
                    for _, cl in ipairs(levels[file] or {}) do if cl >= lvl - 3 and cl <= lvl + 2 then fit = fit + 1 end end
                    if fit >= 2 and open >= 5 and (not best or fit > best.fit or (fit == best.fit and (open > best.open
                        or (open == best.open and file < best.file)))) then
                        best = { file = file, fit = fit, open = open }
                    end
                end
                if best then
                    local B = ns.QuestBook
                    local zname = best.file
                    for _, z in ipairs(Tbl(ns.QuestData and ns.QuestData.zones)) do
                        if z[1] == best.file then zname = B and B.ZoneName and B.ZoneName(z) or best.file; break end
                    end
                    local q = I.AgeQuality(ns.Bounded(sum.t, 1), ctx.now)
                    emit({ key = name, char = name, benefit = 1, fp = best.file .. ":" .. lvl,
                           quality = q == I.Q.fact and I.Q.estimate or q,
                           title = (L["%s (Stufe %d): Quests in %s"]):format(Short(name), lvl, tostring(zname)),
                           desc = (L["%d offene Quests, %d Ketten passen zur Stufe. Stand vom %s."]):format(best.open, best.fit,
                               ns.FormatDate(ns.Bounded(sum.t, 1) or 0, "short")),
                           open = function() if B and B.ShowView then B.ShowView(best.file) end end })
                end
            end
        end
    end })

---------------------------------------------------------------------
-- Wirtschaft: Herstellen statt Kaufen
---------------------------------------------------------------------
-- Gebrauchtes Material (Twink-Logistik), das einer deiner Charaktere deutlich günstiger herstellt, als es im
-- Auktionshaus kostet (Craft.CheapestPrice; Preise sind Momentaufnahmen)
I.RegisterRule({ id = "economy.craft", module = "logistics", area = "economy", base = 10, heavy = true, sources = { "logistics", "craft", "prices" },
    name = L["Selbst herstellen statt kaufen"], desc = L["Gebrauchtes Material ist selbst hergestellt mindestens ein Viertel günstiger als im Auktionshaus."],
    eval = function(ctx, emit)
        local Lg, Craft, AH = ctx.get("logistics"), ctx.get("craft"), ctx.get("prices")
        if not (Craft.CheapestPrice and AH.PriceFor and AH.Key) then return end
        local need = {}
        for _, c in ipairs(Lg.Chars()) do
            for id, x in pairs(Lg.Needs(c)) do
                local miss = math.max(0, (tonumber(x.n) or 0) - Lg.Have(c, id))
                if miss > 0 then need[id] = (need[id] or 0) + miss end
            end
        end
        local ids = {}
        for id in pairs(need) do ids[#ids + 1] = id end
        table.sort(ids)
        for i = 1, math.min(#ids, 100) do
            local id, n = ids[i], need[ids[i]]
            local p, how, via = Craft.CheapestPrice(id)
            local ah = ns.Bounded((AH.PriceFor(AH.Key(id))), 1)
            p = ns.Bounded(p, 1)
            if how == "craft" and p and ah and ah >= p * 1.25 and (ah - p) * n >= 10000 then
                local item = Craft.ItemName and Craft.ItemName(id) or ("#" .. id)
                emit({ key = tostring(id), benefit = 1, effort = 15, quality = I.Q.estimate, fp = tostring(n) .. ":" .. math.floor(ah / 100),
                       title = (L["%d× %s selbst herstellen"]):format(n, tostring(item)),
                       desc = (L["spart etwa %s (Auktion %s, Herstellen %s je Stück; %s). Preise ohne Gewähr."]):format(
                           AH.Money((ah - p) * n), AH.Money(ah), AH.Money(p),
                           via and Craft.RecipeName and tostring(Craft.RecipeName(via)) or L["Rezept bekannt"]),
                       open = function() if SlashCmdList and SlashCmdList.GUILDPRIDE then SlashCmdList.GUILDPRIDE("logistik") end end })
            end
        end
    end })

---------------------------------------------------------------------
-- Gilde: Aufgabenbrett (2.66)
---------------------------------------------------------------------
I.RegisterModule({ key = "tasks", label = L["Aufgabenbrett"], area = "guild", present = function() return ns.Tasks ~= nil end, wanted = W("Tasks") })
I.RegisterAdapter({ key = "tasks", module = "tasks", label = L["Aufgabenbrett"], get = function(ctx) return ns.Tasks.List(ctx.now) end })

I.RegisterRule({ id = "guild.task.mine", module = "tasks", area = "guild", base = 25, sources = { "tasks" },
    name = L["Übernommene Aufgaben"], desc = L["Eine Aufgabe vom Aufgabenbrett, die du übernommen und noch nicht fertig gemeldet hast."],
    eval = function(ctx, emit)
        for _, x in ipairs(ctx.get("tasks")) do
            if x.t.state == "open" and x.mine == "take" then
                emit({ key = x.id, char = ctx.me, due = x.t.due, benefit = 2, fp = tostring(x.t.ver),
                       title = (L["Aufgabe: %s"]):format(x.t.title),
                       desc = x.t.due and (L["übernommen · bis %s"]):format(ns.FormatDate(x.t.due, "short")) or L["übernommen · ohne Frist"],
                       open = function() ns.Tasks.Open(true, x.id) end })
            end
        end
    end })

I.RegisterRule({ id = "guild.task.help", module = "tasks", area = "guild", base = 10, sources = { "tasks" },
    name = L["Aufgabe sucht Helfer"], desc = L["Eine offene Aufgabe auf dem Aufgabenbrett, die noch niemand übernommen hat."],
    eval = function(ctx, emit)
        for _, x in ipairs(ctx.get("tasks")) do
            if x.t.state == "open" and not x.mine and #x.helpers == 0 and not x.overdue then
                emit({ key = x.id, due = x.t.due, benefit = 1, fp = tostring(x.t.ver),
                       title = (L["Aufgabe sucht Helfer: %s"]):format(x.t.title), desc = x.t.text,
                       open = function() ns.Tasks.Open(true, x.id) end })
            end
        end
    end })

I.RegisterRule({ id = "guild.task.review", module = "tasks", area = "guild", base = 20, officer = true, sources = { "tasks" },
    name = L["Fertig gemeldete Aufgaben"], desc = L["Mitglieder haben eine Aufgabe fertig gemeldet; ein Offizier hakt sie ab (nur Offiziere)."],
    eval = function(ctx, emit)
        for _, x in ipairs(ctx.get("tasks")) do
            if x.t.state == "open" and x.reported > 0 then
                emit({ key = x.id, benefit = 1, effort = 5, ready = true, fp = tostring(x.reported),
                       title = (L["%s: fertig gemeldet – abhaken?"]):format(x.t.title),
                       desc = (L["%d von %d Helfern melden fertig"]):format(x.reported, #x.helpers),
                       open = function() ns.Tasks.Open(true, x.id) end })
            end
        end
    end })

---------------------------------------------------------------------
-- Raid: Checkliste der Boss-Strategien vor einem Event mit Zusage
---------------------------------------------------------------------
I.RegisterRule({ id = "raid.checklist", module = "bossnotes", area = "raid", base = 20, sources = { "events", "bossnotes" },
    name = L["Checkliste vor dem Raid"], desc = L["Die Boss-Strategien der Instanz deines nächsten Events haben noch offene Punkte auf der Checkliste."],
    eval = function(ctx, emit)
        local B = ctx.get("bossnotes")
        if not (B.ChecklistOpen and B.OpenChecklist) then return end
        for _, e in ipairs(ctx.get("events")) do
            local s = type(e.signups) == "table" and e.signups[ctx.me]
            if (e.kind == "raid" or e.kind == "dungeon") and e.inst and s and s.s == "yes" and e.t - ctx.now <= 2 * DAY then
                local key = (e.kind == "raid" and "r:" or "") .. e.inst
                local n = B.ChecklistOpen(key)
                if n > 0 then
                    emit({ key = (e.id or e.title) .. ":" .. key, char = ctx.me, due = e.t, eventNear = true, effort = 5 * n, benefit = 2,
                           fp = tostring(n),
                           title = (L["Checkliste für %s: %d Punkte offen"]):format(ns.Clean(e.title, 40), n),
                           desc = (L["Event am %s"]):format(ns.FormatDate(e.t, "short")),
                           open = function() B.OpenChecklist(key) end })
                end
                break   -- nur das nächste Event
            end
        end
    end })

---------------------------------------------------------------------
-- Events: Terminkonflikte (2.67)
---------------------------------------------------------------------
I.CONFLICT_GAP = 3 * 3600   -- Zusagen, die weniger als 3 Stunden auseinander beginnen
I.RegisterRule({ id = "events.conflict", module = "events", area = "raid", base = 25, sources = { "events" },
    name = L["Terminkonflikt"], desc = L["Du hast für zwei Events zugesagt, die weniger als drei Stunden auseinander beginnen."],
    eval = function(ctx, emit)
        local mine = {}
        for _, e in ipairs(ctx.get("events")) do
            local s = type(e.signups) == "table" and e.signups[ctx.me]
            if type(s) == "table" and s.s == "yes" and tonumber(e.t) and e.t > ctx.now then mine[#mine + 1] = e end
        end
        table.sort(mine, function(a, b) if a.t ~= b.t then return a.t < b.t end return tostring(a.id) < tostring(b.id) end)
        for i = 1, #mine - 1 do
            local a, b = mine[i], mine[i + 1]
            if b.t - a.t < I.CONFLICT_GAP then
                emit({ key = tostring(a.id or a.title) .. "|" .. tostring(b.id or b.title), char = ctx.me, due = a.t, benefit = 2, effort = 2,
                       must = a.t - ctx.now <= DAY, fp = a.t .. ":" .. b.t,
                       title = (L["Zwei Zusagen kurz hintereinander: %s und %s"]):format(ns.Clean(a.title, 30), ns.Clean(b.title, 30)),
                       desc = (L["%s und %s – bei einem absagen oder mit den Erstellern sprechen."]):format(
                           ns.FormatDate(a.t, "short"), ns.FormatDate(b.t, "short")),
                       open = function() if ns.Planner and ns.Planner.OpenTabKey then ns.Planner.OpenTabKey("30") end end })
            end
        end
    end })

---------------------------------------------------------------------
-- Raid: Hinweise der Loot-Analyse für Offiziere (2.67)
---------------------------------------------------------------------
I.RegisterModule({ key = "lootstats", label = L["Loot-Analyse"], area = "raid", present = function() return ns.LootStats ~= nil end, wanted = W("LootStats") })
I.RegisterAdapter({ key = "lootstats", module = "lootstats", label = L["Loot-Analyse"], get = function() return ns.LootStats end })
I.RegisterRule({ id = "raid.lootflags", module = "lootstats", area = "raid", base = 5, officer = true, heavy = true, sources = { "lootstats" },
    name = L["Loot: regelmäßig da, nichts bekommen"], desc = L["Die Loot-Analyse der letzten 90 Tage nennt Mitglieder, die oft da waren und noch nichts bekommen haben (nur Offiziere, nur ein Hinweis)."],
    eval = function(ctx, emit)
        local LS = ctx.get("lootstats")
        if LS.CanSee and not LS.CanSee() then return end
        local r = LS.Analyze({ days = 90, now = ctx.now })
        local names = {}
        for _, f in ipairs(r.flags or {}) do if f.kind == "none" then names[#names + 1] = f end end
        if #names == 0 then return end
        local parts = {}
        for i, f in ipairs(names) do
            if i > 4 then parts[#parts + 1] = "…"; break end
            parts[#parts + 1] = ("%s (%d)"):format(Short(f.name), f.raids)
        end
        emit({ key = "none", benefit = 1, fp = tostring(#names), quality = I.Q.computed,
               title = (L["Loot-Analyse: %d Mitglieder oft da, noch nichts bekommen"]):format(#names),
               desc = table.concat(parts, ", ") .. " – " .. L["Anlass zum Nachsehen, kein Urteil."],
               open = function() LS.Open(true) end })
    end })
