local ADDON, GP = ...
-- Scales läuft in GuildPride in einem eigenen Unter-Namensraum (GP.Scales)
GP.Scales = GP.Scales or {}
local ns = GP.Scales
local C, S = ns.C, ns.Stats
local Cmp = {}
ns.Compare = Cmp

-- Früher: Schmuck-Effekte über ein Punktbudget je Itemstufe geschätzt (entfernt, siehe ItemScore).
-- Bleibt als Aufruf für GuildPrideScalesInit.lua bestehen.
function Cmp.InvalidateBudget() end

local RANGED = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
local OFFHAND_DPS = 0.5 -- Nebenhand-Waffen treffen nur mit halbem Schaden
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Deckel (Forever, Icy Veins): Expertise bis 6,5 % (Ausweichen), Nahkampf-Treffer bis 8 %, Zauber-Treffer bis 17 %.
-- Darüber bringt ein weiterer Punkt nichts mehr. Kennt der Client den Gesamtwert nicht, gilt kein Deckel.
local CAPS = { EXP = 6.5, HIT = 8, SHIT = 17 }

-- Gewicht der Waffen-DPS: Nahkampf und Fernkampf getrennt (ein Jäger kämpft mit dem Bogen,
-- ein Krieger mit der Nahkampfwaffe, Zauberer höchstens mit dem Zauberstab).
local function DpsWeight(weights, equipLoc, subID)
  -- Classic-Werte je Talentbaum nennen Nah- und Fernkampf ausdrücklich
  if weights.MDPS or weights.RDPS then
    if RANGED[equipLoc] then return weights.RDPS or 0 end
    return weights.MDPS or 0
  end
  local _, class = UnitClass("player")
  if RANGED[equipLoc] then
    if weights.RDPS then return weights.RDPS end
    if class == "HUNTER" then return 6.5 end
    if subID == 19 then return weights.primary == "INT" and 2 or 0 end
    return 0.4
  end
  local w = weights.WDPS or 0
  if class == "HUNTER" and not weights.RDPS then w = w * 0.25 end
  return w
end

-- Wert einer Liste von Teilen { link = ..., off = ... }. base: Gesamtwerte der Deckel ohne diese Teile
-- (nil = ohne Deckel). Mit Deckel zählt nur der Teil, der unter dem Deckel landet.
local function Contribution(list, weights, base)
  local score, sums = 0, {}
  for _, e in ipairs(list) do
    local stats = e.link and S.GetItemStats(e.link)
    if stats then
      local _, _, _, equipLoc, _, _, subID = C.GetItemInfoInstant(e.link)
      for k, v in pairs(stats) do
        if k == "WDPS" then
          score = score + v * DpsWeight(weights, equipLoc, subID) * (e.off and OFFHAND_DPS or 1)
        else
          sums[k] = (sums[k] or 0) + v
        end
      end
    end
  end
  for k, sum in pairs(sums) do
    local w = weights[k]
    if type(w) == "number" then
      local cap, b = CAPS[k], base and base[k]
      if cap and b then
        score = score + w * (math.min(b + sum, cap) - math.min(b, cap))
      else
        score = score + w * sum
      end
    end
  end
  return score
end

-- asOffhand: das Teil steckt (oder käme) in die Nebenhand.
function Cmp.ItemScore(link, weights, asOffhand)
  if not S.GetItemStats(link) then return 0 end
  -- Schmuck-Effekte (Benutzen/Anlegen-Procs) schätzt Scales nicht mehr aus der Itemstufe: das ließ
  -- schwache Schmuckstücke stark aussehen. Wie bei Pawn zählen nur die Werte, ein Urteil gibt es nicht.
  return Contribution({ { link = link, off = asOffhand } }, weights, nil)
end

function Cmp.EquippedScore(weights)
  local total = 0
  for slot = 1, 19 do
    local link = GetInventoryItemLink("player", slot)
    if link then total = total + Cmp.ItemScore(link, weights, slot == 17) end
  end
  return total
end

local function equippedInfo(slot, weights)
  local link = GetInventoryItemLink("player", slot)
  return link, link and Cmp.ItemScore(link, weights, slot == 17) or 0
end

local function itemID(link) return link and tonumber(link:match("item:(%d+)")) end

-- Summen der Deckel-Werte (Expertise, Treffer) über eine Liste von Teilen
local function CapSums(list)
  local out = {}
  for _, e in ipairs(list) do
    local stats = e.link and S.GetItemStats(e.link)
    if stats then
      for k in pairs(CAPS) do
        if stats[k] then out[k] = (out[k] or 0) + stats[k] end
      end
    end
  end
  return out
end

-- Gesamtwerte der Deckel ohne die ersetzten Teile; nil, wenn der Client keinen Gesamtwert kennt.
local function BaseWithout(totals, removed)
  if not totals then return nil end
  local sums, base = CapSums(removed), {}
  for k in pairs(CAPS) do
    if totals[k] then base[k] = totals[k] - (sums[k] or 0) end
  end
  return base
end

-- Bestes tragbares Haupthand- bzw. Nebenhand-Teil in den Taschen (nicht das Kandidaten-Teil),
-- um es mit einer Einhandwaffe zu kombinieren, wenn gerade eine Zweihandwaffe getragen wird.
-- Gibt den Link zurück (nil, wenn keines passt).
local function BagBest(weights, wantOff, except)
  local num = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
  local get = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
  if not (num and get) then return nil end
  local dw, lvl, bestLink, best = ns.Armor.CanDualWield(), UnitLevel("player"), nil, 0
  for bag = 0, 4 do
    for slot = 1, (num(bag) or 0) do
      local link = get(bag, slot)
      if link and link ~= except then
        local _, _, _, loc = C.GetItemInfoInstant(link)
        local ok
        if wantOff then
          ok = loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE"
            or (dw and (loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_WEAPON"))
        else
          ok = loc == "INVTYPE_WEAPON" or loc == "INVTYPE_WEAPONMAINHAND"
        end
        local minLevel = ok and GetInfo and select(5, GetInfo(link)) or 0
        if ok and (minLevel or 0) <= lvl and ns.Armor.Check(link) ~= "unusable" then
          local sc = Cmp.ItemScore(link, weights, wantOff)
          if sc > best then best, bestLink = sc, link end
        end
      end
    end
  end
  return bestLink
end

-- Merkt sich die Variante mit dem größten Gewinn.
local function Option(best, slot, eqLink, old, new)
  if not best.delta or new - old > best.delta then
    best.slot, best.equippedLink, best.old, best.new, best.delta = slot, eqLink, old, new, new - old
  end
end

-- Returns { score, delta, pct, slot, equippedLink, armor, newValue } or nil if not comparable.
-- weights defaults to the active spec; only the active spec gets a DPS/HPS/EHP projection.
function Cmp.Evaluate(link, weights)
  local w = weights or ns.weights
  if not link or not w then return nil end
  local _, _, _, equipLoc = C.GetItemInfoInstant(link)
  local slots = equipLoc and C.SlotsForEquipLoc[equipLoc]
  if not slots then return nil end
  if IsEquippableItem and not IsEquippableItem(link) then return nil end

  local armor = ns.Armor.Check(link)
  if armor == "unusable" then return { unusable = true } end
  if not ns.Sim.last and ns.weights then ns.Sim.Run(ns.weights) end

  for _, slot in ipairs(slots) do
    if GetInventoryItemLink("player", slot) == link then
      return { same = true, score = Cmp.ItemScore(link, w, slot == 17) }
    end
  end

  local asOff = equipLoc == "INVTYPE_SHIELD" or equipLoc == "INVTYPE_HOLDABLE" or equipLoc == "INVTYPE_WEAPONOFFHAND"
  local score = Cmp.ItemScore(link, w, asOff)
  local best = {}
  local mhLink = equippedInfo(16, w)
  local ohLink = equippedInfo(17, w)
  local twoHander = mhLink and select(4, C.GetItemInfoInstant(mhLink)) == "INVTYPE_2HWEAPON"
  local totals = S.CapTotals()
  local cand = { link = link, off = asOff }

  -- Ersetzte Teile gegen die neuen: beide mit den Deckeln, gegen die Werte ohne die ersetzten Teile
  local function Swap(removed, added)
    local base = BaseWithout(totals, removed)
    return Contribution(removed, w, base), Contribution(added, w, base)
  end

  if equipLoc == "INVTYPE_2HWEAPON" then
    -- Zweihänder ersetzt Haupt- und Nebenhand zusammen
    Option(best, 16, mhLink, Swap({ { link = mhLink }, { link = ohLink } }, { cand }))
  elseif equipLoc == "INVTYPE_FINGER" or equipLoc == "INVTYPE_TRINKET" then
    local id = itemID(link)
    local a, b = slots[1], slots[2]
    local la, sa = equippedInfo(a, w)
    local lb, sb = equippedInfo(b, w)
    local slot
    if id and itemID(la) == id then slot = a          -- gleiches (oft einzigartiges) Teil ersetzen
    elseif id and itemID(lb) == id then slot = b
    elseif not la then slot = a                       -- freier Platz zuerst
    elseif not lb then slot = b
    else slot = sb < sa and b or a end                -- sonst das schwächere Teil
    local eqLink = slot == a and la or lb
    Option(best, slot, eqLink, Swap({ { link = eqLink } }, { cand }))
  elseif equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND" or asOff then
    if not asOff then
      -- Einhänder statt Zweihänder: mit dem besten Nebenhand-Teil aus den Taschen kombinieren
      local added = { cand }
      local bagLink = twoHander and BagBest(w, true, link)
      if bagLink then added[2] = { link = bagLink, off = true } end
      Option(best, 16, mhLink, Swap({ { link = mhLink } }, added))
    end
    if asOff or (equipLoc == "INVTYPE_WEAPON" and ns.Armor.CanDualWield()) then
      local offCand = { link = link, off = true }
      if twoHander then
        local added = { offCand }
        local bagLink = BagBest(w, false, link)
        if bagLink then added[2] = { link = bagLink, off = false } end
        Option(best, 17, mhLink, Swap({ { link = mhLink } }, added))
      else
        Option(best, 17, ohLink, Swap({ { link = ohLink } }, { offCand }))
      end
    end
  else
    local eqLink = equippedInfo(slots[1], w)
    Option(best, slots[1], eqLink, Swap({ { link = eqLink } }, { cand }))
  end

  best.armor = armor
  best.score = score
  best.pct = best.old > 0 and (best.delta / best.old * 100) or (best.new > 0 and 100 or 0)
  best.empty = best.equippedLink == nil
  if w == ns.weights then
    best.simDelta, best.simLabel = ns.Sim.ProjectDelta(best.delta)
    if best.simDelta then best.newValue = ns.Sim.last.value + best.simDelta end
  end
  return best
end

function Cmp.IsUpgrade(link, weights)
  local r = Cmp.Evaluate(link, weights)
  if not r or r.unusable or r.same then return false, r end
  -- In Retail, off-type armor is never an upgrade.
  if r.armor == "wrong" and ns.C.isRetail then return false, r end
  return r.delta > 0.5 and r.pct >= (ScalesDB.minUpgradePct or 0.5), r
end

-- "up", "down" or nil (not equipment, already equipped, not wearable, or within the tolerance).
function Cmp.Verdict(link, weights)
  local _, _, _, equipLoc = C.GetItemInfoInstant(link or "")
  if equipLoc == "INVTYPE_TRINKET" then
    local r = Cmp.Evaluate(link, weights)
    if r and not r.unusable and not r.same then r.trinket = true end
    return nil, r
  end
  local up, r = Cmp.IsUpgrade(link, weights)
  if up then return "up", r end
  if not r or r.unusable or r.same or r.empty then return nil, r end
  if r.armor == "wrong" and ns.C.isRetail then return nil, r end
  if r.delta < -0.5 and r.pct <= -(ScalesDB.minUpgradePct or 0.5) then return "down", r end
  return nil, r
end

-- Pawn-style comparison for the other specs ticked in the window: one entry per distinct scale,
-- specs sharing a scale with each other are merged; specs sharing the active scale are left out.
-- Returns { { names = "Arms / Fury", icon, verdict, r }, ... }
function Cmp.OtherSpecs(link)
  local out, byWeights = {}, {}
  for _, s in ipairs(ns.Specs.List()) do
    if not s.active and s.weights ~= ns.weights and ns.Specs.InTooltip(s.index) then
      local e = byWeights[s.weights]
      if e then
        e.names = e.names .. " / " .. s.name
      elseif e == nil then
        local verdict, r = Cmp.Verdict(link, s.weights)
        if r and not r.unusable and not r.same then
          e = { names = s.name, icon = s.icon, verdict = verdict, r = r }
          out[#out + 1] = e
        end
        byWeights[s.weights] = e or false -- false: already evaluated, nothing to show
      end
    end
  end
  return out
end

-- True if the item is an upgrade for any other spec ticked for the tooltip.
function Cmp.UpgradeForOtherSpec(link)
  for _, e in ipairs(Cmp.OtherSpecs(link)) do
    if e.verdict == "up" then return true end
  end
  return false
end
