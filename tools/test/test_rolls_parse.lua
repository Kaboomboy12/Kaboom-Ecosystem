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

-- 0.3.2: Zeilen kommen über andere Wege (Chatfenster, Systemmeldung), auch doppelt und ohne Link
ChatFrame1 = { AddMessage = function() end }
M.fire("PLAYER_LOGIN")
R.db.drops = { { rollID = 2, link = link, itemID = 12345, name = "Ungetümknochen", list = {
	{ name = "Bro Phet" }, { name = "Lrak Manna" }, { name = "Kargath Riftweaver" } } } }
ChatFrame1:AddMessage("|Hchannel:LOOT|h[Beute]|h: Lrak Manna hat für " .. link .. " Bedarf ausgewählt")
M.fire("CHAT_MSG_LOOT", "Lrak Manna hat für " .. link .. " Bedarf ausgewählt")
M.fire("CHAT_MSG_SYSTEM", "[Beute]: Bro Phet hat für [Ungetümknochen] Gier ausgewählt")
ChatFrame1:AddMessage("[Beute]: Kargath Riftweaver hat für |cff1eff00|Hitem:12345|h[Ungetümknochen]|h|r gepasst.")
ChatFrame1:AddMessage("[Beute]: Wurf für eigenen Bedarf: 14 für " .. link .. " von Lrak Manna")
ChatFrame1:AddMessage("[Beute]: Gewonnen von Lrak Manna: " .. link)
ChatFrame1:AddMessage("[Beute]: Irgendwer würfelt seltsam für Gier")
local d = R.db.drops[1]
for _, e in ipairs(d.list) do print(e.name, e.choice, e.roll, e.won) end
print("winner", d.winner, d.done, #d.list)
print("unknown", #R.db.unknown, R.db.unknown[1] and R.db.unknown[1].msg)
SlashCmdList.KABOOMROLLS("log")
print("unknown after log", #R.db.unknown)

-- 0.3.2: geschützte Systemzeilen überspringen, "Wurf für Gold"
local secret = setmetatable({}, { __eq = function() error("secret") end })
issecretvalue = function(v) return v == "SECRET" end
M.fire("CHAT_MSG_SYSTEM", "SECRET")
issecretvalue = nil
local link2 = "|cff0070dd|Hitem:777|h[Schuppenwachenkrummsäbel]|h|r"
R.db.drops = { { rollID = 3, link = link2, itemID = 777, name = "Schuppenwachenkrummsäbel", list = { { name = "Ziraelia Skybreaker" }, { name = "Kuh Muhnist" } } } }
ChatFrame1:AddMessage("[Beute]: Ziraelia Skybreaker hat für " .. link2 .. " Gier ausgewählt")
ChatFrame1:AddMessage("[Beute]: Wurf für Gold: 87 für " .. link2 .. " von Kuh Muhnist")
ChatFrame1:AddMessage("|cfff0c040Kaboom|r: Fehler in KaboomRolls (CHAT_MSG_SYSTEM)")
for _, e in ipairs(R.db.drops[1].list) do print(e.name, e.choice, e.roll) end
print("unknown", #R.db.unknown)
