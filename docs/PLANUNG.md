# Planungs-Werkzeuge (ab 2.63.0)

Acht Werkzeuge, die auf vorhandenen GuildPride-Daten aufbauen. Alle stehen auf der Seite **Planung** (Gruppe Aktivitäten),
lassen sich unter **Einstellungen › Planung** einzeln ausschalten und liefern auf Wunsch eine Zeile für die Übersichtskarte
„Mein Fortschritt“ und für den Tagesplaner (`/gp heute`). Gerechnet wird nur beim Öffnen und bei passenden Spielereignissen,
nie in einer Dauerschleife.

| Werkzeug | Befehl | Datei | Schalter | Stufe |
|---|---|---|---|---|
| Instanz-IDs und Resets | `/gp ids` | `Dungeons/GuildPrideLockouts.lua` | `lockouts`, `lockoutRemind`, `lockoutShare` | Gilde |
| Berufs-Abklingzeiten | `/gp cds` | `Crafting/GuildPrideCraftCooldowns.lua` (+ `GuildPrideCraftMini.lua`) | – | Medium |
| Ausrüstungssets je Rolle | `/gp sets` | `Comfort/GuildPrideLoadouts.lua` | `loadouts` | Medium |
| Terminvorschläge (Offiziere) | `/gp termine` | `Events/GuildPrideEventPlan.lua` | `eventPlan` | Gilde |
| Twink-Logistik | `/gp logistik` | `Crafting/GuildPrideLogistics.lua` | `logistics` | Medium |
| Farmrouten | `/gp farm` | `Crafting/GuildPrideFarmRoute.lua` | `farmRoutes` | Medium |
| Sammelziele | `/gp sammlung` | `Comfort/GuildPrideCollections.lua` | `collections` | Medium |
| Loot-Analyse (Offiziere) | `/gp lootanalyse` | `Raid/GuildPrideLootStats.lua` | `lootStats` | Gilde |

Gemeinsame Bausteine: `Core/GuildPrideModules.lua` (versionierte Tabellen, Countdown, Übersichts-Zeilen `ns.Widgets`,
Eingabe-Dialog, Tagesplaner-Quellen `ns.AddPlannerSource`), Seite „Planung“ in `Guild/GuildPrideHubs.lua`.

## Gespeicherte Daten

Alle neuen Tabellen liegen in `GuildPrideDB` (account-weit) und tragen eine Version `v`. Beim ersten Zugriff einer Sitzung
läuft die Migration (`ns.Store`): sie bereinigt kaputte Einträge und ist beliebig oft wiederholbar. Ist `v` größer als die
eigene Version (Rückkehr zu einer älteren GuildPride-Version), bleibt die Tabelle unangetastet.

| Schlüssel | Inhalt |
|---|---|
| `lockoutData` (v1) | Sperren je Charakter `{ t, level, class, guild, list, manual }` |
| `loadoutData` (v1) | Sets je Charakter `{ name, role, boss, t, items = { [Slot] = { id, link } } }` |
| `logisticsData` (v1) | Bedarf von Hand, Lieferungen `{ id, from, to, item, n, base, state }`, Goldbewegungen, Berufsrang |
| `farmRouteData` (v1) | Gespeicherte Routen (nur Einstellungen: Gebiet, Beruf, Item) |
| `collectionData` (v1) | Ziele `{ id, kind, ref, target, name, char, have, last, lastT, doneAt }` |
| `craftChars[Name].cdm` | Manuelle Berufs-Abklingzeiten |
| `dashWidgets`, `plannerOff`, `plannerDone` | Ausgeblendete Übersichts-Zeilen, abgeschaltete Planer-Quellen, heute Abgehaktes |
| Gildentabelle `lockouts` | Freigegebene Sperren anderer Mitglieder (nur mit `lockoutShare`, 8 Tage) |

Die Schalter-Namen und die Daten-Namen sind absichtlich verschieden (`lockouts`/`lockoutData`, `logistics`/`logisticsData`),
damit ein Schalter nie Daten überschreibt. Bestehende Tabellen wurden nicht umgebaut; es gibt keine nicht rückwärtskompatible
Änderung. Neue Addon-Nachrichten: nur `LKO`/`LKQ` (Sperren teilen/abfragen, nicht weitergeleitet, nur an Gildenmitglieder).

## Grenzen (bewusst)

- **Instanz-IDs**: Sperren anderer Charaktere sind der Stand vom letzten Einloggen. Ohne `lockoutShare` wird nichts gesendet.
- **Abklingzeiten**: Nur die drei Arten, die das Spiel verrät (Transmutieren, Mondstoff, Salzstreuer); alles andere von Hand.
- **Sets**: Anlegen nur außerhalb des Kampfs über `C_Item.EquipItemByName`; Teile in der Bank werden nur als „in der Bank“ gemeldet.
- **Terminvorschläge**: Schätzung aus erfasster Anwesenheit, geglättet; ändert keine Events, legt nur auf Klick einen Dialog vor.
- **Logistik**: Bestände anderer Charaktere vom letzten Einloggen. Kein Postversand; „vermutlich angekommen“ ist nur ein Hinweis,
  erledigt ist eine Lieferung erst nach Bestätigung.
- **Farmrouten**: Nur selbst abgebaute Vorkommen (keine fremde Datenbank). Wert je Runde rechnet mit 2 Stück je Vorkommen (Annahme,
  so angezeigt); ob ein Vorkommen gerade da ist, weiß niemand.
- **Sammelziele**: Spielzeug, Erfolge, Titel nur als eigenes Ziel von Hand. Für Twinks gilt der zuletzt gelesene Stand.
- **Loot-Analyse**: Zählt nur, was GuildPride gesehen hat (Loot-Verlauf ab „selten“, DKP-Buch, erfasste Anwesenheit).
  Hinweise sind Anlass zum Nachsehen, kein Urteil. Keine Lootvergabe, keine Änderung an DKP.

## Geprüfte Spiel-Funktionen (WoW Forever 1.60.1, warcraft.wiki.gg)

`RequestRaidInfo`, `UPDATE_INSTANCE_INFO`, `GetNumSavedInstances`, `GetSavedInstanceInfo`, `GetSavedInstanceEncounterInfo`,
`C_DateAndTime.GetSecondsUntilDailyReset`/`GetSecondsUntilWeeklyReset`, `C_MountJournal.GetMountIDs`/`GetMountInfoByID`,
`C_PetJournal.GetNumPets`, `GetNumCompanions`, `C_EquipmentSet.*`, `C_Item.EquipItemByName`, `C_Item.GetItemCount` (mit Bank),
`C_Item.GetItemInfoInstant`. Nicht in Forever: das globale `EquipItemByName` (wird nicht benutzt).
`/gp selbsttest` prüft im Spiel unter „planning“, ob die Funktionen da sind und die Module laden.

## Tests

`lua5.1 tests/run.lua` (Dateien `tests/lockouts.lua`, `craftcd.lua`, `loadouts.lua`, `eventplan.lua`, `logistics.lua`,
`farmroute.lua`, `collections.lua`, `lootstats.lua`, `planning.lua`), `lua5.1 tests/windows.lua` (Fenster, Einstellungen,
Seite „Planung“), `luacheck .`. Im Spiel: Testpunkte der Kategorie „Planung“ in der Testliste (Entwicklerfenster › „Testliste“).

## GuildPride Intelligence (ab 2.64.0)

Die Seite **Intelligence** (`/gp intel`) verbindet diese Werkzeuge und weitere Module zu Empfehlungen mit Begründung.
Sie liest nur über Adapter und speichert nur Status in `GuildPrideDB.intelData` (v1). Aufbau, Bewertung und Datenquellen:
`docs/INTELLIGENCE_ARCHITECTURE.md`, `docs/INTELLIGENCE_DATA_SOURCES.md`; Stand und offene Punkte: `docs/INTELLIGENCE_ROADMAP.md`.

## Handelsbuch (ab 2.65.0)

`/gp handelsbuch` (Schalter `tradeBook`, ab Medium), Datei `Comfort/GuildPrideTradeBook.lua`, gespeichert in
`GuildPrideDB.tradeBook` (v1, höchstens 2000 Einträge, älter als 400 Tage fällt weg). Bucht beim offenen Briefkasten
Auktionsrechnungen (`GetInboxInvoiceInfo`: `seller` = Verkauf mit Erlös nach Gebühr, `buyer` = Kauf; `seller_temp_invoice`
erst, wenn das Geld da ist). Doppelte Buchung verhindert das Merkmal Art|Gegenstand|Menge|Gegenüber|Betrag plus Ablaufzeit
des Briefs (±3 Std.). Verkaufszeit = Ablauf − 30 Tage (die genaue Zeit verrät die Rechnung nicht). Eigene Buchungen:
„+12g Notiz“ / „-3g 50s Notiz“. Jeder Eintrag trägt seine Herkunft (`mail`/`hand`). Nichts wird gesendet, nichts aus dem
Briefkasten genommen. Tests: `tests/intelmore.lua`.
