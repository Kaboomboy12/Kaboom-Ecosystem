-- Kaboom Abenteurerrucksack: am Auktionshaus das Fehlende kaufen (fertig oder als Zutaten).
-- Das Addon sucht selbst nach den Angeboten und wählt das günstigste. Kaufen geht nur per Klick:
-- Das Spiel erlaubt einen Kauf nur als Antwort auf einen Maus- oder Tastendruck, darum ein Klick pro Kauf.
-- Massenware (Tränke, Essen …): ein Klick kauft die ganze fehlende Menge zum günstigsten Preis;
-- weicht der Endpreis um mehr als 5 % ab, wird vorher gefragt (zweiter Klick).
-- Einzelauktionen: ein Klick kauft die günstigste Auktion.
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomBackpack) then return end
local B = Kit.addons.KaboomBackpack

local AH = C_AuctionHouse
local FRESH = 90      -- Suchergebnis so lange gültig (Sek.)
local SEARCH_WAIT = 5 -- ohne Antwort: „nichts gefunden“
local BUY_WAIT = 12   -- Kauf ohne Antwort: vergessen
local TOLERANCE = 1.05

local S = { offers = {}, skip = {}, qty = {}, ahOpen = false, active = false }
B.Shop = S

local function now() return GetTime() end
local order = (Enum and Enum.AuctionHouseSortOrder) or {}
local SORTS = { { sortOrder = order.Price or 0, reverseSort = false } }

function B:AHOpen() return S.ahOpen end
function B:Buying() return S.pending end

---------------------------------------------------------------------------
-- Angebote: offers[id] = { kind = "c" (Massenware) | "i" (Einzelauktion) | "none", rows = { { auctionID, qty, unit, total } }, at }
---------------------------------------------------------------------------
local function sortRows(rows)
	table.sort(rows, function(a, b)
		if a.unit ~= b.unit then return a.unit < b.unit end
		return a.qty > b.qty
	end)
end

local function readCommodity(id)
	if not (id and AH and AH.GetNumCommoditySearchResults) then return end
	local rows = {}
	for i = 1, AH.GetNumCommoditySearchResults(id) or 0 do
		local info = AH.GetCommoditySearchResultInfo(id, i)
		if info and info.unitPrice and info.unitPrice > 0 then
			local qty = (info.quantity or 0) - (info.numOwnerItems or 0)
			if qty > 0 then rows[#rows + 1] = { qty = qty, unit = info.unitPrice, total = info.unitPrice * qty } end
		end
	end
	sortRows(rows)
	S.offers[id] = { kind = "c", rows = rows, at = now() }
	if S.searching and S.searching.id == id then S.searching = nil end
	B:Fire("CHANGED")
end

local function readItems(key)
	local id = key and key.itemID
	if not (id and AH and AH.GetNumItemSearchResults) then return end
	local rows = {}
	for i = 1, AH.GetNumItemSearchResults(key) or 0 do
		local info = AH.GetItemSearchResultInfo(key, i)
		if info and info.auctionID and info.buyoutAmount and info.buyoutAmount > 0 and not info.containsOwnerItem then
			local qty = math.max(1, info.quantity or 1)
			rows[#rows + 1] = { auctionID = info.auctionID, qty = qty, total = info.buyoutAmount, unit = info.buyoutAmount / qty }
		end
	end
	sortRows(rows)
	S.offers[id] = { kind = "i", rows = rows, at = now() }
	if S.searching and S.searching.id == id then S.searching = nil end
	B:Fire("CHANGED")
end

-- Kosten für n Stück: gesamt, abgedeckte Menge, günstigster Stückpreis
local function costFor(offer, n)
	local total, got, clicks = 0, 0, 0
	for _, r in ipairs(offer.rows) do
		if got >= n then break end
		if offer.kind == "c" then
			local take = math.min(r.qty, n - got)
			total, got = total + take * r.unit, got + take
			clicks = 1 -- Massenware: ein Klick für die ganze Menge
		else
			total, got, clicks = total + r.total, got + r.qty, clicks + 1
		end
	end
	return total, got, offer.rows[1] and offer.rows[1].unit, clicks
end

---------------------------------------------------------------------------
-- Einkaufszeilen für das Fenster
-- { id, n, vendor, for, state = "vendor"|"wait"|"none"|"ok"|"part"|"skip", cost, got, unit, dear }
---------------------------------------------------------------------------
function B:ShopLines()
	local lines = self:ShoppingList()
	local t = now()
	for _, l in ipairs(lines) do
		local o = S.offers[l.id]
		l.need = l.n
		if S.qty[l.id] then l.n, l.custom = S.qty[l.id], true end
		if l.n <= 0 then
			l.state = "skip"
		elseif l.vendor then
			l.state = "vendor"
		elseif S.skip[l.id] then
			l.state = "skip"
		elseif not o or t - o.at > FRESH then
			l.state = "wait"
		elseif #o.rows == 0 then
			l.state = "none"
		else
			l.cost, l.got, l.unit, l.clicks = costFor(o, l.n)
			l.state = l.got >= l.n and "ok" or "part"
			local market = Kit.Price(l.id)
			l.dear = market and l.unit and l.unit > market * 2
		end
	end
	return lines
end

-- die Zeile, die der Kauf-Knopf als Nächstes kauft (gewählte oder erste kaufbare)
function B:NextBuy(lines)
	lines = lines or self:ShopLines()
	local first
	for _, l in ipairs(lines) do
		if l.state == "ok" or l.state == "part" then
			if S.selected == l.id then return l end
			first = first or l
		end
	end
	return first
end
-- eigene Menge für eine Zeile (nil = so viel, wie fehlt)
function B:SetBuyQty(id, n)
	n = tonumber(n)
	S.qty[id] = n and math.max(0, math.floor(n)) or nil
	self:Fire("CHANGED")
end
function B:SelectBuy(id) S.selected = id self:Fire("CHANGED") end
function B:Skip(id, on)
	S.skip[id] = on and true or nil
	if S.selected == id then S.selected = nil end
	self:Fire("CHANGED")
end

---------------------------------------------------------------------------
-- Suchen (von selbst, eins nach dem anderen, nur bei offener Einkaufsseite)
---------------------------------------------------------------------------
local function serverReady()
	return not AH.IsThrottledMessageSystemReady or AH.IsThrottledMessageSystemReady()
end

local function searchNext()
	if S.searching or S.pending or not (AH and AH.SendSearchQuery and AH.MakeItemKey) then return end
	if not serverReady() then return end
	local t = now()
	for _, l in ipairs(B:ShoppingList()) do
		local o = S.offers[l.id]
		if not l.vendor and not S.skip[l.id] and (not o or t - o.at > FRESH) then
			local key = AH.MakeItemKey(l.id)
			S.searching = { id = l.id, at = t }
			if not pcall(AH.SendSearchQuery, key, SORTS, true) then
				S.searching = nil
				S.offers[l.id] = { kind = "none", rows = {}, at = t }
			end
			return
		end
	end
end

local ticker = CreateFrame("Frame")
ticker:Hide()
local acc = 0
ticker:SetScript("OnUpdate", B.SafeUpdate("AH-Suche", function(_, e)
	acc = acc + e
	if acc < 0.5 then return end
	acc = 0
	local t = now()
	if S.searching and t - S.searching.at > SEARCH_WAIT then
		S.offers[S.searching.id] = { kind = "none", rows = {}, at = t }
		S.searching = nil
		B:Fire("CHANGED")
	end
	if S.pending and t - S.pending.at > BUY_WAIT then
		S.pending = nil
		B:Fire("CHANGED")
	end
	searchNext()
end))

-- Das Fenster meldet, ob die Einkaufsseite zu sehen ist
function B:ShopActive(on)
	S.active = on and true or false
	ticker:SetShown(S.active and S.ahOpen)
end
function B:Research()
	wipe(S.offers)
	wipe(S.skip)
	wipe(S.qty)
	S.searching = nil
	self:Fire("CHANGED")
end

---------------------------------------------------------------------------
-- Kaufen (nur aus einem Klick heraus aufrufen)
---------------------------------------------------------------------------
local function forget(id)
	S.offers[id] = nil
	B:Fire("CHANGED")
end

function B:BuyClick()
	if not (S.ahOpen and AH) then
		self.Print("Kaufen geht nur am Auktionshaus.")
		return
	end
	local p = S.pending
	if p then
		if p.confirm then
			p.confirm, p.sent = nil, true
			AH.ConfirmCommoditiesPurchase(p.id, p.qty)
			self:Fire("CHANGED")
		end
		return
	end
	local l = self:NextBuy()
	if not l then return end
	local o = S.offers[l.id]
	if not o or #o.rows == 0 then return end
	if o.kind == "c" then
		local qty = math.min(l.n, l.got)
		local cost = costFor(o, qty)
		if GetMoney and GetMoney() < cost then
			self.Print("Nicht genug Gold für %d× %s (%s).", qty, Kit.ItemName(l.id) or "?", Kit.MoneyColored(cost))
			return
		end
		S.pending = { kind = "c", id = l.id, qty = qty, expected = cost, at = now(), bags = self:Bags(l.id) }
		AH.StartCommoditiesPurchase(l.id, qty)
	else
		local r = o.rows[1]
		if GetMoney and GetMoney() < r.total then
			self.Print("Nicht genug Gold für %s (%s).", Kit.ItemName(l.id) or "?", Kit.MoneyColored(r.total))
			return
		end
		S.pending = { kind = "i", id = l.id, qty = r.qty, auctionID = r.auctionID, cost = r.total, at = now(), bags = self:Bags(l.id) }
		AH.PlaceBid(r.auctionID, r.total)
	end
	self:Fire("CHANGED")
end

local function bought(p, cost)
	if S.qty[p.id] then S.qty[p.id] = math.max(0, S.qty[p.id] - p.qty) end
	B:AddPost(p.id, p.qty)
	local e = B.db.post[p.id]
	if e and p.bags then e.bags = math.min(e.bags, p.bags) end -- schon in den Taschen? dann gleich verrechnen
	B.Print("Gekauft: %d× %s für %s.", p.qty, Kit.ColoredName(p.id), Kit.MoneyColored(cost or 0))
end

B:On("COMMODITY_PRICE_UPDATED", function(_, totalPrice)
	local p = S.pending
	if not (p and p.kind == "c") or p.sent then return end
	p.total = totalPrice
	if totalPrice and totalPrice <= p.expected * TOLERANCE + 100 then
		p.sent = true
		local ok = pcall(AH.ConfirmCommoditiesPurchase, p.id, p.qty)
		if not ok then p.sent, p.confirm = nil, totalPrice end
	else
		p.confirm = totalPrice -- teurer als gedacht: Spieler bestätigt selbst
		B.Print("Preis für %s ist gestiegen: %s statt %s. Nochmal klicken zum Kaufen.", Kit.ColoredName(p.id), Kit.MoneyColored(totalPrice or 0), Kit.MoneyColored(p.expected))
	end
	p.at = now()
	B:Fire("CHANGED")
end)
B:On("COMMODITY_PRICE_UNAVAILABLE", function()
	local p = S.pending
	if not (p and p.kind == "c") then return end
	S.pending = nil
	B.Print("Angebot für %s ist weg, suche neu.", Kit.ColoredName(p.id))
	forget(p.id)
end)
B:On("COMMODITY_PURCHASE_SUCCEEDED", function()
	local p = S.pending
	if not (p and p.kind == "c") then return end
	S.pending = nil
	bought(p, p.total or p.expected)
	forget(p.id)
end)
B:On("COMMODITY_PURCHASE_FAILED", function()
	local p = S.pending
	if not (p and p.kind == "c") then return end
	S.pending = nil
	B.Print("Kauf von %s hat nicht geklappt, suche neu.", Kit.ColoredName(p.id))
	forget(p.id)
end)
B:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
	local p = S.pending
	if not (p and p.kind == "i" and p.auctionID == auctionID) then return end
	S.pending = nil
	bought(p, p.cost)
	local o = S.offers[p.id]
	if o then
		for i, r in ipairs(o.rows) do
			if r.auctionID == auctionID then table.remove(o.rows, i) break end
		end
	end
	B:Fire("CHANGED")
end)
B:On("AUCTION_HOUSE_SHOW_ERROR", function()
	local p = S.pending
	if not p then return end
	S.pending = nil
	forget(p.id)
end)

---------------------------------------------------------------------------
-- Suchergebnisse (auch aus Suchen des Spielers – alles hilft)
---------------------------------------------------------------------------
B:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(id) B.Call("AH-Ergebnis", readCommodity, id) end)
B:On("COMMODITY_SEARCH_RESULTS_ADDED", function(id) B.Call("AH-Ergebnis", readCommodity, id) end)
B:On("ITEM_SEARCH_RESULTS_UPDATED", function(key) B.Call("AH-Ergebnis", readItems, key) end)
B:On("ITEM_SEARCH_RESULTS_ADDED", function(key) B.Call("AH-Ergebnis", readItems, key) end)

B:On("AUCTION_HOUSE_SHOW", function()
	S.ahOpen = true
	B:ShopActive(S.active)
	B:Fire("CHANGED")
	if not (B.db and B.opt.autoAH) then return end
	C_Timer.After(0.5, function()
		if S.ahOpen and #B:ShoppingList() > 0 then B:Toggle(true, "shop") end
	end)
end)
B:On("AUCTION_HOUSE_CLOSED", function()
	S.ahOpen = false
	S.searching, S.pending, S.selected = nil, nil, nil
	wipe(S.offers)
	wipe(S.skip)
	wipe(S.qty)
	ticker:Hide()
	B:Fire("CHANGED")
end)
