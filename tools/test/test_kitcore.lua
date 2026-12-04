-- Vergleichstest KaboomKit/Core.lua (Datei aus arg[1]): gibt alle Ergebnisse als Text aus.
local M = dofile("mock.lua")
local out = {}
local function log(...) local t = {} for i = 1, select("#", ...) do t[i] = M.dump((select(i, ...))) end out[#out + 1] = table.concat(t, " | ") end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, s) log("CHAT", s) end }
geterrorhandler = function() return function(e) log("HANDLER", e) end end
C_AddOns = { GetAddOnMetadata = function(name, key) return name .. "-" .. key end }
BreakUpLargeNumbers = function(n) local s = tostring(n) while true do local r, k = s:gsub("^(%d+)(%d%d%d)", "%1.%2") s = r if k == 0 then break end end return s end
C_CurrencyInfo = { GetCoinTextureString = function(c) if c == 77 then error("x") end return "COIN" .. c end }
M.items[2320] = { name = "Grober Faden", q = 1, vendor = 3 }
M.items[19019] = { name = "Donnerzorn", q = 5 }
assert(loadfile(arg[1]))("KaboomKit")
local Kit = KaboomKit
log("meta", Kit.NAME, Kit.API, Kit.VERSION)
Kit:Listen("ERRORS", function() log("ERRORS fired") end)
Kit:Listen("PRICES", function() log("PRICES fired") end)
Kit:Listen("ADDONS", function() log("ADDONS fired") end)
Kit:Listen("LOADED", function() log("LOADED fired") end)
-- Fehler vor dem Laden
Kit.ReportError("früh", "Start")
Kit.Call("Test", function() error("kaputt") end)
log("early", #Kit.Errors())
KaboomKitDB = { opt = { style = "modern" } }
M.fire("ADDON_LOADED", "Anderes")
M.fire("ADDON_LOADED", "KaboomKit")
log("db", KaboomKitDB, Kit.opt == KaboomKitDB.opt)
-- Zahlen
for _, n in ipairs({ 0, 5, 999, 1000, 1234567, -1234.6, 0.4, "12" }) do log("Num", n, Kit.Num(n)) end
Kit.Num(nil)
for _, c in ipairs({ 0, 1, 99, 100, 12345, 1234567, -12345, 10000, 77, -5 }) do
	log("Money", c, Kit.Money(c), Kit.MoneyPlain(c), Kit.MoneyColored(c), Kit.SplitMoney(c))
end
log("Join", Kit.JoinMoney(1, 2, 3), Kit.JoinMoney("x", nil, "5"))
for _, s in ipairs({ -5, 0, 89, 90, 3599, 3600, 172799, 172800, 1e6 }) do log("Ago", s, Kit.Ago(s), Kit.Duration(s)) end
log("Ago nil", Kit.Ago(nil), Kit.Duration(nil))
-- Gegenstände
log("Item", Kit.ItemName(2320), Kit.ItemName(1), Kit.ItemName(nil), Kit.ItemIcon(2320), Kit.ItemIcon(nil), Kit.ItemQuality(19019), Kit.VendorPrice(2320))
log("Norm", Kit.NormName("  Äpfel ÖL Über "), Kit.NormName(nil))
for _, t in ipairs({ "", "  ", "2320", "|Hitem:19019|h[Donnerzorn]|h", "|Hitem:5|h[Unbekannt]|h", "Grober Faden", "Nix" }) do log("Parse", t, Kit.ParseItem(t)) end
log("Colored", Kit.ColoredName(19019), Kit.ColoredName(4))
-- Fehler
Kit.Call("Test", function() error("kaputt") end)
Kit.ReportError({ msg = "tab", stack = "st" }, nil, "Fremd", true)
log("errors", #Kit.Errors(), Kit.Errors()[1].n, Kit.Errors()[1].owner)
for i = 1, 35 do Kit.ReportError("viele " .. i, "x", nil, true) end
log("errcount", #Kit.Errors(), Kit.Errors()[1].msg, Kit.Errors()[30].msg)
log("call ok", Kit.Call("ok", function(a, b, c) log("args", a, b, c) end, 1, nil, 3))
local f = Kit.SafeUpdate(function() return "dyn" end, function(self, e) if e > 1 then error("upd") end log("upd", self, e) end)
f("frame", 0.5) f("frame", 2)
Kit.ClearErrors() log("cleared", #Kit.Errors())
-- Ereignisse
log("On ok", Kit:On("PLAYER_LOGIN", function(...) log("login", ...) end))
M.fire("PLAYER_LOGIN", "a", nil, "c")
Kit:On("PLAYER_LOGIN", function() error("ev") end)
M.fire("PLAYER_LOGIN")
Kit:Fire("NICHTS")
-- Preise
log("price none", Kit.Price(1), Kit.Price(nil))
Kit.RegisterPriceSource("A", function(id) return id == 1 and 100 or nil, 5 end, 10)
Kit.RegisterPriceSource("B", function(id) if id == 2 then error("b") end return 0 end)
Kit.RegisterPriceSource("C", function(id) return 300, 7 end, 90)
log("price", Kit.Price(1), Kit.Price(2))
Kit.RegisterPriceSource("C", function(id) return nil end)
log("price2", Kit.Price(1), Kit.Price(3))
local names = {} for _, s in ipairs(Kit.PriceSources()) do names[#names + 1] = s.name .. s.prio end log("sources", names)
-- Händler
log("vendor", Kit.VendorBuy(2320), Kit.VendorBuy(9), Kit.VendorBuy(nil))
local goods = { { 2320, 30, 3, -1 }, { 9, 500, 1, -1 }, { 10, 100, 1, 5 }, { 11, 100, 1, -1, true }, { nil, 100, 1, -1, false, "|Hitem:12|h[x]|h" }, { 13, 0, 1, -1 } }
GetMerchantNumItems = function() return #goods end
GetMerchantItemID = function(i) return goods[i][1] end
GetMerchantItemLink = function(i) return goods[i][6] end
GetMerchantItemInfo = function(i) local g = goods[i] return "n", 1, g[2], g[3], g[4], 1, 1, g[5] end
M.fire("MERCHANT_SHOW") M.advance(1)
log("vendor2", KaboomKitDB.vendor, Kit.VendorBuy(2320))
M.fire("MERCHANT_UPDATE")
C_MerchantFrame = { GetItemInfo = function(i) return { price = 999, stackCount = 2, numAvailable = -1 } end }
M.fire("MERCHANT_UPDATE")
log("vendor3", KaboomKitDB.vendor)
-- Addons
local A = Kit.NewAddon("KaboomTest", { title = "Test", desc = "d", open = 1 })
log("addon", A.name, A.title, A.desc, A.icon, A.version, A.open, Kit.addonOrder, Kit.NewAddon("KaboomTest") == A)
local B = Kit.NewAddon("Zwei")
log("addon2", B.title, B.version)
A.Print("Hallo %s", "Welt") A.Print("ohne") A.Print(5) Kit.Print("kit %d", 3)
A:Listen("X", function(v) log("A.X", v) end) A:Listen("X", function() error("ax") end) A:Fire("X", 9) A:Fire("Y")
A:On("BAG_UPDATE", function(v) log("bag", v) error("bagerr") end) M.fire("BAG_UPDATE", 4)
A.Call("wo", function() error("ac") end)
local g = A.SafeUpdate("upd", function() error("au") end) g(1, 1)
A:MinimapOption(function() return true end, function() end)
log("mm", A.minimap ~= nil)
log("errs", Kit.Errors())
log(pcall(Kit.NewAddon, 5))
for _, l in ipairs(out) do print((l:gsub("table: 0x%x+", "T"):gsub("function: 0x%x+", "F"))) end
