-- Vergleichstest Scanner: protokolliert alle Wirkungen; alt und neu müssen dasselbe Protokoll liefern.
local M = dofile("mock.lua")
local FB = dofile("fbstub.lua")
local log = {}
local function L(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end log[#log + 1] = table.concat(t, " ") end
FB.Print = function(fmt, ...) L("PRINT", select("#", ...) > 0 and fmt:format(...) or fmt) end
FB.Call = function(where, fn, ...) L("CALL", where) return fn(...) end
FB.SafeUpdate = function(where, fn) return fn end
FB.Num = function(n) return tostring(n) end
FB.RequestItem = function(id) L("REQUEST", id) end
FB.GetItemInfo = function(id) local n = FB.ItemName(id) if n then return n, "|Hitem:" .. id .. "|h[" .. n .. "]|h" end end
FB.MAX_ANALYSE = 3
local _Fire = FB.Fire
FB.Fire = function(self, msg, ...) L("FIRE", msg) return _Fire(self, msg, ...) end
for i = 1, 60 do M.items[i] = { name = "Ding" .. i } end
local tracked = {} for i = 1, 45 do tracked[i] = i end
local trackedSet = {} for _, id in ipairs(tracked) do trackedSet[id] = true end
FB.TrackedIDs = function() return tracked, trackedSet end
FB.analyse = {}
FB.FindAnalyse = function(_, id) for _, e in ipairs(FB.analyse) do if e.itemID == id then return e end end end
FB.AddAnalyse = function(_, id) if #FB.analyse >= 3 then L("ADD voll", id) return false end FB.analyse[#FB.analyse + 1] = { itemID = id, name = FB.ItemName(id) } L("ADD", id) return true end
FB.SetArchived = function(_, id, on) local e = FB:FindAnalyse(id) e.archived = on L("ARCHIV", id, on) end
local H = { scanHouse = "faction" }
FB.History = H
function H:Sample(id, p, q, house) L("SAMPLE", id, p, q, house) end
function H:StoreFull(agg, house) local n = 0 local ids = {} for id in pairs(agg) do ids[#ids + 1] = id end table.sort(ids) for _, id in ipairs(ids) do n = n + 1 L("FULL", id, agg[id].min, agg[id].qty) end return n end
function H.HouseName(h) return h == "neutral" and "Neutral" or "Fraktion" end
function H:Last(id) return { p = 77 } end
local frames = {}
local _CF = CreateFrame
CreateFrame = function(...) local f = _CF(...) frames[#frames + 1] = f return f end
local AH = C_AuctionHouse
AH.MakeItemKey = function(id) return { itemID = id } end
AH.SearchForItemKeys = function(keys) L("SEARCH", #keys, keys[1].itemID, keys[#keys].itemID) end
AH.SendBrowseQuery = function() L("browse by user") end
AH.SendSearchQuery = function() end
AH.IsThrottledMessageSystemReady = function() return M.ready ~= false end
local browse = {}
AH.GetBrowseResults = function() return browse end
AH.HasFullBrowseResults = function() return M.full ~= false end
AH.RequestMoreBrowseResults = function() L("MORE") end
AH.SearchForFavorites = function() L("FAVSEARCH") end
AH.HasFavorites = function() return true end
local favs = {}
AH.IsFavoriteItem = function(key) return favs[key.itemID] or false end
AH.SetFavoriteItem = function(key, on) favs[key.itemID] = on end
AH.GetItemKeyInfo = function(key) return { itemID = key.itemID } end
local rep = {}
AH.ReplicateItems = function() L("REPLICATE") end
AH.GetNumReplicateItems = function() return #rep end
AH.GetReplicateItemInfo = function(i) local r = rep[i + 1] return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, nil, nil, nil, r[1] end
FB.R.fullAt = 0
FB.opt = { favSync = true, fullAuto = true, trades = { mode = "merge", exclude = {} } }

M.load(arg[1] or "../../KaboomCapital/Scanner.lua")
local S = FB.Scan
local driver, proc = frames[1], frames[2]
local function tick() local s = driver._scripts.OnUpdate if driver._shown ~= false and s then s(driver, 0.1) end end
local function show(t) L("--", t) end

show("Pending zu") L("pending", S.Pending())
show("ScanNow zu") L("scannow", tostring(FB:ScanNow()))
show("AH auf") FB.Event("AUCTION_HOUSE_SHOW") FB:SetActive(true) L("driver", tostring(driver._shown))
L("pending", S.Pending())
tick()
show("Antwort teil 1")
browse = { { itemKey = { itemID = 1 }, minPrice = 100, totalQuantity = 5 }, { itemKey = { itemID = 2 }, minPrice = 0, totalQuantity = 0 }, { itemKey = { itemID = 99 }, minPrice = 5 } }
M.full = false FB.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
show("Antwort teil 2")
browse = { { itemKey = { itemID = 3 }, minPrice = 300, totalQuantity = 1 }, { itemKey = { itemID = 1 }, minPrice = 1, totalQuantity = 1 } }
M.full = true FB.Event("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
L("pending", S.Pending())
M.advance(2) tick()
show("timeout") M.advance(2) tick() L("msg", tostring(S.msg ~= nil))
show("fremde Suche") AH.SendBrowseQuery() M.advance(1) tick() L("pause", (S.pauseUntil or 0) - M.now)
M.advance(200)
show("server nicht bereit") M.ready = false tick() M.advance(1) tick() M.advance(2) tick() M.ready = true
show("Kaufen offen") AuctionHouseFrame = M.stub("AHF") AuctionHouseFrame.ItemBuyFrame = false AuctionHouseFrame.ItemSellFrame = false AuctionHouseFrame.CommoditiesSellFrame = false AuctionHouseFrame.WoWTokenResults = false AuctionHouseFrame._shown = true AuctionHouseFrame.CommoditiesBuyFrame = M.stub("buy") AuctionHouseFrame.CommoditiesBuyFrame._shown = true
S.msg = nil M.advance(700) tick() AuctionHouseFrame.CommoditiesBuyFrame._shown = false tick()
show("ergebnis leer nach suche") browse = { { itemKey = { itemID = 59 }, minPrice = 5 } } FB.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") L("msg", tostring(S.msg ~= nil))
show("ScanNow auf") L("scannow", tostring(FB:ScanNow())) L("pending", S.Pending())
show("Throttle dropped") S.msg = { ids = {}, at = M.now } FB.Event("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED") L("msg", tostring(S.msg ~= nil))
show("PauseLooks") FB:PauseLooks(30) L("pause", S.pauseUntil - M.now)
show("Favoriten") favs = { [4] = true, [5] = true, [6] = true, [7] = true } FB.analyse = { { itemID = 4, archived = true } }
FB:ImportFavorites(true)
browse = { { itemKey = { itemID = 4 } }, { itemKey = { itemID = 5 } }, { itemKey = { itemID = 6 } }, { itemKey = { itemID = 7 } }, { itemKey = { itemID = 8 } } }
FB.Event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") M.advance(4)
FB:ImportFavorites(true) M.advance(4)
show("Stern setzen/entfernen") FB.analyse = { { itemID = 9, name = "Ding9" } }
AH.SetFavoriteItem({ itemID = 10 }, true) AH.SetFavoriteItem({ itemID = 9 }, false) AH.SetFavoriteItem({ itemID = 11 }, true) AH.SetFavoriteItem({ itemID = 12 }, true) AH.SetFavoriteItem({ itemID = 13 }, true)
show("Queue/Flush") FB.analyse = { { itemID = 20, name = "Ding20" }, { itemID = 21, favPending = true, archived = true }, { itemID = 22, favPending = true } }
FB:QueueFavorite(20) L("pending20", tostring(FB.analyse[1].favPending)) FB:FlushFavorites() L("p21", tostring(FB.analyse[2].favPending), "p22", tostring(FB.analyse[3].favPending), tostring(favs[22]))
show("Komplettscan") FB.R.fullAt = M.now - 100 L("ready", tostring(FB:FullScanReady())) L("full", tostring(FB:FullScan(true)))
FB.R.fullAt = 0 L("ready", tostring(FB:FullScanReady())) L("full", tostring(FB:FullScan(true))) L("status", tostring(S.FullStatus())) L("full again", tostring(FB:FullScan(true)))
rep = {} for i = 1, 3200 do rep[i] = { (i % 50) + 1, (i % 3) + 1, (i % 7 + 1) * 100 } end
rep[5] = { 30, 0, 100 } rep[6] = { 31, 2, 0 }
FB.Event("REPLICATE_ITEM_LIST_UPDATE") L("status", tostring(S.FullStatus()))
proc._scripts.OnUpdate(proc, 0.1) L("status", tostring(S.FullStatus())) proc._scripts.OnUpdate(proc, 0.1) proc._scripts.OnUpdate(proc, 0.1) L("status", tostring(S.FullStatus()), tostring(S.full.doneAt ~= nil))
show("Komplettscan ohne Antwort") FB.R.fullAt = 0 FB:FullScan(false) M.advance(91)
show("Komplettscan falsches AH") FB.R.fullAt = 0 FB:FullScan(false) H.scanHouse = "neutral" FB.Event("REPLICATE_ITEM_LIST_UPDATE") L("state", S.full.state) H.scanHouse = "faction"
show("ShiftItem") M.shift = true IsShiftKeyDown = function() return true end
AuctionHouseFrame.SearchBar = { SetSearchText = function(_, t) L("SEARCHTEXT", t) end, StartSearch = function() L("START") end }
AuctionHouseFrameDisplayMode = { Buy = "buy" } AuctionHouseFrame.GetDisplayMode = function() return "sell" end AuctionHouseFrame.SetDisplayMode = function(_, m) L("MODE", m) end
L("shift", tostring(FB:ShiftItem(3))) L("shift unknown", tostring(FB:ShiftItem(999)))
AuctionHouseFrame._shown = false ChatEdit_InsertLink = function(l) L("CHAT", l) return true end L("shift chat", tostring(FB:ShiftItem(3)))
ChatEdit_InsertLink = function() return false end L("shift none", tostring(FB:ShiftItem(3)))
show("BuyInAH") FB:BuyInAH(3) AuctionHouseFrame._shown = true
AuctionHouseFrame.SelectBrowseResult = function(_, r) L("SELECT", r.itemKey.itemID, r.minPrice) end FB:BuyInAH(3)
AuctionHouseFrame.SelectBrowseResult = nil FB:BuyInAH(3)
AH.GetItemKeyInfo = function() return nil end FB:BuyInAH(4) M.advance(2)
show("AH zu") FB.Event("AUCTION_HOUSE_CLOSED") L("driver", tostring(driver._shown), tostring(S.ahOpen))
show("AH auf auto") H.houseChanged = true FB.R.fullAt = 0 FB.Event("AUCTION_HOUSE_SHOW") M.advance(7)
show("ImportFavorites zu") FB.Event("AUCTION_HOUSE_CLOSED") FB:ImportFavorites(true)
for _, l in ipairs(log) do print(l) end
print("scanAt", ScalableLoot.R and ScalableLoot.R.scanAt and M.dump(ScalableLoot.R.scanAt))
