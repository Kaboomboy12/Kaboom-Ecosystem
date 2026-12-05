-- Capital Lite 1.0 (aus Capital erzeugt): lädt alle Dateien wie im Spiel, Stöbern → Verlauf → Kit.Price,
-- Komplettscan, Tooltip-Zeilen, kleiner Graph am AH. Modus "aus": volles Capital aktiv → Lite bleibt still.
local mode = arg[1] or "allein"
local M = dofile("uimock.lua")
UISpecialFrames = {}
ITEM_QUALITY_COLORS = { [2] = { hex = "|cff1eff00" } }
M.items[100] = { name = "Leinenstoff", vendor = 40 }
local postCalls = {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCalls[#postCalls + 1] = fn end }
Enum = Enum or {} Enum.TooltipDataType = { Item = 0 }
C_AddOns = { GetAddOnMetadata = function() return "1" end, GetNumAddOns = function() return 0 end,
	IsAddOnLoaded = function(n) return mode == "aus" and n == "KaboomCapital" end,
	GetAddOnEnableState = function() return 0 end }
GetRealmName = function() return "Test" end
UnitFactionGroup = function() return "Horde", "Horde" end
local browse = {}
C_AuctionHouse = C_AuctionHouse or {}
local AHM = C_AuctionHouse
AHM.GetBrowseResults = function() return browse end
AHM.ReplicateItems = function() end
AHM.GetNumReplicateItems = function() return 2 end
AHM.GetReplicateItemInfo = function(i) if i == 0 then return nil, nil, 5, nil, nil, nil, nil, nil, nil, 1000, nil, nil, nil, nil, nil, nil, 100 end return nil, nil, 2, nil, nil, nil, nil, nil, nil, 900, nil, nil, nil, nil, nil, nil, 200 end
local files = { "Guard", "Core", "History", "Trades", "Inventory", "Scanner", "Widgets", "Peek", "Tooltip", "Lite" }
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Tasks", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
for _, f in ipairs(files) do assert(loadfile("../../KaboomCapitalLite/" .. f .. ".lua"))("KaboomCapitalLite") end
if mode == "alt" then KaboomCapitalLiteDB = { version = 1, opt = { fullAuto = true }, realms = { ["Test - Horde"] = { p = { [100] = 5 }, t = { [100] = 1 } } } } end
M.fire("ADDON_LOADED", "KaboomKit")
M.fire("ADDON_LOADED", "KaboomCapitalLite")
M.fire("PLAYER_LOGIN")
M.advance(1)
local FB = KaboomCapitalLiteFB
print("aus?", tostring(KaboomCapitalLiteOff), "FB", FB ~= nil, "Tooltip-Hooks", #postCalls)
if mode == "aus" then
	assert(KaboomCapitalLiteOff and FB == nil and #postCalls == 0)
	SlashCmdList.KABOOMCAPITALLITE("")
	for _, e in ipairs(KaboomKit.Errors()) do print("ERR", e.msg) end
	return
end
print("DB", KaboomCapitalLiteDB.lite2, KaboomCapitalLiteDB.realms and next(KaboomCapitalLiteDB.realms))
-- AH auf, Spieler stöbert
AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
AuctionHouseFrame.SelectBrowseResult = function() end
M.fire("AUCTION_HOUSE_SHOW")
browse = { { itemKey = { itemID = 100 }, minPrice = 1234, totalQuantity = 77 } }
M.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
print("Kit.Price nach Stöbern", KaboomKit.Price(100))
assert(KaboomKit.Price(100) == 1234)
-- Komplettscan
SlashCmdList.KABOOMCAPITALLITE("scan")
M.fire("REPLICATE_ITEM_LIST_UPDATE")
for _ = 1, 3 do for _, o in ipairs(M.objs) do if o._shown and o._scripts.OnUpdate then o._scripts.OnUpdate(o, 0.02) end end end
print("Kit.Price 200 nach Scan", KaboomKit.Price(200))
assert(KaboomKit.Price(200) == 450)
-- Tooltip
local lines = {}
local tt = { AddLine = function(_, a) lines[#lines + 1] = tostring(a) end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = tostring(a) .. " = " .. tostring(b) end,
	GetOwner = function() return nil end, NumLines = function() return #lines end, Show = function() end, GetName = function() return "GameTooltip" end, IsForbidden = function() return false end }
setmetatable(tt, { __index = function(t, k) return function() end end })
for _, fn in ipairs(postCalls) do fn(tt, { id = 100 }) end
for _, l in ipairs(lines) do print("TT", l) end
assert(#lines >= 2)
-- kleiner Graph
FB.AHPeek:Show(100)
print("Graph", _G.KaboomCapitalLitePeek and _G.KaboomCapitalLitePeek:IsShown(), FB.AHPeek.info:GetText())
SlashCmdList.KABOOMCAPITALLITE("")
for _, l in ipairs(M.chat or {}) do if l:find("Lite") then print("CHAT", l) end end
for _, e in ipairs(KaboomKit.Errors()) do if not e.msg:find("Minimap") then print("ERR", e.where, e.msg) end end
for _, e in ipairs(FB.db.errors) do print("FBERR", e.where, e.msg) end
