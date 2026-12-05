# Kaboom Professions – Änderungen

## 0.3.12

- Zauber-Meldung prüft geschützte Werte, bevor sie verglichen werden

## 0.3.11

- Cooldown-Reiter sitzt jetzt direkt im Berufefenster des Spiels und sieht genau aus wie die anderen Reiter (mit Taschenuhr)
- Seite verhält sich wie die anderen Reiter: Klick auf einen Beruf wechselt sofort, Titel „Berufs-Cooldowns“, Hintergrund wie die Berufe-Übersicht, Berufsleiste oben weg
- Neuer Bereich „Kein Charakter“: alle bekannten Forever-Cooldowns, die noch keiner deiner Charaktere hat

## 0.3.10

- Cooldown heißt wie das, was ihn hat: Salzstreuer (bzw. der Zauber, z. B. Transmutieren: Arkanit); das Ergebnis steht nur noch im Tooltip
- Hinweis „bereit“: nur noch Symbol und Charakter, leuchtet, bis man draufklickt
- Cooldown-Seite deckt das Berufebuch ganz ab, nichts scheint mehr durch
- Taschenuhr-Reiter übernimmt Rahmen und Größe genau vom Reiter darüber

## 0.3.9

- Cooldown-Liste öffnet als Seite im Berufebuch (wie die anderen Reiter), Taschenuhr liegt in derselben Ebene wie das Buch
- Hinweis „bereit“ ist jetzt nur der Tooltip des Werkzeugs (z. B. Salzstreuer) mit Charakter, leuchtet, bis man draufklickt
- Salzstreuer zeigt Raffiniertes Tiefsteinsalz; Eisen zu Gold und Mithril zu Echtsilber dazu

## 0.3.8

- Taschenuhr so groß wie die anderen Reiter, mit Symbolrahmen statt altem Zauberbuch-Etikett
- Klick auf die Taschenuhr kommt an (Reiter und Liste liegen eine Ebene über dem Berufebuch); bei einem Fehler steht er im Chat

## 0.3.7

- Taschenuhr sitzt unter dem letzten Reiter des Berufebuchs (Reiter werden großzügiger erkannt)
- Klick auf die Taschenuhr öffnet die Cooldown-Liste direkt über dem Berufebuch

## 0.3.6

- Suche nach den Reitern am Berufebuch überspringt geschützte Werte des Spiels (Fehler „secret boolean value“)

## 0.3.5

- In der AddOn-Liste unter Kaboom Kit eingerückt

## 0.3.4

- Suche nach dem Berufebuch stolpert nicht mehr über geschützte Spielfenster
- `/kprof rahmen` antwortet immer (auch bei einem Fehler)

## 0.3.3

- Cooldown-Reiter erkennt das Berufebuch jetzt auch unter anderem Namen (am Fenstertitel „Berufe“)

## 0.3.2

- In der AddOn-Liste nur noch unter Kaboom Kit eingerückt (Capital/Lite sind keine Lade-Abhängigkeit mehr, Preise kommen wie bisher)
- Englischer und deutscher Name in der AddOn-Liste (deutsches Spiel zeigt den deutschen)

## 0.3.2

- Cooldown-Reiter findet die Reiter am Berufebuch zuverlässiger, auch wenn sie nicht direkt zum Fenster gehören
- `/kprof rahmen` mit der Maus über einem Reiter merkt sich das richtige Fenster

## 0.3.1

- Schon laufende Cooldowns werden beim Einloggen erkannt (auch Engagiertes Studium und Legionit, ohne sie vorher benutzen zu müssen)
- Cooldowns, die vor einem PC-Neustart begonnen haben, werden richtig gelesen

## 0.3.0

- Neu: Berufs-Cooldowns aller Charaktere (Tiefsteinsalz, Mondstoff, Transmutationen, Engagiertes Studium u. a.) in einem eigenen Reiter im Berufebuch
- Fenster mit Gegenstand, Tooltip und Charakter, sobald ein Cooldown bereit ist
- `/kprof test` zeigt das Fenster zum Ausprobieren, `/kprof cd` öffnet die Liste als eigenes Fenster

## 0.2.3

- Name überall mit „Kaboom“ davor (Fenstertitel, Minikarte, Chat, Übersicht)

## 0.2.2 – erste Veröffentlichung

- Im Berufefenster unter dem Rezept: Herstellungskosten, AH-Preis, Gewinn und Gewinn nach 5 % AH-Gebühr
- Einzelpreise der Zutaten im Tooltip, Händlerpreise werden beim Händler gelernt
- Gewinnspalte in der Rezeptliste, verträgt sich mit anderen Addons in der Liste
- Neues und altes Berufefenster

Frühere Zwischenstände waren nicht öffentlich (nur Tests im Spiel).
