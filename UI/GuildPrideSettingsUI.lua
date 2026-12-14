-- GuildPride: Seite „Einstellungen“ im Gildenfenster und dieselben Schalter in Blizzards Optionen
-- (früher Teil von GuildPrideUI.lua; ausgelagert wegen Luas Grenze von 200 lokalen Variablen)
local ADDON, ns = ...
local L = ns.L

local MEDIA = ns.MEDIA
local AddTab, Section, MenuEntry, MenuTabs, TabHidden = ns.AddTab, ns.Section, ns.MenuEntry, ns.MenuTabs, ns.TabHidden
local frame = ns.GuildFrame

---------------------------------------------------------------------
-- 4) Einstellungen
---------------------------------------------------------------------
local settingsPage = AddTab(L["Einstellungen"], 90)
-- Die Seite ist länger als das Fenster: Inhalt in einem Scrollbereich
local settingsScroll = ns.NewScroll(settingsPage)
settingsScroll:SetPoint("TOPLEFT", 0, -56)   -- Platz für Suche und Sprungleiste (eine Zeile)
settingsScroll:SetPoint("BOTTOMRIGHT", -26, 0)
local settings = CreateFrame("Frame", nil, settingsScroll)
settings:SetSize(640, 1)
settingsScroll:SetScrollChild(settings)

-- Style-Auswahl ganz oben: ein Knopf je Style, der aktive ist hervorgehoben
local styleLabel = settings:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
styleLabel:SetPoint("TOPLEFT", 4, -4)
styleLabel:SetText(L["Style"])
styleLabel:Hide()   -- seit 2.14 nur noch ein Style
local styleButtons = {}
for i, t in ipairs(ns.THEMES) do
    local b = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
    b:SetSize(98, 24)
    b:SetPoint("TOPLEFT", 4 + (i - 1) * 104, -22)
    b:SetText(t.name)
    b:SetScript("OnClick", function() ns.ApplyTheme(t.key) end)
    -- Farbtupfer des Styles
    local dot = b:CreateTexture(nil, "OVERLAY")
    dot:SetSize(8, 8); dot:SetPoint("LEFT", 8, 0)
    b.dot, b.theme = dot, t
    b.key = t.key
    b:Hide()
    styleButtons[i] = b
end
local function MarkStyle()
    local current = ns.Theme().key
    for _, b in ipairs(styleButtons) do
        if b.gpBg then b.gpBg:SetTexture(MEDIA .. (b.key == current and "nav_active" or "nav")) end
        local c = b.theme.ember   -- "Eigene" ändert die Farbe
        b.dot:SetColorTexture(c[1], c[2], c[3], 1)
    end
end
ns.OnThemeChanged(MarkStyle)

-- Eigener Style: Farbe über Blizzards Farbwähler
local colorBtn = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
colorBtn:SetSize(170, 22); colorBtn:SetPoint("TOPLEFT", 4, -50)
colorBtn:SetText(L["Eigene Farbe wählen …"])
colorBtn:SetScript("OnClick", function() ns.PickCustomColor() end)
colorBtn:Hide()

-- Scales-Schalter: lesen und schreiben ScalesDB (gibt es erst nach dem Laden)
local function ScalesField(k) return type(ScalesDB) == "table" and ScalesDB[k] == true end
local function ScalesSet(k, v) if type(ScalesDB) == "table" then ScalesDB[k] = v and true or false end end
local function ScalesChanged()
    local S = ns.Scales
    if S and S.Bags and S.Bags.QueueFullRefresh then ns.Try(S.Bags.QueueFullRefresh) end
    if S and S.Minimap and S.Minimap.Apply then ns.Try(S.Minimap.Apply) end
end

-- Planung: Übersichts-Zeilen (ns.Widgets) und Tagesplaner-Quellen haben eigene Daten
local function Solo() return not ns.TierAllows or ns.TierAllows("solo") end
local function Widget(k) return function() return ns.Widgets and ns.Widgets.Enabled(k) or false end end
local function SetWidget(k) return function(v) if ns.Widgets then ns.Widgets.SetEnabled(k, v) end end end
local function PlanSrc(k) return function() return ns.Planner == nil or ns.Planner.SourceOn(k) end end
local function SetPlanSrc(k) return function(v) if ns.Planner then ns.Planner.SetSourceOn(k, v) end end end
local function Changed() if ns.RefreshUI then ns.RefreshUI() end end
local function IntelOn() return not GuildPrideDB or GuildPrideDB.intel ~= false end
local function IntelRule(id) return function() return ns.Intel == nil or ns.Intel.RuleOn(id) end end
local function SetIntelRule(id) return function(v) if ns.Intel then ns.Intel.SetRuleOn(id, v) end end end

local OPT_Y = -4   -- Style- und Layout-Auswahl gibt es seit 2.14 nicht mehr
local options = {
    { header = L["Allgemein"] },
    { key = "replaceGuildFrame", label = L["Dieses Fenster statt Blizzard-Gildenfenster (J)"],
      changed = function() if ns.GuildWindowChoiceChanged then ns.GuildWindowChoiceChanged() end end },
    { key = "minimap",       label = L["Minimap-Knopf anzeigen"],
      changed = function() if ns.UpdateMinimap then ns.UpdateMinimap() end end },
    { key = "guildTab",      label = L["Knopf am Blizzard-Gildenfenster anzeigen"],
      changed = function() if ns.UpdateGuildTab then ns.UpdateGuildTab() end end },
    { key = "tipDetails",    label = L["Item-Tooltip: alle Einzelheiten zeigen (sonst mit Umschalt)"] },
    { key = "showItemID",    label = L["Item-ID im Item-Tooltip zeigen"] },
    { key = "perfWarn",      label = L["Leistung: einmal im Chat warnen, wenn GuildPride über 50 ms am Stück rechnet oder sehr viel speichert (/gp leistung)"] },
    { key = "testFeatures",  label = L["Tester: neue Funktionen vor allen anderen sehen (meldet dem Entwickler, dass du mittestest)"],
      show = function() return type(GuildPrideDB) == "table" and GuildPrideDB.testerId ~= nil end,
      changed = function() if ns.Tester then ns.Tester.SwitchChanged() end end },
    { header = L["Darstellung"] },
    { key = "crestGuild",    label = L["Oben das Gildenwappen statt des Fraktionslogos zeigen"],
      changed = function() if ns.UpdateCrestChoice then ns.UpdateCrestChoice() end end },
    { key = "easyRead",      label = L["Besser lesbar: größere Schrift und hellere graue Texte"],
      changed = function() if ns.ApplyReadable then ns.ApplyReadable() end end },
    { key = "colorSafe",     label = L["Farben für Farbenblinde in Listen (Blau und Orange statt Grün und Rot)"] },
    { key = "uiDensity",     label = L["Kompakte Ansicht: Menü, Einstellungen und Listenfenster enger (Listenfenster erst nach /reload)"],
      get = function() return type(GuildPrideDB) == "table" and GuildPrideDB.uiDensity == "compact" end,
      set = function(v) GuildPrideDB.uiDensity = v and "compact" or nil end,
      changed = function() ns.MenuChanged(); ns.SettingsPage:Refresh() end },
    { key = "plateColors",   label = L["Eigene Farben auf den Namensplaketten (nur für dich)"],
      changed = function() if ns.Plates then ns.Plates.RefreshAll() end end },
    { key = "dayPlanner",    label = L["Tagesplaner: Knopf „Was mache ich heute?“ auf der Übersicht (/gp heute)"],
      changed = function() if ns.RefreshUI then ns.RefreshUI() end end },
    { key = "guildDashboard", label = L["Gilden-Dashboard: Kacheln oben auf der Übersicht zeigen Wochenziel, Mitglieder online und Events, Klick öffnet die Seite"],
      changed = function() if ns.RefreshUI then ns.RefreshUI() end end },
    { key = "groupAlts",     label = L["Twinks in der Mitgliederliste unter dem Main zusammenfassen"],
      changed = function() if ns.RefreshUI then ns.RefreshUI() end end },
    { header = L["Hinweise"] },
    { key = "popup",         label = L["Meilenstein-Popups anzeigen"] },
    { key = "sound",         label = L["Sounds abspielen"] },
    { key = "memberAlerts",  label = L["Warnung bei Beitritt / Austritt"] },
    { key = "helpAlerts",    label = L["Hinweis, wenn jemand Gruppe / Quest-Hilfe sucht"] },
    { key = "publicAlerts",  label = L["Hinweis auch bei Einträgen vom Server"], public = true },
    { key = "albumShot",     label = L["Gildenalbum: beim ersten Sieg über einen Boss einen Screenshot machen"] },
    { key = "wishTooltip",   label = L["Im Item-Tooltip zeigen, wer in der Gilde das Item sucht"] },
    { key = "wishDropHint",  label = L["Bei einem Drop zeigen, wer in der Gruppe ihn sich wünscht"] },
    { key = "bossNotes",     label = L["Boss-Notizen beim Betreten einer Instanz zeigen"] },
    { header = L["Gilde"] },
    { key = "guildTasks",    label = L["Aufgabenbrett: Offiziere stellen Aufgaben ein, Mitglieder übernehmen sie (/gp aufgaben)"] },
    { key = "weeklyGoals",   label = L["Gilden-Wochenziele: eigene Dungeonläufe und besiegte Bosse der Woche zählen und mit der Gilde teilen"],
      changed = function() if ns.RefreshUI then ns.RefreshUI() end end },
    { key = "roleCheck",     label = L["Rollenabgleich: fehlende Rollen der Gruppe und passende Gildenmitglieder zeigen, eigene Rolle mit der Gilde teilen (/gp rollen)"],
      changed = function() if ns.RoleCheck and ns.RoleCheck.Button then ns.RoleCheck.Button:SetShown(GuildPrideDB.roleCheck) end end },
    { key = "roleCheckAuto", label = L["… beim Anmelden in der Gruppensuche mit Dungeon öffnen, wenn Rollen fehlen"],
      show = function() return not GuildPrideDB or GuildPrideDB.roleCheck ~= false end },
    { key = "yearReview",    label = L["Jahresrückblick der Gilde: Statistik des Jahres (/gp rueckblick, Knopf im Reiter Ziele)"],
      changed = function() if ns.RefreshUI then ns.RefreshUI() end end },
    { key = "attendanceStats", label = L["Raid-Anwesenheit: Teilnahme, Pünktlichkeit und Absagen je Mitglied und Monat erfassen und auswerten (nur Offiziere, /gp auswertung)"],
      changed = function() if ns.EventStats and ns.EventStats.Refresh then ns.EventStats.Refresh() end end },
    { key = "raidReady",     label = L["Raid-Bereitschaft: Leitern und Assistenten deiner Gruppe Haltbarkeit, Buff-Food und Tränke melden"] },
    { key = "readyWindow",   label = L["Raid-Bereitschaft öffnen, wenn ich einen Bereitschaftscheck starte"] },
    { key = "mapShow",       label = L["Gildenmitglieder mit GuildPride auf der Weltkarte zeigen"],
      changed = function() if ns.MapShowChanged then ns.MapShowChanged() end end },
    { header = L["Kommunikation"] },
    { key = "welcome",       label = L["Neue Mitglieder automatisch im Gildenchat begrüßen"] },
    { key = "welcomePack",   label = L["Willkommensfenster, wenn du einer Gilde beitrittst"] },
    { key = "whisperEnabled", label = L["Flüster-Fenster von GuildPride benutzen (aus: Flüstern nur in Blizzards Chat)"],
      changed = function() if ns.Messenger and ns.Messenger.Refresh then ns.Messenger.Refresh() end if ns.RefreshUI then ns.RefreshUI() end end },
    { key = "whisperWindow", label = L["Messenger-Fenster geht auf, wenn dich jemand anflüstert"], show = function() return not GuildPrideDB or GuildPrideDB.whisperEnabled ~= false end },
    { key = "whisperCombat", label = L["… auch im Kampf (sonst erst danach)"], show = function() return not GuildPrideDB or GuildPrideDB.whisperEnabled ~= false end },
    { key = "whisperOutgoing", label = L["Selbst flüstern (/w, R, Namensmenü) im Messenger-Fenster"], show = function() return not GuildPrideDB or GuildPrideDB.whisperEnabled ~= false end },
    { key = "whisperKnownOnly", label = L["… nur bei Gilde, Freunden und Gruppe"], show = function() return not GuildPrideDB or GuildPrideDB.whisperEnabled ~= false end },
    { key = "discordBridge", label = L["Discord-Anbindung nutzen (Events, Anmeldungen, DKP an Discord)"] },
    { key = "discordLinked", label = L["Mein Discord ist mit WoW verknüpft (Optionen > Soziales)"] },
    { key = "discordViaGuild", label = L["Discord-Zeilen immer in den Gildenchat (sonst eigener Discord-Kanal der Gilde)"] },
    { key = "discordShowRaw", label = L["Discord-Zeilen im Chat anzeigen"] },
    { key = "publicLFG",     label = L["Serverweite Gruppensuche"], public = true,
      changed = function() if ns.PublicLFGChanged then ns.PublicLFGChanged() end end },
    { key = "usageShare",    label = L["Dem Entwickler mitteilen, welche Funktionen ich benutze (nur Zähler, keine Inhalte)"],
      changed = function() if ns.Usage then ns.Usage.Changed() end end },
    { key = "errorShare",    label = L["GuildPride-Fehler automatisch an den Entwickler senden (Fehlertext, Versionen, Sprache, Umstände)"] },
    { header = L["Planung"] },
    { key = "lockouts",      label = L["Instanz-IDs: Raid-Sperren aller Charaktere, Resets und eigene Einträge (/gp ids)"] },
    { key = "lockoutRemind", label = L["… beim Einloggen an Sperren erinnern, die bald ablaufen"],
      show = function() return not GuildPrideDB or GuildPrideDB.lockouts ~= false end },
    { key = "eventPlan",     label = L["Terminvorschläge aus der Anwesenheit – nur Vorschläge, Events bleiben unverändert (Offiziere, /gp termine)"] },
    { key = "lootStats",     label = L["Raid-Loot-Analyse: Verteilung, DKP und Hinweise – nur Auswertung (Offiziere, /gp lootanalyse)"] },
    { key = "loadouts",      label = L["Ausrüstungssets je Rolle mit fehlenden Teilen und Scales-Wertung (/gp sets)"], show = Solo },
    { key = "logistics",     label = L["Twink-Logistik: Material- und Goldbedarf, Transferempfehlungen, offene Lieferungen (/gp logistik)"], show = Solo },
    { key = "farmRoutes",    label = L["Farmrouten aus deinen eigenen Sammelpunkten (/gp farm)"], show = Solo },
    { key = "collections",   label = L["Sammelziele: Reittiere, Haustiere, Ruf, Gegenstände und eigene Ziele (/gp sammlung)"], show = Solo },
    { key = "tradeBook",     label = L["Handelsbuch: Auktionsverkäufe und -käufe aus dem Briefkasten und eigene Buchungen (/gp handelsbuch)"], show = Solo },
    { key = "widget_lockouts", label = L["Übersicht „Mein Fortschritt“: Instanz-IDs"], get = Widget("lockouts"), set = SetWidget("lockouts"), changed = Changed },
    { key = "widget_craftcd", label = L["Übersicht „Mein Fortschritt“: Berufs-Abklingzeiten"], get = Widget("craftcd"), set = SetWidget("craftcd"), changed = Changed, show = Solo },
    { key = "widget_loadouts", label = L["Übersicht „Mein Fortschritt“: Ausrüstungssets"], get = Widget("loadouts"), set = SetWidget("loadouts"), changed = Changed, show = Solo },
    { key = "widget_logistics", label = L["Übersicht „Mein Fortschritt“: offene Materialtransfers"], get = Widget("logistics"), set = SetWidget("logistics"), changed = Changed, show = Solo },
    { key = "widget_collections", label = L["Übersicht „Mein Fortschritt“: Sammelziele"], get = Widget("collections"), set = SetWidget("collections"), changed = Changed, show = Solo },
    { key = "widget_tradebook", label = L["Übersicht „Mein Fortschritt“: Handelsbuch (7 Tage)"], get = Widget("tradebook"), set = SetWidget("tradebook"), changed = Changed, show = Solo },
    { key = "widget_tasks",  label = L["Übersicht „Mein Fortschritt“: Aufgabenbrett"], get = Widget("tasks"), set = SetWidget("tasks"), changed = Changed },
    { key = "widget_eventplan", label = L["Übersicht „Mein Fortschritt“: Terminvorschlag (Offiziere)"], get = Widget("eventplan"), set = SetWidget("eventplan"), changed = Changed },
    { key = "widget_lootstats", label = L["Übersicht „Mein Fortschritt“: Loot-Hinweise (Offiziere)"], get = Widget("lootstats"), set = SetWidget("lootstats"), changed = Changed },
    { key = "plan_lockouts", label = L["Tagesplaner: Instanz-IDs"], get = PlanSrc("lockouts"), set = SetPlanSrc("lockouts") },
    { key = "plan_craftcd",  label = L["Tagesplaner: Berufs-Abklingzeiten"], get = PlanSrc("craftcd"), set = SetPlanSrc("craftcd"), show = Solo },
    { key = "plan_loadouts", label = L["Tagesplaner: fehlende Set-Teile"], get = PlanSrc("loadouts"), set = SetPlanSrc("loadouts"), show = Solo },
    { key = "plan_logistics", label = L["Tagesplaner: Materialtransfers"], get = PlanSrc("logistics"), set = SetPlanSrc("logistics"), show = Solo },
    { key = "plan_farmroute", label = L["Tagesplaner: gebrauchtes Sammelgut farmen"], get = PlanSrc("farmroute"), set = SetPlanSrc("farmroute"), show = Solo },
    { key = "plan_collections", label = L["Tagesplaner: Sammelziele"], get = PlanSrc("collections"), set = SetPlanSrc("collections"), show = Solo },
    { key = "intel",         label = L["GuildPride Intelligence: Empfehlungen mit Begründung aus allen Modulen (Seite „Intelligence“, /gp intel) – nur lokal"],
      changed = function() if ns.Intel then ns.Intel.Touch() end end },
    { key = "widget_intel",  label = L["Übersicht „Mein Fortschritt“: Zahl der Empfehlungen"], get = Widget("intel"), set = SetWidget("intel"), changed = Changed, show = IntelOn },
    { key = "plan_intel",    label = L["Tagesplaner: Empfehlungen von Intelligence"], get = PlanSrc("intel"), set = SetPlanSrc("intel"), show = IntelOn },
    { key = "rule_mail",     label = L["Regel: Post läuft ab (alle Charaktere)"], get = IntelRule("mail.expiring"), set = SetIntelRule("mail.expiring"), show = IntelOn },
    { key = "rule_rankcap",  label = L["Regel: Beruf eines Twinks am Rang-Limit"], get = IntelRule("craft.rankcap"), set = SetIntelRule("craft.rankcap"), show = IntelOn },
    { key = "rule_rest",     label = L["Regel: Ruhebonus eines Twinks ist voll"], get = IntelRule("rest.full"), set = SetIntelRule("rest.full"), show = IntelOn },
    { key = "rule_stale",    label = L["Regel: Warnung bei veralteten Charakterdaten"], get = IntelRule("data.stale"), set = SetIntelRule("data.stale"), show = IntelOn },
    { key = "rule_prep",     label = L["Regel: Raid-Vorbereitung (Reparatur, Tränke, Buff-Food vor einer Zusage)"], get = IntelRule("raid.prep"), set = SetIntelRule("raid.prep"), show = IntelOn },
    { key = "rule_roles",    label = L["Regel: Rollenlücken bei Events (Offiziere und Ersteller)"], get = IntelRule("raid.roles"), set = SetIntelRule("raid.roles"), show = IntelOn },
    { key = "rule_lockout",  label = L["Regel: Zusage für einen Raid, für den du schon gespeichert bist"], get = IntelRule("raid.lockout"), set = SetIntelRule("raid.lockout"), show = IntelOn },
    { key = "rule_notes",    label = L["Regel: Boss-Notizen fehlen für einen geplanten Raid (Offiziere)"], get = IntelRule("raid.bossnotes"), set = SetIntelRule("raid.bossnotes"), show = IntelOn },
    { key = "rule_stock",    label = L["Regel: Material für die Gilde bei deinen Charakteren"], get = IntelRule("guild.stock"), set = SetIntelRule("guild.stock"), show = IntelOn },
    { key = "rule_orders",   label = L["Regel: Gildenaufträge, die du herstellen kannst"], get = IntelRule("guild.orders"), set = SetIntelRule("guild.orders"), show = IntelOn },
    { key = "rule_transfer", label = L["Regel: Material von Twinks nutzen"], get = IntelRule("economy.transfer"), set = SetIntelRule("economy.transfer"), show = IntelOn },
    { key = "rule_surplus",  label = L["Regel: Überschuss verkaufen (Preis ohne Gewähr)"], get = IntelRule("economy.surplus"), set = SetIntelRule("economy.surplus"), show = IntelOn },
    { key = "rule_collect",  label = L["Regel: Sammelziel fast geschafft"], get = IntelRule("world.collect"), set = SetIntelRule("world.collect"), show = IntelOn },
    { key = "rule_qalmost",  label = L["Regel: Questkette fast fertig"], get = IntelRule("quest.almost"), set = SetIntelRule("quest.almost"), show = IntelOn },
    { key = "rule_qtwinks",  label = L["Regel: Questgebiete für Twinks"], get = IntelRule("quest.twinks"), set = SetIntelRule("quest.twinks"), show = IntelOn },
    { key = "rule_taskmine", label = L["Regel: übernommene Aufgaben vom Aufgabenbrett"], get = IntelRule("guild.task.mine"), set = SetIntelRule("guild.task.mine"), show = IntelOn },
    { key = "rule_taskhelp", label = L["Regel: Aufgabe sucht Helfer"], get = IntelRule("guild.task.help"), set = SetIntelRule("guild.task.help"), show = IntelOn },
    { key = "rule_taskdone", label = L["Regel: fertig gemeldete Aufgaben abhaken (Offiziere)"], get = IntelRule("guild.task.review"), set = SetIntelRule("guild.task.review"), show = IntelOn },
    { key = "rule_checklist", label = L["Regel: Checkliste der Boss-Strategien vor dem Raid"], get = IntelRule("raid.checklist"), set = SetIntelRule("raid.checklist"), show = IntelOn },
    { key = "rule_conflict", label = L["Regel: Terminkonflikt zwischen zwei Zusagen"], get = IntelRule("events.conflict"), set = SetIntelRule("events.conflict"), show = IntelOn },
    { key = "rule_lootflags", label = L["Regel: Hinweise der Loot-Analyse (Offiziere)"], get = IntelRule("raid.lootflags"), set = SetIntelRule("raid.lootflags"), show = IntelOn },
    { key = "rule_craft",    label = L["Regel: Selbst herstellen statt kaufen (Preis ohne Gewähr)"], get = IntelRule("economy.craft"), set = SetIntelRule("economy.craft"), show = IntelOn },
    { key = "rule_bridge",   label = L["Regel: Zeilen des Tagesplaners übernehmen"], get = IntelRule("planner.bridge"), set = SetIntelRule("planner.bridge"), show = IntelOn },
    { header = L["Komfort"], tier = "solo" },
    { key = "dungeonMapAuto", label = L["Dungeonkarte beim Betreten eines Dungeons öffnen (/gp dkarte)"] },
    { key = "dungeonLivePos", label = L["Dungeonkarte: deine Live-Position (verfolgt dafür kurz Flugmeister, solange die Karte offen ist)"],
      changed = function() if ns.DungeonPos then ns.DungeonPos.Wake(); ns.DungeonPos.Refresh() end end },
    { key = "levelInfo",     label = L["Leveln: EP pro Stunde, Zeit bis zum nächsten Level und Ruhebonus (unter „Heute“, /gp leveln)"] },
    { key = "levelBar",      label = L["… als Balken anzeigen (verschiebbar, Rechtsklick blendet aus)"],
      changed = function() if ns.Level then ns.Level.RefreshBar() end end },
    { key = "profBar",       label = L["Berufsleiste: Fortschritt deiner Herstellungsberufe wie die EP-Leiste (verschiebbar, Rechtsklick: Beruf wählen)"],
      changed = function() if ns.ProfBar then ns.ProfBar.Refresh(true) end end },
    { key = "gatherBar",     label = L["Sammelleiste: eigene Leiste für Kräuterkunde, Bergbau, Kürschnerei und Angeln"],
      changed = function() if ns.ProfBar then ns.ProfBar.Refresh(true) end end },
    { key = "repTrack",      label = L["Ruf: Rufleiste springt zur Fraktion, bei der du gerade Ruf bekommst"] },
    { key = "repPlanner",    label = L["Ruf-Planer: Stand und Rest bis zur nächsten Stufe, Quests mit Ruf; verfolgte Fraktionen im Tagesplaner (/gp ruf)"],
      changed = function() if ns.Rep and not ns.Rep.Wanted() and ns.Rep.Window() then ns.Rep.Window():Hide() end end },
    { key = "supplyWarn",    label = L["Vorrat: Hinweis, wenn Reagenzien oder Munition deiner Klasse knapp werden"] },
    { key = "bagWarn",       label = L["Taschen: Hinweis, wenn nur noch wenige Plätze frei sind, mit Vorschlägen"] },
    { key = "dungeonCheck",  label = L["Dungeon-Check: beim Betreten warnen, wenn Reparatur, Taschenplatz, Tränke, Essen oder Reagenzien fehlen (/gp vorrat)"] },
    { key = "bagClean",      label = L["Taschen aufräumen: Knopf am Händler mit Vorschlägen zum Verkaufen, Entzaubern und Einlagern (/gp aufraeumen)"] },
    { key = "autoRepair",    label = L["Beim Händler automatisch reparieren"] },
    { key = "autoRepairGuild", label = L["… aus der Gildenbank, wenn dein Rang das darf"] },
    { key = "sellJunk",      label = L["Beim Händler Graues automatisch verkaufen"] },
    { key = "autoQuest",     label = L["Quests automatisch annehmen und abgeben (Umschalt halten: nichts automatisch)"] },
    { key = "acceptInvites", label = L["Gruppen-Einladungen von Gilde und Freunden automatisch annehmen"] },
    { key = "declineDuels",  label = L["Duell-Anfragen automatisch ablehnen"] },
    { key = "duelAllowKnown", label = L["… außer von Gilde und Freunden"] },
    { key = "hearthInfo",    label = L["Ruhestein: Ort und Abklingzeit unter „Heute“ und im Tooltip"] },
    { key = "chatLinks",     label = L["Webadressen aus dem Chat merken (/gp links zum Kopieren)"] },
    { key = "buffFood",      label = L["Buff-Food-Fenster, wenn „Satt“ fehlt oder bald ausläuft (bestes Essen für deine Klasse)"],
      changed = function() if ns.Buffs then ns.Buffs.Check() end end },
    { key = "buffFoodGroupOnly", label = L["… nur in Instanzen und Gruppen erinnern (nicht beim Questen allein)"],
      changed = function() if ns.Buffs then ns.Buffs.Check() end end },
    { key = "buffFoodReady", label = L["… beim Bereitschaftscheck erinnern, wenn „Satt“ fehlt oder unter 5 Min. hat"] },
    { key = "restReminder",  label = L["Schlafsack-/Lagerfeuer-Fenster, wenn „Gut erholt“ oder „Lagervorteile“ fehlt (beim Leveln)"],
      changed = function() if ns.Buffs then ns.Buffs.Check() end end },
    { key = "transitUI",     label = L["Abfahrten an Anlegern und Bahnsteigen zeigen (wann Schiff, Zeppelin oder Bahn kommt)"],
      changed = function() if ns.Transit and ns.Transit.SetWindow then ns.Transit.SetWindow(GuildPrideDB.transitUI) end end },
    { key = "flightTimes",   label = L["Flugzeit am Flugmeister im Tooltip zeigen (lernt echte Zeiten beim Fliegen)"] },
    { key = "flightUI",      label = L["Flug-Zähler im Flug zeigen (Restzeit bis zur Landung)"],
      changed = function() if ns.Flight and ns.Flight.SetWindow then ns.Flight.SetWindow(GuildPrideDB.flightUI) end end },
    { key = "travelTime",    label = L["Reisezeit-Rechner: schnellster Weg mit Flug, Schiff, Ruhestein oder zu Fuß (/gp reise)"] },
    { key = "levelRoute",    label = L["Levelroute im Questbuch: passende Gebiete und nächste Questgeber zur Stufe (/gp route)"],
      changed = function() if ns.QuestBook and ns.QuestBook.Refresh then ns.Try(ns.QuestBook.Refresh) end end },
    { key = "routeAuto",     label = L["Levelroute-Automatik: Quests der Route beim Ansprechen des Questgebers annehmen und fertige abgeben (Umschalt halten: nichts automatisch)"],
      changed = function() if ns.RouteUI and ns.RouteUI.Refresh then ns.Try(ns.RouteUI.Refresh) end end },
    { key = "routeAutoAccept", label = L["… Quests annehmen"] },
    { key = "routeAutoTurnin", label = L["… fertige Quests abgeben"] },
    { key = "routeAutoReward", label = L["… bei mehreren Belohnungen die beste wählen (Upgrade-Finder oder Händlerpreis)"] },
    { key = "routeTaxi",     label = L["Levelroute: Zielflugpunkt auf der Flugkarte markieren (geflogen wird nie automatisch)"] },
    { key = "questNear",     label = L["Questbuch: Hinweis, wenn ein Questgeber von deiner To-Do-Liste in der Nähe steht"] },
    { key = "questReward",   label = L["Questfenster: beste Belohnung markieren (Pfeil: Verbesserung, Münze: bester Verkaufspreis)"] },
    { key = "nextLevel",     label = L["Beim Stufenaufstieg zeigen, was die Stufe bringt (/gp aufstieg)"] },
    { key = "upgradeFinder", label = L["Upgrade-Finder: welcher Dungeon-Boss Verbesserungen für deine Ausrüstung droppt (Dungeon-Fenster, Tagesplaner, /gp upgrades)"],
      changed = function() if ns.Upgrades then ns.Upgrades.Invalidate() end if ns.RefreshUI then ns.RefreshUI() end end },
    { key = "mapNotes",      label = L["Notizzettel auf der Karte (Gilde blau, alle anderen weiß; gehen auf ~5 m auf)"],
      changed = function() if ns.Zettel then ns.Zettel.Changed() end end },
    { key = "mapNotesPublic", label = L["… auch Zettel für alle (weiß) zeigen, nicht nur die der Gilde"],
      changed = function() if ns.Zettel then ns.Zettel.Changed() end end },
    { key = "mapNotesMinimap", label = L["… Zettel in der Nähe auf der Minimap zeigen"],
      changed = function() if ns.Zettel then ns.Zettel.Changed() end end },
    -- Item-Vergleich (Scales): eigene Daten in ScalesDB, darum mit get/set statt GuildPrideDB[key]
    { key = "scalesTooltip", label = L["Item-Vergleich (Scales): Wertung im Item-Tooltip zeigen"],
      get = function() return ScalesField("tooltip") end, set = function(v) ScalesSet("tooltip", v) end, changed = ScalesChanged },
    { key = "scalesArrows", label = L["… grüner Pfeil in den Taschen an Verbesserungen"],
      get = function() return ScalesField("bagArrows") end, set = function(v) ScalesSet("bagArrows", v) end, changed = ScalesChanged },
    { key = "scalesDown", label = L["… roter Pfeil an Verschlechterungen"],
      get = function() return ScalesField("bagDown") end, set = function(v) ScalesSet("bagDown", v) end, changed = ScalesChanged },
    { key = "scalesOther", label = L["… goldener Pfeil: besser für eine andere angehakte Spezialisierung"],
      get = function() return ScalesField("bagOther") end, set = function(v) ScalesSet("bagOther", v) end, changed = ScalesChanged },
    { key = "scalesCharButton", label = L["… Knopf „Scales“ am Charakterfenster"],
      get = function() return type(ScalesDB) == "table" and not ScalesDB.charButtonHide end,
      set = function(v) ScalesSet("charButtonHide", not v) end, changed = ScalesChanged },
    { key = "scalesTalentBlend", label = L["… Bewertung nach den gesetzten Talentpunkten aller Bäume mischen (aus = nur der Baum mit den meisten Punkten)"],
      get = function() return type(ScalesDB) ~= "table" or ScalesDB.talentBlend ~= false end,
      set = function(v) if type(ScalesDB) == "table" then ScalesDB.talentBlend = v and true or false end end, changed = ScalesChanged },
    { key = "scalesWithChar", label = L["… Scales-Fenster mit dem Charakterfenster öffnen"],
      get = function() return type(ScalesDB) == "table" and ScalesDB.withCharacter ~= false end,
      set = function(v) ScalesSet("withCharacter", v) end, changed = ScalesChanged },
    { header = L["Handwerk"], tier = "solo" },
    { key = "craftCard",     label = L["Rezeptkarte am Berufsfenster (Skill-Up, Zutaten, Gewinn, Guide)"],
      changed = function() if ns.CraftCard then ns.CraftCard.SetShown(GuildPrideDB.craftCard) end end },
    { key = "craftHints",    label = L["Hinweise: Guide-Schritt geschafft, Rang-Limit, was du am Lehrer lernen solltest"] },
    { key = "craftTooltip",  label = L["Item-Tooltip: Bestand deiner Charaktere und was dein Guide noch braucht"] },
    { key = "craftBank",     label = L["Bank und Briefkasten: Knöpfe „Mats holen“, „Mats einlagern“, „Mats für Twink“"] },
    { key = "craftNPCMap",   label = L["Lehrer und Händler des gewählten Berufs auf der Weltkarte"],
      changed = function() if ns.RefreshMapPins then ns.RefreshMapPins(true) end end },
    { key = "craftTips",     label = L["Tooltips: Baupläne, Beute-Berater; Alt-Klick auf Links trackt"] },
    { key = "craftTrade",    label = L["Hinweis, wenn im Handelschannel jemand sucht, was du herstellen kannst"] },
    { key = "craftNodes",    label = L["Eigene Sammelpunkte (Bergbau, Kräuter) auf der Weltkarte"],
      changed = function() if ns.RefreshMapPins then ns.RefreshMapPins(true) end end },
    { key = "craftFish",     label = L["Angel-Leiste, wenn du eine Angel trägst"],
      changed = function() if ns.CraftFish then ns.CraftFish.Update() end end },
    { key = "craftSell",     label = L["Verkaufs-Berater im Tooltip: Händler, Auktionshaus oder behalten"] },
    { key = "craftAskServer", label = L["Serverweite Handwerksanfrage: auch Fremde mit GuildPride fragen und ihnen antworten (sie sehen nur Charaktername, Rezept und deinen Wunsch – nie Gilde oder Twinks)"],
      forever = true },
    { key = "craftAskServerAlways", label = L["… immer gleich auch serverweit fragen (sonst erst, wenn aus der Gilde 20 s niemand antwortet)"],
      forever = true, show = function() return type(GuildPrideDB) == "table" and GuildPrideDB.craftAskServer == true end },
    { key = "craftReqAuto",  label = L["Automatische Handwerksanfragen bei Levelaufstieg: GuildPride sucht Ausrüstung, die ein Gildenmitglied herstellen kann, und fragt die Handwerker (nur Gilde, über den Messenger)"] },
    { key = "craftReqUpgrades", label = L["… nur echte Verbesserungen (mindestens 10 % mehr als dein angelegtes Teil laut Scales)"],
      show = function() return type(GuildPrideDB) ~= "table" or GuildPrideDB.craftReqAuto ~= false end },
    { key = "craftReqReceive", label = L["Handwerksanfragen von Gildenmitgliedern erhalten, wenn du das Rezept kannst"] },
    { key = "craftReqSound", label = L["… Ton bei einer Handwerksanfrage und bei Antworten"] },
    { key = "craftReqTellDecline", label = L["… Chatzeile, wenn ein Handwerker deine Anfrage ablehnt"] },
    { header = L["Auktionshaus"], tier = "max" },
    { key = "ahTab",         label = L["GuildPride-Auktionshaus nutzen (aus = nur Blizzards Auktionshaus)"],
      changed = function() if ns.AH and ns.AH.SetModernUI then ns.AH.SetModernUI(GuildPrideDB.ahTab) end end },
    { key = "ahTooltip",     label = L["Auktionshauspreis im Item-Tooltip zeigen"] },
    { key = "ahTooltipWithAuctionator", label = L["Tooltip-Preis auch zeigen, wenn Auctionator geladen ist"] },
    { key = "ahTipSenders",  label = L["Tooltip: wie viele Spieler den Preis gemeldet haben"] },
    { key = "ahTipTrend",    label = L["Tooltip: Preistrend der Woche"] },
    { key = "ahTipHistory",  label = L["Tooltip: Preisverlauf (bis 30 Tage)"] },
    { key = "ahPriceHints",  label = L["Hinweis, wenn ein Angebot ungewöhnlich billig oder dein eigener Preis ungewöhnlich hoch ist (nach dem Preisverlauf)"] },
    { key = "ahTipVendor",   label = L["Tooltip: Händlerpreis"] },
    { key = "ahTipCraft",    label = L["Tooltip: Herstellkosten und Gewinn"] },
    { key = "bagMarks",      label = L["Farbmarke in den Taschen: grün Auktionshaus, gelb Händler, orange behalten, blau nachsehen"],
      changed = function() if ns.Scales and ns.Scales.Bags and ns.Scales.Bags.QueueFullRefresh then ns.Scales.Bags.QueueFullRefresh() end end },
    { key = "ahSellHint",    label = L["Verkaufs-Hinweis: Münze in den Taschen, wenn ein Preis gerade hoch ist"] },
    { key = "ahMailSummary", label = L["Briefkasten: Auktionsbriefe zusammenfassen"] },
}
-- Serverweite Gruppensuche: in Classic-Clients nicht möglich, Schalter weglassen
for i = #options, 1, -1 do
    if (options[i].public and not ns.HAS_PUBLIC_LFG) or (options[i].forever and not ns.IS_FOREVER) then table.remove(options, i) end
end
ns.SettingOptions = options   -- für Suche und Stufen (GuildPrideSearch.lua, GuildPrideTier.lua)
-- Abschnitte höherer Stufen (Light/Medium/Max) verschwinden samt Überschrift
do
    local need
    for _, o in ipairs(options) do
        if o.header then need = o.tier end
        o.tierNeed = need
    end
end
function ns.SettingVisible(o)
    if o.tierNeed and ns.TierAllows and not ns.TierAllows(o.tierNeed) then return false end
    return not o.show or o.show() and true or false
end

-- Kurzansicht: je Abschnitt nur das, was die meisten brauchen, und alles, was eigene Daten teilt.
-- Der Rest steht hinter „… weitere“ am Abschnitt oder „Alle Einstellungen zeigen“.
local TOP = {}
for key in ([[replaceGuildFrame easyRead minimap popup helpAlerts raidReady
    usageShare errorShare testFeatures mapShow publicLFG ahTooltip bagMarks craftCard craftSell transitUI mapNotes buffFood restReminder levelInfo autoRepair scalesTooltip
    plateColors whisperEnabled discordBridge weeklyGoals roleCheck lockouts]]):gmatch("%a+") do TOP[key] = true end
-- → sichtbare Zeilen in Reihenfolge, verborgene je Überschrift, verborgene insgesamt
function ns.SettingsRows(list, all, open)
    local rows, more, hidden, head = {}, {}, 0, nil
    for _, o in ipairs(list) do
        local on = ns.SettingVisible(o)   -- gerade nicht zutreffend (oder höhere Stufe): weder Zeile noch Zähler
        if o.header and not on then
            head = nil
        elseif o.header then
            head = o
            rows[#rows + 1] = o
        elseif on and (all or TOP[o.key] or (head and open[head])) then
            rows[#rows + 1] = o
        elseif on then
            hidden = hidden + 1
            if head then more[head] = (more[head] or 0) + 1 end
        end
    end
    return rows, more, hidden
end
local view = { open = {} }   -- aufgeklappte Abschnitte (nur bis zum Neuladen), query = Suchtext, footY, footH
-- Wert eines Schalters: meist GuildPrideDB[key], Schalter mit get/set haben eigene Daten (Scales)
function ns.OptGet(opt)
    if opt.get then return opt.get() and true or false end
    return type(GuildPrideDB) == "table" and GuildPrideDB[opt.key] == true   -- nur echte Schalter, nie Daten
end
function ns.OptSet(opt, on)
    if opt.set then opt.set(on and true or false) else GuildPrideDB[opt.key] = on and true or false end
    if opt.changed then opt.changed() end
end
local SetOption = ns.OptSet
local optByKey = {}
for _, o in ipairs(options) do if o.key then optByKey[o.key] = o end end
local checks = {}
for _, opt in ipairs(options) do
  if opt.header then
    -- Abschnitts-Überschrift statt Haken
    local h = settings:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
    h:SetText(opt.header)
    opt.fs = h
    -- Fläche und Rand als Texturen der Seite selbst: ein eigenes Fenster läge über den Texten
    local bg = settings:CreateTexture(nil, "BACKGROUND")
    bg:SetWidth(636); ns.Paint(bg, "steel", 0.75)
    opt.card = { bg = bg, edge = ns.Edge(settings, "edge", 0.6, 0, bg) }
    local b = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
    b:SetSize(110, 20)
    b:SetPoint("LEFT", h, "RIGHT", 12, 0)
    b:SetScript("OnClick", function() view.open[opt] = not view.open[opt] or nil; view.Layout() end)
    opt.moreBtn = b
  else
    local cb = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    local label = settings:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    label:SetText(opt.label)
    -- lange Texte in zwei Zeilen statt über den Rand (nicht, wo rechts noch ein Knopf folgt)
    if opt.key ~= "plateColors" and opt.key ~= "discordBridge" then label:SetWidth(584) end
    cb:SetScript("OnClick", function(self) SetOption(opt, self:GetChecked()) end)
    checks[opt.key] = cb
    opt.fs, opt.cb = label, cb
    -- Knopf zum Testen der Discord-Anbindung direkt neben dem Schalter
    if opt.key == "plateColors" then
        local pb = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
        pb:SetSize(110, 20)
        pb:SetPoint("LEFT", label, "RIGHT", 10, 0)
        pb:SetText(L["Farben …"])
        opt.extra = pb
        pb:SetScript("OnClick", function() if ns.Plates then ns.Plates.Toggle() end end)
    end
    if opt.key == "discordBridge" then
        local test = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
        test:SetSize(130, 20)
        test:SetPoint("LEFT", label, "RIGHT", 10, 0)
        test:SetText(L["Discord testen"])
        opt.extra = test
        test:SetScript("OnClick", function() if ns.Discord and ns.Discord.Test then ns.Discord.Test() end end)
    end
  end
end

-- Alles unter den Schaltern sitzt in einem Rahmen, der mit der Länge der Liste wandert
local foot = CreateFrame("Frame", nil, settings)
foot:SetSize(640, 1)
local FOOT = -38   -- oben in diesem Rahmen: der Knopf „Alle Einstellungen zeigen“
view.allBtn = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
view.allBtn:SetSize(300, 26)
view.allBtn:SetPoint("TOPLEFT", 4, -8)
view.allBtn:SetScript("OnClick", function() ns.SettingsShowAll(not GuildPrideDB.settingsAll) end)

function view.Layout()
    local all = type(GuildPrideDB) == "table" and GuildPrideDB.settingsAll == true
    local rows, more, hidden = ns.SettingsRows(options, all or (view.query or "") ~= "", view.open)
    local shown = {}
    local rowH = ns.Compact() and 25 or 30
    local y, head = OPT_Y, nil
    -- jeder Abschnitt liegt auf einer eigenen Karte
    local function CloseCard()
        if head then head.card.bg:SetHeight(head.y - y + 6) end
    end
    for _, opt in ipairs(rows) do
        if opt.header then
            CloseCard()
            if head then y = y - 18 end
            head = opt
            opt.card.bg:ClearAllPoints()
            opt.card.bg:SetPoint("TOPLEFT", 0, y)
        end
        shown[opt], opt.y = true, y
        local w = opt.cb or opt.fs
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", opt.cb and 8 or 12, opt.cb and y or y - 8)
        y = y - rowH
    end
    CloseCard()
    for _, opt in ipairs(options) do
        local on = shown[opt] or false
        opt.fs:SetShown(on)
        if opt.cb then opt.cb:SetShown(on) end
        if opt.extra then opt.extra:SetShown(on) end
        if opt.card then
            opt.card.bg:SetShown(on)
            for _, t in ipairs(opt.card.edge) do t:SetShown(on) end
        end
        if opt.moreBtn then
            local n = more[opt]
            local open = not all and view.open[opt]
            opt.moreBtn:SetShown((n or open) and true or false)
            opt.moreBtn:SetText(n and (L["%d weitere …"]):format(n) or L["weniger"])
        end
    end
    view.footY = y - 12
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", 0, view.footY)
    settings:SetHeight(-view.footY + (view.footH or 0))
    if settingsScroll.UpdateScrollChildRect then settingsScroll:UpdateScrollChildRect() end
    view.allBtn:SetText(all and L["Nur die wichtigsten zeigen"] or (L["Alle Einstellungen zeigen (%d weitere)"]):format(hidden))
    if view.LayoutJumps then view.LayoutJumps() end
    if view.tierBtn and ns.Tier then
        view.tierBtn:SetText((L["Stufe: %s …"]):format(ns.TierChosen() and ns.TIER_NAMES[ns.Tier()] or "Max"))
    end
end
function ns.SettingsShowAll(on)
    GuildPrideDB.settingsAll = on and true or nil
    if not on then view.open = {} end
    view.Layout()
end
function view.ScrollTo(y)
    local range = settingsScroll:GetVerticalScrollRange() or 0
    settingsScroll:SetVerticalScroll(math.min(range, math.max(0, y)))
end
-- Einen Schalter zeigen (Suche über alles): sein Abschnitt klappt auf
function ns.ShowSetting(opt)
    local head
    for _, o in ipairs(options) do
        if o.header then head = o end
        if o == opt then break end
    end
    if head then view.open[head] = true end
    view.Layout()
    if opt.y then view.ScrollTo(-opt.y - 40) end
end

do
-- Suche oben: passende Einstellungen hervorheben, andere abblenden,
-- zur ersten passenden springen (Inhalt wird unten nach "options" gefüllt)
local settingsSearch = CreateFrame("EditBox", nil, settingsPage, "InputBoxTemplate")
settingsSearch:SetSize(220, 22); settingsSearch:SetPoint("TOPLEFT", 10, -2)
settingsSearch:SetAutoFocus(false)
local settingsSearchHint = settingsSearch:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
settingsSearchHint:SetPoint("LEFT", 4, 0)
settingsSearchHint:SetText(L["Einstellung suchen …"])
do   -- kleiner Hinweis rechts neben der Suche
    local note = settingsPage:CreateFontString(nil, "OVERLAY", "GPFont_Muted")
    note:SetPoint("TOPRIGHT", -32, -6); note:SetWidth(250); note:SetJustifyH("RIGHT")
    note:SetText(L["Alles wird mit anderen GuildPride-Spielern geteilt."])
end
settingsSearch:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
settingsSearch:SetScript("OnEnterPressed", settingsSearch.ClearFocus)
ns.SettingsSearchBox = settingsSearch   -- für Tests

settingsSearch:SetScript("OnTextChanged", function(self)
    local q = strtrim(self:GetText() or ""):lower()
    settingsSearchHint:SetShown(q == "")
    if view.query ~= q then view.query = q; view.Layout() end   -- beim Suchen sind alle Schalter da
    local first
    for _, opt in ipairs(options) do
        local text = (opt.label or opt.header or ""):lower()
        local hit = q ~= "" and text:find(q, 1, true) ~= nil
        if opt.fs and not opt.fs:IsShown() then
            -- zugeklappt: Abblenden und Gelb zurücknehmen, sonst bleibt die Zeile später grau
            opt.fs:SetAlpha(1)
            if opt.cb then opt.cb:SetAlpha(1) end
            if not opt.header then opt.fs:SetTextColor(0.92, 0.90, 0.88) end
        elseif opt.fs then   -- nur sichtbare Zeilen haben ein opt.y (sonst Absturz beim Springen)
            local a = (q == "" or hit) and 1 or 0.3
            opt.fs:SetAlpha(a)
            if opt.cb then opt.cb:SetAlpha(a) end
            if hit and not opt.header then
                opt.fs:SetTextColor(1, 0.82, 0.2)
                if not first then first = opt end
            elseif not opt.header then
                opt.fs:SetTextColor(0.92, 0.90, 0.88)
            end
        end
    end
    if first and first.y then view.ScrollTo(-first.y - 40) end
end)
end

do
-- Sprungleiste: ein Knopf je Abschnitt, dazu „Menü & Größe“ ganz unten – fünf je Zeile
local n = 0
local jumps = {}
local function Jump(label, y, opt)
    local b = CreateFrame("Button", nil, settingsPage, "UIPanelButtonTemplate")
    if ns.SkinButton then ns.SkinButton(b) end
    b:SetSize(126, 20)
    b:SetText(label)
    jumps[#jumps + 1] = { b = b, opt = opt }
    local fs = b:GetFontString()
    if fs then fs:SetWidth(122); fs:SetWordWrap(false) end
    b:SetScript("OnClick", function() view.ScrollTo(y()) end)
    n = n + 1
end
for _, opt in ipairs(options) do
    if opt.header and n < 11 then Jump(opt.header, function() return -(opt.y or 0) end, opt) end   -- y gibt es erst nach dem ersten Anordnen
end
Jump(L["Menü & Größe"], function() return -(view.footY or 0) end)
function view.LayoutJumps()
    local i = 0
    for _, j in ipairs(jumps) do
        local on = not j.opt or ns.SettingVisible(j.opt)
        j.b:SetShown(on)
        if on then
            j.b:ClearAllPoints()
            j.b:SetPoint("TOPLEFT", 4 + (i % 5) * 129, -30 - math.floor(i / 5) * 23)
            i = i + 1
        end
    end
    settingsScroll:SetPoint("TOPLEFT", 0, -34 - math.ceil(i / 5) * 23)
end
-- Stufe ändern: neben der Suche oben
view.tierBtn = CreateFrame("Button", nil, settingsPage, "UIPanelButtonTemplate")
if ns.SkinButton then ns.SkinButton(view.tierBtn) end
view.tierBtn:SetSize(140, 22); view.tierBtn:SetPoint("TOPLEFT", 240, -2)
view.tierBtn:SetText("Max")
view.tierBtn:SetScript("OnClick", function() if ns.ShowTierChoice then ns.ShowTierChoice() end end)
-- Profile nach Spielstil (UI/GuildPrideProfiles.lua): Vorschau, dann übernehmen oder zurücknehmen
view.profileBtn = CreateFrame("Button", nil, settingsPage, "UIPanelButtonTemplate")
if ns.SkinButton then ns.SkinButton(view.profileBtn) end
view.profileBtn:SetSize(140, 22); view.profileBtn:SetPoint("LEFT", view.tierBtn, "RIGHT", 6, 0)
view.profileBtn:SetText(L["Spielstil …"])
view.profileBtn:SetScript("OnClick", function() if ns.Profiles then ns.Profiles.Confirm() end end)
end

local blizzBtn = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
blizzBtn:SetSize(220, 26)
blizzBtn:SetPoint("TOPLEFT", 4, FOOT - 8)
blizzBtn:SetText(L["Blizzard-Gildenfenster öffnen"])
ns.AttachBlizzardGuild(blizzBtn)

do
local backupBtn = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
backupBtn:SetSize(180, 26)
backupBtn:SetPoint("LEFT", blizzBtn, "RIGHT", 10, 0)
backupBtn:SetText(L["Datensicherung …"])
backupBtn:SetScript("OnClick", function() if ns.ToggleBackupWindow then ns.ToggleBackupWindow() end end)

-- Einrichtung erneut öffnen: welches Gildenfenster, welches Aussehen
local setupBtn = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
setupBtn:SetSize(150, 26)
setupBtn:SetPoint("LEFT", backupBtn, "RIGHT", 10, 0)
setupBtn:SetText(L["Einrichtung …"])
setupBtn:SetScript("OnClick", function() if ns.ShowSetup then ns.ShowSetup() end end)
end

-- Begrüßungstext (GuildPrideMembers.lua), {name} = neues Mitglied
local welcomeY = FOOT - 46
local welcomeLabel = foot:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
welcomeLabel:SetPoint("TOPLEFT", 4, welcomeY)
welcomeLabel:SetText(L["Begrüßungstext ({name} = neues Mitglied, {discord} und {community} = Links der Gilde)"])
-- Fehler melden: fertiger Bericht zum Kopieren (GuildPrideErrors.lua)
do
    local bugBtn = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
    bugBtn:SetSize(150, 24)
    bugBtn:SetPoint("TOPRIGHT", foot, "TOPRIGHT", -8, welcomeY + 4)
    bugBtn:SetText(L["Fehler melden …"])
    bugBtn:SetScript("OnClick", function() if ns.BugReport then ns.BugReport() end end)
    bugBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["Fehler melden"])
        GameTooltip:AddLine(L["Erstellt einen Bericht mit Version und gespeicherten Fehlern zum Kopieren und Einsenden."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bugBtn:SetScript("OnLeave", GameTooltip_Hide)
end
local welcomeBox = CreateFrame("EditBox", nil, foot, "InputBoxTemplate")
welcomeBox:SetSize(470, 22); welcomeBox:SetPoint("TOPLEFT", 10, welcomeY - 18)
welcomeBox:SetAutoFocus(false); welcomeBox:SetMaxLetters(200)
welcomeBox:SetScript("OnTextChanged", function(self, user)
    if user then GuildPrideDB.welcomeText = self:GetText() end
end)
welcomeBox:SetScript("OnEnterPressed", welcomeBox.ClearFocus)
welcomeBox:SetScript("OnEscapePressed", welcomeBox.ClearFocus)

-- Regler mit - / +: Fenstergröße, Deckkraft, Chat-Schrift
local function ApplyLook()
    frame:SetScale(GuildPrideDB.scale or 1)
    frame:SetAlpha(GuildPrideDB.alpha or 1)
end
local steppers = {}
local function Stepper(label, y, key, step, min, max, fmt, apply)
    local l = foot:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    l:SetPoint("TOPLEFT", 8, y); l:SetWidth(170); l:SetText(label)
    local minus = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
    minus:SetSize(26, 22); minus:SetPoint("LEFT", l, "RIGHT", 4, 0); minus:SetText("-")
    local value = foot:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")
    value:SetPoint("LEFT", minus, "RIGHT", 6, 0); value:SetWidth(60)
    local plus = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
    plus:SetSize(26, 22); plus:SetPoint("LEFT", value, "RIGHT", 6, 0); plus:SetText("+")
    local s = { value = value }
    function s.Show() value:SetText(fmt(GuildPrideDB[key])) end
    local function Change(d)
        local v = (GuildPrideDB[key] or min) + d
        v = math.max(min, math.min(max, math.floor(v / step + 0.5) * step))
        GuildPrideDB[key] = v
        apply(v)
        s.Show()
    end
    minus:SetScript("OnClick", function() Change(-step) end)
    plus:SetScript("OnClick", function() Change(step) end)
    steppers[#steppers + 1] = s
end
local lookY = welcomeY - 56
local function Pct(v) return ("%d %%"):format(math.floor((v or 1) * 100 + 0.5)) end
Stepper(L["Fenstergröße"], lookY, "scale", 0.05, 0.6, 2, Pct, ApplyLook)
Stepper(L["Deckkraft"], lookY - 28, "alpha", 0.05, 0.5, 1, Pct, ApplyLook)
Stepper(L["Chat-Schrift"], lookY - 56, "chatFont", 1, 10, 18, function(v) return ("%d pt"):format(v or 12) end,
    function(v) if ns.SetChatFont then ns.SetChatFont(v) end end)
Stepper(L["Event-Erinnerung"], lookY - 84, "remindMin", 5, 0, 60,
    function(v) return (v or 15) == 0 and L["aus"] or (L["%d Min."]):format(v or 15) end, function() end)

do
local b = ns.Kit.Button(foot, L["Fensterpositionen zurücksetzen"], 240, function()
    ns.Print(ns.Kit.ResetPositions() and L["Alle Fenster stehen wieder an ihrem Platz."] or L["Im Kampf nicht möglich – bitte nach dem Kampf noch einmal."])
end)
b:SetPoint("TOPLEFT", 380, lookY + 4)
end

-- Ecke unten rechts: ziehen vergrößert/verkleinert das ganze Fenster
-- (alles wächst mit, auch die Schrift). Die linke obere Ecke bleibt stehen.
do   -- eigener Block (Grenze von 200 lokalen Variablen)
local SCALE_MIN, SCALE_MAX = 0.6, 2
local grip = CreateFrame("Button", nil, frame)
grip:SetSize(18, 18)
grip:SetPoint("BOTTOMRIGHT", -3, 3)
grip:SetFrameLevel(frame:GetFrameLevel() + 50)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Ziehen: Fenster größer oder kleiner"])
    GameTooltip:AddLine(L["Rechtsklick: zurück auf 100 %"], 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
grip:SetScript("OnLeave", GameTooltip_Hide)
local function KeepTopLeft(left, top, scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
end
local function ShowSteppers() for _, st in ipairs(steppers) do st.Show() end end
grip:RegisterForClicks("RightButtonUp")
grip:SetScript("OnClick", function()
    local sc = frame:GetScale()
    local left, top = frame:GetLeft() * sc, frame:GetTop() * sc
    GuildPrideDB.scale = 1
    frame:SetScale(1)
    KeepTopLeft(left, top, 1)
    ns.Kit.SavePosition(frame, "GuildPrideFrame")
    ShowSteppers()
end)
grip:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" then return end
    local sc = frame:GetScale()
    -- Lage in UIParent-Einheiten (unabhängig von der eigenen Skalierung)
    local left, top = frame:GetLeft() * sc, frame:GetTop() * sc
    local uiScale = UIParent:GetEffectiveScale()
    self:SetScript("OnUpdate", function()
        local cx, cy = GetCursorPosition()
        cx, cy = cx / uiScale, cy / uiScale
        local new = math.max((cx - left) / frame:GetWidth(), (top - cy) / frame:GetHeight())
        new = math.max(SCALE_MIN, math.min(SCALE_MAX, new))
        if math.abs(new - frame:GetScale()) > 0.005 then
            frame:SetScale(new)
            KeepTopLeft(left, top, new)
        end
    end)
end)
grip:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    GuildPrideDB.scale = math.floor(frame:GetScale() * 100 + 0.5) / 100
    ns.Kit.SavePosition(frame, "GuildPrideFrame")
    ShowSteppers()
end)
end

local lookFrame = CreateFrame("Frame")
lookFrame:RegisterEvent("PLAYER_LOGIN")
lookFrame:SetScript("OnEvent", function()
    ApplyLook()
    -- im Fenster sitzen sichere Knöpfe: im Kampf nicht verschieben
    if not InCombatLockdown() then ns.Kit.KeepPosition(frame, "GuildPrideFrame") end
end)

-- Werbetext, Bewerbungen und Notiz-Vorlagen: Reiter "Verwaltung" (GuildPrideAdmin.lua)
local baseY = lookY - 124

-- Menü anpassen: Reiter zeigen/ausblenden, umbenennen, verschieben, Startreiter.
-- Die Zeilen entstehen erst beim ersten Öffnen, weil andere Dateien ihre
-- Reiter nach dieser Datei anlegen.
local menuY = baseY
Section(foot, L["Menü anpassen"], nil, menuY)
local menuHint = foot:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
menuHint:SetPoint("TOPLEFT", 4, menuY - 26)
menuHint:SetWidth(620); menuHint:SetJustifyH("LEFT")
menuHint:SetText(L["Haken = sichtbar, Name ändern, Pfeile = Reihenfolge in der Gruppe, Start = beim Öffnen gezeigt. Rechtsklick auf einen Menüpunkt links: Favorit."])
menuHint:SetTextColor(0.75, 0.72, 0.68)
local menuRows = {}

local RefreshMenuRows
local function MoveTab(index, dir)
    local list = MenuTabs()
    local other = index + dir
    -- nur innerhalb der Gruppe
    if not list[index] or not list[other] or list[index].group ~= list[other].group then return end
    list[index], list[other] = list[other], list[index]
    for i, tab in ipairs(list) do
        if tab.group == list[index].group then MenuEntry(tab, true).order = i * 10 end
    end
    ns.MenuChanged()
    RefreshMenuRows()
end

local function ArrowButton(parent, up)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(24, 24)
    local base = "Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. (up and "Up" or "Down")
    b:SetNormalTexture(base .. "-Up")
    b:SetPushedTexture(base .. "-Down")
    b:SetDisabledTexture(base .. "-Disabled")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    return b
end

local function BuildMenuRow(i)
    local row = {}
    row.show = CreateFrame("CheckButton", nil, foot, "UICheckButtonTemplate")
    row.show:SetSize(26, 26)   -- Platz: RefreshMenuRows
    row.show:SetScript("OnClick", function(self)
        local tab = row.tab
        if not tab then return end
        MenuEntry(tab, true).hide = not self:GetChecked() or nil
        ns.MenuChanged()
        RefreshMenuRows()
    end)
    row.name = CreateFrame("EditBox", nil, foot, "InputBoxTemplate")
    row.name:SetSize(200, 22); row.name:SetPoint("LEFT", row.show, "RIGHT", 12, 0)
    row.name:SetAutoFocus(false); row.name:SetMaxLetters(24)
    row.name:SetScript("OnTextChanged", function(self, user)
        local tab = row.tab
        if not user or not tab then return end
        local text = strtrim(((self:GetText() or ""):gsub("|", "")))
        MenuEntry(tab, true).name = (text ~= "" and text ~= tab.defaultLabel) and text or nil
        ns.MenuChanged()
    end)
    row.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    row.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    row.name:SetScript("OnEditFocusLost", function(self)
        if row.tab then self:SetText(row.tab.label) end
    end)
    row.orig = foot:CreateFontString(nil, "OVERLAY", "GPFont_TextSmall")
    row.orig:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
    row.orig:SetWidth(150); row.orig:SetJustifyH("LEFT")
    row.orig:SetTextColor(0.6, 0.58, 0.55)
    row.up = ArrowButton(foot, true)
    row.up:SetPoint("LEFT", row.name, "RIGHT", 168, 0)
    row.up:SetScript("OnClick", function() MoveTab(row.index, -1) end)
    row.down = ArrowButton(foot, false)
    row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
    row.down:SetScript("OnClick", function() MoveTab(row.index, 1) end)
    row.start = CreateFrame("CheckButton", nil, foot, "UIRadioButtonTemplate")
    row.start:SetPoint("LEFT", row.down, "RIGHT", 16, 0)
    row.start:SetScript("OnClick", function()
        -- Nochmal klicken: kein fester Start mehr (zuletzt offener Reiter)
        if row.tab then
            GuildPrideDB.startTab = GuildPrideDB.startTab ~= row.tab.key and row.tab.key or nil
        end
        RefreshMenuRows()
    end)
    row.startText = foot:CreateFontString(nil, "OVERLAY", "GPFont_Text")
    row.startText:SetPoint("LEFT", row.start, "RIGHT", 4, 0)
    row.startText:SetText(L["Start"])
    row.group = foot:CreateFontString(nil, "OVERLAY", "GPFont_TextBold")   -- Gruppe über ihrem ersten Eintrag
    row.group:SetPoint("BOTTOMLEFT", row.show, "TOPLEFT", 4, 4)
    ns.Paint(row.group, "heading")
    row.widgets = { row.show, row.name, row.orig, row.up, row.down, row.start, row.startText, row.group }
    menuRows[i] = row
    return row
end

local menuReset = CreateFrame("Button", nil, foot, "UIPanelButtonTemplate")
menuReset:SetSize(200, 24)
menuReset:SetText(L["Menü zurücksetzen"])
menuReset:SetScript("OnClick", function()
    GuildPrideDB.menu = nil
    GuildPrideDB.startTab = nil
    ns.MenuChanged()
    RefreshMenuRows()
end)

function RefreshMenuRows()
    local list = MenuTabs()
    local startKey = GuildPrideDB.startTab
    local y = menuY - 48
    for i = 1, #list do
        local row = menuRows[i] or BuildMenuRow(i)
        local tab = list[i]
        row.tab, row.index = tab, i
        for _, w in ipairs(row.widgets) do w:Show() end
        local first = not list[i - 1] or list[i - 1].group ~= tab.group
        local last = not list[i + 1] or list[i + 1].group ~= tab.group
        row.group:SetShown(first)
        row.group:SetText(ns.Nav.GroupLabel(tab.group))
        if first then y = y - 26 end
        row.show:ClearAllPoints()
        row.show:SetPoint("TOPLEFT", 4, y)
        y = y - 30
        row.show:SetChecked(not TabHidden(tab))
        if not row.name:HasFocus() then row.name:SetText(tab.label) end
        local def = tab.defaultLabel
        row.orig:SetText(tab.label ~= def and ("(" .. def .. ")") or "")
        row.up:SetEnabled(not first)
        row.down:SetEnabled(not last)
        -- Start gibt es nur für Seiten, nicht für Einträge, die ein anderes Fenster öffnen
        row.start:SetShown(tab.id ~= nil)
        row.startText:SetShown(tab.id ~= nil)
        row.start:SetChecked(startKey == tab.key)
    end
    for i = #list + 1, #menuRows do
        menuRows[i].tab = nil
        for _, w in ipairs(menuRows[i].widgets) do w:Hide() end
    end
    menuReset:ClearAllPoints()
    menuReset:SetPoint("TOPLEFT", 10, y - 8)
    view.footH = -(y - 68)
    foot:SetHeight(view.footH)
end

view.footH = -(menuY - 800)   -- bis zum ersten Öffnen geschätzt
foot:SetHeight(view.footH)
view.Layout()

function settingsPage:Refresh()
    RefreshMenuRows()
    view.Layout()
    MarkStyle()
    for key, cb in pairs(checks) do cb:SetChecked(ns.OptGet(optByKey[key])) end
    for _, s in ipairs(steppers) do s.Show() end
    if not welcomeBox:HasFocus() then
        local w = GuildPrideDB.welcomeText
        welcomeBox:SetText((w and w ~= "") and w or (ns.WELCOME_DEFAULT or ""))
    end
end
ns.SettingsPage = settingsPage

-- Dieselben Schalter im WoW-Menü (Optionen -> AddOns -> GuildPride)
-- Ältere Classic-Clients ohne neues Settings-Menü: alte Interface-Optionen
if (Settings and Settings.RegisterCanvasLayoutCategory) or InterfaceOptions_AddCategory then
    local panel = CreateFrame("Frame")
    panel.name = "GuildPride"
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("GuildPride")
    -- Die Schalter passen nicht in Blizzards Fenster: Inhalt scrollt unter dem Titel
    -- (panel.body; als Feld statt lokaler Variable wegen der 200-Lokale-Grenze dieser Datei)
    panel.scroll = ns.NewScroll(panel)
    panel.scroll:SetPoint("TOPLEFT", 0, -40)
    panel.scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    panel.body = CreateFrame("Frame", nil, panel.scroll)
    panel.body:SetSize(600, #options * 32 + 60)
    panel.scroll:SetScrollChild(panel.body)
    panel.scroll:SetScript("OnSizeChanged", function(self, w) if w and w > 0 then panel.body:SetWidth(w) end end)
    local panelChecks = {}
    -- Schalter mit show gibt es nur im GuildPride-Fenster
    local always = {}
    for _, opt in ipairs(options) do if not opt.show then always[#always + 1] = opt end end
    panel.rows = {}
    for i, opt in ipairs(always) do
      if opt.header then
        local h = panel.body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 20, -4 - (i - 1) * 32 - 8)
        h:SetText(opt.header)
        panel.rows[#panel.rows + 1] = { opt = opt, w = h, x = 20, dy = -8 }
      else
        local cb = CreateFrame("CheckButton", nil, panel.body, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", 16, -4 - (i - 1) * 32)
        local label = panel.body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        label:SetText(opt.label)
        cb:SetScript("OnClick", function(self) SetOption(opt, self:GetChecked()) end)
        panelChecks[opt.key] = cb
        panel.rows[#panel.rows + 1] = { opt = opt, w = cb, x = 16, dy = 0, label = label }
      end
    end
    local open = CreateFrame("Button", nil, panel.body, "UIPanelButtonTemplate")
    open:SetSize(220, 26)
    open:SetPoint("TOPLEFT", 20, -4 - #options * 32 - 12)
    open:SetText(L["Gildenfenster öffnen"])
    open:SetScript("OnClick", function()
        if SettingsPanel then HideUIPanel(SettingsPanel) end
        if InterfaceOptionsFrame then HideUIPanel(InterfaceOptionsFrame) end
        if not frame:IsShown() then ns.ToggleUI() end
    end)
    panel:SetScript("OnShow", function()
        if not GuildPrideDB then return end
        local i = 0
        for _, r in ipairs(panel.rows) do
            local on = ns.SettingVisible(r.opt)
            r.w:SetShown(on)
            if r.label then r.label:SetShown(on) end
            if on then
                r.w:ClearAllPoints()
                r.w:SetPoint("TOPLEFT", r.x, -4 - i * 32 + r.dy)
                i = i + 1
            end
        end
        for key, cb in pairs(panelChecks) do cb:SetChecked(ns.OptGet(optByKey[key])) end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "GuildPride")
        Settings.RegisterAddOnCategory(category)
        ns.SettingsCategory = category
    else
        InterfaceOptions_AddCategory(panel)
        ns.SettingsPanel = panel
    end
end
