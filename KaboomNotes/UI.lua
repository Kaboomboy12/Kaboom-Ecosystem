-- Kaboom Notizen: Fenster mit Notizzettel (Pergament), Aufgabenliste und freiem Text
local Kit = KaboomKit
local W = Kit.W
local C = W.C
local N = KaboomNotes

local INK = { 0.20, 0.12, 0.05 }      -- Schrift auf dem Pergament
local INK_DONE = { 0.45, 0.40, 0.33 }  -- erledigte Aufgaben
local PAPER = { 0.87, 0.78, 0.60, 1 }  -- Ersatzfarbe, falls die Pergament-Grafik fehlt
local ROW_H = 24

local ui = {}
local editing -- Nummer der Aufgabe, die gerade im Eingabefeld geändert wird

---------------------------------------------------------------------------
-- Namen abfragen (Blizzard-Dialog mit Eingabefeld)
---------------------------------------------------------------------------
StaticPopupDialogs.KABOOMNOTES_NAME = {
	text = "%s",
	button1 = OKAY,
	button2 = CANCEL,
	hasEditBox = 1,
	maxLetters = 40,
	OnShow = function(self, data)
		local e = self.editBox or self.EditBox
		if e and data and data.default then
			e:SetText(data.default)
			e:HighlightText()
		end
	end,
	OnAccept = function(self, data)
		local e = self.editBox or self.EditBox
		if e and data then N.Call("Name", data.fn, e:GetText()) end
	end,
	EditBoxOnEnterPressed = function(self, data)
		local p = self:GetParent()
		if data then N.Call("Name", data.fn, self:GetText()) end
		p:Hide()
	end,
	EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
	timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}
StaticPopupDialogs.KABOOMNOTES_DELETE = {
	text = "Zettel \"%s\" mit allen Aufgaben und Text löschen?",
	button1 = YES,
	button2 = NO,
	OnAccept = function() N:DeleteSheet() end,
	timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}
local function askName(title, default, fn)
	StaticPopup_Show("KABOOMNOTES_NAME", title, nil, { default = default, fn = fn })
end

---------------------------------------------------------------------------
-- Aufklappliste der Zettel
---------------------------------------------------------------------------
local function sheetMenu(anchor)
	W.Menu(anchor, function()
		local list = {}
		for i, s in ipairs(N:Sheets()) do
			local open = 0
			for _, e in ipairs(s.todos) do if not e.done then open = open + 1 end end
			list[#list + 1] = {
				text = s.name .. (open > 0 and ("  |cff9d9d9d(" .. open .. ")|r") or ""),
				checked = i == N.db.cur,
				onClick = function() N:Select(i) end,
			}
		end
		list[#list + 1] = { text = "|cff40ff40+|r Neuer Zettel …", onClick = function()
			askName("Name für den neuen Zettel:", "", function(t) N:NewSheet(strtrim(t or "")) end)
		end }
		list[#list + 1] = { text = "Zettel umbenennen …", onClick = function()
			askName("Neuer Name für den Zettel:", N:Current().name, function(t) N:RenameSheet(t) end)
		end }
		list[#list + 1] = { text = "|cffff6060Zettel löschen …|r", onClick = function()
			StaticPopup_Show("KABOOMNOTES_DELETE", N:Current().name)
		end }
		return list
	end)
end

---------------------------------------------------------------------------
-- Aufgaben-Zeilen
---------------------------------------------------------------------------
local function startEdit(i)
	local e = N:Current().todos[i]
	if not e then return end
	editing = i
	ui.input:SetText(e.t)
	ui.input:SetFocus()
	ui.input:HighlightText()
	ui.add:SetText("Ändern")
end
local function stopEdit()
	editing = nil
	ui.add:SetText("Hinzufügen")
end

local function rowMenu(row)
	local i = row.item and row.item.i
	if not i then return end
	W.Menu(row, {
		{ text = "Bearbeiten", onClick = function() startEdit(i) end },
		{ text = "Nach oben", onClick = function() N:MoveTodo(i, -1) end },
		{ text = "Nach unten", onClick = function() N:MoveTodo(i, 1) end },
		{ text = "|cffff6060Löschen|r", onClick = function() N:DeleteTodo(i) end },
	}, true)
end

local function makeRow(list)
	local r = CreateFrame("Button", nil, list)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.45, 0.3, 0.1, 0.12)
	local cb = W.NewFrame("CheckButton", nil, r, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	cb:SetPoint("LEFT", 0, 0)
	cb:SetScript("OnClick", function()
		if r.item then N:ToggleTodo(r.item.i) end
	end)
	r.check = cb
	local del = CreateFrame("Button", nil, r)
	del:SetSize(16, 16)
	del:SetPoint("RIGHT", -2, 0)
	del:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
	del:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
	del:SetAlpha(0.55)
	del:SetScript("OnClick", function() if r.item then N:DeleteTodo(r.item.i) end end)
	W.Tip(del, "Aufgabe löschen")
	r.text = W.Label(r, "", "GameFontHighlight")
	r.text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
	r.text:SetPoint("RIGHT", del, "LEFT", -6, 0)
	r.text:SetWordWrap(false)
	r:SetScript("OnClick", function(self, button)
		if not self.item then return end
		if button == "RightButton" then rowMenu(self) else N:ToggleTodo(self.item.i) end
	end)
	r:SetScript("OnDoubleClick", function(self) if self.item then startEdit(self.item.i) end end)
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.item.e.t, 1, 1, 1, true)
		GameTooltip:AddLine("Klick: abhaken · Doppelklick: ändern · Rechtsklick: mehr", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return r
end

local function fillRow(r, d)
	local e = d.e
	r.check:SetChecked(e.done and true or false)
	r.text:SetText(e.t)
	local c = e.done and INK_DONE or INK
	r.text:SetTextColor(c[1], c[2], c[3])
end

---------------------------------------------------------------------------
-- Seite "Zettel"
---------------------------------------------------------------------------
local function refresh()
	if not ui.list then return end
	local s = N:Current()
	local data, open, done = {}, 0, 0
	for i, e in ipairs(s.todos) do
		if e.done then done = done + 1 else open = open + 1 end
		if not (e.done and N.opt.hideDone) then data[#data + 1] = { e = e, i = i } end
	end
	ui.list:SetData(data)
	ui.empty:SetShown(#data == 0)
	ui.empty:SetText(#s.todos == 0 and "Noch keine Aufgaben. Oben eintippen und Enter drücken." or "Alles erledigt.")
	if not ui.text:HasFocus() and ui.text:GetText() ~= (s.text or "") then ui.text:SetText(s.text or "") end
	ui.count:SetText(string.format("%d offen · %d erledigt", open, done))
	ui.clear:SetEnabled(done > 0)
	ui.hide:SetChecked(N.opt.hideDone)
	if ui.sheetBtn then ui.sheetBtn:SetText("Zettel: " .. s.name) end
	local allOpen = N:Counts()
	ui.win:SetStatus(allOpen > 0 and string.format("|cffffd100%d offen|r (alle Zettel)", allOpen) or "")
end
N.Refresh = refresh

local function layout()
	local h = ui.paper:GetHeight() or 0
	-- Aufgaben bekommen gut die Hälfte, der freie Text den Rest
	ui.split:ClearAllPoints()
	ui.split:SetPoint("TOPLEFT", ui.paper, "TOPLEFT", 14, -math.floor(46 + (h - 46 - 34) * 0.55))
	ui.split:SetPoint("RIGHT", ui.paper, "RIGHT", -14, 0)
end

local function buildSheet(p, win)
	ui.win = win
	local paper = CreateFrame("Frame", nil, p)
	paper:SetAllPoints()
	local bg = paper:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	-- Pergament aus dem Questfenster; fehlt die Grafik, bleibt die Papierfarbe
	if not bg:SetTexture("Interface\\QuestFrame\\QuestBG") then
		bg:SetColorTexture(unpack(PAPER))
	else
		bg:SetTexCoord(0, 0.586, 0, 0.66)
	end
	W.Edge(paper, { 0.45, 0.33, 0.16, 1 })
	ui.paper = paper

	-- Eingabe neue Aufgabe
	local add = W.Button(paper, "Hinzufügen", 96, 22)
	add:SetPoint("TOPRIGHT", -14, -14)
	ui.add = add
	local input = W.Input(paper, 200, false, 200)
	input:SetPoint("TOPLEFT", 14, -14)
	input:SetPoint("RIGHT", add, "LEFT", -6, 0)
	W.Placeholder(input, "Neue Aufgabe …")
	ui.input = input
	local function submit()
		local t = input:GetText()
		if editing then
			N:SetTodo(editing, t)
			stopEdit()
			input:SetText("")
			input:ClearFocus()
		elseif strtrim(t) ~= "" then
			N:AddTodo(t)
			input:SetText("")
		end
	end
	input:SetScript("OnEnterPressed", submit)
	input:SetScript("OnEscapePressed", function(self)
		if editing then stopEdit() self:SetText("") end
		self:ClearFocus()
	end)
	add:SetScript("OnClick", submit)

	-- Trennlinie zwischen Aufgaben und freiem Text
	local split = CreateFrame("Frame", nil, paper)
	split:SetHeight(18)
	ui.split = split
	local line = split:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(0.45, 0.33, 0.16, 0.6)
	line:SetHeight(1)
	line:SetPoint("LEFT")
	line:SetPoint("RIGHT")
	line:SetPoint("TOP", 0, -2)
	local head = W.Label(split, "Notizen", "GameFontNormal")
	head:SetPoint("TOPLEFT", 0, -6)
	head:SetTextColor(INK[1], INK[2], INK[3])

	-- Aufgabenliste
	local list = W.List(paper, ROW_H, makeRow, fillRow)
	list:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -2, -8)
	list:SetPoint("RIGHT", paper, "RIGHT", -12, 0)
	list:SetPoint("BOTTOM", split, "TOP", 0, 4)
	ui.list = list
	local empty = W.Label(paper, "", "GameFontNormal", "CENTER")
	empty:SetPoint("CENTER", list, "CENTER")
	empty:SetTextColor(INK_DONE[1], INK_DONE[2], INK_DONE[3])
	ui.empty = empty

	-- Fußzeile
	local clear = W.Button(paper, "Erledigte löschen", 120, 20)
	clear:SetPoint("BOTTOMRIGHT", -14, 10)
	clear:SetScript("OnClick", function() N:ClearDone() end)
	ui.clear = clear
	local hide = W.NewFrame("CheckButton", nil, paper, "UICheckButtonTemplate")
	hide:SetSize(20, 20)
	hide:SetPoint("BOTTOMLEFT", 12, 10)
	hide:SetScript("OnClick", function(self)
		N.opt.hideDone = self:GetChecked() and true or false
		refresh()
	end)
	ui.hide = hide
	local hideLabel = W.Label(paper, "Erledigte ausblenden", "GameFontNormalSmall")
	hideLabel:SetPoint("LEFT", hide, "RIGHT", 2, 0)
	hideLabel:SetTextColor(INK[1], INK[2], INK[3])
	local count = W.Label(paper, "", "GameFontNormalSmall", "RIGHT")
	count:SetPoint("RIGHT", clear, "LEFT", -10, 0)
	count:SetTextColor(INK[1], INK[2], INK[3])
	ui.count = count

	-- Freier Text
	local scroll = CreateFrame("ScrollFrame", "KaboomNotesTextScroll", paper, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", split, "BOTTOMLEFT", 0, -2)
	scroll:SetPoint("BOTTOMRIGHT", paper, "BOTTOMRIGHT", -34, 36)
	local text = CreateFrame("EditBox", nil, scroll)
	text:SetMultiLine(true)
	text:SetAutoFocus(false)
	text:SetFontObject(W.F("GameFontHighlight"))
	text:SetTextColor(INK[1], INK[2], INK[3])
	text:SetMaxLetters(4000)
	text:SetWidth(200)
	text:SetHeight(200)
	scroll:SetScrollChild(text)
	scroll:SetScript("OnSizeChanged", function(self, w) text:SetWidth(math.max(50, w or self:GetWidth())) end)
	scroll:EnableMouse(true)
	scroll:SetScript("OnMouseDown", function() text:SetFocus() end)
	if ScrollingEdit_OnCursorChanged then text:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged) end
	if ScrollingEdit_OnUpdate then
		text:SetScript("OnUpdate", function(self, elapsed) ScrollingEdit_OnUpdate(self, elapsed, scroll) end)
	end
	text:SetScript("OnEscapePressed", text.ClearFocus)
	text:SetScript("OnTextChanged", function(self, user)
		if user then N:Current().text = self:GetText() end
	end)
	ui.text = text
	local hint = W.Label(paper, "Hier frei schreiben …", "GameFontNormal")
	hint:SetPoint("TOPLEFT", scroll, "TOPLEFT", 2, -2)
	hint:SetTextColor(INK_DONE[1], INK_DONE[2], INK_DONE[3])
	local function hintCheck() hint:SetShown(not text:HasFocus() and text:GetText() == "") end
	text:HookScript("OnTextChanged", hintCheck)
	text:HookScript("OnEditFocusGained", hintCheck)
	text:HookScript("OnEditFocusLost", hintCheck)

	paper:SetScript("OnSizeChanged", layout)
	layout()
end

---------------------------------------------------------------------------
-- Seite "Einstellungen"
---------------------------------------------------------------------------
local OPTS = {
	{ key = "onLogin", text = "Beim Einloggen öffnen" },
	{ key = "onRest", text = "Beim Betreten eines Ruhegebiets öffnen (Gasthaus, Hauptstadt)" },
	{ key = "onlyFilled", text = "Nur öffnen, wenn etwas auf den Zetteln steht" },
	{ key = "button", text = "Schriftrolle an der Minikarte zeigen", apply = function() N:MakeButton() end },
}
local checks = {}
local function buildOptions(p)
	W.Title(p, "Erinnerung", 4, -4)
	local y = -28
	for _, o in ipairs(OPTS) do
		local c = W.Check(p, o.text)
		c:SetPoint("TOPLEFT", 6, y)
		c:SetScript("OnClick", function(self)
			N.opt[o.key] = self:GetChecked() and true or false
			if o.apply then o.apply() end
		end)
		checks[o.key] = c
		y = y - 24
	end
	local note = W.Label(p, "Die Zettel gelten für alle deine Charaktere. Schnell eine Aufgabe notieren: /notiz Text. Fenster öffnen: /notiz oder Klick auf die Schriftrolle. Die Schriftrolle lässt sich mit der Maus um die Minikarte ziehen.", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 6, y - 10)
	note:SetPoint("RIGHT", -6, 0)
	local reset = W.Button(p, "Schriftrolle zurücksetzen", 170, 22)
	reset:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -12)
	reset:SetScript("OnClick", function()
		N.db.minimap.angle = nil
		if N.button then N.button:Place() end
	end)
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local win = Kit.NewWindow(N, {
	name = "KaboomNotesFrame",
	title = "Notizen",
	icon = "Interface\\Icons\\INV_Scroll_03",
	w = 400, h = 540, minW = 340, minH = 420,
	store = function() return N.db and N.db.window end,
	bar = function(bar, w)
		local b = W.Button(bar, "Zettel: Allgemein", 150, 22)
		b:SetScript("OnClick", function(self) sheetMenu(self) end)
		W.Tip(b, "Zettel wählen", "Mehrere Zettel, z. B. einen je Charakter oder Thema. Hier wechseln, neu anlegen, umbenennen oder löschen.")
		w:BarAdd(b)
		ui.sheetBtn = b
	end,
})
win:AddPage("Zettel", buildSheet, function(full) if full then refresh() end end)
win:AddPage("Einstellungen", buildOptions, nil, function()
	for key, c in pairs(checks) do c:SetChecked(N.opt[key] and true or false) end
end)
N.win = win

N:Listen("CHANGED", function()
	if editing then stopEdit() ui.input:SetText("") end
	if win:IsShown() then refresh() end
end)

function N:Toggle()
	if not self.db then return end
	win:Toggle()
end
function N:Show(why)
	if not self.db then return end
	win:Show("Zettel")
	if why then
		local open = self:Counts()
		local where = why == "rest" and "Ruhegebiet betreten" or "Willkommen zurück"
		win:SetStatus(string.format("|cffffd100%s|r · %d offen", where, open))
	end
end
