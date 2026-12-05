-- Kaboom Kit – Oberflächen-Baukasten für alle Kaboom-Addons: Farben, Schriften, Kästen, Knöpfe,
-- Eingaben, Umschalter, Listen mit Bildlaufleiste, Aufklappmenü, Diagramme, Links annehmen,
-- Ziehgriff, Schließen-Knopf, Minikarten-Knopf, Spielfenster, Kopierfeld.
-- Sparsam: Diagramme zeichnen nur sichtbar und höchstens einmal pro Bild; die Maus im
-- Diagramm wird nur abgefragt, solange sie darüber ist; Rahmen rechnen ihre Pixelbreite
-- nur neu, wenn sich die Skalierung ändert.
local Kit = KaboomKit
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt
local unpack, ipairs, pairs, type = unpack, ipairs, pairs, type

local W = {}
Kit.W = W
W.QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
W.LINE_TEX = "Interface\\AddOns\\KaboomKit\\Media\\line"
W.DOT_TEX = "Interface\\AddOns\\KaboomKit\\Media\\dot"

---------------------------------------------------------------------------
-- Farben: Modern ist die Grundlage, Klassisch überschreibt einen Teil
---------------------------------------------------------------------------
local function rgba(r, g, b, a) return { r, g, b, a or 1 } end

local PALETTE_MODERN = {
	window = rgba(0.055, 0.06, 0.07, 0.98), bar = rgba(0.085, 0.09, 0.105),
	box = rgba(0.075, 0.08, 0.09), boxEdge = rgba(0.22, 0.24, 0.27),
	head = rgba(1, 1, 1, 0.05), rowAlt = rgba(1, 1, 1, 0.025),
	rowSel = rgba(1, 0.82, 0, 0.14), rowGood = rgba(0.25, 0.85, 0.35, 0.14),
	btn = rgba(0.12, 0.125, 0.14), btnEdge = rgba(0.34, 0.36, 0.4),
	input = rgba(0.03, 0.035, 0.04), inputEdge = rgba(0.26, 0.28, 0.31),
	focusEdge = rgba(1, 0.82, 0, 0.9),
	green = rgba(0.13, 0.42, 0.18), greenEdge = rgba(0.35, 0.9, 0.45),
	red = rgba(0.38, 0.1, 0.1), redEdge = rgba(0.85, 0.3, 0.3),
	amber = rgba(0.35, 0.27, 0.05), amberEdge = rgba(1, 0.82, 0),
	gold = rgba(1, 0.82, 0), grid = rgba(1, 1, 1, 0.07),
	lineBlue = rgba(0.35, 0.64, 1), barBlue = rgba(0.35, 0.64, 1, 0.45),
	up = rgba(0.25, 0.81, 0.44, 0.85), down = rgba(1, 0.37, 0.29, 0.85),
	gap = rgba(0.2, 0.22, 0.25), marker = rgba(1, 1, 1, 0.25),
	estimate = rgba(1, 0.45, 0.75, 0.9),
}
local PALETTE_CLASSIC = {
	box = rgba(0.035, 0.03, 0.025, 0.9), boxEdge = rgba(0.42, 0.35, 0.22),
	head = rgba(1, 0.82, 0, 0.06), rowAlt = rgba(1, 0.9, 0.7, 0.035),
	rowSel = rgba(1, 0.82, 0, 0.18), btn = rgba(0.16, 0.12, 0.08),
	btnEdge = rgba(0.45, 0.37, 0.24), input = rgba(0, 0, 0, 0.8),
	inputEdge = rgba(0.42, 0.35, 0.22), grid = rgba(1, 0.9, 0.6, 0.08),
	gap = rgba(0.3, 0.26, 0.2),
}

-- W.C ist immer dieselbe Tabelle (andere Dateien merken sie sich), nur der Inhalt wechselt
local C = {}
W.C = C
local function loadColors(classic)
	for name, color in pairs(PALETTE_MODERN) do C[name] = color end
	if classic then
		for name, color in pairs(PALETTE_CLASSIC) do C[name] = color end
	end
end
loadColors(false)

W.STYLES = { { key = "classic", text = "Klassisch" }, { key = "modern", text = "Modern" } }
function W.Style() return (Kit.opt and Kit.opt.style) or "classic" end
function W.Classic() return (W.UIStyle or W.Style()) == "classic" end
function W.ApplyStyle()
	W.UIStyle = W.Style()
	loadColors(W.UIStyle == "classic")
end

-- Frame mit Vorlage, wenn es die Vorlage gibt, sonst ohne
function W.NewFrame(kind, name, parent, template)
	if template then
		local ok, frame = pcall(CreateFrame, kind, name, parent, template)
		if ok and frame then return frame end
	end
	return CreateFrame(kind, name, parent)
end

---------------------------------------------------------------------------
-- Schriften: eigene Kopien der Spielschriften, mit Schriftgröße aus den Optionen
---------------------------------------------------------------------------
W.SMALL_BONUS = 0.1
local fontCopies = {}
local resizeOnFont, relayoutOnFont = {}, {}

local function applySize(copy)
	local path, size, flags = copy.source:GetFont()
	if not path or not size then return end
	local factor = (Kit.opt and Kit.opt.fontScale) or 1
	if copy.isSmall then factor = factor + W.SMALL_BONUS end
	copy.font:SetFont(path, size * factor, flags or "")
end

function W.F(name)
	name = name or "GameFontNormal"
	local copy = fontCopies[name]
	if copy then return copy.font end
	local source = _G[name]
	if not source or not source.GetFont then return name end
	copy = { source = source, font = CreateFont("KaboomKit_" .. name), isSmall = name:find("Small", 1, true) ~= nil }
	copy.font:CopyFontObject(source)
	fontCopies[name] = copy
	applySize(copy)
	return copy.font
end

function W.ApplyFontScale()
	for _, copy in pairs(fontCopies) do applySize(copy) end
	for _, button in ipairs(resizeOnFont) do button:Fit() end
	for _, group in ipairs(relayoutOnFont) do group:Layout() end
end

---------------------------------------------------------------------------
-- Text, Flächen, Rahmenlinien, Kasten
---------------------------------------------------------------------------
function W.Label(parent, text, font, justify)
	local label = parent:CreateFontString(nil, "OVERLAY")
	label:SetFontObject(W.F(font))
	label:SetJustifyH(justify or "LEFT")
	label:SetText(text or "")
	return label
end
local Label = W.Label

function W.Fill(frame, color, layer)
	local tex = frame:CreateTexture(nil, layer or "BACKGROUND")
	tex:SetAllPoints()
	tex:SetColorTexture(unpack(color))
	return tex
end
local Fill = W.Fill

-- Größe eines echten Bildschirmpixels in Einheiten des Elements
local function pixelOf(region)
	local nearest = PixelUtil and PixelUtil.GetNearestPixelSize
	if nearest and region.GetEffectiveScale then
		local ok, size = pcall(nearest, 1, region:GetEffectiveScale(), 1)
		if ok and size and size > 0 then return size end
	end
	return 1
end
W.OnePixel = pixelOf

-- Rahmen aus vier Linien: oben, unten, links, rechts
local EDGE_SIDES = {
	{ "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
	{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" },
}
local function fitEdge(frame)
	local sides = frame.slEdge
	local px = pixelOf(frame)
	if sides.px == px then return end
	sides.px = px
	sides[1]:SetHeight(px)
	sides[2]:SetHeight(px)
	sides[3]:SetWidth(px)
	sides[4]:SetWidth(px)
end
local function colorEdge(frame, color)
	for i = 1, 4 do frame.slEdge[i]:SetColorTexture(unpack(color)) end
end
function W.Edge(frame, color)
	local sides = {}
	for i, ends in ipairs(EDGE_SIDES) do
		local line = frame:CreateTexture(nil, "BORDER")
		line:SetPoint(ends[1])
		line:SetPoint(ends[2])
		sides[i] = line
	end
	frame.slEdge = sides
	frame.SetEdge = colorEdge
	fitEdge(frame)
	frame:HookScript("OnShow", fitEdge)
	colorEdge(frame, color)
end
local Edge = W.Edge

local function plainBox(frame)
	frame.bg = Fill(frame, C.box)
	Edge(frame, C.boxEdge)
	return frame
end

function W.Box(parent)
	if not W.Classic() then return plainBox(CreateFrame("Frame", nil, parent)) end
	local frame = W.NewFrame("Frame", nil, parent, "InsetFrameTemplate")
	if not (frame.NineSlice or frame.Bg) then return plainBox(frame) end
	-- Spielrahmen, innen etwas abgedunkelt
	frame.bg = frame.Bg
	local shade = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.45)
	return frame
end

---------------------------------------------------------------------------
-- Knöpfe: Klassisch = Spielknopf, Modern = flach mit Rahmen
---------------------------------------------------------------------------
local function fitToText(button)
	local text = button:GetFontString()
	local needed = (text and text:GetStringWidth() or 0) + button.padW
	button:SetWidth(max(button.baseW, needed))
end

local function classicLook(button, fill)
	-- helle (goldene) Füllung = hervorgehoben
	local lit = fill and fill[1] == 1 and fill[2] and fill[2] > 0.5
	if lit then button:LockHighlight() else button:UnlockHighlight() end
end
local function modernLook(button, fill, edge)
	button.bg:SetColorTexture(unpack(fill or C.btn))
	button:SetEdge(edge or C.btnEdge)
end
local function ignore() end

local function setButtonFonts(button, normal)
	button:SetNormalFontObject(W.F(normal))
	button:SetHighlightFontObject(W.F("GameFontHighlightSmall"))
	button:SetDisabledFontObject(W.F("GameFontDisableSmall"))
end

local function centeredText(button)
	local text = button:CreateFontString(nil, "OVERLAY")
	text:SetPoint("CENTER")
	button:SetFontString(text)
end

local function makeClassicButton(parent, w, h, name)
	local button = W.NewFrame("Button", name, parent, "UIPanelButtonTemplate")
	if not (button.Left or button.Middle or button:GetNormalTexture()) then return nil end
	button:SetSize(w or 80, h or 22)
	if not button:GetFontString() then centeredText(button) end
	setButtonFonts(button, "GameFontNormalSmall")
	button.classic = true
	button.padW = 20
	button.SetEdge = ignore
	button.SetLook = classicLook
	return button
end

local function makeModernButton(parent, w, h, name)
	local button = CreateFrame("Button", name, parent)
	button:SetSize(w or 80, h or 22)
	button.bg = Fill(button, C.btn)
	Edge(button, C.btnEdge)
	centeredText(button)
	setButtonFonts(button, "GameFontHighlightSmall")
	local glow = button:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	button:SetPushedTextOffset(1, -1)
	button.padW = 14
	button.SetLook = modernLook
	return button
end

function W.Button(parent, text, w, h, name)
	local button = (W.Classic() and makeClassicButton(parent, w, h, name)) or makeModernButton(parent, w, h, name)
	button.baseW = w or 80
	button.Fit = fitToText
	-- nach jedem neuen Text die Breite anpassen
	local setTextRaw = button.SetText
	function button:SetText(value)
		setTextRaw(self, value)
		self:Fit()
	end
	resizeOnFont[#resizeOnFont + 1] = button
	button:SetText(text or "")
	return button
end

-- Ziehgriff unten rechts zum Ändern der Größe (seit 0.12.0).
-- onDone(frame, breite, höhe) nach dem Loslassen, z. B. zum Speichern.
local GRABBER = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
function W.SizeGrip(frame, minW, minH, maxW, maxH, onDone)
	local loW, loH, hiW, hiH = minW or 100, minH or 80, maxW or 1900, maxH or 1200
	frame:SetResizable(true)
	if frame.SetResizeBounds then
		frame:SetResizeBounds(loW, loH, hiW, hiH)
	elseif frame.SetMinResize then
		frame:SetMinResize(loW, loH)
		if frame.SetMaxResize then frame:SetMaxResize(hiW, hiH) end
	end
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(frame:GetFrameLevel() + 20)
	grip:SetNormalTexture(GRABBER .. "Up")
	grip:SetHighlightTexture(GRABBER .. "Highlight")
	grip:SetPushedTexture(GRABBER .. "Down")
	grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function()
		frame:StopMovingOrSizing()
		if not onDone then return end
		Kit.Call("Größe", onDone, frame, frame:GetWidth(), frame:GetHeight())
	end)
	return grip
end

-- Schließen-Knopf (seit 0.10.0): Klassisch das rote X des Spiels, Modern ein deutliches X auf dunkelroter Fläche
function W.CloseButton(parent, onClick)
	local button
	if W.Classic() then
		local ok, made = pcall(CreateFrame, "Button", nil, parent, "UIPanelCloseButton")
		if ok then button = made end
	end
	if not button then
		button = W.Button(parent, "X", 20, 20)
		if button.SetLook then button:SetLook(rgba(0.38, 0.1, 0.1), rgba(0.85, 0.3, 0.3)) end
	end
	button:SetScript("OnClick", function(self)
		if onClick then Kit.Call("Schließen", onClick, self) end
	end)
	return button
end

---------------------------------------------------------------------------
-- Eingabefelder
---------------------------------------------------------------------------
local function markFocus(edit) edit:SetEdge(C.focusEdge) end
local function unmarkFocus(edit) edit:SetEdge(C.inputEdge) end

function W.Input(parent, w, numeric, letters)
	local edit = CreateFrame("EditBox", nil, parent)
	edit:SetSize(w or 120, 22)
	edit:SetAutoFocus(false)
	edit:SetFontObject(W.F("GameFontHighlightSmall"))
	edit:SetTextInsets(6, 6, 0, 0)
	edit:SetMaxLetters(letters or 200)
	if numeric then
		edit:SetNumeric(true)
		edit:SetJustifyH("RIGHT")
	end
	Fill(edit, C.input)
	Edge(edit, C.inputEdge)
	edit:SetScript("OnEnterPressed", edit.ClearFocus)
	edit:SetScript("OnEscapePressed", edit.ClearFocus)
	edit:SetScript("OnEditFocusGained", markFocus)
	edit:SetScript("OnEditFocusLost", unmarkFocus)
	return edit
end

-- Grauer Hinweistext, solange das Feld leer ist und nicht bearbeitet wird
function W.Placeholder(edit, text)
	local hint = Label(edit, text, "GameFontDisableSmall")
	hint:SetPoint("LEFT", 6, 0)
	hint:SetPoint("RIGHT", -6, 0)
	hint:SetWordWrap(false)
	local function update() hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
	for _, event in ipairs({ "OnTextChanged", "OnEditFocusGained", "OnEditFocusLost" }) do edit:HookScript(event, update) end
	update()
	return hint
end

-- Kleines X rechts im Suchfeld, nur sichtbar mit Text. Esc leert erst, ein zweites Esc verlässt das Feld.
local CLEAR_ICON = "Interface\\FriendsFrame\\ClearBroadcastIcon"
function W.SearchClear(edit)
	local button = CreateFrame("Button", nil, edit)
	button:SetSize(14, 14)
	button:SetPoint("RIGHT", -4, 0)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture(CLEAR_ICON)
	icon:SetAlpha(0.6)
	button:SetScript("OnEnter", function() icon:SetAlpha(1) end)
	button:SetScript("OnLeave", function() icon:SetAlpha(0.6) end)
	button:SetScript("OnMouseDown", function()
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", 1, -1)
	end)
	button:SetScript("OnMouseUp", function()
		icon:ClearAllPoints()
		icon:SetAllPoints()
	end)
	button:SetScript("OnClick", function()
		edit:SetText("")
		edit:ClearFocus()
	end)
	-- rechts Platz für das X lassen
	local left, _, top, bottom = edit:GetTextInsets()
	edit:SetTextInsets(left or 6, 22, top or 0, bottom or 0)
	local function hasText() return (edit:GetText() or "") ~= "" end
	local function update() button:SetShown(hasText()) end
	edit:HookScript("OnTextChanged", update)
	edit:SetScript("OnEscapePressed", function(self)
		if hasText() then self:SetText("") else self:ClearFocus() end
	end)
	update()
	edit.clearButton = button
	return button
end

---------------------------------------------------------------------------
-- Häkchen
---------------------------------------------------------------------------
local function setCheckLabel(check, text)
	check.label:SetText(text or "")
	-- der Text gehört zur Klickfläche
	check:SetHitRectInsets(0, -(check.label:GetStringWidth() + 8), -2, -2)
end

function W.Check(parent, text)
	local check = CreateFrame("CheckButton", nil, parent)
	check:SetSize(14, 14)
	Fill(check, C.input)
	Edge(check, C.inputEdge)
	local tick = check:CreateTexture(nil, "ARTWORK")
	tick:SetPoint("TOPLEFT", 3, -3)
	tick:SetPoint("BOTTOMRIGHT", -3, 3)
	tick:SetColorTexture(unpack(C.gold))
	check:SetCheckedTexture(tick)
	local glow = check:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.1)
	check.label = Label(check, "", "GameFontHighlightSmall")
	check.label:SetPoint("LEFT", check, "RIGHT", 6, 0)
	check.SetLabel = setCheckLabel
	check:SetLabel(text)
	return check
end

---------------------------------------------------------------------------
-- Geld-Eingabe: drei Felder Gold, Silber, Kupfer (Tab springt weiter)
---------------------------------------------------------------------------
local MONEY_FIELDS = {
	{ key = "g", width = 80, icon = "UI-GoldIcon", letters = 6 },
	{ key = "s", width = 54, icon = "UI-SilverIcon", letters = 2 },
	{ key = "c", width = 54, icon = "UI-CopperIcon", letters = 2 },
}

local function moneyGet(self) return Kit.JoinMoney(self.g:GetText(), self.s:GetText(), self.c:GetText()) end
local function moneySet(self, value)
	value = tonumber(value) or 0
	if value <= 0 then
		for _, f in ipairs(MONEY_FIELDS) do self[f.key]:SetText("") end
		return
	end
	local g, s, c = Kit.SplitMoney(value)
	if g > 0 then self.g:SetText(g) else self.g:SetText("") end
	if g > 0 or s > 0 then self.s:SetText(s) else self.s:SetText("") end
	self.c:SetText(c)
end

function W.MoneyInput(parent)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(196, 22)
	local before
	for _, field in ipairs(MONEY_FIELDS) do
		local edit = W.Input(holder, field.width, true, field.letters)
		edit:SetTextInsets(4, 18, 0, 0)
		local coin = edit:CreateTexture(nil, "OVERLAY")
		coin:SetTexture("Interface\\MoneyFrame\\" .. field.icon)
		coin:SetSize(12, 12)
		coin:SetPoint("RIGHT", -4, 0)
		if before then
			edit:SetPoint("LEFT", before, "RIGHT", 4, 0)
			before:SetScript("OnTabPressed", function() edit:SetFocus() end)
		else
			edit:SetPoint("LEFT")
		end
		holder[field.key] = edit
		before = edit
	end
	holder.Get, holder.Set = moneyGet, moneySet
	return holder
end

---------------------------------------------------------------------------
-- Umschalter (Segmente), Überschrift, Tooltip-Hilfe
---------------------------------------------------------------------------
local SEGMENT_ON = rgba(1, 0.82, 0, 0.14)

local function segmentLayout(group)
	local x = 0
	for _, button in ipairs(group.buttons) do
		button:ClearAllPoints()
		button:SetPoint("LEFT", x, 0)
		x = x + button:GetWidth() + 3
	end
	group:SetSize(x, 20)
end

local function segmentSelect(group, index)
	group.index = index
	for i, button in ipairs(group.buttons) do
		local chosen = i == index
		if chosen then button:SetLook(SEGMENT_ON, C.gold) else button:SetLook() end
		-- Schrift: klassisch ist die Wahl weiß, modern golden
		local white = chosen == (button.classic == true)
		button:SetNormalFontObject(W.F(white and "GameFontHighlightSmall" or "GameFontNormalSmall"))
	end
end

function W.Seg(parent, labels, onSelect, widths)
	local group = CreateFrame("Frame", nil, parent)
	group.buttons = {}
	group.Layout = segmentLayout
	group.Select = segmentSelect
	for i, text in ipairs(labels) do
		local width = (widths and widths[i]) or (#text * 6 + 22)
		local button = W.Button(group, text, width, 20)
		button:SetScript("OnClick", function()
			group:Select(i)
			if onSelect then onSelect(i) end
		end)
		group.buttons[i] = button
	end
	group:Layout()
	relayoutOnFont[#relayoutOnFont + 1] = group
	group:Select(1)
	return group
end

function W.Title(parent, text, x, y)
	local title = Label(parent, text, "GameFontNormal")
	title:SetPoint("TOPLEFT", x or 10, y or -9)
	return title
end

local function showHelp(frame)
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	GameTooltip:AddLine(frame.slTipTitle)
	if frame.slTipText then GameTooltip:AddLine(frame.slTipText, 1, 1, 1, true) end
	GameTooltip:Show()
end
local function hideHelp() GameTooltip:Hide() end

function W.Tip(frame, title, text)
	frame.slTipTitle = title
	frame.slTipText = text
	frame:SetScript("OnEnter", showHelp)
	frame:SetScript("OnLeave", hideHelp)
end

---------------------------------------------------------------------------
-- Liste mit eigener Bildlaufleiste
---------------------------------------------------------------------------
local SCROLL_W = 14
local ARROW_LIT, ARROW_DIM = rgba(0.9, 0.9, 0.9), rgba(0.45, 0.47, 0.5)
local HOLD_FIRST, HOLD_NEXT = 0.35, 0.06

local function setArrowLit(button, lit)
	local color = lit and ARROW_LIT or ARROW_DIM
	button.l1:SetColorTexture(unpack(color))
	button.l2:SetColorTexture(unpack(color))
end

-- Pfeil aus zwei Strichen (^ oder v)
local function makeArrow(parent, pointsUp)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(SCROLL_W, SCROLL_W)
	Fill(button, C.btn)
	Edge(button, C.btnEdge)
	local mid = SCROLL_W / 2
	local tip = pointsUp and 2 or -2
	local function stroke(x1, y1, x2, y2)
		local line = button:CreateLine(nil, "ARTWORK")
		line:SetThickness(1.6)
		line:SetStartPoint("BOTTOMLEFT", button, x1, y1)
		line:SetEndPoint("BOTTOMLEFT", button, x2, y2)
		return line
	end
	button.l1 = stroke(mid - 4, mid - tip, mid, mid + tip)
	button.l2 = stroke(mid, mid + tip, mid + 4, mid - tip)
	button.SetArrowEnabled = setArrowLit
	button:SetArrowEnabled(true)
	local glow = button:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.12)
	return button
end

-- Gedrückt halten: nach kurzer Pause schnell weiterblättern
local function holdTick(button, elapsed)
	button.wait = button.wait - elapsed
	if button.wait > 0 then return end
	button.wait = HOLD_NEXT
	button.list:ScrollBy(button.step)
end
local function holdStart(button)
	button.list:ScrollBy(button.step)
	button.wait = HOLD_FIRST
	button:SetScript("OnUpdate", holdTick)
end
local function holdStop(frame) frame:SetScript("OnUpdate", nil) end

function W.List(parent, rowHeight, makeRow, fillRow)
	local list = CreateFrame("Frame", nil, parent)
	list.rows, list.offset, list.data = {}, 0, {}

	local bar = CreateFrame("Frame", nil, list)
	bar:SetPoint("TOPRIGHT")
	bar:SetPoint("BOTTOMRIGHT")
	bar:SetWidth(SCROLL_W)
	bar:EnableMouse(true)
	Fill(bar, rgba(0.03, 0.035, 0.04))
	Edge(bar, C.inputEdge)
	bar:Hide()

	local upArrow = makeArrow(bar, true)
	local downArrow = makeArrow(bar, false)
	upArrow:SetPoint("TOP")
	downArrow:SetPoint("BOTTOM")
	upArrow.step, downArrow.step = -1, 1
	for _, arrow in ipairs({ upArrow, downArrow }) do
		arrow.list = list
		arrow:SetScript("OnMouseDown", holdStart)
		arrow:SetScript("OnMouseUp", holdStop)
		arrow:SetScript("OnHide", holdStop)
	end

	local track = CreateFrame("Frame", nil, bar)
	track:SetPoint("TOPLEFT", upArrow, "BOTTOMLEFT", 0, -1)
	track:SetPoint("BOTTOMRIGHT", downArrow, "TOPRIGHT", 0, 1)
	local thumb = CreateFrame("Button", nil, track)
	thumb:SetWidth(SCROLL_W - 2)
	thumb.bg = Fill(thumb, rgba(0.42, 0.45, 0.5), "ARTWORK")
	local thumbGlow = thumb:CreateTexture(nil, "HIGHLIGHT")
	thumbGlow:SetAllPoints()
	thumbGlow:SetColorTexture(1, 0.82, 0, 0.35)

	local function rowsShown() return max(1, floor((list:GetHeight() or 0) / rowHeight)) end
	local function lastOffset() return max(0, #list.data - rowsShown()) end
	local function moveTo(target)
		target = floor(target + 0.5)
		target = min(lastOffset(), target)
		target = max(0, target)
		if target == list.offset then return end
		list.offset = target
		list:Update()
	end
	function list:ScrollBy(delta) moveTo(self.offset + delta) end

	local function addRow(index)
		local row = makeRow(list)
		local y = -(index - 1) * rowHeight
		row:SetHeight(rowHeight - 2)
		row:SetPoint("TOPLEFT", 0, y)
		row:SetPoint("TOPRIGHT", -(SCROLL_W + 4), y)
		list.rows[index] = row
	end

	local function placeThumb(shown, total, top)
		local space = track:GetHeight() or 0
		local size = max(20, space * shown / total)
		thumb:SetHeight(size)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", track, "TOP", 0, -(space - size) * (list.offset / top))
		local canUp, canDown = list.offset > 0, list.offset < top
		upArrow:SetEnabled(canUp)
		upArrow:SetArrowEnabled(canUp)
		downArrow:SetEnabled(canDown)
		downArrow:SetArrowEnabled(canDown)
	end

	function list:Update()
		local shown = rowsShown()
		for i = #self.rows + 1, shown do addRow(i) end
		local total = #self.data
		local top = max(0, total - shown)
		if self.offset > top then self.offset = top end
		for i, row in ipairs(self.rows) do
			local index = self.offset + i
			local item
			if i <= shown then item = self.data[index] end
			if item then
				row.item, row.index = item, index
				fillRow(row, item, index)
				row:Show()
			else
				row.item, row.index = nil, nil
				row:Hide()
			end
		end
		if total <= shown then
			bar:Hide()
			return
		end
		placeThumb(shown, total, top)
		bar:Show()
	end

	-- Ziehen am Griff
	local function cursorY()
		local _, y = GetCursorPosition()
		return y / track:GetEffectiveScale()
	end
	local function dragTick(self)
		if not IsMouseButtonDown("LeftButton") then
			self:SetScript("OnUpdate", nil)
			return
		end
		local room = (track:GetHeight() or 0) - self:GetHeight()
		local top = lastOffset()
		if room <= 0 or top <= 0 then return end
		moveTo(self.startOff + (self.startY - cursorY()) / room * top)
	end
	thumb:SetScript("OnMouseDown", function(self)
		self.startY = cursorY()
		self.startOff = list.offset
		self:SetScript("OnUpdate", dragTick)
	end)
	thumb:SetScript("OnMouseUp", holdStop)
	thumb:SetScript("OnHide", holdStop)
	-- Klick neben den Griff: eine Seite weiter
	bar:SetScript("OnMouseDown", function()
		for _, part in ipairs({ thumb, upArrow, downArrow }) do
			if part:IsMouseOver() then return end
		end
		local page = rowsShown()
		if cursorY() > (thumb:GetTop() or 0) then page = -page end
		list:ScrollBy(page)
	end)

	function list:SetData(items)
		self.data = items or {}
		self:Update()
	end
	-- Zeile idx sichtbar machen
	function list:ScrollTo(idx)
		local shown = rowsShown()
		if idx <= self.offset then
			self.offset = idx - 1
		elseif idx > self.offset + shown then
			self.offset = idx - shown
		end
		self.offset = max(0, self.offset)
		self:Update()
	end

	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(self, delta) self:ScrollBy(delta * -2) end)
	list:SetScript("OnSizeChanged", list.Update)
	return list
end

---------------------------------------------------------------------------
-- Aufklappmenü: ein gemeinsames Fenster für alle Menüs
---------------------------------------------------------------------------
local menuFrame
local ITEM_H = 20
local MENU_MIN_W = 160

-- schließt sich, wenn die Maus 1,2 s weg ist (geprüft alle 0,1 s)
local function menuIdle(self, elapsed)
	self.tick = self.tick + elapsed
	if self.tick < 0.1 then return end
	local passed = self.tick
	self.tick = 0
	local hovered = self:IsMouseOver() or (self.anchor and self.anchor:IsMouseOver())
	if hovered then
		self.idle = 0
		return
	end
	self.idle = self.idle + passed
	if self.idle > 1.2 then self:Hide() end
end

local function menuItemClick(item)
	local entry, request = item.entry, item.call
	if entry.onClick then entry.onClick() end
	menuFrame:Hide()
	if entry.keepOpen then W.Menu(request[1], request[2], request[3]) end
end

local function menuItem(index)
	local existing = menuFrame.items[index]
	if existing then return existing end
	local item = CreateFrame("Button", nil, menuFrame)
	item:SetHeight(ITEM_H)
	local glow = item:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.08)
	item.box = item:CreateTexture(nil, "ARTWORK")
	item.box:SetSize(10, 10)
	item.box:SetPoint("LEFT", 8, 0)
	item.text = Label(item, "", "GameFontHighlightSmall")
	item.text:SetPoint("LEFT", 24, 0)
	local y = -4 - (index - 1) * ITEM_H
	item:SetPoint("TOPLEFT", 1, y)
	item:SetPoint("TOPRIGHT", -1, y)
	item:SetScript("OnClick", menuItemClick)
	menuFrame.items[index] = item
	return item
end

local function createMenuFrame()
	menuFrame = CreateFrame("Frame", "KaboomKitMenu", UIParent)
	menuFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	menuFrame.bg = Fill(menuFrame, rgba(0.05, 0.055, 0.065, 0.98))
	Edge(menuFrame, C.boxEdge)
	menuFrame:EnableMouse(true)
	menuFrame.items = {}
	menuFrame:Hide()
	menuFrame:SetScript("OnShow", function(self)
		self.idle = 0
		self.tick = 0
	end)
	menuFrame:SetScript("OnUpdate", Kit.SafeUpdate("Menü", menuIdle))
end

-- Lage in UIParent-Koordinaten: unter dem Anker (oder am Mauszeiger), im Bild gehalten.
-- Reicht der Platz rechts nicht, geht das Menü nach links auf, reicht er unten nicht, nach oben.
local function placeMenu(anchor, atCursor, w, h)
	local scale = UIParent:GetEffectiveScale()
	local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
	local left, right, top, bottom
	local useAnchor = not atCursor and anchor and anchor.GetLeft and anchor:GetLeft()
	if useAnchor then
		local k = anchor:GetEffectiveScale() / scale
		left, right = anchor:GetLeft() * k, anchor:GetRight() * k
		top, bottom = anchor:GetTop() * k, anchor:GetBottom() * k
	else
		local cx, cy = GetCursorPosition()
		left, top = cx / scale, cy / scale
		right, bottom = left, top
	end
	local x = left
	if atCursor then x = left + 2 end
	if x + w > screenW then x = right - w end
	local y = bottom - 2
	if y - h < 0 then y = top + 2 + h end
	x = max(0, min(x, screenW - w))
	y = min(screenH, max(y, h))
	return x, y
end

function W.Menu(anchor, entries, atCursor)
	if not menuFrame then createMenuFrame() end
	if menuFrame:IsShown() and menuFrame.anchor == anchor then
		menuFrame:Hide()
		return
	end
	menuFrame.anchor = anchor
	local request = { anchor, entries, atCursor }
	local list = entries
	if type(entries) == "function" then list = entries() end
	for _, item in ipairs(menuFrame.items) do item:Hide() end
	local width = MENU_MIN_W
	for i, entry in ipairs(list) do
		local item = menuItem(i)
		item.entry, item.call = entry, request
		local text = entry.text
		if entry.disabled then text = "|cff808080" .. text .. "|r" end
		item.text:SetText(text)
		width = max(width, item.text:GetStringWidth() + 40)
		if entry.checked == nil then
			item.box:Hide()
		else
			local color = entry.color or C.gold
			item.box:SetColorTexture(color[1], color[2], color[3], entry.checked and 1 or 0.2)
			item.box:Show()
		end
		item:Show()
	end
	local height = #list * ITEM_H + 8
	menuFrame:SetSize(width, height)
	menuFrame:ClearAllPoints()
	local x, y = placeMenu(anchor, atCursor, width, height)
	menuFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
	menuFrame:SetClampedToScreen(true)
	menuFrame:Show()
end

function W.CloseMenu()
	if menuFrame then menuFrame:Hide() end
end

---------------------------------------------------------------------------
-- Diagramm
---------------------------------------------------------------------------
-- Neuzeichnen sammeln: höchstens einmal pro Bild, nur sichtbare Diagramme
local dirtyCharts = {}
local redrawer = CreateFrame("Frame")
redrawer:Hide()
redrawer:SetScript("OnUpdate", function(self)
	self:Hide()
	local batch = dirtyCharts
	dirtyCharts = {}
	for chart in pairs(batch) do
		if chart:IsVisible() then
			Kit.Call("Graph", chart.Redraw, chart)
		else
			chart.stale = true
		end
	end
end)
local function redrawSoon(chart)
	dirtyCharts[chart] = true
	redrawer:Show()
end

-- Maus über dem Diagramm: Spalte unter dem Zeiger markieren und erklären
local function hoverUpdate(plot)
	local chart = plot.chart
	local spec = chart.spec
	if not spec or not spec.hover or spec.empty then return end
	local width = plot:GetWidth()
	local count = max(1, spec.n or 1)
	local mouseX = GetCursorPosition() / plot:GetEffectiveScale() - (plot:GetLeft() or 0)
	local column = floor(mouseX / (width / count)) + 1
	column = min(count, max(1, column))
	if column == chart.hoverI then return end
	chart.hoverI = column
	local x = (column - 0.5) * width / count
	local mark = chart.marker
	mark:ClearAllPoints()
	mark:SetPoint("TOP", plot, "TOPLEFT", x, 0)
	mark:SetPoint("BOTTOM", plot, "BOTTOMLEFT", x, 0)
	mark:Show()
	GameTooltip:SetOwner(chart, "ANCHOR_CURSOR")
	GameTooltip:ClearLines()
	for i, row in ipairs(spec.hover(column) or {}) do
		if type(row) == "table" then
			GameTooltip:AddDoubleLine(row[1], row[2], 0.7, 0.7, 0.7, 1, 1, 1)
		elseif i == 1 then
			GameTooltip:AddLine(row, 1, 0.82, 0)
		else
			GameTooltip:AddLine(row, 0.8, 0.8, 0.8)
		end
	end
	GameTooltip:Show()
end
local function hoverStop(plot)
	plot:SetScript("OnUpdate", nil)
	local chart = plot.chart
	if not chart.hoverI then return end
	chart.hoverI = nil
	chart.marker:Hide()
	if GameTooltip:GetOwner() == chart then GameTooltip:Hide() end
end

-- Wertebereich über alle Reihen, mit 8 % Rand; Balken beginnen bei 0
local function valueRange(spec, count)
	if spec.yMin and spec.yMax then return spec.yMin, spec.yMax end
	local low, high
	local function include(v)
		if not v then return end
		low = (low and min(low, v)) or v
		high = (high and max(high, v)) or v
	end
	for _, series in ipairs(spec.lines or {}) do
		for i = 1, count do include(series.vals[i]) end
	end
	local withBars = spec.bars and #spec.bars > 0
	if withBars then
		for _, series in ipairs(spec.bars) do
			for i = 1, count do include(series.vals[i]) end
		end
	end
	for _, mark in ipairs(spec.hlines or {}) do include(mark[1]) end
	if withBars then include(0) end
	low, high = low or 0, high or 1
	if high - low < 1e-6 then low, high = low - 1, high + 1 end
	local margin = (high - low) * 0.08
	local bottom = spec.yMin
	if not bottom then
		if withBars and low >= 0 then bottom = 0 else bottom = low - margin end
	end
	if spec.floor0 and low >= 0 and bottom < 0 then bottom = 0 end
	return bottom, spec.yMax or (high + margin)
end

function W.Chart(parent, opts)
	opts = opts or {}
	local mini = opts.mini
	local chart = CreateFrame("Frame", nil, parent)
	local plot = CreateFrame("Frame", nil, chart)
	if mini then
		plot:SetPoint("TOPLEFT", 0, 0)
		plot:SetPoint("BOTTOMRIGHT", 0, 0)
	else
		plot:SetPoint("TOPLEFT", 0, -4)
		plot:SetPoint("BOTTOMRIGHT", -(opts.padRight or 58), opts.padBottom or 14)
	end
	plot.chart = chart
	chart.plot = plot

	-- wiederverwendbare Linien, Flächen und Beschriftungen
	local pools = { line = {}, tex = {}, text = {} }
	local used = { line = 0, tex = 0, text = 0 }
	local function takeLine()
		used.line = used.line + 1
		local line = pools.line[used.line]
		if not line then
			line = plot:CreateLine(nil, "ARTWORK")
			line:SetTexture(W.LINE_TEX)
			pools.line[used.line] = line
		end
		line:Show()
		return line
	end
	local function takeTex(color)
		used.tex = used.tex + 1
		local tex = pools.tex[used.tex]
		if not tex then
			tex = plot:CreateTexture(nil, "BORDER")
			pools.tex[used.tex] = tex
		end
		tex:SetDrawLayer("BORDER")
		tex:SetVertexColor(1, 1, 1, 1)
		tex:ClearAllPoints()
		if color then tex:SetColorTexture(unpack(color)) end
		tex:Show()
		return tex
	end
	local function takeText(text)
		used.text = used.text + 1
		local label = pools.text[used.text]
		if not label then
			label = chart:CreateFontString(nil, "OVERLAY")
			label:SetFontObject(W.F("GameFontDisableSmall"))
			pools.text[used.text] = label
		end
		label:ClearAllPoints()
		label:SetText(text)
		label:Show()
		return label
	end

	local emptyText = Label(chart, "", "GameFontDisableSmall", "CENTER")
	emptyText:SetPoint("CENTER", plot, "CENTER")
	emptyText:SetWidth(260)
	local marker = plot:CreateTexture(nil, "OVERLAY")
	marker:SetColorTexture(unpack(C.marker))
	marker:SetWidth(1)
	marker:Hide()
	chart.marker = marker

	function chart:Clear()
		for kind, pool in pairs(pools) do
			for i = 1, used[kind] do pool[i]:Hide() end
			used[kind] = 0
		end
		emptyText:Hide()
	end

	function chart:Redraw()
		self.stale = nil
		self:Clear()
		local spec = self.spec
		if not spec then return end
		if spec.empty then
			emptyText:SetText(spec.empty)
			emptyText:Show()
			return
		end
		local width, height = plot:GetWidth(), plot:GetHeight()
		if not width or width < 4 or not height or height < 4 then return end
		local px = pixelOf(plot)
		local count = max(1, spec.n or 1)
		local bottom, top = valueRange(spec, count)
		local span = top - bottom
		if span <= 0 then span = 1 end
		local colW = width / count
		local function xOf(i) return (i - 0.5) * colW end
		local function yOf(v) return (v - bottom) / span * height end
		local function onPixel(v) return floor(v / px + 0.5) * px end

		-- Raster und Achsenbeschriftung
		if not mini then
			for step = 0, 3 do
				local v = bottom + span * step / 3
				local gridLine = takeTex(C.grid)
				gridLine:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, onPixel(yOf(v)))
				gridLine:SetSize(width, px)
				if spec.yFormat then
					takeText(spec.yFormat(v)):SetPoint("LEFT", plot, "BOTTOMRIGHT", 5, yOf(v))
				end
			end
			for _, mark in ipairs(spec.xLabels or {}) do
				takeText(mark[2]):SetPoint("TOP", plot, "BOTTOMLEFT", xOf(mark[1]), -2)
			end
		end

		-- Balken (fehlende Werte als flacher grauer Strich, wenn gap gesetzt)
		local zeroY = yOf(max(bottom, min(top, 0)))
		local barWidth = max(1, colW * 0.76)
		for _, series in ipairs(spec.bars or {}) do
			local colorFor = type(series.color) == "function" and series.color
			for i = 1, count do
				local v = series.vals[i]
				local x = (i - 1) * colW + colW * 0.12
				if v then
					local color
					if colorFor then color = colorFor(v, i) or C.barBlue else color = series.color or C.barBlue end
					local y = yOf(v)
					local bar = takeTex(color)
					bar:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, min(y, zeroY))
					bar:SetSize(barWidth, max(1, abs(y - zeroY)))
				elseif series.gap then
					local stub = takeTex(C.gap)
					stub:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, zeroY - 2)
					stub:SetSize(barWidth, 4)
				end
			end
		end

		-- Waagerechte Marken (Ziel, Hoch/Tief …), wahlweise gestrichelt
		local dashLen, dashStep = 6 * px, 10 * px
		for _, mark in ipairs(spec.hlines or {}) do
			local v = mark[1]
			if v and v >= bottom and v <= top then
				local y = onPixel(yOf(v))
				if mark[3] then
					for x = 0, width - 0.001, dashStep do
						local piece = takeTex(mark[2])
						piece:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, y)
						piece:SetSize(min(dashLen, width - x), 2 * px)
					end
				else
					local whole = takeTex(mark[2])
					whole:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
					whole:SetSize(width, 2 * px)
				end
			end
		end

		local function stroke(x1, y1, x2, y2, color, thickness)
			local line = takeLine()
			line:SetThickness(thickness)
			line:SetVertexColor(unpack(color))
			line:SetStartPoint("BOTTOMLEFT", plot, x1, y1)
			line:SetEndPoint("BOTTOMLEFT", plot, x2, y2)
		end
		-- gestrichelte Brücke über Lücken
		local function dashedStroke(x1, y1, x2, y2, color)
			local dx, dy = x2 - x1, y2 - y1
			local length = sqrt(dx * dx + dy * dy)
			if length < 1 then return end
			for from = 0, length - 0.001, dashStep do
				local a, b = from / length, min(from + dashLen, length) / length
				stroke(x1 + dx * a, y1 + dy * a, x1 + dx * b, y1 + dy * b, color, 3)
			end
		end
		local function dot(x, y, color, size)
			local d = takeTex()
			d:SetDrawLayer("OVERLAY")
			d:SetTexture(W.DOT_TEX)
			d:SetVertexColor(unpack(color))
			d:SetPoint("CENTER", plot, "BOTTOMLEFT", x, y)
			d:SetSize(size, size)
		end

		-- Kurven; einzelne Punkte ohne Nachbarn bekommen einen kleinen Punkt
		for _, series in ipairs(spec.lines or {}) do
			local color = series.color or C.lineBlue
			local thickness = 2 * (series.width or (mini and 1.2 or 2))
			local values = series.vals
			local prevX, prevY -- letzter Punkt direkt davor (ohne Lücke)
			local seenX, seenY -- letzter Punkt überhaupt
			for i = 1, count do
				local v = values[i]
				if v then
					local x, y = xOf(i), yOf(v)
					if not prevX and seenX and series.bridge then dashedStroke(seenX, seenY, x, y, series.bridge) end
					if prevX then stroke(prevX, prevY, x, y, color, thickness) end
					local alone = not prevX and not values[i + 1]
					if series.dots or alone then dot(x, y, color, series.dots and 7 or 4) end
					prevX, prevY, seenX, seenY = x, y, x, y
				else
					prevX, prevY = nil, nil
				end
			end
		end
	end

	function chart:SetSpec(spec)
		self.spec = spec
		self.hoverI = nil
		marker:Hide()
		if self:IsVisible() then self:Redraw() else self.stale = true end
	end
	chart:SetScript("OnSizeChanged", redrawSoon)
	chart:SetScript("OnShow", function(self)
		if self.stale then redrawSoon(self) end
	end)

	if not mini then
		plot:EnableMouse(true)
		plot:SetScript("OnEnter", function(self)
			self:SetScript("OnUpdate", Kit.SafeUpdate("Graph (Maus)", hoverUpdate))
		end)
		plot:SetScript("OnLeave", hoverStop)
		plot:SetScript("OnHide", hoverStop)
	end
	return chart
end

---------------------------------------------------------------------------
-- Gegenstandslinks annehmen: Shift-Klick in ein Feld mit Fokus, oder hineinziehen
---------------------------------------------------------------------------
local linkFields = {}
local lastLinkAt = 0

-- Shift-Klick auf einen Stapel öffnet nebenbei das Teilen-Fenster: wieder zumachen
local function hideStackSplit()
	local split = _G.StackSplitFrame
	if split and split:IsShown() then split:Hide() end
end

local function takeLink(link)
	if type(link) ~= "string" or not link:find("item:", 1, true) then return end
	for field, callback in pairs(linkFields) do
		if field:HasFocus() and field:IsVisible() then
			local now = GetTime()
			-- beide Haken können denselben Klick melden
			if now - lastLinkAt < 0.1 then return end
			lastLinkAt = now
			local id = tonumber(link:match("item:(%d+)"))
			if not id then return end
			field:ClearFocus()
			callback(id, link:match("%[(.-)%]"))
			hideStackSplit()
			C_Timer.After(0, hideStackSplit)
			return
		end
	end
end

do
	local chatUtil = _G.ChatFrameUtil
	local hookedUtil = chatUtil and type(chatUtil.InsertLink) == "function"
	if hookedUtil then hooksecurefunc(chatUtil, "InsertLink", takeLink) end
	local oldInsert = _G.ChatEdit_InsertLink
	local sameFunction = hookedUtil and oldInsert == chatUtil.InsertLink
	if type(oldInsert) == "function" and not sameFunction then hooksecurefunc("ChatEdit_InsertLink", takeLink) end
end

function W.AcceptLinks(edit, callback)
	linkFields[edit] = callback
	local function fromCursor()
		local kind, id = GetCursorInfo()
		if kind ~= "item" or not id then return end
		ClearCursor()
		callback(id, Kit.ItemName(id))
	end
	edit:SetScript("OnReceiveDrag", fromCursor)
	edit:HookScript("OnMouseDown", function()
		if GetCursorInfo() then fromCursor() end
	end)
end

---------------------------------------------------------------------------
-- Knopf am Rand der Minikarte (seit 0.2.0)
-- opts = { name, icon, title, tip, onClick(self, button), store = function() return tabelle end, angle = Grad }
-- Die Lage ist ein Winkel um die Minikarte (store().angle); verschieben durch Ziehen mit links.
---------------------------------------------------------------------------
local function savedAngle(button)
	local o = button.opts
	local saved = o.store and o.store()
	return (saved and saved.angle) or o.angle or 180
end

local function placeOnRing(button, angle)
	local rad = math.rad(angle or savedAngle(button))
	local radius = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * radius, math.sin(rad) * radius)
end

local function angleToCursor()
	local centerX, centerY = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	return math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
end

-- Ziehen startet, sobald die Maus bei gedrückter Taste 3 Pixel weit gewandert ist (ohne Ruck);
-- die Lage folgt jedem Bild, gespeichert wird erst beim Loslassen.
local function followCursor(self)
	if not IsMouseButtonDown("LeftButton") then return end
	if not self.dragging then
		local x, y = GetCursorPosition()
		local dx, dy = x - self.downX, y - self.downY
		if dx * dx + dy * dy < 9 then return end
		self.dragging = true
		self:LockHighlight()
		GameTooltip:Hide()
	end
	self.angle = angleToCursor()
	placeOnRing(self, self.angle)
end

local function ringTexture(button, layer, path, size, point)
	local t = button:CreateTexture(nil, layer)
	t:SetTexture(path)
	t:SetSize(size, size)
	if point then t:SetPoint("TOPLEFT", 7, -5) else t:SetPoint("TOPLEFT") end
	return t
end

function W.MinimapButton(opts)
	local b = CreateFrame("Button", opts.name, Minimap)
	b.opts = opts
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	ringTexture(b, "BACKGROUND", "Interface\\Minimap\\UI-Minimap-Background", 20, true)
	b.icon = ringTexture(b, "ARTWORK", opts.icon or W.QUESTION, 20, true)
	b.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	ringTexture(b, "OVERLAY", "Interface\\Minimap\\MiniMap-TrackingBorder", 53, false)
	b:SetScript("OnMouseDown", function(self, mouse)
		self.dragging = false
		if mouse ~= "LeftButton" then return end
		self.downX, self.downY = GetCursorPosition()
		self:SetScript("OnUpdate", followCursor)
	end)
	b:SetScript("OnMouseUp", function(self)
		self:SetScript("OnUpdate", nil)
		if not self.dragging then return end
		local saved = opts.store and opts.store()
		if saved and self.angle then saved.angle = self.angle end
		self:UnlockHighlight()
	end)
	b:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnClick", function(self, mouse)
		if self.dragging then -- Loslassen nach dem Ziehen ist kein Klick
			self.dragging = false
			return
		end
		if opts.onClick then Kit.Call(opts.title or "Minikarte", opts.onClick, self, mouse) end
	end)
	b:SetScript("OnEnter", function(self)
		if self.dragging then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(opts.title or "")
		if opts.tip then GameTooltip:AddLine(opts.tip, 1, 1, 1, true) end
		GameTooltip:AddLine("Ziehen: Knopf um die Minikarte verschieben", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.Place = placeOnRing
	placeOnRing(b)
	return b
end

---------------------------------------------------------------------------
-- Spielfenster (seit 0.14.0): echter äußerer WoW-Rahmen wie bei „Karte & Questlog“
-- (PortraitFrameTemplate: goldener Titel, rotes X, Porträt-Kreis); innen dunkler Questlog-Grund
-- für helle Spielschrift. Fehlt die Vorlage, gibt es einen schlichten Ersatzrahmen.
-- opts = { name, title, icon, w, h, onClose } → Frame mit .inset, .close, .kitReal
---------------------------------------------------------------------------
local FRAME_TEMPLATES = { "PortraitFrameTemplate", "ButtonFrameTemplate" }
local INSET_ATLASES = { "QuestLog-main-background", "questlog-main-background", "QuestLogBackground" }

local function hasAtlas(name)
	local info = C_Texture and C_Texture.GetAtlasInfo
	return name and info and info(name) ~= nil
end

local function firstAtlas()
	for _, name in ipairs(INSET_ATLASES) do
		if hasAtlas(name) then return name end
	end
end

local function setFrameTitle(f, text)
	if f.SetTitle then return f:SetTitle(text) end
	local fs = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
	if fs then return fs:SetText(text) end
	fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("TOP", 0, -6)
	fs:SetText(text)
	f.kitTitle = fs
end

local function setFramePortrait(f, icon)
	if f.SetPortraitToAsset then
		pcall(f.SetPortraitToAsset, f, icon)
		return
	end
	local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait or (f.GetPortrait and f:GetPortrait())
	if not portrait then return end
	if SetPortraitToTexture then pcall(SetPortraitToTexture, portrait, icon) else portrait:SetTexture(icon) end
end

local function frameCloseButton(f)
	local close = f.CloseButton or (f.TitleContainer and f.TitleContainer.CloseButton)
	if close then return close end
	local ok, made = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	close = ok and made or W.Button(f, "X", 20, 20)
	close:SetPoint("TOPRIGHT", 2, 2)
	return close
end

function W.GameFrame(opts)
	opts = opts or {}
	local f
	for _, template in ipairs(FRAME_TEMPLATES) do
		local ok, made = pcall(CreateFrame, "Frame", opts.name, UIParent, template)
		if ok and made then
			f = made
			break
		end
	end
	local real = f ~= nil
	if not real then
		f = CreateFrame("Frame", opts.name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		Fill(f, rgba(0.06, 0.05, 0.04, 0.97))
		Edge(f, rgba(0.45, 0.36, 0.2))
	end
	f:SetSize(opts.w or 320, opts.h or 300)
	if f.ButtonFrameTemplate_HidePortrait == nil and ButtonFrameTemplate_HideButtonBar then
		pcall(ButtonFrameTemplate_HideButtonBar, f)
	end
	setFrameTitle(f, opts.title or "")
	if opts.icon then setFramePortrait(f, opts.icon) end
	local close = frameCloseButton(f)
	close:SetScript("OnClick", function()
		if opts.onClose then Kit.Call("Schließen", opts.onClose) else f:Hide() end
	end)
	f.close = close

	-- Innenfläche unter dem Porträt, abgedunkelt für gut lesbare helle Schrift
	local inset = CreateFrame("Frame", nil, f)
	if real then inset:SetPoint("TOPLEFT", 8, -62) else inset:SetPoint("TOPLEFT", 6, -28) end
	inset:SetPoint("BOTTOMRIGHT", -8, 8)
	local ground = inset:CreateTexture(nil, "BACKGROUND")
	ground:SetAllPoints()
	local atlas = firstAtlas()
	if atlas then ground:SetAtlas(atlas, false) else ground:SetColorTexture(0.11, 0.085, 0.06, 1) end
	local dim = inset:CreateTexture(nil, "BORDER")
	dim:SetAllPoints()
	dim:SetColorTexture(0, 0, 0, atlas and 0.45 or 0)
	Edge(inset, rgba(0.28, 0.22, 0.13))
	f.inset, f.kitReal = inset, real

	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:Hide()
	return f
end

---------------------------------------------------------------------------
-- Kopierfeld (seit 0.16.0): mehrzeiliger Text zum Markieren und Kopieren (Strg+C), mit Rollbalken.
-- Tippen ändert nichts, der Text springt zurück. box:SetText(t), box:SelectAll()
-- Seit 0.21.0: W.CopyBox(parent, true) = beschreibbar (zum Einfügen), box:GetText()
---------------------------------------------------------------------------
function W.CopyBox(parent, editable)
	local box = W.Box(parent)
	local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 6, -6)
	scroll:SetPoint("BOTTOMRIGHT", -26, 6)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(W.F("GameFontHighlightSmall"))
	edit:SetWidth(400)
	edit:SetTextInsets(2, 2, 2, 2)
	scroll:SetScrollChild(edit)
	scroll:SetScript("OnSizeChanged", function(_, width) edit:SetWidth(max(50, width)) end)
	local content = ""
	if not editable then
		edit:SetScript("OnTextChanged", function(self, byUser)
			if not byUser then return end
			self:SetText(content)
			self:HighlightText()
		end)
		edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	else
		edit:SetMaxLetters(0)
		edit:SetHeight(200)
		scroll:SetScript("OnSizeChanged", function(_, width, height)
			edit:SetWidth(max(50, width))
			edit:SetHeight(max(20, height or 20))
		end)
	end
	edit:SetScript("OnEscapePressed", edit.ClearFocus)
	box:EnableMouse(true)
	box:SetScript("OnMouseDown", function() edit:SetFocus() end)
	box.SetText = function(_, text)
		content = text or ""
		edit:SetText(content)
		edit:SetCursorPosition(0)
	end
	box.GetText = function() return edit:GetText() end
	box.SelectAll = function()
		edit:SetFocus()
		edit:HighlightText()
	end
	box.edit, box.scroll = edit, scroll
	return box
end

---------------------------------------------------------------------------
-- Vorschläge beim Tippen (seit 0.19.0): Liste unter einem Eingabefeld.
-- source(text) -> { { text, icon, value }, ... } (höchstens 10 werden gezeigt), onPick(entry).
-- Pfeil hoch/runter wählt, Enter nimmt die markierte (sonst die erste), Esc schließt.
-- Erst nach OnEnterPressed/OnEscapePressed des Feldes aufrufen (die werden umhüllt). Gibt das Listenfeld zurück.
-- delay (seit 0.19.1, Standard 0,25 s): gesucht wird erst, wenn so lange keine Taste mehr kam.
---------------------------------------------------------------------------
local SUGGEST_ROWS, SUGGEST_H = 10, 20
function W.Suggest(edit, source, onPick, minChars, delay)
	minChars = minChars or 2
	delay = delay or 0.25
	local drop = CreateFrame("Frame", nil, UIParent)
	drop:SetFrameStrata("FULLSCREEN_DIALOG")
	drop:SetClampedToScreen(true)
	Fill(drop, rgba(0.05, 0.055, 0.065, 0.98))
	Edge(drop, C.boxEdge)
	drop:EnableMouse(true)
	drop:Hide()
	local rows, entries, sel = {}, {}, nil
	local function paint()
		for i, r in ipairs(rows) do
			r.lit:SetShown(i == sel)
		end
	end
	local function pick(i)
		local e = entries[i]
		drop:Hide()
		if e then Kit.Call("Vorschlag", onPick, e) end
	end
	for i = 1, SUGGEST_ROWS do
		local r = CreateFrame("Button", nil, drop)
		r:SetHeight(SUGGEST_H)
		r:SetPoint("TOPLEFT", 1, -2 - (i - 1) * SUGGEST_H)
		r:SetPoint("TOPRIGHT", -1, -2 - (i - 1) * SUGGEST_H)
		r.lit = r:CreateTexture(nil, "BACKGROUND")
		r.lit:SetAllPoints()
		r.lit:SetColorTexture(1, 0.82, 0, 0.14)
		r.lit:Hide()
		local glow = r:CreateTexture(nil, "HIGHLIGHT")
		glow:SetAllPoints()
		glow:SetColorTexture(1, 1, 1, 0.08)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(SUGGEST_H - 4, SUGGEST_H - 4)
		r.icon:SetPoint("LEFT", 4, 0)
		r.text = Label(r, "", "GameFontHighlightSmall")
		r.text:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
		r.text:SetPoint("RIGHT", -4, 0)
		r.text:SetWordWrap(false)
		r:SetScript("OnClick", function() pick(i) end)
		r:SetScript("OnEnter", function() sel = i paint() end)
		rows[i] = r
	end
	local function update()
		local text = strtrim(edit:GetText() or "")
		if #text < minChars or not edit:HasFocus() then drop:Hide() return end
		local ok, list = pcall(source, text)
		entries = (ok and type(list) == "table") and list or {}
		local n = min(#entries, SUGGEST_ROWS)
		if n == 0 then drop:Hide() return end
		for i, r in ipairs(rows) do
			local e = entries[i]
			if i <= n and e then
				r.text:SetText(e.text or "")
				r.icon:SetTexture(e.icon or W.QUESTION)
				r.icon:SetShown(e.icon ~= false)
				r:Show()
			else
				r:Hide()
			end
		end
		sel = nil
		paint()
		drop:ClearAllPoints()
		drop:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 0, -2)
		drop:SetWidth(max(edit:GetWidth() or 0, 280))
		drop:SetHeight(n * SUGGEST_H + 4)
		drop:Show()
	end
	-- erst suchen, wenn kurz Ruhe ist (nicht bei jedem Tastendruck); zu kurz: sofort zu, ohne Suche
	local typed = 0
	edit:HookScript("OnTextChanged", function(_, byUser)
		if not byUser then return end
		typed = typed + 1
		if #strtrim(edit:GetText() or "") < minChars then drop:Hide() return end
		local mine = typed
		C_Timer.After(delay, function() if mine == typed then update() end end)
	end)
	edit:HookScript("OnEditFocusLost", function()
		-- kurz warten, damit ein Klick in die Liste noch ankommt
		C_Timer.After(0.2, function() if not edit:HasFocus() then drop:Hide() end end)
	end)
	edit:HookScript("OnHide", function() drop:Hide() end)
	edit:HookScript("OnArrowPressed", function(_, key)
		if not drop:IsShown() then return end
		local n = min(#entries, SUGGEST_ROWS)
		if key == "DOWN" then sel = (sel or 0) % n + 1 elseif key == "UP" then sel = ((sel or 1) - 2) % n + 1 end
		paint()
	end)
	local enter, escape = edit:GetScript("OnEnterPressed"), edit:GetScript("OnEscapePressed")
	edit:SetScript("OnEnterPressed", function(self, ...)
		if drop:IsShown() and #entries > 0 then return pick(sel or 1) end
		typed = typed + 1 -- eine noch wartende Suche verwerfen
		if enter then return enter(self, ...) end
	end)
	edit:SetScript("OnEscapePressed", function(self, ...)
		if drop:IsShown() then drop:Hide() return end
		if escape then return escape(self, ...) end
	end)
	drop.Refresh = update
	return drop
end

---------------------------------------------------------------------------
-- Rückfrage (seit 0.24.0): eigenes kleines Fenster statt StaticPopup des Spiels.
-- StaticPopupDialogs/StaticPopup_Show aus einem Addon verunreinigen die Spiel-Dialoge (Taint):
-- danach können Blizzard-Fenster „wurde geblockt“ melden. Darum alle Kaboom-Rückfragen hierüber.
-- W.Ask({ text, default, letters, accept = "OK", onAccept = function(text) end })   mit Eingabefeld
-- W.Confirm(text, onYes)                                                           Ja/Nein
---------------------------------------------------------------------------
local dialog
local function closeDialog() if dialog then dialog:Hide() end end
local function makeDialog()
	local f = CreateFrame("Frame", "KaboomKitDialog", UIParent)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetSize(340, 120)
	f:SetPoint("TOP", UIParent, "TOP", 0, -160)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	Fill(f, rgba(0.05, 0.055, 0.065, 0.97))
	Edge(f, C.boxEdge)
	f.text = Label(f, "", "GameFontHighlight", "CENTER")
	f.text:SetPoint("TOPLEFT", 14, -14)
	f.text:SetPoint("TOPRIGHT", -14, -14)
	f.edit = W.Input(f, 300)
	f.edit:SetPoint("TOP", f.text, "BOTTOM", 0, -10)
	f.yes = W.Button(f, OKAY or "OK", 96, 22)
	f.no = W.Button(f, CANCEL or "Abbrechen", 96, 22)
	f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 12)
	f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 12)
	local function accept()
		local fn, value = f.onAccept, f.edit:IsShown() and f.edit:GetText() or nil
		f:Hide()
		if fn then Kit.Call("Rückfrage", fn, value) end
	end
	f.yes:SetScript("OnClick", accept)
	f.no:SetScript("OnClick", closeDialog)
	f.edit:SetScript("OnEnterPressed", accept)
	f.edit:SetScript("OnEscapePressed", closeDialog)
	f:SetScript("OnHide", function(self) self.onAccept = nil self.edit:ClearFocus() end)
	f:Hide()
	if UISpecialFrames then tinsert(UISpecialFrames, "KaboomKitDialog") end -- Esc schließt
	return f
end
local function openDialog(text, withEdit, default, letters, yes, no, onAccept)
	dialog = dialog or makeDialog()
	local f = dialog
	f.text:SetText(text or "")
	f.yes:SetText(yes)
	f.no:SetText(no)
	f.onAccept = onAccept
	f.edit:SetShown(withEdit)
	local h = 14 + (f.text:GetStringHeight() or 14) + 12 + 22 + 12
	if withEdit then
		f.edit:SetMaxLetters(letters or 40)
		f.edit:SetText(default or "")
		h = h + 32
	end
	f:SetHeight(max(90, h))
	f:Show()
	f:Raise()
	if withEdit then
		f.edit:SetFocus()
		f.edit:HighlightText()
	end
end
function W.Ask(o)
	o = o or {}
	openDialog(o.text, true, o.default, o.letters, o.accept or OKAY or "OK", CANCEL or "Abbrechen", o.onAccept)
end
function W.Confirm(text, onYes)
	openDialog(text, false, nil, nil, YES or "Ja", NO or "Nein", onYes and function() onYes() end)
end
W.CloseDialog = closeDialog
