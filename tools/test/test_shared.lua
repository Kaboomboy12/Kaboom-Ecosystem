-- Gemeinsame Daten Capital/Lite (Capital 1.12.0): Umzug in KaboomCapitalData (Kit-Speicher), Sicherung eine Sitzung,
-- danach nichts doppelt; ohne Kit bleibt alles in der eigenen Datei.
local M = dofile("mock.lua")
local kitSV = "KaboomKitDB, KaboomCapitalData"
C_AddOns = { GetAddOnMetadata = function(a, f) if f == "SavedVariables" and a == "KaboomKit" then return kitSV end return "1" end }
KaboomKit = {}
local function copy(t, seen) -- wie das Speichern: ohne Metatabellen
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = copy(v) end
	return c
end
local function session(addon, file)
	assert(loadfile(file))(addon, {})
	M.fire("ADDON_LOADED", addon)
	return _G.ScalableLoot or _G.KaboomCapitalLiteFB
end
local function n(t) local c = 0 for _ in pairs(t or {}) do c = c + 1 end return c end
-- Sitzung 1: Capital mit alten Daten
ScalableLootDB = { realms = { ["R - Horde"] = { hist = { [1] = { a = 1 }, [2] = { a = 2 } }, analyse = { { itemID = 1 } }, fullAt = 50 } } }
local FB = session("KaboomCapital", "../../KaboomCapital/Core.lua")
print("S1 geteilt", n(KaboomCapitalData.realms["R - Horde"].hist), "eigene roh", rawget(ScalableLootDB, "realms"), "Sicherung", ScalableLootDB.realmsBackup ~= nil, "Zugriff", n(FB.db.realms["R - Horde"].hist))
assert(rawget(ScalableLootDB, "realms") == nil and ScalableLootDB.realmsBackup and n(FB.db.realms["R - Horde"].hist) == 2)
-- speichern
local savedCap, savedKit = copy(ScalableLootDB), copy(KaboomCapitalData)
assert(savedCap.realms == nil)
-- Sitzung 2: Capital, Kit-Datei kam zurück → Sicherung weg
ScalableLootDB, KaboomCapitalData, ScalableLoot = savedCap, savedKit, nil
FB = session("KaboomCapital", "../../KaboomCapital/Core.lua")
print("S2 Sicherung", ScalableLootDB.realmsBackup, "Zugriff", n(FB.db.realms["R - Horde"].hist))
assert(ScalableLootDB.realmsBackup == nil and n(FB.db.realms["R - Horde"].hist) == 2)
savedCap, savedKit = copy(ScalableLootDB), copy(KaboomCapitalData)
-- Sitzung 3: Capital aus, Lite mit eigenen 1.0-Daten (ein neuer Gegenstand) → ergänzt, gleiche Daten
ScalableLoot = nil
KaboomCapitalData = savedKit
KaboomCapitalLiteOff = false
KaboomCapitalLiteDB = { lite2 = true, realms = { ["R - Horde"] = { hist = { [3] = { a = 3 }, [1] = { a = 99 } } } } }
local L = session("KaboomCapitalLite", "../../KaboomCapitalLite/Core.lua")
local h = L.db.realms["R - Horde"].hist
print("S3 Lite sieht", n(h), "Eintrag 1 =", h[1].a, "Lite roh", rawget(KaboomCapitalLiteDB, "realms"))
assert(n(h) == 3 and h[1].a == 1)
-- Sitzung 4: Kit-Datei nicht da (z. B. Kit gelöscht) → Capital nimmt die Sicherung bzw. warnt
KaboomKit = nil
ScalableLootDB = { sharedRealms = true }
ScalableLoot = nil
FB = session("KaboomCapital", "../../KaboomCapital/Core.lua")
print("S4 ohne Kit: Warnung", FB.sharedMissing)
assert(FB.sharedMissing)
print("ok")
