-- Kaboom Abenteurerrucksack: Fenster im echten WoW-Rahmen (W.GameFrame), zwei Seiten:
-- „Packliste“ (Liste mit Plus/Minus, Taschen/Bank/Fehlt, Knopf „Aus der Bank holen“) und
-- „Einkaufen“ (am AH: was fehlt bzw. die Zutaten, Preise, Kauf-Knopf mit einem Klick pro Kauf).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomBackpack) then return end
local B = Kit.addons.KaboomBackpack
local W = Kit.W

local WIN_W, WIN_H, ROW_H = 580, 500, 24
local ui = { page = "pack" }

local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local GREY, RED, GREEN, YELLOW, BLUE = "|cff9d9d9d", "|cffff5040", "|cff40e040", "|cffffd100", "|cff80c0ff"

local function money(c) return Kit.MoneyColored(math.floor((c or 0) + 0.5)) end
local function shortName(id, max)
	local n = Kit.ItemName(id) or ("item:" .. id)
	max = max or 22
	if #n > max then n = n:sub(1, max - 1) .. "…" end
	return n
end
local function iconButton(parent, tex, tip, size)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size or 18, size or 18)
	b:SetNormalTexture(tex)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	W.Tip(b, tip)
	return b
end
local function label(parent, text, font, justify)
	local l = W.Label(parent, text, font or "GameFontHighlightSmall", justify)
	l:SetWordWrap(false)
	return l
end

---------------------------------------------------------------------------
-- Namen eingeben (neue Liste, umbenennen) und Löschen bestätigen
---------------------------------------------------------------------------
-- Kein StaticPopup mehr (seit 0.5.1): „StaticPopupDialogs = …“ hat die globale Tabelle des Spiels
-- verunreinigt (Taint) und so geschützte Blizzard-Fenster gesperrt. Löschen wird jetzt im Menü bestätigt.
---------------------------------------------------------------------------
-- Menüs
---------------------------------------------------------------------------
-- Namensfeld oben links zeigen: mode "new" oder "rename"
function B:AskListName(mode)
	local e = ui.nameEdit
	if not e then return end
	e.mode = mode
	e:SetText(mode == "rename" and self:List().name or "")
	e:Show()
	e:SetFocus()
	e:HighlightText()
	e.mode = mode -- SetFocus kann OnEditFocusLost anderer Felder auslösen
end

function B:ListMenu(anchor)
	local entries = {}
	for i, l in ipairs(self:Lists()) do
		entries[#entries + 1] = {
			text = l.name .. GREY .. "  (" .. #l.items .. ")|r",
			checked = i == self.db.cur,
			onClick = function() self:SelectList(i) end,
		}
	end
	entries[#entries + 1] = { text = YELLOW .. "+ Neue Liste|r", onClick = function() B:AskListName("new") end }
	entries[#entries + 1] = { text = "Diese Liste umbenennen", onClick = function() B:AskListName("rename") end }
	entries[#entries + 1] = { text = "Rucksack-Motiv wählen  >", onClick = function() C_Timer.After(0, function() B:BagMenu(anchor) end) end }
	entries[#entries + 1] = { text = "Diese Liste kopieren", onClick = function() B:CopyList() end }
	if #(self.db.trash or {}) > 0 then
		entries[#entries + 1] = { text = "Gelöschte zurückholen  >", onClick = function() C_Timer.After(0, function() B:TrashMenu(anchor) end) end }
	end
	if self.db.snapshot then
		entries[#entries + 1] = { text = "Stand vom letzten Einloggen zurückholen", onClick = function() B:RestoreSnapshot() end }
	end
	entries[#entries + 1] = { text = "Exportieren (Text zum Weitergeben)", onClick = function() B:Share("export") end }
	entries[#entries + 1] = { text = "Importieren (Vorgabe einfügen)", onClick = function() B:Share("import") end }
	entries[#entries + 1] = { text = RED .. "Diese Liste löschen …|r", onClick = function()
		local i, name = B.db.cur, B:List().name
		C_Timer.After(0, function()
			W.Menu(anchor, {
				{ text = YELLOW .. "„" .. name .. "“ wirklich löschen?|r", disabled = true },
				{ text = RED .. "Ja, löschen|r", onClick = function() B:DeleteList(i) end },
				{ text = "Nein", onClick = function() end },
			})
		end)
	end }
	W.Menu(anchor, entries)
end

function B:BagMenu(anchor)
	local cur = self:ListBag()
	local entries = {}
	for k, b in ipairs(self.BAGS) do
		entries[#entries + 1] = {
			text = "|T" .. self:BagIcon(k) .. ":18:18|t " .. (Kit.ItemName(b.id) or b.name),
			checked = k == cur,
			onClick = function() B:SetListBag(nil, k) end,
		}
	end
	W.Menu(anchor, entries)
end

local function categoryMenu(anchor, cat)
	W.Menu(anchor, function()
		local entries = { {
			text = YELLOW .. "Alle aus „" .. cat.name .. "“ hinzufügen|r",
			onClick = function() for _, id in ipairs(cat.items) do if not B:Entry(id) then B:Add(id) end end end,
		} }
		for _, id in ipairs(cat.items) do
			local icon = Kit.ItemIcon(id)
			entries[#entries + 1] = {
				text = (icon and ("|T" .. icon .. ":16:16|t ") or "") .. Kit.ColoredName(id),
				checked = B:Entry(id) ~= nil,
				keepOpen = true,
				onClick = function() if B:Entry(id) then B:Remove(id) else B:Add(id) end end,
			}
		end
		return entries
	end)
end
function B:SuggestMenu(anchor)
	for _, cat in ipairs(self.CATALOG) do for _, id in ipairs(cat.items) do Kit.RequestItem(id) end end
	local entries = {}
	for _, cat in ipairs(self.CATALOG) do
		local n = 0
		for _, id in ipairs(cat.items) do if self:Entry(id) then n = n + 1 end end
		entries[#entries + 1] = {
			text = cat.name .. (n > 0 and (GREY .. "  (" .. n .. " auf der Liste)|r") or "") .. "  >",
			onClick = function() C_Timer.After(0, function() categoryMenu(anchor, cat) end) end,
		}
	end
	W.Menu(anchor, entries)
end

function B:OptionsMenu(anchor)
	local o = self.opt
	W.Menu(anchor, {
		{ text = "An der Bank von selbst öffnen", checked = o.autoBank, onClick = function() o.autoBank = not o.autoBank end },
		{ text = "Am Auktionshaus von selbst öffnen", checked = o.autoAH, onClick = function() o.autoAH = not o.autoAH end },
		{ text = "Knopf an der Minikarte", checked = o.button and true or false, onClick = function() self:SetButton(not o.button) end },
		{ text = "Immer behalten (alle Rucksäcke) …", onClick = function() B:KeepWindow(true) end },
		{ text = "Kurze Hilfe im Chat", onClick = function() self:Help() end },
	})
end

function B:EntryMenu(anchor, id)
	local e = self:Entry(id)
	if not e then return end
	local entries = { { text = Kit.ColoredName(id), disabled = true } }
	for _, cat in ipairs(self.CATS) do
		entries[#entries + 1] = { text = "Kategorie: " .. cat, checked = self:CategoryOf(e) == cat, onClick = function() self:SetCategory(id, cat) end }
	end
	local keep = self:Keep(id)
	entries[#entries + 1] = { text = "Immer behalten: " .. (keep > 0 and (YELLOW .. keep .. "|r") or "aus") .. "  >", onClick = function()
		C_Timer.After(0, function() B:KeepMenu(anchor, id) end)
	end }
	entries[#entries + 1] = { text = RED .. "Von der Liste nehmen|r", onClick = function() self:Remove(id) end }
	W.Menu(anchor, entries, true)
end

function B:TrashMenu(anchor)
	local entries = { { text = "Gelöschte Rucksäcke:", disabled = true } }
	for _, t in ipairs(self.db.trash) do
		local l = t.list or {}
		entries[#entries + 1] = {
			text = (l.name or "?") .. GREY .. "  (" .. #(l.items or {}) .. " Sachen, " .. date("%d.%m. %H:%M", t.at or 0) .. ")|r",
			onClick = function() B:Restore(t) end,
		}
	end
	W.Menu(anchor, entries)
end

-- „Immer behalten“ (seit 0.7.0): so viele bleiben beim Einlagern in den Taschen
function B:KeepMenu(anchor, id)
	local e = self:Entry(id)
	local want = e and e.want or 0
	local cur = self:Keep(id)
	local entries = { { text = Kit.ColoredName(id) .. " immer in den Taschen lassen (alle Rucksäcke):", disabled = true } }
	local stack = self:StackSize(id)
	local seen = {}
	for _, n in ipairs({ 0, 1, 2, 3, 5, 10, 20, stack, want }) do
		if n and n >= 0 and not seen[n] then
			seen[n] = true
			local text = n == 0 and "Nichts (alles einlagern)" or (n .. " Stück")
			if n == stack and n > 1 then text = text .. GREY .. " (ein Stapel)|r" end
			if n == want and n > 0 then text = text .. GREY .. " (ganze Mitnehm-Menge)|r" end
			entries[#entries + 1] = { text = text, checked = cur == n, onClick = function() B:SetKeep(id, n) end }
		end
	end
	table.sort(entries, function(a, b)
		if a.disabled ~= b.disabled then return a.disabled and true or false end
		return (tonumber(a.text:match("^(%d+)")) or 0) < (tonumber(b.text:match("^(%d+)")) or 0)
	end)
	W.Menu(anchor, entries, true)
end

function B:Help()
	self.Print("1. Liste anlegen (oben links), Sachen über „Vorschläge“ oder das Eingabefeld (Name, Shift-Klick auf einen Gegenstand) hinzufügen.")
	self.Print("2. Mit + und − die Menge einstellen: Essen, Munition usw. in ganzen Stapeln, Tränke einzeln (Umschalt = 5 Schritte). Oder die Zahl direkt eintippen.")
	self.Print("3. An der Bank: „Aus der Bank holen“ – alles, was fehlt, kommt in die Taschen.")
	self.Print("4. Am Auktionshaus, Seite „Einkaufen“: der Rucksack sucht selbst das günstigste Angebot. Jeder Klick auf „Kaufen“ kauft eine Sache. Gekauftes kommt wie immer per Post.")
	self.Print("5. Nach dem Raid an der Bank: „In die Bank legen“ lagert die Sachen der Liste wieder ein. Spalte „Behalten“ anklicken, z. B. 5 Ankhs bleiben in der Tasche.")
	self.Print("„Zutaten kaufen“ nutzt Rezepte, die der Rucksack beim Öffnen deines Berufefensters gelernt hat.")
end

---------------------------------------------------------------------------
-- Zeilen der Packliste
---------------------------------------------------------------------------
local COLS = { keep = 50, miss = 46, bank = 46, bags = 58 }
local LIST_SCROLL_W = 14 -- Breite der Bildlaufleiste in W.List (KaboomKit/Widgets.lua SCROLL_W)

local function packTooltip(row)
	local s = row.item
	if not s then return end
	if s.head then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:AddLine(s.head)
		GameTooltip:AddLine("Klick: auf- oder zuklappen.", 1, 1, 1)
		GameTooltip:Show()
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink("item:" .. s.id)
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine("Mitnehmen", Kit.Num(s.want), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddDoubleLine("In den Taschen", Kit.Num(s.bags), 0.8, 0.8, 0.8, 1, 1, 1)
	if (s.keep or 0) > 0 then GameTooltip:AddDoubleLine("Immer behalten", Kit.Num(s.keep), 0.8, 0.8, 0.8, 1, 0.82, 0) end
	if s.post > 0 then GameTooltip:AddDoubleLine("Gekauft, in der Post", Kit.Num(s.post), 0.5, 0.75, 1, 1, 1, 1) end
	if B:BankKnown() then
		GameTooltip:AddDoubleLine("In der Bank", Kit.Num(s.bank), 0.8, 0.8, 0.8, 1, 1, 1)
	else
		GameTooltip:AddLine("Bank noch unbekannt: einmal die Bank öffnen.", 0.6, 0.6, 0.6)
	end
	if s.missing > 0 then
		GameTooltip:AddDoubleLine("Fehlt", Kit.Num(s.missing), 1, 0.3, 0.25, 1, 0.3, 0.25)
		if s.fromBank > 0 then GameTooltip:AddLine("Davon " .. s.fromBank .. " aus der Bank holbar.", 1, 0.82, 0) end
	end
	local p = Kit.Price(s.id)
	if p then GameTooltip:AddDoubleLine("AH-Preis je Stück", money(p), 0.8, 0.8, 0.8, 1, 1, 1) end
	local r = B:Recipe(s.id)
	if r then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Rezept bekannt" .. (r.p and (" (" .. r.p .. ")") or "") .. ", ergibt " .. r.m .. " Stück:", 0.5, 0.9, 0.5)
		local cost, known = 0, true
		for _, rg in ipairs(r.r) do
			local each = (Kit.VendorBuy and Kit.VendorBuy(rg.id)) or Kit.Price(rg.id)
			if each then cost = cost + each * rg.n else known = false end
			GameTooltip:AddDoubleLine(rg.n .. "× " .. Kit.ColoredName(rg.id), each and money(each * rg.n) or "–", 1, 1, 1, 1, 1, 1)
		end
		if known then GameTooltip:AddDoubleLine("Selbst herstellen je Stück", money(cost / math.max(1, r.m)), 0.5, 0.9, 0.5, 1, 1, 1) end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("+ / −: Menge ändern (Umschalt = 5 Schritte). Rechtsklick: Kategorie ändern oder entfernen.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local function makePackRow(list)
	local r = CreateFrame("Button", nil, list)
	r:RegisterForClicks("RightButtonUp")
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW_H - 4, ROW_H - 4)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.del = iconButton(r, "Interface\\Buttons\\UI-StopButton", "Von der Liste nehmen", 14)
	r.del:SetPoint("RIGHT", -2, 0)
	r.del:SetScript("OnClick", function() if r.item then B:Remove(r.item.id) end end)
	-- Spalte „Behalten“ (seit 0.7.2): Zahl bzw. „–“, Klick öffnet die Auswahl
	r.keep = CreateFrame("Button", nil, r)
	r.keep:SetSize(COLS.keep, ROW_H - 4)
	r.keep:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
	r.keep:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	r.keep.text = label(r.keep, "", "GameFontHighlightSmall", "CENTER")
	r.keep.text:SetAllPoints()
	r.keep:SetScript("OnClick", function(self) if r.item then B:KeepMenu(self, r.item.id) end end)
	W.Tip(r.keep, "Immer behalten", "So viele bleiben beim „In die Bank legen“ in deinen Taschen (z. B. 5 Ankhs). Klick: Menge wählen.")
	r.miss = label(r, "", "GameFontHighlight", "CENTER")
	r.miss:SetPoint("RIGHT", r.keep, "LEFT", 0, 0)
	r.miss:SetWidth(COLS.miss)
	r.bank = label(r, "", "GameFontHighlightSmall", "CENTER")
	r.bank:SetPoint("RIGHT", r.miss, "LEFT", 0, 0)
	r.bank:SetWidth(COLS.bank)
	r.bags = label(r, "", "GameFontHighlightSmall", "CENTER")
	r.bags:SetPoint("RIGHT", r.bank, "LEFT", 0, 0)
	r.bags:SetWidth(COLS.bags)
	r.plus = W.Button(r, "+", 20, 20)
	r.plus:SetPoint("RIGHT", r.bags, "LEFT", -4, 0)
	r.want = W.Input(r, 40, true, 5)
	r.want:SetHeight(20)
	r.want:SetJustifyH("CENTER")
	r.want:SetTextInsets(2, 2, 0, 0)
	r.want:SetPoint("RIGHT", r.plus, "LEFT", -2, 0)
	r.minus = W.Button(r, "-", 20, 20)
	r.minus:SetPoint("RIGHT", r.want, "LEFT", -2, 0)
	local function step(dir) if r.item then B:Change(r.item.id, dir, IsShiftKeyDown() and 5 or 1) end end
	r.plus:SetScript("OnClick", function() step(1) end)
	r.minus:SetScript("OnClick", function() step(-1) end)
	W.Tip(r.plus, "Mehr mitnehmen", "Ein Schritt: Essen und Munition ein Stapel, Tränke eins. Umschalt = 5 Schritte.")
	W.Tip(r.minus, "Weniger mitnehmen", "Umschalt = 5 Schritte.")
	local function apply(self)
		if r.item then B:SetWant(r.item.id, self:GetText()) end
	end
	r.want:SetScript("OnEnterPressed", function(self) apply(self) self:ClearFocus() end)
	r.want:HookScript("OnEditFocusLost", apply)
	r.name = label(r, "", "GameFontHighlight")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
	r.name:SetPoint("RIGHT", r.minus, "LEFT", -6, 0)
	r:SetScript("OnEnter", packTooltip)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetScript("OnClick", function(self, button)
		local s = self.item
		if not s then return end
		if s.head then B:ToggleCollapsed(s.head) return end
		if button == "RightButton" then B:EntryMenu(self, s.id) end
	end)
	-- Überschrift einer Kategorie
	r.headBg = r:CreateTexture(nil, "BACKGROUND")
	r.headBg:SetAllPoints()
	r.headBg:SetColorTexture(1, 0.82, 0, 0.08)
	r.head = label(r, "", "GameFontNormal")
	r.head:SetPoint("LEFT", 6, 0)
	r.headInfo = label(r, "", "GameFontHighlightSmall", "RIGHT")
	r.headInfo:SetPoint("RIGHT", -8, 0)
	r.parts = { r.icon, r.del, r.keep, r.miss, r.bank, r.bags, r.plus, r.want, r.minus, r.name }
	return r
end
local function fillHead(r, h)
	for _, p in ipairs(r.parts) do p:Hide() end
	r.headBg:Show()
	r.head:Show()
	r.headInfo:Show()
	r.head:SetText((h.collapsed and "+ " or "- ") .. h.head)
	r.headInfo:SetText(h.missing > 0 and (RED .. h.missing .. " fehlt|r" .. GREY .. " · " .. h.n .. "|r") or (GREEN .. "alles da|r" .. GREY .. " · " .. h.n .. "|r"))
end
local function fillPackRow(r, s)
	if s.head then return fillHead(r, s) end
	for _, p in ipairs(r.parts) do p:Show() end
	r.headBg:Hide()
	r.head:Hide()
	r.headInfo:Hide()
	r.icon:SetTexture(Kit.ItemIcon(s.id) or W.QUESTION)
	r.name:SetText(Kit.ColoredName(s.id))
	r.keep.text:SetText((s.keep or 0) > 0 and (YELLOW .. Kit.Num(s.keep) .. "|r") or (GREY .. "–|r"))
	if not r.want:HasFocus() then r.want:SetText(tostring(s.want)) end
	r.bags:SetText((s.bags > 0 and Kit.Num(s.bags) or (GREY .. "0|r")) .. (s.post > 0 and (" " .. BLUE .. "+" .. s.post .. "|r") or ""))
	if not B:BankKnown() then
		r.bank:SetText(GREY .. "?|r")
	else
		r.bank:SetText(s.bank > 0 and ((s.fromBank > 0 and YELLOW or "") .. Kit.Num(s.bank) .. "|r") or (GREY .. "0|r"))
	end
	if s.want == 0 then
		r.miss:SetText(GREY .. "–|r")
	elseif s.missing == 0 then
		r.miss:SetText(READY)
	else
		r.miss:SetText(RED .. Kit.Num(s.missing) .. "|r")
	end
end

---------------------------------------------------------------------------
-- Zeilen der Einkaufsseite
---------------------------------------------------------------------------
local STATE_TEXT = {
	wait = GREY .. "sucht …|r",
	none = RED .. "nicht im AH|r",
	vendor = YELLOW .. "beim Händler|r",
	skip = GREY .. "übersprungen|r",
}

local function shopTooltip(row)
	local l = row.item
	if not l then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink("item:" .. l.id)
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine("Zu kaufen", Kit.Num(l.n), 1, 0.82, 0, 1, 1, 1)
	if l.custom then GameTooltip:AddDoubleLine("Fehlt laut Liste", Kit.Num(l.need), 0.8, 0.8, 0.8, 1, 1, 1) end
	if l.clicks and l.clicks > 1 then GameTooltip:AddLine("Einzelauktionen: " .. l.clicks .. " Klicks, jeweils die günstigste zuerst.", 0.8, 0.8, 0.8, true) end
	if l["for"] then
		local names = {}
		for _, id in ipairs(l["for"]) do names[#names + 1] = Kit.ItemName(id) or "?" end
		GameTooltip:AddLine("Zutat für: " .. table.concat(names, ", "), 0.5, 0.9, 0.5, true)
	end
	if l.have and l.have > 0 then GameTooltip:AddLine("Schon da (Taschen, Bank, Post): " .. l.have, 0.8, 0.8, 0.8) end
	if l.vendor then GameTooltip:AddDoubleLine("Händlerpreis je Stück", money(l.vendor), 0.8, 0.8, 0.8, 1, 1, 1) end
	if l.unit then GameTooltip:AddDoubleLine("Günstigstes Angebot je Stück", money(l.unit), 0.8, 0.8, 0.8, 1, 1, 1) end
	local p = Kit.Price(l.id)
	if p then GameTooltip:AddDoubleLine("Üblicher AH-Preis", money(p), 0.8, 0.8, 0.8, 1, 1, 1) end
	if l.dear then GameTooltip:AddLine("Gerade mehr als doppelt so teuer wie üblich.", 1, 0.3, 0.25, true) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Klick: als Nächstes kaufen. Rechtsklick: überspringen / wieder aufnehmen.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local function makeShopRow(list)
	local r = CreateFrame("Button", nil, list)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetAllPoints()
	r.sel:SetColorTexture(1, 0.82, 0, 0.15)
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW_H - 4, ROW_H - 4)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.state = label(r, "", "GameFontHighlightSmall", "RIGHT")
	r.state:SetPoint("RIGHT", -4, 0)
	r.state:SetWidth(96)
	r.total = label(r, "", "GameFontHighlightSmall", "RIGHT")
	r.total:SetPoint("RIGHT", r.state, "LEFT", -4, 0)
	r.total:SetWidth(96)
	r.unit = label(r, "", "GameFontHighlightSmall", "RIGHT")
	r.unit:SetPoint("RIGHT", r.total, "LEFT", -4, 0)
	r.unit:SetWidth(84)
	r.n = W.Input(r, 44, true, 5)
	r.n:SetHeight(20)
	r.n:SetJustifyH("CENTER")
	r.n:SetTextInsets(2, 2, 0, 0)
	r.n:SetPoint("RIGHT", r.unit, "LEFT", -4, 0)
	local function apply(self)
		local l = r.item
		if not l then return end
		local v = tonumber(self:GetText())
		if v == nil or v == l.n then return end
		B:SetBuyQty(l.id, v == l.need and nil or v)
	end
	r.n:SetScript("OnEnterPressed", function(self) apply(self) self:ClearFocus() end)
	r.n:HookScript("OnEditFocusLost", apply)
	W.Tip(r.n, "Menge", "So viel kaufen. Vorbelegt mit dem, was fehlt. Der Rucksack nimmt immer die günstigsten Angebote, bis die Menge erreicht ist.")
	r.name = label(r, "", "GameFontHighlight")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
	r.name:SetPoint("RIGHT", r.n, "LEFT", -6, 0)
	r:SetScript("OnEnter", shopTooltip)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function(self, button)
		local l = self.item
		if not l then return end
		if button == "RightButton" then B:Skip(l.id, l.state ~= "skip") else B:SelectBuy(l.id) end
	end)
	return r
end
local function fillShopRow(r, l)
	r.icon:SetTexture(Kit.ItemIcon(l.id) or W.QUESTION)
	r.name:SetText(Kit.ColoredName(l.id))
	if not r.n:HasFocus() then r.n:SetText(tostring(l.n)) end
	r.sel:SetShown(ui.next and ui.next.id == l.id)
	if l.state == "vendor" then
		r.unit:SetText(money(l.vendor))
		r.total:SetText(money(l.vendor * l.n))
	elseif l.cost then
		r.unit:SetText((l.dear and RED or "") .. money(l.unit) .. (l.dear and "|r" or ""))
		r.total:SetText(money(l.cost))
	else
		local p = Kit.Price(l.id)
		r.unit:SetText(p and (GREY .. "ca. |r" .. money(p)) or (GREY .. "–|r"))
		r.total:SetText(p and (GREY .. "ca. |r" .. money(p * l.n)) or "")
	end
	if l.state == "part" then
		r.state:SetText(YELLOW .. "nur " .. l.got .. " da|r")
	elseif l.state == "ok" and (l.clicks or 0) > 1 then
		r.state:SetText(GREY .. l.clicks .. " Auktionen|r")
	else
		r.state:SetText(STATE_TEXT[l.state] or "")
	end
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------
local function savePos(f)
	local p, _, _, x, y = f:GetPoint()
	B.db.window.point, B.db.window.x, B.db.window.y = p, x, y
end

-- Spaltenüberschriften über einer W.List, mit genau denselben Abständen wie die Zeilen
-- (Zeilen enden vor der Bildlaufleiste). cols von rechts nach links: { Text, Breite, Abstand rechts, Ausrichtung }
local function header(page, list, cols)
	local hd = CreateFrame("Frame", nil, page)
	hd:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 0, 1)
	hd:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT", -(LIST_SCROLL_W + 4), 1)
	hd:SetHeight(14)
	local prev
	for _, c in ipairs(cols) do
		local l = label(hd, c[1], "GameFontNormalSmall", c[4] or "CENTER")
		l:SetWidth(c[2])
		if prev then l:SetPoint("RIGHT", prev, "LEFT", -(c[3] or 0), 0) else l:SetPoint("RIGHT", hd, "RIGHT", -(c[3] or 0), 0) end
		prev = l
	end
end

local function buildPack(page)
	local add = W.Input(page, 230, false, 120)
	add:SetPoint("TOPLEFT", 6, -6)
	W.Placeholder(add, "Hinzufügen: Name, Nummer oder Shift-Klick")
	W.SearchClear(add)
	local function addText(self)
		local text = self:GetText()
		if strtrim(text or "") == "" then self:ClearFocus() return end
		local id = Kit.ParseItem(text)
		if id then
			B:Add(id)
			self:SetText("")
		else
			B.Print("Nicht gefunden: %s (der Gegenstand muss dem Spiel bekannt sein – Shift-Klick geht immer).", text)
		end
	end
	add:SetScript("OnEnterPressed", addText)
	W.AcceptLinks(add, function(id) B:Add(id) add:SetText("") add:ClearFocus() end)
	if W.Suggest then
		W.Suggest(add, function(text) return B:Suggestions(text) end, function(e)
			B:Add(e.value)
			add:SetText("")
			add:SetFocus() -- gleich das Nächste tippen
		end, 5, 0.25)
		add:HookScript("OnEditFocusGained", function() B.Call("Vorschläge", B.PrepareIndex, B) end)
	end
	W.Tip(add, "Gegenstand hinzufügen", "Ab 5 Buchstaben erscheinen Vorschläge (z. B. „erheblicher“), mit Pfeiltasten und Enter oder Klick übernehmen. Oder bei offenem Feld Shift-Klick auf einen Gegenstand (Taschen, Chat, AH). Auch Hineinziehen geht.")
	local sug = W.Button(page, "Vorschläge", 100, 22)
	sug:SetPoint("LEFT", add, "RIGHT", 6, 0)
	sug:SetScript("OnClick", function() B:Picker() end)
	W.Tip(sug, "Vorschläge", "Öffnet das Auswahlfenster mit allen üblichen Raid-Verbrauchsgütern als Symbole. Anklicken = mitnehmen.")

	local list = W.List(page, ROW_H, makePackRow, fillPackRow)
	list:SetPoint("TOPLEFT", 4, -52)
	list:SetPoint("BOTTOMRIGHT", -4, 36)
	header(page, list, {
		{ "Behalten", COLS.keep, 2 + 14 + 4 }, -- rechts davon der Entfernen-Knopf
		{ "Fehlt", COLS.miss, 0 },
		{ "Bank", COLS.bank, 0 },
		{ "Dabei", COLS.bags, 0 },
		{ "Mitnehmen", 20 + 2 + 40 + 2 + 20, 4 }, -- −, Zahl, +
	})
	ui.packList = list
	ui.packEmpty = W.Label(page, "Die Liste ist noch leer.\n\nOben über „Vorschläge“ übliche Tränke, Fläschchen und Essen auswählen oder einen Gegenstand per Name bzw. Shift-Klick hinzufügen.", "GameFontHighlight")
	ui.packEmpty:SetPoint("TOPLEFT", 16, -70)
	ui.packEmpty:SetPoint("RIGHT", -16, 0)
	ui.packEmpty:SetJustifyH("LEFT")

	local bank = W.Button(page, "Aus der Bank holen", 170, 24)
	bank:SetPoint("BOTTOMRIGHT", -6, 6)
	bank:SetScript("OnClick", function() B:Fetch() end)
	W.Tip(bank, "Aus der Bank holen", "An der Bank: holt mit einem Klick alles in die Taschen, was auf der Liste fehlt. Im Modus „Zutaten kaufen“ auch die Zutaten dafür.")
	ui.bankBtn = bank
	local shop = W.Button(page, "Einkaufen", 130, 24)
	shop:SetPoint("RIGHT", bank, "LEFT", -6, 0)
	shop:SetScript("OnClick", function() B:ShowPage("shop") end)
	ui.toShop = shop
	-- an der Bank statt „Einkaufen“: Sachen der Liste wieder einlagern (seit 0.7.0)
	local store = W.Button(page, "In die Bank legen", 130, 24)
	store:SetPoint("RIGHT", bank, "LEFT", -6, 0)
	store:SetScript("OnClick", function() B:Store() end)
	W.Tip(store, "In die Bank legen", "Legt alles von dieser Liste aus den Taschen in die Bank. Was du bei einem Gegenstand unter „Immer behalten“ eingestellt hast (Rechtsklick auf die Zeile), bleibt in den Taschen.")
	store:Hide()
	ui.storeBtn = store
	-- Statuszeile: kurz, darf zweizeilig werden, ganzer Satz im Tooltip (seit 0.7.0)
	local st = CreateFrame("Frame", nil, page)
	st:SetPoint("BOTTOMLEFT", 6, 4)
	st:SetPoint("RIGHT", shop, "LEFT", -6, 0)
	st:SetHeight(30)
	st:EnableMouse(true)
	ui.packStatus = label(st, "", "GameFontHighlightSmall")
	ui.packStatus:SetAllPoints()
	ui.packStatus:SetJustifyH("LEFT")
	ui.packStatus:SetJustifyV("MIDDLE")
	ui.packStatus:SetWordWrap(true)
	if ui.packStatus.SetMaxLines then ui.packStatus:SetMaxLines(2) end
	st:SetScript("OnEnter", function(self)
		if not self.long or self.long == "" then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(self.long, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	st:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ui.packStatusFrame = st
end

local function buildShop(page)
	local seg = W.Seg(page, { "Fertig kaufen", "Zutaten kaufen" }, function(i)
		B.opt.mode = i == 2 and "mats" or "ready"
		B:Fire("CHANGED")
	end)
	seg:SetPoint("TOPLEFT", 6, -8)
	W.Tip(seg.buttons[2], "Zutaten kaufen", "Für Sachen, deren Rezept der Rucksack kennt, die Zutaten zum Selbermachen (Rezepte lernt er, wenn du dein Berufefenster öffnest).")
	ui.seg = seg
	local again = W.Button(page, "Neu suchen", 100, 22)
	again:SetPoint("TOPRIGHT", -6, -6)
	again:SetScript("OnClick", function() B:Research() end)
	W.Tip(again, "Neu suchen", "Sucht alle Preise noch einmal und nimmt Übersprungenes wieder auf.")

	local list = W.List(page, ROW_H, makeShopRow, fillShopRow)
	list:SetPoint("TOPLEFT", 4, -52)
	list:SetPoint("BOTTOMRIGHT", -4, 64)
	header(page, list, {
		{ "Status", 96, 4, "RIGHT" },
		{ "Gesamt", 96, 4, "RIGHT" },
		{ "Je Stück", 84, 4, "RIGHT" },
		{ "Menge", 44, 4, "CENTER" },
	})
	ui.shopList = list
	ui.shopEmpty = W.Label(page, "", "GameFontHighlight")
	ui.shopEmpty:SetPoint("TOPLEFT", 16, -70)
	ui.shopEmpty:SetPoint("RIGHT", -16, 0)
	ui.shopEmpty:SetJustifyH("LEFT")

	local buy = W.Button(page, "Kaufen", 240, 26)
	buy:SetPoint("BOTTOMRIGHT", -6, 6)
	buy:SetScript("OnClick", function() B:BuyClick() end)
	W.Tip(buy, "Kaufen – ein Klick pro Kauf", "Das Spiel erlaubt Addons keine Käufe ohne Mausklick. Darum: der Rucksack sucht das günstigste Angebot, du klickst, er kauft. Gekauftes kommt per Post.")
	ui.buy = buy
	local skip = W.Button(page, "Überspringen", 100, 26)
	skip:SetPoint("RIGHT", buy, "LEFT", -6, 0)
	skip:SetScript("OnClick", function() if ui.next then B:Skip(ui.next.id, true) end end)
	ui.skip = skip
	ui.shopStatus = label(page, "", "GameFontHighlight")
	ui.shopStatus:SetPoint("BOTTOMLEFT", 8, 40)
	ui.shopStatus:SetPoint("RIGHT", -8, 0)
	ui.shopHint = label(page, "", "GameFontHighlightSmall")
	ui.shopHint:SetPoint("BOTTOMLEFT", 8, 12)
	ui.shopHint:SetPoint("RIGHT", skip, "LEFT", -8, 0)
end

local function build()
	if ui.frame then return end
	W.ApplyStyle()
	local s = B.db.window
	local f = W.GameFrame({
		name = "KaboomBackpackFrame",
		title = "Kaboom Abenteurerrucksack",
		icon = "Interface\\Icons\\INV_Misc_Bag_08",
		w = math.max(s.w or WIN_W, 520), h = s.h or WIN_H,
		onClose = function() B:Toggle(false) end,
	})
	f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 0, s.y or 40)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos(self) end)
	if not f.kitReal then
		f.inset:ClearAllPoints()
		f.inset:SetPoint("TOPLEFT", 6, -62)
		f.inset:SetPoint("BOTTOMRIGHT", -8, 8)
	end
	ui.frame = f
	if _G.UISpecialFrames then table.insert(_G.UISpecialFrames, "KaboomBackpackFrame") end -- Esc schließt
	f:HookScript("OnHide", function() B:ShopActive(false) end)
	f:HookScript("OnShow", function() B:ShopActive(ui.page == "shop") end)

	-- Kopfzeile neben dem Porträt: Liste wählen, Seiten, Einstellungen
	local listBtn = W.Button(f, "Liste", 250, 22)
	listBtn:SetPoint("TOPLEFT", f.kitReal and 62 or 10, -32)
	listBtn:SetScript("OnClick", function(self) B:ListMenu(self) end)
	W.Tip(listBtn, "Packlisten", "Mehrere Rucksäcke, z. B. einer je Raid, als Register rechts am Fenster. Klick hier: wechseln, umbenennen, Motiv wählen, kopieren oder löschen.")
	ui.listBtn = listBtn
	-- Listen als Rucksack-Register am rechten Fensterrand (wie bei Kaboom Notizen)
	if W.PaperTabs then
		ui.tabs = W.PaperTabs(f, f, {
			newText = "+ Neuer Rucksack",
			onSelect = function(i) B:SelectList(i) end,
			onNew = function() B:AskListName("new") end,
			onMenu = function(i, btn) B:SelectList(i) B:ListMenu(btn) end,
		})
	end
	-- Namensfeld an derselben Stelle (neue Liste, umbenennen)
	local nameEdit = W.Input(f, 250, false, 40)
	nameEdit:SetPoint("TOPLEFT", listBtn, "TOPLEFT", 0, 0)
	nameEdit:SetFrameLevel(listBtn:GetFrameLevel() + 5)
	nameEdit:Hide()
	ui.namePlaceholder = W.Placeholder(nameEdit, "Name der Liste, dann Enter")
	nameEdit:SetScript("OnEnterPressed", function(self)
		local text, mode = self:GetText(), self.mode
		self.mode = nil
		self:Hide()
		if mode == "new" then B:NewList(text) B:Picker(true) elseif mode == "rename" then B:RenameList(B.db.cur, text) end
	end)
	nameEdit:SetScript("OnEscapePressed", function(self) self.mode = nil self:Hide() end)
	nameEdit:HookScript("OnEditFocusLost", function(self) self.mode = nil self:Hide() end)
	nameEdit:HookScript("OnHide", function() listBtn:Show() end)
	nameEdit:HookScript("OnShow", function() listBtn:Hide() end)
	ui.nameEdit = nameEdit
	local gear = iconButton(f, "Interface\\Buttons\\UI-OptionsButton", "Einstellungen", 16)
	gear:SetPoint("TOPRIGHT", -12, -35)
	gear:SetScript("OnClick", function(self) B:OptionsMenu(self) end)
	local pages = W.Seg(f, { "Packliste", "Einkaufen" }, function(i) B:ShowPage(i == 2 and "shop" or "pack") end)
	pages:SetPoint("RIGHT", gear, "LEFT", -8, 0)
	ui.pages = pages

	local pack = CreateFrame("Frame", nil, f.inset)
	pack:SetAllPoints()
	buildPack(pack)
	ui.pack = pack
	local shop = CreateFrame("Frame", nil, f.inset)
	shop:SetAllPoints()
	buildShop(shop)
	ui.shop = shop

	W.SizeGrip(f, 520, 340, 900, 900, function(_, w, h)
		B.db.window.w, B.db.window.h = math.floor(w + 0.5), math.floor(h + 0.5)
		savePos(f)
		B:Refresh()
	end)
end

function B:ShowPage(page)
	ui.page = page == "shop" and "shop" or "pack"
	if not ui.frame then return end
	ui.pages:Select(ui.page == "shop" and 2 or 1)
	ui.pack:SetShown(ui.page == "pack")
	ui.shop:SetShown(ui.page == "shop")
	self:ShopActive(ui.page == "shop" and ui.frame:IsShown())
	self:Refresh()
end

---------------------------------------------------------------------------
-- Anzeigen
---------------------------------------------------------------------------
local function refreshPack()
	local list = B:Statuses()
	ui.packList:SetData(B:Grouped())
	ui.packEmpty:SetShown(#list == 0)
	local miss, fromBank, post = 0, 0, 0
	for _, s in ipairs(list) do
		if s.missing > 0 then miss = miss + 1 end
		if s.fromBank > 0 then fromBank = fromBank + 1 end
		post = post + s.post
	end
	local text, long
	if #list == 0 then
		text, long = "", ""
	elseif miss == 0 then
		text = GREEN .. "Alles dabei!|r" .. (post > 0 and (BLUE .. "  " .. post .. " in der Post|r") or "")
		long = "Alles eingepackt." .. (post > 0 and (" " .. post .. " Stück sind gekauft und kommen noch per Post.") or "")
	else
		text = RED .. "Fehlt: " .. miss .. "|r" .. (fromBank > 0 and (YELLOW .. "  ·  in der Bank: " .. fromBank .. "|r") or "")
		long = (miss == 1 and "Es fehlt noch 1 Sache" or ("Es fehlen noch " .. miss .. " Sachen")) .. "."
		if fromBank > 0 then long = long .. " " .. fromBank .. " davon liegen in der Bank: an der Bank auf „Aus der Bank holen“ klicken." end
		if miss > fromBank then long = long .. " Den Rest kannst du am Auktionshaus kaufen (Seite „Einkaufen“)." end
	end
	ui.packStatus:SetText(text)
	ui.packStatusFrame.long = long
	if B:Fetching() then
		ui.bankBtn:SetText("Hole …")
		ui.bankBtn:SetEnabled(false)
	else
		ui.bankBtn:SetText("Aus der Bank holen")
		ui.bankBtn:SetEnabled(B:BankOpen() and fromBank > 0 or (B:BankOpen() and B.opt.mode == "mats"))
	end
	local atBank = B:BankOpen()
	ui.toShop:SetShown(not atBank)
	ui.storeBtn:SetShown(atBank)
	if B:Fetching() then
		ui.storeBtn:SetEnabled(false)
		if B:Storing() then ui.bankBtn:SetText("Lagere ein …") end
	else
		local _, toStore = B:StorePlan()
		ui.storeBtn:SetEnabled(toStore > 0)
	end
	ui.toShop:SetEnabled(miss > 0)
end

local function refreshShop()
	ui.seg:Select(B.opt.mode == "mats" and 2 or 1)
	local lines = B:ShopLines()
	ui.next = B:NextBuy(lines)
	ui.shopList:SetData(lines)
	local sum, unknown = 0, 0
	local vendor = 0
	for _, l in ipairs(lines) do
		if l.state == "vendor" then
			vendor = vendor + 1
		elseif l.state ~= "skip" then
			local c = l.cost or (Kit.Price(l.id) and Kit.Price(l.id) * l.n)
			if c then sum = sum + c else unknown = unknown + 1 end
		end
	end
	if #lines == 0 then
		ui.shopEmpty:SetText(#B:List().items == 0 and "Die Liste ist noch leer." or (GREEN .. "Nichts zu kaufen – alles da (oder in der Bank)." .. "|r"))
		ui.shopStatus:SetText("")
	else
		local t = "Kosten ca. " .. money(sum)
		if unknown > 0 then t = t .. GREY .. " (" .. unknown .. " ohne Preis)|r" end
		if vendor > 0 then t = t .. YELLOW .. "  ·  " .. vendor .. " beim Händler|r" end
		ui.shopStatus:SetText(t)
	end
	ui.shopEmpty:SetShown(#lines == 0)

	local p = B:Buying()
	local buy = ui.buy
	if not B:AHOpen() then
		buy:SetText("Geh zum Auktionshaus")
		buy:SetEnabled(false)
		ui.shopHint:SetText(GREY .. "Preise sind Schätzungen. Am AH sucht der Rucksack die echten Angebote.|r")
	elseif p and p.confirm then
		buy:SetText("Bestätigen: " .. money(p.confirm))
		buy:SetEnabled(true)
		ui.shopHint:SetText(YELLOW .. "Preis ist gestiegen – nochmal klicken zum Kaufen.|r")
	elseif p then
		buy:SetText("Kauft …")
		buy:SetEnabled(false)
		ui.shopHint:SetText("")
	elseif ui.next then
		local l = ui.next
		local qty = l.state == "part" and l.got or l.n
		local o = B.Shop.offers[l.id]
		local price = l.cost
		if o and o.kind == "i" and o.rows[1] then qty, price = o.rows[1].qty, o.rows[1].total end
		local more = (o and o.kind == "i" and (l.clicks or 0) > 1) and ("  ·  noch " .. l.clicks .. " Klicks") or ""
		buy:SetText(("Kaufen: %d× %s (%s)%s"):format(qty, shortName(l.id, 18), money(price), more))
		buy:SetEnabled(true)
		ui.shopHint:SetText(GREY .. "Menge links eintragen. Immer zum günstigsten Preis. Kommt per Post.|r")
	else
		local searching = false
		for _, l in ipairs(lines) do if l.state == "wait" then searching = true end end
		buy:SetText(searching and "Suche Angebote …" or "Nichts zu kaufen")
		buy:SetEnabled(false)
		ui.shopHint:SetText("")
	end
	ui.skip:SetEnabled(ui.next ~= nil and not p)
end

function B:Refresh()
	if not (ui.frame and ui.frame:IsShown()) then return end
	ui.listBtn:SetText("|T" .. self:BagIcon(self:ListBag()) .. ":16:16|t " .. self:List().name)
	if ui.tabs then
		local names, icons = {}, {}
		for i, l in ipairs(self:Lists()) do
			names[i] = l.name
			icons[i] = self:BagIcon(self:ListBag(i))
		end
		ui.tabs:SetItems(names, self.db.cur, nil, icons)
	end
	if ui.page == "shop" then refreshShop() else refreshPack() end
end

function B:Toggle(show, page)
	if not self.db then return end
	build()
	if show == nil then show = not ui.frame:IsShown() end
	ui.frame:SetShown(show)
	if show then self:ShowPage(page or ui.page) end
end

---------------------------------------------------------------------------
-- Auswahlfenster: alle üblichen Raid-Verbrauchsgüter als Symbole mit Tooltip, nach Kategorien.
-- Klick = auf die Liste / wieder runter. Öffnet sich beim Anlegen einer neuen Liste.
-- Oben „Oft mitgenommen“: was du selbst mehrmals eingepackt hast (Rechtsklick = vergessen).
---------------------------------------------------------------------------
local KP = {} -- Fenster „Immer behalten“ (weiter unten)
local PK = { heads = {}, icons = {}, mode = "list" } -- mode "keep" (seit 0.7.5): Auswahl für „Immer behalten“
local function pickOn(id)
	if PK.mode == "keep" then return B:Keep(id) > 0 end
	return B:Entry(id) ~= nil
end
local ICON, GAP = 34, 5

local function pickerTooltip(btn)
	GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink("item:" .. btn.id)
	GameTooltip:AddLine(" ")
	if PK.mode == "keep" then
		if B:Keep(btn.id) > 0 then
			GameTooltip:AddLine("Immer behalten: " .. B:Keep(btn.id) .. ". Klick: nicht mehr behalten.", 0.25, 0.9, 0.25, true)
		else
			GameTooltip:AddLine("Klick: immer behalten. Die Menge stellst du danach mit + und − ein.", 1, 0.82, 0, true)
		end
	elseif B:Entry(btn.id) then
		GameTooltip:AddLine("Auf der Liste. Klick: wieder runternehmen.", 0.25, 0.9, 0.25, true)
	else
		GameTooltip:AddLine("Klick: mitnehmen.", 1, 0.82, 0, true)
	end
	if btn.learned then GameTooltip:AddLine("Rechtsklick: aus „Oft mitgenommen“ entfernen.", 0.6, 0.6, 0.6, true) end
	GameTooltip:Show()
end

local function pickerIcon(i)
	local b = PK.icons[i]
	if b then return b end
	b = CreateFrame("Button", nil, PK.content)
	b:SetSize(ICON, ICON)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetPoint("TOPLEFT", -3, 3)
	b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
	b.sel:SetColorTexture(1, 0.82, 0, 0.9)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.check = b:CreateTexture(nil, "OVERLAY")
	b.check:SetSize(18, 18)
	b.check:SetPoint("BOTTOMRIGHT", 4, -4)
	b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	b.num = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.num:SetPoint("BOTTOMRIGHT", -1, 1)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnEnter", pickerTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			if self.learned then B:Unlearn(self.id) end
			return
		end
		if PK.mode == "keep" then
			B:SetKeep(self.id, B:Keep(self.id) > 0 and 0 or 1)
		elseif B:Entry(self.id) then B:Remove(self.id) else B:Add(self.id) end
		if GameTooltip:GetOwner() == self then pickerTooltip(self) end
	end)
	PK.icons[i] = b
	return b
end

local function pickerHead(i)
	local h = PK.heads[i]
	if h then return h end
	h = label(PK.content, "", "GameFontNormal")
	PK.heads[i] = h
	return h
end

local function layoutPicker()
	local width = math.max(200, (PK.scroll:GetWidth() or 400))
	PK.content:SetWidth(width)
	local perRow = math.max(1, math.floor((width + GAP) / (ICON + GAP)))
	local sections = {}
	local learned = B:Learned()
	if #learned > 0 then sections[1] = { name = "Oft mitgenommen", items = learned, learned = true } end
	for _, cat in ipairs(B.CATALOG) do sections[#sections + 1] = cat end
	local y, hi, ii, chosen = -2, 0, 0, 0
	for _, sec in ipairs(sections) do
		hi = hi + 1
		local h = pickerHead(hi)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", 2, y)
		h:SetText(sec.name)
		h:Show()
		y = y - 20
		for k, id in ipairs(sec.items) do
			ii = ii + 1
			local b = pickerIcon(ii)
			b.id, b.learned = id, sec.learned
			local col, row = (k - 1) % perRow, math.floor((k - 1) / perRow)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", 4 + col * (ICON + GAP), y - 3 - row * (ICON + GAP))
			b.icon:SetTexture(Kit.ItemIcon(id) or W.QUESTION)
			local on = pickOn(id)
			if on then chosen = chosen + 1 end
			b.sel:SetShown(on)
			b.check:SetShown(on and PK.mode ~= "keep")
			b.num:SetText((PK.mode == "keep" and on) and B:Keep(id) or "")
			b.icon:SetDesaturated(false)
			b.icon:SetAlpha(on and 1 or 0.8)
			b:Show()
		end
		y = y - math.ceil(#sec.items / perRow) * (ICON + GAP) - 10
	end
	for i = hi + 1, #PK.heads do PK.heads[i]:Hide() end
	for i = ii + 1, #PK.icons do PK.icons[i]:Hide() end
	PK.content:SetHeight(-y + 4)
	if PK.mode == "keep" then
		PK.count:SetText(chosen .. " Sachen immer behalten")
	else
		PK.count:SetText(chosen .. " Sachen auf „" .. B:List().name .. "“")
	end
end

local function buildPicker()
	if PK.frame then return end
	local s = B.db.window
	local f = W.GameFrame({
		name = "KaboomBackpackPicker",
		title = "Was kommt mit?",
		icon = "Interface\\Icons\\INV_Potion_97",
		w = s.pw or 520, h = s.ph or 560,
		onClose = function() B:Picker(false) end,
	})
	if ui.frame then f:SetPoint("TOPLEFT", ui.frame, "TOPRIGHT", 112, 0) else f:SetPoint("CENTER") end -- Platz für die Register
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	if not f.kitReal then
		f.inset:ClearAllPoints()
		f.inset:SetPoint("TOPLEFT", 6, -62)
		f.inset:SetPoint("BOTTOMRIGHT", -8, 8)
	end
	if _G.UISpecialFrames then table.insert(_G.UISpecialFrames, "KaboomBackpackPicker") end
	local hint = label(f, "", "GameFontHighlightSmall")
	PK.hint = hint
	hint:SetPoint("TOPLEFT", f.kitReal and 62 or 10, -34)
	hint:SetPoint("RIGHT", -12, 0)
	hint:SetWordWrap(true)
	local scroll = CreateFrame("ScrollFrame", nil, f.inset, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -8)
	scroll:SetPoint("BOTTOMRIGHT", -28, 40)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(400, 400)
	scroll:SetScrollChild(content)
	PK.scroll, PK.content = scroll, content
	local done = W.Button(f.inset, "Fertig", 100, 24)
	done:SetPoint("BOTTOMRIGHT", -6, 8)
	done:SetScript("OnClick", function() B:Picker(false) end)
	PK.count = label(f.inset, "", "GameFontHighlight")
	PK.count:SetPoint("BOTTOMLEFT", 10, 14)
	PK.count:SetPoint("RIGHT", done, "LEFT", -8, 0)
	local more = label(f.inset, "", "GameFontHighlightSmall")
	PK.more = more
	more:SetPoint("BOTTOMLEFT", 10, 0)
	W.SizeGrip(f, 300, 300, 1000, 1000, function(_, w, h)
		B.db.window.pw, B.db.window.ph = math.floor(w + 0.5), math.floor(h + 0.5)
		layoutPicker()
	end)
	scroll:SetScript("OnSizeChanged", function() if f:IsShown() then B.Call("Auswahl", layoutPicker) end end)
	PK.frame = f
end

function B:Picker(show, mode)
	if not self.db then return end
	buildPicker()
	if show == nil then show = not PK.frame:IsShown() end
	if show then
		PK.mode = mode == "keep" and "keep" or "list"
		local keep = PK.mode == "keep"
		local title = keep and "Immer behalten" or "Was kommt mit?"
		local f = PK.frame
		if f.SetTitle then f:SetTitle(title)
		else
			local fs = f.kitTitle or f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
			if fs then fs:SetText(title) end
		end
		PK.hint:SetText(keep and "Anklicken = immer in den Taschen behalten, nochmal = nicht mehr. Die Menge stellst du danach mit + und − ein."
			or "Anklicken = mitnehmen, nochmal = wieder weg. Die Menge stellst du danach in der Liste ein.")
		PK.more:SetText(GREY .. (keep and "Fehlt etwas? Im Fenster „Immer behalten“ oben den Namen tippen." or "Fehlt etwas? Im Rucksack oben den Namen tippen.") .. "|r")
		PK.frame:ClearAllPoints()
		local host = keep and KP.frame or ui.frame
		if host and host:IsShown() then PK.frame:SetPoint("TOPLEFT", host, "TOPRIGHT", keep and 6 or 112, 0) else PK.frame:SetPoint("CENTER") end
		for _, cat in ipairs(self.CATALOG) do for _, id in ipairs(cat.items) do Kit.RequestItem(id) end end
		if not keep and not (ui.frame and ui.frame:IsShown()) then self:Toggle(true, "pack") end
		PK.frame:Show()
		layoutPicker()
	else
		PK.frame:Hide()
	end
end
B:Listen("CHANGED", function() if PK.frame and PK.frame:IsShown() then layoutPicker() end end)

-- viele Änderungen kurz hintereinander: einmal pro Bild neu zeichnen
local soon = CreateFrame("Frame")
soon:Hide()
soon:SetScript("OnUpdate", function(self)
	self:Hide()
	B.Call("Fenster", B.Refresh, B)
end)
local function refreshSoon() soon:Show() end
B:Listen("CHANGED", refreshSoon)
B:Listen("FETCH", refreshSoon)
Kit:Listen("PRICES", refreshSoon)
local infoSoon = false
B:On("GET_ITEM_INFO_RECEIVED", function()
	if infoSoon or not (ui.frame and ui.frame:IsShown()) then return end
	infoSoon = true
	C_Timer.After(0.5, function() infoSoon = false refreshSoon() end)
end)
B:On("PLAYER_LOGIN", function()
	if not B.db then return end
	for _, l in ipairs(B.db.lists) do for _, e in ipairs(l.items) do Kit.RequestItem(e.id) end end
end)

---------------------------------------------------------------------------
-- Export / Import (seit 0.6.0): Fenster mit Textfeld. Export = Text markiert zum Kopieren,
-- Import = Text einfügen, dann als neuer Rucksack oder als Mindestmengen in den aktuellen.
---------------------------------------------------------------------------
local SH = {}
local function buildShare()
	local f = W.GameFrame({
		name = "KaboomBackpackShare",
		title = "Rucksack weitergeben",
		icon = "Interface\\Icons\\INV_Letter_15",
		w = 440, h = 400,
		onClose = function() SH.frame:Hide() end,
	})
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	if not f.kitReal then
		f.inset:ClearAllPoints()
		f.inset:SetPoint("TOPLEFT", 6, -62)
		f.inset:SetPoint("BOTTOMRIGHT", -8, 8)
	end
	if _G.UISpecialFrames then table.insert(_G.UISpecialFrames, "KaboomBackpackShare") end
	SH.frame = f
	SH.hint = W.Label(f, "", "GameFontHighlightSmall")
	SH.hint:SetPoint("TOPLEFT", f.kitReal and 62 or 10, -30)
	SH.hint:SetPoint("RIGHT", -14, 0)
	SH.hint:SetJustifyH("LEFT")
	SH.hint:SetHeight(28)
	SH.out = W.CopyBox(f.inset)
	SH.out:SetPoint("TOPLEFT", 6, -6)
	SH.out:SetPoint("BOTTOMRIGHT", -6, 40)
	SH.inp = W.CopyBox(f.inset, true)
	SH.inp:SetPoint("TOPLEFT", 6, -6)
	SH.inp:SetPoint("BOTTOMRIGHT", -6, 40)
	local sel = W.Button(f.inset, "Alles markieren", 130, 22)
	sel:SetPoint("BOTTOMRIGHT", -6, 8)
	sel:SetScript("OnClick", function() SH.out:SelectAll() end)
	SH.sel = sel
	local asNew = W.Button(f.inset, "Als neuer Rucksack", 150, 22)
	asNew:SetPoint("BOTTOMRIGHT", -6, 8)
	asNew:SetScript("OnClick", function()
		if B:Import(SH.inp:GetText(), "new") then f:Hide() B:Toggle(true, "pack") end
	end)
	W.Tip(asNew, "Als neuer Rucksack", "Legt einen neuen Rucksack mit genau dieser Liste an.")
	SH.asNew = asNew
	local merge = W.Button(f.inset, "In diesen Rucksack", 150, 22)
	merge:SetPoint("RIGHT", asNew, "LEFT", -6, 0)
	merge:SetScript("OnClick", function()
		if B:Import(SH.inp:GetText(), "merge") then f:Hide() B:Toggle(true, "pack") end
	end)
	W.Tip(merge, "In diesen Rucksack", "Übernimmt die Vorgabe in den gerade gewählten Rucksack: Fehlendes kommt dazu, zu kleine Mengen werden auf das Minimum angehoben. Nichts wird verringert oder entfernt.")
	SH.merge = merge
end

function B:Share(mode)
	if not SH.frame then buildShare() end
	local export = mode ~= "import"
	SH.out:SetShown(export)
	SH.sel:SetShown(export)
	SH.inp:SetShown(not export)
	SH.asNew:SetShown(not export)
	SH.merge:SetShown(not export)
	if export then
		SH.hint:SetText("Rucksack „" .. self:List().name .. "“ als Text. Mit Strg+C kopieren und z. B. in Discord oder im Gildenforum teilen.")
		SH.out:SetText(self:Export())
	else
		SH.hint:SetText("Exportierten Text hier mit Strg+V einfügen. Es wird nur die Liste gelesen, sonst nichts.")
		SH.inp:SetText("")
	end
	SH.frame:Show()
	SH.frame:Raise()
	if export then SH.out:SelectAll() else SH.inp.edit:SetFocus() end
end

---------------------------------------------------------------------------
-- Fenster „Immer behalten“ (seit 0.7.5): Grundeinstellung für alle Rucksäcke.
-- Oben Name tippen (Vorschläge) oder „Auswahl“ (Symbole wie „Was kommt mit?“), dann Menge mit + / −.
---------------------------------------------------------------------------
local function keepRows()
	local out = {}
	for id, n in pairs(B.db.keep) do out[#out + 1] = { id = id, n = n } end
	table.sort(out, function(a, b) return (Kit.ItemName(a.id) or "") < (Kit.ItemName(b.id) or "") end)
	return out
end
local function makeKeepRow(list)
	local r = CreateFrame("Frame", nil, list)
	r:EnableMouse(true)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ROW_H - 4, ROW_H - 4)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.del = iconButton(r, "Interface\\Buttons\\UI-StopButton", "Nicht mehr behalten", 14)
	r.del:SetPoint("RIGHT", -2, 0)
	r.del:SetScript("OnClick", function() if r.item then B:SetKeep(r.item.id, 0) end end)
	r.plus = W.Button(r, "+", 20, 20)
	r.plus:SetPoint("RIGHT", r.del, "LEFT", -8, 0)
	r.n = W.Input(r, 40, true, 5)
	r.n:SetHeight(20)
	r.n:SetJustifyH("CENTER")
	r.n:SetTextInsets(2, 2, 0, 0)
	r.n:SetPoint("RIGHT", r.plus, "LEFT", -2, 0)
	r.minus = W.Button(r, "-", 20, 20)
	r.minus:SetPoint("RIGHT", r.n, "LEFT", -2, 0)
	local function step(d)
		if not r.item then return end
		local n = B:Keep(r.item.id) + d * (IsShiftKeyDown() and 5 or 1)
		B:SetKeep(r.item.id, math.max(1, n))
	end
	r.plus:SetScript("OnClick", function() step(1) end)
	r.minus:SetScript("OnClick", function() step(-1) end)
	W.Tip(r.plus, "Mehr behalten", "Umschalt = 5 auf einmal.")
	W.Tip(r.minus, "Weniger behalten", "Umschalt = 5 auf einmal. Ganz weg: X rechts.")
	local function apply(self) if r.item then B:SetKeep(r.item.id, self:GetText()) end end
	r.n:SetScript("OnEnterPressed", function(self) apply(self) self:ClearFocus() end)
	r.n:HookScript("OnEditFocusLost", apply)
	r.name = label(r, "", "GameFontHighlight")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
	r.name:SetPoint("RIGHT", r.minus, "LEFT", -6, 0)
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("item:" .. self.item.id)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return r
end
local function fillKeepRow(r, it)
	r.icon:SetTexture(Kit.ItemIcon(it.id) or W.QUESTION)
	r.name:SetText(Kit.ColoredName(it.id))
	if not r.n:HasFocus() then r.n:SetText(tostring(it.n)) end
end
local function refreshKeep()
	if not (KP.frame and KP.frame:IsShown()) then return end
	local rows = keepRows()
	KP.list:SetData(rows)
	KP.empty:SetShown(#rows == 0)
end
local function buildKeep()
	if KP.frame then return end
	local f = W.GameFrame({
		name = "KaboomBackpackKeep",
		title = "Immer behalten",
		icon = "Interface\\Icons\\INV_Misc_Key_03",
		w = 400, h = 440,
		onClose = function() B:KeepWindow(false) end,
	})
	if ui.frame and ui.frame:IsShown() then f:SetPoint("TOPLEFT", ui.frame, "TOPRIGHT", 112, 0) else f:SetPoint("CENTER") end
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	if not f.kitReal then
		f.inset:ClearAllPoints()
		f.inset:SetPoint("TOPLEFT", 6, -62)
		f.inset:SetPoint("BOTTOMRIGHT", -8, 8)
	end
	if _G.UISpecialFrames then table.insert(_G.UISpecialFrames, "KaboomBackpackKeep") end
	local hint = label(f, "Bleibt beim „In die Bank legen“ immer in den Taschen – für alle Rucksäcke.", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", f.kitReal and 62 or 10, -34)
	hint:SetPoint("RIGHT", -12, 0)
	hint:SetWordWrap(true)
	local add = W.Input(f.inset, 200, false, 120)
	add:SetPoint("TOPLEFT", 6, -6)
	W.Placeholder(add, "Name tippen, z. B. Ankh")
	W.SearchClear(add)
	add:SetScript("OnEnterPressed", function(self)
		local id = Kit.ParseItem(self:GetText() or "")
		if id then B:SetKeep(id, math.max(1, B:Keep(id))) self:SetText("") end
		self:ClearFocus()
	end)
	if W.Suggest then
		W.Suggest(add, function(text) return B:Suggestions(text) end, function(e)
			B:SetKeep(e.value, math.max(1, B:Keep(e.value)))
			add:SetText("")
		end, 3, 0.25)
		add:HookScript("OnEditFocusGained", function() B.Call("Vorschläge", B.PrepareIndex, B) end)
	end
	local pick = W.Button(f.inset, "Auswahl …", 100, 22)
	pick:SetPoint("LEFT", add, "RIGHT", 6, 0)
	pick:SetScript("OnClick", function() B:Picker(true, "keep") end)
	W.Tip(pick, "Auswahl", "Alle üblichen Sachen als Symbole: anklicken = immer behalten.")
	local list = W.List(f.inset, ROW_H, makeKeepRow, fillKeepRow)
	list:SetPoint("TOPLEFT", 4, -36)
	list:SetPoint("BOTTOMRIGHT", -4, 6)
	KP.list = list
	KP.empty = W.Label(f.inset, "Noch nichts eingetragen.\n\nOben auf „Auswahl …“ klicken und z. B. Ankh, Gewichtsstein oder Manakeks anklicken, dann mit + und − die Menge einstellen.", "GameFontHighlight")
	KP.empty:SetPoint("TOPLEFT", 14, -50)
	KP.empty:SetPoint("RIGHT", -14, 0)
	KP.empty:SetJustifyH("LEFT")
	f:HookScript("OnShow", refreshKeep)
	KP.frame = f
end
function B:KeepWindow(show)
	if not self.db then return end
	buildKeep()
	if show == nil then show = not KP.frame:IsShown() end
	KP.frame:SetShown(show)
	if show then
		refreshKeep()
		if not next(self.db.keep) then self:Picker(true, "keep") end
	elseif PK.frame and PK.mode == "keep" then
		PK.frame:Hide()
	end
end
B:Listen("CHANGED", function() refreshKeep() end)
