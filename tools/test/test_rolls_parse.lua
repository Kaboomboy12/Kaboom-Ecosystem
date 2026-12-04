-- Prüft die Chat-Erkennung von Kaboom Rolls mit den Forever-Texten (Screenshot vom 04.12.2026)
local M = dofile("mock.lua")
C_AddOns = { GetAddOnMetadata = function() return "1" end }
assert(loadfile("../../KaboomKit/Core.lua"))("KaboomKit")
M.fire("ADDON_LOADED", "KaboomKit")
assert(loadfile("../../KaboomRolls/Core.lua"))("KaboomRolls")
M.fire("ADDON_LOADED", "KaboomRolls")
local R = KaboomRolls
R.Show = function() end
local link = "|cff1eff00|Hitem:12345::::::::60:::::|h[Ungetümknochen]|h|r"
R.db = R.db or {}
R.db.drops = { { rollID = 1, link = link, itemID = 12345, list = {
	{ name = "Bro Phet" }, { name = "Frentenuca Peinador" }, { name = "Kargath Riftweaver" }, { name = "Lrak Manna" }, { name = "Ufthak Schwarzfalke" } } } }
for _, m in ipairs({
	"Frentenuca Peinador hat für " .. link .. " Gier ausgewählt",
	"[Beute]: Lrak Manna hat für " .. link .. " Bedarf ausgewählt",
	"Bro Phet hat für " .. link .. " gepasst.",
	"Wurf für eigenen Bedarf: 14 für " .. link .. " von Lrak Manna",
	"Gewonnen von Lrak Manna: " .. link,
}) do print(R:ParseLoot(m)) end
local d = R.db.drops[1]
for _, e in ipairs(d.list) do print(e.name, e.choice, e.roll, e.won) end
print("winner", d.winner, d.done)
