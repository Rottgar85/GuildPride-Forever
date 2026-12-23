-- GuildPride: Weihnachtsgeschenke am 24. Dezember (je einzeln abschaltbar, Einstellungen › Komfort)
--   christmasGreet: einmal im Jahr beim Einloggen ein Gruß im Chat
--   christmasSnow:  leichter Schneefall im Hauptfenster
--   christmasIcons: der Minikarten-Knopf zeigt ein Geschenk
--   christmasNews:  ein Weihnachtsgruß oben im Neuigkeiten-Fenster
local ADDON, ns = ...
local L = ns.L

local C = {}
ns.Christmas = C

local GIFT = "Interface\\Icons\\INV_Holiday_Christmas_Present_01"
local FLAKES = 16

-- Nur am 24. Dezember (Ortszeit). now: Tabelle wie date("*t"), ohne Angabe jetzt
function C.IsEve(now)
    now = now or date("*t")
    return type(now) == "table" and now.month == 12 and now.day == 24
end

-- Schalter an (Standard: an) und heute der 24. Dezember
local function On(key, now)
    return type(GuildPrideDB) == "table" and GuildPrideDB[key] ~= false and C.IsEve(now)
end

-- Gruß: einmal im Jahr, beim ersten Einloggen am 24. Dezember
function C.Greet(now)
    now = now or date("*t")
    if not On("christmasGreet", now) then return false end
    local year = tostring(now.year)
    if GuildPrideDB.christmasSeen == year then return false end
    GuildPrideDB.christmasSeen = year
    ns.Print((L["Frohe Weihnachten, %s! Die Gilde wünscht dir ein schönes Fest."]):format(UnitName("player") or ""))
    return true
end

-- Weihnachtsgruß oben im Neuigkeiten-Fenster; nur am 24. Dezember
function C.News(now)
    if not On("christmasNews", now) then return nil end
    return {
        label = ns.IS_GERMAN and "24. Dezember – Frohe Weihnachten" or "24 December – Merry Christmas",
        de = { "Frohe Weihnachten! Danke, dass du in dieser Gilde dabei bist." },
        en = { "Merry Christmas! Thank you for being part of this guild." },
    }
end

---------------------------------------------------------------------
-- Schneefall im Hauptfenster: nur sichtbar, wenn das Fenster offen ist
---------------------------------------------------------------------
local frame = ns.UIParts and ns.UIParts.frame
local snow, flakes

local function BuildSnow()
    snow = CreateFrame("Frame", nil, frame)
    snow:SetAllPoints(frame)
    snow:EnableMouse(false)
    flakes = {}
    for i = 1, FLAKES do
        local fs = snow:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
        fs:SetText("*")
        fs:SetTextColor(1, 1, 1, 0.7)
        flakes[i] = { fs, x = math.random(), y = math.random(), v = 0.04 + math.random() * 0.05, s = math.random() - 0.5 }
    end
    snow:SetScript("OnUpdate", function(self, dt)
        dt = dt or 0
        local w, h = self:GetWidth() or 0, self:GetHeight() or 0
        for _, f in ipairs(flakes) do
            f.y = f.y + f.v * dt
            f.x = f.x + f.s * dt * 0.02
            if f.y > 1 then f.y = 0 end
            if f.x < 0 then f.x = 1 elseif f.x > 1 then f.x = 0 end
            f[1]:ClearAllPoints()
            f[1]:SetPoint("TOPLEFT", self, "TOPLEFT", f.x * w, -f.y * h)
        end
    end)
end

-- Minikarten-Knopf: Geschenk statt Logo, nur am 24. Dezember
local function Icons()
    local tex = _G.GuildPrideMinimapButton and _G.GuildPrideMinimapButton.icon
    if not tex then return end
    if On("christmasIcons") then
        tex:SetTexture(GIFT)
        tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    else
        tex:SetTexture(ns.MEDIA .. "logo")
        tex:SetTexCoord(0, 1, 0, 1)
    end
end

local function Refresh()
    if not frame then return end
    local on = On("christmasSnow")
    if on and not snow then BuildSnow() end
    if snow then snow:SetShown(on) end
end

if frame then
    frame:HookScript("OnShow", Refresh)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
    Refresh()
    Icons()
    -- kurz warten, bis der Chat für den Gruß bereit ist
    C_Timer.After(8, function() ns.Try(C.Greet) end)
end)
