# Kaboom Capital – Änderungen

## 1.12.2

- Tooltip: Umschalt-/Alt-Taste baut nur noch Gegenstands-Tooltips neu und nie im Kampf (verhinderte Fehler bei Zauber-Tooltips)
- Tooltip rechnet beim Draufhalten nicht mehr mehrmals pro Sekunde alles neu
- Diagramm im Tooltip stürzt bei besonderen Tooltips nicht mehr ab

## 1.12.1

- Umzug in den gemeinsamen Speicher fand nicht statt (Kit wurde nicht erkannt); jetzt klappt das Teilen mit Capital Lite

## 1.12.0

- AH-Daten liegen jetzt im gemeinsamen Speicher von Kaboom Kit und werden mit Capital Lite geteilt: nichts doppelt, Wechsel zwischen Capital und Lite ohne Datenverlust
- Sicherer Umzug: die alten Daten bleiben eine Sitzung lang als Sicherung stehen

## 1.11.0

- AH-Graph in eigene Datei (Peek.lua), damit Capital Lite ihn mitnutzen kann; aktualisiert sich jetzt bei neuen Daten

## 1.10.4

- Portfolio-Diagramm: Gold ist jetzt die goldene Linie, Gesamtwert die blaue

## 1.10.3

- In der AddOn-Liste unter Kaboom Kit eingerückt

## 1.10.2

- Englischer und deutscher Name in der AddOn-Liste (deutsches Spiel zeigt den deutschen)

## 1.10.1

- AH-Vorschau: Knopf Linie/Balken sitzt jetzt oben neben dem X und verdeckt „In Capital“ nicht mehr

## 1.10.0

- AH-Vorschau: Knopf „Balken“/„Linie“ schaltet die Darstellung um (wird gemerkt)

## 1.9.0

- AH-Vorschau: Artikel im Auktionshaus anklicken → ist Capital zu, erscheint rechts am AH ein kleiner Preis-Graph (24 Std / 7 Tage / 30 Tage, Knopf „In Capital“); ist Capital offen, springt es selbst zum Artikel, auch wenn er nicht auf der Liste steht

## 1.8.0

- Tooltip: neue Zeile „Bestand AH 7 Tage“ zeigt, ob der Bestand im AH zunimmt oder abnimmt (mit Prozent und Stückzahlen), abschaltbar in den Optionen
- Neue Tooltip-Zeilen erscheinen an ihrem Platz statt ganz unten

## 1.7.1

- Tooltip: AH-Namen in Farbe (Horde rot, Allianz blau, Neutral gelb)
- Tooltip: „Bestand“ heißt jetzt „Bestand AH“
- Tooltip: Händler- und AH-Preis (nach Gebühr) nebeneinander, darunter die Empfehlung („Lieber ins AH: … mehr“)

## 1.7.0

- Portfolio-Diagramm: Gelb = Gesamtwert (Gold plus Waren), Blau = davon Gold; der Abstand ist der Wert der Waren. Die alte blaue Linie „nur Preise“ entfällt (sie lief immer auf den heutigen Wert zu)
- Goldanteil wird ab jetzt je Tag und Stunde gespeichert

## 1.6.3

- Kaufgelegenheiten, Verkaufsgelegenheiten und Preiswarnung sind beim Start zugeklappt
- Ohne Artikel auf der Liste: Abstand zwischen den Abschnitten, damit sich die Hinweise nicht überlappen
- Horde-AH / Neutrales AH führen aus den Optionen zurück zur Hauptseite

## 1.6.2

- Kopfzeile zeigt immer den letzten Scan beider Auktionshäuser (Uhrzeit, ältere mit Datum), auch fern vom AH

## 1.6.1

- AH-Vergleich: Die Knöpfe für Fraktions-AH und neutrales AH bleiben aktiv; ein Klick schließt den Vergleich und wechselt zu diesem AH

## 1.6.0

- Portfolio: Wertentwicklung jetzt auch für die letzten 24 Stunden (Knopf „24 Std“ neben 7 und 30 Tagen), stündlich
- Die Spalte mit der Preisänderung in der Bestandsliste folgt dem gewählten Zeitraum (24 Std / 7 Tage / 30 Tage)

## 1.5.2

- Baukasten (Widgets), Fenster, Optionen und Analyse-Seite von Grund auf neu geschrieben (gleiche Funktion, gleiche gespeicherte Daten)

## 1.5.1

- Kern, Verlauf, Scanner, Tooltip und Käufe/Verkäufe von Grund auf neu geschrieben (gleiche Funktion, gleiche gespeicherte Daten)

## 1.5.0 – erste Veröffentlichung

- Auktionshaus-Analyse: Preis- und Bestandsverlauf (Stunden 32 Tage, danach Tage bis 400 Tage)
- Portfolio mit Gesamtvermögen, Wunschpreis, „Wann ist es billig?“
- Kauf- und Verkaufsgelegenheiten (ungewöhnlich niedrige bzw. hohe Preise)
- Eigene Käufe und Verkäufe (aus AH-Rechnungen), Zusatzzeilen im Tooltip
- Suche auch außerhalb der eigenen Liste, Suchfeld mit X zum Leeren
- Goldmünze an der Minikarte öffnet das Portfolio

Frühere Zwischenstände waren nicht öffentlich (nur Tests im Spiel).
