# GuildPride Changelog

## 2.89.0

**Deutsch**
- **Mitgliederliste sortiert nach Stufe richtig:** Die Stufe in der Zeile zählt, auch wenn dort ein Twink steht. Unbekannte Stufen stehen immer ganz unten.
- **Twinks direkt unter dem Main:** Die Twinks stehen immer unter ihrem Main. Der „+N“-Knopf ist weg. Die kompakte Liste neben dem Chat zeigt weiter nur die Mains.
- **Scales, Druide Bär-Tank:** Druiden haben jetzt eine vierte Spezialisierung, den Bär-Tank. Wählen mit `/scales spec 4`.
- **Scales, Werte für Forever:** Rüstung zählt für Tanks deutlich mehr, Expertise für Nahkämpfer. Überleben-Jäger, Feingefühl-Schurke und Heiler-Druide nach den Forever-Rangfolgen angepasst.
- **Scales, Deckel:** Expertise zählt bis 6,5 %, Nahkampf-Treffer bis 8 %, Zauber-Treffer bis 17 %. Darüber bringt ein weiterer Punkt nichts mehr. `/scales debug` zeigt die Gesamtwerte.

**English**
- **Member list sorts levels correctly:** the level shown in the row counts, even when a twink is shown there. Unknown levels always stay at the bottom.
- **Twinks right under their main:** twinks always sit under their main. The "+N" button is gone. The compact list beside the chat still shows only the mains.
- **Scales, druid bear tank:** druids now have a fourth specialization, the bear tank. Choose it with `/scales spec 4`.
- **Scales, weights for Forever:** armor counts much more for tanks, expertise for melee. Survival hunter, subtlety rogue and restoration druid adjusted to the Forever priorities.
- **Scales, caps:** expertise counts up to 6.5 %, melee hit up to 8 %, spell hit up to 17 %. Beyond that one more point adds nothing. `/scales debug` shows the totals.

## 2.88.0

**Deutsch**
- **Rare-Scanner zurück:** `/gp rares` zeigt bekannte Fundorte seltener Gegner und meldet, wenn jemand einen entdeckt.
- **Stufen-Schalter:** Schalter, die ein Wechsel auf eine niedrigere Stufe abgeschaltet hat, kommen beim Wechsel auf eine höhere Stufe wieder an. Das gilt auch, wenn du sie nie selbst gesetzt hattest.
- **Ruhezeit:** `/gp ruhe Von Bis`, Standard 22 bis 7 Uhr. Nachts keine Warntöne und keine Meilenstein-Popups. Schalter „Ruhezeit“, ab Werk aus.
- **Schnellantworten im Messenger:** bis zu vier eigene Texte als Knöpfe über dem Eingabefeld. Ein Klick fügt den Text ein, gesendet wird wie gewohnt. Verwalten mit `/gp antwort`.
- **Messenger, Flüstern löschen:** Knopf „Alle Flüstern löschen“ mit Rückfrage. Gildennachrichten bleiben.
- **Namens-Hinweis:** nennt dich jemand im Gilden-, Offiziers-, Gruppen-, Schlachtzug- oder Instanzchat, gibt es einen Ton und eine Zeile. Schalter, ab Werk aus.
- **Ausnahmen fürs Verkaufen:** `/gp behalten [Gegenstand]` lässt Graues liegen, wenn „Graues verkaufen“ an ist. Die Liste ist ein Fenster; ein Klick nimmt einen Gegenstand wieder heraus.
- **Pausen-Erinnerung:** nach zwei Stunden am Stück eine Zeile im Chat. Abwesend zählt als Pause. Schalter, ab Werk aus.
- **Reittiere und Haustiere:** `/gp reittiere` zeigt, was dir fehlt, mit Quelle, wenn das Spiel eine nennt.
- **Ausrüstungssets:** `/gp set` zeigt deine Sets, `/gp set Name` legt eines an.
- **Wo liegt X?:** Schalter „Gegenstands-Merkliste“, ab Werk aus. Dann findet `/gp wo Name` einen Gegenstand in Taschen und Bank aller deiner Charaktere. Die Daten bleiben auf deinem Rechner.
- **Instanzsperren unter „Heute“:** welche Instanzen gesperrt sind, wie viele Bosse übrig sind und wann der Reset kommt.
- **Taschen aufräumen:** `/gp aufraeumen` sortiert die Taschen, nie im Kampf. Schalter „Taschen aufräumen anbieten“, ab Werk aus, zeigt bei wenig freiem Platz einen Knopf.
- **Bildschirmfoto beim Stufenaufstieg:** Schalter, ab Werk aus, drei Sekunden nach dem Aufstieg.
- **Errungenschaften und Aussehen:** `/gp erfolge` zeigt die Errungenschaften, die dir fehlen. `/gp aussehen` zeigt deinen Stand je Kategorie. Nur wo das Spiel die Listen liefert.

**English**
- **Rare scanner is back:** `/gp rares` shows known spawn points of rare monsters and reports when someone spots one.
- **Tier switches:** switches that a move to a lower tier turned off come back when you move to a higher tier. This also applies if you never set them yourself.
- **Quiet hours:** `/gp ruhe From To`, default 22 to 7 o'clock. No alert sounds and no milestone popups at night. Switch "Ruhezeit" (quiet hours), off by default.
- **Quick replies in the messenger:** up to four of your own texts as buttons above the input box. A click inserts the text; you send it as usual. Manage with `/gp antwort`.
- **Messenger, delete whispers:** button "Alle Flüstern löschen" (delete all whispers) with a confirmation. Guild messages stay.
- **Name alert:** if someone names you in guild, officer, party, raid or instance chat, a sound plays and a line appears. Switch, off by default.
- **Exceptions when selling:** `/gp behalten [item]` leaves grey items alone when "sell grey items" is on. The list is a window; a click removes an item.
- **Break reminder:** after two hours in a row, a line in the chat. Away counts as a break. Switch, off by default.
- **Mounts and pets:** `/gp reittiere` shows what you are missing, with the source when the game gives one.
- **Equipment sets:** `/gp set` lists your sets, `/gp set Name` equips one.
- **Where is X?:** switch "item index", off by default. Then `/gp wo Name` finds an item in the bags and bank of all your characters. The data stays on your computer.
- **Instance lockouts under "Today":** which instances are locked, how many bosses are left and when the reset comes.
- **Tidy bags:** `/gp aufraeumen` sorts the bags, never in combat. The switch "offer to tidy bags", off by default, shows a button when space runs low.
- **Screenshot on level up:** switch, off by default, three seconds after the level up.
- **Achievements and appearances:** `/gp erfolge` lists the achievements you are missing. `/gp aussehen` shows your count per category. Only where the game provides the lists.

## 2.87.0

**Deutsch**
- **Buff-Fenster, Größe:** Die Ecke unten rechts ziehen macht das Fenster größer oder kleiner (60 bis 200 %). Rechtsklick setzt auf 100 % zurück. Die Größe wird gespeichert.
- **Buff-Fenster, fixieren:** Das Schloss neben dem Zahnrad fixiert Lage und Größe. Fixiert lässt sich das Fenster nicht verschieben oder in der Größe ändern.
- **Buff-Fenster, Schalter:** Schlafsack und Lagerfeuer lassen sich getrennt abschalten, im Zahnrad-Menü und unter Einstellungen › Komfort.
- **Buff-Fenster, Einstellungen:** Vorwarnung 1, 2 oder 5 Minuten (Standard 2), Ruhe nach dem Schließen 10, 30 oder 60 Minuten (Standard 30), Deckkraft 40 bis 100 % und „Position zurücksetzen“.
- **Buff-Fenster, Ton und Symbol:** Erscheint das Fenster von selbst, ertönt ein Ton, wenn „Sounds abspielen“ an ist. „Nur ein Symbol“ zeigt statt des Fensters ein kleines Symbol; ein Klick öffnet das Fenster.
- **Buff-Fenster, Befehl:** `/gp rast info` zeigt die neuen Schalter und Werte.
- **Chat:** Blizzards Chatfunktionen werden nicht mehr ersetzt. Nachrichten kommen dadurch wieder vollständig an (Fehler „geschützter Wert“ behoben).
- **Leistung:** Gildenliste, Zettel auf der Minimap und Ziele werden seltener neu berechnet. Das ruckelt weniger.
- **Item-Vergleich:** Die Meldung zur Talentmischung ist jetzt auch auf Englisch übersetzt.

**English**
- **Buff window, size:** drag the bottom-right corner to make the window larger or smaller (60 to 200 %). Right-click resets to 100 %. The size is saved.
- **Buff window, lock:** the padlock next to the gear fixes position and size. A locked window cannot be moved or resized.
- **Buff window, switches:** the sleeping bag and the campfire can be switched off separately, in the gear menu and under Settings › Comfort.
- **Buff window, settings:** warning 1, 2 or 5 minutes (default 2), quiet after closing 10, 30 or 60 minutes (default 30), opacity 40 to 100 % and "Reset position".
- **Buff window, sound and icon:** when the window appears by itself, a sound plays if "Play sounds" is on. "Icon only" shows a small icon instead of the window; a click opens the window.
- **Buff window, command:** `/gp rast info` shows the new switches and values.
- **Chat:** Blizzard's chat functions are no longer replaced. Messages arrive complete again (fixed the "protected value" error).
- **Performance:** the guild list, the notes on the minimap and the goals are recalculated less often. Less stutter.
- **Item comparison:** the talent blend message is now translated into English.

## 2.86.1

**Deutsch**
- **Mitgliederliste:** Die Namen werden nicht mehr abgeschnitten. Die Zone steht rechts daneben und wird gekürzt, wenn sie nicht mehr passt.
- **Breite verstellbar:** Am linken Rand der Mitgliederliste neben dem Chat ziehst du die Breite zwischen 180 und 300 Pixeln. Sie wird gespeichert.

**English**
- **Member list:** names are no longer cut off. The zone sits to the right and is shortened when it no longer fits.
- **Adjustable width:** drag the left edge of the member list next to the chat to set its width between 180 and 300 pixels. It is saved.

## 2.86.0

**Deutsch**
- **Reisezeit zurück:** Der Reisezeit-Rechner (`/gp reise`) ist wieder da. Er vergleicht Flug, Schiff, Zeppelin und Tiefenbahn mit der Wartezeit aus dem Fahrplan, dazu Ruhestein mit Abklingzeit und Fußweg. Der schnellste Weg steht oben, alle Zeiten sind Schätzungen.
- **Schiffe und Zeppelin:** Steht man an einem Anleger oder Bahnsteig, zeigt ein kleines Fenster die nächste Abfahrt je Verbindung. Die Minikarte zeigt im Tooltip die Abfahrten in der Nähe.
- **Flugzeiten:** Die Flugzeit steht am Flugmeister im Tooltip, der Flug-Zähler zeigt die Restzeit bis zur Landung. Dazu die Dungeon-Eingänge im Rechner (`/gp reise onyxia`) und der Knopf „Reisezeit dorthin“ im Dungeon-Reiter.
- **Mitgliederliste:** Bei Online-Mitgliedern steht in der Seitenliste rechts die Zone statt der Stufe; die Stufe bleibt im Tooltip. Ist die Zone geschützt, steht dort die Stufe.
- **Bleibt entfernt:** Questbuch, Levelroute, Rare-Scanner und DKP. Die Schalter für Reisen stehen wieder unter Einstellungen › Komfort.

**English**
- **Travel times are back:** the travel time calculator (`/gp reise`) compares flight, ship, zeppelin and tram with the wait from the timetable, plus hearthstone with its cooldown and walking. The fastest route comes first; all times are estimates.
- **Ships and zeppelins:** at a dock or tram platform a small movable window shows the next departure for each connection. The minimap tooltip lists the departures nearby.
- **Flight times:** the flight time shows on the flight master's tooltip, and the flight counter shows the time left until landing. Also back: dungeon entrances in the calculator (`/gp reise onyxia`) and the "Travel time there" button on the Dungeons tab.
- **Member list:** for online members the side list shows the zone on the right instead of the level; the level stays in the tooltip. If the zone is protected, the level is shown there.
- **Still removed:** quest book, level route, rare scanner and DKP. The travel switches are back under Settings › Comfort.

## 2.85.0

**Deutsch**
- **Nur noch ein Gildenaddon:** Questbuch, Levelroute, Reisezeit mit Schiffs- und Flugzeiten, Rare-Scanner und DKP sind entfernt, dazu die Bieterrunde (sie buchte DKP). Gespeicherte Daten bleiben auf deinem Rechner liegen.
- **Befehle entfallen:** `/gp questbuch`, `/gp questlog`, `/gp questkarte`, `/gp todo`, `/gp route`, `/gp reise`, `/gp abgabe`, `/gp rares`, `/gpr` und `/gp dkp`.
- **Bleibt:** Dungeon-Quests, Quests der Gilde, die Raid-Zusammenfassung, die Ruhestein-Info und das Überspringen des Flugmeister-Dialogs.
- **Wunschliste:** der Hinweis „Gewünscht: …“ bei Beute entfällt; er hing am DKP-Beutelog. Der zugehörige Schalter ist ebenfalls weg.
- **Einstellungen:** die Schalter für Reisen, Questbuch und Rare-Scanner sind entfernt.

**English**
- **Only a guild addon now:** quest book, level route, travel times with ship and flight departures, rare scanner and DKP are removed, along with the bidding round (it spent DKP). Saved data stays on your computer.
- **Commands removed:** `/gp questbuch`, `/gp questlog`, `/gp questkarte`, `/gp todo`, `/gp route`, `/gp reise`, `/gp abgabe`, `/gp rares`, `/gpr` and `/gp dkp`.
- **Kept:** dungeon quests, guild quests, the raid summary, hearthstone info and skipping the flight master dialogue.
- **Wish list:** the "Wanted: …" hint for loot is gone; it relied on the DKP loot log. Its setting is gone too.
- **Settings:** the switches for travel, quest book and rare scanner are removed.

## 2.84.4

**Deutsch**
- **Heute:** neue Zeilen für Ruf-Stand mit Abstand zum nächsten Rang, laufende Abklingzeiten mit Restzeit, Tages- und Wochenreset (abschaltbar), die Reittier-Anzahl und Levelpartner (Helfer ab Stufe 50, Begleitete bis Stufe 40; abschaltbar).
- **Was habe ich verpasst:** beim Einloggen nennt der Chat die Gildenereignisse, die während deiner Abwesenheit stattfanden (abschaltbar).
- **Materialziele:** Offiziere können ein Wochenziel „Materialien“ anlegen. Mit `/gp einzahlen N` meldest du deine Einzahlungen. Geteilt wird nur die Zahl, und nur wenn du „Materialien“ unter Komfort einschaltest (standardmäßig aus).

**English**
- **Today:** new lines for reputation with the distance to the next rank, running cooldowns with the time left, the daily and weekly reset (can be switched off), the mount count and level partners (helpers from level 50, learners up to level 40; can be switched off).
- **What I missed:** at login the chat names the guild events that happened while you were away (can be switched off).
- **Material goals:** officers can add a weekly goal “Materials”. Report your deposits with `/gp einzahlen N`. Only the number is shared, and only if you turn on “Materials” under Comfort (off by default).

## 2.84.3

**Deutsch**
- **Weihnachten:** am 24. Dezember ein Weihnachtsgruß beim Einloggen, leichter Schneefall im Hauptfenster, ein Geschenk am Minikarten-Knopf und ein Gruß oben in den Neuigkeiten. Jedes einzeln abschaltbar (Einstellungen › Komfort).
- **Twinks:** Post an einen Twink nennt wieder den vollen Namen (Vorname Nachname), nicht nur den Vornamen.
- **Angeln:** die Leisten-Knöpfe sehen aus wie in den anderen Fenstern. Die Leiste lässt sich im Kampf nicht mehr verschieben.
- **Dungeon-Quests:** der Klassenfilter greift wieder.
- **Upgrade-Finder:** ein Gegenstand, der nie lädt, löst keine Dauerschleife mehr aus.
- **Handwerk:** Item-Links in den Anfragen erscheinen wieder.
- **Auktionshaus:** billige Angebote zeigen den echten Prozentwert; eine Suche, die wiederholt gemeldet wird, zählt die Menge nur einmal; Favoriten bleiben in der Liste; unbekannte Namen werden nachgeladen; der Komplett-Scan liest auch die erste Zeile.
- **Rares:** Vignetten ohne Position stören die folgenden nicht; Namen mit Doppelpunkt werden gleich behandelt.
- **Gilde:** Discord-Zeilen bleiben in der Warteschlange, wenn das Senden scheitert; der Verlauf zeigt Beförderungen als Beförderung; Teillisten der Gilde melden keine Austritte mehr; der Abmeldegrund erscheint; Gildeninfo meldet beim ersten Start keine Änderung.
- **Flüstern:** neue Zeilen erscheinen auch in einer vollen Unterhaltung.
- **Quests und Karte:** das Schrittfenster folgt deiner Position; Überspringen und Erledigt wirken bei geschlossenem Fenster auf die richtige Station; der Sperrgrund stimmt bei Vorquest-Alternativen; abgegebene Quests zählen sofort als erledigt.
- **DKP:** der Verfall-Text zeigt den Prozentwert richtig.
- **Talentplaner:** ungespeicherte Änderungen gelten nach einem abgebrochenen Dialog nicht mehr als gespeichert.
- **Kanal:** der Gildenkanal-Schlüssel stimmt auch, wenn das Spiel keinen Realm meldet.
- **Schlachtfeld und Kampf:** mehrere Stellen prüfen jetzt geschützte Namen und Werte, bevor sie vergleichen (Gildenliste, Suche, Karte, Gruppenquests, Kanal-Nachrichten).

**English**
- **Christmas:** on 24 December a greeting at login, light snowfall in the main window, a present on the minimap button and a greeting at the top of the news. Each can be switched off (Settings › Comfort).
- **Alts:** mail to an alt again uses the full name (first and last name), not only the first name.
- **Fishing:** the bar buttons look like those in the other windows. The bar can no longer be moved in combat.
- **Dungeon quests:** the class filter works again.
- **Upgrade finder:** an item that never loads no longer causes a repeating loop.
- **Crafting:** item links in requests appear again.
- **Auction house:** cheap offers show the real percentage; a search reported again counts its amount only once; favourites stay in the list; unknown names are loaded; the full scan also reads the first row.
- **Rares:** markers without a position no longer disturb the following ones; names with a colon are treated alike.
- **Guild:** Discord lines stay queued when sending fails; the history shows promotions as promotions; partial guild lists report no departures; the absence reason shows; guild info reports no change on first start.
- **Whispers:** new lines also appear in a full conversation.
- **Quests and map:** the step window follows your position; skip and done act on the right stop when the window is closed; the blocking reason is right for alternative prerequisites; handed-in quests count as done at once.
- **DKP:** the decay text shows the percentage correctly.
- **Talent planner:** unsaved changes no longer count as saved after a cancelled dialog.
- **Channel:** the guild channel key is right even when the game reports no realm.
- **Battlegrounds and combat:** several places now check protected names and values before comparing them (guild list, search, map, group quests, channel messages).

## 2.84.2

**Deutsch**
- **Fehler im Schlachtfeld** behoben: Rechtsklick auf einen Spieler mit geschütztem Namen. „Ausrüstung ansehen“ fehlt dort.

**English**
- **Error in battlegrounds** fixed: right-clicking a player with a protected name. "View equipment" is not offered there.

## 2.84.1

**Deutsch**
- **Abklingzeiten (z. B. Alchemie)** zeigen nach dem Verlassen einer Instanz nicht mehr fälschlich „bereit“: eine noch laufende Zeit bleibt erhalten, wenn das Spiel kurz keine Abklingzeit meldet.
- **Fehler beim Öffnen des Gildenfensters im Kampf** behoben (geschützter Community-Name).

**English**
- **Cooldowns (e.g. alchemy)** no longer wrongly show "ready" after leaving an instance: a running timer is kept when the game briefly reports no cooldown.
- **Error when opening the guild window in combat** fixed (protected community name).

## 2.84.0

**Deutsch**
- **Neu zum Einschalten** (Einstellungen › Komfort oder `/gp qol`, ab Werk aus): Uhrzeit vor jeder Chatzeile und Namen im Chat in Klassenfarbe.
- **Spielzeit beim Stufenaufstieg** (ebenfalls zum Einschalten): zeigt deine gesamte Spielzeit und, sobald bekannt, wie lange die Stufe gedauert hat.
- **Dungeon-Quests Dalaran**: Es stehen nur noch die vier Quests je Fraktion da, nicht mehr alle aus der Stadt.

**English**
- **New and optional** (Settings › Comfort or `/gp qol`, off by default): a timestamp before every chat line and names in chat in class colour.
- **Time played on level up** (also optional): shows your total time played and, once known, how long the level took.
- **Dalaran dungeon quests**: only the four quests per faction are listed now, no longer all the city quests.

## 2.83.2

**Deutsch**
- **Sammelhinweis korrigiert**: Silber, Gold und Echtsilber werden nicht mehr als nächstes Vorkommen empfohlen, und statt einer Nummer wie „#2775“ steht immer der Name da.

**English**
- **Gathering hint fixed**: Silver, gold and truesilver are no longer suggested as your next node, and you now always see the name instead of a number like "#2775".

## 2.83.1

**Deutsch**
- **Handwerk, Positionen korrigiert**: 33 Lehrer und 3 Rezept-Händler in Stormwind, im Rotkammgebirge, in Mulgore und im Vorgebirge des Hügellands standen auf der Karte falsch.
- **Talentplaner**: Die Reihen-Sperre stimmt jetzt auch mit schon verteilten Punkten (5 Punkte je Reihe), es sind immer 51 Punkte planbar, und die Talente stehen wie im Talentfenster.

**English**
- **Crafting, positions fixed**: 33 trainers and 3 recipe vendors in Stormwind, Redridge Mountains, Mulgore and Hillsbrad Foothills were shown at the wrong spot on the map.
- **Talent planner**: Row locks are now correct with points already spent (5 points per row), you can always plan 51 points, and talents are laid out like in the talent window.

---
Ältere Versionen / older versions: [docs/CHANGELOG-ALT.md](https://github.com/Rottgar85/GuildPride-Forever/blob/main/docs/CHANGELOG-ALT.md)
