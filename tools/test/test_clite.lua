-- Capital Lite: Übernahme aus Capital (wenn aktiv), Preisquelle und Tooltip (wenn allein)
local mode = arg[1] or "mit"
local M = dofile("uimock.lua")
UISpecialFrames = {}
local postCalls = {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCalls[#postCalls + 1] = fn end }
Enum = Enum or {} Enum.TooltipDataType = { Item = 0 }
C_AddOns = { GetAddOnMetadata = function() return "1" end, GetNumAddOns = function() return 0 end,
	IsAddOnLoaded = function(n) return mode == "mit" and n == "KaboomCapital" end }
GetRealmName = function() return "Test" end
UnitFactionGroup = function() return "Horde" end
if mode == "mit" then
	local P = { [100] = { 5000, M.now - 100 }, [200] = { 7, M.now - 50 } }
	ScalableLoot = { R = { hist = { [100] = {} }, full = { [200] = {}, [300] = {} } },
		History = { Price = function(_, id, house) local e = P[id] if e and house == "faction" then return e[1], e[2] end end } }
end
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Tasks", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
assert(loadfile("../../KaboomCapitalLite/Core.lua"))("KaboomCapitalLite")
KaboomCapitalLiteDB = mode == "allein" and { realms = { ["Test - Horde"] = { p = { [100] = 5000 }, t = { [100] = M.now - 7200 } } } } or nil
M.fire("ADDON_LOADED", "KaboomKit")
M.fire("ADDON_LOADED", "KaboomCapitalLite")
M.fire("PLAYER_LOGIN")
local CL = KaboomCapitalLite
print("aktiv", CL.active)
if mode == "mit" then
	M.advance(21)
	for _ = 1, 3 do for _, o in ipairs(M.objs) do if o._shown and o._scripts.OnUpdate then o._scripts.OnUpdate(o, 0.02) end end end
	local r = CL:Realm()
	for k, v in pairs(r.p) do print("p", k, v) end
	print("übernommen", r.p[100], r.p[200], r.p[300], r.syncN)
	assert(r.p[100] == 5000 and r.p[200] == 7 and r.syncN == 2)
	print("Kit.Price", Kit and Kit.Price(100))
	SlashCmdList.KABOOMCAPITALLITE("")
else
	print("Kit.Price", KaboomKit.Price(100))
	assert(KaboomKit.Price(100) == 5000)
	local lines = {}
	local tt = { AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. " = " .. b end, GetOwner = function() return { count = 20 } end }
	for _, fn in ipairs(postCalls) do fn(tt, { id = 100 }) end
	for _, fn in ipairs(postCalls) do fn(tt, { id = 999 }) end
	for _, l in ipairs(lines) do print("TT", l) end
	assert(#lines == 2)
	SlashCmdList.KABOOMCAPITALLITE("tooltip")
	lines = {}
	for _, fn in ipairs(postCalls) do fn(tt, { id = 100 }) end
	assert(#lines == 0)
end
for _, e in ipairs(KaboomKit.Errors()) do print("ERR", e.where, e.msg) end
print("errors", #KaboomKit.Errors())
