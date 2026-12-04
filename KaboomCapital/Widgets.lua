-- ScalableLoot UI-Baukasten (seit 1.2.0 neu geschrieben)
-- Ziele: gleiche Schnittstelle und Optik, weniger Arbeit pro Bild:
--  * Diagramme zeichnen nur, wenn sie sichtbar sind, und höchstens einmal pro Bild
--  * Maus-Abfrage im Diagramm läuft nur, solange die Maus darüber ist
--  * Rahmenlinien rechnen ihre Pixelbreite nur neu, wenn sich die Skalierung ändert
local FB = ScalableLoot
local AH = C_AuctionHouse
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt
local unpack, ipairs, pairs, type = unpack, ipairs, pairs, type

local W = {}
FB.W = W
W.QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
W.LINE_TEX = "Interface\\AddOns\\KaboomCapital\\Media\\line"
W.DOT_TEX = "Interface\\AddOns\\KaboomCapital\\Media\\dot"

---------------------------------------------------------------------------
-- Farben und Stil
---------------------------------------------------------------------------
local MODERN = {
	window = { 0.055, 0.06, 0.07, 0.98 }, bar = { 0.085, 0.09, 0.105, 1 },
	box = { 0.075, 0.08, 0.09, 1 }, boxEdge = { 0.22, 0.24, 0.27, 1 },
	head = { 1, 1, 1, 0.05 }, rowAlt = { 1, 1, 1, 0.025 },
	rowSel = { 1, 0.82, 0, 0.14 }, rowGood = { 0.25, 0.85, 0.35, 0.14 },
	btn = { 0.12, 0.125, 0.14, 1 }, btnEdge = { 0.34, 0.36, 0.4, 1 },
	input = { 0.03, 0.035, 0.04, 1 }, inputEdge = { 0.26, 0.28, 0.31, 1 },
	focusEdge = { 1, 0.82, 0, 0.9 },
	green = { 0.13, 0.42, 0.18, 1 }, greenEdge = { 0.35, 0.9, 0.45, 1 },
	red = { 0.38, 0.1, 0.1, 1 }, redEdge = { 0.85, 0.3, 0.3, 1 },
	amber = { 0.35, 0.27, 0.05, 1 }, amberEdge = { 1, 0.82, 0, 1 },
	gold = { 1, 0.82, 0, 1 }, grid = { 1, 1, 1, 0.07 },
	lineBlue = { 0.35, 0.64, 1, 1 }, barBlue = { 0.35, 0.64, 1, 0.45 },
	up = { 0.25, 0.81, 0.44, 0.85 }, down = { 1, 0.37, 0.29, 0.85 },
	gap = { 0.2, 0.22, 0.25, 1 }, marker = { 1, 1, 1, 0.25 },
	estimate = { 1, 0.45, 0.75, 0.9 },
}
local CLASSIC = {
	box = { 0.035, 0.03, 0.025, 0.9 }, boxEdge = { 0.42, 0.35, 0.22, 1 },
	head = { 1, 0.82, 0, 0.06 }, rowAlt = { 1, 0.9, 0.7, 0.035 },
	rowSel = { 1, 0.82, 0, 0.18 }, btn = { 0.16, 0.12, 0.08, 1 },
	btnEdge = { 0.45, 0.37, 0.24, 1 }, input = { 0, 0, 0, 0.8 },
	inputEdge = { 0.42, 0.35, 0.22, 1 }, grid = { 1, 0.9, 0.6, 0.08 },
	gap = { 0.3, 0.26, 0.2, 1 },
}
-- C bleibt dieselbe Tabelle, andere Dateien halten Verweise darauf
local C = {}
for k, v in pairs(MODERN) do C[k] = v end
W.C = C

W.STYLES = { { key = "classic", text = "Klassisch" }, { key = "modern", text = "Modern" } }
function W.Style() return (FB.opt and FB.opt.style) or "classic" end
function W.Classic() return (W.UIStyle or W.Style()) == "classic" end
function W.ApplyStyle()
	W.UIStyle = W.Style()
	for k, v in pairs(MODERN) do C[k] = v end
	if W.UIStyle == "classic" then
		for k, v in pairs(CLASSIC) do C[k] = v end
	end
end

function W.NewFrame(kind, name, parent, template)
	if template then
		local ok, f = pcall(CreateFrame, kind, name, parent, template)
		if ok and f then return f end
	end
	return CreateFrame(kind, name, parent)
end

---------------------------------------------------------------------------
-- Schriften (skalierte Kopien der Blizzard-Schriften)
---------------------------------------------------------------------------
W.SMALL_BONUS = 0.1
local fonts = {}
local fitList, layoutList = {}, {}

local function rescale(e)
	local path, size, flags = e.base:GetFont()
	if not (path and size) then return end
	local s = (FB.opt and FB.opt.fontScale) or 1
	if e.small then s = s + W.SMALL_BONUS end
	e.obj:SetFont(path, size * s, flags or "")
end

function W.F(name)
	name = name or "GameFontNormal"
	local e = fonts[name]
	if e then return e.obj end
	local base = _G[name]
	if not (base and base.GetFont) then return name end
	e = { base = base, obj = CreateFont("ScalableLoot_" .. name), small = name:find("Small", 1, true) ~= nil }
	e.obj:CopyFontObject(base)
	fonts[name] = e
	rescale(e)
	return e.obj
end

function W.ApplyFontScale()
	for _, e in pairs(fonts) do rescale(e) end
	for i = 1, #fitList do fitList[i]:Fit() end
	for i = 1, #layoutList do layoutList[i]:Layout() end
end

---------------------------------------------------------------------------
-- Grundbausteine
---------------------------------------------------------------------------
function W.Label(parent, text, font, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(W.F(font))
	fs:SetJustifyH(justify or "LEFT")
	fs:SetText(text or "")
	return fs
end
local Label = W.Label

function W.Fill(frame, color, layer)
	local t = frame:CreateTexture(nil, layer or "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(unpack(color))
	return t
end
local Fill = W.Fill

local PixelUtil = PixelUtil
local function onePixel(region)
	local get = PixelUtil and PixelUtil.GetNearestPixelSize
	if get and region.GetEffectiveScale then
		local ok, v = pcall(get, 1, region:GetEffectiveScale(), 1)
		if ok and v and v > 0 then return v end
	end
	return 1
end
W.OnePixel = onePixel

-- Vier 1-Pixel-Linien; Breite wird nur neu gesetzt, wenn sich die Pixelgröße ändert
local function edgeSize(frame)
	local e = frame.slEdge
	local px = onePixel(frame)
	if e.px == px then return end
	e.px = px
	e[1]:SetHeight(px) e[2]:SetHeight(px)
	e[3]:SetWidth(px) e[4]:SetWidth(px)
end
local function setEdge(frame, c)
	local e = frame.slEdge
	for i = 1, 4 do e[i]:SetColorTexture(unpack(c)) end
end
function W.Edge(frame, color)
	local e = {}
	local pts = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT" }
	for i = 1, 4 do
		local t = frame:CreateTexture(nil, "BORDER")
		t:SetPoint(pts[i * 2 - 1])
		t:SetPoint(pts[i * 2])
		e[i] = t
	end
	frame.slEdge = e
	frame.SetEdge = setEdge
	edgeSize(frame)
	frame:HookScript("OnShow", edgeSize)
	setEdge(frame, color)
end
local Edge = W.Edge

function W.Box(parent)
	if W.Classic() then
		local f = W.NewFrame("Frame", nil, parent, "InsetFrameTemplate")
		if f.NineSlice or f.Bg then
			f.bg = f.Bg
			local shade = f:CreateTexture(nil, "BACKGROUND", nil, 2)
			shade:SetAllPoints()
			shade:SetColorTexture(0, 0, 0, 0.45)
			return f
		end
		f.bg = Fill(f, C.box)
		Edge(f, C.boxEdge)
		return f
	end
	local f = CreateFrame("Frame", nil, parent)
	f.bg = Fill(f, C.box)
	Edge(f, C.boxEdge)
	return f
end

---------------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------------
local function fitButton(self)
	local fs = self:GetFontString()
	self:SetWidth(max(self.baseW, (fs and fs:GetStringWidth() or 0) + self.padW))
end

-- gemeinsame SetText-Hülle: Text setzen, dann Breite anpassen
local function wrapSetText(b)
	local raw = b.SetText
	b.SetText = function(self, t)
		raw(self, t)
		self:Fit()
	end
end

local function lookClassic(self, fill)
	if fill and fill[1] == 1 and fill[2] and fill[2] > 0.5 then
		self:LockHighlight()
	else
		self:UnlockHighlight()
	end
end
local function lookModern(self, fill, edge)
	self.bg:SetColorTexture(unpack(fill or C.btn))
	self:SetEdge(edge or C.btnEdge)
end
local function noop() end

local function classicButton(parent, w, h, name)
	local b = W.NewFrame("Button", name, parent, "UIPanelButtonTemplate")
	if not (b.Left or b.Middle or b:GetNormalTexture()) then return nil end
	b:SetSize(w or 80, h or 22)
	if not b:GetFontString() then
		local fs = b:CreateFontString(nil, "OVERLAY")
		fs:SetPoint("CENTER")
		b:SetFontString(fs)
	end
	b:SetNormalFontObject(W.F("GameFontNormalSmall"))
	b:SetHighlightFontObject(W.F("GameFontHighlightSmall"))
	b:SetDisabledFontObject(W.F("GameFontDisableSmall"))
	b.classic = true
	b.padW = 20
	b.SetEdge = noop
	b.SetLook = lookClassic
	return b
end

local function modernButton(parent, w, h, name)
	local b = CreateFrame("Button", name, parent)
	b:SetSize(w or 80, h or 22)
	b.bg = Fill(b, C.btn)
	Edge(b, C.btnEdge)
	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetPoint("CENTER")
	b:SetFontString(fs)
	b:SetNormalFontObject(W.F("GameFontHighlightSmall"))
	b:SetHighlightFontObject(W.F("GameFontHighlightSmall"))
	b:SetDisabledFontObject(W.F("GameFontDisableSmall"))
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	b:SetPushedTextOffset(1, -1)
	b.padW = 14
	b.SetLook = lookModern
	return b
end

function W.Button(parent, text, w, h, name)
	local b = W.Classic() and classicButton(parent, w, h, name) or modernButton(parent, w, h, name)
	b.baseW = w or 80
	b.Fit = fitButton
	wrapSetText(b)
	fitList[#fitList + 1] = b
	b:SetText(text or "")
	return b
end

---------------------------------------------------------------------------
-- Eingaben
---------------------------------------------------------------------------
local function focusOn(self) self:SetEdge(C.focusEdge) end
local function focusOff(self) self:SetEdge(C.inputEdge) end

function W.Input(parent, w, numeric, letters)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w or 120, 22)
	e:SetAutoFocus(false)
	e:SetFontObject(W.F("GameFontHighlightSmall"))
	e:SetTextInsets(6, 6, 0, 0)
	e:SetMaxLetters(letters or 200)
	if numeric then
		e:SetNumeric(true)
		e:SetJustifyH("RIGHT")
	end
	Fill(e, C.input)
	Edge(e, C.inputEdge)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusGained", focusOn)
	e:SetScript("OnEditFocusLost", focusOff)
	return e
end

function W.Placeholder(edit, text)
	local p = Label(edit, text, "GameFontDisableSmall")
	p:SetPoint("LEFT", 6, 0)
	p:SetPoint("RIGHT", -6, 0)
	p:SetWordWrap(false)
	local function refresh() p:SetShown(not edit:HasFocus() and edit:GetText() == "") end
	edit:HookScript("OnTextChanged", refresh)
	edit:HookScript("OnEditFocusGained", refresh)
	edit:HookScript("OnEditFocusLost", refresh)
	refresh()
	return p
end

-- Leeren-Knopf für Suchfelder (wie SearchBoxTemplate): kleines X rechts im Feld, nur sichtbar mit Text.
-- Esc leert erst das Feld, ein zweites Esc verlässt es.
function W.SearchClear(edit)
	local b = CreateFrame("Button", nil, edit)
	b:SetSize(14, 14)
	b:SetPoint("RIGHT", -4, 0)
	local t = b:CreateTexture(nil, "ARTWORK")
	t:SetAllPoints()
	t:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
	t:SetAlpha(0.6)
	b:SetScript("OnEnter", function() t:SetAlpha(1) end)
	b:SetScript("OnLeave", function() t:SetAlpha(0.6) end)
	b:SetScript("OnMouseDown", function() t:SetPoint("TOPLEFT", 1, -1) t:SetPoint("BOTTOMRIGHT", 1, -1) end)
	b:SetScript("OnMouseUp", function() t:ClearAllPoints() t:SetAllPoints() end)
	b:SetScript("OnClick", function()
		edit:SetText("")
		edit:ClearFocus()
	end)
	local l, _, tp, bt = edit:GetTextInsets()
	edit:SetTextInsets(l or 6, 22, tp or 0, bt or 0)
	local function refresh() b:SetShown((edit:GetText() or "") ~= "") end
	edit:HookScript("OnTextChanged", refresh)
	edit:SetScript("OnEscapePressed", function(self)
		if (self:GetText() or "") ~= "" then self:SetText("") else self:ClearFocus() end
	end)
	refresh()
	edit.clearButton = b
	return b
end

local function checkLabel(self, t)
	self.label:SetText(t or "")
	self:SetHitRectInsets(0, -(self.label:GetStringWidth() + 8), -2, -2)
end
function W.Check(parent, text)
	local c = CreateFrame("CheckButton", nil, parent)
	c:SetSize(14, 14)
	Fill(c, C.input)
	Edge(c, C.inputEdge)
	local mark = c:CreateTexture(nil, "ARTWORK")
	mark:SetPoint("TOPLEFT", 3, -3)
	mark:SetPoint("BOTTOMRIGHT", -3, 3)
	mark:SetColorTexture(unpack(C.gold))
	c:SetCheckedTexture(mark)
	local hl = c:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.1)
	c.label = Label(c, "", "GameFontHighlightSmall")
	c.label:SetPoint("LEFT", c, "RIGHT", 6, 0)
	c.SetLabel = checkLabel
	c:SetLabel(text)
	return c
end

local COINS = { { "g", 80, "UI-GoldIcon", 6 }, { "s", 54, "UI-SilverIcon", 2 }, { "c", 54, "UI-CopperIcon", 2 } }
function W.MoneyInput(parent)
	local m = CreateFrame("Frame", nil, parent)
	m:SetSize(196, 22)
	local prev
	for _, def in ipairs(COINS) do
		local e = W.Input(m, def[2], true, def[4])
		e:SetTextInsets(4, 18, 0, 0)
		local icon = e:CreateTexture(nil, "OVERLAY")
		icon:SetTexture("Interface\\MoneyFrame\\" .. def[3])
		icon:SetSize(12, 12)
		icon:SetPoint("RIGHT", -4, 0)
		if prev then
			e:SetPoint("LEFT", prev, "RIGHT", 4, 0)
			local nextBox = e
			prev:SetScript("OnTabPressed", function() nextBox:SetFocus() end)
		else
			e:SetPoint("LEFT")
		end
		m[def[1]] = e
		prev = e
	end
	function m:Get() return FB.JoinMoney(self.g:GetText(), self.s:GetText(), self.c:GetText()) end
	function m:Set(v)
		v = tonumber(v) or 0
		if v <= 0 then
			self.g:SetText("") self.s:SetText("") self.c:SetText("")
			return
		end
		local g, s, c = FB.SplitMoney(v)
		self.g:SetText(g > 0 and g or "")
		self.s:SetText((g > 0 or s > 0) and s or "")
		self.c:SetText(c)
	end
	return m
end

---------------------------------------------------------------------------
-- Umschalter (Segmente), Titel, Hinweis
---------------------------------------------------------------------------
local SEG_ON = { 1, 0.82, 0, 0.14 }
local function segLayout(self)
	local x = 0
	for _, b in ipairs(self.buttons) do
		b:ClearAllPoints()
		b:SetPoint("LEFT", x, 0)
		x = x + b:GetWidth() + 3
	end
	self:SetSize(x, 20)
end
local function segSelect(self, i)
	self.index = i
	for k, b in ipairs(self.buttons) do
		local on = k == i
		if on then b:SetLook(SEG_ON, C.gold) else b:SetLook() end
		-- klassisch: gewählt = weiß; modern: gewählt = gold
		local bright = (on and b.classic) or (not on and not b.classic)
		b:SetNormalFontObject(W.F(bright and "GameFontHighlightSmall" or "GameFontNormalSmall"))
	end
end
function W.Seg(parent, labels, onSelect, widths)
	local f = CreateFrame("Frame", nil, parent)
	f.buttons = {}
	f.Layout, f.Select = segLayout, segSelect
	for i, text in ipairs(labels) do
		local b = W.Button(f, text, (widths and widths[i]) or (#text * 6 + 22), 20)
		b:SetScript("OnClick", function()
			f:Select(i)
			if onSelect then onSelect(i) end
		end)
		f.buttons[i] = b
	end
	f:Layout()
	layoutList[#layoutList + 1] = f
	f:Select(1)
	return f
end

function W.Title(parent, text, x, y)
	local l = Label(parent, text, "GameFontNormal")
	l:SetPoint("TOPLEFT", x or 10, y or -9)
	return l
end

local function tipEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(self.slTipTitle)
	if self.slTipText then GameTooltip:AddLine(self.slTipText, 1, 1, 1, true) end
	GameTooltip:Show()
end
local function tipLeave() GameTooltip:Hide() end
function W.Tip(frame, title, text)
	frame.slTipTitle, frame.slTipText = title, text
	frame:SetScript("OnEnter", tipEnter)
	frame:SetScript("OnLeave", tipLeave)
end

---------------------------------------------------------------------------
-- Liste mit eigener Bildlaufleiste
---------------------------------------------------------------------------
local BAR_W = 14
local ARROW_ON, ARROW_OFF = { 0.9, 0.9, 0.9, 1 }, { 0.45, 0.47, 0.5, 1 }

local function arrowEnabled(self, on)
	local c = on and ARROW_ON or ARROW_OFF
	self.l1:SetColorTexture(unpack(c))
	self.l2:SetColorTexture(unpack(c))
end
local function arrowButton(parent, up)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(BAR_W, BAR_W)
	Fill(b, C.btn)
	Edge(b, C.btnEdge)
	local m, d = BAR_W / 2, up and 2 or -2
	local function stroke(x1, y1, x2, y2)
		local l = b:CreateLine(nil, "ARTWORK")
		l:SetThickness(1.6)
		l:SetStartPoint("BOTTOMLEFT", b, x1, y1)
		l:SetEndPoint("BOTTOMLEFT", b, x2, y2)
		return l
	end
	b.l1 = stroke(m - 4, m - d, m, m + d)
	b.l2 = stroke(m, m + d, m + 4, m - d)
	b.SetArrowEnabled = arrowEnabled
	b:SetArrowEnabled(true)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.12)
	return b
end

-- Gedrückt halten: erst nach 0,35 s, dann alle 0,06 s weiter
local function repeatTick(self, elapsed)
	self.wait = self.wait - elapsed
	if self.wait <= 0 then
		self.wait = 0.06
		self.list:ScrollBy(self.step)
	end
end
local function repeatDown(self)
	self.list:ScrollBy(self.step)
	self.wait = 0.35
	self:SetScript("OnUpdate", repeatTick)
end
local function stopUpdate(self) self:SetScript("OnUpdate", nil) end

function W.List(parent, rowHeight, makeRow, fillRow)
	local f = CreateFrame("Frame", nil, parent)
	f.rows, f.offset, f.data = {}, 0, {}

	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPRIGHT")
	bar:SetPoint("BOTTOMRIGHT")
	bar:SetWidth(BAR_W)
	bar:EnableMouse(true)
	Fill(bar, { 0.03, 0.035, 0.04, 1 })
	Edge(bar, C.inputEdge)
	bar:Hide()

	local up, down = arrowButton(bar, true), arrowButton(bar, false)
	up:SetPoint("TOP")
	down:SetPoint("BOTTOM")
	for b, step in pairs({ [up] = -1, [down] = 1 }) do
		b.list, b.step = f, step
		b:SetScript("OnMouseDown", repeatDown)
		b:SetScript("OnMouseUp", stopUpdate)
		b:SetScript("OnHide", stopUpdate)
	end

	local track = CreateFrame("Frame", nil, bar)
	track:SetPoint("TOPLEFT", up, "BOTTOMLEFT", 0, -1)
	track:SetPoint("BOTTOMRIGHT", down, "TOPRIGHT", 0, 1)
	local thumb = CreateFrame("Button", nil, track)
	thumb:SetWidth(BAR_W - 2)
	thumb.bg = Fill(thumb, { 0.42, 0.45, 0.5, 1 }, "ARTWORK")
	local thl = thumb:CreateTexture(nil, "HIGHLIGHT")
	thl:SetAllPoints()
	thl:SetColorTexture(1, 0.82, 0, 0.35)

	local function visible() return max(1, floor((f:GetHeight() or 0) / rowHeight)) end
	local function maxOffset() return max(0, #f.data - visible()) end
	local function scrollTo(off)
		off = max(0, min(maxOffset(), floor(off + 0.5)))
		if off ~= f.offset then
			f.offset = off
			f:Update()
		end
	end
	function f:ScrollBy(d) scrollTo(self.offset + d) end

	function f:Update()
		local n, rows, data = visible(), self.rows, self.data
		for i = #rows + 1, n do
			local r = makeRow(self)
			local y = -(i - 1) * rowHeight
			r:SetHeight(rowHeight - 2)
			r:SetPoint("TOPLEFT", 0, y)
			r:SetPoint("TOPRIGHT", -(BAR_W + 4), y)
			rows[i] = r
		end
		local total = #data
		local maxOff = max(0, total - n)
		if self.offset > maxOff then self.offset = maxOff end
		for i = 1, #rows do
			local r, idx = rows[i], self.offset + i
			local item = i <= n and data[idx] or nil
			if item then
				r.item, r.index = item, idx
				fillRow(r, item, idx)
				r:Show()
			else
				r.item, r.index = nil, nil
				r:Hide()
			end
		end
		if total <= n then
			bar:Hide()
			return
		end
		local h = track:GetHeight() or 0
		local th = max(20, h * n / total)
		thumb:SetHeight(th)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", track, "TOP", 0, -(h - th) * (self.offset / maxOff))
		local canUp, canDown = self.offset > 0, self.offset < maxOff
		up:SetEnabled(canUp) up:SetArrowEnabled(canUp)
		down:SetEnabled(canDown) down:SetArrowEnabled(canDown)
		bar:Show()
	end

	local function cursorY() return select(2, GetCursorPosition()) / track:GetEffectiveScale() end
	local function drag(self)
		if not IsMouseButtonDown("LeftButton") then self:SetScript("OnUpdate", nil) return end
		local free, maxOff = (track:GetHeight() or 0) - self:GetHeight(), maxOffset()
		if free > 0 and maxOff > 0 then
			scrollTo(self.startOff + (self.startY - cursorY()) / free * maxOff)
		end
	end
	thumb:SetScript("OnMouseDown", function(self)
		self.startY, self.startOff = cursorY(), f.offset
		self:SetScript("OnUpdate", drag)
	end)
	thumb:SetScript("OnMouseUp", stopUpdate)
	thumb:SetScript("OnHide", stopUpdate)
	bar:SetScript("OnMouseDown", function()
		if thumb:IsMouseOver() or up:IsMouseOver() or down:IsMouseOver() then return end
		local page = visible()
		f:ScrollBy(cursorY() > (thumb:GetTop() or 0) and -page or page)
	end)

	function f:SetData(list)
		self.data = list or {}
		self:Update()
	end
	function f:ScrollTo(idx)
		local n = visible()
		if idx <= self.offset then
			self.offset = idx - 1
		elseif idx > self.offset + n then
			self.offset = idx - n
		end
		if self.offset < 0 then self.offset = 0 end
		self:Update()
	end

	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(self, delta) self:ScrollBy(-delta * 2) end)
	f:SetScript("OnSizeChanged", f.Update)
	return f
end

---------------------------------------------------------------------------
-- Aufklappmenü (ein gemeinsames Fenster)
---------------------------------------------------------------------------
local menu
local MENU_ROW = 20

local function menuWatch(self, elapsed)
	-- nur alle 0,1 s prüfen, ob die Maus weg ist; nach 1,2 s schließen
	self.tick = self.tick + elapsed
	if self.tick < 0.1 then return end
	local dt = self.tick
	self.tick = 0
	if self:IsMouseOver() or (self.anchor and self.anchor:IsMouseOver()) then
		self.idle = 0
	else
		self.idle = self.idle + dt
		if self.idle > 1.2 then self:Hide() end
	end
end

local function menuRow(i)
	local it = menu.items[i]
	if it then return it end
	it = CreateFrame("Button", nil, menu)
	it:SetHeight(MENU_ROW)
	local hl = it:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	it.box = it:CreateTexture(nil, "ARTWORK")
	it.box:SetSize(10, 10)
	it.box:SetPoint("LEFT", 8, 0)
	it.text = Label(it, "", "GameFontHighlightSmall")
	it.text:SetPoint("LEFT", 24, 0)
	local y = -4 - (i - 1) * MENU_ROW
	it:SetPoint("TOPLEFT", 1, y)
	it:SetPoint("TOPRIGHT", -1, y)
	it:SetScript("OnClick", function(self)
		local e, m = self.entry, self.call
		if e.onClick then e.onClick() end
		menu:Hide()
		if e.keepOpen then W.Menu(m[1], m[2], m[3]) end
	end)
	menu.items[i] = it
	return it
end

function W.Menu(anchor, entries, atCursor)
	if not menu then
		menu = CreateFrame("Frame", "ScalableLootMenu", UIParent)
		menu:SetFrameStrata("FULLSCREEN_DIALOG")
		menu.bg = Fill(menu, { 0.05, 0.055, 0.065, 0.98 })
		Edge(menu, C.boxEdge)
		menu:EnableMouse(true)
		menu.items = {}
		menu:Hide()
		menu:SetScript("OnShow", function(self) self.idle, self.tick = 0, 0 end)
		menu:SetScript("OnUpdate", FB.SafeUpdate("Menü", menuWatch))
	end
	if menu:IsShown() and menu.anchor == anchor then menu:Hide() return end
	menu.anchor = anchor
	local call = { anchor, entries, atCursor }
	local list = type(entries) == "function" and entries() or entries
	for _, it in ipairs(menu.items) do it:Hide() end
	local w = 160
	for i, e in ipairs(list) do
		local it = menuRow(i)
		it.entry, it.call = e, call
		it.text:SetText(e.disabled and ("|cff808080" .. e.text .. "|r") or e.text)
		w = max(w, it.text:GetStringWidth() + 40)
		if e.checked == nil then
			it.box:Hide()
		else
			local c = e.color or C.gold
			it.box:SetColorTexture(c[1], c[2], c[3], e.checked and 1 or 0.2)
			it.box:Show()
		end
		it:Show()
	end
	local h = #list * MENU_ROW + 8
	menu:SetSize(w, h)
	menu:ClearAllPoints()
	-- Lage in UIParent-Koordinaten bestimmen und im Bild halten (seit 0.11.1):
	-- reicht der Platz rechts nicht, geht das Menü nach links auf, reicht er unten nicht, nach oben.
	local sc = UIParent:GetEffectiveScale()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	local left, right, top, bottom
	if atCursor or not (anchor and anchor.GetLeft and anchor:GetLeft()) then
		local cx, cy = GetCursorPosition()
		cx, cy = cx / sc, cy / sc
		left, right, top, bottom = cx, cx, cy, cy
	else
		local k = anchor:GetEffectiveScale() / sc
		left, right = anchor:GetLeft() * k, anchor:GetRight() * k
		top, bottom = anchor:GetTop() * k, anchor:GetBottom() * k
	end
	local x = atCursor and (left + 2) or left
	if x + w > sw then x = right - w end
	local y = bottom - 2
	if y - h < 0 then y = top + 2 + h end
	x = max(0, min(x, sw - w))
	y = min(sh, max(y, h))
	menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
	menu:SetClampedToScreen(true)
	menu:Show()
end
function W.CloseMenu() if menu then menu:Hide() end end

---------------------------------------------------------------------------
-- Diagramm
---------------------------------------------------------------------------
-- Neu zeichnen wird gesammelt: höchstens einmal pro Bild und nur, wenn sichtbar
local pending = {}
local painter = CreateFrame("Frame")
painter:Hide()
painter:SetScript("OnUpdate", function(self)
	self:Hide()
	local list = pending
	pending = {}
	for chart in pairs(list) do
		if chart:IsVisible() then FB.Call("Graph", chart.Redraw, chart) else chart.stale = true end
	end
end)
local function later(chart)
	pending[chart] = true
	painter:Show()
end

local function hoverTick(self)
	local chart = self.chart
	local spec = chart.spec
	if not (spec and spec.hover and not spec.empty) then return end
	local w = self:GetWidth()
	local N = max(1, spec.n or 1)
	local cx = GetCursorPosition() / self:GetEffectiveScale() - (self:GetLeft() or 0)
	local i = max(1, min(N, floor(cx / (w / N)) + 1))
	if i == chart.hoverI then return end
	chart.hoverI = i
	local x = (i - 0.5) * w / N
	local mk = chart.marker
	mk:ClearAllPoints()
	mk:SetPoint("TOP", self, "TOPLEFT", x, 0)
	mk:SetPoint("BOTTOM", self, "BOTTOMLEFT", x, 0)
	mk:Show()
	GameTooltip:SetOwner(chart, "ANCHOR_CURSOR")
	GameTooltip:ClearLines()
	for k, r in ipairs(spec.hover(i) or {}) do
		if type(r) == "table" then
			GameTooltip:AddDoubleLine(r[1], r[2], 0.7, 0.7, 0.7, 1, 1, 1)
		elseif k == 1 then
			GameTooltip:AddLine(r, 1, 0.82, 0)
		else
			GameTooltip:AddLine(r, 0.8, 0.8, 0.8)
		end
	end
	GameTooltip:Show()
end
local function hoverEnd(self)
	self:SetScript("OnUpdate", nil)
	local chart = self.chart
	if chart.hoverI then
		chart.hoverI = nil
		chart.marker:Hide()
		if GameTooltip:GetOwner() == chart then GameTooltip:Hide() end
	end
end

function W.Chart(parent, opts)
	opts = opts or {}
	local mini = opts.mini
	local f = CreateFrame("Frame", nil, parent)
	local plot = CreateFrame("Frame", nil, f)
	plot:SetPoint("TOPLEFT", 0, mini and 0 or -4)
	plot:SetPoint("BOTTOMRIGHT", mini and 0 or -(opts.padRight or 58), mini and 0 or (opts.padBottom or 14))
	plot.chart = f
	f.plot = plot

	-- Vorräte für Linien, Flächen und Beschriftungen
	local lines, texs, fss = {}, {}, {}
	local nl, nt, nf = 0, 0, 0
	local function newLine()
		nl = nl + 1
		local l = lines[nl]
		if not l then
			l = plot:CreateLine(nil, "ARTWORK")
			l:SetTexture(W.LINE_TEX)
			lines[nl] = l
		end
		l:Show()
		return l
	end
	local function newTex(color)
		nt = nt + 1
		local t = texs[nt]
		if not t then
			t = plot:CreateTexture(nil, "BORDER")
			texs[nt] = t
		end
		t:SetDrawLayer("BORDER")
		t:SetVertexColor(1, 1, 1, 1)
		t:ClearAllPoints()
		if color then t:SetColorTexture(unpack(color)) end
		t:Show()
		return t
	end
	local function newText(text)
		nf = nf + 1
		local s = fss[nf]
		if not s then
			s = f:CreateFontString(nil, "OVERLAY")
			s:SetFontObject(W.F("GameFontDisableSmall"))
			fss[nf] = s
		end
		s:ClearAllPoints()
		s:SetText(text)
		s:Show()
		return s
	end

	local empty = Label(f, "", "GameFontDisableSmall", "CENTER")
	empty:SetPoint("CENTER", plot, "CENTER")
	empty:SetWidth(260)
	local marker = plot:CreateTexture(nil, "OVERLAY")
	marker:SetColorTexture(unpack(C.marker))
	marker:SetWidth(1)
	marker:Hide()
	f.marker = marker

	function f:Clear()
		for i = 1, nl do lines[i]:Hide() end
		for i = 1, nt do texs[i]:Hide() end
		for i = 1, nf do fss[i]:Hide() end
		nl, nt, nf = 0, 0, 0
		empty:Hide()
	end

	-- Wertebereich aus allen Reihen, mit 8 % Luft
	local function range(spec, N)
		if spec.yMin and spec.yMax then return spec.yMin, spec.yMax end
		local lo, hi
		local function see(v)
			if v then
				if not lo or v < lo then lo = v end
				if not hi or v > hi then hi = v end
			end
		end
		for _, L in ipairs(spec.lines or {}) do for i = 1, N do see(L.vals[i]) end end
		local hasBars = spec.bars and #spec.bars > 0
		if hasBars then
			for _, B in ipairs(spec.bars) do for i = 1, N do see(B.vals[i]) end end
		end
		for _, hl in ipairs(spec.hlines or {}) do see(hl[1]) end
		if hasBars then see(0) end
		lo, hi = lo or 0, hi or 1
		if hi - lo < 1e-6 then lo, hi = lo - 1, hi + 1 end
		local pad = (hi - lo) * 0.08
		local ymin = spec.yMin or (hasBars and lo >= 0 and 0) or (lo - pad)
		if spec.floor0 and lo >= 0 and ymin < 0 then ymin = 0 end
		return ymin, spec.yMax or (hi + pad)
	end

	function f:Redraw()
		self.stale = nil
		self:Clear()
		local spec = self.spec
		if not spec then return end
		if spec.empty then
			empty:SetText(spec.empty)
			empty:Show()
			return
		end
		local w, h = plot:GetWidth(), plot:GetHeight()
		if not w or w < 4 or not h or h < 4 then return end
		local px = onePixel(plot)
		local N = max(1, spec.n or 1)
		local ymin, ymax = range(spec, N)
		local span = ymax - ymin
		if span <= 0 then span = 1 end
		local bw = w / N
		local function X(i) return (i - 0.5) * bw end
		local function Y(v) return (v - ymin) / span * h end
		local function snap(v) return floor(v / px + 0.5) * px end

		if not mini then
			for k = 0, 3 do
				local v = ymin + span * k / 3
				local t = newTex(C.grid)
				t:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, snap(Y(v)))
				t:SetSize(w, px)
				if spec.yFormat then
					newText(spec.yFormat(v)):SetPoint("LEFT", plot, "BOTTOMRIGHT", 5, Y(v))
				end
			end
			for _, xl in ipairs(spec.xLabels or {}) do
				newText(xl[2]):SetPoint("TOP", plot, "BOTTOMLEFT", X(xl[1]), -2)
			end
		end

		-- Balken
		local y0 = Y(max(ymin, min(ymax, 0)))
		local barW = max(1, bw * 0.76)
		for _, B in ipairs(spec.bars or {}) do
			local colFn = type(B.color) == "function" and B.color
			for i = 1, N do
				local v = B.vals[i]
				local left = (i - 1) * bw + bw * 0.12
				if v then
					local top = Y(v)
					local t = newTex(colFn and (colFn(v, i) or C.barBlue) or B.color or C.barBlue)
					t:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", left, min(top, y0))
					t:SetSize(barW, max(1, abs(top - y0)))
				elseif B.gap then
					local t = newTex(C.gap)
					t:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", left, y0 - 2)
					t:SetSize(barW, 4)
				end
			end
		end

		-- waagerechte Linien (Ziel, Hoch/Tief …)
		local dash, step = 6 * px, 10 * px
		for _, hl in ipairs(spec.hlines or {}) do
			local v = hl[1]
			if v and v >= ymin and v <= ymax then
				local y = snap(Y(v))
				if hl[3] then
					for x = 0, w - 0.001, step do
						local t = newTex(hl[2])
						t:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, y)
						t:SetSize(min(dash, w - x), 2 * px)
					end
				else
					local t = newTex(hl[2])
					t:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
					t:SetSize(w, 2 * px)
				end
			end
		end

		local function segment(x1, y1, x2, y2, col, thick)
			local l = newLine()
			l:SetThickness(thick)
			l:SetVertexColor(unpack(col))
			l:SetStartPoint("BOTTOMLEFT", plot, x1, y1)
			l:SetEndPoint("BOTTOMLEFT", plot, x2, y2)
		end
		local function dashed(x1, y1, x2, y2, col)
			local dx, dy = x2 - x1, y2 - y1
			local len = sqrt(dx * dx + dy * dy)
			if len < 1 then return end
			for pos = 0, len - 0.001, step do
				local a, b = pos / len, min(pos + dash, len) / len
				segment(x1 + dx * a, y1 + dy * a, x1 + dx * b, y1 + dy * b, col, 3)
			end
		end

		-- Kurven
		for _, L in ipairs(spec.lines or {}) do
			local col = L.color or C.lineBlue
			local thick = 2 * (L.width or (mini and 1.2 or 2))
			local vals = L.vals
			local px0, py0, lx, ly
			for i = 1, N do
				local v = vals[i]
				if v then
					local x, y = X(i), Y(v)
					if not px0 and lx and L.bridge then dashed(lx, ly, x, y, L.bridge) end
					if px0 then segment(px0, py0, x, y, col, thick) end
					if L.dots or (not px0 and not vals[i + 1]) then
						local t = newTex()
						t:SetDrawLayer("OVERLAY")
						t:SetTexture(W.DOT_TEX)
						t:SetVertexColor(unpack(col))
						t:SetPoint("CENTER", plot, "BOTTOMLEFT", x, y)
						local s = L.dots and 7 or 4
						t:SetSize(s, s)
					end
					px0, py0, lx, ly = x, y, x, y
				else
					px0, py0 = nil, nil
				end
			end
		end
	end

	function f:SetSpec(spec)
		self.spec = spec
		self.hoverI = nil
		marker:Hide()
		if self:IsVisible() then
			self:Redraw()
		else
			self.stale = true
		end
	end
	f:SetScript("OnSizeChanged", later)
	f:SetScript("OnShow", function(self)
		if self.stale then later(self) end
	end)

	if not mini then
		plot:EnableMouse(true)
		plot:SetScript("OnEnter", function(self)
			self:SetScript("OnUpdate", FB.SafeUpdate("Graph (Maus)", hoverTick))
		end)
		plot:SetScript("OnLeave", hoverEnd)
		plot:SetScript("OnHide", hoverEnd)
	end
	return f
end

---------------------------------------------------------------------------
-- Namen auflösen (Suche im Auktionshaus)
---------------------------------------------------------------------------
local RESOLVE_WAIT = 4
local resolving

local function keyName(key)
	if AH.GetItemKeyInfo then
		local ok, info = pcall(AH.GetItemKeyInfo, key)
		if ok and info and info.itemName then return info.itemName end
	end
	return key.itemID and FB.ItemName(key.itemID)
end

local function finish(id, name)
	local job = resolving
	resolving = nil
	if job and job.done then job.done(id, name) end
end

local function failReason(job, partial)
	if job.failed then return "Das Auktionshaus hat die Suche abgelehnt." end
	if #partial > 1 then
		local names = {}
		for i = 1, min(3, #partial) do names[i] = partial[i].name end
		return "Mehrere Treffer: " .. table.concat(names, ", ")
	end
	if (job.most or 0) == 0 then return "Nicht gefunden: Das Auktionshaus meldet 0 Treffer." end
	return string.format("Nicht gefunden: %d Treffer, z. B. %s.", job.most, table.concat(job.sample, ", "))
end

local function checkResolve(final)
	local job = resolving
	if not job then return end
	local want = FB.NormName(job.name)
	local results = (AH.GetBrowseResults and AH.GetBrowseResults()) or {}
	if #results > (job.most or 0) then job.most = #results end
	for _, r in ipairs(results) do
		local key = r.itemKey
		local id = key and key.itemID
		if id then
			local name = keyName(key)
			if not name then
				FB.RequestItem(id)
			else
				local n = FB.NormName(name)
				if n == want then finish(id, name) return end
				if n:find(want, 1, true) then job.partial[id] = name end
				if #job.sample < 3 and not job.seen[id] then job.sample[#job.sample + 1] = name end
				job.seen[id] = true
			end
		end
	end
	local id, name = FB.ParseItem(job.name)
	if not id then id, name = FB.FindInBagsByName(job.name) end
	if id then finish(id, name) return end
	if not final then return end
	local partial = {}
	for pid, pname in pairs(job.partial) do partial[#partial + 1] = { id = pid, name = pname } end
	if #partial == 1 then finish(partial[1].id, partial[1].name) return end
	resolving = nil
	local why = failReason(job, partial)
	FB.Print("Namenssuche \"%s\": %s", job.name, why)
	if job.fail then job.fail(why .. " Shift-Klick geht immer.") end
end

function W.Resolve(text, onDone, onFail, onWait)
	text = strtrim(text or "")
	if text == "" then
		if onFail then onFail("Kein Name.") end
		return
	end
	local id, name = FB.ParseItem(text)
	if not id then id, name = FB.FindInBagsByName(text) end
	if id then onDone(id, name) return end
	if resolving and resolving.name == text then
		resolving.done, resolving.fail = onDone, onFail
		return
	end
	if not (FB.Scan and FB.Scan.ahOpen and AH.SendBrowseQuery) then
		if onFail then onFail("Unbekannt: Shift-Klick auf den Gegenstand oder Auktionshaus öffnen.") end
		return
	end
	local SORT = (Enum and Enum.AuctionHouseSortOrder) or {}
	local poor = ((Enum and Enum.AuctionHouseFilter) or {}).PoorQuality or 6
	local filters = {}
	for q = 0, 5 do filters[q + 1] = poor + q end
	local job = { name = text, at = GetTime(), partial = {}, sample = {}, seen = {}, done = onDone, fail = onFail }
	resolving = job
	if onWait then onWait() end
	FB:PauseLooks(RESOLVE_WAIT + 0.5)
	local ok = pcall(AH.SendBrowseQuery, {
		searchString = text,
		sorts = { { sortOrder = SORT.Price or 0, reverseSort = false }, { sortOrder = SORT.Name or 1, reverseSort = false } },
		filters = filters,
		itemClassFilters = {},
	})
	if not ok then job.failed = true end
	C_Timer.After(RESOLVE_WAIT, function()
		if resolving == job then checkResolve(true) end
	end)
end
function W.Resolving() return resolving ~= nil end

local function recheck() if resolving then checkResolve(false) end end
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", recheck)
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", recheck)
FB:On("ITEM_KEY_ITEM_INFO_RECEIVED", recheck)
FB:On("GET_ITEM_INFO_RECEIVED", recheck)
FB:On("AUCTION_HOUSE_BROWSE_FAILURE", function() if resolving then resolving.failed = true end end)
FB:On("AUCTION_HOUSE_CLOSED", function() resolving = nil end)

---------------------------------------------------------------------------
-- Gegenstandslinks per Shift-Klick oder Ziehen annehmen
---------------------------------------------------------------------------
local linkTargets = {}
local lastLink = 0

local function closeSplit()
	local split = _G.StackSplitFrame
	if split and split:IsShown() then split:Hide() end
end

local function onInsertLink(link)
	if type(link) ~= "string" or not link:find("item:", 1, true) then return end
	for box, fn in pairs(linkTargets) do
		if box:HasFocus() and box:IsVisible() then
			local now = GetTime()
			if now - lastLink < 0.1 then return end
			lastLink = now
			local id = tonumber(link:match("item:(%d+)"))
			if id then
				box:ClearFocus()
				fn(id, link:match("%[(.-)%]"))
				closeSplit()
				C_Timer.After(0, closeSplit)
			end
			return
		end
	end
end

do
	local util = _G.ChatFrameUtil
	local viaUtil = util and type(util.InsertLink) == "function"
	if viaUtil then hooksecurefunc(util, "InsertLink", onInsertLink) end
	local legacy = _G.ChatEdit_InsertLink
	if type(legacy) == "function" and not (viaUtil and legacy == util.InsertLink) then
		hooksecurefunc("ChatEdit_InsertLink", onInsertLink)
	end
end

function W.AcceptLinks(edit, fn)
	linkTargets[edit] = fn
	local function takeDrag()
		local kind, id = GetCursorInfo()
		if kind == "item" and id then
			ClearCursor()
			fn(id, FB.ItemName(id))
		end
	end
	edit:SetScript("OnReceiveDrag", takeDrag)
	edit:HookScript("OnMouseDown", function() if GetCursorInfo() then takeDrag() end end)
end
