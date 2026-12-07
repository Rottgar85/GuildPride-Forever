"""Erzeugt Dungeons/GuildPrideDungeonData.lua aus Wowheads Forever-Dungeon-Journal.

Übernommen werden nur Fakten: Namen, Stufen, NPC- und Item-Nummern. Keine Texte, keine Bilder.
Das Journal ist bei der Beute lückenhaft: Ergänzt wird aus Polestars Codex (GPL-3.0, .github/polestar-loot.lua),
dafür muss Polestar im selben AddOns-Ordner installiert sein.
Die Karten sind Bilder, die schon im Spiel liegen: .github/dungeon-maps.json nennt je Ebene nur Dateinummern
(FileDataID), Spaltenzahl und Ausschnitt (x, y, Breite in Kacheln; Höhe = 2/3 der Breite). Der Forever-Client
kennt keine Dungeon-Karten (UiMap), darum die Nummern: bei den alten Dungeons Interface/WorldMap (Namen aus
wowdev/wow-listfile), bei den neuen die Minimap-Kacheln aus der WDT-Datei der Instanz (Chunk MAID).
Aufruf aus dem Addon-Ordner:

    python .github/build-dungeons.py [Ordner für die geladenen Seiten]

Schon geladene Seiten werden nicht erneut geholt. Wowhead sperrt nach zu vielen Abrufen (403).
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, 'Dungeons', 'GuildPrideDungeonData.lua')
MAPS = os.path.join(HERE, '.github', 'dungeon-maps.json')
CACHE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(tempfile.gettempdir(), 'guildpride-dungeons')


# slug: (Schlüssel wie in Dungeons/GuildPrideInstances.lua, Instanz-Kartennummer, eigener deutscher Name)
DUNGEONS = {
    'the-hall-of-thanes': ('thanes', 3065, None),
    'ruins-of-lordaeron': ('lordaeron', 2999, None),
    'excavation-site-wetlands': ('excav', 2998, None),
    'city-of-dalaran': ('dalaran', 2959, None),
    'ragefire-chasm': ('rfc', 389, None),
    'wailing-caverns': ('wc', 43, None),
    'the-deadmines': ('dm', 36, None),
    'shadowfang-keep': ('sfk', 33, None),
    'blackfathom-deeps': ('bfd', 48, None),
    'razorfen-kraul': ('rfk', 47, None),
    'the-stockade': ('stocks', 34, None),
    'gnomeregan': ('gnomer', 90, None),
    'scarlet-monastery-graveyard': ('sm_gy', 189, None),
    'scarlet-monastery-library': ('sm_lib', 189, None),
    'scarlet-monastery-armory': ('sm_arm', 189, None),
    'scarlet-monastery-cathedral': ('sm_cath', 189, None),
    'razorfen-downs': ('rfd', 129, None),
    'uldaman': ('ulda', 70, None),
    'zulfarrak': ('zf', 209, None),
    'maraudon': ('mara', 349, None),
    'the-temple-of-atalhakkar': ('st', 109, None),
    'blackrock-depths': ('brd', 230, None),
    'dire-maul-east': ('dme', 429, None),
    'dire-maul-west': ('dmw', 429, None),
    'dire-maul-north': ('dmn', 429, None),
    'scholomance': ('scholo', 289, None),
    'lower-blackrock-spire': ('lbrs', 229, None),
    'upper-blackrock-spire': ('ubrs', 229, 'Obere Schwarzfelsspitze'),
    'stratholme-undead': ('strat', 329, 'Stratholme: Untote Seite'),
    'stratholme-live': ('strat_live', 329, 'Stratholme: Lebende Seite'),
}


def page(slug):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, (slug or '_index') + '.json')
    if not os.path.exists(path):
        url = 'https://www.wowhead.com/forever/dungeon-journal' + ('/' + slug if slug else '')
        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
        html = urllib.request.urlopen(req, timeout=30).read().decode('utf-8')
        found = re.search(r'<script[^>]*id="data\.page\.wow\.dungeonJournal"[^>]*>(.*?)</script>', html, re.S)
        if not found:
            raise SystemExit('Keine Daten auf ' + url)
        with open(path, 'w', encoding='utf-8') as f:
            f.write(found.group(1))
        time.sleep(1)
    with open(path, encoding='utf-8') as f:
        return json.load(f)


# Bosse, deren Beute in einer Truhe liegt: Name im Journal -> Objektnummer (hier negativ)
CHESTS = {'Chest of the Seven': -169243}

# Festtagsbeute, die nur zu bestimmten Zeiten fällt (Winterfest-Mützen)
SEASONAL = {21524, 21525}


def wanted_drop(chance, quality, sources):
    """Boss-Beute statt Zufallsfund: was bei sehr vielen NPCs fällt, ist Weltbeute.
    Chance 0 heißt: fällt hier, Quote unbekannt."""
    if sources > 25:
        return False
    if quality >= 3:
        return chance >= 1 or sources <= 3
    if quality == 2:
        return chance >= 5 or (chance == 0 and sources <= 2)
    return quality == 1 and chance >= 30


def polestar_loot(npcs):
    """NPC-Nummer -> Item-Nummern, häufigste zuerst."""
    addons = os.path.dirname(HERE)
    if not os.path.isdir(os.path.join(addons, 'Polestar_Codex')):
        raise SystemExit('Polestar ist nicht installiert: ohne den Codex fehlt die halbe Beute.')
    interpreter = shutil.which('lua5.1') or os.path.join(
        os.environ.get('LOCALAPPDATA', ''), 'Programs', 'Lua51', 'lua5.1.exe')
    listing = os.path.join(CACHE, 'npcs.txt')
    with open(listing, 'w', encoding='utf-8') as f:
        for n in sorted(npcs):
            print(n, file=f)
    run = subprocess.run([interpreter, os.path.join(HERE, '.github', 'polestar-loot.lua'), addons, listing],
                         capture_output=True, text=True, check=True)
    found = {}
    for line in run.stdout.splitlines():
        npc, item, chance, quality, sources = line.split()
        if int(item) not in SEASONAL and wanted_drop(float(chance), int(quality), int(sources)):
            found.setdefault(int(npc), []).append((-float(chance), int(item)))
    return {npc: [item for _, item in sorted(drops)] for npc, drops in found.items()}


def lua(text):
    return '"%s"' % text.replace('\\', '\\\\').replace('"', '\\"')


def numbers(values):
    seen = []
    for v in values:
        if int(v) not in seen:
            seen.append(int(v))
    return '{ %s }' % ', '.join(str(v) for v in seen) if seen else '{}'


def floor(f):
    return '{ cols = %d, view = { %s }, tiles = %s }' % (
        f['cols'], ', '.join('%.10g' % v for v in f['view']), '{ %s }' % ', '.join(str(t) for t in f['tiles']))


def main():
    with open(MAPS, encoding='utf-8') as f:
        maps = json.load(f)
    out = [
        '-- GuildPride: Bosse und Beute je Dungeon. Erzeugt mit .github/build-dungeons.py, nicht von Hand ändern.',
        '-- Quellen: Wowhead Forever Dungeon Journal (Namen, Stufen, Nummern) und Polestar Codex (Boss-Drops, GPL-3.0).',
        'local _, ns = ...',
        '',
        '-- map = Instanz-Kartennummer (GetInstanceInfo), floors = Kartenbilder (siehe .github/build-dungeons.py)',
        'ns.DungeonData = {',
    ]
    slugs = [e['slug'] for e in page('')['index']]
    unknown = [s for s in slugs if s not in DUNGEONS]
    if unknown:
        raise SystemExit('Neue Dungeons ohne Eintrag in DUNGEONS: ' + ', '.join(unknown))
    npcs = set()
    for slug in slugs:
        inst = page(slug)['instance']
        npcs.update(n for boss in inst['bosses'] for n in boss['npcIds'])
        npcs.update(rare['npcId'] for rare in inst['finds']['rares'])
    npcs.update(CHESTS.values())
    drops = polestar_loot(npcs)
    for slug in slugs:
        key, instance, german = DUNGEONS[slug]
        data = page(slug)
        inst = data['instance']
        out.append('    { key = %s, name = %s, %smin = %d, max = %d, map = %d,' % (
            lua(key), lua(inst['name']), 'de = %s, ' % lua(german) if german else '',
            data['levels']['min'], data['levels']['max'], instance))
        out.append('      floors = {')
        out.extend('        %s,' % floor(f) for f in maps[key])
        out.append('      },')
        out.append('      bosses = {')
        for boss in inst['bosses']:
            npc = boss['npcIds'][0] if boss['npcIds'] else 0
            out.append('        { %d, %s, %s },' % (npc, lua(boss['name']), numbers(
                (boss['content'].get('loot') or []) + [i for n in boss['npcIds'] + [CHESTS.get(boss['name'])] for i in drops.get(n, [])])))
        out.append('      },')
        out.append('      rares = {')
        for rare in inst['finds']['rares']:
            out.append('        { %d, %s },' % (rare['npcId'], numbers(rare['itemIds'] + drops.get(rare['npcId'], []))))
        out.append('      },')
        out.append('      trash = %s },' % numbers(t['itemId'] for t in inst['finds']['trash']))
    out.append('}')
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write('\n'.join(out) + '\n')
    print('%s: %d Dungeons' % (OUT, len(slugs)))


main()
