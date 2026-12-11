-- GuildPride: Aufbau des Hauptfensters – Größe, Kopf, Seitenleiste, Platz für den Inhalt
-- Teile des Fensters: ns.UIParts (GuildPrideUI.lua)
local ADDON, ns = ...
local P = ns.UIParts
if not P then return end
local frame = P.frame
local W, H, SIDE, HEADER = 940, 640, 220, 74

-- Linien: unter dem Seitentitel, neben der Seitenleiste, unter dem Kopf
local function Line(alpha)
    local t = frame:CreateTexture(nil, "BORDER")
    ns.Paint(t, "accent", alpha)
    return t
end
local headLine, sideLine, bandLine = Line(0.35), Line(0.35), Line(0.5)
headLine:SetHeight(1)
headLine:SetPoint("TOPLEFT", SIDE + 16, -HEADER - 44); headLine:SetPoint("TOPRIGHT", -16, -HEADER - 44)
sideLine:SetWidth(1)
sideLine:SetPoint("TOPLEFT", SIDE + 2, -HEADER - 2); sideLine:SetPoint("BOTTOMLEFT", SIDE + 2, 2)
bandLine:SetHeight(1)
bandLine:SetPoint("TOPLEFT", 2, -HEADER - 2); bandLine:SetPoint("TOPRIGHT", -2, -HEADER - 2)

local function Place(obj, ...)
    obj:ClearAllPoints()
    obj:SetPoint(...)
end

local function Apply()
    -- Fenster mit sicheren Knöpfen: im Kampf nicht ändern (die Größe stimmt schon seit dem Laden)
    if not (InCombatLockdown() and frame:IsProtected()) then frame:SetSize(W, H) end
    P.side:SetWidth(SIDE)
    P.crestGlow:Hide()
    Place(P.factionLogo, "CENTER", frame, "TOPLEFT", 82, -(HEADER / 2 + 2))
    Place(P.header, "TOPLEFT", 2, -2); P.header:SetPoint("TOPRIGHT", -2, -2)
    P.header:SetHeight(HEADER)
    Place(P.close, "TOPRIGHT", -16, -26)
    P.title:SetFontObject(GPFont_Huge)
    P.title:SetWidth(560); P.title:SetWordWrap(false)   -- nicht unter die Knöpfe rechts
    P.title:SetJustifyH("LEFT"); P.subtitle:SetJustifyH("LEFT")
    Place(P.title, "TOPLEFT", P.header, "TOPLEFT", 128, -12)
    Place(P.subtitle, "TOPLEFT", P.title, "BOTTOMLEFT", 2, -6)
    Place(P.pageTitle, "TOPLEFT", frame, "TOPLEFT", SIDE + 18, -HEADER - 18)
    -- Knopfreihe oben rechts im Kopf, links neben dem Kreuz (Platzhalter 1 px breit)
    Place(P.head, "TOPRIGHT", frame, "TOPRIGHT", -48, -26)
    Place(P.content, "TOPLEFT", SIDE + 16, -HEADER - 54); P.content:SetPoint("BOTTOMRIGHT", -16, 14)
    P.LayoutTabs()
    if ns.ApplyTheme then ns.ApplyTheme() end   -- färbt Texturen neu und ruft MarkTabs
    P.MarkTabs()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", Apply)

-- /gp reiter: Liste der Reiter mit Lage und sichtbaren Aufschriften (Fehlersuche Menü)
do
    local slash = SlashCmdList.GUILDPRIDE
    SlashCmdList.GUILDPRIDE = function(arg)
        if strtrim(arg or ""):lower() ~= "reiter" then return slash(arg) end
        for i, tab in ipairs(P.tabs) do
            local p, rel, rp, x, y = tab:GetPoint()
            local texts = {}
            for _, r in ipairs({ tab:GetRegions() }) do
                if r:IsObjectType("FontString") and r:IsShown() and (r:GetText() or "") ~= "" then
                    texts[#texts + 1] = r:GetText()
                end
            end
            print(("%d key=%s shown=%s %s %s %d/%d  %s"):format(i, tostring(tab.key), tostring(tab:IsShown()),
                tostring(p), tostring(rp), math.floor(x or 0), math.floor(y or 0), table.concat(texts, " | ")))
        end
    end
end
