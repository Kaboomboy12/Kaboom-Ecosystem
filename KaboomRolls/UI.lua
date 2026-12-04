-- Kaboom Greed/Need Observer: Fenster mit der aktuellen Würfelrunde, blättern durch frühere Runden.
-- Bausteine aus KaboomKit: Klassisch = Pergament, Modern = flach und dunkel (W.Paper schaltet selbst um).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomRolls) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local R = Kit.addons.KaboomRolls
local W = Kit.W
local C = W.C

local WIN_W, WIN_H, ROW_H = 300, 280, 18
local ui = {}
local cur = 1 -- angezeigte Runde (1 = neueste)

local function modern() return W.PaperModern and W.PaperModern() end

-- Klassisch (Pergament): kräftige dunkle Tinte statt heller Spielfarben, sonst kaum lesbar
local INK_CHOICE = { need = "ff8a1408", greed = "ff245a10", de = "ff55207f", pass = "ff4a4038" }
local INK_QUALITY = { [2] = "ff1a6a0e", [3] = "ff0a3f8c", [4] = "ff5c1890", [5] = "ff8a4a00" }
local function choiceColor(k)
	if not modern() and INK_CHOICE[k] then return INK_CHOICE[k] end
	return R.CHOICES[k].color
end
local function openText(t) return (modern() and "|cff9d9d9d" or "|cff6a5a48") .. t .. "|r" end
local function classRGB(class)
	local c = class and (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
	if c and c.r then return c.r, c.g, c.b end
end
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
	r.roll = W.Label(r, "", "GameFontHighlightSmall", "RIGHT")
	r.roll:SetPoint("RIGHT", -4, 0)
	r.roll:SetWidth(34)
	r.choice = W.Label(r, "", "GameFontHighlightSmall", "LEFT")
	r.choice:SetPoint("RIGHT", r.roll, "LEFT", -6, 0)
	r.choice:SetWidth(80)
	-- Klassenfarbe als kleiner Punkt, der Name selbst in Tinte (klassisch) bzw. Klassenfarbe (modern)
	r.dot = r:CreateTexture(nil, "ARTWORK")
	r.dot:SetSize(7, 7)
	r.dot:SetPoint("LEFT", 4, 0)
	r.dot:SetTexture(W.DOT_TEX or "Interface\\Buttons\\WHITE8x8")
	r.name = W.Label(r, "", "GameFontHighlightSmall", "LEFT")
	r.name:SetPoint("LEFT", r.dot, "RIGHT", 5, 0)
	r.name:SetPoint("RIGHT", r.choice, "LEFT", -6, 0)
	r.name:SetWordWrap(false)
	if not modern() then W.Ink(r.name, C.ink) W.Ink(r.roll, C.ink) end
	return r
end
local function fillRow(r, e)
	local nm = e.name or "?"
	local cr, cg, cb = classRGB(e.class)
	r.dot:SetShown(cr ~= nil)
	if cr then r.dot:SetVertexColor(cr, cg, cb, 1) end
	local col = modern() and classColor(e.class) or nil
	r.name:SetText((e.won and "|TInterface\\Buttons\\UI-GroupLoot-Coin-Up:14:14|t " or "") .. (col and (col .. nm .. "|r") or nm))
	local c = e.choice and R.CHOICES[e.choice]
	if c then
		r.choice:SetText("|c" .. choiceColor(e.choice) .. c.text .. "|r")
	else
		r.choice:SetText(openText("noch nicht"))
	end
	r.roll:SetText(e.roll and tostring(e.roll) or "")
	if e.won then
		if modern() then r.bg:SetColorTexture(0.9, 0.75, 0.2, 0.14) else r.bg:SetColorTexture(0.75, 0.5, 0.05, 0.28) end
	else
		r.bg:SetColorTexture(0, 0, 0, 0)
	end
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

local function build()
	if ui.frame then return end
	W.ApplyStyle()
	local s = R.db.window
	local f = CreateFrame("Frame", "KaboomRollsFrame", UIParent)
	f:SetSize(s.w or WIN_W, s.h or WIN_H)
	f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 260, s.y or 80)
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
	local title = W.PaperText(main, "Greed/Need Observer", true)
	title:SetFontObject(W.F("GameFontNormalSmall"))
	W.Ink(title, modern() and C.inkSoft or C.inkTitle)
	title:SetPoint("TOPLEFT", 12, -12)
	local close = W.CloseButton(main, function() R:Toggle(false) end)
	if modern() then close:SetPoint("TOPRIGHT", -6, -6) else close:SetPoint("TOPRIGHT", 2, 2) end
	W.Tip(close, "Schließen", "Öffnet sich bei der nächsten Beute ab grüner Qualität wieder. /wuerfel öffnet von Hand.")
	local gear = W.PaperTextButton(main, "", "Einstellungen")
	local gi = gear:CreateTexture(nil, "ARTWORK")
	gi:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	gi:SetSize(14, 14)
	gi:SetPoint("CENTER")
	gear:SetPoint("RIGHT", close, "LEFT", modern() and -4 or 2, 0)
	gear:SetScript("OnClick", function(self) R:Menu(self) end)

	-- Blättern zwischen den Runden
	local nxt = W.PaperTextButton(main, ">", "Ältere Runde")
	nxt:SetPoint("RIGHT", gear, "LEFT", -6, 0)
	nxt:SetScript("OnClick", function() cur = math.min(#R:Drops(), cur + 1) R:Refresh() end)
	ui.pos = W.PaperText(main, "")
	ui.pos:SetFontObject(W.F("GameFontHighlightSmall"))
	W.Ink(ui.pos, modern() and C.inkSoft or C.ink)
	ui.pos:SetPoint("RIGHT", nxt, "LEFT", -4, 0)
	local prv = W.PaperTextButton(main, "<", "Neuere Runde")
	prv:SetPoint("RIGHT", ui.pos, "LEFT", -4, 0)
	prv:SetScript("OnClick", function() cur = math.max(1, cur - 1) R:Refresh() end)
	ui.prv, ui.nxt = prv, nxt

	-- Gegenstand
	local item = CreateFrame("Button", nil, main)
	item:SetPoint("TOPLEFT", 12, -32)
	item:SetPoint("RIGHT", -12, 0)
	item:SetHeight(30)
	ui.icon = item:CreateTexture(nil, "ARTWORK")
	ui.icon:SetSize(28, 28)
	ui.icon:SetPoint("LEFT")
	ui.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	ui.item = W.Label(item, "", "GameFontNormal")
	ui.item:SetPoint("TOPLEFT", ui.icon, "TOPRIGHT", 6, 0)
	ui.item:SetPoint("RIGHT")
	ui.item:SetWordWrap(false)
	ui.status = W.Label(item, "", "GameFontHighlightSmall")
	ui.status:SetPoint("BOTTOMLEFT", ui.icon, "BOTTOMRIGHT", 6, 0)
	ui.status:SetPoint("RIGHT")
	ui.status:SetWordWrap(false)
	if not modern() then W.Ink(ui.status, C.ink) end
	item:SetScript("OnEnter", function(self)
		local d = R:Drops()[cur]
		if not (d and d.link) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(d.link)
		GameTooltip:Show()
	end)
	item:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ui.itemBtn = item

	ui.sum = W.Label(main, "", "GameFontHighlightSmall")
	ui.sum:SetPoint("TOPLEFT", 12, -68)
	ui.sum:SetPoint("RIGHT", -12, 0)
	ui.sum:SetWordWrap(false)
	if not modern() then W.Ink(ui.sum, C.ink) end

	ui.empty = W.PaperText(main, "Noch keine Würfelrunde. Das Fenster öffnet sich, sobald in der Gruppe grüne oder bessere Beute zum Würfeln kommt.", true)
	ui.empty:SetPoint("TOPLEFT", 12, -40)
	ui.empty:SetPoint("RIGHT", -12, 0)

	local list = W.List(main, ROW_H, makeRow, fillRow)
	list:SetPoint("TOPLEFT", 8, -86)
	list:SetPoint("BOTTOMRIGHT", -8, 16)
	ui.list = list

	W.SizeGrip(f, 240, 180, 600, 700, function(_, w, h)
		R.db.window.w, R.db.window.h = math.floor(w + 0.5), math.floor(h + 0.5)
		savePos(f)
	end)

	-- Restzeit jede Sekunde
	local acc = 0
	f:SetScript("OnUpdate", R.SafeUpdate("Fenster", function(_, e)
		acc = acc + e
		if acc < 1 then return end
		acc = 0
		local d = R:Drops()[cur]
		if d and not d.done then R:Refresh() end
	end))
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
		text = "Alle Runden löschen",
		onClick = function() wipe(self.db.drops) cur = 1 self:Fire("CHANGED") end,
	}
	W.Menu(anchor, entries)
end

function R:Refresh()
	if not (ui.frame and ui.frame:IsShown()) then return end
	local drops = self:Drops()
	if cur > #drops then cur = math.max(1, #drops) end
	local d = drops[cur]
	ui.pos:SetText(#drops > 0 and (cur .. "/" .. #drops) or "")
	ui.prv:SetShown(cur > 1)
	ui.nxt:SetShown(cur < #drops)
	ui.empty:SetShown(d == nil)
	ui.itemBtn:SetShown(d ~= nil)
	ui.sum:SetShown(d ~= nil)
	ui.list:SetShown(d ~= nil)
	if not d then return end
	ui.icon:SetTexture(d.icon or W.QUESTION)
	local q = d.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
	local nm = d.name or (d.link and d.link:match("%[(.-)%]")) or "?"
	ui.item:SetText(((d.count or 1) > 1 and (d.count .. "× ") or "") .. (q and (modern() and q.hex or ("|c" .. (INK_QUALITY[d.quality] or "ff2a1a0a"))) or "") .. nm .. (q and "|r" or ""))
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
	ui.status:SetText(st)
	local s = self:Summary(d)
	local parts = {}
	for _, k in ipairs({ "need", "greed", "de", "pass" }) do
		if s[k] > 0 then parts[#parts + 1] = "|c" .. choiceColor(k) .. R.CHOICES[k].text .. " " .. s[k] .. "|r" end
	end
	if s.open > 0 then parts[#parts + 1] = openText("noch nicht " .. s.open) end
	ui.sum:SetText(table.concat(parts, "  ·  "))
	ui.list:SetData(sorted(d))
end

function R:Toggle(show)
	if not self.db then return end
	build()
	if show == nil then show = not ui.frame:IsShown() end
	ui.frame:SetShown(show)
	if show then self:Refresh() end
end
-- Neue Runde: Fenster auf und die neue Runde zeigen (schließen nur von Hand)
function R:Show(d)
	if not self.db then return end
	cur = 1
	self:Toggle(true)
end

R:Listen("NEWDROP", function() if cur > 1 then cur = cur + 1 end end)
R:Listen("CHANGED", function() R:Refresh() end)
