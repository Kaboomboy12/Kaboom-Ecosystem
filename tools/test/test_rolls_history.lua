-- Würfel-Daten über C_LootHistory (Forever 1.60.1: lootListKey)
local M = dofile("mock.lua")
C_AddOns = { GetAddOnMetadata = function() return "1" end }
assert(loadfile("../../KaboomKit/Core.lua"))("KaboomKit")
M.fire("ADDON_LOADED", "KaboomKit")
assert(loadfile("../../KaboomRolls/Core.lua"))("KaboomRolls")
M.fire("ADDON_LOADED", "KaboomRolls")
local R = KaboomRolls
local P = { player = { "Ufthak Schwarzfalke", "SHAMAN" }, party1 = { "Bobbert Shampain", "MAGE" }, party2 = { "Inktra Issara", "PRIEST" } }
UnitExists = function(u) return P[u] ~= nil end
UnitName = function(u) return P[u] and P[u][1] end
GetUnitName = function(u) return P[u] and P[u][1] end
UnitClass = function(u) return nil, P[u] and P[u][2] end
IsInRaid = function() return false end
local shown = 0
R.Show = function() shown = shown + 1 end
GetItemInfo = function() return "Spinnenchitinwickel", nil, 2, nil, nil, nil, nil, nil, nil, 123 end
local link = "|cff1eff00|Hitem:4444|h[Spinnenchitinwickel]|h|r"
local infos = { { playerName = "Bobbert Shampain", playerClass = "MAGE", state = 4 },
	{ playerName = "Inktra Issara-Forever", playerClass = "PRIEST", state = 3 },
	{ playerName = "Ufthak Schwarzfalke", playerClass = "SHAMAN", state = 3, isSelf = true } }
local drop = { lootListKey = 7, itemHyperlink = link, playerRollState = 3, rollInfos = infos, startTime = 0, duration = 180000 }
C_LootHistory = {
	GetAllEncounterInfos = function() return { { encounterID = 99 } } end,
	GetSortedDropsForEncounter = function(id) return id == 99 and { drop } or {} end,
}
-- 1) Runde per START_LOOT_ROLL, dann Daten
GetLootRollItemInfo = function() return 123, "Spinnenchitinwickel", 1, 2 end
GetLootRollItemLink = function() return link end
M.fire("START_LOOT_ROLL", 5, 180000)
M.fire("LOOT_HISTORY_UPDATE_DROP", 99, 7)
local d = R.db.drops[1]
print("#drops", #R.db.drops, "hist", d.hist, "rollID", d.rollID)
for _, e in ipairs(d.list) do print(e.name, e.choice, e.roll, e.won) end
-- 2) Würfe und Gewinner
infos[1].state = 5; infos[2].roll = 77; infos[3].roll = 12; infos[2].isWinner = true
drop.winner = infos[2]
M.fire("LOOT_HISTORY_UPDATE_DROP", 99, 7)
for _, e in ipairs(d.list) do print(e.name, e.choice, e.roll, e.won) end
print("winner", d.winner, d.done, "#drops", #R.db.drops)
-- 3) geschützte Werte
issecretvalue = function(v) return v == "Geheim" end
drop.lootListKey = 8; drop.itemHyperlink = "|cff1eff00|Hitem:5555|h[Neu]|h|r"; drop.winner = nil
infos[1].playerName = "Geheim"
M.fire("LOOT_HISTORY_UPDATE_ENCOUNTER", 99)
print("#drops", #R.db.drops, "shown", shown, "errors", #(KaboomKitDB.errors or {}))
SlashCmdList.KABOOMROLLS("log")
for _, l in ipairs(M.chat or {}) do print("chat", l) end
