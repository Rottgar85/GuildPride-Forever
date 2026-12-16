-- GuildPride: Seite „Alle Werkzeuge“ – ein Knopf je Werkzeug mit kurzer Erklärung
local ADDON, ns = ...
local L = ns.L
if not ns.AddTab then return end

local page = ns.AddTab(L["Alle Werkzeuge"], 58)
local TOOLS = {
    { key = "inv_potion_54", icon = "INV_Potion_54", label = L["Raid-Bereitschaft"], text = L["Vor dem Raid: wer ist satt, hat Tränke dabei und heile Ausrüstung? (Leiter und Assistenten)"],
      open = function() ns.Ready.Open() end },
    { key = "inv_misc_book_08", icon = "INV_Misc_Book_08", label = L["Quests der Gilde"], text = L["Wer online ist und dieselbe Quest hat wie du – Klick lädt ein."],
      open = function() ns.GuildQuests.Open() end },
    { key = "inv_misc_spyglass_03", icon = "INV_Misc_Spyglass_03", label = L["Suche über alles"], text = L["Mitglieder, Events, Einstellungen, Befehle und Rezepte finden (/gp suche)."], open = function() ns.Search.Open() end },
    { key = "luecken", tier = "solo", icon = "INV_Scroll_03", label = L["Rezept-Lücken"], text = L["Welche Rezepte niemand in der Gilde kann und wer den Beruf hat."], open = function() ns.CraftGaps.Open() end },
    { key = "levelroute", tier = "solo", icon = "INV_Misc_Map_01", label = L["Levelroute"], text = L["Dein Weg durch die Quests – die nächste zuerst."],
      open = function() ns.LevelRoute.Open() end, ok = function() return ns.RouteUI ~= nil and ns.LevelRoute ~= nil and ns.LevelRoute.Wanted() end },
    { key = "talente", tier = "solo", icon = "Ability_Marksmanship", label = L["Talentplaner"], text = L["Builds planen, im Talentfenster markieren."],
      open = function() ns.TalentPlan.OpenPlanner(true) end, ok = function() return ns.TalentPlan ~= nil and ns.TalentPlan.OpenPlanner ~= nil end },
}

local function Hidden()
    if type(GuildPrideDB) ~= "table" then return {} end
    GuildPrideDB.toolsHidden = type(GuildPrideDB.toolsHidden) == "table" and GuildPrideDB.toolsHidden or {}
    return GuildPrideDB.toolsHidden
end
local W, H, GAP = 336, 52, 6
ns.TOOLS = TOOLS   -- auch für die Sammelseiten (GuildPrideHubs.lua)

-- Kachel mit Symbol, Name und Erklärung; den Klick setzt der Aufrufer
function ns.ToolTile(parent, t, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); ns.Paint(bg, "card")
    ns.Edge(b, "edge", 0.6)
    local glow = b:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints(); ns.Paint(glow, "glow", 0.12)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36); icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture("Interface\\Icons\\" .. t.icon); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = b:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1); title:SetText(t.label)
    local fs = b:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
    fs:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2); fs:SetWidth(w - 66)
    fs:SetJustifyH("LEFT"); fs:SetMaxLines(2); fs:SetText(t.text)
    return b
end

local showAll = false
local tiles = {}
for i, t in ipairs(TOOLS) do
    local b = ns.ToolTile(page, t, W, H)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            Hidden()[t.key] = not Hidden()[t.key] or nil
            page:Refresh()
        else
            t.open()
        end
    end)
    tiles[i] = { b = b, t = t }
end
local hint = page:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
hint:SetPoint("BOTTOMLEFT", 8, 8)
hint:SetText(L["Rechtsklick blendet ein Werkzeug aus oder wieder ein."])
local all = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
all:SetSize(22, 22); all:SetPoint("BOTTOMRIGHT", -170, 2)
local allText = page:CreateFontString(nil, "OVERLAY", "GPFont_MutedSmall")
allText:SetPoint("LEFT", all, "RIGHT", 2, 0); allText:SetText(L["Ausgeblendete zeigen"])
all:SetScript("OnClick", function(self) showAll = self:GetChecked() and true or false; page:Refresh() end)

function page:Refresh()
    local officer = CanEditMOTD and CanEditMOTD() and true or false
    local n = 0
    for _, x in ipairs(tiles) do
        local off = Hidden()[x.t.key]
        local on = (not x.t.officer or officer) and (not x.t.ok or x.t.ok()) and (showAll or not off) and (not x.t.tier or not ns.TierAllows or ns.TierAllows(x.t.tier))
        x.b:SetShown(on)
        if on then
            x.b:SetAlpha(off and 0.45 or 1)
            x.b:ClearAllPoints()
            x.b:SetPoint("TOPLEFT", 4 + (n % 2) * (W + GAP), -4 - math.floor(n / 2) * (H + GAP))
            n = n + 1
        end
    end
end
