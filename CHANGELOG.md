# GuildPride Changelog

## 2.79.0

**Deutsch**
- Geändert: **Persönliche Handwerksanfragen sind nicht mehr als Gildenauftrag für alle sichtbar.** Der Auftrag erscheint nur noch bei dir (mit Status) und wird nicht mehr an die Gilde gesendet; die Handwerker bekommen die persönliche Nachricht wie bisher. Niemand erreichbar: Dann wird der Auftrag öffentlich. Alte Aufträge aus 2.72 bis 2.76 werden beim Start ebenfalls privat.

**English**
- Changed: **Personal crafting requests no longer show up as a guild order for everyone.** The order is visible only to you (with its status) and is no longer sent to the guild; crafters still get the personal message. If nobody can be reached the order becomes public. Older orders from 2.72 to 2.76 turn private at startup too.

## 2.78.0

**Deutsch**
- Neu: **Rufanforderung bei Rezepten**. Braucht ein Rezept aus der Handwerks-Route Ruf (z. B. „Weisheit der Holzschlundfeste“ – Holzschlundfeste, Wohlgesinnt), steht jetzt „Ruf nötig: Fraktion – Stufe“ hinter der Bauplan-Quelle im Guide und im Chat, wenn du die Quelle auf der Karte zeigst. Die Daten (204 Rezepte, 9 Fraktionen, auch die neuen Forever-Rezepte der Nachtkralle-Druiden und des Zirkels des Cenarius) stammen aus Polestar Codex, Fraktionsnamen kommen in deiner Spielsprache aus dem Spiel.
- Aktualisiert: **Questbuch-Daten**. Neu erzeugt aus BtWQuests Classic v20.0 und der aktuellen Polestar-Questdatenbank. Neu: **Ashenvale (Eschental)** mit den Forever-Questketten (34 Ketten, vorher nur als einfache Liste); korrigierte Ketten in Darkshore, Redridge, Durotar, Mulgore, Teldrassil und Brachland; Namen in allen sechs Sprachen nachgezogen.

**English**
- New: **Reputation requirement for recipes**. If a recipe in the crafting route needs reputation (e.g. "Wisdom of the Timbermaw" – Timbermaw Hold, Honored), "Requires reputation: faction – standing" now appears after the pattern source in the guide and in chat when you show the source on the map. The data (204 recipes, 9 factions, including the new Forever recipes of the Nightclaw Druids and the Cenarion Circle) comes from Polestar Codex; faction names are read from the game in your language.
- Updated: **quest book data**. Rebuilt from BtWQuests Classic v20.0 and the current Polestar quest database. New: **Ashenvale** with the Forever quest chains (34 chains, previously only a plain list); corrected chains in Darkshore, Redridge, Durotar, Mulgore, Teldrassil and The Barrens; names refreshed in all six languages.

## 2.76.0

**Deutsch**
- Neu: **Attributsuche im Handwerk**. Im Suchfeld des Reiters Handwerk findet „Stärke“, „Ausdauer“, „Beweglichkeit“, „Intelligenz“, „Willenskraft“, „Rüstung“, „Angriffskraft“, „Zaubermacht“ (auch englisch und als Kürzel, z. B. `str`, `sta`, `sp`) alle Rezepte der Gilde, deren Ergebnis diesen Wert hat – gruppiert nach Berufen, mit den Handwerkern dahinter. Gelesen wird der echte Wert des Items (GetItemStats); nichts wird geraten. Ist ein Item noch nicht geladen oder verrät das Spiel das Ergebnis eines Rezepts nicht, steht am Ende, wie viele Rezepte nicht prüfbar waren; geladene Items kommen nach wenigen Sekunden automatisch dazu. Nur das ganze Wort zählt als Attribut, normale Rezeptsuchen bleiben unverändert. Verzauberungen zählen über ihren Namen („Armschiene verzaubern - Stärke“). Essen und Elixiere zählen über ihre „Benutzen:“-Zeile (z. B. Kochkunst mit Ausdauer). Die Suche in der Rezeptliste von `/gp handwerk` kann das auch.
- Neu: **Gold aller Charaktere am Mauszeiger**. Zeigst du im Rucksack auf dein Gold, steht im Tooltip das Gold jedes Charakters (nach Höhe sortiert, Klassenfarbe, Stufe) und das Gesamtgold. Die Zahlen kommen aus der Twink-Übersicht (`/gp twinks`, Stand vom letzten Einloggen), dein eigenes Gold ist live. Keine neuen gespeicherten Daten.

**English**
- New: **Stat search in crafting**. In the search box of the Crafting tab, "Strength", "Stamina", "Agility", "Intellect", "Spirit", "Armor", "Attack power", "Spell power" (German or English, also short forms like `str`, `sta`, `sp`) finds every guild recipe whose result has that stat – grouped by profession, with the crafters next to each recipe. The real item stat is read (GetItemStats); nothing is guessed. If an item is not loaded yet or the game does not reveal a recipe's result, the end of the list says how many recipes could not be checked; loaded items are added automatically after a few seconds. Only the whole word counts as a stat, ordinary recipe searches are unchanged. Enchants count by their name ("Enchant Bracer - Strength"). Food and elixirs count by their "Use:" line (for example cooking with Stamina). The search in the recipe list of `/gp handwerk` does this too.
- New: **Gold of all characters on mouseover**. Hover your gold in the backpack and the tooltip lists every character's gold (sorted by amount, class colour, level) and the total. The numbers come from the characters overview (`/gp twinks`, as of each last login); your own gold is live. No new saved data.

## 2.75.0

**Deutsch**
- Neu: **Namen über den Köpfen von Gildenmitgliedern selbst anpassen** (`/gp plaketten`, nur für dich, wird mit niemandem geteilt). Zusätzlich zu den Farben: den **Gildenrang hinter den Namen** setzen („Anna <Offizier>“), die **Schriftgröße** (8–24) einstellen, die Schrift mit **Kontur** darstellen und je Person einen eigenen **Anzeigenamen** festlegen (Knopf „Name …“, leer = Originalname)
- Neu: **Die normalen Namen über den Köpfen anpassen**: Ein Haken im Fenster schaltet freundliche Namensplaketten im Modus „nur Name“ ein (Gildenname bleibt darunter). Sie ersetzen die normalen Namen, und Farbe, Rang, Schrift und Anzeigename wirken darauf. Beim Abschalten gilt wieder deine alte Spieleinstellung. Nur in Plaketten-Reichweite, nicht in Instanzen
- Alles gilt nur für Gildenmitglieder; andere Spieler und Gegner bleiben unverändert. Geschützte Namen (Instanzen) werden nicht angefasst. Bestehende Farbeinstellungen bleiben erhalten

**English**
- New: **customise the names above guild members' heads yourself** (`/gp plaketten`, only for you, shared with nobody). On top of the colours: append the **guild rank** to the name ("Anna <Officer>"), set the **font size** (8–24), draw the text with an **outline** and give each person a custom **display name** ("Name …" button, empty = original name)
- New: **customise the normal names above heads**: one checkbox in the window switches friendly nameplates on in "name only" mode (the guild name stays below). They replace the normal names, and colour, rank, font and display name apply to them. Switching it off restores your previous game setting. Only within nameplate range, not in instances
- Everything applies to guild members only; other players and enemies stay untouched. Protected names (instances) are never touched. Existing colour settings are kept

## 2.74.0

**Deutsch**
- Neu: **Ausrüstung ansehen** im Rechtsklick-Menü eines Spielers (Gildenliste, Chatname, Gruppe, Ziel, Freunde, Gemeinschaften) und per `/gp ausruestung [Name]` (ohne Namen: dein Ziel, sonst du selbst). Der Eintrag steht auch im Rechtsklick-Menü der GuildPride-Mitgliederliste. Das Fenster zeigt die aktuell getragene Ausrüstung dieses Charakters wie beim Betrachten: Plätze mit Symbolen rund um die Figur (Figur nur in Sichtweite), Gegenstands-Tooltip beim Darüberfahren; verzauberte Teile sind markiert.
- In Reichweite wird live inspiziert (nichts gespeichert, nichts gesendet). Sonst zeigt GuildPride den geteilten Stand mit Datum: jeder GuildPride-Spieler meldet seine getragene Ausrüstung beim Einloggen und nach Änderungen automatisch, auch für jeden Twink. Unbekannte Charaktere werden bei der Gilde nachgefragt (der Besitzer antwortet mit dem letzten Stand seines Charakters).
- Der Eintrag wird über die Menü-Schnittstelle des Spiels angehängt, nicht durch Eingriff in das Original-Menü: kein Taint. Neue Nachrichtenarten `GEAR` und `GEARQ` (Stand nur für sich selbst oder verknüpfte Twinks, Anfragen gedrosselt). Fremde Stände werden höchstens 60 Tage und für höchstens 300 Charaktere gemerkt.

**English**
- New: **View equipment** in a player's right-click menu (guild list, chat name, party, target, friends, communities) and with `/gp gear [name]` (no name: your target, otherwise yourself). The entry is also in the right-click menu of GuildPride's member list. The window shows the currently worn equipment of that character like the inspect window: slot icons around the character model (model only within sight), item tooltip on hover; enchanted pieces are marked.
- In range the character is inspected live (nothing stored, nothing sent). Otherwise GuildPride shows the shared state with its date: every GuildPride player reports their worn equipment automatically on login and after changes, for every alt too. Unknown characters are asked about in the guild (the owner answers with the last state of that character).
- The entry is added through the game's menu API instead of patching the original menu: no taint. New message types `GEAR` and `GEARQ` (state only for oneself or linked alts, requests throttled). Other players' states are kept for at most 60 days and for at most 300 characters.

## 2.73.0

**Deutsch**
- Handwerksanfragen: **jeder** Handwerker, der das Item herstellen kann, bekommt die Anfrage jetzt persönlich per Messenger – die Obergrenze von 8 Handwerkern je Gegenstand ist weg (Sicherung erst bei 60). Wer schon 3 offene Anfragen von dir hat, wird weiter geschont
- Scales bewertet jetzt nach den **tatsächlich gesetzten Talentpunkten**: Bei Punkten in mehreren Bäumen (zum Beispiel 31/20) wird eine Mischung der Werte beider Bäume nach Punkten verwendet, nicht nur der größte Baum. Bäume mit weniger als einem Fünftel der Punkte und Builds unter 10 Punkten zählen nicht; von Hand gewählte Spezialisierung (`/scales spec`) hat Vorrang. Das gilt auch für die Handwerksanfragen, den Upgrade-Finder, Taschenpfeile und Tooltips. Schalter unter Einstellungen › Komfort oder `/scales blend`
- Scales rechnet auch bei `PLAYER_TALENT_UPDATE` neu, wenn Talente geändert werden

**English**
- Crafting requests: **every** crafter who can make the item now gets the request personally through the messenger – the limit of 8 crafters per item is gone (safety cap at 60). Crafters who already hold 3 open requests from you are still spared
- Scales now rates by the **talent points actually spent**: with points in several trees (for example 31/20) a mix of both trees' weights by points is used, not only the biggest tree. Trees with less than a fifth of the points and builds under 10 points do not count; a manually chosen spec (`/scales spec`) takes precedence. This also applies to crafting requests, the upgrade finder, bag arrows and tooltips. Switch under Settings › Comfort or `/scales blend`
- Scales also recalculates on `PLAYER_TALENT_UPDATE` when talents change

## 2.72.0

**Deutsch**
- Neu: **Automatische Handwerksanfragen beim Levelaufstieg** (`/gp handwerksanfragen`, Einstellungen › Handwerk). Bei jeder 5. Stufe (ab Stufe 10) sucht GuildPride Gegenstände, die ein Gildenmitglied laut Handwerker-Verzeichnis herstellen kann und die dich laut Scales (Item-Vergleich des Upgrade-Finders) um mindestens 10 % verbessern. Es sind höchstens 3 Gegenstände je Stufe, je Ausrüstungsplatz der beste; nichts wird geraten – was ein Rezept herstellt, verrät nur das Spiel
- Jeder Handwerker, der das Rezept wirklich kann (und den Beruf noch hat), bekommt eine persönliche Nachricht über den **Messenger**, auch wenn er offline ist (Zustellung wie bei jeder Messenger-Nachricht). Ein Hinweisfenster zeigt Item, Spieler, Stufe, Beruf, Rezept und Material mit **Annehmen** und **Ablehnen**; die Liste steht im neuen Fenster `/gp handwerksanfragen`
- Jede Anfrage erscheint als Auftrag in den **Gildenaufträgen** (Statusspalte: Offen, Angenommen, In Bearbeitung, Fertiggestellt, Abgelehnt, Abgebrochen, dazu der Hersteller und das Alter). Der Auftraggeber vergibt jeden Auftrag nur einmal: nimmt ein zweiter Handwerker an, erfährt er „schon vergeben“. Lehnen alle ab, bleibt der Gildenauftrag für jeden Hersteller offen
- Der Handwerker meldet **In Bearbeitung**, **Fertig** oder **Abgeben** selbst. GuildPride bewegt nie Gegenstände, Gold oder Material
- Einstellungen (Handwerk): Hauptschalter, nur echte Verbesserungen, Anfragen empfangen, Ton, Chatzeile bei Ablehnung; Befehle `/gp handwerksanfragen stufen 1–20` und `tage 0–30` (offene Anfragen schließen sich nach 3 Tagen, 0 = nie). `/gp handwerksanfragen suche` sucht sofort
- Keine neuen Nachrichtenarten im Gildenprotokoll: alles läuft über den Messenger und die Gildenaufträge. Mitglieder mit älterer Version sehen die Anfrage als gewöhnliche Nachricht

**English**
- New: **Automatic crafting requests on level up** (`/gp handwerksanfragen`, Settings › Crafting). Every 5th level (from level 10) GuildPride looks for items a guild member can craft according to the crafter directory and that improve you by at least 10 % according to Scales (the upgrade finder's item comparison). At most 3 items per level, the best one per equipment slot; nothing is guessed – only the game tells what a recipe makes
- Every crafter who really knows the recipe (and still has the profession) gets a personal message through the **messenger**, even when offline (delivered like any messenger message). A notice window shows item, player, level, profession, recipe and materials with **Accept** and **Decline**; the list is in the new window `/gp handwerksanfragen`
- Every request shows up as an order in the **guild orders** (status column: Open, Accepted, In progress, Completed, Declined, Cancelled, plus the crafter and the age). The requester assigns each order only once: if a second crafter accepts, they are told "already taken". If everybody declines, the guild order stays open for any crafter
- The crafter reports **In progress**, **Done** or **Give up** themselves. GuildPride never moves items, gold or materials
- Settings (Crafting): master switch, real upgrades only, receive requests, sound, chat line on decline; commands `/gp handwerksanfragen stufen 1–20` and `tage 0–30` (open requests close after 3 days, 0 = never). `/gp handwerksanfragen suche` searches right away
- No new message types in the guild protocol: everything runs through the messenger and the guild orders. Members with an older version see the request as an ordinary message
## 2.71.0

**Deutsch**
- Neu: **Raid-Vorbereitung** (`/gp vorbereitung`): eine Liste für dein nächstes Raid- oder Dungeon-Event der kommenden 7 Tage (ein Event mit deiner Zusage hat Vorrang). Sie verbindet vorhandene Module: Haltbarkeit, Tränke, Elixiere und Buff-Food (Raid-Bereitschaft), leere Ausrüstungsplätze, offener Materialbedarf (Twink-Logistik und Materialliste der Gilde) und, wenn Tränke oder Essen fehlen, welche Gildenmitglieder Alchemie oder Kochen können (wer online ist, steht vorn). Nichts wird gesendet oder gespeichert. Die Empfehlung „Vorbereiten für …“ auf der Intelligence-Seite öffnet jetzt diese Liste.
- Stabilität: Die Sendewarteschlange der Gilde ist auf 600 Nachrichten begrenzt (bei Chat-Sperre oder Drosselung wuchs sie bisher unbegrenzt). Teile großer Nachrichten bleiben immer ganz.
- Intern: zwei versehentlich globale Variablen in der Routenführung behoben; die Code-Prüfung (luacheck) erkennt globale Variablen und Tippfehler wieder, dazu eine Prüfung der Ladeliste und der Versionsnummern.

**English**
- New: **Raid preparation** (`/gp vorbereitung`, or `/gp prep`): one list for your next raid or dungeon event in the coming 7 days (an event you signed up for comes first). It joins existing modules: durability, potions, elixirs and buff food (raid readiness), empty equipment slots, open material needs (twink logistics and the guild material list) and, when potions or food are missing, which guild members have Alchemy or Cooking (online ones first). Nothing is sent or saved. The "Prepare for …" recommendation on the Intelligence page now opens this list.
- Stability: the guild send queue is capped at 600 messages (it used to grow without limit during a chat lockdown or throttling). Parts of large messages are always kept whole.
- Internal: fixed two accidental global variables in the route guide; the code check (luacheck) catches global variables and typos again, plus a check of the load list and version numbers.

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

## 2.50.0

**Deutsch**
- Neu für Tester: **Abwesenheit an Discord melden**. Mit dem Haken im Fenster „Abwesenheit melden“ setzt GameBot passende Events auf „Abwesend“. Gemeldet wird nur der Zeitraum, nie der Grund; der Haken ist anfangs aus und braucht die Discord-Brücke

**English**
- New for testers: **post absences to Discord**. With the checkbox in the "Report absence" window, GameBot marks matching events as "Absent". Only the dates are sent, never the reason; the box is off by default and needs the Discord bridge

## 2.49.2

**Deutsch**
- Fix: Nach dem Schließen blieb Blizzards verstecktes Gildenfenster manchmal unsichtbar auf dem Bildschirm und war anklickbar (Tooltips aus dem Nichts). Es ist jetzt zusätzlich winzig und bleibt versteckt
- Das X am Gildenfenster schließt Blizzards verstecktes Fenster gleich mit, ein zweites Esc ist danach nicht mehr nötig (außerhalb des Kampfs)

**English**
- Fix: after closing, Blizzard's hidden guild window sometimes stayed invisible on screen and could still be clicked (tooltips out of nowhere). It is now also tiny and stays hidden
- The X of the guild window now closes Blizzard's hidden window as well, so no second Esc is needed (outside of combat)

## 2.49.1

**Deutsch**
- Der Scales-Knopf sitzt jetzt dort, wo bei Pawn der Pawn-Knopf ist (unter dem Schmuckplatz am Charakterfenster); ist Pawn da, steht er links daneben
- Rang ändern: Das Makro nimmt so viele Stufen mit, wie hineinpassen (255 Zeichen), der gewählte Zielrang bleibt für den nächsten Klick stehen. Die Zeile „Befehl gesendet“ fasst gleiche Befehle zusammen („… ×3“)
- Der Versuch, Ränge direkt zu setzen (ohne Zwischenränge), wird von Forever gesperrt; das Addon erkennt das und nutzt die Einzelschritte

**English**
- The Scales button now sits where Pawn's button is (below the trinket slot of the character window); if Pawn is present it sits to its left
- Changing a rank: the macro carries as many steps as fit (255 characters) and the chosen target rank stays for the next click. The "Command sent" line merges identical commands ("... x3")
- Setting ranks directly (without intermediate ranks) is blocked by Forever; the addon detects this and uses the single steps

## 2.49.0

**Deutsch**
- **Aufgeräumtes Gildenfenster**: Jeder Eintrag in der Seitenleiste ist jetzt genau eine Seite, ohne Umschaltleiste oben. Seltener Gebrauchtes (Umfragen, Wünsche, Offene Dungeons, Werkzeuge, Meilensteine, Ziele, für Offiziere Aktivität) steht unter dem neuen Eintrag „Mehr“ als Kacheln mit kurzer Erklärung, „‹ Mehr“ führt zurück
- **Übersichtlichere Einstellungen**: 6 statt 11 Abschnitte (Allgemein, Hinweise, Gilde, Komfort, Handwerk, Auktionshaus), die Sprungleiste passt in eine Zeile. Reisen und Buffs stehen jetzt unter Komfort und damit auch in /gp qol, die Datenschutz-Schalter unter Allgemein
- Der Schalter „Kompaktes Menü“ fällt weg
- **Scales**: Die Schalter für den Item-Vergleich stehen jetzt in den GuildPride-Einstellungen unter Komfort (und in /gp qol), das eigene Optionsfenster fällt weg. „Einstellungen“ im Scales-Fenster und /scales options führen dorthin. Die Sprache folgt dem Spiel, die eigene Sprachwahl fällt weg. Leere Ausrüstungsplätze nehmen im Scales-Fenster keine Zeile mehr ein
- **Scales bewertet Items wie Pawn**: eigene Werte je Klasse und Talentbaum statt eines Profils je Rolle. 1 % Krit oder Treffer zählt jetzt so viel wie in Classic (vorher fast nichts), Waffen-DPS zählt stärker, Zauberer bewerten Zauberschaden vor Intelligenz, Heiler reine Heilung, Krieger auch Beweglichkeit und Schurken auch Stärke. Zauberkrit, Zaubertreffer und Schulschaden (Feuer, Frost …) sind eigene Werte. Dadurch erscheinen schwächere Items nicht mehr als stärker
- Schmuckstücke bekommen wie bei Pawn keinen Pfeil mehr. Ihre Effekte wurden bisher aus der Itemstufe geschätzt und ließen schwache Schmuckstücke stark aussehen
- Der Scales-Knopf sitzt jetzt unten neben den Reitern des Charakterfensters statt oben in der Titelleiste
- Neu: /scales item zeigt, welche Werte das zuletzt gezeigte Item hat und wie Scales sie bewertet

**English**
- **Tidier guild window**: every sidebar entry is now exactly one page, without a switch bar at the top. Pages used less often (polls, wishes, open dungeons, tools, milestones, goals, and activity for officers) are tiles with a short description under the new entry "More"; "‹ More" takes you back
- **Clearer settings**: 6 sections instead of 11 (General, Notifications, Guild, Comfort, Crafting, Auction house), and the jump bar fits on one line. Travel and buffs are now under Comfort and therefore also in /gp qol; the privacy switches are under General
- The "Compact menu" switch is gone
- **Scales**: the item comparison switches are now in the GuildPride settings under Comfort (and in /gp qol); the separate options window is gone. "Settings" in the Scales window and /scales options take you there. The language follows the game; the separate language choice is gone. Empty equipment slots no longer take up a row in the Scales window
- **Scales rates items like Pawn**: its own values per class and talent tree instead of one profile per role. 1% crit or hit now counts as much as in Classic (it used to count for almost nothing), weapon DPS counts more, casters rate spell damage above intellect, healers rate pure healing, warriors also value agility and rogues also strength. Spell crit, spell hit and school damage (fire, frost …) are separate values. Weaker items no longer show up as stronger
- Like Pawn, trinkets no longer get an arrow. Their effects used to be estimated from the item level, which made weak trinkets look strong
- The Scales button now sits at the bottom next to the character window tabs instead of in the title bar
- New: /scales item shows the values of the last item you looked at and how Scales rates them

## 2.48.1

**Deutsch**
- Behoben: Flüstern aus dem Messenger im Kampf im Schlachtfeld oder in einer Begegnung löste eine Fehlermeldung aus. Das Spiel sperrt dann Addon-Nachrichten; GuildPride sagt jetzt Bescheid und der Text bleibt im Feld, bis du ihn nach dem Kampf schickst

**English**
- Fixed: whispering from the Messenger during combat in a battleground or encounter caused an error. The game blocks addon messages then; GuildPride now tells you and keeps the text in the box until you send it after combat

## 2.48.0

**Deutsch**
- **Schlankerer Start für neue Spieler**: Wer die Einführung schließt, ohne eine Stufe zu wählen, startet mit Medium (mit Buff-Food- und Erholungs-Erinnerung) statt mit allem. Wer GuildPride schon nutzt oder eine Stufe gewählt hat, behält seine Einstellungen
- **Messenger**: Nachrichten gehen seltener verloren. Loggt der Absender später ein, schickt er noch nicht zugestellte Nachrichten an Empfänger nach, die dann gerade online sind (höchstens 20 je Empfänger)
- Stabiler: Die Sprungleiste in den Einstellungen ist abgesichert

**English**
- **Leaner start for new players**: closing the intro without choosing a tier now starts you on Medium (with buff food and rest reminders) instead of everything. If you already use GuildPride or have chosen a tier, your settings stay as they are
- **Messenger**: fewer lost messages. When the sender logs in later, they resend undelivered messages to recipients who are online at that moment (at most 20 per recipient)
- More stable: the jump bar in the settings is protected

## 2.47.1

**Deutsch**
- Behoben: Absturz, wenn man in der Einstellungs-Suche nach einer gerade ausgeblendeten Einstellung suchte

**English**
- Fixed: crash when searching the settings for an option that was currently hidden

## 2.47.0

**Deutsch**
- **Flüstern ganz abschaltbar**: Neuer Schalter „Flüster-Fenster von GuildPride benutzen" (Einstellungen › Gilde). Aus heißt, GuildPride fasst Flüstern nicht mehr an – alles bleibt in Blizzards Chat. Die bisherigen Flüster-Optionen sind jetzt Unterpunkte davon
- **Freundlichere Einführung für neue Spieler**: eine kürzere, fokussierte Tour mit der Übersichtsseite „Was GuildPride für dich kann", einer Empfehlung bei der Stufenwahl, einer kurzen Bestätigung nach der Wahl und einem warmen Abschluss. Die „Neu: …"-Seiten erscheinen nur noch Rückkehrern, wenn es wirklich etwas Neues gibt
- **„Sounds abspielen" schaltet jetzt wirklich alle Töne ab**: Preisalarm, Gruppensuche, Messenger, Blockliste, Gebots-Fenster, neue Bewerbungen, Abfahrts-Warnungen, Notizzettel und Handwerk hielten sich bisher nicht an den Schalter

**English**
- **Whispers fully optional**: new switch "Use GuildPride's whisper window" (Settings › Guild). Off means GuildPride no longer touches whispers – everything stays in Blizzard's chat. The previous whisper options are now sub-items of it
- **Friendlier intro for new players**: a shorter, focused tour with the overview page "What GuildPride can do for you", a recommendation at the tier choice, a short confirmation after choosing and a warm closing page. The "New: …" pages now only show to returning players when there is really something new
- **"Play sounds" now really turns off every sound**: price alerts, group finder, messenger, blocklist, bidding window, new applications, departure warnings, notes and crafting did not respect the switch before

## 2.46.0

**Deutsch**
- **Light, Medium oder Max**: Beim ersten Einloggen nach dem Update fragt GuildPride einmal, wie du es nutzen willst. **Light**: nur die Gilde (Gildenfenster, Chat, Events, Raid-Werkzeuge, Messenger). **Medium**: dazu alles für unterwegs allein (Handwerk, Buffs, Leveln, Komfort, Reisen, Zettel, Rares, Item-Vergleich). **Max**: alles, dazu Auktionshaus und Verkaufs-Berater. Was nicht dazugehört, ist aus und verschwindet auch aus Menü, Einstellungen, Suche und Befehlen. Ändern mit `/gp stufe` oder dem Knopf oben in den Einstellungen; ohne Wahl bleibt alles wie bisher
- **Komfort** (neuer Abschnitt in den Einstellungen, Übersicht mit `/gp qol`): Leveln mit EP pro Stunde, Zeit bis zum nächsten Level und Ausgeruht (`/gp leveln`, verschiebbarer EP-Balken), Ruf-Balken folgt von selbst, Warnung bei fehlenden Reagenzien oder Munition und vollen Taschen, Ruhestein-Info, Links aus dem Chat sammeln (`/gp links`)
- **Auf Wunsch, ab Werk aus**: automatisch reparieren (auch aus der Gildenbank), Graues verkaufen, Quests automatisch annehmen und abgeben, Einladungen von Gilde und Freunden annehmen, Duelle ablehnen
- **Buff-Food**: zählt nur noch „Satt“ und schlägt keine Rezepte mehr vor. Neu: Vorwarnung 2 Minuten vorher, auf Wunsch nur in Instanzen und Gruppen, zeigt, was du kochen kannst und welche Twinks Buff-Food haben, Erinnerung beim Bereitschaftscheck
- Daten von Gilden, in denen du seit 180 Tagen nicht warst, werden aufgeräumt
- Behoben: Fehler im kleinen Handwerk-Fenster während des Kampfes (Abklingzeiten)
- Stabiler bei geschützten Werten in Forever

**English**
- **Light, Medium or Max**: at the first login after the update GuildPride asks once how you want to use it. **Light**: guild only (guild window, chat, events, raid tools, messenger). **Medium**: plus everything for playing on your own (crafting, buffs, levelling, comfort, travel, notes, rares, item comparison). **Max**: everything, plus auction house and selling advisor. Whatever is not part of it is off and also disappears from the menu, settings, search and commands. Change it with `/gp tier` or the button at the top of the settings; without a choice everything stays as before
- **Comfort** (new settings section, overview with `/gp qol`): levelling with XP per hour, time to the next level and rested (`/gp leveln`, movable XP bar), reputation bar follows by itself, warning about missing reagents or ammo and full bags, hearthstone info, collect links from chat (`/gp links`)
- **If you like, off by default**: auto repair (also from the guild bank), sell grey items, accept and turn in quests automatically, accept invites from guild and friends, decline duels
- **Buff food**: only counts "Well Fed" and no longer suggests recipes. New: early warning 2 minutes before, optionally only in instances and groups, shows what you can cook and which alts have buff food, reminder on ready checks
- Data of guilds you have not visited for 180 days is cleaned up
- Fixed: error in the small crafting window during combat (cooldowns)
- More stable with protected values in Forever

## 2.45.1

**Deutsch**
- Behoben: Oben rechts im Gildenfenster lag die Lupe (Suche) über dem Nachrichten-Knopf; jetzt stehen alle Knöpfe sauber nebeneinander

**English**
- Fixed: at the top right of the guild window the magnifier (search) covered the messages button; all buttons now sit neatly side by side

## 2.45.0

**Deutsch**
- **Tester**: Der Entwickler kann einzelne Spieler einladen, neue Funktionen vor allen anderen zu testen. Nur mit deinem Ja, jederzeit abschaltbar (`/gp tester aus` oder Einstellungen › Teilen)

**English**
- **Testers**: the developer can invite individual players to try new features before everyone else. Only with your yes, can be turned off at any time (`/gp tester off` or Settings › Sharing)

## 2.44.0

**Deutsch**
- **„Heute“ auf der Übersicht**: Events der nächsten 24 Stunden mit deiner Antwort, deine Auktionen (verkauft, laufen ab), Post, fertige Abklingzeiten deiner Twinks, offene Gildenaufträge; Offiziere sehen offene Fragen und Bewerbungen
- **Rezept-Lücken: „Das lerne ich“** (Rechtsklick): alle in der Gilde sehen, wer ein fehlendes Rezept übernimmt; gelernt verschwindet es von selbst
- **Auktions-Tipps** (GuildPride-Auktionshaus › Verkaufen › „Tipps“): was in Taschen und Bank gerade klar über dem Schnitt liegt
- **Schneller**: die Gildenliste wird bei Änderungen nur noch einmal gelesen und höchstens einmal je Sekunde
- **Weniger Speicher**: keine englischen Texte auf deutschen Clients, Rezepte gepackt, Datensicherung kleiner (neu Lernbares bleibt draußen und geht beim Zurückspielen nicht verloren)
- Behoben: „\n“ im Fenster beim Abbrechen einer Auktion

**English**
- **“Today” on the overview**: events of the next 24 hours with your answer, your auctions (sold, expiring), mail, ready cooldowns of your alts, open guild orders; officers see open questions and applications
- **Recipe gaps: “I will learn this”** (right click): everyone in the guild sees who takes on a missing recipe; once learned it disappears by itself
- **Auction tips** (GuildPride auction house › Sell › “Tips”): what in your bags and bank is clearly above average right now
- **Faster**: the guild list is read only once per change and at most once per second
- **Less memory**: no English texts on German clients, packed recipes, smaller backups (what can be relearned stays out and is kept when restoring)
- Fixed: “\n” in the window when cancelling an auction

## 2.43.1

**Deutsch**
- **Rezept-Lücken** (`/gp luecken`, Werkzeuge und Reiter Handwerk): welche Rezepte eines Berufs niemand in der Gilde kann und wer den Beruf hat
- **Buff-Food- und Schlafsack-Fenster** sind für neue Spieler aus; wer sie schon nutzt, behält sie (Einstellungen › Buffs & Erholung)
- **Auktionspreise** brauchen rund ein Drittel weniger Platz; zufällig verzauberte Gegenstände werden nach 14 Tagen vergessen
- **Handwerk**: Öffnet das Spiel das Berufsfenster eines Mitglieds nicht, gilt das nur noch für diesen Spieler; fremde Berufsfenster zählen nie als eigene
- **Französisch, Spanisch, Russisch**: viel mehr Wörter und Knöpfe übersetzt
- **Spielerliste leer?** GuildPride merkt, wenn seine Chat-Kanäle tot sind, und tritt ihnen von selbst neu bei
- Behoben: Lua-Fehler in Instanzen beim Überfahren von Spielern (Notizen im Tooltip)
- Behoben: zu lange Flüsternachrichten im Messenger gaben einen Fehler; der Rest bleibt jetzt stehen und geht mit dem nächsten Enter raus
- **Verkaufs-Berater im Tooltip** geht wieder und ist klarer: BEHALTEN, HÄNDLER oder AUKTIONSHAUS, darunter Preise und Unterschied nach Gebühr
- **Item-Tooltip aufgeräumt**: ein Block „GuildPride“ mit der Empfehlung rechts oben; Einzelheiten mit Umschalt (Einstellungen › Allgemein: immer alles zeigen)
- **Farbmarken in den Taschen** für die Empfehlung: grün Auktionshaus, gelb Händler, orange behalten, blau nachsehen; ab Werk aus (Einstellungen › Auktionshaus)
- **Einstellungen kürzer**: je Abschnitt zuerst das Wichtige, der Rest mit einem Klick; die Suche findet weiterhin alles
- **Eigene Fehler gehen nicht mehr still verloren**, sie stehen im Fehlerbericht (`/gp fehler`)
- Behoben: Baupläne im Tooltip, Alt-Klick auf Links und der Wert beim Angeln gingen in Forever nicht

**English**
- **Recipe gaps** (`/gp gaps`, tools and Crafting tab): which recipes of a profession nobody in the guild knows and who has the profession
- **Buff food and sleeping bag windows** are off for new players; if you already use them, they stay on (Settings › Buffs)
- **Auction prices** need about a third less space; randomly enchanted items are forgotten after 14 days
- **Crafting**: if the game does not open a member's profession window, this now only applies to that player; other players' profession windows never count as yours
- **French, Spanish, Russian**: many more words and buttons translated
- **Player list empty?** GuildPride notices when its chat channels are dead and rejoins them by itself
- Fixed: Lua error in instances when hovering players (notes in the tooltip)
- Fixed: whispers that were too long caused an error in the messenger; the rest now stays and goes out with the next Enter
- **Sell advisor in the tooltip** works again and is clearer: KEEP, VENDOR or AUCTION HOUSE, below it prices and the difference after the fee
- **Item tooltip tidied up**: one “GuildPride” block with the advice at the top right; details with Shift (Settings › General: always show everything)
- **Colour marks in the bags** for the advice: green auction house, yellow vendor, orange keep, blue check; off by default (Settings › Auction house)
- **Shorter settings**: the important ones first in each section, the rest with one click; the search still finds everything
- **Own errors no longer get lost silently**, they appear in the error report (`/gp fehler`)
- Fixed: recipes in the tooltip, Alt-click on links and the fishing value did not work in Forever

## 2.43.0

**Deutsch**
- **Werkzeuge als Kacheln** mit Symbol; Rechtsklick blendet aus, was du nicht brauchst
- **Alle Befehle mit Erklärung**: `/gp hilfe`, ein Klick führt einen aus
- **Einstellungen**: Sprungleiste oben mit einem Knopf je Abschnitt
- **Raid-Bereitschaft** geht auf, wenn du einen Bereitschaftscheck startest; Mindestmenge Tränke einstellbar, Tränke werden an der Item-Art erkannt
- **Boss-Notizen** mit mehreren Zeilen und Vorlage
- **Materialliste**: Gegenstand über den Namen finden, Bestand der Gildenbank zählt mit
- **Schnitzeljagd** mit eigenem Fenster; **Loot-Verlauf** und **Quiz-Rangliste** gleichen sich über Offiziere ab
- **Paten** sehen, wenn ein neues Mitglied online ist; **Abklingzeiten** mit der echten Dauer, wo das Spiel sie nennt
- **Anwesenheit** bei Events: Nachzügler werden ergänzt; Hinweis, wenn nichts erfasst wird
- **Farben für Farbenblinde** gelten auch in den Reitern mit Listen
- **Nutzung mitteilen – nur mit deinem Ja**: eine Seite in der Einführung fragt einmal nach Fehlern und Nutzung (nur Zähler, nie Inhalte); ohne Haken wird nichts gesendet. Einstellungen › Teilen
- **Weniger Nachrichten** in der Gilde beim Einloggen; gelöschte Notizen und Ziele werden nach 60 Tagen vergessen
- Texte, Befehlsübersicht und Einführung auf den neuen Stand gebracht

**English**
- **Tools as tiles** with an icon; right click hides what you do not need
- **All commands with explanations**: `/gp help`, a click runs one
- **Settings**: jump bar at the top with one button per section
- **Raid readiness** opens when you start a ready check; minimum number of potions adjustable, potions are recognised by item type
- **Boss notes** with several lines and a template
- **Material list**: find items by name, the guild bank stock counts too
- **Treasure hunt** with its own window; **loot history** and **quiz leaderboard** sync through officers
- **Mentors** see when a new member is online; **cooldowns** with the real duration where the game tells it
- **Attendance** at events: latecomers are added; a hint when nothing is recorded
- **Colours for colour blindness** also apply in the tabs with lists
- **Share usage – only with your yes**: a page in the introduction asks once about errors and usage (only counters, never contents); without a check mark nothing is sent. Settings › Sharing
- **Fewer messages** in the guild at login; deleted notes and goals are forgotten after 60 days
- Texts, command overview and introduction brought up to date

## 2.42.0

**Deutsch**
- **Werkzeuge** (neue Seite unter „Planen“): alles Neue für Gilde und Raid mit einem Klick
- **Raid-Bereitschaft** (`/gp bereit`): Leiter und Assistenten sehen Haltbarkeit, „Satt“, Tränke und Elixiere der Gruppe, Probleme zuerst; beim Bereitschaftscheck antworten alle von selbst
- **Quests der Gilde** (`/gp quests`): wer online ist und dieselbe Quest hat, deine Zone zuerst; Klick lädt ein
- **Boss-Notizen** (`/gp boss`): Offiziere schreiben je Boss eine kurze Taktik; das Fenster geht beim Betreten der Instanz einmal auf
- **Materialliste der Gilde** (`/gp material`): was gebraucht wird und wer wie viel beisteuert; Rechtsklick legt den Rest in den Tracker
- **Loot-Verlauf** (`/gp loot`), **Abklingzeiten der Gruppe** (`/gp abklingzeiten`), **Event-Auswertung** für Offiziere (`/gp auswertung`)
- **Paten für Neue** (`/gp paten`), **Gildenquiz** (`/gp quiz`), **Schnitzeljagd** (`/gp jagd`), **Gildenalbum** mit den ersten Bosskills (`/gp album`)
- **Jubiläen** in der Übersicht: 30 und 100 Tage, ein halbes Jahr, jedes Jahr in der Gilde
- **Suche über alles** (Lupe oben im Gildenfenster, `/gp suche`): Mitglieder, Events, Einstellungen, Befehle, Boss-Notizen und Rezepte
- **Pakete** (`/gp paket gilde`, `raid` oder `alles`): schaltet nur an, was du brauchst; alles bleibt einzeln änderbar
- **Besser lesbar** und **Farben für Farbenblinde** (Einstellungen › Allgemein)
- **Fehler automatisch melden – nur mit deinem Ja**: hat GuildPride einen Fehler, wirst du einmal gefragt, ob er an den Entwickler gehen darf. Abschaltbar unter Einstellungen › Teilen
- **Fehlerbericht** zählt nur noch GuildPride-Fehler (bisher landeten Fehler anderer Addons darin) und ist nach einem Update leer; auch mit BugGrabber; `/gp fehlertest` zum Ausprobieren
- **Weniger Speicher**: Auktionspreise brauchen nur noch einen Bruchteil von Arbeitsspeicher und Dateigröße; Zettel und Schiffe rechnen seltener; `/gp diag` zeigt die Leistung
- **Einführung** mit neuen Seiten; erste Texte auf Französisch, Spanisch und Russisch

**English**
- **Tools** (new page under "Plan"): everything new for guild and raid with one click
- **Raid readiness** (`/gp ready`): leader and assistants see durability, well fed, potions and elixirs of the group, problems first; on a ready check everyone answers by itself
- **Guild quests** (`/gp quests`): who is online and has the same quest, your zone first; a click invites
- **Boss notes** (`/gp boss`): officers write short tactics per boss; the window opens once when you enter the instance
- **Guild material list** (`/gp mats`): what is needed and who contributes how much; right click puts the rest into your tracker
- **Loot history** (`/gp loot`), **group cooldowns** (`/gp cooldowns`), **event statistics** for officers (`/gp stats`)
- **Mentors for new members** (`/gp mentor`), **guild quiz** (`/gp quiz`), **treasure hunt** (`/gp hunt`), **guild album** with your first boss kills (`/gp album`)
- **Anniversaries** on the overview: 30 and 100 days, half a year, every year in the guild
- **Search everything** (magnifier at the top of the guild window, `/gp search`): members, events, settings, commands, boss notes and recipes
- **Presets** (`/gp preset guild`, `raid` or `all`): turns on only what you need; everything can still be changed one by one
- **Easier to read** and **colours for colour blindness** (Settings › General)
- **Report errors automatically – only with your yes**: if GuildPride has an error, you are asked once whether it may go to the developer. Can be turned off under Settings › Sharing
- **Error report** only counts GuildPride errors (errors of other addons ended up there before) and is empty after an update; also with BugGrabber; `/gp errortest` to try it
- **Less memory**: auction prices need only a fraction of the memory and file size; notes and ships calculate less often; `/gp diag` shows the performance
- **Introduction** with new pages; first texts in French, Spanish and Russian

## 2.41.3

**Deutsch**
- **Buff-Erinnerung abschalten**: oben im Buff-Fenster gibt es jetzt ein **Zahnrad** – dort lassen sich die Buff-Food- und die Schlafsack-/Lagerfeuer-Erinnerung direkt abschalten

**English**
- **Turn off the buff reminder**: the buff window now has a **gear** at the top – turn the buff food and the sleeping bag/campfire reminder off right there

## 2.41.2

**Deutsch**
- **Handwerk im Hauptmenü**: das Gildenfenster hat jetzt einen eigenen Eintrag „Handwerk“ (Berufe der Gilde, Knopf „Handwerk & Guides“). „Planen“ zeigt nur noch Events, Wünsche und Umfragen

**English**
- **Crafting in the main menu**: the guild window now has its own "Crafting" entry (guild professions, "Crafting & guides" button). "Plan" only shows events, wishes and polls

## 2.41.1

**Deutsch**
- **Handwerk einfacher**: das Fenster zeigt nur noch **Leveln**. Rezepte, Gewinn, Gilde & Twinks, Tracker und Kompaktansicht findest du unter **„Mehr …“**, zurück geht es mit **„‹ Leveln“**
- **Tracker stellt her**: Knopf **„Herstellen: X ×N“** – jeder Klick stellt das nächste getrackte Rezept her, so oft wie getrackt und Zutaten da sind. Zwischenprodukte (z. B. Barren) kommen zuerst, der Tracker zählt mit und streicht fertige Rezepte. Bei geschlossenem Berufsfenster steht „Erst Berufsfenster öffnen“ auf dem Knopf
- **Angeln**: der Fang wird jetzt richtig gezählt (auch mit Auto-Beute) und mit Gold bewertet – Händlerpreis oder Auktionshaus nach Gebühr, je nachdem was mehr bringt

**English**
- **Simpler crafting**: the window only shows **Leveling** now. Recipes, profit, guild & alts, tracker and compact view are under **"More …"**, **"‹ Leveling"** takes you back
- **Tracker crafts**: button **"Craft: X ×N"** – every click crafts the next tracked recipe, as often as tracked and reagents allow. Intermediates (e.g. bars) come first, the tracker counts down and removes finished recipes. With the profession window closed the button says "Open the profession window first"
- **Fishing**: your catch is now counted correctly (also with auto loot) and valued in gold – vendor price or auction house after the fee, whichever pays more

## 2.41.0

**Deutsch**
- **Handwerk – alles neu** (`/gp handwerk`, Knopf „Handwerk & Guides“ im Berufe-Reiter): ein Fenster mit vier Reitern
  - **Leveln**: Weg von 1 bis 300 für jeden Beruf – was du wie oft herstellst, Kasten „Als Nächstes“ mit Zutaten, Bestand und was fehlt, Fortschrittsbalken, nächster Rang beim Lehrer, Kosten bis zum Ziel. Klick wählt das Rezept im Berufsfenster, Umschalt+Klick trackt, Rechtsklick hakt einen Schritt ab
  - **Rezepte**: alle Rezepte eines Berufs und wer von deinen Charakteren sie kann; **Gewinn**: was sich lohnt; **Gilde & Twinks**: Berufe und Abklingzeiten deiner Charaktere, wer in der Gilde was kann, „Gilde fragen“
  - Tooltip über einem Rezept zeigt das hergestellte Item mit Werten und die Zutaten mit Bildern; dünne Scrollleisten, wo die Liste länger ist
- **Rezeptkarte** neben dem Berufsfenster (frei verschiebbar): Farbe, ab wann grau, Zutaten, Gewinn, „Guide-Rezept“ und „Bestes jetzt“
- **Tracker** (`/gp tracker`): zählt, was du sammelst; am Händler kauft ein Klick genau, was fehlt; im Auktionshaus sucht ein Klick die fehlenden Sachen
- **Lehrer auf der Karte**: Klick auf einen Beruf zeigt alle Lehrer deiner Fraktion auf der Weltkarte, mit Wegpunkt; Bauplan-Händler werden beim Besuch gemerkt
- **Hinweise**: Guide-Schritt geschafft, Rang-Limit erreicht, was du am Lehrer lernen solltest; Bank und Briefkasten: Mats holen, einlagern oder an den Twink schicken; Kompaktansicht mit Punkten pro Stunde (`/gp handwerk mini`)
- **Sammeln**: deine Erz- und Kräuterfundorte auf der Weltkarte, gefärbt nach deiner Fertigkeit; Hinweis, wenn ein Vorkommen keine Punkte mehr gibt
- **Angel-Leiste** mit Angel in der Hand: Auswerfen, bester Köder, Fang mit Wert. **Eine Taste fürs Angeln**: Taste wählen – einmal drücken wirft aus, nochmal holt ein
- **Tooltips**: Baupläne (wer es lernen kann), Bestand deiner Charaktere, was dein Guide noch braucht, Herkunft der Materialien, und **Verkaufs-Berater**: Händler, Auktionshaus oder behalten
- Hinweis, wenn im Handelschannel jemand sucht, was du herstellen kannst
- **Notizzettel**: Zettel kommen auch nach, wenn du offline warst; kleine Zettel auf der Minimap; Zettel ausblenden oder Schreiber stummschalten; schöneres Papier und Schrift; Zettel für alle lassen sich getrennt abschalten
- Alles einzeln abschaltbar in den Einstellungen unter „Handwerk“

**English**
- **Crafting – all new** (`/gp handwerk`, "Crafting & guides" button in the professions tab): one window with four tabs
  - **Leveling**: the way from 1 to 300 for every profession – what to craft and how often, "Up next" box with reagents, stock and what is missing, progress bar, next rank at the trainer, cost to the goal. Click selects the recipe in the profession window, shift-click tracks, right-click ticks off a step
  - **Recipes**: all recipes of a profession and which of your characters know them; **Profit**: what pays off; **Guild & alts**: professions and cooldowns of your characters, who in the guild can craft what, "Ask the guild"
  - The tooltip over a recipe shows the crafted item with its stats and the reagents with icons; thin scroll bars where a list is longer
- **Recipe card** next to the profession window (free to move): colour, when it turns gray, reagents, profit, "Guide recipe" and "Best now"
- **Tracker** (`/gp tracker`): counts what you gather; at a vendor one click buys exactly what is missing; at the auction house one click searches the missing items
- **Trainers on the map**: clicking a profession shows all trainers of your faction on the world map, with a waypoint; pattern vendors are remembered when you visit them
- **Hints**: guide step done, rank limit reached, what to learn at the trainer; bank and mailbox: fetch mats, deposit them or send them to an alt; compact view with points per hour (`/gp handwerk mini`)
- **Gathering**: your ore and herb spots on the world map, coloured by your skill; hint when a node no longer gives points
- **Fishing bar** while holding a fishing pole: cast, best lure, catch with value. **One key for fishing**: choose a key – press once to cast, again to reel in
- **Tooltips**: patterns (who can learn it), stock of your characters, what your guide still needs, where materials come from, and a **sell advisor**: vendor, auction house or keep
- Notice when someone in trade chat looks for something you can craft
- **Map notes**: notes arrive even if you were offline; small notes on the minimap; hide notes or mute a writer; nicer paper and font; public notes can be turned off separately
- Everything can be turned off one by one in the settings under "Crafting"

## 2.40.0

**Deutsch**
- **Notizzettel auf der Karte**: „Zettel schreiben“ (Knopf auf der Weltkarte, Kartenfilter oder `/gp zettel schreiben`) hängt einen Zettel genau dort auf, wo du stehst – für die Gilde (blau, über den abgesicherten Gildenkanal) oder für alle (weiß, über den offenen Kanal). Wer bis auf etwa 5 m herankommt, dem geht der Zettel auf: wie ein echter Zettel aus dem Ringbuch, mit Text und Vor- und Nachnamen als Unterschrift. Zettel halten 7 Tage, eigene kannst du abreißen. Abschaltbar wie die Rares: Rechtsklick auf den Knopf, Kartenfilter, Einstellungen oder `/gp zettel aus`
- **Buff-Erinnerung**: Lagerfeuer wird am deutschen Buff „Lagervorteile“ erkannt, „Satt“ in Anführungszeichen wird gefunden, das Lagerfeuer wird per Klick direkt neben dich gesetzt
- **Gildenbank-Verlauf**: liest das Protokoll jetzt auch in WoW Forever beim Öffnen der Gildenbank (Fächer nacheinander); leere Antworten überschreiben nichts mehr
- **Planen**: die Knöpfe oben passen ins Fenster („Offene Dungeons“ ragte heraus)

**English**
- **Notes on the map**: "Write a note" (button on the world map, map filter or `/gp zettel write`) pins a note right where you stand – for the guild (blue, through the secured guild channel) or for everyone (white, through the open channel). Whoever comes within about 5 m gets the note opened: like a real note torn from a ring binder, with the text and first and last name as signature. Notes last 7 days, you can tear off your own. Can be turned off like the rares: right-click the button, map filter, settings or `/gp zettel off`
- **Buff reminder**: the campfire is recognised by the German buff name too, "Well Fed" in quotes is found, a click puts the campfire right next to you
- **Guild bank log**: now reads the log in WoW Forever when you open the guild bank (one tab after another); empty answers no longer overwrite anything
- **Plan**: the buttons at the top fit into the window ("Open dungeons" stuck out)

## 2.39.0

**Deutsch**
- **Messenger**: Nachrichten an Gildenmitglieder mit GuildPride – auch, wenn sie offline sind. Andere Mitglieder heben die Nachricht bis zur Zustellung auf (bis 14 Tage), du siehst „zugestellt“. Geht an den Main, also an alle Charaktere. Fenster mit Unterhaltungen und Verlauf, in der Größe ziehbar; Sprechblase oben im Gildenfenster und Zahl am Minimap-Knopf bei Ungelesenem. `/gp nachrichten`, `/gp nachricht Name Text`
- **Flüstern im Messenger (wie WIM)**: Wer dich anflüstert, bekommt eine Unterhaltung und das Fenster geht auf; auch beim eigenen Flüstern (`/w`, R, Namensmenü). Antworten im Fenster sind normales Flüstern, Blizzards Chat bleibt unverändert. Einstellbar: im Kampf, nur Gilde/Freunde/Gruppe, eigenes Flüstern
- **Willkommensfenster** für neue Mitglieder: Nachricht des Tages, Gildeninfo, Discord- und Community-Link der Gilde, Frage an die Offiziere (`/gp willkommen`)
- **Fragen neuer Mitglieder**: gehen über den Messenger an alle Offiziere (auch offline); Verwaltung › „Fragen neuer Mitglieder“ zeigt offen/beantwortet, Antworten im Messenger
- **Links der Gilde**: Offiziere tragen unter Verwaltung den eigenen Discord- und Community-Link ein; gilt für alle Mitglieder, im Willkommensfenster und im Begrüßungstext als `{discord}` und `{community}`
- **Buff-Food- und Erholungs-Erinnerung**: läuft „Satt“ aus, zeigt ein kleines Fenster das beste Essen für deine Klasse aus deinen Taschen – ein Klick isst es. Beim Leveln genauso für Schlafsack und Lagerfeuer, wenn die Erholung ausläuft (`/gp buff`, `/gp rast`)
- **Offene Dungeons** (unter „Planen“): wer in der Gilde welchen Dungeon oder Raid noch braucht; Klick lädt alle ein, die online sind. Die Gruppensuche schlägt passende Mitspieler vor („Passend online“)
- **Auktionshaus**: Briefkasten fasst Verkäufe zusammen („3 verkauft, 34g nach Gebühr · 1 abgelaufen“); Goldmünze in den Taschen, wenn ein Preis gerade 25 % über dem Schnitt liegt
- **Gildenbank-Verlauf** lesbar mit Namensfilter und Wochensumme (`/gp bank`, wo es eine Gildenbank gibt)
- **Abwesenheit**: abgemeldete Mitglieder zeigen „abgemeldet bis …“ statt roter Offline-Zeit
- **Abfahrten**: Ankunftszeit am Ziel („Ankunft ~14:32“)
- **Einstellungen sichern**: `/gp export` und `/gp import` für anderen PC oder Twink
- Preistausch sparsamer: Antworten schicken nur die Tage, die fehlen

**English**
- **Messenger**: messages to guild members with GuildPride – even when they are offline. Other members keep the message until delivery (up to 14 days), you see "delivered". Goes to the main, so all their characters get it. Window with conversations and history, resizable; speech bubble at the top of the guild window and a count on the minimap button for unread messages. `/gp messages`, `/gp message name text`
- **Whispers in the messenger (like WIM)**: whoever whispers you gets a conversation and the window opens; also for your own whispers (`/w`, R, name menu). Replies in the window are normal whispers, Blizzard's chat stays unchanged. Options: in combat, only guild/friends/group, own whispers
- **Welcome window** for new members: message of the day, guild info, the guild's Discord and community link, question to the officers (`/gp welcome`)
- **Questions from new members**: go to all officers through the messenger (even offline); Management › "Questions from new members" shows open/answered, reply in the messenger
- **Guild links**: officers enter the guild's own Discord and community link under Management; applies to all members, in the welcome window and in the greeting text as `{discord}` and `{community}`
- **Buff food and rest reminder**: when "Well Fed" runs out, a small window shows the best food for your class from your bags – one click eats it. While levelling the same for sleeping bag and campfire when the rest bonus runs out (`/gp buff`, `/gp rest`)
- **Open dungeons** (under "Plan"): who in the guild still needs which dungeon or raid; a click invites everyone online. The group finder suggests fitting players ("Online and fitting")
- **Auction house**: the mailbox sums up sales ("3 sold, 34g after fee · 1 expired"); gold coin in your bags when a price is currently 25 % above average
- **Guild bank log** readable with name filter and weekly totals (`/gp bank`, where there is a guild bank)
- **Absence**: members who reported absence show "away until …" instead of a red offline time
- **Departures**: arrival time at the destination ("arrives ~14:32")
- **Back up settings**: `/gp export` and `/gp import` for another PC or character
- Leaner price exchange: answers only send the days that are missing

## 2.38.0

**Deutsch**
- **Auktionshaus-Tooltip mit eigenem Abschnitt**: GuildPride steht jetzt unter einer eigenen Überschrift, auch wenn Auctionator oder ein anderes Preis-Addon aktiv ist
- **Preisverlauf im Tooltip**: „Verlauf (N Tage): Ø · Tief · Hoch“ aus bis zu 30 Tagen. Die Tagespreise werden mit anderen GuildPride-Spielern geteilt, so gibt es auch einen Verlauf für Gegenstände, die du nie gesucht hast
- **Mehr im Tooltip**: wie viele Spieler den Preis gemeldet haben, Wochentrend (teurer/günstiger), Händlerpreis mit Hinweis „lieber beim Händler verkaufen“ und bei hergestellten Gegenständen Zutatenkosten und Gewinn (Berufsfenster einmal öffnen)
- Jede Tooltip-Zeile lässt sich in den Einstellungen (Auktionshaus) einzeln abschalten
- **Gruppensuche**: Rollen-Symbole für Tank, Heiler und Schaden, auch auf den „Fehlt noch“-Knöpfen
- **Übersicht › Diese Woche**: „Gilde unterwegs“ zeigt, welche Mitglieder gerade in welchem Dungeon oder Raid sind
- **Blockliste und Notizen**: gesperrte Spieler bekommen ein rotes X vor dem Namen, Spieler mit Notiz ein Zettel-Symbol
- `/gp diag` zeigt jetzt auch andere geladene Addons und bekannte Überschneidungen

**English**
- **Auction house tooltip with its own section**: GuildPride now has its own heading, also when Auctionator or another price addon is active
- **Price history in the tooltip**: "History (N days): avg · low · high" from up to 30 days. Daily prices are shared with other GuildPride players, so there is a history even for items you never searched
- **More in the tooltip**: how many players reported the price, weekly trend (pricier/cheaper), vendor price with a "better sell to a vendor" hint and, for crafted items, reagent cost and profit (open the profession window once)
- Every tooltip line can be switched off on its own in the settings (Auction house)
- **Group finder**: role icons for tank, healer and damage, also on the "still missing" buttons
- **Overview › This week**: "Guild out and about" shows which members are in which dungeon or raid right now
- **Block list and notes**: blocked players get a red X before their name, players with a note a note icon
- `/gp diag` now also lists other loaded addons and known overlaps

## 2.37.1

**Deutsch**
- **Behoben**: Chat-Nachrichten (Gilde, Flüstern, Gruppe) kamen bei manchen Spielern nicht an

**English**
- **Fixed**: chat messages (guild, whisper, group) did not reach some players

## 2.37.0

**Deutsch**
- **Blockliste**: Spieler, die nicht in die Gilde eingeladen werden sollen (Verwaltung › „Blockliste …“, `/gp blockliste`, `/gp block Name Grund`). Gilt für die ganze Gilde, nur Offiziere ändern sie. Einladen über GuildPride lehnt gesperrte Spieler ab, Blizzards Einladefenster zeigt beim Eintippen eine Warnung, und tritt ein gesperrter Spieler doch bei, werden Offiziere gewarnt
- **Notizen zu Spielern**: `/gp notiz Name Text` – die Notiz steht im Tooltip des Spielers, nur für dich
- **Abfahrten im Minimap-Tooltip**: gemessene Abfahrten in der Nähe (Schiffe, Zeppeline, Tiefenbahn) stehen im Tooltip des GuildPride-Knopfs
- **Preisalarm-Übersicht**: `/gp preis` zeigt alle Alarme mit dem zuletzt bekannten Preis; ein grüner Haken heißt: gerade günstiger als dein Alarm
- **Tiefenbahn**: eigenes Lokomotiven-Symbol und passende Texte („steht am Bahnsteig“, „fährt ab“) statt Schiffs-Wörtern
- „Schiffs-Zähler“ heißt jetzt **Abfahrten**, weil auch Zeppeline und die Bahn dazugehören

**English**
- **Block list**: players who must not be invited to the guild (Management › "Block list …", `/gp blocklist`, `/gp block name reason`). Applies to the whole guild, only officers change it. Inviting through GuildPride refuses blocked players, Blizzard's invite window shows a warning while typing, and officers are warned if a blocked player joins anyway
- **Notes on players**: `/gp note name text` – the note shows in the player's tooltip, only for you
- **Departures in the minimap tooltip**: measured departures nearby (ships, zeppelins, Deeprun Tram) show in the GuildPride button's tooltip
- **Price alert overview**: `/gp price` lists all alerts with the last known price; a green check means: currently below your alert
- **Deeprun Tram**: its own locomotive icon and fitting texts ("at the platform", "departs") instead of ship words
- "Ship timer" is now called **Departures**, since zeppelins and the tram belong to it too

## 2.36.0

**Deutsch**
- **Preisalarm aus dem Chat**: `/gp preis <Gegenstand> <Preis>` legt einen Preisalarm fürs Auktionshaus an, ohne dessen Fenster zu öffnen (z. B. `/gp preis Schwarzer Lotus 1g 50s`). Gegenstand per Shift-Klick, Item-ID oder Name; `/gp preis <Gegenstand> aus` entfernt ihn, `/gp preis` zeigt alle
- **Preisalarm mit geteilten Preisen**: Sieht ein anderer GuildPride-Spieler den Gegenstand unter deinem Wunschpreis, meldet sich der Alarm auch, wenn du nicht am Auktionshaus bist
- **Tiefenbahn-Erinnerung** kommt 15 Sekunden vor der Abfahrt statt 1 Minute – die Bahn fährt etwa alle 70 Sekunden

**English**
- **Price alert from the chat**: `/gp price <item> <price>` adds an auction house price alert without opening its window (e.g. `/gp price Black Lotus 1g 50s`). Item by Shift-click, item ID or name; `/gp price <item> off` removes it, `/gp price` lists all
- **Price alert with shared prices**: When another GuildPride player sees the item below your price, the alert also fires while you are away from the auction house
- **Deeprun Tram reminder** comes 15 seconds before departure instead of 1 minute – the tram runs about every 70 seconds

## 2.35.0

**Deutsch**
- **Community-Knopf für die Horde**: Horde-Spieler (EU, Server „Normal“) bekommen jetzt den Einladungslink der Horden-Community, Allianz-Spieler weiter ihren
- **Alarm auch für GuildPride-Einträge**: Trägt sich ein Gilden- oder Server-Spieler für einen Dungeon ein, den du im Dungeon-Filter angehakt hast, kommen Ton und Chatzeile
- **Schiffe: beide Zeiten**: Ist die Zeit unsicher, steht die zweite gemeldete Abfahrt gleich dabei („unsicher – oder ab in 3:10“)

**English**
- **Community button for the Horde**: Horde players (EU, "Normal" server) now get the Horde community's invite link, Alliance players keep theirs
- **Alert for GuildPride entries too**: When a guild or server player signs up for a dungeon ticked in your dungeon filter, you get a sound and a chat line
- **Ships: both times**: When the time is uncertain, the other reported departure is shown right away ("uncertain – or departs in 3:10")

## 2.34.0

**Deutsch**
- **Alarm bei passender Gruppe**: Sind im Dungeon-Filter Dungeons angehakt, melden sich neue passende Gruppen aus dem Dungeonbrowser mit Ton und Chatzeile. Abschaltbar im Filter-Fenster („Ton bei neuen passenden Gruppen“)
- **Schiffszeiten ehrlicher**: Hat kürzlich jemand eine andere Zeit gemeldet (z. B. von einem anderen Layer), steht „unsicher – andere Zeiten gemeldet“ statt einer scheinbar sicheren Zeit. Deine eigene Messung gilt weiter zuerst
- **Meilensteine filtern**: Leiste über der Liste mit Alle, Stufe, Erfolge, Bosse und Beitritte, dazu eine Suche nach Spielernamen
- **Update-Hinweis** kommt jetzt auch, wenn Spieler auf dem Server (nicht nur in der Gilde) eine neuere GuildPride-Version haben

**English**
- **Alert for matching groups**: With dungeons ticked in the dungeon filter, new matching Dungeon Finder groups announce themselves with a sound and a chat line. Can be turned off in the filter window ("Sound for new matching groups")
- **More honest ship times**: If someone recently reported a different time (e.g. from another layer), it says "uncertain – other times reported" instead of a seemingly certain time. Your own measurement still comes first
- **Filter milestones**: bar above the list with All, Level, Achievements, Bosses and Joins, plus a player name search
- **Update notice** now also appears when players on the server (not only in the guild) have a newer GuildPride version

## 2.33.1

**Deutsch**
- Kleine Verbesserungen und Aufräumarbeiten

**English**
- Small improvements and clean-up

## 2.33.0

**Deutsch**
- **Mehr Meilensteine**: GuildPride behält jetzt bis zu 500 statt 100 Einträge. Beim Öffnen der Meilensteine werden auch ältere Einträge bei anderen Mitgliedern nachgefragt, so füllt sich der Verlauf nach und nach wieder auf
- **Community-Knopf** verschwindet, sobald du in der Community bist
- **Dungeon-Filter** gilt jetzt auch für Einträge von GuildPride-Spielern mit Dungeon; Einträge ohne Dungeon (z. B. Quest-Hilfe) bleiben sichtbar
- **/gp diag** zeigt einen Diagnose-Bericht zum Kopieren (Realm, Gilde, Dungeonbrowser, Community, gespeicherte Daten) – hilft bei Blizzard-Änderungen

**English**
- **More milestones**: GuildPride now keeps up to 500 instead of 100 entries. Opening Milestones also asks other members for older entries, so the history fills up again over time
- **Community button** disappears once you are in the community
- **Dungeon filter** now also applies to GuildPride entries with a dungeon; entries without a dungeon (e.g. quest help) stay visible
- **/gp diag** shows a diagnostics report to copy (realm, guild, Dungeon Finder, community, saved data) – helps with Blizzard changes

## 2.32.0

**Deutsch**
- **Daten nach Blizzards Hotfix zurück**: Seit dem 20.11.2026 liefert Forever keinen Realm-Namen mehr. Meilensteine, Events und andere Gildendaten, Auktionshauspreise und Schiffszeiten landeten dadurch unter einem leeren Realm und die alten Daten schienen weg. GuildPride merkt sich jetzt den Realm und führt alte und neue Daten zusammen
- **Gruppensuche aufgeräumt**: oben dein Eintrag (Quest/Dungeon, fehlende Rollen, Anmelden/Abmelden mit Status), unter einer Trennlinie die Liste mit Gilde/Server/Alle, Filter, Browser durchsuchen und Aktualisieren. Die Gruppensuche hat wieder einen eigenen Menüpunkt, die Berufe sind dafür unter „Planen“
- **Dungeon-Filter**: Unter „Filter“ einen oder mehrere Dungeons anhaken – dann stehen nur deren Gruppen aus dem Dungeonbrowser in der Liste
- **Browser durchsuchen** öffnet Blizzards Dungeonbrowser selbst, wenn dort noch keine Kategorie gewählt ist; nach einmal „Dungeons“ sucht der Knopf bis zum Ausloggen direkt
- **Aktualisieren** statt Dungeonbrowser-Knopf: fragt die Einträge von Gilde und Server neu ab
- **Community-Knopf**: Blizzard erlaubt Addons keinen direkten Beitritt. Der Knopf zeigt jetzt den Einladungslink zum Kopieren mit kurzer Anleitung für „Gilde & Communitys“ › Community beitreten

**English**
- **Data back after Blizzard's hotfix**: Since 2026-11-20 Forever no longer reports the realm name. Milestones, events and other guild data, auction prices and ship times were saved under an empty realm and the old data seemed gone. GuildPride now remembers the realm and merges old and new data
- **Group finder tidied up**: your entry at the top (quest/dungeon, missing roles, sign up/off with status), below a divider the list with Guild/Server/All, Filter, Search Dungeon Finder and Refresh. The group finder has its own menu entry again, professions moved under "Plan"
- **Dungeon filter**: Tick one or more dungeons under "Filter" – only their Dungeon Finder groups show in the list
- **Search Dungeon Finder** opens Blizzard's Dungeon Finder itself when no category is picked there; after picking "Dungeons" once the button searches directly until you log out
- **Refresh** replaces the Dungeon Finder button: asks guild and server for their entries again
- **Community button**: Blizzard does not let addons join directly. The button now shows the invite link to copy with short steps for "Guild & Communities" › Join Community

## 2.31.0

**Deutsch**
- **Community-Knopf**: Im Gildenfenster steht links neben dem Discord-Logo ein Community-Knopf. Ein Klick tritt der Ingame-Community direkt bei (nur EU, Allianz, Server „Normal“)
- **Schiffszeiten ohne Layer**: Seit Blizzards Hotfix vom 20.11.2026 lassen sich Layer nicht mehr erkennen. Die Fenster an den Anlegern zeigen deshalb nur noch Abfahrt, Ankunft und nächste Fahrt – deine eigene Messung zuerst, sonst die Zeit, die die meisten gemessen haben. Gespeichert wird bei dir
- **Tiefenbahn**: Der Zähler läuft jetzt auch an den Bahnsteigen der Tiefenbahn zwischen Sturmwind und Eisenschmiede
- **Layer-Funktionen entfernt**: Layer-Anzeige, Layer-Wechsel und der „Zum Layer“-Knopf bei Rare-Alarmen sind weg, weil Blizzard den Layer nicht mehr verrät

**English**
- **Community button**: The guild window has a community button left of the Discord logo. One click joins the in-game community directly (EU, Alliance, "Normal" server only)
- **Ship times without layers**: Since Blizzard's hotfix of 2026-11-20 layers can no longer be detected. The dock windows now only show departure, arrival and next trip – your own measurement first, otherwise the time most players measured. Times are stored on your side
- **Deeprun Tram**: The timer now also runs on the Deeprun Tram platforms between Stormwind and Ironforge
- **Layer features removed**: Layer display, layer switching and the "To layer" button on rare alerts are gone, because Blizzard no longer reveals the layer

## 2.30.2

**Deutsch**
- **Gezielter Layer-Wechsel landet auf dem richtigen Layer**: Helfer prüfen ihren Layer vor Angebot und Einladung neu (nur wer ihn in der letzten Minute an einer Kreatur gesehen hat, hilft). Ist der Helfer nicht mehr auf dem angebotenen Layer, sagt er ab und der nächste Helfer kommt dran
- Beim gezielten Wechsel zählt der Wunsch-Layer; landet man trotzdem woanders, sagt GuildPride das deutlich („Gelandet auf Layer 12 statt 20“)
- Die Layer-Liste zeigt keine veralteten Zahlen mehr: Wer seit 5 Minuten keine Kreatur gesehen hat, meldet „?“

**English**
- **Targeted layer switch lands on the right layer**: helpers re-check their layer before offering and inviting (only those who saw it on a creature within the last minute help). If the helper is no longer on the offered layer, they decline and the next helper takes over
- For a targeted switch the wanted layer counts; if you still land elsewhere, GuildPride says so clearly ("landed on layer 12 instead of 20")
- The layer list no longer shows outdated numbers: anyone who has not seen a creature for 5 minutes reports "?"

## 2.30.1

**Deutsch**
- **Layer wechseln geht schneller**: Anfrage, Angebot und Einladung werden sofort verschickt statt im 2-Sekunden-Takt, der Helfer wird gleich nach dem ersten Angebot gewählt, und nach dem Wechsel geht es ohne Wartezeit aus der Gruppe
- **Layer-Wechsel wird geprüft**: Die Gruppe wird erst verlassen, wenn der neue Layer sicher erkannt ist (zwei Kreaturen oder eine über 1,5 s). Danach wird 10 s nachgeprüft, ob der Layer hält – erst dann gibt es Dank und Zähler, sonst kommt der Hinweis „hat nicht gehalten“

**English**
- **Faster layer switching**: request, offer and invite are sent right away instead of every 2 seconds, the helper is picked right after the first offer, and you leave the group without delay after the switch
- **Layer switch is verified**: the group is only left once the new layer is clearly detected (two creatures or one for 1.5 s). Afterwards it checks for 10 s that the layer holds – only then are thanks and counter updated, otherwise you get a "did not hold" notice

## 2.30.0

**Deutsch**
- **Einheitliches Design**: Alle Fenster, die GuildPride öffnet (Auktionshaus, Berufe-Einkaufsliste, Flug- und Reisefenster, Rare-Liste, Einladungen, Mitglieder, DKP, Raid, Termine, Umfragen, Sicherung, Kopieren und Einführung), haben jetzt dasselbe dunkle Design mit goldenem Rand

**English**
- **Unified design**: Every window GuildPride opens (auction house, profession shopping list, flight and travel windows, rare list, invites, members, DKP, raid, events, polls, backup, copy and intro) now shares the same dark look with a golden border

## 2.29.0

**Deutsch**
- **Abwesenheiten**: Mitglieder melden sich in der Übersicht mit **Abwesenheit melden …** (oder `/gp abwesend`) von Tag x bis Tag y ab, auf Wunsch mit Grund. Eigene Abmeldungen lassen sich wieder entfernen
- **Liste für die Gildenleitung**: Gildenleitung und Offiziere sehen unter Verwaltung › **Abwesenheitsliste …** (oder `/gp abwesenheiten`), wer von wann bis wann nicht da ist – mit „abwesend“, „in x Tagen“ und dem Grund. Neue Abmeldungen kommen als Hinweis im Chat, wer heute fehlt, steht in der Übersicht
- **Farben der Namensplaketten**: Die Namensplaketten über den Köpfen anderer Spieler lassen sich nach Wunsch einfärben – eine Farbe für alle Gildenmitglieder, eine eigene Farbe je Spieler (Ziel oder Suche) und auf Wunsch auch der Lebensbalken. Die Farben siehst nur du. Einstellungen › Namensplaketten › **Farben …** oder `/gp farben`

**English**
- **Absences**: members report an absence from day x to day y in the overview with **Report absence …** (or `/gp away`), optionally with a reason. Your own entries can be removed again
- **List for officers**: the guild master and officers see under Management › **Absence list …** (or `/gp absences`) who is away from when to when – with "away", "in x days" and the reason. New absences show as a chat notice, and who is away today appears in the overview
- **Nameplate colours**: colour the nameplates above other players' heads however you like – one colour for all guild members, an own colour per player (target or search) and optionally the health bar too. Only you see your colours. Settings › Nameplates › **Colours …** or `/gp nameplates`

## 2.28.1

**Deutsch**
- **Blizzard-Optionen**: Die Seite GuildPride unter Optionen › AddOns ragte über das Fenster hinaus. Die Schalter stehen jetzt in einem Bereich mit Bildlaufleiste

**English**
- **Blizzard options**: the GuildPride page under Options › AddOns ran past the window. The switches now sit in a scrollable area

## 2.28.0

**Deutsch**
- **Mehrere Werbetexte**: Unter Verwaltung › Werbung lassen sich bis zu 10 Werbetexte speichern und mit **<** und **>** wechseln, dazu **Neuer Text** und **Text löschen**. **In den Chat legen** nimmt den gewählten Text; der bisherige Text bleibt als Text 1 erhalten
- **Flugzeiten werden gespeichert**: Die Landung am Ziel wurde auf WoW Forever nicht erkannt, darum blieb überall „ca.“ stehen. Jetzt wird jede geflogene Strecke gemessen und gemerkt, und die gemessene Zeit gilt auch für den Rückflug

**English**
- **Several recruiting texts**: under Management › Recruiting you can store up to 10 recruiting texts and switch with **<** and **>**, plus **New text** and **Delete text**. **Put in chat** uses the chosen text; your previous text stays as text 1
- **Flight times are saved**: landing at the destination was not detected on WoW Forever, so "~" stayed everywhere. Every route you fly is now measured and remembered, and the measured time also counts for the return flight

## 2.27.1

**Deutsch**
- **Berufsfenster**: Die GuildPride-Leiste (AH: Zutaten, Zur Einkaufsliste, Kosten und Gewinn) steht jetzt mittig im rechten Bereich, unten direkt über dem Häkchen unter dem Rezept. Kosten und Gewinn bleiben in einer Zeile und werden bei Bedarf kleiner, damit sie hineinpassen

**English**
- **Profession window**: the GuildPride bar (AH: reagents, To shopping list, cost and profit) now sits centred in the right-hand section, at the bottom just above the checkbox below the recipe. Cost and profit stay on one line and shrink when needed so they fit

## 2.27.0

**Deutsch**
- **Flugzeiten**: Am Flugmeister steht im Tooltip jedes Ziels, wie lange der Flug dauert – geschätzt wie bei Polestar (**ca.**), selbst geflogene Strecken mit der gemessenen Zeit in Gold. Jeder eigene Flug wird gestoppt und gemerkt
- **Flug-Zähler**: Während des Flugs zeigt ein verschiebbares Fenster Ziel, Restzeit bis zur Landung und einen Balken. Beides lässt sich in den Einstellungen (Reisen) abschalten
- **Schwarzes Brett für bestimmte Ränge**: Beim Aushang (Reiter Verwaltung) wählst du per Häkchen, welche Ränge ihn sehen. Alle angekreuzt = für alle
- **Item-ID im Tooltip**: neuer Schalter in den Einstellungen (Allgemein), standardmäßig aus
- **Auktionshaus – Stufenbereich**: In der Suche lässt sich die Stufe von – bis eintragen; leer = ohne Grenze
- **Berufsfenster**: Kosten und Gewinn stehen jetzt unter den Knöpfen „AH: Zutaten“ und „Zur Einkaufsliste“
- **Wunschliste**: Umschalt+Klick auf ein Item fügt es ins Feld ein, ohne vorher hineinzuklicken

**English**
- **Flight times**: at the flight master each destination's tooltip shows how long the flight takes – estimated like Polestar (**~**), routes you have flown with the measured time in gold. Every flight of yours is timed and remembered
- **Flight timer**: while flying, a movable window shows destination, time left until landing and a bar. Both can be switched off in the settings (Travel)
- **Bulletin board for chosen ranks**: when posting (Manage tab) tick which ranks see it. All ticked = everyone
- **Item ID in the tooltip**: new switch in the settings (General), off by default
- **Auction house – level range**: the search takes a level from – to; empty = no limit
- **Profession window**: cost and profit now sit below the "AH: reagents" and "To shopping list" buttons
- **Wish list**: shift-click on an item puts it into the field without clicking into it first

## 2.26.1

**Deutsch**
- **Gildenfenster (J)**: J öffnet immer genau ein Fenster – je nach Einstellung **Dieses Fenster statt Blizzard-Gildenfenster** GuildPride oder Blizzard. Vorher blieb Blizzards Fenster nach dem Abschalten unsichtbar, beim ersten J nach dem Einloggen gingen beide auf, und ein offenes GuildPride-Fenster blieb neben Blizzards stehen
- **Auktionshaus – Komplett-Scan**: nur alle 15 Minuten, auch nach /reload und für alle Charaktere; Scans von Auctionator zählen mit. Der Knopf bleibt bis dahin aus und zeigt die Wartezeit
- **Auktionshaus – weniger Ruckeln**: große Scan-Listen werden in kleineren Stücken gelesen und gespeichert und nicht mehr alle 30 Sekunden neu gelesen

**English**
- **Guild window (J)**: J always opens exactly one window – GuildPride or Blizzard, depending on **Use this window instead of Blizzard's guild window**. Before, Blizzard's window stayed invisible after switching off, both opened on the first J after login, and an open GuildPride window stayed next to Blizzard's
- **Auction house – full scan**: only every 15 minutes, even after /reload and across all characters; Auctionator scans count too. The button stays disabled until then and shows the wait
- **Auction house – less stutter**: large scan lists are read and saved in smaller chunks and no longer re-read every 30 seconds

## 2.26.0

**Deutsch**
- **Dungeons und Raids bei Gildenevents**: Im Fenster **Neues Event** (Reiter Planen) gibt es bei **Art** je einen Knopf für Dungeon und Raid. Die Liste enthält alle Dungeons und Raids von WoW Forever mit Stufe und Spielerzahl; der Name wird als Titel übernommen. Die Event-Liste zeigt eine eigene Spalte (z. B. **Raid · 40**), die Aufstellung richtet sich nach der Gruppengröße, und an Discord geht die Auswahl mit, damit der Bot die passende Gruppe anlegt
- **Teilen ohne Ausnahme**: Schiffs- und Zeppelinzeiten, Rares und Auktionshauspreise werden immer mit allen GuildPride-Spielern geteilt – auch wenn die **Serverweite Gruppensuche** aus ist. Der Schalter gilt nur noch für Gruppensuche und Layer-Wechsel. Die Schalter „Schiffs-Fahrpläne teilen“ und „Rares teilen“ sind entfernt
- **Schiffs-Zähler – Bestätigungen**: Haben mehrere Spieler dieselbe Zeit gemessen, steht **3× bestätigt** dabei; eine einzelne abweichende Meldung verdrängt so eine Zeit nicht mehr
- **Schiffs-Zähler – Erinnerung**: Uhr-Symbol an einer Verbindung anklicken – 1 Minute vor der Abfahrt kommen Raid-Warnung und Ton, auch wenn du nicht mehr am Anleger bist
- **Schiffs-Zähler – Layer automatisch**: Der Layer wird jetzt auch über Händler, Flugmeister, Quest-NPCs, das weiche Ziel, Namensplaketten und die Ziele der Gruppe erkannt
- **Schiffs-Zähler – nach dem Reset**: Gibt es diese Woche noch keine Messung, steht die Zeit der letzten Woche als **vermutet** da, bis jemand neu misst
- **Versuch**: Aus den Kreaturen erkennt GuildPride, wann ein Layer gestartet ist. Passt das bei zwei gemessenen Layern zusammen, gibt es auch für Layer ohne Messung eine Zeit (**geschätzt für deinen Layer**)

**English**
- **Dungeons and raids for guild events**: the **New event** window (Plan tab) has a button each for dungeon and raid under **Type**. The list holds every WoW Forever dungeon and raid with level and player count; the name becomes the title. The event list shows its own column (e.g. **Raid · 40**), the lineup follows the group size, and the choice is sent to Discord so the bot creates the matching group
- **Sharing without exception**: ship and zeppelin times, rares and auction house prices are always shared with all GuildPride players – even with the **Server-wide group finder** off. That switch now only covers the group finder and layer switching. The "share ship timetables" and "share rares" switches are removed
- **Ship timer – confirmations**: when several players measured the same time it shows **confirmed 3×**; a single differing report no longer replaces such a time
- **Ship timer – reminder**: click the clock icon on a connection – 1 minute before departure you get a raid warning and a sound, even if you left the dock
- **Ship timer – automatic layer**: your layer is now also detected from vendors, flight masters, quest NPCs, the soft target, nameplates and your group's targets
- **Ship timer – after the reset**: if nobody has measured this week yet, last week's time shows as **guessed** until someone measures again
- **Experiment**: GuildPride reads from creatures when a layer started. If that matches on two measured layers, layers without a measurement get a time too (**estimated for your layer**)

## 2.25.0

**Deutsch**
- **Schiffs-Zähler je Layer**: Jeder Layer fährt seine Schiffe und Zeppeline versetzt. Messungen merken sich jetzt den Layer (am Abfahrts- und Ziel-Steg), und das Fenster am Anleger zeigt die Zeiten **deines** Layers – wechselst du den Layer, wechselt die Anzeige mit
- **Mit allen GuildPride-Spielern geteilt**: Eigene Messungen gehen außer an die Gilde auch an alle im serverweiten GuildPride-Kanal. Fehlt am Anleger eine Messung für deinen Layer, fragt GuildPride die anderen selbst (nur mit **Serverweite Gruppensuche** an)
- Messungen gelten jetzt bis zur wöchentlichen Wartung statt 6 Stunden; das Fenster zeigt, wie alt sie sind und ob sie von deinem Layer stammen (**dein Layer**, **Layer ?**, **evtl. anderer Layer**)
- Tipp im Fenster: eine Kreatur anvisieren, damit GuildPride deinen Layer erkennt

**English**
- **Ship timer per layer**: every layer runs its ships and zeppelins offset. Measurements now remember the layer (at the departure and arrival dock), and the dock window shows the times of **your** layer – switch layers and the display follows
- **Shared with all GuildPride players**: your measurements go to your guild and to everyone in the server-wide GuildPride channel. If the dock has no measurement for your layer, GuildPride asks the others by itself (only with **Server-wide group finder** on)
- Measurements now last until the weekly maintenance instead of 6 hours; the window shows how old they are and whether they are from your layer (**your layer**, **layer ?**, **maybe other layer**)
- Tip in the window: target a creature so GuildPride detects your layer

## 2.24.1

**Deutsch**
- Rechtsklick auf einen Spieler: Der Eintrag **In Gilde einladen** ist entfernt – WoW Forever blockiert Einladungen aus diesem Menü. Zum Einladen den Knopf **Einladen** im Gildenfenster nehmen (öffnet Blizzards Einladedialog) oder `/ginvite Vor Nachname` im Chat

**English**
- Right-clicking a player: the **Invite to guild** entry is removed – WoW Forever blocks invites from this menu. To invite, use the **Invite** button in the guild window (opens Blizzard's invite dialog) or type `/ginvite First Last` in chat

## 2.24.0

**Deutsch**
- **Gildeneinladung auf WoW Forever repariert**: Ein Klick auf **Einladen** (unten rechts neben dem Chat) bzw. **In Gilde einladen** (Mitgliederliste) öffnet Blizzards normalen Einladedialog – dort den Namen eintippen und annehmen. Vorher meldete das Spiel „nur für Blizzard-Oberfläche“
- Ursache war, dass GuildPride Blizzards Gildenfenster beim Drücken von **J** selbst geschlossen hat. Jetzt wird es nur unsichtbar gemacht – öffnen und schließen tut es weiter nur das Spiel
- Rechtsklick auf einen Spieler › **In Gilde einladen** und `/gp einladen Name` zeigen ein kleines Fenster mit dem Namen; dessen Knopf öffnet Blizzards Einladedialog
- Neu: Einstellungen › Allgemein › **Oben das Gildenwappen statt des Fraktionslogos zeigen**

**English**
- **Guild invites on WoW Forever fixed**: clicking **Invite** (bottom right next to the chat) or **Invite to guild** (member list) opens Blizzard's normal invite dialog – type the name there and accept. Before, the game said "only available to the Blizzard UI"
- The cause was that GuildPride closed Blizzard's guild window itself when pressing **J**. Now it is only made invisible – only the game opens and closes it
- Right-click a player › **Invite to guild** and `/gp einladen Name` show a small window with the name; its button opens Blizzard's invite dialog
- New: Settings › General › **Show the guild emblem instead of the faction logo at the top**

## 2.23.2

**Deutsch**
- Discord: Anmeldungen zu einem Event kommen jetzt auch dann in Discord an, wenn beim Anmelder die Discord-Anbindung aus ist – das Spiel des Event-Erstellers gibt sie nach etwa 30 Sekunden weiter (nur wenn sie nicht schon in Discord steht). Dafür muss beim Ersteller die Discord-Anbindung an sein

**English**
- Discord: event sign-ups now reach Discord even if the signer has the Discord bridge turned off – the event creator's game passes them on after about 30 seconds (only if they are not in Discord yet). The creator needs the Discord bridge turned on

## 2.23.1

**Deutsch**
- Gildenfenster › **Berufe**: Vor den Namen standen Kästchen statt Pfeilen – jetzt Plus- und Minus-Symbole zum Auf- und Zuklappen
- Berufe: Die Berufssymbole stehen jetzt rechts am Zeilenende
- Berufe: **Berufsfenster öffnen** – öffnet das Spiel das Fenster eines Mitspielers nicht, klappt GuildPride stattdessen seine geteilten Rezepte in der Liste auf
- Begrüßung neuer Mitglieder und Discord-Zeilen: Im Kampf kam es zu einer Fehlermeldung („Aktion blockiert“). Der Tastendruck-Helfer von GuildPride pausiert jetzt im Kampf
- Briefkasten: Der Knopf **Twinks** beim Schreiben ist wieder entfernt – GuildPride verändert den Briefkasten nicht mehr

**English**
- Guild window › **Professions**: boxes showed in front of the names instead of arrows – now plus and minus icons to expand and collapse
- Professions: the profession icons now sit at the right end of the row
- Professions: **Open profession window** – if the game does not open another player's window, GuildPride expands their shared recipes in the list instead
- Welcome message for new members and Discord lines: in combat an error ("action blocked") could appear. GuildPride's key-press helper now pauses in combat
- Mailbox: the **Alts** button when writing is removed again – GuildPride no longer changes the mailbox

## 2.23.0

**Deutsch**
- Neu: **Schiffs-Zähler** – stehst du an einem Anleger (Schiff, Zeppelin, Luftschiff), zeigt ein kleines Fenster je Verbindung eine Karte mit Schiffs- bzw. Zeppelin-Symbol und großem Countdown: ob das Schiff gerade **am Steg liegt und wann es ablegt**, wann das **nächste kommt** und wann das danach. Die Zeiten werden gemessen, wenn jemand mitfährt: fahr einmal mit, dann zählt GuildPride für dich – und für deine Gilde, die die Messung automatisch bekommt (gleicher Realm, 6 Stunden gültig). Ungemessen steht dort die mittlere Wartezeit. Fenster verschiebbar, **X** blendet es aus, bis du den Anleger verlässt. Einstellungen › **Reisen**. Fahrpläne und Messverfahren stammen aus **Polestar** (nach Shortest Path Forever von Cillian Berragan, GPL-3) – danke!
- Auktionshaus: Beim Öffnen kommt jetzt standardmäßig wieder **Blizzards Auktionshaus**. Das GuildPride-Fenster erscheint erst, wenn du einmal selbst auf den Knopf **GuildPride** klickst – ab dann merkt es sich deine Wahl, bis du wieder **Blizzard-AH** wählst. Die Zutaten-Suche aus dem Berufsfenster öffnet es nur für dieses eine Mal
- Auktionshaus: **Favoriten** – der Stern an jeder Zeile unter **Suchen** und in der Kaufansicht merkt ein Item als Favorit (auch in Blizzards eigenen Auktionshaus-Favoriten, wenn das Spiel es zulässt)
- Neuer Reiter **Einkaufsliste** (zwischen **Meine Auktionen** und **Aufträge**): links **Favoriten** und deine eigenen Listen (**Neue Liste**, **Umbenennen**, **Liste löschen**; den Namen bestimmst du selbst), rechts die Items der gewählten Liste mit Item-ID und bekanntem Preis. Oben **Item-IDs eintragen** – mehrere mit Komma getrennt, Umschalt+Klick auf ein Item oder ein Wowhead-Link gehen auch. **Suchen** (oder Klick auf die Zeile) öffnet gleich die Kaufansicht des Items, **X** nimmt es aus der Liste
- Neu im **Berufsfenster** (direkt unter den Materialien des Rezepts): **AH: Zutaten** sucht im GuildPride-Auktionshaus nur die Zutaten des gewählten Rezepts – unter **Suchen** stehen dann nur diese Items, jeweils mit „benötigt N“ für die eingestellte Anzahl; fehlt etwas im Auktionshaus, steht es oben. **Zur Einkaufsliste** fragt nach der Anzahl zum Herstellen und der Liste (oder **Neue Liste …**) und trägt die Zutaten mit Menge ein – mehrere verschiedene Rezepte in einer Liste werden zusammengezählt
- Einkaufsliste: Spalte **Menge** je Item (änderbar), Knopf **Alle im AH suchen** zeigt unter **Suchen** nur die Items der Liste mit der benötigten Menge
- **Temporäre Liste** (Knopf im Reiter Einkaufsliste oder im Berufsfenster unter **Zur Einkaufsliste**): für einen Einkauf. Jeder Kauf im GuildPride-Auktionshaus zieht die gekaufte Menge ab, erledigte Items verschwinden – ist alles gekauft, entfernt sich die Liste von selbst. Deine festen Listen bleiben unverändert
- Berufsfenster: unter den Materialien, über den GuildPride-Knöpfen stehen **Kosten der Zutaten**, **Verkaufswert** und **Gewinn** (nach 5 % Gebühr) des gewählten Rezepts – mit den geteilten GuildPride-Preisen. Was du schon in Taschen oder Bank hast, wird bei **AH: Zutaten** abgezogen
- Einkaufsliste: Spalte **Bestand** („hast 5 · noch 7“, grün „genug“), Preis für die noch fehlende Menge und unten **noch zu kaufen, ungefähr …** für die ganze Liste
- **Preisalarm**: Knopf **Alarm** je Zeile der Einkaufsliste – Wunschpreis eingeben (z. B. 1g 50s oder 1,5). Taucht das Item bei einer Suche so billig auf (auch im Blizzard-Fenster oder mit Auctionator), gibt es einen Hinweis mit Ton
- Kaufansicht: **Preisverlauf** der letzten 7 Tage als Balken (tiefster und höchster Preis) und **wer in der Gilde das Item herstellen kann** (aus dem Handwerker-Verzeichnis)
- **Liste kaufen**: zeigt die Items einer Einkaufsliste nacheinander in der Kaufansicht, mit der noch fehlenden Menge; nach jedem Kauf kommt das nächste, **Weiter ›** überspringt
- Einkaufslisten **exportieren** (Text zum Kopieren und Teilen) und **importieren** – GuildPride-Text, Auctionator-Listen oder einfach Item-IDs
- Verkaufen: Items, die du schon einmal eingestellt hattest und die wieder in den Taschen liegen (z. B. unverkauft zurück), sind mit **(zurück)** markiert. **Zurückgekommene einstellen** wählt sie nacheinander mit aktuellem Preisvorschlag
- Neu: Reiter **Aufträge** im Auktionshaus – **Gildenaufträge**: Item-ID (oder Umschalt+Klick) und Menge eingeben, **Auftrag einstellen**. Die ganze Gilde mit GuildPride sieht die Aufträge mit Menge, Auftraggeber, Alter und Status; Hersteller klicken **Annehmen** (und können wieder **Abgeben**), der Auftraggeber bekommt einen Hinweis. Eigene Aufträge **löschen**, **Suchen** zeigt das Item im Auktionshaus. Höchstens 20 eigene Aufträge, sie verfallen nach 14 Tagen. Abgleich wie bei der Wunschliste: jeder sendet nur seine eigenen Aufträge, angenommen wird nur vom Hersteller selbst (nie weitergeleitet)
- Discord: neue und angenommene Gildenaufträge gehen über die Discord-Anbindung an Discord; in der Kaufansicht meldet **Preis an Discord** den aktuellen Preis (mit aktuellem GameBot als Karte)

**English**
- New: **Ship timer** – standing at a dock (boat, zeppelin, airship), a small window shows a card for each connection with a ship or zeppelin icon and a big countdown: whether the ship is **docked and when it leaves**, when the **next one arrives** and the one after. The times are measured when someone rides along: ride once and GuildPride counts for you – and for your guild, which gets the measurement automatically (same realm, valid for 6 hours). Unmeasured, it shows the average wait. The window can be moved, **X** hides it until you leave the dock. Settings › **Travel**. Timetables and the measuring come from **Polestar** (after Shortest Path Forever by Cillian Berragan, GPL-3) – thank you!
- Auction house: opening it now shows **Blizzard's auction house** by default again. The GuildPride window only appears once you click the **GuildPride** button yourself – from then on your choice is remembered until you pick **Blizzard AH** again. The reagent search from the profession window opens it just that one time
- Auction house: **Favorites** – the star on every row under **Search** and in the buy view marks an item as favorite (also in Blizzard's own auction house favorites if the game allows it)
- New **Shopping list** tab (between **My auctions** and **Orders**): on the left **Favorites** and your own lists (**New list**, **Rename**, **Delete list**; you pick the name), on the right the items of the chosen list with item ID and known price. At the top **enter item IDs** – separate several with commas, shift-click on an item or a Wowhead link work too. **Search** (or a click on the row) opens the item's buy view right away, **X** removes it from the list
- New in the **profession window** (right below the recipe's reagents): **AH: reagents** searches the GuildPride auction house for the chosen recipe's reagents only – **Search** then shows only these items, each with "need N" for the chosen amount; anything missing from the auction house is listed at the top. **To shopping list** asks for the amount to craft and the list (or **New list …**) and adds the reagents with quantities – several different recipes in one list are added up
- Shopping list: **Quantity** column per item (editable), the **Search all in the AH** button shows only the list's items under **Search**, with the quantity needed
- **Temporary list** (button in the Shopping list tab or in the profession window under **To shopping list**): for one shopping trip. Every purchase in the GuildPride auction house subtracts the amount bought, finished items disappear – once everything is bought, the list removes itself. Your regular lists stay unchanged
- Profession window: below the reagents, above the GuildPride buttons you see the **reagent cost**, **sale value** and **profit** (after the 5 % cut) of the chosen recipe – using the shared GuildPride prices. What you already have in bags or bank is subtracted for **AH: reagents**
- Shopping list: **Stock** column ("have 5 · need 7", green "enough"), price for the quantity still missing and at the bottom **still to buy, about …** for the whole list
- **Price alert**: **Alert** button on every shopping list row – enter a target price (e.g. 1g 50s or 1.5). If the item shows up that cheap in any search (also in Blizzard's window or with Auctionator), you get a notice with a sound
- Buy view: **price history** of the last 7 days as bars (lowest and highest price) and **who in the guild can craft the item** (from the crafter directory)
- **Buy list**: shows the items of a shopping list one after another in the buy view, with the quantity still missing; after each purchase the next one comes up, **Next ›** skips
- **Export** shopping lists (text to copy and share) and **import** them – GuildPride text, Auctionator lists or simply item IDs
- Sell: items you posted before that are back in your bags (e.g. returned unsold) are marked **(returned)**. **Repost returned items** picks them one after another with the current price suggestion
- New: **Orders** tab in the auction house – **guild orders**: enter an item ID (or shift-click) and a quantity, **Post order**. Everyone in the guild with GuildPride sees the orders with quantity, requester, age and status; crafters click **Accept** (and can **Give back**), the requester gets a notice. **Delete** your own orders, **Search** shows the item in the auction house. At most 20 own orders, they expire after 14 days. Synced like the wishlist: everyone only sends their own orders, only the crafter can accept for themselves (never relayed)
- Discord: new and accepted guild orders go to Discord via the Discord bridge; in the buy view **Price to Discord** posts the current price (shown as a card with the current GameBot)

---
Ältere Versionen / older versions: [docs/CHANGELOG-ALT.md](https://github.com/Rottgar85/GuildPride-Forever/blob/main/docs/CHANGELOG-ALT.md)
