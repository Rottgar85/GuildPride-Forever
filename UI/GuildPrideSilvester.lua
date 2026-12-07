-- GuildPride: Silvesterschmuck im Hauptfenster, vom 30. Dezember 0 Uhr bis Neujahr: zwei Wunderkerzen oben
-- links, Luftschlangen am oberen Rand und beim Öffnen kurz Konfetti und Raketen.
local _, ns = ...
local L = ns.L

function ns.IsNewYear(month, day)
    return (month == 12 and day >= 30) or (month == 1 and day == 1)
end

local frame = ns.UIParts and ns.UIParts.frame
if not frame then return end

local MEDIA = ns.MEDIA
local preview = false

local function Layer(width, height, point, x, y, level)
    local f = CreateFrame("Frame", nil, frame)
    f:SetSize(width, height)
    f:SetPoint(point, x, y)
    f:SetFrameLevel((tonumber(frame:GetFrameLevel()) or 1) + level)
    return f
end

local function Picture(parent, file, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetTexture(MEDIA .. file)
    return t
end

local function Loop(texture, kind, set, duration, mode)
    local group = texture:CreateAnimationGroup()
    group:SetLooping(mode)
    local a = group:CreateAnimation(kind)
    set(a)
    a:SetDuration(duration)
    group:Play()
end

---------------------------------------------------------------------
-- Wunderkerzen: je Spitze zwei Funkensterne, die gegenläufig kreisen und flackern
---------------------------------------------------------------------
local sparklers = Layer(60, 60, "TOPLEFT", -4, 4, 3)
Picture(sparklers, "newyear_sparkler"):SetAllPoints()
local K = 60 / 64
for tip, spot in ipairs({ { 17, 17 }, { 47, 15 } }) do
    for n = 1, 2 do
        local spark = Picture(sparklers, "newyear_spark", "OVERLAY", n)
        local size = (n == 1 and 30 or 21) * K
        spark:SetSize(size, size)
        spark:SetPoint("CENTER", sparklers, "TOPLEFT", spot[1] * K, -spot[2] * K)
        spark:SetBlendMode("ADD")
        local turn = (n == 1 and 360 or -360)
        Loop(spark, "Rotation", function(a) a:SetDegrees(turn) end, 1.6 + tip * 0.3 + n * 0.5, "REPEAT")
        Loop(spark, "Alpha", function(a) a:SetFromAlpha(1); a:SetToAlpha(0.35) end, 0.09 + n * 0.04 + tip * 0.02, "BOUNCE")
    end
end

-- Luftschlangen an derselben Stelle wie die Adventsgirlande
local streamers = Layer(762, 32, "TOPLEFT", 58, 10, 2)
local ribbons = streamers:CreateTexture(nil, "ARTWORK")
ribbons:SetAllPoints()
ribbons:SetTexture(MEDIA .. "newyear_streamer", "REPEAT", "CLAMP")
ribbons:SetTexCoord(0, 3, 0, 1)

---------------------------------------------------------------------
-- Konfetti: fällt beim Öffnen des Fensters einmal herunter und ist nach wenigen Sekunden weg
---------------------------------------------------------------------
local COLORS = { { 0.93, 0.24, 0.5 }, { 0.98, 0.78, 0.17 }, { 0.2, 0.67, 0.91 }, { 0.35, 0.78, 0.35 }, { 0.67, 0.38, 0.86 } }
local FALL = 420   -- Höhe in Pixeln, über die ein Stück fällt

local rain = Layer(10, 10, "TOPLEFT", 0, 0, 20)
local pieces = {}
for i = 1, 70 do
    local t = Picture(rain, "newyear_confetti", "OVERLAY")
    local c = COLORS[(i - 1) % #COLORS + 1]
    t:SetVertexColor(c[1], c[2], c[3])
    t:Hide()
    pieces[i] = t
end

local elapsed = 0

-- Lage eines Stücks: wartet, fällt mit leichtem Schlingern und blendet am Ende aus
local function Move(_, dt)
    elapsed = elapsed + (tonumber(dt) or 0)
    local busy = false
    for _, t in ipairs(pieces) do
        local age = (elapsed - t.delay) / t.time
        if age >= 1 then
            t:Hide()
        else
            busy = true
            t:SetShown(age >= 0)
            if age >= 0 then
                local sway = math.sin(age * 9 + t.delay * 7) * 12
                t:SetPoint("CENTER", rain, "TOPLEFT", t.x + sway, -age * FALL)
                t:SetSize(8, 3 + 5 * math.abs(math.cos(age * 14 + t.x)))   -- taumelt
                t:SetAlpha(math.min(1, (1 - age) * 3))
            end
        end
    end
    if not busy then rain:SetScript("OnUpdate", nil) end
end

local function Confetti()
    local width = tonumber(frame:GetWidth()) or 860
    for _, t in ipairs(pieces) do
        t.x = math.random() * width
        t.delay = math.random() * 1.2
        t.time = 2.2 + math.random() * 1.6
        t:Hide()
    end
    elapsed = 0
    rain:SetScript("OnUpdate", Move)
end

---------------------------------------------------------------------
-- Raketen: steigen beim Öffnen nacheinander auf und zerplatzen im oberen Teil des Fensters
---------------------------------------------------------------------
-- { Start in Sekunden, Lage von links, Höhe des Knalls von oben (je als Anteil), Farbe }
local SHOTS = {
    { 0.0, 0.30, 0.28, { 1, 0.35, 0.3 } },  { 0.6, 0.72, 0.20, { 0.35, 0.7, 1 } },
    { 1.3, 0.52, 0.38, { 1, 0.82, 0.25 } }, { 2.0, 0.18, 0.18, { 0.45, 1, 0.45 } },
    { 2.5, 0.84, 0.34, { 0.85, 0.45, 1 } }, { 3.2, 0.46, 0.16, { 1, 0.55, 0.15 } },
}
local RISE, BURST = 0.9, 1.5   -- Sekunden für Aufstieg und Knall
local SPARKS = 48

local sky = Layer(10, 10, "TOPLEFT", 0, 0, 21)

local function Glow(file, color)
    local t = Picture(sky, file, "OVERLAY")
    t:SetBlendMode("ADD")
    if color then t:SetVertexColor(color[1], color[2], color[3]) end
    t:Hide()
    return t
end

local rockets = {}
for i, shot in ipairs(SHOTS) do
    local r = { start = shot[1], fx = shot[2], fy = shot[3], trail = {}, sparks = {} }
    r.body = Picture(sky, "newyear_rocket", "OVERLAY", 2)
    r.body:SetSize(8, 32)
    r.body:Hide()
    for n = 1, 5 do r.trail[n] = Glow("advent_light", { 1, 0.75, 0.35 }) end
    for n = 1, SPARKS do r.sparks[n] = Glow("advent_light", shot[4]) end
    r.flash = Glow("newyear_spark", shot[4])
    rockets[i] = r
end

local function Place(t, x, y, size, alpha)
    t:SetPoint("CENTER", sky, "TOPLEFT", x, -y)
    t:SetSize(size, size)
    t:SetAlpha(alpha)
    t:Show()
end

local function HideRocket(r)
    r.body:Hide()
    r.flash:Hide()
    for _, t in ipairs(r.trail) do t:Hide() end
    for _, t in ipairs(r.sparks) do t:Hide() end
end

local flight, width, height = 0, 860, 580

local function Fly(_, dt)
    flight = flight + (tonumber(dt) or 0)
    local busy = false
    for _, r in ipairs(rockets) do
        local t = flight - r.start
        local x, top = r.fx * width, r.fy * height
        HideRocket(r)
        if t < RISE + BURST then busy = true end
        if t >= 0 and t < RISE then
            -- oben langsamer
            local done = 1 - (1 - t / RISE) ^ 2
            local y = height - (height - top) * done
            r.body:SetPoint("CENTER", sky, "TOPLEFT", x, -y)
            r.body:Show()
            for n, spark in ipairs(r.trail) do
                local wobble = math.sin(flight * 30 + n * 2) * 2
                Place(spark, x + wobble, y + 12 + n * 8, 16 - n * 2, 1 - n / 6)
            end
        elseif t >= RISE and t < RISE + BURST then
            local age = (t - RISE) / BURST
            local spread = 1 - (1 - age) ^ 3
            local fade = 1 - age * age * age
            for n, spark in ipairs(r.sparks) do
                -- Funken fliegen verschieden weit nach außen, sinken ab und glitzern am Ende
                local angle = n * 2.39996                       -- goldener Winkel: verteilt ohne Muster
                local far = (35 + 75 * math.sqrt((math.sin(n * 12.9898) * 43758.5453) % 1)) * spread   -- Streuung ohne Muster
                local twinkle = age > 0.55 and math.sin(flight * 40 + n) < 0 and 0.45 or 1
                Place(spark, x + math.cos(angle) * far, top + math.sin(angle) * far + 55 * age * age,
                    (18 + n % 4 * 4) * (1 - 0.45 * age), fade * twinkle)
            end
            if age < 0.35 then Place(r.flash, x, top, 70 + 260 * age, 1 - age / 0.35) end
        end
    end
    if not busy then sky:SetScript("OnUpdate", nil) end
end

local function Fireworks()
    width = tonumber(frame:GetWidth()) or 860
    height = tonumber(frame:GetHeight()) or 580
    for _, r in ipairs(rockets) do HideRocket(r) end
    flight = 0
    sky:SetScript("OnUpdate", Fly)
end

---------------------------------------------------------------------
-- Zeigen
---------------------------------------------------------------------
local function Update()
    local now = date("*t")
    local on = preview or ns.IsNewYear(now.month, now.day)
    sparklers:SetShown(on)
    streamers:SetShown(on)
    rain:SetShown(on)
    sky:SetShown(on)
    -- die Vorschau ersetzt den Adventsschmuck, an echten Tagen überschneiden sie sich nie
    if ns.ShowAdvent then ns.ShowAdvent(not preview) end
    if on then
        Confetti()
        Fireworks()
    end
end

frame:HookScript("OnShow", Update)
Update()

if ns.Command then
    ns.Command({ "silvester" }, function()
        if not (ns.IsDev and ns.IsDev()) then return ns.UNKNOWN end
        preview = not preview
        Update()
        ns.Print(preview and L["Silvesterschmuck zur Probe an – öffne /gp. Noch einmal /gp silvester schaltet ihn aus."]
            or L["Silvester-Vorschau aus."])
    end)
end
