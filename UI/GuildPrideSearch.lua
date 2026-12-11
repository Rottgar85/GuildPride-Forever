-- GuildPride: Suche über alles (/gp suche, Lupe oben im Gildenfenster) und Pakete (/gp paket)
-- Sucht Mitglieder, Events, Einstellungen, Befehle, Werkzeuge, Boss-Notizen und Rezepte der Gilde.
local ADDON, ns = ...
local L = ns.L

local S = {}
ns.Search = S
local MAX = 40

-- Befehle mit kurzer Erklärung (auch die Übersicht, wenn man nach „gp“ sucht)
local COMMANDS = {
    { "handwerk", L["Handwerk & Guides"] }, { "tracker", L["Tracker"] }, { "luecken", L["Rezept-Lücken der Gilde"] }, { "fische", L["Wo beißt was?"] }, { "dkp", "DKP" }, { "bank", L["Gildenbank-Verlauf"] },
    { "bereit", L["Raid-Bereitschaft"] }, { "quests", L["Quests der Gilde"] }, { "questbuch", L["Questbuch: Questketten zum Abhaken"] }, { "questkarte", L["Questgeber auf der Karte ein/aus"] }, { "boss", L["Boss-Notizen"] }, { "dungeons", L["Dungeons: Bosse, Beute, Karten"] }, { "dkarte", L["Dungeonkarte"] },
    { "material", L["Materialliste der Gilde"] }, { "auswertung", L["Event-Auswertung"] }, { "anwesenheit", L["Raid-Anwesenheit je Mitglied und Monat (Offiziere)"] }, { "loot", L["Loot-Verlauf"] },
    { "abklingzeiten", L["Abklingzeiten der Gruppe"] }, { "paten", L["Paten für Neue"] }, { "quiz", L["Gildenquiz"] },
    { "jagd", L["Schnitzeljagd"] }, { "album", L["Gildenalbum"] }, { "nachrichten", L["Messenger"] }, { "rares", L["Rares"] },
    { "zettel", L["Notizzettel"] }, { "brett", L["Schwarzes Brett"] }, { "buff", L["Buff-Food"] }, { "ah", L["Auktionshaus"] },
    { "melden", L["Fehler melden"] }, { "sicherung", L["Datensicherung"] }, { "export", L["Einstellungen sichern"] },
    { "intro", L["Einführung"] }, { "stufe", L["Stufe wählen: Light, Medium oder Max"] }, { "profil", L["Profil nach Spielstil: Leveler, Handwerker, Raider, Gildenleitung"] },
    { "wunschtext", L["Wunsch bei Antworten auf serverweite Handwerksanfragen"] }, { "version", L["Versionen in der Gilde"] },
    { "qol", L["Komfort-Schalter"] }, { "leveln", L["Leveln"] }, { "berufsleiste", L["Berufsleiste"] }, { "sammelleiste", L["Sammelleiste"] }, { "links", L["Links aus dem Chat"] },
    { "heute", L["Tagesplaner: Was mache ich heute?"] }, { "vorrat", L["Dungeon-Check: Vorrat und Reparatur"] }, { "aufraeumen", L["Taschen aufräumen"] },
    { "questlog", L["Questlog aufräumen"] }, { "abgabe", L["Abgabe-Runde"] }, { "aufstieg", L["Was bringt die nächste Stufe?"] }, { "twinks", L["Meine Charaktere"] }, { "allianz", L["Gildenallianz"] },
    { "route", L["Levelroute: wo geht es weiter?"] }, { "reise", L["Reisezeit-Rechner"] },
    { "upgrades", L["Upgrade-Finder: beste Dungeon-Beute für dich"] }, { "ruf", L["Ruf-Planer: Stand, Rest bis zur nächsten Stufe, Quests mit Ruf"] },
    { "rollen", L["Rollenabgleich: wer fehlt der Gruppe?"] }, { "rueckblick", L["Jahresrückblick der Gilde"] },
    { "selbsttest", L["Selbsttest: liefert das Spiel, was GuildPride braucht?"] }, { "leistung", L["Leistung: die teuersten Rechnungen und gespeicherten Daten"] },
}
S.COMMANDS = COMMANDS   -- auch für die Nutzungs-Statistik
local KIND = { member = L["Mitglied"], event = L["Event"], setting = L["Einstellung"], command = L["Befehl"], note = L["Boss-Notizen"], recipe = L["Rezept"] }

local function OpenTabKey(key)
    if not ns.UIParts or not ns.UIParts.tabs then return end
    for id, t in pairs(ns.UIParts.tabs) do
        if t.key == key then ns.OpenTab({ tabId = id }) return end
    end
end

function S.Find(text)
    local q = strtrim(text or ""):lower()
    local out = {}
    if #q < 2 then return out end
    local function Hit(s) return type(s) == "string" and s:lower():find(q, 1, true) ~= nil end
    local function Add(kind, label, open)
        if #out < MAX then out[#out + 1] = { kind = kind, text = label, open = open } end
    end
    for _, c in ipairs(COMMANDS) do
        if (Hit(c[1]) or Hit(c[2]) or Hit("/gp " .. c[1])) and (not ns.TierCommandOK or ns.TierCommandOK(c[1]:match("^%S+"))) then
            Add("command", c[2] .. "  |cff888888/gp " .. c[1] .. "|r", function() SlashCmdList.GUILDPRIDE(c[1]) end)
        end
    end
    for i = 1, GetNumGuildMembers() or 0 do
        local name, rank, _, level, _, zone, note, _, online = GetGuildRosterInfo(i)
        if name and (Hit(name) or Hit(note)) then
            Add("member", ("%s  |cff888888%s · %s%s|r"):format(Ambiguate(name, "guild"), tostring(rank or ""), tostring(level or "?"),
                online and (" · " .. tostring(zone or "")) or ""), function()
                if ns.MembersPage then ns.OpenTab(ns.MembersPage) end
                if ns.ShowMemberPanel then ns.ShowMemberPanel({ full = ns.FullName and ns.FullName(name) or ns.Normalize(name), guild = true, name = name }) end
            end)
        end
    end
    local now = GetServerTime()
    for _, e in pairs(ns.GuildTable("events")) do
        if type(e) == "table" and not e.deleted and (e.t or 0) > now - 86400 and Hit(e.title) then
            Add("event", e.title .. "  |cff888888" .. ns.FormatDate(e.t, "short") .. "|r", function() OpenTabKey("30") end)
        end
    end
    for _, o in ipairs(ns.SettingOptions or {}) do
        if o.label and Hit(o.label) and (ns.SettingVisible and ns.SettingVisible(o) or not ns.SettingVisible and (not o.show or o.show())) then
            Add("setting", o.label, function()
                if ns.SettingsPage then ns.OpenTab(ns.SettingsPage) end
                if ns.ShowSetting then ns.ShowSetting(o) end
            end)
        end
    end
    for _, n in pairs(ns.GuildTable("bossnotes")) do
        if type(n) == "table" and not n.deleted and (Hit(n.boss) or Hit(n.text)) then
            Add("note", n.boss .. "  |cff888888" .. tostring(n.text) .. "|r", function() if ns.BossNotes then ns.BossNotes.Open(n.inst) end end)
        end
    end
    if #q >= 3 and ns.Crafts and ns.Crafts.Search and (not ns.TierAllows or ns.TierAllows("solo")) then
        local ok, rows = ns.Try(ns.Crafts.Search, q)
        for _, r in ipairs(ok and type(rows) == "table" and rows or {}) do
            if r.recipe then
                Add("recipe", r.recipe .. "  |cff888888" .. Ambiguate(r.name, "guild") .. "|r", function() OpenTabKey("55") end)
            end
        end
    end
    return out
end

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
local win
local function Refresh()
    if not win or not win:IsShown() then return end
    win.list = S.Find(win.box:GetText())
    local lines = {}
    for _, r in ipairs(win.list) do lines[#lines + 1] = ("|cffffd100%s|r  %s"):format(KIND[r.kind] or r.kind, r.text) end
    win.empty:SetText(#strtrim(win.box:GetText()) < 2 and L["Mindestens zwei Zeichen eingeben."] or L["Nichts gefunden."])
    win:SetLines(lines)
end
function S.Open(text)
    if not win then
        win = ns.ListWindow({ name = "GuildPrideSearch", title = L["Suche über alles"], rows = 14, width = 560, top = -70,
            sub = L["Mitglieder, Events, Einstellungen, Befehle, Boss-Notizen, Rezepte der Gilde. Klick öffnet."] })
        local box = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
        box:SetSize(526, 22); box:SetPoint("TOPLEFT", 20, win.bottomY); box:SetAutoFocus(false); box:SetMaxLetters(60)
        if ns.SkinEditBox then ns.SkinEditBox(box) end
        box:SetScript("OnTextChanged", function() win.offset = 0; Refresh() end)
        box:SetScript("OnEscapePressed", function() win:Hide() end)
        box:SetScript("OnEnterPressed", function()
            local r = win.list and win.list[1]
            if r then win:Hide(); r.open() end
        end)
        win.box = box
        for i, row in ipairs(win.rows) do
            row:EnableMouse(true)
            row:SetScript("OnMouseUp", function()
                local r = win.list and win.list[i + win.offset]
                if r then win:Hide(); r.open() end
            end)
        end
        win:SetScript("OnShow", function() win.offset = 0; Refresh() end)
    end
    win:Show()
    win.box:SetText(text or "")
    win.box:SetFocus()
    Refresh()
end

-- /gp hilfe: alle Befehle mit Erklärung, Klick führt aus
local help
function S.Help()
    if not help then
        help = ns.ListWindow({ name = "GuildPrideCommands", title = L["Alle Befehle"], rows = 18, width = 460,
            sub = L["Klick führt den Befehl aus."] })
        local lines = {}
        for i, c in ipairs(COMMANDS) do lines[i] = ("|cffffd100/gp %s|r  %s"):format(c[1], c[2]) end
        for i, row in ipairs(help.rows) do
            row:EnableMouse(true)
            row:SetScript("OnMouseUp", function()
                local c = COMMANDS[i + help.offset]
                if c then help:Hide(); SlashCmdList.GUILDPRIDE(c[1]) end
            end)
        end
        help:SetScript("OnShow", function() help.offset = 0; help:SetLines(lines) end)
    end
    help:SetShown(not help:IsShown())
end
ns.Command({ "hilfe", "help", "befehle", "commands" }, function() S.Help() end)

-- Lupe oben im Gildenfenster, links neben Nachrichten- und Community-Knopf.
-- Der Nachrichten-Knopf entsteht erst bei PLAYER_LOGIN und der Community-Knopf ist nicht
-- immer sichtbar: darum hängt die Lupe am äußersten sichtbaren Knopf und wird neu gesetzt.
local parts = ns.UIParts
if parts and parts.head then
    local b = CreateFrame("Button", "GuildPrideSearchButton", parts.frame)
    b:SetSize(22, 22)
    local function Place()
        local anchor = parts.head
        for _, n in ipairs({ "GuildPrideMessengerButton", "GuildPrideCommunityButton" }) do
            local o = _G[n]
            if o and o:IsShown() then anchor = o; break end
        end
        b:ClearAllPoints()
        b:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
    end
    Place()
    parts.frame:HookScript("OnShow", function() C_Timer.After(0, function() C_Timer.After(0, Place) end) end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function() C_Timer.After(0, Place) end)
    b:SetFrameLevel(parts.frame:GetFrameLevel() + 20)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(); t:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    b:SetScript("OnClick", function() S.Open() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(L["Suche über alles"]); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
end

local slash = SlashCmdList.GUILDPRIDE
SlashCmdList.GUILDPRIDE = function(arg)
    local cmd, rest = strtrim(arg or ""):match("^(%S*)%s*(.*)$")
    cmd = cmd:lower()
    if cmd == "suche" or cmd == "search" or cmd == "find" then return S.Open(rest) end
    return slash(arg)
end
