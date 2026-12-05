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
| KaboomBackpack | KaboomKit | KaboomCapital oder KaboomCapitalLite (Preise) |
| KaboomCapitalLite | KaboomKit | – (nicht zusammen mit KaboomCapital nötig; dann bleibt Lite aus) |

- In der .toc: Pflicht unter `## Dependencies:`, empfohlen **nicht** in der .toc (sonst rückt die AddOn-Liste das Addon darunter ein), nur in pkgmeta (`optional-dependencies`) und der Beschreibung; Titel/Notes englisch, `-deDE` deutsch; in `## Notes` steht „Benötigt: Kaboom Kit.“; `## Group: KaboomKit` rückt es in der AddOn-Liste unter Kit ein
- Fehlt KaboomKit ganz, lädt WoW das Addon nicht und zeigt es in der Addon-Liste als „Abhängigkeit fehlt“ (WoW führt dann keinen Code aus, eine Chatmeldung ist nicht möglich).
- Ist KaboomKit zu alt (`Kit.API` zu klein), schreibt das Addon eine Chatmeldung und bleibt aus, statt Fehler zu werfen.
- Beschreibungstexte je Addon mit „Benötigt“/„Empfohlen“: `docs/curseforge/<Addon>.md`.

## Was beim ersten Upload noch fehlt
1. Je Addon ein CurseForge-Projekt anlegen (KaboomKit zuerst). Bei den anderen unter „Relations“ KaboomKit als *Required Dependency* und ggf. Kaboom Capital als *Optional Dependency* eintragen.
2. Die echten Projekt-Slugs in `tools/pkgmeta/<Addon>.pkgmeta` eintragen (jetzt Platzhalter) und `## X-Curse-Project-ID: <ID>` in die .toc.
3. Packager: `release.sh -m tools/pkgmeta/<Addon>.pkgmeta` (BigWigs packager, Monorepo: je Addon eigene pkgmeta). Beim ersten Lauf prüfen, dass das ZIP genau einen Ordner `<Addon>/` enthält.
4. `## Interface:` an den Client anpassen, für den hochgeladen wird (Forever: 16001).

## Vor der Veröffentlichung klären (Dave)
1. **Meldungen:** erledigt. Öffentliches Repo https://github.com/Kaboomboy12/kaboom-support (README, Vorlagen „Fehler melden“ und „Wunsch / Idee“, Labels je Addon). `Kit.ISSUES_URL` in `KaboomKit/Hub.lua` zeigt dorthin.
2. **Kaboom Capital:** erledigt (04.12.2026). Alle Teile, die aus „Felsenblick“ stammten, sind eigenständig neu geschrieben (Capital 1.5.2, Kit 0.16.2, Grafiken aus `tools/make-media.py`). Gleiches Verhalten ist mit Vergleichstests in `tools/test/` belegt.
3. **Lizenz:** `LICENSE` ist ein Entwurf („alle Rechte vorbehalten“, Nutzung erlaubt). Auf CurseForge beim Anlegen dieselbe Lizenz wählen oder bewusst eine offene (z. B. MIT) nehmen.

## Material je Addon
`docs/curseforge/<Addon>/`: `logo.png` (400×400, Kaboom-K auf der Bombe + Addon-Symbol), `shots.md` (welche Screenshots), `screenshots/`, `CHANGELOG.md`. Beschreibungstext: `docs/curseforge/<Addon>.md`. Shot-Liste für alle: `docs/curseforge/SHOTS.md`.
