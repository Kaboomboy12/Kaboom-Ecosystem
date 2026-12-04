-- Kaboom Abenteuerrucksack: Vorschläge (übliche Raid-Verbrauchsgüter in Classic).
-- Nur Gegenstandsnummern: Namen und Bilder kommen aus dem Spiel (deutscher Client = deutsche Namen).
-- step = Schritt für Plus/Minus: Zahl oder "stack" (ganzer Stapel, z. B. Essen 20, Munition 200).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomBackpack) then return end
local B = Kit.addons.KaboomBackpack

-- Stand 04.12.2026: Classic-Klassiker plus die neuen Forever-Gegenstände (Nummern ab 246000),
-- Quelle u. a. conquestcapped.com/guides/wow-forever/raid-consumables (Wowhead-Links).
B.CATALOG = {
	{ name = "Fläschchen", step = 1, items = {
		274274, 274273, 274275, 274276, -- Natur-Fläschchen (neu in Forever)
		13510, 13512, 13511, 13513, 13506,
	} },
	{ name = "Elixiere", step = 1, items = {
		250351, 250350, 250328, 246948, 250343, 250337, -- neu in Forever
		13452, 9206, 9187, 13453, 12820, 13454, 9155, 9264, 17708, 21546, 6373,
	} },
	{ name = "Schutz- und Mana-Elixiere", step = 1, items = {
		250341, 250333, 250338, 250329, 250335, -- neu in Forever
		20007, 13447, 13445, 3825, 20004, 9088, 9224,
	} },
	{ name = "Tränke", step = 1, items = {
		250949, 250943, 250937, -- neu in Forever
		13446, 13444, 13443, 13442, 20520, 12662, 9421, 18253, 20002, 13455, 5634, 20008, 3387, 13462, 9172, 7676,
	} },
	{ name = "Schutztränke", step = 1, items = { 13457, 13458, 13456, 13459, 13461, 6049 } },
	{ name = "Buff-Essen", step = "stack", items = {
		250071, 250070, 250072, 249870, 250066, 250068, -- neu in Forever
		20452, 13934, 13928, 13935, 13933, 13931, 13932, 18254, 21023, 12218, 13810, 12217,
	} },
	{ name = "Essen & Trinken", step = "stack", items = { 21151, 18269, 18284, 13813, 8766, 13724, 19300, 8932, 8952 } },
	{ name = "Weitere Buffs", step = 1, items = {
		12451, 12460, 12450, 12455, 12457, 12459, -- Juju
		8410, 8412, 8423, 8424, 8411,             -- Zerg-Mischungen
		20079, 20081, 20080,                      -- Zanza
		10309, 10310, 10308, 10306, 10305, 10307, -- Rollen IV
	} },
	{ name = "Waffenöle & Steine", step = 1, items = { 18262, 12404, 12643, 23122, 20749, 20748, 23123, 20750 } },
	{ name = "Verbände & Sprengstoff", step = "stack", items = { 14530, 10646, 18641, 260816, 15993, 4390, 8956 } },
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
