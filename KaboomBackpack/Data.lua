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
		13452, 9187, 9206, 13453, 13454, 9264, 21546, 17708, 13447, 20007, 3825, 13445, 9088, 20004, 9224, 12820,
	} },
	{ name = "Tränke", step = 1, items = {
		13446, -- Erheblicher Heiltrank
		13444, -- Erheblicher Manatrank
		13442, -- Mächtiger Wuttrank
		18253, -- Erheblicher Verjüngungstrank
		20002, -- Großer Trank des traumlosen Schlafs
		20520, -- Dunkle Rune
		12662, -- Dämonische Rune
		5634, 20008, 3387, 13455, 13462, 9172, 7676,
	} },
	{ name = "Schutztränke", step = 1, items = { 13457, 13456, 13458, 13459, 13461, 6049 } },
	{ name = "Buff-Essen", step = "stack", items = {
		13931, 13928, 20452, 18254, 21023, 13934, 12218, 13810, 13813, 21151, 18284,
	} },
	{ name = "Essen & Trinken", step = "stack", items = { 8932, 8952, 8766, 13724, 19300 } },
	{ name = "Weitere Buffs", step = 1, items = {
		20079, 20081, 20080, -- Zanza
		12451, 12460, 12450, 12455, 12457, -- Juju
	} },
	{ name = "Waffenöle & Steine", step = 1, items = { 20749, 20748, 23123, 18262, 12404, 12643, 23122 } },
	{ name = "Verbände & Sprengstoff", step = "stack", items = { 14530, 10646, 15993, 4390, 8956 } },
	{ name = "Reagenzien", step = "stack", items = { 17020, 17031, 17032, 17028, 17029, 21177, 17030, 17021, 17026 } },
	{ name = "Munition", step = "stack", items = { 11285, 18042, 11284, 15997 } },
	{ name = "Sonstiges", step = 1, items = { 17333, 22754 } },
}

-- Gegenstand -> Gruppe (für die Schrittweite)
B.CAT_OF, B.CAT_BY_NAME, B.CATS = {}, {}, {}
for _, cat in ipairs(B.CATALOG) do
	B.CAT_BY_NAME[cat.name] = cat
	B.CATS[#B.CATS + 1] = cat.name
	for _, id in ipairs(cat.items) do B.CAT_OF[id] = cat end
end
