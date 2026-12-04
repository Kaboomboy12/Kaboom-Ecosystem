local FB = ScalableLoot
local W = FB.W
local C = W.C
local UI = { pages = {}, order = {}, current = "Analyse" }
FB.UI = UI
local MIN_W, MIN_H = 1166, 640
local DOCK_MIN_SCALE = 0.6
local TAB_W = 96
local PORTRAIT = "Interface\\Icons\\INV_Misc_Coin_02"
local frame, content, statusText, tabButtons = nil, nil, nil, {}
local classicFrame, classicTabs = false, false
local docked, dockOff = false, false
function UI:AddPage(name, build, refresh, onShow, compact)
self.pages[name] = { build = build, refresh = refresh, onShow = onShow, compact = compact }
table.insert(self.order, name)
end
local function AHF() return _G.AuctionHouseFrame end
local function ahVisible()
local a = AHF()
return FB.Scan.ahOpen and a and a:IsShown()
end
function UI.RestoreBlizzard() end
local hooked = false
local function hookBlizzard()
local a = AHF()
if hooked or not a then return end
hooked = true
local tabs = a.Tabs or {}
local last = tabs[#tabs]
local b = W.NewFrame("Button", "ScalableLootAuctionTab", a, "AuctionHouseFrameDisplayModeTabTemplate")
if b.SetText then b:SetText(FB.NAME) end
if last then
-- gleicher Abstand wie zwischen den Blizzard-Reitern (beim Anzeigen gemessen)
local function place()
local gap = 3
local t1, t2 = tabs[#tabs - 1], tabs[#tabs]
if t1 and t2 and t1:GetRight() and t2:GetLeft() then
local g = t2:GetLeft() - t1:GetRight()
if g > -30 and g < 30 then gap = g end
end
b:ClearAllPoints()
b:SetPoint("LEFT", last, "RIGHT", gap, 0)
end
b:SetPoint("LEFT", last, "RIGHT", 3, 0)
a:HookScript("OnShow", function() C_Timer.After(0, function() FB.Call("Reiter", place) end) end)
C_Timer.After(0, function() FB.Call("Reiter", place) end)
else
b:SetPoint("TOPLEFT", a, "BOTTOMLEFT", 20, 2)
end
b:SetScript("OnClick", function() FB:ToggleWindow() end)
if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 20, nil, 50) end
if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, b) end
if b:GetWidth() < 20 then
b:SetSize(60, 28)
W.Fill(b, C.btn)
W.Edge(b, C.btnEdge)
local fs = b:GetFontString() or W.Label(b, FB.NAME, "GameFontNormal", "CENTER")
fs:SetPoint("CENTER")
end
W.Tip(b, FB.NAME, "Öffnet oder schließt Kaboom Capital neben dem Auktionshaus.")
UI.ahTab = b
end
local function savePos()
if not frame or docked then return end
local point, _, _, x, y = frame:GetPoint(1)
FB.opt.window = { point = point, x = x, y = y, w = frame:GetWidth(), h = frame:GetHeight() }
end
local function setBounds(minW, minH)
if frame.SetResizeBounds then
frame:SetResizeBounds(minW, minH, 1900, 1200)
elseif frame.SetMinResize then
frame:SetMinResize(minW, minH)
end
end
local function setCompact(on)
UI.compact = on
for _, p in pairs(UI.pages) do
if p.compact and p.frame then FB.Call("Kompakt", p.compact, on) end
end
end
local function freeSize()
local o = FB.opt.window or {}
return math.max(MIN_W, o.w or MIN_W), math.max(MIN_H, o.h or 640)
end
local function placeFree()
local o = FB.opt.window or {}
frame:SetScale(1)
frame:ClearAllPoints()
frame:SetSize(freeSize())
frame:SetPoint(o.point or "CENTER", UIParent, o.point or "CENTER", o.x or 0, o.y or 30)
setBounds(MIN_W, MIN_H)
setCompact(false)
end
local function undock()
if not docked then return end
docked = false
placeFree()
end
local function dock()
if not frame or dockOff or FB.opt.dock == false or not ahVisible() then
undock()
return
end
local a = AHF()
local ui = UIParent:GetEffectiveScale()
local ratio = a:GetEffectiveScale() / ui
local right = (a:GetRight() or 0) * ratio
local top = (a:GetTop() or 0) * ratio
local bottom = (a:GetBottom() or 0) * ratio
local avail = (UIParent:GetRight() or 0) - right - 6
local w = freeSize()
local scale = math.max(DOCK_MIN_SCALE, math.min(1, avail / w))
docked = true
frame:SetScale(scale)
frame:ClearAllPoints()
frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (right + 4) / scale, top / scale)
frame:SetSize(w, math.max(MIN_H, (top - bottom) / scale))
setCompact(false)
end
UI.Dock = dock
local function updateStatus()
local S = FB.Scan
local text
if S.ahOpen then
local ids = FB:TrackedIDs()
local last = S.lastRoundAt
local pend = S.Pending and S.Pending() or 0
text = string.format("%s offen · %d Gegenstände · Scan: %s",
FB.History.HouseName(FB.History.scanHouse), #ids, last and date("%H:%M", last) or "-")
if pend > 0 then text = text .. string.format(" · |cffffd100noch %d offen|r", pend) end
local fs = S.FullStatus and S.FullStatus()
if fs then text = text .. " · |cffffd100" .. fs .. "|r" end
else
text = "|cff9d9d9dAuktionshaus zu · Analyse aus dem Speicher|r"
end
statusText:SetText(text)
end
function UI:ShowPage(name)
if not self.pages[name] then name = self.order[1] end
self.current = name
for n, p in pairs(self.pages) do
if p.frame then p.frame:SetShown(n == name) end
end
for n, b in pairs(tabButtons) do
if classicTabs then
if n == name then
if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, b) end
elseif PanelTemplates_DeselectTab then
pcall(PanelTemplates_DeselectTab, b)
end
if b.fixedW then
if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0, b.fixedW) end
b:SetWidth(b.fixedW)
end
elseif b.modernTab then
if n == name then b:SetLook({ 1, 0.82, 0, 0.14 }, C.gold) else b:SetLook() end
end
end
W.CloseMenu()
if UI.compare and UI.compare.panel then UI.compare.panel:Hide() end
local p = self.pages[name]
if p and p.onShow then FB.Call("Seite " .. name, p.onShow) end
if p and p.refresh then FB.Call("Seite " .. name, p.refresh, true) end
end
local function startMove()
if docked then
dockOff = true
local l, t = frame:GetLeft(), frame:GetTop()
local s = frame:GetScale()
docked = false
frame:SetScale(1)
setCompact(false)
setBounds(MIN_W, MIN_H)
frame:ClearAllPoints()
frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, t * s)
frame:SetSize(freeSize())
end
frame:StartMoving()
end
local function stopMove()
frame:StopMovingOrSizing()
savePos()
end
local function makeClassicFrame()
local f = W.NewFrame("Frame", "ScalableLootFrame", UIParent, "PortraitFrameTemplate")
if not (f.NineSlice or f.CloseButton or f.Bg) then return f, false end
if f.SetTitle then
f:SetTitle(FB.NAME)
else
local t = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
if t then t:SetText(FB.NAME) end
end
if f.SetPortraitToAsset then
pcall(f.SetPortraitToAsset, f, PORTRAIT)
else
local p = f.portrait or (f.PortraitContainer and f.PortraitContainer.portrait)
if p and SetPortraitToTexture then pcall(SetPortraitToTexture, p, PORTRAIT) end
end
if f.CloseButton then
f.CloseButton:SetScript("OnClick", function() f:Hide() end)
end
return f, true
end
local function makeClassicTabs()
local list = {}
for i, name in ipairs(UI.order) do
local t = W.NewFrame("Button", "ScalableLootFrameTab" .. i, frame, "PanelTabButtonTemplate")
if not (t.Left or t.LeftActive or t.Text or t:GetFontString()) then return false end
t:SetID(i)
t:SetText(name)
local fs = t.Text or t:GetFontString()
local tw = math.max(TAB_W, math.floor(((fs and fs:GetStringWidth()) or 50) + 40))
t.fixedW = tw
if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0, tw) end
t:SetWidth(tw)
if i == 1 then
t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 14, 2)
else
t:SetPoint("LEFT", list[i - 1], "RIGHT", (KaboomKit and KaboomKit.W and KaboomKit.W.TAB_GAP) or 4, 0)
end
t:SetScript("OnClick", function()
if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
UI:ShowPage(name)
end)
list[i] = t
tabButtons[name] = t
end
frame.Tabs = list
frame.numTabs = #list
return true
end
-- AH-Vergleich: wo ist ein Gegenstand gerade billiger, Fraktions-AH oder neutrales AH? Nur Anzeige, nichts wird gekauft.
local cmp = { mode = 1, data = {} }
UI.compare = cmp
local CMP_ROW = 20
-- Auktionshausgebühr beim Wiederverkauf (Angabe von Dave): Fraktions-AH 5 %, neutrales AH 10 %
local CUT = { faction = 0.05, neutral = 0.10 }
local function cmpCompute()
local H = FB.History
local R = FB.R
local out, latest = {}, { faction = 0, neutral = 0 }
if not R then return out, latest end
-- nur Gegenstände der eigenen Liste (Favoriten), ohne Archiv
local ids, listed = {}, {}
for _, e in ipairs(FB:Analyse()) do
if e.itemID and not e.archived then ids[e.itemID] = true listed[e.itemID] = true end
end
local tooOld = time() - 30 * 86400
local quality = C_Item and C_Item.GetItemQualityByID
for id in pairs(ids) do
local pf, tf, qf = H:Price(id, "faction")
local pn, tn, qn = H:Price(id, "neutral")
if tf and tf > latest.faction then latest.faction = tf end
if tn and tn > latest.neutral then latest.neutral = tn end
if pf and pn and pf >= 100 and pn >= 100 and (tf or 0) > tooOld and (tn or 0) > tooOld then
local q = quality and quality(id)
if q ~= 0 then
local cheap, dear = math.min(pf, pn), math.max(pf, pn)
local pct = (dear - cheap) / dear * 100
if pct >= 5 then
local where = pn < pf and "neutral" or "faction"
if cmp.mode == 3 or (cmp.mode == 1 and where == "neutral") or (cmp.mode == 2 and where == "faction") then
local sellIn = where == "neutral" and "faction" or "neutral"
local net = dear * (1 - CUT[sellIn]) - cheap
out[#out + 1] = { id = id, pf = pf, tf = tf, qf = qf, pn = pn, tn = tn, qn = qn, diff = dear - cheap, pct = pct, where = where, q = q, net = net, netPct = net / cheap * 100, sellIn = sellIn }
end
end
end
end
end
table.sort(out, function(a, b) return a.netPct > b.netPct end)
return out, latest
end
local function cmpAge(t) return t and FB.Ago(time() - t) or "nie" end
local function cmpRow(list)
local r = CreateFrame("Button", nil, list)
r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
r.bg = W.Fill(r, C.rowAlt)
local hl = r:CreateTexture(nil, "HIGHLIGHT")
hl:SetAllPoints()
hl:SetColorTexture(1, 1, 1, 0.06)
r.name = W.Label(r, "", "GameFontHighlightSmall")
r.name:SetPoint("LEFT", 6, 0)
r.name:SetPoint("RIGHT", r, "RIGHT", -464, 0)
r.name:SetWordWrap(false)
local function col(x, w)
local l = W.Label(r, "", "GameFontHighlightSmall", "RIGHT")
l:SetPoint("RIGHT", r, "RIGHT", x, 0)
l:SetWidth(w)
l:SetWordWrap(false)
return l
end
r.pf = col(-370, 90)
r.pn = col(-275, 90)
r.diff = col(-180, 90)
r.pct = col(-110, 64)
r.net = col(-6, 100)
r:SetScript("OnEnter", function(self)
local d = self.item
if not d then return end
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:SetItemByID(d.id)
GameTooltip:AddLine(" ")
local H = FB.History
GameTooltip:AddDoubleLine(H.HouseName("faction"), FB.MoneyPlain(d.pf) .. "  " .. cmpAge(d.tf) .. (d.qf and ("  · " .. FB.Num(d.qf) .. " St.") or ""), 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine(H.HouseName("neutral"), FB.MoneyPlain(d.pn) .. "  " .. cmpAge(d.tn) .. (d.qn and ("  · " .. FB.Num(d.qn) .. " St.") or ""), 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine("Billiger im", H.HouseName(d.where) .. " um " .. FB.MoneyPlain(d.diff), 1, 0.82, 0, 0.4, 1, 0.4)
GameTooltip:AddDoubleLine("Weiterverkauf im " .. H.HouseName(d.sellIn), string.format("%s nach %d %% Gebühr", FB.MoneyPlain(math.floor((d.where == "neutral" and d.pf or d.pn) * (1 - CUT[d.sellIn]) + 0.5)), CUT[d.sellIn] * 100), 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine("Gewinn je Stück", (d.net >= 0 and "+" or "-") .. FB.MoneyPlain(math.abs(d.net)), 1, 0.82, 0, d.net >= 0 and 0.4 or 1, d.net >= 0 and 1 or 0.4, 0.4)
GameTooltip:AddLine("Preis = günstigstes Angebot beim letzten Scan. Prüfe vor dem Kauf, ob es noch da ist. Rechtsklick: Im AH kaufen.", 0.6, 0.6, 0.6, true)
GameTooltip:Show()
end)
r:SetScript("OnLeave", function() GameTooltip:Hide() end)
r:SetScript("OnClick", function(self, button)
if not self.item then return end
if button == "LeftButton" and FB:ShiftItem(self.item.id) then return end
if FB.AnalyseUI and FB.AnalyseUI.ItemMenu then FB.AnalyseUI.ItemMenu(self, self.item.id) end
end)
return r
end
local function cmpFill(r, d, idx)
r.bg:SetColorTexture(unpack(idx % 2 == 0 and C.rowAlt or { 0, 0, 0, 0 }))
local name = FB.ItemName(d.id)
if not name then FB.RequestItem(d.id) name = "item:" .. d.id end
local qc = d.q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.q]
r.name:SetText((qc and qc.hex or "") .. name .. (qc and "|r" or "") .. "")
local green = "|cff40ff40%s|r"
local fTxt, nTxt = FB.MoneyPlain(d.pf), FB.MoneyPlain(d.pn)
if d.where == "faction" then fTxt = green:format(fTxt) else nTxt = green:format(nTxt) end
r.pf:SetText(fTxt .. " |cff9d9d9d" .. cmpAge(d.tf):gsub("^vor ", "") .. "|r")
r.pn:SetText(nTxt .. " |cff9d9d9d" .. cmpAge(d.tn):gsub("^vor ", "") .. "|r")
r.diff:SetText(FB.MoneyPlain(d.diff))
r.pct:SetText(string.format("|cff40ff40-%d %%|r", math.floor(d.pct + 0.5)))
local good = d.net > 0
r.net:SetText(string.format("%s%s (%+.0f %%)|r", good and "|cff40ff40+" or "|cffff6060-", FB.MoneyPlain(math.abs(d.net)), d.netPct))
end
local function cmpRefresh()
if not cmp.panel then return end
local data, latest = cmpCompute()
cmp.data = data
cmp.list:SetData(data)
local H = FB.History
cmp.status:SetText(string.format("%d Gegenstände · Stand %s: %s · %s: %s", #data,
H.HouseName("faction"), latest.faction > 0 and cmpAge(latest.faction) or "keine Daten",
H.HouseName("neutral"), latest.neutral > 0 and cmpAge(latest.neutral) or "keine Daten"))
cmp.empty:SetShown(#data == 0)
end
local function buildCompare(parent)
local p = CreateFrame("Frame", "ScalableLootCompare", parent)
p:SetAllPoints(parent)
p:SetFrameLevel(parent:GetFrameLevel() + 50)
p:SetToplevel(true)
if UISpecialFrames then table.insert(UISpecialFrames, "ScalableLootCompare") end
p:EnableMouse(true)
W.Fill(p, C.window)
W.Edge(p, C.boxEdge)
cmp.panel = p
W.Title(p, "AH-Vergleich", 12, -10)
local note = W.Label(p, "Gegenstände deiner Liste, die in einem Auktionshaus mindestens 5 % billiger sind als im anderen. \"Nach Gebühr\": Gewinn je Stück, wenn du im billigen AH kaufst und im anderen verkaufst (Gebühr Fraktions-AH 5 %, neutrales AH 10 %, ohne Einstellgebühr). Grundlage: eigene Scans (Liste und Komplettscan) der letzten 30 Tage. Grau dahinter: wie alt der Preis ist.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 12, -30)
note:SetPoint("RIGHT", -110, 0)
local H = FB.History
local seg = W.Seg(p, { "Neutral billiger", (UnitFactionGroup("player") and select(2, UnitFactionGroup("player")) or "Fraktion") .. " billiger", "Beide" }, function(i)
cmp.mode = i
cmpRefresh()
end, { 110, 110, 60 })
seg:SetPoint("TOPLEFT", 12, -74)
FB.TT.cmpSeg = seg
local again = W.Button(p, "Neu berechnen", 110, 20)
again:SetPoint("TOPRIGHT", -12, -74)
again:SetScript("OnClick", cmpRefresh)
local close = W.Button(p, "Schließen", 90, 22)
close:SetPoint("TOPRIGHT", -12, -8)
close:SetScript("OnClick", function() p:Hide() end)

local head = CreateFrame("Frame", nil, p)
head:SetPoint("TOPLEFT", 12, -102)
head:SetPoint("TOPRIGHT", -12, -102)
head:SetHeight(18)
W.Fill(head, C.head)
local function hcol(text, x, w, justify)
local l = W.Label(head, text, "GameFontNormalSmall", justify or "RIGHT")
if justify == "LEFT" then l:SetPoint("LEFT", 6, 0) else l:SetPoint("RIGHT", head, "RIGHT", x - 18, 0) l:SetWidth(w) end
end
hcol("Gegenstand", 0, 0, "LEFT")
hcol(H.HouseName("faction"), -370, 90)
hcol(H.HouseName("neutral"), -275, 90)
hcol("Unterschied", -180, 90)
hcol("billiger", -110, 64)
hcol("nach Gebühr", -6, 100)
cmp.list = W.List(p, CMP_ROW, cmpRow, cmpFill)
FB.TT.cmpList = cmp.list
FB.TT.cmpHead = head
cmp.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
cmp.list:SetPoint("BOTTOMRIGHT", -12, 30)
cmp.status = W.Label(p, "", "GameFontDisableSmall")
cmp.status:SetPoint("BOTTOMLEFT", 14, 10)
cmp.status:SetPoint("RIGHT", -14, 0)
cmp.empty = W.Label(p, "Keine Unterschiede gefunden. Für einen Vergleich braucht es Preise aus beiden Auktionshäusern: einmal am Fraktions-AH und einmal am neutralen AH \"Alles scannen\".", "GameFontDisable", "CENTER")
cmp.empty:SetPoint("CENTER")
cmp.empty:SetWidth(420)
-- ersetzt den Inhaltsbereich: aktuelle Seite ausblenden, AH-Umschalter sperren
local function lockHouse(on)
for _, b in ipairs(UI.houseSeg and UI.houseSeg.buttons or {}) do b:SetEnabled(not on) end
end
p:SetScript("OnShow", function()
for _, pg in pairs(UI.pages) do if pg.frame then pg.frame:Hide() end end
lockHouse(true)
W.CloseMenu()
cmpRefresh()
end)
p:SetScript("OnHide", function()
lockHouse(false)
local pg = UI.pages[UI.current]
if pg and pg.frame then pg.frame:Show() end
end)
p:Hide()
return p
end
local function build()
if frame then return end
W.ApplyStyle()
local o = FB.opt.window or {}
if W.Classic() then
frame, classicFrame = makeClassicFrame()
else
frame = CreateFrame("Frame", "ScalableLootFrame", UIParent)
end
frame:SetSize(freeSize())
frame:SetPoint(o.point or "CENTER", UIParent, o.point or "CENTER", o.x or 0, o.y or 30)
frame:SetFrameStrata("HIGH")
frame:SetToplevel(true)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:SetResizable(true)
setBounds(MIN_W, MIN_H)
frame:EnableMouse(true)
frame:Hide()
if not classicFrame then
W.Fill(frame, C.window)
W.Edge(frame, C.boxEdge)
local head = CreateFrame("Frame", nil, frame)
head:SetPoint("TOPLEFT", 1, -1)
head:SetPoint("TOPRIGHT", -1, -1)
head:SetHeight(22)
W.Fill(head, C.bar)
local title = W.Label(head, FB.NAME, "GameFontNormal", "CENTER")
title:SetPoint("CENTER")
local close = W.Button(head, "X", 22, 18)
close:SetPoint("RIGHT", -3, 0)
close:SetScript("OnClick", function() frame:Hide() end)
W.Tip(close, "Schließen")
local icon = frame:CreateTexture(nil, "OVERLAY")
icon:SetTexture(PORTRAIT)
icon:SetSize(42, 42)
icon:SetPoint("TOPLEFT", 8, -6)
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end
tinsert(UISpecialFrames, "ScalableLootFrame")
local drag = CreateFrame("Frame", nil, frame)
drag:SetPoint("TOPLEFT", 58, 0)
drag:SetPoint("TOPRIGHT", -28, 0)
drag:SetHeight(22)
drag:EnableMouse(true)
drag:RegisterForDrag("LeftButton")
drag:SetScript("OnDragStart", startMove)
drag:SetScript("OnDragStop", stopMove)
-- "?" für die Führungen: oben rechts direkt unter dem Schließen-X, rechts neben der Knopfleiste
local helpBtn = W.Button(frame, "?", 24, 20)
helpBtn:SetPoint("TOPRIGHT", -6, -24)
helpBtn:SetFrameLevel(frame:GetFrameLevel() + 10)
helpBtn:SetScript("OnClick", function(self) if FB.Tour then FB.Tour.Menu(self) end end)
W.Tip(helpBtn, "Bedienung", "Führungen durch das echte Fenster: Liste, Gegenstand, Portfolio, Kaufgelegenheiten, Preiswarnung, Fenster, AH-Vergleich.")
local bar = CreateFrame("Frame", nil, frame)
bar:SetPoint("TOPLEFT", 58, -24)
bar:SetPoint("TOPRIGHT", -34, -24)
bar:SetHeight(30)
bar:EnableMouse(true)
bar:RegisterForDrag("LeftButton")
bar:SetScript("OnDragStart", startMove)
bar:SetScript("OnDragStop", stopMove)
if classicFrame then classicTabs = makeClassicTabs() end
if not classicTabs then
local list = {}
for i, name in ipairs(UI.order) do
local t = W.Button(frame, name, TAB_W, 24)
t.modernTab = true
if i == 1 then
t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 14, -2)
else
t:SetPoint("LEFT", list[i - 1], "RIGHT", 4, 0)
end
t:SetScript("OnClick", function() UI:ShowPage(name) end)
list[i] = t
tabButtons[name] = t
end
end
local x = 0
local H = FB.History
local houseSeg = W.Seg(bar, { H.HouseName("faction"), H.HouseName("neutral") }, function(i)
H:SetHouse(i == 2 and "neutral" or "faction")
end, { 96, 96 })
houseSeg:SetPoint("LEFT", x, 0)
W.Tip(houseSeg, "Auktionshaus", "Zeigt Preise und Verlauf getrennt für das Auktionshaus deiner Fraktion und das neutrale (Gadgetzan, Beutebucht, Ewige Warte). Am offenen Auktionshaus wird automatisch das richtige gewählt.")
UI.houseSeg = houseSeg
x = x + houseSeg:GetWidth() + 6
local cmpBtn = W.Button(bar, "AH-Vergleich", 96, 20)
cmpBtn:SetPoint("LEFT", x, 0)
cmpBtn:SetScript("OnClick", function()
if not cmp.panel then buildCompare(content) end
cmp.panel:SetShown(not cmp.panel:IsShown())
end)
W.Tip(cmpBtn, "AH-Vergleich", "Gegenstände deiner Liste, die im neutralen Auktionshaus oder im Auktionshaus deiner Fraktion billiger sind, mit beiden Preisen, dem Unterschied und dem Alter der Daten.")
UI.cmpBtn = cmpBtn
FB.TT.cmpBtn = cmpBtn
FB.TT.houseSeg = houseSeg
x = x + cmpBtn:GetWidth() + 6
local dockBtn = W.Button(bar, "Andocken", 90, 20)
dockBtn:SetPoint("RIGHT", -4, 0)
dockBtn:SetScript("OnClick", function()
dockOff = false
dock()
end)
W.Tip(dockBtn, "Andocken", "Setzt Kaboom Capital wieder rechts neben das Auktionshaus. Zum Lösen das Fenster einfach am Titel wegziehen.")
UI.dockBtn = dockBtn
FB.TT.dockBtn = dockBtn
local scanBtn = W.Button(bar, "Aktualisieren", 100, 20)
scanBtn:SetPoint("RIGHT", dockBtn, "LEFT", -6, 0)
scanBtn:SetScript("OnClick", function()
if FB:ScanNow() then updateStatus() end
end)
W.Tip(scanBtn, "Jetzt aktualisieren", "Fragt alle Gegenstände deiner Liste sofort im offenen Auktionshaus ab, statt auf die nächste Runde (alle 10 Minuten) zu warten.")
UI.scanBtn = scanBtn
FB.TT.scanBtn = scanBtn
local fullBtn = W.Button(bar, "Alles scannen", 104, 20)
fullBtn:SetPoint("RIGHT", scanBtn, "LEFT", -6, 0)
fullBtn:SetScript("OnClick", function()
FB:FullScan(true)
updateStatus()
end)
W.Tip(fullBtn, "Komplettscan", "Liest alle Auktionen des offenen Auktionshauses auf einmal, damit jeder Gegenstand einen Preis und Trend bekommt. Das Spiel erlaubt das alle 15 Minuten. Beim Öffnen des AH läuft er automatisch, wenn der letzte länger als eine Stunde her ist.")
UI.fullBtn = fullBtn
FB.TT.fullBtn = fullBtn
statusText = W.Label(bar, "", "GameFontHighlightSmall", "RIGHT")
statusText:SetPoint("RIGHT", fullBtn, "LEFT", -12, 0)
statusText:SetPoint("LEFT", x + 10, 0)
statusText:SetWordWrap(false)
content = CreateFrame("Frame", nil, frame)
content:SetPoint("TOPLEFT", 12, -60)
content:SetPoint("BOTTOMRIGHT", -10, 12)
local grip = CreateFrame("Button", nil, frame)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -2, 2)
grip:SetFrameLevel(frame:GetFrameLevel() + 20)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing() savePos() end)
for _, name in ipairs(UI.order) do
local p = UI.pages[name]
p.frame = CreateFrame("Frame", nil, content)
p.frame:SetAllPoints(content)
p.frame:Hide()
p.buildOk = FB.Call("Aufbau " .. name, p.build, p.frame)
end
local acc = 0
frame:SetScript("OnUpdate", FB.SafeUpdate(function() return "Seite " .. tostring(UI.current) end, function(_, elapsed)
acc = acc + elapsed
if acc < 0.1 then return end
acc = 0
local p = UI.pages[UI.current]
if p and p.refresh then p.refresh(false) end
dockBtn:SetShown(ahVisible() and not docked and FB.opt.dock ~= false)
if FB.Scan.ahOpen then scanBtn:Enable() else scanBtn:Disable() end
if FB.FullScanReady and FB:FullScanReady() then fullBtn:Enable() else fullBtn:Disable() end
local want = FB.History.house == "neutral" and 2 or 1
if houseSeg.index ~= want then houseSeg:Select(want) end
updateStatus()
end))
frame:HookScript("OnShow", function()
FB:Fire("WINDOW_OPEN")
if ahVisible() then dock() end
FB:SetActive(true)
UI:ShowPage(UI.current)
end)
frame:HookScript("OnHide", function()
FB:SetActive(false)
W.CloseMenu()
end)
UI.frame = frame
end
function FB:ShowWindow(page)
if not FB.R then return end
build()
if page then UI.current = page end
if frame:IsShown() then
if ahVisible() and not docked then dock() end
UI:ShowPage(UI.current)
else
frame:Show()
end
end
function FB:ToggleWindow()
if frame and frame:IsShown() then frame:Hide() else self:ShowWindow() end
end
function FB:ShowStandardAH() end
function FB:WindowShown() return frame and frame:IsShown() end
FB:On("AUCTION_HOUSE_SHOW", function()
C_Timer.After(0, function()
hookBlizzard()
dockOff = false
if frame and frame:IsShown() then dock() end
end)
end)
FB:On("AUCTION_HOUSE_CLOSED", function()
dockOff = false
if frame then undock() end
end)
FB:On("ADDON_LOADED", function(name)
if name == "Blizzard_AuctionHouseUI" then hookBlizzard() end
end)
