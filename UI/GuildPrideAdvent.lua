-- GuildPride: Weihnachtsschmuck im Hauptfenster, vom 1. Advent bis zum 26. Dezember: ein kleiner
-- Tannenbaum oben links (je Adventssonntag brennt eine Kerze mehr) und eine Girlande am oberen Rand.
local _, ns = ...

-- Zahl der brennenden Kerzen (0 = kein Baum)
function ns.AdventCandles(year, month, day)
    if month ~= 11 and month ~= 12 then return 0 end
    -- Wochentag des 24. Dezember (0 = Sonntag); der 4. Advent ist der Sonntag davor oder an dem Tag
    local weekday = (year + math.floor(year / 4) - math.floor(year / 100) + math.floor(year / 400) + 4 + 24) % 7
    local first = 24 - weekday - 21                  -- als Dezembertag; November ist 0 und kleiner
    local today = month == 12 and day or day - 30
    if today < first or today > 26 then return 0 end
    return math.min(4, math.floor((today - first) / 7) + 1)
end

local frame = ns.UIParts and ns.UIParts.frame
if not frame then return end

local MEDIA = ns.MEDIA
-- Kerzenplätze auf dem Baum (Mitte unten, in Pixeln des 64er-Bildes ab oben links)
local SPOTS = { { 17, 47 }, { 47, 47 }, { 22, 32 }, { 42, 32 } }
local SIZE = 52
local K = SIZE / 64

local tree = CreateFrame("Frame", nil, frame)
tree:SetSize(SIZE, SIZE)
tree:SetPoint("TOPLEFT", -4, -2)
tree:SetFrameLevel((tonumber(frame:GetFrameLevel()) or 1) + 3)

local image = tree:CreateTexture(nil, "ARTWORK")
image:SetAllPoints()
image:SetTexture(MEDIA .. "advent_tree")

local candles = {}
for i, spot in ipairs(SPOTS) do
    local wax = tree:CreateTexture(nil, "OVERLAY", nil, 1)
    wax:SetSize(8 * K, 16 * K)
    wax:SetPoint("BOTTOM", tree, "TOPLEFT", spot[1] * K, -spot[2] * K)
    wax:SetTexture(MEDIA .. "advent_candle")
    local flame = tree:CreateTexture(nil, "OVERLAY", nil, 2)
    flame:SetSize(16 * K, 16 * K)
    flame:SetPoint("BOTTOM", wax, "TOP", 0, -4 * K)
    flame:SetTexture(MEDIA .. "advent_flame")
    flame:SetBlendMode("ADD")
    -- Flackern: jede Flamme in ihrem eigenen Takt
    local flicker = flame:CreateAnimationGroup()
    flicker:SetLooping("BOUNCE")
    local fade = flicker:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.65)
    fade:SetDuration(0.3 + i * 0.07)
    flicker:Play()
    candles[i] = { wax, flame }
end

-- Girlande am oberen Rand, rechts neben dem Baum und links vom Schließen-Knopf. Das Bild ist
-- 256×32 mit zwei Bögen und wird dreimal nebeneinander gekachelt.
local WIDTH, SWAGS = 762, 6
local garland = CreateFrame("Frame", nil, frame)
garland:SetSize(WIDTH, 32)
garland:SetPoint("TOPLEFT", 58, 10)
garland:SetFrameLevel((tonumber(frame:GetFrameLevel()) or 1) + 2)

local greenery = garland:CreateTexture(nil, "ARTWORK")
greenery:SetAllPoints()
greenery:SetTexture(MEDIA .. "advent_garland", "REPEAT", "CLAMP")
greenery:SetTexCoord(0, SWAGS / 2, 0, 1)

-- Lämpchen eines Bogens (Lage wie im Bild, 128 breit) und ihre Farben
local LIGHTS = { { 24, 1, 0.8, 0.3 }, { 44, 0.4, 0.65, 1 }, { 86, 1, 0.35, 0.3 }, { 106, 1, 0.8, 0.3 } }
local perPixel = WIDTH / (SWAGS * 128)
for swag = 0, SWAGS - 1 do
    for i, light in ipairs(LIGHTS) do
        local x = light[1]
        local y = 9 + 8 * math.sin(math.pi * x / 128)
        local glow = garland:CreateTexture(nil, "OVERLAY")
        glow:SetSize(13, 13)
        glow:SetPoint("CENTER", garland, "TOPLEFT", (swag * 128 + x) * perPixel, -y)
        glow:SetTexture(MEDIA .. "advent_light")
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(light[2], light[3], light[4])
        local twinkle = glow:CreateAnimationGroup()
        twinkle:SetLooping("BOUNCE")
        local fade = twinkle:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0.15)
        fade:SetDuration(0.7 + ((swag * 3 + i) % 5) * 0.25)
        twinkle:Play()
    end
end

local allowed = true

local function Update()
    local now = date("*t")
    local lit = allowed and ns.AdventCandles(now.year, now.month, now.day) or 0
    tree:SetShown(lit > 0)
    garland:SetShown(lit > 0)
    for i, candle in ipairs(candles) do
        candle[1]:SetShown(i <= lit)
        candle[2]:SetShown(i <= lit)
    end
end

-- die Silvester-Vorschau blendet den Adventsschmuck solange aus
function ns.ShowAdvent(on)
    allowed = on
    Update()
end

frame:HookScript("OnShow", Update)
Update()
