# Talentplaner (2.68.0)

Builds je Charakter planen und speichern; im Talentfenster markiert GuildPride, was zum Zielbuild passt.
Das Addon **verteilt nie selbst Talentpunkte**: es liest nur und zeichnet eigene Rahmen.

## Dateien

| Datei | Aufgabe |
|---|---|
| `Talents/GuildPrideTalentData.lua` | Talentbaum der eigenen Klasse aus dem Client lesen und speichern (`TP.Data`), aktuelle Verteilung lesen |
| `Talents/GuildPrideTalentBuilds.lua` | Builds anlegen/ändern, Regeln (Höchstrang, Reihen-Sperre, Voraussetzung, Punkte), Vergleich, nächster Punkt, Export/Import, Stand je Charakter (`TP.Builds`) |
| `Talents/GuildPrideTalentMarks.lua` | Rahmen im Talentfenster und Fortschrittskasten daneben (`TP.Marks`) |
| `Talents/GuildPrideTalentPlanner.lua` | Fenster `/gp talente`, Vergleichsliste, `/gp talente diagnose` |
| `Talents/GuildPrideTalentIntel.lua` | Regeln für Intelligence (nach `Core/GuildPrideIntelMore.lua` geladen) |
| `Core/GuildPrideTalents.lua` | (vorhanden) Punkte je Baum; neu ausgelagert: `ns.TalentConfigID()` |

Eingebunden: Kachel „Talentplaner“ auf der Seite Planung, Tooltip der Charakter-Zentrale, Selbsttest (Gruppe „group“).

## Woher die Talentdaten kommen

WoW Forever 1.60.1 hat die klassischen drei Talentbäume, aber nicht die alte API (`GetTalentInfo`, `GetTalentTabInfo`
fehlen). Blizzards eigener Forever-Code (wow-ui-source, Zweig `forever`, Build 71346) zeigt: Das Talentfenster ist
`PlayerSpellsFrame.TalentsFrame` (Blizzard_PlayerSpells, „Camelot“-Fassung) auf Basis von `C_Traits`:

- ein Trait-Baum je Klasse (`C_Traits.GetConfigInfo(config).treeIDs[1]`),
- jeder Talentbaum ist eine Knotengruppe (`C_Traits.GetGroupDisplayInfoByTreeID`, Name, `orderIndex`),
- die Reihen-Sperre ist eine Bedingung am Knoten (`GetConditionInfo` → `isGate`, `spentAmountRequired`),
  angezeigt als „Benötigt X Punkte in <Baum>“,
- Voraussetzungen sind Kanten (`visibleEdges`, `Enum.TraitEdgeType`).

Daraus liest `TP.Data.Read()` beim Einloggen (und bei Bedarf) den Baum der **eigenen** Klasse und speichert ihn in
`GuildPrideDB.talentData.classes[KLASSE]`. Es gibt **keine mitgelieferte Talentliste**: keine Retail- oder
Classic-Daten, nichts aus fremden Addons. Das CurseForge-Addon „Forever Talent Planner“ steht unter „All Rights
Reserved“; daraus wurde nichts übernommen. Blizzards UI-Code wurde nur gelesen, um Aufbau und Funktionsnamen zu
prüfen, nicht kopiert. Daten einer Klasse gibt es, sobald ein Charakter dieser Klasse einmal (ab Stufe 10)
eingeloggt war.

Fehlen Daten, zeigt der Planer „Für deine Klasse liegen noch keine Talentdaten vor …“ mit Grund, die Markierung
zeigt im Kasten einen Hinweis, aber **keine Farben**.

### Annahmen, die im Spiel zu bestätigen sind (`/gp talente diagnose`)

1. **Reihen-Sperre** zählt Punkte im selben Baum. Der Planer prüft beim Planen: Punkte in den Reihen *über*
   dem Talent ≥ `spentAmountRequired` (gleichwertig zur Regel beim Kauf).
2. **Voraussetzung** = Vorgänger auf Höchstrang (klassische Regel). Kanten der Art 2 („eine reicht“) und 3
   („nötig“) zählen; hat ein Baum nur Optik-Kanten (klassische Pfeile), zählen diese.
3. **Punkte**: Höchstzahl aus `GetTreeCurrencyInfo(...).maxQuantity`, sonst 51 (Stufe 60). Für eine Zielstufe gilt
   1 Punkt je Stufe ab 10. Die Diagnose zeigt die tatsächlichen Punkte auf der aktuellen Stufe zum Abgleich.
4. **Auswahl-Talente** (falls Forever welche hat) speichert der Planer nur mit Rang, nicht mit der Wahl; das wird als
   Hinweis angezeigt.

## Speicher

```
GuildPrideDB.talentData  = { v = 1, classes = { WARRIOR = { tree, hash, build, trees = { { id, name, icon } },
                             nodes = { [Knoten] = { tree, x, y, max, cost, spell, entry, name, icon, req, pre } },
                             maxPts, obs = { level, pts }, problems } } }
GuildPrideDB.talentPlans = { v = 1, chars = { ["Name-Realm"] = { class, active = "b2", nextId,
                             builds = { b1 = { name, class, level, note, ranks = { [Knoten] = Rang },
                                               order = { Knoten, … }, hash, t } },
                             snap = { build, pts, ok, todo, wrong, pct, free, t } } } }
```

Beide über `ns.Store` (versioniert, Migration bei jedem Laden): ungültige Charaktere, Builds, Ränge (keine ganze Zahl,
außerhalb 1–10), Farbcodes in Namen und Ziele auf gelöschte Builds werden entfernt; eine Reihenfolge, die nicht zu
den Rängen passt, wird aus Baum/Reihe/Spalte neu gebildet. Vorhandene SavedVariables bleiben unberührt (neue
Schlüssel in `GuildPrideDB`). Hat sich der Talentbaum seit dem Speichern geändert (`C_Traits.GetTreeHash`), zeigt der
Planer einen Hinweis „Build bitte prüfen“.

**Export/Import**: `GPT1;KLASSE;Stufe;Name;Knoten:Rang,…;Knoten,…` – gelesen wird nur mit Mustern auf Zahlen und
einen Namen; es wird nie Code geladen. Fremde Klasse oder unbekannte Talente werden abgelehnt.

## Markierung

- Rahmen und leichte Tönung je Talent, kleines Zeichen: `+N` (gelb, N Punkte fehlen), `x` (rot, nicht im Build),
  `-N` (rot, N Punkte zu viel). Grün ohne Zeichen. Talente außerhalb des Builds ohne Rahmen.
- Eigene Frames in einem eigenen Träger, an die Blizzard-Knöpfe *geheftet*; keine Maus, keine Änderung an
  Blizzard-Texturen oder -Feldern.
- Aktualisierung: `HookScript` auf OnShow/OnHide des Talentfensters und auf die Reiter, Spielereignisse
  (`TRAIT_NODE_CHANGED`, `TRAIT_TREE_CURRENCY_INFO_UPDATED`, `TRAIT_CONFIG_UPDATED`, `PLAYER_TALENT_UPDATE`,
  `CHARACTER_POINTS_CHANGED`, `PLAYER_LEVEL_UP`) an einem eigenen Frame; höchstens eine Aktualisierung je Bild,
  kein OnUpdate.
- Bewusst **keine** `EventRegistry`-Rückrufe und kein `hooksecurefunc` auf Talent-Methoden: ein eigener Aufruf
  mitten in Blizzards Talent-Code kann ihn tainten (bekanntes Problem beim Ablegen neuer Zauber auf der Leiste).
- Zeigt das Fenster den zweiten Talentsatz, wird dessen Verteilung verglichen; beim Betrachten anderer Spieler wird
  nichts markiert.

## Intelligence

| Regel | Wann |
|---|---|
| `talent.open` | freie Talentpunkte und der Zielbuild ist nicht vollständig (mit nächstem Punkt) |
| `talent.deviation` | Talente weichen vom Zielbuild ab |
| `talent.nobuild` | Charakter ab Stufe 10 ohne Zielbuild |
| `talent.twinks` | anderer Charakter: Zielbuild laut letztem Stand unvollständig |

Nur Hinweise; Klick öffnet den Planer.

## Scales

Scales (auch das eingebaute in `Scales/`) nutzt Talente nur, um den Baum mit den meisten Punkten zu bestimmen und
danach die Wertegewichte zu wählen (`C.GetSpecIndex`). Einzelne Talente gehen in keine DPS-/HPS-/EHP-Rechnung ein.
Deshalb rechnet der Talentplaner **keine** Builds mit Scales durch; das wäre eine eigene, spätere Erweiterung
(Talentwirkungen je Klasse modellieren). Vorbereitet ist nur die Datenbasis (`TP.Data`, `TP.Builds.Compare`).
