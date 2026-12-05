# Kaboom (privat)

Addon-Familie für WoW (Classic-Client `_forever_`) im gemeinsamen Look.
Jeder Ordner mit einer `.toc` ist ein eigenes Addon und kommt so, wie er ist, nach `Interface\AddOns\`.

| Ordner | Was |
|---|---|
| `KaboomKit/` | Gemeinsamer Baukasten: Aussehen, Fenster, Knöpfe, Listen, Diagramme, Fehlerliste, Preis-Schnittstelle. Übersicht im Spiel: `/kaboom` |
| `KaboomNotes/` | Notizzettel: Schriftrolle an der Minikarte, Aufgaben zum Abhaken, freier Text, mehrere Zettel; öffnet sich beim Einloggen und im Ruhegebiet. `/notiz` (benötigt KaboomKit) |
| `KaboomLooter/` | Farm-Zähler: Zeit, Gold, Wert der Beute, Gold pro Stunde. `/looter` (benötigt KaboomKit, empfohlen Kaboom Capital oder Capital Lite) |
| `KaboomProfessions/` | Im Berufefenster Kosten, AH-Preis und Gewinn je Rezept. `/kprof` (benötigt KaboomKit, empfohlen Kaboom Capital oder Capital Lite) |
| `KaboomBackpack/` | Abenteurerrucksack: Packlisten für Raids, an der Bank alles mit einem Klick holen, am AH das Fehlende oder die Zutaten kaufen (ein Klick pro Kauf). `/rucksack` (benötigt KaboomKit, empfohlen Kaboom Capital oder Capital Lite) |
| `KaboomCapitalLite/` | Kaboom Capital ohne Hauptfenster: Preisverlauf, Komplettscan, alle Tooltip-Zeilen und kleiner Graph am AH; wird mit `tools/make-lite.py` aus KaboomCapital erzeugt. `/clite` (benötigt KaboomKit; bleibt aus, wenn Kaboom Capital aktiv ist) |
| `KaboomRolls/` | Greed/Need Observer: wer bei Gruppenbeute Bedarf/Gier/Passen gewählt und was gewürfelt hat, wer noch fehlt. `/wuerfel` (benötigt KaboomKit) |
| `KaboomCapital/` | **Kaboom Capital** (früher ScalableLoot): Auktionshaus-Analyse. Speicherdatei beim Umstieg von ScalableLoot.lua in KaboomCapital.lua umbenennen. `/sloot` |

Das alte Repo `scalableloot` ist nur noch Archiv.

## Abhängigkeiten
Alle Addons außer Kaboom Capital benötigen **KaboomKit**. Kaboom Capital läuft allein, empfohlen ist KaboomKit. Für Looter und Professions ist Kaboom Capital oder das kleinere Kaboom Capital Lite empfohlen (Preise). Siehe `docs/CurseForge.md`.

## Weitergeben
Tag `vX.Y.Z` pushen → GitHub Actions baut je Addon-Ordner ein ZIP und hängt alle an ein Release.
Lokal: `tools/build-zip.ps1`.
