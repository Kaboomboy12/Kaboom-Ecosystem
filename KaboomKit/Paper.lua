-- Kaboom Kit: Pergament-Bausteine im Stil der Quest-Beschreibung (seit 0.4.0)
-- Quest-Pergament, Quest-Schriften (Überschrift QuestTitleFont, Text QuestFont), dunkelbraune Tinte,
-- dunkle Leiste unten wie "Belohnungen".
local Kit = KaboomKit
local W = Kit.W
local C = W.C
local unpack = unpack

C.ink = { 0.18, 0.10, 0.03, 1 }       -- Fließtext
C.inkTitle = { 0.10, 0.05, 0.0, 1 }   -- Überschriften
C.inkSoft = { 0.42, 0.33, 0.22, 1 }   -- Hinweise, erledigte Aufgaben
C.inkEdge = { 0.36, 0.24, 0.10, 1 }   -- Linien und Ränder auf dem Pergament
C.paper = { 0.87, 0.78, 0.60, 1 }     -- Ersatz, falls die Pergament-Grafik fehlt
C.band = { 0.13, 0.09, 0.06, 0.97 }   -- Leiste unten
C.bandText = { 0.93, 0.86, 0.70, 1 }

W.PAPER_TEX = "Interface\\QuestFrame\\QuestBG"

local function ink(fs, c)
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetShadowColor(0, 0, 0, 0)
	return fs
end
W.Ink = ink

-- Pergament-Fläche
function W.Paper(parent)
	local f = CreateFrame("Frame", nil, parent)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	if bg:SetTexture(W.PAPER_TEX) == false then
		bg:SetColorTexture(unpack(C.paper))
	else
		bg:SetTexCoord(0, 0.586, 0, 0.66)
	end
	f.bg = bg
	W.Edge(f, { 0.16, 0.10, 0.05, 1 })
	return f
end

-- Überschrift in Quest-Schrift (big = Titelgröße)
function W.PaperTitle(parent, text, big)
	local fs = W.Label(parent, text, big and "QuestTitleFont" or "QuestTitleFont")
	if not big then
		local path, size, flags = fs:GetFont()
		if path and size then fs:SetFont(path, size * 0.8, flags or "") end
	end
	return ink(fs, C.inkTitle)
end

-- Fließtext in Quest-Schrift, bricht um, wenn links und rechts verankert
function W.PaperText(parent, text, soft)
	local fs = W.Label(parent, text, "QuestFont")
	fs:SetWordWrap(true)
	fs:SetJustifyV("TOP")
	return ink(fs, soft and C.inkSoft or C.ink)
end

-- Eingabefeld auf Pergament: leicht abgedunkelt, brauner Rand, Tinte als Schrift
local function pFocusOn(self) self:SetEdge(C.amberEdge) end
local function pFocusOff(self) self:SetEdge(C.inkEdge) end
function W.PaperInput(parent, w, letters)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(w or 120, 24)
	e:SetAutoFocus(false)
	e:SetFontObject(W.F("QuestFont"))
	e:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
	e:SetTextInsets(6, 6, 0, 0)
	e:SetMaxLetters(letters or 200)
	W.Fill(e, { 0.35, 0.22, 0.08, 0.14 })
	W.Edge(e, C.inkEdge)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusGained", pFocusOn)
	e:SetScript("OnEditFocusLost", pFocusOff)
	return e
end
function W.PaperPlaceholder(edit, text)
	local p = W.Label(edit, text, "QuestFont")
	ink(p, C.inkSoft)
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

-- Häkchen im Spiel-Stil mit Text in Tinte; Text bricht um, wenn :SetLabelWidth gesetzt ist
local function pcLabelWidth(self, w)
	self.label:SetWidth(w)
	self.label:SetWordWrap(true)
	self:SetHitRectInsets(0, -math.min(w, self.label:GetStringWidth()) - 6, 0, 0)
end
function W.PaperCheck(parent, text, size)
	local c = W.NewFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	size = size or 24
	c:SetSize(size, size)
	if c.text then c.text:SetText("") end
	if c.Text then c.Text:SetText("") end
	c.label = W.PaperText(c, text or "")
	c.label:SetJustifyH("LEFT")
	c.label:SetJustifyV("MIDDLE")
	c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
	c.label:SetWordWrap(false)
	c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 6), 0, 0)
	c.SetLabelWidth = pcLabelWidth
	return c
end

-- Dünne Linie in Tinte (z. B. unter einer Überschrift)
function W.PaperRule(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetColorTexture(C.inkEdge[1], C.inkEdge[2], C.inkEdge[3], 0.45)
	t:SetHeight(1)
	return t
end

-- Dunkle Leiste unten wie "Belohnungen": Titel in Quest-Schrift, darunter Platz für Knöpfe
function W.PaperBand(parent, height, title)
	local b = CreateFrame("Frame", nil, parent)
	b:SetPoint("BOTTOMLEFT", 0, 0)
	b:SetPoint("BOTTOMRIGHT", 0, 0)
	b:SetHeight(height or 56)
	W.Fill(b, C.band, "BORDER")
	local top = b:CreateTexture(nil, "ARTWORK")
	top:SetColorTexture(0.55, 0.42, 0.22, 0.9)
	top:SetHeight(2)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	local shade = b:CreateTexture(nil, "BORDER", nil, 1)
	shade:SetColorTexture(0, 0, 0, 0.25)
	shade:SetHeight(6)
	shade:SetPoint("BOTTOMLEFT", b, "TOPLEFT")
	shade:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT")
	b.title = W.Label(b, title or "", "QuestTitleFont", "CENTER")
	b.title:SetPoint("TOP", 0, -6)
	b.title:SetTextColor(C.bandText[1], C.bandText[2], C.bandText[3])
	return b
end

-- Mehrzeiliges Textfeld auf Pergament mit Mausrad-Bildlauf (ohne Leiste)
function W.PaperNote(parent, letters)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(W.F("QuestFont"))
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
		local v = math.max(0, math.min(range, self:GetVerticalScroll() - d * 18))
		self:SetVerticalScroll(v)
	end)
	-- Cursor sichtbar halten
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
