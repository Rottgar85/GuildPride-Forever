# Automatische Handwerksanfragen (2.72.0)

Beim Levelaufstieg sucht GuildPride Ausrüstung, die ein Gildenmitglied herstellen kann und die den Charakter
verbessert, und fragt die passenden Handwerker. Code: `Crafting/GuildPrideCraftReq.lua` (Logik, Nachrichten),
`Crafting/GuildPrideCraftReqUI.lua` (Hinweisfenster und Fenster `/gp handwerksanfragen`), Test `tests/craftreq.lua`.

## Wiederverwendet (nichts doppelt gebaut)

| Bestehendes System | Wofür |
| --- | --- |
| Handwerker-Verzeichnis (`ns.GuildTable("crafts")`, `Crafting/GuildPrideCrafts.lua`) | wer hat welchen Beruf (Stufe) und welche Rezepte (Zauber-IDs) |
| Rezeptschema des Spiels / Zutaten-Cache (`craftReagents[...].out`) | was ein Rezept herstellt – nichts wird geraten |
| Upgrade-Finder (`ns.Upgrades`, neu: `U.Check`) und Scales-Vergleich | nur echte Verbesserungen: Rüstungsart, Waffentyp, Platz, angelegtes Teil, Itemstufe/Wertung |
| Messenger (`ns.Messenger`, NMS/NMR/NMF/NMA) | persönliche Nachricht, auch offline (Aufbewahrung bei Online-Mitgliedern, Nachlieferung beim Einloggen, Quittung) |
| Gildenaufträge (`ns.AH`: `AddOrder`, `TakeOrder`, ORD/ORA) | der Auftrag selbst, Hersteller, Alter, Statusspalte |
| `ns.MainOf`, `ns.IsGuildMember`, Blockliste (`ns.CraftAsk.Blocked`) | Empfänger prüfen, Twinks ausschließen |
| `ns.Command`, `ns.SelfTest`, Einstellungen, `ns.ListWindow`, `ns.Kit` | Befehl, Selbsttest, Schalter, Fenster im GuildPride-Stil |

## Ablauf

1. `PLAYER_LEVEL_UP`: nur bei jeder n-ten Stufe (ab Werk 5, ab Stufe 10), nie zweimal für dieselbe Stufe, 10 s Verzögerung.
2. Verzeichnis lesen (in Stücken, kein Ruckeln): je Rezept die Handwerker – nur Gildenmitglieder, nicht du und deine
   Twinks (gleicher Main), nicht Blockierte, nur mit dem Beruf (Stufe > 0). Wer das Rezept im Verzeichnis hat, hat die
   nötige Fertigkeit schon.
3. Rezept → Gegenstand nur über das Spiel (Zutaten-Cache, `GetRecipeSchematic`), nur anziehbare Gegenstände, keine Schmuckstücke.
4. `Upgrades.Check` (Scales): mindestens 10 % besser (Schalter „nur echte Verbesserungen“; aus = Scales-Schwelle 3 %),
   Mindeststufe höchstens deine, nicht schon in Taschen/Bank. Je Platz der beste, höchstens 3 Gegenstände.
5. Je Gegenstand bis zu 8 Handwerker (online zuerst, höhere Berufsstufe zuerst), höchstens 3 offene Anfragen von dir an
   denselben Handwerker, kein Gegenstand doppelt (auch 3 Tage nach einem Abbruch nicht).
6. Gildenauftrag anlegen (`AH.AddOrder`), je Handwerker eine Messenger-Nachricht (`{HW1:Q:…}` am Textende).

## Nachrichten (alle im Messenger, `silent` = nicht im Verlauf)

| Art | Richtung | Bedeutung |
| --- | --- | --- |
| Q auftrag·gegenstand·rezept·stufe | Besitzer → Handwerker | die Anfrage |
| A / D auftrag | Handwerker → Besitzer | annehmen / ablehnen |
| Y / N auftrag | Besitzer → Handwerker | bestätigt / schon vergeben oder geschlossen |
| S auftrag·w/d/g | Handwerker → Besitzer | in Arbeit / fertig / abgegeben |
| C auftrag·t/x | Besitzer → Handwerker | von anderem übernommen / geschlossen |

Der Besitzer ist die einzige Instanz, die vergibt (`takes` der Gildenaufträge): so übernehmen nie zwei denselben Auftrag.
Das klassische „Annehmen“ in den Gildenaufträgen (ORA) zählt ebenfalls und schließt die Anfrage für die anderen.
Der Empfänger prüft selbst noch einmal: Anfragen nur, wenn er das Rezept laut eigenem Verzeichnis kennt und das Rezept
zum Gegenstand passt, Absender nicht blockiert, kein Duplikat, höchstens 40 offene Anfragen.

## Zustände

Eigene Anfrage: Offen, Angenommen, In Bearbeitung, Fertiggestellt, Abgelehnt (alle Handwerker), Abgebrochen.
Anfrage an dich: Offen, Angenommen, In Bearbeitung, Fertiggestellt, Abgelehnt, Abgebrochen (vergeben oder geschlossen).
Fertig melden, in Arbeit melden und abgeben macht der Handwerker von Hand; die Frist (ab Werk 3 Tage) schließt offene Anfragen.

## Einstellungen (Einstellungen › Handwerk, Standard an)

`craftReqAuto`, `craftReqUpgrades`, `craftReqReceive`, `craftReqSound`, `craftReqTellDecline`; Zahlen per Befehl:
`/gp handwerksanfragen stufen 1–20`, `tage 0–30`. `/gp handwerksanfragen suche` sucht sofort (zum Testen).
Es gibt keinen Schalter „nur Gildenmitglieder“: Der Messenger spricht nur Gildenmitglieder an, ein Weg nach außen existiert nicht.

## Grenzen

- Was ein Rezept herstellt, kennt GuildPride nur aus dem Zutaten-Cache oder dem Rezeptschema des Spiels. Rezepte, die der
  Client nicht verrät (und die du nie gesehen hast), tauchen nicht auf.
- Die Anfrage hat den Text in der Sprache des Absenders als Rückfall; das Hinweisfenster und der Verlauf sind übersetzt.
- Ist der Auftraggeber offline, wartet die Annahme („Offen“), bis er einloggt (Messenger-Nachlieferung).
- Der Messenger vertraut bei nachgelieferten Nachrichten dem Absender-Namen, den der Aufbewahrer nennt (bestehendes
  Verhalten, siehe Kopf von `Messenger/GuildPrideMessenger.lua`).
