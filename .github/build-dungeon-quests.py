"""Erzeugt Dungeons/GuildPrideDungeonQuestData.lua: Quests je Dungeon mit Vorquests und Startpunkt.

Quellen (nur Fakten: Nummern, Namen, Stufen, Koordinaten; keine Texte):
- Welche Quests zu einem Dungeon gehören: Wowhead Forever, Gebietsseite des Dungeons (Liste „Quests“),
  gespeichert in .github/dungeon-quests.json als { Abschnitt: [[ID, Name, Stufe, ab Stufe, Seite], …] }
  (Seite: 1 Allianz, 2 Horde, sonst beide).
- Vorquests, Start-NPC oder -Objekt und dessen Ort: Polestars Quest-Datenbank (Polestar_QuestDB, aus pfQuest,
  MIT, und QuestieDB), dafür muss Polestar im selben AddOns-Ordner installiert sein.
Aufruf aus dem Addon-Ordner:

    python .github/build-dungeon-quests.py
"""
import json
import os
import re

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(HERE, 'Dungeons', 'GuildPrideDungeonQuestData.lua')
LISTS = os.path.join(HERE, '.github', 'dungeon-quests.json')
DB = os.path.join(os.path.dirname(HERE), 'Polestar_QuestDB')

# Abschnitt in dungeon-quests.json → Dungeon-Schlüssel (GuildPrideDungeonData.lua); Flügel teilen sich die Liste
KEYS = {
    'thanes': ['thanes'], 'lordaeron': ['lordaeron'], 'excav': ['excav'], 'dalaran': ['dalaran'],
    'dalaran2': ['dalaran'], 'rfc': ['rfc'], 'wc': ['wc'], 'dm': ['dm'], 'sfk': ['sfk'], 'bfd': ['bfd'],
    'rfk': ['rfk'], 'stocks': ['stocks'], 'gnomer': ['gnomer'], 'sm': ['sm_gy', 'sm_lib', 'sm_arm', 'sm_cath'],
    'rfd': ['rfd'], 'ulda': ['ulda'], 'zf': ['zf'], 'mara': ['mara'], 'st': ['st'], 'st2': ['st'], 'brd': ['brd'],
    'diremaul': ['dme', 'dmw', 'dmn'], 'scholo': ['scholo'], 'brs': ['lbrs', 'ubrs'], 'strat': ['strat', 'strat_live'],
}
# Die Gebietsseite von Dalaran führt auch alle Quests aus der Stadt drumherum. Im Dungeon selbst gibt es
# vier je Fraktion (2026-12-20, vom Nutzer im Spiel gesehen)
ONLY = {'dalaran': {92456, 92457, 92458, 92489,     # Allianz
                    96984, 96986, 96987, 96988}}    # Horde
CLASSES = [(1, 'WARRIOR'), (2, 'PALADIN'), (4, 'HUNTER'), (8, 'ROGUE'), (16, 'PRIEST'), (64, 'SHAMAN'),
           (128, 'MAGE'), (256, 'WARLOCK'), (1024, 'DRUID')]
ALL_CLASSES = sum(bit for bit, _ in CLASSES)


def records(name):
    """Zeilen „<id>\\t<Felder>“ einer Polestar-Datei → { id: [Felder] }"""
    out = {}
    with open(os.path.join(DB, name), encoding='utf-8') as f:
        for line in f:
            m = re.match(r'^(\d+)\t(.*)$', line.rstrip('\r\n'))
            if m:
                fields = m.group(2).split(';')
                out[int(m.group(1))] = fields + [''] * (25 - len(fields))   # fehlende Felder am Ende leer
    return out


def numbers(field):
    """„123“, „{1,2,3“ oder leer → [Zahlen]"""
    return [int(x) for x in re.findall(r'-?\d+', field or '')]


def place(rec):
    """NPC/Objekt: Name;Karte;Rahmen;Anzahl;x;y;Radius… → (Name, Karte, x, y) des ersten Orts"""
    name = rec[0].lstrip("'")
    if len(rec) >= 6 and rec[1].isdigit() and rec[4] and rec[5]:
        return name, int(rec[1]), float(rec[4]), float(rec[5])
    return name, 0, None, None


def lua(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def num(x):
    return ('%g' % x) if x is not None else 'nil'


def main():
    lists = json.load(open(LISTS, encoding='utf-8'))
    quests, npcs, objects, items = records('Quests.lua'), records('Npcs.lua'), records('Objects.lua'), records('Items.lua')

    inst, wow = {}, {}
    for section, keys in KEYS.items():
        for qid, name, level, req, side in lists.get(section, []):
            if qid not in ONLY.get(keys[0], {qid}):
                continue
            wow[qid] = (name, level, req, side)
            for k in keys:
                inst.setdefault(k, [])
                if qid not in inst[k]:
                    inst[k].append(qid)

    def pre_of(qid):
        f = quests.get(qid)
        if not f:
            return [], False
        one = [x for x in numbers(f[9] if len(f) > 9 else '') if x > 0 and x in quests]
        every = [x for x in numbers(f[16] if len(f) > 16 else '') if x > 0 and x in quests]
        if every:
            return every + one[:1], False
        return one, len(one) > 1

    need = set()

    def walk(qid, depth):
        if qid in need or depth > 30:
            return
        need.add(qid)
        for p in pre_of(qid)[0]:
            walk(p, depth + 1)

    for ids in inst.values():
        for qid in ids:
            walk(qid, 0)

    lines = []
    for qid in sorted(need):
        f = quests.get(qid)
        if qid in wow:
            name, level, req, side = wow[qid]
            side = {1: 'A', 2: 'H'}.get(side)
        else:
            name, level, req = f[0].lstrip("'"), int(f[1] or 0), int(f[2] or 1)
            side = {'1': 'A', '2': 'H'}.get(f[5])
        parts = [lua(name), str(level or 0), str(req or 1)]
        if side:
            parts.append('side = "%s"' % side)
        if f and f[4]:
            mask = int(f[4])
            if mask & ALL_CLASSES != ALL_CLASSES:
                cls = [token for bit, token in CLASSES if mask & bit]
                if cls:
                    parts.append('cls = "%s"' % ','.join(cls))
        pre, one = pre_of(qid)
        if pre:
            parts.append('pre = { %s }' % ', '.join(str(p) for p in pre))
            if one:
                parts.append('one = true')
        start = numbers(f[6]) if f else []
        where = None
        for s in start:
            rec = npcs.get(s) if s > 0 else objects.get(-s)
            if rec:
                where = place(rec)
                if where[1]:
                    break
        if where:
            parts.append('s = { %s, %d, %s, %s }' % (lua(where[0]), where[1], num(where[2]), num(where[3])))
        elif f and len(f) > 8 and f[8].isdigit() and int(f[8]) in items:
            parts.append('item = %s' % lua(items[int(f[8])][0].lstrip("'")))
        lines.append('        [%d] = { %s },' % (qid, ', '.join(parts)))

    out = [
        '-- GuildPride: Quests je Dungeon mit Vorquests und Startpunkt. Erzeugt mit .github/build-dungeon-quests.py,',
        '-- nicht von Hand ändern. Logik: GuildPrideDungeonQuests.lua',
        '-- Quellen: Wowhead Forever (welche Quests zu welchem Dungeon gehören, Namen, Stufen) und Polestars',
        '-- Quest-Datenbank (aus pfQuest, MIT, und QuestieDB: Vorquests, Start-NPC und Ort).',
        'local _, ns = ...',
        '',
        'ns.DungeonQuestData = {',
        '    -- Dungeon-Schlüssel = { Quest-IDs }; Flügel derselben Instanz teilen sich die Liste',
        '    inst = {',
    ]
    for key in sorted(inst):
        out.append('        %s = { %s },' % (key, ', '.join(str(i) for i in inst[key])))
    out += [
        '    },',
        '    -- Quest = { Name (englisch), Stufe, annehmbar ab, side = A/H (fehlt: beide), cls = Klassen,',
        '    --          pre = Vorquests (one = true: eine davon), s = { Start-NPC/-Objekt, Karte, x, y },',
        '    --          item = Gegenstand, mit dem sie beginnt }',
        '    q = {',
    ] + lines + ['    },', '}', '']
    with open(OUT, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write('\n'.join(out))
    missing = [q for q in need if q not in quests]
    print('%d Quests, %d Dungeons, %d ohne Polestar-Eintrag -> %s' % (len(need), len(inst), len(missing), OUT))


if __name__ == '__main__':
    main()
