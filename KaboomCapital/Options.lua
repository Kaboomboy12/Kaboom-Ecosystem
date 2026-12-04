-- Kaboom Capital – Seite „Optionen“: Allgemein, Tags, Tooltip, Geschäfte, Bedienung (Führungen), Fehlerbericht.
local FB = ScalableLoot
local W = FB.W
local C = W.C
local Label = W.Label

local O = { current = "Allgemein", sub = {} }
FB.OptionsUI = O

local SECTIONS = { "Allgemein", "Tags", "Tooltip", "Geschäfte", "Bedienung", "Fehlerbericht" }
local sectionButtons = {}
local LIT = { 1, 0.82, 0, 0.14 }

-- Häkchen-Zustand als true/false
local function isOn(check) return check:GetChecked() and true or false end

-- Erklärtext unter einer Überschrift, über die ganze Breite
local function noteText(parent, text)
	local note = Label(parent, text, "GameFontDisableSmall")
	note:SetPoint("TOPLEFT", 16, -34)
	note:SetPoint("RIGHT", -16, 0)
	return note
end

-- Knopf, der beim ersten Klick „Sicher?“ zeigt und erst beim zweiten Klick (binnen 3 s) handelt
local function confirmClick(button, idleText, action)
	if button.armed and GetTime() - button.armed < 3 then
		button.armed = nil
		action()
		return
	end
	button.armed = GetTime()
	button:SetText("Sicher?")
	C_Timer.After(3, function()
		button.armed = nil
		button:SetText(idleText)
	end)
end

---------------------------------------------------------------------------
-- Allgemein
---------------------------------------------------------------------------
local general = {}
local FONT_MIN, FONT_MAX, FONT_DEFAULT = 0.8, 1.6, 1.1

local function setFontScale(value)
	value = math.floor(value * 10 + 0.5) / 10
	FB.opt.fontScale = math.max(FONT_MIN, math.min(FONT_MAX, value))
	W.ApplyFontScale()
	O.Refresh()
end

local function optionCheck(parent, y, text, onToggle)
	local check = W.Check(parent, text)
	check:SetPoint("TOPLEFT", 18, y)
	check:SetScript("OnClick", onToggle)
	return check
end

local GENERAL_INFO = {
	"|cffffd100Auktionshaus|r",
	"Der Reiter \"Kaboom Capital\" unten am Auktionshaus öffnet dieses Fenster rechts daneben. Das Auktionshaus bleibt nutzbar. Rechtsklick auf einen Gegenstand > \"Im AH kaufen\" springt direkt zu seinen Angeboten. Gekauft wird nur per eigenem Klick.",
	" ",
	"|cffffd100Daten|r",
	"Solange das Auktionshaus und Kaboom Capital offen sind, fragt eine Abfragerunde alle 10 Minuten alle Gegenstände der Analyse ab. Nach einer eigenen Suche im Auktionshaus und während Kaufen oder Verkaufen offen ist, ruht sie 2 Minuten, damit nichts überschrieben wird.",
	" ",
	"|cffffd100Tasten|r",
	"Esc > Optionen > Tastaturbelegung > AddOns > Kaboom Capital: Fenster öffnen.",
	" ",
	"|cff9d9d9dKaboom Capital|r",
}

local function buildGeneral(page)
	W.Title(page, "Allgemein", 14, -12)
	local fontHead = Label(page, "Schriftgröße (alle Texte von Kaboom Capital)", "GameFontNormalSmall")
	fontHead:SetPoint("TOPLEFT", 16, -44)
	local smaller = W.Button(page, "<", 22, 22)
	smaller:SetPoint("TOPLEFT", 16, -62)
	general.font = Label(page, "", "GameFontHighlight", "CENTER")
	general.font:SetPoint("LEFT", smaller, "RIGHT", 4, 0)
	general.font:SetWidth(70)
	local bigger = W.Button(page, ">", 22, 22)
	bigger:SetPoint("LEFT", general.font, "RIGHT", 4, 0)
	local defaultFont = W.Button(page, "Reset", 52, 22)
	defaultFont:SetPoint("LEFT", bigger, "RIGHT", 6, 0)
	W.Tip(defaultFont, "Reset", "Zurück auf 110 % (kleine Schriften 120 %).")
	general.fontSmall = Label(page, "", "GameFontDisableSmall")
	general.fontSmall:SetPoint("LEFT", defaultFont, "RIGHT", 10, 0)
	smaller:SetScript("OnClick", function() setFontScale((FB.opt.fontScale or 1) - 0.1) end)
	bigger:SetScript("OnClick", function() setFontScale((FB.opt.fontScale or 1) + 0.1) end)
	defaultFont:SetScript("OnClick", function() setFontScale(FONT_DEFAULT) end)

	local styleHead = Label(page, "Aussehen", "GameFontNormalSmall")
	styleHead:SetPoint("TOPLEFT", 16, -100)
	local styleKeys, styleNames = {}, {}
	for i, s in ipairs(W.STYLES) do
		styleKeys[i] = s.key
		styleNames[i] = s.text
	end
	general.styleKeys = styleKeys
	general.style = W.Seg(page, styleNames, function(i)
		FB.opt.style = styleKeys[i]
		O.Refresh()
	end, { 90, 80 })
	general.style:SetPoint("TOPLEFT", 16, -118)
	general.reload = W.Button(page, "Jetzt neu laden", 130, 22)
	general.reload:SetPoint("LEFT", general.style, "RIGHT", 10, 0)
	general.reload:SetScript("OnClick", function() ReloadUI() end)
	W.Tip(general.reload, "Neu laden", "Der Stil wird beim Laden aufgebaut. Lädt die Oberfläche neu (wie /reload).")
	general.styleHint = Label(page, "", "GameFontDisableSmall")
	general.styleHint:SetPoint("LEFT", general.reload, "RIGHT", 10, 0)

	general.dock = optionCheck(page, -152, "Bei offenem Auktionshaus rechts daneben andocken", function(self)
		FB.opt.dock = isOn(self)
		if FB.opt.dock and FB.UI.Dock then FB.UI.Dock() end
	end)
	general.fav = optionCheck(page, -174, "AH-Favoriten koppeln: neuer Stern = anlegen, Stern weg = Archiv", function(self)
		FB.opt.favSync = isOn(self)
	end)
	general.auc = optionCheck(page, -196, "Verlauf aus Auctionator übernehmen (Tageswerte, nur wenn Auctionator geladen ist)", function(self)
		FB.opt.aucImport = isOn(self)
		if FB.opt.aucImport then FB.History:ImportAuctionator(false) end
	end)
	general.full = optionCheck(page, -218, "Komplettscan beim Öffnen des AH (höchstens einmal pro Stunde)", function(self)
		FB.opt.fullAuto = isOn(self)
	end)
	general.deals = optionCheck(page, -244, "Kauf- und Verkaufsgelegenheiten links unter der Liste anzeigen", function(self)
		FB.opt.deals = isOn(self)
		if FB.AnalyseUI then FB.AnalyseUI.dirtyList = true end
	end)
	general.vendor = optionCheck(page, -270, "Händlerkäufe für \"Deine Kosten\" mitzählen", function(self)
		FB.opt.trades.vendor = isOn(self)
	end)
	general.minimap = optionCheck(page, -296, "Goldmünze an der Minikarte (Klick öffnet das Portfolio)", function(self)
		FB.opt.minimapButton = isOn(self)
		if FB.UpdateMinimapButton then FB:UpdateMinimapButton() end
	end)
	general.minimapReset = W.Button(page, "Zurücksetzen", 100, 20)
	general.minimapReset:SetPoint("LEFT", general.minimap.label, "RIGHT", 10, 0)
	general.minimapReset:SetScript("OnClick", function()
		if FB.opt.minimap then FB.opt.minimap.angle = nil end
		if FB.minimapButton then FB.minimapButton:Place() end
	end)
	W.Tip(general.minimapReset, "Zurücksetzen", "Setzt die Goldmünze an ihren Platz links unten an der Minikarte zurück.")

	local info = Label(page, "", "GameFontHighlightSmall")
	info:SetPoint("TOPLEFT", 16, -328)
	info:SetPoint("RIGHT", -16, 0)
	info:SetJustifyV("TOP")
	info:SetSpacing(4)
	local lines = { unpack(GENERAL_INFO) }
	lines[#lines + 1] = "|cff9d9d9dVersion " .. tostring(FB.VERSION) .. "|r"
	info:SetText(table.concat(lines, "\n"))
end

local function percent(x) return math.floor(x * 100 + 0.5) end

local function refreshGeneral()
	local chosen = W.Style()
	for i, key in ipairs(general.styleKeys) do
		if key == chosen then general.style:Select(i) end
	end
	-- Stil gewechselt, aber noch nicht neu geladen?
	local pending = W.UIStyle and W.UIStyle ~= chosen
	general.reload:SetShown(pending)
	general.styleHint:SetText(pending and "Wirkt nach dem Neuladen." or "")
	local opt = FB.opt
	general.dock:SetChecked(opt.dock ~= false)
	general.fav:SetChecked(opt.favSync ~= false)
	general.auc:SetChecked(opt.aucImport ~= false)
	general.full:SetChecked(opt.fullAuto ~= false)
	general.deals:SetChecked(opt.deals ~= false)
	general.vendor:SetChecked(opt.trades.vendor ~= false)
	general.minimap:SetChecked(opt.minimapButton ~= false)
	-- die Münze gibt es nur mit Kaboom Kit
	local withKit = (FB.UpdateMinimapButton and _G.KaboomKit) and true or false
	general.minimap:SetShown(withKit)
	general.minimapReset:SetShown(withKit and opt.minimapButton ~= false)
	local scale = opt.fontScale or 1
	general.font:SetText(percent(scale) .. " %")
	general.fontSmall:SetText("kleine Schriften " .. percent(scale + W.SMALL_BONUS) .. " %")
end

---------------------------------------------------------------------------
-- Tags
---------------------------------------------------------------------------
local tags = {}
local pickedColor = 1

local function closeRename(row)
	row.edit:Hide()
	row.name:Show()
	row.ren:SetText("Umbenennen")
end

local function makeTagRow(list)
	local row = CreateFrame("Frame", nil, list)
	row.bg = W.Fill(row, C.rowAlt)
	row.swatch = CreateFrame("Button", nil, row)
	row.swatch:SetSize(16, 16)
	row.swatch:SetPoint("LEFT", 8, 0)
	row.swatch.tex = row.swatch:CreateTexture(nil, "ARTWORK")
	row.swatch.tex:SetAllPoints()
	W.Edge(row.swatch, C.btnEdge)
	W.Tip(row.swatch, "Farbe", "Klick: nächste Farbe.")
	row.name = Label(row, "", "GameFontHighlight")
	row.name:SetPoint("LEFT", 34, 0)
	row.name:SetWidth(200)
	row.edit = W.Input(row, 200)
	row.edit:SetPoint("LEFT", 30, 0)
	row.edit:Hide()
	row.count = Label(row, "", "GameFontDisableSmall", "RIGHT")
	row.count:SetPoint("LEFT", 240, 0)
	row.count:SetWidth(110)
	row.del = W.Button(row, "Löschen", 80, 20)
	row.del:SetPoint("RIGHT", -6, 0)
	row.del:SetLook(C.red, C.redEdge)
	row.ren = W.Button(row, "Umbenennen", 96, 20)
	row.ren:SetPoint("RIGHT", row.del, "LEFT", -6, 0)

	row.swatch:SetScript("OnClick", function()
		if row.item then FB:RecolorTag(row.item.id) end
	end)
	-- Umbenennen: erster Klick öffnet das Feld, zweiter übernimmt
	row.ren:SetScript("OnClick", function()
		if not row.item then return end
		if row.edit:IsShown() then
			FB:RenameTag(row.item.id, row.edit:GetText())
			closeRename(row)
			return
		end
		row.edit:SetText(row.item.name)
		row.edit:Show()
		row.name:Hide()
		row.edit:SetFocus()
		row.ren:SetText("Übernehmen")
	end)
	row.edit:SetScript("OnEnterPressed", function() row.ren:Click() end)
	row.edit:SetScript("OnEscapePressed", function() closeRename(row) end)
	row.del:SetScript("OnClick", function(self)
		if not row.item then return end
		confirmClick(self, "Löschen", function() FB:DeleteTag(row.item.id) end)
	end)
	W.Tip(row.del, "Tag löschen", "Zweimal klicken. Der Tag verschwindet bei allen Gegenständen, die Gegenstände bleiben.")
	return row
end

local function fillTagRow(row, tag)
	local c = tag.color
	row.swatch.tex:SetColorTexture(c[1], c[2], c[3], 1)
	if not row.edit:IsShown() then row.name:SetText(tag.name) end
	local used = FB:TagCount(tag.id)
	if used == 1 then row.count:SetText("1 Gegenstand") else row.count:SetText(used .. " Gegenstände") end
end

-- kleines Farbfeld mit Rahmen
local function colorSwatch(parent, size, color)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size, size)
	return button, function()
		local tex = button:CreateTexture(nil, "ARTWORK")
		tex:SetAllPoints()
		tex:SetColorTexture(color[1], color[2], color[3], 1)
		W.Edge(button, C.btnEdge)
	end
end

local function buildTags(page)
	W.Title(page, "Tags", 14, -12)
	noteText(page, "Nur du vergibst Tags. Das Addon setzt keine von selbst. Vergeben wird ein Tag in der Analyse am Gegenstand über \"+TAG\".")
	tags.input = W.Input(page, 200)
	tags.input:SetPoint("BOTTOMLEFT", 16, 40)
	W.Placeholder(tags.input, "Neuer Tag ...")
	tags.swatches = {}
	for i, color in ipairs(FB.PALETTE) do
		local swatch, finish = colorSwatch(page, 18, color)
		swatch:SetPoint("LEFT", tags.input, "RIGHT", 10 + (i - 1) * 22, 0)
		finish()
		swatch:SetScript("OnClick", function()
			pickedColor = i
			O.Refresh()
		end)
		tags.swatches[i] = swatch
	end
	tags.add = W.Button(page, "Anlegen", 90, 22)
	tags.add:SetPoint("LEFT", tags.input, "RIGHT", 10 + #FB.PALETTE * 22 + 6, 0)
	tags.add:SetLook(LIT, C.gold)
	tags.hint = Label(page, "", "GameFontDisableSmall")
	tags.hint:SetPoint("BOTTOMLEFT", 16, 18)
	local function create()
		local tag, problem = FB:AddTag(tags.input:GetText(), pickedColor)
		if not tag then
			tags.hint:SetText("|cffff6060" .. (problem or "") .. "|r")
			return
		end
		tags.input:SetText("")
		tags.input:ClearFocus()
		tags.hint:SetText("|cff40ff40Angelegt: " .. tag.name .. "|r")
	end
	tags.add:SetScript("OnClick", create)
	tags.input:SetScript("OnEnterPressed", create)
	local head = Label(page, "TAG", "GameFontDisableSmall")
	head:SetPoint("TOPLEFT", 34, -66)
	tags.list = W.List(page, 30, makeTagRow, fillTagRow)
	tags.list:SetPoint("TOPLEFT", 12, -82)
	tags.list:SetPoint("BOTTOMRIGHT", -12, 72)
	tags.empty = Label(page, "Noch keine Tags. Unten einen Namen eingeben, Farbe wählen, Anlegen.", "GameFontDisableSmall", "CENTER")
	tags.empty:SetPoint("TOP", 0, -110)
end

local function refreshTags()
	local all = FB:Tags()
	tags.list:SetData(all)
	tags.empty:SetShown(#all == 0)
	for i, swatch in ipairs(tags.swatches) do
		swatch:SetEdge((i == pickedColor) and C.gold or C.btnEdge)
	end
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local tip = { rows = {}, preview = {} }
local LABEL_COLORS = {
	{ key = "gray", rgb = { 0.64, 0.67, 0.73 } },
	{ key = "gold", rgb = { 1, 0.82, 0 } },
	{ key = "white", rgb = { 1, 1, 1 } },
	{ key = "blue", rgb = { 0.35, 0.64, 1 } },
}
FB.LABEL_COLORS = LABEL_COLORS
local WHEN = { { "always", "Immer" }, { "shift", "Nur mit Umschalttaste" }, { "never", "Nie" } }
local COL2, COL3 = 268, 500 -- x der zweiten Spalte und der Vorschau
local PREVIEW_LINES = 22

local function lineLabel(key)
	for _, line in ipairs(FB.TOOLTIP_LINES) do
		if line.key == key then return line.label end
	end
	return key
end

local function swapLines(i, delta)
	local lines = FB.opt.tooltip.lines
	local j = i + delta
	if j < 1 or j > #lines then return end
	lines[i], lines[j] = lines[j], lines[i]
	O.Refresh()
end

-- Spielfarbene Vorschau eines Tooltips mit 22 Zeilen (links Bezeichnung, rechts Wert)
local function previewPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	W.Fill(panel, { 0.035, 0.047, 0.11, 0.97 })
	W.Edge(panel, { 0.34, 0.4, 0.54, 1 })
	panel.left, panel.right = {}, {}
	for i = 1, PREVIEW_LINES do
		local y = -8 - (i - 1) * 14
		local left = Label(panel, "", "GameFontHighlightSmall")
		left:SetPoint("TOPLEFT", 10, y)
		left:SetWidth(170)
		left:SetWordWrap(false)
		local right = Label(panel, "", "GameFontHighlightSmall", "RIGHT")
		right:SetPoint("TOPRIGHT", -10, y)
		right:SetWidth(150)
		right:SetWordWrap(false)
		panel.left[i], panel.right[i] = left, right
	end
	return panel
end

local function arrowButton(parent, dir)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(16, 16)
	return button, function()
		local base = "Interface\\Buttons\\Arrow-" .. dir .. "-"
		button:SetNormalTexture(base .. "Up")
		button:SetPushedTexture(base .. "Down")
		button:SetDisabledTexture(base .. "Disabled")
	end
end

local function tipOption(page, y, key, text, help)
	local check = W.Check(page, text)
	check:SetPoint("TOPLEFT", COL2, y)
	check:SetScript("OnClick", function(self)
		FB.opt.tooltip[key] = isOn(self)
		O.Refresh()
	end)
	if help then W.Tip(check, text, help) end
	return check
end

local function buildTooltip(page)
	W.Title(page, "Tooltip", 14, -12)
	noteText(page, "Der Tooltip zeigt nur gespeicherte Werte (Listen-Scans und Komplettscan) und fragt nie selbst das Auktionshaus.")
	local linesHead = Label(page, "ZEILEN UND REIHENFOLGE", "GameFontDisableSmall")
	linesHead:SetPoint("TOPLEFT", 16, -58)
	local count = #FB.TOOLTIP_LINES
	local spacing = (count > 16) and 20 or 24
	for i = 1, count do
		local y = -74 - (i - 1) * spacing
		local row = {}
		row.check = W.Check(page, "")
		row.check:SetPoint("TOPLEFT", 18, y)
		row.check:SetScript("OnClick", function(self)
			local line = FB.opt.tooltip.lines[i]
			if line then line.on = isOn(self) end
			O.Refresh()
		end)
		local finishUp, finishDown
		row.up, finishUp = arrowButton(page, "Up")
		row.up:SetPoint("TOPLEFT", 208, y + 1)
		finishUp()
		row.up:SetScript("OnClick", function() swapLines(i, -1) end)
		row.down, finishDown = arrowButton(page, "Down")
		row.down:SetPoint("LEFT", row.up, "RIGHT", 4, 0)
		finishDown()
		row.down:SetScript("OnClick", function() swapLines(i, 1) end)
		tip.rows[i] = row
	end

	local whenHead = Label(page, "WANN", "GameFontDisableSmall")
	whenHead:SetPoint("TOPLEFT", COL2, -58)
	tip.when = {}
	for i, choice in ipairs(WHEN) do
		local check = W.Check(page, choice[2])
		check:SetPoint("TOPLEFT", COL2, -74 - (i - 1) * 22)
		check:SetScript("OnClick", function()
			FB.opt.tooltip.when = choice[1]
			O.Refresh()
		end)
		tip.when[i] = { c = check, key = choice[1] }
	end
	tip.only = tipOption(page, -146, "onlyTracked", "Nur beobachtete Gegenstände")
	W.Tip(tip.only, "Nur beobachtete Gegenstände", "Nur Gegenstände aus der Analyse und solche, mit denen du gehandelt hast.")

	local howHead = Label(page, "WIE", "GameFontDisableSmall")
	howHead:SetPoint("TOPLEFT", COL2, -180)
	tip.header = tipOption(page, -196, "header", "Kopfzeile \"Kaboom Capital\"")
	tip.compact = tipOption(page, -218, "compact", "Kompakt in einer Zeile")
	tip.coins = tipOption(page, -240, "coins", "Münzfarben")
	tip.stack = tipOption(page, -262, "stack", "Taste gedrückt: ganzer Stapel",
		"Mit gedrückter Umschalttaste zeigen Preise und Mengen den Wert für einen vollen Stapel. Steht \"Wann\" auf \"Nur mit Umschalttaste\", ist es die Alt-Taste.")
	tip.sep = tipOption(page, -284, "sep", "Trennlinie vor deinen Geschäften")

	local colorHead = Label(page, "Farbe der Bezeichnungen", "GameFontDisableSmall")
	colorHead:SetPoint("TOPLEFT", COL2, -316)
	tip.colors = {}
	for i, choice in ipairs(LABEL_COLORS) do
		local swatch, finish = colorSwatch(page, 20, choice.rgb)
		swatch:SetPoint("TOPLEFT", COL2 + (i - 1) * 26, -332)
		finish()
		swatch:SetScript("OnClick", function()
			FB.opt.tooltip.labelColor = choice.key
			O.Refresh()
		end)
		tip.colors[i] = { b = swatch, key = choice.key }
	end
	local allOff = W.Button(page, "Alle Zeilen aus", 150, 22)
	allOff:SetPoint("TOPLEFT", COL2, -370)
	allOff:SetScript("OnClick", function()
		for _, line in ipairs(FB.opt.tooltip.lines) do line.on = false end
		O.Refresh()
	end)
	local defaults = W.Button(page, "Auf Standard zurück", 150, 22)
	defaults:SetPoint("TOPLEFT", COL2, -398)
	defaults:SetScript("OnClick", function()
		FB.opt.tooltip = FB.TooltipDefaults()
		O.Refresh()
	end)

	tip.previewTitle = Label(page, "VORSCHAU", "GameFontDisableSmall")
	tip.previewTitle:SetPoint("TOPLEFT", COL3, -58)
	tip.previewTitle:SetPoint("RIGHT", -16, 0)
	tip.previewTitle:SetWordWrap(false)
	tip.p1 = previewPanel(page)
	tip.p1:SetPoint("TOPLEFT", COL3, -74)
	tip.p1:SetPoint("RIGHT", -16, 0)
	tip.p2label = Label(page, "", "GameFontDisableSmall")
	tip.p2 = previewPanel(page)
	tip.p2:SetPoint("RIGHT", -16, 0)
end

local function showPreview(panel, lines)
	for i = 1, #panel.left do
		local line = lines[i]
		local left, right = "", ""
		if line then
			left, right = line[1] or "", line[2] or ""
			-- ohne rechten Wert darf der Text über die ganze Breite
			panel.left[i]:SetWidth(line[2] and 170 or 320)
		end
		panel.left[i]:SetText(left)
		panel.right[i]:SetText(right)
	end
	panel:SetHeight(math.max(30, #lines * 14 + 16))
end

-- Vorschau für den gewählten Gegenstand, sonst den ersten der Liste
local function previewID()
	local analyse = FB.AnalyseUI
	local id = analyse and analyse.sel
	if id then return id end
	local tracked = FB:TrackedIDs()
	return tracked[1]
end

local function withTitle(lines, name)
	table.insert(lines, 1, { "|cffffffff" .. name .. "|r" })
	return lines
end

local function refreshTooltip()
	local opt = FB.opt.tooltip
	local total = #opt.lines
	for i, row in ipairs(tip.rows) do
		local line = opt.lines[i]
		local present = line ~= nil
		row.check:SetShown(present)
		row.up:SetShown(present)
		row.down:SetShown(present)
		if present then
			row.check:SetChecked(line.on)
			row.check:SetLabel(lineLabel(line.key))
			row.check.label:SetFontObject(W.F(line.on and "GameFontHighlightSmall" or "GameFontDisableSmall"))
			row.up:SetEnabled(i > 1)
			row.down:SetEnabled(i < total)
		end
	end
	for _, choice in ipairs(tip.when) do choice.c:SetChecked(opt.when == choice.key) end
	tip.only:SetChecked(opt.onlyTracked)
	tip.header:SetChecked(opt.header)
	tip.compact:SetChecked(opt.compact)
	tip.coins:SetChecked(opt.coins)
	tip.stack:SetChecked(opt.stack)
	tip.sep:SetChecked(opt.sep)
	local stackKey = (opt.when == "shift") and "Alt-Taste" or "Umschalttaste"
	tip.stack:SetLabel(stackKey .. ": ganzer Stapel")
	for _, choice in ipairs(tip.colors) do
		choice.b:SetEdge((opt.labelColor == choice.key) and C.gold or C.btnEdge)
	end

	local id = previewID()
	if not id or not FB.Tooltip then
		tip.previewTitle:SetText("VORSCHAU: erst einen Gegenstand in der Analyse anlegen")
		tip.p1:Hide()
		tip.p2:Hide()
		tip.p2label:Hide()
		return
	end
	local name = FB.ItemName(id) or ("item:" .. id)
	tip.previewTitle:SetText("VORSCHAU mit " .. name)
	local lines = withTitle(FB.Tooltip:Build(id, false), name)
	if #lines == 1 then lines[2] = { "|cff9d9d9d(keine Zeile an: der Tooltip bleibt unverändert)|r" } end
	showPreview(tip.p1, lines)
	tip.p1:Show()
	-- zweite Vorschau: mit gedrückter Taste (ganzer Stapel)
	local stacks = opt.stack and (FB.MaxStack(id) or 1) > 1
	if not stacks then
		tip.p2label:Hide()
		tip.p2:Hide()
		return
	end
	tip.p2label:ClearAllPoints()
	tip.p2label:SetPoint("TOPLEFT", tip.p1, "BOTTOMLEFT", 0, -8)
	tip.p2label:SetText("mit " .. stackKey)
	tip.p2:ClearAllPoints()
	tip.p2:SetPoint("TOPLEFT", tip.p2label, "BOTTOMLEFT", 0, -4)
	tip.p2:SetPoint("RIGHT", -16, 0)
	showPreview(tip.p2, withTitle(FB.Tooltip:Build(id, true), name))
	tip.p2label:Show()
	tip.p2:Show()
end

---------------------------------------------------------------------------
-- Geschäfte
---------------------------------------------------------------------------
local shop = { chars = {} }

local function setTradeMode(mode)
	FB.opt.trades.mode = mode
	FB.Trades:Invalidate()
	O.Refresh()
end

local function buildTrades(page)
	W.Title(page, "Geschäfte", 14, -12)
	noteText(page, "Gezählt werden nur Geschäfte im Auktionshaus, keine Händler. Verkaufspreise nach Abzug der Auktionshausgebühr.")
	shop.merge = optionCheck(page, -62, "Zusammen: die angehakten Charaktere zusammenführen", function() setTradeMode("merge") end)
	shop.single = optionCheck(page, -84, "Einzeln: nur der Charakter, mit dem du gerade spielst", function() setTradeMode("single") end)
	shop.head = Label(page, "DEINE CHARAKTERE AUF DIESEM REALM", "GameFontDisableSmall")
	shop.head:SetPoint("TOPLEFT", 16, -118)
	shop.info = Label(page, "", "GameFontHighlightSmall")
	shop.info:SetPoint("BOTTOMLEFT", 16, 16)
	shop.info:SetPoint("RIGHT", -16, 0)
	shop.info:SetJustifyV("BOTTOM")
	shop.info:SetSpacing(4)
	shop.info:SetText(table.concat({
		"|cffffd100Woher die Zahlen kommen|r",
		"Einkäufe: im Moment des Kaufs im Standard-AH (Rohstoffe und Sofortkäufe).",
		"Verkäufe: aus der Auktionshaus-Post. Sobald du den Briefkasten öffnest, liest Kaboom Capital die Rechnungen \"Auktion erfolgreich\".",
		"Die Aufzeichnung beginnt mit Kaboom Capital, rückwirkend gibt es nichts.",
	}, "\n"))
	shop.f = page
end

local function refreshTrades()
	local opt = FB.opt.trades
	local single = opt.mode == "single"
	shop.merge:SetChecked(not single)
	shop.single:SetChecked(single)
	local me = FB.CharKey()
	for i, key in ipairs(FB.Trades:Chars()) do
		local check = shop.chars[i]
		if not check then
			check = W.Check(shop.f, "")
			check:SetPoint("TOPLEFT", 18, -136 - (i - 1) * 22)
			shop.chars[i] = check
		end
		local label = key
		if key == me then label = label .. "  |cff9d9d9d(du)|r" end
		check:SetLabel(label)
		check:SetChecked(not opt.exclude[key])
		check:SetEnabled(not single)
		check:SetAlpha(single and 0.5 or 1)
		check:SetScript("OnClick", function(self)
			if self:GetChecked() then opt.exclude[key] = nil else opt.exclude[key] = true end
			FB.Trades:Invalidate()
		end)
		check:Show()
	end
end

---------------------------------------------------------------------------
-- Fehlerbericht: Selbsttest und kopierbarer Bericht. Es wird nichts verschickt.
---------------------------------------------------------------------------
local report = { checks = {} }

local function otherAddons()
	local api = C_AddOns or {}
	local count = api.GetNumAddOns or _G.GetNumAddOns
	local info = api.GetAddOnInfo or _G.GetAddOnInfo
	local loaded = api.IsAddOnLoaded or _G.IsAddOnLoaded
	local names = {}
	if not (count and info and loaded) then return names end
	local ok, n = pcall(count)
	for i = 1, tonumber(ok and n) or 0 do
		local name = info(i)
		if name and name ~= "KaboomCapital" and loaded(i) then names[#names + 1] = name end
	end
	table.sort(names)
	return names
end

-- ein Gegenstand für den Test: aus der Liste, sonst aus den Taschen, sonst ein fester
local function testItem()
	for _, entry in ipairs(FB:Analyse()) do
		if entry.itemID then return entry.itemID end
	end
	local inv = FB.R and FB.R.inv and FB.R.inv[FB.CharKey()]
	if inv and inv.bags then
		for id in pairs(inv.bags) do return id end
	end
	return 6948
end

-- echter Tooltip im Hintergrund: kommt die Anbindung wirklich an?
local hiddenTip
local function tooltipLiveTest(id)
	local T = FB.Tooltip
	if not (T and T.stat) then return false, "Tooltip.lua nicht geladen" end
	hiddenTip = hiddenTip or W.NewFrame("GameTooltip", "ScalableLootTestTip", UIParent, "GameTooltipTemplate")
	if not (hiddenTip and hiddenTip.SetOwner) then return nil, "Testfenster nicht verfügbar" end
	local callsBefore, addedBefore = T.stat.calls, T.stat.added
	hiddenTip:SetOwner(UIParent, "ANCHOR_NONE")
	local ok = pcall(function()
		if hiddenTip.SetItemByID then hiddenTip:SetItemByID(id) else hiddenTip:SetHyperlink("item:" .. id) end
	end)
	local count = hiddenTip.NumLines and hiddenTip:NumLines() or 0
	hiddenTip:Hide()
	if not ok then return false, "Spiel hat den Test-Tooltip abgelehnt" end
	if T.stat.calls == callsBefore then
		return false, "Kaboom Capital wurde vom Tooltip nicht aufgerufen (Anbindung " .. tostring(T.stat.hook) .. ")"
	end
	if T.stat.added == addedBefore then return false, "aufgerufen, aber keine Zeilen ergänzt: " .. tostring(T.stat.last) end
	return true, "Zeilen ergänzt (" .. count .. " Zeilen im Test-Tooltip)"
end

local WHEN_TEXT = { always = "immer", shift = "nur mit Umschalttaste", never = "nie" }

-- Liste von Prüfungen: ok = true (gut), false (Problem), nil (keine Aussage)
local function selfTest()
	local results = {}
	local function note(ok, title, text) results[#results + 1] = { ok = ok, title = title, text = text } end
	local hasData = FB.db ~= nil and FB.R ~= nil
	note(hasData, "Datenbank", hasData and "geladen" or "fehlt (FB.db/FB.R)")
	local broken = {}
	for _, name in ipairs(FB.UI.order or {}) do
		local page = FB.UI.pages[name]
		if page and page.frame and page.buildOk == false then broken[#broken + 1] = name end
	end
	note(#broken == 0, "Fensterseiten", #broken == 0 and "alle aufgebaut" or ("Fehler beim Aufbau: " .. table.concat(broken, ", ")))
	local T = FB.Tooltip
	local stat = T and T.stat
	note(stat and stat.hook ~= nil, "Tooltip-Anbindung", stat and tostring(stat.hook) or "fehlt")
	if stat then
		if stat.calls == 0 then
			note(nil, "Tooltips seit dem Laden", "noch keiner gezeigt")
		else
			note(stat.added > 0, "Tooltips seit dem Laden", string.format("%d× gefragt, %d× ergänzt, zuletzt: %s", stat.calls, stat.added, tostring(stat.last)))
		end
	end
	local tipOpt = FB.opt and FB.opt.tooltip
	if tipOpt then
		local active = 0
		for _, line in ipairs(tipOpt.lines or {}) do
			if line.on then active = active + 1 end
		end
		local text = (WHEN_TEXT[tipOpt.when] or tostring(tipOpt.when)) .. ", " .. active .. " Zeilen an"
		if tipOpt.onlyTracked then text = text .. ", nur Liste" end
		note(tipOpt.when ~= "never" and active > 0, "Tooltip-Einstellung", text)
	end
	local id = testItem()
	local built, lines = pcall(T.Build, T, id)
	if built then
		note(#lines > 0 or nil, "Tooltip-Inhalt", #lines .. " Zeilen für " .. (FB.ItemName(id) or ("item:" .. id)))
	else
		note(false, "Tooltip-Inhalt", "Fehler: " .. tostring(lines))
	end
	local liveOk, liveText = tooltipLiveTest(id)
	note(liveOk, "Tooltip-Test im Spiel", liveText)
	local known, orphans = {}, 0
	for _, tag in ipairs(FB:Tags()) do known[tag.id] = true end
	for _, entry in ipairs(FB:Analyse()) do
		for tagID in pairs(entry.tags or {}) do
			if not known[tagID] then orphans = orphans + 1 end
		end
	end
	local tagText = #FB:Tags() .. " Tags" .. ((orphans > 0) and (", " .. orphans .. " Verweise auf gelöschte Tags") or ", alle Verweise gültig")
	note(orphans == 0, "Tags", tagText)
	local errors = (FB.db and FB.db.errors) or {}
	note(#errors == 0, "Fehlerliste", #errors == 0 and "leer" or (#errors .. " verschiedene Fehler aufgezeichnet"))
	return results
end

local function size(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

local function mark(ok)
	if ok == true then return "OK" elseif ok == false then return "!!" end
	return "--"
end

local function reportText(results)
	local out = {}
	local function put(s) out[#out + 1] = s end
	local gameVersion, gameBuild = GetBuildInfo()
	local fontPct = math.floor(((FB.opt and FB.opt.fontScale) or 1) * 100 + 0.5)
	put("=== Kaboom Capital-Bericht ===")
	put(string.format("Addon %s · Spiel %s (%s) · %s · Stil %s · Schrift %d %%", tostring(FB.VERSION), tostring(gameVersion),
		tostring(gameBuild), tostring(GetLocale and GetLocale() or "?"), tostring(W.Style()), fontPct))
	put("Erstellt: " .. date("%d.%m.%Y %H:%M"))
	put("-- Prüfungen --")
	for _, r in ipairs(results) do put(string.format("[%s] %s: %s", mark(r.ok), r.title, r.text)) end
	local stat = FB.Tooltip and FB.Tooltip.stat
	if stat and next(stat.skip) then
		local reasons = {}
		for why, n in pairs(stat.skip) do reasons[#reasons + 1] = why .. " " .. n .. "×" end
		table.sort(reasons)
		put("Tooltip ohne Zeilen: " .. table.concat(reasons, ", "))
	end
	local tipOpt = FB.opt and FB.opt.tooltip
	if tipOpt then
		local active = {}
		for _, line in ipairs(tipOpt.lines or {}) do
			if line.on then active[#active + 1] = line.key end
		end
		put("Tooltip-Zeilen an: " .. table.concat(active, ", "))
	end
	local R = FB.R or {}
	local archived = 0
	for _, entry in ipairs(FB:Analyse()) do
		if entry.archived then archived = archived + 1 end
	end
	put("-- Daten --")
	put(string.format("Liste %d (Archiv %d) · Tags %d · Verlauf %d/%d · Komplettscan %d/%d · Geschäfte %d · Charaktere %d",
		#FB:Analyse(), archived, #FB:Tags(), size(R.hist), size(R.histNeutral), size(R.full), size(R.fullNeutral),
		#(R.trades or {}), size(R.inv)))
	local pages = {}
	for _, name in ipairs(FB.UI.order or {}) do
		local page = FB.UI.pages[name]
		local state = "nicht aufgebaut"
		if page.buildOk == false then state = "Fehler" elseif page.frame then state = "ok" end
		pages[#pages + 1] = name .. " " .. state
	end
	put("Seiten: " .. table.concat(pages, " · ") .. " · aktuell " .. tostring(FB.UI.current))
	put("-- Andere Addons --")
	put(table.concat(otherAddons(), ", "))
	local errors = (FB.db and FB.db.errors) or {}
	put("-- Fehler (" .. #errors .. ") --")
	for i = 1, math.min(#errors, 10) do
		local e = errors[i]
		put(string.format("%d) %d× %s: %s (v%s, %s bis %s)", i, e.n or 1, tostring(e.where), tostring(e.msg), tostring(e.v), tostring(e.first), tostring(e.last)))
		local shown = 0
		for line in tostring(e.stack or ""):gmatch("[^\n]+") do
			if shown >= 3 then break end
			if line:find("KaboomCapital", 1, true) then
				line = line:gsub("Interface[\\/]AddOns[\\/]KaboomCapital[\\/]", ""):gsub("^%s+", "")
				put("   " .. line:sub(1, 140))
				shown = shown + 1
			end
		end
	end
	put("=== Ende ===")
	return table.concat(out, "\n")
end

local RESULT_MARK = { [true] = "|cff40ff40OK|r", [false] = "|cffff6060!!|r" }

local function buildReport(page)
	W.Title(page, "Fehlerbericht", 14, -12)
	noteText(page, "Wenn etwas nicht funktioniert: \"Fehlersuche starten\" klicken. Kaboom Capital prüft sich selbst und schreibt unten einen Bericht. \"Alles markieren\", dann Strg+C, und den Text weitergeben. Es wird nichts automatisch verschickt, der Bericht enthält keine Charakternamen.")
	report.run = W.Button(page, "Fehlersuche starten", 150, 24)
	report.run:SetPoint("TOPLEFT", 16, -72)
	report.run:SetLook(LIT, C.gold)
	report.mark = W.Button(page, "Alles markieren", 120, 24)
	report.mark:SetPoint("LEFT", report.run, "RIGHT", 8, 0)
	report.clear = W.Button(page, "Fehlerliste leeren", 130, 24)
	report.clear:SetPoint("LEFT", report.mark, "RIGHT", 8, 0)
	report.hint = Label(page, "", "GameFontDisableSmall")
	report.hint:SetPoint("LEFT", report.clear, "RIGHT", 10, 0)
	report.hint:SetPoint("RIGHT", page, "RIGHT", -16, 0)
	for i = 1, 10 do
		local line = Label(page, "", "GameFontHighlightSmall")
		line:SetPoint("TOPLEFT", 18, -104 - (i - 1) * 16)
		line:SetPoint("RIGHT", page, "RIGHT", -16, 0)
		line:SetWordWrap(false)
		report.checks[i] = line
	end

	-- Textfeld zum Kopieren (Eingaben setzen den Bericht wieder ein)
	local box = W.Box(page)
	box:SetPoint("TOPLEFT", 12, -270)
	box:SetPoint("BOTTOMRIGHT", -12, 12)
	local scroller = CreateFrame("ScrollFrame", nil, box)
	scroller:SetPoint("TOPLEFT", 8, -6)
	scroller:SetPoint("BOTTOMRIGHT", -8, 6)
	local edit = CreateFrame("EditBox", nil, scroller)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(W.F("GameFontHighlightSmall"))
	edit:SetWidth(400)
	edit:SetText("Noch kein Bericht. Oben \"Fehlersuche starten\" klicken.")
	scroller:SetScrollChild(edit)
	scroller:SetScript("OnSizeChanged", function(_, w) edit:SetWidth(math.max(100, (w or 400) - 4)) end)
	scroller:EnableMouseWheel(true)
	scroller:SetScript("OnMouseWheel", function(self, delta)
		local bottom = math.max(0, edit:GetHeight() - self:GetHeight())
		local target = self:GetVerticalScroll() - delta * 30
		self:SetVerticalScroll(math.max(0, math.min(bottom, target)))
	end)
	edit:SetScript("OnEscapePressed", edit.ClearFocus)
	edit:SetScript("OnTextChanged", function(self, byUser)
		if byUser and report.text then
			self:SetText(report.text)
			self:HighlightText()
		end
	end)
	edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	box:EnableMouse(true)
	box:SetScript("OnMouseDown", function() edit:SetFocus() end)
	report.edit = edit

	report.run:SetScript("OnClick", function()
		local ok = FB.Call("Fehlersuche", function()
			local results = selfTest()
			for i, line in ipairs(report.checks) do
				local r = results[i]
				if r then
					line:SetText((RESULT_MARK[r.ok] or "|cff9d9d9d--|r") .. "  |cffffd100" .. r.title .. ":|r " .. r.text)
				else
					line:SetText("")
				end
			end
			report.text = reportText(results)
			edit:SetText(report.text)
			scroller:SetVerticalScroll(0)
		end)
		if ok then
			report.hint:SetText("|cff40ff40Bericht erstellt.|r")
			return
		end
		report.hint:SetText("|cffff6060Die Fehlersuche selbst ist gestolpert, siehe Bericht.|r")
		local built, text = pcall(reportText, {})
		report.text = built and text or ("=== Kaboom Capital-Bericht ===\nBericht fehlgeschlagen: " .. tostring(text))
		edit:SetText(report.text)
	end)
	report.mark:SetScript("OnClick", function()
		if not report.text then
			report.hint:SetText("Erst \"Fehlersuche starten\".")
			return
		end
		edit:SetFocus()
		edit:HighlightText()
		report.hint:SetText("Markiert. Jetzt Strg+C drücken.")
	end)
	report.clear:SetScript("OnClick", function(self)
		confirmClick(self, "Fehlerliste leeren", function()
			if FB.db then wipe(FB.db.errors) end
			self:SetText("Fehlerliste leeren")
			report.hint:SetText("Fehlerliste geleert.")
		end)
	end)
end

---------------------------------------------------------------------------
-- Bedienung: Führungen im echten Fenster. Alles außer dem erklärten Feld wird abgedunkelt,
-- das Feld leuchtet, daneben eine Sprechblase. Manche Schritte warten, bis du es selbst machst.
---------------------------------------------------------------------------
local Tour = {}
FB.Tour = Tour

local function analyseUI() return FB.AnalyseUI end

-- sichtbare Zeile der Analyse-Liste, auf die test zutrifft
local function listRow(test)
	local list = FB.TT.list
	if not (list and list.rows) then return nil end
	for _, row in ipairs(list.rows) do
		if row:IsVisible() and row.item and test(row.item) then return row end
	end
end
local function plainItem(it) return it.itemID and not it.head and not it.deal and not it.alert and not it.pf end
local function showAnalyse() FB:ShowWindow("Analyse") end
local function showSomeItem()
	showAnalyse()
	local a = analyseUI()
	if not a or (not a.pf and a.sel) then return end
	local row = listRow(plainItem)
	local first = FB:Analyse()[1]
	local id = (row and row.item.itemID) or (first and first.itemID)
	if id then a.Select(id) end
end
local function menuIsOpen() return _G.ScalableLootMenu and _G.ScalableLootMenu:IsShown() end
local function rowOf(test) return function() return listRow(test) end end
local function partOfRow(test, field)
	return function()
		local row = listRow(test)
		return row and row[field]
	end
end
local function isDealsHead(it) return it.deals end

local TOURS = {
	{ key = "liste", name = "Liste", steps = {
		{ prep = showAnalyse, t = "search", text = "Suchfeld: Tipp einen Teil des Namens ein, die Liste filtert sofort." },
		{ t = "listSeg", text = "Zeitraum für die Prozentspalte rechts in der Liste." },
		{ t = rowOf(function(it) return it.head and not it.pf and not it.deals and not it.alerts end),
			text = "Gruppe: Klick klappt sie auf oder zu. Der Doppelpfeil rechts sortiert nach der stärksten Veränderung." },
		{ t = rowOf(plainItem), wait = menuIsOpen,
			text = "Mitmachen: Rechtsklick auf diesen Gegenstand.", done = "Genau. Hier kannst du im AH kaufen, eine Preiswarnung setzen oder ihn von der Liste entfernen." },
		{ t = rowOf(plainItem), text = "Linksklick öffnet den Gegenstand rechts. Shift-Linksklick setzt seinen Namen ins Suchfeld des Auktionshauses." },
		{ t = "selBtn", text = "Auswählen blendet Haken ein. So taggst oder archivierst du mehrere Gegenstände auf einmal." },
		{ t = "chips", text = "Tag-Filter: Klick auf einen Tag zeigt nur seine Gegenstände." },
	} },
	{ key = "gegenstand", name = "Gegenstand", steps = {
		{ prep = showSomeItem, t = "tagBtn", text = "+TAG: Tags an diesen Gegenstand hängen. Jeder Tag wird links eine eigene Gruppe." },
		{ t = "bell", text = "Glocke: Preiswarnung festlegen. Fällt der Preis darunter, steht er links unter \"Preiswarnung\"." },
		{ t = "segView", text = "Preis oder Bestand im Diagramm zeigen." },
		{ t = "segRange", text = "Zeitraum des Diagramms." },
		{ t = "checks", text = "Zusatzlinien: Hoch/Tief, Ø 7 Tage und Angebot (Menge im AH) als Balken." },
		{ t = "chart", text = "Fahr mit der Maus über das Diagramm: Der Tooltip zeigt die Werte genau zu diesem Zeitpunkt." },
	} },
	{ key = "portfolio", name = "Portfolio", steps = {
		{ prep = function() showAnalyse() analyseUI().ShowPortfolio() end, t = rowOf(function(it) return it.pf end),
			text = "\"Portfolio\" ganz oben in der Liste öffnet diese Übersicht." },
		{ t = "pfArc", text = "Gesamtwert aller Bestände: Taschen, Bank, Post und eigene Auktionen aller Charaktere." },
		{ t = "pfSeg", text = "Zeitraum der Wertentwicklung." },
		{ t = "pfChart", text = "Gold: dein Wert an dem Tag, Käufe und Verkäufe zählen mit. Blau: dein heutiger Bestand mit den Preisen von damals, zeigt nur, was die Preise ausmachen." },
		{ t = "pfHead", text = "Tabelle: Klick auf eine Spalte sortiert. Ø Kauf, Einkauf und G/V kommen aus deinen aufgezeichneten Käufen." },
		{ t = "pfStack", text = "Verteilung: woraus dein Wert besteht, nach Tag oder Charakter." },
	} },
	{ key = "kauf", name = "Kaufgelegenheiten", steps = {
		{ prep = showAnalyse, t = rowOf(isDealsHead), text = "Kaufgelegenheiten: Gegenstände, die gerade am stärksten unter ihrem Schnitt liegen." },
		{ t = partOfRow(isDealsHead, "scope"), text = "Liste: nur deine Gegenstände. Alle: zusätzlich wertvolle Gegenstände aus dem Komplettscan." },
		{ t = partOfRow(isDealsHead, "range"), text = "Verglichen wird mit dem Schnitt der letzten 24 Stunden oder 7 Tage." },
		{ t = rowOf(function(it) return it.deal end), text = "Mausrad über den Einträgen blättert weiter. Klick öffnet den Gegenstand, Rechtsklick: Im AH kaufen." },
	} },
	{ key = "warnung", name = "Preiswarnung", steps = {
		{ prep = showSomeItem, t = "bell", text = "Mit der Glocke legst du für den geöffneten Gegenstand eine Preiswarnung fest." },
		{ t = rowOf(function(it) return it.alerts end), text = "Hier stehen alle Gegenstände mit Preiswarnung. Erreichte oben und grün, mit Abstand in Prozent." },
	} },
	{ key = "fenster", name = "Fenster", steps = {
		{ prep = showAnalyse, t = "houseSeg", text = "Welches Auktionshaus du ansiehst. Am offenen AH wählt Kaboom Capital das richtige selbst." },
		{ t = "cmpBtn", text = "AH-Vergleich: was im anderen Auktionshaus billiger ist, auch nach Gebühr." },
		{ t = "fullBtn", text = "Alles scannen: alle Auktionen auf einmal, höchstens alle 15 Minuten." },
		{ t = "scanBtn", text = "Aktualisieren: fragt deine Liste sofort ab, sonst alle 10 Minuten." },
		{ t = "dockBtn", text = "Andocken: setzt das Fenster wieder rechts neben das Auktionshaus." },
	} },
	{ key = "vergleich", name = "AH-Vergleich", steps = {
		{ prep = function()
			showAnalyse()
			local cmp = FB.UI.compare
			local open = cmp and cmp.panel and cmp.panel:IsShown()
			if not open and FB.TT.cmpBtn then FB.TT.cmpBtn:Click() end
		end, t = "cmpSeg", text = "Welche Richtung: was im neutralen AH billiger ist, was im eigenen, oder beides." },
		{ t = "cmpHead", text = "Beide Preise mit Alter der Daten, der Unterschied und rechts der Gewinn je Stück nach AH-Gebühr beim Weiterverkauf." },
		{ t = "cmpList", text = "Rechtsklick auf eine Zeile: Im AH kaufen. Shift-Klick setzt den Namen ins Suchfeld." },
	} },
}
local tourByKey = {}
for _, tour in ipairs(TOURS) do tourByKey[tour.key] = tour end
Tour.list = TOURS

local overlay

-- Ziel eines Schritts finden; nur wenn es sichtbar ist und eine Fläche hat
local function targetOf(step)
	local t = step.t
	if type(t) == "function" then
		t = t()
	elseif type(t) == "string" then
		t = FB.TT[t]
		if type(t) == "function" then t = t() end
	end
	if not (t and t.IsVisible and t:IsVisible()) then return nil end
	if (t:GetWidth() or 0) <= 1 or (t:GetHeight() or 0) <= 1 then return nil end
	if t:GetLeft() and t:GetRight() and t:GetTop() and t:GetBottom() then return t end
end

local function tourTick(self, elapsed)
	Tour.clock = (Tour.clock or 0) + elapsed
	self.glow:SetAlpha(0.55 + 0.45 * math.sin(Tour.clock * 5))
	Tour.tick = (Tour.tick or 0) + elapsed
	if Tour.tick < 0.15 then return end
	Tour.tick = 0
	Tour.Place()
	local step = Tour.cur and Tour.cur.steps[Tour.i]
	if step and step.wait and not Tour.waitDone and step.wait() then
		Tour.waitDone = true
		Tour.Text()
	end
	if not FB:WindowShown() then Tour.Stop() end
end

local function makeOverlay()
	overlay = CreateFrame("Frame", nil, UIParent)
	overlay:SetAllPoints(UIParent)
	overlay:SetFrameStrata("FULLSCREEN")
	overlay:Hide()
	overlay.dim = {}
	for i = 1, 4 do
		local shade = overlay:CreateTexture(nil, "BACKGROUND")
		shade:SetColorTexture(0, 0, 0, 0.6)
		overlay.dim[i] = shade
	end
	overlay.glow = CreateFrame("Frame", nil, overlay)
	W.Edge(overlay.glow, C.gold)
	local shine = W.Fill(overlay.glow, { 1, 0.82, 0, 0.10 }, "ARTWORK")
	shine:SetBlendMode("ADD")
	local bubble = CreateFrame("Frame", nil, overlay)
	bubble:SetFrameStrata("FULLSCREEN_DIALOG")
	bubble:SetSize(270, 110)
	bubble:EnableMouse(true)
	W.Fill(bubble, { 0.06, 0.06, 0.07, 0.97 })
	W.Edge(bubble, C.gold)
	bubble.title = Label(bubble, "", "GameFontNormal")
	bubble.title:SetPoint("TOPLEFT", 10, -8)
	bubble.count = Label(bubble, "", "GameFontDisableSmall", "RIGHT")
	bubble.count:SetPoint("TOPRIGHT", -10, -9)
	bubble.text = Label(bubble, "", "GameFontHighlight")
	bubble.text:SetPoint("TOPLEFT", 10, -28)
	bubble.text:SetPoint("RIGHT", -10, 0)
	bubble.text:SetJustifyV("TOP")
	bubble.text:SetSpacing(2)
	bubble.back = W.Button(bubble, "Zurück", 70, 20)
	bubble.back:SetPoint("BOTTOMLEFT", 8, 8)
	bubble.next = W.Button(bubble, "Weiter", 80, 20)
	bubble.next:SetPoint("BOTTOMRIGHT", -8, 8)
	bubble.stop = W.Button(bubble, "Beenden", 74, 20)
	bubble.stop:SetPoint("RIGHT", bubble.next, "LEFT", -6, 0)
	bubble.back:SetScript("OnClick", function() Tour.Go(-1) end)
	bubble.next:SetScript("OnClick", function() Tour.Go(1) end)
	bubble.stop:SetScript("OnClick", function() Tour.Stop() end)
	overlay.bubble = bubble
	overlay:SetScript("OnUpdate", FB.SafeUpdate("Bedienung", tourTick))
end

-- Abdunkeln rund um das Ziel, Leuchtrahmen darauf, Sprechblase daneben (oder darunter/darüber)
function Tour.Place()
	local step = Tour.cur and Tour.cur.steps[Tour.i]
	local target = step and targetOf(step)
	if not target then return end
	local k = target:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local left, right = target:GetLeft() * k - 3, target:GetRight() * k + 3
	local bottom, top = target:GetBottom() * k - 3, target:GetTop() * k + 3
	local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
	local dim = overlay.dim
	local function area(i, p1, r1, x1, y1, p2, r2, x2, y2)
		dim[i]:ClearAllPoints()
		dim[i]:SetPoint(p1, UIParent, r1, x1, y1)
		dim[i]:SetPoint(p2, UIParent, r2, x2, y2)
	end
	area(1, "BOTTOMLEFT", "BOTTOMLEFT", 0, top, "TOPRIGHT", "TOPRIGHT", 0, 0)
	area(2, "TOPLEFT", "BOTTOMLEFT", 0, bottom, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0)
	area(3, "BOTTOMLEFT", "BOTTOMLEFT", 0, bottom, "TOPRIGHT", "BOTTOMLEFT", left, top)
	area(4, "BOTTOMLEFT", "BOTTOMLEFT", right, bottom, "TOPRIGHT", "BOTTOMLEFT", screenW, top)
	overlay.glow:ClearAllPoints()
	overlay.glow:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
	overlay.glow:SetSize(right - left, top - bottom)
	local bubble = overlay.bubble
	local bw, bh = bubble:GetWidth(), bubble:GetHeight()
	local x, y
	if right + 12 + bw <= screenW then
		x, y = right + 12, top
	elseif left - 12 - bw >= 0 then
		x, y = left - 12 - bw, top
	else
		x = math.max(4, math.min(screenW - bw - 4, left))
		if bottom - 12 - bh >= 0 then y = bottom - 12 else y = top + 12 + bh end
	end
	y = math.max(bh + 4, math.min(screenH - 4, y))
	bubble:ClearAllPoints()
	bubble:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

function Tour.Text()
	local step = Tour.cur.steps[Tour.i]
	local bubble = overlay.bubble
	local total = #Tour.cur.steps
	bubble.title:SetText(Tour.cur.name)
	bubble.count:SetText(Tour.i .. " / " .. total)
	local text = step.text
	if step.wait then
		if Tour.waitDone then
			text = "|cff40ff40" .. (step.done or "Gut gemacht.") .. "|r"
		else
			text = text .. "\n|cff9d9d9d(Weiter geht auch ohne.)|r"
		end
	end
	bubble.text:SetText(text)
	bubble:SetHeight(math.max(96, (bubble.text:GetStringHeight() or 30) + 64))
	bubble.back:SetEnabled(Tour.i > 1)
	bubble.next:SetText((Tour.i == total) and "Fertig" or "Weiter")
end

local function showStep(i)
	Tour.i = i
	Tour.waitDone = false
	Tour.Text()
	Tour.Place()
end

-- Schritt i zeigen; ist sein Ziel (noch) nicht sichtbar, kurz warten, sonst überspringen
local function attempt(i, dir, secondTry)
	if not Tour.cur or i < 1 then return end
	local steps = Tour.cur.steps
	if i > #steps then
		Tour.Stop()
		return
	end
	local step = steps[i]
	if not secondTry and step.prep then FB.Call("Bedienung", step.prep) end
	if targetOf(step) then
		showStep(i)
	elseif not secondTry then
		C_Timer.After(0.2, function() attempt(i, dir, true) end)
	else
		attempt(i + dir, dir, false)
	end
end

function Tour.Go(dir)
	if not Tour.cur then return end
	W.CloseMenu()
	attempt(Tour.i + dir, dir, false)
end

function Tour.Start(key)
	local tour = tourByKey[key]
	if not tour then return end
	if not overlay then makeOverlay() end
	FB:ShowWindow()
	Tour.cur, Tour.i = tour, 0
	for _, shade in ipairs(overlay.dim) do shade:ClearAllPoints() end
	overlay.bubble:ClearAllPoints()
	overlay:Show()
	Tour.Go(1)
end

function Tour.Stop()
	Tour.cur = nil
	if overlay then overlay:Hide() end
end

function Tour.Menu(anchor)
	local entries = {}
	for _, tour in ipairs(TOURS) do
		entries[#entries + 1] = { text = "Führung: " .. tour.name, onClick = function() Tour.Start(tour.key) end }
	end
	W.Menu(anchor, entries)
end

local function buildHelp(page)
	W.Title(page, "Bedienung", 14, -12)
	noteText(page, "Jede Führung zeigt dir im echten Fenster Schritt für Schritt, wo was ist: alles andere wird abgedunkelt, das Feld leuchtet, daneben steht eine kurze Erklärung. Manche Schritte warten, bis du es selbst ausprobierst. Starten auch über die \"?\"-Knöpfe im Fenster.")
	for i, tour in ipairs(TOURS) do
		local start = W.Button(page, tour.name, 160, 24)
		start:SetPoint("TOPLEFT", 16, -76 - (i - 1) * 30)
		start:SetScript("OnClick", function() Tour.Start(tour.key) end)
		local steps = Label(page, #tour.steps .. " Schritte", "GameFontDisableSmall")
		steps:SetPoint("LEFT", start, "RIGHT", 10, 0)
	end
end

---------------------------------------------------------------------------
-- Seite mit Navigation links
---------------------------------------------------------------------------
local SECTION_LIT = { 1, 0.82, 0, 0.1 }
local REFRESHERS = { Allgemein = refreshGeneral, Tags = refreshTags, Tooltip = refreshTooltip, ["Geschäfte"] = refreshTrades }

local function openSection(name)
	O.current = name
	for sectionName, frame in pairs(O.sub) do frame:SetShown(sectionName == name) end
	for sectionName, button in pairs(sectionButtons) do
		if sectionName == name then button:SetLook(SECTION_LIT, C.gold) else button:SetLook() end
	end
	O.Refresh()
end

function O:Select(name) openSection(name) end

function O.Refresh()
	if not O.built then return end
	local refresh = REFRESHERS[O.current]
	if refresh then refresh() end
end

local BUILDERS = {
	{ "Allgemein", buildGeneral }, { "Tags", buildTags }, { "Tooltip", buildTooltip },
	{ "Geschäfte", buildTrades }, { "Fehlerbericht", buildReport }, { "Bedienung", buildHelp },
}

local function buildPage(page)
	local nav = W.Box(page)
	nav:SetPoint("TOPLEFT")
	nav:SetPoint("BOTTOMLEFT")
	nav:SetWidth(170)
	for i, name in ipairs(SECTIONS) do
		local button = W.Button(nav, name, 150, 26)
		button:SetPoint("TOPLEFT", 10, -10 - (i - 1) * 32)
		button:SetScript("OnClick", function() openSection(name) end)
		sectionButtons[name] = button
	end
	local body = W.Box(page)
	body:SetPoint("TOPLEFT", nav, "TOPRIGHT", 6, 0)
	body:SetPoint("BOTTOMRIGHT")
	for _, name in ipairs(SECTIONS) do
		local frame = CreateFrame("Frame", nil, body)
		frame:SetAllPoints()
		frame:Hide()
		O.sub[name] = frame
	end
	for _, entry in ipairs(BUILDERS) do entry[2](O.sub[entry[1]]) end
	O.built = true
	openSection(O.current)
end

-- höchstens einmal pro Sekunde auffrischen, außer beim Öffnen
local refreshedAt = 0
FB.UI:AddPage("Optionen", buildPage, function(force)
	if not force and GetTime() - refreshedAt <= 1 then return end
	refreshedAt = GetTime()
	O.Refresh()
end)
FB:Listen("LISTS", function() O.Refresh() end)
FB:Listen("DATA", function()
	if O.current == "Tooltip" then O.Refresh() end
end)
