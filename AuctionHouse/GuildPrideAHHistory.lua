-- GuildPride Auktionshaus: Auswertung des Preisverlaufs (Daten: GuildPrideAHData.lua, AH.History)
-- Der Verlauf besteht aus Tagestiefstpreisen (eigene Scans und, für Tage ohne eigenen Scan, die von
-- anderen GuildPride-Spielern geteilten) und – wo bekannt – dem Tagesmedian der Angebote.
--   AH.HistoryStats  üblicher Tiefstpreis und üblicher Preis der letzten 14 Tage (robust: Median,
--                    Tage mit mehr als 4-fachem Abstand zum Median zählen als Ausreißer nicht)
--   AH.OfferHint     Angebot ungewöhnlich billig? (höchstens 60 % des üblichen Tiefstpreises)
--   AH.PriceHint     eigener Preis ungewöhnlich hoch (ab 150 % des üblichen Preises) oder niedrig (bis 50 %)
--   AH.HistoryChart  Tage fürs Diagramm im GuildPride-Auktionshaus (Kalendertage, Lücken bleiben leer)
--   AH.TooltipChart  kleines Farbband im Item-Tooltip (grün billig … rot teuer)
-- Verglichen wird immer ohne den heutigen Tag: heute ist das Angebot selbst schon im Verlauf.
-- Hinweise abschaltbar: ahPriceHints (Einstellungen › Auktionshaus), Diagramm im Tooltip mit ahTipHistory.
local ADDON, GP = ...
local AH = GP.AH
local L = GP.L or setmetatable({}, { __index = function(_, k) return k end })

local DAY = 86400
AH.REF_DAYS = 14     -- verglichen wird mit den letzten 14 Tagen
local MIN_DAYS = 3   -- frühestens ab drei Tagen Verlauf (ohne heute)
local OUTLIER = 4    -- Faktor, ab dem ein Tag als Ausreißer gilt
local CHEAP = 0.6    -- Angebot ≤ 60 % des üblichen Tiefstpreises: ungewöhnlich billig
local HIGH = 1.5     -- eigener Preis ≥ 150 % des üblichen Preises: ungewöhnlich hoch
local LOW = 0.5      -- eigener Preis ≤ 50 % des üblichen Tiefstpreises: ungewöhnlich niedrig
local FRESH = 6 * 3600   -- Tooltip: nur ein Preis, der jünger ist, gilt als „gerade“

local function On(k) return GuildPrideDB == nil or GuildPrideDB[k] ~= false end
local function Today() return math.floor(GetServerTime() / DAY) end

-- Median ohne Ausreißer: erst der Median, dann nur die Werte innerhalb Faktor 4 davon
local function Robust(list)
    local m = AH.MedianOf(list)
    if not m or m <= 0 then return nil, 0 end
    local keep = {}
    for _, v in ipairs(list) do
        if v <= m * OUTLIER and v * OUTLIER >= m then keep[#keep + 1] = v end
    end
    return AH.MedianOf(keep) or m, #keep
end

-- { min = üblicher Tagestiefstpreis, median = üblicher Preis, days, outliers } oder nil (zu wenig Verlauf)
function AH.HistoryStats(key, today, skipDay)
    if not key then return nil end
    today = today or Today()
    local mins, meds = {}, {}
    for _, x in ipairs(AH.History(key)) do
        if x.d > today - AH.REF_DAYS and x.d <= today and x.d ~= skipDay then
            mins[#mins + 1] = x.p
            meds[#meds + 1] = x.m or x.p
        end
    end
    if #mins < MIN_DAYS then return nil end
    local refMin, n = Robust(mins)
    if not refMin or n < MIN_DAYS then return nil end
    local refMed = Robust(meds) or refMin
    return { min = refMin, median = math.max(refMin, refMed), days = n, outliers = #mins - n }
end

local function Pct(unit, ref) return math.floor((unit / ref - 1) * 100 + 0.5) end

-- Angebot (Stückpreis) gegen den Verlauf: "cheap", Prozent (negativ), Kennzahlen – sonst nil
function AH.OfferHint(key, unit, today)
    unit = tonumber(unit)
    if not On("ahPriceHints") or not unit or unit < 1 then return nil end
    today = today or Today()
    local s = AH.HistoryStats(key, today, today)
    if s and unit <= s.min * CHEAP then return "cheap", Pct(unit, s.min), s end
    return nil
end

-- Eigener Preis beim Einstellen: "high" (gegen den üblichen Preis) oder "low" (gegen den üblichen Tiefstpreis)
-- (nicht AH.SellHint: so heißt der Verkaufs-Hinweis der Taschen in GuildPrideAHSell.lua)
function AH.PriceHint(key, unit, today)
    unit = tonumber(unit)
    if not On("ahPriceHints") or not unit or unit < 1 then return nil end
    today = today or Today()
    local s = AH.HistoryStats(key, today, today)
    if not s then return nil end
    if unit >= s.median * HIGH then return "high", Pct(unit, s.median), s end
    if unit <= s.min * LOW then return "low", Pct(unit, s.min), s end
    return nil
end

-- Kurzer, farbiger Text für Listen und das Verkaufen-Feld
function AH.HintText(kind, pct)
    pct = math.abs(tonumber(pct) or 0)
    if kind == "cheap" then return "|cff40ff40" .. (L["ungewöhnlich billig (−%d %%)"]):format(pct) .. "|r" end
    if kind == "high" then return "|cffff6060" .. (L["Ungewöhnlich hoch: +%d %% über dem üblichen Preis"]):format(pct) .. "|r" end
    if kind == "low" then return "|cffffd100" .. (L["Ungewöhnlich niedrig: −%d %% unter dem Tiefstpreis"]):format(pct) .. "|r" end
    return ""
end

---------------------------------------------------------------------
-- Diagramm
---------------------------------------------------------------------
-- Kalendertage (älteste zuerst), fehlende Tage ohne p: { days = { { d, p, m } … }, lo, hi, n }
function AH.HistoryChart(key, today, days)
    today, days = today or Today(), days or AH.REF_DAYS
    local byDay = {}
    for _, x in ipairs(key and AH.History(key) or {}) do byDay[x.d] = x end
    local out, lo, hi, n = {}, nil, nil, 0
    for d = today - days + 1, today do
        local x = byDay[d]
        if x then
            n = n + 1
            out[#out + 1] = { d = d, p = x.p, m = x.m }
            local top = x.m or x.p
            lo = (not lo or x.p < lo) and x.p or lo
            hi = (not hi or top > hi) and top or hi
        else
            out[#out + 1] = { d = d }
        end
    end
    return { days = out, lo = lo, hi = hi, n = n }
end

-- Anteil 0 … 1 eines Preises zwischen lo und hi (gleich: Mitte)
function AH.ChartLevel(p, lo, hi)
    if not (p and lo and hi) then return nil end
    if hi <= lo then return 0.5 end
    return math.max(0, math.min(1, (p - lo) / (hi - lo)))
end

-- Farbe 0 … 1: grün (billig) über gelb nach rot (teuer); für Farbenblinde blau nach orange
local function Color(f)
    if type(GuildPrideDB) == "table" and GuildPrideDB.colorSafe then
        return math.floor(64 + 191 * f), 160, math.floor(255 - 223 * f)
    end
    return math.floor(64 + 191 * math.min(1, 2 * f)), math.floor(255 - 191 * math.max(0, 2 * f - 1)), 64
end
AH.ChartColor = Color

local SQUARE = "|TInterface\\Buttons\\WHITE8X8:8:6:0:0:8:8:0:8:0:8:%d:%d:%d|t"
-- Farbband im Tooltip: ein Feld je Tag, grau = kein Preis. nil unter zwei Tagen.
function AH.TooltipChart(link, _, today)
    if not On("ahTipHistory") then return nil end
    local key = AH.KeyFromLink(link)
    local c = key and AH.HistoryChart(key, today)
    if not c or c.n < 2 then return nil end
    local parts = {}
    for _, x in ipairs(c.days) do
        if x.p then
            local r, g, b = Color(AH.ChartLevel(x.p, c.lo, c.hi))
            parts[#parts + 1] = SQUARE:format(r, g, b)
        else
            parts[#parts + 1] = SQUARE:format(70, 70, 70)
        end
    end
    return "|cffaaaaaa" .. (L["%d Tage:"]):format(AH.REF_DAYS) .. "|r " .. table.concat(parts)
end

-- Tooltip: das aktuelle Angebot (Preis von gerade eben) ist ungewöhnlich billig
function AH.TooltipPriceHint(link, _, now)
    local key = AH.KeyFromLink(link)
    if not key then return nil end
    now = now or GetServerTime()
    local p, t = AH.PriceFor(key)
    if not p or not t or now - t > FRESH then return nil end
    local kind, pct = AH.OfferHint(key, p, math.floor(now / DAY))
    if kind ~= "cheap" then return nil end
    return "|cff40ff40" .. (L["Gerade ungewöhnlich billig: %s (%d %% unter dem üblichen Tiefstpreis)"]):format(AH.Money(p), math.abs(pct)) .. "|r"
end
