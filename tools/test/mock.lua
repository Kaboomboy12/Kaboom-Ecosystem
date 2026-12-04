-- Kleine Nachbildung der WoW-Umgebung für Tests außerhalb des Spiels (lua5.1).
-- Nur was die getesteten Dateien brauchen; alles andere fällt auf einen „Alles-schluckt“-Stub zurück.
local M = { now = 1764800000, money = 1000000, timers = {}, events = {}, hooks = {} }
_G.MOCK = M

function time(t) if t then return os.time(t) end return M.now end
date = function(fmt, t) return os.date(fmt, t or M.now) end
GetTime = function() return M.now end
GetMoney = function() return M.money end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strlower, strupper, strsplit = string.lower, string.upper, function(sep, s)
	local out = {}
	for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
	return unpack(out)
end
tinsert, tremove = table.insert, table.remove
debugstack = function() return "" end
geterrorhandler = function() return function(e) print("FEHLER", e) end end
UnitFactionGroup = function() return M.faction or "Alliance" end
UnitName = function() return M.player or "Testa", nil end
UnitGUID = function() return "Player-1-0001" end
GetRealmName = function() return M.realm or "Testrealm" end
GetLocale = function() return "deDE" end
GetBuildInfo = function() return "1.16.1", "1", "Dez 2026", 16001 end
IsShiftKeyDown = function() return false end

-- Sammelobjekt: jede unbekannte Methode tut nichts und gibt sich selbst zurück
local function stub(name)
	local o = { _name = name, _scripts = {} }
	return setmetatable(o, { __index = function(t, k)
		if k == "SetScript" then return function(self, ev, fn) self._scripts[ev] = fn end end
		if k == "GetScript" then return function(self, ev) return self._scripts[ev] end end
		if k == "HookScript" then return function(self, ev, fn) local old = self._scripts[ev]; self._scripts[ev] = function(...) if old then old(...) end fn(...) end end end
		if k == "RegisterEvent" then return function(self, ev) M.events[ev] = M.events[ev] or {}; table.insert(M.events[ev], self) end end
		if k == "IsShown" or k == "IsVisible" then return function(self) return self._shown ~= false end end
		if k == "Show" then return function(self) self._shown = true end end
		if k == "Hide" then return function(self) self._shown = false end end
		if k == "SetShown" then return function(self, on) self._shown = on and true or false end end
		if k == "GetWidth" or k == "GetHeight" then return function() return 100 end end
		if k == "GetText" then return function(self) return self._text end end
		if k == "SetText" then return function(self, x) self._text = x end end
		if k == "GetNumPoints" then return function() return 0 end end
		return function(self, ...) if self == t then return t end return stub(k) end
	end })
end
M.stub = stub
CreateFrame = function(kind, name) local f = stub(name or kind) if name then _G[name] = f end return f end
UIParent = stub("UIParent")
GameTooltip = stub("GameTooltip")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) M.chat = M.chat or {}; table.insert(M.chat, msg) end }
SlashCmdList = {}

function hooksecurefunc(a, b, c)
	local tbl, name, fn = a, b, c
	if type(a) == "string" then tbl, name, fn = _G, a, b end
	local old = tbl[name]
	tbl[name] = function(...) local r = { old(...) } fn(...) return unpack(r) end
end

C_Timer = {
	After = function(sec, fn) table.insert(M.timers, { at = M.now + sec, fn = fn }) end,
	NewTicker = function(sec, fn) M.tickers = M.tickers or {} table.insert(M.tickers, fn) return { Cancel = function() end } end,
	NewTimer = function(sec, fn) table.insert(M.timers, { at = M.now + sec, fn = fn }) return { Cancel = function() end } end,
}
-- Zeit vorlaufen lassen und fällige Timer ausführen
function M.advance(sec)
	M.now = M.now + sec
	local again = true
	while again do
		again = false
		for i, t in ipairs(M.timers) do
			if t.at <= M.now then table.remove(M.timers, i) t.fn() again = true break end
		end
	end
end
-- Spielereignis auslösen
function M.fire(ev, ...)
	for _, f in ipairs(M.events[ev] or {}) do
		local h = f._scripts.OnEvent
		if h then h(f, ev, ...) end
	end
end

M.items = {}
C_Item = {
	GetItemInfo = function(id) local it = M.items[tonumber(id) or id] if it then return it.name, "|Hitem:" .. id .. "|h[" .. it.name .. "]|h", it.q or 1, 1, 1, it.class or "Handwerkswaren", "", 1, "", it.icon or 1, it.vendor or 0, it.classID or 7 end end,
	GetItemNameByID = function(id) local it = M.items[id] return it and it.name end,
	GetItemIconByID = function() return 1 end,
	GetItemQualityByID = function(id) local it = M.items[id] return it and it.q end,
	RequestLoadItemDataByID = function() end,
	GetItemInfoInstant = function(id) return id end,
}
GetItemInfo = C_Item.GetItemInfo
C_AuctionHouse = {}
C_Container = { GetContainerNumSlots = function() return 0 end }
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return 0 end }) end })
ITEM_QUALITY_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, hex = "|cffffffff" } end })

-- Datei laden wie der Client: (Addon-Name, Namespace)
function M.load(path, ns)
	local f = assert(loadfile(path))
	return f("KaboomCapital", ns or M.ns)
end
-- kleine Prüfhilfen
M.fails, M.passes = 0, 0
function M.eq(got, want, what)
	if got == want then M.passes = M.passes + 1 return true end
	M.fails = M.fails + 1
	print(("  FALSCH: %s: erwartet %s, bekommen %s"):format(what, tostring(want), tostring(got)))
end
function M.near(got, want, what, tol)
	if got and math.abs(got - want) <= (tol or 0.01) then M.passes = M.passes + 1 return true end
	M.fails = M.fails + 1
	print(("  FALSCH: %s: erwartet ~%s, bekommen %s"):format(what, tostring(want), tostring(got)))
end
-- Tabelle sortiert und eindeutig als Text (für Vergleichstests)
function M.dump(v, depth)
	depth = depth or 0
	if type(v) == "number" then
		if v == math.floor(v) then return string.format("%d", v) end
		return string.format("%.6g", v)
	end
	if type(v) ~= "table" then return tostring(v) end
	if depth > 8 then return "{...}" end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b)
		if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
		return type(a) < type(b)
	end)
	local parts = {}
	for _, k in ipairs(keys) do
		if type(v[k]) ~= "function" then parts[#parts + 1] = tostring(k) .. "=" .. M.dump(v[k], depth + 1) end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
function M.done(name)
	print(("%s: %d ok, %d falsch"):format(name, M.passes, M.fails))
	if M.fails > 0 then os.exit(1) end
end
return M
