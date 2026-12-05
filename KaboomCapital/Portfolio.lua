local FB = ScalableLoot
local W = FB.W
local C = W.C
local H = FB.History
local I = FB.Inventory
local Label = W.Label
local P = { range = 2, sort = "value", desc = true, dirty = true }
FB.PortfolioUI = P
local DAYS = 30
local ROW_H = 24
local COLS = {
{ key = "chg", label = "7 Tage", w = 52, x = 0 },
{ key = "gv", label = "G/V", w = 66, x = -56 },
{ key = "value", label = "Wert", w = 70, x = -126 },
{ key = "price", label = "Preis", w = 76, x = -200 },
{ key = "cost", label = "Einkauf", w = 70, x = -280 },
{ key = "buyAvg", label = "Ø Kauf", w = 76, x = -354 },
{ key = "n", label = "Stück", w = 44, x = -434 },
}
local NAME_RIGHT = -482
local SEG_COLORS = {
{ 0.33, 0.56, 0.98 }, { 0.18, 0.78, 0.70 }, { 0.62, 0.46, 0.96 }, { 0.98, 0.52, 0.38 },
{ 0.94, 0.38, 0.62 }, { 0.42, 0.80, 0.42 }, { 0.30, 0.74, 0.96 }, { 0.80, 0.56, 0.92 },
{ 0.96, 0.66, 0.30 }, { 0.48, 0.62, 0.80 },
}
local GOLD_COLOR = { 0.98, 0.78, 0.22 }
local NOTAG_COLOR = { 0.46, 0.50, 0.57 }
local function priceText(v)
if not v then return "-" end
if v >= 10000 then
local g, s = FB.SplitMoney(v)
return FB.Num(g) .. "g " .. s .. "s"
end
return FB.MoneyPlain(v)
end
local function gold(v)
if not v then return "-" end
if math.abs(v) < 10000 then return FB.MoneyPlain(v) end
return FB.Num(v / 10000) .. "g"
end
local function pctText(p)
if not p then return "|cff9d9d9d-|r" end
local col = math.abs(p) < 0.05 and "|cff9d9d9d" or (p > 0 and "|cff40ff40" or "|cffff6060")
return col .. FB.Pct(p) .. "|r"
end
local function selectItem(id)
local A = FB.AnalyseUI
if A and A.Select then A.Select(id) end
end
local function itemTooltip(owner, it)
GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
GameTooltip:SetItemByID(it.id)
GameTooltip:AddLine(" ")
GameTooltip:AddLine("Dein Bestand", 1, 0.82, 0)
local keys = {}
for k in pairs(it.by) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do
local b = it.by[k]
local parts = {}
if b.bags > 0 then parts[#parts + 1] = "Taschen " .. FB.Num(b.bags) end
if b.bank > 0 then parts[#parts + 1] = "Bank " .. FB.Num(b.bank) end
if b.ah > 0 then parts[#parts + 1] = "AH " .. FB.Num(b.ah) end
if (b.mail or 0) > 0 then parts[#parts + 1] = "Post " .. FB.Num(b.mail) end
GameTooltip:AddDoubleLine(I.CharColored(k), table.concat(parts, " · "), 0.8, 0.8, 0.8, 1, 1, 1)
end
if it.share then GameTooltip:AddDoubleLine("Anteil am Gesamtwert", (string.format("%.1f", it.share):gsub("%.", ",")) .. " %", 0.8, 0.8, 0.8, 1, 1, 1) end
if it.price then
local age = it.priceAt and FB.Ago(time() - it.priceAt) or "?"
GameTooltip:AddDoubleLine("Preis (niedrigster, Horde-AH)", priceText(it.price) .. " |cff9d9d9d" .. age .. "|r", 0.8, 0.8, 0.8, 1, 1, 1)
end
if it.buyAvg then
GameTooltip:AddDoubleLine("Ø Kauf (gleitender Durchschnitt)", FB.MoneyPlain(it.buyAvg) .. (it.bought and (" |cff9d9d9d" .. FB.Num(it.bought) .. " gekauft|r") or ""), 0.8, 0.8, 0.8, 1, 1, 1)
if it.price then
local gv = it.value - it.cost
local r, g = gv >= 0 and 0.25 or 1, gv >= 0 and 1 or 0.38
GameTooltip:AddDoubleLine("Einkaufswert (" .. FB.Num(it.n) .. " × Ø Kauf)", FB.MoneyPlain(it.cost), 0.8, 0.8, 0.8, 1, 1, 1)
GameTooltip:AddDoubleLine("Wert jetzt", FB.MoneyPlain(it.value), 0.8, 0.8, 0.8, 1, 1, 1)
GameTooltip:AddDoubleLine("Gewinn/Verlust", (gv >= 0 and "+" or "-") .. FB.MoneyPlain(math.abs(gv)) .. (it.gain and string.format(" (%+.0f %%)", it.gain) or ""), 0.8, 0.8, 0.8, r, g, 0.38)
end
end
GameTooltip:AddLine("Klick: Verlauf · Rechtsklick: Im AH kaufen", 0.5, 0.8, 1)
GameTooltip:Show()
end
local function makeRow(parent)
local r = CreateFrame("Button", nil, parent)
r.bg = W.Fill(r, C.rowAlt)
local hl = r:CreateTexture(nil, "HIGHLIGHT")
hl:SetAllPoints()
hl:SetColorTexture(1, 1, 1, 0.06)
r.icon = r:CreateTexture(nil, "ARTWORK")
r.icon:SetSize(18, 18)
r.icon:SetPoint("LEFT", 4, 0)
r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
r.name = Label(r, "", "GameFontHighlightSmall")
r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
r.name:SetPoint("RIGHT", NAME_RIGHT + 4, 0)
r.name:SetWordWrap(false)
r.cols = {}
for _, c in ipairs(COLS) do
local l = Label(r, "", "GameFontHighlightSmall", "RIGHT")
l:SetPoint("RIGHT", c.x - 4, 0)
l:SetWidth(c.w)
r.cols[c.key] = l
end
r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
r:SetScript("OnClick", function(self, button)
local it = self.item
if not it then return end
if button == "LeftButton" and FB:ShiftItem(it.id) then return end
if button == "RightButton" then
local A = FB.AnalyseUI
if A and A.ItemMenu then A.ItemMenu(self, it.id) end
else
selectItem(it.id)
end
end)
r:SetScript("OnEnter", function(self) if self.item then itemTooltip(self, self.item) end end)
r:SetScript("OnLeave", function() GameTooltip:Hide() end)
return r
end
local function fillRow(r, it, idx)
r.bg:SetColorTexture(unpack(idx % 2 == 0 and C.rowAlt or { 0, 0, 0, 0 }))
r.icon:SetTexture(FB.ItemIcon(it.id) or W.QUESTION)
local name = it.name
if name:find("^item:") then name = FB.ItemName(it.id) or name end
r.name:SetText(name)
r.cols.n:SetText(FB.Num(it.n))
r.cols.price:SetText(it.price and priceText(it.price) or "|cff9d9d9dkein Preis|r")
r.cols.value:SetText(it.price and gold(it.value) or "-")
local dash = "|cff9d9d9d–|r"
r.cols.buyAvg:SetText(it.buyAvg and priceText(it.buyAvg) or dash)
r.cols.cost:SetText(it.cost and gold(it.cost) or dash)
if it.gv then
r.cols.gv:SetText((it.gv >= 0 and "|cff40ff40+" or "|cffff6060-") .. gold(math.abs(it.gv)) .. "|r")
else
r.cols.gv:SetText(dash)
end
r.cols.chg:SetText(pctText(it.chg))
end
local function statCell(parent)
local f = CreateFrame("Frame", nil, parent)
f.label = Label(f, "", "GameFontDisableSmall")
f.label:SetPoint("TOPLEFT", 8, -5)
f.label:SetPoint("RIGHT", -4, 0)
f.label:SetWordWrap(false)
f.value = Label(f, "", "GameFontHighlight")
f.value:SetPoint("BOTTOMLEFT", 8, 5)
f.value:SetPoint("RIGHT", -4, 0)
f.value:SetWordWrap(false)
return f
end
local RING_TEX = "Interface\\AddOns\\KaboomCapital\\Media\\ring"
local HALF_TEX = "Interface\\AddOns\\KaboomCapital\\Media\\half"
local DONUT = 200
local D_OUT = DONUT / 2 * 0.992
local D_IN = DONUT / 2 * 0.695
local function segTip(owner, seg, total, below, tries)
local missing = false
GameTooltip:SetOwner(owner, below and "ANCHOR_NONE" or "ANCHOR_LEFT")
if below then
GameTooltip:ClearAllPoints()
GameTooltip:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -6)
end
local c = seg.color
GameTooltip:AddLine(seg.name, c[1], c[2], c[3])
GameTooltip:AddDoubleLine("Wert", FB.Money(seg.v), 0.8, 0.8, 0.8, 1, 1, 1)
local pc = total > 0 and seg.v / total * 100 or 0
GameTooltip:AddDoubleLine("Anteil am Vermögen", (string.format("%.1f", pc):gsub("%.", ",")) .. " %", 0.8, 0.8, 0.8, 1, 1, 1)
GameTooltip:AddLine(" ")
if seg.gold then
local keys = {}
for k in pairs(seg.by) do keys[#keys + 1] = k end
table.sort(keys, function(a, b) return seg.by[a] > seg.by[b] end)
for _, k in ipairs(keys) do
GameTooltip:AddDoubleLine(I.CharColored(k), FB.MoneyPlain(seg.by[k]), 0.8, 0.8, 0.8, 1, 1, 1)
end
GameTooltip:AddLine("Gold der Charaktere beim letzten Einloggen, Kriegsmeutenbank beim letzten Bankbesuch.", 0.6, 0.6, 0.6, true)
else
table.sort(seg.items, function(a, b) return a.value > b.value end)
for i, it in ipairs(seg.items) do
if i > 15 then
GameTooltip:AddLine("+ " .. (#seg.items - 15) .. " weitere", 0.6, 0.6, 0.6)
break
end
if not it.name or it.name:find("^item:") then
local n = FB.ItemName(it.id)
if n then it.name = n else FB.RequestItem(it.id) missing = true end
end
local ipc = seg.v > 0 and it.value / seg.v * 100 or 0
GameTooltip:AddDoubleLine((it.name or ("item:" .. it.id)) .. " |cff9d9d9d×" .. FB.Num(it.n) .. "|r",
gold(it.value) .. "  |cff9d9d9d" .. string.format("%.0f", ipc) .. " %|r", 1, 1, 1, 1, 1, 1)
end
if seg.multi then GameTooltip:AddLine("Gegenstände mit mehreren Tags zählen beim ersten Tag.", 0.6, 0.6, 0.6, true) end
if seg.misc then GameTooltip:AddLine("Alles, was nicht auf deiner Liste steht, mit Preis aus dem Komplettscan (höchstens 14 Tage alt). Ausrüstung und Waffen zählen nicht mit.", 0.6, 0.6, 0.6, true) end
end
GameTooltip:Show()
tries = tries or 0
if missing and tries < 4 then
C_Timer.After(0.4, function()
if GameTooltip:IsShown() and GameTooltip:GetOwner() == owner then segTip(owner, seg, total, below, tries + 1) end
end)
end
end
-- Winkel: Start oben, im Uhrzeigersinn; fr = Anteil 0..1
local function angleOf(fr) return math.pi / 2 - fr * 2 * math.pi end
local function buildDonut(parent)
local f = CreateFrame("Frame", nil, parent)
f:SetSize(DONUT, DONUT)
local useMask = f.CreateMaskTexture ~= nil
f.pieces, f.seps, f.rays = {}, {}, {}
local function piece(i)
local p = f.pieces[i]
if p then return p end
local t = f:CreateTexture(nil, "ARTWORK")
t:SetTexture(RING_TEX, "CLAMP", "CLAMP")
t:SetAllPoints()
local m1 = f:CreateMaskTexture()
m1:SetTexture(HALF_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
m1:SetAllPoints()
local m2 = f:CreateMaskTexture()
m2:SetTexture(HALF_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
m2:SetAllPoints()
t:AddMaskTexture(m1)
t:AddMaskTexture(m2)
p = { t = t, m1 = m1, m2 = m2 }
f.pieces[i] = p
return p
end
local function sep(i)
local l = f.seps[i]
if l then return l end
l = f:CreateLine(nil, "OVERLAY")
l:SetTexture(W.LINE_TEX)
l:SetThickness(3)
f.seps[i] = l
return l
end
local base = f:CreateTexture(nil, "BACKGROUND")
base:SetTexture(RING_TEX)
base:SetAllPoints()
base:SetVertexColor(C.gap[1], C.gap[2], C.gap[3], 0.5)
local RAYS = 480
local function buildRays()
for i = 1, RAYS do
local l = f:CreateLine(nil, "ARTWORK")
l:SetTexture(W.LINE_TEX)
l:SetThickness(3)
local a = angleOf((i - 0.5) / RAYS)
local cs, sn = math.cos(a), math.sin(a)
l:SetStartPoint("CENTER", f, D_IN * cs, D_IN * sn)
l:SetEndPoint("CENTER", f, D_OUT * cs, D_OUT * sn)
f.rays[i] = l
end
end
if not useMask then buildRays() end
f.big = Label(f, "", _G.GameFontHighlightHuge and "GameFontHighlightHuge" or "GameFontHighlightLarge", "CENTER")
f.big:SetPoint("CENTER", 0, 6)
f.sub = Label(f, "", "GameFontHighlightSmall", "CENTER")
f.sub:SetPoint("TOP", f.big, "BOTTOM", 0, -4)
local cap = Label(f, "Gesamtvermögen", "GameFontDisableSmall", "CENTER")
cap:SetPoint("BOTTOM", f.big, "TOP", 0, 4)
function f:Paint(hot)
local segs = self.segs or {}
if useMask then
for _, p in ipairs(self.pieces) do
local s = p.k and segs[p.k]
if s then
p.t:SetVertexColor(s.color[1], s.color[2], s.color[3], (hot and hot ~= p.k) and 0.3 or 1)
end
end
else
for _, l in ipairs(self.rays) do
local s = l.k and segs[l.k]
if s then
l:SetVertexColor(s.color[1], s.color[2], s.color[3], (hot and hot ~= l.k) and 0.3 or 1)
else
l:SetVertexColor(0, 0, 0, 0)
end
end
end
end
function f:SetSegments(segs, total)
self.segs, self.total = segs, total
local bounds, acc = {}, 0
for k, s in ipairs(segs) do
acc = acc + (total > 0 and s.v / total or 0)
bounds[k] = acc
end
self.bounds = bounds
for _, p in ipairs(self.pieces) do p.t:Hide() p.k = nil end
for _, l in ipairs(self.seps) do l:Hide() end
local np, ns = 0, 0
local from = 0
for k, s in ipairs(segs) do
local to = bounds[k]
if total > 0 and to - from > 0.0005 then
if useMask then
local a = from
while a < to - 1e-6 do
local b = math.min(to, a + 0.5)
np = np + 1
local p = piece(np)
p.k = k
-- Bereich in Mathe-Winkeln: angleOf(b) .. angleOf(a)
p.m1:SetRotation(angleOf(b) + math.pi / 2)
p.m2:SetRotation(angleOf(a) - math.pi / 2)
p.t:Show()
a = b
end
end
if #segs > 1 then
ns = ns + 1
local l = sep(ns)
local ang = angleOf(from)
local cs, sn = math.cos(ang), math.sin(ang)
l:SetStartPoint("CENTER", self, (D_IN - 1) * cs, (D_IN - 1) * sn)
l:SetEndPoint("CENTER", self, (D_OUT + 1) * cs, (D_OUT + 1) * sn)
l:SetVertexColor(0.04, 0.04, 0.05, 1)
l:Show()
end
end
from = to
end
if not useMask then
for i, l in ipairs(self.rays) do
local fr = (i - 0.5) / RAYS
l.k = nil
if total > 0 then
for k = 1, #segs do
if fr <= bounds[k] + 1e-9 then l.k = k break end
end
end
end
end
self.hot = nil
self:Paint()
end
function f:SegAt(fr)
for k = 1, #(self.bounds or {}) do
if fr <= self.bounds[k] + 1e-9 then return k end
end
end
f:EnableMouse(true)
f:SetScript("OnUpdate", FB.SafeUpdate("Portfolio (Maus)", function(self)
if not self:IsMouseOver() then
if self.hot then
self.hot = nil
self:Paint()
GameTooltip:Hide()
end
return
end
local x, y = GetCursorPosition()
local sc = self:GetEffectiveScale()
local cx, cy = self:GetCenter()
x, y = x / sc - (cx or 0), y / sc - (cy or 0)
local dist = math.sqrt(x * x + y * y)
local k
if dist >= D_IN - 3 and dist <= D_OUT + 4 and (self.total or 0) > 0 then
local fr = ((math.pi / 2 - math.atan2(y, x)) / (2 * math.pi)) % 1
k = self:SegAt(fr)
end
if k ~= self.hot then
self.hot = k
self:Paint(k)
if k then segTip(self, self.segs[k], self.total, true) else GameTooltip:Hide() end
end
end))
f:SetScript("OnLeave", function(self)
self.hot = nil
self:Paint()
GameTooltip:Hide()
end)
return f
end
local function legendRow(parent)
local r = CreateFrame("Frame", nil, parent)
r:SetHeight(20)
r.sw = r:CreateTexture(nil, "ARTWORK")
r.sw:SetSize(10, 10)
r.sw:SetPoint("LEFT", 0, 0)
r.name = Label(r, "", "GameFontHighlightSmall")
r.name:SetPoint("LEFT", r.sw, "RIGHT", 6, 0)
r.name:SetPoint("RIGHT", -104, 0)
r.name:SetWordWrap(false)
r.value = Label(r, "", "GameFontHighlightSmall", "RIGHT")
r.value:SetPoint("RIGHT", 0, 0)
r:EnableMouse(true)
r:SetScript("OnEnter", function(self)
if not self.k then return end
P.arc.hot = self.k
P.arc:Paint(self.k)
segTip(self, P.arc.segs[self.k], P.arc.total)
end)
r:SetScript("OnLeave", function()
P.arc.hot = nil
P.arc:Paint()
GameTooltip:Hide()
end)
return r
end
local function buildCenter(box)
local f = CreateFrame("Frame", nil, box)
f:SetAllPoints()
P.center = f
P.arc = buildDonut(f)
P.arc:SetPoint("TOPLEFT", 14, -14)
FB.TT.pfArc = P.arc
local title = Label(f, "Portfolio", "GameFontHighlightLarge")
title:SetPoint("TOPLEFT", P.arc, "TOPRIGHT", 22, -6)
P.sub = Label(f, "", "GameFontDisableSmall")
P.sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
P.sub:SetPoint("RIGHT", -12, 0)
P.sub:SetWordWrap(false)
local wl = Label(f, "Portfoliowert", "GameFontDisableSmall")
wl:SetPoint("TOPLEFT", P.sub, "BOTTOMLEFT", 0, -14)
P.worth = Label(f, "", "GameFontHighlight")
P.worth:SetPoint("TOPLEFT", wl, "BOTTOMLEFT", 0, -4)
FB.TT.pfWorth = P.worth
P.badge = Label(f, "", "GameFontHighlightSmall")
P.badge:SetPoint("LEFT", wl, "RIGHT", 10, 0)
P.big, P.bigSub = P.arc.big, P.arc.sub
local stats = CreateFrame("Frame", nil, f)
stats:SetPoint("TOPLEFT", P.arc, "TOPRIGHT", 18, -104)
stats:SetPoint("RIGHT", -10, 0)
stats:SetHeight(38)
W.Fill(stats, C.input)
W.Edge(stats, C.inputEdge)
P.cells = {}
for i, text in ipairs({ "Gewinn/Verlust 7 Tage" }) do
local c = statCell(stats)
c.label:SetText(text)
P.cells[i] = c
end
local function placeCells(self)
local w = self:GetWidth() or 0
if w < 50 then return end
for i, c in ipairs(P.cells) do
c:ClearAllPoints()
c:SetPoint("TOPLEFT", (i - 1) * w / #P.cells, 0)
c:SetSize(w / #P.cells, 38)
end
end
stats:SetScript("OnSizeChanged", placeCells)
stats:HookScript("OnShow", placeCells)
P.cells[1]:SetScript("OnEnter", function(self)
GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
GameTooltip:AddLine("Gewinn/Verlust 7 Tage")
GameTooltip:AddLine("Wert deines heutigen Bestands (plus Gold) jetzt im Vergleich zu den Preisen vor 7 Tagen.", 1, 1, 1, true)
GameTooltip:Show()
end)
for _, c in ipairs(P.cells) do
c:SetScript("OnLeave", function() GameTooltip:Hide() end)
c:EnableMouse(true)
end
local ct = Label(f, "|cff59a3ff--|r Gesamtwert   |cffffd100--|r davon Gold  |cff9d9d9d(?)|r", "GameFontDisableSmall")
ct:SetPoint("TOPLEFT", 12, -232)
P.seg = W.Seg(f, { "24 Std", "7 Tage", "30 Tage" }, function(i)
P.range = i
P.dirty = true
P:Refresh(true)
end, { 56, 60, 64 })
P.seg:SetPoint("TOPRIGHT", -10, -228)
FB.TT.pfSeg = P.seg
P.seg:Select(P.range)
W.Tip(ct, "Was zeigen die zwei Linien?", "|cff59a3ffBlau – Gesamtwert:|r so viel war alles zusammen an dem Tag wert: Gold plus Waren (zu den Preisen von damals).\n\n|cffffd100Gold – davon Gold:|r nur dein Gold auf allen Charakteren.\n\nDer Abstand zwischen den Linien ist der Wert deiner Waren. Kaufst du ein, sinkt die Goldlinie und der Abstand wächst; verkaufst du, steigt sie.\n\nDie Goldlinie gibt es erst ab Kaboom Capital 1.7.0.")
ct:EnableMouse(true)
P.chart = W.Chart(f)
FB.TT.pfChart = P.chart
P.chart:SetPoint("TOPLEFT", 10, -252)
P.chart:SetPoint("RIGHT", -10, 0)
local head = CreateFrame("Frame", nil, f)
head:SetPoint("BOTTOMLEFT", 10, 8 + 5 * ROW_H + 2)
head:SetPoint("RIGHT", -24, 0)
P.chart:SetPoint("BOTTOM", head, "TOP", 0, 12)
head:SetHeight(18)
FB.TT.pfHead = head
P.costSum = Label(f, "", "GameFontDisableSmall", "RIGHT")
P.costSum:SetPoint("BOTTOMRIGHT", head, "TOPRIGHT", 0, 1)
P.costSum:SetPoint("LEFT", head, "LEFT", 0, 0)
P.costSum:SetWordWrap(false)
W.Fill(head, C.head)
local function headBtn(text, key, justify)
local b = CreateFrame("Button", nil, head)
b:SetHeight(18)
b.label = Label(b, text, "GameFontNormalSmall", justify)
b.label:SetAllPoints()
b.key, b.text = key, text
b:SetScript("OnClick", function()
if P.sort == key then P.desc = not P.desc else P.sort, P.desc = key, key ~= "name" end
P:Resort()
end)
return b
end
P.heads = {}
local nb = headBtn("Gegenstand", "name", "LEFT")
nb:SetPoint("LEFT", 28, 0)
nb:SetPoint("RIGHT", NAME_RIGHT, 0)
P.heads[#P.heads + 1] = nb
for _, c in ipairs(COLS) do
local b = headBtn(c.label, c.key, "RIGHT")
b:SetPoint("RIGHT", c.x - 4, 0)
b:SetWidth(c.w)
P.heads[#P.heads + 1] = b
end
P.list = W.List(f, ROW_H, makeRow, fillRow)
P.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
P.list:SetPoint("BOTTOMRIGHT", -6, 8)
P.empty = Label(f, "", "GameFontDisableSmall", "CENTER")
P.empty:SetPoint("TOP", head, "BOTTOM", 0, -24)
P.empty:SetWidth(380)
end
local function barRow(parent)
local r = CreateFrame("Frame", nil, parent)
r:SetHeight(40)
r.name = Label(r, "", "GameFontHighlightSmall")
r.name:SetPoint("TOPLEFT", 0, -2)
r.name:SetPoint("RIGHT", -110, 0)
r.name:SetWordWrap(false)
r.value = Label(r, "", "GameFontHighlightSmall", "RIGHT")
r.value:SetPoint("TOPRIGHT", 0, -2)
r.track = r:CreateTexture(nil, "BORDER")
r.track:SetPoint("BOTTOMLEFT", 0, 4)
r.track:SetPoint("BOTTOMRIGHT", 0, 4)
r.track:SetHeight(5)
r.track:SetColorTexture(unpack(C.input))
r.bar = r:CreateTexture(nil, "ARTWORK")
r.bar:SetPoint("BOTTOMLEFT", 0, 4)
r.bar:SetHeight(5)
r.bar2 = r:CreateTexture(nil, "ARTWORK")
r.bar2:SetPoint("LEFT", r.bar, "RIGHT", 0, 0)
r.bar2:SetHeight(5)
r.split = Label(r, "", "GameFontDisableSmall")
r.split:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
r.split:SetPoint("RIGHT", 0, 0)
r.split:SetWordWrap(false)
r:EnableMouse(true)
r:SetScript("OnEnter", function(self)
if not self.tip then return end
GameTooltip:SetOwner(self, "ANCHOR_LEFT")
for i, line in ipairs(self.tip) do
if i == 1 then GameTooltip:AddLine(line) else GameTooltip:AddLine(line, 1, 1, 1, true) end
end
GameTooltip:Show()
end)
r:SetScript("OnLeave", function() GameTooltip:Hide() end)
return r
end
local function buildRight(box)
local f = CreateFrame("Frame", nil, box)
f:SetAllPoints()
P.right = f
W.Title(f, "Verteilung")
P.stack = CreateFrame("Frame", nil, f)
P.stack:SetPoint("TOPLEFT", 12, -32)
P.stack:SetPoint("RIGHT", -12, 0)
P.stack:SetHeight(12)
FB.TT.pfStack = P.stack
P.stack.bg = P.stack:CreateTexture(nil, "BACKGROUND")
P.stack.bg:SetAllPoints()
P.stack.bg:SetColorTexture(unpack(C.input))
P.stack.parts = {}
P.legend = {}
for i = 1, 10 do
P.legend[i] = legendRow(f)
P.legend[i]:Hide()
end
P.tChar = Label(f, "Nach Charakter", "GameFontNormal")
P.charRows = {}
for i = 1, 8 do P.charRows[i] = barRow(f) end
local nb = CreateFrame("Frame", nil, f)
nb:SetPoint("BOTTOMLEFT", 10, 10)
nb:SetPoint("BOTTOMRIGHT", -10, 10)
nb:SetHeight(78)
W.Fill(nb, C.input)
W.Edge(nb, C.inputEdge)
local note = Label(nb, "Erfasst: Gold und Taschen beim Einloggen, Bank und Post beim Öffnen, eigene Auktionen beim Öffnen des AH. Die Gildenbank zählt nicht. Werte mit dem aktuellen Preis im Fraktions-AH.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 8, -8)
note:SetPoint("BOTTOMRIGHT", -8, 8)
note:SetJustifyV("TOP")
P.note = nb
end
function P:Build(mid, right)
buildCenter(mid)
buildRight(right)
self.built = true
self:SetShown(false)
end
function P:SetShown(on)
if not self.built then return end
self.center:SetShown(on)
self.right:SetShown(on)
end
local function diffAt(vals, back)
local n = #vals
local last = vals[n]
if not last then return nil end
local i = math.max(1, n - back)
local v
for k = i, 1, -1 do if vals[k] then v = vals[k] break end end
if not v then for k = i + 1, n - 1 do if vals[k] then v = vals[k] break end end end
if not v or v <= 0 then return nil end
return last - v, (last - v) / v * 100
end
local function changeAt(vals, back)
local n = #vals
local last = vals[n]
if not last then return nil end
local i = n - back
if i < 1 then return nil end
local v
for k = i, 1, -1 do if vals[k] then v = vals[k] break end end
if not v then for k = i + 1, n - 1 do if vals[k] then v = vals[k] break end end end
if not v or v <= 0 then return nil end
return (last - v) / v * 100
end
local function compute()
local hold = I:Holdings()
local total = hold.total
local cost, costVal = 0, 0
for _, it in ipairs(hold.list) do
it.share = total > 0 and it.value / total * 100 or nil
-- Spalte „Änderung“ folgt dem gewählten Zeitraum (24 Std / 7 Tage / 30 Tage)
local hours = P.range == 1 and 24 or (P.range == 3 and 720 or 168)
it.chg = nil
local s = H:Stats(it.id, hours, "faction")
if s and s.firstP and s.lastP and s.firstP > 0 and s.firstAt ~= s.lastAt then
it.chg = (s.lastP - s.firstP) / s.firstP * 100
elseif FB.AnalyseUI and FB.AnalyseUI.ChangeFor then
it.chg = FB.AnalyseUI.ChangeFor(it.id, hours, 1)
end
if it.cost and it.price then cost, costVal = cost + it.cost, costVal + it.value end
end
local vals, snaps, firstDay, golds = I:DaySeries(hold, DAYS)
hold.vals, hold.snaps, hold.firstDay, hold.golds = vals, snaps, firstDay, golds
hold.hvals, hold.hsnaps, hold.firstHour, hold.hgolds = I:HourSeries(hold, 24)
hold.cost, hold.costVal = cost, costVal
local segs, byTag = {}, {}
local untagged = { name = "Ohne Tag", color = NOTAG_COLOR, v = 0, items = {} }
for _, t in ipairs(FB:Tags()) do byTag[t.id] = { name = t.name, v = 0, items = {} } end
for _, it in ipairs(hold.list) do
local seg, n = nil, 0
for _, t in ipairs(FB:Tags()) do
if it.entry and it.entry.tags and it.entry.tags[t.id] then
n = n + 1
seg = seg or byTag[t.id]
end
end
seg = seg or untagged
if n > 1 then seg.multi = true end
seg.v = seg.v + it.value
seg.items[#seg.items + 1] = it
end
for _, t in ipairs(FB:Tags()) do
local s = byTag[t.id]
if s.v > 0 then segs[#segs + 1] = s end
end
if untagged.v > 0 then segs[#segs + 1] = untagged end
table.sort(segs, function(a, b) return a.v > b.v end)
local ci = 0
for _, s in ipairs(segs) do
if not s.color then
ci = ci + 1
s.color = SEG_COLORS[(ci - 1) % #SEG_COLORS + 1]
end
end
if hold.misc and hold.misc.value > 0 then
segs[#segs + 1] = { name = "Divers", color = { 0.58, 0.6, 0.66 }, v = hold.misc.value, items = hold.misc.list, misc = true }
end
if hold.gold > 0 then segs[#segs + 1] = { name = "Gold", color = GOLD_COLOR, v = hold.gold, gold = true, by = hold.goldBy } end
hold.segs = segs
P.data = hold
P.lastTotal = total
P.computedAt = GetTime()
P.invVersion = I.version
P.dirty = false
end
function P:Resort()
local d = self.data
if not d then return end
local key, desc = self.sort, self.desc
table.sort(d.list, function(a, b)
local x, y
if key == "name" then x, y = a.name or "", b.name or ""
else x, y = a[key] or -math.huge, b[key] or -math.huge end
if x == y then return (a.name or "") < (b.name or "") end
if desc then return x > y end
return x < y
end)
for _, h in ipairs(self.heads) do
if h.key == "chg" then h.text = self.range == 1 and "24 Std" or (self.range == 3 and "30 Tage" or "7 Tage") end
local mark = ""
if h.key == key then mark = desc and " v" or " ^" end
h.label:SetText(h.text .. mark)
end
self.list:SetData(d.list)
end
-- Zeile im Hover: Gesamtwert, davon Gold, Waren (Differenz)
local function hoverRows(head, total, goldV)
return { head,
{ "Gesamtwert", total and FB.MoneyPlain(total) or "-" },
{ "davon Gold", goldV and FB.MoneyPlain(goldV) or "-" },
{ "Waren", (total and goldV) and FB.MoneyPlain(math.max(0, total - goldV)) or "-" } }
end
local function drawHours(d)
local snaps, golds = d.hsnaps, d.hgolds or {}
local any = false
for i = 1, 24 do if snaps[i] or golds[i] then any = true break end end
if not any then
P.chart:SetSpec({ empty = "Noch keine gespeicherten Werte (kommen mit jeder Stunde dazu)." })
return
end
local function hourOf(i) return d.firstHour + i - 1 end
local xl = {}
for i = 1, 24 do
if (i - 1) % 4 == 0 or i == 24 then xl[#xl + 1] = { i, date("%H", hourOf(i) * 3600) .. " Uhr" } end
end
P.chart:SetSpec({
n = 24, floor0 = true,
lines = { { vals = snaps, color = C.lineBlue, dots = true }, { vals = golds, color = C.gold, dots = true } },
yFormat = gold, xLabels = xl,
hover = function(i)
local h = hourOf(i)
return hoverRows(FB.DAYS[FB.Weekday(h)] .. " " .. date("%d.%m. %H:00", h * 3600), snaps[i], golds[i])
end,
})
end
local function drawChart(d)
if P.range == 1 then return drawHours(d) end
local days = P.range == 2 and 7 or 30
local off = DAYS - days
local golds, snaps = {}, {}
local any = false
local dg = d.golds or {}
for i = 1, days do
golds[i] = dg[off + i]
snaps[i] = d.snaps[off + i]
if golds[i] or snaps[i] then any = true end
end
if not any then
P.chart:SetSpec({ empty = "Noch keine gespeicherten Werte (kommen mit jedem Tag dazu)." })
return
end
local first = d.firstDay + off * 24
local function dayOf(i) return first + (i - 1) * 24 + 12 end
local xl = {}
local every = days == 7 and 1 or 5
for i = 1, days do
if (i - 1) % every == 0 or i == days then
xl[#xl + 1] = { i, days == 7 and FB.DAYS[FB.Weekday(dayOf(i))] or date("%d.%m.", dayOf(i) * 3600) }
end
end
P.chart:SetSpec({
n = days, floor0 = true,
lines = { { vals = snaps, color = C.lineBlue, dots = true }, { vals = golds, color = C.gold, dots = true } },
yFormat = gold, xLabels = xl,
hover = function(i)
local h = dayOf(i)
return hoverRows(FB.DAYS[FB.Weekday(h)] .. " " .. date("%d.%m.", h * 3600), snaps[i], golds[i])
end,
})
end
local function ageText(t) return t and FB.Ago(time() - t) or "nie" end
local function stackPart(i)
local b = P.stack.parts[i]
if b then return b end
b = CreateFrame("Frame", nil, P.stack)
b:SetHeight(12)
b.tex = b:CreateTexture(nil, "ARTWORK")
b.tex:SetAllPoints()
b:EnableMouse(true)
b:SetScript("OnEnter", function(self) if self.seg then segTip(self, self.seg, P.data and P.data.total or 0, true) end end)
b:SetScript("OnLeave", function() GameTooltip:Hide() end)
P.stack.parts[i] = b
return b
end
local function drawStack(d)
local w = (P.stack:GetWidth() or 0)
if w <= 0 then w = (P.right:GetWidth() or 200) - 24 end
local x, n = 0, 0
for i, sg in ipairs(d.segs or {}) do
local pw = d.total > 0 and w * sg.v / d.total or 0
if pw >= 1 then
n = n + 1
local b = stackPart(n)
b:ClearAllPoints()
b:SetPoint("LEFT", P.stack, "LEFT", x, 0)
b:SetWidth(math.max(1, pw - 1))
b.tex:SetColorTexture(sg.color[1], sg.color[2], sg.color[3], 1)
b.seg = sg
b:Show()
x = x + pw
end
end
for i = n + 1, #P.stack.parts do P.stack.parts[i]:Hide() end
end
local function drawRight(d)
local total = d.total
drawStack(d)
local y = -54
for _, r in ipairs(P.legend) do
if r:IsShown() then
r:ClearAllPoints()
r:SetPoint("TOPLEFT", P.right, "TOPLEFT", 12, y)
r:SetPoint("RIGHT", P.right, "RIGHT", -12, 0)
y = y - 20
end
end
y = y - 12
P.tChar:ClearAllPoints()
P.tChar:SetPoint("TOPLEFT", P.right, "TOPLEFT", 10, y)
y = y - 22
local function place(rows, list, tipFn)
local shown = 0
for i, r in ipairs(rows) do
local e = list[i]
if e and i <= #rows then
r:ClearAllPoints()
r:SetPoint("TOPLEFT", P.right, "TOPLEFT", 10, y)
r:SetPoint("RIGHT", P.right, "RIGHT", -10, 0)
r.name:SetText(e.name)
local pc = total > 0 and e.v / total * 100 or 0
r.value:SetText(gold(e.v) .. "  |cff9d9d9d" .. (string.format("%.0f", pc)) .. " %|r")
local w = (P.right:GetWidth() or 200) - 20
local mats, money = e.mats or e.v, e.gold or 0
local wm = total > 0 and w * math.min(1, mats / total) or 0
local wg = total > 0 and w * math.min(1, money / total) or 0
r.bar:SetWidth(math.max(0.01, wm))
r.bar:SetShown(wm >= 0.5)
local c = e.color or C.lineBlue
r.bar:SetColorTexture(c[1], c[2], c[3], 0.85)
r.bar2:SetWidth(math.max(0.01, wg))
r.bar2:SetShown(wg >= 0.5)
r.bar2:SetColorTexture(GOLD_COLOR[1], GOLD_COLOR[2], GOLD_COLOR[3], 0.9)
r.split:SetText(e.mats and ("|cff59a3ffMaterialien|r " .. gold(mats) .. "   |cffffc838Gold|r " .. gold(money)) or "")
r.tip = tipFn and tipFn(e) or nil
r:Show()
y = y - 42
shown = shown + 1
else
r:Hide()
end
end
return shown
end
local charList = {}
for key, v in pairs(d.chars) do
if v > 0 then
local g = d.goldBy[key] or 0
charList[#charList + 1] = { key = key, name = I.CharColored(key), sortName = I.CharName(key), v = v, gold = g, mats = v - g, color = C.lineBlue }
end
end
table.sort(charList, function(a, b) return a.v > b.v end)
place(P.charRows, charList, function(e)
local raw = I:Raw(e.key) or {}
local g = "Gold: " .. FB.MoneyPlain(raw.money or 0)
if e.key == I.ACCOUNT then return { e.name, g, "Bank zuletzt: " .. ageText(raw.tk) } end
return { e.name, g, "Taschen zuletzt: " .. ageText(raw.tb), "Bank zuletzt: " .. ageText(raw.tk), "Auktionen zuletzt: " .. ageText(raw.ta), "Post zuletzt: " .. ageText(raw.tp) }
end)
end
function P:Refresh(force)
if not self.built or not self.center:IsShown() then return end
if not self.data or force or self.urgent or self.invVersion ~= I.version or (self.dirty and GetTime() - (self.computedAt or 0) > 10) then
self.urgent = nil
compute()
else
return
end
local d = self.data
self.big:SetText(gold(d.total))
self.worth:SetText(FB.MoneyColored(d.total))
self.arc:SetSegments(d.segs, d.total)
for i, r in ipairs(self.legend) do
local s = d.segs[i]
if s and (i < #self.legend or #d.segs == #self.legend) then
r.k = i
r.sw:SetColorTexture(s.color[1], s.color[2], s.color[3], 1)
r.name:SetText(s.name)
local pc = d.total > 0 and s.v / d.total * 100 or 0
r.value:SetText(gold(s.v) .. "  |cff9d9d9d" .. string.format("%.0f", pc) .. " %|r")
r:Show()
elseif s then
r.k = nil
r.sw:SetColorTexture(0.4, 0.4, 0.4, 1)
r.name:SetText("+ " .. (#d.segs - i + 1) .. " weitere")
r.value:SetText("")
r:Show()
else
r.k = nil
r:Hide()
end
end
local nChars = 0
for _, v in pairs(d.chars) do if v > 0 then nChars = nChars + 1 end end
self.sub:SetText(string.format("%d %s · %d %s · Preise: %s", #d.list, #d.list == 1 and "Gegenstand" or "Gegenstände", nChars, nChars == 1 and "Charakter" or "Charaktere", H.HouseName("faction")))
local wd, wp = diffAt(d.vals, 7)
self.bigSub:SetText(wp and (pctText(wp) .. "  |cff9d9d9d7 Tage|r") or "")
self.badge:SetText(wp and (pctText(wp) .. " |cff9d9d9d7 Tage|r") or "")
if wd then
self.cells[1].value:SetText((wd >= 0 and "|cff40ff40+" or "|cffff6060") .. gold(wd) .. "|r  " .. pctText(wp))
else
self.cells[1].value:SetText("|cff9d9d9dnoch keine Daten|r")
end

if #d.list == 0 then
self.empty:SetText("Noch nichts im Bestand.\n\nKaboom Capital zählt die Gegenstände deiner Liste in den Taschen (beim Einloggen), in der Bank (beim Öffnen) und in deinen Auktionen (beim Öffnen des AH). Öffne einmal auf jedem Charakter die Bank.")
self.empty:Show()
else
self.empty:Hide()
end
local cSum, vSum, nC = 0, 0, 0
for _, it in ipairs(d.list) do
if it.cost and it.gv then cSum, vSum, nC = cSum + it.cost, vSum + it.value, nC + 1 end
end
if nC > 0 then
local gv = vSum - cSum
self.costSum:SetText(string.format("Mit bekanntem Einkauf (%d): Einkauf %s · Wert jetzt %s · %s%s|r", nC, gold(cSum), gold(vSum), gv >= 0 and "|cff40ff40+" or "|cffff6060-", gold(math.abs(gv))))
else
self.costSum:SetText("Einkaufspreise: noch keine Käufe aufgezeichnet")
end
self:Resort()
drawChart(d)
drawRight(d)
end
FB:Listen("DATA", function() P.dirty = true end)
FB:Listen("LISTS", function() P.dirty = true P.urgent = true end)
FB:Listen("INV", function() P.dirty = true end)
