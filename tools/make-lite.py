#!/usr/bin/env python3
"""Baut die Kern-Dateien von Kaboom Capital Lite aus Kaboom Capital.

Lite = Capital ohne Hauptfenster (Window, Analyse, Portfolio, Options):
gleiche Preise/Verlauf (History), Komplettscan und Abfragen (Scanner), Geschäfte (Trades),
Bestand (Inventory), Tooltip (Tooltip) und kleiner AH-Graph (Peek).

Die erzeugten Dateien bekommen eigene Namen (globale Tabelle KaboomCapitalLiteFB, Speicher
KaboomCapitalLiteDB), damit Lite nie die Daten von Capital anfasst. Jede Datei bricht ab, wenn
Guard.lua festgestellt hat, dass das volle Capital aktiv ist (KaboomCapitalLiteOff).

Von Hand gepflegt (nicht erzeugt): KaboomCapitalLite/Guard.lua, KaboomCapitalLite/Lite.lua, die .toc.
Aufruf:  python3 tools/make-lite.py   (danach luac5.1 -p und Tests)
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "KaboomCapital"
DST = ROOT / "KaboomCapitalLite"

FILES = ["Core", "History", "Trades", "Inventory", "Scanner", "Widgets", "Peek", "Tooltip"]

HEADER = (
    "-- AUTOMATISCH ERZEUGT aus KaboomCapital/{name}.lua mit tools/make-lite.py – nicht von Hand ändern,\n"
    "-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.\n"
    "if KaboomCapitalLiteOff then return end\n"
)

# (Datei oder "*", alt, neu, Anzahl oder None = mindestens einmal)
REPLACE = [
    ("*", "local FB = ScalableLoot\n", "local FB = KaboomCapitalLiteFB\n", None),
    ("Core", "_G.ScalableLoot = FB\n", "_G.KaboomCapitalLiteFB = FB\n", 1),
    ("Core", 'FB.NAME = "Kaboom Capital"\n', 'FB.NAME = "Kaboom Capital Lite"\n', 1),
    ("Core", '_G.BINDING_HEADER_SCALABLELOOT = FB.NAME\n_G.BINDING_NAME_SCALABLELOOT_WINDOW = "Fenster öffnen / schließen"\n', "", 1),
    ("Core", "favSync = true", "favSync = false", 1),
    ("Core", "\tScalableLootDB = ScalableLootDB or {}\n",
     "\tif KaboomCapitalLiteMigrate then KaboomCapitalLiteMigrate() end\n\tKaboomCapitalLiteDB = KaboomCapitalLiteDB or {}\n", 1),
    ("Core", "ScalableLootDB", "KaboomCapitalLiteDB", None),
    ("Core", '"|cfff0c040Kaboom Capital|r: "', '"|cfff0c040Kaboom Capital Lite|r: "', 1),
    ("Core", "(/sloot fehler)", "(/clite fehler)", 1),
    ("Widgets", "Interface\\\\AddOns\\\\KaboomCapital\\\\Media", "Interface\\\\AddOns\\\\KaboomCapitalLite\\\\Media", 2),
    ("Widgets", 'CreateFont("ScalableLoot_" .. name)', 'CreateFont("KaboomCapitalLite_" .. name)', 1),
    ("Widgets", '"ScalableLootMenu"', '"KaboomCapitalLiteMenu"', 1),
    ("Peek", '"KaboomCapitalPeek"', '"KaboomCapitalLitePeek"', 1),
    ("Tooltip", '"|cffffd100Kaboom Capital|r"', '"|cffffd100Kaboom Capital Lite|r"', 1),
]

# Core: Begrüßung/alte Hinweise beim Einloggen und alle Chatbefehle von Capital weglassen (Lite.lua hat /clite)
CUT_CORE = [
    ('\tFB.Print("Version %s geladen. Fenster: /sloot"', "\nend)\n", "\nend)\n"),
]
CUT_CORE_TAIL = "---------------------------------------------------------------------------\n-- Chatbefehle\n"


def fail(msg):
    print("make-lite:", msg)
    sys.exit(1)


def build(name):
    text = (SRC / f"{name}.lua").read_text(encoding="utf-8")
    for fname, old, new, count in REPLACE:
        if fname not in ("*", name):
            continue
        n = text.count(old)
        if (count is None and n == 0 and fname != "*") or (count is not None and n != count):
            fail(f"{name}.lua: {old!r} {n}x gefunden, erwartet {count}")
        text = text.replace(old, new)
    if name == "Core":
        for start, end, keep in CUT_CORE:
            a = text.find(start)
            if a < 0:
                fail(f"Core.lua: {start!r} nicht gefunden")
            b = text.find(end, a)
            text = text[:a] + keep.lstrip("\n") + text[b + len(end):]
        a = text.find(CUT_CORE_TAIL)
        if a < 0:
            fail("Core.lua: Abschnitt Chatbefehle nicht gefunden")
        text = text[:a].rstrip() + "\n"
    if "ScalableLoot" in text.replace("ScalableLootDB", "") and name != "Core":
        # nur Kommentare dürfen den alten Namen noch tragen
        for line in text.splitlines():
            if "ScalableLoot" in line and not line.lstrip().startswith("--"):
                fail(f"{name}.lua: alter Name übrig: {line.strip()}")
    if "/sloot" in text:
        fail(f"{name}.lua: /sloot übrig")
    (DST / f"{name}.lua").write_text(HEADER.format(name=name) + text, encoding="utf-8")
    print("erzeugt", name + ".lua")


MEDIA = ["line.tga", "dot.tga"]


def main():
    for name in FILES:
        build(name)
    (DST / "Media").mkdir(exist_ok=True)
    for m in MEDIA:
        (DST / "Media" / m).write_bytes((SRC / "Media" / m).read_bytes())
        print("kopiert Media/" + m)


if __name__ == "__main__":
    main()
