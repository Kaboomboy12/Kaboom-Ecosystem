-- AUTOMATISCH ERZEUGT aus KaboomCapital/Trades.lua mit tools/make-lite.py – nicht von Hand ändern,
-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.
if KaboomCapitalLiteOff then return end
-- Kaboom Capital: eigene Geschäfte.
-- Käufe werden beobachtet (Auktionshaus, Käufer-Rechnungen im Briefkasten, Händler gegen Gold),
-- Verkäufe kommen aus den Verkäufer-Rechnungen im Briefkasten. Nichts wird gekauft oder verkauft.
-- Ein Eintrag in R.trades: { t = Zeit, c = Charakter, k = "b"/"s", i = itemID, n = Name, q = Menge, m = Kupfer,
--   s = Quelle (nil = AH beobachtet, "p" = Post, "h" = Händler, "mc" = Mastercraft), mm = Rechnung schon zugeordnet }
local FB = KaboomCapitalLiteFB
local Trades = {}
FB.Trades = Trades

local DAY = 86400

---------------------------------------------------------------------------
-- Zwischenspeicher für Auswertungen; jede neue Buchung leert ihn
---------------------------------------------------------------------------
local memo = {}
local function touched()
	memo = {}
	FB:Fire("DATA")
end
function Trades:Invalidate() touched() end

local function nameKey(name) return name and FB.NormName(name) or nil end

-- Gegenstand zu einem Namen finden: erst die eigene Liste, dann ein Link im Text
local function lookupID(name)
	if not name then return nil end
	local key = nameKey(name)
	for _, entry in ipairs(FB:Analyse()) do
		if entry.name and nameKey(entry.name) == key then return entry.itemID end
	end
	return FB.ParseItem(name)
end

local function book(kind, itemID, name, qty, copper, source)
	local R = FB.R
	if not R or not qty or qty < 1 or not copper or copper < 1 then return nil end
	local rec = {
		t = time(), c = FB.CharKey(), k = kind, i = itemID,
		n = name or (itemID and FB.ItemName(itemID)) or nil,
		q = qty, m = copper, s = source,
	}
	R.trades[#R.trades + 1] = rec
	touched()
	return rec
end
Trades.Record = book

---------------------------------------------------------------------------
-- Auktionshaus: Massenware (Commodities) und einzelne Sofortkäufe
---------------------------------------------------------------------------
local AH = C_AuctionHouse
local openCommodity       -- { itemID, qty, total } zwischen Start und Bestätigung
local openAuctions = {}   -- [auctionID] = { itemID, total }

if AH and type(AH.StartCommoditiesPurchase) == "function" then
	hooksecurefunc(AH, "StartCommoditiesPurchase", function(itemID, qty)
		openCommodity = { itemID = itemID, qty = qty }
	end)
end
FB:On("COMMODITY_PRICE_UPDATED", function(_, totalPrice)
	if openCommodity then openCommodity.total = totalPrice end
end)
FB:On("COMMODITY_PURCHASE_SUCCEEDED", function()
	local p = openCommodity
	openCommodity = nil
	if p and p.total then book("b", p.itemID, nil, p.qty, p.total) end
end)
local function dropCommodity() openCommodity = nil end
FB:On("COMMODITY_PURCHASE_FAILED", dropCommodity)
FB:On("COMMODITY_PRICE_UNAVAILABLE", dropCommodity)

if AH and type(AH.PlaceBid) == "function" then
	hooksecurefunc(AH, "PlaceBid", function(auctionID, amount)
		if not (auctionID and AH.GetAuctionInfoByID) then return end
		local ok, info = pcall(AH.GetAuctionInfoByID, auctionID)
		if not ok or type(info) ~= "table" or not info.itemKey then return end
		-- nur Sofortkäufe zählen; ein Gebot ist noch kein Kauf
		local buyout = info.buyoutAmount
		if buyout and amount and amount >= buyout then
			openAuctions[auctionID] = { itemID = info.itemKey.itemID, total = amount }
		end
	end)
end
FB:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
	local p = openAuctions[auctionID]
	if not p then return end
	openAuctions[auctionID] = nil
	book("b", p.itemID, nil, 1, p.total)
end)

---------------------------------------------------------------------------
-- Briefkasten: Rechnungen des Auktionshauses
---------------------------------------------------------------------------
-- Schon gesehene Rechnungen stehen in R.seenMail = { { n, q, b, e } } (e = ungefährer Ablauf der Post)
local function alreadySeen(key, qty, amount, expires)
	for _, m in ipairs(FB.R.seenMail) do
		if m.n == key and m.q == qty and m.b == amount and math.abs((m.e or 0) - expires) < 600 then return true end
	end
	return false
end
local function remember(key, qty, amount, expires)
	local list = FB.R.seenMail
	list[#list + 1] = { n = key, q = qty, b = amount, e = expires }
end
local function forgetOldMail(now)
	local list = FB.R.seenMail
	for i = #list, 1, -1 do
		if (list[i].e or 0) < now - DAY then table.remove(list, i) end
	end
end

-- Käufer-Rechnung zu einem schon beobachteten AH-Kauf der letzten 32 Tage?
local function observedBuy(itemName, qty, paid)
	local key, oldest = nameKey(itemName), time() - 32 * DAY
	local list = FB.R.trades
	local slack = math.max(100, paid * 0.01)
	for i = #list, 1, -1 do
		local rec = list[i]
		if rec.t < oldest then return nil end
		if rec.k == "b" and not rec.s and not rec.mm and rec.q == qty and math.abs(rec.m - paid) <= slack then
			local n = rec.n or (rec.i and FB.ItemName(rec.i))
			if n and nameKey(n) == key then return rec end
		end
	end
end

local function readInvoices()
	local R = FB.R
	if not (R and GetInboxNumItems and GetInboxInvoiceInfo) then return end
	local now = time()
	forgetOldMail(now)
	for index = 1, GetInboxNumItems() or 0 do
		local ok, kind, itemName, _, amount, _, _, fee, _, _, _, qty = pcall(GetInboxInvoiceInfo, index)
		if ok and itemName and amount and amount > 0 and (kind == "seller" or kind == "buyer") then
			local days = select(7, GetInboxHeaderInfo(index)) or 0
			local expires = now + days * DAY
			qty = (qty and qty > 0) and qty or 1
			if kind == "seller" then
				if not alreadySeen(itemName, qty, amount, expires) then
					remember(itemName, qty, amount, expires)
					book("s", lookupID(itemName), itemName, qty, amount - (fee or 0))
				end
			else
				local key = "#b " .. itemName -- Käufe getrennt von Verkäufen merken
				if not alreadySeen(key, qty, amount, expires) then
					remember(key, qty, amount, expires)
					local match = observedBuy(itemName, qty, amount)
					if match then
						match.mm = true
					else
						local rec = book("b", lookupID(itemName), itemName, qty, amount, "p")
						if rec then rec.mm = true end
					end
				end
			end
		end
	end
end
FB:On("MAIL_INBOX_UPDATE", readInvoices)
FB:On("MAIL_SHOW", function() C_Timer.After(1, readInvoices) end)

---------------------------------------------------------------------------
-- Händler: Käufe gegen Gold (keine Sonderwährungen)
---------------------------------------------------------------------------
local function merchantOffer(slot)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, slot)
		if ok and type(info) == "table" then return info.price, info.stackCount, info.hasExtendedCost end
	end
	if GetMerchantItemInfo then
		local _, _, price, stack, _, _, _, extended = GetMerchantItemInfo(slot)
		return price, stack, extended
	end
end

if type(BuyMerchantItem) == "function" then
	hooksecurefunc("BuyMerchantItem", function(slot, qty)
		local o = FB.opt and FB.opt.trades
		if o and o.vendor == false then return end
		local price, stack, extended = merchantOffer(slot)
		if extended or not price or price <= 0 then return end
		local id = (GetMerchantItemID and GetMerchantItemID(slot)) or FB.ParseItem(GetMerchantItemLink and GetMerchantItemLink(slot))
		if not id then return end
		stack = (stack and stack > 0) and stack or 1
		qty = (qty and qty > 0) and qty or stack
		local cost = math.floor(price * qty / stack + 0.5)
		local moneyBefore = GetMoney()
		if moneyBefore < cost then return end
		-- erst buchen, wenn das Gold wirklich weg ist
		C_Timer.After(1, function()
			if GetMoney() <= moneyBefore - cost + 1 then book("b", id, nil, qty, cost, "h") end
		end)
	end)
end

---------------------------------------------------------------------------
-- Auswertung
---------------------------------------------------------------------------
-- Zählt ein Charakter mit? (Optionen: alle zusammen außer ausgeschlossene, oder nur der aktuelle)
local function included(charKey)
	local o = FB.opt.trades
	if o.mode == "single" then return charKey == FB.CharKey() end
	return not o.exclude[charKey]
end
Trades.Counts = included

-- Passt ein Eintrag zum Gegenstand? Einträge ohne ID werden über den Namen zugeordnet.
local function belongs(rec, itemID, key)
	if itemID and rec.i == itemID then return true end
	return rec.i == nil and key ~= nil and rec.n ~= nil and nameKey(rec.n) == key
end

function Trades:Summary(itemID, name)
	if not FB.R then return nil end
	local cacheKey = "s" .. tostring(itemID or name)
	if memo[cacheKey] then return memo[cacheKey] end
	local key = nameKey(name) or (itemID and nameKey(FB.ItemName(itemID)))
	local sum = { buyQ = 0, buyM = 0, sellQ = 0, sellM = 0 }
	for _, rec in ipairs(FB.R.trades) do
		if belongs(rec, itemID, key) and included(rec.c) then
			if rec.k == "b" then
				sum.buyQ, sum.buyM = sum.buyQ + rec.q, sum.buyM + rec.m
			else
				sum.sellQ, sum.sellM = sum.sellQ + rec.q, sum.sellM + rec.m
			end
			if not sum.since or rec.t < sum.since then sum.since = rec.t end
		end
	end
	if sum.buyQ > 0 then sum.buyAvg = sum.buyM / sum.buyQ end
	if sum.sellQ > 0 then sum.sellAvg = sum.sellM / sum.sellQ end
	if sum.buyAvg and sum.sellAvg then sum.profit = sum.sellAvg - sum.buyAvg end
	memo[cacheKey] = sum
	return sum
end

-- Gleitender Durchschnittspreis: ein Kauf mischt den Preis, ein Verkauf senkt nur den Bestand
function Trades:Cost(itemID)
	if not (FB.R and itemID) then return nil end
	local cacheKey = "c" .. itemID
	local hit = memo[cacheKey]
	if hit ~= nil then return hit or nil end
	local key = nameKey(FB.ItemName(itemID))
	local stock, unit, total = 0, 0, 0
	for _, rec in ipairs(FB.R.trades) do
		if belongs(rec, itemID, key) and included(rec.c) then
			if rec.k == "b" then
				unit = (stock * unit + rec.m) / (stock + rec.q)
				stock, total = stock + rec.q, total + rec.q
			else
				stock = math.max(0, stock - rec.q)
			end
		end
	end
	local result = total > 0 and { avg = unit, held = stock, bought = total } or false
	memo[cacheKey] = result
	return result or nil
end

function Trades:Has(itemID)
	local sum = self:Summary(itemID)
	return sum ~= nil and (sum.buyQ > 0 or sum.sellQ > 0)
end

function Trades:Chars()
	local names = {}
	for key in pairs((FB.R and FB.R.chars) or {}) do names[#names + 1] = key end
	table.sort(names)
	return names
end

---------------------------------------------------------------------------
-- Einkaufspreise aus Mastercraft übernehmen (nur lesen, nur wenn Mastercraft geladen ist).
-- MastercraftDB.costs["Server-Fraktion"][itemID] = { { q, c, t, m }, ... }
---------------------------------------------------------------------------
function Trades:ImportMastercraft(verbose)
	local src = _G.MastercraftDB
	local R = FB.R
	if not (R and type(src) == "table" and type(src.costs) == "table") then
		if verbose then FB.Print("Mastercraft-Daten nicht gefunden (Mastercraft nicht aktiv?).") end
		return 0
	end
	local suffix = "-" .. ((UnitFactionGroup and UnitFactionGroup("player")) or "")
	R.mcSeen = R.mcSeen or {}
	-- ab dem ersten eigenen Kauf eines Gegenstands zählen die eigenen Daten
	local ownFrom = {}
	for _, rec in ipairs(R.trades) do
		if rec.k == "b" and rec.i and rec.s ~= "mc" and (not ownFrom[rec.i] or rec.t < ownFrom[rec.i]) then
			ownFrom[rec.i] = rec.t
		end
	end
	local added = 0
	for realmKey, items in pairs(src.costs) do
		if type(realmKey) == "string" and type(items) == "table" and realmKey:sub(-#suffix) == suffix then
			for id, lots in pairs(items) do
				if type(id) == "number" and type(lots) == "table" then
					for _, lot in ipairs(lots) do
						local q, c, t = tonumber(lot.q), tonumber(lot.c), tonumber(lot.t)
						local mark = id .. ":" .. tostring(t) .. ":" .. tostring(q)
						if q and c and t and q > 0 and c > 0 and not R.mcSeen[mark] then
							R.mcSeen[mark] = true
							local covered = ownFrom[id] and t >= ownFrom[id] - 300
							if not covered then
								R.trades[#R.trades + 1] = { t = t, c = FB.CharKey(), k = "b", i = id, n = FB.ItemName(id), q = q, m = c, s = "mc", mm = true }
								added = added + 1
							end
						end
					end
				end
			end
		end
	end
	if added > 0 then
		table.sort(R.trades, function(a, b) return (a.t or 0) < (b.t or 0) end)
		touched()
		FB.Print("%d Einkäufe aus Mastercraft übernommen (für \"Deine Kosten\").", added)
	elseif verbose then
		FB.Print("Keine neuen Einkäufe aus Mastercraft.")
	end
	return added
end

FB:Listen("LOADED", function()
	C_Timer.After(8, function()
		if FB.opt and FB.opt.mcImport == false then return end
		FB.Call("Mastercraft-Übernahme", function() Trades:ImportMastercraft(false) end)
	end)
end)
