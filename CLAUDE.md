# GuildPride Forever

WoW-Addon für **WoW: Forever** (Lua 5.1). Ladereihenfolge in `GuildPrideForever.toc`; Texte über `L["deutscher Text"]`, Englisch in `Locale/GuildPrideLocale.lua`. Tests: `lua5.1 tests/run.lua`, `lua5.1 tests/windows.lua`, `luacheck .`. Release per Tag `vX.Y.Z` (siehe `docs/VEROEFFENTLICHEN.md`).

Antworten immer auf Deutsch. Änderungen kommen zuerst in Uwes lokalen Addon-Ordner zum Spieltest; mergen, taggen, veröffentlichen erst nach seinem Okay.

## Modell-Routing (Kosten sparen)

Der Hauptagent läuft auf **Sonnet** (`.claude/settings.json`). Er erledigt einfache und mittlere Aufgaben selbst und delegiert nur, wenn es sich lohnt:

| Aufgabe | Wer | Modell |
|---|---|---|
| Frage, Erklärung, „wo/wie/warum“, einfache Analyse | `advisor` | Haiku |
| Code durchsuchen (breite Suche) | `Explore` | Haiku |
| Aufgabe zerlegen, Funktion planen, einfache Architektur | `planner` (im Plan-Modus: `Plan`) | Haiku |
| Kleine Änderung: Text, Locale, einzelne Zeilen, Konfiguration | Hauptagent selbst | Sonnet |
| Mittlere Änderung: ein Modul, klarer Fehler | Hauptagent selbst | Sonnet |
| Schwerer Bug, neues Modul, Umbau über viele Dateien, Taint/Netzwerk | `coder` | Opus |
| Review, Fehlersuche, Tests nach Änderungen | `reviewer` | Sonnet |

Regeln:
- **Opus nie für einfache Aufgaben.** `coder` nur, wenn der Plan einen Schritt als „schwer“ einstuft oder ein Versuch auf Sonnet gescheitert ist.
- **Kein Agent für Kleinkram.** Eine Datei lesen oder eine Zeile ändern geht direkt schneller und billiger als ein Agent.
- **Keine doppelte Arbeit.** Was ein Agent schon untersucht hat, nicht noch einmal lesen; sein Ergebnis weiterverwenden. Pro Frage höchstens ein Such-/Analyse-Agent.
- **Knapper Auftrag.** Jedem Agenten nur Ziel, betroffene Dateien/Zeilen und das Ergebnis des Vorgängers mitgeben, nicht den ganzen Verlauf.
- Ablauf für größere Funktionen: `planner` → Hauptagent (einfache Schritte) bzw. `coder` (schwere Schritte) → `reviewer` einmal am Ende.
- Agenten ohne eigenes `model` laufen über `CLAUDE_CODE_SUBAGENT_MODEL` auf Haiku; beim Start eines allgemeinen Agenten für schwere Arbeit `model: "opus"` mitgeben oder gleich `coder` nehmen.

Einzelheiten und Grenzen: `docs/CLAUDE-ROUTING.md`.
