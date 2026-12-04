-- Kaboom Capital – Hauptfenster: Rahmen (klassisch mit Spielrahmen oder modern), Reiter,
-- Knopfleiste, Andocken rechts neben dem Auktionshaus, Reiter im Auktionshaus, AH-Vergleich.
local FB = ScalableLoot
local W = FB.W
local C = W.C

local UI = { pages = {}, order = {}, current = "Analyse" }
FB.UI = UI

local MIN_W, MIN_H = 1166, 640
local MAX_W, MAX_H = 1900, 1200
local SMALLEST_DOCK_SCALE = 0.6
local TAB_W = 96
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_02"
local TAB_LIT = { 1, 0.82, 0, 0.14 }

local win          -- das Fenster
local pageArea     -- Bereich, in dem die Seiten liegen
local statusLine   -- Statuszeile in der Knopfleiste
local tabsByName = {}
local usesGameFrame, usesGameTabs = false, false
local isDocked = false
local dockRefused = false -- vom Spieler weggezogen: bis zum nächsten AH-Besuch nicht wieder andocken

function UI:AddPage(name, build, refresh, onShow, compact)
	self.pages[name] = { build = build, refresh = refresh, onShow = onShow, compact = compact }
	self.order[#self.order + 1] = name
end

local function blizzardAH() return _G.AuctionHouseFrame end
local function auctionHouseOnScreen()
	local ah = blizzardAH()
	return FB.Scan.ahOpen and ah and ah:IsShown()
end

function UI.RestoreBlizzard() end

---------------------------------------------------------------------------
-- Eigener Reiter unten am Blizzard-Auktionshaus
---------------------------------------------------------------------------
local ahTabDone = false

local function addAuctionHouseTab()
	local ah = blizzardAH()
	if ahTabDone or not ah then return end
	ahTabDone = true
	local blizzTabs = ah.Tabs or {}
	local lastTab = blizzTabs[#blizzTabs]
	local tab = W.NewFrame("Button", "ScalableLootAuctionTab", ah, "AuctionHouseFrameDisplayModeTabTemplate")
	if tab.SetText then tab:SetText(FB.NAME) end
	if lastTab then
		-- Abstand wie zwischen den letzten beiden Blizzard-Reitern (erst beim Anzeigen messbar)
		local function alignToLast()
			local spacing = 3
			local a, b = blizzTabs[#blizzTabs - 1], blizzTabs[#blizzTabs]
			if a and b and a:GetRight() and b:GetLeft() then
				local measured = b:GetLeft() - a:GetRight()
				if measured > -30 and measured < 30 then spacing = measured end
			end
			tab:ClearAllPoints()
			tab:SetPoint("LEFT", lastTab, "RIGHT", spacing, 0)
		end
		local function alignNextFrame() C_Timer.After(0, function() FB.Call("Reiter", alignToLast) end) end
		tab:SetPoint("LEFT", lastTab, "RIGHT", 3, 0)
		ah:HookScript("OnShow", alignNextFrame)
		alignNextFrame()
	else
		tab:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 20, 2)
	end
	tab:SetScript("OnClick", function() FB:ToggleWindow() end)
	if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 20, nil, 50) end
	if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, tab) end
	-- ohne Vorlage: einfacher eigener Knopf
	if tab:GetWidth() < 20 then
		tab:SetSize(60, 28)
		W.Fill(tab, C.btn)
		W.Edge(tab, C.btnEdge)
		local text = tab:GetFontString() or W.Label(tab, FB.NAME, "GameFontNormal", "CENTER")
		text:SetPoint("CENTER")
	end
	W.Tip(tab, FB.NAME, "Öffnet oder schließt Kaboom Capital neben dem Auktionshaus.")
	UI.ahTab = tab
end

---------------------------------------------------------------------------
-- Lage und Größe
---------------------------------------------------------------------------
local function rememberPlace()
	if not win or isDocked then return end
	local point, _, _, x, y = win:GetPoint(1)
	FB.opt.window = { point = point, x = x, y = y, w = win:GetWidth(), h = win:GetHeight() }
end

local function limitSize(minW, minH)
	if win.SetResizeBounds then
		win:SetResizeBounds(minW, minH, MAX_W, MAX_H)
	elseif win.SetMinResize then
		win:SetMinResize(minW, minH)
	end
end

local function tellPagesCompact(on)
	UI.compact = on
	for _, page in pairs(UI.pages) do
		if page.compact and page.frame then FB.Call("Kompakt", page.compact, on) end
	end
end

local function savedSize()
	local saved = FB.opt.window or {}
	return math.max(MIN_W, saved.w or MIN_W), math.max(MIN_H, saved.h or 640)
end

local function anchorFree()
	local saved = FB.opt.window or {}
	local point = saved.point or "CENTER"
	win:SetPoint(point, UIParent, point, saved.x or 0, saved.y or 30)
end

local function placeFree()
	win:SetScale(1)
	win:ClearAllPoints()
	win:SetSize(savedSize())
	anchorFree()
	limitSize(MIN_W, MIN_H)
	tellPagesCompact(false)
end

local function release()
	if not isDocked then return end
	isDocked = false
	placeFree()
end

-- rechts neben das Auktionshaus setzen, bei wenig Platz verkleinert
local function dock()
	if not win or dockRefused or FB.opt.dock == false or not auctionHouseOnScreen() then
		release()
		return
	end
	local ah = blizzardAH()
	local factor = ah:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local ahRight = (ah:GetRight() or 0) * factor
	local ahTop = (ah:GetTop() or 0) * factor
	local ahBottom = (ah:GetBottom() or 0) * factor
	local room = (UIParent:GetRight() or 0) - ahRight - 6
	local width = savedSize()
	local scale = math.min(1, room / width)
	scale = math.max(SMALLEST_DOCK_SCALE, scale)
	isDocked = true
	win:SetScale(scale)
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (ahRight + 4) / scale, ahTop / scale)
	win:SetSize(width, math.max(MIN_H, (ahTop - ahBottom) / scale))
	tellPagesCompact(false)
end
UI.Dock = dock

---------------------------------------------------------------------------
-- Statuszeile
---------------------------------------------------------------------------
-- Letzter Scan je AH, immer sichtbar (auch fern vom AH): heute nur Uhrzeit, sonst mit Datum
local function scanTime(house)
	local t = FB.R and FB.R.scanAt and FB.R.scanAt[house]
	if not t then return "-" end
	if date("%Y%m%d", t) == date("%Y%m%d") then return date("%H:%M", t) end
	return date("%d.%m. %H:%M", t)
end
local function lastScans()
	local H = FB.History
	return string.format("Scan: %s %s · %s %s", H.HouseName("faction"), scanTime("faction"), H.HouseName("neutral"), scanTime("neutral"))
end

local function refreshStatus()
	local scan = FB.Scan
	if not scan.ahOpen then
		statusLine:SetText("|cff9d9d9dAuktionshaus zu|r · " .. lastScans())
		return
	end
	local parts = {
		FB.History.HouseName(FB.History.scanHouse) .. " offen",
		lastScans(),
	}
	local waiting = (scan.Pending and scan.Pending()) or 0
	if waiting > 0 then parts[#parts + 1] = string.format("|cffffd100noch %d offen|r", waiting) end
	local full = scan.FullStatus and scan.FullStatus()
	if full then parts[#parts + 1] = "|cffffd100" .. full .. "|r" end
	statusLine:SetText(table.concat(parts, " · "))
end

---------------------------------------------------------------------------
-- Seiten wechseln
---------------------------------------------------------------------------
local function callTemplate(name, ...)
	local fn = _G[name]
	if fn then pcall(fn, ...) end
end

local function markTab(name, tab, chosen)
	if usesGameTabs then
		if chosen then callTemplate("PanelTemplates_SelectTab", tab) else callTemplate("PanelTemplates_DeselectTab", tab) end
		-- feste Breite, sonst macht das Spiel den gewählten Reiter breiter
		if tab.fixedW then
			callTemplate("PanelTemplates_TabResize", tab, 0, tab.fixedW)
			tab:SetWidth(tab.fixedW)
		end
	elseif tab.modernTab then
		if chosen then tab:SetLook(TAB_LIT, C.gold) else tab:SetLook() end
	end
end

function UI:ShowPage(name)
	if not self.pages[name] then name = self.order[1] end
	self.current = name
	for pageName, page in pairs(self.pages) do
		if page.frame then page.frame:SetShown(pageName == name) end
	end
	for tabName, tab in pairs(tabsByName) do markTab(tabName, tab, tabName == name) end
	W.CloseMenu()
	if UI.compare and UI.compare.panel then UI.compare.panel:Hide() end
	local page = self.pages[name]
	if not page then return end
	if page.onShow then FB.Call("Seite " .. name, page.onShow) end
	if page.refresh then FB.Call("Seite " .. name, page.refresh, true) end
end

---------------------------------------------------------------------------
-- Verschieben (löst vom Auktionshaus)
---------------------------------------------------------------------------
local function beginMove()
	if isDocked then
		dockRefused = true
		local left, top, scale = win:GetLeft(), win:GetTop(), win:GetScale()
		isDocked = false
		win:SetScale(1)
		tellPagesCompact(false)
		limitSize(MIN_W, MIN_H)
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * scale, top * scale)
		win:SetSize(savedSize())
	end
	win:StartMoving()
end

local function endMove()
	win:StopMovingOrSizing()
	rememberPlace()
end

---------------------------------------------------------------------------
-- Klassisch: Spielrahmen mit Porträt und Spiel-Reitern
---------------------------------------------------------------------------
local function gameFrame()
	local frame = W.NewFrame("Frame", "ScalableLootFrame", UIParent, "PortraitFrameTemplate")
	if not (frame.NineSlice or frame.CloseButton or frame.Bg) then return frame, false end
	if frame.SetTitle then
		frame:SetTitle(FB.NAME)
	else
		local title = frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText)
		if title then title:SetText(FB.NAME) end
	end
	if frame.SetPortraitToAsset then
		pcall(frame.SetPortraitToAsset, frame, COIN_ICON)
	else
		local portrait = frame.portrait or (frame.PortraitContainer and frame.PortraitContainer.portrait)
		if portrait and SetPortraitToTexture then pcall(SetPortraitToTexture, portrait, COIN_ICON) end
	end
	if frame.CloseButton then
		frame.CloseButton:SetScript("OnClick", function() frame:Hide() end)
	end
	return frame, true
end

local function tabSpacing()
	return (KaboomKit and KaboomKit.W and KaboomKit.W.TAB_GAP) or 4
end

local function gameTabs()
	local made = {}
	for i, name in ipairs(UI.order) do
		local tab = W.NewFrame("Button", "ScalableLootFrameTab" .. i, win, "PanelTabButtonTemplate")
		if not (tab.Left or tab.LeftActive or tab.Text or tab:GetFontString()) then return false end
		tab:SetID(i)
		tab:SetText(name)
		local label = tab.Text or tab:GetFontString()
		local textW = (label and label:GetStringWidth()) or 50
		local width = math.max(TAB_W, math.floor(textW + 40))
		tab.fixedW = width
		callTemplate("PanelTemplates_TabResize", tab, 0, width)
		tab:SetWidth(width)
		if i == 1 then
			tab:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 14, 2)
		else
			tab:SetPoint("LEFT", made[i - 1], "RIGHT", tabSpacing(), 0)
		end
		tab:SetScript("OnClick", function()
			if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
			UI:ShowPage(name)
		end)
		made[i] = tab
		tabsByName[name] = tab
	end
	win.Tabs = made
	win.numTabs = #made
	return true
end

-- Modern: eigene flache Reiter unter dem Fenster
local function flatTabs()
	local made = {}
	for i, name in ipairs(UI.order) do
		local tab = W.Button(win, name, TAB_W, 24)
		tab.modernTab = true
		if i == 1 then
			tab:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 14, -2)
		else
			tab:SetPoint("LEFT", made[i - 1], "RIGHT", 4, 0)
		end
		tab:SetScript("OnClick", function() UI:ShowPage(name) end)
		made[i] = tab
		tabsByName[name] = tab
	end
end

-- Modern: eigener Kopf mit Titel, X und Münze
local function flatDecoration()
	W.Fill(win, C.window)
	W.Edge(win, C.boxEdge)
	local head = CreateFrame("Frame", nil, win)
	head:SetPoint("TOPLEFT", 1, -1)
	head:SetPoint("TOPRIGHT", -1, -1)
	head:SetHeight(22)
	W.Fill(head, C.bar)
	local title = W.Label(head, FB.NAME, "GameFontNormal", "CENTER")
	title:SetPoint("CENTER")
	local closeX = W.Button(head, "X", 22, 18)
	closeX:SetPoint("RIGHT", -3, 0)
	closeX:SetScript("OnClick", function() win:Hide() end)
	W.Tip(closeX, "Schließen")
	local coin = win:CreateTexture(nil, "OVERLAY")
	coin:SetTexture(COIN_ICON)
	coin:SetSize(42, 42)
	coin:SetPoint("TOPLEFT", 8, -6)
	coin:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end

---------------------------------------------------------------------------
-- AH-Vergleich: wo ist ein Gegenstand gerade billiger, Fraktions-AH oder neutrales AH?
-- Nur Anzeige, nichts wird gekauft.
---------------------------------------------------------------------------
local compare = { mode = 1, data = {} }
UI.compare = compare
local COMPARE_ROW_H = 20
-- Gebühr beim Wiederverkauf (Angabe von Dave): Fraktions-AH 5 %, neutrales AH 10 %
local SALE_FEE = { faction = 0.05, neutral = 0.10 }
local MIN_GAP_PCT = 5
local MAX_AGE = 30 * 86400
local MODE_WANTS = { "neutral", "faction" } -- 1 = neutral billiger, 2 = Fraktion billiger, 3 = beide

local function otherHouse(house) return house == "neutral" and "faction" or "neutral" end

local function compareRows()
	local hist, realm = FB.History, FB.R
	local rows, newest = {}, { faction = 0, neutral = 0 }
	if not realm then return rows, newest end
	-- nur Gegenstände der eigenen Liste, ohne Archiv
	local ids = {}
	for _, entry in ipairs(FB:Analyse()) do
		if entry.itemID and not entry.archived then ids[entry.itemID] = true end
	end
	local oldest = time() - MAX_AGE
	local qualityOf = C_Item and C_Item.GetItemQualityByID
	for id in pairs(ids) do
		local pf, tf, qf = hist:Price(id, "faction")
		local pn, tn, qn = hist:Price(id, "neutral")
		if tf and tf > newest.faction then newest.faction = tf end
		if tn and tn > newest.neutral then newest.neutral = tn end
		local bothFresh = (tf or 0) > oldest and (tn or 0) > oldest
		if pf and pn and pf >= 100 and pn >= 100 and bothFresh then
			local quality = qualityOf and qualityOf(id)
			if quality ~= 0 then -- graue Gegenstände nicht
				local low, high = math.min(pf, pn), math.max(pf, pn)
				local gapPct = (high - low) / high * 100
				if gapPct >= MIN_GAP_PCT then
					local cheaper = (pn < pf) and "neutral" or "faction"
					if compare.mode == 3 or MODE_WANTS[compare.mode] == cheaper then
						local sellIn = otherHouse(cheaper)
						local profit = high * (1 - SALE_FEE[sellIn]) - low
						rows[#rows + 1] = {
							id = id, pf = pf, tf = tf, qf = qf, pn = pn, tn = tn, qn = qn,
							diff = high - low, pct = gapPct, where = cheaper, q = quality,
							net = profit, netPct = profit / low * 100, sellIn = sellIn,
						}
					end
				end
			end
		end
	end
	table.sort(rows, function(a, b) return a.netPct > b.netPct end)
	return rows, newest
end

local function ageText(t)
	if not t then return "nie" end
	return FB.Ago(time() - t)
end

local function houseLine(name, price, at, count)
	local right = FB.MoneyPlain(price) .. "  " .. ageText(at)
	if count then right = right .. "  · " .. FB.Num(count) .. " St." end
	GameTooltip:AddDoubleLine(name, right, 1, 0.82, 0, 1, 1, 1)
end

local function compareTooltip(row)
	local d = row.item
	if not d then return end
	local hist = FB.History
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(d.id)
	GameTooltip:AddLine(" ")
	houseLine(hist.HouseName("faction"), d.pf, d.tf, d.qf)
	houseLine(hist.HouseName("neutral"), d.pn, d.tn, d.qn)
	GameTooltip:AddDoubleLine("Billiger im", hist.HouseName(d.where) .. " um " .. FB.MoneyPlain(d.diff), 1, 0.82, 0, 0.4, 1, 0.4)
	local fee = SALE_FEE[d.sellIn]
	local dearPrice = (d.where == "neutral") and d.pf or d.pn
	local afterFee = math.floor(dearPrice * (1 - fee) + 0.5)
	GameTooltip:AddDoubleLine("Weiterverkauf im " .. hist.HouseName(d.sellIn),
		string.format("%s nach %d %% Gebühr", FB.MoneyPlain(afterFee), fee * 100), 1, 0.82, 0, 1, 1, 1)
	local plus = d.net >= 0
	local r, g = 1, 0.4
	if plus then r, g = 0.4, 1 end
	GameTooltip:AddDoubleLine("Gewinn je Stück", (plus and "+" or "-") .. FB.MoneyPlain(math.abs(d.net)), 1, 0.82, 0, r, g, 0.4)
	GameTooltip:AddLine("Preis = günstigstes Angebot beim letzten Scan. Prüfe vor dem Kauf, ob es noch da ist. Rechtsklick: Im AH kaufen.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

-- Spalten: Feld, Abstand von rechts, Breite
local COMPARE_COLUMNS = { { "pf", -370, 90 }, { "pn", -275, 90 }, { "diff", -180, 90 }, { "pct", -110, 64 }, { "net", -6, 100 } }

local function makeCompareRow(list)
	local row = CreateFrame("Button", nil, list)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.bg = W.Fill(row, C.rowAlt)
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	row.name = W.Label(row, "", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", 6, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -464, 0)
	row.name:SetWordWrap(false)
	for _, col in ipairs(COMPARE_COLUMNS) do
		local cell = W.Label(row, "", "GameFontHighlightSmall", "RIGHT")
		cell:SetPoint("RIGHT", row, "RIGHT", col[2], 0)
		cell:SetWidth(col[3])
		cell:SetWordWrap(false)
		row[col[1]] = cell
	end
	row:SetScript("OnEnter", compareTooltip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self, mouse)
		if not self.item then return end
		if mouse == "LeftButton" and FB:ShiftItem(self.item.id) then return end
		if FB.AnalyseUI and FB.AnalyseUI.ItemMenu then FB.AnalyseUI.ItemMenu(self, self.item.id) end
	end)
	return row
end

local NO_SHADE = { 0, 0, 0, 0 }
local function greenText(s) return "|cff40ff40" .. s .. "|r" end

local function fillCompareRow(row, d, index)
	row.bg:SetColorTexture(unpack(index % 2 == 0 and C.rowAlt or NO_SHADE))
	local name = FB.ItemName(d.id)
	if not name then
		FB.RequestItem(d.id)
		name = "item:" .. d.id
	end
	local color = d.q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.q]
	if color then row.name:SetText((color.hex or "") .. name .. "|r") else row.name:SetText(name) end
	local factionPrice, neutralPrice = FB.MoneyPlain(d.pf), FB.MoneyPlain(d.pn)
	if d.where == "faction" then factionPrice = greenText(factionPrice) else neutralPrice = greenText(neutralPrice) end
	local function withAge(price, at) return price .. " |cff9d9d9d" .. ageText(at):gsub("^vor ", "") .. "|r" end
	row.pf:SetText(withAge(factionPrice, d.tf))
	row.pn:SetText(withAge(neutralPrice, d.tn))
	row.diff:SetText(FB.MoneyPlain(d.diff))
	row.pct:SetText(string.format("|cff40ff40-%d %%|r", math.floor(d.pct + 0.5)))
	local sign = (d.net > 0) and "|cff40ff40+" or "|cffff6060-"
	row.net:SetText(string.format("%s%s (%+.0f %%)|r", sign, FB.MoneyPlain(math.abs(d.net)), d.netPct))
end

local function refreshCompare()
	if not compare.panel then return end
	local rows, newest = compareRows()
	compare.data = rows
	compare.list:SetData(rows)
	local hist = FB.History
	local function stand(t) return t > 0 and ageText(t) or "keine Daten" end
	compare.status:SetText(string.format("%d Gegenstände · Stand %s: %s · %s: %s", #rows,
		hist.HouseName("faction"), stand(newest.faction), hist.HouseName("neutral"), stand(newest.neutral)))
	compare.empty:SetShown(#rows == 0)
end

local COMPARE_NOTE = "Gegenstände deiner Liste, die in einem Auktionshaus mindestens 5 % billiger sind als im anderen. \"Nach Gebühr\": Gewinn je Stück, wenn du im billigen AH kaufst und im anderen verkaufst (Gebühr Fraktions-AH 5 %, neutrales AH 10 %, ohne Einstellgebühr). Grundlage: eigene Scans (Liste und Komplettscan) der letzten 30 Tage. Grau dahinter: wie alt der Preis ist."
local COMPARE_EMPTY = "Keine Unterschiede gefunden. Für einen Vergleich braucht es Preise aus beiden Auktionshäusern: einmal am Fraktions-AH und einmal am neutralen AH \"Alles scannen\"."

local function factionName()
	local _, localized = UnitFactionGroup("player")
	if UnitFactionGroup("player") and localized then return localized end
	return "Fraktion"
end

local function buildCompare(parent)
	local panel = CreateFrame("Frame", "ScalableLootCompare", parent)
	panel:SetAllPoints(parent)
	panel:SetFrameLevel(parent:GetFrameLevel() + 50)
	panel:SetToplevel(true)
	if UISpecialFrames then table.insert(UISpecialFrames, "ScalableLootCompare") end
	panel:EnableMouse(true)
	W.Fill(panel, C.window)
	W.Edge(panel, C.boxEdge)
	compare.panel = panel
	W.Title(panel, "AH-Vergleich", 12, -10)
	local note = W.Label(panel, COMPARE_NOTE, "GameFontDisableSmall")
	note:SetPoint("TOPLEFT", 12, -30)
	note:SetPoint("RIGHT", -110, 0)
	local hist = FB.History
	local modes = { "Neutral billiger", factionName() .. " billiger", "Beide" }
	local modeSeg = W.Seg(panel, modes, function(i)
		compare.mode = i
		refreshCompare()
	end, { 110, 110, 60 })
	modeSeg:SetPoint("TOPLEFT", 12, -74)
	FB.TT.cmpSeg = modeSeg
	local recalc = W.Button(panel, "Neu berechnen", 110, 20)
	recalc:SetPoint("TOPRIGHT", -12, -74)
	recalc:SetScript("OnClick", refreshCompare)
	local closeButton = W.Button(panel, "Schließen", 90, 22)
	closeButton:SetPoint("TOPRIGHT", -12, -8)
	closeButton:SetScript("OnClick", function() panel:Hide() end)

	-- Kopfzeile der Tabelle
	local header = CreateFrame("Frame", nil, panel)
	header:SetPoint("TOPLEFT", 12, -102)
	header:SetPoint("TOPRIGHT", -12, -102)
	header:SetHeight(18)
	W.Fill(header, C.head)
	local first = W.Label(header, "Gegenstand", "GameFontNormalSmall", "LEFT")
	first:SetPoint("LEFT", 6, 0)
	local titles = { hist.HouseName("faction"), hist.HouseName("neutral"), "Unterschied", "billiger", "nach Gebühr" }
	for i, col in ipairs(COMPARE_COLUMNS) do
		local cell = W.Label(header, titles[i], "GameFontNormalSmall", "RIGHT")
		cell:SetPoint("RIGHT", header, "RIGHT", col[2] - 18, 0)
		cell:SetWidth(col[3])
	end

	compare.list = W.List(panel, COMPARE_ROW_H, makeCompareRow, fillCompareRow)
	FB.TT.cmpList = compare.list
	FB.TT.cmpHead = header
	compare.list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
	compare.list:SetPoint("BOTTOMRIGHT", -12, 30)
	compare.status = W.Label(panel, "", "GameFontDisableSmall")
	compare.status:SetPoint("BOTTOMLEFT", 14, 10)
	compare.status:SetPoint("RIGHT", -14, 0)
	compare.empty = W.Label(panel, COMPARE_EMPTY, "GameFontDisable", "CENTER")
	compare.empty:SetPoint("CENTER")
	compare.empty:SetWidth(420)

	-- liegt über dem Seitenbereich: aktuelle Seite solange ausblenden
	panel:SetScript("OnShow", function()
		for _, page in pairs(UI.pages) do
			if page.frame then page.frame:Hide() end
		end
		W.CloseMenu()
		refreshCompare()
	end)
	panel:SetScript("OnHide", function()
		local page = UI.pages[UI.current]
		if page and page.frame then page.frame:Show() end
	end)
	panel:Hide()
	return panel
end

---------------------------------------------------------------------------
-- Fenster aufbauen
---------------------------------------------------------------------------
local function dragArea(parent, left, right, top, height)
	local area = CreateFrame("Frame", nil, parent)
	area:SetPoint("TOPLEFT", left, top)
	area:SetPoint("TOPRIGHT", right, top)
	area:SetHeight(height)
	area:EnableMouse(true)
	area:RegisterForDrag("LeftButton")
	area:SetScript("OnDragStart", beginMove)
	area:SetScript("OnDragStop", endMove)
	return area
end

local function barButton(parent, text, width, tipTitle, tipText, onClick)
	local button = W.Button(parent, text, width, 20)
	button:SetScript("OnClick", onClick)
	W.Tip(button, tipTitle, tipText)
	return button
end

local function makeWindow()
	if win then return end
	W.ApplyStyle()
	if W.Classic() then
		win, usesGameFrame = gameFrame()
	else
		win = CreateFrame("Frame", "ScalableLootFrame", UIParent)
	end
	win:SetSize(savedSize())
	anchorFree()
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:SetResizable(true)
	limitSize(MIN_W, MIN_H)
	win:EnableMouse(true)
	win:Hide()
	if not usesGameFrame then flatDecoration() end
	tinsert(UISpecialFrames, "ScalableLootFrame")

	dragArea(win, 58, -28, 0, 22)
	-- „?“ für die Führungen: oben rechts unter dem X
	local helpButton = W.Button(win, "?", 24, 20)
	helpButton:SetPoint("TOPRIGHT", -6, -24)
	helpButton:SetFrameLevel(win:GetFrameLevel() + 10)
	helpButton:SetScript("OnClick", function(self) if FB.Tour then FB.Tour.Menu(self) end end)
	W.Tip(helpButton, "Bedienung", "Führungen durch das echte Fenster: Liste, Gegenstand, Portfolio, Kaufgelegenheiten, Preiswarnung, Fenster, AH-Vergleich.")
	local bar = dragArea(win, 58, -34, -24, 30)

	if usesGameFrame then usesGameTabs = gameTabs() end
	if not usesGameTabs then flatTabs() end

	-- Knopfleiste links: AH-Umschalter, AH-Vergleich
	local hist = FB.History
	-- Der Vergleich zeigt beide Häuser: ein Klick auf ein AH schließt ihn (und die Optionen) und wechselt zu diesem AH (seit 1.6.1)
	local houseSeg = W.Seg(bar, { hist.HouseName("faction"), hist.HouseName("neutral") }, function(i)
		if compare.panel and compare.panel:IsShown() then compare.panel:Hide() end
		hist:SetHouse((i == 2) and "neutral" or "faction")
		-- Aus den Optionen heraus: zurück zur Hauptseite mit dem gewählten AH (seit 1.6.3)
		if UI.current ~= "Analyse" and UI.pages.Analyse then UI:ShowPage("Analyse") end
	end, { 96, 96 })
	houseSeg:SetPoint("LEFT", 0, 0)
	W.Tip(houseSeg, "Auktionshaus", "Zeigt Preise und Verlauf getrennt für das Auktionshaus deiner Fraktion und das neutrale (Gadgetzan, Beutebucht, Ewige Warte). Am offenen Auktionshaus wird automatisch das richtige gewählt.")
	UI.houseSeg = houseSeg
	local leftEdge = houseSeg:GetWidth() + 6
	local compareButton = W.Button(bar, "AH-Vergleich", 96, 20)
	compareButton:SetPoint("LEFT", leftEdge, 0)
	compareButton:SetScript("OnClick", function()
		if not compare.panel then buildCompare(pageArea) end
		compare.panel:SetShown(not compare.panel:IsShown())
	end)
	W.Tip(compareButton, "AH-Vergleich", "Gegenstände deiner Liste, die im neutralen Auktionshaus oder im Auktionshaus deiner Fraktion billiger sind, mit beiden Preisen, dem Unterschied und dem Alter der Daten.")
	UI.cmpBtn = compareButton
	FB.TT.cmpBtn = compareButton
	FB.TT.houseSeg = houseSeg
	leftEdge = leftEdge + compareButton:GetWidth() + 6

	-- Knopfleiste rechts: Andocken, Aktualisieren, Alles scannen
	local dockButton = barButton(bar, "Andocken", 90, "Andocken",
		"Setzt Kaboom Capital wieder rechts neben das Auktionshaus. Zum Lösen das Fenster einfach am Titel wegziehen.",
		function()
			dockRefused = false
			dock()
		end)
	dockButton:SetPoint("RIGHT", -4, 0)
	UI.dockBtn = dockButton
	FB.TT.dockBtn = dockButton
	local scanButton = barButton(bar, "Aktualisieren", 100, "Jetzt aktualisieren",
		"Fragt alle Gegenstände deiner Liste sofort im offenen Auktionshaus ab, statt auf die nächste Runde (alle 10 Minuten) zu warten.",
		function() if FB:ScanNow() then refreshStatus() end end)
	scanButton:SetPoint("RIGHT", dockButton, "LEFT", -6, 0)
	UI.scanBtn = scanButton
	FB.TT.scanBtn = scanButton
	local fullButton = barButton(bar, "Alles scannen", 104, "Komplettscan",
		"Liest alle Auktionen des offenen Auktionshauses auf einmal, damit jeder Gegenstand einen Preis und Trend bekommt. Das Spiel erlaubt das alle 15 Minuten. Beim Öffnen des AH läuft er automatisch, wenn der letzte länger als eine Stunde her ist.",
		function()
			FB:FullScan(true)
			refreshStatus()
		end)
	fullButton:SetPoint("RIGHT", scanButton, "LEFT", -6, 0)
	UI.fullBtn = fullButton
	FB.TT.fullBtn = fullButton
	statusLine = W.Label(bar, "", "GameFontHighlightSmall", "RIGHT")
	statusLine:SetPoint("RIGHT", fullButton, "LEFT", -12, 0)
	statusLine:SetPoint("LEFT", leftEdge + 10, 0)
	statusLine:SetWordWrap(false)

	pageArea = CreateFrame("Frame", nil, win)
	pageArea:SetPoint("TOPLEFT", 12, -60)
	pageArea:SetPoint("BOTTOMRIGHT", -10, 12)

	-- Größe ziehen unten rechts
	local grip = CreateFrame("Button", nil, win)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(win:GetFrameLevel() + 20)
	local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
	grip:SetNormalTexture(GRIP .. "Up")
	grip:SetHighlightTexture(GRIP .. "Highlight")
	grip:SetPushedTexture(GRIP .. "Down")
	grip:SetScript("OnMouseDown", function() win:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function()
		win:StopMovingOrSizing()
		rememberPlace()
	end)

	for _, name in ipairs(UI.order) do
		local page = UI.pages[name]
		page.frame = CreateFrame("Frame", nil, pageArea)
		page.frame:SetAllPoints(pageArea)
		page.frame:Hide()
		page.buildOk = FB.Call("Aufbau " .. name, page.build, page.frame)
	end

	-- 10-mal pro Sekunde: Seite auffrischen, Knöpfe und Status nachführen
	local sinceTick = 0
	local function tick(_, elapsed)
		sinceTick = sinceTick + elapsed
		if sinceTick < 0.1 then return end
		sinceTick = 0
		local page = UI.pages[UI.current]
		if page and page.refresh then page.refresh(false) end
		dockButton:SetShown(auctionHouseOnScreen() and not isDocked and FB.opt.dock ~= false)
		if FB.Scan.ahOpen then scanButton:Enable() else scanButton:Disable() end
		if FB.FullScanReady and FB:FullScanReady() then fullButton:Enable() else fullButton:Disable() end
		local wanted = (FB.History.house == "neutral") and 2 or 1
		if houseSeg.index ~= wanted then houseSeg:Select(wanted) end
		refreshStatus()
	end
	win:SetScript("OnUpdate", FB.SafeUpdate(function() return "Seite " .. tostring(UI.current) end, tick))
	win:HookScript("OnShow", function()
		FB:Fire("WINDOW_OPEN")
		if auctionHouseOnScreen() then dock() end
		FB:SetActive(true)
		UI:ShowPage(UI.current)
	end)
	win:HookScript("OnHide", function()
		FB:SetActive(false)
		W.CloseMenu()
	end)
	UI.frame = win
end

---------------------------------------------------------------------------
-- Öffnen und Schließen
---------------------------------------------------------------------------
function FB:ShowWindow(page)
	if not FB.R then return end
	makeWindow()
	if page then UI.current = page end
	if not win:IsShown() then
		win:Show()
		return
	end
	if auctionHouseOnScreen() and not isDocked then dock() end
	UI:ShowPage(UI.current)
end

function FB:ToggleWindow()
	if win and win:IsShown() then
		win:Hide()
	else
		self:ShowWindow()
	end
end

function FB:ShowStandardAH() end
function FB:WindowShown() return win and win:IsShown() end

FB:On("AUCTION_HOUSE_SHOW", function()
	C_Timer.After(0, function()
		addAuctionHouseTab()
		dockRefused = false
		if win and win:IsShown() then dock() end
	end)
end)
FB:On("AUCTION_HOUSE_CLOSED", function()
	dockRefused = false
	if win then release() end
end)
FB:On("ADDON_LOADED", function(name)
	if name == "Blizzard_AuctionHouseUI" then addAuctionHouseTab() end
end)
