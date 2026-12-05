-- Kaboom Kit · gemeinsamer Kern aller Kaboom-Addons
-- Spielereignisse und interne Nachrichten, gemeinsame Fehlerliste, Chat-Ausgabe im eigenen Fenster,
-- Gold-/Zahlen-/Zeitformat, Gegenstands-Hilfen, Anmeldung der Addons, Preis- und Händlerpreis-Schnittstelle.
-- Spricht mit niemandem: keine Addon-Nachrichten, kein Chat an andere, keine Post.
local ADDON = ...
local Kit = {}
_G.KaboomKit = Kit
Kit.NAME = "Kaboom"
Kit.API = 2 -- steigt nur, wenn sich die Schnittstelle für die Addons ändert
-- Die .toc speichert KaboomCapitalData (gemeinsame Realm-Daten von Capital und Capital Lite, seit 0.23.0).
-- Als Feld, weil das Spiel GetAddOnMetadata(…, "SavedVariables") nicht beantwortet (seit 0.23.1).
Kit.CAPITAL_DATA = true

local metadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
Kit.GetMeta = metadata
Kit.VERSION = (metadata and metadata(ADDON, "Version")) or "?"

local DEFAULT_OPTIONS = { style = "classic", fontScale = 1.1 }
local MAX_ERRORS = 30

local floor, abs, max = math.floor, math.abs, math.max

---------------------------------------------------------------------------
-- Fehlerliste
---------------------------------------------------------------------------
local beforeLoad = {} -- Fehler, bevor die gespeicherten Daten da sind
local function errorList()
	local db = Kit.db
	return (db and db.errors) or beforeLoad
end

local function capture(err)
	local stack = ""
	if debugstack then stack = debugstack(2, 10, 0) end
	return { msg = tostring(err), stack = stack }
end

-- quiet: nur eintragen, nichts im Chat (für Addons, die selbst melden)
function Kit.ReportError(info, where, owner, quiet)
	if type(info) ~= "table" then info = { msg = tostring(info), stack = "" } end
	where = where or "?"
	owner = owner or Kit.NAME
	local list = errorList()
	local id = table.concat({ owner, where, info.msg }, "|")
	local stamp = date("%d.%m. %H:%M:%S")
	for i = 1, #list do
		local known = list[i]
		if known.key == id then
			known.n = known.n + 1
			known.last = stamp
			return
		end
	end
	local addon = Kit.addons and Kit.addons[owner]
	table.insert(list, 1, {
		key = id, owner = owner, where = where, msg = info.msg, stack = info.stack,
		n = 1, first = stamp, last = stamp, v = addon and addon.version or Kit.VERSION,
	})
	for i = #list, MAX_ERRORS + 1, -1 do list[i] = nil end
	if Kit.Fire then Kit:Fire("ERRORS") end
	if not quiet then
		Kit.Print("|cffff6060Fehler in %s (%s):|r %s  |cff9d9d9d(/kaboom fehler)|r", owner, where, info.msg)
		pcall(geterrorhandler(), info.msg)
	end
end

function Kit.Errors() return errorList() end

function Kit.ClearErrors()
	wipe(errorList())
	Kit:Fire("ERRORS")
end

-- fn(...) geschützt ausführen; Fehler kommen unter owner in die Liste.
-- Das Spiel-Lua reicht Zusatzwerte durch xpcall durch: dann ohne Hilfsfunktion und Tabelle je Aufruf
-- (jedes Ereignis aller Kaboom-Addons läuft hier durch, darum zählt das). Sonst der alte Weg.
local XARGS = select(2, xpcall(function(a) return a end, capture, true)) == true
local function slowCall(fn, ...)
	local count, args = select("#", ...), { ... }
	return xpcall(function() return fn(unpack(args, 1, count)) end, capture)
end
local function protect(fn, ...)
	if XARGS then return xpcall(fn, capture, ...) end
	return slowCall(fn, ...)
end
local function guarded(owner, where, fn, ...)
	local ok, info = protect(fn, ...)
	if not ok then Kit.ReportError(info, where, owner) end
	return ok
end

function Kit.Call(where, fn, ...)
	local ok, info = protect(fn, ...)
	if not ok then Kit.ReportError(info, where) end
	return ok
end

-- OnUpdate-Hülle: fn(self, elapsed) geschützt; where darf eine Funktion sein (wird erst im Fehlerfall gefragt)
local function guardedUpdate(owner, where, fn)
	local frame, elapsed
	local function run() return fn(frame, elapsed) end
	return function(self, dt)
		frame, elapsed = self, dt
		local ok, info = xpcall(run, capture)
		if ok then return end
		local label = where
		if type(where) == "function" then label = where() end
		Kit.ReportError(info, label, owner)
	end
end

function Kit.SafeUpdate(where, fn) return guardedUpdate(Kit.NAME, where, fn) end

---------------------------------------------------------------------------
-- Spielereignisse (ein gemeinsamer Rahmen) und interne Nachrichten
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
local byEvent = {}

local function subscribe(owner, event, fn)
	local list = byEvent[event]
	if not list then
		if not pcall(events.RegisterEvent, events, event) then return false end
		list = {}
		byEvent[event] = list
	end
	list[#list + 1] = { owner = owner, fn = fn }
	return true
end

events:SetScript("OnEvent", function(_, event, ...)
	local list = byEvent[event]
	if not list then return end
	for i = 1, #list do
		local entry = list[i]
		guarded(entry.owner, event, entry.fn, ...)
	end
end)

-- Vom Spiel gesperrte Aufrufe (Fenster „… wurde geblockt“) landen sonst nirgends: seit 0.20.1 in der Fehlerliste,
-- mit dem Namen der gesperrten Funktion, damit man die Ursache findet (/kaboom fehler).
local blocked = CreateFrame("Frame")
pcall(blocked.RegisterEvent, blocked, "ADDON_ACTION_FORBIDDEN")
pcall(blocked.RegisterEvent, blocked, "ADDON_ACTION_BLOCKED")
blocked:SetScript("OnEvent", function(_, event, addon, func)
	addon = tostring(addon or "?")
	if not (addon:find("^Kaboom") or addon == "ScalableLoot") then return end
	local what = event == "ADDON_ACTION_FORBIDDEN" and "Vom Spiel gesperrt" or "Im Kampf gesperrt"
	local where = InCombatLockdown and InCombatLockdown() and "im Kampf" or "außerhalb des Kampfes"
	Kit.ReportError({ msg = what .. ": " .. tostring(func or "?") .. " (" .. where .. ")", stack = debugstack and debugstack(2, 6, 0) or "" }, "Sperre", addon, true)
end)

function Kit:On(event, fn) return subscribe(Kit.NAME, event, fn) end

-- einfache Nachrichtenliste: msg -> { fn, ... }
local function newChannel(owner)
	local subs = {}
	local function listen(_, msg, fn)
		local list = subs[msg] or {}
		subs[msg] = list
		list[#list + 1] = fn
	end
	local function fire(_, msg, ...)
		local list = subs[msg]
		if not list then return end
		for i = 1, #list do
			if owner then
				guarded(owner, "Nachricht " .. msg, list[i], ...)
			else
				Kit.Call("Nachricht " .. msg, list[i], ...)
			end
		end
	end
	return listen, fire
end

Kit.Listen, Kit.Fire = newChannel(nil)

---------------------------------------------------------------------------
-- Chat (nur im eigenen Chatfenster)
---------------------------------------------------------------------------
local function say(prefix, fmt, ...)
	local text
	if select("#", ...) > 0 then text = fmt:format(...) else text = tostring(fmt) end
	DEFAULT_CHAT_FRAME:AddMessage(prefix .. text)
end

function Kit.Print(fmt, ...) say("|cfff0c040Kaboom|r: ", fmt, ...) end

---------------------------------------------------------------------------
-- Zahlen, Gold, Zeit
---------------------------------------------------------------------------
local COPPER_PER_GOLD, COPPER_PER_SILVER = 10000, 100

local function wholeCopper(v) return floor(tonumber(v) or 0) end

function Kit.Num(value)
	local n = floor((tonumber(value) or 0) + 0.5)
	local sign = ""
	if n < 0 then sign, n = "-", -n end
	if BreakUpLargeNumbers then return sign .. BreakUpLargeNumbers(n) end
	return sign .. tostring(n)
end

function Kit.SplitMoney(copper)
	copper = wholeCopper(copper)
	local gold = floor(copper / COPPER_PER_GOLD)
	local silver = floor(copper % COPPER_PER_GOLD / COPPER_PER_SILVER)
	return gold, silver, copper % COPPER_PER_SILVER
end

local function formatMoney(copper, gUnit, sUnit, cUnit)
	copper = wholeCopper(copper)
	local sign = copper < 0 and "-" or ""
	local g, s, c = Kit.SplitMoney(abs(copper))
	local parts = {}
	if g > 0 then parts[#parts + 1] = Kit.Num(g) .. gUnit end
	if s > 0 then parts[#parts + 1] = s .. sUnit end
	if c > 0 or not parts[1] then parts[#parts + 1] = c .. cUnit end
	return sign .. table.concat(parts, " ")
end

function Kit.MoneyPlain(copper) return formatMoney(copper, "g", "s", "k") end
function Kit.MoneyColored(copper) return formatMoney(copper, "|cffffd100g|r", "|cffc7c7cfs|r", "|cffeda55fk|r") end

-- mit Münzbildern, wenn das Spiel das anbietet
function Kit.Money(copper)
	copper = wholeCopper(copper)
	local coins = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
	if coins and copper >= 0 then
		local ok, text = pcall(coins, copper)
		if ok and text then return text end
	end
	return Kit.MoneyPlain(copper)
end

function Kit.JoinMoney(g, s, c)
	return (tonumber(g) or 0) * COPPER_PER_GOLD + (tonumber(s) or 0) * COPPER_PER_SILVER + (tonumber(c) or 0)
end

local function rounded(v) return floor(v + 0.5) end

function Kit.Ago(seconds)
	local s = max(0, seconds or 0)
	if s < 90 then return "gerade eben" end
	if s < 3600 then return ("vor %d Min."):format(rounded(s / 60)) end
	if s < 2 * 86400 then return ("vor %d Std."):format(rounded(s / 3600)) end
	return ("vor %d Tagen"):format(rounded(s / 86400))
end

function Kit.Duration(seconds)
	local s = max(0, floor(seconds or 0))
	local hours = floor(s / 3600)
	local minutes = floor(s % 3600 / 60)
	if hours > 0 then return ("%d Std. %02d Min."):format(hours, minutes) end
	return ("%d Min."):format(minutes)
end

---------------------------------------------------------------------------
-- Gegenstände
---------------------------------------------------------------------------
local itemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local itemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
Kit.GetItemInfo = itemInfo

function Kit.ItemName(itemID)
	if not itemID then return nil end
	local byID = C_Item and C_Item.GetItemNameByID
	local name = byID and byID(itemID)
	if name then return name end
	return (itemInfo(itemID))
end

function Kit.ItemIcon(itemID)
	if not itemID then return nil end
	if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(itemID) end
	if GetItemIcon then return GetItemIcon(itemID) end
	local _, _, _, _, icon = itemInfoInstant(itemID)
	return icon
end

function Kit.ItemQuality(itemID)
	if C_Item and C_Item.GetItemQualityByID then return C_Item.GetItemQualityByID(itemID) end
	local _, _, quality = itemInfo(itemID)
	return quality
end

function Kit.VendorPrice(itemID)
	local sell = select(11, itemInfo(itemID))
	return sell
end

function Kit.RequestItem(itemID)
	local load = itemID and C_Item and C_Item.RequestLoadItemDataByID
	if load then pcall(load, itemID) end
end

-- für Suchen: klein geschrieben, ohne Rand, Umlaute auch groß erkannt
local UMLAUTS = { ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü" }
function Kit.NormName(text)
	local s = strlower(strtrim(text or ""))
	for upper, lower in pairs(UMLAUTS) do s = s:gsub(upper, lower) end
	return s
end

-- Link, Nummer oder Name -> itemID, Name
function Kit.ParseItem(text)
	text = strtrim(text or "")
	if text == "" then return nil end
	local id = tonumber(text:match("item:(%d+)") or text:match("^%d+$"))
	if id then return id, Kit.ItemName(id) or text:match("%[(.-)%]") end
	local name, link = itemInfo(text)
	local fromLink = link and tonumber(link:match("item:(%d+)"))
	if fromLink then return fromLink, name end
	return nil, text
end

-- Name in Qualitätsfarbe; unbekannte Gegenstände werden nachgeladen
function Kit.ColoredName(itemID)
	local name = Kit.ItemName(itemID)
	if not name then
		Kit.RequestItem(itemID)
		return "item:" .. tostring(itemID)
	end
	local quality = Kit.ItemQuality(itemID)
	local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color then return color.hex .. name .. "|r" end
	return name
end

---------------------------------------------------------------------------
-- Preise: Quellen melden sich an (z. B. Kaboom Capital), alle anderen fragen Kit.Price.
-- Nur lesen, nichts wird gesendet.
---------------------------------------------------------------------------
local sources = {}

-- fn(itemID) -> Kupfer, optional Zeitpunkt (time())
function Kit.RegisterPriceSource(name, fn, priority)
	for _, src in ipairs(sources) do
		if src.name == name then
			src.fn = fn
			src.prio = priority or src.prio
			return
		end
	end
	sources[#sources + 1] = { name = name, fn = fn, prio = priority or 50 }
	table.sort(sources, function(a, b) return a.prio > b.prio end)
	Kit:Fire("PRICES")
end

function Kit.PriceSources() return sources end

-- erste Quelle mit Preis: Preis, Zeitpunkt, Name der Quelle
function Kit.Price(itemID)
	if not itemID then return nil end
	for _, src in ipairs(sources) do
		local ok, price, at = pcall(src.fn, itemID)
		if ok and price and price > 0 then return price, at, src.name end
	end
	return nil
end

---------------------------------------------------------------------------
-- Händlerpreise (seit 0.13.0): gelernt bei offenem Händler (unbegrenzte Ware gegen Gold),
-- gespeichert in KaboomKitDB.vendor; vorher feste Richtwerte. Es wird nichts gekauft.
---------------------------------------------------------------------------
local VENDOR_DEFAULTS = {
	[2320] = 10,    -- Grober Faden
	[2321] = 100,   -- Feiner Faden
	[4291] = 500,   -- Seidenfaden
	[8343] = 2000,  -- Schwerer Seidenfaden
	[14341] = 5000, -- Runenfaden
}

-- Einkaufspreis je Stück (Kupfer) oder nil
function Kit.VendorBuy(itemID)
	if not itemID then return nil end
	local learned = Kit.db and Kit.db.vendor
	return (learned and learned[itemID]) or VENDOR_DEFAULTS[itemID]
end

-- Preis, Stapel, verfügbar (nil/negativ = unbegrenzt), Sonderwährung
local function offer(slot)
	local api = C_MerchantFrame and C_MerchantFrame.GetItemInfo
	if api then
		local ok, info = pcall(api, slot)
		if ok and type(info) == "table" then
			return info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
		end
	end
	if GetMerchantItemInfo then
		local _, _, price, stack, available, _, _, extended = GetMerchantItemInfo(slot)
		return price, stack, available, extended
	end
end

local function slotItem(slot)
	local id = GetMerchantItemID and GetMerchantItemID(slot)
	if id or not GetMerchantItemLink then return id end
	local link = GetMerchantItemLink(slot)
	return link and tonumber(link:match("item:(%d+)"))
end

local function learnMerchant()
	if not (Kit.db and GetMerchantNumItems) then return end
	local known = Kit.db.vendor or {}
	Kit.db.vendor = known
	local changed = false
	for slot = 1, GetMerchantNumItems() or 0 do
		local id = slotItem(slot)
		local price, stack, available, extended = offer(slot)
		local unlimited = available == nil or available < 0
		if id and price and price > 0 and not extended and unlimited then
			local each = rounded(price / max(1, stack or 1))
			if known[id] ~= each then
				known[id] = each
				changed = true
			end
		end
	end
	if changed then Kit:Fire("PRICES") end
end

Kit:On("MERCHANT_SHOW", function()
	C_Timer.After(0.5, function() Kit.Call("Händler", learnMerchant) end)
end)
Kit:On("MERCHANT_UPDATE", function() Kit.Call("Händler", learnMerchant) end)

---------------------------------------------------------------------------
-- Anmeldung der Addons
---------------------------------------------------------------------------
Kit.addons, Kit.addonOrder = {}, {}

-- Jedes Kaboom-Addon meldet sich einmal an und bekommt ein Objekt mit On/Listen/Fire/Print/Call/SafeUpdate;
-- dessen Fehler stehen unter seinem Namen. info = { title, desc, icon, open = function() end }
function Kit.NewAddon(name, info)
	assert(type(name) == "string", "Kit.NewAddon: Name fehlt")
	local existing = Kit.addons[name]
	if existing then return existing end
	info = info or {}
	local A = {
		name = name,
		title = info.title or name,
		desc = info.desc or "",
		icon = info.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
		version = (metadata and metadata(name, "Version")) or info.version or "?",
		open = info.open,
		Kit = Kit,
	}
	local prefix = "|cfff0c040" .. A.title .. "|r: "
	A.Print = function(fmt, ...) say(prefix, fmt, ...) end
	A.Call = function(where, fn, ...) return guarded(name, where, fn, ...) end
	A.SafeUpdate = function(where, fn) return guardedUpdate(name, where, fn) end
	A.On = function(_, event, fn) return subscribe(name, event, fn) end
	A.Listen, A.Fire = newChannel(name)
	-- Knopf an der Minikarte an/aus (seit 0.11.0); die Übersicht zeigt dafür einen Schalter
	A.MinimapOption = function(self, get, set)
		self.minimap = { get = get, set = set }
		Kit:Fire("ADDONS")
	end
	Kit.addons[name] = A
	Kit.addonOrder[#Kit.addonOrder + 1] = name
	Kit:Fire("ADDONS")
	return A
end

---------------------------------------------------------------------------
-- Gespeicherte Daten
---------------------------------------------------------------------------
Kit:On("ADDON_LOADED", function(loaded)
	if loaded ~= ADDON then return end
	local db = KaboomKitDB or {}
	KaboomKitDB = db
	db.version = 1
	local opt = db.opt or {}
	db.opt = opt
	for key, value in pairs(DEFAULT_OPTIONS) do
		if opt[key] == nil then opt[key] = value end
	end
	db.errors = db.errors or {}
	db.vendor = db.vendor or {}
	-- frühe Fehler vorne einreihen, Reihenfolge bleibt
	for i = #beforeLoad, 1, -1 do table.insert(db.errors, 1, beforeLoad[i]) end
	wipe(beforeLoad)
	Kit.db, Kit.opt = db, opt
	if Kit.W and Kit.W.ApplyStyle then Kit.W.ApplyStyle() end
	Kit:Fire("LOADED")
end)
