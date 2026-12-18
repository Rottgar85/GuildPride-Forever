# Erzeugt docs/CURSEFORGE.md (Beschreibung zum Einfügen auf CurseForge) aus der Vorlage
# .github/curseforge.md:  python .github/build-curseforge.py
# Den Text selbst in der Vorlage ändern. Ersetzt werden nur {VERSION} (aus dem README) und
# {NEU_EN}/{NEU_DE}: die ersten vier fetten Stichworte der neuesten Version im CHANGELOG.
import re

VORLAGE = ".github/curseforge.md"
ANZAHL = 4


def lies(pfad):
    return open(pfad, encoding="utf-8").read()


def neues(log, sprache):
    block = re.search(r"\n## (\d+\.\d+\.\d+)\n(.*?)(?=\n## )", log, re.S)
    teil = re.search(r"\*\*%s\*\*\n(.*?)(?=\n\*\*|\Z)" % sprache, block.group(2), re.S).group(1)
    worte = [w.rstrip(":") for w in re.findall(r"(?m)^- \*\*(.+?)\*\*", teil)]
    return " · ".join(worte[:ANZAHL])


version = re.search(r"Version (\d+\.\d+\.\d+)", lies("README.md")).group(1)
log = lies("CHANGELOG.md")
text = lies(VORLAGE)
for platz, wert in (("{VERSION}", version), ("{NEU_EN}", neues(log, "English")), ("{NEU_DE}", neues(log, "Deutsch"))):
    if platz not in text:
        raise SystemExit("%s fehlt in %s" % (platz, VORLAGE))
    text = text.replace(platz, wert)
open("docs/CURSEFORGE.md", "w", encoding="utf-8", newline="\n").write(text)
print("docs/CURSEFORGE.md: Version %s, %d Zeichen" % (version, len(text)))
