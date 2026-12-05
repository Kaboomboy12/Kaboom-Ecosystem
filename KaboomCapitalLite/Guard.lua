-- Kaboom Capital Lite (von Hand gepflegt): wird als erste Datei geladen.
-- Lite ist Kaboom Capital ohne Hauptfenster. Die anderen Dateien erzeugt tools/make-lite.py aus Capital.
-- Ist das volle Kaboom Capital aktiv, bleibt Lite ganz aus (KaboomCapitalLiteOff), sonst gäbe es
-- doppelte Tooltips und doppelte Abfragen. Lite fasst die Daten von Capital nie an (eigener Speicher).
local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded

local function capitalEnabled()
	if _G.ScalableLoot then return true end
	if loaded and loaded("KaboomCapital") then return true end
	-- Capital kommt evtl. erst nach Lite dran: eingeschaltet für diesen Charakter?
	local state = C_AddOns and C_AddOns.GetAddOnEnableState
	if not state then return false end
	local me = UnitName and UnitName("player")
	local ok, v = pcall(state, "KaboomCapital", me)
	if ok and type(v) == "number" then return v > 0 end
	ok, v = pcall(state, me, "KaboomCapital") -- ältere Reihenfolge der Werte
	return ok and type(v) == "number" and v > 0 or false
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
