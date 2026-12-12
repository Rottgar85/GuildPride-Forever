-- GuildPride Talentplaner: Hinweise für GuildPride Intelligence (nur Hinweise, nie Änderungen)
-- Muss nach Core/GuildPrideIntelMore.lua geladen sein. Quelle ist der Talentplaner selbst:
-- der eingeloggte Charakter wird frisch gelesen, andere Charaktere über ihren letzten Stand (snap).
local ADDON, ns = ...
local L = ns.L
local I, TP = ns.Intel, ns.TalentPlan
if not (I and TP and TP.Builds) then return end
local D, B = TP.Data, TP.Builds
local function Short(name) return Ambiguate and Ambiguate(tostring(name), "none") or tostring(name) end
local function Open() TP.OpenPlanner(true) end

I.RegisterModule({ key = "talents", label = L["Talentplaner"], area = "personal", present = function() return TP.OpenPlanner ~= nil end })
-- Stand des eingeloggten Charakters: { build, cmp, next, free } oder nil
I.RegisterAdapter({ key = "talentplan", module = "talents", label = L["Talentplaner"], get = function()
    local ch = B.Mine()
    local build = ch and B.Active(ch)
    local c = ch and D.For(ch.class)
    local cur = c and D.Current(c)
    if not (build and cur) then return { build = build, c = c } end
    return { build = build, c = c, cmp = B.Compare(c, build, cur), next = (B.Next(c, build, cur)), free = cur.free }
end })
I.RegisterAdapter({ key = "talentchars", module = "talents", label = L["Talentplaner (alle Charaktere)"], get = function() return B.Chars() end })

I.RegisterRule({ id = "talent.open", module = "talents", area = "personal", base = 15, sources = { "talentplan" },
    name = L["Talentpunkte für den Zielbuild"], desc = L["Du hast freie Talentpunkte und dein Zielbuild ist noch nicht vollständig verteilt."],
    eval = function(ctx, emit)
        local s = ctx.get("talentplan")
        if not (s and s.cmp and s.cmp.missing > 0 and (s.free or 0) > 0) then return end
        emit({ key = ctx.me, char = ctx.me, effort = 2, benefit = 2, fp = tostring(s.cmp.missing),
               title = (L["Zielbuild „%s“: noch %d Talentpunkte offen"]):format(s.build.name, s.cmp.missing),
               desc = s.next and (L["Nächster Punkt: %s"]):format(D.Name(s.c, s.next)) or nil,
               reasons = { (L["%d freie Talentpunkte"]):format(s.free) }, open = Open })
    end })

I.RegisterRule({ id = "talent.deviation", module = "talents", area = "personal", base = 10, sources = { "talentplan" },
    name = L["Talente weichen vom Zielbuild ab"], desc = L["Talente sind anders verteilt als im gespeicherten Zielbuild."],
    eval = function(ctx, emit)
        local s = ctx.get("talentplan")
        if not (s and s.cmp and s.cmp.wrong > 0) then return end
        emit({ key = ctx.me, char = ctx.me, effort = 5, benefit = 1, fp = tostring(s.cmp.wrong) .. ":" .. s.build.name,
               title = (L["Dein Build weicht von „%s“ ab"]):format(s.build.name),
               desc = (L["%d Talente anders verteilt – im Talentfenster rot markiert"]):format(s.cmp.wrong), open = Open })
    end })

-- Charaktere ab Stufe 10 ohne gespeicherten Zielbuild (Stand vom letzten Einloggen)
I.RegisterRule({ id = "talent.nobuild", module = "talents", area = "personal", base = 3, sources = { "chars", "talentchars" },
    name = L["Charakter ohne Zielbuild"], desc = L["Ein Charakter ab Stufe 10 hat noch keinen Zielbuild im Talentplaner."],
    eval = function(ctx, emit)
        local plans = ctx.get("talentchars")
        for _, c in ipairs(ctx.get("chars")) do
            local p = plans[c.name]
            local has = type(p) == "table" and p.active ~= nil
            if (c.level or 0) >= 10 and not has then
                emit({ key = c.name, char = c.name, effort = 10, quality = c.quality,
                       title = c.me and L["Du hast noch keinen Zielbuild"] or (L["%s hat noch keinen Zielbuild"]):format(Short(c.name)),
                       desc = L["Im Talentplaner einen Build anlegen und als Ziel festlegen."],
                       open = c.me and Open or nil })
            end
        end
    end })

-- Andere Charaktere: Zielbuild laut letztem Stand unvollständig (z. B. Tank-Build eines Twinks)
I.RegisterRule({ id = "talent.twinks", module = "talents", area = "personal", base = 5, sources = { "chars", "talentchars" },
    name = L["Zielbuild anderer Charaktere"], desc = L["Ein anderer Charakter hat seinen Zielbuild laut letztem Stand noch nicht vollständig verteilt."],
    eval = function(ctx, emit)
        local plans = ctx.get("talentchars")
        for _, c in ipairs(ctx.get("chars")) do
            local snap = not c.me and type(plans[c.name]) == "table" and plans[c.name].snap
            if type(snap) == "table" and snap.build and (ns.Bounded(snap.todo, 1) or ns.Bounded(snap.wrong, 1)) then
                emit({ key = c.name, char = c.name, effort = 5, quality = I.AgeQuality(snap.t, ctx.now), fp = tostring(snap.todo) .. ":" .. tostring(snap.wrong),
                       title = (L["%s: Zielbuild „%s“ unvollständig"]):format(Short(c.name), tostring(snap.build)),
                       desc = (L["%d Punkte offen, %d Talente abweichend (Stand %s)"]):format(snap.todo or 0, snap.wrong or 0, ns.FormatDate(snap.t or 0, "short")) })
            end
        end
    end })
