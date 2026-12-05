# Kaboom Capital (Ordner `KaboomCapital/`) – Arbeitsgrundlage für Claude

> Seit 1.60.1-12 heißt das Addon im Spiel **Kaboom Capital** und gehört zur Kaboom-Familie.
> Seit 1.60.1-13 heißt auch der Ordner `KaboomCapital`. Intern bleiben globale Tabelle `ScalableLoot`, SavedVariables-Name `ScalableLootDB` und `/sloot`.
> Die Speicherdatei heißt nach dem Ordner: Umzug = WTF\Account\<Konto>\SavedVariables\ScalableLoot.lua → KaboomCapital.lua (WoW vorher beenden). Beim Start warnt Core.lua, wenn keine Daten da sind (`FB.freshDB`) oder der alte Ordner ScalableLoot noch geladen ist.
> `Kaboom.lua` (zuletzt geladen, `## OptionalDeps: KaboomKit`) bindet an KaboomKit an: Eintrag in `/kaboom`, Preisquelle „Kaboom Capital“ für `Kit.Price`, Fehler zusätzlich in der gemeinsamen Liste, Stil/Schriftgröße gemeinsam (erste Übernahme merkt sich `KaboomKitDB.capitalSynced`). Ohne KaboomKit läuft es allein.
> Bis 1.60.1-11 lag der Code im Repo `scalableloot` (Zweig `portfolio`); dieses Repo ist jetzt nur noch Archiv.
> Regeln zu Ordnerzugriff/Repo-Zweigen unten stammen aus dem alten Repo; Entwicklung läuft jetzt in `kaboom-ecosystem`.

WoW-Addon zur Auktionshaus-Analyse: Preis- und Bestandsverlauf, Wunschpreis, eigene Käufe/Verkäufe, Tooltip-Infos.
Ursprünglich aus „Felsenblick“ entstanden; seit 1.5.2 (04.12.2026) ist der gesamte Code eigenständig neu geschrieben (gleiches Verhalten, gleiche gespeicherte Daten, belegt mit Vergleichstests in `tools/test/`).

## Aufbau des Repos
- `KaboomCapital/` – **nur** die Addon-Dateien. Genau dieser Ordner kommt in `Interface\AddOns\` und in das Release-ZIP.
- Alles außerhalb davon (CLAUDE.md, README, docs/, tools/, .github/) bleibt privat im Repo und wird nie weitergegeben.

## Spiel-Client
- Client-Ordner `_forever_` (nicht `_retail_`), `.toc`: `## Interface: 16001`
- Installiert unter `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\ScalableLoot`
- Chatbefehle: `/sloot`, `/sloot fehler`, `/sloot fehler leer`, `/sloot name` (zeigt die Namensquellen), `/sloot bestand <Name|ID>` (Rohzahlen je Lagerort), `/sloot mastercraft` (übernimmt Einkaufspreise aus `MastercraftDB.costs["Server-Fraktion"][itemID] = {{q,c,t,m}}`, nur lesend, nur wenn Mastercraft aktiv; läuft auch automatisch 8 s nach dem Laden, abschaltbar `opt.mcImport`, bereits übernommene Posten in `R.mcSeen`), `/scalableloot`
- WoW Forever: Charaktere haben Vor- und Nachnamen. `FB.CharKey()` = „Vollname - Realm“; alte Schlüssel mit nur dem Vornamen werden beim Einloggen des Charakters umgezogen (inv, chars, trades, exclude)
- SavedVariables: `ScalableLootDB` (account-weit)

## Ladereihenfolge (.toc)
Core → History → Trades → Inventory → Scanner → Widgets → Window → Analyse → Portfolio → Options → Tooltip → Kaboom.
Intern heißt die globale Tabelle in jeder Datei `FB`.

| Datei | Aufgabe |
|---|---|
| Core.lua | Event-System (FB:On), interne Nachrichten (FB:Listen/FB:Fire: LOADED, LISTS, DATA), Fehlerprotokoll, Formatierung, Item-Hilfen, Analyse-Liste (max. 100), Tags, DB-Init, Chatbefehle |
| History.lua | Verlauf je Gegenstand: Stundenwerte 32 Tage, danach Tageswerte 400 Tage; Statistiken, „typischer Tag“ |
| Trades.lua | Eigene Käufe (beobachtet im Standard-AH, Käufer-Rechnungen im Briefkasten, Händlerkäufe mit Gold), Verkäufe aus AH-Rechnungen; `T:Cost` = gleitender Durchschnittspreis (Average Costing): Kauf mischt den Preis, Verkauf senkt nur die Menge |
| Inventory.lua | Bestände je Charakter: Taschen (Login/Änderung), Bank + Kriegsmeutenbank (beim Öffnen), Post (beim Öffnen des Briefkastens), eigene Auktionen (beim AH-Öffnen); Portfolio-Berechnung (Preis = Fraktions-AH) |
| Scanner.lua | Alle 10 Min. Abfrage der beobachteten Gegenstände (40 je Runde), nur bei offenem AH + Fenster; Komplettscan aller Auktionen (ReplicateItems, max. alle 15 Min., automatisch höchstens 1×/Std.) |
| Widgets.lua | Eigenes UI-Baukastensystem (Buttons, Eingaben, Listen, Menüs, Diagramme …) |
| Window.lua | Hauptfenster, Reiter am Blizzard-AH, „AH-Vergleich“ (nur Listen-Gegenstände ohne Archiv, Fraktions- vs. neutrales AH, ≥ 5 % Unterschied, Preise ≤ 30 Tage, mit Datenalter; Spalte „nach Gebühr“ = Gewinn je Stück beim Weiterverkauf im anderen AH, Gebühr `CUT` Fraktion 5 %, neutral 10 % laut Dave) |
| Analyse.lua | Hauptseite: Liste (Sortierpfeil je Gruppe, `opt.groupSort`), „Kaufgelegenheiten“ unter den Gruppen (bis zu 25 aus `H:Deals`, 5 sichtbar, Mausrad blättert `A.dealOffset`, Umschalter Liste/Alle `opt.dealScope`: Alle = zusätzlich Komplettscan-Gegenstände mit Schnitt ≥ 10g, ≥ 30 % Sturz, ohne Schrott (Qualität grau, Klasse Plunder, Preis < 2× Händlerpreis, unbekannte Qualität); eigene Scans, ersatzweise Auctionator-Tage am Fraktions-AH, Vergleich 24 Std oder 7 Tage `opt.dealRange`, abschaltbar `opt.deals`), darunter „Verkaufsgelegenheiten“ (seit 1.4.0: `H:Deals(n, mode, scope, "up")`, Preis ≥ 15 % über Schnitt bzw. ≥ 30 % bei Alle; eigener Bestand aller Charaktere aus `H.OwnedCounts()` (Taschen, Bank, Post, ohne eigene Auktionen) wird immer geprüft und steht oben, Zeile zeigt Preis, +%, Erlös nach 5 % Gebühr; Blättern `A.sellOffset`, gleiche Umschalter wie Kaufgelegenheiten), darunter „Preiswarnung“ (`A.Alerts`: alle Listen-Gegenstände mit Preiswarnung = Feld `wish`, erreichte oben; Glocke neben +TAG öffnet den Editor), Diagramme (Preis mit Ø 7 Tage `opt.chartAvg`, Hoch/Tief `opt.chartHL`, Angebot-Balken `opt.chartSupply`), Preiswarnung-Editor, „Wann ist es billig?“ |
| Portfolio.lua | Portfolio-Seite (Standard beim Öffnen): Gesamtwert, Wertentwicklung, Tabelle (Stück, Ø Kauf = `T:Cost`, Einkaufswert, Preis, Wert, G/V in Gold, 7 Tage; Summe über alle mit bekanntem Einkauf), Verteilung nach Tag/Charakter; Segment „Divers“ = alle Gegenstände außerhalb der Liste mit Komplettscan-Preis (ohne Ausrüstung/Waffen) |
| Options.lua | Optionen: Allgemein, Tags, Tooltip, Geschäfte, Bedienung (Führung im echten Fenster `FB.Tour`: `TOURS` mit Schritten {prep, t = Ziel aus `FB.TT` oder Funktion, text, wait}; Abdunkeln außer Ziel, Leuchtrahmen, Sprechblase; ein „?“-Knopf oben rechts direkt unter dem Schließen-X öffnet die Auswahl aller Führungen (`FB.Tour.Menu`); Ziele tragen die Seiten in `FB.TT` ein), Fehlerbericht (Selbsttest inkl. Test-Tooltip, kopierbarer Text ohne Charakternamen; `/sloot bericht`, `/sloot hilfe`) |
| Tooltip.lua | Zusatzzeilen im Tooltip, nur aus gespeicherten Daten; `T.stat` zählt Aufrufe/Gründe für den Fehlerbericht |

## Speicherdaten
Seit 1.12.0 liegen die `realms` bei vorhandenem KaboomKit nicht mehr in `ScalableLootDB`, sondern in `KaboomCapitalData.realms` (SavedVariables von KaboomKit), gemeinsam mit Capital Lite. `FB.ShareRealms(db)` in Core.lua zieht beim Start um bzw. ergänzt (größere Sammlung bleibt Grundlage, die andere füllt Lücken je Gegenstand), lässt die eigenen Daten eine Sitzung als `realmsBackup` stehen und löscht sie, sobald sie aus der Kit-Datei zurückkamen. `db.realms` wird per Metatabelle bereitgestellt und nie in `ScalableLootDB` gespeichert. Ohne Kit: eigene Datei wie früher (`db.sharedRealms` + leer → Warnung).
```
ScalableLootDB = { version, opt = { fontScale, tooltip, trades, window, estimateLine }, tags, nextTag, errors,
  realms["Realm - Fraktion"] = { analyse, hist[itemID] = { h[Stunde] = "min,avg,np,q,nq,inn,out", d[JJJJMMTT] = …, last },
                                 histNeutral[itemID] = { gleicher Aufbau wie hist },
                                 trades = { {t,c,k=b|s,i,n,q,m,s=nil|"p"(Post)|"h"(Händler)|"mc"(Mastercraft),mm} }, chars, seenMail,
                                 inv["Name - Realm" | "#Kriegsmeute"] = { money, bags = {[id]=n}, bank = {[id]=n}, bankG (Spielzählung, Liste), bankM (Spielzählung, alle anderen mit Komplettscan-Preis), mail = {[id]=n}, ah = { faction|neutral = {[id]=n} }, cls (Klasse), tb, tk, ta, tp },
                                 scanAt = { faction, neutral } = letzter Scan je AH (seit 1.6.2), pfDays[JJJJMMTT] = Depotwert in Kupfer, pfHours, pfGoldDays/pfGoldHours (Goldanteil je Tag/Stunde, seit 1.7.0, Stunden 48 h)[Stunde] = Depotwert je Stunde (seit 1.6.0, 48 Std. aufgehoben, für „24 Std“ im Portfolio),
                                 full / fullNeutral[itemID] = { p, q, t, d[JJJJMMTT] = "min,menge" } (Komplettscan, 30 Tage) },
  recipes["Beruf:Rezept"] = { n, p, r = {Reagenz-IDs}, c = {Charaktere} } (account-weit, für „Verwendet in“) }
```
`hist` = Fraktions-AH (alte Daten), `histNeutral` = neutrales AH (Gadgetzan, Beutebucht, Ewige Warte). Welches AH offen ist, erkennt History.lua beim Öffnen am Ort (`H.DetectHouse`). Liste, Tags und Geschäfte sind gemeinsam.
Stundenzeilen mit 8. Feld `,1` sind aus Auctionator übernommen (eine Zeile pro Tag um 12 Uhr, nur für vergangene Tage ohne eigene Daten; ein eigener Scan an dem Tag löscht die importierte Zeile, weil Auctionator Fraktions- und neutrales AH mischt). Sie zählen nicht für Bestand-nach-Uhrzeit. Import nur lesend aus `AUCTIONATOR_PRICE_DATABASE` (Felder l/h/a je Tag), abschaltbar über `opt.aucImport`; Test im Spiel mit `/sloot auctionator`. Zusätzlich wird bei jedem Login (12 s) eine Kopie der Auctionator-Tage der letzten 32 Tage für alle Gegenstände in `R.aucCopy[itemID][JJJJMMTT] = "lo,menge"` angelegt (`H:CopyAuctionator`), damit Auctionator deaktiviert werden kann; `H.AucByDate` liest live oder aus der Kopie.

## Arbeitsregeln
- **Keine Kommunikation nach außen:** keine Addon-Nachrichten, kein Chat, keine Post, kein Ausführen von empfangenem Code. Funktionen, die Daten teilen, nur offen dokumentiert und abschaltbar.
- **Keine automatischen Käufe/Verkäufe:** Das Addon beobachtet nur.
- **Shift-Linksklick** auf Gegenstände in ScalableLoot setzt den Namen ins AH-Suchfeld (`FB:ShiftItem`, Scanner.lua). Gegenstände außerhalb der Liste werden nur über das Menü „Zur Liste hinzufügen“ aufgenommen, nie per einfachem Klick.
- **Sprache:** Oberfläche Deutsch; Code-Stil wie bisher (FB-Tabelle, Widgets aus Widgets.lua).
- **Testen:** Claude kann nicht im Spiel testen. Geänderte .lua → `/reload`; neue Dateien in der .toc → WoW-Neustart. Fehler mit `/sloot fehler` auslesen und zurückmelden.
- **Testversionen:** Neue Stände immer in einem eigenen Zweig entwickeln und die geänderten Dateien aus `ScalableLoot/` ohne Rückfrage direkt in den AddOns-Ordner von Dave kopieren (Ordnerzugriff in der Claude-App). Die letzte getestete Version bleibt in `main` und ist jederzeit zurückholbar. Nur Addon-Dateien kopieren, nie Notizen oder Entwicklungsdateien.
- **Versionen:** Erst im Spiel testen, dann in `main` übernehmen und als Version markieren.
- **Versionsnummern:** Seit 1.0.0 (Neustart als Kaboom Capital) normale Nummern `Major.Minor.Patch`, siehe CLAUDE.md. Bis 1.60.1-13 galt `<Patch>-<NN>`, davor 1.1.xx.
- **Gespeicherte Daten bleiben erhalten:** Spieler bekommen neue Versionen per ZIP und überschreiben nur den Addon-Ordner. Deshalb den Namen `ScalableLootDB` und den Dateinamen nie ändern. Neue Felder immer mit Standardwert ergänzen. Wenn sich das Format ändert, `db.version` erhöhen und alte Daten beim Laden umwandeln (Migration in Core.lua), nie verwerfen.
- **Weitergabe:** Nur der Ordner `ScalableLoot/` (Release-ZIP). Notizen und Entwicklungsdateien nie in diesen Ordner legen.

## Offene Punkte (Stand 03.12.2026)
- **Bedienung:** seit 1.60.1-09 als Führung im echten Fenster umgesetzt; Dave testet, Texte/Schritte nach seinem Feedback anpassen.
- **Kaufgelegenheiten prüfen (04.12.):** schauen, ob sich die Liste mit eigenem Verlauf (ohne Auctionator) ordentlich füllt.
- Kauf- und Verkaufshistorie (Daves Wunsch, 04.12.2026): eigene Ansicht mit allen Käufen und Verkäufen, geplant.
- Gebühr neutrales AH im AH-Vergleich steht auf 10 % (Daves Angabe), Classic wäre 15 %; im Spiel prüfen.

## Suche außerhalb der Liste (seit 1.2.0)
- Suchfeld findet ab 2 Zeichen auch Gegenstände mit gespeicherten Preisen (R.hist, R.histNeutral, R.full, R.fullNeutral), die nicht in der Liste stehen: Gruppe „Nicht auf deiner Liste“, Vorschau ohne Listen-Knöpfe, Knopf „Zur Liste hinzufügen“.
- Hinzufügen ohne offenes AH setzt `e.favPending`; beim nächsten AH-Besuch setzt `FB:FlushFavorites()` den Favoriten-Stern (`C_AuctionHouse.SetFavoriteItem`), nur mit `opt.favSync`.
- Gegenstände ohne eigenen Stunden-Verlauf (nie per Liste gescannt) zeigen Preis und Diagramm aus den Tageswerten des Komplettscans (`H:Row`/`H:Last` fallen auf `R.full[id].d` zurück, ein Punkt pro Tag), seit 1.2.1.


## AH-Vorschau (seit 1.9.0)
Hook auf `AuctionHouseFrame:SelectBrowseResult` (Analyse.lua, Ende). Capital offen → `A.ShowItem(id)` (Vorschau-Eintrag in `A.previews`, wenn nicht auf der Liste). Capital zu → Fenster `KaboomCapitalPeek` rechts am AH (`FB.AHPeek`, Graph aus `History:Series`/`History:Daily`). Abschaltbar über `opt.ahPeek = false`.
