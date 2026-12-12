# GuildPride Intelligence – Roadmap

Status: **fertig** (in diesem Stand gebaut und getestet, außerhalb des Spiels) · **teilweise** · **offen** · **nicht möglich**.

| Phase | Inhalt | Status |
|---|---|---|
| 0 | Repository-Audit (`INTELLIGENCE_AUDIT.md`) | fertig |
| 1–2 | Architektur, Datenquellen | fertig |
| 3 | Intelligence Core (Register, Adapter, Zwischenspeicher) | fertig |
| 4 | Regel-Engine, Bewertung, Empfehlungsspeicher | fertig |
| 5 | Persönliche Intelligence | teilweise |
| 6 | Raid Intelligence | teilweise |
| 7 | Guild Intelligence | teilweise |
| 8 | Economy Intelligence | teilweise |
| 9 | World Intelligence | teilweise |
| 10 | Internes Modulregister | fertig (nur interne Module) |
| 11 | UI-Integration (Seite, Übersicht, Planer, Einstellungen) | fertig |
| 12 | Tests und Leistung | fertig (außerhalb des Spiels) |
| 13 | Doku, Version, CHANGELOG | fertig; README offen (anderer Strang) |

## Je Funktion

| Funktion | Stand | Nächster Schritt |
|---|---|---|
| Charakter-Zentrale 2.0 | teilweise: einheitliches Modell + Karte auf der Intelligence-Seite | eigene Ansicht mit Vergleich je Spalte |
| Talentplaner | nicht möglich (einzelne Talente) / offen (Punkte je Baum vergleichen) | im Spiel prüfen, was `C_Traits` je Knoten liefert (Selbsttest) |
| Quest-Intelligence über Twinks | fertig (2.65): Stand angefangener Ketten je Charakter in `questBookSum.ch`, Tooltip „Deine anderen Charaktere“, Regeln `quest.almost` und `quest.twinks` | Fraktion/Volk der Twinks beim Stufenabgleich berücksichtigen (wird seit 2.65 mit gespeichert) |
| Tages- und Wochenplanung | teilweise: vier Stufen mit Gründen, Fristen, Status; Zeitsumme unter „Als Nächstes“ (2.65) | Zeitschätzung für mehr Regeln und Planer-Quellen |
| Raid-Aufstellungs-Assistent | teilweise: Rollenlücken je Event aus `Inst.Need` | Buff-/Debuff-Abdeckung nur mit belegter Klassenliste |
| Boss-Strategie-Datenbank | fertig (2.66): Phasen, Rollen, Warnung, Checkliste als Zeilen im BOS-Text (kein neues Format), Haken lokal, Regel `raid.checklist` | Platz: BOS-Text bleibt auf 600 Zeichen |
| Raid-Verbrauchsplaner | teilweise: Vorbereitung vor Zusage (Haltbarkeit, Tränke, Food) | Bedarf je Boss/Rolle von Hand pflegen, Bestand über Twinks |
| Raid-Auswertung | vorhanden (Loot-Analyse, PR 16) | Hinweise als Empfehlung für Offiziere |
| Gilden-Aufgabenbrett | fertig (2.66): `Guild/GuildPrideTasks.lua`, Nachrichten TKO/TKC/TKQ, Regeln `guild.task.mine`, `guild.task.help`, `guild.task.review` | Verknüpfung mit Materialliste (Aufgabe = Material liefern) |
| Gildenbank-Bedarfsplanung | teilweise: „du hast, was die Gilde sucht“ | zugesagte vs. gelieferte Mengen |
| Gilden-Event-System 2.0 | teilweise: Rollenlücken, Terminvorschläge (PR 16) | Vorlagen, Konflikte zwischen Terminen |
| Wall of Fame | vorhanden als Jahresrückblick (`/gp rueckblick`: Erstkills, Meilensteine, häufigste Teilnehmer, Ehrentitel) | nicht doppelt bauen; höchstens eine Kachel, die den Rückblick öffnet |
| Handelsbuch | fertig (2.65): `Comfort/GuildPrideTradeBook.lua`, Auktionsrechnungen aus der Post + Hand-Buchungen, Herkunft je Eintrag | Handel per Handelsfenster automatisch (TRADE_*-Ereignisse prüfen) |
| Herstellungs-Auftragsbörse | teilweise: „Auftrag, den du herstellen kannst“ mit Zutaten | Materialbedarf in den Auftrag |
| Material- und Wirtschaftsplanung | teilweise: Transfers, Überschuss, „Selbst herstellen statt kaufen“ (`economy.craft`, 2.65) | Sammeln als dritter Weg (Farmrouten-Wert) |
| Farmrouten, Sammelziele | vorhanden (PR 16), Regel „fast geschafft“ | Verknüpfung mit Wegpunkten |
| Persönliche Wegpunkte | offen | Liste eigener Wegpunkte auf Basis `CraftNPC.Waypoint` |
| Inventar- und Post-Intelligence | teilweise: Post läuft ab, Transfers | Reservierungen |

## Erforderliche Tests im Spiel

Siehe `INTELLIGENCE_REPORT.md`, Abschnitt „Manuelle Tests“.
