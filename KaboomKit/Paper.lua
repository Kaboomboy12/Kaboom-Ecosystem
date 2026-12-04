-- Kaboom Kit: Pergament-Bausteine im Stil der Quest-Details (seit 0.4.0, überarbeitet 0.5.0)
-- Nachgebaut nach Blizzards QuestMapFrame.DetailsFrame (FrameXML, Mainline):
--   Hintergrund  atlas "QuestDetailsBackgrounds"
--   Rahmen       QuestLogBorderFrameTemplate: atlas "questlog-frame" + "questlog-frame-filigree"
--   Kopfleiste   atlas "questlog-reward-top-frame" (dort sitzt "Zurück")
--   Fußleiste    "questlog-reward-header-top" + "questlog-reward-tile-vertical" + "questlog-reward-bottom",
--                Beschriftung QuestFont_Huge in (0.902, 0.788, 0.671)
--   Schrift      Überschriften QuestTitleFont, Text QuestFont, Farben aus GetMaterialTextColors("Parchment")
-- Fehlt eine Grafik im Client, gibt es einen einfachen Ersatz (altes Quest-Pergament bzw. Farbe).
local Kit = KaboomKit
local W = Kit.W
local C = W.C
local unpack = unpack

local function hasAtlas(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end
W.HasAtlas = hasAtlas

-- Farben wie im Questfenster (Material "Parchment"); Ersatzwerte aus ItemTextFontNormal / QuestTitleFont
C.ink = { 0.18, 0.12, 0.06, 1 }
C.inkTitle = { 0, 0, 0, 1 }
do
	local get = _G.GetMaterialTextColors
	if get then
		local ok, text, title = pcall(get, "Parchment")
		if ok and type(text) == "table" and type(title) == "table" then
			C.ink = { text[1], text[2], text[3], 1 }
			C.inkTitle = { title[1], title[2], title[3], 1 }
		end
	end
end
C.inkSoft = { 0.36, 0.27, 0.16, 1 }    -- Hinweise, erledigte Aufgaben (noch gut lesbar)
C.inkEdge = { 0.36, 0.24, 0.10, 1 }    -- Linien auf dem Pergament
C.paper = { 0.87, 0.78, 0.60, 1 }
C.band = { 0.13, 0.09, 0.06, 0.97 }
C.bandText = { 0.902, 0.788, 0.671, 1 } -- QuestMapRewardsFont

W.PAPER_TEX = "Interface\\QuestFrame\\QuestBG"

local function ink(fs, c)
	fs:SetTextColor(c[1], c[2], c[3])
	return fs
end
W.Ink = ink

local function firstFont(...)
	for i = 1, select("#", ...) do
		local n = select(i, ...)
		if _G[n] and _G[n].GetFont then return n end
	end
	return "GameFontNormal"
end
local Q_TITLE_FONT = firstFont("QuestTitleFont")
local Q_TEXT_FONT = firstFont("QuestFont")
local Q_BAND_FONT = firstFont("QuestFont_Huge", "QuestTitleFont")
local TITLE_FONT, TEXT_FONT, BAND_FONT = Q_TITLE_FONT, Q_TEXT_FONT, Q_BAND_FONT

---------------------------------------------------------------------------
-- Stil "Modern" (seit 0.9.0): dieselben Bausteine, aber flach und schlicht wie Kaboom Capital modern:
-- dunkle Flächen statt Pergament, helle Schrift, einfache Register, schlichter Strich.
-- Gilt ab dem Laden der Oberfläche (W.ApplyStyle), wie der Rest des Baukastens.
---------------------------------------------------------------------------
local function modern() return not W.Classic() end
W.PaperModern = modern
local CLASSIC_INK = {
	ink = C.ink, inkTitle = C.inkTitle, inkSoft = C.inkSoft, inkEdge = C.inkEdge,
	paper = C.paper, band = C.band, bandText = C.bandText,
}
local MODERN_INK = {
	ink = { 0.88, 0.89, 0.91, 1 }, inkTitle = { 1, 1, 1, 1 }, inkSoft = { 0.56, 0.58, 0.62, 1 },
	inkEdge = { 0.30, 0.32, 0.36, 1 }, paper = { 0.075, 0.08, 0.09, 1 }, band = { 0.085, 0.09, 0.105, 1 },
	bandText = { 0.92, 0.92, 0.94, 1 },
}
local applyStyle = W.ApplyStyle
function W.ApplyStyle(...)
	applyStyle(...)
	local m = modern()
	for k, v in pairs(m and MODERN_INK or CLASSIC_INK) do C[k] = v end
	if m then
		TITLE_FONT, TEXT_FONT, BAND_FONT = "GameFontHighlightLarge", "GameFontHighlight", "GameFontNormalLarge"
	else
		TITLE_FONT, TEXT_FONT, BAND_FONT = Q_TITLE_FONT, Q_TEXT_FONT, Q_BAND_FONT
	end
end

-- Pergament-Fläche mit Quest-Rahmen
function W.Paper(parent)
	local f = CreateFrame("Frame", nil, parent)
	if modern() then
		f.bg = W.Fill(f, C.box)
		W.Edge(f, C.boxEdge)
		return f
	end
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	if hasAtlas("QuestDetailsBackgrounds") then
		bg:SetAtlas("QuestDetailsBackgrounds", false)
	elseif bg:SetTexture(W.PAPER_TEX) == false then
		bg:SetColorTexture(unpack(C.paper))
	else
		bg:SetTexCoord(0, 0.586, 0, 0.66)
	end
	f.bg = bg
	if hasAtlas("questlog-frame") then
		local b = CreateFrame("Frame", nil, f)
		b:SetPoint("TOPLEFT", -3, 7)
		b:SetPoint("BOTTOMRIGHT", 3, -6)
		b:SetFrameLevel(f:GetFrameLevel() + 30)
		local t = b:CreateTexture(nil, "BORDER")
		t:SetAtlas("questlog-frame", false)
		t:SetAllPoints()
		if hasAtlas("questlog-frame-filigree") then
			local fil = b:CreateTexture(nil, "ARTWORK")
			fil:SetAtlas("questlog-frame-filigree", true)
			fil:SetPoint("TOP", 0, 1)
		end
		f.border = b
	else
		W.Edge(f, { 0.16, 0.10, 0.05, 1 })
	end
	return f
end

-- Dunkle Kopfleiste oben auf dem Pergament (wie hinter "Zurück")
function W.PaperTop(paper, height)
	local t = CreateFrame("Frame", nil, paper)
	t:SetPoint("TOPLEFT", 0, 0)
	t:SetPoint("TOPRIGHT", 0, 0)
	t:SetHeight(height or 52)
	local tex = t:CreateTexture(nil, "BORDER")
	tex:SetAllPoints()
	if modern() then
		tex:SetColorTexture(unpack(C.bar))
		local line = t:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(unpack(C.boxEdge))
		line:SetHeight(1)
		line:SetPoint("BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT")
	elseif hasAtlas("questlog-reward-top-frame") then
		tex:SetAtlas("questlog-reward-top-frame", false)
	else
		tex:SetColorTexture(unpack(C.band))
	end
	return t
end

-- Überschrift wie Questtitel bzw. "Beschreibung"
function W.PaperTitle(parent, text)
	local fs = W.Label(parent, text, TITLE_FONT)
	return ink(fs, C.inkTitle)
end

-- Fließtext wie Questbeschreibung; bricht um, wenn links und rechts verankert
function W.PaperText(parent, text, soft)
	local fs = W.Label(parent, text, TEXT_FONT)
	fs:SetWordWrap(true)
	fs:SetJustifyV("TOP")
	return ink(fs, soft and C.inkSoft or C.ink)
end

-- Eingabezeile auf Pergament: keine dunkle Box, nur eine Linie darunter (wie Schreiben auf Papier)
local function pFocus(self, on)
	local c = on and (modern() and C.gold or { 0.55, 0.36, 0.05 }) or C.inkEdge
	self.rule:SetColorTexture(c[1], c[2], c[3], on and 0.95 or 0.6)
	self.rule:SetHeight(on and 2 or 1)
end
function W.PaperInput(parent, w, letters)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w or 120, 24)
	e:SetAutoFocus(false)
	e:SetFontObject(W.F(TEXT_FONT))
	e:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
	e:SetTextInsets(2, 2, 0, 0)
	e:SetMaxLetters(letters or 200)
	local rule = e:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("BOTTOMLEFT", 0, 1)
	rule:SetPoint("BOTTOMRIGHT", 0, 1)
	e.rule = rule
	pFocus(e, false)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusGained", function(self) pFocus(self, true) end)
	e:SetScript("OnEditFocusLost", function(self) pFocus(self, false) end)
	return e
end
function W.PaperPlaceholder(edit, text)
	local p = W.Label(edit, text, TEXT_FONT)
	ink(p, C.inkSoft)
	p:SetPoint("LEFT", 2, 0)
	p:SetPoint("RIGHT", -2, 0)
	p:SetWordWrap(false)
	local function refresh() p:SetShown(not edit:HasFocus() and edit:GetText() == "") end
	edit:HookScript("OnTextChanged", refresh)
	edit:HookScript("OnEditFocusGained", refresh)
	edit:HookScript("OnEditFocusLost", refresh)
	refresh()
	return p
end

-- Häkchen wie in den Spiel-Optionen (UI-CheckBox-Up/-Down/-Highlight/-Check)
local function pcLabelWidth(self, w)
	self.label:SetWidth(w)
	self.label:SetWordWrap(true)
	self:SetHitRectInsets(0, -math.min(w, self.label:GetStringWidth()) - 6, 0, 0)
end
function W.PaperCheck(parent, text, size)
	size = size or 24
	if modern() then
		local c = W.Check(parent, "")
		c:SetSize(math.floor(size * 0.65 + 0.5), math.floor(size * 0.65 + 0.5))
		c.label:SetFontObject(W.F(TEXT_FONT))
		c.label:SetJustifyH("LEFT")
		c.label:SetWordWrap(false)
		c:SetLabel(text or "")
		c.SetLabelWidth = pcLabelWidth
		return c
	end
	local c = CreateFrame("CheckButton", nil, parent)
	c:SetSize(size, size)
	c:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
	c:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
	c:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
	c:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
	c:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
	c.label = W.PaperText(c, text or "")
	c.label:SetJustifyH("LEFT")
	c.label:SetJustifyV("MIDDLE")
	c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
	c.label:SetWordWrap(false)
	c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 6), 0, 0)
	c.SetLabelWidth = pcLabelWidth
	return c
end

-- Kleiner Knopf in Tinte (z. B. "x" zum Löschen), statt greller Spiel-Symbole
function W.PaperTextButton(parent, text, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	local fs = W.Label(b, text, TEXT_FONT, "CENTER")
	fs:SetPoint("CENTER", 0, 1)
	ink(fs, C.inkSoft)
	b:SetScript("OnEnter", function(self)
		ink(fs, { 0.6, 0.1, 0.05 })
		if tip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(tip)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function()
		ink(fs, C.inkSoft)
		GameTooltip:Hide()
	end)
	b.text = fs
	return b
end

-- Dünne Linie in Tinte
function W.PaperRule(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetColorTexture(C.inkEdge[1], C.inkEdge[2], C.inkEdge[3], 0.45)
	t:SetHeight(1)
	return t
end

-- Leiste unten wie "Belohnungen" (Kopfstück, Kachel, Abschluss); .title = große Beschriftung,
-- .text = kleine Zeile darunter (wie "Ihr bekommt:")
function W.PaperBand(parent, height, title)
	local b = CreateFrame("Frame", nil, parent)
	b:SetPoint("BOTTOMLEFT", 0, 0)
	b:SetPoint("BOTTOMRIGHT", 0, 0)
	b:SetHeight(height or 90)
	if modern() then
		W.Fill(b, C.band, "BORDER")
		local line = b:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(unpack(C.boxEdge))
		line:SetHeight(1)
		line:SetPoint("TOPLEFT")
		line:SetPoint("TOPRIGHT")
	elseif hasAtlas("questlog-reward-header-top") and hasAtlas("questlog-reward-tile-vertical") then
		local top = b:CreateTexture(nil, "BORDER", nil, 1)
		top:SetAtlas("questlog-reward-header-top", true)
		local th = top:GetHeight() or 40
		top:ClearAllPoints()
		top:SetPoint("TOPLEFT")
		top:SetPoint("TOPRIGHT")
		top:SetHeight(th)
		local tile = b:CreateTexture(nil, "BACKGROUND")
		tile:SetAtlas("questlog-reward-tile-vertical", false)
		tile:SetPoint("TOPLEFT", top, "BOTTOMLEFT")
		tile:SetPoint("BOTTOMRIGHT")
		if hasAtlas("questlog-reward-bottom") then
			local bot = b:CreateTexture(nil, "BORDER", nil, 1)
			bot:SetAtlas("questlog-reward-bottom", true)
			local bh = bot:GetHeight() or 10
			bot:ClearAllPoints()
			bot:SetPoint("BOTTOMLEFT")
			bot:SetPoint("BOTTOMRIGHT")
			bot:SetHeight(bh)
		end
	else
		W.Fill(b, C.band, "BORDER")
		local line = b:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(0.55, 0.42, 0.22, 0.9)
		line:SetHeight(2)
		line:SetPoint("TOPLEFT")
		line:SetPoint("TOPRIGHT")
	end
	b.title = W.Label(b, title or "", BAND_FONT, "CENTER")
	b.title:SetPoint("TOP", 0, -14)
	ink(b.title, C.bandText)
	b.text = W.Label(b, "", "GameFontHighlightSmall")
	b.text:SetPoint("TOPLEFT", 12, -42)
	b.text:SetPoint("RIGHT", -12, 0)
	b.text:SetWordWrap(false)
	ink(b.text, C.bandText)
	return b
end

-- Mehrzeiliges Textfeld auf Pergament mit Mausrad-Bildlauf (ohne Leiste)
function W.PaperNote(parent, letters)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(W.F(TEXT_FONT))
	edit:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
	edit:SetMaxLetters(letters or 4000)
	edit:SetWidth(200)
	edit:SetHeight(40)
	scroll:SetScrollChild(edit)
	scroll:SetScript("OnSizeChanged", function(self, w, h)
		edit:SetWidth(math.max(50, w or self:GetWidth()))
		edit:SetHeight(math.max(edit:GetHeight(), h or 40))
	end)
	scroll:EnableMouse(true)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseDown", function() edit:SetFocus() end)
	scroll:SetScript("OnMouseWheel", function(self, d)
		local range = self:GetVerticalScrollRange() or 0
		self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - d * 18)))
	end)
	edit:SetScript("OnCursorChanged", function(self, x, y, w, h)
		local top = -y
		local view = scroll:GetHeight() or 0
		local cur = scroll:GetVerticalScroll() or 0
		if top < cur then
			scroll:SetVerticalScroll(top)
		elseif top + h > cur + view then
			scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, top + h - view))
		end
	end)
	edit:SetScript("OnEscapePressed", edit.ClearFocus)
	scroll.edit = edit
	return scroll, edit
end

---------------------------------------------------------------------------
-- Register am rechten Fensterrand (wie Reiter an einem Ordner), seit 0.6.0
-- local tabs = W.PaperTabs(parent, anchor, { onSelect = fn(i), onNew = fn(), onMenu = fn(i, tabButton), newText = "+ Neu" })
-- tabs:SetItems({ "Name 1", "Name 2" }, selectedIndex, { "(3)", ... }, { icon1, icon2 } )  -- icons optional (seit 0.20.0): Symbol links auf dem Register
-- parent bestimmt die Sichtbarkeit (z. B. die Seite), anchor ist das Fenster, an dessen rechter Kante sie sitzen.
---------------------------------------------------------------------------
-- Edle, ältere Leder-Etiketten: Media/tab_leather.tga (Narbung, Poren, Patina, Prägelinie, Sattlernaht;
-- erzeugt mit tools/make-tab.py), hell gehalten und per SetVertexColor satt eingefärbt.
-- Kanten glatt und sauber (keine Wellen/Ausfransungen). Länge ist FEST und kurz (Daves Wunsch): lange Namen brechen zweizeilig um, voller Name im Tooltip.
C.tabTints = {
	{ 0.62, 0.08, 0.18 }, -- Weinrot (Bordeaux)
	{ 0.15, 0.30, 0.78 }, -- Königsblau
	{ 0.08, 0.52, 0.30 }, -- Smaragd
	{ 0.98, 0.68, 0.12 }, -- Gold
	{ 0.40, 0.18, 0.70 }, -- Violett
	{ 0.88, 0.38, 0.10 }, -- Kupfer
}
C.tabText = { 1, 0.95, 0.84, 1 }
C.tabTextOff = { 0.92, 0.86, 0.74, 1 }
local TAB_W, TAB_H, TAB_GAP = 96, 48, 4
W.TAB_FILLS = { "Interface\\AddOns\\KaboomKit\\Media\\tab_leather" }
W.TAB_THREAD = "Interface\\AddOns\\KaboomKit\\Media\\tab_thread" -- Naht aus ungefärbtem Garn, nicht eingefärbt
local function tabLook(b, on)
	local c = b.tint
	if b.flat then
		-- Modern: dunkle Fläche, farbiger Streifen links, gewählt heller mit goldenem Rand
		b.paper:SetColorTexture(unpack(on and C.btn or C.box))
		b.strip:SetColorTexture(c[1], c[2], c[3], on and 1 or 0.75)
		b:SetEdge(on and C.gold or C.boxEdge)
		b:SetWidth(on and TAB_W + 6 or TAB_W)
		ink(b.text, on and C.inkTitle or C.inkSoft)
		return
	end
	local k = on and 1 or 0.82
	b.paper:SetVertexColor(c[1] * k, c[2] * k, c[3] * k, 1)
	b:SetWidth(on and TAB_W + 10 or TAB_W)
	ink(b.text, on and C.tabText or C.tabTextOff)
end

function W.PaperTabs(parent, anchor, opts)
	local T = { buttons = {}, opts = opts or {} }
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetPoint("TOPLEFT", anchor, "TOPRIGHT", -6, -64)
	holder:SetSize(TAB_W + 10, 10)
	holder:SetFrameStrata(anchor:GetFrameStrata())
	holder:SetFrameLevel(math.max(1, anchor:GetFrameLevel() - 1))
	T.holder = holder

	local function make(i)
		local b = CreateFrame("Button", nil, holder)
		b:SetSize(TAB_W, TAB_H)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		if modern() then
			b.flat = true
			b:SetHeight(TAB_H - 14)
			b.paper = W.Fill(b, C.box)
			W.Edge(b, C.boxEdge)
			local strip = b:CreateTexture(nil, "ARTWORK")
			strip:SetPoint("TOPLEFT", 1, -1)
			strip:SetPoint("BOTTOMLEFT", 1, 1)
			strip:SetWidth(3)
			b.strip = strip
			local hl = b:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(1, 1, 1, 0.06)
		else
		-- Leder-Etikett, darunter ein weicher Schatten aufs Fenster
		local tex = W.TAB_FILLS[(i - 1) % #W.TAB_FILLS + 1]
		local shadow = b:CreateTexture(nil, "BACKGROUND", nil, -2)
		shadow:SetPoint("TOPLEFT", 2, -3)
		shadow:SetPoint("BOTTOMRIGHT", 4, -4)
		shadow:SetTexture(tex)
		shadow:SetTexCoord(0, 1, 0, 1)
		shadow:SetVertexColor(0, 0, 0, 0.5)
		local paper = b:CreateTexture(nil, "BACKGROUND", nil, 0)
		paper:SetAllPoints()
		paper:SetTexture(tex)
		paper:SetTexCoord(0, 1, 0, 1)
		b.paper = paper
		local thread = b:CreateTexture(nil, "BORDER")
		thread:SetAllPoints()
		thread:SetTexture(W.TAB_THREAD)
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetTexture(tex)
		hl:SetTexCoord(0, 1, 0, 1)
		hl:SetBlendMode("ADD")
		hl:SetVertexColor(0.22, 0.18, 0.12, 1)
		end
		b.text = W.Label(b, "", b.flat and "GameFontHighlightSmall" or TEXT_FONT)
		b.text:SetPoint("LEFT", b.flat and 10 or 13, 0)
		b.text:SetPoint("RIGHT", b.flat and -6 or -20, 0)
		b.text:SetHeight(TAB_H - 6)
		b.text:SetJustifyH("LEFT")
		b.text:SetJustifyV("MIDDLE")
		b.text:SetWordWrap(true)
		if b.text.SetMaxLines then b.text:SetMaxLines(2) end
		b.icon = b:CreateTexture(nil, "OVERLAY")
		b.icon:SetSize(24, 24)
		b.icon:SetPoint("LEFT", b.flat and 8 or 11, 0)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.icon:Hide()
		b.text:SetShadowColor(0, 0, 0, b.flat and 0 or 0.9)
		b.text:SetShadowOffset(1, -1)
		b:SetScript("OnClick", function(self, button)
			if self.isNew then
				if T.opts.onNew then Kit.Call("Register", T.opts.onNew) end
			elseif button == "RightButton" then
				if T.opts.onMenu then Kit.Call("Register", T.opts.onMenu, self.index, self) end
			elseif T.opts.onSelect then
				Kit.Call("Register", T.opts.onSelect, self.index)
			end
		end)
		b:SetScript("OnEnter", function(self)
			if not self.full then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(self.full)
			if not self.isNew then GameTooltip:AddLine("Klick: öffnen · Rechtsklick: umbenennen, löschen", 0.7, 0.7, 0.7, true) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		T.buttons[i] = b
		return b
	end

	local function setIcon(b, icon)
		b.text:ClearAllPoints()
		b.text:SetPoint("RIGHT", b.flat and -6 or -20, 0)
		if icon then
			b.icon:SetTexture(icon)
			b.icon:Show()
			b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
		else
			b.icon:Hide()
			b.text:SetPoint("LEFT", b.flat and 10 or 13, 0)
		end
	end
	function T:SetItems(names, selected, extra, icons)
		local n = #names
		for i = 1, n + 1 do
			local b = self.buttons[i] or make(i)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * ((b.flat and TAB_H - 14 or TAB_H) + TAB_GAP))
			if i <= n then
				b.isNew, b.index = false, i
				b.tint = C.tabTints[(i - 1) % #C.tabTints + 1]
				b.full = names[i]
				setIcon(b, icons and icons[i])
				b.text:SetText(names[i] .. ((extra and extra[i]) or ""))
				tabLook(b, i == selected)
			else
				b.isNew, b.index = true, nil
				b.tint = { 0.45, 0.30, 0.18 }
				setIcon(b, nil)
				b.full = self.opts.newText or "+ Neu"
				b.text:SetText(b.full)
				tabLook(b, false)
			end
			b:Show()
		end
		for i = n + 2, #self.buttons do self.buttons[i]:Hide() end
		holder:SetHeight((n + 1) * (TAB_H + TAB_GAP))
	end
	return T
end

---------------------------------------------------------------------------
-- Durchstreichen wie mit altem, schwarzem Bleistift (seit 0.8.0)
-- local s = W.PaperStrike(fontString); s:Set(true/false)
-- Strich (Media/strike.tga, erzeugt mit tools/make-strike.py) liegt über dem Text und ist so lang wie der Text;
-- jede Zeile nimmt einen anderen Ausschnitt, damit nicht alle Striche gleich aussehen.
---------------------------------------------------------------------------
W.STRIKE_TEX = "Interface\\AddOns\\KaboomKit\\Media\\strike"
local strikeSeed = 0
function W.PaperStrike(fs)
	local parent = fs:GetParent()
	local tex = parent:CreateTexture(nil, "OVERLAY")
	local flat = modern()
	if flat then
		tex:SetColorTexture(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3], 0.9)
	else
		tex:SetTexture(W.STRIKE_TEX)
	end
	tex:Hide()
	strikeSeed = strikeSeed + 1
	local seed = strikeSeed
	local S = { tex = tex }
	function S:Set(on)
		if not on then tex:Hide() return end
		local full = fs:GetWidth() or 0
		local sw = fs:GetStringWidth() or 0
		local len = math.max(12, math.min(sw, full > 0 and full or sw) + 6)
		tex:ClearAllPoints()
		if flat then
			-- Modern: schlichte, gerade Linie durch die Textmitte
			tex:SetPoint("LEFT", fs, "LEFT", -1, 0)
			tex:SetSize(len - 4, 1)
			tex:Show()
			return
		end
		tex:SetPoint("LEFT", fs, "LEFT", -3, -1)
		tex:SetSize(len, 14)
		-- Ausschnitt passend zur Länge (Strich bleibt gleich dick), Startpunkt je Zeile verschieden
		local part = math.min(1, len / 512)
		local start = ((seed * 0.37) % 1) * (1 - part)
		tex:SetTexCoord(start, start + part, 0, 1)
		tex:Show()
	end
	return S
end
