# Weitergabe auf CurseForge (vorbereitet, noch nicht hochgeladen)

## Abhängigkeiten
| Addon | Benötigt | Empfohlen |
|---|---|---|
| KaboomKit | – | – |
| KaboomCapital | – | KaboomKit |
| KaboomNotes | KaboomKit | – |
| KaboomLooter | KaboomKit | KaboomCapital oder KaboomCapitalLite |
| KaboomProfessions | KaboomKit | KaboomCapital oder KaboomCapitalLite |
| KaboomRolls | KaboomKit | – |
| KaboomCapitalLite | KaboomKit | – (nicht zusammen mit KaboomCapital nötig; dann bleibt Lite aus) |

- In der .toc: Pflicht unter `## Dependencies:`, empfohlen unter `## OptionalDeps:`; in `## Notes` steht „Benötigt: Kaboom Kit.“
- Fehlt KaboomKit ganz, lädt WoW das Addon nicht und zeigt es in der Addon-Liste als „Abhängigkeit fehlt“ (WoW führt dann keinen Code aus, eine Chatmeldung ist nicht möglich).
- Ist KaboomKit zu alt (`Kit.API` zu klein), schreibt das Addon eine Chatmeldung und bleibt aus, statt Fehler zu werfen.
- Beschreibungstexte je Addon mit „Benötigt“/„Empfohlen“: `docs/curseforge/<Addon>.md`.

## Was beim ersten Upload noch fehlt
1. Je Addon ein CurseForge-Projekt anlegen (KaboomKit zuerst). Bei den anderen unter „Relations“ KaboomKit als *Required Dependency* und ggf. Kaboom Capital als *Optional Dependency* eintragen.
2. Die echten Projekt-Slugs in `tools/pkgmeta/<Addon>.pkgmeta` eintragen (jetzt Platzhalter) und `## X-Curse-Project-ID: <ID>` in die .toc.
3. Packager: `release.sh -m tools/pkgmeta/<Addon>.pkgmeta` (BigWigs packager, Monorepo: je Addon eigene pkgmeta). Beim ersten Lauf prüfen, dass das ZIP genau einen Ordner `<Addon>/` enthält.
4. `## Interface:` an den Client anpassen, für den hochgeladen wird (Forever: 16001).

## Vor der Veröffentlichung klären (Dave)
1. **Meldungen:** Der Reiter „Hilfe“ in `/kaboom` verlinkt `Kit.ISSUES_URL` = github.com/Kaboomboy12/Kaboom-Ecosystem/issues. Das Repo ist privat, Fremde sehen dort nichts. Vorher entweder das Repo öffentlich machen oder ein eigenes öffentliches Repo nur für Meldungen anlegen (z. B. `Kaboom-Issues`) und den Link in `KaboomKit/Hub.lua` ändern.
2. **Kaboom Capital** enthält noch Code aus „Felsenblick“ von rotkppchn. Vor dem Hochladen die Erlaubnis des Autors einholen oder die restlichen Teile neu schreiben (siehe docs/KaboomCapital.md).
3. **Lizenz:** `LICENSE` ist ein Entwurf („alle Rechte vorbehalten“, Nutzung erlaubt). Auf CurseForge beim Anlegen dieselbe Lizenz wählen oder bewusst eine offene (z. B. MIT) nehmen.

## Material je Addon
`docs/curseforge/<Addon>/`: `logo.png` (400×400, Kaboom-K auf der Bombe + Addon-Symbol), `shots.md` (welche Screenshots), `screenshots/`, `CHANGELOG.md`. Beschreibungstext: `docs/curseforge/<Addon>.md`. Shot-Liste für alle: `docs/curseforge/SHOTS.md`.
