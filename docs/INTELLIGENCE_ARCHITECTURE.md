# GuildPride Intelligence – Architektur

Intelligence verbindet vorhandene Module und erklärt, was als Nächstes sinnvoll ist. Sie verwaltet **keine Fachdaten**:
Instanz-IDs bleiben in `ns.Lockouts`, Material in `ns.Logistics` usw. Ein Klick auf eine Empfehlung öffnet immer das
zuständige Werkzeug. Alles bleibt lokal, es wird nichts gesendet und keine Spielaktion ausgelöst.

## Dateien und Ladereihenfolge

| Datei | Inhalt | Lädt |
|---|---|---|
| `Core/GuildPrideIntel.lua` | Kern: Modulregister, Adapter, Regel-Engine, Bewertung, Status, Zwischenspeicher | direkt nach `Core/GuildPrideModules.lua` |
| `Core/GuildPrideIntelRules.lua` | Module, Adapter und Regeln, Charaktermodell (`I.Characters`), Quelle für den Tagesplaner | nach allen Fachmodulen (nach `Comfort/GuildPrideCollections.lua`) |
| `UI/GuildPrideIntelUI.lua` | Seite „Intelligence“ (Ordnung 48, Gruppe Aktivitäten), Übersichtszeile, `/gp intel` | direkt danach |

## Bausteine

1. **Modulregister** – `I.RegisterModule{ key, label, area, deps, present, wanted }`. Zustand über `I.ModuleState(key)`:
   `on`, `off` (in Intelligence abgeschaltet), `disabled` (Modul selbst aus), `missing` (nicht geladen), `deps`
   (Abhängigkeit fehlt; Kreise brechen ab). Nur Module dieses Addons, nichts wird von außen geladen.
2. **Datenadapter** – `I.RegisterAdapter{ key, module, label, get }`. `get(ctx)` gibt die vorhandene Struktur des Moduls
   zurück (keine Kopien). Je Auswertung wird jeder Adapter höchstens einmal gelesen; ein Lesefehler wird gemeldet, die Regel
   bekommt `nil`.
3. **Einheitliches Datenmodell** – Empfehlung `rec = { key, title, desc, char, area, due, effort, benefit, ready, eventNear,
   must, quality, fp, open, reasons }`. Charaktere: `I.Characters()` →
   `{ name, class, level, money, rest, zone, mail, t, profs, lockouts, sets, transfersOut, transfersIn, cdsReady, me, quality }`.
   **Qualität**: `fact`, `computed`, `estimate`, `stale` (älter als 14 Tage), `unknown`. Ein unbekannter Wert bleibt `nil`
   und wird nie als 0 gewertet (`I.Known`, `I.AgeQuality`).
4. **Regel-Engine** – `I.RegisterRule{ id, module, area, name, desc, sources, base, officer, heavy, eval }`.
   `eval(ctx, emit)` ist Lua-Code aus diesem Addon; gespeicherte oder empfangene Daten werden nie ausgeführt. Eine Regel
   läuft nur, wenn sie an ist, ihr Modul „on“ ist und alle Quellen da sind; sonst steht sie mit Grund unter „pausiert“.
   Reihenfolge nach ID (gleiche Daten → gleiches Ergebnis). Höchstens 25 Empfehlungen je Regel. Doppelte Schlüssel
   werden verworfen. `heavy`-Regeln (die Brücke zum Tagesplaner) laufen nur bei voller Auswertung (Seite offen).
5. **Bewertung** – siehe unten.
6. **Empfehlungsspeicher** – Status in `GuildPrideDB.intelData.status[Regel:Schlüssel] = { s, fp, t, untilT }`.
7. **Erklärung** – `I.Explain(rec)`: Beschreibung, Charakter, Stufe und Punkte, Gründe, Zeitaufwand, Quellen, Regel.
8. **Oberfläche** – Seite, Übersichtszeile, Tagesplaner-Quelle `intel`, Selbsttest `intel`, Leistungs-Monitor.

## Bewertungslogik (`I.Score`)

| Kriterium | Punkte |
|---|---|
| Grundwert der Regel (`base`, 0–50) oder der Empfehlung (`rec.base`, 0–60, nur Brücke) | Startwert |
| Frist ≤ 24 Std. / ≤ 3 Tage / ≤ 7 Tage | +40 / +20 / +5 |
| Nutzen (`benefit` 0–3) | +5 je Stufe |
| Event oder Raid steht bevor (`eventNear`) | +10 |
| Ressourcen vorhanden (`ready`) | +10 |
| Abhängigkeit offen (`blockedBy`) | −10 |
| Zeitaufwand > 20 / > 60 Min. | −5 / −10 |
| Schätzung / veraltet / unvollständig | −5 / −10 / −10 |

Stufe: **Muss heute** nur mit Punkten ≥ 60 **und** (Frist ≤ 24 Std. oder `must`) **und** nicht veraltet/unbekannt;
**Empfehlenswert** ≥ 40; **Kann warten** ≥ 20; sonst **Optional**. Punkte werden nur grob gezeigt („63 Punkte, grob“),
die Gründe stehen immer dabei. Brücke zum Tagesplaner: Grundpunkte = 70 − Planer-Rang (0–60), Rang ≤ 15 gilt als „heute“.

## Status

- **Erledigt / Ignoriert**: bleibt ausgeblendet, solange der Fingerabdruck (`fp`, sonst der Titel) gleich ist. Ändert sich
  die Lage (z. B. Menge, Ablaufzeit), wird der Status gelöscht und die Empfehlung ist wieder offen.
- **Verschoben**: 24 Stunden.
- **Nicht mehr relevant**: Status, deren Empfehlung nicht mehr entsteht; gezählt und nach 14 Tagen vergessen.
- Höchstens 400 gespeicherte Status (älteste fallen weg). „Ausgeblendet“-Zeile auf der Seite holt alles zurück.

## Leistung

- Kein `OnUpdate`, keine Schleife. Ereignisse (`BAG_UPDATE_DELAYED`, `UPDATE_INSTANCE_INFO`, …) setzen nur „geändert“.
- Ergebnis zwischengespeichert, bis sich etwas ändert oder 60 s um sind (Fristen laufen weiter); im Kampf nie neu gerechnet.
- Leichte Auswertung (Übersicht, Tagesplaner) ohne die Brücke; volle Auswertung nur, wenn die Seite offen ist.
- Gemessen (Lua 5.1 außerhalb des Spiels, 50 Twinks): leicht 0,7 ms, voll 30 ms (der Großteil ist der Tagesplaner selbst),
  aus dem Zwischenspeicher < 0,001 ms. Im Spiel misst `/gp leistung` jede Auswertung („GuildPride Intelligence“).

## Kein Kreis

Der Tagesplaner fragt Intelligence (Quelle `intel`, nur leichte Regeln), Intelligence fragt den Tagesplaner (Brücke, ohne
Quelle `intel`). Läuft eine Auswertung schon, liefert jeder weitere Aufruf den letzten Stand (`running`-Sperre).

## Datenschutz und Kommunikation

Keine neue Addon-Nachricht, kein neuer Kanal, keine neue Freigabe. Empfehlungen nennen nur eigene Charaktere, Gildenevents,
Materiallisten und Gildenaufträge, die GuildPride ohnehin anzeigt; keine BattleTags oder Kontodaten.

## SavedVariables

`GuildPrideDB.intelData` (Version 1) über `ns.Store` (versioniert, Migration einmal je Sitzung, idempotent, neuere Version
bleibt unberührt). Migration entfernt ungültige Status, Schalter und Schlüssel. Neuer Schalter `intel` (Standard an, in
allen Stufen). Sicherungen (`/gp sicherung`) enthalten die Tabelle automatisch.
