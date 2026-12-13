-- GuildPride: Levelroute markiert auf der Flugkarte den Flugpunkt, zu dem die Route fliegen will
-- Öffnest du die Flugkarte eines Flugmeisters und der schnellste Weg zur nächsten Station der Levelroute führt
-- per Flug, bekommt der Zielflugpunkt einen goldenen pulsierenden Ring und die Beschriftung „Dein Ziel“; dazu steht
-- ein Hinweis im Chat. Geflogen wird nie automatisch: du klickst den Punkt selbst an.
-- Der Zielflugpunkt kommt aus dem Reiseweg (Quests/GuildPrideRouteGuide.lua, Reisezeit-Rechner), der Platz auf der
-- Flugkarte aus ns.Flight.SlotIDs (C_TaxiMap oder TaxiNodeName). Beide Flugkarten werden bedient: das neue Kartenfenster
-- (FlightMapFrame mit Pins) und das alte TaxiFrame mit TaxiButton1, 2 …. Schalter: routeTaxi.
local ADDON, ns = ...
local L = ns.L
local G = ns.RouteGuide
local X = {}
ns.RouteTaxi = X

function X.Wanted()
    return G and G.Wanted() and (type(GuildPrideDB) ~= "table" or GuildPrideDB.routeTaxi ~= false)
end

-- Zielflugpunkt der Route: ID und Name, oder nil
function X.Target()
    local info = G.Build(nil, nil)
    local g = info and info.focus and G.Guide(info.focus)
    local legs = g and g.travel and g.travel.res and g.travel.res.legs
    for _, leg in ipairs(legs or {}) do
        if leg.kind == "fly" and leg.to and leg.to.id then return leg.to.id, leg.to.name end
    end
end

-- Platz des Flugpunkts auf der offenen Flugkarte
function X.Slot(id)
    local F = ns.Flight
    if not (id and F and F.SlotIDs) then return nil end
    for slot, nid in pairs(F.SlotIDs()) do
        if nid == id then return slot end
    end
end

---------------------------------------------------------------------
-- Markierung
---------------------------------------------------------------------
local markers = setmetatable({}, { __mode = "k" })   -- Pin oder Knopf → unsere Markierung

local function Marker(parent)
    local m = markers[parent]
    if m then return m end
    m = CreateFrame("Frame", nil, parent)
    m:SetSize(60, 60)
    m:SetPoint("CENTER", parent, "CENTER")
    local level = parent.GetFrameLevel and parent:GetFrameLevel()
    m:SetFrameLevel((type(level) == "number" and level or 1) + 10)
    m:EnableMouse(false)
    m.ring = m:CreateTexture(nil, "OVERLAY")
    m.ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    m.ring:SetBlendMode("ADD")
    m.ring:SetSize(76, 76)
    m.ring:SetPoint("CENTER")
    m.ring:SetVertexColor(1, 0.82, 0.25)
    m.label = m:CreateFontString(nil, "OVERLAY", "GPFont_Normal")
    m.label:SetPoint("BOTTOM", m, "TOP", 0, 4)
    m.label:SetText(L["Dein Ziel"])
    m.label:SetTextColor(1, 0.85, 0.35)
    m.pulse = m:CreateAnimationGroup()
    if m.pulse.SetLooping then m.pulse:SetLooping("BOUNCE") end
    local a = m.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.7)
    markers[parent] = m
    return m
end

local function Show(parent)
    local m = Marker(parent)
    m:Show()
    if m.pulse.Play then m.pulse:Play() end
end

function X.HideAll()
    for _, m in pairs(markers) do
        if m.pulse and m.pulse.Stop then m.pulse:Stop() end
        m:Hide()
    end
end

-- Alles auf der offenen Flugkarte neu markieren; true, wenn etwas markiert wurde
function X.Mark(id, slot)
    X.HideAll()
    if not (id and slot) then return false end
    local done = false
    local fm = FlightMapFrame
    if fm and fm.EnumeratePinsByTemplate then
        for pin in fm:EnumeratePinsByTemplate("FlightMap_FlightPointPinTemplate") do
            local d = pin.taxiNodeData
            if type(d) == "table" and (d.slotIndex == slot or d.nodeID == id) then Show(pin); done = true end
        end
    end
    local legacy = _G["TaxiButton" .. slot]
    if type(legacy) == "table" and legacy.IsShown and legacy:IsShown() then Show(legacy); done = true end
    return done
end

local function Apply(announce)
    if not X.Wanted() then return end
    local id, name = X.Target()
    if not id then X.HideAll(); return end
    local slot = X.Slot(id)
    local shortName = ns.Flight and ns.Flight.ShortName and ns.Flight.ShortName(name) or name or "?"
    if not slot then
        X.HideAll()
        if announce then ns.Print((L["Levelroute: %s ist von diesem Flugmeister aus nicht zu erreichen."]):format(shortName)) end
        return
    end
    local marked = X.Mark(id, slot)
    if announce then
        ns.Print((L["Levelroute: Wähle auf der Flugkarte %s (goldener Ring)."]):format(shortName))
    end
    return marked
end
X.Apply = Apply

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "TAXIMAP_OPENED", "TAXIMAP_CLOSED")
ev:SetScript("OnEvent", function(_, event)
    if event == "TAXIMAP_CLOSED" then X.HideAll(); return end
    -- die Flugkarte legt ihre Punkte im selben Ereignis an: danach markieren, später noch einmal (Pins werden neu gebaut)
    C_Timer.After(0, function() ns.Try(Apply, true) end)
    C_Timer.After(0.6, function() ns.Try(Apply, false) end)
end)
