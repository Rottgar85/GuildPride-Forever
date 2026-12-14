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
debugstack = function() return "" end   -- sonst Platzhalter: CleanStack (GuildPrideErrors.lua) liefe endlos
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
    for _, k in ipairs({ "raidReady", "usageShare", "errorShare", "discordBridge" }) do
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
guard("Levelroute: Fenster baut den Pfad, Knoten, Automatik-Schalter, Aktualisierung bei Ereignissen", function()
    local U = ns.RouteUI
    assert(U and ns.RouteGuide, "Module geladen")
    U.Open(true)
    local win = U.Window()
    assert(win and win:IsShown(), "Fenster offen")
    local f = win.nodes[1]
    if f then f.scripts.OnEnter(f); f.scripts.OnLeave(f) end
    win.auto:SetChecked(true); win.auto.scripts.OnClick(win.auto)
    assert(ns.RouteGuide.AutoOn() == true, "Schalter an")
    win.auto:SetChecked(false); win.auto.scripts.OnClick(win.auto)
    assert(ns.RouteGuide.AutoOn() == false, "Schalter aus")
    W.Fire("PLAYER_LEVEL_UP", 12); W.Fire("QUEST_TURNED_IN", 1); W.Fire("QUEST_LOG_UPDATE")
    win.way.scripts.OnClick(win.way); win.book.scripts.OnClick(win.book)
    win.arrowBtn.scripts.OnClick(win.arrowBtn)
    local arrow = U.Arrow()
    assert(arrow and arrow:IsShown() and GuildPrideDB.routeArrow == true, "Pfeil an")
    arrow.scripts.OnUpdate(arrow, 1); arrow.scripts.OnUpdate(arrow, 5)
    arrow.scripts.OnMouseUp(arrow, "RightButton")
    assert(ns.RunCommand("levelroute pfeil") == true and not arrow:IsShown() and GuildPrideDB.routeArrow == false, "Befehl schaltet den Pfeil aus")
    U.Open(false)
    assert(not win:IsShown(), "schließt")
    assert(ns.RunCommand("levelroute pfad") == true and win:IsShown(), "/gp levelroute pfad öffnet den Pfad")
    U.Open(false)
end)
guard("Levelroute: Schrittfenster zeigt Station, Fortschritt, Weg; Größe, Breite, Deckkraft, Transparent, Überspringen", function()
    local S = ns.RouteStep
    assert(S, "Modul geladen")
    assert(ns.RunCommand("levelroute") == true, "Befehl")
    local win = S.Window()
    assert(win and win:IsShown(), "/gp levelroute öffnet das Schrittfenster")
    win.scripts.OnUpdate(win, 1); win.scripts.OnUpdate(win, 6)
    win.bigger.scripts.OnClick(win.bigger); win.smaller.scripts.OnClick(win.smaller)
    win.clearBtn.scripts.OnClick(win.clearBtn)
    assert(GuildPrideDB.routeStep.clear == true, "transparent")
    win.scripts.OnUpdate(win, 1)
    win.clearBtn.scripts.OnClick(win.clearBtn)
    assert(GuildPrideDB.routeStep.clear == false, "wieder normal")
    win.scripts.OnMouseWheel(win, 1)
    win.skip.scripts.OnClick(win.skip); win.undo.scripts.OnClick(win.undo)
    win.mark.scripts.OnClick(win.mark); win.undo.scripts.OnClick(win.undo)
    W.Fire("PLAYER_REGEN_DISABLED"); W.Fire("PLAYER_REGEN_ENABLED")
    assert(ns.RunCommand("levelroute kampf") == true and GuildPrideDB.routeStep.fade == false, "Ausblenden im Kampf aus")
    ns.RunCommand("levelroute kampf"); ns.RunCommand("levelroute erledigt"); ns.RunCommand("levelroute rückgängig")
    win.path.scripts.OnClick(win.path); win.arrowBtn.scripts.OnClick(win.arrowBtn)
    win.grip.scripts.OnMouseDown(win.grip); win.grip.scripts.OnMouseUp(win.grip)
    assert(ns.RunCommand("levelroute größe 1.4") == true and GuildPrideDB.routeStep.scale == 1.4, "Größe")
    assert(ns.RunCommand("levelroute breite 9999") == true and GuildPrideDB.routeStep.width == 560, "Breite begrenzt")
    assert(ns.RunCommand("levelroute deckkraft 0.5") == true and GuildPrideDB.routeStep.alpha == 0.5, "Deckkraft")
    assert(ns.RunCommand("levelroute transparent") == true and GuildPrideDB.routeStep.clear == true, "transparent per Befehl")
    ns.RunCommand("levelroute überspringen"); ns.RunCommand("levelroute rückgängig")
    assert(ns.RunCommand("levelroute reset") == true and GuildPrideDB.routeStep == nil or GuildPrideDB.routeStep.scale == 1, "zurücksetzen")
    ns.RouteUI.SetArrow(false); ns.RouteUI.Open(false)
    S.Open(false)
    assert(not win:IsShown(), "schließt")
end)
guard("Levelroute: Zielflugpunkt wird auf der Flugkarte markiert (neue Karte und altes TaxiFrame), nie automatisch geflogen", function()
    local X = ns.RouteTaxi
    assert(X, "Modul geladen")
    local pin1 = CreateFrame("Frame"); pin1.taxiNodeData = { slotIndex = 7, nodeID = 5 }
    local pin2 = CreateFrame("Frame"); pin2.taxiNodeData = { slotIndex = 3, nodeID = 2 }
    local oldFM, oldTarget, oldFlight = FlightMapFrame, X.Target, ns.Flight
    local took = false
    local oldTake = TakeTaxiNode
    TakeTaxiNode = function() took = true end
    FlightMapFrame = { EnumeratePinsByTemplate = function()
        local list, i = { pin1, pin2 }, 0
        return function() i = i + 1; return list[i] end
    end }
    ns.Flight = { SlotIDs = function() return { [3] = 2, [7] = 5 } end, ShortName = function(n) return n end }
    X.Target = function() return 5, "Orgrimmar" end
    local ok, err = pcall(function()
        assert(X.Apply(true) == true, "markiert")
        W.Fire("TAXIMAP_OPENED"); W.Fire("TAXIMAP_CLOSED")
        X.Target = function() return 99, "Nirgendwo" end
        assert(not X.Apply(true), "nicht erreichbar: keine Markierung")
        X.Target = function() return nil end
        X.Apply(true)
        assert(took == false, "es wird nie automatisch geflogen")
    end)
    FlightMapFrame, X.Target, ns.Flight, TakeTaxiNode = oldFM, oldTarget, oldFlight, oldTake
    assert(ok, err)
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
guard("Aufgeräumt: wenige Einstellungs-Abschnitte", function()
    local L = ns.L
    local heads = {}
    for _, o in ipairs(ns.SettingOptions) do
        if o.header then heads[#heads + 1] = o.header end
        assert(o.key ~= "compactMenu", "Schalter „Kompaktes Menü“ gibt es nicht mehr")
    end
    assert(table.concat(heads, ",") == table.concat({ L["Allgemein"], L["Darstellung"], L["Hinweise"], L["Gilde"], L["Kommunikation"], L["Planung"], L["Komfort"], L["Handwerk"], L["Auktionshaus"] }, ","),
        "Abschnitte: " .. table.concat(heads, ","))
end)
local function check(a, b, m) assert(a == b, (m or "") .. ": " .. tostring(a) .. " statt " .. tostring(b)) end
guard("Planung: Einstellungen – Abschnitt mit Schaltern, Übersichts-Zeilen und Planer-Quellen über get/set", function()
    local byKey, inPlan, head = {}, false, nil
    for _, o in ipairs(ns.SettingOptions) do
        if o.header then head = o.header end
        if o.key then byKey[o.key] = o end
        if head == ns.L["Planung"] and o.key == "lockouts" then inPlan = true end
    end
    check(inPlan, true)
    for _, k in ipairs({ "lockouts", "lockoutRemind", "eventPlan", "lootStats", "loadouts", "logistics", "farmRoutes", "collections" }) do
        check(byKey[k] ~= nil, true, k)
    end
    local w = byKey.widget_collections
    local old = GuildPrideDB.dashWidgets
    GuildPrideDB.dashWidgets = nil
    check(w.get(), true)
    w.set(false); check(w.get(), false); check(ns.Widgets.Enabled("collections"), false)
    w.set(true); check(ns.Widgets.Enabled("collections"), true)
    GuildPrideDB.dashWidgets = old
    local p = byKey.plan_farmroute
    local oldOff = GuildPrideDB.plannerOff
    p.set(false); check(p.get(), false); check(ns.Planner.SourceOn("farmroute"), false)
    p.set(true); check(p.get(), true)
    GuildPrideDB.plannerOff = oldOff
end)
guard("Navigation: alle Einträge da, Gruppen klappen, Menü-Einstellungen gelten, Aufrufe öffnen ihr Fenster", function()
    local Nav, byKey = ns.Nav, {}
    for id, t in pairs(ns.UIParts.tabs) do byKey[t.key] = id end
    local oldMenu, oldNav, oldList, oldMotd = GuildPrideDB.menu, GuildPrideDB.uiNav, GuildPrideDB.listView, W.canMotd
    GuildPrideDB.menu, GuildPrideDB.uiNav = nil, nil
    W.canMotd = true
    if not ns.GuildFrame:IsShown() then ns.ToggleUI() end
    ns.MenuChanged()
    local seen = {}
    for _, t in ipairs(ns.MenuTabs()) do seen[t.key] = true end
    for _, k in ipairs({ "10", "20", "30", "40", "45", "50", "54", "55", "56", "57", "58", "60", "65", "70", "80", "85" }) do assert(seen[k], "Seite fehlt: " .. k) end
    for _, e in ipairs(Nav.EXTRA) do assert(seen[e.key], "Aufruf fehlt: " .. e.key) end
    assert(byKey["75"] == nil, "„Mehr“ gibt es nicht mehr")
    -- ohne Offiziersrecht weder Verwaltung noch Bewerbungen
    W.canMotd = false
    ns.MenuChanged()
    for _, k in ipairs({ "80", "apps" }) do
        assert(ns.TabHidden(Nav.ByKey(k)) and not Nav.ByKey(k):IsShown(), "nur für Offiziere: " .. k)
    end
    W.canMotd = true
    -- zugeklappte Gruppe: Eintrag weg; Seite von anderswo geöffnet: Gruppe geht auf
    assert(not Nav.ByKey("50"):IsShown(), "Werkzeuge anfangs zu")
    ns.OpenTab({ tabId = byKey["10"] }); ns.OpenTab({ tabId = byKey["50"] })
    assert(ns.CurrentTabKey() == "50" and Nav.ByKey("50"):IsShown(), "Umfragen offen und zu sehen")
    Nav.SetOpen("werk", false); ns.MenuChanged()
    assert(not Nav.ByKey("50"):IsShown(), "bleibt zu, solange die Seite dieselbe ist")
    -- Mitglieder und Chat sind dieselbe Seite mit zwei Einträgen
    Nav.ByKey("members").scripts.OnClick(Nav.ByKey("members"))
    assert(ns.CurrentTabKey() == "20" and GuildPrideDB.listView == true and Nav.ByKey("members").mark:IsShown(), "Mitglieder")
    Nav.ByKey("20").scripts.OnClick(Nav.ByKey("20"))
    assert(GuildPrideDB.listView == false and Nav.ByKey("20").mark:IsShown() and not Nav.ByKey("members").mark:IsShown(), "Chat")
    -- alte Einstellungen: ausgeblendet, umbenannt, Startreiter
    GuildPrideDB.menu = { ["60"] = { hide = true }, ["70"] = { name = "Regeln", order = 5 }, ["75"] = { hide = true, order = 80 } }
    ns.MenuChanged()
    assert(not Nav.ByKey("60"):IsShown(), "ausgeblendet"); assert(Nav.ByKey("70").label == "Regeln", "umbenannt")
    local oldStart = GuildPrideDB.startTab
    GuildPrideDB.startTab = "30"; assert(ns.StartTabId() == byKey["30"], "Startreiter")
    GuildPrideDB.startTab = "75"; assert(ns.StartTabId() == byKey["10"], "alter Startreiter „Mehr“")
    GuildPrideDB.startTab = oldStart
    -- Hinweis an der zugeklappten Gruppe
    ns.SetNavBadge("dkp", "(3)"); ns.SetNavBadge("dkp", nil)
    -- jeder Aufruf läuft ohne Fehler (zweimal: auf und zu)
    for _, e in ipairs(Nav.EXTRA) do
        local it = Nav.ByKey(e.key)
        it.scripts.OnClick(it); it.scripts.OnClick(it)
    end
    GuildPrideDB.menu, GuildPrideDB.uiNav, GuildPrideDB.listView, W.canMotd = oldMenu, oldNav, oldList, oldMotd
    if not ns.GuildFrame:IsShown() then ns.ToggleUI() end
    ns.MenuChanged()
end)
guard("Rückfragen: eigenes Fenster mit Ja, Nein, Escape und Eingabe", function()
    local oldShow, oldCombat, blizzard = StaticPopup_Show, InCombatLockdown, nil
    StaticPopup_Show = function(name) blizzard = name end
    StaticPopup_Hide = function() end
    local bound
    SetOverrideBindingClick = function(_, _, key, name) bound = key .. ">" .. name end
    ClearOverrideBindings = function() bound = nil end
    local said
    StaticPopupDialogs.GP_TEST = { text = "%s?", button1 = "Ja", button2 = "Nein", OnAccept = function(_, d) said = "ja" .. d end,
        OnCancel = function(_, d, why) said = why .. d end }
    local function Click(b) b.scripts.OnClick(b) end
    local d = ns.Popup("GP_TEST", "Frage", nil, 7)
    assert(d:IsShown() and d.text:GetText() == "Frage?" and bound == "ESCAPE>GuildPrideDialogEsc", "offen, Escape gehört ihr")
    assert(not d.editBox:IsShown(), "ohne Eingabefeld")
    Click(d.yes); assert(said == "ja7" and not d:IsShown() and bound == nil, "Ja schließt und gibt Escape frei")
    ns.Popup("GP_TEST", "x", nil, 1); Click(d.no); assert(said == "clicked1" and not d:IsShown(), "Nein")
    ns.Popup("GP_TEST", "x", nil, 2); Click(d.esc); assert(said == "escape2" and not d:IsShown(), "Escape")
    said = nil
    ns.Popup("GP_TEST", "x", nil, 3); ns.PopupHide("GP_TEST"); assert(said == nil and not d:IsShown(), "still geschlossen")
    -- Eingabe: Enter bestätigt; Rückgabe true lässt offen
    StaticPopupDialogs.GP_EDIT = { text = "Name", button1 = "OK", hasEditBox = true, OnShow = function(s) s.editBox:SetText("alt") end,
        OnAccept = function(s) said = s.editBox:GetText(); return said == "" end }
    ns.Popup("GP_EDIT")
    assert(d.editBox:IsShown() and d.editBox:GetText() == "alt" and not d.no:IsShown(), "Eingabefeld gefüllt, nur ein Knopf")
    d.editBox:SetText(""); Click(d.yes); assert(d:IsShown(), "bleibt offen")
    -- eine andere Rückfrage daneben und alles im Kampf: Blizzards Fenster
    ns.Popup("GP_TEST", "x"); assert(blizzard == "GP_TEST", "zweite geht an Blizzard")
    d.editBox:SetText("neu"); d.editBox.scripts.OnEnterPressed(d.editBox); assert(said == "neu" and not d:IsShown(), "Enter")
    blizzard = nil
    InCombatLockdown = function() return true end
    ns.Popup("GP_TEST", "x"); assert(blizzard == "GP_TEST" and not d:IsShown(), "im Kampf Blizzard")
    StaticPopup_Show, InCombatLockdown = oldShow, oldCombat
    StaticPopupDialogs.GP_TEST, StaticPopupDialogs.GP_EDIT = nil, nil
end)
guard("Fensterpositionen und kompakte Ansicht", function()
    GuildPrideDB.uiWindows = { X = { p = "LEFT", r = "LEFT", x = 1, y = 1 } }
    local old = InCombatLockdown
    InCombatLockdown = function() return true end
    assert(ns.Kit.ResetPositions() == false and GuildPrideDB.uiWindows, "im Kampf nicht")
    InCombatLockdown = old
    assert(ns.Kit.ResetPositions() == true and GuildPrideDB.uiWindows == nil, "zurückgesetzt")
    local opt
    for _, o in ipairs(ns.SettingOptions) do if o.key == "uiDensity" then opt = o end end
    ns.OptSet(opt, true); assert(ns.Compact() and ns.OptGet(opt), "kompakt")
    ns.OptSet(opt, false); assert(not ns.Compact() and GuildPrideDB.uiDensity == nil, "normal")
end)
guard("Gildenaufträge: Fenster geht ohne Auktionshaus – einstellen, annehmen, abgeben, löschen", function()
    local AH = ns.AH
    AH.OrdersWindow.Toggle()
    local win = AH.OrdersWindow._Window()
    if not win:IsShown() then AH.OrdersWindow.Toggle() end
    local function Find(own)
        for _, r in ipairs(win.rows) do
            if r:IsShown() and r.order and (r.order.mine or false) == own and r.order.item == 2870 then return r end
        end
    end
    win.itemBox.GetText = function() return "2870" end
    win.qtyBox.GetText = function() return "3" end
    win.addBtn.scripts.OnClick(win.addBtn)
    local row = Find(true)
    assert(row and row.order.qty == 3, "eingestellter Auftrag steht in der Liste")
    row.action.scripts.OnClick(row.action)
    assert(not Find(true), "gelöscht")
    -- fremder Auftrag
    local oldMember, other = ns.IsGuildMember, "Beispiel"
    ns.IsGuildMember = function() return true end
    ns.GuildTable("orders")[other] = { v = 1, o = { { id = "q1", i = 2870, q = 5, t = GetServerTime() } } }
    AH.OrdersChanged()
    row = Find(false)
    assert(row and row.order.owner == other, "Auftrag aus der Gilde erscheint sofort")
    row.action.scripts.OnClick(row.action)
    assert(Find(false).order.by == ns.Me(), "angenommen")
    row = Find(false); row.action.scripts.OnClick(row.action)
    assert(Find(false).order.by == nil, "abgegeben")
    ns.GuildTable("orders")[other] = nil
    ns.IsGuildMember = oldMember
    AH.OrdersWindow.Toggle()
    assert(not win:IsShown(), "zu")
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
guard("Baukasten: Fenster und alle Bauteile", function()
    local K = ns.Kit
    local win = K.Window({ name = "GuildPrideKitTest", title = "Titel", sub = "Zeile", width = 400, height = 300 })
    local b = K.Button(win, "Knopf", 100, function() end)
    K.SetActive(b, true); K.SetActive(b, false); ns.PaintEnabled(b.gpBg, false); ns.PaintEnabled(b.gpBg, true)
    local got
    local s = K.Search(win, 120, "Suchen", function(t) got = t end)
    s:SetText("abc"); Run(s, "OnTextChanged"); if got ~= "abc" then error("Suche meldet nichts", 0) end
    Run(s, "OnEscapePressed"); Run(s, "OnEnterPressed")
    K.Card(win, "Karte")
    local p = K.Pill(win)
    for _, st in ipairs({ "good", "bad", "gold", "unbekannt" }) do p:Set("x", st) end
    local bar = K.Bar(win, 102)
    bar:Set(5, 10); if bar.fill:GetWidth() ~= 50 then error("Balken falsch", 0) end
    bar:Set(nil, 0); bar:Set(20, 10); if bar.fill:GetWidth() ~= 100 then error("Balken zu lang", 0) end
    Run(win, "OnDragStop"); if not ns.Kit.SavedPosition("GuildPrideKitTest") then error("Position nicht gemerkt", 0) end
    win:Show(); win:Hide()
    GuildPrideDB.uiWindows.GuildPrideKitTest = nil
    local list = ns.ListWindow({ name = "GuildPrideKitList", rows = 3 })
    list:SetLines({ "1", "2", "3", "4", "5" }); list.scripts.OnMouseWheel(list, -1)
    if list.offset ~= 2 then error("Blättern falsch", 0) end
    list:SetLines({})
end)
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
call("Ready.Open"); call("Prep.Open"); call("GuildQuests.Open"); call("BossNotes.Open"); call("Stock.Open"); call("EventStats.Open")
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
call("Lockouts.Open", true); call("Lockouts.Refresh"); call("Lockouts.Open", false)
call("CraftCooldowns.Open", true); call("CraftCooldowns.Refresh"); call("CraftCooldowns.Open", false)
call("Loadouts.Open", true); call("Loadouts.Refresh"); call("Loadouts.Open", false)
W.canMotd = true; call("EventPlan.Open", true); call("EventPlan.Refresh"); call("EventPlan.Open", false)
call("Logistics.Open", true); call("Logistics.Refresh"); call("Logistics.Open", false)
call("FarmRoute.Open", true); call("FarmRoute.Refresh"); call("FarmRoute.Open", false)
call("Collections.Open", true); call("Collections.Refresh"); call("Collections.Open", false)
call("TradeBook.Open", true); call("TradeBook.AddManual", "+5g Test"); call("TradeBook.Refresh"); call("TradeBook.Open", false)
call("Intel.OpenCenter", true); call("Intel.RefreshCenter"); call("Intel.OpenCenter", false)
call("TalentPlan.OpenPlanner", true); call("TalentPlan.OpenPlanner", false)
guard("Talentplaner: Fenster mit Daten – Punkte setzen, zurücknehmen, speichern, Vergleich, Diagnose", function()
    local TP = ns.TalentPlan
    local oldUC = rawget(_G, "UnitClass")
    rawset(_G, "UnitClass", function() return "Krieger", "WARRIOR" end)
    local ok, err = pcall(function()
        GuildPrideDB.talentData = { v = 1, classes = { WARRIOR = { tree = 1, trees = { { id = 1, name = "A" }, { id = 2, name = "B" }, { id = 3, name = "C" } },
            nodes = { [1] = { tree = 1, x = 0, y = 0, max = 5, pre = {} }, [2] = { tree = 1, x = 0, y = 100, max = 3, req = 5, pre = { { 1, "all" } } },
                      [3] = { tree = 2, x = 0, y = 0, max = 1, pre = {} } } } } }
        GuildPrideDB.talentPlans = nil
        ns.StoreRecheck("talentData"); ns.StoreRecheck("talentPlans")
        TP.OpenPlanner(true)
        local id = TP.Builds.New("Test")
        TP.Select(id)
        local tree = TP.win.trees[1]
        local first = tree.buttons[1]
        if not first or first.nodeID ~= 1 then error("Talentknopf fehlt") end
        for _ = 1, 5 do first:GetScript("OnClick")(first, "LeftButton") end
        tree.buttons[2]:GetScript("OnClick")(tree.buttons[2], "LeftButton")
        if TP.edit.draft.ranks[2] ~= 1 then error("Reihe 2 nach 5 Punkten frei") end
        first:GetScript("OnClick")(first, "RightButton")
        if TP.edit.draft.ranks[1] ~= 5 then error("Reihen-Sperre verhindert das Zurücknehmen") end
        first:GetScript("OnEnter")(first)
        TP.win.bSave:GetScript("OnClick")()
        if TP.Builds.Mine().builds[id].ranks[2] ~= 1 or TP.edit.dirty then error("nicht gespeichert") end
        TP.win.bActive:GetScript("OnClick")(); TP.win.bMarks:GetScript("OnClick")(); TP.win.bMarks:GetScript("OnClick")()
        TP.win.bClear:GetScript("OnClick")(); TP.win.bUndo:GetScript("OnClick")()
        TP.OpenCompare(); TP.Diagnose(); TP.RefreshPlanner()
        TP.OpenPlanner(false)
    end)
    rawset(_G, "UnitClass", oldUC)
    if not ok then error(err, 0) end
end)
guard("Handwerksanfragen: Hinweis, Fenster und alle Knöpfe", function()
    local R = ns.CraftReq
    local jobs, own = R.Jobs(), R.Own()
    jobs["Anna\030w1"] = { owner = "Anna", who = "Anna", oid = "w1", item = 5001, recipe = 111, lvl = 40, prof = "Schmiedekunst", t = W.server, st = "new" }
    jobs["Bert\030w2"] = { owner = "Bert", who = "Bert", oid = "w2", item = 5002, recipe = 222, lvl = 30, prof = "Schneiderei", t = W.server, st = "working" }
    own.w3 = { item = 5003, lvl = 40, t = W.server, st = "open", sent = { Anna = "open" } }
    R.ShowPopup("Anna\030w1", jobs["Anna\030w1"])
    local pop = _G.GuildPrideCraftReqPopup
    if pop then pop.later:GetScript("OnClick")(); R.ShowPopup("Anna\030w1", jobs["Anna\030w1"]); pop.no:GetScript("OnClick")() end
    R.Open(true); R.Refresh()
    local win = R.Window()
    for i = 1, 3 do
        win.rows[i]:GetScript("OnMouseUp")()
        for _, b in ipairs({ win.accept, win.decline, win.working, win.done, win.give, win.cancel }) do R.Refresh() end
    end
    win.rows[1]:GetScript("OnMouseUp")(); win.decline:GetScript("OnClick")(); win.cancel:GetScript("OnClick")()
    R.Open(false)
    wipe(jobs); wipe(own)
end)
call("Tasks.Open", true); call("Tasks.Refresh"); call("Tasks.Open", false); call("BossNotes.Open", "r:ony"); call("BossNotes.OpenChecklist", "r:ony"); call("BossNotes.RefreshChecklist")
W.canMotd = true; call("LootStats.Open", true); call("LootStats.Refresh"); call("LootStats.Open", false)
call("CraftGaps.Open"); call("CraftGaps.Refresh"); ns.IsDev = function() return true end
call("Tester.Open"); call("Tester.Refresh"); call("DevTest.Open"); call("DevTest.Refresh"); call("ErrorShare.Toggle")
call("DiagReport")
-- Profile, Dashboard, serverweite Handwerksanfrage
call("Profiles.Confirm"); call("Profiles.Confirm", "raider"); call("Profiles.Preview", "leader")
call("Profiles.Apply", "crafter"); call("Profiles.Undo"); call("Profiles.Confirm", "handwerker")
guard("Sammelseiten: Mitteilungen, Raids, Statistiken; Offizierskacheln nur für Offiziere", function()
    local old, now = W.canMotd, GetServerTime()
    W.canMotd = false
    local function Tile(page)
        for _, w in ipairs(widgets) do if w._parent == page and w._shown and w.scripts.OnClick then return w end end
    end
    for _, page in ipairs({ ns.HubMessages, ns.HubRaids, ns.HubStats, ns.HubPlan }) do ns.OpenTab(page); page:Refresh() end
    ns.SetNavBadge("messenger", "(2)"); ns.HubMessages:Refresh(); ns.SetNavBadge("messenger", nil)
    local t = Tile(ns.HubRaids)
    assert(t, "Raids ohne Kacheln")
    t.scripts.OnClick(t)
    W.canMotd = true
    ns.Board.Post("Testaushang"); ns.HubMessages:Refresh(); ns.HubStats:Refresh(); ns.Board.Remove()
    W.canMotd = old
    assert(now > 0)
end)
guard("Gildenallianz: Seite leer, eingeladen, verbunden; Event-Fenster; ausgeschaltet kein Eintrag", function()
    local Al, oldFeature, oldMotd = ns.Alliance, ns.Feature, W.canMotd
    local U, page, tab = Al.UI, Al.UI.page, ns.Nav.ByKey("24")
    local saved = ns.GuildTable("alliance")
    local function eq(a, b, m) assert(a == b, (m or "") .. ": " .. tostring(a) .. " statt " .. tostring(b)) end
    local db = Al.DB()
    local old = {}
    for k, v in pairs(db) do old[k] = v; db[k] = nil end
    ns.Feature = function() return false end
    eq(ns.TabHidden(tab), true, "aus: versteckt")
    page:Refresh()
    ns.Feature = function(key) return key == "alliance" end
    eq(ns.TabHidden(tab), false, "an: da")
    W.canMotd = false
    ns.OpenTab(page); page:Refresh()
    eq(U.cards.start:IsShown(), true); eq(U.cards.start.more:IsShown(), false, "gründen nur Offiziere"); eq(U.cards.events:IsShown(), false)
    W.canMotd = true
    db = Al.DB()
    local now = math.floor(GetServerTime())
    db.invites.iiiiiiii1 = { who = "Adele", dir = "in", alliance = "aaaaaaaaa", t = now, state = "asked", name = "Bund", guild = "Adler", gid = "bbbbbbbbb" }
    db.invites.iiiiiiii2 = { who = "Cora", dir = "out", alliance = "aaaaaaaaa", t = now, state = "accepted", guild = "Chor" }
    db.invites.iiiiiiii3 = { who = "Dora", dir = "out", alliance = "aaaaaaaaa", t = now, state = "sent" }
    db.invites.iiiiiiii4 = { who = "Emil", dir = "out", alliance = "aaaaaaaaa", t = now, state = "done" }
    page:Refresh()
    local rows, waiting = U.InviteRows()
    eq(#rows, 3); eq(waiting, 2); eq(U.cards.invites:IsShown(), true); eq(tab.badge, "(2)")
    for _, r in ipairs(rows) do if r.click then r.click(); ns.PopupHide("GUILDPRIDE_ALLIANCE_INVITE"); ns.PopupHide("GUILDPRIDE_ALLIANCE_CONFIRM") end end
    db.invites = {}
    for _, c in ipairs({ U.cards.start, U.cards.guilds, U.cards.relays }) do c.more.scripts.OnClick(c.more); if _G.GuildPrideDialog then GuildPrideDialog:Hide() end end
    U.cards.chat.more.scripts.OnClick(U.cards.chat.more)
    eq(GuildPrideDB.allianceChatMuted, true); U.cards.chat.more.scripts.OnClick(U.cards.chat.more); eq(GuildPrideDB.allianceChatMuted, nil)
    assert(Al.Guilds.Create("Bund"))
    page:Refresh()
    eq(U.cards.start:IsShown(), false); eq(U.cards.events:IsShown(), true); eq(U.input:IsShown(), false, "Chat noch aus"); eq(tab.badge, nil)
    for _, r in ipairs(U.ShareRows()) do eq(r.pill[1], ns.L["aus"]); r.click() end
    for _, r in ipairs(U.ShareRows()) do eq(r.pill[1], ns.L["an"]) end
    page:Refresh(); eq(U.input:IsShown(), true)
    db.guilds.bbbbbbbbb = { name = "Adler", state = "active", relays = { "Adele" }, ver = now, seen = now - 500 }
    U.input:SetText("Hallo"); U.input.scripts.OnEnterPressed(U.input); eq(U.input:GetText(), "", "gesendet"); assert(U.ChatText():find("Hallo", 1, true))
    U.input.scripts.OnEnterPressed(U.input); U.input.scripts.OnEscapePressed(U.input)
    for _, r in ipairs(U.GuildRows()) do eq(r.text, "Adler"); r.click(); GuildPrideDialog:Hide() end
    for _, r in ipairs(U.RelayRows()) do r.click(); GuildPrideDialog:Hide() end
    -- Event anlegen: erst falsch, dann richtig
    U.EditEvent()
    local form = GuildPrideAllianceEventEdit
    form.name:SetText("Molten Core"); form.day:SetText("quatsch"); form.ok.scripts.OnClick(form.ok); eq(form:IsShown(), true); assert(form.err:GetText() ~= "")
    local oldParse, want = ns.EventsX.ParseDate, now + 90000
    ns.EventsX.ParseDate = function() return want end
    form.ok.scripts.OnClick(form.ok); eq(form:IsShown(), false)
    local list = U.EventRows()
    eq(#list, 1); eq(list[1].text, "Molten Core")
    page:Refresh(); list[1].click()
    local win, id = GuildPrideAllianceEvent, Al.Events.List()[1].id
    eq(win:IsShown(), true); eq(win.edit:IsShown(), true, "eigenes Event")
    win.role.HEALER.scripts.OnClick(win.role.HEALER); win.answer.yes.scripts.OnClick(win.answer.yes)
    eq(db.signups[id][ns.Me()].r, "HEALER"); eq(U.EventRows()[1].pill[2], "good")
    win.role.TANK.scripts.OnClick(win.role.TANK); eq(db.signups[id][ns.Me()].r, "TANK", "Rolle wechseln")
    win.answer.no.scripts.OnClick(win.answer.no); eq(db.signups[id][ns.Me()].s, "no")
    win.edit.scripts.OnClick(win.edit); eq(form.name:GetText(), "Molten Core"); form.name:SetText("Anders"); form.ok.scripts.OnClick(form.ok)
    eq(win.title:GetText(), "Anders", "Fenster zieht mit")
    win.delete.scripts.OnClick(win.delete); eq(GuildPrideDialog:IsShown(), true); GuildPrideDialog.yes.scripts.OnClick(GuildPrideDialog.yes)
    eq(#U.EventRows(), 0); eq(win:IsShown(), false, "gelöscht: zu")
    -- fremdes Event: nur anmelden
    db.events.eeeeeeeee = { owner = "bbbbbbbbb", ver = now, t = now + 5000, title = "Fremd", desc = "Text", by = "Adele" }
    U.ShowEvent("eeeeeeeee"); eq(win.edit:IsShown(), false); eq(win.delete:IsShown(), false)
    W.canMotd = false; page:Refresh(); eq(U.cards.events.more:IsShown(), false); eq(U.ShareRows()[1].click, nil); eq(#U.InviteRows(), 0)
    U.EditEvent(); eq(form:IsShown(), false, "Mitglied legt nichts an")
    U.ShowEvent("gibtsnich"); win:Hide()
    W.canMotd = true; U.cards.leave.more.scripts.OnClick(U.cards.leave.more); GuildPrideDialog.yes.scripts.OnClick(GuildPrideDialog.yes)
    eq(db.alliance, nil); page:Refresh(); eq(U.cards.start:IsShown(), true)
    for k in pairs(db) do db[k] = nil end
    for k, v in pairs(old) do db[k] = v end
    ns.EventsX.ParseDate, ns.Feature, W.canMotd = oldParse, oldFeature, oldMotd
    assert(saved == ns.GuildTable("alliance"))
    ns.MenuChanged()
end)
guard("Events: Karten, Blättern, Rollen, Anwesenheit", function()
    local page, ev, me, old = ns.EventsX.page, ns.GuildTable("events"), ns.Me(), W.canMotd
    W.canMotd = true
    local now = GetServerTime()
    for i = 1, 9 do
        ev["zz" .. i] = { id = "zz" .. i, t = now + i * 600, title = "Abend " .. i, desc = "", creator = me, signups = { [me] = { s = "yes", v = 1, r = "TANK" } } }
    end
    ev.zz1.signups.A, ev.zz1.signups.B = { s = "yes", v = 1 }, { s = "maybe", v = 1, r = "HEALER" }
    ev.zz1.signups.C = { s = "no", v = 1 }
    ns.OpenTab(page); page:Refresh()
    page.scripts.OnMouseWheel(page, -1); page.scripts.OnMouseWheel(page, -99); page.scripts.OnMouseWheel(page, 99)
    for _, w in ipairs(widgets) do if w._parent == page and w.event and w.scripts.OnClick then w.scripts.OnClick(w) end end
    for i = 1, 9 do ev["zz" .. i] = nil end
    page:Refresh()
    W.canMotd = old
end)
guard("Übersicht: Karten gefüllt und leer, Bewerbungen nur für Offiziere", function()
    local page, old = ns.OverviewPage, W.canMotd
    local now = GetServerTime()
    ns.GuildTable("events").zzt = { id = "zzt", t = now + 600, title = "Testabend", signups = { [ns.Me()] = { s = "yes", v = 1 } } }
    ns.GuildTable("apps").zzt = { id = "zzt", name = "Bewerber", t = now, status = "new", a = {} }
    W.canMotd = true
    ns.OpenTab(page); page:Refresh()
    W.canMotd = false
    ns.SetNavBadge("messenger", "(2)"); page:Refresh(); ns.SetNavBadge("messenger", nil)
    ns.GuildTable("events").zzt, ns.GuildTable("apps").zzt = nil, nil
    page:Refresh()
    W.canMotd = old
end)
guard("Mitgliederliste: nur sichtbare Zeilen, auch bei 500 Mitgliedern", function()
    local oldRoster, oldList = W.roster, GuildPrideDB.listView
    W.roster = {}
    for i = 1, 500 do W.roster[i] = { "M" .. i, 3 } end
    local before = #widgets
    ns.ShowMembers(true)
    assert(#widgets - before < 1500, "zu viele Elemente: " .. (#widgets - before))
    before = #widgets
    ns.ShowMembers(false)   -- schmale Liste neben dem Chat
    assert(#widgets - before < 600, "schmale Liste, zu viele Elemente: " .. (#widgets - before))
    W.roster = oldRoster
    ns.ShowMembers(oldList)
end)
guard("Einkleiden: Seite bekommt ihre neuen Knöpfe beim Wählen", function()
    local page = ns.SettingsPage
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b.GetObjectType = function() return "Button" end
    b.Left, b.Middle, b.Right = b, b, b
    page.GetChildren = function() return b end
    ns.SkinPage(page)
    page.GetChildren = nil
    assert(rawget(b, "gpBg"), "Knopf nicht eingekleidet")
    b:Hide()
end)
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
