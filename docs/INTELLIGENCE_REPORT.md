# GuildPride Intelligence – Abschlussbericht (Version 2.64.0, Entwurf)

Branch `claude/project-thread-8zralc`, PR #17 (Basis: PR #16 / 2.63.0). Nicht gemergt, nicht getaggt. **Nicht im Spiel getestet.**

## Umgesetzte Funktionen

- Intelligence-Kern: Modulregister mit Abhängigkeiten und Zuständen, Datenadapter, deterministische Regel-Engine, Bewertung
  mit Gründen und vier Stufen, Empfehlungsspeicher (Erledigt, Ignoriert, Verschoben, Nicht mehr relevant) mit Fingerabdruck,
  Zwischenspeicher mit Invalidierung, Sperre gegen Kreise, kein Rechnen im Kampf.
- 14 Regeln: Brücke zum Tagesplaner; Post läuft ab; Beruf eines Twinks am Rang-Limit; Ruhebonus voll; veraltete
  Charakterdaten; Raid-Vorbereitung; Rollenlücken bei Events; Zusage trotz Instanz-ID; fehlende Boss-Notizen; Material für die
  Gilde; Gildenaufträge herstellen; Material von Twinks; Überschuss verkaufen; Sammelziel fast geschafft.
- Charaktermodell `I.Characters()` (Charakter-Zentrale, Karte auf der Seite).
- Seite „Intelligence“ (Aktivitäten, `/gp intel`, `/gp empfehlungen`), Kachel auf „Planung“, Zeile auf „Mein Fortschritt“,
  Tagesplaner-Quelle `intel`, Einstellungen (Hauptschalter, je Regel, Übersicht, Planer), Selbsttest-Punkt `intel`,
  Leistungs-Monitor, 8 Testpunkte für die Entwickler-Testliste.

## Wiederverwendet

Tagesplaner und seine Quellen, `ns.Widgets`, `ns.Store`, `ns.AddPlannerSource`, Lockouts, CraftCooldowns, Loadouts,
Logistics, Collections, Twinks, Craft, Today/Events, Instances (`Need`), Ready, BossNotes, Stock, AH-Aufträge und -Preise,
Kartenbaukasten (`ns.CardColumns`), Leistungs-Monitor, Selbsttest, Lokalisierung.

## Geänderte Dateien

`GuildPrideForever.toc` (3 Dateien, Version 2.64.0), `Core/GuildPride.lua` (Standard `intel = true`), `Core/GuildPrideTier.lua`
(`intel` in allen Stufen), `UI/GuildPrideNav.lua` (Eintrag 48), `UI/GuildPrideCards.lua` (Rechtsklick und Tooltip je Zeile,
rückwärtskompatibel), `UI/GuildPrideSettingsUI.lua`, `Guild/GuildPrideHubs.lua` (Kachel), `Dev/GuildPrideSelfTest.lua`,
`Dev/GuildPrideDevTest.lua`, `Locale/GuildPrideLocale.lua` (151 englische Texte), `CHANGELOG.md`, `UI/GuildPrideNewsData.lua`
(erzeugt), `docs/PLANUNG.md`, `tests/run.lua`, `tests/selftest.lua`, `tests/windows.lua` (`debugstack` im Nachbau).

## Neue Dateien

`Core/GuildPrideIntel.lua`, `Core/GuildPrideIntelRules.lua`, `UI/GuildPrideIntelUI.lua`, `tests/intel.lua`,
`docs/INTELLIGENCE_AUDIT.md`, `docs/INTELLIGENCE_ARCHITECTURE.md`, `docs/INTELLIGENCE_DATA_SOURCES.md`,
`docs/INTELLIGENCE_ROADMAP.md`, dieser Bericht.

## SavedVariables und Migration

- `GuildPrideDB.intelData` v1 `{ status, rulesOff, modulesOff }` über `ns.Store`: Migration entfernt ungültige Einträge,
  ist wiederholbar, lässt neuere Versionen unberührt. Bestehende Tabellen wurden nicht verändert.
- Schalter `intel` (Standard an); Übersichtszeile `dashWidgets.intel`, Planer-Quelle `plannerOff.intel` (bestehende Tabellen).

## Neue Schnittstellen

`ns.Intel`: `RegisterModule`, `RegisterAdapter`, `RegisterRule`, `Evaluate(now, force, { full })`, `Touch`, `Score`,
`SetStatus`, `Visible`, `Explain`, `Characters`, `ModuleState`, `SetModuleOn`, `SetRuleOn`, `OpenPage`. Keine neue
Addon-Nachricht, kein neuer Kanal.

## Testergebnisse (außerhalb des Spiels)

- `lua5.1 tests/run.lua`: 847 bestanden, 0 fehlgeschlagen (vorher 832; 15 neue in `tests/intel.lua`: Regel-Engine,
  Bewertung, fehlende Quellen, abgeschaltete/fehlende Module, Doppel, Status, Nicht mehr relevant, Migration und kaputte
  Daten, große Datenmengen, leicht/voll und Kreis, unbekannte Werte, 0/1/60 Charaktere, Raid-Regeln, Gilde/Logistik,
  keine Kommunikation, fehlende Spiel-Funktionen, Tagesplaner-Quelle).
- `lua5.1 tests/windows.lua`: 610 Schritte ohne Fehler, 21 Reiter.
- `luacheck .`: 0 Warnungen / 0 Fehler in 301 Dateien; `luac5.1 -p` für alle geänderten Dateien.

## Leistung (Lua 5.1 außerhalb des Spiels, 50 Twinks)

Leichte Auswertung 0,7 ms, volle Auswertung 30 ms (überwiegend der Tagesplaner selbst), aus dem Zwischenspeicher
< 0,001 ms. Im Spiel nicht gemessen; `/gp leistung` zeigt den echten Wert.

Nebenbefund: Im Fenstertest fehlte `debugstack`; der Platzhalter ließ die Fehlerbereinigung endlos laufen. Mit Nachbau läuft
der Fenstertest in 2 s statt 8 s. Im Spiel gibt es `debugstack`, dort betrifft das nichts.

## Bekannte Einschränkungen

- Twink-Daten sind der Stand vom letzten Einloggen (als „veraltet“ markiert ab 14 Tagen).
- „Gildenauftrag herstellen“ kennt nur Rezepte, deren Ergebnis das Spiel schon einmal verraten hat.
- Raid-Vorbereitung prüft nur den eingeloggten Charakter und nur das nächste Event mit Zusage.
- Rollenlücken nur für Tanks und Heiler (Bedarf aus `ns.Instances.Need`), nur Offiziere und Ersteller.
- Überschuss-Preise sind Momentaufnahmen und als Schätzung markiert.

## Nicht umgesetzt (siehe Roadmap)

Talentplaner (einzelne Talente in Forever nicht nachweisbar), Quests über Twinks, Boss-Strategien mit Phasen,
Verbrauchsbedarf je Boss, Handelsbuch, Gilden-Aufgabenbrett, Wall of Fame, persönliche Wegpunktliste, Reservierungen,
Kaufen-/Herstellen-/Sammeln-Vergleich, Eventvorlagen.

## Erforderliche Tests im Spiel

Die 8 Punkte der Kategorie „Intelligence“ in der Entwickler-Testliste (`intelseite`, `intelklick`, `intelstatus`,
`intelraid`, `intelrollen`, `intelgilde`, `intelaus`, `intelleistung`) und `/gp selbsttest` › `intel`.

## Empfohlene nächste Schritte

1. PR #16 im Spiel testen und mergen, dann PR #17 testen.
2. Questabschlüsse je Charakter speichern (Grundlage für Quest-Intelligence).
3. Handelsbuch mit Briefkasten-Verkäufen und manuellen Buchungen.
4. Boss-Notizen strukturieren (Phasen, Rollen, Verbrauch) und daraus den Verbrauchsplaner speisen.
5. README um Intelligence ergänzen, sobald der README-Strang fertig ist.
