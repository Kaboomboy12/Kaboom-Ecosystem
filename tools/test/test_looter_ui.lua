-- Kaboom Looter: kleiner ziehen, Knöpfe schrumpfen mit, Zeilen fallen von unten weg
local M = dofile("uimock.lua")
Minimap = CreateFrame("Frame", "Minimap", UIParent)
C_AddOns = C_AddOns or { GetAddOnMetadata = function() return "1" end }
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Tasks", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
for _, f in ipairs({ "Core", "UI" }) do assert(loadfile("../../KaboomLooter/" .. f .. ".lua"))("KaboomLooter") end
M.fire("ADDON_LOADED", "KaboomKit")
M.fire("ADDON_LOADED", "KaboomLooter")
M.fire("PLAYER_LOGIN")
local L = KaboomKit.addons.KaboomLooter
L:Toggle(true)
local f = _G.KaboomLooterFrame
local function btns()
	local out = {}
	for _, o in ipairs(M.objs) do
		if o._parent and o._type == "Button" and o.GetText and ({ Start = 1, Stop = 1, Neu = 1 })[o:GetText() or ""] then out[#out + 1] = o:GetText() .. "=" .. o:GetWidth() end
	end
	return table.concat(out, " ")
end
local function rowsShown()
	local n = 0
	for _, o in ipairs(M.objs) do if o._parent and o.label and o.y and o:IsShown() then n = n + 1 end end
	return n
end
for _, sz in ipairs({ { 226, 196 }, { 190, 150 }, { 170, 110 } }) do
	f:SetSize(sz[1], sz[2])
	M.run(f, "OnSizeChanged")
	print(sz[1] .. "x" .. sz[2], btns(), "zeilen " .. rowsShown())
end
print("errors", #(KaboomKitDB.errors or {}))
for _, e in ipairs(KaboomKitDB.errors or {}) do print(e.where, e.msg) end
