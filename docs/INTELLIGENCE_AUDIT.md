# GuildPride Intelligence – Repository-Audit (Phase 0)

Stand: 12.12.2026, Branch `claude/project-thread-8zralc` auf Basis von PR 16 (`claude/project-thread-hzv5ok`, Version 2.63.0,
noch nicht gemergt). Grundlage ist der **Quellcode** (alle Lua-Dateien der TOC, Kopfkommentare und öffentliche Funktionen),
nicht das README. Ausgangslage der Prüfungen vor jeder Änderung: `lua5.1 tests/run.lua` 832 bestanden, `tests/windows.lua`
606 Schritte ohne Fehler, `luacheck .` 0 Warnungen in 297 Dateien.

Legende Status: **V** = vollständig vorhanden · **T** = teilweise vorhanden · **G** = geplant, noch nicht implementiert ·
**N** = neu erforderlich · **X** = technisch nicht möglich oder in Forever 1.60.1 nicht zuverlässig nachweisbar.

## 1. Bestandsaufnahme nach Bereichen

| Bereich | Status | Dateien | Daten (SavedVariables) | UI | API-Grenzen / Risiken |
|---|---|---|---|---|---|
| Charakterverwaltung, Twinks | T | `Comfort/GuildPrideTwinks.lua`, `Guild/GuildPrideAusweis.lua` | `twinkInfo[Char] = { class, level, money, rest, zone, t, mail }` | `/gp twinks` (Listenfenster) | Twinks = Stand vom letzten Einloggen; keine einheitliche Sicht mit Berufen/IDs/Sets |
| Charakterdaten, Ausrüstung | T | `Comfort/GuildPrideLoadouts.lua`, `Scales/*` | `loadoutData` (v1) | `/gp sets` | Ausrüstung anderer Charaktere nur über gespeicherte Sets |
| Scales, Ausrüstungsvergleich | V | `Scales/*.lua`, `Dungeons/GuildPrideUpgrades.lua` | `ScalesDB`, `ScalesCharDB` | Tooltip, `/gp upgrades` | Secret Values im Kampf (`C.Num`) |
| Talente | T | `Core/GuildPrideTalents.lua` | – (live) | – | Forever hat kein `GetTalentTabInfo`; nur Punkte je Baum über `C_Traits` (Selbsttest 10.12.). Einzelne Talente: **X** |
| Quests, Questfortschritt | T | `Quests/*` | `questBook[Char].done` (nur **manuelle** Haken), Spielstand nur live | Questbuch, Levelroute, Abgabe | Abschluss anderer Charaktere wird nicht gespeichert → über Twinks **N** (Schnappschuss beim Einloggen) |
| Berufe, Rezepte | V | `Crafting/GuildPrideCraftCore.lua`, `GuildPrideCrafts.lua`, Guides, Katalog, Lücken | `craftChars[Char] = { profs, known, items }` | `/gp handwerk` | – |
| Berufs-Cooldowns | V (PR 16) | `Crafting/GuildPrideCraftMini.lua`, `GuildPrideCraftCooldowns.lua` | `craftChars[Char].cd`, `.cdm` | `/gp cds` | Nur Transmutieren, Mondstoff, Salzstreuer automatisch |
| Materialien, Materialtracker | V | `Crafting/GuildPrideCraftTracker.lua`, `GuildPrideLogistics.lua` | `craftTrack[Char]`, `logisticsData` (v1) | Tracker, `/gp logistik` | Bestand anderer Charaktere = letzter Stand |
| Inventar, Taschen | T | `Comfort/GuildPrideBagClean.lua`, `GuildPrideSupplies.lua`, `Crafting/GuildPrideCraftSell.lua` | `craftChars[Char].items` | `/gp aufraeumen` | Reservierung von Material: **N** |
| Post, Transfers | T | `Comfort/GuildPrideTwinks.lua` (Ablauf), `Crafting/GuildPrideCraftBank.lua`, `GuildPrideLogistics.lua` | `twinkInfo.mail`, `logisticsData.transfers` | Briefkasten-Knopf „Mats für Twink“ | Kein automatischer Versand (bewusst) |
| Auktionshaus, Preisverlauf | V | `AuctionHouse/*` | `GuildPrideAHDB` | eigenes AH-Fenster | Kein Kauf-/Verkaufsbuch: Handelsbuch **N** |
| Gold, Wirtschaft | T | `Twinks` (Gold je Char), `Logistics` (Goldnotizen), `CraftExtras` (Gewinn) | – | – | Kein Goldverlauf |
| Gildenmitglieder | V | `Guild/*`, `Events/GuildPrideEventStats.lua` | Gildentabellen (`ns.GuildTable`) | Gildenfenster | – |
| Gildenbank, Bestand | T | `Guild/GuildPrideBank.lua`, `Raid/GuildPrideStock.lua` | `GuildTable("bank")`, `GuildTable("bankStock")` | `/gp bank`, `/gp material` | Nur beim Öffnen der Gildenbank lesbar |
| Gildenaufgaben, -ziele | T | `Guild/GuildPrideGoals.lua`, `GuildPrideWeekly.lua`, `Raid/GuildPrideStock.lua` | Gildentabellen | Reiter Ziele, Material | Aufgabenbrett mit Verantwortlichen/Fristen: **N** |
| Events, Anmeldungen | V | `Events/*` | `GuildTable("events")` mit `signups[Name] = { s, r }` | Reiter Events | – |
| Raid-Aufstellung, Rollen | V | `Events/GuildPrideRoster.lua`, `GroupFinder/GuildPrideRoleCheck.lua`, `Dungeons/GuildPrideInstances.lua` (`Inst.Need`) | – | Aufstellung, `/gp rollen` | Einladen nur per Klick |
| Raidbereitschaft, Gruppen-CDs | V | `Raid/GuildPrideReady.lua`, `Raid/GuildPrideCooldowns.lua` | – | `/gp bereit`, `/gp abklingzeiten` | Addon-Nachrichten im Bosskampf gesperrt |
| Bossnotizen | T | `Raid/GuildPrideBossNotes.lua` | `GuildTable` Notizen (Freitext) | `/gp boss` | Phasen/Rollen/Checklisten-Struktur: **N** |
| Loot, Wunschliste, DKP | V | `Raid/GuildPrideLoot.lua`, `GuildPrideWishlist.lua`, `GuildPrideDKP.lua`, `GuildPrideLootStats.lua` (PR 16) | Gildentabellen | DKP, Wünsche, `/gp lootanalyse` | Keine automatische Vergabe (bewusst) |
| Rares, Sammelziele, Wegpunkte | T | `Rares/*`, `Comfort/GuildPrideCollections.lua` (PR 16), `Map/GuildPrideZettel.lua`, `ns.CraftNPC.Waypoint` | `GuildPrideRaresDB`, `collectionData` | Rares-Fenster, `/gp sammlung`, Zettel | Persönliche Wegpunktliste: **N** |
| Reisen, Reisezeiten | V | `Travel/*` | `flightLog`, Transit | `/gp reise` | – |
| Tages-/Wochenplaner | T | `Comfort/GuildPridePlanner.lua` (+ PR-16-Quellen) | `plannerOff`, `plannerDone` | `/gp heute` | Keine Stufen (Muss/Empfohlen/…), Erledigt nur für heute, keine Begründungen |
| Dashboard, Suche | V | `UI/GuildPrideOverview.lua`, `GuildPrideDashboard.lua`, `GuildPrideSearch.lua`, `ns.Widgets` (PR 16) | `dashWidgets` | Übersicht, Lupe | – |
| SavedVariables, Migration | V | `Core/GuildPride.lua`, `Core/GuildPrideModules.lua` (`ns.Store`), `Core/GuildPrideBackup.lua` | `GuildPrideDB`, `GuildPrideBackupDB` | `/gp sicherung` | Sicherung kopiert ganz `GuildPrideDB` – neue Tabellen sind automatisch dabei |
| Kommunikation | V | `Net/*`, `Core/GuildPride.lua` (`ns.On`, `ns.Queue`, NO_RELAY) | – | – | Neue Kanäle nicht nötig |
| Einstellungen, Stufen, Rechte | V | `UI/GuildPrideSettingsUI.lua`, `Core/GuildPrideTier.lua`, `ns.IsOfficer` | `ns.DEFAULTS` | Einstellungen | – |
| Optionale Module | T | `Core/GuildPrideModules.lua` (Store, Widgets, Planer-Quellen) | – | Seite „Planung“ | Kein Register mit Abhängigkeiten/Status: **N** |

## 2. Abgleich der Erweiterungen

### Bereits geplant (PR 16, Version 2.63.0) – nicht neu bauen

| # | Erweiterung | Status | Umsetzung | Nutzung durch Intelligence |
|---|---|---|---|---|
| 1 | Instanz-ID- und Reset-Manager | V | `Dungeons/GuildPrideLockouts.lua` (`/gp ids`) | Adapter `lockouts`, Planer-Quelle |
| 2 | Berufs-Cooldown-Manager | V | `Crafting/GuildPrideCraftCooldowns.lua` (`/gp cds`) | Adapter `craftcd`, Planer-Quelle |
| 3 | Ausrüstungsset- und Loadout-Manager | V | `Comfort/GuildPrideLoadouts.lua` (`/gp sets`) | Adapter `loadouts` |
| 4 | Gilden-Event-Zeitplanung | V | `Events/GuildPrideEventPlan.lua` (`/gp termine`) | Adapter `eventplan` (nur Offiziere) |
| 5 | Twink-Post- und Materiallogistik | V | `Crafting/GuildPrideLogistics.lua` (`/gp logistik`) | Adapter `logistics`, Basis für Regeln Material/Gildenmaterial |
| 6 | Farmrouten-Planer | V | `Crafting/GuildPrideFarmRoute.lua` (`/gp farm`) | Planer-Quelle |
| 7 | Sammlungs- und Sammelziel-Manager | V | `Comfort/GuildPrideCollections.lua` (`/gp sammlung`) | Adapter `collections` |
| 8 | Raid-Loot-Verteilungsanalyse | V | `Raid/GuildPrideLootStats.lua` (`/gp lootanalyse`) | Adapter `lootstats` (Offiziere) |

Alle acht sind im Spiel **nicht getestet** (PR 16 wartet auf Uwes Spieltest).

### Diskutierte Erweiterungen

| Erweiterung | Matrix | Vorhanden | Notwendige Erweiterung | Risiko |
|---|---|---|---|---|
| GuildPride Intelligence | N | Planer + Widgets als Vorstufe | Kern, Regeln, Empfehlungsspeicher, Seite | gering (nur lokal, nur lesen) |
| Internes Modulregister | N | `ns.Widgets`, `ns.AddPlannerSource` | Register mit Abhängigkeiten, Status, Schalter | gering |
| Charakter-Zentrale 2.0 | T | Twinks, Craft, Lockouts, Loadouts, Logistik getrennt | einheitliches Charaktermodell + Karte | gering |
| Talentplaner, Skill-Vergleich | T / X | Punkte je Baum (`ns.TalentTrees`) | Vergleich der Baumverteilung möglich; einzelne Talente in Forever nicht nachgewiesen | hoch → zuerst Selbsttest im Spiel |
| Questfortschritt über Twinks | N | Questbuch nur für eingeloggten Charakter | Schnappschuss erledigter Questbuch-Quests je Charakter | mittel (Laufzeit beim Login, Datenmenge) |
| Raid-Aufstellungs-Assistent | T | Aufstellung, Rollenabgleich, `Inst.Need` | Rollenlücken als Empfehlung (umgesetzt), Buff-Abdeckung offen | gering |
| Boss-Strategie-Datenbank | T | Boss-Notizen (Freitext, synchronisiert) | Struktur (Phasen, Rollen, Checkliste) | mittel (Nachrichtenformat ändern) |
| Raid-Verbrauchsplaner | T | Bereitschaft (eigene Tränke/Elixiere/Food), Vorrat | Bedarf je Boss/Rolle fehlt | mittel (keine verlässliche Bedarfsdatenbank) |
| Handelsbuch | N | Briefkasten-Zusammenfassung, Preisverlauf | Kauf/Verkauf-Buchungen (Briefkasten + manuell) | mittel |
| Herstellungs-Auftragsbörse | T | Gildenaufträge (ORD/ORA) | Material-/Rezept-Verknüpfung als Regel (umgesetzt: „du kannst das herstellen“) | gering |
| Gildenbank-Bedarfsplanung | T | Materialliste mit Zusagen und Bankbestand | Regel „du hast, was die Gilde sucht“ (umgesetzt) | gering |
| Persönliches Wegpunkt-System | T | einzelne Wegpunkte (`CraftNPC.Waypoint`), Zettel | Liste eigener Wegpunkte | gering |
| Intelligenter Inventar-Assistent | T | Aufräumen, Verkaufs-Berater, Vorrat | Reservierung | gering |
| Post-Manager 2.0 | T | Ablaufende Post je Charakter, Logistik | Regel „Post läuft ab“ (umgesetzt) | gering |
| Gilden-Aufgabenbrett | N | Ziele, Materialliste | Aufgaben mit Verantwortlichen, Fristen, Sync | mittel (neue Addon-Nachricht) |
| Gilden-Event-System 2.0 | T | Events, Statistik, Terminvorschläge | Rollenprognose als Empfehlung (umgesetzt), Vorlagen offen | gering |
| Gilden-Wall-of-Fame | T | Album, Meilensteine, Jubiläen, Jahresrückblick | gemeinsame Ansicht | gering |

## 3. Wichtige Befunde

1. **Der Tagesplaner ist schon eine einfache Regel-Engine**: Quellen liefern Zeilen mit `prio`, `id`, `char`, `click`. Intelligence
   baut darauf auf (Adapter `planner`) statt eine zweite Liste zu führen. Neue Regeln laufen nur dort, wo eine Planer-Quelle
   fehlt (Querverbindungen zwischen Modulen).
2. **Kein Speicher für „erledigt/ignoriert“ über den Tag hinaus** und keine Begründungen – das ergänzt Intelligence.
3. **Twink-Daten sind immer ein alter Stand**. Jede Empfehlung, die darauf beruht, muss das Alter zeigen.
4. **Keine neue Kommunikation nötig**: Alle Regeln lesen nur, was schon lokal oder in Gildentabellen liegt.
5. **Rollenbedarf je Gruppengröße ist schon definiert** (`ns.Instances.Need`) – keine neue Annahme nötig.

## 4. Nicht umsetzbar oder offen (ehrlich)

- Einzelne Talente auslesen: In Forever 1.60.1 nicht nachgewiesen (nur Punkte je Baum).
- Gildenbank ohne Öffnen lesen: API nicht vorhanden.
- Post automatisch versenden: verboten/gewollt nicht (nur Benutzerentscheidung).
- Spielmechanik-Bedarf an Verbrauchsgütern je Boss: keine belegte Datenquelle → nur von Hand.
