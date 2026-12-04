# Kaboom (privat)

Addon-Familie für WoW (Classic-Client `_forever_`) im gemeinsamen Look.
Jeder Ordner mit einer `.toc` ist ein eigenes Addon und kommt so, wie er ist, nach `Interface\AddOns\`.

| Ordner | Was |
|---|---|
| `KaboomKit/` | Gemeinsamer Baukasten: Aussehen, Fenster, Knöpfe, Listen, Diagramme, Fehlerliste, Preis-Schnittstelle. Übersicht im Spiel: `/kaboom` |
| *(folgt)* | Erstes neues Addon, sobald entschieden |

ScalableLoot liegt vorerst weiter im eigenen Repo `scalableloot` und zieht später auf den Baukasten um.

## Weitergeben
Tag `vX.Y.Z` pushen → GitHub Actions baut je Addon-Ordner ein ZIP und hängt alle an ein Release.
Lokal: `tools/build-zip.ps1`.
