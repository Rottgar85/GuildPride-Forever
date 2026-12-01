# Erzeugt docs/CURSEFORGE.md (Beschreibung zum Einfügen auf CurseForge und Wago) aus README.md
# und CHANGELOG.md:  python .github/build-curseforge.py
# Kurzfassung: oben das Neue der aktuellen Version (fette Stichworte aus dem CHANGELOG), dann je
# Bereich eine Zeile mit den Funktionsnamen (fette Anfänge der README-Punkte). Ausführlich auf GitHub.
import re

s = open("README.md", encoding="utf-8").read()
log = open("CHANGELOG.md", encoding="utf-8").read()
version = re.search(r"Version (\d+\.\d+\.\d+)", s).group(1)
en = re.search(r"\n## English\n+(.*?)\n---\n", s, re.S).group(1).strip()
de = re.search(r"\n## Deutsch\n+(.*?)\n### Installation", s, re.S).group(1).strip()
intro, en = en.split("\n\n", 1)

SKIP = r"### (NEW|NEU|Commands|Befehle|Feedback|Security|Sicherheit)"


# Stichworte, die allein nichts sagen (Unterpunkte eines größeren Punkts)
FILLER = {"Your own time first", "Reminder", "After the weekly reset", "Setup", "For officers",
          "Deine Zeit zuerst", "Erinnerung", "Nach dem wöchentlichen Reset", "Einrichtung", "Für Offiziere"}


def names(part):
    # fette Anfänge der Punkte: "- **Overview** – …" → "Overview"
    out = []
    for line in part.split("\n"):
        m = re.match(r"- \*\*(.+?)\*\*", line)
        if m and m.group(1).rstrip(":") not in FILLER:
            out.append(m.group(1).rstrip(":"))
    return out


def areas(text):
    lines = []
    for part in re.split(r"(?m)^(?=### )", text):
        head = part.split("\n", 1)[0]
        if not head.startswith("### ") or re.match(SKIP, head):
            continue
        title = re.sub(r"\s*\(.*?\)", "", head[4:]).strip()
        n = names(part)
        if n:
            lines.append("- **%s:** %s" % (title, " · ".join(n)))
    return "\n".join(lines)


def news(lang):
    block = re.search(r"\n## (\d+\.\d+\.\d+)\n(.*?)(?=\n## )", log, re.S)
    part = re.search(r"\*\*%s\*\*\n(.*?)(?=\n\*\*|\Z)" % lang, block.group(2), re.S).group(1)
    items = []
    for line in part.split("\n"):
        m = re.match(r"- \*\*(.+?)\*\*", line)
        if m and m.group(1).rstrip(":") not in items:
            items.append(m.group(1).rstrip(":"))
    # "Scales" fällt weg, wenn es "Scales bewertet …" auch gibt
    items = [a for a in items if not any(b != a and b.startswith(a + " ") for b in items)]
    return block.group(1), " · ".join(items)


v_en, new_en = news("English")
v_de, new_de = news("Deutsch")
SAFE_EN = ("Guild data stays inside your guild. Error reports, usage counters and testing only with your yes. "
           "Ship times, rare sightings and auction prices are shared server-wide without guild names.")
SAFE_DE = ("Gildendaten bleiben in deiner Gilde. Fehlerberichte, Nutzungszähler und Testen nur mit deinem Ja. "
           "Abfahrten, Rare-Sichtungen und Auktionspreise werden serverweit geteilt, ohne Gildennamen.")
LINK = "https://github.com/Rottgar85/GuildPride-Forever"
DE_INTRO = ("**Deine Gilde im Mittelpunkt.** Ein eigenes Gildenfenster und alles, was WoW Forever fehlt: Abfahrten von "
            "Schiffen, Zeppelinen und Tiefenbahn, Rare-Scanner, Auktionshaus, Handwerk, Raid-Werkzeuge, Discord und DKP. "
            "Nur für WoW Forever.")
out = [
    "# GuildPride Forever", "", intro, "",
    "*Version %s · Deutsch weiter unten.*" % version, "", "---", "",
    "## 🇬🇧 English", "",
    "**New in %s:** %s" % (v_en, new_en), "",
    areas(en), "",
    "**Privacy:** " + SAFE_EN, "",
    "*All commands: `/gp help` in game. Full description: %s*" % LINK, "", "---", "",
    "## 🇩🇪 Deutsch", "", DE_INTRO, "",
    "**Neu in %s:** %s" % (v_de, new_de), "",
    areas(de), "",
    "**Datenschutz:** " + SAFE_DE, "",
    "*Alle Befehle: `/gp hilfe` im Spiel. Ausführlich: %s*" % LINK, "", "---", "",
    "*Ship timetables based on Polestar and Shortest Path Forever (GPL-3.0). Rare spawn points from ForeverMapNotes / QuestieDB Forever and CMaNGOS classic-db (GPL-3.0). Fonts: DejaVu, Inter (SIL OFL 1.1). Artwork created for GuildPride.*",
]
text = re.sub(r"\n{3,}", "\n\n", "\n".join(out)) + "\n"
open("docs/CURSEFORGE.md", "w", encoding="utf-8", newline="\n").write(text)
print("docs/CURSEFORGE.md: Version %s, %d Zeichen" % (version, len(text)))
