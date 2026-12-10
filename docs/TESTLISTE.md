# GuildPride – Testliste (Stand 21.11.2026)

Alles, was seit 2.31 neu ist und im Spiel noch nicht geprüft wurde. Einfach abhaken.
Bei einem Fehler: `/gp diag` und `/gp fehler` kopieren und schicken.

## Vorbereitung
- [ ] `/reload` – kein roter Fehler beim Laden
- [ ] Chat: Gilde, Flüstern und Gruppe kommen bei anderen an (Fehler aus 2.37.0)
- [ ] Chat: Symbol steht vor dem **Namen**, nicht vor der Nachricht

## Gildenfenster
- [ ] Menü: „Gruppensuche“ hat einen eigenen Punkt, „Planen“ enthält Events, Wünsche, Umfragen, Berufe
- [ ] Meilensteine: Leiste Alle · Stufe · Erfolge · Bosse · Beitritte und Spielersuche funktionieren
- [ ] Meilensteine: ältere Einträge kommen nach und nach dazu (öfter öffnen, andere mit 2.33+ online)
- [ ] Community-Knopf (links neben Discord): nur sichtbar, wenn du **nicht** in der Community bist
- [ ] Community-Knopf mit einem Horde-Twink: Horden-Link erscheint
- [ ] Unten rechts in der Seitenleiste: blasse Spielerzahl, beim Drüberfahren hell

## Spieler-Liste (blasse Zahl unten rechts)
- [ ] Fenster im GuildPride-Design, du selbst stehst oben mit „(du)“
- [ ] Spalte „Version“: rot = älter, grün = neuer, „?“ = vor 2.33
- [ ] Filter Alle · Gilde · Zone
- [ ] Linksklick flüstert an, Rechtsklick lädt in die Gruppe ein
- [ ] Strg+Klick: Notiz schreiben → kleines Zettel-Symbol vor dem Namen

## Gruppensuche
- [ ] Aufbau: oben dein Eintrag, Trennlinie, darunter Gilde/Server/Alle und Filter · Browser durchsuchen · Aktualisieren
- [ ] „Browser durchsuchen“ ohne Kategorie: öffnet Blizzards Dungeonbrowser (kein Fehler), dort „Dungeons“ wählen
- [ ] Danach „Browser durchsuchen“: sucht direkt, Gruppen erscheinen mit [Dungeonbrowser]
- [ ] „Filter“: Dungeons anhaken → nur passende Gruppen, auch GuildPride-Einträge mit anderem Dungeon fallen raus
- [ ] Alarm: mit Filter zweimal suchen → neue passende Gruppe gibt Ton und Chatzeile
- [ ] „Aktualisieren“ fragt Gilde und Server neu ab

## Blockliste (als Offizier)
- [ ] Verwaltung › „Blockliste …“ öffnet das Fenster, `/gp block Testname Grund` trägt ein
- [ ] Rotes X vor dem Namen in Listen (Gruppensuche, Spieler-Liste, Gildenliste, Chat)
- [ ] `/gp einladen Testname` wird abgelehnt (roter Hinweis)
- [ ] Blizzards Einladefenster: „Testname“ eintippen → rote Warnung erscheint daneben
- [ ] Anderer Offizier sieht den Eintrag nach kurzer Zeit auch
- [ ] `/gp unblock Testname` entfernt ihn wieder

## Abfahrten (Schiffe, Zeppeline, Tiefenbahn)
- [ ] Tiefenbahn: Lok-Symbol, Titel „GuildPride – Tiefenbahn“, „steht am Bahnsteig“ / „fährt ab“
- [ ] Tiefenbahn-Erinnerung (Uhr-Symbol): kommt 15 Sekunden vorher
- [ ] Schiff mit zwei verschiedenen Zeiten: „unsicher – oder ab in …“
- [ ] Minimap-Knopf: Tooltip zeigt „Abfahrten in der Nähe“
- [ ] Einstellungen: „Abfahrten an Anlegern und Bahnsteigen zeigen“

## Auktionshaus
- [ ] Item-Tooltip (auch mit Auctionator): eigener Abschnitt „GuildPride“ mit Preis
- [ ] Darunter: „von N Spielern gemeldet“ und „Woche: teurer/günstiger/gleich“, sobald bekannt
- [ ] Darunter: „Verlauf (N Tage): Ø … · Tief … · Hoch …“ (bis 30 Tage), sobald es zwei Tage gibt
- [ ] Verlauf auch bei Gegenständen, die du nie gesucht hast (kommt von anderen GuildPride-Spielern mit 2.38+)
- [ ] „Händler: …“; bei billigem Kram zusätzlich „lieber beim Händler verkaufen“
- [ ] Berufsfenster einmal öffnen, dann bei hergestellten Gegenständen: „Herstellung: Zutaten … · Gewinn …“
- [ ] Einstellungen: Tooltip-Zeilen (Melder, Woche, Verlauf, Händler, Herstellung, Preiskurve) einzeln abschaltbar
- [ ] Preiskurve: kleines Säulendiagramm unter dem Tooltip (grün = günstigster, rot = teuerster Tag), verschwindet mit dem Tooltip

## Weitere Neuerungen
- [ ] Gruppensuche: Rollen-Symbole (Schild, Kreuz, Schwert) vor Tank/Heiler/DD, auch auf den „Fehlt noch“-Knöpfen
- [ ] Übersicht › „Diese Woche“: Zeile „Gilde unterwegs: Die Todesminen (Anna, Bert)“, wenn Mitglieder in Instanzen sind
- [ ] `/gp preis Schwarzer Lotus 1g` legt Alarm an, `/gp preis` zeigt Liste mit grünem Haken bei Treffern
- [ ] Preisalarm meldet sich auch abseits vom Auktionshaus, wenn andere den Preis sehen
- [ ] `/gp preis Schwarzer Lotus aus` entfernt ihn

## Sonstiges
- [ ] Update-Hinweis erscheint, wenn jemand auf dem Server eine neuere Version hat
- [ ] `/gp diag`: Bericht mit Abschnitt „Andere Addons“ (zeigt z. B. Auctionator unter Überschneidungen)
- [ ] `/gp notiz Name Text`: Notiz steht im Tooltip über dem Spieler
- [ ] Englischer Client (falls vorhanden): keine deutschen Texte in den neuen Fenstern

## Neu nach 2.38 (noch nicht veröffentlicht)
- [ ] Briefkasten öffnen: Chatzeile „Im Briefkasten: N verkauft (… nach Gebühr) · N abgelaufen“
- [ ] Taschen: kleine Goldmünze unten links auf Gegenständen, die gerade 25 % über ihrem Schnitt liegen; Tooltip-Zeile „Guter Zeitpunkt zum Verkaufen“
- [ ] Gildenbank öffnen, dann `/gp bank` (oder Verwaltung › „Gildenbank-Verlauf …“): Einträge, Namensfilter, Wochensumme. Ohne Gildenbank auf Forever: Hinweis „keine Gildenbank“
- [ ] Aktivität und Mitglieder-Details: abgemeldete Mitglieder zeigen „abgemeldet bis …“ statt roter Offline-Zeit
- [ ] Twink tritt der Gilde bei: Willkommensfenster erscheint; `/gp willkommen` öffnet es; Frage senden → Offizier sieht „Frage von …“
- [ ] Planen › „Offene Dungeons“: „Was ich noch brauche …“ anhaken, andere sehen es; Klick auf Zeile lädt Online-Mitglieder ein
- [ ] Gruppensuche anmelden: Chatzeile „Passend online: …“; Maus über deinem Status zeigt die Vorschläge
- [ ] Abfahrten: „Ankunft ~14:32“ in der Abfahrtsliste und im Minimap-Tooltip
- [ ] `/gp export` zeigt Text, `/gp import` übernimmt ihn (z. B. auf einem Twink)

## Messenger (am besten zu zweit testen)
- [ ] Sprechblase links neben Community/Discord im Gildenfenster öffnet „Nachrichten“; `/gp nachrichten` auch
- [ ] Name eintragen › „Neu“ › Text › Enter: bei dir „gesendet“, kurz danach „zugestellt“, beim anderen Ton + Chatzeile
- [ ] Empfänger offline: „wartet – wird zugestellt, wenn online“; er loggt ein (ein drittes Mitglied mit GuildPride ist online) → bekommt sie mit „(später zugestellt)“, bei dir wird es „zugestellt“
- [ ] Nur Absender und Empfänger: Absender bleibt online, Empfänger loggt ein → kommt auch an
- [ ] An einen Twink schreiben: kommt auch auf dem Main an
- [ ] Rote Zahl am Knopf und am Minimap-Knopf bei Ungelesenem, verschwindet beim Öffnen der Unterhaltung
- [ ] `/gp nachricht Name Text` schickt direkt; Umschalt+Klick in der Spieler-Liste öffnet die Unterhaltung
- [ ] Nach `/reload` und Ausloggen ist der Verlauf noch da; „Löschen“ entfernt eine Unterhaltung
- [ ] Meilensteine laden weiter wie vorher (gleiches Kürzel-Thema, sicherheitshalber prüfen)
- [ ] Jemand flüstert dich an: Messenger geht auf mit Unterhaltung (Sprechblasen-Symbol), Tastatur bleibt beim Spiel
- [ ] Im Fenster antworten: kommt beim anderen als normales Flüstern an; Antwort aus dem normalen Chat erscheint auch im Fenster
- [ ] Im Kampf angeflüstert: Fenster geht sofort auf (mit Haken „… auch im Kampf“ aus: erst danach)
- [ ] Beim Tippen in einer anderen Unterhaltung angeflüstert: Fenster springt nicht um, nur gelbe Zahl in der Liste
- [ ] Einstellungen: „Messenger-Fenster geht auf …“ aus → kein Fenster, Flüstern steht trotzdem im Messenger; „nur Gilde, Freunde, Gruppe“
- [ ] Blizzards normaler Chat zeigt Flüstern weiter wie immer
- [ ] Selbst flüstern: `/w Name`, R zum Antworten oder „Flüstern“ im Namensmenü öffnet den Messenger, Eingabe ist dort
- [ ] Danach normal in Gilde/Gruppe schreiben: geht weiter wie immer (Blizzards Chat wird nicht angefasst)
- [ ] Fenster am Griff unten rechts kleiner und größer ziehen; Größe bleibt nach /reload

## Links der Gilde
- [ ] Verwaltung › „Links der Gilde“: Discord- und Community-Link eintragen › Speichern (Enter geht auch); falscher Link → roter Hinweis
- [ ] Anderes Mitglied (mit GuildPride): `/gp willkommen` → Knöpfe „Discord-Link“ und „Community-Link“ zeigen eure Links; ohne Link ausgegraut
- [ ] Begrüßungstext mit `{discord}` / `{community}`: neues Mitglied bekommt im Gildenchat die echten Links
- [ ] Das „D“ und der Community-Knopf oben im Gildenfenster zeigen weiter die GuildPride-Support-Links

## Fragen neuer Mitglieder
- [ ] Twink (kein Offizier) › `/gp willkommen` › Frage schicken: Rückmeldung „bei N Offizier(en) angekommen“ bzw. „… bekommen sie beim Einloggen“
- [ ] Offizier online: Chatzeile „Frage eines Mitglieds von …“, im Messenger mit [Frage] markiert
- [ ] Offizier offline: bekommt die Frage beim Einloggen (ein weiteres Mitglied mit GuildPride online lassen)
- [ ] Verwaltung › „Fragen neuer Mitglieder“: Frage steht dort als „offen“; „Antworten“ öffnet den Messenger
- [ ] Im Messenger antworten: Frage wird „beantwortet von …“, auch beim zweiten Offizier
- [ ] Antwort kommt beim Mitglied an (auch wenn es inzwischen offline war)
