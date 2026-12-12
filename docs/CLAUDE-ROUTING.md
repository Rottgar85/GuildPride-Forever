# Modell-Routing für Claude Code

Stand: 12.12.2026, Claude Code v2.1.346. Ziel: jede Aufgabe auf dem günstigsten passenden Modell.

## Was eingerichtet ist

| Datei | Inhalt |
|---|---|
| `.claude/settings.json` | Hauptagent auf `sonnet` (statt Opus); `CLAUDE_CODE_SUBAGENT_MODEL=haiku` für alle Agenten ohne eigenes Modell. Bestehende Freigaben (`git tag v*`, `git push origin v*`) unverändert. |
| `.claude/agents/advisor.md` | **Advisor** – Haiku, nur lesen: Fragen, Erklärungen, einfache Analysen |
| `.claude/agents/planner.md` | **Planner** – Haiku, nur lesen: Aufgaben zerlegen, Planung, einfache Architektur |
| `.claude/agents/coder.md` | **Coder** – Opus, darf ändern: komplexe Programmierung, schwere Bugs, große Umbauten |
| `.claude/agents/reviewer.md` | **Reviewer** – Sonnet, liest + führt Tests aus: Review, Fehlersuche, Qualitätskontrolle |
| `.claude/agents/Explore.md` | ersetzt den eingebauten Such-Agenten, läuft auf Haiku statt auf dem Modell des Hauptagenten |
| `.claude/agents/Plan.md` | ersetzt den eingebauten Plan-Agenten des Plan-Modus, läuft auf Haiku |
| `CLAUDE.md` | Routing-Tabelle und Regeln, die der Hauptagent bei jedem Start liest |

`.claude/`, `CLAUDE.md` und `docs/` stehen in `.pkgmeta` unter `ignore` und landen nicht im CurseForge/Wago-Paket.

## Wie das Routing funktioniert (und wo die Grenzen sind)

- **Der Hauptagent wechselt sein eigenes Modell nicht automatisch pro Aufgabe.** Claude Code kennt keinen „Auto-Router“ für die Hauptunterhaltung. Das Routing läuft über **Delegation**: Der Hauptagent liest `CLAUDE.md` und die `description` jedes Agenten und gibt passende Aufgaben an ihn ab; der Agent läuft dann auf seinem eigenen `model`. Ob delegiert wird, entscheidet das Modell selbst anhand dieser Texte – es ist eine starke Vorgabe, keine harte Weiche.
- **Darum läuft der Hauptagent auf Sonnet:** Er nimmt jede Nachricht zuerst entgegen. Auf Haiku wäre er für die Verteilung und mittlere Aufgaben zu schwach, auf Opus wäre jede Kleinigkeit teuer.
- **Gezielt aufrufen:** „Nutze den advisor: …“, „lass den reviewer drüberschauen“ oder `@coder …` erzwingt einen bestimmten Agenten.
- **Plan-Modus** (Umschalt+Tab): Der Hauptagent bleibt dabei auf seinem Modell (Sonnet). Für die Code-Untersuchung im Plan-Modus nutzt er den Agenten `Plan`, der hier auf Haiku umgestellt ist. Eine Einstellung „Haiku plant, Opus setzt um“ gibt es nicht; die einzige eingebaute Mischform ist `opusplan` (Opus im Plan-Modus, Sonnet beim Umsetzen) – das ist das Gegenteil des Sparziels und deshalb nicht gesetzt.
- **Agenten-Kosten:** Jeder Agent startet mit leerem Kontext und muss die nötigen Dateien neu lesen. Für Kleinkram ist ein Agent darum teurer als direkt arbeiten – deshalb die Regel „kein Agent für Kleinkram“.
- **Claude-Projekt-Threads auf claude.ai** (die Threads im Projekt „GuildPride Forever“) lesen diese Dateien zwar, ihr Hauptmodell kommt aber aus der Projekteinstellung „Standardmodell für neue Threads“, nicht aus `.claude/settings.json`.
- **Ordner-Vertrauen:** Claude Code übernimmt `model` aus `.claude/settings.json` nur, wenn der Ordner als vertrauenswürdig bestätigt ist (Abfrage beim ersten Start im Ordner).

## Selbst ändern

- Hauptmodell nur für eine Sitzung: `/model opus` (oder `/model haiku`); zurück mit `/model sonnet`.
- Hauptmodell nur für dich dauerhaft anders: `.claude/settings.local.json` mit `{ "model": "opus" }` (wird nicht eingecheckt).
- Modell eines Agenten: Zeile `model:` in `.claude/agents/<name>.md` (`haiku`, `sonnet`, `opus` oder volle ID wie `claude-opus-5-5`).
- Welches Modell ein laufender Agent nutzt: `/tasks` zeigt es in der Zeile des Agenten.
- Alle Agenten anzeigen/bearbeiten: `/agents`.

## Test

- Alle sechs Agent-Dateien: Kopfbereich (YAML) gültig, `model` ist ein erlaubter Wert (`haiku`/`sonnet`/`opus`), Werkzeuge sind gültige Namen. `.claude/settings.json` ist gültiges JSON.
- Ein Probelauf mit echtem Claude Code ist in der Cloud-Umgebung nicht möglich (dort ist Claude Code nicht angemeldet). Probe auf dem eigenen PC im Addon-Ordner:
  1. `claude` starten, Ordner vertrauen, `/model` zeigt Sonnet.
  2. `/agents` zeigt advisor, planner, coder, reviewer, Explore, Plan mit ihren Modellen.
  3. „Was macht /gp intel?“ → sollte an `advisor` (Haiku) gehen; während er läuft, zeigt `/tasks` das Modell.
