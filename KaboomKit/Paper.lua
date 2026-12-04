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
local TITLE_FONT = firstFont("QuestTitleFont")
local TEXT_FONT = firstFont("QuestFont")
local BAND_FONT = firstFont("QuestFont_Huge", "QuestTitleFont")

-- Pergament-Fläche mit Quest-Rahmen
function W.Paper(parent)
	local f = CreateFrame("Frame", nil, parent)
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
	if hasAtlas("questlog-reward-top-frame") then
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
	local c = on and { 0.55, 0.36, 0.05 } or C.inkEdge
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
	if hasAtlas("questlog-reward-header-top") and hasAtlas("questlog-reward-tile-vertical") then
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
-- tabs:SetItems({ "Name 1", "Name 2" }, selectedIndex, { "(3)", ... } )
-- parent bestimmt die Sichtbarkeit (z. B. die Seite), anchor ist das Fenster, an dessen rechter Kante sie sitzen.
---------------------------------------------------------------------------
-- Gedämpfte, "gealterte" Töne; sie färben echtes Quest-Pergament ein (keine flachen Farbflächen)
C.tabTints = {
	{ 1.00, 0.94, 0.80 }, -- Pergament
	{ 0.80, 0.90, 0.70 }, -- Moos
	{ 0.76, 0.84, 0.92 }, -- Taubenblau
	{ 0.96, 0.76, 0.68 }, -- Rötel
	{ 0.86, 0.78, 0.92 }, -- Flieder
	{ 1.00, 0.88, 0.56 }, -- Ocker
}
local TAB_W, TAB_H, TAB_GAP = 92, 34, 4
local TAB_BACKDROP = {
	bgFile = W.PAPER_TEX,
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = false, edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
-- Ausschnitte aus dem Pergament, damit jedes Register etwas anders "verwittert" aussieht
local TAB_CUTS = {
	{ 0.02, 0.20, 0.05, 0.12 }, { 0.30, 0.48, 0.20, 0.27 }, { 0.10, 0.28, 0.40, 0.47 },
	{ 0.38, 0.56, 0.52, 0.59 }, { 0.20, 0.38, 0.12, 0.19 }, { 0.05, 0.23, 0.56, 0.63 },
}

local function tabLook(b, on)
	local c = b.tint
	local k = on and 1 or 0.72
	b.paper:SetVertexColor(c[1] * k, c[2] * k, c[3] * k, 1)
	if b.SetBackdropBorderColor then
		if on then b:SetBackdropBorderColor(0.55, 0.40, 0.16, 1)
		else b:SetBackdropBorderColor(0.30, 0.20, 0.10, 1) end
	end
	b:SetWidth(on and TAB_W + 10 or TAB_W)
	ink(b.text, on and C.inkTitle or C.inkSoft)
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
		local b = CreateFrame("Button", nil, holder, BackdropTemplateMixin and "BackdropTemplate" or nil)
		b:SetSize(TAB_W, TAB_H)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		-- Pergament-Lasche: Quest-Pergament, eingefärbt, mit abgerundetem Rand wie ein alter Zettel
		local paper = b:CreateTexture(nil, "BACKGROUND")
		paper:SetPoint("TOPLEFT", 3, -3)
		paper:SetPoint("BOTTOMRIGHT", -3, 3)
		if paper:SetTexture(W.PAPER_TEX) == false then
			paper:SetColorTexture(unpack(C.paper))
		else
			local cut = TAB_CUTS[(i - 1) % #TAB_CUTS + 1]
			paper:SetTexCoord(cut[1], cut[2], cut[3], cut[4])
		end
		b.paper = paper
		if b.SetBackdrop then
			b:SetBackdrop({ edgeFile = TAB_BACKDROP.edgeFile, edgeSize = TAB_BACKDROP.edgeSize, insets = TAB_BACKDROP.insets })
		else
			W.Edge(b, C.inkEdge)
		end
		-- leichter Schatten an der Fensterseite, als stecke die Lasche hinter dem Buch
		local shade = b:CreateTexture(nil, "BORDER")
		shade:SetPoint("TOPLEFT", 3, -3)
		shade:SetPoint("BOTTOMLEFT", 3, 3)
		shade:SetWidth(10)
		shade:SetColorTexture(0.15, 0.08, 0.02, 0.35)
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetPoint("TOPLEFT", 3, -3)
		hl:SetPoint("BOTTOMRIGHT", -3, 3)
		hl:SetColorTexture(1, 0.9, 0.6, 0.18)
		b.text = W.Label(b, "", TEXT_FONT)
		b.text:SetPoint("LEFT", 16, 0)
		b.text:SetPoint("RIGHT", -7, 0)
		b.text:SetWordWrap(false)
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

	function T:SetItems(names, selected, extra)
		local n = #names
		for i = 1, n + 1 do
			local b = self.buttons[i] or make(i)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * (TAB_H + TAB_GAP))
			if i <= n then
				b.isNew, b.index = false, i
				b.tint = C.tabTints[(i - 1) % #C.tabTints + 1]
				b.full = names[i]
				b.text:SetText(names[i] .. ((extra and extra[i]) or ""))
				tabLook(b, i == selected)
			else
				b.isNew, b.index = true, nil
				b.tint = { 0.70, 0.58, 0.42 }
				b.full = self.opts.newText or "+ Neu"
				b.text:SetText(b.full)
				tabLook(b, false)
				b:SetWidth(64)
			end
			b:Show()
		end
		for i = n + 2, #self.buttons do self.buttons[i]:Hide() end
		holder:SetHeight((n + 1) * (TAB_H + TAB_GAP))
	end
	return T
end
