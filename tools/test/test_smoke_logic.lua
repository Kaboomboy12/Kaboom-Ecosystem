-- Rauchtest: echter Core + Logik-Dateien zusammen laden, Start auslösen, Zeit laufen lassen. Keine Fehler erlaubt.
local M = dofile("mock.lua")
local errs = {}
geterrorhandler = function() return function(e) errs[#errs + 1] = e end end
C_AddOns = { GetAddOnMetadata = function() return "test" end, IsAddOnLoaded = function() return false end }
for i = 1, 5 do M.items[i] = { name = "Ding" .. i } end
local ns = {}
for _, f in ipairs({ "Core", "History", "Trades", "Inventory", "Scanner", "Tooltip" }) do
	local fn = assert(loadfile("../../KaboomCapital/" .. f .. ".lua"))
	fn("KaboomCapital", ns)
end
ScalableLootDB = { realms = { ["Testrealm - Alliance"] = { analyse = { { itemID = 1, name = "Ding1" }, { itemID = 2 } } } } }
M.fire("ADDON_LOADED", "KaboomCapital")
M.fire("PLAYER_LOGIN")
M.fire("PLAYER_ENTERING_WORLD", true, false)
M.advance(30)
for _, t in ipairs(M.tickers or {}) do pcall(t) end
local FB = ScalableLoot
FB.Call("Tooltip", function() if FB.Tooltip and FB.Tooltip.Build then local lines = FB.Tooltip:Build(1, true) print("Tooltipzeilen", lines and #lines) end end)
M.advance(4000)
for _, l in ipairs(M.chat or {}) do print("CHAT " .. l) end
print("Fehler:", #errs) for _, e in ipairs(errs) do print("  " .. tostring(e)) end
os.exit(#errs == 0 and 0 or 1)
