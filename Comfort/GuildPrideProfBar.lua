-- GuildPride: Berufsleisten – wie die Erfahrungsleiste, nur für Berufe
-- * Berufsleiste (profBar): Herstellungsberufe, Kochkunst und Erste Hilfe
-- * Sammelleiste (gatherBar): Kräuterkunde, Bergbau, Kürschnerei und Angeln
-- Beide sind eigenständig: eigener Schalter, eigene Position, eigener gezeigter Beruf.
-- Eine Leiste zeigt einen Beruf („Schneiderei 187/225“) und springt automatisch zu ihrem Beruf,
-- der gerade steigt. Rechtsklick-Menü: Beruf fest wählen, zurück auf automatisch, ausblenden.
-- Linksklick blättert, Ziehen verschiebt, der Tooltip zeigt alle Berufe der Leiste.
-- Nur lesen (GetProfessions bzw. GetSkillLineInfo), nichts Geschütztes.
-- Gespeichert je Leiste (Präfix profBar bzw. gatherBar): …Pos = { point, x, y },
-- …Line = zuletzt gestiegener bzw. geblätterter Beruf, …Fixed = fest gewählter Beruf (nil: automatisch)
local ADDON, ns = ...
local L = ns.L

local PB = {}
ns.ProfBar = PB

-- Hauptberufe (Herstellen, dann Sammeln) vor den Nebenberufen
local ORDER = { 164, 165, 171, 197, 202, 333, 186, 182, 393, 185, 129, 356 }
local RANK = {}
for i, line in ipairs(ORDER) do RANK[line] = i end
local GATHER = { [186] = true, [182] = true, [393] = true, [356] = true }

---------------------------------------------------------------------
-- Rechnen (rein, getestet)
---------------------------------------------------------------------
local function NameOf(line, p)
    if type(p.name) == "string" and p.name ~= "" then return p.name end
    local G = ns.CraftGuides
    local n = G and G.NAMES and G.NAMES[line]
    if not n then return nil end
    return ns.IS_GERMAN == false and n.en or n.de
end

-- profs = { [Fertigkeits-ID] = { skill, max, name } } → geordnete Liste { line, name, skill, max }
function PB.List(profs)
    local list = {}
    if type(profs) ~= "table" then return list end
    for line, p in pairs(profs) do
        local name = type(p) == "table" and NameOf(line, p)
        if name then
            list[#list + 1] = { line = line, name = name, skill = tonumber(p.skill) or 0, max = tonumber(p.max) or 0 }
        end
    end
    table.sort(list, function(a, b)
        local ra, rb = RANK[a.line] or 99, RANK[b.line] or 99
        if ra ~= rb then return ra < rb end
        return a.name < b.name
    end)
    return list
end

function PB.Text(e) return ("%s %d/%d"):format(e.name, e.skill or 0, e.max or 0) end

function PB.Value(e)
    local max = tonumber(e.max) or 0
    if max <= 0 then return 0 end
    return math.min(1, math.max(0, (tonumber(e.skill) or 0) / max))
end

-- Welcher Beruf ist gestiegen (oder neu gelernt)? Ohne alten Stand: keiner.
function PB.Changed(old, new)
    if type(old) ~= "table" or type(new) ~= "table" then return nil end
    local best
    for line, p in pairs(new) do
        local before = old[line]
        local now = tonumber(p.skill) or 0
        if (not before and now > 0) or (before and now > (tonumber(before.skill) or 0)) then
            if not best or (RANK[line] or 99) < (RANK[best] or 99) then best = line end
        end
    end
    return best
end

-- Eintrag des gewünschten Berufs, sonst der erste
function PB.Current(list, line)
    for _, e in ipairs(list) do if e.line == line then return e end end
    return list[1]
end

-- Gezeigter Beruf: der fest gewählte, sonst der zuletzt gestiegene (oder geblätterte)
function PB.Shown(list, fixed, auto)
    for _, e in ipairs(list) do if e.line == fixed then return e end end
    return PB.Current(list, auto)
end

function PB.Next(list, line)
    for i, e in ipairs(list) do
        if e.line == line then return (list[i + 1] or list[1]).line end
    end
    return list[1] and list[1].line
end

function PB.Wanted(on, list) return (on and #list > 0) and true or false end

-- Nur die Berufe einer Leiste: "gather" Sammelberufe und Angeln, "craft" alle anderen
function PB.Filter(profs, kind)
    local out = {}
    if type(profs) ~= "table" then return out end
    for line, p in pairs(profs) do
        if (kind == "gather") == (GATHER[line] == true) then out[line] = p end
    end
    return out
end

-- Die beiden Leisten: Schlüssel in GuildPrideDB, Farbe, Startplatz, Texte
PB.BARS = {
    craft = { kind = "craft", key = "profBar", pos = "profBarPos", line = "profBarLine", fixed = "profBarFixed",
              frame = "GuildPrideProfBar", color = { 0.85, 0.6, 0.15 }, y = -112, slash = "berufsleiste",
              title = "Berufsleiste" },
    gather = { kind = "gather", key = "gatherBar", pos = "gatherBarPos", line = "gatherBarLine", fixed = "gatherBarFixed",
               frame = "GuildPrideGatherBar", color = { 0.3, 0.72, 0.3 }, y = -132, slash = "sammelleiste",
               title = "Sammelleiste" },
}

---------------------------------------------------------------------
-- Spiel
---------------------------------------------------------------------
-- Stand der Berufe; Craft liest schon GetProfessions mit Rückfall auf GetSkillLineInfo
local function ReadProfs()
    local C = ns.Craft
    local profs = C and C.ReadProfessions and C.ReadProfessions()
    if type(profs) ~= "table" then return nil end
    local copy = {}
    for line, p in pairs(profs) do
        if type(p) == "table" and not ns.AnySecret(p.skill, p.max) then
            copy[line] = { skill = tonumber(p.skill) or 0, max = tonumber(p.max) or 0, name = p.name }
        end
    end
    return copy
end

local last   -- letzter Stand aller Berufe, um den gestiegenen zu finden
local BAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local MSG_OFF = {
    craft = L["Berufsleiste aus – wieder an mit /gp berufsleiste oder in den Einstellungen (Komfort)."],
    gather = L["Sammelleiste aus – wieder an mit /gp sammelleiste oder in den Einstellungen (Komfort)."],
}
local TITLE = { craft = L["Berufsleiste"], gather = L["Sammelleiste"] }

local function On(def) return type(GuildPrideDB) == "table" and GuildPrideDB[def.key] == true end
local function ListOf(def) return PB.List(PB.Filter(last, def.kind)) end
local function Shown(def, list)
    return PB.Shown(list or ListOf(def), GuildPrideDB[def.fixed], GuildPrideDB[def.line])
end

local function ShowTooltip(self)
    local def = self.def
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(TITLE[def.kind])
    local list = ListOf(def)
    local cur = Shown(def, list)
    for _, e in ipairs(list) do
        local c = (cur and e.line == cur.line) and 1 or 0.7
        GameTooltip:AddDoubleLine(e.name, ("%d/%d"):format(e.skill, e.max), c, c, c, c, c, c)
    end
    local fixed = GuildPrideDB[def.fixed]
    GameTooltip:AddLine((fixed and cur and cur.line == fixed) and L["Fest gewählt (Rechtsklick: automatisch)"]
        or L["Automatisch: springt zum Beruf, der gerade steigt"], 1, 0.82, 0, true)
    GameTooltip:AddLine(L["Klick: nächster Beruf · Ziehen verschiebt · Rechtsklick: Beruf wählen oder ausblenden"], 0.5, 0.8, 1, true)
    GameTooltip:Show()
end

local function HideBar(def)
    GuildPrideDB[def.key] = false
    if def.bar then def.bar:Hide() end
    ns.Print(MSG_OFF[def.kind])
end

-- Rechtsklick: Beruf fest wählen, automatisch oder ausblenden (ohne Menü-API: ausblenden)
local function ShowMenu(owner)
    local def = owner.def
    if not (MenuUtil and MenuUtil.CreateContextMenu) then HideBar(def); return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(TITLE[def.kind])
        root:CreateRadio(L["Automatisch (Beruf, der gerade steigt)"],
            function() return GuildPrideDB[def.fixed] == nil end,
            function() GuildPrideDB[def.fixed] = nil; PB.Refresh() end)
        for _, e in ipairs(ListOf(def)) do
            local line = e.line
            root:CreateRadio(e.name, function() return GuildPrideDB[def.fixed] == line end,
                function() GuildPrideDB[def.fixed] = line; PB.Refresh() end)
        end
        root:CreateDivider()
        root:CreateButton(L["Ausblenden"], function() HideBar(def) end)
    end)
end

local function BuildBar(def)
    if def.bar then return def.bar end
    local bar = CreateFrame("Frame", def.frame, UIParent, "BackdropTemplate")
    def.bar = bar
    bar.def = def
    bar:SetSize(280, 16)
    local p = GuildPrideDB[def.pos]
    if type(p) == "table" and p.point then bar:SetPoint(p.point, UIParent, p.point, p.x or 0, p.y or 0)
    else bar:SetPoint("TOP", UIParent, "TOP", 0, def.y) end
    bar:SetFrameStrata("LOW")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true); bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(self) self.moving = true; self:StartMoving() end)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint(1)
        GuildPrideDB[def.pos] = { point = point, x = x, y = y }
        -- OnMouseUp kommt nach dem Ziehen: dann nicht blättern
        C_Timer.After(0, function() self.moving = nil end)
    end)
    if bar.SetBackdrop then
        bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        local P = ns.Palette
        bar:SetBackdropColor(P.obsidian[1], P.obsidian[2], P.obsidian[3], 0.8); bar:SetBackdropBorderColor(P.gold[1], P.gold[2], P.gold[3], 0.9)
    end
    bar.fill = CreateFrame("StatusBar", nil, bar)
    bar.fill:SetPoint("TOPLEFT", 1, -1); bar.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    bar.fill:SetStatusBarTexture(BAR_TEX)
    bar.fill:SetStatusBarColor(def.color[1], def.color[2], def.color[3], 1)
    bar.fill:SetMinMaxValues(0, 1)
    bar.text = bar.fill:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    bar:SetScript("OnEnter", ShowTooltip)
    bar:SetScript("OnLeave", GameTooltip_Hide)
    bar:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            ShowMenu(self)
        elseif button == "LeftButton" and not self.moving then
            -- blättern; ist ein Beruf fest gewählt, wird der nächste fest gewählt
            local list = ListOf(def)
            local cur = Shown(def, list)
            local nextLine = PB.Next(list, cur and cur.line)
            if GuildPrideDB[def.fixed] then GuildPrideDB[def.fixed] = nextLine
            else GuildPrideDB[def.line] = nextLine end
            PB.Refresh()
            if self:IsMouseOver() then ShowTooltip(self) end
        end
    end)
    bar:Hide()
    return bar
end

local function Draw(def)
    local list = ListOf(def)
    if not PB.Wanted(On(def), list) then if def.bar then def.bar:Hide() end; return end
    local e = Shown(def, list)
    local bar = BuildBar(def)
    bar.fill:SetValue(PB.Value(e))
    bar.text:SetText(PB.Text(e))
    bar:Show()
end

-- Zeichnen; read: vorher neu lesen (und je Leiste zum gestiegenen Beruf springen)
function PB.Refresh(read)
    if type(GuildPrideDB) ~= "table" then return end
    if read or not last then
        local now = ReadProfs()
        if now then
            for _, def in pairs(PB.BARS) do
                local up = PB.Changed(last and PB.Filter(last, def.kind), PB.Filter(now, def.kind))
                if up then GuildPrideDB[def.line] = up end
            end
            last = now
        end
    end
    for _, def in pairs(PB.BARS) do Draw(def) end
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, "PLAYER_LOGIN", "SKILL_LINES_CHANGED")
ev:SetScript("OnEvent", function()
    -- SKILL_LINES_CHANGED kommt beim Aufstieg oft mehrfach: einmal je halbe Sekunde reicht
    ns.Debounce("profBar", 0.5, function() ns.Try(PB.Refresh, true) end)
end)

local SLASH = { berufsleiste = "craft", profbar = "craft", ["profession bar"] = "craft",
                sammelleiste = "gather", gatherbar = "gather", ["gathering bar"] = "gather" }
local MSG_ON = {
    craft = { L["Berufsleiste an (ziehen zum Verschieben)."], L["Berufsleiste an – sie erscheint, sobald du einen Beruf hast."],
              L["Berufsleiste aus."] },
    gather = { L["Sammelleiste an (ziehen zum Verschieben)."], L["Sammelleiste an – sie erscheint, sobald du einen Sammelberuf oder Angeln hast."],
               L["Sammelleiste aus."] },
}

local orig = SlashCmdList.GUILDPRIDE
SlashCmdList.GUILDPRIDE = function(arg)
    local cmd = strtrim(arg or ""):lower()
    local kind = SLASH[cmd]
    if kind then
        if type(GuildPrideDB) ~= "table" then return end
        local def = PB.BARS[kind]
        GuildPrideDB[def.key] = not On(def)
        PB.Refresh(true)
        local m = MSG_ON[kind]
        if not GuildPrideDB[def.key] then ns.Print(m[3])
        elseif def.bar and def.bar:IsShown() then ns.Print(m[1])
        else ns.Print(m[2]) end
    elseif orig then
        orig(arg)
    end
end
