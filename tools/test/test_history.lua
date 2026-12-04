-- Vergleichstest History: Verlauf, Statistik, Profil, Aufräumen, Auctionator, Komplettscan, Gelegenheiten.
local M = dofile("mock.lua")
local FB = dofile("fbstub.lua")
local out = {}
local function P(label, v) out[#out + 1] = label .. " " .. M.dump(v) end
FB.Print = function(fmt, ...) out[#out + 1] = "PRINT " .. (select("#", ...) > 0 and fmt:format(...) or fmt) end
local _Fire = FB.Fire
FB.Fire = function(self, msg, ...) out[#out + 1] = "FIRE " .. msg return _Fire(self, msg, ...) end
FB.HourNow = function() return math.floor(time() / 3600) end
FB.HourOfDay = function(h) return tonumber(date("%H", h * 3600)) end
FB.Weekday = function(h) return tonumber(date("%w", h * 3600)) + 1 end
FB.HourRange = function(from, len) return from .. "-" .. ((from + len) % 24) .. " Uhr" end
FB.GetItemInfo = C_Item.GetItemInfo
FB.RequestItem = function(id) out[#out + 1] = "REQ " .. id end
FB.Inventory = { ShadowKeys = function() return { ["#alt"] = true } end }
GetSubZoneText = function() return M.zone or "" end
GetZoneText = function() return "" end
GetMinimapZoneText = function() return "" end
C_Map = { GetBestMapForUnit = function() return M.map end }
UnitFactionGroup = function() return "Alliance", "Allianz" end
GetTime = function() return M.now end
-- Zeit auf eine glatte Stunde: 2026-12-01 10:00 Ortszeit
M.now = os.time({ year = 2026, month = 12, day = 1, hour = 10, min = 5 })
for i = 1, 40 do M.items[i] = { name = "Ding" .. i, q = (i % 5 == 0) and 0 or 2, vendor = i * 10, classID = (i == 7) and 15 or 7 } end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, (id == 7) and 15 or 7, 0 end
FB.R.hist = {}
FB.opt = { aucImport = true, trades = { mode = "merge", exclude = {} } }
FB.analyse = { { itemID = 1, name = "Ding1" }, { itemID = 2, name = "Ding2" }, { itemID = 3, name = "Ding3", archived = true }, { itemID = 4, name = "Ding4" } }
M.load(arg[1] or "../../KaboomCapital/History.lua")
local H = FB.History

P("detect", H.DetectHouse()) M.map = 1446 P("detect map", H.DetectHouse()) M.map = nil M.zone = "Beutebucht" P("detect name", H.DetectHouse()) M.zone = ""
P("names", { H.HouseName("neutral"), H.HouseName("faction"), H.HouseName() })
-- Auctionator-Daten
local day0 = os.time({ year = 2020, month = 1, day = 1, hour = 0 })
local today = math.floor((M.now - day0) / 86400)
local aucItem = { l = {}, h = {}, a = {} }
for d = 1, 40 do aucItem.l[tostring(today - d)] = 1000 + d * 10 aucItem.h[tostring(today - d)] = 1400 + d aucItem.a[tostring(today - d)] = 50 + d end
AUCTIONATOR_PRICE_DATABASE = { ["__dbversion"] = 6, ["Testrealm"] = { ["1"] = aucItem, ["2"] = { l = { [tostring(today - 2)] = 500 } }, ["9"] = "x" }, ["Other"] = {} }
-- Proben über 3 Tage, stündlich, mit Schwankungen
local base = M.now - 3 * 86400
for step = 0, 3 * 24 - 1 do
	M.now = base + step * 3600 + 60
	local hod = tonumber(date("%H", M.now))
	H:Sample(1, 1000 + (hod % 6) * 50 + step, 100 + (step % 5) * 3, "faction")
	M.now = M.now + 300
	H:Sample(1, 990 + step, 98 + (step % 4), "faction")
	if step % 2 == 0 then H:Sample(2, 50000 + step * 100, 20 + step % 3, "faction") end
	if step % 3 == 0 then H:Sample(4, 3000, 0, "neutral") end
	if step % 5 == 0 then H:Sample(1, 0, 7, "faction") end
end
M.now = base + 3 * 86400 + 600
H:Sample(1, 1500, 110, "faction")
H:FlushAll()
P("last1", H:Last(1)) P("last4n", H:Last(4, "neutral")) P("last none", H:Last(99))
local hn = FB.HourNow()
P("row now", H:Row(1, hn)) P("row -5", H:Row(1, hn - 5)) P("row n", H:Row(4, hn - 3, "neutral"))
P("series", H:Series(2, hn - 6, hn))
P("bucket", H.Bucket(H:Series(1, hn - 12, hn), 4))
P("stats24", H:Stats(1, 24)) P("stats168", H:Stats(1, 168)) P("stats2", H:Stats(2, 72))
P("profile", H:Profile(1))
P("bestwindow", H.BestWindow({ [0] = 5, [1] = 3, [2] = 1, [3] = 2, [5] = 9 }, 3, false))
-- Komplettscan
P("storefull", H:StoreFull({ [1] = { min = 1200.4, qty = 300 }, [10] = { min = 250000, qty = 40 }, [15] = { min = 300000, qty = 3 }, [7] = { min = 99999, qty = 50 } }, "faction"))
P("full1", H:FullLast(1)) P("price1", { H:Price(1) }) P("price10", { H:Price(10) }) P("price n", { H:Price(4, "neutral") })
M.now = M.now + 7200
P("price1 later", { H:Price(1) })
-- Auctionator
P("aucByDate2", H.AucByDate(2))
P("import", H:ImportAuctionator(false))
P("import again", H:ImportAuctionator(false))
P("daily1", { H:Daily(1, 10) }) P("dailyraw2", { H:DailyRaw(2, 5) })
H:CopyAuctionator(true) M.advance(1)
P("copy", FB.R.aucCopy) P("copyAt", FB.R.aucCopyAt ~= nil)
-- Gelegenheiten: Item 1 hat Verlauf ~1000-1300; aktuellen Preis absenken/anheben
local saveLast = FB.R.hist[1].last
FB.R.hist[1].last = { t = M.now, p = 700, q = 100 }
FB.R.full[1].t = 0
FB.R.hist[2].last = { t = M.now, p = 40000, q = 20 }
FB.R.inv = { ["A - R"] = { bags = { [1] = 5 }, bankG = { [2] = 1 } }, ["#alt"] = { bags = { [1] = 99 } }, ["B - R"] = { mail = { [1] = 2, [2] = 0 } } }
P("owned", H.OwnedCounts())
for _, mode in ipairs({ "7d", "24h" }) do
	for _, scope in ipairs({ "list", "all" }) do
		local l, st = H:Deals(5, mode, scope) P("deals " .. mode .. scope, { l, st })
		H:InvalidateDeals()
	end
end
FB.R.hist[1].last = { t = M.now, p = 2000, q = 100 }
H:InvalidateDeals()
P("sell7d", { H:Deals(5, "7d", "list", "up") })
P("sell cached", { H:Deals(5, "7d", "list", "up") })
P("buy after sell", { H:Deals(5, "7d", "list") })
-- Aufräumen
M.now = M.now + 40 * 86400
H:Sample(1, 1111, 50, "faction") H:FlushAll()
H:Prune()
P("after prune h-count", (function() local n = 0 for _ in pairs(FB.R.hist[1].h) do n = n + 1 end return n end)())
P("after prune d", FB.R.hist[1].d)
FB.R.hist[30] = { h = {}, d = {} }
local d0 = math.floor(os.time({ year = tonumber(date("%Y")), month = tonumber(date("%m")), day = tonumber(date("%d")), hour = 0 }) / 3600)
FB.R.hist[30].h[d0 + 3] = "0,0,0,0,0,0,0" FB.R.hist[30].h[d0 + 4] = "5,5,1,0,0,0,0"
FB.R.hist[30].h[d0 - 12] = "9,9,1,1,1,0,0,1" FB.R.hist[30].h[d0 - 11] = "9,9,1,1,1,0,0" FB.R.hist[30].h[d0 - 36] = "8,8,1,1,1,0,0,1"
H:CleanZeroToday() H:CleanImported()
P("cleaned", FB.R.hist[30].h)
-- Hausewechsel
M.zone = "Gadgetzan" FB.Event("AUCTION_HOUSE_SHOW") P("house", { H.house, H.scanHouse, H.houseChanged })
-- Ticker und LOADED
FB:Fire("LOADED") M.advance(13)
for _, fn in ipairs(M.tickers or {}) do fn() end
H.dirty = true for _, fn in ipairs(M.tickers or {}) do fn() end
P("useFull row", (function() H.useFull[10] = true local r = H:Row(10, FB.HourNow()) return r end)())
for _, l in ipairs(out) do print(l) end
