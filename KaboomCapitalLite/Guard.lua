-- Kaboom Capital Lite (von Hand gepflegt): wird als erste Datei geladen.
-- Lite ist Kaboom Capital ohne Hauptfenster. Die anderen Dateien erzeugt tools/make-lite.py aus Capital.
-- Ist das volle Kaboom Capital aktiv, bleibt Lite ganz aus (KaboomCapitalLiteOff), sonst gäbe es
-- doppelte Tooltips und doppelte Abfragen. Lite fasst die Daten von Capital nie an (eigener Speicher).
local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded

-- Nur „schon geladen“ zählt: Capital lädt vor Lite (beide nach KaboomKit, dann alphabetisch).
-- Die Frage „eingeschaltet?“ (GetAddOnEnableState) ist beim Laden unzuverlässig: ohne Charakternamen meldet
-- sie u. U. „bei irgendeinem Charakter an“ – vermutlich blieb Lite 1.0/1.1 deshalb aus, obwohl Capital aus war.
local function capitalEnabled()
	if _G.ScalableLoot then return true end
	return (loaded and loaded("KaboomCapital")) and true or false
end

KaboomCapitalLiteOff = capitalEnabled()

-- Speicher aus Lite 0.1/0.2 (nur realms[...].p/t mit Einzelpreisen) passt nicht zum Capital-Format:
-- einmal leeren, der nächste Komplettscan füllt alles neu. Wird von Core.lua vor dem Einrichten aufgerufen.
function KaboomCapitalLiteMigrate()
	local db = _G.KaboomCapitalLiteDB
	if type(db) ~= "table" or db.lite2 then return end
	local old = false
	for _, r in pairs(type(db.realms) == "table" and db.realms or {}) do
		if type(r) == "table" and type(r.p) == "table" then old = true break end
	end
	if old then
		db = { warnedOff = db.warnedOff }
		_G.KaboomCapitalLiteDB = db
		KaboomCapitalLiteMigrated = true
	end
	db.lite2 = true
end
