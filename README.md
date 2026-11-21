# Freewood-Auction

**Deutsch & English · German & English.** Autor · Author: Lacustat. Version 0.13.0 · Interface 16001 (World of Warcraft: Forever).

## Inhalt · Contents
- [Deutsch](#deutsch)
- [English](#english)
- [Tastenbelegung · Key bindings](#tastenbelegung--key-bindings)

## Deutsch

### Was ist das?
Scannt das Auktionshaus und merkt sich Preise (Minimum, Durchschnitt) mit einem kurzen Verlauf. Die Werte fließen in den Codex und in die Kaufvorschläge des Levelplans ein.

### Funktionen
- Ab 0.13.0: **Reiter im Auktionshaus** „Einkaufsliste“, „Märkte“, „Für mich“ und „Schnäppchen“ neben Kaufen/Verkaufen/Auktionen (über LibAHTab, damit die Blizzard-Oberfläche nicht verseucht wird; teilt sich die Bibliothek mit Auctionator, falls geladen). **Einkaufslisten** für den ganzen Account: Listen anlegen, umbenennen, löschen; Einträge mit Suchbegriff (oder Shift-Klick auf ein Item), genauem Namen, Höchstpreis („1g 50s“, eine Zahl = Gold), Stufe von/bis und Mindestqualität; Klick auf einen Eintrag bearbeitet ihn. „Liste durchsuchen“ fragt im offenen Auktionshaus jeden Eintrag nacheinander ab (Pause zwischen den Anfragen, Zeitlimit), sonst die Daten des letzten Scans; Ergebnis mit günstigstem Preis, Anzahl, Scan-Schnitt, grün unter dem Höchstpreis, „Anzeigen“. Nach jedem Scan meldet der Chat Items unter dem Höchstpreis, der Reiter zeigt die Zahl. In Märkte, Für mich und Schnäppchen setzt ein Rechtsklick auf „Anzeigen“ das Item auf die gewählte Liste. Die Einkaufsliste gibt es auch im Freewood-Fenster. Test `tests/shopping_test.lua`. Im Spiel ungeprüft (LibAHTab in Forever, Bremse des Auktionshauses).
- Ab 0.12.3: „Für mich“ und der Realm der Scan-Daten nutzen den Realm des Core; Einstellungen von „Für mich“ unter „Name-“ werden beim Anmelden übernommen. Braucht Core 0.57.0.
- 0.12.2: Scan-Daten schienen weg: Forever lieferte als Realmnamen einen leeren Text, die neuen Scans landeten unter „-Horde“ statt unter dem eigenen Realm, die Seite zeigte nur diese. Ein leerer Name zählt jetzt nicht mehr (Ersatz: `GetRealmName` ohne Leerzeichen, der zuletzt bekannte Realm, sonst der Realm dieser Fraktion mit Daten). Beim Anmelden werden Bereiche ohne Realmnamen in den eigenen Realm übernommen (Tage vereinigt, gleicher Tag: der neuere Scan), mit Meldung im Chat. Test `tests/realm_test.lua`, mit Lacustats echter Datei geprüft (7351 Items, 17 Tage). Im Spiel ungeprüft.
- 0.12.1: „Für mich > Berufe“ zeigte nichts: Steht die Spielvorlage „Benötigt %s (%d)“ mit nummerierten Platzhaltern (`%1$s`, `%2$d`) im Client, brach die Suche mit einem Lua-Fehler ab („invalid capture index“), und die Seite blieb beim Hinweis „drücke Jetzt suchen“. Jetzt werden die Platzhalter vorher umgewandelt; schlägt eine Suche trotzdem fehl, steht der Fehler rot in der Zeile darüber und im Protokoll. „Fertig“ in den Einstellungen startet die Suche gleich. Test `tests/show_test.lua`. Im Spiel ungeprüft.
- Ab 0.12.0: Statt „Kaufen“ steht in Märkte, Schnäppchen und „Für mich“ der Knopf „Anzeigen“. Er wechselt im offenen Auktionshaus auf den Reiter „Kaufen“ und sucht das Item mit seinem Grundnamen (findet auch Varianten wie „… des Adlers“, keine Preisgrenze); gekauft wird im Blizzard-Fenster. Vorher öffnete „Kaufen“ nur etwas, wenn es noch Angebote unter einer Preisgrenze gab, und Items mit Zufallswerten fand die Abfrage oft gar nicht. Farben: Die Qualität kommt beim Scan aus der Farbe des Item-Links; beim Anzeigen zuerst vom Spiel, dann aus dem Codex, zuletzt aus dem Scan (vorher waren ungeladene Items wie „Hurrikan“ dauerhaft weiß). Schnäppchen zeigen nur Items aus dem letzten Scan; in Märkte stehen Items, die beim letzten Scan fehlten, grau mit „nicht im letzten Scan“ (wirkt ab dem nächsten Scan). „Für mich > Berufe“: Ein halb geladener Rezept-Tooltip wird nicht mehr als „kein Skill“ gemerkt (das Rezept fehlte sonst bis zum /reload), die Liste sucht neu, wenn Daten nachkommen. `/fwauction rezepte` schreibt jedes Rezept mit Grund ins Protokoll. Test `tests/show_test.lua`. Im Spiel ungeprüft.
- Reiter „Auktion“ mit den Unterreitern „Scan“ und „Einstellungen“ (alle Einstellungen, auch zum Handwerksgewinn, liegen dort); Scan per Knopf; die Qualitäten sind wählbar (Standard ohne Grau).
- Preise mit 14-Tage-Verlauf und Tooltip-Zeilen.
- Handwerksgewinn (ab 0.3.0): Fenster neben dem Berufefenster mit Gewinn „selbst gefarmt“ (Farmzeit kostenlos, Händlerware zum Händlerpreis) und „alles im AH“ (niedrigster Preis), Erlös nach AH-Gebühr oder Händlerverkauf, Vergleich mit dem Verkauf des Rohmaterials. Rezeptnamen nach Schwierigkeit gefärbt (orange, gelb, grün, grau) mit Filter „Gibt Skill“ / „Sicher Skill“; `/fwcraft probe` zeigt die Rezeptfelder des Clients. Spalte „Gewinn“ auch in den Gilden-Rezepten (Freewood-Guild ab 0.3.3).
- Schnäppchen-Finder (ab 0.4.0, nur lesend): Unterreiter „Schnäppchen“ listet Items, die im AH billiger sind als der Händler zahlt oder unter dem Durchschnitt (nach Gebühr) liegen, mit Mindestgewinn, Namensfilter und Sortierung. Es wird nichts gekauft.
- Keine Scan-Sperre (die 15 Minuten des Spiels gelten hier nicht).
- Handel (ab 0.5.0, ungeprüft im Spiel): „Kaufen“ bei Schnäppchen (Live-Preis, Bestätigung, höchstens 20 Stück, nur bis Wert minus Mindestgewinn), „Einstellen“ aus den Taschen als Maske (Item, Menge, Preis gleich dem niedrigsten Angebot und Dauer werden im Blizzard-Auktionsfenster eingetragen, du klickst dort selbst auf „Auktion erstellen“; das Spiel sperrt das Einstellen durch Addons; mit Prüfung nach Gebühr, ob es mehr bringt als der Händler), „Meine Auktionen“ (Restzeit, verkauft, unterboten, abbrechen). Jede Aktion fragt vorher nach.
- Nur lokal: nichts wird geteilt.

### Abhängigkeiten
- Benötigt: `Freewood-Core`
- Optional: `Freewood-Codex`

### Befehle
- `/fwauction`: Reiter öffnen
- `/fwauction cut <Prozent>`: AH-Gebühr (Standard 5, neutrales AH 15)
- `/fwauction probe`: prüft, welche Auktionshaus-Funktionen der Client bietet (nichts wird gekauft)
- `/fwauction rezepte`: jedes Rezept aus dem Scan mit Grund, warum es (nicht) unter „Für mich“ steht (Protokoll) · every recipe of the scan with the reason it is (not) under "For me" (log)
- `/fwcraft`: Handwerksgewinn-Fenster; `/fwcraft auto`: automatisch mit dem Berufefenster öffnen ein/aus; `/fwcraft preis <Item-Link> <Kupfer>`: Händler-Einkaufspreis von Hand setzen; `/fwcraft reset`: Position zurücksetzen (das Fenster merkt sich seine Lage, ab 0.9.2)

### Installation
Den Ordner `Freewood-Auction` nach `World of Warcraft\_forever_\Interface\AddOns\` kopieren. Neue Dateien lädt das Spiel erst nach einem kompletten Neustart; ein `/reload` genügt nur, wenn sich bestehende Dateien geändert haben. Fehler sichtbar machen: `/console scriptErrors 1`, danach `/reload`.

### Hinweise

- Gespeichert wird in `FreewoodAuctionDB`.

### Lizenz
GPL-3.0, siehe `LICENSE`.

---

## English

### What is it?
Scans the auction house and remembers prices (minimum, average) with a short history. The values feed the Codex and the buying suggestions of the level plan.

### Features
- Since 0.13.0: **tabs in the auction house** "Shopping list", "Markets", "For me" and "Bargains" next to Buy/Sell/Auctions (via LibAHTab so the Blizzard UI does not get tainted; shares the library with Auctionator if loaded). **Shopping lists** for the whole account: create, rename, delete lists; entries with a search term (or Shift-click an item), exact name, max. price ("1g 50s", a plain number = gold), level from/to and min. quality; click an entry to edit it. "Search list" queries each entry one after another in the open auction house (pause between queries, timeout), otherwise the data of the last scan; results with cheapest price, quantity, scan average, green below the max. price, "Show". After each scan the chat reports items below the max. price, the tab shows the number. In Markets, For me and Bargains a right-click on "Show" puts the item on the selected list. The shopping list is in the Freewood window too. Test `tests/shopping_test.lua`. Not verified in game (LibAHTab in Forever, auction house throttling).
- Since 0.12.3: "For me" and the realm of the scan data use the Core realm; "For me" settings under "Name-" are merged on login. Needs Core 0.57.0.
- 0.12.2: scan data seemed gone: Forever returned an empty realm name, new scans went to "-Horde" instead of the own realm and the page only showed those. An empty name no longer counts (fallback: `GetRealmName` without spaces, the last known realm, else the realm of this faction with data). On login, sections without realm name are merged into the own realm (days joined, same day: the newer scan), with a chat message. Test `tests/realm_test.lua`, checked with Lacustat's real file (7351 items, 17 days). Not verified in game.
- 0.12.1: "For me > Professions" showed nothing: if the client writes the game template "Requires %s (%d)" with numbered placeholders (`%1$s`, `%2$d`), the search stopped with a Lua error ("invalid capture index") and the page kept the hint "press Search now". The placeholders are converted first now; if a search still fails, the error is shown in red above the list and in the log. "Done" in the settings starts the search right away. Test `tests/show_test.lua`. Not verified in game.
- Since 0.12.0: instead of "Buy", Markets, Bargains and "For me" have a "Show" button. With the auction house open it switches to the "Buy" tab and searches the item by its base name (also finds variants like "... of the Eagle", no price limit); you buy in the Blizzard window. Before, "Buy" only opened something if offers below a price limit were left, and items with random stats were often not found at all. Colours: the scan takes the quality from the colour of the item link; when showing, the game comes first, then the Codex, then the scan (before, unloaded items like "Hurricane" stayed white). Bargains only show items from the last scan; in Markets, items missing from the last scan are grey with "not in last scan" (from the next scan on). "For me > Professions": a half-loaded recipe tooltip is no longer remembered as "no skill" (the recipe was missing until /reload), and the list searches again when data arrives. `/fwauction rezepte` writes every recipe with its reason to the log. Test `tests/show_test.lua`. Not verified in game.
- “Auktion” tab with the sub-tabs “Scan” and “Einstellungen” (all settings, including crafting profit, live there); scan by button; the qualities are selectable (grey excluded by default).
- Prices with a 14-day history and tooltip lines.
- Crafting profit (since 0.3.0): window beside the profession window with profit “self-farmed” (farming time is free, vendor goods at vendor price) and “all from AH” (lowest price), revenue after AH fee or vendor sale, comparison with selling the raw materials. Recipe names are coloured by difficulty (orange, yellow, green, grey) with a “gives skill” filter; `/fwcraft probe` prints the client’s recipe fields. A profit column also appears in the guild recipes (Freewood-Guild 0.3.3+).
- Bargain finder (since 0.4.0, read-only): the “Schnäppchen” sub-tab lists items cheaper at the AH than the vendor pays, or below the average (after fee), with minimum profit, name filter and sorting. Nothing is bought.
- No scan lock (the game’s 15 minutes do not apply here).
- Trading (since 0.5.0, unverified in game): “Kaufen” on bargains (live price, confirmation, at most 20 pieces, only up to worth minus minimum profit), “Einstellen” from your bags (price always equal to the lowest offer; checks after fee and deposit whether it beats the vendor), “Meine Auktionen” (time left, sold, undercut, cancel). Every action asks first.
- Local only: nothing is shared.

### Dependencies
- Required: `Freewood-Core`
- Optional: `Freewood-Codex`

### Commands
- `/fwauction`: Reiter öffnen
- `/fwauction cut <Prozent>`: AH-Gebühr (Standard 5, neutrales AH 15)
- `/fwauction probe`: prüft, welche Auktionshaus-Funktionen der Client bietet (nichts wird gekauft)
- `/fwauction rezepte`: jedes Rezept aus dem Scan mit Grund, warum es (nicht) unter „Für mich“ steht (Protokoll) · every recipe of the scan with the reason it is (not) under "For me" (log)
- `/fwcraft`: Handwerksgewinn-Fenster; `/fwcraft auto`: automatisch mit dem Berufefenster öffnen ein/aus; `/fwcraft preis <Item-Link> <Kupfer>`: Händler-Einkaufspreis von Hand setzen; `/fwcraft reset`: resets the position (the window remembers its position since 0.9.2)

### Installation
Copy the folder `Freewood-Auction` to `World of Warcraft\_forever_\Interface\AddOns\`. New files only load after a full game restart; a `/reload` is enough only when existing files changed. To see errors: `/console scriptErrors 1`, then `/reload`.

### Notes

- Data is saved in `FreewoodAuctionDB`.

### License
GPL-3.0, see `LICENSE`.


**Kaufen als Maske / Buying as mask (0.7.0):** DE: Das Spiel sperrt den Kauf durch Addons. Ein Klick auf „Kaufen“ bei den Schnäppchen prüft live das Angebot, öffnet das Item in der Blizzard-Kaufansicht und trägt die Menge ein; „Kaufen“ klickst du selbst. EN: The client blocks addon purchases. The deals page checks the offer live, opens the item in Blizzard's buy view and fills in the quantity; you click "Buy" yourself.

**Märkte, Farben, Verlauf (0.8.0):** DE: Neue Seite „Märkte“: Hauptkategorien mit Symbolen und Unterkategorien aus den Item-Klassen des Spiels, Kursliste wie an der Börse (Preis, Änderung zum letzten Scan und zur Vorwoche, Menge, Mini-Verlauf, Kaufen als Maske), Kategorie-Index und Preisdiagramm beim Klick auf ein Item. Item-Namen stehen in Qualitätsfarbe, die Zeile unter der Maus wird hervorgehoben. Aufbewahrung einstellbar: Tage einzeln, Wochenend-Scans (Sa/So) einzeln für N Wochen, Werktage pro Woche zusammengefasst für N Wochen. EN: New "Markets" page: main categories with icons and sub-categories from the game's item classes, a stock-market style list (price, change since the last scan and last week, quantity, mini trend, buy as mask), a category index and a price chart per item. Item names use quality colours and the hovered row is highlighted. Retention is configurable: single days, weekend scans (Sat/Sun) kept individually for N weeks, weekdays summarised per week for N weeks.

**Für mich (0.9.0):** DE: Neue Seite „Für mich“ mit zwei Suchen. „Ausrüstung“ bewertet Waffen und Rüstung nach deiner Gewichtung der Werte (Zahlenfeld je Wert, Vorschlag je Klasse), bevorzugten Waffen und einer Stufen-Spanne und vergleicht mit dem, was du am jeweiligen Platz trägst; die größten Verbesserungen und das beste Preis-Punkt-Verhältnis sind hervorgehoben. „Berufe“ listet Rezepte, die du noch nicht kannst, nach Beruf und Skill-Stufe. Überall „Kaufen“ als Maske. Befehl `/fwauction charprobe` schreibt Lesetest ins Protokoll. EN: New "For me" page with two searches. "Gear" scores weapons and armour using your stat weights (number field per stat, class suggestion), preferred weapons and a level range, compares them with what you wear in that slot and highlights the biggest upgrades and best price per point. "Professions" lists recipes you cannot make yet, grouped by profession and skill band. "Buy" (mask) everywhere. `/fwauction charprobe` writes a read test to the log.

**Märkte: Wofür und wo kaufen (0.11.0):** DE: Die Liste ist schmaler, rechts steht eine Seitenleiste zum gewählten Item mit drei Abschnitten aus dem Codex: „Material für“ (Rezepte: Ergebnis, Menge, Beruf, Skill), „Quest-Item für“ (Stufe, ab Stufe) und „Beim Händler“ (Name, Gebiet, Preis; grün, wenn günstiger als im Auktionshaus). Je Abschnitt höchstens 8, darunter „+n weitere“. Tooltip beim Überfahren, Klick öffnet den Codex (Rezept: Ergebnis-Item, Quest, Händler). Unten ein Hinweis auf den Klick, der den Codex beim Item öffnet. Braucht Codex 0.50.0. Test: `texlua tests/markets_test.lua`. Im Spiel ungeprüft. EN: The list is narrower; on the right there is a side panel for the selected item with three sections from the Codex: "Material for" (recipes: result, quantity, profession, skill), "Quest item for" (level, from level) and "Sold by vendor" (name, zone, price; green if cheaper than in the auction house). At most 8 per section, then "+n more". Tooltip on hover, click opens the Codex (recipe: result item, quest, vendor). At the bottom a hint about the click that opens the Codex on an item. Needs Codex 0.50.0. Test: `texlua tests/markets_test.lua`. Not verified in game.

**Vergleich über dem Tooltip (0.10.2):** DE: Bei den Tooltips des Auktions-Moduls steht der Vergleich mit dem getragenen Item („Ausgerüstet“) jetzt über dem Haupt-Tooltip statt daneben; reicht der Platz oben nicht, darunter. Zwei Vergleiche (Ringe, Schmuck) werden gestapelt. Andere Tooltips des Spiels bleiben unverändert. EN: For the auction module's tooltips the comparison with the equipped item ("Equipped") now sits above the main tooltip instead of beside it; if there is not enough room above, below it. Two comparisons (rings, trinkets) are stacked. Other game tooltips are unchanged.

**Favoriten-Kärtchen (0.10.1):** DE: Name, Preis und Stern waren vom Rahmen verdeckt und sind jetzt sichtbar. Die Kärtchen sind so breit wie ihr Text (Name höchstens 170 Pixel, dann gekürzt), reihen sich nebeneinander und brechen in die zweite Zeile um; was danach nicht mehr passt, steht hinter „+n weitere“. EN: Name, price and star were covered by the frame and are now visible. Cards are as wide as their text (name at most 170 pixels, then shortened), flow side by side and wrap into the second row; whatever does not fit after that is behind "+n more".

**Märkte: Favoriten und Wochentage im Diagramm (0.10.0):** DE: Vor jedem Item steht ein Stern. Ein Klick heftet es als Favorit in die neue Leiste zwischen Suchzeile und Liste (für alle Charaktere, höchstens 16, bis zu zwei Zeilen, darüber hinaus ein Kärtchen „+n weitere“ mit Aufklappliste). Jedes Kärtchen zeigt Name, Preis und Änderung; Klick springt in die Kategorie, markiert das Item, scrollt hin und zeigt den Preisverlauf, Rechtsklick entfernt den Favoriten. Den Stern gibt es auch im Diagramm-Titel. Im Diagramm haben die Balken je Art eine eigene Farbe: Wochentag (gold), Wochenende (türkis), zusammengefasste Werktage einer Woche (dunkelgold). Unter jedem Balken steht „Mo“ … „So“ bzw. „KW 46“, beim Überfahren zeigt ein Tooltip Datum, Art, Durchschnitt, Niedrigsten und Menge. Unten rechts steht die Legende; Klick auf eine Farbe öffnet den Farbwähler, Rechtsklick stellt die Standardfarbe her. Die Tage zählen nach Weltzeit (UTC). Neue Bilder `Media/Star_Full.tga`, `Media/Star_Empty.tga` (Spiel nach dem Update neu starten). Test: `texlua tests/markets_test.lua`. Im Spiel ungeprüft. EN: Every item has a star in front. A click pins it as a favourite in the new bar between the search line and the list (for all characters, at most 16, up to two rows, beyond that a "+n more" card with a drop-down list). Each card shows name, price and change; click jumps to the category, selects the item, scrolls to it and shows the price history, right-click removes the favourite. The star is also in the chart title. In the chart, bars have a colour per kind: weekday (gold), weekend (turquoise), weekdays of a week summarised (dark gold). Below each bar there is "Mo" … "Su" or "W46"; hovering shows date, kind, average, lowest and quantity. The legend is at the bottom right; click a colour to open the colour picker, right-click restores the default. Days count in UTC. New images `Media/Star_Full.tga`, `Media/Star_Empty.tga` (restart the game after the update). Test: `texlua tests/markets_test.lua`. Not verified in game.

**Tooltip neben dem Fenster (0.9.4):** DE: In Märkte, Schnäppchen, Für mich und Einstellen erscheint der Item-Tooltip nicht mehr mitten im Fenster, sondern daneben, auf Höhe der Zeile und auf der Seite mit mehr Platz (rechts, wenn dort genug Raum ist). Der Vergleich mit getragenen Items hängt wie gewohnt am Tooltip. Ohne sichtbares Freewood-Fenster bleibt es wie bisher. Test: `texlua tests/tipowner_test.lua`. Im Spiel ungeprüft. EN: In Markets, Deals, For me and Post, the item tooltip no longer appears in the middle of the window but next to it, level with the row and on the side with more room (right if there is enough space). The comparison with equipped items stays attached to the tooltip as usual. Without a visible Freewood window nothing changes. Test: `texlua tests/tipowner_test.lua`. Not verified in game.

**Für mich, Rüstungsart und stabile Treffer (0.9.3):** DE: In den Einstellungen von „Für mich“ gibt es unter „Rüstungsart“ Häkchen für Stoff, Leder, Kette und Platte. Ohne Häkchen gilt wie bisher die Automatik (alles, was die Klasse tragen kann); mit Häkchen zeigt die Suche nur diese Stoffarten. Umhang, Schmuck und Schild sind nicht betroffen, Stoffarten, die die Klasse nicht tragen kann, werden ausgeblendet. Außerdem springt die Trefferzahl bei „Jetzt suchen“ nicht mehr zwischen zwei Werten: gelesene Itemwerte bleiben in der Sitzung gespeichert, ein noch nicht lesbares getragenes Item zählt nicht mehr als „0“ (das ließ fast alles wie eine Verbesserung aussehen), und das automatische Nachladen läuft nur, solange Items fehlen (höchstens 12 Mal). Test: `texlua tests/me_test.lua`. EN: In the settings of "For me" there is an "Armor type" group with ticks for cloth, leather, mail and plate. No tick keeps the automatic behaviour (everything the class can wear); ticks limit the search to those types. Cloaks, jewellery and shields are unaffected; types the class cannot wear are hidden. The result count no longer jumps between two values on "Search now": read item stats are kept for the session, an equipped item that cannot be read yet no longer counts as "0" (which made nearly everything look like an upgrade), and the automatic reload only runs while items are missing (at most 12 times). Test: `texlua tests/me_test.lua`.

## Tastenbelegung · Key bindings
**DE:** Unter Optionen > Tastaturbelegung gibt es einen eigenen Abschnitt für dieses Modul. Dort lässt sich eine Taste zum Öffnen und Schließen des Reiters belegen (zum Beispiel J für die Gilde). Ist der Reiter schon offen, schließt dieselbe Taste das Fenster. Nach der Installation einmal das Spiel neu starten, damit die neue Datei Bindings.xml gelesen wird.
**EN:** Options > Key Bindings has its own section for this module. Bind a key to open and close the tab (for example J for the guild). If the tab is already open, the same key closes the window. Restart the game once after installing so the new Bindings.xml file is read.

**Fremde Bibliotheken · Third-party libraries:** `Libs/LibStub` (Public Domain), `Libs/LibAHTab` (MIT, © plusmouse, https://github.com/Auctionator/LibAHTab, siehe `Libs/LibAHTab/LICENSE.txt`).
