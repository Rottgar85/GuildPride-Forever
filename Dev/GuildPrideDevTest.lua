-- GuildPride: Testliste des Entwicklers (Entwicklerfenster › „Testliste“) – nur für ihn, ohne Übersetzung
-- Links: offen → geht → geht nicht → offen. Rechts: Notiz. Was geht, bleibt abgehakt; steht bei
-- einem Punkt eine neuere Fassung (v), zählt ein älterer Haken nicht mehr.
-- Gespeichert: GuildPrideDB.devTests = { [id] = { s = "ok"/"bad", v = Version, t = Zeit, note = Text } }
local ADDON, ns = ...

local T = {}
ns.DevTest = T

-- { Kennung, Bereich, was zu tun ist und was passieren soll, geändert in }
T.ITEMS = {
    { "silvester", "Hauptfenster", "/gp silvester, dann /gp: Wunderkerzen oben links funkeln, Luftschlangen am Rand, Konfetti fällt und Raketen steigen beim Öffnen und sind nach wenigen Sekunden weg; Baum und Girlande sind solange aus; noch einmal /gp silvester stellt alles zurück", "2.54.0" },
    { "advent", "Hauptfenster", "Oben links steht ein Tannenbaum mit so vielen brennenden Kerzen wie Adventssonntage waren; die Flammen flackern; am oberen Rand hängt eine Girlande, die Lämpchen funkeln; Titel und Schließen-Knopf bleiben frei", "2.53.0" },
    { "dungeons", "Dungeons", "/gp dungeons: Bosse mit deutschen Namen, Beute mit Symbol und Tooltip, Umschalt+Klick verlinkt; Knopf „Karte“ zeigt die Spielkarte", "2.53.0" },
    { "dfilter", "Dungeons", "/gp dungeons: Knöpfe Klasse und Slot öffnen ein Menü; Trefferliste zeigt Item, Dungeon und Boss; Klick springt zum Boss; X setzt zurück; nur passende Rüstung und Waffen", "2.53.0" },
    { "dkarte", "Dungeons", "Dungeon betreten: Karte geht auf und schließt draußen; alle Karten haben ein Bild (auch die vier neuen); im Kloster und Düsterbruch „Flügel wählen“, die Wahl bleibt gemerkt", "2.53.0" },
    { "start", "Grundlagen", "Einloggen und /reload: kein roter Fehler", "2.43.1" },
    { "chat", "Grundlagen", "Gilde, Flüstern, Gruppe schreiben: kommt an, auch im Kampf", "2.38.0" },
    { "keys", "Grundlagen", "Tastatur: laufen, Zauber, Enter gehen immer, auch bei offenen Fenstern", "2.38.0" },
    { "suche", "Grundlagen", "/gp suche und Lupe oben: findet Mitglied, Einstellung, Befehl; Klick öffnet", "2.43.0" },
    { "hilfe", "Grundlagen", "/gp hilfe: Liste, ein Klick führt den Befehl aus", "2.43.0" },
    { "einst", "Grundlagen", "Einstellungen: kurz; „… weitere“ klappt den Abschnitt auf, „Alle zeigen“ alles, Sprungleiste und Suche stimmen", "2.43.1" },
    { "paket", "Grundlagen", "/gp paket raid und /gp paket all: Schalter ändern sich, Spiel läuft weiter", "2.42.0" },
    { "neuling", "Grundlagen", "Ganz neue Installation: Einführung, danach kein Buff-Food- und kein Schlafsack-Fenster", "2.43.1" },
    { "farben", "Grundlagen", "Farben für Farbenblinde an: Listen in den Reitern gut lesbar", "2.43.0" },
    { "heute", "Grundlagen", "Übersicht › Heute: Event, eigene Auktionen (nach „Meine Auktionen“), Post, Abklingzeiten stimmen; Seite läuft nicht über", "2.44.0" },
    { "roster", "Grundlagen", "Gildenliste: Einloggen, Ausloggen, Beförderung und Levelaufstieg erscheinen nach spätestens ein paar Sekunden", "2.44.0" },
    { "sicherung", "Grundlagen", "Datensicherung: sichern, zurückspielen; Rezepte, Preise und Chatverlauf sind noch da", "2.44.0" },
    { "bereit", "Raid", "Bereitschaftscheck starten: Fenster geht auf, Probleme stehen oben", "2.43.0" },
    { "boss", "Raid", "/gp boss: Notiz mit mehreren Zeilen, geht beim Betreten der Instanz auf", "2.43.0" },
    { "loot", "Raid", "Seltenes in der Gruppe looten: steht in /gp loot, auch beim zweiten Offizier", "2.43.0" },
    { "cd", "Raid", "/gp abklingzeiten: Wiedergeburt eines Mitglieds läuft herunter", "2.43.0" },
    { "event", "Raid", "Event läuft: 10 Minuten danach steht die Anwesenheit, Nachzügler kommen dazu", "2.43.0" },
    { "quests", "Gilde", "/gp quests: Mitglied mit gleicher Quest erscheint, Klick lädt ein", "2.42.0" },
    { "material", "Gilde", "/gp material: Ziel über den Namen anlegen, Zusage eintragen, zweiter Spieler sieht es", "2.43.0" },
    { "paten", "Gilde", "/gp paten: Pate werden; neues Mitglied online meldet sich beim Paten", "2.43.0" },
    { "quiz", "Gilde", "/gp quiz: Frage stellen, schnellste richtige Antwort zählt, Rangliste stimmt", "2.43.0" },
    { "jagd", "Gilde", "/gp jagd: Station anlegen, zweiter Spieler findet sie", "2.43.0" },
    { "album", "Gilde", "Bosskill in der Gruppe: steht in /gp album", "2.42.0" },
    { "kacheln", "Gilde", "Planen › Werkzeuge: Kacheln, Rechtsklick blendet aus und wieder ein", "2.43.0" },
    { "block", "Gilde", "/gp block Testname Grund: rotes X, Einladen wird abgelehnt, /gp unblock entfernt", "2.36.0" },
    { "frage", "Gilde", "Twink: /gp willkommen › Frage senden; Offizier sieht sie und antwortet", "2.40.0" },
    { "links", "Gilde", "Verwaltung › Links der Gilde speichern; Knöpfe in /gp willkommen zeigen sie", "2.40.0" },
    { "msg", "Nachrichten", "/gp nachrichten: senden, zugestellt, an Offline-Spieler später zugestellt", "2.39.0" },
    { "flustern", "Nachrichten", "Angeflüstert werden: Fenster geht auf, Antwort kommt als normales Flüstern an", "2.40.0" },
    { "handwerk", "Handwerk", "Reiter Handwerk: Klick auf Beruf eines Mitglieds; geht es nicht auf, klappen seine Rezepte auf", "2.43.1" },
    { "luecken", "Handwerk", "/gp luecken: Symbole wählen den Beruf, Liste füllt sich in wenigen Sekunden, Tooltip stimmt", "2.43.1" },
    { "lernen", "Handwerk", "/gp luecken: Rechtsklick „Das lerne ich“ erscheint beim zweiten Spieler, gelernt verschwindet es", "2.44.0" },
    { "herstellkosten", "Auktionshaus", "Item-Tooltip: Herstellkosten und Gewinn stimmen nach dem Update (Rezepte gepackt)", "2.44.0" },
    { "tipps", "Auktionshaus", "GuildPride-Auktionshaus › Verkaufen › Tipps: Liste, Suchen und Zurück gehen, Knopf sitzt richtig", "2.44.0" },
    { "berufslink", "Handwerk", "Berufs-Link vom eigenen Heimatserver: Blizzards Fenster geht auf", "2.43.1" },
    { "berater", "Auktionshaus", "Item-Tooltip: BEHALTEN, HÄNDLER oder AUKTIONSHAUS, darunter Preise und Unterschied", "2.43.1" },
    { "tipblock", "Auktionshaus", "Item-Tooltip: ein Block GuildPride, Umschalt zeigt mehr Zeilen, Preis vom Server kommt nach", "2.43.1" },
    { "marken", "Auktionshaus", "Farbmarken in den Taschen einschalten: Farbe passt zur Empfehlung im Tooltip", "2.43.1" },
    { "kanal", "Nachrichten", "/gp spieler: andere Spieler erscheinen, auch nach langem Spielen ohne Ausloggen", "2.43.1" },
    { "tracker", "Handwerk", "/gp tracker: Rezept tracken, herstellen, Zähler geht herunter", "2.41.0" },
    { "angeln", "Handwerk", "Angeln mit einer Taste: auswerfen, einholen, Fang wird gezählt", "2.41.0" },
    { "ahpreis", "Auktionshaus", "Tooltip: Preis, Melder, Verlauf wie vor dem Update (neue Speicherform)", "2.43.1" },
    { "ahscan", "Auktionshaus", "Auktionshaus öffnen, suchen, verkaufen; nach /reload sind die Preise noch da", "2.43.1" },
    { "ahliste", "Auktionshaus", "Einkaufsliste: kaufen zieht die Menge ab", "2.38.0" },
    { "post", "Auktionshaus", "Briefkasten öffnen: Zeile mit verkauft und abgelaufen", "2.39.0" },
    { "gruppe", "Unterwegs", "Gruppensuche: anmelden, Browser durchsuchen, Filter", "2.43.1" },
    { "karte", "Unterwegs", "Karte und Minimap: Gildenmitglieder und Zettel in der Nähe", "2.41.0" },
    { "schiff", "Unterwegs", "Anleger und Tiefenbahn: Zeiten und Erinnerung", "2.39.0" },
    { "rares", "Unterwegs", "/gp rares: Rare gesehen, Meldung kommt beim zweiten Spieler an", "2.41.0" },
    { "tester", "Entwickler", "/gp dev › Tester: Haken vor einen Namen, er sagt Ja, sieht die Probe-Zeile unter Heute; Haken weg kommt an", "2.45.0" },
    { "fehler", "Entwickler", "Mit Haupt einloggen: Fehler und Nutzung von Spielern kommen an", "2.43.0" },
    { "buffwarn", "Buffs", "Buff-Food-Erinnerung an: 2 Min. vor Ablauf von „Satt“ kommt das Fenster mit „Satt noch … Min.“", "2.46.0" },
    { "buffnur", "Buffs", "Nur „Satt“ zählt: beim Sitzen mit „Essen“ bleibt die Erinnerung; Rezepte stehen nicht im Fenster", "2.46.0" },
    { "buffkoch", "Buffs", "Kein Buff-Food dabei (Kochkunst einmal geöffnet): Tooltip nennt kochbares Essen und Twinks mit Buff-Food", "2.46.0" },
    { "buffgruppe", "Buffs", "Zahnrad › „nur in Instanzen und Gruppen“: allein in der Welt kein Fenster, in der Gruppe schon", "2.46.0" },
    { "buffbereit", "Buffs", "Bereitschaftscheck ohne „Satt“: Zeile im Chat und Essen-Fenster", "2.46.0" },
    { "buffoffen", "Buffs", "/gp buff bei abgeschalteter Erinnerung: Fenster bleibt offen, bis X", "2.46.0" },
    { "cdkampf", "Handwerk", "Kampf mit offener Kompaktansicht: kein Fehler „dur“; Transmutieren/Mondstoff behalten die Restzeit", "2.46.0" },
    { "chatbudget", "Nachrichten", "Als Tester: Discord-Zeile und Begrüßung gleichzeitig – beide kommen an, keine Meldung „Chat message limits exceeded“", "2.46.0" },
    { "stufe", "Grundlagen", "Beim Einloggen Frage Light/Medium/Max; Light: kein Handwerk-Reiter, keine Abschnitte Auktionshaus/Handwerk/Reisen/Komfort/Buffs, /gp handwerk gesperrt, kein Rare-Knopf", "2.46.0" },
    { "nutzerzahl", "Grundlagen", "Entwickler: /gp dev › Nutzerzahl zeigt heute/7/30 Tage, Stufen und Versionen (Spieler melden sich einmal am Tag von selbst)", "2.46.0" },
    { "leistung", "Entwickler", "/gp leistung start, eine Weile spielen, /gp leistung: Liste mit Zeiten je Teil", "2.46.0" },
    { "leveln", "Komfort", "Beim Leveln: unter „Heute“ und mit /gp leveln EP/Std., Zeit bis zum Level, Ruhebonus; Levelaufstieg schreibt die Zeile in den Chat", "2.46.0" },
    { "levelbalken", "Komfort", "Unter der Höchststufe: Balken oben mit Level, %, EP/Std.; Ruhebonus hellblau; ziehen verschiebt (bleibt nach /reload); Rechtsklick blendet aus", "2.46.0" },
    { "berufsleiste", "Komfort", "Berufsleiste an (Komfort oder /gp berufsleiste): Leiste zeigt z. B. „Schneiderei 187/225“; Beruf steigt = Leiste springt dorthin; Klick blättert; ziehen verschiebt (bleibt nach /reload); Rechtsklick-Menü: Beruf (z. B. Kochkunst) fest wählen, bleibt auch wenn Schneiderei steigt; „Automatisch“ springt wieder; „Ausblenden“", "2.51.2" },
    { "sammelleiste", "Komfort", "Sammelleiste an (Komfort oder /gp sammelleiste): zweite, grüne Leiste nur für Kräuterkunde/Bergbau/Kürschnerei/Angeln; Kraut pflücken = Leiste steigt, Berufsleiste bleibt; eigene Position (bleibt nach /reload); Rechtsklick-Menü wie bei der Berufsleiste", "2.51.2" },
    { "bezugsquelle", "Handwerk", "/gp handwerk: Schritt mit Bauplan zeigt „Bauplan – Händler: Name (Gebiet)“; Strg+Klick (oder Klick bei geschlossenem Berufsfenster) öffnet die Karte beim Händler/Lehrer mit großem Punkt und Wegpunkt; Knopf „Auf der Karte“ im Kasten „Als Nächstes“; nur Händler deiner Fraktion", "2.52.0" },
    { "gildenrezept", "Handwerk", "Tooltip eines Schritts in /gp handwerk und eines Bauplans in der Tasche: grüne Zeile „In der Gilde kann es: …“ nennt Mitglieder, die das Rezept können (nicht dich, nicht deine Twinks); Antworten von „Gilde fragen“ zählen mit", "2.52.0" },
    { "fischgruende", "Handwerk", "Angel-Leiste: Zeile „Hier beißen: …“ stimmt fürs Gebiet; „Wo beißt was?“ (oder /gp fische) listet Fische, Klick zeigt Gebiete auf der Karte; Fisch-Tooltip „Angeln: …“; nach einem Fang zählt das Gebiet mit", "2.52.0" },
    { "ruf", "Komfort", "Ruf bei einer anderen Fraktion bekommen: Rufleiste springt dorthin", "2.46.0" },
    { "vorrat", "Komfort", "Reagenz unter die Mindestmenge (z. B. Seelensplitter < 3): Hinweis; beim Händler „Vorrat knapp“ mit „dieser Händler hat“", "2.46.0" },
    { "taschen", "Komfort", "Taschen bis auf 3 freie Plätze füllen: ein Hinweis mit Vorschlägen (Graues zuerst), nicht bei jedem Gegenstand", "2.46.0" },
    { "reparatur", "Komfort", "Reparieren an, beim Händler mit kaputter Rüstung: repariert, Chat nennt den Preis; aus: nichts passiert", "2.46.0" },
    { "plunder", "Komfort", "Plunder verkaufen an: beim Händler wird Graues verkauft, Chat nennt Anzahl und Erlös; Rückkauf geht", "2.46.0" },
    { "questauto", "Komfort", "Quests automatisch an: annehmen und abgeben; mehrere Belohnungen = selbst wählen; Umschalt halten = nichts", "2.46.0" },
    { "einladen", "Komfort", "Einladungen annehmen an: Gildenmitglied lädt ein = drin; Fremder = normale Frage", "2.46.0" },
    { "duell", "Komfort", "Duelle ablehnen an: Fremder fordert = abgelehnt, Chatzeile; Gildenmitglied darf (wenn erlaubt)", "2.46.0" },
    { "ruhestein", "Komfort", "Ruhestein in der Tasche: Ort und „bereit (in … Min.)“ unter „Heute“ und im Tooltip", "2.46.0" },
    { "chatlinks", "Komfort", "Link im Gildenchat (z. B. discord.gg/…): /gp links zeigt ihn zum Kopieren; Chat sieht aus wie immer", "2.46.0" },
    { "qolmenu", "Komfort", "/gp qol: Fenster mit allen Komfort-Schaltern; Haken ändern wirkt sofort und steht genauso in den Einstellungen; Esc schließt", "2.46.0" },
    { "diaggeheim", "Entwickler", "Nach einem Kampf oder in einer Instanz /gp diag: Abschnitt „Geschützte Werte“ mit Stellen", "2.46.0" },
    { "selbsttest", "Entwickler", "/gp selbsttest draußen, mit Ruhestein, in einer Gilde: Kopierfenster mit 10 Punkten (OK/FEHLT/UNSICHER), oben Interface, Build und Sprache; an der offenen Flugkarte wiederholt ist „taxi“ nicht mehr UNSICHER; nichts wird gesendet", "2.60.0" },
    { "leistungmon", "Entwickler", "Nach /gp reise, /gp upgrades, /gp heute, /gp rueckblick: /gp leistung (ohne start) listet diese Rechnungen mit zuletzt, längste und Anzahl, darunter die gespeicherten Daten je Teil; Schalter „Leistung: … warnen“ unter Allgemein", "2.60.0" },
    { "eingang", "Reisen", "/gp reise onyx: Onyxias Hort als Raid-Eingang; /gp dungeons › Todesminen › „Reisezeit dorthin“: Ziel liegt am Eingang in Mondbruch, Klick setzt den Wegpunkt; Schwarzfelstiefen nimmt den näheren Eingang (Sengende Schlucht oder Brennende Steppe); /gp selbsttest: „entrances“ OK", "2.60.0" },
    { "rufplan", "Komfort", "/gp ruf: Fraktionen mit Stufe und Rest; Klick zeigt offene Quests mit Ruf (Klick: Wegpunkt), „Verfolgen“ – dann steht die Fraktion im Tagesplaner (/gp heute); nach Ruf-Gewinn ändert sich die Zahl", "2.60.0" },
    { "anwesenheit", "Raid", "Als Offizier ein Raid-Event mit Absage und Nachzügler (>10 Min.): /gp anwesenheit zeigt Rangliste mit Quote, pünktlich, Absagen; „Nur Raids“, Monat < >, „Export“ öffnet das Kopierfenster", "2.60.0" },
    { "allianzseite", "Allianz", "Nach einem Neustart des Spiels: Eintrag „Gildenallianz“ in der Gruppe Gilde; Seite öffnet ohne Fehler, „Allianz gründen“ fragt nach dem Namen; „Verlassen“ räumt alles weg", "2.62.0" },
    { "allianzverbinden", "Allianz", "Zwei Gilden mit je einem Offizier (beide Tester): einladen, annehmen, bestätigen; beide sehen die andere Gilde als „verbunden“. Kommt „hat nicht geantwortet“, geht Flüstern zwischen Gilden nicht", "2.62.0" },
    { "allianzmitglied", "Allianz", "Ein einfaches Mitglied (Tester) sieht die Allianz, obwohl ein Offizier sie gegründet hat, der nicht Gildenleiter ist", "2.62.0" },
    { "allianzchat", "Allianz", "Chat einschalten (Seite › Wir teilen), /gp a Hallo und Eingabefeld auf der Seite: kommt in beiden Gilden genau einmal an; andere Gilde kurz offline = kommt später nach", "2.62.0" },
    { "allianzevent", "Allianz", "Neues Event auf der Seite anlegen, andere Gilde meldet sich mit Rolle an, ändern und löschen kommt drüben an", "2.62.0" },
    { "planseite", "Planung", "Nach einem Neustart des Spiels: Eintrag „Planung“ in der Gruppe Aktivitäten; Kacheln öffnen ihr Fenster; Einstellungen › Planung: Schalter aus = Kachel und Zeile weg", "2.63.0" },
    { "ids", "Planung", "Mit Raid-Sperre: /gp ids zeigt Raid, Bosse und Ablauf; nach dem Ausloggen eines Twinks erscheinen dessen Sperren mit Datum; eigener Eintrag „Onyxias Hort; 48“ erscheint und lässt sich löschen; /gp selbsttest › „planning“ zeigt GetSavedInstanceInfo vorhanden", "2.63.0" },
    { "idsgilde", "Planung", "Zwei Mitglieder mit „Raid-Sperren teilen“ an: Offizier sieht in /gp ids › Gilde, wer für welchen Raid frei ist; mit Schalter aus kommt nichts an", "2.63.0" },
    { "berufscds", "Planung", "Alchemist mit Transmutieren auf Abklingzeit: /gp cds zeigt die Restzeit; nach Ablauf „bereit“ und Zeile im Tagesplaner", "2.63.0" },
    { "sets", "Planung", "/gp sets: „Aktuelle speichern …“, Rolle wählen, ein Teil in die Bank legen: „fehlt“ mit Quelle; „Anlegen“ im Kampf verweigert, außerhalb legt es die Teile aus den Taschen an", "2.63.0" },
    { "termine", "Planung", "Offizier mit mehreren erfassten Raids: /gp termine zeigt Vorschläge mit Prognose; Klick auf einen Vorschlag öffnet den Event-Dialog mit Datum und Uhrzeit vorausgefüllt; bestehende Events bleiben unverändert", "2.63.0" },
    { "logistik", "Planung", "Item-Tracker auf Twink A, Material auf Twink B: /gp logistik empfiehlt die Lieferung; Klick übernimmt sie; am Briefkasten von B erinnert der Chat; erledigt erst nach Klick in „Lieferungen“", "2.63.0" },
    { "farm", "Planung", "Nach etwas Bergbau: /gp farm zeigt die Punkte des Gebiets als Rundweg mit Länge und Zeit; „Nächster Punkt“ setzt den Wegpunkt; ohne Auktionspreis steht „Fehlt: Kein Auktionspreis“", "2.63.0" },
    { "sammlung", "Planung", "/gp sammlung: „Reittiere: 5“ und „Ruf: <Fraktion>; Ehrfürchtig“ zeigen den echten Stand; ist das Reittier-Journal nicht lesbar, steht „nicht lesbar“ und ? oben", "2.63.0" },
    { "lootanalyse", "Planung", "Offizier: /gp lootanalyse zeigt Spieler, Hinweise, Slots, Klassen, Instanzen; „Bericht“ öffnet das Kopierfenster; Mitglied ohne Rechte bekommt nur den Hinweis „nur Offiziere“", "2.63.0" },
    { "planerabhaken", "Planung", "/gp heute: Rechtsklick auf eine Zeile hakt sie für heute ab; Knopf „alle Charaktere“ filtert nach Charakter", "2.63.0" },
    { "intelseite", "Intelligence", "Nach einem Neustart: Eintrag „Intelligence“ in der Gruppe Aktivitäten; /gp intel öffnet die Seite; Karten Als Nächstes, Charaktere, Raid, Gilde, Wirtschaft, Welt, Warnungen erscheinen ohne Lua-Fehler", "2.64.0" },
    { "intelklick", "Intelligence", "Klick auf eine Empfehlung öffnet das passende Fenster (Instanz-IDs, Materialliste, Events, Twinks …); Tooltip zeigt Stufe, Gründe und Quellen", "2.64.0" },
    { "intelstatus", "Intelligence", "Rechtsklick: Empfehlung weg und Chatzeile „Erledigt“; Umschalt+Rechtsklick „Ignoriert“; Strg+Rechtsklick „Verschoben“; nach /reload bleibt sie weg; Zeile „Ausgeblendet …“ holt alles zurück", "2.64.0" },
    { "intelraid", "Intelligence", "Zusage zu einem Raid-Event in den nächsten 48 Std. mit kaputter Ausrüstung oder ohne Tränke: Empfehlung „Vorbereiten für …“ unter Raid", "2.64.0" },
    { "intelrollen", "Intelligence", "Offizier, Raid-Event mit Zusagen ohne Tank: Empfehlung „es fehlen … Tank(s)“; Mitglied ohne Rechte sieht sie nicht", "2.64.0" },
    { "intelgilde", "Intelligence", "Materialliste sucht ein Item, das ein Twink hat: Empfehlung „Die Gilde sucht …“ mit Twink-Namen", "2.64.0" },
    { "intelaus", "Intelligence", "Einstellungen › Planung: „GuildPride Intelligence“ aus → Seite zeigt nur den Hinweis, Zeile auf „Mein Fortschritt“ weg; einzelne Regel aus → ihre Empfehlungen weg", "2.64.0" },
    { "intelleistung", "Intelligence", "/gp leistung: „GuildPride Intelligence“ steht in der Liste, Auswertung deutlich unter 50 ms; /gp selbsttest › „intel“ ist OK", "2.64.0" },
    { "handelsbuch", "Handelsbuch", "Etwas im Auktionshaus verkaufen, Briefkasten öffnen: /gp handelsbuch zeigt den Verkauf (Erlös nach Gebühr, Menge, Käufer). Briefkasten schließen und wieder öffnen: kein doppelter Eintrag", "2.65.0" },
    { "handelsbuchhand", "Handelsbuch", "Knopf „Buchung …“: „+12g Test“ und „-3g 50s Reparatur“ eintragen; Summen oben stimmen; Shift + Rechtsklick löscht einen Eintrag; Knopf „Alle Charaktere“ / „Nur dieser Charakter“ filtert", "2.65.0" },
    { "questtwinks", "Questbuch", "Mit einem Twink einloggen, Questbuch einmal öffnen, zurück zum Main: Tooltip einer angefangenen Kette zeigt „Deine anderen Charaktere“ mit Stand", "2.65.0" },
    { "intelquest", "Intelligence", "Kette mit nur noch 1–2 offenen Quests: Empfehlung „Questkette fast fertig“; Twink unter Stufe 60: „… (Stufe X): Quests in …“; Klick öffnet das Questbuch im Gebiet", "2.65.0" },
    { "intelzeit", "Intelligence", "Unter „Als Nächstes“ steht „Zeit für diese Liste: etwa …“ (nur wenn Empfehlungen mit Zeitschätzung da sind)", "2.65.0" },
    { "aufgabenoffi", "Aufgabenbrett", "Als Offizier /gp aufgaben › „Neue Aufgabe …“ mit „Kräuter sammeln; 20 Friedensblumen; 3; 2“: Aufgabe mit Frist und 2 Plätzen erscheint; ein zweiter Spieler mit 2.66 sieht sie nach kurzer Zeit (oder nach dem Einloggen)", "2.66.0" },
    { "aufgabenmitglied", "Aufgabenbrett", "Als Mitglied: „Ich übernehme“, dann „Fertig melden“; der Offizier sieht den Namen mit ✓ und unter Intelligence „fertig gemeldet – abhaken?“; „Abhaken“ setzt die Aufgabe auf erledigt (grün)", "2.66.0" },
    { "bossstrategie", "Boss-Notizen", "Als Offizier /gp boss › „Vorlage“: Phase, Tank, Heiler, Schaden, Achtung und zwei Checklisten-Zeilen ausfüllen und speichern; Anzeige ist gegliedert, „Checkliste“ öffnet die Liste zum Abhaken; nach /reload sind die Haken noch da", "2.66.0" },
    { "intelcheck", "Intelligence", "Zusage zu einem Raid in den nächsten 48 Std., dessen Boss-Notizen eine Checkliste haben: Empfehlung „Checkliste für …: n Punkte offen“; Klick öffnet die Checkliste", "2.66.0" },
    { "zentrale", "Intelligence", "/gp zentrale: alle Charaktere mit Stufe, Gold, Talenten (z. B. 31/20/0), Questbuch-Stand; Knopf „Sortierung“ wechselt die Spalte, der eingeloggte Charakter bleibt oben; Maus über eine Zeile zeigt Berufe und Stand", "2.67.0" },
    { "konflikt", "Intelligence", "Für zwei Events zusagen, die weniger als 3 Std. auseinander beginnen: Empfehlung „Zwei Zusagen kurz hintereinander“ unter Raid", "2.67.0" },
    { "ruhmeshalle", "Planung", "Seite Planung: Kacheln „Charakter-Zentrale“ und „Ruhmeshalle“ öffnen die Zentrale bzw. den Jahresrückblick", "2.67.0" },
    { "talentdaten", "Talentplaner", "/gp talente diagnose (ab Stufe 10): Zeile „Daten: Baum …, N Talente, … mit Voraussetzung, … mit Reihen-Sperre, max. 51 Punkte“ und drei Bäume mit Namen; Text bitte kopieren und schicken", "2.68.0" },
    { "talentbuild", "Talentplaner", "/gp talente › „Neu …“ PvE DPS: Punkte per Linksklick setzen, Rechtsklick zurück; Reihe 2 erst nach 5 Punkten im Baum, Talent mit Pfeil erst nach vollem Vorgänger; „Speichern“; nach /reload ist der Build noch da", "2.68.0" },
    { "talentziel", "Talentplaner", "Zweiten Build anlegen, „Als Ziel“: grüner Stern wandert; im Talentfenster der Knopf „Build wechseln“ schaltet zwischen den Builds um", "2.68.0" },
    { "talentmarkierung", "Talentplaner", "Zielbuild mit „Meine Talente übernehmen“ anlegen, ein paar Punkte mehr planen, speichern, Talentfenster öffnen: gesetzte Talente grün, geplante gelb mit „+N“, nichts rot", "2.68.0" },
    { "talentrot", "Talentplaner", "Im Talentfenster einen Punkt in ein Talent setzen, das nicht im Zielbuild ist (nicht übernehmen): Rahmen wird sofort rot mit „x“; zurücknehmen: Rahmen weg", "2.68.0" },
    { "talentfortschritt", "Talentplaner", "Kasten rechts neben dem Talentfenster: „x von y Zielpunkten korrekt“, offene Punkte, Abweichungen, Fortschritt in %, nächster Punkt nur, wenn er schon setzbar ist", "2.68.0" },
    { "talentauf", "Talentplaner", "Talentfenster mehrmals öffnen und schließen, Reiter wechseln: Markierungen stimmen jedes Mal, keine doppelten Rahmen, kein Lua-Fehler; im Kampf nichts Auffälliges", "2.68.0" },
    { "talenttaint", "Talentplaner", "/console taintLog 1, Talentpunkt setzen und übernehmen: Zauber landet ohne „Aktion durch ein Addon blockiert“ auf der Leiste; Logs\\taint.log ohne GuildPride-Eintrag", "2.68.0" },
    { "talenttwink", "Talentplaner", "Mit einem anderen Charakter einloggen: eigene, leere Buildliste; Intelligence „… hat noch keinen Zielbuild“; Charakter-Zentrale zeigt im Tooltip den Zielbuild-Stand", "2.68.0" },
    { "talentinspect", "Talentplaner", "Einen anderen Spieler betrachten und dessen Talente öffnen: keine Markierung", "2.68.0" },
}

local function DB()
    if type(GuildPrideDB) ~= "table" then return {} end
    if type(GuildPrideDB.devTests) ~= "table" then GuildPrideDB.devTests = {} end
    return GuildPrideDB.devTests
end

-- "2.43.1" → vergleichbare Zahl
local function Value(v)
    local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)")
    return a and (a * 1000000 + b * 1000 + c) or 0
end

-- Stand eines Punkts: "ok", "bad" oder nil; ein Haken zählt nur für die Fassung, ab der der Punkt gilt
function T.State(item)
    local e = DB()[item[1]]
    if type(e) ~= "table" then return nil end
    if e.s == "ok" and Value(e.v) < Value(item[4]) then return nil, e end
    return e.s, e
end

function T.Click(id)
    for _, item in ipairs(T.ITEMS) do
        if item[1] == id then
            local s, e = T.State(item)
            local to
            if s == nil then to = "ok" elseif s == "ok" then to = "bad" end
            local note = e and e.note
            DB()[id] = (to or note) and { s = to, v = Value(item[4]) > Value(ns.VERSION) and item[4] or ns.VERSION,
                t = GetServerTime(), note = note } or nil   -- getestet wird oft schon die kommende Fassung
            return to
        end
    end
end

function T.Note(id, text)
    text = strtrim(text or ""):sub(1, 200)
    local e = DB()[id] or { v = ns.VERSION, t = GetServerTime() }
    e.note = text ~= "" and text or nil
    DB()[id] = (e.s or e.note) and e or nil
end

-- offen, geht, geht nicht
function T.Counts()
    local open, ok, bad = 0, 0, 0
    for _, item in ipairs(T.ITEMS) do
        local s = T.State(item)
        if s == "ok" then ok = ok + 1 elseif s == "bad" then bad = bad + 1 else open = open + 1 end
    end
    return open, ok, bad
end

-- Zeilen { text, id }: was nicht geht zuerst, dann offen, dann erledigt
local PARTS = { { "bad", "|cffff6060Geht nicht|r" }, { nil, "|cffffd100Offen|r" }, { "ok", "|cff40ff40Geht|r" } }
function T.Lines(hideDone)
    local out = {}
    for i = 1, #PARTS do
        local want, title = PARTS[i][1], PARTS[i][2]
        if want ~= "ok" or not hideDone then
            local head = false
            for _, item in ipairs(T.ITEMS) do
                local s, e = T.State(item)
                if s == want then
                    if not head then out[#out + 1] = { text = title }; head = true end
                    out[#out + 1] = { id = item[1], text = ("   |cff999999%s|r  %s%s"):format(item[2], item[3], e and e.note and ("  |cff8cc8ff(" .. e.note .. ")|r") or "") }
                end
            end
        end
    end
    return out
end

-- Bericht zum Kopieren: was nicht geht und alle Notizen
function T.Text()
    local open, ok, bad = T.Counts()
    local out = { ("GuildPride %s: %d gehen, %d gehen nicht, %d offen"):format(tostring(ns.VERSION), ok, bad, open) }
    for _, item in ipairs(T.ITEMS) do
        local s, e = T.State(item)
        if s == "bad" or (e and e.note) then
            out[#out + 1] = ("[%s] %s: %s%s"):format(s == "bad" and "geht nicht" or (s == "ok" and "geht" or "offen"), item[2], item[3], e.note and (" – " .. e.note) or "")
        end
    end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------
-- Messung des Addon-Versands (nur beim Entwickler, nur lokal): GuildPrideDB.netState beim Ausloggen
---------------------------------------------------------------------
local net = { sent = {}, got = {}, own = {}, kinds = {} }
T.net = net
function ns.NetSent(channel, res)
    local k = tostring(channel) .. ":" .. tostring(res)
    net.sent[k] = (net.sent[k] or 0) + 1
end
function T.NetState()
    local function Try(f, ...) if not f then return nil end local ok, v = pcall(f, ...) if ok then return v end return "Fehler: " .. tostring(v) end
    local s = { t = GetServerTime(), up = math.floor(GetTime() - (net.start or GetTime())), sent = net.sent, got = net.got, own = net.own, kinds = net.kinds,
        publicId = Try(ns.PublicChannelId) or 0, dataId = Try(ns.DataChannelId) or 0, queue = Try(ns.QueueLength) or 0,
        lockdown = tostring(Try(C_ChatInfo.InChatMessagingLockdown)), lfg = tostring(Try(ns.PublicLFGOn)), viaChat = tostring(ns.PUBLIC_VIA_CHAT),
        prefix = tostring(Try(C_ChatInfo.IsAddonMessagePrefixRegistered, "GuildPride")), guild = tostring(IsInGuild()), me = tostring(ns.Me()) }
    local v, p = 0, 0
    for _ in pairs(ns.Versions or {}) do v = v + 1 end
    for _ in pairs(ns.Players and ns.Players.public or {}) do p = p + 1 end
    s.versions, s.players = v, p
    s.watch = ns.ChannelWatch and ns.ChannelWatch.stats
    local list = { pcall(GetChannelList) }
    s.channels = {}
    for i = 2, #list do s.channels[#s.channels + 1] = tostring(list[i]) end
    local online = 0
    for i = 1, GetNumGuildMembers() or 0 do if select(9, GetGuildRosterInfo(i)) then online = online + 1 end end
    s.online = online
    return s
end
local nev = CreateFrame("Frame")
ns.RegisterEvents(nev, "PLAYER_LOGIN", "CHAT_MSG_ADDON", "PLAYER_LOGOUT")
nev:SetScript("OnEvent", function(_, event, prefix, msg, channel, sender)
    if event == "PLAYER_LOGIN" then net.start = GetTime() return end
    if event == "PLAYER_LOGOUT" then
        if ns.IsDev and ns.IsDev() and type(GuildPrideDB) == "table" then GuildPrideDB.netState = T.NetState() end
        return
    end
    if issecretvalue and (issecretvalue(prefix) or issecretvalue(channel) or issecretvalue(sender) or issecretvalue(msg)) then
        net.got.secret = (net.got.secret or 0) + 1
        return
    end
    if type(prefix) ~= "string" or not (prefix:find("^Guild") or prefix:find("^GP")) or type(sender) ~= "string" then return end
    local to = ns.Normalize(sender) == ns.Me() and net.own or net.got
    local k = prefix .. ":" .. tostring(channel)
    to[k] = (to[k] or 0) + 1
    if to == net.got and type(msg) == "string" then
        local kind = msg:match("^(%u%w+):") or "?"
        net.kinds[kind] = (net.kinds[kind] or 0) + 1
    end
end)

---------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------
StaticPopupDialogs["GUILDPRIDE_DEV_NOTE"] = {
    text = "Notiz zum Testpunkt (leer = löschen):",
    button1 = OKAY or "OK", button2 = CANCEL,
    hasEditBox = true, editBoxWidth = 300, maxLetters = 200,
    OnShow = function(self, data)
        local eb = self.editBox or self.EditBox
        local e = DB()[data]
        eb:SetText(e and e.note or ""); eb:SetFocus()
    end,
    OnAccept = function(self, data) T.Note(data, (self.editBox or self.EditBox):GetText()); T.Refresh() end,
    EditBoxOnEnterPressed = function(eb)
        local p = eb:GetParent()
        T.Note(p.data, eb:GetText()); p:Hide(); T.Refresh()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local win
local hideDone = true
function T.Refresh()
    if not win or not win:IsShown() then return end
    win.list = T.Lines(hideDone)
    local lines = {}
    for i, l in ipairs(win.list) do lines[i] = l.text end
    local open, ok, bad = T.Counts()
    win.title:SetText(("Testliste: %d offen · %d gehen · %d gehen nicht"):format(open, ok, bad))
    win.toggle:SetText(hideDone and "Erledigte zeigen" or "Erledigte ausblenden")
    win:SetLines(lines)
end

function T.Open()
    if not (ns.IsDev and ns.IsDev()) then return end
    if not win then
        win = ns.ListWindow({ name = "GuildPrideDevTest", title = "Testliste", rows = 20, width = 760,
            sub = "Links: offen › geht › geht nicht. Rechts: Notiz. Mausrad blättert." })
        for i, row in ipairs(win.rows) do
            row:EnableMouse(true)
            row:SetScript("OnMouseUp", function(_, button)
                local l = win.list and win.list[i + win.offset]
                if not (l and l.id) then return end
                if button == "RightButton" then StaticPopup_Show("GUILDPRIDE_DEV_NOTE", nil, nil, l.id)
                else T.Click(l.id); T.Refresh() end
            end)
        end
        local function Button(label, x, fn)
            local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
            if ns.SkinButton then ns.SkinButton(b) end
            b:SetSize(160, 22); b:SetPoint("TOPLEFT", x, win.bottomY); b:SetText(label)
            b:SetScript("OnClick", fn)
            return b
        end
        Button("Bericht kopieren", 14, function() if ns.ShowCopy then ns.ShowCopy("GuildPride-Testliste", T.Text()) end end)
        win.toggle = Button("Erledigte zeigen", 184, function() hideDone = not hideDone; win.offset = 0; T.Refresh() end)
        win:SetScript("OnShow", function() win.offset = 0; T.Refresh() end)
    end
    win:SetShown(not win:IsShown())
end
