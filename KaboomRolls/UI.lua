-- Kaboom Greed/Need Observer: Fenster mit der aktuellen Würfelrunde, blättern durch frühere Runden.
-- Echter WoW-Fensterrahmen (W.GameFrame aus KaboomKit 0.14.0) mit dunklem Questlog-Grund und heller Spielschrift.
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomRolls) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local R = Kit.addons.KaboomRolls
local W = Kit.W
local C = W.C

local WIN_W, WIN_H, ROW_H = 330, 330, 20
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

local function build()
	if ui.frame then return end
	if not W.GameFrame then R.Print("Bitte Kaboom Kit aktualisieren (mindestens 0.14.0).") return end
	W.ApplyStyle()
	local s = R.db.window
	local f = W.GameFrame({
		name = "KaboomRollsFrame", title = "Kaboom Greed/Need Observer",
		icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
		w = s.w or WIN_W, h = s.h or WIN_H,
		onClose = function() R:Toggle(false) end,
	})
	f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 260, s.y or 80)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos(self) end)
	W.Tip(f.close, "Schließen", "Öffnet sich bei der nächsten Beute ab grüner Qualität wieder. /wuerfel öffnet von Hand.")
	ui.frame = f
	local inset = f.inset

	-- Gegenstand: in der Kopfzeile rechts neben dem Porträt
	local item = CreateFrame("Button", nil, f)
	if f.kitReal then
		item:SetPoint("TOPLEFT", 62, -26)
		item:SetPoint("BOTTOMRIGHT", inset, "TOPRIGHT", -4, 3)
	else
		item:SetPoint("TOPLEFT", inset, "TOPLEFT", 6, -4)
		item:SetPoint("RIGHT", inset, "RIGHT", -4, 0)
		item:SetHeight(32)
	end
	ui.icon = item:CreateTexture(nil, "ARTWORK")
	ui.icon:SetSize(30, 30)
	ui.icon:SetPoint("LEFT")
	ui.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	ui.item = W.Label(item, "", "GameFontNormal")
	ui.item:SetPoint("TOPLEFT", ui.icon, "TOPRIGHT", 6, -1)
	ui.item:SetPoint("RIGHT")
	ui.item:SetWordWrap(false)
	ui.status = W.Label(item, "", "GameFontHighlightSmall")
	ui.status:SetPoint("BOTTOMLEFT", ui.icon, "BOTTOMRIGHT", 6, 1)
	ui.status:SetPoint("RIGHT")
	ui.status:SetWordWrap(false)
	item:SetScript("OnEnter", function(self)
		local d = R:Drops()[cur]
		if not (d and d.link) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(d.link)
		GameTooltip:Show()
	end)
	item:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ui.itemBtn = item

	-- Obere Zeile im Inneren: Zusammenfassung links, Blättern und Zahnrad rechts
	local top = f.kitReal and -6 or -40
	local gear = iconButton(inset, "Interface\\Buttons\\UI-OptionsButton", "Einstellungen", 16)
	gear:SetPoint("TOPRIGHT", -6, top)
	gear:SetScript("OnClick", function(self) R:Menu(self) end)
	local nxt = iconButton(inset, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", "Ältere Runde", 22)
	nxt:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down")
	nxt:SetPoint("RIGHT", gear, "LEFT", -6, 0)
	nxt:SetScript("OnClick", function() cur = math.min(#R:Drops(), cur + 1) R:Refresh() end)
	ui.pos = W.Label(inset, "", "GameFontHighlightSmall", "CENTER")
	ui.pos:SetPoint("RIGHT", nxt, "LEFT", -2, 0)
	local prv = iconButton(inset, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", "Neuere Runde", 22)
	prv:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
	prv:SetPoint("RIGHT", ui.pos, "LEFT", -2, 0)
	prv:SetScript("OnClick", function() cur = math.max(1, cur - 1) R:Refresh() end)
	ui.prv, ui.nxt = prv, nxt

	ui.sum = W.Label(inset, "", "GameFontHighlightSmall")
	ui.sum:SetPoint("LEFT", inset, "LEFT", 8, 0)
	ui.sum:SetPoint("TOP", gear, "TOP", 0, -2)
	ui.sum:SetPoint("RIGHT", prv, "LEFT", -6, 0)
	ui.sum:SetWordWrap(false)

	ui.empty = W.Label(inset, "Noch keine Würfelrunde. Das Fenster öffnet sich, sobald in der Gruppe grüne oder bessere Beute zum Würfeln kommt.", "GameFontHighlight")
	ui.empty:SetPoint("TOPLEFT", 10, -12)
	ui.empty:SetPoint("RIGHT", -10, 0)
	ui.empty:SetWordWrap(true)

	local list = W.List(inset, ROW_H, makeRow, fillRow)
	list:SetPoint("TOPLEFT", 4, top - 22)
	list:SetPoint("BOTTOMRIGHT", -4, 14)
	ui.list = list

	W.SizeGrip(f, 260, 220, 600, 700, function(_, w, h)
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
	ui.item:SetText(((d.count or 1) > 1 and (d.count .. "× ") or "") .. (q and q.hex or "") .. nm .. (q and "|r" or ""))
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
	for _, k in ipairs({ "need", "greed", "tmog", "de", "pass" }) do
		if s[k] > 0 then parts[#parts + 1] = "|c" .. choiceColor(k) .. R.CHOICES[k].text .. " " .. s[k] .. "|r" end
	end
	if s.open > 0 then parts[#parts + 1] = openText("noch nicht " .. s.open) end
	ui.sum:SetText(table.concat(parts, "  ·  "))
	ui.list:SetData(sorted(d))
end

function R:Toggle(show)
	if not self.db then return end
	build()
	if not ui.frame then return end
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
