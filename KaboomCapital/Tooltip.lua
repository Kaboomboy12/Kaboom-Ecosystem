local FB = ScalableLoot
local H = FB.History
local T = {}
FB.Tooltip = T
local function labelRGB()
local key = FB.opt.tooltip.labelColor
for _, lc in ipairs(FB.LABEL_COLORS or {}) do
if lc.key == key then return lc.rgb end
end
return { 0.64, 0.67, 0.73 }
end
local function moneyText(v)
if not v then return nil end
if FB.opt.tooltip.coins then return FB.MoneyColored(v) end
return FB.MoneyPlain(v)
end
local function tracked(id)
return FB:FindAnalyse(id) or FB.Trades:Has(id)
end
function T:Build(id, stack)
local o = FB.opt.tooltip
local out = {}
if not (FB.R and id) then return out end
local mult = 1
if stack then mult = math.max(1, FB.MaxStack(id) or 1) end
-- Preis aus dem gewählten Auktionshaus; hat es keinen, das andere nehmen,
-- damit der Tooltip nicht leer bleibt, nur weil zuletzt das neutrale AH offen war.
local house = H.house or "faction"
local other = house == "neutral" and "faction" or "neutral"
local price, priceAt, priceQ = H:Price(id, house)
local p2 = H:Price(id, other)
if not price and p2 then
house, other = other, house
price, priceAt, priceQ = H:Price(id, house)
p2 = H:Price(id, other)
end
local function short(h) return h == "neutral" and "Neutral" or (select(2, UnitFactionGroup("player")) or "Fraktion") end
local I = FB.Inventory
local s7 = H:Stats(id, 168, house)
local s30
local entry = FB:FindAnalyse(id)
local trades
local values = {}
local function m(v) return v and moneyText(v * mult) or nil end
local function q(v) return v and (FB.Num(v * mult) .. " St.") or nil end
for _, l in ipairs(o.lines) do
if l.on then
local k, v = l.key, nil
if k == "kurs" then
if price then
v = m(price) .. (p2 and (" |cff9d9d9d" .. short(house) .. "|r   " .. m(p2) .. " |cff9d9d9d" .. short(other) .. "|r") or "")
end
elseif k == "avg7" then
v = m(s7.avg)
elseif k == "avg30" then
s30 = s30 or H:Stats(id, 720, house)
v = m(s30.avg)
elseif k == "range7" then
if s7.low and s7.high then v = m(s7.low) .. " / " .. m(s7.high) end
elseif k == "stock" then
if priceQ then
local _, qs = H:Daily(id, 7, house)
local sum, n = 0, 0
for _, x in pairs(qs) do if type(x) == "number" then sum, n = sum + x, n + 1 end end
v = FB.Num(priceQ) .. " St." .. (n > 1 and ("  |cff9d9d9dØ " .. FB.Num(sum / n) .. "|r") or "")
end
elseif k == "cheap" then
local p = H:Profile(id, house)
v = p.cheap and p.cheap.label or nil
elseif k == "age" then
v = priceAt and FB.Ago(time() - priceAt) or nil
elseif k == "wish" then
v = entry and (entry.wish or 0) > 0 and m(entry.wish) or nil
elseif k == "vendor" then
local sell = select(11, FB.GetItemInfo(id))
v = (sell and sell > 0) and m(sell) or nil
elseif k == "overvendor" then
local sell = select(11, FB.GetItemInfo(id))
if price and sell and sell > 0 then
local d = price * 0.95 - sell
v = (d >= 0 and "|cff40ff40+" or "|cffff6060-") .. FB.MoneyPlain(math.abs(d * mult)) .. "|r" .. (d >= 0 and "  |cff9d9d9dlieber ins AH|r" or "  |cff9d9d9dlieber zum Händler|r")
end
elseif k == "trend" then
local days = H:Daily(id, 14, house)
local first, last, cnt = nil, nil, 0
for i = 1, 14 do if days[i] then first = first or days[i] last = days[i] cnt = cnt + 1 end end
if cnt >= 2 and first > 0 then
local pc = (last - first) / first * 100
local col = math.abs(pc) < 0.05 and "|cff9d9d9d" or (pc > 0 and "|cff40ff40" or "|cffff6060")
values[#values + 1] = { key = k, label = FB.TOOLTIP_LABELS[k], value = col .. FB.Pct(pc) .. "|r", spark = days }
end
elseif k == "inv" then
local where, total = I:Where(id)
if total > 0 then
values[#values + 1] = { key = k, label = FB.TOOLTIP_LABELS[k], value = FB.Num(total) .. " St." }
for _, b in ipairs(where) do
local parts = {}
if b.bags > 0 then parts[#parts + 1] = "Taschen " .. FB.Num(b.bags) end
if b.bank > 0 then parts[#parts + 1] = "Bank " .. FB.Num(b.bank) end
if b.mail > 0 then parts[#parts + 1] = "Post " .. FB.Num(b.mail) end
if b.ah > 0 then parts[#parts + 1] = "AH " .. FB.Num(b.ah) end
values[#values + 1] = { key = k, label = "   " .. I.CharColored(b.key), value = "|cffd0d0d0" .. table.concat(parts, " · ") .. "|r", sub = true }
end
end
elseif k == "worth" then
local _, total = I:Where(id)
if total > 0 and price then v = FB.Num(total) .. " St. = " .. moneyText(price * total) end
elseif k == "breakeven" then
local c = FB.Trades:Cost(id)
if c then
local _, total = I:Where(id)
local cover = math.min(c.held, total or 0)
local note = ""
if (total or 0) > 0 and cover < total then
note = "  |cff9d9d9d(" .. FB.Num(cover) .. " von " .. FB.Num(total) .. " gekauft)|r"
end
values[#values + 1] = { key = k, label = FB.TOOLTIP_LABELS[k], value = m(c.avg) .. (stack and "" or " |cff9d9d9dpro Stück|r") .. note }
local be = c.avg / 0.95
local col = ""
if price then col = price >= be and "|cff40ff40" or "|cffff6060" end
local vs = ""
if price then
local d = (price - be) / be * 100
vs = "  |cff9d9d9dAH " .. (d >= 0 and "+" or "") .. string.format("%.0f", d) .. " %|r"
end
values[#values + 1] = { key = k, label = "Gewinnschwelle", value = col .. moneyText(be * mult) .. (col ~= "" and "|r" or "") .. vs }
end
elseif k == "usedin" then
local list = I:UsedIn(id)
if list and #list > 0 then
values[#values + 1] = { key = k, label = FB.TOOLTIP_LABELS[k], value = #list .. (#list == 1 and " Rezept" or " Rezepte") }
for i, r in ipairs(list) do
if i > 4 then
values[#values + 1] = { key = k, label = "   |cff9d9d9d... und " .. (#list - 4) .. " weitere|r", value = "", sub = true }
break
end
values[#values + 1] = { key = k, label = "   " .. r.n, value = "|cff9d9d9d" .. (r.p or "") .. "|r", sub = true }
end
end
elseif k == "tags" then
local t = entry and FB:TagText(entry, ", ")
v = (t and t ~= "") and t or nil
else
trades = trades or FB.Trades:Summary(id)
if k == "ekavg" then v = m(trades.buyAvg)
elseif k == "vkavg" then v = m(trades.sellAvg)
elseif k == "ekqty" then
if trades.buyQ > 0 then v = FB.Num(trades.buyQ) .. " St. für " .. moneyText(trades.buyM) end
elseif k == "vkqty" then
if trades.sellQ > 0 then v = FB.Num(trades.sellQ) .. " St. für " .. moneyText(trades.sellM) end
elseif k == "profit" then
if trades.profit then
local val = trades.profit * mult
v = (val >= 0 and "|cff40ff40+" or "|cffff6060-") .. FB.MoneyPlain(math.abs(val)) .. "|r"
end
end
end
if v then values[#values + 1] = { key = k, label = FB.TOOLTIP_LABELS[k], value = v } end
end
end
if #values == 0 then return out end
local rgb = labelRGB()
local lc = string.format("|cff%02x%02x%02x", math.floor(rgb[1] * 255), math.floor(rgb[2] * 255), math.floor(rgb[3] * 255))
if o.compact then
local parts = {}
for _, x in ipairs(values) do if not x.sub then parts[#parts + 1] = lc .. x.label .. "|r " .. x.value end end
local head = o.header and ("|cffffd100Kaboom Capital|r" .. (stack and (" (Stapel " .. mult .. ")") or "") .. ": ") or ""
out[1] = { head .. table.concat(parts, "  ·  ") }
return out
end
if o.header then
out[#out + 1] = { "|cffffd100Kaboom Capital|r" .. (stack and ("  |cff9d9d9dStapel (" .. mult .. ")|r") or "") }
end
local tradeKeys = { ekavg = true, vkavg = true, ekqty = true, vkqty = true, profit = true }
local sepDone = false
for i, x in ipairs(values) do
if o.sep and not sepDone and tradeKeys[x.key] and i > 1 then
out[#out + 1] = { "|cff3a4560- - - - - - - - - -|r" }
sepDone = true
end
if x.sub then
out[#out + 1] = { "|cffbfbfbf" .. x.label .. "|r", x.value }
else
out[#out + 1] = { lc .. x.label .. "|r", x.value }
end
if x.spark then out[#out + 1] = { spark = x.spark } end
end
return out
end
FB.TOOLTIP_LABELS = {
vendor = "Händler", overvendor = "AH statt Händler", trend = "Trend 14 Tage", inv = "Dein Bestand",
worth = "Wert", breakeven = "Deine Kosten", usedin = "Verwendet in",
kurs = "Kurs jetzt", avg7 = "Ø 7 Tage", avg30 = "Ø 30 Tage", range7 = "Tief / Hoch 7 Tage",
stock = "Bestand", cheap = "Billigste Zeit", age = "Stand", wish = "Preiswarnung",
tags = "Tags", ekavg = "Ø Einkauf", vkavg = "Ø Verkauf", ekqty = "Eingekauft", vkqty = "Verkauft",
profit = "Gewinn je Stück",
}
local function stackKeyDown(o)
if o.when == "shift" then return IsAltKeyDown() end
return IsShiftKeyDown()
end
-- Zähler für den Fehlerbericht: wie oft wurde der Tooltip gefragt, wie oft ergänzt, warum nicht
T.stat = { calls = 0, added = 0, skip = {} }
local function skip(why)
T.stat.skip[why] = (T.stat.skip[why] or 0) + 1
T.stat.last = why
end
local function addTo(tooltip, id)
local st = T.stat
st.calls = st.calls + 1
if not FB.opt then return skip("Einstellungen fehlen") end
if not FB.R then return skip("noch nicht eingeloggt") end
if not id then return skip("kein Gegenstand") end
local o = FB.opt.tooltip
if o.when == "never" then return skip("Einstellung: nie") end
if o.when == "shift" and not IsShiftKeyDown() then return skip("Einstellung: nur mit Umschalttaste") end
local anyOn = false
for _, l in ipairs(o.lines) do if l.on then anyOn = true break end end
if not anyOn then return skip("alle Zeilen ausgeschaltet") end
if o.onlyTracked and not tracked(id) then return skip("nur Gegenstände der Liste") end
local lines = T:Build(id, o.stack and stackKeyDown(o))
if #lines == 0 then return skip("keine Daten zum Gegenstand") end
tooltip:AddLine(" ")
for _, l in ipairs(lines) do
if l.spark then
T.AddSpark(tooltip, l.spark)
elseif l[2] then
tooltip:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 1, 1)
else
tooltip:AddLine(l[1], 1, 1, 1, true)
end
end
tooltip:Show()
st.added = st.added + 1
st.last = "ergänzt"
end
local sparks = {}
local SPARK_W, SPARK_H = 140, 22
function T.AddSpark(tooltip, vals)
local name = tooltip.GetName and tooltip:GetName()
if not name then return end
tooltip:AddLine(" ")
tooltip:AddLine(" ")
local n = tooltip:NumLines()
local anchor = _G[name .. "TextLeft" .. (n - 1)]
if not anchor then return end
local sp = sparks[tooltip]
if not sp then
sp = CreateFrame("Frame", nil, tooltip)
sp:SetSize(SPARK_W, SPARK_H)
sp.bars = {}
sparks[tooltip] = sp
local function reset()
sp:Hide()
if sp.widened and tooltip.SetMinimumWidth then tooltip:SetMinimumWidth(0) sp.widened = nil end
end
tooltip:HookScript("OnHide", reset)
pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", reset)
end
sp:ClearAllPoints()
sp:SetPoint("TOPLEFT", anchor, "TOPLEFT", 2, -2)
local lo, hi, first, last
for i = 1, #vals do
local v = vals[i]
if v then
lo = (not lo or v < lo) and v or lo
hi = (not hi or v > hi) and v or hi
first = first or v
last = v
end
end
if not lo then sp:Hide() return end
local span = math.max(hi - lo, hi * 0.02, 1)
local bw = SPARK_W / #vals
for i = 1, #vals do
local b = sp.bars[i]
if not b then
b = sp:CreateTexture(nil, "OVERLAY")
sp.bars[i] = b
end
b:ClearAllPoints()
local v = vals[i]
if v then
local h = 3 + (v - lo) / span * (SPARK_H - 3)
b:SetPoint("BOTTOMLEFT", sp, "BOTTOMLEFT", (i - 1) * bw + 1, 0)
b:SetSize(math.max(1, bw - 2), h)
local up = v >= first
b:SetColorTexture(up and 0.25 or 1, up and 0.81 or 0.37, up and 0.44 or 0.29, i == #vals and 1 or 0.7)
else
b:SetPoint("BOTTOMLEFT", sp, "BOTTOMLEFT", (i - 1) * bw + 1, 0)
b:SetSize(math.max(1, bw - 2), 2)
b:SetColorTexture(0.4, 0.4, 0.4, 0.5)
end
b:Show()
end
for i = #vals + 1, #sp.bars do sp.bars[i]:Hide() end
if tooltip.SetMinimumWidth and (tooltip:GetWidth() or 0) < SPARK_W + 24 then tooltip:SetMinimumWidth(SPARK_W + 24) sp.widened = true end
sp:Show()
end
local function itemIDFrom(tooltip, data)
if data and data.id then return data.id end
if tooltip.GetItem then
local _, link = tooltip:GetItem()
return link and tonumber(link:match("item:(%d+)"))
end
return nil
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
T.stat.hook = "TooltipDataProcessor"
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
if tooltip.IsForbidden and tooltip:IsForbidden() then return end
FB.Call("Tooltip", addTo, tooltip, itemIDFrom(tooltip, data))
end)
else
T.stat.hook = "OnTooltipSetItem"
for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
local tip = _G[name]
if tip and tip.HookScript then
tip:HookScript("OnTooltipSetItem", function(self)
FB.Call("Tooltip", addTo, self, itemIDFrom(self))
end)
end
end
end
FB:On("MODIFIER_STATE_CHANGED", function()
if not (FB.opt and FB.opt.tooltip and FB.opt.tooltip.when ~= "never") then return end
local tip = GameTooltip
if tip and tip:IsShown() and tip.RefreshData then pcall(tip.RefreshData, tip) end
end)
