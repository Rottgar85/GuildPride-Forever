# GuildPride Intelligence – Roadmap

Status: **fertig** (in diesem Stand gebaut und getestet, außerhalb des Spiels) · **teilweise** · **offen** · **nicht möglich**.

| Phase | Inhalt | Status |
|---|---|---|
| 0 | Repository-Audit (`INTELLIGENCE_AUDIT.md`) | fertig |
| 1–2 | Architektur, Datenquellen | fertig |
| 3 | Intelligence Core (Register, Adapter, Zwischenspeicher) | fertig |
| 4 | Regel-Engine, Bewertung, Empfehlungsspeicher | fertig |
| 5 | Persönliche Intelligence | fertig (Rest siehe unten: einzelne Talente) |
| 6 | Raid Intelligence | fertig (Rest: Buff-Abdeckung, Verbrauch je Boss) |
| 7 | Guild Intelligence | fertig (Rest: Gildenbank zugesagt/geliefert, Event-Vorlagen) |
| 8 | Economy Intelligence | fertig (Rest: Handelsfenster, Sammeln als dritter Weg) |
| 9 | World Intelligence | teilweise (Sammelziele; eigene Wegpunkte offen) |
| 10 | Internes Modulregister | fertig (nur interne Module) |
| 11 | UI-Integration (Seite, Übersicht, Planer, Einstellungen) | fertig |
| 12 | Tests und Leistung | fertig (außerhalb des Spiels) |
| 13 | Doku, Version, CHANGELOG, README | fertig (2.67.0) |

## Je Funktion

| Funktion | Stand | Nächster Schritt |
|---|---|---|
| Charakter-Zentrale 2.0 | fertig (2.67): `/gp zentrale`, sortierbar je Spalte, Talentpunkte und Questbuch-Stand je Charakter | – |
| Talentplaner | fertig (2.68): `Talents/`, Builds je Charakter, Markierung im Talentfenster, Regeln `talent.open`, `talent.deviation`, `talent.nobuild`, `talent.twinks`; Doku docs/TALENTPLANER.md | Spieltest in Forever: Reihen-Sperren und Kantenarten im Selbsttest bestätigen; Scales rechnet Talente nicht ein |
| Quest-Intelligence über Twinks | fertig (2.65): Stand angefangener Ketten je Charakter in `questBookSum.ch`, Tooltip „Deine anderen Charaktere“, Regeln `quest.almost` und `quest.twinks` | Fraktion/Volk der Twinks beim Stufenabgleich berücksichtigen (wird seit 2.65 mit gespeichert) |
| Tages- und Wochenplanung | teilweise: vier Stufen mit Gründen, Fristen, Status; Zeitsumme unter „Als Nächstes“ (2.65) | Zeitschätzung für mehr Regeln und Planer-Quellen |
| Raid-Aufstellungs-Assistent | teilweise: Rollenlücken je Event aus `Inst.Need` | Buff-/Debuff-Abdeckung nur mit belegter Klassenliste |
| Boss-Strategie-Datenbank | fertig (2.66): Phasen, Rollen, Warnung, Checkliste als Zeilen im BOS-Text (kein neues Format), Haken lokal, Regel `raid.checklist` | Platz: BOS-Text bleibt auf 600 Zeichen |
| Raid-Verbrauchsplaner | teilweise: Vorbereitung vor Zusage (Haltbarkeit, Tränke, Food) | Bedarf je Boss/Rolle von Hand pflegen, Bestand über Twinks |
| Raid-Auswertung | fertig: Loot-Analyse (PR 16), Hinweis „oft da, nichts bekommen“ als Empfehlung für Offiziere (`raid.lootflags`, 2.67) | – |
| Gilden-Aufgabenbrett | fertig (2.66): `Guild/GuildPrideTasks.lua`, Nachrichten TKO/TKC/TKQ, Regeln `guild.task.mine`, `guild.task.help`, `guild.task.review` | Verknüpfung mit Materialliste (Aufgabe = Material liefern) |
| Gildenbank-Bedarfsplanung | teilweise: „du hast, was die Gilde sucht“ | zugesagte vs. gelieferte Mengen |
| Gilden-Event-System 2.0 | teilweise: Rollenlücken, Terminvorschläge (PR 16), Terminkonflikte eigener Zusagen (`events.conflict`, 2.67) | Vorlagen für Events |
| Wall of Fame | fertig: Jahresrückblick (`/gp rueckblick`) + Kachel „Ruhmeshalle“ auf der Seite Planung (2.67) | – |
| Handelsbuch | fertig (2.65): `Comfort/GuildPrideTradeBook.lua`, Auktionsrechnungen aus der Post + Hand-Buchungen, Herkunft je Eintrag | Handel per Handelsfenster automatisch (TRADE_*-Ereignisse prüfen) |
| Herstellungs-Auftragsbörse | teilweise: „Auftrag, den du herstellen kannst“ mit Zutaten | Materialbedarf in den Auftrag |
| Material- und Wirtschaftsplanung | teilweise: Transfers, Überschuss, „Selbst herstellen statt kaufen“ (`economy.craft`, 2.65) | Sammeln als dritter Weg (Farmrouten-Wert) |
| Farmrouten, Sammelziele | vorhanden (PR 16), Regel „fast geschafft“ | Verknüpfung mit Wegpunkten |
| Persönliche Wegpunkte | offen | Liste eigener Wegpunkte auf Basis `CraftNPC.Waypoint` |
| Inventar- und Post-Intelligence | teilweise: Post läuft ab, Transfers | Reservierungen |

## Erforderliche Tests im Spiel

Siehe `INTELLIGENCE_REPORT.md`, Abschnitt „Manuelle Tests“.
