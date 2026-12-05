-- Kaboom Greed/Need Observer: Fenster mit der aktuellen Würfelrunde, blättern durch frühere Runden;
-- mehrere Gegenstände derselben Beute bekommen je ein Zusatzfenster untereinander.
-- Echter WoW-Fensterrahmen (W.GameFrame aus KaboomKit 0.14.0) mit dunklem Questlog-Grund und heller Spielschrift.
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomRolls) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local R = Kit.addons.KaboomRolls
local W = Kit.W
local C = W.C

local WIN_W, WIN_H, ROW_H = 300, 330, 18
-- Höhe fest für genau 5 Namen (seit 0.5.1), mehr Namen (Raid) mit Mausrad/Bildlaufleiste
local LIST_TOP, LIST_BOTTOM, ROWS = 20, 6, 5
local ui = {}
local cur = 1 -- angezeigte Runde (1 = neueste)

-- Helle Spielfarben auf dunklem Questlog-Grund (wie das Spiel selbst)
local function choiceColor(k) return R.CHOICES[k].color end
local function openText(t) return "|cff9d9d9d" .. t .. "|r" end
local function classColor(class)
	local c = class and (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
	if c and c.GenerateHexColor then return "|c" .. c:GenerateHexColor() end
	if c and c.colorStr then return "|c" .. c.colorStr end
	if c and c.r then return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
	return nil
end

---------------------------------------------------------------------------
-- Zeilen: Spieler, Wahl, Wurf
---------------------------------------------------------------------------
local function makeRow(list)
	local r = CreateFrame("Frame", nil, list)
	r.bg = r:CreateTexture(nil, "BACKGROUND")
	r.bg:SetAllPoints()
	r.bg:SetColorTexture(0, 0, 0, 0)
	r.roll = W.Label(r, "", "GameFontHighlight", "RIGHT")
	r.roll:SetPoint("RIGHT", -4, 0)
	r.roll:SetWidth(34)
	r.choice = W.Label(r, "", "GameFontHighlight", "LEFT")
	r.choice:SetPoint("RIGHT", r.roll, "LEFT", -6, 0)
	r.choice:SetWidth(84)
	r.name = W.Label(r, "", "GameFontHighlight", "LEFT")
	r.name:SetPoint("LEFT", 4, 0)
	r.name:SetPoint("RIGHT", r.choice, "LEFT", -6, 0)
	r.name:SetWordWrap(false)
	return r
end
local function fillRow(r, e)
	local nm = e.name or "?"
	local col = classColor(e.class)
	r.name:SetText((e.won and "|TInterface\\Buttons\\UI-GroupLoot-Coin-Up:14:14|t " or "") .. (col and (col .. nm .. "|r") or nm))
	local c = e.choice and R.CHOICES[e.choice]
	if c then
		r.choice:SetText("|c" .. choiceColor(e.choice) .. c.text .. "|r")
	else
		r.choice:SetText(openText("noch nicht"))
	end
	r.roll:SetText(e.roll and tostring(e.roll) or "")
	if e.won then r.bg:SetColorTexture(1, 0.82, 0, 0.16) else r.bg:SetColorTexture(0, 0, 0, 0) end
end

local function sorted(d)
	local out = {}
	for _, e in ipairs(d.list) do out[#out + 1] = e end
	table.sort(out, function(a, b)
		if (a.won and true or false) ~= (b.won and true or false) then return a.won and true or false end
		local oa = a.choice and R.CHOICES[a.choice].order or 9
		local ob = b.choice and R.CHOICES[b.choice].order or 9
		if oa ~= ob then return oa < ob end
		if (a.roll or 0) ~= (b.roll or 0) then return (a.roll or 0) > (b.roll or 0) end
		return (a.name or "") < (b.name or "")
	end)
	return out
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local function savePos(f)
	local p, _, _, x, y = f:GetPoint()
	R.db.window.point, R.db.window.x, R.db.window.y = p, x, y
end

local function iconButton(parent, tex, tip, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size or 18, size or 18)
	b:SetNormalTexture(tex)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	W.Tip(b, tip)
	return b
end

-- Ein Fenster (Panel). main = Hauptfenster mit Blättern und Zahnrad; sonst Zusatzfenster für weitere
-- Gegenstände derselben Beute, sauber untereinander am Hauptfenster.
local panels = {}   -- [1] = Hauptfenster, [2..] = Zusatzfenster
local group = {}    -- Runden, die zusammen gedroppt sind (neueste Beute), group[1] im Hauptfenster
local GROUP_SECS = 15 -- Runden, die so dicht nacheinander starten, gehören zusammen
local MAX_EXTRA = 4
R.UIPanels = panels -- für Tests

-- Transparenz und Ausblenden (seit 0.6.0)
-- Ausblenden nur, wenn sich das Fenster von selbst geöffnet hat (neue Beute), nicht beim Öffnen von Hand oder Blättern.
-- Sind alle gezeigten Runden fertig, läuft die Zeit (opt.fade); Maus über dem Fenster hält sie an. Dann 3 s ausblenden.
local FADE_OUT = 3
local fade = { auto = false } -- auto, doneAt (GetTime), out (Anteil 0–1 während des Ausblendens)
local function applyAlpha()
	local a = R.opt and R.opt.alpha or 1
	if fade.out then a = a * (1 - fade.out) end
	local sc = R.opt and R.opt.scale or 1
	for _, p in ipairs(panels) do
		p.frame:SetAlpha(a)
		if math.abs((p.frame:GetScale() or 1) - sc) > 0.001 then
			if p.main then R.ScaleMain(p.frame, sc) else p.frame:SetScale(sc) end
		end
	end
end

-- Größe ändern, ohne dass das Fenster wandert: die linke obere Ecke bleibt auf dem Bildschirm stehen (seit 0.7.1)
local SCALE_MIN, SCALE_MAX = 0.6, 1.3
function R.ScaleMain(f, sc)
	local es, ps = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
	local left, top = f:GetLeft(), f:GetTop()
	f:SetScale(sc)
	if not (left and top) then return end
	local ns = f:GetEffectiveScale()
	local x = left * es / ns
	local y = (top * es - (UIParent:GetTop() or 0) * ps) / ns
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
	savePos(f)
end
local function stopFade()
	fade.doneAt, fade.out = nil, nil
	applyAlpha()
end
local function allDone()
	local list = (#group > 0) and group or { panels[1] and panels[1].drop }
	if #list == 0 then return false end
	for _, d in ipairs(list) do if not (d and d.done) then return false end end
	return true
end
local function mouseOver()
	for _, p in ipairs(panels) do if p.frame:IsShown() and p.frame:IsMouseOver() then return true end end
	return false
end
local function fadeTick()
	local secs = R.opt.fade or 0
	if not fade.auto or secs <= 0 or not allDone() then
		if fade.doneAt then stopFade() end
		return
	end
	local now = GetTime()
	if mouseOver() then
		fade.doneAt = now
		if fade.out then fade.out = nil applyAlpha() end
		return
	end
	fade.doneAt = fade.doneAt or now
	local t = now - fade.doneAt - secs
	if t < 0 then return end
	if t >= FADE_OUT then
		fade.auto = false
		stopFade()
		R:Toggle(false)
		return
	end
	fade.out = t / FADE_OUT
	applyAlpha()
end
R.FadeTick = fadeTick -- für Tests

local function makePanel(k)
	local main = k == 1
	local s = R.db.window
	local f = W.GameFrame({
		name = main and "KaboomRollsFrame" or ("KaboomRollsFrame" .. k),
		title = main and "Kaboom Greed/Need Observer" or ("Kaboom Greed/Need Observer (" .. k .. ")"),
		icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
		w = WIN_W, h = WIN_H,
		onClose = function()
			if main then R:Toggle(false) return end
			panels[k].closed = panels[k].drop -- bleibt zu, bis eine neue Beute kommt
			panels[k].frame:Hide()
			R:Refresh()
		end,
	})
	local p = { k = k, main = main, frame = f }
	if main then
		f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 260, s.y or 80)
		f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos(self) end)
		W.Tip(f.close, "Schließen", "Öffnet sich bei der nächsten Beute ab grüner Qualität wieder. /wuerfel öffnet von Hand.")
	else
		-- Zusatzfenster hängen am Hauptfenster: Ziehen bewegt den ganzen Stapel
		f:SetClampedToScreen(false)
		f:SetScript("OnDragStart", function() local m = panels[1].frame m:StartMoving() end)
		f:SetScript("OnDragStop", function() local m = panels[1].frame m:StopMovingOrSizing() savePos(m) end)
		W.Tip(f.close, "Schließen", "Schließt nur dieses Zusatzfenster.")
	end
	local inset = f.inset
	-- Kopf kompakter (seit 0.7.1): dunkler Grund rückt bis knapp unter das Porträt hoch
	local insetTop = 62
	if f.kitReal then
		insetTop = 54
		inset:ClearAllPoints()
		inset:SetPoint("TOPLEFT", 8, -insetTop)
		inset:SetPoint("BOTTOMRIGHT", -8, 8)
	end

	-- Gegenstand: in der Kopfzeile rechts neben dem Porträt
	local item = CreateFrame("Button", nil, f)
	if f.kitReal then
		item:SetPoint("TOPLEFT", 62, -25)
		item:SetPoint("BOTTOMRIGHT", inset, "TOPRIGHT", -4, 2)
	else
		item:SetPoint("TOPLEFT", inset, "TOPLEFT", 6, -4)
		item:SetPoint("RIGHT", inset, "RIGHT", -4, 0)
		item:SetHeight(32)
	end
	p.icon = item:CreateTexture(nil, "ARTWORK")
	p.icon:SetSize(f.kitReal and 24 or 30, f.kitReal and 24 or 30)
	p.icon:SetPoint("LEFT")
	p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	p.item = W.Label(item, "", "GameFontNormal")
	p.item:SetPoint("TOPLEFT", p.icon, "TOPRIGHT", 6, 1)
	p.item:SetPoint("RIGHT")
	p.item:SetWordWrap(false)
	p.status = W.Label(item, "", "GameFontHighlightSmall")
	p.status:SetPoint("BOTTOMLEFT", p.icon, "BOTTOMRIGHT", 6, -1)
	p.status:SetPoint("RIGHT")
	p.status:SetWordWrap(false)
	item:SetScript("OnEnter", function(self)
		local d = p.drop
		if not (d and d.link) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(d.link)
		GameTooltip:Show()
	end)
	item:SetScript("OnLeave", function() GameTooltip:Hide() end)
	p.itemBtn = item

	-- Obere Zeile im Inneren: Zusammenfassung links, (nur Hauptfenster) Blättern und Zahnrad rechts
	local top = f.kitReal and -4 or -40
	local right
	if main then
		local gear = iconButton(inset, "Interface\\Buttons\\UI-OptionsButton", "Einstellungen", 16)
		gear:SetPoint("TOPRIGHT", -6, top)
		gear:SetScript("OnClick", function(self) R:Menu(self) end)
		local nxt = iconButton(inset, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", "Ältere Runde", 22)
		nxt:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down")
		nxt:SetPoint("RIGHT", gear, "LEFT", -6, 0)
		nxt:SetScript("OnClick", function() fade.auto = false stopFade() cur = math.min(#R:Drops(), cur + 1) R:Refresh() end)
		p.pos = W.Label(inset, "", "GameFontHighlightSmall", "CENTER")
		p.pos:SetPoint("RIGHT", nxt, "LEFT", -2, 0)
		local prv = iconButton(inset, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", "Neuere Runde", 22)
		prv:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
		prv:SetPoint("RIGHT", p.pos, "LEFT", -2, 0)
		prv:SetScript("OnClick", function() fade.auto = false stopFade() cur = math.max(1, cur - 1) R:Refresh() end)
		p.prv, p.nxt = prv, nxt
		right = prv
		p.empty = W.Label(inset, "Noch keine Würfelrunde. Das Fenster öffnet sich, sobald in der Gruppe grüne oder bessere Beute zum Würfeln kommt.", "GameFontHighlight")
		p.empty:SetPoint("TOPLEFT", 10, -12)
		p.empty:SetPoint("RIGHT", -10, 0)
		p.empty:SetWordWrap(true)
	end

	p.sum = W.Label(inset, "", "GameFontHighlightSmall")
	p.sum:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, top - 2)
	if right then p.sum:SetPoint("RIGHT", right, "LEFT", -6, 0) else p.sum:SetPoint("RIGHT", inset, "RIGHT", -8, 0) end
	p.sum:SetWordWrap(false)

	local list = W.List(inset, ROW_H, makeRow, fillRow)
	list:SetPoint("TOPLEFT", 4, top - LIST_TOP)
	list:SetPoint("BOTTOMRIGHT", -4, LIST_BOTTOM)
	-- Abstand vom Fensterrand bis zur ersten Namenszeile und unter der letzten
	p.chrome = (f.kitReal and insetTop or 28) + 8 + (-top) + LIST_TOP + LIST_BOTTOM + 1 -- +1: Rundung bei UI-Skalierung
	p.list = list

	if main then
		-- Griff unten rechts verkleinert/vergrößert das ganze Fenster (Skalierung wie im Zahnrad, seit 0.7.1);
		-- die Höhe bleibt immer bei 5 Namen
		local grip = W.SizeGrip(f, 100, 100, 2000, 2000)
		f:SetResizable(false)
		grip:SetScript("OnMouseDown", function()
			local cx = GetCursorPosition()
			grip.drag = { x = cx, w = f:GetWidth() * f:GetEffectiveScale(), sc = f:GetScale() }
			grip:SetScript("OnUpdate", function()
				local d = grip.drag
				if not d then return end
				local nx = GetCursorPosition()
				local sc = d.sc * (d.w + (nx - d.x)) / d.w
				sc = math.max(SCALE_MIN, math.min(SCALE_MAX, sc))
				sc = math.floor(sc * 100 + 0.5) / 100
				if math.abs(sc - f:GetScale()) >= 0.01 then
					R.opt.scale = sc
					applyAlpha()
				end
			end)
		end)
		grip:SetScript("OnMouseUp", function()
			grip.drag = nil
			grip:SetScript("OnUpdate", nil)
			savePos(f)
			R:Refresh()
		end)
		W.Tip(grip, "Größe", "Ziehen macht das ganze Fenster kleiner oder größer (60 bis 130 %). Auch im Zahnrad-Menü.")
	end

	-- Restzeit jede Sekunde
	local acc = 0
	f:SetScript("OnUpdate", R.SafeUpdate("Fenster", function(_, e)
		if main and fade.auto then fadeTick() end
		acc = acc + e
		if acc < 1 then return end
		acc = 0
		if p.drop and not p.drop.done then R:Refresh() end
	end))
	panels[k] = p
	applyAlpha()
	return p
end

local function build()
	if panels[1] then return end
	if not W.GameFrame then R.Print("Bitte Kaboom Kit aktualisieren (mindestens 0.14.0).") return end
	W.ApplyStyle()
	ui.frame = makePanel(1).frame
end

local QUALITY_NAMES = { [2] = "Grün", [3] = "Blau", [4] = "Lila" }
function R:Menu(anchor)
	local entries = {}
	for q = 2, 4 do
		entries[#entries + 1] = {
			text = "Von selbst öffnen ab " .. QUALITY_NAMES[q],
			checked = (self.opt.minQuality or 2) == q,
			onClick = function() self.opt.minQuality = q end,
		}
	end
	entries[#entries + 1] = { text = "Transparenz", disabled = true }
	for _, a in ipairs({ 1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4 }) do
		entries[#entries + 1] = {
			text = a == 1 and "   Deckend (100 %)" or string.format("   Durchsichtig %d %%", (1 - a) * 100 + 0.5),
			checked = math.abs((self.opt.alpha or 1) - a) < 0.01,
			onClick = function() self.opt.alpha = a applyAlpha() end,
		}
	end
	entries[#entries + 1] = { text = "Größe", disabled = true }
	for _, sc in ipairs({ 1.1, 1, 0.9, 0.8, 0.7, 0.6 }) do
		entries[#entries + 1] = {
			text = string.format("   %d %%", sc * 100 + 0.5) .. (sc == 0.9 and " (Standard)" or ""),
			checked = math.abs((self.opt.scale or 1) - sc) < 0.01,
			onClick = function() self.opt.scale = sc applyAlpha() self:Refresh() end,
		}
	end
	entries[#entries + 1] = { text = "Ausblenden, wenn alle Würfe fertig sind", disabled = true }
	for _, sec in ipairs({ 15, 30, 60, 90, 120, 0 }) do
		entries[#entries + 1] = {
			text = sec == 0 and "   Nie (nur von Hand schließen)" or (sec < 60 and ("   nach " .. sec .. " Sekunden")
				or (sec == 60 and "   nach 1 Minute" or (sec == 90 and "   nach 1½ Minuten" or "   nach 2 Minuten"))),
			checked = (self.opt.fade or 0) == sec,
			onClick = function() self.opt.fade = sec stopFade() end,
		}
	end
	entries[#entries + 1] = {
		text = "Knopf an der Minikarte",
		checked = self.opt.button and true or false,
		onClick = function() self:SetButton(not self.opt.button) end,
	}
	entries[#entries + 1] = {
		text = "Testwurf (5 erfundene Spieler)",
		onClick = function() R.Call("Testwurf", R.Test, R) end,
	}
	entries[#entries + 1] = {
		text = "Testwurf mit 3 Gegenständen",
		onClick = function() R.Call("Testwurf", R.Test, R, 3) end,
	}
	entries[#entries + 1] = {
		text = "Alle Runden löschen",
		onClick = function() wipe(self.db.drops) wipe(group) cur = 1 self:Fire("CHANGED") end,
	}
	W.Menu(anchor, entries)
end

local function fillPanel(p, d)
	p.drop = d
	p.itemBtn:SetShown(d ~= nil)
	p.sum:SetShown(d ~= nil)
	p.list:SetShown(d ~= nil)
	if p.empty then p.empty:SetShown(d == nil) end
	if not d then return end
	p.icon:SetTexture(d.icon or W.QUESTION)
	local q = d.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
	local nm = d.name or (d.link and d.link:match("%[(.-)%]")) or "?"
	p.item:SetText(((d.count or 1) > 1 and (d.count .. "× ") or "") .. (q and q.hex or "") .. nm .. (q and "|r" or ""))
	local st
	if d.winner then
		local w
		for _, e in ipairs(d.list) do if e.won then w = e break end end
		local c = w and w.choice and R.CHOICES[w.choice]
		st = "Gewonnen: " .. d.winner .. (c and (" (" .. c.text .. (w.roll and (" " .. w.roll) or "") .. ")") or "")
	elseif d.allPassed then
		st = "Alle haben gepasst."
	elseif d.done then
		st = "Beendet · " .. date("%H:%M", d.at)
	elseif d.ends and d.ends > time() then
		local left = d.ends - time()
		st = string.format("Läuft noch %d:%02d", math.floor(left / 60), left % 60)
	else
		st = "Wartet auf das Ergebnis …"
	end
	p.status:SetText(st)
	local s = R:Summary(d)
	local parts = {}
	for _, k in ipairs({ "need", "greed", "tmog", "de", "pass" }) do
		if s[k] > 0 then parts[#parts + 1] = "|c" .. choiceColor(k) .. R.CHOICES[k].text .. " " .. s[k] .. "|r" end
	end
	if s.open > 0 then parts[#parts + 1] = openText("noch nicht " .. s.open) end
	p.sum:SetText(table.concat(parts, "  ·  "))
	local rows = sorted(d)
	p.list:SetData(rows)
end

-- Fensterhöhe an den Inhalt anpassen; beim Ziehen am Griff bleibt die Höhe fest
local function fit(p)
	local f = p.frame
	local h = p.chrome + ROWS * ROW_H
	if math.abs((f:GetHeight() or 0) - h) > 0.5 then f:SetHeight(h) end
	if p.main then
		if f.SetResizeBounds then f:SetResizeBounds(240, h, 600, h)
		elseif f.SetMinResize then f:SetMinResize(240, h) if f.SetMaxResize then f:SetMaxResize(600, h) end end
	end
end

-- Zusatzfenster untereinander am Hauptfenster; passt es unten nicht mehr hin, nach oben stapeln
local function layoutExtras()
	local main = panels[1].frame
	local need = 0
	for k = 2, #panels do if panels[k].frame:IsShown() then need = need + panels[k].frame:GetHeight() + 4 end end
	local below = (main:GetBottom() or 0) > need + 4
	local prev = main
	for k = 2, #panels do
		local f = panels[k].frame
		if f:IsShown() then
			f:SetWidth(main:GetWidth())
			f:ClearAllPoints()
			if below then f:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -4)
			else f:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", 0, 4) end
			prev = f
		end
	end
end

function R:Refresh()
	local main = panels[1]
	if not (main and main.frame:IsShown()) then
		for k = 2, #panels do panels[k].frame:Hide() end
		return
	end
	local drops = self:Drops()
	if cur > #drops then cur = math.max(1, #drops) end
	local d = drops[cur]
	main.pos:SetText(#drops > 0 and (cur .. "/" .. #drops) or "")
	main.prv:SetShown(cur > 1)
	main.nxt:SetShown(cur < #drops)
	fillPanel(main, d)
	fit(main)
	-- Zusatzfenster nur, solange das Hauptfenster die erste Runde der Gruppe zeigt
	local showExtras = d ~= nil and d == group[1]
	for k = 2, math.max(#panels, #group) do
		local g = showExtras and group[k]
		local p = panels[k]
		if g and not (p and p.closed == g) then
			p = p or makePanel(k)
			if not p.frame:IsShown() then p.frame:Show() end
			fillPanel(p, g)
			fit(p)
		elseif p then
			p.frame:Hide()
		end
	end
	layoutExtras()
end

function R:Toggle(show)
	if not self.db then return end
	build()
	if not ui.frame then return end
	if show == nil then show = not ui.frame:IsShown() end
	fade.auto = false -- von Hand geöffnet/geschlossen: nicht von selbst ausblenden
	stopFade()
	ui.frame:SetShown(show)
	self:Refresh()
end

local function indexOf(d)
	for i, x in ipairs(R:Drops()) do if x == d then return i end end
end

R:Listen("TESTGROUP", function() wipe(group) end)

-- Neue Runde: Fenster auf. Mehrere Gegenstände derselben Beute bekommen je ein eigenes Fenster
-- untereinander; das Hauptfenster zeigt den ersten.
function R:Show(d)
	if not self.db then return end
	local g1 = group[1]
	if d and g1 and g1 ~= d and indexOf(g1) and math.abs((d.at or 0) - (g1.at or 0)) <= GROUP_SECS
		and #group < MAX_EXTRA + 1 and (d.test and true or false) == (g1.test and true or false) then
		local known
		for _, x in ipairs(group) do if x == d then known = true end end
		if not known then group[#group + 1] = d end
	else
		wipe(group)
		if d then group[1] = d end
	end
	cur = group[1] and indexOf(group[1]) or 1
	self:Toggle(true)
	fade.auto = true -- von selbst geöffnet: darf nach dem Würfeln wieder verschwinden
end

R:Listen("NEWDROP", function() if cur > 1 then cur = cur + 1 end end)
R:Listen("CHANGED", function() R:Refresh() end)
