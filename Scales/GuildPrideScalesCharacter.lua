-- Scales am Charakterfenster: ein Knopf unten neben den Reitern des Charakterfensters, und das Scales-Fenster
-- dockt rechts daneben an. Ersetzt den früheren Minimap-Knopf (ns.Minimap bleibt als Name,
-- damit Init und Optionen unverändert weiterlaufen).
local ADDON, GP = ...
GP.Scales = GP.Scales or {}
local ns = GP.Scales
local M = {}
ns.Minimap = M

local button

-- Scales-Fenster rechts ans Charakterfenster hängen (solange es offen ist)
local function Dock()
  local f = ns.UI and ns.UI.frame
  if not f or not CharacterFrame then return end
  f:ClearAllPoints()
  if CharacterFrame:IsShown() then
    f:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", 50, 0)
  else
    f:SetPoint("CENTER")
  end
end
M.Dock = Dock

local function Open()
  if not ns.UI.frame then ns.UI.Create() end
  Dock()
  ns.UI.frame:Show()
end

-- Unten neben den Reitern (Charakter, Ruf, Fertigkeiten …): rechts an den letzten sichtbaren
-- Reiter. Welche Reiter da sind, ändert sich (Tier beim Jäger), darum bei jedem Öffnen neu.
-- Die Blizzard-Reiter selbst werden nur gelesen, nie verändert (kein Taint).
local function LastTab()
  local last
  for i = 1, 8 do
    local tab = _G["CharacterFrameTab" .. i]
    if tab and tab.IsShown and tab:IsShown() then last = tab end
  end
  return last
end
function M.Place()
  if not button then return end
  button:ClearAllPoints()
  -- Pawns Platz: unter Schmuckplatz 1, rechts (Forever). Ist Pawns Knopf da, links daneben.
  local pawn = _G.PawnUI_InventoryPawnButton
  if pawn and pawn:IsShown() then
    button:SetPoint("RIGHT", pawn, "LEFT", -4, 0)
  elseif _G.CharacterTrinket1Slot then
    button:SetPoint("TOPRIGHT", _G.CharacterTrinket1Slot, "BOTTOMRIGHT", 4, -18)
  else
    local tab = LastTab()
    if tab then
      button:SetPoint("LEFT", tab, "RIGHT", 4, 0)
    else
      button:SetPoint("TOPRIGHT", CharacterFrame, "BOTTOMRIGHT", -8, 2)
    end
  end
end

local function Create()
  if button or not CharacterFrame then return end
  -- Forever: das Charaktermodell deckt Kinder von PaperDollFrame zu, darum wie Pawn an PaperDollItemsFrame
  button = CreateFrame("Button", "GuildPrideScalesCharButton", PaperDollItemsFrame or CharacterFrame, "UIPanelButtonTemplate")
  button:SetSize(74, 24)
  M.Place()
  button:SetText("Scales")
  if GP.SkinButton then GP.SkinButton(button) end
  button:SetFrameLevel((tonumber((PaperDollItemsFrame or CharacterFrame):GetFrameLevel()) or 1) + 20)
  button:SetScript("OnClick", function()
    if ns.UI.frame and ns.UI.frame:IsShown() then ns.UI.frame:Hide() else Open() end
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Scales", 1, 0.82, 0)
    GameTooltip:AddLine(GetLocale() == "deDE" and "Simulation, Upgrades und Spezialisierung"
      or "Simulation, upgrades and specialization", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", GameTooltip_Hide)

  -- Mit dem Charakterfenster öffnen (abschaltbar) und immer mit ihm schließen
  CharacterFrame:HookScript("OnShow", function()
    M.Place()
    if ScalesDB.withCharacter ~= false then Open() end
  end)
  CharacterFrame:HookScript("OnHide", function()
    local f = ns.UI and ns.UI.frame
    if f and f:IsShown() then f:Hide() end
  end)
end

function M.Init()
  Create()
  M.Apply()
end

-- Option "Knopf am Charakterfenster zeigen" (ScalesDB.charButtonHide)
function M.Apply()
  if button then button:SetShown(not ScalesDB.charButtonHide) end
end
