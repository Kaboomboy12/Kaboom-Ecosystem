-- Kaboom Abenteuerrucksack: Vorschläge (übliche Raid-Verbrauchsgüter in Classic).
-- Nur Gegenstandsnummern: Namen und Bilder kommen aus dem Spiel (deutscher Client = deutsche Namen).
-- step = Schritt für Plus/Minus: Zahl oder "stack" (ganzer Stapel, z. B. Essen 20, Munition 200).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomBackpack) then return end
local B = Kit.addons.KaboomBackpack

B.CATALOG = {
	{ name = "Fläschchen", step = 1, items = {
		13510, -- Fläschchen der Titanen
		13511, -- Fläschchen der destillierten Weisheit
		13512, -- Fläschchen der obersten Macht
		13513, -- Fläschchen des chromatischen Widerstands
		13506, -- Fläschchen der Versteinerung
	} },
	{ name = "Elixiere", step = 1, items = {
		13452, -- Elixier des Mungos
		9187,  -- Elixier der großen Beweglichkeit
		9206,  -- Elixier der Riesen
		13453, -- Elixier der rohen Gewalt
		13454, -- Großes arkanes Elixier
		9264,  -- Elixier der Schattenmacht
		21546, -- Elixier der großen Feuermacht
		17708, -- Elixier der Frostmacht
		13447, -- Elixier der Weisen
		20007, -- Magierblut-Trank
		3825,  -- Elixier der Seelenstärke
		13445, -- Elixier der überragenden Verteidigung
		9088,  -- Gabe des Arthas
		20004, -- Großer Trollbluttrank
		9224,  -- Elixier der Dämonentötung
		12820, -- Winterfell-Feuerwasser
	} },
	{ name = "Tränke", step = 1, items = {
		13446, -- Erheblicher Heiltrank
		13444, -- Erheblicher Manatrank
		13442, -- Mächtiger Wuttrank
		18253, -- Erheblicher Verjüngungstrank
		20002, -- Großer Trank des traumlosen Schlafs
		5634,  -- Trank der freien Aktion
		20008, -- Trank der lebendigen Aktion
		3387,  -- Trank der begrenzten Unverwundbarkeit
		13455, -- Großer Steinschildtrank
		13462, -- Läuterungstrank
		9172,  -- Unsichtbarkeitstrank
		7676,  -- Distelteeblatt
	} },
	{ name = "Schutztränke", step = 1, items = {
		13457, -- Großer Feuerschutztrank
		13456, -- Großer Frostschutztrank
		13458, -- Großer Naturschutztrank
		13459, -- Großer Schattenschutztrank
		13461, -- Großer Arkanschutztrank
		6049,  -- Feuerschutztrank
	} },
	{ name = "Runen und Zanza", step = 1, items = {
		20520, -- Dunkle Rune
		12662, -- Dämonische Rune
		20079, -- Geist von Zanza
		20081, -- Schnelligkeit von Zanza
		20080, -- Glanz von Zanza
	} },
	{ name = "Juju", step = 1, items = {
		12451, -- Juju-Macht
		12460, -- Juju-Stärke
		12450, -- Juju-Hast
		12455, -- Juju-Glut
		12457, -- Juju-Kälte
	} },
	{ name = "Essen", step = "stack", items = {
		13931, -- Nachtflossensuppe
		13928, -- Gegrillter Tintenfisch
		20452, -- Geräucherte Wüstenknödel
		18254, -- Runn Tum-Knollenüberraschung
		21023, -- Dirges kickende Schimärokkoteletts
		13934, -- Machtfischsteak
		12218, -- Monsteromelett
		13810, -- Gesegnete Sonnenfrucht
		13813, -- Gesegneter Sonnenfruchtsaft
		8932,  -- Alteracschweizer
		8952,  -- Geröstete Wachtel
	} },
	{ name = "Trinken", step = "stack", items = {
		8766,  -- Morgentau
		13724, -- Angereicherter Mannakeks
		19300, -- Winterquell-Flaschenwasser
		21151, -- Rumsey-Rum Schwarzbrand
		18284, -- Kreegs Hau-drauf-Starkbier
	} },
	{ name = "Waffenöle und Steine", step = 1, items = {
		20749, -- Glänzendes Zauberöl
		20748, -- Glänzendes Manaöl
		23123, -- Gesegnetes Zauberöl
		18262, -- Elementarwetzstein
		12404, -- Verdichteter Wetzstein
		12643, -- Verdichteter Gewichtsstein
		23122, -- Geweihter Wetzstein
	} },
	{ name = "Verbände und Sprengstoff", step = "stack", items = {
		14530, -- Schwerer Runenstoffverband
		10646, -- Goblin-Pioniersprengladung
		15993, -- Thoriumgranate
		4390,  -- Eisengranate
		8956,  -- Öl der Feuersbrunst
	} },
	{ name = "Reagenzien", step = "stack", items = {
		17020, -- Arkanes Pulver
		17031, -- Rune der Teleportation
		17032, -- Rune der Portale
		17028, -- Heilige Kerze
		17029, -- Geweihte Kerze
		21177, -- Symbol der Könige
		17030, -- Ankh
		17021, -- Wilde Beeren
		17026, -- Wilder Dornwurz
	} },
	{ name = "Munition", step = "stack", items = {
		11285, -- Gezackter Pfeil
		18042, -- Thoriumpfeil
		11284, -- Präzisionskugeln
		15997, -- Thoriumpatronen
	} },
	{ name = "Sonstiges", step = 1, items = {
		17333, -- Wasserquintessenz
		22754, -- Ewige Quintessenz
	} },
}

-- Gegenstand -> Gruppe (für die Schrittweite)
B.CAT_OF = {}
for _, cat in ipairs(B.CATALOG) do
	for _, id in ipairs(cat.items) do B.CAT_OF[id] = cat end
end
