# Kaboom Kit – Änderungen

## 0.24.0

- Neu: eigene Rückfrage-Fenster (Name eingeben, Ja/Nein) statt der Spiel-Dialoge, die andere Fenster blockieren konnten
- Taskmanager: Durchschnitt der eigenen Zeile wird wieder angezeigt

## 0.23.1

- Gemeinsamer Speicher für Capital/Lite wird jetzt sicher erkannt (das Spiel verrät die Speicher-Liste der .toc nicht)

## 0.23.0

- Neuer gemeinsamer Speicher für Kaboom Capital und Capital Lite (KaboomCapitalData)

## 0.22.0

- Fehlerliste: Klick auf einen Fehler zeigt ihn unten samt Stelle im Code markiert, Strg+C kopiert ihn
- Knopf „Alle kopieren“ für alle Fehler auf einmal

## 0.21.0

- Kopierfeld kann auch beschreibbar sein (zum Einfügen von Text)

## 0.20.2

- Englischer und deutscher Name in der AddOn-Liste (deutsches Spiel zeigt den deutschen)

## 0.20.1

- Wenn das Spiel einen Aufruf eines Kaboom-Addons sperrt („wurde geblockt“), steht jetzt in /kaboom fehler, welche Funktion es war

## 0.20.0

- Register (W.PaperTabs) können ein Symbol links tragen

## 0.19.1

- Vorschläge beim Tippen suchen erst, wenn kurz keine Taste mehr kommt (schont die Leistung)

## 0.19.0

- Neuer Baustein: Vorschläge beim Tippen unter einem Eingabefeld (für den Abenteuerrucksack)

## 0.18.0

- Taskmanager: eigene Zeile „Kaboom Taskmanager“. Was das offene Fenster selbst kostet, wird von Kaboom Kit abgezogen und extra gezeigt

## 0.17.3

- Schneller: Ereignisse aller Kaboom-Addons werden ohne Zwischenfunktion und Tabelle je Aufruf weitergereicht

## 0.17.2

- Taskmanager: Hänger zählen ohne die Ladephase nach Einloggen oder /reload; Hinweis, dass die Kit-Zeile auch die Ereignisse der Kaboom-Addons enthält

## 0.17.1

- Taskmanager: Speicher wird nur noch beim Öffnen und auf Knopfdruck gemessen (die Messung ließ das Spiel kurz stocken und erschien als „Hänger“ bei Kaboom Kit); zeigt jetzt, was der Taskmanager selbst kostet

## 0.17.0

- Neu: Taskmanager (Knopf im Reiter „Addons“ oder `/kaboom task`): Rechenzeit und Speicher aller geladenen Addons, auch fremder; misst nur bei offenem Fenster; Rechtsklick schaltet ein Addon nach dem Neuladen ab

## 0.16.2

- Kern und Baukasten (Widgets) von Grund auf neu geschrieben, Punkt- und Strichgrafik neu erzeugt (gleiche Funktion, gleiche gespeicherte Daten)

## 0.15.0 – erste Veröffentlichung

- Gemeinsamer Baukasten aller Kaboom-Addons: Stil Klassisch (Pergament/Leder) und Modern (flach/dunkel)
- Übersicht `/kaboom` mit allen installierten Kaboom-Addons, Kaboom-Bombe an der Minikarte mit Addon-Menü
- Gemeinsame Fehlerliste (`/kaboom fehler`), Preis-Schnittstelle für Auktionshaus- und Händlerpreise
- Bausteine: echter WoW-Fensterrahmen, Pergament im Quest-Stil, Leder-Register, Listen, Menüs, Diagramme, Suchfeld mit X

Frühere Zwischenstände waren nicht öffentlich (nur Tests im Spiel).
