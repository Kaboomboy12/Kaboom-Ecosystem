-- Kaboom Looter: kleines Fenster (links Werte und Knöpfe, rechts Liste der Beute).
-- Bausteine aus KaboomKit: Klassisch = Pergament, Modern = flach und dunkel (W.Paper schaltet selbst um).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomLooter) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local L = Kit.addons.KaboomLooter
local W = Kit.W
local C = W.C

local MAIN_W, H, LIST_W, ROW_H = 226, 196, 300, 20
local ui = {}

local function modern() return W.PaperModern and W.PaperModern() end
local function money(c)
	c = math.floor(c or 0)
	if modern() then return Kit.MoneyColored(c) end
	return Kit.MoneyPlain(c)
end
local function clock(sec)
	sec = math.floor(sec or 0)
	return string.format("%02d:%02d:%02d", math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60)
end

local STATE_TEXT = {
	run = { "Läuft", { 0.25, 0.75, 0.30 } },
	pause = { "Pause – läuft beim nächsten Kampf wieder", { 0.85, 0.60, 0.10 } },
	stop = { "Gestoppt", { 0.75, 0.25, 0.20 } },
}

---------------------------------------------------------------------------
-- Liste der Beute
---------------------------------------------------------------------------
local function makeRow(list)
	local r = CreateFrame("Button", nil, list)
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	if modern() then hl:SetColorTexture(1, 1, 1, 0.05) else hl:SetColorTexture(0.45, 0.3, 0.1, 0.12) end
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW_H - 4, ROW_H - 4)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.del = W.PaperTextButton(r, "x", "Aus dieser Runde entfernen")
	r.del:SetPoint("RIGHT", 0, 0)
	r.del:SetScript("OnClick", function() if r.item then L:HideItem(r.item.itemID) end end)
	r.value = W.PaperText(r, "")
	r.value:SetJustifyH("RIGHT")
	r.value:SetJustifyV("MIDDLE")
	r.value:SetWordWrap(false)
	r.value:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
	r.value:SetWidth(96)
	r.name = W.Label(r, "", "GameFontHighlightSmall")
	if not modern() then W.Ink(r.name, C.ink) end
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
	r.name:SetPoint("RIGHT", r.value, "LEFT", -4, 0)
	r.name:SetWordWrap(false)
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("item:" .. self.item.itemID)
		local e = self.item
		GameTooltip:AddLine(" ")
		if e.src then
			GameTooltip:AddDoubleLine(e.src == "markt" and "Marktwert je Stück" or "Händlerpreis je Stück", Kit.MoneyColored(e.each), 0.8, 0.8, 0.8, 1, 1, 1)
		else
			GameTooltip:AddLine("Kein Wert bekannt", 0.6, 0.6, 0.6)
		end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return r
end
local function fillRow(r, e)
	r.icon:SetTexture(Kit.ItemIcon(e.itemID) or W.QUESTION)
	local count = e.n > 1 and (e.n .. "x ") or ""
	-- Klassisch: auf Pergament nur grüne und bessere Qualität einfärben, sonst Tinte (weiß wäre unlesbar)
	local name
	if modern() or (Kit.ItemQuality(e.itemID) or 1) >= 2 then
		name = Kit.ColoredName(e.itemID)
	else
		name = Kit.ItemName(e.itemID) or ("item:" .. e.itemID)
	end
	r.name:SetText((modern() and "|cffffd100" or "|cff7a4a10") .. count .. "|r" .. name)
	r.value:SetText(e.total > 0 and money(e.total) or "–")
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local function line(parent, y, label)
	local l = W.PaperText(parent, label)
	l:SetPoint("TOPLEFT", 12, y)
	l:SetWordWrap(false)
	local v = W.PaperText(parent, "")
	v:SetPoint("TOPRIGHT", -12, y)
	v:SetJustifyH("RIGHT")
	v:SetWordWrap(false)
	v.label, v.y = l, -y
	return v
end

-- Kleiner ziehen (seit 0.5.0): Knöpfe schrumpfen mit, Zeilen, die nicht mehr passen, fallen von unten weg
local MIN_W, MIN_H, BTN_W, GRIP = 170, 110, 62, 12
local function layout()
	local f = ui.frame
	if not (f and ui.go) then return end
	local w, h = f:GetWidth() or MAIN_W, f:GetHeight() or H
	local bw = math.max(36, math.min(BTN_W, math.floor((w - 20 - 8 - GRIP) / 3)))
	ui.go:SetWidth(bw)
	ui.stop:SetWidth(math.max(34, bw - 4))
	ui.reset:SetWidth(bw)
	for _, v in ipairs(ui.lines) do
		local fits = v.y + 14 <= h - 36
		v:SetShown(fits)
		v.label:SetShown(fits)
	end
end

local function savePos(f)
	local p, _, _, x, y = f:GetPoint()
	L.db.window.point, L.db.window.x, L.db.window.y = p, x, y
end

local function build()
	if ui.frame then return end
	W.ApplyStyle()
	local f = CreateFrame("Frame", "KaboomLooterFrame", UIParent)
	f:SetSize(L.db.window.w or MAIN_W, L.db.window.h or H)
	local s = L.db.window
	f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or -200, s.y or 120)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos(self) end)
	f:Hide() -- neue Frames sind sichtbar; sonst würde der erste Toggle gleich wieder schließen
	ui.frame = f

	local main = W.Paper(f)
	main:SetAllPoints()
	-- Titel dezent: klein und gedämpft
	local title = W.PaperText(main, "Kaboom Looter", true)
	title:SetFontObject(W.F("GameFontNormalSmall"))
	W.Ink(title, C.inkSoft)
	title:SetPoint("TOPLEFT", 12, -12)
	local close = W.CloseButton(main, function() L:Toggle(false) end)
	if modern() then close:SetPoint("TOPRIGHT", -6, -6) else close:SetPoint("TOPRIGHT", 2, 2) end
	W.Tip(close, "Schließen", "/looter öffnet wieder.")
	local gear = W.PaperTextButton(main, "", "Einstellungen: Transparenz, Knopf an der Minikarte")
	local gi = gear:CreateTexture(nil, "ARTWORK")
	gi:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	gi:SetSize(14, 14)
	gi:SetPoint("CENTER")
	gear:SetScript("OnMouseDown", function() gi:SetPoint("CENTER", 1, -1) end)
	gear:SetScript("OnMouseUp", function() gi:SetPoint("CENTER") end)
	gear:SetPoint("RIGHT", close, "LEFT", modern() and -4 or 2, 0)
	gear:SetScript("OnClick", function(self) L:LookMenu(self) end)
	local listBtn = W.PaperTextButton(main, ">", "Liste der Beute ein/aus")
	listBtn:SetPoint("RIGHT", gear, "LEFT", -2, 0)
	listBtn:SetScript("OnClick", function()
		L.opt.list = not L.opt.list
		L:Refresh()
	end)
	ui.listBtn = listBtn

	ui.dot = main:CreateTexture(nil, "ARTWORK")
	ui.dot:SetSize(8, 8)
	ui.dot:SetPoint("TOPLEFT", 13, -36)
	ui.dot:SetTexture(W.DOT_TEX)
	ui.state = W.PaperText(main, "")
	ui.state:SetPoint("LEFT", ui.dot, "RIGHT", 5, 0)
	ui.state:SetPoint("RIGHT", -10, 0)
	ui.state:SetWordWrap(false)
	ui.state:SetFontObject(W.F("GameFontHighlightSmall"))
	W.Ink(ui.state, C.ink)

	ui.time = line(main, -54, "Zeit")
	ui.gold = line(main, -72, "Gold")
	ui.items = line(main, -90, "Gegenstände")
	ui.gph = line(main, -108, "Pro Stunde")
	ui.best = line(main, -126, "Teuerster")
	ui.lines = { ui.time, ui.gold, ui.items, ui.gph, ui.best }

	local go = W.Button(main, "Start", 62, 22)
	go:SetPoint("BOTTOMLEFT", 10, 10)
	go:SetScript("OnClick", function() if L:State() == "run" then L:Pause() else L:Start() end end)
	W.Tip(go, "Start / Pause", "Pause: zählt nicht mehr, läuft aber beim nächsten Kampf von selbst wieder an, damit du das Weitermachen nicht vergisst.")
	ui.go = go
	local stop = W.Button(main, "Stop", 58, 22)
	stop:SetPoint("LEFT", go, "RIGHT", 4, 0)
	stop:SetScript("OnClick", function() L:Stop() end)
	W.Tip(stop, "Stop", "Zählt nicht mehr und bleibt aus, bis du selbst wieder auf Start drückst – auch im Kampf.")
	ui.stop = stop
	local reset = W.Button(main, "Neu", 62, 22)
	reset:SetPoint("LEFT", stop, "RIGHT", 4, 0)
	reset:SetScript("OnClick", function(self)
		if self.armed and GetTime() - self.armed < 3 then
			self.armed = nil
			L:Reset()
		else
			self.armed = GetTime()
			self:SetText("Sicher?")
			C_Timer.After(3, function() self.armed = nil L:Refresh() end)
		end
	end)
	W.Tip(reset, "Neue Runde", "Setzt Zeit, Gold und Beute auf null. Zweimal klicken.")
	ui.reset = reset

	-- Liste rechts: eigener Rahmen, eigene Größe; hängt immer rechts am Hauptfenster
	local side = W.Paper(f)
	local function pinSide()
		side:ClearAllPoints()
		side:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0)
	end
	pinSide()
	side:SetSize(L.db.window.sideW or LIST_W, L.db.window.sideH or H)
	ui.side = side
	-- beide Teile getrennt in der Größe änderbar (Griff unten rechts), Größe wird gemerkt
	f:SetScript("OnSizeChanged", function() L.Call("Größe", layout) end)
	layout()
	W.SizeGrip(f, MIN_W, MIN_H, 520, 420, function(_, w, h)
		L.db.window.w, L.db.window.h = math.floor(w + 0.5), math.floor(h + 0.5)
		savePos(f)
		pinSide()
	end)
	W.SizeGrip(side, 200, 110, 700, 800, function(_, w, h)
		L.db.window.sideW, L.db.window.sideH = math.floor(w + 0.5), math.floor(h + 0.5)
		pinSide()
	end)
	local lt = W.PaperTitle(side, "Beute")
	lt:SetPoint("TOPLEFT", 12, -10)
	ui.empty = W.PaperText(side, "Noch nichts gezählt. Start drücken und looten.", true)
	ui.empty:SetPoint("TOPLEFT", 12, -40)
	ui.empty:SetPoint("RIGHT", -12, 0)
	local list = W.List(side, ROW_H, makeRow, fillRow)
	list:SetPoint("TOPLEFT", 8, -34)
	list:SetPoint("BOTTOMRIGHT", -8, 20)
	ui.list = list

	-- Zeit und Gold/Stunde jede Sekunde nachführen
	local acc = 0
	f:SetScript("OnUpdate", L.SafeUpdate("Fenster", function(_, e)
		acc = acc + e
		if acc < 1 then return end
		acc = 0
		if L:State() == "run" then L:Refresh(true) end
	end))
end

-- Transparenz (opt.alpha, 0.4–1): gilt fürs ganze Fenster
local ALPHAS = { 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4 }
function L:ApplyAlpha()
	if ui.frame then ui.frame:SetAlpha(self.opt.alpha or 0.85) end
end
function L:LookMenu(anchor)
	local entries = {}
	for _, a in ipairs(ALPHAS) do
		entries[#entries + 1] = {
			text = a == 1 and "Deckend (100 %)" or string.format("Durchsichtig %d %%", (1 - a) * 100 + 0.5),
			checked = math.abs((self.opt.alpha or 0.85) - a) < 0.01,
			onClick = function() self.opt.alpha = a self:ApplyAlpha() end,
		}
	end
	entries[#entries + 1] = {
		text = "Knopf an der Minikarte",
		checked = self.opt.button and true or false,
		onClick = function() self:SetButton(not self.opt.button) end,
	}
	entries[#entries + 1] = {
		text = "Leicht durchsichtig (Standard)",
		checked = math.abs((self.opt.alpha or 0.85) - 0.85) < 0.01,
		onClick = function() self.opt.alpha = 0.85 self:ApplyAlpha() end,
	}
	W.Menu(anchor, entries)
end

-- quick = nur Zeit und Stundenwerte (jede Sekunde), sonst alles
-- Die Sekundenanzeige braucht nur die Summe: die bleibt gemerkt, bis neue Beute oder neue Preise kommen (seit 0.5.3);
-- vorher wurde jede Sekunde für jeden Gegenstand der Preis neu gefragt und die Liste sortiert.
local sumCache
L:Listen("CHANGED", function() sumCache = nil end)
Kit:Listen("PRICES", function() sumCache = nil end)
function L:Refresh(quick)
	if not (ui.frame and ui.frame:IsShown()) then return end
	if quick and sumCache then
		ui.time:SetText(clock(self:Elapsed()))
		local ph = self:PerHour(self.s.money + sumCache)
		ui.gph:SetText(ph and money(ph) or "–")
		return
	end
	local items, sum, best = self:Summary()
	sumCache = sum
	ui.time:SetText(clock(self:Elapsed()))
	local ph = self:PerHour(self.s.money + sum)
	ui.gph:SetText(ph and money(ph) or "–")
	if quick then return end
	local st = STATE_TEXT[self:State()]
	ui.state:SetText(st[1])
	ui.dot:SetVertexColor(st[2][1], st[2][2], st[2][3], 1)
	ui.gold:SetText(money(self.s.money))
	ui.items:SetText(money(sum))
	if best then
		ui.best:SetText(money(best.each))
	else
		ui.best:SetText("–")
	end
	if not ui.reset.armed then ui.reset:SetText("Neu") end
	ui.go:SetText(self:State() == "run" and "Pause" or "Start")
	ui.stop:SetEnabled(self:State() ~= "stop")
	ui.listBtn.text:SetText(self.opt.list and ">" or "<")
	ui.side:SetShown(self.opt.list)
	ui.list:SetData(items)
	ui.empty:SetShown(#items == 0)
end

function L:Toggle(show)
	if not self.db then return end
	build()
	if show == nil then show = not ui.frame:IsShown() end
	ui.frame:SetShown(show)
	self:ApplyAlpha()
	self.opt.shown = show and true or false
	if show then self:Refresh() end
end

L:Listen("CHANGED", function() L:Refresh() end)
Kit:Listen("PRICES", function() L:Refresh() end)
-- Gegenstandsdaten kommen oft hundertfach pro Sekunde (AH, Taschen): höchstens zweimal pro Sekunde neu zeichnen
local infoSoon = false
L:On("GET_ITEM_INFO_RECEIVED", function()
	if infoSoon or not (ui.frame and ui.frame:IsShown()) then return end
	infoSoon = true
	C_Timer.After(0.5, function()
		infoSoon = false
		L.Call("Gegenstandsdaten", L.Refresh, L)
	end)
end)
L:On("PLAYER_LOGIN", function()
	if L.opt and L.opt.shown then L:Toggle(true) end
end)
