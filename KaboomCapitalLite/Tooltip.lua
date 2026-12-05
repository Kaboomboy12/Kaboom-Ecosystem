-- AUTOMATISCH ERZEUGT aus KaboomCapital/Tooltip.lua mit tools/make-lite.py – nicht von Hand ändern,
-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.
if KaboomCapitalLiteOff then return end
-- Kaboom Capital: Zusatzzeilen im Gegenstands-Tooltip.
-- Liest nur gespeicherte Daten (Verlauf, Bestände, eigene Geschäfte), fragt nie das Auktionshaus.
-- Welche Zeilen erscheinen und in welcher Reihenfolge, steht in FB.opt.tooltip.lines = { { key, on } }.
local FB = KaboomCapitalLiteFB
local History = FB.History
local Tip = {}
FB.Tooltip = Tip

local GREY, GREEN, RED = "|cff9d9d9d", "|cff40ff40", "|cffff6060"
local SUB_LABEL, SUB_VALUE = "|cffbfbfbf", "|cffd0d0d0"
local DIVIDER = "|cff3a4560- - - - - - - - - -|r"
local BRAND = "|cffffd100Kaboom Capital Lite|r"
local AH_CUT = 0.95 -- Erlös nach 5 % Gebühr

-- Beschriftungen der Zeilen (auch für die Optionen)
FB.TOOLTIP_LABELS = {}
for key, text in pairs({
	kurs = "Kurs jetzt",
	avg7 = "Ø 7 Tage",
	avg30 = "Ø 30 Tage",
	range7 = "Tief / Hoch 7 Tage",
	stock = "Bestand AH",
	stocktrend = "Bestand AH 7 Tage",
	cheap = "Billigste Zeit",
	age = "Stand",
	wish = "Preiswarnung",
	vendor = "Händler",
	overvendor = "Händler · AH",
	trend = "Trend 14 Tage",
	inv = "Dein Bestand",
	worth = "Wert",
	breakeven = "Deine Kosten",
	usedin = "Verwendet in",
	tags = "Tags",
	ekavg = "Ø Einkauf",
	vkavg = "Ø Verkauf",
	ekqty = "Eingekauft",
	vkqty = "Verkauft",
	profit = "Gewinn je Stück",
}) do FB.TOOLTIP_LABELS[key] = text end
local TRADE_LINES = { ekavg = true, vkavg = true, ekqty = true, vkqty = true, profit = true }

local function labelColorCode()
	local rgb = { 0.64, 0.67, 0.73 }
	local want = FB.opt.tooltip.labelColor
	for _, c in ipairs(FB.LABEL_COLORS or {}) do
		if c.key == want then rgb = c.rgb break end
	end
	return string.format("|cff%02x%02x%02x", math.floor(rgb[1] * 255), math.floor(rgb[2] * 255), math.floor(rgb[3] * 255))
end

local function gold(copper)
	if not copper then return nil end
	return FB.opt.tooltip.coins and FB.MoneyColored(copper) or FB.MoneyPlain(copper)
end
local function signedGold(copper)
	return (copper >= 0 and GREEN .. "+" or RED .. "-") .. FB.MoneyPlain(math.abs(copper)) .. "|r"
end
local function vendorSell(id) return select(11, FB.GetItemInfo(id)) end
-- AH-Namen in Spielfarben (seit 1.7.1): Horde rot, Allianz blau, Neutral wie der Ruf „Neutral“ (gelb)
local HOUSE_COLORS = { Horde = "|cffff3b3b", Alliance = "|cff4f9cff", neutral = "|cffe6b300" }
local function houseName(house)
	if house == "neutral" then return HOUSE_COLORS.neutral .. "Neutral|r" end
	local key, name = UnitFactionGroup("player")
	return (HOUSE_COLORS[key or ""] or GREY) .. (name or "Fraktion") .. "|r"
end

---------------------------------------------------------------------------
-- Zeilen bauen. ctx enthält alles, was mehrere Zeilen brauchen; jede Funktion liefert
-- einen Wert (Text) oder fügt selbst Zeilen über ctx.add hinzu.
---------------------------------------------------------------------------
local producers = {}

producers.kurs = function(c)
	if not c.price then return nil end
	local text = c.per(c.price)
	if c.otherPrice then
		text = text .. " " .. houseName(c.house) .. "   " .. c.per(c.otherPrice) .. " " .. houseName(c.other)
	end
	return text
end
producers.avg7 = function(c) return c.per(c.week().avg) end
producers.avg30 = function(c) return c.per(History:Stats(c.id, 720, c.house).avg) end
producers.range7 = function(c)
	local w = c.week()
	if w.low and w.high then return c.per(w.low) .. " / " .. c.per(w.high) end
end
producers.stock = function(c)
	if not c.supply then return nil end
	local _, perDay = History:Daily(c.id, 7, c.house)
	local total, days = 0, 0
	for _, n in pairs(perDay) do
		if type(n) == "number" then total, days = total + n, days + 1 end
	end
	local text = FB.Num(c.supply) .. " St."
	if days > 1 then text = text .. "  " .. GREY .. "Ø " .. FB.Num(total / days) .. "|r" end
	return text
end
-- Nimmt der AH-Bestand zu oder ab? Erster gegen letzten bekannten Tag der letzten 7 Tage (seit 1.8.0)
producers.stocktrend = function(c)
	local _, perDay = History:Daily(c.id, 7, c.house)
	local first, last, seen = nil, nil, 0
	for i = 1, 7 do
		local n = perDay[i]
		if type(n) == "number" then first = first or n last, seen = n, seen + 1 end
	end
	if seen < 2 or first <= 0 then return nil end
	local pct = (last - first) / first * 100
	if math.abs(pct) < 5 then return GREY .. "gleichbleibend|r" end
	local word = pct > 0 and "nimmt zu" or "nimmt ab"
	local col = pct > 0 and "|cffffb347" or "|cff7fd4ff"
	return col .. word .. "  " .. (pct > 0 and "+" or "") .. string.format("%.0f", pct) .. " %|r  " .. GREY .. "von " .. FB.Num(first) .. " auf " .. FB.Num(last) .. " St.|r"
end
producers.cheap = function(c)
	local prof = History:Profile(c.id, c.house)
	return prof.cheap and prof.cheap.label or nil
end
producers.age = function(c) return c.seenAt and FB.Ago(time() - c.seenAt) or nil end
producers.wish = function(c)
	local wish = c.entry and c.entry.wish
	if wish and wish > 0 then return c.per(wish) end
end
-- Händler und AH nebeneinander, die Schlussfolgerung darunter (seit 1.7.1)
local function lineOn(key)
	for _, l in ipairs(FB.opt.tooltip.lines or {}) do if l.key == key then return l.on end end
end
producers.vendor = function(c)
	local sell = vendorSell(c.id)
	if not (sell and sell > 0) then return nil end
	if c.price and lineOn("overvendor") then return nil end -- steht schon in „Händler · AH“
	return c.per(sell)
end
producers.overvendor = function(c)
	local sell = vendorSell(c.id)
	if not (c.price and sell and sell > 0) then return nil end
	local net = c.price * AH_CUT
	local diff = net - sell
	c.add({ key = "overvendor", label = FB.TOOLTIP_LABELS.overvendor,
		value = c.per(sell) .. GREY .. "   ·   |r" .. c.per(net) .. " " .. GREY .. "(nach Gebühr)|r" })
	local text
	if diff >= 0 then
		text = GREEN .. "Lieber ins AH: " .. FB.MoneyPlain(diff * c.mult) .. " mehr|r"
	else
		text = RED .. "Lieber zum Händler: " .. FB.MoneyPlain(-diff * c.mult) .. " mehr|r"
	end
	c.add({ key = "overvendor", sub = true, label = "", value = text })
end
producers.trend = function(c)
	local days = History:Daily(c.id, 14, c.house)
	local first, last, seen = nil, nil, 0
	for i = 1, 14 do
		local v = days[i]
		if v then
			first = first or v
			last, seen = v, seen + 1
		end
	end
	if seen < 2 or first <= 0 then return nil end
	local change = (last - first) / first * 100
	local col = GREY
	if math.abs(change) >= 0.05 then col = change > 0 and GREEN or RED end
	c.add({ key = "trend", label = FB.TOOLTIP_LABELS.trend, value = col .. FB.Pct(change) .. "|r", spark = days })
end
producers.inv = function(c)
	local places, total = c.owned()
	if total <= 0 then return nil end
	c.add({ key = "inv", label = FB.TOOLTIP_LABELS.inv, value = FB.Num(total) .. " St." })
	for _, p in ipairs(places) do
		local bits = {}
		local function put(n, word) if n > 0 then bits[#bits + 1] = word .. " " .. FB.Num(n) end end
		put(p.bags, "Taschen") put(p.bank, "Bank") put(p.mail, "Post") put(p.ah, "AH")
		c.add({ key = "inv", sub = true, label = "   " .. FB.Inventory.CharColored(p.key), value = SUB_VALUE .. table.concat(bits, " · ") .. "|r" })
	end
end
producers.worth = function(c)
	local _, total = c.owned()
	if total > 0 and c.price then return FB.Num(total) .. " St. = " .. gold(c.price * total) end
end
producers.breakeven = function(c)
	local cost = FB.Trades:Cost(c.id)
	if not cost then return nil end
	local _, total = c.owned()
	total = total or 0
	local bought = math.min(cost.held, total)
	local note = ""
	if total > 0 and bought < total then
		note = "  " .. GREY .. "(" .. FB.Num(bought) .. " von " .. FB.Num(total) .. " gekauft)|r"
	end
	c.add({ key = "breakeven", label = FB.TOOLTIP_LABELS.breakeven, value = c.per(cost.avg) .. (c.stack and "" or " " .. GREY .. "pro Stück|r") .. note })
	-- ab diesem AH-Preis bleibt nach der Gebühr der Einkaufspreis übrig
	local threshold = cost.avg / AH_CUT
	local open, close, compare = "", "", ""
	if c.price then
		open, close = (c.price >= threshold and GREEN or RED), "|r"
		local pct = (c.price - threshold) / threshold * 100
		compare = "  " .. GREY .. "AH " .. (pct >= 0 and "+" or "") .. string.format("%.0f", pct) .. " %|r"
	end
	c.add({ key = "breakeven", label = "Gewinnschwelle", value = open .. gold(threshold * c.mult) .. close .. compare })
end
producers.usedin = function(c)
	local recipes = FB.Inventory:UsedIn(c.id)
	if not recipes or #recipes == 0 then return nil end
	c.add({ key = "usedin", label = FB.TOOLTIP_LABELS.usedin, value = #recipes .. (#recipes == 1 and " Rezept" or " Rezepte") })
	local SHOW = 4
	for i = 1, math.min(#recipes, SHOW) do
		c.add({ key = "usedin", sub = true, label = "   " .. recipes[i].n, value = GREY .. (recipes[i].p or "") .. "|r" })
	end
	if #recipes > SHOW then
		c.add({ key = "usedin", sub = true, label = "   " .. GREY .. "... und " .. (#recipes - SHOW) .. " weitere|r", value = "" })
	end
end
producers.tags = function(c)
	local text = c.entry and FB:TagText(c.entry, ", ")
	if text and text ~= "" then return text end
end
producers.ekavg = function(c) return c.per(c.deals().buyAvg) end
producers.vkavg = function(c) return c.per(c.deals().sellAvg) end
producers.ekqty = function(c)
	local d = c.deals()
	if d.buyQ > 0 then return FB.Num(d.buyQ) .. " St. für " .. gold(d.buyM) end
end
producers.vkqty = function(c)
	local d = c.deals()
	if d.sellQ > 0 then return FB.Num(d.sellQ) .. " St. für " .. gold(d.sellM) end
end
producers.profit = function(c)
	local p = c.deals().profit
	if p then return signedGold(p * c.mult) end
end

-- Liefert { {links, rechts}, ..., { spark = Tageswerte } } für den Tooltip
function Tip:Build(id, stack)
	local rows = {}
	if not (FB.R and id) then return rows end
	local opt = FB.opt.tooltip
	local ctx = { id = id, stack = stack, mult = stack and math.max(1, FB.MaxStack(id) or 1) or 1, entry = FB:FindAnalyse(id) }
	function ctx.per(v) return v and gold(v * ctx.mult) or nil end

	-- Preis aus dem zuletzt genutzten AH; fehlt er dort, das andere nehmen
	local house = History.house or "faction"
	local other = house == "neutral" and "faction" or "neutral"
	if not History:Price(id, house) and History:Price(id, other) then house, other = other, house end
	ctx.house, ctx.other = house, other
	ctx.price, ctx.seenAt, ctx.supply = History:Price(id, house)
	ctx.otherPrice = History:Price(id, other)

	local weekStats, tradeSum, ownedPlaces, ownedTotal
	function ctx.week() weekStats = weekStats or History:Stats(id, 168, house) return weekStats end
	function ctx.deals() tradeSum = tradeSum or FB.Trades:Summary(id) return tradeSum end
	function ctx.owned()
		if not ownedPlaces then ownedPlaces, ownedTotal = FB.Inventory:Where(id) end
		return ownedPlaces, ownedTotal
	end
	ctx.week() -- wie bisher immer berechnet

	local items = {}
	function ctx.add(item) items[#items + 1] = item end
	for _, line in ipairs(opt.lines) do
		local make = line.on and producers[line.key]
		if make then
			local value = make(ctx)
			if value then ctx.add({ key = line.key, label = FB.TOOLTIP_LABELS[line.key], value = value }) end
		end
	end
	if #items == 0 then return rows end

	local lc = labelColorCode()
	if opt.compact then
		local parts = {}
		for _, it in ipairs(items) do
			if not it.sub then parts[#parts + 1] = lc .. it.label .. "|r " .. it.value end
		end
		local head = ""
		if opt.header then head = BRAND .. (stack and (" (Stapel " .. ctx.mult .. ")") or "") .. ": " end
		rows[1] = { head .. table.concat(parts, "  ·  ") }
		return rows
	end
	if opt.header then
		rows[#rows + 1] = { BRAND .. (stack and ("  " .. GREY .. "Stapel (" .. ctx.mult .. ")|r") or "") }
	end
	local divided = false
	for i, it in ipairs(items) do
		if opt.sep and not divided and i > 1 and TRADE_LINES[it.key] then
			rows[#rows + 1] = { DIVIDER }
			divided = true
		end
		rows[#rows + 1] = { (it.sub and SUB_LABEL or lc) .. it.label .. "|r", it.value }
		if it.spark then rows[#rows + 1] = { spark = it.spark } end
	end
	return rows
end

---------------------------------------------------------------------------
-- Kleines Balkendiagramm (Trend) direkt im Tooltip
---------------------------------------------------------------------------
local SPARK_W, SPARK_H = 140, 22
local sparkFrames = {}

local function sparkFor(tooltip)
	local f = sparkFrames[tooltip]
	if f then return f end
	f = CreateFrame("Frame", nil, tooltip)
	f:SetSize(SPARK_W, SPARK_H)
	f.bars = {}
	local function clear()
		f:Hide()
		if f.widened and tooltip.SetMinimumWidth then
			tooltip:SetMinimumWidth(0)
			f.widened = nil
		end
	end
	tooltip:HookScript("OnHide", clear)
	pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", clear)
	sparkFrames[tooltip] = f
	return f
end

function Tip.AddSpark(tooltip, values)
	-- manche Tooltips (eingebettete, geschützte) vertragen GetName nicht („bad self“): dann ohne Diagramm
	local okName, tipName = pcall(tooltip.GetName, tooltip)
	if not okName or type(tipName) ~= "string" then return end
	-- zwei leere Zeilen als Platz, das Diagramm liegt über der ersten
	tooltip:AddLine(" ")
	tooltip:AddLine(" ")
	local anchor = _G[tipName .. "TextLeft" .. (tooltip:NumLines() - 1)]
	if not anchor then return end
	local f = sparkFor(tooltip)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", anchor, "TOPLEFT", 2, -2)
	local low, high, start
	for i = 1, #values do
		local v = values[i]
		if v then
			if not low or v < low then low = v end
			if not high or v > high then high = v end
			start = start or v
		end
	end
	if not low then f:Hide() return end
	local range = math.max(high - low, high * 0.02, 1)
	local width = SPARK_W / #values
	for i = 1, #values do
		local bar = f.bars[i]
		if not bar then
			bar = f:CreateTexture(nil, "OVERLAY")
			f.bars[i] = bar
		end
		bar:ClearAllPoints()
		bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", (i - 1) * width + 1, 0)
		local v = values[i]
		if v then
			bar:SetSize(math.max(1, width - 2), 3 + (v - low) / range * (SPARK_H - 3))
			local alpha = i == #values and 1 or 0.7
			if v >= start then bar:SetColorTexture(0.25, 0.81, 0.44, alpha) else bar:SetColorTexture(1, 0.37, 0.29, alpha) end
		else
			-- Tag ohne Daten: flacher grauer Strich
			bar:SetSize(math.max(1, width - 2), 2)
			bar:SetColorTexture(0.4, 0.4, 0.4, 0.5)
		end
		bar:Show()
	end
	for i = #values + 1, #f.bars do f.bars[i]:Hide() end
	if tooltip.SetMinimumWidth and (tooltip:GetWidth() or 0) < SPARK_W + 24 then
		tooltip:SetMinimumWidth(SPARK_W + 24)
		f.widened = true
	end
	f:Show()
end

---------------------------------------------------------------------------
-- In die Tooltips einhängen
---------------------------------------------------------------------------
-- Zähler für den Fehlerbericht: Aufrufe, ergänzte Tooltips, Gründe fürs Auslassen
Tip.stat = { calls = 0, added = 0, skip = {} }
local function skipped(reason)
	local st = Tip.stat
	st.skip[reason] = (st.skip[reason] or 0) + 1
	st.last = reason
end

local function stackWanted(opt)
	-- Stapelpreis mit der Taste, die nicht schon zum Einblenden dient
	if opt.when == "shift" then return IsAltKeyDown() end
	return IsShiftKeyDown()
end

local function anyLineOn(opt)
	for _, line in ipairs(opt.lines) do
		if line.on then return true end
	end
	return false
end

-- Das Spiel baut einen Tooltip, über dem die Maus steht, mehrmals pro Sekunde neu (z. B. Taschenplätze).
-- Die Zeilen eines Gegenstands bleiben darum 1 Sekunde gemerkt, statt jedes Mal den Verlauf durchzurechnen (seit 1.12.2).
local cache = { at = -10 }
local function cachedRows(id, stack)
	local now = GetTime()
	if cache.id == id and cache.stack == stack and now - cache.at < 1 then return cache.rows end
	local rows = Tip:Build(id, stack)
	cache.id, cache.stack, cache.at, cache.rows = id, stack, now, rows
	return rows
end
FB:Listen("DATA", function() cache.at = -10 end)

-- nur echte Tooltip-Rahmen (eingebettete/fremde Tabellen ohne AddLine auslassen)
local function isTooltip(tooltip)
	if type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" or type(tooltip.AddDoubleLine) ~= "function" then return false end
	if tooltip.IsForbidden then
		local ok, forbidden = pcall(tooltip.IsForbidden, tooltip)
		if not ok or forbidden then return false end
	end
	return true
end

local function decorate(tooltip, id)
	local st = Tip.stat
	st.calls = st.calls + 1
	if not FB.opt then return skipped("Einstellungen fehlen") end
	if not FB.R then return skipped("noch nicht eingeloggt") end
	if not id then return skipped("kein Gegenstand") end
	local opt = FB.opt.tooltip
	if opt.when == "never" then return skipped("Einstellung: nie") end
	if opt.when == "shift" and not IsShiftKeyDown() then return skipped("Einstellung: nur mit Umschalttaste") end
	if not anyLineOn(opt) then return skipped("alle Zeilen ausgeschaltet") end
	if opt.onlyTracked and not (FB:FindAnalyse(id) or FB.Trades:Has(id)) then return skipped("nur Gegenstände der Liste") end
	local rows = cachedRows(id, opt.stack and stackWanted(opt) or false)
	if #rows == 0 then return skipped("keine Daten zum Gegenstand") end
	tooltip:AddLine(" ")
	for _, row in ipairs(rows) do
		if row.spark then
			Tip.AddSpark(tooltip, row.spark)
		elseif row[2] then
			tooltip:AddDoubleLine(row[1], row[2], 1, 1, 1, 1, 1, 1)
		else
			tooltip:AddLine(row[1], 1, 1, 1, true)
		end
	end
	tooltip:Show()
	st.added = st.added + 1
	st.last = "ergänzt"
end

local function idOf(tooltip, data)
	if data and data.id then return data.id end
	if not tooltip.GetItem then return nil end
	local _, link = tooltip:GetItem()
	local id = link and link:match("item:(%d+)")
	return id and tonumber(id)
end

local modern = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
if modern then
	Tip.stat.hook = "TooltipDataProcessor"
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not isTooltip(tooltip) then return end
		FB.Call("Tooltip", decorate, tooltip, idOf(tooltip, data))
	end)
else
	Tip.stat.hook = "OnTooltipSetItem"
	for _, frameName in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
		local frame = _G[frameName]
		if frame and frame.HookScript then
			frame:HookScript("OnTooltipSetItem", function(self) FB.Call("Tooltip", decorate, self, idOf(self)) end)
		end
	end
end

-- Umschalttaste gedrückt/losgelassen: offenen Tooltip neu aufbauen (Stapelpreis, „nur mit Umschalttaste“).
-- Seit 1.12.2 nur bei Gegenstands-Tooltips und nie im Kampf: ein Neuaufbau aus dem Addon heraus läuft „verunreinigt“
-- (Taint); bei Zauber-/Einheiten-Tooltips stolpert das Spiel dann über geschützte Werte („secret boolean“).
FB:On("MODIFIER_STATE_CHANGED", function(key)
	local opt = FB.opt and FB.opt.tooltip
	if not opt or opt.when == "never" then return end
	if not (opt.when == "shift" or opt.stack) then return end
	if type(key) == "string" and not (key:find("SHIFT") or key:find("ALT")) then return end
	if InCombatLockdown and InCombatLockdown() then return end
	local tip = GameTooltip
	if not (tip and tip:IsShown() and tip.RefreshData and tip.GetItem) then return end
	if tip.IsForbidden and tip:IsForbidden() then return end
	local ok, _, link = pcall(tip.GetItem, tip)
	if not ok or type(link) ~= "string" then return end
	cache.at = -10
	pcall(tip.RefreshData, tip)
end)
