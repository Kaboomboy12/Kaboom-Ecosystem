local FB = ScalableLoot
local AH = C_AuctionHouse
local T = {}
FB.Trades = T
local summaryCache = {}
local function changed()
summaryCache = {}
FB:Fire("DATA")
end
local function idForName(name)
if not name then return nil end
local want = FB.NormName(name)
for _, e in ipairs(FB:Analyse()) do
if e.name and FB.NormName(e.name) == want then return e.itemID end
end
local id = FB.ParseItem(name)
return id
end
local function record(kind, itemID, name, qty, money, src)
if not FB.R or not qty or qty <= 0 or not money or money <= 0 then return end
local e = {
t = time(), c = FB.CharKey(), k = kind, i = itemID,
n = name or (itemID and FB.ItemName(itemID)) or nil, q = qty, m = money, s = src,
}
table.insert(FB.R.trades, e)
changed()
return e
end
T.Record = record
local pendingC
local pendingI = {}
if type(AH.StartCommoditiesPurchase) == "function" then
hooksecurefunc(AH, "StartCommoditiesPurchase", function(itemID, qty)
pendingC = { itemID = itemID, qty = qty }
end)
end
FB:On("COMMODITY_PRICE_UPDATED", function(_, total)
if pendingC then pendingC.total = total end
end)
FB:On("COMMODITY_PURCHASE_SUCCEEDED", function()
local p = pendingC
pendingC = nil
if p and p.total then record("b", p.itemID, nil, p.qty, p.total) end
end)
FB:On("COMMODITY_PURCHASE_FAILED", function() pendingC = nil end)
FB:On("COMMODITY_PRICE_UNAVAILABLE", function() pendingC = nil end)
if type(AH.PlaceBid) == "function" then
hooksecurefunc(AH, "PlaceBid", function(auctionID, bid)
if not (AH.GetAuctionInfoByID and auctionID) then return end
local ok, info = pcall(AH.GetAuctionInfoByID, auctionID)
if not (ok and info and info.itemKey) then return end
if info.buyoutAmount and bid and bid >= info.buyoutAmount then
pendingI[auctionID] = { itemID = info.itemKey.itemID, total = bid }
end
end)
end
FB:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(auctionID)
local p = pendingI[auctionID]
pendingI[auctionID] = nil
if p then record("b", p.itemID, nil, 1, p.total) end
end)
local function seen(name, count, bid, expires)
for _, s in ipairs(FB.R.seenMail) do
if s.n == name and s.q == count and s.b == bid and math.abs((s.e or 0) - expires) < 600 then return true end
end
return false
end
local function matchBuy(itemName, count, paid)
local want = FB.NormName(itemName)
local now = time()
local list = FB.R.trades
for i = #list, 1, -1 do
local e = list[i]
if e.t < now - 32 * 86400 then break end
if e.k == "b" and not e.mm and not e.s and e.q == count and math.abs(e.m - paid) <= math.max(100, paid * 0.01) then
local n = e.n or (e.i and FB.ItemName(e.i))
if n and FB.NormName(n) == want then return e end
end
end
end
local function scanInbox()
if not (FB.R and GetInboxNumItems and GetInboxInvoiceInfo) then return end
local now = time()
local list = FB.R.seenMail
for i = #list, 1, -1 do
if (list[i].e or 0) < now - 86400 then table.remove(list, i) end
end
local n = GetInboxNumItems() or 0
for i = 1, n do
local ok, invoiceType, itemName, _, bid, _, _, consignment, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
if ok and invoiceType == "seller" and itemName and bid and bid > 0 then
local daysLeft = select(7, GetInboxHeaderInfo(i)) or 0
local expires = now + daysLeft * 86400
count = (count and count > 0) and count or 1
if not seen(itemName, count, bid, expires) then
table.insert(list, { n = itemName, q = count, b = bid, e = expires })
record("s", idForName(itemName), itemName, count, bid - (consignment or 0))
end
elseif ok and invoiceType == "buyer" and itemName and bid and bid > 0 then
local daysLeft = select(7, GetInboxHeaderInfo(i)) or 0
local expires = now + daysLeft * 86400
count = (count and count > 0) and count or 1
local key = "#b " .. itemName
if not seen(key, count, bid, expires) then
table.insert(list, { n = key, q = count, b = bid, e = expires })
local hit = matchBuy(itemName, count, bid)
if hit then
hit.mm = true
else
local e = record("b", idForName(itemName), itemName, count, bid, "p")
if e then e.mm = true end
end
end
end
end
end
local function merchantInfo(index)
if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
local ok, info = pcall(C_MerchantFrame.GetItemInfo, index)
if ok and type(info) == "table" then return info.price, info.stackCount, info.hasExtendedCost end
end
if GetMerchantItemInfo then
local _, _, price, stack, _, _, _, ext = GetMerchantItemInfo(index)
return price, stack, ext
end
end
if type(BuyMerchantItem) == "function" then
hooksecurefunc("BuyMerchantItem", function(index, qty)
if FB.opt and FB.opt.trades and FB.opt.trades.vendor == false then return end
local price, stack, ext = merchantInfo(index)
if ext or not price or price <= 0 then return end
local id = GetMerchantItemID and GetMerchantItemID(index)
if not id then id = FB.ParseItem(GetMerchantItemLink and GetMerchantItemLink(index)) end
if not id then return end
stack = (stack and stack > 0) and stack or 1
qty = (qty and qty > 0) and qty or stack
local cost = math.floor(price / stack * qty + 0.5)
local before = GetMoney()
if before < cost then return end
C_Timer.After(1, function()
if GetMoney() <= before - cost + 1 then record("b", id, nil, qty, cost, "h") end
end)
end)
end
FB:On("MAIL_INBOX_UPDATE", scanInbox)
FB:On("MAIL_SHOW", function() C_Timer.After(1, scanInbox) end)
local function counts(charKey)
local o = FB.opt.trades
if o.mode == "single" then return charKey == FB.CharKey() end
return not o.exclude[charKey]
end
T.Counts = counts
function T:Summary(itemID, name)
if not FB.R then return nil end
local key = tostring(itemID or name)
local s = summaryCache[key]
if s then return s end
s = { buyQ = 0, buyM = 0, sellQ = 0, sellM = 0 }
local want = name and FB.NormName(name)
if itemID and not want then
local n = FB.ItemName(itemID)
want = n and FB.NormName(n)
end
for _, e in ipairs(FB.R.trades) do
local match = (itemID and e.i == itemID) or (not e.i and want and e.n and FB.NormName(e.n) == want)
if match and counts(e.c) then
if e.k == "b" then s.buyQ, s.buyM = s.buyQ + e.q, s.buyM + e.m
else s.sellQ, s.sellM = s.sellQ + e.q, s.sellM + e.m end
if not s.since or e.t < s.since then s.since = e.t end
end
end
s.buyAvg = s.buyQ > 0 and s.buyM / s.buyQ or nil
s.sellAvg = s.sellQ > 0 and s.sellM / s.sellQ or nil
s.profit = (s.buyAvg and s.sellAvg) and (s.sellAvg - s.buyAvg) or nil
summaryCache[key] = s
return s
end
function T:Cost(itemID)
if not (FB.R and itemID) then return nil end
local key = "c" .. itemID
local c = summaryCache[key]
if c ~= nil then return c or nil end
local want = FB.ItemName(itemID)
want = want and FB.NormName(want)
local held, avg, bought = 0, 0, 0
for _, e in ipairs(FB.R.trades) do
local match = e.i == itemID or (not e.i and want and e.n and FB.NormName(e.n) == want)
if match and counts(e.c) then
if e.k == "b" then
avg = (held * avg + e.m) / (held + e.q)
held = held + e.q
bought = bought + e.q
else
held = math.max(0, held - e.q)
end
end
end
c = bought > 0 and { avg = avg, held = held, bought = bought } or false
summaryCache[key] = c
return c or nil
end
function T:Has(itemID)
local s = self:Summary(itemID)
return s and (s.buyQ > 0 or s.sellQ > 0)
end
function T:Chars()
local list = {}
for k in pairs(FB.R and FB.R.chars or {}) do list[#list + 1] = k end
table.sort(list)
return list
end
function T:Invalidate() changed() end
-- Einmalige Übernahme der Einkaufspreise aus Mastercraft (nur lesen, nur solange Mastercraft geladen ist).
-- Mastercraft speichert je "Server-Fraktion" und Gegenstand bis zu 20 Posten { q, c, t, m }.
function T:ImportMastercraft(verbose)
local db = _G.MastercraftDB
if not (FB.R and type(db) == "table" and type(db.costs) == "table") then
if verbose then FB.Print("Mastercraft-Daten nicht gefunden (Mastercraft nicht aktiv?).") end
return 0
end
local faction = (UnitFactionGroup and UnitFactionGroup("player")) or ""
local R = FB.R
R.mcSeen = R.mcSeen or {}
local firstOwn = {}
for _, e in ipairs(R.trades) do
if e.k == "b" and e.i and e.s ~= "mc" then
if not firstOwn[e.i] or e.t < firstOwn[e.i] then firstOwn[e.i] = e.t end
end
end
local n = 0
for key, book in pairs(db.costs) do
if type(key) == "string" and type(book) == "table" and key:sub(-(#faction + 1)) == "-" .. faction then
for id, lots in pairs(book) do
if type(id) == "number" and type(lots) == "table" then
for _, l in ipairs(lots) do
local q, c, t = tonumber(l.q), tonumber(l.c), tonumber(l.t)
local sk = id .. ":" .. tostring(t) .. ":" .. tostring(q)
if q and c and t and q > 0 and c > 0 and not R.mcSeen[sk] then
R.mcSeen[sk] = true
if not (firstOwn[id] and t >= firstOwn[id] - 300) then
R.trades[#R.trades + 1] = { t = t, c = FB.CharKey(), k = "b", i = id, n = FB.ItemName(id), q = q, m = c, s = "mc", mm = true }
n = n + 1
end
end
end
end
end
end
end
if n > 0 then
table.sort(R.trades, function(a, b) return (a.t or 0) < (b.t or 0) end)
changed()
FB.Print("%d Einkäufe aus Mastercraft übernommen (für \"Deine Kosten\").", n)
elseif verbose then
FB.Print("Keine neuen Einkäufe aus Mastercraft.")
end
return n
end
FB:Listen("LOADED", function()
C_Timer.After(8, function()
if FB.opt and FB.opt.mcImport ~= false then FB.Call("Mastercraft-Übernahme", function() T:ImportMastercraft(false) end) end
end)
end)
