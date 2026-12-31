local ADDON, GP = ...
-- Scales läuft in GuildPride in einem eigenen Unter-Namensraum (GP.Scales)
GP.Scales = GP.Scales or {}
local ns = GP.Scales
local L = ns.L

local defaults = { tooltip = true, bagArrows = true, bagDown = true, bagOther = true, minUpgradePct = 0.5,
  customWeights = {}, minimap = { hide = false, angle = 225 } }

-- Sprache folgt dem Spiel wie in ganz GuildPride (früher eigene Wahl, ScalesDB.language bleibt unbeachtet)
local function ApplyLanguage()
  if GetLocale() == "deDE" then
    for k, v in pairs(ns.LocaleDE) do L[k] = v end
  end
end

function ns.UpdateWeights()
  local _, class = UnitClass("player")
  ns.Specs.Invalidate()
  ns.weights, ns.archetype = ns.Weights.Get(class, ns.Specs.ActiveIndex())
  -- gesetzte Talentpunkte über mehrere Bäume: gemischte Wertung (Scales/GuildPrideScalesSpecs.lua)
  local blended = ns.Specs.Blend and ns.Specs.Blend(class)
  ns.blended = blended ~= nil
  if blended then ns.weights = blended end
end

-- Re-simulates automatically whenever gear, stats, spec or level change (throttled).
-- In combat, buffs distort the stats and Midnight/Forever hide some of them, so it waits until combat ends.
local queued, deferred = false, false
local function Resim()
  if InCombatLockdown() then deferred = true; return end
  deferred = false
  ns.UpdateWeights()
  ns.Compare.InvalidateBudget()
  ns.Sim.Run(ns.weights)
  ns.Bags.QueueFullRefresh()
  if ns.UI.frame and ns.UI.frame:IsShown() then ns.UI.Refresh() end
end

local function QueueResim()
  if queued then return end
  queued = true
  C_Timer.After(0.2, function() queued = false; Resim() end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterUnitEvent("UNIT_STATS", "player")
if C_EventUtils == nil or C_EventUtils.IsEventValid("PLAYER_SPECIALIZATION_CHANGED") then
  pcall(ev.RegisterEvent, ev, "PLAYER_SPECIALIZATION_CHANGED")
end
pcall(ev.RegisterEvent, ev, "CHARACTER_POINTS_CHANGED")
pcall(ev.RegisterEvent, ev, "TRAIT_CONFIG_UPDATED")
pcall(ev.RegisterEvent, ev, "PLAYER_TALENT_UPDATE")

ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    ScalesDB = ScalesDB or {}
    for k, v in pairs(defaults) do if ScalesDB[k] == nil then ScalesDB[k] = v end end
    ScalesCharDB = ScalesCharDB or {}
    ApplyLanguage()
  elseif event == "PLAYER_LOGIN" then
    if type(ScalesDB.minimap) ~= "table" then ScalesDB.minimap = { hide = false, angle = 225 } end
    ns.Bags.Init()
    ns.Minimap.Init()
    Resim()
    -- Die Talente stehen beim Einloggen nicht immer sofort bereit
    C_Timer.After(5, QueueResim)
  elseif event == "BAG_UPDATE_DELAYED" then
    ns.Bags.QueueRefresh()
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    -- Item stats that were missing before may change a cached arrow.
    ns.Bags.QueueItemInfoRefresh()
  elseif event == "PLAYER_REGEN_ENABLED" then
    if deferred then QueueResim() end
  elseif event ~= "ADDON_LOADED" then
    QueueResim()
  end
end)

SLASH_SCALES1 = "/scales"
SlashCmdList.SCALES = function(msg)
  local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  if cmd == "" then ns.UI.Toggle()
  elseif cmd == "spec" then
    local n = tonumber(arg)
    if not n or n < 1 or n > ns.Specs.Count() then
      print("|cff33ccffScales|r: " .. L.SPEC .. " 1-" .. ns.Specs.Count())
      return
    end
    ScalesCharDB.specOverride = n
    Resim()
    print("|cff33ccffScales|r: " .. L.SPEC .. " = " .. tostring(L["ARCH_" .. tostring(ns.archetype)]))
  elseif cmd == "blend" or cmd == "mix" then
    ScalesDB.talentBlend = ScalesDB.talentBlend == false
    Resim()
    print("|cff33ccffScales|r: " .. (ScalesDB.talentBlend == false and L.BLEND_OFF or L.BLEND_ON))
  elseif cmd == "arrows" then
    ScalesDB.bagArrows = not ScalesDB.bagArrows
    ScalesDB.bagDown = ScalesDB.bagArrows
    ns.Bags.QueueFullRefresh()
  elseif cmd == "options" or cmd == "config" then
    ns.Options.Toggle()
  elseif cmd == "minimap" or cmd == "knopf" or cmd == "button" then
    ScalesDB.charButtonHide = not ScalesDB.charButtonHide
    ns.Minimap.Apply()
  elseif cmd == "item" then
    -- Prüfen im Spiel: was GetItemStats für das zuletzt gezeigte Item liefert und was Scales daraus macht
    local link = ns.lastLink
    if not link then print("|cff33ccffScales|r: " .. L.ITEM_NONE); return end
    local say = function(s) print("|cff33ccffScales|r " .. s) end
    say(link)
    local raw = ns.C.GetItemStats(link) or {}
    local keys = {}
    for k in pairs(raw) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local short = ns.Stats.keyMap[k]
      say(string.format("  %s = %s  -> %s (%s)", k, tostring(raw[k]), short or "-",
        short and tostring(ns.weights and ns.weights[short] or 0) or "nicht bewertet"))
    end
    local r = ns.Compare.Evaluate(link)
    say(string.format("  Punkte %.1f  |  angelegt %.1f  |  %+.1f%%", ns.Compare.ItemScore(link, ns.weights),
      r and r.old or 0, r and r.pct or 0))
  elseif cmd == "debug" then
    local say = function(s) print("|cff33ccffScales|r " .. s) end
    ns.Bags.Debug(say)
    local t = ns.Stats.CapTotals()
    say("Deckel (Expertise / Treffer / Zauber-Treffer): " .. tostring(t.EXP) .. " / " .. tostring(t.HIT) .. " / " .. tostring(t.SHIT))
    if ns.lastTooltipError then say("Last tooltip error: " .. ns.lastTooltipError) end
  elseif cmd == "reset" then
    ScalesCharDB.specOverride = nil
    ScalesDB.customWeights = {}
    Resim()
  else
    print("|cff33ccffScales|r " .. L.HELP)
  end
end

-- Auch über /gp scales erreichbar
local gpSlash = SlashCmdList.GUILDPRIDE
if gpSlash then
  SlashCmdList.GUILDPRIDE = function(arg)
    local cmd, rest = strtrim(arg or ""):match("^(%S*)%s*(.-)$")
    if cmd and cmd:lower() == "scales" then SlashCmdList.SCALES(rest) else gpSlash(arg) end
  end
end
