-- AUTOMATISCH ERZEUGT aus KaboomCapital/Peek.lua mit tools/make-lite.py – nicht von Hand ändern,
-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.
if KaboomCapitalLiteOff then return end
-- Kaboom Capital: AH-Vorschau (seit 1.9.0, eigene Datei seit 1.11.0). Klickt man im Auktionshaus einen Artikel an,
-- zeigt ein kleines Fenster rechts am AH dessen Preisverlauf (Linie oder Balken). Ist das Capital-Fenster offen,
-- springt Capital selbst zum Artikel (FB.ShowItem aus Analyse.lua). Nur Anzeige, kauft nichts.
-- Wird auch für Kaboom Capital Lite übernommen (tools/make-lite.py): dort gibt es kein FB.ShowItem/Fenster.
local FB = KaboomCapitalLiteFB
local W = FB.W
local C = W.C
local H = FB.History
local Label = W.Label

local function showInCapital(id)
	if FB.ShowItem then FB.ShowItem(id) end
end
local function windowShown()
	return FB.WindowShown and FB:WindowShown() and FB.ShowItem and true or false
end

local Peek = { range = 2 }
FB.AHPeek = Peek
local PEEK_W, PEEK_H = 320, 210
local function peekGold(v)
	if not v then return "-" end
	if math.abs(v) < 10000 then return FB.MoneyPlain(v) end
	return FB.Num(v / 10000) .. "g"
end

local function buildPeek()
	if Peek.frame then return Peek.frame end
	local f = CreateFrame("Frame", "KaboomCapitalLitePeek", UIParent)
	f:SetSize(PEEK_W, PEEK_H)
	f:SetFrameStrata("HIGH")
	f:EnableMouse(true)
	local box = W.Box(f)
	box:SetAllPoints()
	local close = W.NewFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() f:Hide() end)
	Peek.icon = f:CreateTexture(nil, "ARTWORK")
	Peek.icon:SetSize(22, 22)
	Peek.icon:SetPoint("TOPLEFT", 8, -8)
	Peek.name = Label(f, "", "GameFontNormal")
	Peek.name:SetPoint("LEFT", Peek.icon, "RIGHT", 6, 0)
	Peek.name:SetPoint("RIGHT", -86, 0)
	Peek.name:SetWordWrap(false)
	Peek.info = Label(f, "", "GameFontHighlightSmall")
	Peek.info:SetPoint("TOPLEFT", 8, -36)
	Peek.info:SetPoint("RIGHT", -8, 0)
	Peek.info:SetWordWrap(false)
	Peek.seg = W.Seg(f, { "24 Std", "7 Tage", "30 Tage" }, function(i)
		Peek.range = i
		Peek:Draw()
	end, { 56, 60, 64 })
	Peek.seg:SetPoint("BOTTOMLEFT", 8, 8)
	Peek.seg:Select(Peek.range)
	-- Linie oder Balken (seit 1.10.0, gemerkt in opt.ahPeekBars)
	local style = W.Button(f, "Balken", 52, 18)
	style:SetPoint("TOPRIGHT", -28, -7) -- oben im Kopf neben dem X (seit 1.10.1)
	style:SetScript("OnClick", function(self)
		FB.opt.ahPeekBars = not FB.opt.ahPeekBars or nil
		self:SetText(FB.opt.ahPeekBars and "Linie" or "Balken")
		Peek:Draw()
	end)
	style:SetText(FB.opt.ahPeekBars and "Linie" or "Balken")
	W.Tip(style, "Darstellung", "Umschalten zwischen Linie und Balken.")
	if FB.ShowItem and FB.ShowWindow then
		local open = W.Button(f, "In Capital", 80, 20)
		open:SetPoint("BOTTOMRIGHT", -8, 8)
		open:SetScript("OnClick", function()
			local id = Peek.id
			f:Hide()
			FB:ShowWindow("Analyse")
			C_Timer.After(0, function() FB.Call("AH-Vorschau", showInCapital, id) end)
		end)
		W.Tip(open, "In Capital öffnen", "Öffnet Kaboom Capital mit diesem Gegenstand. Solange Capital offen ist, springt es beim Anklicken im AH selbst mit.")
	end
	Peek.chart = W.Chart(f)
	Peek.chart:SetPoint("TOPLEFT", 8, -54)
	Peek.chart:SetPoint("BOTTOMRIGHT", -4, 34)
	f:Hide()
	Peek.frame = f
	return f
end

function Peek:Draw()
	local id = self.id
	if not (id and self.frame) then return end
	local house = H.house or "faction"
	local vals, xl, n = {}, {}, 0
	local now = FB.HourNow()
	if self.range == 1 then
		n = 24
		local rows = H:Series(id, now - 23, now, house)
		for k = 1, 24 do
			local r = rows[k]
			vals[k] = r and (r.avg or r.min) or nil
			if (k - 1) % 6 == 0 or k == 24 then xl[#xl + 1] = { k, date("%H", (now - 24 + k) * 3600) .. " Uhr" } end
		end
	else
		n = self.range == 2 and 7 or 30
		vals = H:Daily(id, n, house)
		local today = now - (tonumber(date("%H")) or 0)
		local every = n == 7 and 1 or 6
		for k = 1, n do
			local h = today - (n - k) * 24 + 12
			if (k - 1) % every == 0 or k == n then
				xl[#xl + 1] = { k, n == 7 and FB.DAYS[FB.Weekday(h)] or date("%d.%m.", h * 3600) }
			end
		end
	end
	local any = false
	for k = 1, n do if vals[k] then any = true break end end
	if not any then
		self.chart:SetSpec({ empty = "Noch kein Verlauf für diesen Gegenstand." })
		return
	end
	local spec = { n = n, yFormat = peekGold, xLabels = xl }
	if FB.opt.ahPeekBars then
		-- Balken wie im Tooltip-Trend: unten nicht bei 0 anfangen, sonst sieht man die Unterschiede nicht
		local low, high
		for k = 1, n do
			local v = vals[k]
			if v then low = math.min(low or v, v) high = math.max(high or v, v) end
		end
		spec.bars = { { vals = vals, color = { 0.25, 0.75, 0.30, 0.9 }, gap = true } }
		spec.yMin = math.max(0, low - math.max((high - low) * 0.35, low * 0.05))
	else
		spec.lines = { { vals = vals, color = C.gold, dots = n <= 30 } }
	end
	self.chart:SetSpec({
		n = spec.n, lines = spec.lines, bars = spec.bars, yMin = spec.yMin,
		yFormat = peekGold, xLabels = xl,
		hover = function(i) return { FB.ItemName(id) or "", { "Preis", vals[i] and FB.MoneyPlain(vals[i]) or "-" } } end,
	})
end

function Peek:Show(id)
	if not id or FB.opt.ahPeek == false then return end
	local ah = _G.AuctionHouseFrame
	if not (ah and ah:IsShown()) then return end
	local f = buildPeek()
	self.id = id
	H.useFull[id] = true
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", ah, "TOPRIGHT", 4, 0)
	self.icon:SetTexture(FB.ItemIcon(id) or W.QUESTION)
	self.name:SetText(FB.ItemName(id) or ("item:" .. id))
	local price, seenAt, supply = H:Price(id, H.house)
	local parts = {}
	parts[#parts + 1] = "Jetzt " .. (price and FB.MoneyPlain(price) or "-")
	local w = H:Stats(id, 168, H.house)
	if w and w.avg then parts[#parts + 1] = "Ø 7 Tage " .. FB.MoneyPlain(w.avg) end
	if supply then parts[#parts + 1] = "Bestand " .. FB.Num(supply) end
	if seenAt then parts[#parts + 1] = "|cff9d9d9d" .. FB.Ago(time() - seenAt) .. "|r" end
	self.info:SetText(table.concat(parts, "  ·  "))
	f:Show()
	self:Draw()
end

-- Angeklickter Artikel im AH: Capital offen → dorthin springen, sonst Vorschau zeigen
local peekHooked
local function onAHSelect(_, result)
	local id = result and result.itemKey and result.itemKey.itemID
	if not id then return end
	if windowShown() then
		if Peek.frame then Peek.frame:Hide() end
		showInCapital(id)
	else
		Peek:Show(id)
	end
end
local function hookAH()
	local ah = _G.AuctionHouseFrame
	if peekHooked or not (ah and ah.SelectBrowseResult) then return end
	peekHooked = true
	hooksecurefunc(ah, "SelectBrowseResult", function(...) FB.Call("AH-Vorschau", onAHSelect, ...) end)
end
FB:On("AUCTION_HOUSE_SHOW", hookAH)
FB:On("ADDON_LOADED", function(name) if name == "Blizzard_AuctionHouseUI" then hookAH() end end)
FB:On("AUCTION_HOUSE_CLOSED", function() if Peek.frame then Peek.frame:Hide() end end)
FB:Listen("WINDOW_OPEN", function()
	if Peek.frame and Peek.frame:IsShown() then
		local id = Peek.id
		Peek.frame:Hide()
		C_Timer.After(0, function() FB.Call("AH-Vorschau", showInCapital, id) end)
	end
end)
-- neue Daten (Abfrage, Komplettscan, Stöbern): offene Vorschau auffrischen
FB:Listen("DATA", function()
	if Peek.frame and Peek.frame:IsShown() and Peek.id then FB.Call("AH-Vorschau", Peek.Show, Peek, Peek.id) end
end)
