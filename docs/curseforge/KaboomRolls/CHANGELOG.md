# Kaboom Greed/Need Observer – Änderungen

## 0.7.4

- Geschützte Werte bei neuer Beute werden übersprungen
- Merkliste für doppelte Chatzeilen wächst nicht mehr endlos

## 0.7.3

- In der AddOn-Liste unter Kaboom Kit eingerückt

## 0.7.2

- Englischer und deutscher Name in der AddOn-Liste (deutsches Spiel zeigt den deutschen)

## 0.7.1

- Griff unten rechts macht das ganze Fenster kleiner/größer (60 bis 130 %), statt nur die Breite; vorher stoppte das Verkleinern zu früh
- Kopf mit Gegenstand kompakter (kleineres Symbol, dunkler Grund rückt höher)
- Größe ändern verschiebt das Fenster nicht mehr (linke obere Ecke bleibt stehen)

## 0.7.0

- Fenster standardmäßig 10 % kleiner; Größe im Zahnrad-Menü (70 bis 110 %)

## 0.6.0

- Zahnrad: Transparenz (100 bis 40 %)
- Zahnrad: Fenster blendet aus, wenn alle Würfe fertig sind (15 s bis 2 Minuten, Standard 2 Minuten, oder nie). Nur wenn es sich von selbst geöffnet hat; Maus über dem Fenster hält die Zeit an

## 0.5.1

- Fensterhöhe fest für 5 Namen; bei mehr Namen (Raid) blättern mit Mausrad oder Bildlaufleiste

## 0.5.0

- Fensterhöhe passt sich der Zahl der Namen an, keine leere Fläche mehr darunter
- Etwas kompakter: schmaler, engere Zeilen, weniger Rand über den Namen; Griff ändert nur noch die Breite

## 0.4.1

- Schneller: liest den Chat nicht mehr mit (die Würfel-Daten des Spiels reichen); nur noch Beute-Meldungen, und nur solange eine Runde läuft

## 0.4.0

- Droppen mehrere Gegenstände auf einmal, bekommt jeder ein eigenes Fenster, sauber untereinander am Hauptfenster (Ziehen bewegt alle, X schließt nur das eine)
- Testwurf mit 3 Gegenständen im Zahnrad-Menü bzw. `/wuerfel test 3`
- Wahl, Würfe und Gewinner kommen jetzt direkt aus den Würfel-Daten des Spiels (wie Blizzards Beute-Fenster) statt aus dem Chat, der vom Spiel teils geschützt wird; neue Wahl „Transmog“
- Würfelzeilen werden jetzt auch erkannt, wenn der Server sie nicht als normale Beute-Meldung schickt (z. B. „[Beute]: …“), auch ohne Gegenstands-Link
- Geschützte Systemzeilen werden übersprungen (kein Fehler mehr in CHAT_MSG_SYSTEM), „Wurf für Gold“ zählt als Gier
- `/wuerfel log` zeigt Würfelzeilen, die nicht erkannt wurden
- Name überall mit „Kaboom“ davor (Fenstertitel, Minikarte, Chat, Übersicht)

## 0.3.1

- Erkennt jetzt die deutschen Beute-Meldungen des Forever-Servers (Gier/Bedarf ausgewählt, Wurf, Gewonnen von …), auch mit „[Beute]:“ davor

## 0.3.0 – erste Veröffentlichung

- Fenster zur Würfelrunde bei Gruppenbeute: Bedarf, Gier, Entzaubern, Passen, Wurf und Gewinner
- Zeigt, wer noch nicht gewürfelt hat
- Öffnet von selbst ab grüner Qualität (einstellbar), letzte 30 Runden zum Durchblättern
- Echter WoW-Fensterrahmen, Namen in Klassenfarbe
- Testwurf mit 5 erfundenen Spielern

Frühere Zwischenstände waren nicht öffentlich (nur Tests im Spiel).
