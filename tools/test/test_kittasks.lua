-- Taskmanager in Kaboom Kit: Messung nur bei offenem Fenster, Sortierung, Abschalten vormerken
local M = dofile("uimock.lua")
C_AddOns = { GetAddOnMetadata = function() return "1" end }
local ADDONS = { { "KaboomKit", "Kaboom |cfff0c040Kit|r" }, { "Details", "Details!" }, { "WeakAuras", "WeakAuras" }, { "Nicht", "Nicht geladen", false } }
local cpuCalls, memCalls, disabled = 0, 0, {}
C_AddOns.GetNumAddOns = function() return #ADDONS end
C_AddOns.GetAddOnInfo = function(i) return ADDONS[i][1], ADDONS[i][2] end
C_AddOns.IsAddOnLoaded = function(i) return ADDONS[i][3] ~= false end
C_AddOns.DisableAddOn = function(n) disabled[n] = true end
C_AddOns.EnableAddOn = function(n) disabled[n] = nil end
Enum = Enum or {}
Enum.AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, PeakTime = 4, CountTimeOver50Ms = 8 }
local CPU = { KaboomKit = 0.02, Details = 1.4, WeakAuras = 3.1 }
C_AddOnProfiler = {
	GetAddOnMetric = function(n, m) cpuCalls = cpuCalls + 1 if m == 8 then return n == "WeakAuras" and 3 or 0 end return CPU[n] * (m == 4 and 20 or 1) end,
	GetApplicationMetric = function() return 16 end,
}
UpdateAddOnMemoryUsage = function() memCalls = memCalls + 1 end
GetAddOnMemoryUsage = function(n) return ({ KaboomKit = 800, Details = 30000, WeakAuras = 120000 })[n] end
ReloadUI = function() print("ReloadUI") end
local clk = 0
debugprofilestop = function() clk = clk + 0.6 return clk end
GetFramerate = function() return 60 end
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Tasks", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
M.fire("ADDON_LOADED", "KaboomKit")
M.fire("PLAYER_LOGIN")
local T = KaboomKit.Tasks
print("vor dem Öffnen", cpuCalls, memCalls)
SlashCmdList.KABOOM("task")
local f = _G.KaboomKitTasks
print("offen", f:IsShown(), "cpu", cpuCalls > 0, "mem", memCalls)
local list = f.inset and nil
-- Liste aus dem Fenster holen
local L
for _, o in ipairs(M.objs) do if o.data and o.SetData and o._parent == f.inset then L = o end end
local function names() local t = {} for _, r in ipairs(L.data) do t[#t + 1] = r.name .. "=" .. tostring(r.cpu) .. "/" .. string.format("%.0f", r.share or -1) end return table.concat(t, " ") end
print("sortiert", names())
-- Tick: vor 1 s keine Messung, danach schon
local c0 = cpuCalls
M.run(f, "OnUpdate", 0.1)
print("gleich wieder", cpuCalls == c0)
M.now = M.now + 2
M.run(f, "OnUpdate", 2)
print("nach 2 s", cpuCalls > c0, "mem", memCalls)
-- Fenster zu: keine Messung
T:Toggle(false)
local c1 = cpuCalls
print("zu", f:IsShown(), "OnUpdate läuft nur sichtbar (Spiel)", c1)
T:Toggle(true)
-- Abschalten vormerken
local row
for _, o in ipairs(M.objs) do if o.item and o.item.name == "WeakAuras" then row = o end end
M.run(row, "OnClick", "RightButton")
local menu = KaboomKitMenu
for _, it in ipairs(menu.items) do if it:IsShown() and it.entry and it.entry.onClick then it.entry.onClick() break end end
print("vorgemerkt", disabled.WeakAuras, "kit schützt sich selbst")
for _, o in ipairs(M.objs) do if o.item and o.item.name == "KaboomKit" then row = o end end
M.run(row, "OnClick", "RightButton")
print("errors", #(KaboomKitDB.errors or {}))
for _, e in ipairs(KaboomKitDB.errors or {}) do print(e.msg) end
-- Ladephase herausrechnen
local timers = {}
C_Timer = { After = function(t, fn) timers[#timers + 1] = fn end }
M.fire("PLAYER_ENTERING_WORLD")
for _, fn in ipairs(timers) do fn() end
local wa
M.now = M.now + 5
M.run(f, "OnUpdate", 2)
for _, r in ipairs(L.data) do if r.name == "WeakAuras" then wa = r end end
print("hänger nach Ladephase", wa.hang)
-- Taskmanager als eigene Zeile, von der Kit-Zeile abgezogen
local tm, kit
for _, r in ipairs(L.data) do if r.virtual then tm = r elseif r.name == "KaboomKit" then kit = r end end
print("taskmanager-zeile", tm and tm.title, tm and tm.cpu ~= nil, "kit", kit and kit.cpu, "summe kit+tm", kit and tm and (kit.cpu + (tm.cpu or 0)))
for _, o in ipairs(M.objs) do if o.item and o.item.virtual then print("zeile", o.name:GetText()) end if o.item and o.item.name == "KaboomKit" then print("zeile", o.name:GetText()) end end
print("errors", #(KaboomKitDB.errors or {}))
