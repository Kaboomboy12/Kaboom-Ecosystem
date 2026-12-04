# Kaboom – Arbeitsgrundlage für Claude

Familie von WoW-Addons im selben Look. Grundlage ist der Baukasten aus Kaboom Capital (früher ScalableLoot) (Widgets.lua, Window.lua).

## Aufbau des Repos
- Jeder Ordner mit `.toc` = ein Addon, kommt 1:1 nach `Interface\AddOns\` und ins Release-ZIP.
- Alles andere (CLAUDE.md, README, tools/, .github/) bleibt privat und kommt nie in einen Addon-Ordner.

## Spiel-Client
- Client-Ordner `_forever_`, `.toc`: `## Interface: 16001`
- Installiert unter `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`

## KaboomKit (Baukasten)
- Globale Tabelle `KaboomKit` (in den Dateien `local Kit = KaboomKit`), SavedVariables `KaboomKitDB` (opt.style, opt.fontScale, errors, window)
- Ladereihenfolge: Core → Widgets → Window → Paper → Hub
- `Kit.NewAddon(name, { title, desc, icon, open })` → Objekt mit `On`, `Listen`, `Fire`, `Print`, `Call`, `SafeUpdate`; Fehler landen unter dem Addon-Namen in der gemeinsamen Fehlerliste
- `Kit.W` = Widgets (Label, Box, Button, Input, MoneyInput, Check, Seg, Tip, List, Menu, Chart, AcceptLinks, MinimapButton, CloseButton, SizeGrip), Farben in `Kit.W.C`
- Pergament im Quest-Stil (Paper.lua, nach FrameXML QuestMapFrame.DetailsFrame): `W.Paper` (Atlas QuestDetailsBackgrounds + Rahmen questlog-frame), `W.PaperTop` (questlog-reward-top-frame), `W.PaperTitle` (QuestTitleFont), `W.PaperText` (QuestFont), `W.PaperInput` (Schreiblinie), `W.PaperPlaceholder`, `W.PaperCheck` (UI-CheckBox wie in den Spiel-Optionen), `W.PaperTextButton`, `W.PaperRule`, `W.PaperBand` (Belohnungen-Leiste, .title/.text), `W.PaperNote`, `W.PaperTabs` (Register als edle Leder-Etiketten mit runder Wimpelspitze am rechten Fensterrand, Media/tab_leather.tga + Naht aus ungefärbtem Naturgarn Media/tab_thread.tga; **Kanten glatt und sauber (keine Wellen, nichts Ausgefranstes); Länge fest und kurz (96×48 px), nie mit dem Namen mitwachsen lassen** – lange Namen zweizeilig, voller Name im Tooltip), `W.PaperStrike(fs)` (Bleistift-Durchstreichen, Media/strike.tga; Grafiken erzeugt mit tools/make-*.py); Farben aus GetMaterialTextColors("Parchment"); jede Grafik mit Ersatz, falls der Client sie nicht hat
- Stil „Modern“: alle Paper-Bausteine schalten automatisch auf flach/dunkel um (`W.PaperModern()`), mit heller Standardschrift, schlichten Registern (farbiger Streifen links) und geradem Strich; Klassisch bleibt Pergament/Leder
- Minikarte: Kaboom-Bombe unten rechts (315°), Linksklick `/kaboom`, Rechtsklick Menü mit allen Addons (`a.open`). Jedes Addon meldet seinen eigenen Knopf mit `A:MinimapOption(get, set)`; die Übersicht (Aussehen) zeigt dafür je einen Schalter. Belegt: Looter 115°, Notizen 160°, Capital 205°, Würfel 250°, Kit 315°
- `Kit.NewWindow(A, opts)` = Hauptfenster mit Reitern (Klassisch/Modern), `:AddPage`, `:Show`, `:Toggle`, `:BarAdd`, `:SetStatus`
- Preise: Quellen melden sich mit `Kit.RegisterPriceSource(name, fn, prio)` (Capital 80, Capital Lite 60), alle anderen fragen `Kit.Price(itemID)`
- Händlerpreise (seit 0.13.0, `Kit.API = 2`): `Kit.VendorBuy(itemID)` = Einkaufspreis beim Händler, gelernt beim Öffnen eines Händlers (`KaboomKitDB.vendor`), sonst feste Richtwerte für Fäden
- Chatbefehle: `/kaboom`, `/kaboom fehler`, `/kaboom fehler leer`

## Neues Addon anlegen
- Ordner `KaboomXyz/`, `.toc` mit `## Dependencies: KaboomKit` und eigener `## SavedVariables`
- Erste Zeile jeder Datei: `local Kit = KaboomKit` und `local A = Kit.addons.KaboomXyz` (bzw. in der ersten Datei `Kit.NewAddon(...)`)
- Nur Widgets aus dem Baukasten verwenden, damit der Look gleich bleibt. Fehlt ein Baustein, kommt er in den Baukasten, nicht ins Addon.

## Arbeitsregeln
- **Keine Kommunikation nach außen:** keine Addon-Nachrichten, kein Chat an andere, keine Post, kein Ausführen von empfangenem Code.
- **Keine automatischen Käufe/Verkäufe:** Addons beobachten nur.
- **Sprache:** Oberfläche Deutsch.
- **Testen:** Claude kann nicht im Spiel testen. Syntax mit `luac5.1 -p` prüfen. Geänderte .lua, Grafiken → `/reload`; neue .lua in der .toc oder neues Addon → WoW-Neustart. Fehler mit `/kaboom fehler`.
- **Versionen:** Jedes Addon hat eine eigene Versionsnummer `Major.Minor.Patch` (z. B. 1.2.3) in `## Version:` der .toc und hängt nicht an der WoW-Version. Fehlerbehebung → Patch +1, neue Funktion → Minor +1, große Umstellung → Major +1. Die Spielversion steht nur in `## Interface: 16001` (Forever-Client, alle TOCs gleich). Erst im Spiel testen, dann als Version markieren.
- **Lieferung an Dave:** Änderungen direkt in Daves AddOns-Ordner schreiben (Rechner „basis“, Ordnerzugriff `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`, mit `device_commit_files` oder `device_bash`), nur die geänderten Addon-Ordner/Dateien. Keine ZIPs, außer Dave fragt danach. Danach nur kurz sagen: Standard ist `/reload` (reicht auch für neue Grafiken und geänderte .toc-Werte, im Spiel bestätigt). Neustart nur verlangen, wenn sicher nötig (neues Addon, neue .lua-Datei in der .toc-Liste); im Zweifel „/reload, falls nicht sichtbar: Neustart“. Nichts in den Ordner legen außer Addon-Dateien.
- **GitHub-Sicherung:** Jede Änderung sofort einzeln committen (klare Nachricht) und pushen, danach in `main` übernehmen (PR mergen), damit der Verlauf auf GitHub immer vollständig ist. Nie mehrere Änderungen ungesichert sammeln.
- **Abhängigkeiten (für CurseForge):** Jedes Addon, das den Baukasten nutzt, hat `## Dependencies: KaboomKit`, Kann-Abhängigkeiten (z. B. KaboomCapital als Preisquelle) unter `## OptionalDeps`, in `## Notes` „Benötigt: Kaboom Kit.“ und `## Category: Kaboom`. Erste Datei prüft `Kit.API` und meldet sich im Chat, statt abzustürzen; weitere Dateien brechen still ab, wenn `Kit.addons.<Name>` fehlt. Je Addon `docs/curseforge/<Addon>.md` (Benötigt/Empfohlen) und `tools/pkgmeta/<Addon>.pkgmeta` pflegen; Details in `docs/CurseForge.md`.
- **Baukasten-Änderungen** dürfen bestehende Addons nicht brechen: Schnittstelle nur erweitern; wenn doch nötig, `Kit.API` erhöhen.

## Addons
| Ordner | Was | Befehle | SavedVariables |
|---|---|---|---|
| KaboomCapital | **Kaboom Capital**: AH-Analyse (früher ScalableLoot). Ab 1.0.0 (Neustart) normale Versionsnummern wie alle Kaboom-Addons. Eigene Regeln und Datenformat: siehe `docs/KaboomCapital.md`. Nutzt (noch) eigene Widgets.lua/Window.lua; `Kaboom.lua` bindet an KaboomKit an, Goldmünze an der Minikarte öffnet das Portfolio (`opt.minimapButton`, `opt.minimap.angle`) | `/sloot` | `ScalableLootDB` (Name nie ändern) |
| KaboomNotes | Reiter To-dos (mehrere Listen als farbige Register rechts, Häkchen, eine Eingabezeile mit Enter) und Notizen (mehrere freie Notizen, ebenfalls als Register), Pergament im Quest-Stil; Erinnerung beim Einloggen / im Ruhegebiet **nur, wenn etwas drinsteht** (offene Aufgabe oder Notiztext; einzige Ausnahme: allererster Start, `db.welcomed`); Option „Jeder Charakter hat eigene To-dos und Notizen“ (`opt.perChar`, Daten je Charakter in `db.chars[UnitGUID]`, gemeinsame bleiben in `db`, `N.d` = aktuelle Daten, beim Umschalten geht nichts verloren); Schriftrolle an der Minikarte (`Kit.W.MinimapButton`) | `/notiz`, `/notiz Text` | `KaboomNotesDB` (version 2: opt, sheets = To-do-Listen, cur, notes, curNote, chars, welcomed, window, minimap) |
| KaboomLooter | **Kaboom Looter**: Farm-Zähler (Zeit, Gold, Wert der Beute über `Kit.Price`, sonst Händlerpreis, Gold/Stunde, teuerster Fund, Liste). Start/Pause/Stop: **Pause** startet beim nächsten Kampf (`PLAYER_REGEN_DISABLED`) von selbst wieder, **Stop** nicht. Gold zählt nur aus Beute (Beutefenster offen oder Beute-Geld-Meldung), keine Quest/Verkäufe | `/looter` (`start`, `pause`, `stop`, `reset`) | `KaboomLooterDB` (version 1: opt (list, vendor, shown, alpha), window, s = Sitzung: state, elapsed, startedAt, money, items, hidden) |
| KaboomProfessions | **Kaboom Professions**: im offiziellen Berufefenster (neu `ProfessionsFrame` über C_TradeSkillUI, alt `TradeSkillFrame`/`CraftFrame`) unter dem Rezept drei schlichte Zeilen **ohne Rahmen/Pergament, in der Fensterschrift** (Vorbild Mastercraft, seit 0.2.0): Herstellungskosten, AH-Preis des fertigen Gegenstands (× hergestellte Menge), Gewinn grün/rot mit „nach Gebühr“; Einzelpreise der Zutaten im Tooltip; Gewinnspalte in der Rezeptliste. Zutaten: Händlerpreis über `Kit.VendorBuy`, sonst `Kit.Price`; fehlt ein Preis → „–“. Kein eigenes Fenster, kein Minikarten-Knopf | `/kprof` (`kasten`, `liste`), `/berufe` | `KaboomProfessionsDB` (version 1: opt (panel, column); vendor nur noch Altbestand aus 0.1.0) |
| KaboomCapitalLite | **Kaboom Capital Lite**: nur AH-Preise für Professions/Looter, ohne Verlauf/Analyse. Komplettscan (ReplicateItems) beim AH-Öffnen höchstens 1×/Std., Knopf „Komplettscan“ über dem AH-Fenster, Preise beim Stöbern (Browse-Ergebnisse, Commodity-Suche). Meldet sich als Preisquelle (60). **Ist das volle KaboomCapital geladen, bleibt Lite ganz aus** (keine Scans, keine Preisquelle, einmalige Chat-Meldung) | `/clite` (`scan`, `auto`) | `KaboomCapitalLiteDB` (version 1: opt (fullAuto, warned), realms["Realm - Fraktion"] = { p[itemID] = Kupfer, t[itemID] = time(), fullAt, fullN }) |
| KaboomRolls | **Kaboom Greed/Need Observer**: Fenster zur Würfelrunde bei Gruppenbeute: wer Bedarf/Gier/Entzaubern/Passen gewählt hat, Wurf, Gewinner (Münze), wer noch nicht gewürfelt hat (Gruppe beim Start der Runde). Quelle `START_LOOT_ROLL` + `CHAT_MSG_LOOT`, Muster aus den Spieltexten `LOOT_ROLL_*` (auch `%1$s`). Öffnet von selbst ab `opt.minQuality` (Standard grün), schließen nur von Hand; blättern durch die letzten 30 Runden; Würfel an der Minikarte (250°) ; Testwurf mit 5 erfundenen Spielern (`R:Test()`, auch im Zahnrad-Menü) | `/wuerfel`, `/rolls` (`test`, `leer`) | `KaboomRollsDB` (version 1: opt (minQuality, button), drops = { rollID, link, itemID, icon, quality, name, count, at, ends, done, winner, allPassed, list = { name, class, choice, roll, won } }, window, minimap) |
