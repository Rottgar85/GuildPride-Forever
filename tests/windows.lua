-- GuildPride-Fenstertest: lua5.1 tests/windows.lua (aus dem Hauptordner, eigener Lauf)
-- Lädt alle Dateien der .toc, startet das Addon und öffnet jeden Reiter und jedes Fenster einmal.
-- Findet vertippte Namen, fehlende Felder und falsche Ladereihenfolge – nicht, wie es aussieht.
package.path = "./tests/?.lua;" .. package.path
local W = require("wow")
local ns = W.ns

---------------------------------------------------------------------
-- Fenster-Nachbau: merkt sich Größe, Text, Haken und Sichtbarkeit. Unbekannte Methoden
-- (beginnen mit einem Tätigkeitswort) tun nichts, unbekannte Felder sind nil wie im Spiel.
---------------------------------------------------------------------
local Widget = {}
local widgets = {}
local VERBS = {}
for v in ("Set Get Is Enable Disable Register Unregister Clear Start Stop Add Remove Play Highlight Insert Lock Unlock Raise Lower "
    .. "Create Hook Has Can Use Update Show Hide Toggle Click Desaturate Reset Release Acquire Adjust Apply Refresh Initialize "
    .. "Open Close Enum Num Propagate Execute Wrap Assign Trigger Append Copy Finish Restart Pause"):gmatch("%a+") do VERBS[v] = true end
local mt = { __index = Widget }   -- wie im Spiel: __index ist eine Tabelle
setmetatable(Widget, { __index = function(_, k)
    if type(k) == "string" and VERBS[k:match("^%u%l+") or ""] then return function() end end
end })
local function New(parent, name)
    local w = setmetatable({ scripts = {}, events = {}, _shown = true, _w = 100, _h = 20, _parent = parent, _name = name }, mt)
    widgets[#widgets + 1] = w
    if type(name) == "string" then _G[name] = w end
    return w
end
local function Run(w, script, ...)
    local fn = w.scripts[script]
    if fn then fn(w, ...) end
end
function Widget:SetScript(k, fn) self.scripts[k] = fn end
function Widget:GetScript(k) return self.scripts[k] end
function Widget:HasScript() return true end
function Widget:HookScript(k, fn)
    local old = self.scripts[k]
    self.scripts[k] = old and function(...) old(...); fn(...) end or fn
end
function Widget:RegisterEvent(e) self.events[e] = true end
function Widget:UnregisterEvent(e) self.events[e] = nil end
function Widget:CreateTexture() return New(self) end
Widget.CreateFontString, Widget.CreateMaskTexture, Widget.CreateLine = Widget.CreateTexture, Widget.CreateTexture, Widget.CreateTexture
function Widget:CreateAnimationGroup() return New(self) end
Widget.CreateAnimation = Widget.CreateAnimationGroup
function Widget:Show() if not self._shown then self._shown = true; Run(self, "OnShow") end end
function Widget:Hide() if self._shown then self._shown = false; Run(self, "OnHide") end end
function Widget:SetShown(v) if v then self:Show() else self:Hide() end end
function Widget:IsShown() return self._shown end
function Widget:IsVisible() return self._shown end
function Widget:SetSize(w, h) self._w, self._h = w, h end
function Widget:SetWidth(w) self._w = w end
function Widget:SetHeight(h) self._h = h end
function Widget:GetSize() return self._w, self._h end
function Widget:GetWidth() return self._w end
function Widget:GetHeight() return self._h end
for _, k in ipairs({ "GetStringWidth", "GetUnboundedStringWidth", "GetTextWidth" }) do
    Widget[k] = function(self) return #tostring(self._text or "") * 6 end
end
for _, k in ipairs({ "GetStringHeight", "GetLineHeight", "GetTextHeight", "GetNumLines" }) do Widget[k] = function() return 12 end end
for k, v in pairs({ GetLeft = 0, GetBottom = 0, GetRight = 800, GetTop = 600, GetFrameLevel = 1, GetAlpha = 1, GetScale = 1,
    GetEffectiveScale = 1, GetVerticalScroll = 0, GetVerticalScrollRange = 0, GetHorizontalScroll = 0, GetValue = 0,
    GetCursorPosition = 0, GetNumLetters = 0, GetNumPoints = 1, GetNumMessages = 0, GetSpacing = 0, GetZoom = 0, GetID = 1 }) do
    Widget[k] = function() return v end
end
function Widget:SetText(t) self._text = t end
function Widget:SetFormattedText(f, ...) self._text = f:format(...) end
function Widget:GetText() return self._text or "" end
function Widget:SetChecked(v) self._checked = v and true or false end
function Widget:GetChecked() return self._checked or false end
function Widget:SetEnabled(v) self._disabled = not v end
function Widget:IsEnabled() return not self._disabled end
function Widget:GetParent() return self._parent end
function Widget:SetParent(p) self._parent = p end
function Widget:GetName() return self._name end
function Widget:GetObjectType() return "Frame" end
function Widget:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Widget:GetCenter() return 400, 300 end
function Widget:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function Widget:GetTextColor() return 1, 1, 1, 1 end
Widget.GetVertexColor, Widget.GetShadowColor, Widget.GetBackdropColor = Widget.GetTextColor, Widget.GetTextColor, Widget.GetTextColor
function Widget:GetFontString() self._fs = self._fs or New(self); return self._fs end
for _, k in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture", "GetCheckedTexture",
    "GetStatusBarTexture", "GetThumbTexture" }) do
    Widget[k] = function(self) local f = "_" .. k; local t = rawget(self, f); if not t then t = New(self); self[f] = t end; return t end
end
for _, k in ipairs({ "ScrollToBottom", "ScrollToTop", "ScrollUp", "ScrollDown" }) do Widget[k] = function() end end
function Widget:SetScrollChild(c) self._child = c end
function Widget:GetScrollChild() return self._child end
function Widget:GetAttribute(k) return self._attr and self._attr[k] end
function Widget:SetAttribute(k, v) self._attr = self._attr or {}; self._attr[k] = v end

function CreateFrame(_, name, parent, template)
    local w = New(parent, type(name) == "string" and name or nil)
    -- Teile, die Blizzards Vorlagen mitbringen
    if type(template) == "string" then
        if template:find("ScrollFrame") then w.ScrollBar = New(w) end
        if template:find("BasicFrame") then w.CloseButton = New(w) end
        if template:find("Slider") then w.Low, w.High, w.Text = New(w), New(w), New(w) end
        if template:find("CheckButton") then w.text, w.Text = New(w), New(w) end
    end
    return w
end
function CreateFont(name) return New(nil, name) end
for _, k in ipairs({ "UIParent", "Minimap", "GameTooltip", "ItemRefTooltip", "WorldMapFrame", "DEFAULT_CHAT_FRAME", "ChatFrame1", "WorldFrame",
    "CharacterFrame", "PaperDollFrame", "CharacterModelFrame", "CharacterModelScene" }) do
    New(nil, k)
end
GameTooltip.NumLines = function() return 0 end
WorldMapFrame._shown = false
CreateFromMixins = function(...)
    local t = {}
    for i = 1, select("#", ...) do for k, v in pairs((select(i, ...)) or {}) do t[k] = v end end
    return t
end
MapCanvasPinMixin, MapCanvasDataProviderMixin = {}, {}

-- Globale: GROSS_GESCHRIEBEN ist ein Text (Blizzards Textbausteine) oder eine Zahl, sonst das
-- Alles-Objekt aus wow.lua; gespeicherte Daten und Addons, die es hier nicht gibt, sind nil
local oldIndex = getmetatable(_G).__index
local NONE = { GuildPrideRaresDB = true, ScalesDB = true, ScalesCharDB = true, LibStub = true, AuctionFrame = true, AuctionHouseFrame = true, ProfessionsFrame = true, TradeSkillFrame = true,
    MerchantFrame = true, MailFrame = true, BankFrame = true, LFGBrowseFrame = true, LFGParentFrame = true, TaxiFrame = true, FlightMapFrame = true, ElvUI = true, Bagnon = true,
    Baganator = true, WorldMapFrame = true, BattlefieldMapFrame = true, CommunitiesFrame = true, GuildFrame = true, FriendsFrame = true, CUSTOM_CLASS_COLORS = true,
    C_AddOnProfiler = true, ChatFrameUtil = true, TooltipDataProcessor = true, GetColoredName = true }
-- gibt es in WoW Forever nicht mehr (siehe tests/wow.lua)
for n in ("GetItemInfo GetItemInfoInstant GetItemIcon GetItemCount GetItemQualityColor GetSpellInfo GetSpellTexture GetSpellLink "
    .. "IsAddOnLoaded LoadAddOn GetAddOnMetadata GetNumAddOns GetAddOnInfo UnitBuff UnitAura UnitDebuff GetMerchantItemInfo "
    .. "GetContainerItemInfo GetContainerItemLink UseContainerItem PickupContainerItem GetCoinTextureString GetQuestLogTitle "
    .. "SendAddonMessage GetNumTradeSkills GetTradeSkillInfo IsUsableSpell GetSpellCooldown GetItemCooldown IsEquippedItem "
    .. "GetCurrencyInfo GuildRoster InviteUnit GetNumFriends GetTrackingTexture GetFactionInfo GetWatchedFactionInfo"):gmatch("%a+") do NONE[n] = true; rawset(_G, n, nil) end
setmetatable(_G, { __index = function(t, k)
    if NONE[k] or (type(k) == "string" and k:find("^ContainerFrame")) then return nil end
    if type(k) == "string" and k:match("^%u[%u%d_]+$") then
        if k:find("^NUM_") or k:find("^MAX_") or k:find("^LE_") or k:find("_MAX") then return 1 end
        return k
    end
    return oldIndex(t, k)
end })

-- Zahlen und Texte, mit denen das Addon gleich rechnet
GetScreenWidth, GetScreenHeight = function() return 1920 end, function() return 1080 end
GetCursorPosition = function() return 0, 0 end
GetLocale = function() return "deDE" end
UnitLevel, UnitHealth, GetMoney = function() return 60 end, function() return 1 end, function() return 12345 end
GetNumGroupMembers = function() return 0 end
GetNumSkillLines, GetNumFriends, GetNumQuestLogEntries = function() return 0 end, function() return 0 end, function() return 0 end
UnitClass = function() return "Krieger", "WARRIOR", 1 end
UnitRace = function() return "Mensch", "Human", 1 end
UnitGUID = function() return "Player-1-0000001" end
UnitPosition = function() return nil end
IsInInstance = function() return false, "none" end
GetAddOnMetadata = function(_, k) return k == "Version" and "9.9.9" or nil end
C_AddOns.GetAddOnMetadata = GetAddOnMetadata
C_AddOns.GetNumAddOns = function() return 0 end
GetNumAddOns = C_AddOns.GetNumAddOns
GetGuildRosterMOTD = function() return "Hallo" end
GetGuildInfoText = function() return "" end
GetChannelName = function() return 0 end
GetCVar, GetCVarBool = function() return "0" end, function() return false end
C_Map = { GetBestMapForUnit = function() return 1429 end, GetMapInfo = function(id) return { mapID = id, name = "Karte", mapType = 3, parentMapID = 0 } end,
    GetPlayerMapPosition = function() return nil end, GetMapWorldSize = function() return 1000, 1000 end,
    GetMapChildrenInfo = function() return {} end }
C_Texture = { GetAtlasInfo = function() return nil end }
C_QuestLog = { GetNumQuestLogEntries = function() return 0 end, GetInfo = function() return nil end }
C_FriendList = { GetNumFriends = function() return 0 end }
C_Timer.NewTimer = function() return { Cancel = function() end } end
C_Timer.NewTicker = C_Timer.NewTimer
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end })
CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, 1, 0, 1 } end })
ChatTypeInfo = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
SOUNDKIT = setmetatable({}, { __index = function() return 1 end })
Enum = setmetatable({}, { __index = function(t, k)
    local e = setmetatable({}, { __index = function() return 0 end }); rawset(t, k, e); return e
end })
hooksecurefunc = function() end
GetGuildRosterLastOnline = function() return 0, 0, 1, 2 end
GetNumTalentTabs, GetNumTalents, GetNumSpecializations = function() return 0 end, function() return 0 end, function() return 0 end
C_SpecializationInfo = { GetSpecialization = function() return nil end }
for _, k in ipairs({ "UnitStat", "UnitArmor", "UnitAttackPower", "UnitRangedAttackPower", "UnitResistance", "UnitDefense", "UnitDamage", "UnitAttackSpeed",
    "GetCombatRating", "GetCombatRatingBonus", "GetSpellBonusDamage", "GetSpellBonusHealing", "GetCritChance", "GetRangedCritChance", "GetSpellCritChance",
    "GetHitModifier", "GetSpellHitModifier", "GetDodgeChance", "GetParryChance", "GetBlockChance", "GetManaRegen", "GetHaste", "GetMeleeHaste",
    "GetMasteryEffect", "GetVersatilityBonus", "GetExpertise", "GetShieldBlock", "UnitHealthMax", "UnitPowerMax", "UnitSpellHaste" }) do
    _G[k] = function() return 1, 1, 0, 0 end
end
GetSpecialization, GetPrimaryTalentTree = function() return nil end, function() return nil end
W.roster = { { "Tester", 1 }, { "Gm", 0 }, { "Anna", 3, 20, false } }

---------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------
local failed, passed = 0, 0
local function guard(name, fn)
    local n = 0
    debug.sethook(function() n = n + 1; if n > 100 then error("Endlosschleife") end end, "", 1000000)
    local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
    debug.sethook()
    if ok then passed = passed + 1; return true end
    failed = failed + 1
    print("FEHLER " .. name .. ": " .. tostring(err):sub(1, 900))
end
geterrorhandler = function() return function(e) error(e, 0) end end
seterrorhandler = function() end

local files = 0
for line in io.lines("GuildPrideForever.toc") do
    local path = line:gsub("\r", ""):gsub("\\", "/")
    if path:match("%.lua$") and not path:find("^#") then
        files = files + 1
        guard("laden " .. path, function() assert(loadfile(path))("GuildPrideForever", ns) end)
    end
end
ns.Print = function() end

local function Fire(event, ...)
    local list = {}
    for _, w in ipairs(widgets) do if w.events[event] and w.scripts.OnEvent then list[#list + 1] = w end end
    for i, w in ipairs(list) do
        local args = { ... }
        guard(event .. " #" .. i, function() w.scripts.OnEvent(w, event, unpack(args)) end)
    end
end
Fire("ADDON_LOADED", "GuildPrideForever")
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD", true, false)
Fire("GUILD_ROSTER_UPDATE")

-- Fenster; fehlt eines, ist das ein Fehler
local function call(name, ...)
    local args, n = { ... }, select("#", ...)
    guard(name, function()
        local f = ns
        for part in name:gmatch("[^.]+") do f = type(f) == "table" and f[part] or nil end
        if type(f) ~= "function" then error("fehlt: ns." .. name, 0) end
        f(unpack(args, 1, n))
    end)
end

call("ToggleUI")
guard("Einstellungen: das Wichtige zuerst, Rest auf Wunsch, jeder Abschnitt vertreten", function()
    local list = ns.SettingOptions
    local all0 = list
    list = {}
    for _, o in ipairs(all0) do if not o.show or o.show() then list[#list + 1] = o end end   -- gerade zutreffende
    local function Count(rows) local n = 0; for _, o in ipairs(rows) do if o.key then n = n + 1 end end return n end
    local total = Count(list)
    local rows, more, hidden = ns.SettingsRows(list, false, {})
    assert(Count(rows) + hidden == total, "nichts geht verloren")
    assert(Count(rows) >= 15 and Count(rows) <= total / 2, "Kurzansicht: " .. Count(rows) .. " von " .. total)
    local heads, sum = 0, 0
    for i, o in ipairs(rows) do
        if o.header then
            heads = heads + 1
            assert(rows[i + 1] and rows[i + 1].key, "leerer Abschnitt " .. o.header)
            sum = sum + (more[o] or 0)
        end
    end
    local all = 0
    for _, o in ipairs(list) do if o.header then all = all + 1 end end
    assert(heads == all and sum == hidden, "Abschnitte und Zähler")
    -- Was eigene Daten teilt, ist immer sichtbar
    local vis = {}
    for _, o in ipairs(rows) do if o.key then vis[o.key] = true end end
    for _, k in ipairs({ "shareMilestones", "raidReady", "cooldownShare", "guildQuests", "questShare", "usageShare", "errorShare", "mapShare", "discordBridge", "ausweisAuto" }) do
        assert(vis[k], k .. " muss sichtbar sein")
    end
    -- Ein Abschnitt aufgeklappt, alles aufgeklappt
    local head
    for _, o in ipairs(list) do if o.header and (more[o] or 0) > 0 then head = o; break end end
    local open, openMore, openHidden = ns.SettingsRows(list, false, { [head] = true })
    assert(Count(open) == Count(rows) + more[head] and openHidden == hidden - more[head] and not openMore[head], "ein Abschnitt")
    local full, _, none = ns.SettingsRows(list, true, {})
    assert(#full == #list and none == 0, "alles")
    for i, o in ipairs(full) do assert(o == list[i], "Reihenfolge") end
    -- Fenster: verborgene Schalter sind weg, die Suche findet sie trotzdem
    GuildPrideDB.settingsAll = nil
    ns.OpenTab(ns.SettingsPage)
    local lost
    for _, o in ipairs(list) do if o.key and not vis[o.key] then lost = o; break end end
    assert(lost and not lost.cb:IsShown() and not lost.fs:IsShown(), "verborgen")
    ns.ShowSetting(lost)
    assert(lost.cb:IsShown() and lost.fs:IsShown(), "über die Suche sichtbar")
    ns.SettingsShowAll(true); assert(GuildPrideDB.settingsAll == true)
    for _, o in ipairs(list) do assert(o.fs:IsShown(), "alle sichtbar") end
    GuildPrideDB.testerId = "g1"; ns.SettingsShowAll(false)
    for _, o in ipairs(all0) do if o.key == "testFeatures" then assert(o.cb:IsShown(), "Tester sehen ihren Schalter") end end
    GuildPrideDB.testerId = nil
    ns.SettingsShowAll(false); assert(not GuildPrideDB.settingsAll and not lost.cb:IsShown(), "wieder kurz")
end)
guard("Scales: Schalter stehen unter Komfort, schreiben in ScalesDB, Optionen führen in die Einstellungen", function()
    local oldDB = ScalesDB
    ScalesDB = { tooltip = true, bagArrows = true, bagDown = true, bagOther = true, withCharacter = false }
    local head, found = nil, {}
    for _, o in ipairs(ns.SettingOptions) do
        if o.header then head = o.header end
        if o.key and o.key:find("^scales") then found[o.key] = o; assert(head == ns.L["Komfort"], o.key .. " unter Komfort") end
    end
    for _, k in ipairs({ "scalesTooltip", "scalesArrows", "scalesDown", "scalesOther", "scalesCharButton", "scalesWithChar" }) do
        assert(found[k], "Schalter fehlt: " .. k)
    end
    assert(ns.OptGet(found.scalesTooltip) == true and ns.OptGet(found.scalesWithChar) == false, "liest ScalesDB")
    ns.OptSet(found.scalesTooltip, false); assert(ScalesDB.tooltip == false, "schreibt ScalesDB")
    ns.OptSet(found.scalesCharButton, false); assert(ScalesDB.charButtonHide == true, "Knopf aus = charButtonHide")
    assert(GuildPrideDB.scalesTooltip == nil, "nichts doppelt in GuildPrideDB")
    ScalesDB = nil
    assert(ns.OptGet(found.scalesTooltip) == false, "ohne ScalesDB kein Absturz")
    ScalesDB = oldDB
    assert(rawget(_G, "ScalesOptionsFrame") == nil, "kein eigenes Optionsfenster mehr")
    ns.Scales.Options.Toggle()
    assert(ns.CurrentTabKey() == "90", "Scales-Optionen öffnen die GuildPride-Einstellungen")
end)
guard("Handwerk: Fenster „Rezepte für Händlergunst“ geht auf, wechselt den Beruf, sucht", function()
    local F = ns.CraftFavor
    F.Open()
    local win = _G.GuildPrideCraftFavor
    assert(win and win:IsShown(), "Fenster offen")
    assert(#win.profs == #F.ORDER, "ein Knopf je Beruf")
    win.profs[2].scripts.OnClick(win.profs[2])
    assert(win.line == F.ORDER[2], "Beruf gewechselt")
    win.search:SetText("zzz"); win.search.scripts.OnTextChanged(win.search)
    assert(#win.list == 3, "Suche ohne Treffer: Händler, Summe, Hinweis")
    win.search:SetText(""); win.search.scripts.OnTextChanged(win.search)
    win.rows[3].scripts.OnEnter(win.rows[3])
    F.Open()
    assert(not win:IsShown(), "zweiter Klick schließt")
end)
guard("Einstellungen: nach der Suche ist nichts mehr ausgegraut, auch zugeklappte Zeilen nicht", function()
    local box = ns.SettingsSearchBox
    assert(box and box.scripts.OnTextChanged, "Suchfeld fehlt")
    for _, o in ipairs(ns.SettingOptions) do
        if o.fs then o.fs.SetAlpha = function(self, a) self._a = a end end
        if o.cb then o.cb.SetAlpha = function(self, a) self._a = a end end
    end
    box:SetText("zzz kein treffer"); box.scripts.OnTextChanged(box)
    box:SetText(""); box.scripts.OnTextChanged(box)
    for _, o in ipairs(ns.SettingOptions) do
        assert((o.fs._a or 1) == 1, "ausgegraut: " .. tostring(o.key or o.header))
        if o.cb then assert((o.cb._a or 1) == 1, "Haken ausgegraut: " .. o.key) end
    end
    -- ein Schalter, unter dem (alt) Daten liegen, zeigt keinen Haken und stürzt nicht ab
    local opt = { key = "zzTabelle" }
    GuildPrideDB.zzTabelle = { 1 }
    assert(ns.OptGet(opt) == false, "Tabelle ist kein Haken")
    GuildPrideDB.zzTabelle = true; assert(ns.OptGet(opt) == true)
    GuildPrideDB.zzTabelle = nil
end)
guard("Aufgeräumt: wenige Einstellungs-Abschnitte, Seitenleiste ohne Unterseiten, Seltenes unter „Mehr“", function()
    local L = ns.L
    local heads = {}
    for _, o in ipairs(ns.SettingOptions) do
        if o.header then heads[#heads + 1] = o.header end
        assert(o.key ~= "compactMenu", "Schalter „Kompaktes Menü“ gibt es nicht mehr")
    end
    assert(table.concat(heads, ",") == table.concat({ L["Allgemein"], L["Hinweise"], L["Gilde"], L["Komfort"], L["Handwerk"], L["Auktionshaus"] }, ","),
        "Abschnitte: " .. table.concat(heads, ","))
    -- Seitenleiste: jeder Eintrag ist genau eine Seite, die seltenen stehen unter „Mehr“
    local side = {}
    for _, t in ipairs(ns.MenuTabs()) do side[t.key] = true end
    for _, k in ipairs({ "10", "20", "30", "40", "70", "75" }) do assert(side[k], "in der Seitenleiste: " .. k) end
    for _, k in ipairs({ "45", "50", "57", "58", "60", "65", "85" }) do assert(not side[k], "nicht in der Seitenleiste: " .. k) end
    local more = ns.MoreKeys()
    assert(table.concat(more, ",") == "45,50,57,58,60,65", "Kacheln unter Mehr: " .. table.concat(more, ","))
    -- Kachel öffnet die Seite, zurück geht es zu „Mehr“
    local byKey = {}
    for id, t in pairs(ns.UIParts.tabs) do byKey[t.key] = id end
    ns.OpenTab({ tabId = byKey["45"] })
    assert(ns.CurrentTabKey() == "45", "Wünsche offen")
    assert(ns.UIParts.moreBack:IsShown(), "Zurück-Knopf sichtbar")
    ns.UIParts.moreBack.scripts.OnClick(ns.UIParts.moreBack)
    assert(ns.CurrentTabKey() == "75", "zurück auf Mehr")
    assert(not ns.UIParts.moreBack:IsShown(), "auf Mehr selbst kein Zurück-Knopf")
    ns.OpenTab({ tabId = byKey["30"] })
    assert(not ns.UIParts.moreBack:IsShown(), "Events ohne Zurück-Knopf")
    -- alle Kacheln ausgeblendet: „Mehr“ verschwindet
    local old = GuildPrideDB.menu
    GuildPrideDB.menu = {}
    for _, k in ipairs(more) do GuildPrideDB.menu[k] = { hide = true } end
    assert(ns.TabHidden(ns.UIParts.tabs[byKey["75"]]), "leeres Mehr ist weg")
    GuildPrideDB.menu = old
    ns.MenuChanged()
end)
guard("Stufen: bei Light verschwindet alles andere aus Menüs, Einstellungen, Suche und Befehlen", function()
    local oldPreset = GuildPrideDB.preset
    local L = ns.L
    local function eq(a, b, m) assert(a == b, (m or "Stufen") .. ": " .. tostring(a) .. " statt " .. tostring(b)) end
    local function Headers()
        local t = {}
        local rows = ns.SettingsRows(ns.SettingOptions or {}, true, {})
        for _, o in ipairs(rows) do if o.header then t[o.header] = true elseif o.key then t[o.key] = true end end
        return t
    end
    GuildPrideDB.preset = "light"
    eq(ns.Tier(), "light"); eq(ns.TierAllows("solo"), false); eq(ns.TierAllows("max"), false); eq(ns.TierAllows(nil), true)
    eq(ns.TIER_TABS["55"], "solo", "Handwerk-Reiter")
    eq((ns.TierCommandOK("handwerk")), false); eq((ns.TierCommandOK("ah")), false); eq((ns.TierCommandOK("dkp")), true)
    local h = Headers()
    eq(h[L["Handwerk"]], nil); eq(h[L["Auktionshaus"]], nil); eq(h[L["Reisen"]], nil); eq(h[L["Komfort"]], nil)
    eq(h[L["Buffs & Erholung"]], nil); eq(h.craftCard, nil); eq(h.ahTooltip, nil)
    eq(h[L["Gilde"]], true, "Gilde bleibt"); eq(h.raidReady, true)
    local opt
    for _, o in ipairs(ns.SettingOptions or {}) do if o.key == "craftCard" then opt = o end end
    eq(ns.SettingVisible(opt), false)
    local craftTab
    for _, t in pairs(ns.UIParts.tabs) do if t.key == "55" then craftTab = t end end
    eq(craftTab ~= nil, true); eq(ns.TabHidden(craftTab), true, "Handwerk-Reiter weg")
    ns.OpenTab(ns.SettingsPage); ns.SettingsShowAll(true)
    eq(opt.cb:IsShown(), false, "Schalter im Fenster weg"); ns.SettingsShowAll(false)
    ns.ShowTierChoice()
    for _, r in ipairs(ns.Search.Find("handwerk")) do eq(r.kind == "command" and r.text:find("/gp handwerk", 1, true) ~= nil, false, "kein Handwerk in der Suche") end
    GuildPrideDB.autoRepair = true
    ns.ApplyPreset("light")
    eq(GuildPrideDB.autoRepair, false, "Komfort läuft bei Light nicht unsichtbar weiter")
    GuildPrideDB.preset = "medium"
    h = Headers()
    eq(h[L["Handwerk"]], true); eq(h[L["Auktionshaus"]], nil, "Auktionshaus erst bei Max"); eq((ns.TierCommandOK("handwerk")), true)
    GuildPrideDB.preset = nil
    eq(ns.Tier(), "max", "ohne Wahl: alles wie bisher"); eq(Headers()[L["Auktionshaus"]], true)
    eq(ns.TabHidden(craftTab), false, "ohne Wahl wieder da")
    GuildPrideDB.preset = oldPreset
end)
local tabs, seen = 0, {}
for id = 1, 40 do
    guard("Reiter " .. id, function()
        ns.OpenTab({ tabId = id })
        local key = ns.CurrentTabKey()
        if key and not seen[key] then seen[key] = true; tabs = tabs + 1 end
        ns.RefreshUI()
    end)
end
call("ShowIntro"); call("ShowIntro", true); call("ShowSetup"); call("ShowNews")
call("ShowCopy", "Titel", "Text")
call("QoL.ToggleMenu"); call("QoL.ToggleMenu")   -- /gp qol: auf und wieder zu
call("Planner.Toggle"); call("Planner.Toggle"); call("BagClean.Toggle"); call("BagClean.Toggle"); call("Supplies.DungeonCheck", true)
call("QuestBook.ShowView", "route"); call("LevelRoute.ShowNext"); call("QuestBook.ShowView", "todo")
guard("Questbuch: Kacheln zeigen, Tooltip, Kette öffnen, Haken, Zettel", function()
    local B = ns.QuestBook
    local function Tiles()
        local out = {}
        for _, w in ipairs(widgets) do if rawget(w, "pinIcon") and rawget(w, "item") then out[#out + 1] = w end end
        return out
    end
    local zone, chain
    for _, z in ipairs(B.Zones(B.Me())) do
        for _, c in ipairs(z.chains) do if not zone and #c.ids > 1 then zone, chain = z.file, c end end
    end
    if not zone then error("keine Kette in den Daten", 0) end
    B.ShowView(zone)
    local tiles = Tiles()
    if #tiles == 0 then error("keine Kacheln", 0) end
    local open
    for _, t in ipairs(tiles) do
        Run(t, "OnEnter"); Run(t, "OnLeave")
        Run(t.pin, "OnEnter"); Run(t.pin, "OnClick"); Run(t.pin, "OnClick")
        if t.item.t == "chain" and t.item.c.key == chain.key then open = t end
    end
    if not open then error("Kachel der ersten Kette fehlt", 0) end
    Run(open, "OnClick")
    tiles = Tiles()
    if #tiles == 0 or tiles[1].item.t ~= "quest" or tiles[1].item.id ~= chain.ids[1] then error("Kette öffnet nicht", 0) end
    local was = B.Done(chain.ids[1])
    Run(tiles[1], "OnEnter")
    Run(tiles[1].hit, "OnClick")
    if not was and not B.Done(chain.ids[1]) then error("Haken wirkt nicht", 0) end
    Run(tiles[1].hit, "OnClick")
    for _, f in ipairs({ { "only", "open" }, { "only", "dungeon" }, { "only" }, { "sort", "xp" }, { "sort", "name" }, { "sort" } }) do B.SetFilter(f[1], f[2]) end
    B.SetSearch("die")
    tiles = Tiles()
    if #tiles == 0 or not tiles[1].item.hit then error("Suche zeigt nichts", 0) end
    for _, t in ipairs(tiles) do
        Run(t, "OnEnter")
        for _, b in ipairs(t.icons) do Run(b, "OnEnter"); Run(b, "OnLeave") end
    end
    B.SetSearch("gibtesnicht")
    if #Tiles() ~= 0 then error("Treffer ohne Grund", 0) end
    B.ShowView("overview"); B.ShowView("todo")
end)
call("Travel.Toggle", true, "storm"); call("Travel.Toggle"); call("Travel.OpenToMap", 1436, 0.5, 0.5, "Test"); call("Travel.Toggle", false)
call("ToggleBackupWindow"); call("BugReport"); call("ErrorReport")
call("ErrorShare.Toggle"); call("ErrorShare.Refresh")
call("ToggleApps"); call("ShowCreateDialog"); call("ShowPollDialog")
call("Players.Toggle"); call("Transit.UpdateWindow")
call("Zettel.OpenWriter"); call("Zettel.UpdateMinimap")
call("QuestHelp.OpenLog"); call("QuestHelp.OpenTurnIn"); call("QuestHelp.PaintReward"); call("NextLevel.Open", 20); call("Twinks.Open")
call("Ready.Open"); call("GuildQuests.Open"); call("BossNotes.Open"); call("Stock.Open"); call("EventStats.Open")
call("Loot.Open"); call("Album.Open"); call("Cooldowns.Open"); call("Mentor.Open"); call("Quiz.Open"); call("Search.Open", "hand")
for _, p in ipairs({ "guild", "raid", "all", "light", "medium", "max" }) do call("ApplyPreset", p) end
call("ApplyReadable")
call("Search.Help"); call("Usage.Open"); call("Usage.Choose", true); call("Usage.HookWindows"); call("Hunt.Open"); call("ShowCreateDialog")
call("Dungeons.Open"); call("Dungeons.Open", "dm"); call("Dungeons.ToggleMap"); call("Dungeons.ToggleMap")
call("Dungeons.Filter", "MAGE", "head"); call("Dungeons.Filter", nil, "trinket"); call("Dungeons.Filter")
call("Dungeons.OpenUpgrades"); call("Upgrades.PrintList"); call("Upgrades.Invalidate"); call("Dungeons.Open", "dm")
call("RoleCheck.Open"); call("RoleCheck.Refresh"); call("RoleCheck.Toggle"); call("RoleCheck.Open", { name = "Die Todesminen", min = 16, max = 21 })
call("Review.Open"); call("Review.Open", "all"); call("Review.Open", 2025); call("Review.Refresh"); call("Goals.Presets")
call("Rep.Open"); call("Rep.Open", 72); call("Rep.Refresh"); call("Rep.Command", "sturm"); call("Rep.Open", nil, false)
call("Travel.OpenToDungeon", "brd"); call("Travel.OpenToDungeon", "ony"); call("Travel.Toggle", false)
call("EventStats.Open", "members"); call("EventStats.Refresh"); call("EventStats.Export"); call("EventStats.Open", "overview")
call("CraftGaps.Open"); call("CraftGaps.Refresh"); ns.IsDev = function() return true end
call("Tester.Open"); call("Tester.Refresh"); call("DevTest.Open"); call("DevTest.Refresh"); call("ErrorShare.Toggle")
call("DiagReport")
-- Profile, Dashboard, serverweite Handwerksanfrage
call("Profiles.Confirm"); call("Profiles.Confirm", "raider"); call("Profiles.Preview", "leader")
call("Profiles.Apply", "crafter"); call("Profiles.Undo"); call("Profiles.Confirm", "handwerker")
guard("Dashboard: Kacheln der Übersicht klickbar, aus wie früher", function()
    local page = ns.OverviewPage
    assert(page and page.tiles and page.tiles[3], "Übersicht ohne Kacheln")
    ns.OpenTab(page); page:Refresh()
    assert(ns.Dashboard.Info(page.tiles[1]), "Dashboard an: Kachel 1 klickbar")
    local old = GuildPrideDB.guildDashboard
    GuildPrideDB.guildDashboard = false
    page:Refresh()
    assert(ns.Dashboard.Info(page.tiles[1]) == nil, "aus: nicht klickbar")
    GuildPrideDB.guildDashboard = old
    page:Refresh()
    page.tiles[2].scripts.OnEnter(page.tiles[2]); page.tiles[2].scripts.OnLeave(page.tiles[2])
    page.tiles[3].scripts.OnMouseUp(page.tiles[3], "LeftButton")
    page.tiles[1].scripts.OnMouseUp(page.tiles[1], "LeftButton")
end)
call("CraftAsk.SelfCheck"); call("CraftAsk.ServerAnswers"); call("CraftAsk.FindServer", "")
guard("Einführung: Profil-Knöpfe auf der Stufen-Seite", function()
    ns.ShowIntro(true)
end)
guard("Selbsttest und Leistung: nach dem Einloggen sind alle teuren Rechnungen gemessen, Berichte laufen", function()
    local M = ns.Monitor
    assert(#M.WatchAll() == 0, "Messung fehlt: " .. table.concat(M.WatchAll(), ", "))
    for _, w in ipairs(M.WATCH) do assert(M.IsWatched(ns[w[1]][w[2]]), w[1] .. "." .. w[2]) end
    local text = ns.SelfTest.Report()
    for _, c in ipairs(ns.SelfTest.checks) do assert(text:find("] " .. c[1] .. " – ", 1, true), "Prüfpunkt fehlt: " .. c[1]) end
    assert(M.Text():find("GuildPrideDB", 1, true), "Leistungsbericht")
end)
call("SelfTest.Open")

for _, cmd in ipairs({ "", "dkp", "bank", "spieler", "hilfe", "zettel", "zettel schreiben", "handwerk", "handwerk mini", "tracker", "fische",
    "buff", "rast", "rares", "wunsch", "wishlist", "board", "abwesenheit", "block", "nachrichten", "willkommen", "diag", "melden",
    "fehler", "version", "sicherung", "bewerbungen", "intro", "neu", "ah", "export", "import", "heute", "aufraeumen", "vorrat",
    "route", "route weiter", "reise", "reise orgrimmar", "upgrades", "upgrades liste",
    "rollen", "rolle heiler", "rolle auto", "rueckblick", "rueckblick gesamt", "rueckblick 2025",
    "ruf", "ruf sturm", "anwesenheit", "auswertung",
    "selbsttest", "selftest", "leistung", "leistung start", "leistung", "leistung stopp",
    "profil", "profil raider", "profil quatsch", "profil zurueck", "wunschtext", "wunschtext Trinkgeld 1g", "wunschtext aus" }) do
    guard("/gp " .. cmd, function() SlashCmdList.GUILDPRIDE(cmd) end)
end

print(("\nFenster: %d Dateien, %d Reiter, %d Schritte ohne Fehler, %d fehlgeschlagen"):format(files, tabs, passed, failed))
if tabs < 5 then print("FEHLER zu wenige Reiter geöffnet"); failed = failed + 1 end
if failed > 0 then os.exit(1) end
