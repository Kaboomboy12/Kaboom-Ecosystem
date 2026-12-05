-- Kaboom Capital · Analyse-Seite
-- Links die Liste (Gruppen nach Tags, Suche, Kauf-/Verkaufsgelegenheiten, Preiswarnungen),
-- in der Mitte Kopf, Diagramme und eigene Geschäfte, rechts "Auf einen Blick" und der typische Tag.
-- Liest nur gespeicherte Daten; kauft und verschickt nichts.
local FB = ScalableLoot
local W = FB.W
local C = W.C
local H = FB.History
local Label = W.Label

-- Kauf-/Verkaufsgelegenheiten und Preiswarnung starten zugeklappt (wie die Tag-Gruppen), seit 1.6.3
local A = { view = 1, range = 3, search = "", editing = false, checked = {}, open = {}, previews = {},
	dealsClosed = true, sellsClosed = true, alertsClosed = true }
FB.AnalyseUI = A

local LIST_WIDTH, SIDE_WIDTH = 290, 270
local ENTRY_HEIGHT = 26

-- Zeiträume der Detailansicht: step = Stunden je Balken/Punkt
local DETAIL_RANGES = {
	{ label = "Heute", step = 1 },
	{ label = "3 Tage", span = 72, step = 3 },
	{ label = "7 Tage", span = 168, step = 6 },
	{ label = "30 Tage", span = 720, step = 24 },
}
-- Zeiträume für die Prozentspalte der Liste
local LIST_SPANS = {
	{ label = "1 Std", hours = 2 }, { label = "24 Std", hours = 25 },
	{ label = "7 Tage", hours = 168 }, { label = "30 Tage", hours = 720 },
}
local NOTHING_YET = "Noch keine Daten für diesen Zeitraum.\nKaboom Capital sammelt, solange das Auktionshaus\noffen und das Kaboom-Capital-Fenster vorn ist."
local NO_TAGS = "Noch keine Tags: Optionen > Tags"
local SCROLL_NOTE = "%d–%d von %d · Mausrad hier zum Blättern"
local GREY, GREEN, RED, GOLD = "|cff9d9d9d", "|cff40ff40", "|cffff6060", "|cffffd100"

local ui = {}      -- Bausteine der Seite
local trade = {}   -- Kasten "Deine Geschäfte"
local stockInfo = {} -- Kasten "Im Zeitraum" (Bestand)
local glance = {}  -- rechts, Preis
local typical = {} -- rechts, Bestand
local form = {}     -- Editor

local function goldLook(button) button:SetLook({ 1, 0.82, 0, 0.14 }, C.gold) end
local function markDirty() A.dirtyList, A.dirtyDetail = true, true end
local function itemLabel(id) return FB.ItemName(id) or ("item:" .. id) end
local function gold(v) if v then return FB.MoneyPlain(v) end return "-" end
local function count(v) if v then return FB.Num(v) end return "-" end
local function byName(a, b) return (a.name or "") < (b.name or "") end

local function spanOf(index)
	local last = FB.HourNow()
	local def = DETAIL_RANGES[index]
	local first
	if def.span then first = last - def.span + 1 else first = last - date("*t").hour end
	if def.step > 1 then first = first - FB.HourOfDay(first) % def.step end
	return first, last, def.step
end

local function hoursOf(index)
	local first, last = spanOf(index)
	return last - first + 1
end

local function latest(id)
	local rec = H:Last(id)
	if not rec then return nil end
	return rec.p, rec.q
end

local function hourStamp(h)
	return ("%s %s"):format(FB.DAYS[FB.Weekday(h)], date("%d.%m. %H:00", h * 3600))
end

-- Gewählter Eintrag: von der Liste oder eine Vorschau aus der Suche
local function current()
	local id = A.sel
	if not id then return nil end
	return FB:FindAnalyse(id) or A.previews[id]
end

-- Tooltip mit Titel und Zeilen { Text, r, g, b, umbrechen }
local function tip(owner, title, lines)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:AddLine(title)
	for _, line in ipairs(lines) do GameTooltip:AddLine(unpack(line)) end
	GameTooltip:Show()
end
local function hideTip() GameTooltip:Hide() end
-- Zeile links gold, rechts weiß (oder eigene Farbe)
local function pair(left, right, r, g, b)
	GameTooltip:AddDoubleLine(left, right, 1, 0.82, 0, r or 1, g or 1, b or 1)
end

---------------------------------------------------------------------------
-- Suche in gespeicherten Preisen (auch Gegenstände, die nicht auf der Liste stehen)
---------------------------------------------------------------------------
local normNames = {}
local function searchName(id)
	local known = normNames[id]
	if known ~= nil then return known end
	local raw = FB.ItemName(id)
	if raw then
		known = FB.NormName(raw)
		normNames[id] = known
	end
	return known
end

function A.SearchStored(query, limit)
	limit = limit or 40
	local found, skip = {}, {}
	for _, e in ipairs(FB:Analyse()) do skip[e.itemID] = true end
	local R = FB.R
	if not R then return found end
	local sources = { R.hist, R.histNeutral, R.full, R.fullNeutral }
	for s = 1, 4 do
		for id in pairs(sources[s] or {}) do
			if type(id) == "number" and not skip[id] then
				skip[id] = true
				local name = searchName(id)
				if name and name:find(query, 1, true) then
					found[#found + 1] = id
					if #found >= limit then return found end
				end
			end
		end
	end
	return found
end

local function adopt(id)
	FB:AddAnalyse(id, FB.ItemName(id))
	A.previews[id] = nil
	if FB.QueueFavorite then FB:QueueFavorite(id) end
end

function A.AddPreview(id)
	local entry, problem = FB:AddAnalyse(id, FB.ItemName(id))
	if not entry then
		FB.Print(problem or "Konnte den Gegenstand nicht hinzufügen.")
		return
	end
	A.previews[id] = nil
	if FB.QueueFavorite then FB:QueueFavorite(id) end
	FB.Print("%s zur Liste hinzugefügt (Ohne Tag).", itemLabel(id))
	A.Select(id)
end

-- Rechtsklick-Menü eines Gegenstands
function A.ItemMenu(anchor, id)
	GameTooltip:Hide()
	local ahOpen = FB.Scan and FB.Scan.ahOpen
	local menu = {}
	if not FB:FindAnalyse(id) then
		menu[#menu + 1] = { text = "Zur Liste hinzufügen und öffnen", onClick = function() A.AddPreview(id) end }
	end
	menu[#menu + 1] = {
		text = ahOpen and "Im AH kaufen" or "Im AH kaufen (AH ist zu)", disabled = not ahOpen,
		onClick = function() FB:BuyInAH(id) end,
	}
	menu[#menu + 1] = { text = "Preiswarnung festlegen", onClick = function()
		if not FB:FindAnalyse(id) then adopt(id) end
		if A.OpenEditor then A.OpenEditor(id) end
	end }
	if FB:FindAnalyse(id) then
		menu[#menu + 1] = { text = "|cffff6060Von der Liste entfernen|r", onClick = function()
			FB:RemoveAnalyse(id)
			if A.sel == id then A.sel = nil end
			FB.Print("%s von der Liste entfernt.", itemLabel(id))
			markDirty()
		end }
	end
	W.Menu(anchor, menu, true)
end

---------------------------------------------------------------------------
-- Filter, Auswahl mit Haken, Sammelaktionen
---------------------------------------------------------------------------
local function nameMatches(e, query)
	if query == "" then return true end
	local name = FB.NormName(e.name or FB.ItemName(e.itemID) or "")
	return name:find(query, 1, true) ~= nil
end

local function passesFilter(e)
	local f = A.filterTag
	if f == "archive" then return e.archived and true or false end
	if e.archived then return false end
	if f == "untagged" then return not (e.tags and next(e.tags)) end
	if f then return (e.tags and e.tags[f]) and true or false end
	return true
end

local function visibleEntries()
	local query = FB.NormName(A.search or "")
	local out = {}
	for _, e in ipairs(FB:Analyse()) do
		if passesFilter(e) and nameMatches(e, query) then out[#out + 1] = e end
	end
	return out
end

function A.CheckedIDs()
	local ids = {}
	for _, e in ipairs(visibleEntries()) do
		if A.checked[e.itemID] then ids[#ids + 1] = e.itemID end
	end
	return ids
end

function A.CheckChanged()
	local n = #A.CheckedIDs()
	local bar = A.bulk
	if bar then
		local active = n > 0
		bar:SetShown(active)
		if ui.list then ui.list:SetPoint("BOTTOMRIGHT", -4, active and 38 or 8) end
		for _, b in ipairs(A.bottomBtns or {}) do b:SetShown(not active) end
		A.bulkTag:SetText(("Tag setzen (%d)"):format(n))
	end
	A.dirtyList = true
end

function A.SetSelectMode(on)
	A.selectMode = on and true or false
	if not on then
		wipe(A.checked)
		A.lastCheck = nil
	end
	if A.allCheck then A.allCheck:SetShown(A.selectMode) end
	local b = A.selBtn
	if b then
		if A.selectMode then
			b:SetText("Fertig")
			goldLook(b)
		else
			b:SetText("Auswählen")
			b:SetLook()
		end
	end
	A.CheckChanged()
end

function A.ClearChecks()
	wipe(A.checked)
	A.lastCheck = nil
	W.CloseMenu()
	A.CheckChanged()
end

-- Shift-Klick hakt den Bereich seit dem letzten Haken mit an
function A.ToggleCheck(id, index, on)
	local data = ui.list and ui.list.data
	if IsShiftKeyDown() and A.lastCheck and data and A.lastData == data then
		local lo, hi = A.lastCheck, index
		if lo > hi then lo, hi = hi, lo end
		for i = lo, hi do
			local e = data[i]
			if e and not e.head then A.checked[e.itemID] = on or nil end
		end
	else
		A.checked[id] = on or nil
	end
	A.lastCheck, A.lastData = index, data
	A.CheckChanged()
end

local function openTagOptions()
	FB.UI:ShowPage("Optionen")
	if FB.OptionsUI then FB.OptionsUI:Select("Tags") end
end

function A.BulkTagMenu(anchor)
	local ids = A.CheckedIDs()
	if #ids == 0 then
		A.ClearChecks()
		return
	end
	W.Menu(anchor, function()
		local menu = {}
		for _, tag in ipairs(FB:Tags()) do
			local everyone = true
			for _, id in ipairs(ids) do
				local e = FB:FindAnalyse(id)
				if not (e and e.tags and e.tags[tag.id]) then
					everyone = false
					break
				end
			end
			menu[#menu + 1] = {
				text = (everyone and "Entfernen: " or "Setzen: ") .. tag.name, checked = everyone, color = tag.color,
				onClick = function()
					for _, id in ipairs(ids) do
						local e = FB:FindAnalyse(id)
						if e then
							e.tags = e.tags or {}
							e.tags[tag.id] = (not everyone) or nil
						end
					end
					FB.Print('Tag "%s" bei %d Gegenständen %s.', tag.name, #ids, everyone and "entfernt" or "gesetzt")
					A.ClearChecks()
					FB:Fire("LISTS")
				end,
			}
		end
		if #menu == 0 then menu[1] = { text = NO_TAGS, onClick = openTagOptions } end
		return menu
	end)
end

---------------------------------------------------------------------------
-- Kurze Zahlen für die Liste, Sortierung nach Veränderung
---------------------------------------------------------------------------
function A.ShortPrice(v)
	if not v or v <= 0 then return "-" end
	if v < 10000 then return FB.MoneyPlain(v) end
	local g, s = FB.SplitMoney(v)
	if g >= 1000 then return FB.Num(g) .. "g" end
	return ("%sg %ss"):format(g, s)
end

function A.ShortPct(p)
	if not p then return "" end
	if math.abs(p) < 10 then return FB.Pct(p) end
	return ("%s%.0f %%"):format(p > 0 and "+" or "-", math.abs(p))
end

function A.GroupSort(key)
	local all = FB.opt and FB.opt.groupSort
	return all and all[key]
end

-- ohne -> größte Steigerung -> größter Fall -> ohne
function A.CycleGroupSort(key)
	local all = FB.opt.groupSort or {}
	FB.opt.groupSort = all
	local now = all[key]
	if now == nil then
		all[key] = "desc"
	elseif now == "desc" then
		all[key] = "asc"
	else
		all[key] = nil
	end
	A.dirtyList = true
end

local function pctChange(from, to) return (to - from) / from * 100 end

-- Veränderung im Zeitraum: erster gegen letzten Messwert. Gibt es nur einen Messzeitpunkt,
-- vergleicht es den aktuellen Preis mit dem ersten bekannten Tageswert am Anfang des Zeitraums.
function A.ChangeFor(id, hours, view)
	local st = H:Stats(id, hours)
	if view == 2 then
		local a, b = st.firstQ, st.lastQ
		if a and b and a > 0 and st.firstQAt ~= st.lastQAt then return pctChange(a, b) end
		return nil
	end
	local a, b = st.firstP, st.lastP
	if a and b and a > 0 and st.firstAt ~= st.lastAt then return pctChange(a, b) end
	local now = H:Price(id)
	if not now then return nil end
	local days = math.max(2, math.ceil(hours / 24) + 1)
	local daily = H:Daily(id, days)
	for d = 1, days - 1 do
		local ref = daily[d]
		if ref then
			if ref > 0 then return pctChange(ref, now) end
			return nil
		end
	end
	return nil
end

function A.SortItems(items, key)
	local dir = A.GroupSort(key)
	if not dir then return items end
	local sorted, change = {}, {}
	local hours = A.ListHours()
	for i, e in ipairs(items) do
		sorted[i] = e
		change[e] = A.ChangeFor(e.itemID, hours, A.view)
	end
	table.sort(sorted, function(a, b)
		local x, y = change[a], change[b]
		if x == y then return byName(a, b) end
		if x == nil then return false end
		if y == nil then return true end
		if dir == "desc" then return x > y end
		return x < y
	end)
	return sorted
end

-- Preiswarnungen: alle Gegenstände mit Wunschpreis; erreicht = Preis höchstens 12 Std. alt und auf/unter der Warnung
function A.Alerts()
	local rows, reached = {}, 0
	local cutoff = time() - 12 * 3600
	for _, e in ipairs(FB:Analyse()) do
		local wish = e.wish or 0
		if wish > 0 and not e.archived then
			local p, t, q = H:Price(e.itemID)
			local fresh = p and t and t >= cutoff
			local hit = fresh and p <= wish
			if hit then reached = reached + 1 end
			rows[#rows + 1] = {
				itemID = e.itemID, p = p, t = t, q = q, wish = wish, fresh = fresh, reached = hit,
				pct = p and (p - wish) / wish * 100 or nil,
			}
		end
	end
	table.sort(rows, function(a, b)
		if a.reached ~= b.reached then return a.reached == true end
		local x, y = a.pct or math.huge, b.pct or math.huge
		if x ~= y then return x < y end
		return a.itemID < b.itemID
	end)
	return rows, reached
end

---------------------------------------------------------------------------
-- Inhalt der Liste
---------------------------------------------------------------------------
local function collectGroups(matches)
	local tags = FB:Tags()
	local everything, loose, stored, perTag = {}, {}, {}, {}
	for _, t in ipairs(tags) do perTag[t.id] = {} end
	for _, e in ipairs(FB:Analyse()) do
		if matches(e) then
			if e.archived then
				stored[#stored + 1] = e
			else
				everything[#everything + 1] = e
				local tagged = false
				for tid in pairs(e.tags or {}) do
					local bucket = perTag[tid]
					if bucket then
						bucket[#bucket + 1] = e
						tagged = true
					end
				end
				if not tagged then loose[#loose + 1] = e end
			end
		end
	end
	local groups = { { key = "all", name = "Alle", items = everything } }
	for _, t in ipairs(tags) do groups[#groups + 1] = { key = t.id, name = t.name, tag = t, items = perTag[t.id] } end
	groups[#groups + 1] = { key = "untagged", name = "Ohne Tag", items = loose }
	if #stored > 0 then groups[#groups + 1] = { key = "archive", name = "Archiv", items = stored, dim = true } end
	return groups
end

local function addGroupRows(rows, groups, searching)
	for _, grp in ipairs(groups) do
		if not searching or #grp.items > 0 then
			local expanded = A.open[grp.key] or (searching and grp.key ~= "all")
			rows[#rows + 1] = { head = true, key = grp.key, name = grp.name, tag = grp.tag, n = #grp.items, open = expanded, dim = grp.dim }
			if expanded then
				for _, e in ipairs(A.SortItems(grp.items, grp.key)) do rows[#rows + 1] = e end
			end
		end
	end
end

local function addStoredMatches(rows, query)
	local ids = A.SearchStored(query, 40)
	A.previews = {}
	if #ids == 0 then return end
	local expanded = A.open.more ~= false
	rows[#rows + 1] = { head = true, key = "more", name = "Nicht auf deiner Liste", n = #ids, open = expanded, dim = true }
	if not expanded then return end
	local found = {}
	for i, id in ipairs(ids) do
		local pe = { itemID = id, name = FB.ItemName(id), tags = {}, preview = true }
		H.useFull[id] = true
		A.previews[id] = pe
		found[i] = pe
	end
	table.sort(found, byName)
	for _, pe in ipairs(found) do rows[#rows + 1] = pe end
end

local BUY = {
	flag = "deals", key = "deals", name = "Kaufgelegenheiten", section = 11,
	closed = "dealsClosed", offset = "dealOffset", max = "dealMax",
	nothing = "Nichts mindestens 10 % unter Schnitt.",
}
local SELL = {
	flag = "sells", key = "sells", name = "Verkaufsgelegenheiten", section = 7,
	closed = "sellsClosed", offset = "sellOffset", max = "sellMax", direction = "up",
	nothing = "Nichts mindestens 15 % über Schnitt.",
}

local function emptyNotes(kind, st)
	st = st or { fresh = 0, hist = 0 }
	if st.fresh == 0 then
		return { "Keine frischen Preise (höchstens 6 Std. alt).", "Öffne das AH und drücke „Alles scannen“." }
	end
	if st.hist == 0 then
		local notes = { "Noch zu wenig Verlauf für den Vergleich." }
		if not kind.direction then
			notes[2] = FB.opt.dealRange == "24h" and "Füllt sich ab morgen mit dem Komplettscan." or "Füllt sich nach ein paar Tagen Komplettscan."
		end
		return notes
	end
	return { kind.nothing, FB.Num(st.hist) .. " von " .. FB.Num(st.fresh) .. " mit frischem Preis geprüft." }
end

-- Kauf- bzw. Verkaufsgelegenheiten: 5 sichtbar, Mausrad blättert durch bis zu 25
local function addOpportunities(rows, kind)
	local found, st = H:Deals(25, FB.opt.dealRange, FB.opt.dealScope, kind.direction)
	local closed = A[kind.closed]
	rows[#rows + 1] = { head = true, [kind.flag] = true, section = kind.section, key = kind.key, name = kind.name, n = #found, open = not closed }
	if closed then return end
	local total = #found
	local maxOffset = math.max(0, total - 5)
	local offset = math.max(0, math.min(A[kind.offset] or 0, maxOffset))
	A[kind.offset], A[kind.max] = offset, maxOffset
	local sell = kind.direction and true or nil
	local last = math.min(total, offset + 5)
	for i = offset + 1, last do
		rows[#rows + 1] = { deal = found[i], sell = sell, itemID = found[i].itemID, rank = i }
	end
	if total > 5 then
		rows[#rows + 1] = { dealEmpty = true, dealScroll = true, sell = sell, text = SCROLL_NOTE:format(offset + 1, last, total) }
	end
	if total == 0 then
		for _, line in ipairs(emptyNotes(kind, st)) do rows[#rows + 1] = { dealEmpty = true, sell = sell, text = line } end
	end
end

local function addAlertRows(rows)
	local alerts, reached = A.Alerts()
	rows[#rows + 1] = { head = true, alerts = true, section = 7, key = "alerts", name = "Preiswarnung", n = reached, total = #alerts, open = not A.alertsClosed }
	if A.alertsClosed then return end
	for _, al in ipairs(alerts) do rows[#rows + 1] = { alert = al, itemID = al.itemID } end
	if #alerts == 0 then
		rows[#rows + 1] = { dealEmpty = true, text = "Noch keine Preiswarnung gesetzt." }
		rows[#rows + 1] = { dealEmpty = true, text = "Glocke am Gegenstand oder Rechtsklick > Preiswarnung." }
	end
end

local function buildTree()
	local query = FB.NormName(A.search or "")
	local searching = query ~= ""
	local rows = { { head = true, pf = true, key = "pf", name = "Portfolio" } }
	addGroupRows(rows, collectGroups(function(e) return nameMatches(e, query) end), searching)
	if searching and #query >= 2 then
		addStoredMatches(rows, query)
	else
		for id in pairs(A.previews) do
			if id ~= A.sel then A.previews[id] = nil end
		end
	end
	if not searching then
		-- Noch keine Artikel auf der Liste: Leerzeile als Puffer zwischen den Abschnitten, sonst rücken
		-- die Hinweistexte der Gelegenheiten zu dicht an die nächste Überschrift (seit 1.6.3)
		local empty = #FB:Analyse() == 0
		local function pad() if empty then rows[#rows + 1] = { spacer = true } end end
		if FB.opt.deals ~= false then
			pad()
			addOpportunities(rows, BUY)
			if not A.dealsClosed then pad() end
			addOpportunities(rows, SELL)
			if not A.sellsClosed then pad() end
		end
		addAlertRows(rows)
	end
	return rows
end

---------------------------------------------------------------------------
-- Listenzeile
---------------------------------------------------------------------------
local function hoverTint(frame, alpha)
	local t = frame:CreateTexture(nil, "HIGHLIGHT")
	t:SetAllPoints()
	t:SetColorTexture(1, 1, 1, alpha)
	return t
end

local function sortArrow(button, top)
	local t = button:CreateTexture(nil, "ARTWORK")
	t:SetTexture("Interface\\Buttons\\UI-SortArrow")
	if top then
		t:SetTexCoord(0, 0.5625, 1, 0)
	else
		t:SetTexCoord(0, 0.5625, 0, 1)
	end
	t:SetSize(9, 7)
	if top then t:SetPoint("TOP", 0, -1) else t:SetPoint("BOTTOM", 0, 1) end
	return t
end

-- kleiner Textknopf im Kopf der Gelegenheiten (Zeitraum, Liste/Alle)
local function headSwitch(row, width, onClick, title, lines)
	local b = CreateFrame("Button", nil, row)
	b:SetSize(width, 18)
	b.text = Label(b, "", "GameFontNormalSmall", "RIGHT")
	b.text:SetPoint("RIGHT", -2, 0)
	hoverTint(b, 0.12)
	b:SetScript("OnClick", function()
		onClick()
		A.dirtyList = true
	end)
	b:SetScript("OnEnter", function(self) tip(self, title, lines) end)
	b:SetScript("OnLeave", hideTip)
	return b
end

local function rowLabel(row, font, justify, right, width)
	local l = Label(row, "", font, justify)
	l:SetPoint("RIGHT", right, 0)
	if width then l:SetWidth(width) end
	l:SetWordWrap(false)
	return l
end

local function sortTip(self, row)
	local dir = row.item and A.GroupSort(row.item.key)
	local now = "Reihenfolge der Liste"
	if dir == "desc" then now = "größte Steigerung zuerst" elseif dir == "asc" then now = "größter Fall zuerst" end
	tip(self, "Nach Veränderung sortieren", {
		{ "Jetzt: " .. now, 1, 1, 1 },
		{ "Klicken wechselt: größte Steigerung, größter Fall, Liste.", 0.8, 0.8, 0.8, true },
	})
end

local function onRowWheel(self, delta)
	local it = self.item
	local paging = it and (it.deal or it.dealScroll)
	if paging and it.sell then
		if (A.sellMax or 0) > 0 then
			A.sellOffset = math.max(0, math.min(A.sellMax, (A.sellOffset or 0) - delta))
			A.dirtyList = true
		end
		return
	end
	if paging and (A.dealMax or 0) > 0 then
		A.dealOffset = math.max(0, math.min(A.dealMax, (A.dealOffset or 0) - delta))
		A.dirtyList = true
		return
	end
	local scroller = self:GetParent()
	if scroller and scroller.ScrollBy then scroller:ScrollBy(-delta * 2) end
end

local function flip(name)
	A[name] = not A[name] or nil
	A.dirtyList = true
end

local function onRowClick(self, button)
	local it = self.item
	if not it then return end
	if button == "LeftButton" and it.itemID and not it.head and FB:ShiftItem(it.itemID) then return end
	if it.pf then
		A.ShowPortfolio()
		return
	end
	if it.spacer or it.dealEmpty then return end
	if it.deals then return flip("dealsClosed") end
	if it.sells then return flip("sellsClosed") end
	if it.alerts then return flip("alertsClosed") end
	local right = button == "RightButton"
	if it.alert or it.deal then
		-- Gelegenheit, die nicht auf der Liste steht: nichts still hinzufügen, sondern das Menü zeigen
		if right or (it.deal and not FB:FindAnalyse(it.itemID)) then
			A.ItemMenu(self, it.itemID)
		else
			A.Select(it.itemID)
		end
		return
	end
	if it.head then
		if it.key == "more" then
			A.open.more = false
		else
			A.open[it.key] = not A.open[it.key] or nil
		end
		A.dirtyList = true
		return
	end
	A.sel = it.itemID
	A.pf = false
	A.editing, A.editID = false, nil
	markDirty()
	if right then A.ItemMenu(self, it.itemID) end
end

local ROW_TIPS = {
	portfolio = { "Portfolio", { { "Gesamtwert deiner Bestände (Taschen, Bank, eigene Auktionen) aller Charaktere.", 1, 1, 1, true } } },
	alerts = { "Preiswarnung", { { "Alle Gegenstände mit Preiswarnung: Spalten Preiswarnung, aktueller Preis und Abstand. Erreichte Warnungen (Preis höchstens 12 Std. alt und auf oder unter der Warnung) stehen oben, hell hinterlegt und grün. Festlegen: Glocke am Gegenstand oder Rechtsklick > Preiswarnung festlegen. Es wird nichts gekauft und nichts verschickt.", 1, 1, 1, true } } },
	sells = { "Verkaufsgelegenheiten", {
		{ "Gegenstände, deren Preis jetzt ungewöhnlich hoch über dem Schnitt der letzten 24 Std oder 7 Tage liegt (rechts umschaltbar). Was du besitzt (Taschen, Bank, Post aller Charaktere), steht oben, mit dem möglichen Erlös nach 5 % AH-Gebühr. „Liste“ prüft deine Gegenstände und deinen Bestand, „Alle“ zusätzlich wertvolle Gegenstände aus dem Komplettscan. Es wird nichts verkauft.", 1, 1, 1, true },
		{ "Bedingungen: Preis höchstens 6 Std. alt, mindestens 5 im Angebot, mindestens 10 Silber, mindestens 15 % über Schnitt (bei „Alle“ 30 %). Ein hoher Preis bei wenig Angebot kann schnell wieder fallen.", 0.8, 0.8, 0.8, true },
	} },
	deals = { "Kaufgelegenheiten", {
		{ "Bis zu 25 Gegenstände, deren Preis jetzt am stärksten unter dem Schnitt der letzten 24 Std oder 7 Tage liegt (rechts umschaltbar). 5 sind sichtbar, mit dem Mausrad über den Einträgen blätterst du weiter. „Liste“ prüft deine Gegenstände, „Alle“ zusätzlich wertvolle Gegenstände aus dem Komplettscan. Grundlage sind deine eigenen Scans (Liste und Komplettscan). Fehlt eigener Verlauf, nimmt es am Fraktions-AH den Verlauf aus Auctionator (nur lesen).", 1, 1, 1, true },
		{ "Bedingungen: Preis höchstens 6 Std. alt, mindestens 5 im Angebot und im Schnitt 10, mindestens 10 Silber, mindestens 10 % unter Schnitt. Verlauf: bei 7 Tagen mindestens 4 Tage, bei 24 Std mindestens 2 Stunden aus der Liste, ein Komplettscan von gestern oder ein Auctionator-Tag von gestern.", 0.8, 0.8, 0.8, true },
	} },
}

local function rowTipKind(it)
	if it.pf then return "portfolio" end
	if it.spacer then return "none" end
	if it.alerts then return "alerts" end
	if it.sells or (it.dealEmpty and it.sell) then return "sells" end
	if it.deals or it.dealEmpty then return "deals" end
	if it.head then return "none" end
end

local function signedPct(p) return (p > 0 and "+" or "") .. A.ShortPct(p):gsub("^%+", "") end

local function alertTipLines(al)
	GameTooltip:AddLine(" ")
	pair("Jetzt", al.p and FB.MoneyPlain(al.p) or "-")
	pair("Preiswarnung bei", FB.MoneyPlain(al.wish))
	if al.pct then
		local text = ("%.1f"):format(al.pct):gsub("%.", ",")
		pair("Abstand", (al.pct > 0 and "+" or "") .. text .. " %")
	end
	if al.reached then
		GameTooltip:AddLine("Preiswarnung erreicht!", 0.25, 1, 0.25)
	elseif not al.fresh then
		GameTooltip:AddLine("Kein aktueller Preis (älter als 12 Std.).", 0.6, 0.6, 0.6)
	end
	pair("Im Angebot", FB.Num(al.q or 0) .. " St.")
	if al.t then pair("Stand", FB.Ago(time() - al.t)) end
	GameTooltip:AddLine("Klick: öffnen · Rechtsklick: Im AH kaufen oder Warnung ändern", 0.6, 0.6, 0.6, true)
end

local function dealTipLines(d)
	GameTooltip:AddLine(" ")
	pair("Jetzt", FB.MoneyPlain(d.p))
	local basis = FB.opt.dealRange == "24h" and "Schnitt 24 Std" or ("Schnitt " .. d.days .. " Tage")
	if d.src == "auc" then basis = basis .. " (Auctionator)" end
	pair(basis, FB.MoneyPlain(d.ref))
	pair("Im Angebot", FB.Num(d.q or 0) .. " St.")
	if d.sell then
		pair("Über Schnitt", "+" .. (A.ShortPct(d.drop):gsub("^%+", "")), 0.25, 1, 0.25)
		if d.own then
			pair("Dein Bestand", FB.Num(d.own) .. " St.")
			pair("Erlös nach 5 % Gebühr", FB.MoneyPlain(d.proceeds))
		else
			GameTooltip:AddLine("Nicht in deinem Bestand.", 0.6, 0.6, 0.6)
		end
	end
	local hint = "Nicht auf deiner Liste. Klick: Menü (zur Liste hinzufügen, Im AH kaufen)"
	if FB:FindAnalyse(d.itemID) then hint = "Klick: öffnen · Rechtsklick: Menü" end
	GameTooltip:AddLine(hint, 0.6, 0.6, 0.6, true)
end

local function onRowEnter(self)
	local it = self.item
	if not it then return end
	local kind = rowTipKind(it)
	if kind == "none" then return end
	if kind then
		local t = ROW_TIPS[kind]
		tip(self, t[1], t[2])
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(it.itemID)
	if it.alert then alertTipLines(it.alert) end
	if it.deal then dealTipLines(it.deal) end
	GameTooltip:Show()
end

local function makeRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r.bg = W.Fill(r, C.rowAlt)
	hoverTint(r, 0.06)
	r.headEdge = CreateFrame("Frame", nil, r)
	r.headEdge:SetAllPoints()
	W.Edge(r.headEdge, C.boxEdge)

	r.arrow = Label(r, "", "GameFontNormal")
	r.arrow:SetPoint("LEFT", 8, 0)
	r.arrow:SetWidth(12)
	r.headText = Label(r, "", "GameFontNormal")
	r.headText:SetPoint("LEFT", r.arrow, "RIGHT", 4, 0)
	r.headText:SetPoint("RIGHT", -62, 0)
	r.headText:SetWordWrap(false)
	r.headCount = Label(r, "", "GameFontDisableSmall", "RIGHT")
	r.headCount:SetPoint("RIGHT", -8, 0)

	local sort = CreateFrame("Button", nil, r)
	r.sort = sort
	sort:SetSize(16, 18)
	sort:SetPoint("RIGHT", r.headCount, "LEFT", -6, 0)
	sort.up = sortArrow(sort, true)
	sort.down = sortArrow(sort, false)
	hoverTint(sort, 0.12)
	sort:SetScript("OnClick", function()
		local it = r.item
		if it and it.head and not it.pf then A.CycleGroupSort(it.key) end
	end)
	sort:SetScript("OnEnter", function(self) sortTip(self, r) end)
	sort:SetScript("OnLeave", hideTip)

	r.note = Label(r, "", "GameFontDisableSmall")
	r.note:SetPoint("LEFT", 12, 0)
	r.note:SetPoint("RIGHT", -6, 0)
	r.note:SetWordWrap(false)
	r.note:Hide()

	r.range = headSwitch(r, 56, function() FB.opt.dealRange = FB.opt.dealRange == "24h" and "7d" or "24h" end,
		"Vergleich umschalten", { { "Klicken wechselt zwischen 24 Std und 7 Tagen. Verglichen wird der Preis jetzt mit dem Schnitt im gewählten Zeitraum.", 1, 1, 1, true } })
	r.range:SetPoint("RIGHT", -6, 0)
	r.range:Hide()
	r.scope = headSwitch(r, 42, function() FB.opt.dealScope = FB.opt.dealScope == "all" and "list" or "all" end,
		"Liste oder alle Gegenstände", {
			{ "Liste: nur deine Gegenstände, ab 10 % unter Schnitt.", 1, 1, 1, true },
			{ "Alle: zusätzlich alles aus dem Komplettscan, aber nur wertvolle Sachen (Schnitt mindestens 10 Gold, nicht grau) mit mindestens 30 % Preissturz. Bei Ausrüstung unterscheidet der Preis keine Gegenstandsstufen, also vor dem Kauf genau ansehen.", 0.8, 0.8, 0.8, true },
		})
	r.scope:SetPoint("RIGHT", r.range, "LEFT", -2, 0)
	r.scope:Hide()

	r.check = W.Check(r, "")
	r.check:SetPoint("LEFT", 14, 0)
	r.check:SetHitRectInsets(-3, -3, -4, -4)
	r.check:SetScript("OnClick", function(self)
		local it = r.item
		if it and not it.head then A.ToggleCheck(it.itemID, r.index, self:GetChecked()) end
	end)

	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(20, 20)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.name = Label(r, "", "GameFontHighlightSmall")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.name:SetPoint("RIGHT", -120, 0)
	r.name:SetWordWrap(false)
	r.value = rowLabel(r, "GameFontHighlightSmall", "RIGHT", -54, 64)
	r.change = rowLabel(r, "GameFontHighlightSmall", "RIGHT", -4, 50)
	r.extra = rowLabel(r, "GameFontHighlightSmall", "RIGHT", -118, 56)
	r.extra:Hide()

	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", onRowWheel)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetScript("OnClick", onRowClick)
	r:SetScript("OnEnter", onRowEnter)
	r:SetScript("OnLeave", hideTip)
	return r
end

local function anchorSection(r, top)
	for _, part in ipairs({ r.bg, r.headEdge }) do
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", 0, -top)
		part:SetPoint("BOTTOMRIGHT", 0, 0)
	end
end

local BLANK_HIDE = { "headEdge", "arrow", "headCount", "sort", "range", "scope", "icon", "name", "value", "change", "check", "headText" }
local HEAD_PARTS = { "headEdge", "arrow", "headText", "headCount" }
local ITEM_PARTS = { "icon", "name", "value", "change" }
local OPPORTUNITY_LOOK = {
	deals = { bg = { 0.10, 0.22, 0.30, 0.95 }, title = "|cff7fd4ffKaufgelegenheiten|r" },
	sells = { bg = { 0.12, 0.26, 0.12, 0.95 }, title = "|cff8fe08fVerkaufsgelegenheiten|r" },
}

local function headTitle(e)
	if e.tag then return FB.TagColorCode(e.tag) .. e.name .. "|r" end
	if e.dim then return GREY .. e.name .. "|r" end
	return e.name
end

local function fillHead(r, e)
	if e.pf then
		local on = A.PortfolioOn and A.PortfolioOn()
		r.bg:SetColorTexture(unpack(on and C.rowSel or C.head))
		r.arrow:SetText("")
		r.headText:SetText("|cffffd100Portfolio|r")
		local P = FB.PortfolioUI
		local total = P and P.lastTotal
		r.headCount:SetText(total and (FB.Num(total / 10000) .. "g") or "")
		return
	end
	r.headText:SetPoint("RIGHT", r, "RIGHT", -62, 0)
	if e.deals or e.sells then r.headText:SetPoint("RIGHT", r.scope, "LEFT", -4, 0) end
	r.bg:SetColorTexture(unpack(C.head))
	r.arrow:SetText(e.open and "-" or "+")
	r.headText:SetText(headTitle(e))
	r.headCount:SetText(e.n)
	if e.alerts then
		r.bg:SetColorTexture(0.30, 0.20, 0.07, 0.95)
		r.headText:SetText("|cffffb347Preiswarnung|r")
		local hits = e.n > 0 and (GREEN .. e.n .. "|r") or "0"
		r.headCount:SetText(hits .. GREY .. " / " .. (e.total or 0) .. "|r")
		r.sort:Hide()
		return
	end
	local look = (e.sells and OPPORTUNITY_LOOK.sells) or (e.deals and OPPORTUNITY_LOOK.deals)
	if look then
		r.bg:SetColorTexture(unpack(look.bg))
		r.headText:SetText(look.title)
		r.headCount:SetText("")
		r.sort:Hide()
		r.range:Show()
		r.range.text:SetText(FB.opt.dealRange == "24h" and "24 Std" or "7 Tage")
		r.scope:Show()
		r.scope.text:SetText(FB.opt.dealScope == "all" and "|cffff9933Alle|r" or "Liste")
		return
	end
	-- Sortierpfeile: beide blass = Reihenfolge der Liste, sonst nur der aktive
	local dir = A.GroupSort(e.key)
	local s = r.sort
	s.up:SetShown(dir ~= "desc")
	s.down:SetShown(dir ~= "asc")
	s.up:SetAlpha(dir and 1 or 0.45)
	s.down:SetAlpha(dir and 1 or 0.45)
	if dir ~= "asc" then s.down:SetPoint("BOTTOM", 0, dir == "desc" and 5 or 1) end
	if dir ~= "desc" then s.up:SetPoint("TOP", 0, dir == "asc" and -5 or -1) end
end

local function showExtra(r, text)
	r.name:SetPoint("RIGHT", -176, 0)
	r.extra:Show()
	r.extra:SetText(text)
end

local function fillAlert(r, al)
	r.check:Hide()
	r.bg:SetColorTexture(unpack(al.reached and C.rowSel or C.rowAlt))
	showExtra(r, GOLD .. A.ShortPrice(al.wish) .. "|r")
	if al.p then
		local price = A.ShortPrice(al.p)
		if not al.fresh then price = GREY .. price .. "|r" end
		r.value:SetText(price)
	else
		r.value:SetText("-")
	end
	if al.pct then
		r.change:SetText((al.reached and GREEN or GREY) .. signedPct(al.pct) .. "|r")
	else
		r.change:SetText("")
	end
end

local function qualityName(id, name)
	local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
	local col = q and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[q]
	if col and col.hex then return col.hex .. name .. "|r" end
	return name
end

local function fillDeal(r, e, id)
	local d = e.deal
	r.check:Hide()
	r.bg:SetColorTexture(unpack(C.rowAlt))
	r.value:SetText(A.ShortPrice(d.p))
	if e.sell then
		r.change:SetText(GREEN .. "+" .. (A.ShortPct(d.drop):gsub("^%+", "")) .. "|r")
		if d.own then showExtra(r, GOLD .. A.ShortPrice(d.proceeds) .. "|r") end
	else
		r.change:SetText(RED .. A.ShortPct(d.drop) .. "|r")
	end
	local name = qualityName(id, e.name or FB.ItemName(id) or ("item:" .. id))
	r.name:SetText((d.extra and (GREY .. "+|r ") or "") .. name)
end

local function fillTracked(r, id)
	local price, qty = latest(id)
	if A.view == 2 then
		r.value:SetText(qty and FB.Num(qty) or "-")
	else
		r.value:SetText(A.ShortPrice(price))
	end
	local p = A.ChangeFor(id, A.ListHours(), A.view)
	if not p then
		r.change:SetText(GREY .. "–|r")
		return
	end
	local col = GREY
	if math.abs(p) >= 0.05 then col = p > 0 and GREEN or RED end
	r.change:SetText(col .. A.ShortPct(p) .. "|r")
end

local function fillItem(r, e)
	local id = e.itemID
	if not e.name or e.name:find("^item:") then e.name = FB.ItemName(id) or e.name end
	r.icon:ClearAllPoints()
	if A.selectMode then
		r.icon:SetPoint("LEFT", r.check, "RIGHT", 6, 0)
	else
		r.icon:SetPoint("LEFT", 18, 0)
	end
	r.icon:SetTexture(FB.ItemIcon(id) or W.QUESTION)
	r.name:SetText(e.name or ("item:" .. id))
	local selected = A.sel == id and not (A.PortfolioOn and A.PortfolioOn())
	r.bg:SetColorTexture(unpack(selected and C.rowSel or C.rowAlt))
	r.check:SetChecked(A.checked[id] and true or false)
	if e.alert then return fillAlert(r, e.alert) end
	if e.deal then return fillDeal(r, e, id) end
	fillTracked(r, id)
end

local function fillRow(r, e)
	local top = e.section or 0
	anchorSection(r, top)
	r.arrow:SetPoint("LEFT", 8, -top / 2)
	r.headCount:SetPoint("RIGHT", -8, -top / 2)
	r.range:SetPoint("RIGHT", -6, -top / 2)
	r.extra:Hide()
	r.name:SetPoint("RIGHT", -120, 0)
	if e.spacer or e.dealEmpty then
		for _, k in ipairs(BLANK_HIDE) do r[k]:Hide() end
		r.bg:SetColorTexture(0, 0, 0, 0)
		r.note:SetShown(e.dealEmpty and true or false)
		r.note:SetText(e.text or "")
		return
	end
	r.note:Hide()
	local head = e.head and true or false
	for _, k in ipairs(HEAD_PARTS) do r[k]:SetShown(head) end
	r.sort:SetShown(head and not e.pf)
	r.range:Hide()
	r.scope:Hide()
	for _, k in ipairs(ITEM_PARTS) do r[k]:SetShown(not head) end
	r.check:SetShown(not head and A.selectMode)
	if head then fillHead(r, e) else fillItem(r, e) end
end

---------------------------------------------------------------------------
-- Filter-Chips (Alle, Ohne, Tags, Archiv)
---------------------------------------------------------------------------
local chipButtons = {}

local function validateFilter(archived)
	local f = A.filterTag
	if f and f ~= "archive" and f ~= "untagged" and not FB:TagByID(f) then A.filterTag = nil end
	if A.filterTag == "archive" and archived == 0 then A.filterTag = nil end
end

local function chipEntries(archived)
	local untagged = 0
	for _, e in ipairs(FB:Analyse()) do
		if not e.archived and not (e.tags and next(e.tags)) then untagged = untagged + 1 end
	end
	local entries = { { name = "Alle" }, { id = "untagged", name = ("Ohne (%d)"):format(untagged) } }
	for _, t in ipairs(FB:Tags()) do entries[#entries + 1] = { id = t.id, name = t.name, color = t.color } end
	if archived > 0 then entries[#entries + 1] = { id = "archive", name = ("|cff9d9d9dArchiv (%d)|r"):format(archived) } end
	return entries
end

local layoutChips
local function pickFilter(id)
	if A.filterTag ~= id then A.ClearChecks() end
	A.filterTag = id
	ui.list.offset = 0
	layoutChips()
	A.dirtyList = true
end

function layoutChips()
	for _, b in ipairs(chipButtons) do b:Hide() end
	local archived = FB:ArchivedCount()
	validateFilter(archived)
	local width = ui.chips:GetWidth()
	if not width or width < 50 then width = LIST_WIDTH - 20 end
	local x, y, line = 0, 0, 1
	for i, chip in ipairs(chipEntries(archived)) do
		local b = chipButtons[i]
		if not b then
			b = W.Button(ui.chips, "", 40, 18)
			chipButtons[i] = b
		end
		b:SetText(chip.color and (FB.TagColorCode(chip) .. chip.name .. "|r") or chip.name)
		local w = (b:GetFontString():GetStringWidth() or 30) + 16
		b:SetWidth(w)
		if x > 0 and x + w > width then x, y, line = 0, y - 21, line + 1 end
		if line <= 2 then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", x, y)
			if A.filterTag == chip.id then goldLook(b) else b:SetLook() end
			b:SetScript("OnClick", function() pickFilter(chip.id) end)
			b:Show()
			x = x + w + 4
		end
	end
end

---------------------------------------------------------------------------
-- Linke Spalte
---------------------------------------------------------------------------
local function bulkButton(bar, text, rightEdge, onClick, tipText)
	local b = W.Button(bar, text, 10, 24)
	if rightEdge then b:SetPoint("RIGHT", bar, "LEFT", rightEdge, 0) else b:SetPoint("RIGHT") end
	b:SetScript("OnClick", onClick)
	if tipText then W.Tip(b, text, tipText) end
	return b
end

local function archiveChecked()
	local ids = A.CheckedIDs()
	local allStored = true
	for _, id in ipairs(ids) do
		local e = FB:FindAnalyse(id)
		if e and not e.archived then allStored = false end
	end
	for _, id in ipairs(ids) do FB:SetArchived(id, not allStored) end
	A.ClearChecks()
end

local function buildList(box)
	W.Title(box, "Gegenstände")
	ui.listHead = Label(box, "", "GameFontDisableSmall", "RIGHT")
	ui.listHead:SetPoint("TOPRIGHT", -10, -11)

	local search = W.Input(box, 10)
	search:SetPoint("TOPLEFT", 8, -30)
	search:SetPoint("TOPRIGHT", -8, -30)
	FB.TT.search = search
	search:SetScript("OnTextChanged", function(self)
		local text = self:GetText() or ""
		if text ~= A.search then A.ClearChecks() end
		A.search = text
		if ui.list then ui.list.offset = 0 end
		A.dirtyList = true
	end)
	W.Placeholder(search, "Suchen ...")
	if W.SearchClear then W.SearchClear(search) end

	local labels = {}
	for i, s in ipairs(LIST_SPANS) do labels[i] = s.label end
	local spanSeg = W.Seg(box, labels, function(i)
		A.listRange = i
		if FB.opt then FB.opt.listRange = i end
		A.dirtyList = true
	end, { 48, 54, 56, 60 })
	spanSeg:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
	A.listRange = (FB.opt and FB.opt.listRange) or 3
	spanSeg:Select(A.listRange)
	W.Tip(spanSeg, "Zeitraum der Liste", "Für welchen Zeitraum die Prozent-Veränderung rechts in der Liste gilt.")
	A.listSeg, FB.TT.listSeg = spanSeg, spanSeg
	A.ListHours = function() return LIST_SPANS[A.listRange or 3].hours end

	local chips = CreateFrame("Frame", nil, box)
	ui.chips, FB.TT.chips = chips, chips
	chips:SetPoint("TOPLEFT", 8, -58)
	chips:SetPoint("TOPRIGHT", -8, -58)
	chips:SetHeight(40)
	chips:SetScript("OnSizeChanged", layoutChips)
	chips:Hide()

	-- Leiste für angehakte Gegenstände (ersetzt unten die Knöpfe, solange etwas angehakt ist)
	local bar = CreateFrame("Frame", nil, box)
	bar:SetPoint("BOTTOMLEFT", 8, 8)
	bar:SetPoint("BOTTOMRIGHT", -8, 8)
	bar:SetHeight(24)
	bar:Hide()
	A.bulk = bar
	local tagB = bulkButton(bar, "Tag setzen", 104, function(self) A.BulkTagMenu(self) end, "Tag für alle angehakten Gegenstände an- oder abschalten.")
	tagB:SetPoint("LEFT")
	local archB = bulkButton(bar, "Archivieren", 194, archiveChecked, "Alle angehakten Gegenstände ins Archiv legen (oder zurückholen, wenn alle schon im Archiv sind).")
	archB:SetPoint("LEFT", tagB, "RIGHT", 4, 0)
	local clearB = bulkButton(bar, "Abwählen", nil, function() A.ClearChecks() end)
	clearB:SetPoint("LEFT", archB, "RIGHT", 4, 0)
	A.bulkTag = tagB
	A.bottomBtns = {}

	local selB = W.Button(box, "Auswählen", 74, 18)
	selB:SetPoint("TOPRIGHT", ui.listHead, "TOPLEFT", -8, 3)
	selB:SetScript("OnClick", function() A.SetSelectMode(not A.selectMode) end)
	W.Tip(selB, "Auswählen", "Blendet Haken vor den Gegenständen ein, um mehrere auf einmal zu taggen oder zu archivieren.")
	A.selBtn, FB.TT.selBtn = selB, selB

	local all = W.Check(box, "")
	all:SetPoint("RIGHT", selB, "LEFT", -8, 0)
	all:Hide()
	all:SetScript("OnClick", function(self)
		if self:GetChecked() then
			for _, e in ipairs(visibleEntries()) do A.checked[e.itemID] = true end
		else
			wipe(A.checked)
		end
		A.CheckChanged()
	end)
	W.Tip(all, "Alle anhaken", "Hakt alle Gegenstände an, die gerade in der Liste stehen (Suche und Tag-Filter gelten). Shift-Klick auf einen Haken hakt einen ganzen Bereich an.")
	A.allCheck = all

	local list = W.List(box, ENTRY_HEIGHT, makeRow, fillRow)
	ui.list, FB.TT.list = list, list
	list:SetPoint("TOPLEFT", spanSeg, "BOTTOMLEFT", 0, -6)
	list:SetPoint("BOTTOMRIGHT", -4, 8)
	A.emptyList = Label(box, "Noch leer.\n\nSetz im Auktionshaus einen Stern\nbei einem Gegenstand, dann erscheint\ner hier automatisch.", "GameFontDisableSmall", "CENTER")
	A.emptyList:SetPoint("TOP", list, "TOP", 0, -30)
end

---------------------------------------------------------------------------
-- Editor (Gegenstand anlegen / Preiswarnung)
---------------------------------------------------------------------------
local saveQueued = false

local function editorItem(id, name)
	form.item = id
	form.itemName = nil
	if not id then return end
	form.itemName = name or FB.ItemName(id)
	FB.RequestItem(id)
	if form.itemName then form.input:SetText(form.itemName) end
	form.msg:SetText("")
end

local function editorResolve()
	local text = strtrim(form.input:GetText() or "")
	if text == "" then return editorItem(nil) end
	if form.item and text == form.itemName then return end
	form.item = nil
	W.Resolve(text, function(id, name)
		editorItem(id, name)
		if saveQueued then
			saveQueued = false
			if form.Commit then form.Commit() end
		end
	end, function(why)
		saveQueued = false
		form.msg:SetText(why)
	end, function()
		form.msg:SetText("Suche im Auktionshaus ...")
	end)
end

function A.OpenEditor(id)
	if not form.frame then return end
	local e = id and FB:FindAnalyse(id)
	saveQueued = false
	A.editing = true
	A.editID = e and e.itemID or nil
	if e then
		editorItem(e.itemID, e.name)
		form.input:SetText(e.name or itemLabel(e.itemID))
		form.price:Set(e.wish)
		form.msg:SetText("")
		form.input:Disable()
		form.input:SetAlpha(0.6)
	else
		editorItem(nil)
		form.input:SetText("")
		form.price:Set(0)
		form.msg:SetText("Gegenstand: Shift-Klick, hineinziehen oder Name.")
		form.input:Enable()
		form.input:SetAlpha(1)
	end
	markDirty()
	if not e then form.input:SetFocus() end
end

local function closeEditor()
	saveQueued = false
	A.editing, A.editID = false, nil
	form.input:ClearFocus()
	markDirty()
end

function form.Commit()
	form.input:ClearFocus()
	if not form.item then editorResolve() end
	if not form.item then
		if W.Resolving() then
			saveQueued = true
			form.msg:SetText("Suche im Auktionshaus ... wird danach gespeichert.")
		else
			form.msg:SetText("Erst einen Gegenstand wählen (Shift-Klick).")
		end
		return
	end
	local e = FB:FindAnalyse(form.item)
	if not e then
		local why
		e, why = FB:AddAnalyse(form.item, form.itemName)
		if not e then
			form.msg:SetText(RED .. (why or "") .. "|r")
			return
		end
	end
	local wish = form.price:Get()
	if wish > 0 then e.wish = wish else e.wish = nil end
	e.archived = nil
	A.sel = e.itemID
	closeEditor()
	FB:Fire("LISTS")
end

function A.RefreshEditor()
	if not form.frame then return end
	local id = form.item
	local existing = A.editID ~= nil
	form.caption:SetText(existing and "Gegenstand bearbeiten" or "Gegenstand anlegen")
	form.picture:SetTexture((id and FB.ItemIcon(id)) or W.QUESTION)
	if id then
		form.heading:SetText(FB.ItemName(id) or form.itemName or ("item:" .. id))
	else
		form.heading:SetText(GREY .. "Neuer Gegenstand|r")
	end
	form.saveButton:SetText(existing and "Speichern" or "Anlegen")
end

-- Rahmen mit Symbol (Kopf der Mitte und Editor)
local function iconBox(parent, size, x, y)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f:SetPoint("TOPLEFT", x, y)
	W.Edge(f, C.btnEdge)
	return f
end

local function iconInside(f)
	local t = f:CreateTexture(nil, "ARTWORK")
	t:SetPoint("TOPLEFT", 1, -1)
	t:SetPoint("BOTTOMRIGHT", -1, 1)
	t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return t
end

local function buildEditor(box)
	local LEFT, LABEL_W = 12, 92
	local FIELD_X = LEFT + LABEL_W + 10
	local f = CreateFrame("Frame", nil, box)
	f:SetAllPoints()
	f:Hide()
	form.frame = f
	form.caption = W.Title(f, "Gegenstand anlegen")
	local frameIcon = iconBox(f, 42, LEFT, -30)
	form.picture = iconInside(frameIcon)
	form.heading = Label(f, "", "GameFontHighlightLarge")
	form.heading:SetPoint("LEFT", frameIcon, "RIGHT", 10, 0)
	form.heading:SetPoint("RIGHT", -LEFT, 0)
	form.heading:SetWordWrap(false)
	local function caption(y, text)
		Label(f, text, "GameFontNormal", "RIGHT"):SetPoint("TOPRIGHT", f, "TOPLEFT", LEFT + LABEL_W, y - 4)
	end

	caption(-86, "Name")
	form.input = W.Input(f, 196)
	form.input:SetPoint("TOPLEFT", FIELD_X, -82)
	form.input:SetScript("OnEditFocusLost", function(self)
		self:SetEdge(C.inputEdge)
		editorResolve()
	end)
	form.input:SetScript("OnTextChanged", function(self, user)
		if user and form.item and self:GetText() ~= form.itemName then form.item = nil end
	end)
	W.AcceptLinks(form.input, function(id, name) editorItem(id, name) end)

	caption(-116, "Preiswarnung")
	form.price = W.MoneyInput(f)
	form.price:SetPoint("TOPLEFT", FIELD_X, -112)
	local help = Label(f, "Liegt der Preis auf oder unter diesem Wert, erscheint der Gegenstand links unter „Preiswarnung“. Im Preis-Graph als gestrichelte Linie. Darf leer bleiben.", "GameFontDisableSmall")
	help:SetPoint("TOPLEFT", FIELD_X, -140)
	help:SetPoint("RIGHT", -LEFT, 0)

	form.saveButton = W.Button(f, "Anlegen", 120, 24)
	form.saveButton:SetPoint("TOPLEFT", FIELD_X, -164)
	goldLook(form.saveButton)
	form.saveButton:SetScript("OnClick", form.Commit)
	local cancel = W.Button(f, "Abbrechen", 90, 24)
	cancel:SetPoint("LEFT", form.saveButton, "RIGHT", 4, 0)
	cancel:SetScript("OnClick", closeEditor)
	form.msg = Label(f, "", "GameFontDisableSmall")
	form.msg:SetPoint("TOPLEFT", LEFT, -198)
	form.msg:SetPoint("RIGHT", -LEFT, 0)
end

---------------------------------------------------------------------------
-- Mitte
---------------------------------------------------------------------------
local function tagMenu(self)
	local e = current()
	if not e then return end
	W.Menu(self, function()
		local menu = {}
		for _, tag in ipairs(FB:Tags()) do
			menu[#menu + 1] = {
				text = tag.name, checked = (e.tags and e.tags[tag.id]) and true or false, color = tag.color, keepOpen = true,
				onClick = function()
					e.tags = e.tags or {}
					e.tags[tag.id] = (not e.tags[tag.id]) or nil
					FB:Fire("LISTS")
				end,
			}
		end
		if #menu == 0 then menu[1] = { text = NO_TAGS, onClick = openTagOptions } end
		return menu
	end)
end

local function editCurrent()
	local e = current()
	if e and A.OpenEditor then A.OpenEditor(e.itemID) end
end

local function bellTip(self)
	local e = current()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Preiswarnung")
	if e and (e.wish or 0) > 0 then
		pair("Aktuell bei", FB.MoneyPlain(e.wish))
	else
		GameTooltip:AddLine("Noch keine gesetzt.", 0.6, 0.6, 0.6)
	end
	GameTooltip:AddLine("Klicken zum Festlegen oder Ändern.", 1, 1, 1, true)
	GameTooltip:Show()
end

local function removeClick(self)
	local e = current()
	if not e then return end
	if self.armed and GetTime() - self.armed < 3 then
		self.armed = nil
		FB:RemoveAnalyse(e.itemID)
		A.sel = nil
		markDirty()
		return
	end
	self.armed = GetTime()
	self:SetText("Sicher?")
	C_Timer.After(3, function()
		self.armed = nil
		self:SetText("Entfernen")
	end)
end

local function infoPanel(box)
	local p = CreateFrame("Frame", nil, box)
	p:SetPoint("BOTTOMLEFT", 10, 42)
	p:SetPoint("BOTTOMRIGHT", -10, 42)
	p:SetHeight(112)
	W.Fill(p, C.input)
	W.Edge(p, C.inputEdge)
	return p
end

local function leftCaption(parent, y, text)
	local l = Label(parent, text, "GameFontDisableSmall")
	l:SetPoint("TOPLEFT", 10, y)
	return l
end

local TRADE_COLUMNS = { { "Stück", 0.46 }, { "Gold", 0.72 }, { "Ø je Stück", 0.98 } }

local function buildTradeBox(box)
	local p = infoPanel(box)
	ui.tradeBox = p
	Label(p, "Deine Geschäfte", "GameFontNormalSmall"):SetPoint("TOPLEFT", 10, -8)
	trade.since = Label(p, "", "GameFontDisableSmall", "RIGHT")
	trade.since:SetPoint("TOPRIGHT", -10, -8)
	trade.cols = {}
	for k, col in ipairs(TRADE_COLUMNS) do
		trade.cols[k] = Label(p, col[1], "GameFontDisableSmall", "RIGHT")
		trade.cols[k]:SetWidth(110)
	end
	trade.rows = {}
	for r, caption in ipairs({ "Eingekauft", "Verkauft", "Gewinn je Stück" }) do
		local y = -28 - r * 17
		local row = { label = leftCaption(p, y, caption), v = {}, y = y }
		for k = 1, 3 do
			row.v[k] = Label(p, "", "GameFontHighlightSmall", "RIGHT")
			row.v[k]:SetWidth(130)
		end
		trade.rows[r] = row
	end
	trade.note = Label(p, "Verkauf nach Gebühr · Verkäufe aus der Auktionshaus-Post", "GameFontDisableSmall")
	trade.note:SetPoint("BOTTOMLEFT", 10, 6)
	-- Spalten nach Breite des Kastens ausrichten
	local function placeColumns(self)
		local w = self:GetWidth() or 0
		if w < 50 then return end
		for k, col in ipairs(TRADE_COLUMNS) do
			local x = w * col[2] - 10
			trade.cols[k]:ClearAllPoints()
			trade.cols[k]:SetPoint("TOPRIGHT", self, "TOPLEFT", x, -28)
			for _, row in ipairs(trade.rows) do
				row.v[k]:ClearAllPoints()
				row.v[k]:SetPoint("TOPRIGHT", self, "TOPLEFT", x, row.y)
			end
		end
	end
	p:SetScript("OnSizeChanged", placeColumns)
	p:HookScript("OnShow", placeColumns)
end

local function buildStockBox(box)
	local p = infoPanel(box)
	ui.stockBox = p
	Label(p, "Im Zeitraum", "GameFontNormalSmall"):SetPoint("TOPLEFT", 10, -8)
	for r, caption in ipairs({ "Rein", "Raus", "Differenz", "Höchster Bestand", "Niedrigster Bestand" }) do
		local y = -12 - r * 17
		stockInfo["l" .. r] = leftCaption(p, y, caption)
		local v = Label(p, "", "GameFontHighlightSmall", "RIGHT")
		v:SetPoint("TOPRIGHT", -10, y)
		v:SetWidth(240)
		stockInfo[r] = v
	end
end

local function chartOption(box, text, key, x, tipText)
	local c = W.Check(box, text)
	c:SetPoint("BOTTOMRIGHT", ui.chart, "TOPRIGHT", x, 3)
	c:SetScript("OnClick", function(self)
		FB.opt[key] = self:GetChecked() and true or false
		markDirty()
	end)
	W.Tip(c, text, tipText)
	return c
end

local function buildCenter(box)
	-- Kopf: Symbol, Name, Tags, Glocke, Preis
	local frameIcon = iconBox(box, 38, 10, -10)
	frameIcon:EnableMouse(true)
	frameIcon:SetScript("OnMouseUp", function(self, button)
		local e = current()
		if e and button == "RightButton" then A.ItemMenu(self, e.itemID) end
	end)
	frameIcon:SetScript("OnEnter", function(self)
		local e = current()
		if not e then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(e.itemID)
		GameTooltip:AddLine("Rechtsklick: Im AH kaufen", 0.5, 0.8, 1)
		GameTooltip:Show()
	end)
	frameIcon:SetScript("OnLeave", hideTip)
	ui.icon = iconInside(frameIcon)
	ui.name = Label(box, "", "GameFontHighlightLarge")
	ui.name:SetPoint("TOPLEFT", frameIcon, "TOPRIGHT", 10, -2)
	ui.name:SetPoint("RIGHT", -190, 0)
	ui.name:SetWordWrap(false)
	ui.tags = Label(box, "", "GameFontHighlightSmall")
	ui.tags:SetPoint("BOTTOMLEFT", frameIcon, "BOTTOMRIGHT", 10, 2)

	ui.tagBtn = W.Button(box, "+TAG", 48, 18)
	FB.TT.tagBtn = ui.tagBtn
	ui.tagBtn:SetPoint("LEFT", ui.tags, "RIGHT", 8, 0)
	ui.tagBtn:SetScript("OnClick", tagMenu)

	local bell = W.Button(box, "", 32, 24)
	A.bellBtn, FB.TT.bell = bell, bell
	bell:SetPoint("LEFT", ui.tagBtn, "RIGHT", 6, 0)
	bell.fallback = Label(bell, "|cffffd100!|r", "GameFontNormal", "CENTER")
	bell.fallback:SetPoint("CENTER")
	bell.icon = bell:CreateTexture(nil, "OVERLAY", nil, 7)
	bell.icon:SetSize(22, 22)
	bell.icon:SetPoint("CENTER")
	bell.icon:SetTexture("Interface\\Icons\\INV_Misc_Bell_01")
	bell.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	bell:SetScript("OnClick", editCurrent)
	bell:SetScript("OnEnter", bellTip)
	bell:SetScript("OnLeave", hideTip)

	ui.big = Label(box, "", "GameFontHighlightLarge", "RIGHT")
	ui.big:SetPoint("TOPRIGHT", -12, -12)
	ui.sub = Label(box, "", "GameFontHighlightSmall", "RIGHT")
	ui.sub:SetPoint("TOPRIGHT", -12, -34)

	ui.segView = W.Seg(box, { "Preis", "Bestand" }, function(i)
		A.view = i
		markDirty()
	end, { 64, 72 })
	ui.segView:SetPoint("TOPLEFT", 10, -60)
	FB.TT.segView = ui.segView
	local rangeLabels = {}
	for i, r in ipairs(DETAIL_RANGES) do rangeLabels[i] = r.label end
	ui.segRange = W.Seg(box, rangeLabels, function(i)
		A.range = i
		markDirty()
	end, { 56, 60, 60, 64 })
	ui.segRange:SetPoint("TOPRIGHT", -10, -60)
	FB.TT.segRange = ui.segRange
	ui.segRange:Select(A.range)

	-- Knöpfe unten
	ui.editBtn = W.Button(box, "Bearbeiten", 100, 24)
	ui.editBtn:SetPoint("BOTTOMLEFT", 10, 10)
	goldLook(ui.editBtn)
	ui.editBtn:SetScript("OnClick", editCurrent)
	W.Tip(ui.editBtn, "Bearbeiten", "Name und Preiswarnung ändern.")
	A.archiveBtn = W.Button(box, "Archivieren", 92, 24)
	A.archiveBtn:SetPoint("BOTTOMRIGHT", -106, 10)
	A.archiveBtn:SetScript("OnClick", function()
		local e = current()
		if not e then return end
		FB:SetArchived(e.itemID, not e.archived)
		markDirty()
	end)
	W.Tip(A.archiveBtn, "Archivieren", "Blendet den Gegenstand aus der Liste aus (Filter \"Archiv\" zeigt ihn) und fragt ihn nicht mehr ab. Der Verlauf bleibt. \"Zurückholen\" schaltet ihn wieder ein.")
	ui.removeBtn = W.Button(box, "Entfernen", 90, 24)
	ui.removeBtn:SetPoint("BOTTOMRIGHT", -10, 10)
	ui.removeBtn:SetScript("OnClick", removeClick)
	W.Tip(ui.removeBtn, "Aus Analyse entfernen", "Zweimal klicken. Der gespeicherte Verlauf bleibt erhalten.")
	A.addBtn = W.Button(box, "Zur Liste hinzufügen", 150, 24)
	A.addBtn:SetPoint("BOTTOMRIGHT", -10, 10)
	goldLook(A.addBtn)
	A.addBtn:SetScript("OnClick", function()
		local e = current()
		if e and e.preview then A.AddPreview(e.itemID) end
	end)
	W.Tip(A.addBtn, "Zur Liste hinzufügen", "Nimmt den Gegenstand in deine Liste auf. Ist das Auktionshaus offen, bekommt er gleich den Favoriten-Stern, sonst beim nächsten Besuch im AH. Ab dann wird er regelmäßig abgefragt.")
	A.addBtn:Hide()

	buildTradeBox(box)
	buildStockBox(box)

	-- Diagramme
	ui.io = W.Chart(box)
	ui.io:SetPoint("BOTTOMLEFT", ui.stockBox, "TOPLEFT", 0, 8)
	ui.io:SetPoint("BOTTOMRIGHT", ui.stockBox, "TOPRIGHT", 0, 8)
	ui.io:SetHeight(96)
	A.ioTitle = Label(box, "Rein und Raus je Stunde", "GameFontDisableSmall")
	A.ioTitle:SetPoint("BOTTOMLEFT", ui.io, "TOPLEFT", 0, 2)
	ui.chart = W.Chart(box)
	FB.TT.chart = ui.chart
	ui.chart:SetPoint("TOPLEFT", 10, -100)
	ui.chart:SetPoint("RIGHT", -10, 0)
	A.mainTitle = Label(box, "", "GameFontDisableSmall")
	A.mainTitle:SetPoint("BOTTOMLEFT", ui.chart, "TOPLEFT", 0, 4)
	A.estCheck = chartOption(box, "Linie schätzen", "estimateLine", -100, "Verbindet die Messungen über Zeiten ohne Daten (Auktionshaus zu) mit einer gestrichelten rosa Linie. Das ist eine Schätzung, keine Messung. Über die letzte Messung hinaus wird nichts gezeichnet.")
	A.supply = W.Chart(box)
	A.supply:SetPoint("BOTTOMLEFT", ui.tradeBox, "TOPLEFT", 0, 8)
	A.supply:SetPoint("BOTTOMRIGHT", ui.tradeBox, "TOPRIGHT", 0, 8)
	A.supply:SetHeight(58)
	A.supplyTitle = Label(box, "Angebot (Stück im AH)", "GameFontDisableSmall")
	A.supplyTitle:SetPoint("BOTTOMLEFT", A.supply, "TOPLEFT", 0, 2)
	A.supplyCheck = chartOption(box, "Angebot", "chartSupply", -205, "Zeigt unter dem Preis kleine Balken mit der Menge im Auktionshaus. Wenig Angebot kündigt oft steigende Preise an.")
	A.avgCheck = chartOption(box, "Ø 7 Tage", "chartAvg", -290, "Orange Linie: gleitender Durchschnitt der letzten 7 Tage. Liegt der Preis darunter, ist er gerade günstiger als normal.")
	A.hlCheck = chartOption(box, "Hoch/Tief", "chartHL", -380, "Grüne Linie: tiefster Preis im gewählten Zeitraum. Rote Linie: höchster Preis.")
	FB.TT.checks = function() return A.hlCheck end

	ui.empty = Label(box, "Wähle links einen Gegenstand.\nNeue Gegenstände: im Auktionshaus einen Stern setzen.", "GameFontDisable", "CENTER")
	ui.empty:SetPoint("CENTER")
	buildEditor(box)
end

local function placeMainChart()
	local c = ui.chart
	c:ClearAllPoints()
	c:SetPoint("TOPLEFT", 10, -104)
	c:SetPoint("RIGHT", -10, 0)
	if A.view == 2 then
		c:SetPoint("BOTTOM", A.ioTitle, "TOP", 0, 8)
	elseif FB.opt.chartSupply ~= false then
		c:SetPoint("BOTTOM", A.supplyTitle, "TOP", 0, 6)
	else
		c:SetPoint("BOTTOM", ui.tradeBox, "TOP", 0, 10)
	end
end

---------------------------------------------------------------------------
-- Rechte Spalte
---------------------------------------------------------------------------
local function smallChart(parent, height, y)
	local c = W.Chart(parent, { padRight = 4, padBottom = 14 })
	c:SetHeight(height)
	c:SetPoint("TOPLEFT", 10, y)
	c:SetPoint("TOPRIGHT", -10, y)
	return c
end

local function textPanel(parent, y)
	local p = CreateFrame("Frame", nil, parent)
	p:SetPoint("TOPLEFT", 10, y)
	p:SetPoint("BOTTOMRIGHT", -10, 10)
	W.Fill(p, C.input)
	W.Edge(p, C.inputEdge)
	local t = Label(p, "", "GameFontHighlightSmall")
	t:SetPoint("TOPLEFT", 8, -8)
	t:SetPoint("BOTTOMRIGHT", -8, 8)
	t:SetJustifyV("TOP")
	t:SetSpacing(3)
	return t
end

local function note(parent, text, y, font)
	Label(parent, text, font or "GameFontDisableSmall"):SetPoint("TOPLEFT", 10, y)
end

local function buildRight(box)
	local price = CreateFrame("Frame", nil, box)
	price:SetAllPoints()
	ui.rightPrice = price
	glance.title = W.Title(price, "Auf einen Blick")
	glance.v = {}
	for i, caption in ipairs({ "Jetzt", "Durchschnitt", "Günstigster", "Teuerster" }) do
		local y = -14 - i * 18
		Label(price, caption, "GameFontDisableSmall"):SetPoint("TOPLEFT", 12, y)
		glance.v[i] = Label(price, "", "GameFontHighlightSmall", "RIGHT")
		glance.v[i]:SetPoint("TOPRIGHT", -12, y)
	end
	note(price, "Wann ist es billig?", -112, "GameFontNormal")
	note(price, "Abweichung vom Tagesschnitt, 30 Tage", -128)
	note(price, "nach Uhrzeit", -146)
	glance.hour = smallChart(price, 74, -160)
	note(price, "nach Wochentag", -242)
	glance.week = smallChart(price, 64, -256)
	note(price, "|cff40d070billiger|r  ·  |cffff5f4ateurer|r  ·  |cff8a8f96grau: keine Daten|r", -326)
	glance.text = textPanel(price, -344)

	local stock = CreateFrame("Frame", nil, box)
	stock:SetAllPoints()
	ui.rightStock = stock
	W.Title(stock, "Typischer Tag · 30 Tage")
	note(stock, "Bestand nach Uhrzeit", -32)
	typical.stock = smallChart(stock, 74, -46)
	note(stock, "Rein und Raus nach Uhrzeit", -130)
	typical.io = smallChart(stock, 100, -144)
	typical.text = textPanel(stock, -254)
end

---------------------------------------------------------------------------
-- Zeichnen
---------------------------------------------------------------------------
local function axisLabels(rangeIndex, from, step, n)
	local marks = {}
	if rangeIndex == 1 then
		for i = 1, n do
			local h = FB.HourOfDay(from + i - 1)
			if h % 6 == 0 then marks[#marks + 1] = { i, h .. " Uhr" } end
		end
		return marks
	end
	-- je Tag eine Marke um 12 Uhr; bei 30 Tagen nur jeden 5. Tag, dafür mit Datum
	local monthly = rangeIndex == 4
	local seen = 0
	for i = 1, n do
		local h = from + (i - 1) * step
		local hod = FB.HourOfDay(h)
		if hod <= 12 and hod + step > 12 then
			seen = seen + 1
			if not monthly then
				marks[#marks + 1] = { i, FB.DAYS[FB.Weekday(h)] }
			elseif (seen - 1) % 5 == 0 then
				marks[#marks + 1] = { i, date("%d.%m.", h * 3600) }
			end
		end
	end
	return marks
end

local function slotNamer(from, step)
	return function(i)
		local h = from + (i - 1) * step
		if step == 1 then return hourStamp(h) end
		local day = FB.DAYS[FB.Weekday(h)] .. " " .. date("%d.%m.", h * 3600)
		if step >= 24 then return day end
		return day .. " " .. FB.HourRange(FB.HourOfDay(h), step)
	end
end

local function bridgeColor()
	if FB.opt.estimateLine == false then return nil end
	return C.estimate
end

-- gleitender 7-Tage-Schnitt (168 Std.) je Punkt, nur wo es auch einen Preis gibt
local function weekAverage(id, from, to, n, step, prices)
	local raw = H:Series(id, from - 167, to)
	local sums, counts = {}, {}
	local s, c = 0, 0
	for k, row in ipairs(raw) do
		if row and row.avg then s, c = s + row.avg, c + 1 end
		sums[k], counts[k] = s, c
	end
	local avg = {}
	for i = 1, n do
		local last = math.min(#raw, 167 + i * step)
		local before = last - 168
		local cnt = counts[last] - (before > 0 and counts[before] or 0)
		if cnt > 0 and prices[i] then avg[i] = (sums[last] - (before > 0 and sums[before] or 0)) / cnt end
	end
	return avg
end

local function drawStock(series, n, xl, when)
	A.mainTitle:SetText("Bestand (Stück)")
	local qty, inn, out = {}, {}, {}
	local any = false
	for i, row in ipairs(series) do
		if row then
			any = true
			qty[i], inn[i], out[i] = row.q, row.inn, -(row.out or 0)
		end
	end
	if not any then
		ui.chart:SetSpec({ empty = NOTHING_YET })
		ui.io:SetSpec({ empty = " " })
		return
	end
	local function noData(i) return { when(i), "keine Daten" } end
	ui.chart:SetSpec({
		n = n, floor0 = true, xLabels = xl,
		lines = { { vals = qty, color = C.lineBlue, bridge = bridgeColor(), dots = true } },
		yFormat = function(v) return FB.Num(v) end,
		hover = function(i)
			local row = series[i]
			if not row then return noData(i) end
			return { when(i), { "Bestand", count(row.q) }, { "Rein", "+" .. count(row.inn) }, { "Raus", "-" .. count(row.out) } }
		end,
	})
	ui.io:SetSpec({
		n = n, xLabels = xl,
		bars = { { vals = inn, color = C.up }, { vals = out, color = C.down } },
		yFormat = function(v) return (v > 0 and "+" or "") .. FB.Num(v) end,
		hover = function(i)
			local row = series[i]
			if not row then return noData(i) end
			return { when(i), { "Rein", "+" .. count(row.inn) }, { "Raus", "-" .. count(row.out) } }
		end,
	})
end

local function drawPrice(id, wish, series, from, to, step, n, xl, when)
	local wishLegend = wish > 0 and "   |cffffd100- - -|r Preiswarnung" or ""
	A.mainTitle:SetText("Preis" .. wishLegend)
	local any = false
	for _, row in ipairs(series) do
		if row then
			any = true
			break
		end
	end
	if not any then
		ui.chart:SetSpec({ empty = NOTHING_YET })
		A.supply:SetSpec({ empty = " " })
		return
	end
	local prices = {}
	for i, row in ipairs(series) do
		if row then prices[i] = row.avg end
	end
	local marks = {}
	if wish > 0 then marks[1] = { wish, C.gold, true } end
	local lines = { { vals = prices, color = C.lineBlue, bridge = bridgeColor(), dots = true } }
	local avg
	if FB.opt.chartAvg ~= false then
		avg = weekAverage(id, from, to, n, step, prices)
		table.insert(lines, 1, { vals = avg, color = { 1, 0.6, 0.2, 0.9 } })
	end
	if FB.opt.chartHL ~= false then
		local st = H:Stats(id, hoursOf(A.range))
		if st.low then marks[#marks + 1] = { st.low, { 0.35, 0.85, 0.4, 0.8 } } end
		if st.high then marks[#marks + 1] = { st.high, { 0.95, 0.4, 0.4, 0.8 } } end
	end
	A.mainTitle:SetText("Preis" .. wishLegend .. (avg and "   |cffff9933--|r Ø 7 Tage" or ""))
	if FB.opt.chartSupply ~= false then
		local qty = {}
		for i, row in ipairs(series) do
			if row then qty[i] = row.q end
		end
		A.supply:SetSpec({
			n = n, floor0 = true, xLabels = xl,
			bars = { { vals = qty, color = { 0.35, 0.64, 1, 0.7 } } },
			yFormat = function(v) return FB.Num(v) end,
			hover = function(i)
				local row = series[i]
				if not row then return { when(i), "keine Daten" } end
				return { when(i), { "Angebot", count(row.q) } }
			end,
		})
	end
	ui.chart:SetSpec({
		n = n, floor0 = true, lines = lines, hlines = marks, xLabels = xl,
		yFormat = function(v) return FB.MoneyPlain(v) end,
		hover = function(i)
			local row = series[i]
			if not row then return { when(i), "keine Daten" } end
			local out = { when(i), { "Ø Preis", gold(row.avg) }, { "Tiefster", gold(row.min) }, { "Angebot", count(row.q) } }
			if avg and avg[i] then out[#out + 1] = { "Ø 7 Tage", gold(avg[i]) } end
			return out
		end,
	})
end

local function drawCharts(id, e)
	local from, to, step = spanOf(A.range)
	local series = H.Bucket(H:Series(id, from, to), step)
	local n = #series
	local xl = axisLabels(A.range, from, step, n)
	local when = slotNamer(from, step)
	if A.view == 2 then
		drawStock(series, n, xl, when)
	else
		drawPrice(id, e and e.wish or 0, series, from, to, step, n, xl, when)
	end
end

local function withRange(value, at)
	return FB.Num(value) .. "  " .. GREY .. "(" .. hourStamp(at) .. ")|r"
end

local function drawInfo(id, e)
	if A.view == 2 then
		local s = H:Stats(id, hoursOf(A.range))
		local has = s.n > 0
		local diff = s.inn - s.out
		stockInfo[1]:SetText(has and (GREEN .. "+" .. FB.Num(s.inn) .. "|r") or "-")
		stockInfo[2]:SetText(has and (RED .. "-" .. FB.Num(s.out) .. "|r") or "-")
		stockInfo[3]:SetText(has and ((diff >= 0 and "+" or "") .. FB.Num(diff)) or "-")
		stockInfo[4]:SetText(s.qHigh and withRange(s.qHigh, s.qHighAt) or "-")
		stockInfo[5]:SetText(s.qLow and withRange(s.qLow, s.qLowAt) or "-")
		return
	end
	local t = FB.Trades:Summary(id, e and e.name)
	local who = FB.opt.trades.mode == "single" and "nur dieser Charakter" or "alle Charaktere"
	if t and t.since then
		trade.since:SetText("seit " .. date("%d.%m.%Y", t.since) .. " · " .. who)
	else
		trade.since:SetText(who)
	end
	local bought, sold, profit = trade.rows[1].v, trade.rows[2].v, trade.rows[3].v
	bought[1]:SetText(t.buyQ > 0 and FB.Num(t.buyQ) or "-")
	bought[2]:SetText(t.buyQ > 0 and FB.MoneyPlain(t.buyM) or "-")
	bought[3]:SetText(gold(t.buyAvg))
	sold[1]:SetText(t.sellQ > 0 and FB.Num(t.sellQ) or "-")
	sold[2]:SetText(t.sellQ > 0 and FB.MoneyPlain(t.sellM) or "-")
	sold[3]:SetText(gold(t.sellAvg))
	profit[1]:SetText("")
	if not t.profit then
		profit[2]:SetText("")
		profit[3]:SetText("-")
		return
	end
	local col = t.profit >= 0 and GREEN or RED
	profit[2]:SetText(col .. "bisher " .. FB.MoneyPlain(t.profit * t.sellQ) .. "|r")
	profit[3]:SetText(col .. FB.MoneyPlain(t.profit) .. "|r")
end

local function cheapOrDear(v) if v < 0 then return C.up end return C.down end
local HOUR_MARKS = { { 1, "0" }, { 7, "6" }, { 13, "12" }, { 19, "18 Uhr" } }

local function drawTypicalStock(p)
	local stock, inn, out = {}, {}, {}
	local any = false
	for h = 0, 23 do
		stock[h + 1] = p.stock[h]
		inn[h + 1] = p.inn[h]
		if p.out[h] then out[h + 1] = -p.out[h] end
		any = any or p.stock[h] ~= nil
	end
	if not any then
		typical.stock:SetSpec({ empty = "Noch keine Daten." })
		typical.io:SetSpec({ empty = " " })
		typical.text:SetText("Für den typischen Tag braucht Kaboom Capital Daten aus mehreren Tagen und Uhrzeiten.")
		return
	end
	typical.stock:SetSpec({ n = 24, xLabels = HOUR_MARKS, bars = { { vals = stock, color = C.barBlue, gap = true } },
		hover = function(i) return { FB.HourRange(i - 1, 1), { "Ø Bestand", count(p.stock[i - 1]) } } end })
	typical.io:SetSpec({ n = 24, xLabels = HOUR_MARKS, bars = { { vals = inn, color = C.up, gap = true }, { vals = out, color = C.down } },
		hover = function(i) return { FB.HourRange(i - 1, 1), { "Ø Rein", "+" .. count(p.inn[i - 1]) }, { "Ø Raus", "-" .. count(p.out[i - 1]) } } end })
	local lines = {}
	for _, spec in ipairs({
		{ "Am meisten rein", p.inMax, "Ø +%s Stück pro Std." },
		{ "Am meisten raus", p.outMax, "Ø -%s Stück pro Std." },
		{ "Bestand am höchsten", p.stockHigh, "Ø %s Stück" },
		{ "Bestand am niedrigsten", p.stockLow, "Ø %s Stück" },
	}) do
		local slot = spec[2]
		if slot then
			lines[#lines + 1] = ("|cffffd100%s|r  %s"):format(spec[1], slot.label)
			lines[#lines + 1] = GREY .. spec[3]:format(FB.Num(slot.val)) .. "|r"
		end
	end
	lines[#lines + 1] = " "
	lines[#lines + 1] = "Morgens (06-12 Uhr)  Ø " .. count(p.morning)
	lines[#lines + 1] = "Abends (18-24 Uhr)  Ø " .. count(p.evening)
	lines[#lines + 1] = " "
	lines[#lines + 1] = GREY .. "Raus = Käufe, abgelaufene und zurückgezogene Angebote zusammen.|r"
	typical.text:SetText(table.concat(lines, "\n"))
end

local function drawWhenCheap(p)
	local hour, week = {}, {}
	local anyHour, anyDay = false, false
	for h = 0, 23 do
		hour[h + 1] = p.price[h]
		anyHour = anyHour or p.price[h] ~= nil
	end
	local dayMarks = {}
	for d = 1, 7 do
		week[d] = p.week[d]
		anyDay = anyDay or p.week[d] ~= nil
		dayMarks[d] = { d, FB.DAYS[d] }
	end
	if not anyHour and not anyDay then
		glance.hour:SetSpec({ empty = "Noch keine Daten." })
		glance.week:SetSpec({ empty = " " })
		glance.text:SetText("Für 'Wann ist es billig?' braucht Kaboom Capital Daten aus mehreren Tagen und Uhrzeiten.")
		return
	end
	if anyHour then
		glance.hour:SetSpec({ n = 24, xLabels = HOUR_MARKS, bars = { { vals = hour, color = cheapOrDear, gap = true } },
			hover = function(i) return { FB.HourRange(i - 1, 1), { "zum Tagesschnitt", FB.Pct(p.price[i - 1]) } } end })
	else
		glance.hour:SetSpec({ empty = "Nach Uhrzeit: kommt mit eigenen Scans\n(mind. 3 Scans an einem Tag)." })
	end
	glance.week:SetSpec({ n = 7, xLabels = dayMarks, bars = { { vals = week, color = cheapOrDear, gap = true } },
		hover = function(i) return { FB.DAYS[i], { "zum Schnitt", FB.Pct(p.week[i]) } } end })
	local lines = {}
	for _, spec in ipairs({ { "Am billigsten", p.cheap }, { "Am teuersten", p.dear } }) do
		local slot = spec[2]
		if slot then
			lines[#lines + 1] = GOLD .. spec[1] .. "|r  " .. slot.label
			lines[#lines + 1] = GREY .. "Ø " .. FB.Pct(slot.val) .. " zum Tagesschnitt|r"
		end
	end
	local days = p.cheapDays
	if days and #days > 0 then
		local names = {}
		for i = 1, math.min(2, #days) do names[i] = FB.DAYS[days[i]] end
		lines[#lines + 1] = "Günstigste Tage: " .. table.concat(names, ", ")
	end
	lines[#lines + 1] = GREY .. "Daten aus " .. p.days .. " Tagen|r"
	if not anyHour then lines[#lines + 1] = GREY .. "Uhrzeit fehlt noch: Auctionator liefert nur Tageswerte.|r" end
	glance.text:SetText(table.concat(lines, "\n"))
end

local function drawRight(id)
	local profile = H:Profile(id)
	if A.view == 2 then drawTypicalStock(profile) else drawWhenCheap(profile) end
end

local function trendText(first, last)
	if not (first and last and first > 0) then return "" end
	local pc = pctChange(first, last)
	return (pc >= 0 and GREEN or RED) .. FB.Pct(pc) .. "|r  " .. GREY .. DETAIL_RANGES[A.range].label .. "|r"
end

local function refreshHeader(id)
	local price, qty = latest(id)
	local st = H:Stats(id, hoursOf(A.range))
	if A.view == 2 then
		ui.big:SetText(qty and (FB.Num(qty) .. " Stück") or "-")
		ui.sub:SetText(trendText(st.firstQ, st.lastQ))
		return
	end
	ui.big:SetText(price and FB.Money(price) or "-")
	ui.sub:SetText(trendText(st.firstP, st.lastP))
	glance.title:SetText("Auf einen Blick · " .. DETAIL_RANGES[A.range].label)
	glance.v[1]:SetText(gold(price))
	glance.v[2]:SetText(gold(st.avg))
	glance.v[3]:SetText(gold(st.low))
	glance.v[4]:SetText(gold(st.high))
end

---------------------------------------------------------------------------
-- Auswahl und Aktualisierung
---------------------------------------------------------------------------
function A.PortfolioOn()
	local P = FB.PortfolioUI
	if not (P and P.built) or A.editing then return false end
	return (A.pf or not current()) and true or false
end

function A.ShowPortfolio()
	A.pf = true
	A.editing, A.editID = false, nil
	markDirty()
end

function A.Select(id)
	A.sel = id
	A.pf = false
	A.editing, A.editID = false, nil
	markDirty()
end

local function refreshDetail()
	local e = current()
	if not e then A.sel = nil end
	local portfolio = A.PortfolioOn()
	local P = FB.PortfolioUI
	if P and P.built then P:SetShown(portfolio) end
	local editing = A.editing and true or false
	local show = e ~= nil and not portfolio and not editing
	form.frame:SetShown(editing)
	for _, f in ipairs({ ui.name, ui.tags, ui.tagBtn, A.bellBtn, ui.big, ui.sub, ui.segView, ui.segRange, ui.chart,
		ui.editBtn, ui.removeBtn, A.archiveBtn, A.mainTitle, A.estCheck }) do
		f:SetShown(show)
	end
	if not show then A.addBtn:Hide() end
	ui.icon:GetParent():SetShown(show)
	ui.empty:SetShown(not show and not editing and not portfolio)
	local priceView, stockView = show and A.view == 1, show and A.view == 2
	ui.tradeBox:SetShown(priceView)
	ui.stockBox:SetShown(stockView)
	ui.io:SetShown(stockView)
	local supply = priceView and FB.opt.chartSupply ~= false
	A.supply:SetShown(supply)
	A.supplyTitle:SetShown(supply)
	for _, c in ipairs({ A.supplyCheck, A.avgCheck, A.hlCheck }) do c:SetShown(priceView) end
	A.supplyCheck:SetChecked(FB.opt.chartSupply ~= false)
	A.avgCheck:SetChecked(FB.opt.chartAvg ~= false)
	A.hlCheck:SetChecked(FB.opt.chartHL ~= false)
	A.ioTitle:SetShown(stockView)
	ui.rightPrice:SetShown(priceView)
	ui.rightStock:SetShown(stockView)
	if editing then A.RefreshEditor() end
	if portfolio then
		P:Refresh(false)
		A.dirtyList = true
	end
	if not show then return end

	placeMainChart()
	local id = e.itemID
	H.useFull[id] = true
	ui.icon:SetTexture(FB.ItemIcon(id) or W.QUESTION)
	ui.name:SetText(e.name or itemLabel(id))
	local wished = (e.wish or 0) > 0
	A.bellBtn.icon:SetDesaturated(not wished)
	A.bellBtn.icon:SetAlpha(wished and 1 or 0.9)
	A.archiveBtn:SetText(e.archived and "Zurückholen" or "Archivieren")
	if e.preview then
		-- Vorschau aus der Suche: nur ansehen; statt der Listen-Knöpfe "Zur Liste hinzufügen"
		for _, f in ipairs({ ui.tagBtn, A.bellBtn, ui.editBtn, ui.removeBtn, A.archiveBtn }) do f:Hide() end
		A.addBtn:Show()
		ui.tags:SetText(GREY .. "nicht auf deiner Liste · gespeicherte Preise|r")
	else
		A.addBtn:Hide()
		local tags = FB:TagText(e, "  ")
		if tags == "" then tags = GREY .. "kein Tag|r" end
		ui.tags:SetText(tags .. (e.archived and ("  " .. GREY .. "· archiviert|r") or ""))
	end
	ui.segView:Select(A.view)
	A.estCheck:SetChecked(FB.opt.estimateLine ~= false)
	ui.segRange:Select(A.range)
	refreshHeader(id)
	drawCharts(id, e)
	drawInfo(id, e)
	drawRight(id)
end

local lastLight = 0
local function refresh(force)
	if force then markDirty() end
	if A.dirtyList then
		A.dirtyList = false
		local shown = visibleEntries()
		ui.listHead:SetText(#FB:Analyse() .. " von " .. FB.MAX_ANALYSE)
		ui.list:SetData(buildTree())
		local allChecked = #shown > 0
		for _, e in ipairs(shown) do
			if not A.checked[e.itemID] then
				allChecked = false
				break
			end
		end
		A.allCheck:SetChecked(allChecked)
		A.emptyList:SetShown(#FB:Analyse() == 0)
	end
	if A.dirtyDetail then
		A.dirtyDetail = false
		refreshDetail()
		lastLight = GetTime()
		return
	end
	-- sonst höchstens einmal je Sekunde nur die Zahlen
	if GetTime() - lastLight <= 1 then return end
	lastLight = GetTime()
	if A.editing then
		A.RefreshEditor()
	elseif A.PortfolioOn() then
		local P = FB.PortfolioUI
		local before = P.computedAt
		P:Refresh(false)
		if P.computedAt ~= before then A.dirtyList = true end
	else
		local e = current()
		if e then refreshHeader(e.itemID) end
	end
end

local function build(page)
	local listBox = W.Box(page)
	listBox:SetPoint("TOPLEFT")
	listBox:SetPoint("BOTTOMLEFT")
	listBox:SetWidth(LIST_WIDTH)
	local side = W.Box(page)
	side:SetPoint("TOPRIGHT")
	side:SetPoint("BOTTOMRIGHT")
	side:SetWidth(SIDE_WIDTH)
	local mid = W.Box(page)
	local function placeMid(compact)
		mid:ClearAllPoints()
		mid:SetPoint("TOPLEFT", listBox, "TOPRIGHT", 6, 0)
		if compact then
			mid:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
		else
			mid:SetPoint("BOTTOMRIGHT", side, "BOTTOMLEFT", -6, 0)
		end
	end
	placeMid(false)
	-- schmales Fenster: rechte Spalte weg, Mitte wird breiter
	A.SetCompact = function(on)
		side:SetShown(not on)
		placeMid(on)
	end
	buildList(listBox)
	buildCenter(mid)
	buildRight(side)
	if FB.PortfolioUI then FB.Call("Portfolio", FB.PortfolioUI.Build, FB.PortfolioUI, mid, side) end
	layoutChips()
	A.pf = true
	markDirty()
end

FB.UI:AddPage("Analyse", build, refresh, markDirty, function(compact)
	if A.SetCompact then A.SetCompact(compact) end
	markDirty()
end)
FB:Listen("DATA", markDirty)
FB:Listen("WINDOW_OPEN", function()
	A.pf = true
	A.editing, A.editID = false, nil
	markDirty()
end)
FB:Listen("INV", markDirty)
FB:Listen("LISTS", function()
	if ui.chips then layoutChips() end
	markDirty()
end)
FB:On("GET_ITEM_INFO_RECEIVED", function(itemID)
	A.dirtyList = true
	if A.editing and form.item == itemID and not form.itemName then editorItem(itemID) end
end)

---------------------------------------------------------------------------
-- AH-Vorschau (seit 1.9.0): Klickt man im Auktionshaus einen Artikel an, zeigt Capital dessen Preisverlauf.
-- Capital offen → springt selbst zum Artikel (auch wenn er nicht auf der Liste steht).
-- Capital zu → kleines Graph-Fenster rechts am AH. Nur Anzeige, kauft nichts.
---------------------------------------------------------------------------
function A.ShowItem(id)
	if not id then return end
	if not FB:FindAnalyse(id) then
		A.previews[id] = A.previews[id] or { itemID = id, name = FB.ItemName(id) or ("item:" .. id), tags = {}, preview = true }
		H.useFull[id] = true
	end
	A.Select(id)
	if FB.UI.current ~= "Analyse" then FB.UI:ShowPage("Analyse") end
end

local Peek = { range = 2 }
FB.AHPeek = Peek
local PEEK_W, PEEK_H = 320, 210
local function peekGold(v)
	if not v then return "-" end
	if math.abs(v) < 10000 then return FB.MoneyPlain(v) end
	return FB.Num(v / 10000) .. "g"
end

local function buildPeek()
	if Peek.frame then return Peek.frame end
	local f = CreateFrame("Frame", "KaboomCapitalPeek", UIParent)
	f:SetSize(PEEK_W, PEEK_H)
	f:SetFrameStrata("HIGH")
	f:EnableMouse(true)
	local box = W.Box(f)
	box:SetAllPoints()
	local close = W.NewFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() f:Hide() end)
	Peek.icon = f:CreateTexture(nil, "ARTWORK")
	Peek.icon:SetSize(22, 22)
	Peek.icon:SetPoint("TOPLEFT", 8, -8)
	Peek.name = Label(f, "", "GameFontNormal")
	Peek.name:SetPoint("LEFT", Peek.icon, "RIGHT", 6, 0)
	Peek.name:SetPoint("RIGHT", -86, 0)
	Peek.name:SetWordWrap(false)
	Peek.info = Label(f, "", "GameFontHighlightSmall")
	Peek.info:SetPoint("TOPLEFT", 8, -36)
	Peek.info:SetPoint("RIGHT", -8, 0)
	Peek.info:SetWordWrap(false)
	Peek.seg = W.Seg(f, { "24 Std", "7 Tage", "30 Tage" }, function(i)
		Peek.range = i
		Peek:Draw()
	end, { 56, 60, 64 })
	Peek.seg:SetPoint("BOTTOMLEFT", 8, 8)
	Peek.seg:Select(Peek.range)
	-- Linie oder Balken (seit 1.10.0, gemerkt in opt.ahPeekBars)
	local style = W.Button(f, "Balken", 52, 18)
	style:SetPoint("TOPRIGHT", -28, -7) -- oben im Kopf neben dem X (seit 1.10.1)
	style:SetScript("OnClick", function(self)
		FB.opt.ahPeekBars = not FB.opt.ahPeekBars or nil
		self:SetText(FB.opt.ahPeekBars and "Linie" or "Balken")
		Peek:Draw()
	end)
	style:SetText(FB.opt.ahPeekBars and "Linie" or "Balken")
	W.Tip(style, "Darstellung", "Umschalten zwischen Linie und Balken.")
	local open = W.Button(f, "In Capital", 80, 20)
	open:SetPoint("BOTTOMRIGHT", -8, 8)
	open:SetScript("OnClick", function()
		local id = Peek.id
		f:Hide()
		FB:ShowWindow("Analyse")
		C_Timer.After(0, function() FB.Call("AH-Vorschau", A.ShowItem, id) end)
	end)
	W.Tip(open, "In Capital öffnen", "Öffnet Kaboom Capital mit diesem Gegenstand. Solange Capital offen ist, springt es beim Anklicken im AH selbst mit.")
	Peek.chart = W.Chart(f)
	Peek.chart:SetPoint("TOPLEFT", 8, -54)
	Peek.chart:SetPoint("BOTTOMRIGHT", -4, 34)
	f:Hide()
	Peek.frame = f
	return f
end

function Peek:Draw()
	local id = self.id
	if not (id and self.frame) then return end
	local house = H.house or "faction"
	local vals, xl, n = {}, {}, 0
	local now = FB.HourNow()
	if self.range == 1 then
		n = 24
		local rows = H:Series(id, now - 23, now, house)
		for k = 1, 24 do
			local r = rows[k]
			vals[k] = r and (r.avg or r.min) or nil
			if (k - 1) % 6 == 0 or k == 24 then xl[#xl + 1] = { k, date("%H", (now - 24 + k) * 3600) .. " Uhr" } end
		end
	else
		n = self.range == 2 and 7 or 30
		vals = H:Daily(id, n, house)
		local today = now - (tonumber(date("%H")) or 0)
		local every = n == 7 and 1 or 6
		for k = 1, n do
			local h = today - (n - k) * 24 + 12
			if (k - 1) % every == 0 or k == n then
				xl[#xl + 1] = { k, n == 7 and FB.DAYS[FB.Weekday(h)] or date("%d.%m.", h * 3600) }
			end
		end
	end
	local any = false
	for k = 1, n do if vals[k] then any = true break end end
	if not any then
		self.chart:SetSpec({ empty = "Noch kein Verlauf für diesen Gegenstand." })
		return
	end
	local spec = { n = n, yFormat = peekGold, xLabels = xl }
	if FB.opt.ahPeekBars then
		-- Balken wie im Tooltip-Trend: unten nicht bei 0 anfangen, sonst sieht man die Unterschiede nicht
		local low, high
		for k = 1, n do
			local v = vals[k]
			if v then low = math.min(low or v, v) high = math.max(high or v, v) end
		end
		spec.bars = { { vals = vals, color = { 0.25, 0.75, 0.30, 0.9 }, gap = true } }
		spec.yMin = math.max(0, low - math.max((high - low) * 0.35, low * 0.05))
	else
		spec.lines = { { vals = vals, color = C.gold, dots = n <= 30 } }
	end
	self.chart:SetSpec({
		n = spec.n, lines = spec.lines, bars = spec.bars, yMin = spec.yMin,
		yFormat = peekGold, xLabels = xl,
		hover = function(i) return { FB.ItemName(id) or "", { "Preis", vals[i] and FB.MoneyPlain(vals[i]) or "-" } } end,
	})
end

function Peek:Show(id)
	if not id or FB.opt.ahPeek == false then return end
	local ah = _G.AuctionHouseFrame
	if not (ah and ah:IsShown()) then return end
	local f = buildPeek()
	self.id = id
	H.useFull[id] = true
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", ah, "TOPRIGHT", 4, 0)
	self.icon:SetTexture(FB.ItemIcon(id) or W.QUESTION)
	self.name:SetText(FB.ItemName(id) or ("item:" .. id))
	local price, seenAt, supply = H:Price(id, H.house)
	local parts = {}
	parts[#parts + 1] = "Jetzt " .. (price and FB.MoneyPlain(price) or "-")
	local w = H:Stats(id, 168, H.house)
	if w and w.avg then parts[#parts + 1] = "Ø 7 Tage " .. FB.MoneyPlain(w.avg) end
	if supply then parts[#parts + 1] = "Bestand " .. FB.Num(supply) end
	if seenAt then parts[#parts + 1] = "|cff9d9d9d" .. FB.Ago(time() - seenAt) .. "|r" end
	self.info:SetText(table.concat(parts, "  ·  "))
	f:Show()
	self:Draw()
end

-- Angeklickter Artikel im AH: Capital offen → dorthin springen, sonst Vorschau zeigen
local peekHooked
local function onAHSelect(_, result)
	local id = result and result.itemKey and result.itemKey.itemID
	if not id then return end
	if FB:WindowShown() then
		if Peek.frame then Peek.frame:Hide() end
		A.ShowItem(id)
	else
		Peek:Show(id)
	end
end
local function hookAH()
	local ah = _G.AuctionHouseFrame
	if peekHooked or not (ah and ah.SelectBrowseResult) then return end
	peekHooked = true
	hooksecurefunc(ah, "SelectBrowseResult", function(...) FB.Call("AH-Vorschau", onAHSelect, ...) end)
end
FB:On("AUCTION_HOUSE_SHOW", hookAH)
FB:On("ADDON_LOADED", function(name) if name == "Blizzard_AuctionHouseUI" then hookAH() end end)
FB:On("AUCTION_HOUSE_CLOSED", function() if Peek.frame then Peek.frame:Hide() end end)
FB:Listen("WINDOW_OPEN", function()
	if Peek.frame and Peek.frame:IsShown() then
		local id = Peek.id
		Peek.frame:Hide()
		C_Timer.After(0, function() FB.Call("AH-Vorschau", A.ShowItem, id) end)
	end
end)
