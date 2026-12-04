local M = dofile("mock.lua")
local FB = dofile("fbstub.lua")
M.items[100] = { name = "Leinenstoff" }
M.items[200] = { name = "Schwarzer Lotus" }
M.items[300] = { name = "Garn" }
local AH = C_AuctionHouse
AH.StartCommoditiesPurchase = function() end
AH.PlaceBid = function() end
AH.GetAuctionInfoByID = function(id) return { itemKey = { itemID = 200 }, buyoutAmount = 5000 } end
local merch = { [1] = { price = 100, stackCount = 5, hasExtendedCost = false, id = 300 }, [2] = { price = 50, stackCount = 1, hasExtendedCost = true, id = 300 } }
C_MerchantFrame = { GetItemInfo = function(i) return merch[i] end }
GetMerchantItemID = function(i) return merch[i] and merch[i].id end
BuyMerchantItem = function(i, q) local m = merch[i] if m.hasExtendedCost then return end C_Timer.After(0.3, function() M.money = M.money - math.floor(m.price / m.stackCount * (q or m.stackCount) + 0.5) end) end
local mail = {}
GetInboxNumItems = function() return #mail end
GetInboxInvoiceInfo = function(i) local m = mail[i] return m.kind, m.name, nil, m.bid, nil, nil, m.cut, nil, nil, nil, m.count end
GetInboxHeaderInfo = function(i) return nil, nil, nil, nil, nil, nil, mail[i].days end

FB.analyse = { { itemID = 100, name = "Leinenstoff" } }
M.load(arg[1] or "../../KaboomCapital/Trades.lua")
local T = FB.Trades
local R = FB.R

-- 1) Commodity-Kauf
AH.StartCommoditiesPurchase(100, 20)
FB.Event("COMMODITY_PRICE_UPDATED", 50, 1000)
FB.Event("COMMODITY_PURCHASE_SUCCEEDED")
M.eq(#R.trades, 1, "Commodity-Kauf gebucht")
M.eq(R.trades[1].k, "b", "Art Kauf") M.eq(R.trades[1].i, 100, "ID") M.eq(R.trades[1].q, 20, "Menge") M.eq(R.trades[1].m, 1000, "Betrag")
M.eq(R.trades[1].c, "Testa - Testrealm", "Charakter") M.eq(R.trades[1].n, "Leinenstoff", "Name")
-- fehlgeschlagen: nichts
AH.StartCommoditiesPurchase(100, 5) FB.Event("COMMODITY_PRICE_UPDATED", 50, 250) FB.Event("COMMODITY_PURCHASE_FAILED") FB.Event("COMMODITY_PURCHASE_SUCCEEDED")
M.eq(#R.trades, 1, "fehlgeschlagener Kauf nicht gebucht")
-- ohne Preis: nichts
AH.StartCommoditiesPurchase(100, 5) FB.Event("COMMODITY_PURCHASE_SUCCEEDED")
M.eq(#R.trades, 1, "Kauf ohne Preis nicht gebucht")

-- 2) Sofortkauf eines Gegenstands
AH.PlaceBid(77, 5000) FB.Event("AUCTION_HOUSE_PURCHASE_COMPLETED", 77)
M.eq(#R.trades, 2, "Sofortkauf gebucht") M.eq(R.trades[2].i, 200, "Sofortkauf ID") M.eq(R.trades[2].m, 5000, "Sofortkauf Betrag") M.eq(R.trades[2].q, 1, "Sofortkauf Menge")
AH.PlaceBid(78, 4000) FB.Event("AUCTION_HOUSE_PURCHASE_COMPLETED", 78)
M.eq(#R.trades, 2, "Gebot unter Sofortkauf nicht gebucht")

-- 3) Verkauf aus Post (Rechnung Verkäufer), doppelt nicht zählen
mail = { { kind = "seller", name = "Leinenstoff", bid = 3000, cut = 150, count = 10, days = 29 } }
FB.Event("MAIL_INBOX_UPDATE")
M.eq(#R.trades, 3, "Verkauf gebucht") M.eq(R.trades[3].k, "s", "Art Verkauf") M.eq(R.trades[3].m, 2850, "Erlös nach Gebühr") M.eq(R.trades[3].i, 100, "Verkauf ID über Name") M.eq(R.trades[3].q, 10, "Verkauf Menge")
FB.Event("MAIL_INBOX_UPDATE")
M.eq(#R.trades, 3, "dieselbe Rechnung nur einmal")

-- 4) Käufer-Rechnung passt zum beobachteten Kauf -> nur markieren
mail = { { kind = "buyer", name = "Leinenstoff", bid = 1000, count = 20, days = 30 } }
FB.Event("MAIL_INBOX_UPDATE")
M.eq(#R.trades, 3, "Käufer-Rechnung zu beobachtetem Kauf: kein neuer Eintrag") M.eq(R.trades[1].mm, true, "beobachteter Kauf markiert")
-- Käufer-Rechnung ohne Gegenstück -> neuer Kauf aus Post
mail = { { kind = "buyer", name = "Schwarzer Lotus", bid = 9000, count = 2, days = 30 } }
FB.Event("MAIL_INBOX_UPDATE")
M.eq(#R.trades, 4, "Käufer-Rechnung neu") M.eq(R.trades[4].s, "p", "Quelle Post") M.eq(R.trades[4].mm, true, "markiert") M.eq(R.trades[4].i, nil, "ID unbekannt (nicht auf Liste, kein Link)") M.eq(R.trades[4].n, "Schwarzer Lotus", "Name gemerkt")
-- alte gesehene Rechnungen werden aufgeräumt
M.advance(33 * 86400) mail = { { kind = "seller", name = "Garn", bid = 10, count = 1, days = 30 } } FB.Event("MAIL_INBOX_UPDATE")
M.eq(#R.trades, 5, "neue Rechnung") table.remove(R.trades)
M.eq(#R.seenMail, 1, "abgelaufene Einträge entfernt, aktueller bleibt")

-- 5) Händlerkauf
M.money = 100000
BuyMerchantItem(1, 10)
M.advance(1)
M.eq(#R.trades, 5, "Händlerkauf gebucht") M.eq(R.trades[5].s, "h", "Quelle Händler") M.eq(R.trades[5].m, 200, "Händlerpreis 100/5*10") M.eq(R.trades[5].q, 10, "Händler Menge")
BuyMerchantItem(2, 1) M.advance(1)
M.eq(#R.trades, 5, "Sonderwährung nicht gebucht")
FB.opt.trades.vendor = false BuyMerchantItem(1, 5) M.advance(1) FB.opt.trades.vendor = nil
M.eq(#R.trades, 5, "Händlerkäufe abgeschaltet")
-- Geld nicht abgegangen (Kauf scheiterte)
local keep = merch[1].hasExtendedCost merch[1].hasExtendedCost = false
local saved = BuyMerchantItem
local orig = _G.BuyMerchantItem
M.money = 50000
local noPay = merch[3] or nil
merch[3] = { price = 10, stackCount = 1, hasExtendedCost = false, id = 300, nopay = true }
local realBuy = BuyMerchantItem
_G.BuyMerchantItem = nil
M.load(arg[1] or "../../KaboomCapital/Trades.lua") -- neu laden ohne Hook-Doppelung prüfen wir nicht; nur Summary-Teil weiter
T = FB.Trades

-- 6) Summary und Kosten (gleitender Durchschnitt)
R.trades = {
	{ t = 1, c = "A - R", k = "b", i = 100, q = 10, m = 1000 },
	{ t = 2, c = "A - R", k = "b", i = 100, q = 10, m = 3000 },
	{ t = 3, c = "A - R", k = "s", i = 100, q = 15, m = 4500 },
	{ t = 4, c = "B - R", k = "b", i = 100, q = 5, m = 1000 },
	{ t = 5, c = "A - R", k = "b", n = "Leinenstoff", q = 1, m = 50 },
}
T:Invalidate()
local s = T:Summary(100)
M.eq(s.buyQ, 26, "Summe Kaufmenge inkl. Name-Treffer") M.eq(s.buyM, 5050, "Summe Kaufbetrag") M.eq(s.sellQ, 15, "Verkaufsmenge") M.eq(s.sellM, 4500, "Verkaufsbetrag")
M.eq(s.since, 1, "seit") M.near(s.buyAvg, 5050 / 26, "Ø Kauf") M.near(s.sellAvg, 300, "Ø Verkauf") M.near(s.profit, 300 - 5050 / 26, "Gewinn je Stück")
local c = T:Cost(100)
-- 10@100 -> 20@200avg? avg nach 2: (10*100+3000)/20=200; Verkauf 15 -> held 5; Kauf 5@200: (5*200+1000)/10=200; Name 1@50: (10*200+50)/11
M.near(c.avg, (10 * 200 + 50) / 11, "Kosten Ø") M.eq(c.held, 11, "Bestand") M.eq(c.bought, 26, "gekauft")
M.eq(T:Cost(999), nil, "Kosten ohne Käufe = nil")
M.eq(T:Has(100), true, "Has") M.eq(T:Has(999), false, "Has nein")
-- nur ein Charakter
FB.opt.trades.mode = "single" M.player, M.realm = "B", "R" T:Invalidate()
s = T:Summary(100) M.eq(s.buyQ, 5, "nur eigener Charakter")
FB.opt.trades.mode = "merge" FB.opt.trades.exclude["B - R"] = true T:Invalidate()
s = T:Summary(100) M.eq(s.buyQ, 21, "ausgeschlossener Charakter zählt nicht")
-- Summary über Name
s = T:Summary(nil, "Leinenstoff") M.eq(s.buyQ, 1, "Summary nur über Name (ohne ID-Einträge)")
-- Chars
R.chars = { ["Z - R"] = true, ["A - R"] = true }
local ch = T:Chars() M.eq(ch[1], "A - R", "Chars sortiert") M.eq(#ch, 2, "Chars Anzahl")

-- 7) Mastercraft
R.trades = { { t = 5000, c = "A - R", k = "b", i = 100, q = 1, m = 10 } }
MastercraftDB = { costs = { ["Testrealm-Alliance"] = { [100] = { { q = 5, c = 500, t = 4000 }, { q = 2, c = 40, t = 6000 } }, [200] = { { q = 1, c = 99, t = 100 } } }, ["Testrealm-Horde"] = { [300] = { { q = 1, c = 1, t = 1 } } } } }
M.player, M.realm = "Testa", "Testrealm"
local n = T:ImportMastercraft(false)
M.eq(n, 2, "Mastercraft: 2 übernommen (spätere als eigener erster Kauf übersprungen, Horde nicht)")
M.eq(R.trades[1].s, "mc", "sortiert, ältester zuerst ist MC") M.eq(R.trades[1].t, 100, "ältester")
M.eq(T:ImportMastercraft(false), 0, "kein zweites Mal")
MastercraftDB = nil
M.eq(T:ImportMastercraft(false), 0, "ohne Mastercraft 0")
-- LOADED-Listener plant Import nach 8 s
local called = false
local orig = T.ImportMastercraft
T.ImportMastercraft = function() called = true return 0 end
FB:Fire("LOADED") M.advance(9)
M.eq(called, true, "Import nach dem Laden geplant")
M.done("Trades")
