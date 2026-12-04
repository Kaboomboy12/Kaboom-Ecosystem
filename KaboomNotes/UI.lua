-- Kaboom Notizen: Fenster mit To-do-Listen und Notizen auf Pergament (Stil der Quest-Details)
-- Reiter: To-dos (mehrere Listen), Notizen (mehrere Notizen), Einstellungen
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomNotes) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local W = Kit.W
local C = W.C
local N = KaboomNotes

local ROW_H = 26
local TOP_H = 40
local BAND_H = 92

local ui = { todo = {}, note = {} }
local editing -- Nummer der Aufgabe, die gerade in der Eingabezeile geändert wird
local refreshTodo, refreshNote

---------------------------------------------------------------------------
-- Dialoge (Blizzard-Fenster mit Eingabefeld bzw. Ja/Nein)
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
	text = "\"%s\" löschen?",
	button1 = YES,
	button2 = NO,
	OnAccept = function(self, data) if data then N.Call("Löschen", data) end end,
	timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}
local function askName(title, default, fn)
	StaticPopup_Show("KABOOMNOTES_NAME", title, nil, { default = default, fn = fn })
end
local function askDelete(name, fn)
	StaticPopup_Show("KABOOMNOTES_DELETE", name, nil, fn)
end

-- Kopfleiste: Name der offenen Liste/Notiz, rechts Umbenennen und Löschen
local function makeTop(paper, onRename, onDelete)
	local top = W.PaperTop(paper, TOP_H)
	local del = W.Button(top, "Löschen", 70, 22)
	del:SetPoint("RIGHT", -10, 2)
	del:SetScript("OnClick", onDelete)
	local ren = W.Button(top, "Umbenennen", 90, 22)
	ren:SetPoint("RIGHT", del, "LEFT", -4, 0)
	ren:SetScript("OnClick", onRename)
	local name = W.Label(top, "", "GameFontNormal")
	name:SetPoint("LEFT", 14, 2)
	name:SetPoint("RIGHT", ren, "LEFT", -8, 0)
	name:SetWordWrap(false)
	return top, name
end

local function renameTodo()
	askName("Neuer Name der Liste:", N:Current().name, function(t) N:RenameSheet(t) end)
end
local function deleteTodo()
	askDelete(N:Current().name, function() N:DeleteSheet() end)
end
local function newTodo()
	askName("Name der neuen To-do-Liste:", "", function(t) N:NewSheet(strtrim(t or "")) end)
end
local function renameNote()
	askName("Neuer Name der Notiz:", N:CurrentNote().name, function(t) N:RenameNote(t) end)
end
local function deleteNote()
	askDelete(N:CurrentNote().name, function() N:DeleteNote() end)
end
local function newNote()
	askName("Name der neuen Notiz:", "", function(t) N:NewNote(strtrim(t or "")) end)
end
local function tabMenu(anchor, select, rename, delete)
	return function(i, btn)
		select(i)
		W.Menu(btn, {
			{ text = "Umbenennen …", onClick = rename },
			{ text = "|cffff6060Löschen …|r", onClick = delete },
		}, true)
	end
end

---------------------------------------------------------------------------
-- Aufgaben-Zeilen
---------------------------------------------------------------------------
local PH_NEW = "Neue Aufgabe eintippen und Enter drücken"
local PH_EDIT = "Aufgabe ändern, Enter speichert, Esc bricht ab"

local function startEdit(i)
	local e = N:Current().todos[i]
	if not e then return end
	editing = i
	ui.todo.placeholder:SetText(PH_EDIT)
	ui.input:SetText(e.t)
	ui.input:SetFocus()
	ui.input:HighlightText()
end
local function stopEdit()
	editing = nil
	if ui.todo.placeholder then ui.todo.placeholder:SetText(PH_NEW) end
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
	if W.PaperModern and W.PaperModern() then hl:SetColorTexture(1, 1, 1, 0.05) else hl:SetColorTexture(0.45, 0.3, 0.1, 0.12) end
	local cb = W.PaperCheck(r, "", 22)
	cb:SetPoint("LEFT", 0, 0)
	cb:SetScript("OnClick", function()
		if r.item then N:ToggleTodo(r.item.i) end
	end)
	r.check = cb
	local del = W.PaperTextButton(r, "x", "Aufgabe löschen")
	del:SetPoint("RIGHT", -2, 0)
	del:SetScript("OnClick", function() if r.item then N:DeleteTodo(r.item.i) end end)
	r.text = W.PaperText(r, "")
	r.text:SetJustifyV("MIDDLE")
	r.text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
	r.text:SetPoint("RIGHT", del, "LEFT", -6, 0)
	r.text:SetWordWrap(false)
	if W.PaperStrike then r.strike = W.PaperStrike(r.text) end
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
	local c = e.done and C.inkSoft or C.ink
	r.text:SetTextColor(c[1], c[2], c[3])
	if r.strike then r.strike:Set(e.done and true or false) end
end


---------------------------------------------------------------------------
-- Reiter "To-dos"
---------------------------------------------------------------------------
function refreshTodo()
	local t = ui.todo
	if not t.list then return end
	local s = N:Current()
	local data, open, done = {}, 0, 0
	for i, e in ipairs(s.todos) do
		if e.done then done = done + 1 else open = open + 1 end
		if not (e.done and N.opt.hideDone) then data[#data + 1] = { e = e, i = i } end
	end
	t.list:SetData(data)
	t.empty:SetShown(#data == 0)
	t.empty:SetText(#s.todos == 0 and "Noch keine Aufgaben." or "Alles erledigt.")
	t.band.text:SetText(string.format("Offen: %d     Erledigt: %d", open, done))
	t.clear:SetEnabled(done > 0)
	t.hide:SetChecked(N.opt.hideDone)
	t.pick:SetText(s.name)
	local names, extra = {}, {}
	for i, sh in ipairs(N:Sheets()) do
		names[i] = sh.name
		local o = 0
		for _, e in ipairs(sh.todos) do if not e.done then o = o + 1 end end
		extra[i] = o > 0 and ("  |cff6b4a1f(" .. o .. ")|r") or ""
	end
	t.tabs:SetItems(names, N.d.cur, extra)
	local allOpen = N:Counts()
	ui.win:SetStatus(allOpen > 0 and string.format("|cffffd100%d offen|r (alle Listen)", allOpen) or "")
end
N.Refresh = function() refreshTodo() refreshNote() end

local function buildTodo(p, win)
	ui.win = win
	local t = ui.todo
	local paper = W.Paper(p)
	paper:SetAllPoints()
	t.top, t.pick = makeTop(paper, renameTodo, deleteTodo)
	t.tabs = W.PaperTabs(p, win.frame, {
		onSelect = function(i) N:Select(i) end,
		onNew = newTodo,
		onMenu = tabMenu(nil, function(i) N:Select(i) end, renameTodo, deleteTodo),
		newText = "+ Neue Liste",
	})

	-- eine Eingabezeile: tippen, Enter
	local input = W.PaperInput(paper, 200, 200)
	input:SetPoint("TOPLEFT", t.top, "BOTTOMLEFT", 14, -10)
	input:SetPoint("RIGHT", paper, "RIGHT", -14, 0)
	t.placeholder = W.PaperPlaceholder(input, PH_NEW)
	ui.input = input
	input:SetScript("OnEnterPressed", function(self)
		local x = self:GetText()
		if editing then
			N:SetTodo(editing, x)
			stopEdit()
			self:SetText("")
			self:ClearFocus()
		elseif strtrim(x) ~= "" then
			N:AddTodo(x)
			self:SetText("")
		end
	end)
	input:SetScript("OnEscapePressed", function(self)
		if editing then stopEdit() self:SetText("") end
		self:ClearFocus()
	end)

	-- Leiste unten wie "Belohnungen"
	local band = W.PaperBand(paper, BAND_H, "Fortschritt")
	t.band = band
	local clear = W.Button(band, "Erledigte löschen", 120, 22)
	clear:SetPoint("BOTTOMRIGHT", -10, 10)
	clear:SetScript("OnClick", function() N:ClearDone() end)
	t.clear = clear
	local hide = W.PaperCheck(band, "Erledigte ausblenden", 22)
	hide:SetPoint("BOTTOMLEFT", 10, 10)
	W.Ink(hide.label, C.bandText)
	hide:SetScript("OnClick", function(self)
		N.opt.hideDone = self:GetChecked() and true or false
		refreshTodo()
	end)
	t.hide = hide

	-- Aufgaben füllen den Platz bis zur Leiste
	local list = W.List(paper, ROW_H, makeRow, fillRow)
	list:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -4, -8)
	list:SetPoint("BOTTOMRIGHT", band, "TOPRIGHT", -12, 6)
	t.list = list
	local empty = W.PaperText(paper, "", true)
	empty:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -5)
	empty:SetPoint("RIGHT", list, "RIGHT", -4, 0)
	t.empty = empty
end

---------------------------------------------------------------------------
-- Reiter "Notizen"
---------------------------------------------------------------------------
function refreshNote()
	local t = ui.note
	if not t.text then return end
	local n = N:CurrentNote()
	if not t.text:HasFocus() and t.text:GetText() ~= (n.text or "") then t.text:SetText(n.text or "") end
	t.pick:SetText(n.name)
	local names = {}
	for i, x in ipairs(N:Notes()) do names[i] = x.name end
	t.tabs:SetItems(names, N.d.curNote)
	t.hintCheck()
end

local function buildNote(p, win)
	ui.win = win
	local t = ui.note
	local paper = W.Paper(p)
	paper:SetAllPoints()
	t.top, t.pick = makeTop(paper, renameNote, deleteNote)
	t.tabs = W.PaperTabs(p, win.frame, {
		onSelect = function(i) N:SelectNote(i) end,
		onNew = newNote,
		onMenu = tabMenu(nil, function(i) N:SelectNote(i) end, renameNote, deleteNote),
		newText = "+ Neue Notiz",
	})
	local scroll, text = W.PaperNote(paper, 8000)
	scroll:SetPoint("TOPLEFT", t.top, "BOTTOMLEFT", 14, -10)
	scroll:SetPoint("BOTTOMRIGHT", paper, "BOTTOMRIGHT", -14, 12)
	text:SetScript("OnTextChanged", function(self, user)
		if user then N:CurrentNote().text = self:GetText() end
	end)
	t.text = text
	local hint = W.PaperText(paper, "Hier frei schreiben …", true)
	hint:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
	function t.hintCheck() hint:SetShown(not text:HasFocus() and text:GetText() == "") end
	text:HookScript("OnTextChanged", t.hintCheck)
	text:HookScript("OnEditFocusGained", t.hintCheck)
	text:HookScript("OnEditFocusLost", t.hintCheck)
end

---------------------------------------------------------------------------
-- Seite "Einstellungen" (ebenfalls auf Pergament)
---------------------------------------------------------------------------
local OPTS = {
	{ key = "onLogin", text = "Beim Einloggen öffnen" },
	{ key = "onRest", text = "Im Gasthaus oder in einer Hauptstadt öffnen" },
	{ key = "perChar", text = "Jeder Charakter hat eigene To-dos und Notizen (aus: alle teilen sich dieselben)", apply = function(on) N:SetPerChar(on) end },
	{ key = "button", text = "Schriftrolle an der Minikarte zeigen", apply = function() N:MakeButton() end },
}
local checks = {}
local function buildOptions(p)
	local paper = W.Paper(p)
	paper:SetAllPoints()
	local title = W.PaperTitle(paper, "Erinnerung", true)
	title:SetPoint("TOPLEFT", 16, -12)
	local intro = W.PaperText(paper, "Das Fenster öffnet sich von selbst nur, wenn eine Aufgabe offen ist oder in einer Notiz etwas steht.")
	intro:SetPoint("TOPLEFT", 16, -38)
	intro:SetPoint("RIGHT", -16, 0)
	local prev, first = intro, nil
	for _, o in ipairs(OPTS) do
		local c = W.PaperCheck(paper, o.text)
		if first then
			-- unter den (evtl. umgebrochenen) Text der vorigen Zeile, links bündig
			c:SetPoint("TOPLEFT", prev.label, "BOTTOMLEFT", -26, -6)
		else
			c:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", -2, -8)
			first = c
		end
		c:SetScript("OnClick", function(self)
			local on = self:GetChecked() and true or false
			if o.apply and o.key == "perChar" then o.apply(on) return end
			N.opt[o.key] = on
			if o.apply then o.apply(on) end
		end)
		checks[o.key] = c
		prev = c
	end
	local help = W.PaperTitle(paper, "Bedienung")
	help:SetPoint("TOPLEFT", prev.label, "BOTTOMLEFT", -24, -16)
	local note = W.PaperText(paper, "Beim Umschalten geht nichts verloren: die gemeinsamen Zettel bleiben gespeichert, und jeder Charakter behält seine eigenen.\nSchnell eine Aufgabe notieren: /notiz Text\nFenster öffnen: /notiz oder Klick auf die Schriftrolle.\nDie Schriftrolle lässt sich mit der Maus um die Minikarte ziehen.")
	note:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -6)
	note:SetPoint("RIGHT", -16, 0)
	local reset = W.Button(paper, "Schriftrolle zurücksetzen", 170, 22)
	reset:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -12)
	reset:SetScript("OnClick", function()
		N.db.minimap.angle = nil
		if N.button then N.button:Place() end
	end)
	-- lange Zeilen umbrechen, wenn das Fenster schmal ist
	paper:SetScript("OnSizeChanged", function(self, w)
		for _, c in pairs(checks) do c:SetLabelWidth(math.max(120, (w or self:GetWidth()) - 70)) end
	end)
end


---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local win = Kit.NewWindow(N, {
	name = "KaboomNotesFrame",
	title = "Kaboom Notizen",
	icon = "Interface\\Icons\\INV_Scroll_03",
	w = 400, h = 540, minW = 340, minH = 420,
	store = function() return N.db and N.db.window end,
})
win:AddPage("To-dos", buildTodo, function(full) if full then refreshTodo() end end)
win:AddPage("Notizen", buildNote, function(full) if full then refreshNote() end end)
win:AddPage("Einstellungen", buildOptions, nil, function()
	for key, c in pairs(checks) do c:SetChecked(N.opt[key] and true or false) end
end)
N.win = win

N:Listen("CHANGED", function()
	if editing then stopEdit() if ui.input then ui.input:SetText("") end end
	if win:IsShown() then
		refreshTodo()
		refreshNote()
	end
end)

function N:Toggle()
	if not self.db then return end
	win:Toggle()
end
-- Erinnerung: zeigt die To-dos, wenn welche offen sind, sonst die Notizen
function N:Show(why)
	if not self.db then return end
	local open = self:Counts()
	win:Show((open > 0 or why == "welcome") and "To-dos" or (why and "Notizen") or nil)
	if why then
		local where = why == "rest" and "Ruhegebiet betreten" or why == "welcome" and "Willkommen bei Kaboom Notizen" or "Willkommen zurück"
		win:SetStatus(string.format("|cffffd100%s|r · %d offen", where, open))
	end
end
