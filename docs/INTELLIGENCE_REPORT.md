# GuildPride Intelligence – Abschlussbericht (Versionen 2.64.0 bis 2.67.0, Entwurf)

Branch `claude/project-thread-8zralc`, PR #17 (Basis: PR #16 / 2.63.0). Nicht gemergt, nicht getaggt. **Nicht im Spiel getestet.**
Jeder Abschnitt liegt zum Testen in Uwes Addon-Ordner; Merge, Tag und Release erst nach seinem Spieltest und Okay.

## Umgesetzte Funktionen

**2.64.0 – Intelligence-Kern und Seite**
- Modulregister mit Abhängigkeiten und Zuständen, Datenadapter, deterministische Regel-Engine, Bewertung mit Gründen und vier
  Stufen, Empfehlungsspeicher (Erledigt, Ignoriert, Verschoben, Nicht mehr relevant) mit Fingerabdruck, Zwischenspeicher mit
  Invalidierung über Ereignisse, Sperre gegen Kreise, kein Rechnen im Kampf, leichte/volle Auswertung („schwere“ Regeln).
- Seite „Intelligence“ (`/gp intel`), Kachel auf „Planung“, Zeile auf „Mein Fortschritt“, Tagesplaner-Quelle, Einstellungen je
  Regel, Selbsttest-Punkt `intel`, Leistungs-Monitor.

**2.65.0 – lokal**
- Handelsbuch (`/gp handelsbuch`): Auktionsrechnungen aus dem Briefkasten (jeder Brief einmal) und eigene Buchungen.
- Questbuch merkt angefangene Ketten je Charakter; Tooltip „Deine anderen Charaktere“.
- Zeitsumme unter „Als Nächstes“.

**2.66.0 – Gilde**
- Aufgabenbrett (`/gp aufgaben`) mit neuen Gildennachrichten TKO/TKC/TKQ (Uwe hat den neuen Nachrichten zugestimmt).
- Boss-Strategien: Phasen, Rollen, Warnung, Checkliste als Zeilen im bestehenden BOS-Text; Haken lokal.

**2.67.0 – Abschluss**
- Charakter-Zentrale (`/gp zentrale`): alle Charaktere, sortierbar, mit Talentpunkten je Baum und Questbuch-Stand.
- Kacheln „Charakter-Zentrale“ und „Ruhmeshalle“ (öffnet den vorhandenen Jahresrückblick – nichts doppelt gebaut).
- README um 2.63–2.67 ergänzt.

**Regeln (23):** `planner.bridge`, `mail.expiring`, `craft.rankcap`, `rest.full`, `data.stale`, `raid.prep`, `raid.roles`,
`raid.lockout`, `raid.bossnotes`, `raid.checklist`, `raid.lootflags`, `events.conflict`, `guild.stock`, `guild.orders`,
`guild.task.mine`, `guild.task.help`, `guild.task.review`, `economy.transfer`, `economy.surplus`, `economy.craft`,
`world.collect`, `quest.almost`, `quest.twinks` – jede einzeln abschaltbar (Einstellungen › Planung).

## Wiederverwendet statt neu gebaut

Tagesplaner und seine Quellen, `ns.Widgets`, `ns.Store`, `ns.AddPlannerSource`, Lockouts, CraftCooldowns, Loadouts, Logistics,
Collections, Twinks, Craft (`CheapestPrice`), Today/Events, Instances (`Need`), Ready, BossNotes (Nachrichtenformat unverändert),
Stock (Muster für das Aufgabenbrett), LootStats (`Analyze`/`Flags`), Questbuch (`questBookSum`), Jahresrückblick
(= Wall of Fame), Talentpunkte (`ns.TalentTrees`, C_Traits), Kartenbaukasten, ListWindow, Selbsttest, Lokalisierung.

## Neue Dateien

`Core/GuildPrideIntel.lua`, `Core/GuildPrideIntelRules.lua`, `Core/GuildPrideIntelMore.lua`, `UI/GuildPrideIntelUI.lua`,
`UI/GuildPrideCharCenter.lua`, `Comfort/GuildPrideTradeBook.lua`, `Guild/GuildPrideTasks.lua`, `Raid/GuildPrideBossPlan.lua`,
Tests `tests/intel.lua`, `tests/intelmore.lua`, `tests/tasks.lua`, `tests/finish.lua`, Doku `docs/INTELLIGENCE_*.md`.

## SavedVariables

- `GuildPrideDB.intelData` v1 (Status, abgeschaltete Regeln/Module) und `GuildPrideDB.tradeBook` v1 über `ns.Store`:
  Migration bereinigt, ist wiederholbar und lässt neuere Versionen unberührt.
- Neue Felder in bestehenden Tabellen (rückwärtskompatibel, nur ergänzt): `questBookSum[Char].ch/faction`, `twinkInfo[Char].tal`.
- Neu, lokal: `bossChecks`, `charCenterSort`. Gildendaten: `GuildTable("tasks")`, `GuildTable("taskClaims")`.
- Schalter `intel`, `tradeBook`, `guildTasks` (Standard an).

## Kommunikation

Nur das Aufgabenbrett sendet (TKO nur Offiziere mit passender ID, von anderen erst bei zwei gleichen Meldungen; TKC nur direkt
vom Spieler, in `NO_RELAY`; TKQ gedrosselt in `ASKS`). Alles andere bleibt lokal. Keine automatische Post, kein Gold, keine
Lootvergabe, keine DKP-Buchung.

## Testergebnisse (außerhalb des Spiels)

- `lua5.1 tests/run.lua`: 867 bestanden, 0 fehlgeschlagen (Ausgangsstand vor Intelligence: 832).
- `lua5.1 tests/windows.lua`: 631 Schritte ohne Fehler, 21 Reiter.
- `luacheck .`: 0 Warnungen / 0 Fehler in 309 Dateien. CI (luacheck) auf GitHub grün bis 2.66.0.
- Leistung (50 Twinks, außerhalb des Spiels): leichte Auswertung ~0,7 ms, volle ~30 ms (größtenteils Tagesplaner), aus dem
  Zwischenspeicher < 0,001 ms. Im Spiel zeigt `/gp leistung` den echten Wert.

## Bekannte Einschränkungen

- Twink-Daten sind der Stand vom letzten Einloggen (ab 14 Tagen „veraltet“, nie „Muss heute“).
- Handelsbuch: Verkaufszeit = Briefablauf − 30 Tage; Handel über das Handelsfenster wird nicht erfasst.
- Questgebiete für Twinks sind eine Schätzung (Stufe der Ketten, nicht Fraktion/Volk des Twinks).
- Boss-Strategien: weiterhin höchstens 600 Zeichen je Notiz (ältere Versionen schneiden sonst ab).
- Aufgabenbrett sehen nur Spieler mit 2.66 oder neuer.
- Einzelne Talente: in Forever nicht nachgewiesen, daher nur Punkte je Baum.

## Nicht umgesetzt (bewusst)

Einzelner Talentplaner (API nicht nachgewiesen), Buff-/Debuff-Abdeckung im Raid (bräuchte Spielmechanik-Annahmen),
Verbrauchsbedarf je Boss, Gildenbank zugesagt/geliefert, Event-Vorlagen, Handelsfenster im Handelsbuch, Sammeln als dritter
Weg im Kostenvergleich, persönliche Wegpunktliste, Reservierungen, externe Plugins (laut Auftrag ausgeschlossen).

## Erforderliche Tests im Spiel

Entwickler-Testliste, Kategorien „Intelligence“, „Handelsbuch“, „Questbuch“, „Aufgabenbrett“, „Boss-Notizen“, „Planung“
(Versionen 2.64.0–2.67.0), dazu `/gp selbsttest` › `intel`. Für das Aufgabenbrett ein zweiter Spieler mit 2.66+.

## Nächste Schritte

1. Uwe testet im Spiel; Fehler werden zuerst in seinem Ordner behoben.
2. Nach seinem Okay: PR #16, dann PR #17 mergen und taggen (Release über CurseForge/Wago).
