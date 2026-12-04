-- Kaboom Kit: gemeinsamer Kern für alle Kaboom-Addons
-- Enthält: Ereignisse, Fehlerliste, Chat-Ausgabe, Gold- und Zahlenformat, Gegenstands-Hilfen,
-- Anmeldung der Addons (für das Übersichtsfenster) und eine Preis-Schnittstelle.
-- Keine Kommunikation nach außen: keine Addon-Nachrichten, kein Chat an andere, keine Post.
local ADDON = ...
local Kit = {}
_G.KaboomKit = Kit
Kit.NAME = "Kaboom"
Kit.API = 2 -- wird erhöht, wenn sich die Schnittstelle für die Addons ändert

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
Kit.VERSION = (GetMeta and GetMeta(ADDON, "Version")) or "?"
Kit.GetMeta = GetMeta

local OPT_DEFAULTS = { style = "classic", fontScale = 1.1 }

---------------------------------------------------------------------------
-- Fehlerliste (gemeinsam für alle Kaboom-Addons, höchstens 30 Einträge)
---------------------------------------------------------------------------
local earlyErrors = {}
local function errorStore() return (Kit.db and Kit.db.errors) or earlyErrors end
local function trace(e)
	return { msg = tostring(e), stack = debugstack and debugstack(2, 10, 0) or "" }
end

-- quiet = true: nur in die Liste eintragen (für Addons, die selbst schon im Chat melden, z. B. Kaboom Capital)
function Kit.ReportError(info, where, owner, quiet)
	if type(info) ~= "table" then info = { msg = tostring(info), stack = "" } end
	where, owner = where or "?", owner or Kit.NAME
	local list = errorStore()
	local key = owner .. "|" .. where .. "|" .. info.msg
	local now = date("%d.%m. %H:%M:%S")
	for _, e in ipairs(list) do
		if e.key == key then
			e.n, e.last = e.n + 1, now
			return
		end
	end
	local a = Kit.addons and Kit.addons[owner]
	table.insert(list, 1, { key = key, owner = owner, where = where, msg = info.msg, stack = info.stack,
		n = 1, first = now, last = now, v = a and a.version or Kit.VERSION })
	while #list > 30 do table.remove(list) end
	if Kit.Fire then Kit:Fire("ERRORS") end
	if quiet then return end
	Kit.Print("|cffff6060Fehler in %s (%s):|r %s  |cff9d9d9d(/kaboom fehler)|r", owner, where, info.msg)
	pcall(geterrorhandler(), info.msg)
end

function Kit.Errors() return errorStore() end
function Kit.ClearErrors()
	wipe(errorStore())
	Kit:Fire("ERRORS")
end

-- Ruft fn geschützt auf; ein Fehler landet in der Fehlerliste statt das Addon anzuhalten
function Kit.Call(where, fn, ...)
	local n, a = select("#", ...), { ... }
	local ok, info = xpcall(function() return fn(unpack(a, 1, n)) end, trace)
	if not ok then Kit.ReportError(info, where) end
	return ok
end
local function callAs(owner, where, fn, ...)
	local n, a = select("#", ...), { ... }
	local ok, info = xpcall(function() return fn(unpack(a, 1, n)) end, trace)
	if not ok then Kit.ReportError(info, where, owner) end
	return ok
end

-- Für OnUpdate: fn(self, elapsed) geschützt; where darf eine Funktion sein (Text erst im Fehlerfall)
local function safeUpdate(owner, where, fn)
	local s, e
	local function call() return fn(s, e) end
	return function(self, elapsed)
		s, e = self, elapsed
		local ok, info = xpcall(call, trace)
		if not ok then Kit.ReportError(info, type(where) == "function" and where() or where, owner) end
	end
end
function Kit.SafeUpdate(where, fn) return safeUpdate(Kit.NAME, where, fn) end

---------------------------------------------------------------------------
-- Ereignisse des Spiels (ein gemeinsamer Rahmen) und interne Nachrichten
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
local function onEvent(owner, event, fn)
	if not handlers[event] then
		local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
		if not ok then return false end
		handlers[event] = {}
	end
	table.insert(handlers[event], { owner = owner, fn = fn })
	return true
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		local h = list[i]
		callAs(h.owner, event, h.fn, ...)
	end
end)
function Kit:On(event, fn) return onEvent(Kit.NAME, event, fn) end

local listeners = {}
function Kit:Listen(msg, fn)
	listeners[msg] = listeners[msg] or {}
	table.insert(listeners[msg], fn)
end
function Kit:Fire(msg, ...)
	local list = listeners[msg]
	if not list then return end
	for i = 1, #list do Kit.Call("Nachricht " .. msg, list[i], ...) end
end

---------------------------------------------------------------------------
-- Chat-Ausgabe (nur im eigenen Chatfenster)
---------------------------------------------------------------------------
local function printWith(prefix, fmt, ...)
	local text = select("#", ...) > 0 and string.format(fmt, ...) or tostring(fmt)
	DEFAULT_CHAT_FRAME:AddMessage(prefix .. text)
end
function Kit.Print(fmt, ...) printWith("|cfff0c040Kaboom|r: ", fmt, ...) end

---------------------------------------------------------------------------
-- Zahlen, Gold, Zeit
---------------------------------------------------------------------------
local GOLD, SILVER = 10000, 100
function Kit.Num(n)
	n = math.floor((tonumber(n) or 0) + 0.5)
	local neg = n < 0
	n = math.abs(n)
	local s = BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
	return (neg and "-" or "") .. s
end
function Kit.Money(copper)
	copper = math.floor(tonumber(copper) or 0)
	local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
	if fn and copper >= 0 then
		local ok, text = pcall(fn, copper)
		if ok and text then return text end
	end
	return Kit.MoneyPlain(copper)
end
local function moneyParts(copper, gc, sc, cc)
	copper = math.floor(tonumber(copper) or 0)
	local neg = copper < 0
	copper = math.abs(copper)
	local g, s, c = math.floor(copper / GOLD), math.floor((copper % GOLD) / SILVER), copper % SILVER
	local parts = {}
	if g > 0 then parts[#parts + 1] = Kit.Num(g) .. gc end
	if s > 0 then parts[#parts + 1] = s .. sc end
	if c > 0 or #parts == 0 then parts[#parts + 1] = c .. cc end
	return (neg and "-" or "") .. table.concat(parts, " ")
end
function Kit.MoneyPlain(copper) return moneyParts(copper, "g", "s", "k") end
function Kit.MoneyColored(copper) return moneyParts(copper, "|cffffd100g|r", "|cffc7c7cfs|r", "|cffeda55fk|r") end
function Kit.SplitMoney(copper)
	copper = math.floor(tonumber(copper) or 0)
	return math.floor(copper / GOLD), math.floor((copper % GOLD) / SILVER), copper % SILVER
end
function Kit.JoinMoney(g, s, c)
	return (tonumber(g) or 0) * GOLD + (tonumber(s) or 0) * SILVER + (tonumber(c) or 0)
end
function Kit.Ago(seconds)
	seconds = math.max(0, seconds or 0)
	if seconds < 90 then return "gerade eben" end
	if seconds < 3600 then return string.format("vor %d Min.", math.floor(seconds / 60 + 0.5)) end
	if seconds < 86400 * 2 then return string.format("vor %d Std.", math.floor(seconds / 3600 + 0.5)) end
	return string.format("vor %d Tagen", math.floor(seconds / 86400 + 0.5))
end
function Kit.Duration(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local h, m = math.floor(seconds / 3600), math.floor((seconds % 3600) / 60)
	if h > 0 then return string.format("%d Std. %02d Min.", h, m) end
	return string.format("%d Min.", m)
end

---------------------------------------------------------------------------
-- Gegenstände
---------------------------------------------------------------------------
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
Kit.GetItemInfo = GetItemInfo
function Kit.ItemName(itemID)
	if not itemID then return nil end
	if C_Item and C_Item.GetItemNameByID then
		local n = C_Item.GetItemNameByID(itemID)
		if n then return n end
	end
	return (GetItemInfo(itemID))
end
function Kit.ItemIcon(itemID)
	if not itemID then return nil end
	if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(itemID) end
	if GetItemIcon then return GetItemIcon(itemID) end
	return select(5, GetItemInfoInstant(itemID))
end
function Kit.ItemQuality(itemID)
	if C_Item and C_Item.GetItemQualityByID then return C_Item.GetItemQualityByID(itemID) end
	return select(3, GetItemInfo(itemID))
end
function Kit.VendorPrice(itemID) return select(11, GetItemInfo(itemID)) end
function Kit.RequestItem(itemID)
	if itemID and C_Item and C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, itemID)
	end
end
function Kit.NormName(text)
	text = strlower(strtrim(text or ""))
	return (text:gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end
function Kit.ParseItem(text)
	text = strtrim(text or "")
	if text == "" then return nil end
	local id = tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%d+$"))
	if id then return id, Kit.ItemName(id) or text:match("%[(.-)%]") end
	local name, link = GetItemInfo(text)
	if link then
		id = tonumber(link:match("item:(%d+)"))
		if id then return id, name end
	end
	return nil, text
end
-- Name in Qualitätsfarbe (lädt die Daten nach, wenn das Spiel sie noch nicht kennt)
function Kit.ColoredName(itemID)
	local name = Kit.ItemName(itemID)
	if not name then
		Kit.RequestItem(itemID)
		return "item:" .. tostring(itemID)
	end
	local q = Kit.ItemQuality(itemID)
	local qc = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	return qc and (qc.hex .. name .. "|r") or name
end

---------------------------------------------------------------------------
-- Preise: Addons mit Preisdaten (z. B. Kaboom Capital) melden sich hier an,
-- andere Addons fragen nur Kit.Price(itemID). Nur lesen, nichts wird gesendet.
---------------------------------------------------------------------------
local priceSources = {}
-- fn(itemID) gibt Preis in Kupfer zurück, dazu optional Zeitpunkt (time()) und Text zur Herkunft
function Kit.RegisterPriceSource(name, fn, priority)
	for _, s in ipairs(priceSources) do
		if s.name == name then s.fn, s.prio = fn, priority or s.prio return end
	end
	priceSources[#priceSources + 1] = { name = name, fn = fn, prio = priority or 50 }
	table.sort(priceSources, function(a, b) return a.prio > b.prio end)
	Kit:Fire("PRICES")
end
function Kit.PriceSources() return priceSources end
-- Gibt den Preis der ersten Quelle mit Wert zurück: preis, zeitpunkt, quelle
function Kit.Price(itemID)
	if not itemID then return nil end
	for _, s in ipairs(priceSources) do
		local ok, p, t = pcall(s.fn, itemID)
		if ok and p and p > 0 then return p, t, s.name end
	end
	return nil
end

---------------------------------------------------------------------------
-- Händlerpreise (seit 0.13.0): Einkaufspreis bei Händlern, für alle Kaboom-Addons.
-- Gelernt, sobald ein Händler offen ist (nur unbegrenzte Ware gegen Gold), gespeichert in KaboomKitDB.vendor.
-- Vorher gelten feste Richtwerte für typische Händlerware. Nur lesen, nichts wird gekauft.
---------------------------------------------------------------------------
local VENDOR_SEED = {
	[2320] = 10,    -- Grober Faden
	[2321] = 100,   -- Feiner Faden
	[4291] = 500,   -- Seidenfaden
	[8343] = 2000,  -- Schwerer Seidenfaden
	[14341] = 5000, -- Runenfaden
}
-- Einkaufspreis je Stück beim Händler (Kupfer) oder nil
function Kit.VendorBuy(itemID)
	if not itemID then return nil end
	local v = Kit.db and Kit.db.vendor and Kit.db.vendor[itemID]
	return v or VENDOR_SEED[itemID]
end
local function merchantInfo(i)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
		if ok and type(info) == "table" then
			return info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
		end
	end
	if GetMerchantItemInfo then
		local _, _, price, qty, avail, _, _, ext = GetMerchantItemInfo(i)
		return price, qty, avail, ext
	end
end
local function scanMerchant()
	if not (Kit.db and GetMerchantNumItems) then return end
	Kit.db.vendor = Kit.db.vendor or {}
	local n = 0
	for i = 1, GetMerchantNumItems() or 0 do
		local id = GetMerchantItemID and GetMerchantItemID(i)
		if not id and GetMerchantItemLink then
			local link = GetMerchantItemLink(i)
			id = link and tonumber(link:match("item:(%d+)"))
		end
		local price, qty, avail, ext = merchantInfo(i)
		if id and price and price > 0 and not ext and (avail == nil or avail < 0) then
			local each = math.floor(price / math.max(1, qty or 1) + 0.5)
			if Kit.db.vendor[id] ~= each then
				Kit.db.vendor[id] = each
				n = n + 1
			end
		end
	end
	if n > 0 then Kit:Fire("PRICES") end
end
Kit:On("MERCHANT_SHOW", function() C_Timer.After(0.5, function() Kit.Call("Händler", scanMerchant) end) end)
Kit:On("MERCHANT_UPDATE", function() Kit.Call("Händler", scanMerchant) end)

---------------------------------------------------------------------------
-- Anmeldung der Addons
---------------------------------------------------------------------------
Kit.addons, Kit.addonOrder = {}, {}

-- Jedes Kaboom-Addon ruft das einmal auf und bekommt ein eigenes Objekt mit
-- On/Listen/Fire/Print/Call/SafeUpdate, die Fehler unter seinem Namen ablegen.
-- info = { title, desc, icon, open = function() ... end }
function Kit.NewAddon(name, info)
	assert(type(name) == "string", "Kit.NewAddon: Name fehlt")
	if Kit.addons[name] then return Kit.addons[name] end
	info = info or {}
	local A = {
		name = name,
		title = info.title or name,
		desc = info.desc or "",
		icon = info.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
		version = (GetMeta and GetMeta(name, "Version")) or info.version or "?",
		open = info.open,
		Kit = Kit,
	}
	local prefix = "|cfff0c040" .. A.title .. "|r: "
	function A.Print(fmt, ...) printWith(prefix, fmt, ...) end
	function A.Call(where, fn, ...) return callAs(name, where, fn, ...) end
	function A.SafeUpdate(where, fn) return safeUpdate(name, where, fn) end
	function A:On(event, fn) return onEvent(name, event, fn) end
	local own = {}
	function A:Listen(msg, fn)
		own[msg] = own[msg] or {}
		table.insert(own[msg], fn)
	end
	function A:Fire(msg, ...)
		local list = own[msg]
		if not list then return end
		for i = 1, #list do callAs(name, "Nachricht " .. msg, list[i], ...) end
	end
	-- Eigener Knopf an der Minikarte an/aus (seit 0.11.0): get() -> true/false, set(on)
	-- Die Kaboom-Übersicht zeigt dafür einen Schalter je Addon.
	function A:MinimapOption(get, set)
		self.minimap = { get = get, set = set }
		Kit:Fire("ADDONS")
	end
	Kit.addons[name] = A
	table.insert(Kit.addonOrder, name)
	Kit:Fire("ADDONS")
	return A
end

---------------------------------------------------------------------------
-- Gespeicherte Daten und Start
---------------------------------------------------------------------------
Kit:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomKitDB = KaboomKitDB or {}
	local db = KaboomKitDB
	db.version = 1
	db.opt = db.opt or {}
	for k, v in pairs(OPT_DEFAULTS) do
		if db.opt[k] == nil then db.opt[k] = v end
	end
	db.errors = db.errors or {}
	db.vendor = db.vendor or {}
	for i = #earlyErrors, 1, -1 do table.insert(db.errors, 1, earlyErrors[i]) end
	wipe(earlyErrors)
	Kit.db, Kit.opt = db, db.opt
	if Kit.W and Kit.W.ApplyStyle then Kit.W.ApplyStyle() end
	Kit:Fire("LOADED")
end)
