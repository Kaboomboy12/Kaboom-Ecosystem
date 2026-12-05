-- Würfel-Fenster: mehrere Gegenstände derselben Beute → Zusatzfenster untereinander
local M = dofile("uimock.lua")
C_AddOns = { GetAddOnMetadata = function() return "1" end }
ChatFrameUtil = { InsertLink = function() end }
local timers = {}
C_Timer = { After = function(t, fn) timers[#timers + 1] = fn end, NewTicker = function() return { Cancel = function() end } end }
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
M.fire("ADDON_LOADED", "KaboomKit")
assert(loadfile("../../KaboomRolls/Core.lua"))("KaboomRolls")
assert(loadfile("../../KaboomRolls/UI.lua"))("KaboomRolls")
M.fire("ADDON_LOADED", "KaboomRolls")
local R = KaboomRolls
local P = { player = { "Ufthak", "SHAMAN" }, party1 = { "Bob", "MAGE" } }
UnitExists = function(u) return P[u] ~= nil end
UnitName = function(u) return P[u] and P[u][1] end
GetUnitName = UnitName
UnitClass = function(u) return nil, P[u] and P[u][2] end
IsInRaid = function() return false end
local items = { [1] = { "A", 4001 }, [2] = { "B", 4002 }, [3] = { "C", 4003 }, [4] = { "D", 4004 } }
GetLootRollItemInfo = function(id) return 1, items[id][1], 1, 3 end
GetLootRollItemLink = function(id) return "|cff0070dd|Hitem:" .. items[id][2] .. "|h[" .. items[id][1] .. "]|h|r" end
local function state(tag)
	local out = {}
	for _, n in ipairs({ "KaboomRollsFrame", "KaboomRollsFrame2", "KaboomRollsFrame3" }) do
		local f = _G[n]
		if f then
			local p = f._points.TOPLEFT or f._points.BOTTOMLEFT
			out[#out + 1] = n .. "=" .. tostring(f:IsShown()) .. (p and ("@" .. tostring(p[1]) .. ":" .. p[2]) or "")
		end
	end
	local shows = {}
	for k, p in ipairs(R.UIPanels) do shows[k] = p.frame:IsShown() and p.drop and p.drop.name or "-" end
	print(tag, table.concat(out, " "), "zeigt", table.concat(shows, ","))
end
M.fire("START_LOOT_ROLL", 1, 60000)
state("1 Gegenstand")
M.fire("START_LOOT_ROLL", 2, 60000)
M.fire("START_LOOT_ROLL", 3, 60000)
state("3 Gegenstände")
-- welche Gegenstände zeigen die Fenster?
for _, n in ipairs({ "KaboomRollsFrame", "KaboomRollsFrame2", "KaboomRollsFrame3" }) do
	for _, o in ipairs(M.objs) do
		if o._type == "FontString" and o._props.text and o._props.text:find("|cff") and o._props.text:find("%u|r$") then end
	end
end
M.run(_G.KaboomRollsFrame2.close, "OnClick")
state("Fenster 2 zu")
R:Refresh()
state("nach Refresh")
M.now = (M.now or 0) + 100
local t0 = time
time = function() return t0() + 100 end
M.fire("START_LOOT_ROLL", 4, 60000)
state("neue Beute")
R:Toggle(false)
state("Hauptfenster zu")
R:Test(3)
state("Test 3")
local function hgt(n) local f = _G[n] return f and string.format("%.0fx%.0f", f:GetWidth(), f:GetHeight()) end
local rowsMain = 0 for _, o in ipairs(M.objs) do if o._parent and o.item and o.item.name and o:IsShown() then rowsMain = rowsMain + 1 end end
print("größe", hgt("KaboomRollsFrame"), hgt("KaboomRollsFrame2"), hgt("KaboomRollsFrame3"))
print("errors", #(KaboomKitDB.errors or {}))
for _, e in ipairs(KaboomKitDB.errors or {}) do print(e.msg or e[1] or e.text) end
-- 0.6.0: Transparenz und Ausblenden nach dem Würfeln
R.opt.alpha, R.opt.fade = 0.7, 15
R:Toggle(false)
items[5] = { "E", 4005 }
M.now = M.now + 100
M.fire("START_LOOT_ROLL", 5, 60000)
local f = _G.KaboomRollsFrame
local function a() return string.format("%.2f", f:GetAlpha()) end
print("neu offen", f:IsShown(), "alpha", a())
R.FadeTick() M.now = M.now + 20 R.FadeTick()
print("läuft noch: bleibt", f:IsShown(), a())
for _, d in ipairs(R:Drops()) do d.done = true end
R.FadeTick() M.now = M.now + 10 R.FadeTick()
print("fertig +10 s", f:IsShown(), a())
M.mouseOver = f M.now = M.now + 30 R.FadeTick()
print("maus drüber +30 s", f:IsShown(), a())
M.mouseOver = nil R.FadeTick() M.now = M.now + 16.5 R.FadeTick()
print("blendet aus", f:IsShown(), a())
M.now = M.now + 2 R.FadeTick()
print("weg", f:IsShown())
R:Toggle(true) M.now = M.now + 300 R.FadeTick()
print("von Hand offen bleibt", f:IsShown(), a())
for _, e in ipairs(KaboomKitDB.errors or {}) do if not e.msg:find("Minimap") then print("ERR", e.msg) end end
print("größe standard", M.dump(_G.KaboomRollsFrame._props.Scale))
R:Menu(_G.KaboomRollsFrame)
for _, it in ipairs(KaboomKitMenu.items) do if it:IsShown() and it.entry and it.entry.text and it.entry.text:find("80 %%") then it.entry.onClick() end end
print("größe 80", M.dump(_G.KaboomRollsFrame._props.Scale), R.opt.scale)
-- 0.7.1: Griff skaliert
local f1 = _G.KaboomRollsFrame
local grip
for _, o in ipairs(M.objs) do if o._parent == f1 and o._scripts and o._scripts.OnMouseDown and o._scripts.OnMouseUp and o._props.NormalTexture then grip = o end end
print("griff", grip ~= nil)
if grip then
	M.cx = 300 M.run(grip, "OnMouseDown") M.cx = 300 - 0.3 * f1:GetWidth() grip._scripts.OnUpdate(grip, 0.1) M.run(grip, "OnMouseUp")
	print("nach Ziehen skala", R.opt.scale, M.dump(f1._props.Scale), "punkt", R.db.window.point)
	M.cx = 300 M.run(grip, "OnMouseDown") M.cx = -5000 grip._scripts.OnUpdate(grip, 0.1) M.run(grip, "OnMouseUp")
	print("ganz klein", R.opt.scale)
end
for _, e in ipairs(KaboomKitDB.errors or {}) do if not e.msg:find("Minimap") then print("ERR", e.msg) end end
