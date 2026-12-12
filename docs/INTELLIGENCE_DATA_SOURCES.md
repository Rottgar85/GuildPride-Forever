# GuildPride Intelligence – Datenquellen

Jeder Adapter liest nur, was das Modul schon führt. „Alter“ = wie aktuell die Daten sein können.

| Adapter | Modul (Register) | Liefert | Herkunft | Alter / Qualität |
|---|---|---|---|---|
| `chars` | `twinks` | `I.Characters()` (einheitliches Charaktermodell) | `twinkInfo`, `craftChars`, `lockoutData`, `loadoutData`, `logisticsData`, Berufs-Abklingzeiten | eingeloggt: live; Twinks: letzter Login, ab 14 Tagen „veraltet“ |
| `events` | `events` | Gildenevents der nächsten 7 Tage mit Zusagen und Rollen | `ns.Today.Upcoming` → `GuildTable("events")` | synchronisiert über die Gilde |
| `lockouts` | `lockouts` | Modul `ns.Lockouts` (`Chars`, `Active`) | `RequestRaidInfo`/`GetSavedInstanceInfo` | Twinks: letzter Login |
| `logistics` | `logistics` | Modul `ns.Logistics` (`Chars`, `Have`, `Needs`, `Plan`, `OpenTransfers`) | Item-Tracker, Bedarf, Bestände | Twinks: letzter Login |
| `ready` | `ready` | `ns.Ready.Status()` – Haltbarkeit, Tränke, Elixiere, Buff-Food | Taschen und Ausrüstung, live | nur eingeloggter Charakter, erst gelesen, wenn ein Event ansteht |
| `bossnotes` | `bossnotes` | Modul `ns.BossNotes` (`For`, `Open`) | Gildennotizen | synchronisiert |
| `stock` | `stock` | `ns.Stock.List()` – offene Materialziele mit Zusagen und Bankbestand | Materialliste der Gilde | Bankbestand vom letzten Öffnen der Gildenbank |
| `orders` | `orders` | `ns.AH.Orders()` – Gildenaufträge | ORD/ORA-Abgleich | 14 Tage |
| `craft` | `craft` | Modul `ns.Craft` (`Chars`, `Reagents`) | Berufsfenster | Rezept-Ergebnis nur, wenn das Spiel es einmal verraten hat |
| `prices` | `ah` | Modul `ns.AH` (`PriceFor`, `Money`) | eigene Scans, geteilte Preise | Preis mit Zeitpunkt; älter als 7 Tage → „veraltet“; nur ab Stufe Max |
| `planner` | `planner` | Modul `ns.Planner` (alle Quellen außer `intel`) | Events, Heute, Quests, Dungeons, Berufe, Ziele, Rares, Upgrades, Abgabe, Ruf, Planungs-Werkzeuge | wie die Quelle |

`collections` liest die Regel „Sammelziel fast geschafft“ direkt über `ns.Collections.List` (Stand je Ziel mit Zeitpunkt).

## Regeln und ihre Quellen

| Regel | Bereich | Quellen | Öffnet |
|---|---|---|---|
| `planner.bridge` | je Zeile | planner | was die Planer-Zeile öffnet |
| `mail.expiring` | Persönlich | chars | `/gp twinks` |
| `craft.rankcap` | Persönlich | chars | `/gp handwerk` |
| `rest.full` | Persönlich | chars | `/gp twinks` |
| `data.stale` | Warnungen | chars | `/gp twinks` |
| `raid.prep` | Raid | events, ready | Raid-Bereitschaft |
| `raid.roles` | Raid | events (+ `ns.Instances.Need`) | Reiter Events |
| `raid.lockout` | Raid | events, lockouts | `/gp ids` |
| `raid.bossnotes` | Raid (Offiziere) | events, bossnotes | `/gp boss` |
| `guild.stock` | Gilde | stock, logistics | `/gp material` |
| `guild.orders` | Gilde | orders, craft | Gildenaufträge |
| `economy.transfer` | Wirtschaft | logistics | `/gp logistik` |
| `economy.surplus` | Wirtschaft | logistics, prices | `/gp aufraeumen` |
| `world.collect` | Welt | (Sammelziele) | `/gp sammlung` |

## Nicht genutzte oder nicht vorhandene Quellen

- Questabschlüsse anderer Charaktere: werden nicht gespeichert (nur manuelle Haken im Questbuch).
- Einzelne Talente: in Forever nicht nachgewiesen.
- Gildenbank-Inhalt ohne Öffnen: keine API.
- Kauf-/Verkaufsbuch: nicht vorhanden.
