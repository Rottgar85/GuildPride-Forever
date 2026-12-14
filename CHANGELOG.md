# GuildPride Changelog

## 2.70.0

**Deutsch**
- Neu: **Levelroute** als eigenes Fenster (`/gp levelroute`, Kachel auf der Seite Planung, Knopf „Im Questbuch“ bleibt): dein Weg durch die Quests als senkrechter Pfad aus Knoten mit Verbindungslinien. Erledigt = grüner Haken, aktiv oder fertig = Gold, gesperrt = grau; die nächste Quest steht groß in der Mitte und pulsiert
- Oben deine Stufe groß, der Erfahrungsbalken bis zur nächsten Stufe und der Fortschritt im aktuellen Gebiet in Prozent. Aufleuchten beim Abschluss einer Quest (grün) und wenn eine Quest frei wird (gold)
- Jede Karte zeigt Questname, Quest-Nr., empfohlene Stufe, Status, Voraussetzung (zum Beispiel „erst: Vorquest“ oder „ab Stufe 18“), Questgeber, Fortschritt der Ziele und die bekannte Belohnung (Erfahrung, Gold). Klick setzt den Wegpunkt zum Questgeber
- Die Reihenfolge richtet sich nach den echten Voraussetzungen aus den Questdaten (Ketten, Vorquests, Stufe, Fraktion, Volk, Klasse, Erledigtes) und nach dem Weg, nicht nach der Quest-Nummer. Beim Levelaufstieg prüft die Route neu und sagt, wie viele Quests jetzt passen
- Neu, ab Werk aus: **Automatik** (Schalter im Fenster und unter Einstellungen › Komfort). Sie nimmt beim Ansprechen des Questgebers nur Quests an, die die Route vorsieht, und gibt fertige ab. Bei mehreren Belohnungen wird die beste laut Upgrade-Finder oder Händlerpreis genommen, sonst wählst du. Umschalt halten: nichts automatisch. Fortschritt gilt je Charakter; Abschluss und Belohnung macht wie immer der Spielserver
- Neu in der Levelroute: **Richtungspfeil** (Knopf im Fenster oder `/gp levelroute pfeil`): kleines verschiebbares Fenster mit Pfeil, Entfernung und Anweisung zur nächsten Station. Der Pfeil zeigt zum Questgeber, bei fertigen Quests zum Abgabeort
- **Weg dorthin**: Ist der Reiseweg per Flug, Schiff, Zeppelin oder Ruhestein schneller (Reisezeit-Rechner), zeigt die Levelroute die Schritte, und der Pfeil führt erst zum Flugmeister oder Anleger, danach zum Ziel
- Neu: **Schrittfenster** der Levelroute (`/gp levelroute`, die große Pfadansicht ist jetzt `/gp levelroute pfad` oder der Knopf **Pfad**): klein, immer nur die nächste Station. Oben die Anweisung mit Entfernung, darunter bei welchem Questgeber du wie viele Quests annimmst oder abgibst („Person 2 von 8“), die Aufgaben der Quests im Log mit Zählern und „Danach:“ die übernächste Station
- Im Schrittfenster: Fortschrittsbalken des Gebiets, **Erfahrung pro Stunde** und Zeit bis zur nächsten Stufe, **Überspringen** mit **Rückgängig** (übersprungene Quests nimmt auch die Automatik nicht), Größe (Knöpfe − und +), Breite (unten rechts ziehen), Deckkraft (Strg + Mausrad) und **Transparent** (nur Text mit Umriss, Bedienung unter der Maus). Befehle: `/gp levelroute größe 1.2`, `breite 340`, `deckkraft 0.7`, `transparent`, `überspringen`, `rückgängig`
- Der Richtungspfeil zeigt jetzt auch die geschätzte Restzeit
- Levelroute: **Dungeon-Quests sind „optional“ markiert** und werden von der Automatik nicht angenommen. Neuer Knopf **Erledigt** im Schrittfenster für Quests, die das Spiel nicht erkennt (Rückgängig nimmt es zurück). Das Schrittfenster **blendet sich im Kampf aus** (`/gp levelroute kampf` schaltet das ab)
- Die Automatik hat einen Hauptschalter und drei Einzelschalter (annehmen, abgeben, beste Belohnung wählen) unter Einstellungen › Komfort
- Levelroute: Führt der schnellste Weg per Flug, wird auf der **Flugkarte des Flugmeisters der Zielflugpunkt mit einem goldenen Ring und „Dein Ziel“ markiert**, dazu ein Hinweis im Chat. Geflogen wird nie automatisch. Schalter unter Einstellungen › Komfort
- Levelroute: Nach dem Annehmen führt der Pfeil jetzt **zum Questgebiet der Aufgaben** („Questgebiet: …“), danach zum Abgabe-NPC. Den Ort liefert das Spiel (Quest-Wegpunkt und Quest-Punkte der Karte); kennt das Spiel ihn nicht, zeigt der Pfeil nicht ins Blaue, sondern der Text nennt das Gebiet. Steht ein Questgeber mit neuen Quests in der Nähe (unter 100 Yards), werden diese zuerst angenommen. Der Wegpunkt-Knopf und der Klick auf eine Karte führen ebenfalls zum Questgebiet

**English**
- New: **Level route** as its own window (`/gp levelroute`, tile on the Planning page, the "In quest book" button stays): your path through the quests as a vertical track of nodes joined by lines. Done = green check, active or ready = gold, locked = grey; the next quest sits large in the middle and pulses
- At the top your level in big numbers, the experience bar to the next level and the progress in the current zone in percent. A flash when a quest is completed (green) and when a quest unlocks (gold)
- Every card shows quest name, quest no., recommended level, status, requirement (for example "first: previous quest" or "from level 18"), quest giver, objective progress and the known reward (experience, gold). A click sets the waypoint to the quest giver
- The order follows the real prerequisites from the quest data (chains, previous quests, level, faction, race, class, completed quests) and the walking distance, not the quest number. On a level up the route is re-checked and tells you how many quests fit now
- New, off by default: **automation** (switch in the window and under Settings › Comfort). When you talk to a quest giver it accepts only quests the route plans and hands in finished ones. With several rewards it picks the best by upgrade finder or vendor price, otherwise you choose. Hold Shift: nothing automatic. Progress is kept per character; completion and reward are always done by the game server
- New in the level route: **direction arrow** (button in the window or `/gp levelroute pfeil`): a small movable window with an arrow, distance and instruction to the next stop. It points to the quest giver, or to the hand-in place for finished quests
- **Way there**: when travel by flight, ship, zeppelin or hearthstone is faster (travel time calculator), the level route lists the steps and the arrow first leads to the flight master or dock, then to the destination
- New: **step window** for the level route (`/gp levelroute`; the large path view is now `/gp levelroute pfad` or the **Path** button): small, always just the next stop. At the top the instruction with distance, below it which quest giver you accept or hand in how many quests at ("person 2 of 8"), the objectives of your logged quests with counters and "Then:" the stop after next
- In the step window: progress bar for the zone, **experience per hour** and time to the next level, **Skip** with **Undo** (skipped quests are not accepted by the automation either), size (buttons - and +), width (drag bottom right), opacity (Ctrl + mouse wheel) and **Transparent** (text with outline only, controls under the mouse). Commands: `/gp levelroute größe 1.2`, `breite 340`, `deckkraft 0.7`, `transparent`, `überspringen`, `rückgängig`
- The direction arrow now also shows the estimated time left
- Level route: **dungeon quests are marked "optional"** and are not accepted by the automation. New **Done** button in the step window for quests the game does not detect (Undo takes it back). The step window **fades out in combat** (`/gp levelroute kampf` turns that off)
- The automation has a master switch and three single switches (accept, hand in, pick best reward) under Settings › Comfort
- Level route: when the fastest way is by flight, the **destination flight point is marked on the flight master's flight map with a golden ring and "Your destination"**, plus a chat hint. It never flies automatically. Switch under Settings › Comfort
- Level route: after accepting, the arrow now **leads to the quest area of the objectives** ("Quest area: …") and then to the hand-in NPC. The game supplies the place (quest waypoint and the map's quest points); when the game does not know it, the arrow does not point at a guess, the text names the zone instead. A quest giver with new quests nearby (under 100 yards) is visited first. The waypoint button and a click on a card also lead to the quest area

## 2.69.0

**Deutsch**
- Alles, was GuildPride mit anderen Spielern teilt, geht jetzt immer und ohne Nachfrage hinaus: Erfolge und Bosse, Questbelohnungen, Abklingzeiten, Gildenquests, Kartenposition, Instanz-IDs und die Charakter-Verknüpfung. Die dazugehörigen Schalter und der Abfrage-Dialog sind weg, ein kleiner Hinweis neben der Suche in den Einstellungen sagt es
- Der Abschnitt „Datenschutz“ in den Einstellungen ist entfernt; Fehlerberichte und Nutzungszähler an den Entwickler stehen jetzt unter Kommunikation
- Der Weihnachts-Tannenbaum im Hauptfenster steht etwas weiter rechts

**English**
- Everything GuildPride shares with other players is now always sent, without asking: achievements and bosses, quest rewards, cooldowns, guild quests, map position, instance IDs and the character link. The matching switches and the question dialog are gone; a small note next to the search in the settings says so
- The "Privacy" section in the settings is removed; error reports and usage counters for the developer are now under Communication
- The Christmas tree in the main window sits a little further to the right

## 2.68.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Talentplaner** (`/gp talente`, Kachel auf der Seite Planung): mehrere Talentbuilds je Charakter anlegen, bearbeiten, umbenennen, duplizieren, löschen und einen als Zielbuild festlegen. Punkte per Klick setzen und zurücknehmen; Reihen-Sperren, Voraussetzungen, Höchstrang und Punkte je Stufe werden geprüft. Notiz, Zielstufe, Export und Import als Text (nur Zahlen, es wird nichts ausgeführt)
- Neu: **Markierung im Talentfenster**: grün = wie im Zielbuild, gelb = es fehlen noch Punkte (mit Anzahl), rot = anders verteilt. Daneben Fortschritt, offene Punkte, Abweichungen und der nächste sinnvolle Punkt (nur, wenn er schon gesetzt werden kann). Aktualisiert sich bei jeder Talentänderung
- Die Talentdaten kommen direkt aus dem WoW-Forever-Client (C_Traits), es gibt keine mitgelieferte Talentliste. Fehlen sie, zeigt GuildPride einen Hinweis statt einer falschen Markierung. GuildPride verteilt nie selbst Talentpunkte
- Neu in **Intelligence**: freie Talentpunkte für den Zielbuild, Abweichung vom Zielbuild, Charakter ohne Zielbuild, unvollständiger Zielbuild eines Twinks. Die **Charakter-Zentrale** zeigt den Zielbuild-Stand im Tooltip, der **Selbsttest** prüft den Talentplaner mit

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **talent planner** (`/gp talente`, tile on the Planning page): create, edit, rename, duplicate and delete several talent builds per character and set one as target build. Add and remove points by click; row locks, prerequisites, highest rank and points per level are checked. Note, target level, export and import as text (numbers only, nothing is executed)
- New: **highlighting in the talent window**: green = as in the target build, yellow = points still missing (with count), red = spent differently. Beside it: progress, open points, differences and the next sensible point (only if it can be spent already). Updates on every talent change
- The talent data comes straight from the WoW Forever client (C_Traits); there is no bundled talent list. If it is missing, GuildPride shows a note instead of a wrong highlight. GuildPride never spends talent points for you
- New in **Intelligence**: unspent points for the target build, difference from the target build, character without target build, incomplete target build of an alt. The **character hub** shows the target build state in its tooltip, the **self test** checks the talent planner too

## 2.67.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Charakter-Zentrale** (`/gp zentrale`, Kachel auf der Seite Planung, Knopf auf der Intelligence-Seite): alle deine Charaktere nebeneinander mit Stufe, Gold, Ruhebonus, Talentpunkten je Baum, Questbuch-Stand und offenen Punkten, sortierbar. Talentpunkte werden beim Einloggen gemerkt
- Neu in **Intelligence**: „Terminkonflikt“ (zwei Zusagen weniger als drei Stunden auseinander) und für Offiziere ein Hinweis der Loot-Analyse, wer oft da war und noch nichts bekommen hat (nur Hinweis, keine Lootvergabe)
- Neu: Kachel **Ruhmeshalle** auf der Seite Planung – öffnet den Jahresrückblick mit Erstkills, Meilensteinen und den Treuesten

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **character hub** (`/gp zentrale`, tile on the Planning page, button on the Intelligence page): all your characters side by side with level, gold, rested XP, talent points per tree, quest progress and open items, sortable. Talent points are saved at login
- New in **Intelligence**: "schedule conflict" (two sign-ups less than three hours apart) and, for officers, a loot analysis hint about who attended often and has received nothing yet (a hint only, no loot distribution)
- New: **Hall of fame** tile on the Planning page – opens the year in review with first kills, milestones and the most loyal members

## 2.66.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Aufgabenbrett der Gilde** (`/gp aufgaben`, Kachel auf der Seite Planung): Offiziere stellen Aufgaben ein (Titel, Beschreibung, Frist, Zahl der Helfer), Mitglieder übernehmen sie und melden sie fertig, ein Offizier hakt ab. Es passiert nichts von selbst – keine Post, kein Gold, kein Loot. Alle in der Gilde brauchen 2.66, um das Brett zu sehen
- Neu: **Boss-Strategien** in den Boss-Notizen: Zeilen wie „Phase 1: …“, „Tank: …“, „Heiler: …“, „Achtung: …“ werden gegliedert angezeigt, deine Rolle aus der Event-Anmeldung ist hervorgehoben. Zeilen mit „[ ] …“ bilden eine **Checkliste** vor dem Pull (Knopf „Checkliste“), die Haken bleiben auf deinem PC. Ältere Versionen zeigen dieselbe Notiz als Text
- Neu in **Intelligence**: übernommene Aufgaben, Aufgaben ohne Helfer, fertig gemeldete Aufgaben (Offiziere) und offene Punkte der Checkliste vor einem Raid mit Zusage

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **guild task board** (`/gp tasks`, tile on the Planning page): officers post tasks (title, description, deadline, number of helpers), members take them and report them done, an officer ticks them off. Nothing happens automatically – no mail, no gold, no loot. Everyone in the guild needs 2.66 to see the board
- New: **boss strategies** in the boss notes: lines like "Phase 1: …", "Tank: …", "Healer: …", "Warning: …" are shown structured, your role from event sign-ups is highlighted. Lines with "[ ] …" form a **checklist** before the pull (button "Checklist"); ticks stay on your PC. Older versions show the same note as text
- New in **Intelligence**: tasks you took, tasks without helpers, tasks reported done (officers) and open checklist items before a raid you signed up for

## 2.65.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Handelsbuch** (`/gp handelsbuch`, Kachel auf der Seite Planung): Auktionsverkäufe und -käufe werden beim Öffnen des Briefkastens gebucht (Erlös nach Gebühr, Menge, Käufer), jeder Brief nur einmal. Eigene Buchungen wie „+12g Verkauf an Gildenmitglied“ oder „-3g 50s Reparatur“ kommen dazu. Summen für 7 und 30 Tage, Bestseller, Filter je Charakter. Bleibt auf deinem PC
- Neu im **Questbuch**: Der Tooltip einer Questkette zeigt, wie weit deine anderen Charaktere damit sind. Der Stand wird jetzt auch nach jeder abgegebenen Quest gemerkt
- Neu in **Intelligence**: „Questkette fast fertig“ (nur noch 1–2 Quests), „Questgebiete für Twinks“ (Gebiet mit vielen offenen Quests in passender Stufe) und „Selbst herstellen statt kaufen“ (gebrauchtes Material, das selbst hergestellt mindestens ein Viertel günstiger ist). Unter „Als Nächstes“ steht die geschätzte Zeit für die Liste

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **trade book** (`/gp tradebook`, tile on the Planning page): auction sales and purchases are recorded when you open your mailbox (proceeds after the cut, quantity, buyer), each mail only once. Add your own entries like "+12g sold to guild member" or "-3g 50s repairs". Totals for 7 and 30 days, best sellers, filter per character. Stays on your PC
- New in the **quest book**: a quest chain's tooltip shows how far your other characters are with it. Progress is now also saved after every quest you turn in
- New in **Intelligence**: "quest chain almost done" (only 1–2 quests left), "questing zones for alts" (a zone with many open quests at a fitting level) and "craft instead of buying" (needed material that is at least a quarter cheaper to craft yourself). "Next up" shows the estimated time for the list

## 2.64.0

**Deutsch**
- Neu: **GuildPride Intelligence** (`/gp intel`, Seite „Intelligence“ in der Gruppe Aktivitäten): verbindet Tagesplaner, Instanz-IDs, Events, Twink-Logistik, Materialliste, Gildenaufträge, Sammelziele und mehr zu einer Liste mit Stufen – Muss heute, Empfehlenswert, Kann warten, Optional. Jede Empfehlung sagt, warum sie dort steht und woher die Daten kommen; ein Klick öffnet das zuständige Werkzeug
- Neu: Hinweise, die es vorher nicht gab: Post läuft auf einem Twink ab, Beruf eines Twinks am Rang-Limit, Vorbereitung vor einem Raid mit Zusage (Reparatur, Tränke, Buff-Food), Rollenlücken bei Events (Offiziere), Zusage für einen Raid, für den du schon gespeichert bist, Material, das die Gilde sucht und deine Charaktere haben, Gildenaufträge, die du herstellen kannst, Überschuss mit Auktionspreis
- Rechtsklick hakt eine Empfehlung ab (Umschalt: ignorieren, Strg: auf morgen). Sie kommt erst wieder, wenn sich die Lage ändert. Alte oder unvollständige Daten sind markiert und landen nie unter „Muss heute“
- Alles bleibt auf deinem PC, es wird nichts gesendet. Hauptschalter und jede Regel einzeln unter Einstellungen › Planung

**English**
- New: **GuildPride Intelligence** (`/gp intel`, page "Intelligence" in the Activities group): combines the day planner, instance IDs, events, alt logistics, material list, guild orders, collection goals and more into one list with levels – must do today, recommended, can wait, optional. Each recommendation says why it is there and where the data comes from; a click opens the responsible tool
- New: hints that did not exist before: mail expiring on an alt, an alt's profession at rank cap, preparation before a raid you signed up for (repairs, potions, buff food), role gaps in events (officers), sign-up for a raid you are already saved to, material the guild needs and your characters have, guild orders you can craft, surplus with an auction price
- Right-click ticks a recommendation off (Shift: ignore, Ctrl: tomorrow). It only comes back when the situation changes. Old or incomplete data is marked and never lands under "must do today"
- Everything stays on your PC, nothing is sent. Main switch and every rule separately under Settings › Planning

## 2.63.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Planung** als eigene Seite (Gruppe Aktivitäten) und Karte **„Mein Fortschritt“** auf der Übersicht. Was dort erscheint, stellst du unter Einstellungen › Planung ein; jedes Werkzeug lässt sich ausschalten
- Neu: **Instanz-IDs** (`/gp ids`): Raid-Sperren aller deiner Charaktere mit Ablaufzeit, Boss-Fortschritt, Tages- und Wochenreset, eigene Einträge von Hand. Teilen mit der Gilde nur mit eigenem Schalter (ab Werk aus), dann sehen Offiziere, wer für welchen Raid frei ist
- Neu: **Berufs-Abklingzeiten** (`/gp cds`): Transmutieren, Mondstoff, Salzstreuer aller Charaktere mit Filter; fehlt eine Zeit, trägst du sie selbst ein
- Neu: **Ausrüstungssets je Rolle** (`/gp sets`): angelegte Ausrüstung speichern, fehlende Teile mit Dropquelle, Wertung über Scales, fehlende Teile auf die Wunschliste. Anlegen nie im Kampf
- Neu: **Terminvorschläge** für Offiziere (`/gp termine`): aus der erfassten Anwesenheit, mit Tanks und Heilern. Nur Vorschläge, bestehende Events bleiben unverändert
- Neu: **Twink-Logistik** (`/gp logistik`): Materialbedarf aus dem Item-Tracker, Bestände aller Charaktere, Empfehlung „32× von B an A“. Lieferungen gelten erst als erledigt, wenn du sie bestätigst; GuildPride verschickt keine Post. Goldbewegungen zum Eintragen
- Neu: **Farmrouten** (`/gp farm`): Rundweg durch deine eigenen Sammelpunkte mit Runden- und Anreisezeit, Wert je Runde und Bedarf. Fehlende Daten stehen dabei, statt geschätzt zu werden
- Neu: **Sammelziele** (`/gp sammlung`): Reittiere, Haustiere, Ruf, Gegenstände und eigene Ziele; automatisch, wo das Spiel es verrät, sonst von Hand
- Neu: **Loot-Analyse** für Offiziere (`/gp lootanalyse`): Beute je Spieler, Slot, Klasse und Raid, DKP und Hinweise auf Ungleichgewichte, Bericht zum Kopieren. Nur Auswertung, GuildPride vergibt keinen Loot
- Verbessert: **Tagesplaner**: Rechtsklick hakt einen Punkt für heute ab, Filter nach Charakter, neue Einträge aus den Planungs-Werkzeugen

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **Planning** as its own page (Activities group) and a **"My progress"** card on the overview. Choose what appears there under Settings › Planning; every tool can be switched off
- New: **instance IDs** (`/gp ids`): raid lockouts of all your characters with expiry, boss progress, daily and weekly reset, manual entries. Sharing with the guild only with its own switch (off by default), then officers see who is free for which raid
- New: **profession cooldowns** (`/gp cds`): transmutes, mooncloth, salt shaker of all characters with filters; if a time is missing, you enter it yourself
- New: **equipment sets per role** (`/gp sets`): save your worn gear, missing items with drop source, score via Scales, missing items to the wishlist. Never equips in combat
- New: **event time suggestions** for officers (`/gp termine`): from recorded attendance, with tanks and healers. Suggestions only, existing events stay unchanged
- New: **alt logistics** (`/gp logistik`): material needs from the item tracker, stock of all characters, suggestions like "32× from B to A". Deliveries only count as done once you confirm them; GuildPride never sends mail. Gold transfers to note down
- New: **farm routes** (`/gp farm`): a loop through your own gathering spots with lap and travel time, value per lap and needs. Missing data is named instead of guessed
- New: **collection goals** (`/gp sammlung`): mounts, pets, reputation, items and your own goals; automatic where the game tells, otherwise by hand
- New: **loot analysis** for officers (`/gp lootanalyse`): loot per player, slot, class and raid, DKP and hints on imbalances, report to copy. Analysis only, GuildPride never assigns loot
- Improved: **day planner**: right-click ticks an entry off for today, filter by character, new entries from the planning tools

## 2.62.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Überarbeitetes Gildenfenster**: dunkler Stahl und Gold, größer, mit aufklappbaren Gruppen links. Rechtsklick auf einen Menüpunkt macht ihn zum Favoriten
- Neu: **Übersicht mit Karten**: Heute, nächste Events, Hinweise, Gruppensuche und Meilensteine auf einen Blick, dazu Sammelseiten für Mitteilungen, Raids und Statistiken
- Neu: **Gildenaufträge ohne Auktionshaus** öffnen, über den Menüpunkt „Aufträge“
- Neu: **Kompakte Ansicht** (Einstellungen › Darstellung); Fenster merken sich ihren Platz und lassen sich zurücksetzen
- Geändert: Es gibt nur noch **ein Aussehen**; Klassisch, Icon-Leiste und Gildenbuch entfallen. Alles, was Daten teilt, steht jetzt unter Einstellungen › Datenschutz
- Neu: **Gildenallianz** (`/gp allianz`, Menüpunkt „Gildenallianz“): Gilden verbinden sich über ihre Offiziere und teilen auf Wunsch Events, Anmeldungen und Chat. Geteilt wird nur, was Offiziere einschalten; Gildeninternes wie DKP und Ränge bleibt in der Gilde. Beide Gilden brauchen diese Version

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **reworked guild window**: dark steel and gold, larger, with collapsible groups on the left. Right-click a menu entry to make it a favorite
- New: **overview with cards**: today, next events, notices, group search and milestones at a glance, plus pages that bring together announcements, raids and statistics
- New: open **guild orders without the auction house**, using the "Orders" menu entry
- New: **compact view** (Settings › Appearance); windows remember their position and can be reset
- Changed: there is only **one look** now; Classic, icon bar and guild book are gone. Everything that shares data is now under Settings › Privacy
- New: **guild alliance** (`/gp alliance`, menu entry "Guild alliance"): guilds connect through their officers and can share events, sign-ups and chat. Only what officers switch on is shared; guild-internal data such as DKP and ranks stays in the guild. Both guilds need this version

## 2.61.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Questbelohnungen für alle**: Belohnungen, die im Questbuch fehlen, lernt GuildPride beim Spielen und teilt sie auf Wunsch mit allen GuildPride-Spielern. Gesendet werden nur Questnummer, Erfahrung, Gold und Gegenstände, und erst nach deinem Ja (Einstellungen › Gilde)
- Neu: **Questlog aufräumen** (`/gp questlog`): zeigt graue und zu schwere Quests; abgebrochen wird nur per Klick und mit Rückfrage
- Neu: **Abgabe-Runde** (`/gp abgabe`): kurze Runde mit Wegpunkten, um fertige Quests abzugeben
- Neu: **Beste Belohnung** im Questfenster markiert: Pfeil für eine Verbesserung, Münze für den höchsten Verkaufswert
- Neu: **Hinweis beim Vorbeilaufen**, wenn ein Questgeber von deiner To-Do-Liste in der Nähe steht
- Neu: **Was bringt die nächste Stufe?** (`/gp aufstieg`): Zauber, Dungeons und Quests
- Neu: **Meine Charaktere** (`/gp twinks`): Stufe, Gold, Ruhebonus, Berufe und ablaufende Post
- Neu: **Filter und Sortierung im Questbuch**; Kacheln zeigen Gildenmitglieder, die gerade an derselben Quest sind
- Verbessert: Quests mit gleichem Namen sind im Questbuch unterscheidbar, die Suche ist schneller

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **quest rewards for everyone**: GuildPride learns rewards missing from the quest book while you play and, if you like, shares them with all GuildPride players. Only quest number, experience, gold and items are sent, and only after you agree (Settings › Guild)
- New: **clean up your quest log** (`/gp questlog`): lists grey and too hard quests; abandoning always needs a click and a confirmation
- New: **turn-in round** (`/gp turnin`): a short route with waypoints to hand in finished quests
- New: **best reward** marked in the quest window: an arrow for an upgrade, a coin for the highest vendor price
- New: **hint when passing by** a quest giver from your to-do list
- New: **what does the next level bring?** (`/gp nextlevel`): spells, dungeons and quests
- New: **my characters** (`/gp twinks`): level, gold, rested XP, professions and expiring mail
- New: **filter and sorting in the quest book**; tiles show guild members on the same quest
- Improved: quests with the same name can be told apart in the quest book, and the search is faster

## 2.60.2

**Deutsch**
- Verbessert: **Quests stehen im passenden Gebiet**: Knapp 4.000 Quests mit Questgeber und Gebiet abgeglichen, 14 Ketten berichtigt (zum Beispiel Stadtquests aus Sturmwind und Unterstadt). Vergibt ein Questgeber in einem anderen Gebiet die Quest, steht es auf der Kachel
- Neu: **Suche im Questbuch** nach Questname, Questgeber oder Dungeon, über alle Gebiete
- Neu: **Belohnungen auf der Kachel**: Symbole der Gegenstände, ein Pfeil zeigt Verbesserungen für dich
- Neu: Das Questbuch öffnet sich im **Gebiet, in dem du stehst** (`/gp todo` zeigt weiter deine Liste)
- Verbessert: Über 100 fehlende **Questgeber** ergänzt; Quests, die mit einem Gegenstand beginnen, nennen ihn. Unbekannte Questgeber merkt sich das Addon auf deinem PC, sobald du ihre Quest ansiehst
- Behoben: Doppelte Quests in einem Gebiet, Texte auf den Kacheln, Startquest der Zwergen- und Menschen-Krieger

**English**
- Improved: **quests are in the right zone**: almost 4,000 quests checked against quest giver and zone, 14 chains corrected (for example city quests from Stormwind and Undercity). If the quest giver stands in another zone, the tile says so
- New: **quest book search** by quest name, quest giver or dungeon, across all zones
- New: **rewards on the tile**: item icons, an arrow marks upgrades for you
- New: the quest book opens in the **zone you are in** (`/gp todo` still shows your list)
- Improved: over 100 missing **quest givers** added; quests that start from an item name it. Unknown quest givers are remembered on your PC once you look at their quest
- Fixed: duplicate quests within a zone, texts on the tiles, starting quest of dwarf and human warriors

## 2.60.1

**Deutsch**
- Verbessert: Das **Questbuch** (`/gp questbuch`) zeigt Quests jetzt als **Kacheln** statt als Liste. Jede Questkette hat eine Kachel mit Stufe, Fortschritt und nächster Quest; ein Klick öffnet ihre Quests, „‹ Zurück“ führt zum Gebiet
- Neu: Die Farbe am linken Rand einer Kachel zeigt den Stand: Grün erledigt, Blau im Questlog, Gold jetzt annehmbar, Grau gerade nicht annehmbar

**English**
- Improved: the **quest book** (`/gp questbuch`) now shows quests as **tiles** instead of a list. Each quest chain has a tile with level, progress and next quest; a click opens its quests, “‹ Back” returns to the zone
- New: the color on the left edge of a tile shows its state: green done, blue in your quest log, gold available now, grey not available right now

## 2.60.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **1.709 klassische Quests im Questbuch**: 35 Gebiete, die bisher nur die neuen Forever-Quests hatten, zeigen jetzt auch die alten (fast 4.000 Quests in 50 Gebieten). Vorquests zählen mit: Eine Quest erscheint auf der Karte erst, wenn du sie annehmen kannst
- Neu: **Dungeonquests** sind im Questbuch mit **[D]** und dem Namen des Dungeons markiert
- Neu: **Günstigste Berufe-Route** (`/gp handwerk`, Knopf „Route: Standard“): wählt mit den bekannten Auktionspreisen für jede Stufe das billigste Rezept, das noch Punkte bringt. Vorgabe bleibt die Standardroute
- Behoben: Das Questbuch zeigte Quests, die es in WoW Forever nicht gibt, und ordnete manche Quests der falschen Klasse zu
- Neu: **Was mache ich heute?** (`/gp heute`, Knopf auf der Übersicht): eine Liste für deinen Charakter, das Dringendste zuerst: Events, Post und Auktionen, nächster Questbuch-Schritt, passende Dungeons, Berufs-Guide, Gildenziele und Rares im Gebiet. Ein Klick setzt einen Wegpunkt oder öffnet die passende Seite
- Neu: **Dungeon-Check**: Beim Betreten eines Dungeons oder Raids kommt einmal eine kurze Warnung bei kaputter Ausrüstung, fast vollen Taschen, fehlenden Tränken, Essen und Trinken, Reagenzien oder Munition (`/gp vorrat` prüft von Hand)
- Neu: **Taschen-Aufräumer** (`/gp aufraeumen`, Knopf am Händler): zeigt, was du verkaufen, entzaubern oder in die Gilden- bzw. eigene Bank legen kannst. Verkauft wird nur per Klick, nie automatisch. Grünes und Besseres, Gebundenes, Quest-Gegenstände und Ausrüstungssets werden nie zum Verkauf vorgeschlagen; eigene Schutzliste
- Neu: **Levelroute** im Questbuch (`/gp route`): schlägt zur Stufe die passendsten Gebiete vor und führt von Questgeber zu Questgeber; „Nächster Questgeber“ setzt den Wegpunkt. Der Tagesplaner zeigt die nächsten Schritte
- Neu: **Reisezeit-Rechner** (`/gp reise`): vergleicht Flug, Schiff, Zeppelin und Tiefenbahn mit Wartezeit aus dem Fahrplan, Ruhestein mit Abklingzeit und zu Fuß. Der schnellste Weg steht oben, alle Zeiten sind Schätzungen. GuildPride lernt dafür deine bekannten Flugpunkte und den Ort deines Ruhesteins
- Neu: **Upgrade-Finder** (`/gp upgrades`): zeigt, welcher Dungeon-Boss echte Verbesserungen für deine Ausrüstung droppt (Bewertung mit Scales, passend zu Stufe, Klasse, Rüstung und Waffe). Im Dungeon-Fenster als Liste „Upgrades für dich“ mit Pfeilen an Bossen und Beute. Höchstens drei Vorschläge je Platz, keine Schmuckstücke
- Neu: **Preisverlauf im Auktionshaus**: 14 Tage Tiefstpreis mit Median-Strich und dem üblichen Preis, im Tooltip als kleines Farbband. Hinweise bei ungewöhnlich billigen Angeboten und bei ungewöhnlich hohem oder niedrigem eigenem Verkaufspreis (abschaltbar). Die gespeicherten Daten bleiben begrenzt
- Neu: **Gilden-Wochenziele** im Reiter Ziele: Dungeonläufe, besiegte Bosse oder Gold in die Gildenbank mit Fortschrittsbalken und Neustart nach dem Wochenreset. Belohnung: Ehrentitel, Verlaufseintrag und Meilenstein-Meldung. Ohne Ziel der Gildenleitung gilt eine Vorgabe (10 Dungeonläufe). Gezählt werden nur Mitglieder mit GuildPride
- Neu: **Rollenabgleich** (`/gp rollen`, Knopf „Rollen prüfen“ in der Gruppensuche): zeigt, welche Rollen der Gruppe fehlen und welche Gildenmitglieder online dazu passen. Die Rolle kommt aus eigener Angabe, Talenten, Event-Anmeldung oder Klasse; Unsicheres ist mit „?“ markiert. Flüstern und Einladen nur per Klick
- Neu: **Jahresrückblick** (`/gp rueckblick`, auch `jahr` oder `gesamt`): Statistik der Gilde für ein Jahr oder die ganze Zeit mit neuen und gegangenen Mitgliedern, Events, Meilensteinen, Bossen, Wochenzielen, aktivsten Mitgliedern und meistgenutzten Instanzen. Fehlende Daten werden angezeigt
- Neu: **Selbsttest** (`/gp selbsttest`): prüft im Spiel, ob der Client liefert, was GuildPride braucht (Gegenstandsklassen, Taschen und Bank, Wochenreset, Ruhestein, Karte, Flugkarte, Gruppe und Talente, Addon-Kanäle, Dungeon-Eingänge, Datengröße). Ergebnis zum Kopieren mit OK, FEHLT oder UNSICHER je Punkt. Es wird nichts gesendet und nichts verändert
- Neu: **Leistungs-Monitor** (`/gp leistung`): zeigt die teuersten Rechnungen (zuletzt, am längsten, Anzahl) und die geschätzte Größe der gespeicherten Daten. Einmaliger Hinweis im Chat, wenn eine Rechnung über 50 ms braucht (abschaltbar unter Einstellungen › Allgemein)
- Neu: **Handwerksanfrage an den ganzen Server** (ab Werk **aus**, unter Handwerk einschaltbar): „Wer kann das?“ fragt zuerst die Gilde und nach 20 Sekunden ohne Antwort alle GuildPride-Spieler des Servers. Antworten stehen als „vom Server“ im Handwerk-Fenster, ein Klick flüstert an. Fremde sehen nur Charaktername, Rezept und einen kurzen Wunsch (`/gp wunschtext`), nie Gilde oder Twinks. Gold und Material bewegt GuildPride nie
- Neu: **Einrichtung nach Spielstil** (`/gp profil`, Einstellungen „Spielstil …“, Tour): Leveler, Handwerker, Raider, Gildenleitung. Eine Vorschau zeigt genau, was ein- und ausgeschaltet wird; alles lässt sich rückgängig machen
- Neu: **Gilden-Dashboard** auf der Übersicht: Mitglieder online, nächstes Event mit offenen Antworten und Wochenziel-Fortschritt; jede Kachel öffnet per Klick die passende Seite
- Neu: **Dungeon-Eingänge** im Reisezeit-Rechner (`/gp reise onyxia`) und Knopf „Reisezeit dorthin“ im Dungeon-Reiter. Koordinaten aus belegten Quellen; bei der Schwarzfelsspitze wird der schnellere Eingang gewählt
- Neu: **Ruf-Planer** (`/gp ruf`): jede Fraktion mit Stufe, Fortschritt und Rest bis zur nächsten Stufe, dazu offene Quests mit Ruf für die Fraktion. Bis zu 8 Fraktionen lassen sich verfolgen und erscheinen im Tagesplaner
- Neu: **Raid-Anwesenheit** (`/gp anwesenheit`, nur Offiziere): Rangliste je Mitglied mit Quote, Pünktlichkeit, Absagen und Abmeldungen, Filter „Nur Raids“ und Monat, Export als Text. Bleibt auf deinem PC, abschaltbar unter Einstellungen › Gilde
- Verbessert: Der Dungeon-Check erkennt **Essen und Trinken** jetzt auch ohne passende Gegenstands-Unterklasse, über den Nutzungstext im Tooltip oder den Namen
- Die neuen Texte der Versionen 2.60 sind auch auf **Französisch, Spanisch und Russisch** übersetzt; bitte von Muttersprachlern gegenlesen lassen
- Verbessert: **Talente** werden in WoW Forever erkannt; Scales, Upgrade-Finder und Rollenabgleich richten sich nach deinem Talentbaum mit den meisten Punkten
- Alle neuen Funktionen lassen sich unter Einstellungen einzeln abschalten. Reisezeiten, Preis-Hinweise und die Kosten der Berufe-Route sind Schätzwerte. Fehler bitte mit `/gp diag` und `/gp fehler` melden

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **1,709 classic quests in the quest book**: 35 zones that only had the new Forever quests now show the old ones too (almost 4,000 quests in 50 zones). Prior quests count: a quest only appears on the map once you can accept it
- New: **dungeon quests** are marked with **[D]** and the dungeon name in the quest book
- New: **cheapest profession route** (`/gp handwerk`, button "Route: standard"): uses the known auction prices to pick the cheapest recipe that still gives points at every skill level. The standard route stays the default
- Fixed: the quest book showed quests that do not exist in WoW Forever and assigned some quests to the wrong class
- New: **What should I do today?** (`/gp heute`, button on the overview): a list for your character, most urgent first: events, mail and auctions, next quest book step, fitting dungeons, profession guide, guild goals and rares in your zone. A click sets a waypoint or opens the right page
- New: **dungeon check**: on entering a dungeon or raid you get one short warning about broken gear, almost full bags, missing potions, food and drink, reagents or ammo (`/gp vorrat` checks by hand)
- New: **bag tidy-up** (`/gp aufraeumen`, button at vendors): shows what you can sell, disenchant or put into the guild bank or your own bank. Selling only happens on click, never automatically. Green and better, bound items, quest items and equipment sets are never suggested for sale; your own protection list
- New: **level route** in the quest book (`/gp route`): suggests the best zones for your level and goes from quest giver to quest giver; "Next quest giver" sets the waypoint. The day planner shows the next steps
- New: **travel time calculator** (`/gp reise`): compares flights, ships, zeppelins and the tram with the wait from the timetable, hearthstone with its cooldown, and walking. The fastest route comes first, all times are estimates. For this GuildPride learns your known flight points and where your hearthstone takes you
- New: **upgrade finder** (`/gp upgrades`): shows which dungeon boss drops real upgrades for your gear (rated with Scales, matched to level, class, armor and weapon). In the dungeon window as a list "Upgrades for you" with arrows on bosses and loot. At most three picks per slot, no trinkets
- New: **price history in the auction house**: 14 days of lowest price with a median mark and the usual price, shown in the tooltip as a small colour strip. Hints for unusually cheap offers and for an unusually high or low price of your own (can be turned off). The saved data stays limited
- New: **guild weekly goals** on the Goals tab: dungeon runs, defeated bosses or gold into the guild bank with progress bars and a fresh start after the weekly reset. Reward: honorary title, history entry and milestone message. Without a goal from the guild leadership a default applies (10 dungeon runs). Only members with GuildPride are counted
- New: **role check** (`/gp rollen`, "Check roles" button in the group finder): shows which roles your group is missing and which online guild members fit. The role comes from your own choice, talents, event sign-up or class; uncertain ones are marked with "?". Whisper and invite only on click
- New: **year review** (`/gp rueckblick`, also `jahr` or `gesamt`): guild statistics for a year or all time with new and departed members, events, milestones, bosses, weekly goals, most active members and most used instances. Missing data is shown
- New: **self test** (`/gp selbsttest`): checks in the game whether the client provides what GuildPride needs (item classes, bags and bank, weekly reset, hearthstone, map, flight map, group and talents, addon channels, dungeon entrances, data size). Copyable result with OK, MISSING or UNSURE per check. Nothing is sent or changed
- New: **performance monitor** (`/gp leistung`): shows the most expensive calculations (last, longest, count) and the estimated size of the saved data. One-time chat notice when a calculation takes over 50 ms (can be turned off under Settings › General)
- New: **crafting request to the whole server** (**off** by default, can be turned on under Crafting): "Who can make this?" asks the guild first and, after 20 seconds without an answer, all GuildPride players on the server. Answers show up as "from the server" in the crafting window, a click whispers. Strangers only see character name, recipe and a short wish (`/gp wunschtext`), never guild or alts. GuildPride never moves gold or materials
- New: **setup by play style** (`/gp profil`, settings "Play style …", tour): leveler, crafter, raider, guild leadership. A preview shows exactly what gets turned on and off; everything can be undone
- New: **guild dashboard** on the overview: members online, next event with open replies and weekly goal progress; each tile opens the matching page on click
- New: **dungeon entrances** in the travel time calculator (`/gp reise onyxia`) and a "Travel time there" button on the Dungeons tab. Coordinates from verified sources; for Blackrock Mountain the faster entrance is picked
- New: **reputation planner** (`/gp ruf`): every faction with standing, progress and amount left to the next level, plus open quests that give reputation with the faction. Up to 8 factions can be tracked and appear in the day planner
- New: **raid attendance** (`/gp anwesenheit`, officers only): ranking per member with attendance rate, punctuality, declines and absences, filters "Raids only" and month, export as text. Stays on your PC, can be turned off under Settings › Guild
- Improved: the dungeon check now recognises **food and drink** even without the matching item subclass, via the tooltip use text or the name
- The new texts of version 2.60 are also translated into **French, Spanish and Russian**; please have native speakers proofread them
- Improved: **talents** are recognised in WoW Forever; Scales, the upgrade finder and the role check follow the talent tree you put most points in
- All new features can be turned off one by one under Settings. Travel times, price hints and the cost of the profession route are estimates. Please report bugs with `/gp diag` and `/gp fehler`

## 2.59.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: Reiter **Questbuch** (`/gp questbuch`): Questketten je Gebiet zum Abhaken, eigene To-Do-Liste, Übersicht aller Gebiete und Charaktere. Ein Gebiet bekommt einen Haken, wenn alle Quests erledigt sind
- Neu: **Questgeber auf der Karte** (`/gp questkarte`, auch im Kartenfilter): gelbes Ausrufezeichen an jedem Geber, der Quests für dich hat; der Tooltip listet sie
- Neu: Klick auf eine Quest setzt einen **Wegpunkt** zum Start-NPC; der Tooltip zeigt Stufe, Kette, Belohnung (Erfahrung, Gold, Ruf) und Gegenstände
- Neu: **Neue Quests von WoW Forever** sind mit einem blauen **[F]** markiert, dazu 36 weitere Gebiete
- Namen der Quests und NPCs auf Deutsch, Französisch, Spanisch und Russisch, soweit bekannt; sonst bleibt es Englisch
- Daten: BtWQuestsClassic (Breen), Wowhead, pfQuest und Polestar. Stufen und Gegenstände sind nur für 13 der 15 klassischen Gebiete mit Wowhead abgeglichen

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **Quest book** tab (`/gp questbuch`): quest chains per zone to tick off, your own to-do list, overview of all zones and characters. A zone gets a tick once all its quests are done
- New: **quest givers on the map** (`/gp questkarte`, also in the map filter): a yellow exclamation mark on every giver that has quests for you; the tooltip lists them
- New: clicking a quest sets a **waypoint** to its start NPC; the tooltip shows level, chain, reward (experience, gold, reputation) and items
- New: **new WoW Forever quests** are marked with a blue **[F]**, plus 36 more zones
- Quest and NPC names in German, French, Spanish and Russian where known; otherwise they stay English
- Data: BtWQuestsClassic (Breen), Wowhead, pfQuest and Polestar. Levels and items are only checked against Wowhead for 13 of the 15 classic zones

## 2.58.1

**Deutsch**
- Neu: Der Tooltip am **Minimap-Knopf** und in **Titan Panel** (und anderen Infoleisten) zeigt, **wer online ist**: Name in Klassenfarbe, Stufe, Notiz und Ort, höchste Stufe zuerst
- Auktionshaus: Bei Rezepten steht jetzt auch, **ab welcher Charakterstufe** man sie lernen kann. Rezepte verlangen selbst keine Stufe, wohl aber der Berufsrang für die Fertigkeit (Geselle 10, Experte 20, Fachmann 35). Dazu eine **Ruf-Bedingung**, wenn das Rezept eine hat. Rot, solange dir etwas fehlt

**English**
- New: the tooltip of the **minimap button** and in **Titan Panel** (and other info bars) shows **who is online**: name in class colour, level, note and zone, highest level first
- Auction house: recipes now also show **from which character level** you can learn them. Recipes need no level themselves, but the profession rank for the skill does (Journeyman 10, Expert 20, Artisan 35). Plus a **reputation requirement** if the recipe has one. Red while you are missing something

## 2.58.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Rezepte für Händlergunst**. Im Reiter **Handwerk** öffnet der Knopf **Händlergunst** (oder `/gp gunst`) alle Rezepte, die die Berufs-Händler gegen Händlergunst verkaufen, nach Beruf aufgeteilt: Preis, nötige Fertigkeit (grün = kannst du schon lernen) und der Händler deiner Fraktion mit Koordinaten (Strg-Klick: Wegpunkt). Mit Suche
- Neu: Im **GuildPride-Auktionshaus** stehen bei Rezepten die **nötige Fertigkeit** und die **Charakterstufe**, ab der man sie lernt (rot, solange du sie noch nicht hast)
- Behoben: Eine **Stufenwahl** (Light, Medium, Max), auch in der Tour nach einem Update, schaltete selbst Abgeschaltetes wieder ein, etwa den **Messenger** und das Flüster-Fenster. Jetzt schaltet sie nur ab, was nicht zur Stufe gehört, und bringt nur zurück, was sie selbst abgeschaltet hatte. Was dabei schon wieder angegangen ist, bitte einmal ausschalten
- Behoben: **Angel-Leiste** und **eigene Sammelpunkte** ließen sich nicht dauerhaft abschalten, der nächste Fang oder das nächste Vorkommen schaltete sie wieder ein. Deine Fänge und Punkte bleiben erhalten
- Behoben: Nach der **Suche in den Einstellungen** blieben zugeklappte Schalter ausgegraut
- Im Reiter Handwerk steht der Hinweis jetzt im Tooltip des Suchfelds

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **recipes for Merchant's Favor**. On the **Crafting** page the **Merchant's Favor** button (or `/gp favor`) lists every recipe the profession vendors sell for Merchant's Favor, per profession: price, required skill (green = you can learn it already) and your faction's vendor with coordinates (Ctrl-click: waypoint). With search
- New: in the **GuildPride auction house**, recipes show the **required skill** and the **character level** needed to learn them (red while you are not there yet)
- Fixed: choosing a **tier** (Light, Medium, Max), also in the tour after an update, turned settings back on that you had turned off, such as the **messenger** and the whisper window. Now it only turns off what is not part of the tier and only brings back what it turned off itself. Please turn off once what came back on already
- Fixed: the **fishing bar** and **your own gathering spots** could not be turned off for good; the next catch or node turned them back on. Your catches and spots are kept
- Fixed: after a **search in the settings**, collapsed switches stayed greyed out
- On the Crafting page the hint now sits in the tooltip of the search box

## 2.57.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **deine Live-Position auf der Dungeonkarte**. Forever verrät in Dungeons keine Koordinaten; GuildPride verfolgt darum kurz nacheinander Flugmeister, liest, wo ihr Zielpfeil auf dem Bildschirm steht, und rechnet daraus aus, wo du bist. Ein Punkt in deiner Klassenfarbe zeigt es, die Karte wechselt von selbst auf deine Ebene. Im Stand liegt er ruhig, beim Laufen läuft er mit
- Das läuft nur, solange die Dungeonkarte des Dungeons offen ist, in dem du stehst; danach bekommst du dein vorher verfolgtes Ziel zurück. Abschaltbar unter Einstellungen → Komfort. Ohne Punkt: Zul'Farrak und Obere Schwarzfelsspitze
- Drückt eine Wand die Kamera nah an die Figur, liegt der Punkt etwas daneben; weniger Zoom macht ihn genauer. `/gp dpos` zeigt, wie gut die Messung gerade ist

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **your live position on the dungeon map**. Forever hides coordinates inside dungeons, so GuildPride briefly tracks flight masters one after another, reads where their target arrow sits on screen and works out where you are. A dot in your class colour shows it, and the map switches to your level by itself. It stays still while you stand and follows you while you walk
- This only runs while the map of the dungeon you are in is open; afterwards you get your previously tracked target back. Can be turned off under Settings → Comfort. No dot in Zul'Farrak and Upper Blackrock Spire
- If a wall pushes the camera close to your character, the dot is a little off; less zoom makes it more accurate. `/gp dpos` shows how good the measurement is right now

## 2.56.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Quests für jeden Dungeon**. Im Reiter **Dungeons** zeigt der Knopf **Quests** alle Quests des Dungeons für deine Fraktion und Klasse, nach Stufe sortiert, mit „erledigt“ oder „im Questlog“. Darunter steht, wo die Quest beginnt (NPC, Gebiet, Koordinaten). Hat sie Vorquests, klappt ein Klick die ganze Reihe auf, und es steht da, wo die Reihe beginnt. Ein Klick auf einen Schritt setzt einen Wegpunkt zu seinem Start und öffnet die Karte dort
- NPC-Namen stehen vorerst englisch; die Questnamen kommen in deiner Sprache vom Spiel

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **quests for every dungeon**. On the **Dungeons** page the **Quests** button lists all quests of the dungeon for your faction and class, sorted by level, marked "done" or "in quest log". Below each one you see where it starts (NPC, zone, coordinates). If it has prior quests, a click shows the whole chain and where it begins. Clicking a step sets a waypoint to its start and opens the map there
- NPC names are in English for now; quest names come from the game in your language

## 2.55.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: **Skill-Stufen bei allen Rezepten**. Der Tooltip eines Rezepts zeigt, ab welcher Fertigkeit du es lernst und ab wann es orange, gelb, grün und grau ist, auch bei Bauplänen in der Tasche und bei Rezept-Links im Chat. In den Listen steht die Stufe in Klammern hinter dem Namen: Rezepte eines Mitglieds (jetzt nach Stufe sortiert), Rezept-Lücken, Tracker und Beute im Reiter Dungeons; dazu im Handwerk-Guide und auf der Rezeptkarte. Werte von Wowhead für WoW Forever
- Mitgliederliste: Vor den Twinks stand ein Kästchen, jetzt ein Strich
- Der Tannenbaum im Hauptfenster sitzt ein Stück tiefer

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **skill levels for every recipe**. A recipe's tooltip shows the skill you need to learn it and when it turns orange, yellow, green and grey, also for patterns in your bags and recipe links in chat. Lists show the level in brackets after the name: a member's recipes (now sorted by level), recipe gaps, tracker and loot on the Dungeons page; plus the crafting guide and the recipe card. Values from Wowhead for WoW Forever
- Member list: twinks had a box in front of their name, now a dash
- The fir tree in the main window sits a little lower

## 2.54.0

**Deutsch**
- Kleine Verschönerungen. Nach dem Update das Spiel einmal neu starten, `/reload` reicht nicht

**English**
- A few small touches. Restart the game once after updating, `/reload` is not enough

## 2.53.0

**Deutsch**
- **Nach dem Update das Spiel einmal neu starten**, `/reload` reicht nicht
- Neu: Reiter **Dungeons** (`/gp dungeons`) mit 30 Dungeons, ihren Bossen, seltenen Gegnern und der Beute; Item-Tooltip beim Drüberfahren, Umschalt+Klick verlinkt das Item
- Neu: **Filter nach Klasse und Slot**: zeigt jedes passende Item mit Dungeon und Boss, ein Klick führt dorthin
- Neu: **Dungeonkarten** für alle 30 Dungeons. Die Karte geht beim Betreten auf und schließt draußen (`/gp dkarte`, unter „Komfort“ abschaltbar); Ebene und Flügel wählst du per Knopf
- Weihnachtsschmuck: Tannenbaum oben links mit einer Kerze je Adventssonntag und eine Girlande mit Lichtern am oberen Rand, bis zum 26. Dezember
- Aufgeräumt: Die Dateien liegen in neuen Ordnern, für dich ändert sich nichts

**English**
- **Restart the game once after updating**, `/reload` is not enough
- New: **Dungeons** page (`/gp dungeons`) with 30 dungeons, their bosses, rare enemies and loot; item tooltip on hover, shift-click links the item
- New: **class and slot filter**: shows every matching item with dungeon and boss, a click takes you there
- New: **dungeon maps** for all 30 dungeons. The map opens when you enter and closes outside (`/gp dkarte`, can be turned off under "Comfort"); pick floor and wing with a button
- Christmas decoration: a fir tree at the top left with one candle per Advent Sunday and a garland with lights along the top, until 26 December
- Tidied up: files moved into new folders, nothing changes for you

## 2.52.1

**Deutsch**
- Versorgungskisten: Der Tooltip einer Kiste („Waylaid Crate“, leer oder versiegelt) zeigt jetzt, wie viel **Händlergunst** sie bei der Abgabe bringt (weiß 5/10/15/20, grün 10/20/30/40 von Lehrling bis Fachmann), bei einem Stapel auch die Summe, und wo du sie abgibst (Allianz: Rotkammgebirge, Horde: Brachland). Für Elite- und blaue Kisten ist der Wert noch unbekannt

**English**
- Supply crates: the tooltip of a crate ("Waylaid Crate", empty or sealed) now shows how much **Merchant's Favor** it gives when handed in (white 5/10/15/20, green 10/20/30/40 from Apprentice to Artisan), the total for a stack, and where to hand it in (Alliance: Redridge Mountains, Horde: The Barrens). The value for elite and blue crates is not known yet

## 2.52.0

**Deutsch**
- Handwerk: Zu jedem vorgeschlagenen Rezept steht, wo es es gibt: beim Lehrer oder beim Händler mit Gebiet (z. B. „Bauplan – Händler: Darnall (Mondlichtung)“), nur Händler deiner Fraktion. **Strg+Klick** auf einen Schritt (oder ein Klick, wenn das Berufsfenster zu ist) öffnet die Weltkarte dort, markiert die Stelle und setzt einen Wegpunkt; dazu gibt es den Knopf **Auf der Karte** im Kasten „Als Nächstes“. Alle Baupläne der Routen haben feste Händler-Standorte, auch Pexmit und Mishta
- Handwerk: Die Tooltips von Rezepten im Handwerk-Fenster und von Bauplänen nennen jetzt, wer in der Gilde das Rezept schon kann (aus dem Handwerker-Verzeichnis und den Antworten auf „Gilde fragen“)
- Angeln: Die Angel-Leiste zeigt „Hier beißen: …“ für dein Gebiet. Neu ist **Wo beißt was?** (Knopf an der Leiste oder `/gp fische`): alle Fische mit ihren Gebieten, ein Klick zeigt die Gebiete auf der Karte. Der Tooltip eines Fischs nennt die Gebiete, Fische nur bei Nacht, Tag, im Winter, im Sommer oder aus Schwärmen sind markiert. Jeder Fang merkt sich sein Gebiet
- Nach dem Update das Spiel einmal neu starten (neue Datei), `/reload` reicht nicht

**English**
- Crafting: every suggested recipe shows where to get it: the trainer, or the vendor with zone (e.g. "Pattern – Vendor: Darnall (Moonglade)"), only vendors of your faction. **Ctrl-click** a step (or click it while the profession window is closed) to open the world map there, mark the spot and set a waypoint; the **On the map** button in the "Up next" box does the same. All patterns of the routes have fixed vendor locations, including Pexmit and Mishta
- Crafting: tooltips of recipes in the crafting window and of patterns now name guild members who already know the recipe (from the crafter directory and answers to "Ask the guild")
- Fishing: the fishing bar shows "Biting here: …" for your zone. New **Where do they bite?** (button on the bar or `/gp fische`): all fish with their zones, a click shows the zones on the map. A fish's tooltip names its zones; night, day, winter, summer and school-only fish are marked. Every catch remembers its zone
- Restart the game once after the update (new file), `/reload` is not enough

## 2.51.2

**Deutsch**
- Eigene Gildennotiz: Jedes Gildenmitglied kann seine eigene öffentliche Notiz ändern, auch ohne Rangrecht für fremde Notizen (wie in Blizzards Gildenfenster). Im eigenen Mitglieder-Detail öffnet **Eigene Notiz bearbeiten …** Blizzards Mitglieds-Fenster daneben, dort auf die Notiz klicken; der Eintrag steht auch im Rechtsklick-Menü der eigenen Zeile
- Der Discord-Knopf für den GuildPride-Discord oben rechts im Gildenfenster ist entfallen. Den Discord-Link der eigenen Gilde tragen Offiziere weiter unter Verwaltung › Links der Gilde ein
- Fix: Blizzards Mitglieds-Fenster neben GuildPride (Notiz und Rang) reichte bis zum unteren Bildschirmrand; es hat wieder seine normale Höhe
- Neu unter Komfort: **Berufsleiste** und **Sammelleiste**. Sie zeigen den Fortschritt deiner Berufe wie die EP-Leiste (z. B. „Schneiderei 187/225“): die Berufsleiste die Herstellungsberufe mit Kochkunst und Erster Hilfe, die Sammelleiste Kräuterkunde, Bergbau, Kürschnerei und Angeln. Jede hat einen eigenen Schalter und einen eigenen Platz, springt zu ihrem Beruf, der gerade steigt, und ein Klick wechselt zum nächsten. Im Rechtsklick-Menü einen Beruf fest wählen, zurück auf „Automatisch“ stellen oder die Leiste ausblenden. Verschiebbar, alle Berufe im Tooltip. Anfangs aus; an in den Einstellungen (Komfort), mit `/gp qol`, `/gp berufsleiste` oder `/gp sammelleiste`; bei der Wahl von Medium oder Max sind sie an

**English**
- Own guild note: every guild member can change their own public note, even without the rank right for other notes (as in Blizzard's guild window). In your own member details, **Edit my note …** opens Blizzard's member window next to it; click the note there. The entry is also in the right-click menu of your own row
- The Discord button for the GuildPride Discord at the top right of the guild window is gone. Officers still enter their own guild's Discord link under Management › Guild links
- Fix: Blizzard's member window next to GuildPride (note and rank) reached down to the bottom of the screen; it has its normal height again
- New under Comfort: **profession bar** and **gathering bar**. They show the progress of your professions like the XP bar (e.g. "Tailoring 187/225"): the profession bar your crafting professions plus Cooking and First Aid, the gathering bar Herbalism, Mining, Skinning and Fishing. Each has its own switch and its own position, jumps to its profession that is going up, and a click switches to the next one. In the right-click menu, pin a profession, switch back to "Automatic" or hide the bar. Movable, all professions in the tooltip. Off by default; turn them on in the settings (Comfort), with `/gp qol`, `/gp berufsleiste` or `/gp sammelleiste`; choosing Medium or Max turns them on

## 2.51.0

**Deutsch**
- Rang und Gildennotizen ändert jetzt Blizzard selbst: Im Mitglieder-Detail öffnet **Notiz und Rang …** nur Blizzards Mitglieds-Fenster rechts neben GuildPride, im GuildPride-Look. Beim ersten Mal kann ein zweiter Klick nötig sein; steht das Mitglied nicht im sichtbaren Teil von Blizzards Liste, erscheint die Liste dazu (hinscrollen und anklicken)
- Die eigenen Wege dafür sind entfallen: „Rang wählen / Rang setzen“, das direkte Setzen des Rangs und die Notiz-Vorlagen für Gildennotizen (für Communities bleiben sie)
- Blizzards Einladedialog erscheint rechts neben GuildPride im GuildPride-Look
- Blizzards Gildenfenster und das X daran tragen den GuildPride-Look
- Mitgliederliste: Ist der Main offline und ein Twink online, steht der Twink in der Zeile; wer der Main ist, zeigt der Tooltip

**English**
- Ranks and guild notes are now changed by Blizzard itself: **Note and rank …** in the member details opens only Blizzard's member window to the right of GuildPride, in the GuildPride look. The first time a second click may be needed; if the member is not in the visible part of Blizzard's list, the list appears too (scroll there and click)
- The addon's own ways for this are gone: "Choose rank / Set rank", setting a rank directly and note templates for guild notes (they remain for communities)
- Blizzard's invite dialog appears to the right of GuildPride in the GuildPride look
- Blizzard's guild window and its close button use the GuildPride look
- Member list: if the main is offline and an alt is online, the row shows the alt; the tooltip shows who the main is

---

Ältere Versionen / older versions: [docs/CHANGELOG-ALT.md](https://github.com/Rottgar85/GuildPride-Forever/blob/main/docs/CHANGELOG-ALT.md)
