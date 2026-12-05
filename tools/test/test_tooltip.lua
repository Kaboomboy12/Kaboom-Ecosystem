-- Vergleichstest Tooltip: gibt alle erzeugten Zeilen aus; alt und neu müssen dieselbe Ausgabe liefern.
local M = dofile("mock.lua")
local FB = dofile("fbstub.lua")
M.items[100] = { name = "Leinenstoff", vendor = 40 }
local money = function(c) return string.format("<%d>", math.floor(c + 0.5)) end
FB.MoneyPlain = money
FB.MoneyColored = function(c) return "{" .. math.floor(c + 0.5) .. "}" end
FB.Num = function(n) return string.format("%g", math.floor(n * 10 + 0.5) / 10) end
FB.Pct = function(p) return string.format("%+.1f %%", p) end
FB.Ago = function(s) return s .. "s her" end
FB.MaxStack = function() return 20 end
FB.GetItemInfo = C_Item.GetItemInfo
FB.LABEL_COLORS = { { key = "blau", rgb = { 0.2, 0.4, 1 } } }
FB.TagText = function(_, e, sep) return "Stoff" .. sep .. "Farm" end
local entry = { itemID = 100, wish = 300 }
FB.FindAnalyse = function(_, id) return id == 100 and entry or nil end
local H = { house = "faction" }
FB.History = H
local prices = { faction = { 250, M.now - 600, 1234 }, neutral = { 270, M.now - 9000, 50 } }
function H:Price(id, house) local p = prices[house] if p then return p[1], p[2], p[3] end end
function H:Stats(id, hours, house) return { avg = hours == 168 and 240 or 230, low = 200, high = 300 } end
function H:Daily(id, n, house) local d, q = {}, {} for i = 1, n do if i % 3 ~= 0 then d[i] = 200 + i * 5 q[i] = 1000 + i * 40 end end return d, q end
function H:Profile() return { cheap = { label = "Di 4 Uhr" } } end
local I = {}
FB.Inventory = I
function I:Where(id) return { { key = "Testa - Testrealm", bags = 12, bank = 5, mail = 0, ah = 3 }, { key = "Bob - Testrealm", bags = 0, bank = 0, mail = 7, ah = 0 } }, 27 end
function I.CharColored(k) return "[" .. k .. "]" end
function I:UsedIn() return { { n = "Leinenverband", p = "Erste Hilfe" }, { n = "Hemd", p = "Schneiderei" }, { n = "A" }, { n = "B" }, { n = "C" }, { n = "D" } } end
FB.Trades = {}
function FB.Trades:Has() return false end
function FB.Trades:Cost() return { avg = 180, held = 20, bought = 30 } end
function FB.Trades:Summary() return { buyQ = 30, buyM = 5400, sellQ = 10, sellM = 2600, buyAvg = 180, sellAvg = 260, profit = 80 } end
IsAltKeyDown = function() return M.alt end
M.load(arg[1] or "../../KaboomCapital/Tooltip.lua")
local T = FB.Tooltip
local keys = { "kurs", "avg7", "avg30", "range7", "stock", "stocktrend", "cheap", "age", "wish", "vendor", "overvendor", "trend", "inv", "worth", "breakeven", "usedin", "tags", "ekavg", "vkavg", "ekqty", "vkqty", "profit" }
local function opts(extra)
	local o = { lines = {}, labelColor = "blau", coins = false, header = true, sep = true, compact = false, when = "always", stack = true }
	for _, k in ipairs(keys) do o.lines[#o.lines + 1] = { key = k, on = true } end
	for k, v in pairs(extra or {}) do o[k] = v end
	return o
end
local function dump(title, lines)
	print("## " .. title)
	for _, l in ipairs(lines) do
		if l.spark then
			local t = {} for i = 1, 14 do t[i] = tostring(l.spark[i]) end
			print("SPARK " .. table.concat(t, ","))
		else print(tostring(l[1]) .. " | " .. tostring(l[2])) end
	end
end
FB.opt = { tooltip = opts(), trades = { mode = "merge", exclude = {} } }
dump("alles", T:Build(100))
dump("stapel", T:Build(100, true))
FB.opt.tooltip = opts({ compact = true, coins = true })
dump("kompakt", T:Build(100, true))
FB.opt.tooltip = opts({ header = false, sep = false, labelColor = "?" })
dump("ohne kopf", T:Build(100))
prices.faction = nil H.house = "faction"
FB.opt.tooltip = opts()
dump("nur neutral", T:Build(100))
prices = {}
dump("ohne preis", T:Build(100))
dump("unbekannt", T:Build(nil))
-- Labels
local ks = {} for k in pairs(FB.TOOLTIP_LABELS) do ks[#ks + 1] = k end table.sort(ks)
for _, k in ipairs(ks) do print("LABEL " .. k .. " = " .. FB.TOOLTIP_LABELS[k]) end
print("HOOK " .. tostring(T.stat.hook))
-- Einhängen in den Tooltip und Gründe fürs Nicht-Ergänzen
prices = { faction = { 250, M.now - 600, 1234 } }
local tip = GameTooltip
tip.GetItem = function() return "x", "|Hitem:100:0|h" end
tip.GetName = function() return "GameTooltip" end
local added = {}
tip.AddLine = function(_, t) added[#added + 1] = "L " .. tostring(t) end
tip.AddDoubleLine = function(_, a, b) added[#added + 1] = "D " .. tostring(a) .. " / " .. tostring(b) end
tip.NumLines = function() return #added end
local run = tip._scripts.OnTooltipSetItem
local function try(title)
	added = {}
	if run then run(tip) end
	print("ADD " .. title .. ": " .. #added .. " Zeilen, letzter Grund " .. tostring(T.stat.last))
end
FB.opt.tooltip = opts() try("normal")
FB.opt.tooltip = opts({ when = "never" }) try("nie")
FB.opt.tooltip = opts({ when = "shift" }) try("shift ohne Taste")
FB.opt.tooltip = opts({ onlyTracked = true }) entry = nil try("nur Liste, nicht drauf")
local o = opts() for _, l in ipairs(o.lines) do l.on = false end FB.opt.tooltip = o try("alles aus")
print("STAT " .. T.stat.calls .. " " .. T.stat.added)
