-- Kaboom Kit: Übersichtsfenster (/kaboom)
-- Reiter: Addons (alle installierten Kaboom-Addons, Knopf Taskmanager), Aussehen (gilt für alle), Fehler (aus allen Addons), Hilfe (Bericht zum Melden)
local Kit = KaboomKit
local W = Kit.W
local C = W.C

local hub = Kit.NewWindow(Kit, {
	name = "KaboomKitFrame",
	title = "Kaboom",
	icon = "Interface\\Icons\\INV_Misc_Bomb_04",
	w = 720, h = 480, minW = 620, minH = 400,
	store = function()
		if not Kit.db then return nil end
		Kit.db.window = Kit.db.window or {}
		return Kit.db.window
	end,
})
Kit.Hub = hub

---------------------------------------------------------------------------
-- Reiter "Addons"
---------------------------------------------------------------------------
local ROW_H = 46

local function addonList()
	local out = {}
	for _, name in ipairs(Kit.addonOrder) do out[#out + 1] = Kit.addons[name] end
	return out
end

local function addonRow(list)
	local r = CreateFrame("Frame", nil, list)
	r.bg = W.Fill(r, C.rowAlt)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(34, 34)
	r.icon:SetPoint("LEFT", 6, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.open = W.Button(r, "Öffnen", 80, 22)
	r.open:SetPoint("RIGHT", -6, 0)
	r.open:SetScript("OnClick", function()
		local a = r.item
		if a and a.open then
			a.Call("Öffnen", a.open)
			hub:Hide()
		end
	end)
	r.title = W.Label(r, "", "GameFontNormal")
	r.title:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -2)
	r.desc = W.Label(r, "", "GameFontHighlightSmall")
	r.desc:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3)
	r.desc:SetPoint("RIGHT", r.open, "LEFT", -10, 0)
	r.desc:SetWordWrap(false)
	return r
end

local function addonFill(r, a, idx)
	r.bg:SetColorTexture(unpack(idx % 2 == 0 and C.rowAlt or { 0, 0, 0, 0 }))
	r.icon:SetTexture(a.icon)
	r.title:SetText(a.title .. "  |cff9d9d9dv" .. tostring(a.version) .. "|r")
	r.desc:SetText(a.desc)
	r.open:SetShown(a.open ~= nil)
end

local addonsPage = {}
hub:AddPage("Addons", function(p)
	local intro = W.Label(p, "Alle Kaboom-Addons, die gerade geladen sind. Sie teilen sich Aussehen, Schriftgröße und Fehlerliste.", "GameFontHighlightSmall")
	intro:SetPoint("TOPLEFT", 4, -4)
	intro:SetPoint("RIGHT", -4, 0)
	local box = W.Box(p)
	box:SetPoint("TOPLEFT", 0, -24)
	box:SetPoint("BOTTOMRIGHT", 0, 26)
	local list = W.List(box, ROW_H, addonRow, addonFill)
	list:SetPoint("TOPLEFT", 6, -6)
	list:SetPoint("BOTTOMRIGHT", -6, 6)
	addonsPage.list = list
	local empty = W.Label(box, "Noch keine weiteren Kaboom-Addons geladen. Neue Addons erscheinen hier automatisch.", "GameFontDisable", "CENTER")
	empty:SetPoint("CENTER")
	empty:SetWidth(380)
	addonsPage.empty = empty
	local tasks = W.Button(p, "Taskmanager", 120, 20)
	tasks:SetPoint("BOTTOMRIGHT", -2, 2)
	tasks:SetScript("OnClick", function() Kit.Call("Taskmanager", Kit.Tasks.Toggle, Kit.Tasks) end)
	W.Tip(tasks, "Taskmanager", "Zeigt, wie viel Rechenzeit und Speicher jedes Addon braucht, auch fremde. Misst nur, solange das Fenster offen ist.")
	local prices = W.Label(p, "", "GameFontDisableSmall")
	prices:SetPoint("BOTTOMLEFT", 4, 6)
	prices:SetPoint("RIGHT", tasks, "LEFT", -8, 0)
	addonsPage.prices = prices
end, function(full)
	if not full then return end
	local data = addonList()
	addonsPage.list:SetData(data)
	addonsPage.empty:SetShown(#data == 0)
	local names = {}
	for _, s in ipairs(Kit.PriceSources()) do names[#names + 1] = s.name end
	addonsPage.prices:SetText("Preisquellen für alle Addons: " .. (#names > 0 and table.concat(names, ", ") or "keine (Kaboom Capital meldet sich hier an, sobald es geladen ist)"))
end)

---------------------------------------------------------------------------
-- Reiter "Aussehen"
---------------------------------------------------------------------------
local SCALES = { 0.9, 1.0, 1.1, 1.2, 1.3 }
local look = {}
hub:AddPage("Aussehen", function(p)
	W.Title(p, "Stil", 4, -4)
	local styleSeg = W.Seg(p, { "Klassisch", "Modern" }, function(i)
		Kit.opt.style = i == 2 and "modern" or "classic"
		look.reload:SetShown(Kit.opt.style ~= W.UIStyle)
	end, { 90, 90 })
	styleSeg:SetPoint("TOPLEFT", 4, -24)
	look.styleSeg = styleSeg
	local styleNote = W.Label(p, "Klassisch nutzt die Rahmen des Spiels, Modern ist flach und dunkel. Gilt für alle Kaboom-Addons, wirkt nach dem Neuladen der Oberfläche.", "GameFontHighlightSmall")
	styleNote:SetPoint("TOPLEFT", 4, -50)
	styleNote:SetPoint("RIGHT", -4, 0)
	local reload = W.Button(p, "Oberfläche neu laden", 160, 22)
	reload:SetPoint("TOPLEFT", 4, -72)
	reload:SetScript("OnClick", function() ReloadUI() end)
	reload:Hide()
	look.reload = reload

	W.Title(p, "Schriftgröße", 4, -110)
	local labels = {}
	for i, s in ipairs(SCALES) do labels[i] = string.format("%d %%", s * 100 + 0.5) end
	local fontSeg = W.Seg(p, labels, function(i)
		Kit.opt.fontScale = SCALES[i]
		W.ApplyFontScale()
	end)
	fontSeg:SetPoint("TOPLEFT", 4, -130)
	look.fontSeg = fontSeg
	local fontNote = W.Label(p, "Wirkt sofort in allen Kaboom-Fenstern.", "GameFontHighlightSmall")
	fontNote:SetPoint("TOPLEFT", 4, -156)

	W.Title(p, "Knöpfe an der Minikarte", 4, -186)
	local mm = W.Check(p, "Kaboom-Bombe (Linksklick: diese Übersicht, Rechtsklick: Addon wählen)")
	mm:SetPoint("TOPLEFT", 6, -208)
	mm:SetScript("OnClick", function(self)
		Kit.opt.minimapButton = self:GetChecked() and true or false
		Kit.UpdateMinimapButton()
		look.mmReset:SetShown(Kit.opt.minimapButton)
	end)
	look.mm = mm
	-- je Addon ein Schalter für seinen eigenen Knopf (Addons melden sich mit A:MinimapOption)
	look.addonChecks = {}
	for i = 1, 8 do
		local c = W.Check(p, "")
		c:SetPoint("TOPLEFT", 6, -208 - i * 22)
		c:SetScript("OnClick", function(self)
			local a = self.addon
			if a and a.minimap then Kit.Call(a.name, a.minimap.set, self:GetChecked() and true or false) end
		end)
		c:Hide()
		look.addonChecks[i] = c
	end
	local mmReset = W.Button(p, "Zurücksetzen", 100, 20)
	mmReset:SetPoint("LEFT", mm.label, "RIGHT", 10, 0)
	mmReset:SetScript("OnClick", function()
		Kit.opt.minimap.angle = nil
		if Kit.minimapButton then Kit.minimapButton:Place() end
	end)
	W.Tip(mmReset, "Zurücksetzen", "Setzt die Bombe an ihren Platz unten rechts an der Minikarte zurück.")
	look.mmReset = mmReset
end, nil, function()
	look.mm:SetChecked(Kit.opt.minimapButton ~= false)
	local i = 0
	for _, name in ipairs(Kit.addonOrder) do
		local a = Kit.addons[name]
		if a.minimap and i < #look.addonChecks then
			i = i + 1
			local c = look.addonChecks[i]
			c.addon = a
			c:SetLabel(a.title .. ": eigener Knopf")
			local ok, on = pcall(a.minimap.get)
			c:SetChecked(ok and on and true or false)
			c:Show()
		end
	end
	for k = i + 1, #look.addonChecks do look.addonChecks[k]:Hide() end
	look.mmReset:SetShown(Kit.opt.minimapButton ~= false)
	look.styleSeg:Select(Kit.opt.style == "modern" and 2 or 1)
	look.reload:SetShown(Kit.opt.style ~= W.UIStyle)
	local best, bi = 99, 3
	for i, s in ipairs(SCALES) do
		local d = math.abs(s - (Kit.opt.fontScale or 1.1))
		if d < best then best, bi = d, i end
	end
	look.fontSeg:Select(bi)
end)

---------------------------------------------------------------------------
-- Reiter "Fehler"
---------------------------------------------------------------------------
local ERR_H = 34
local errPage = {}

local function ownerName(owner)
	local a = owner and Kit.addons[owner]
	return a and a.title or owner or "?"
end

local function errRow(list)
	local r = CreateFrame("Frame", nil, list)
	r:EnableMouse(true)
	r.bg = W.Fill(r, C.rowAlt)
	r.head = W.Label(r, "", "GameFontNormalSmall")
	r.head:SetPoint("TOPLEFT", 6, -3)
	r.head:SetPoint("RIGHT", -6, 0)
	r.head:SetWordWrap(false)
	r.msg = W.Label(r, "", "GameFontHighlightSmall")
	r.msg:SetPoint("TOPLEFT", r.head, "BOTTOMLEFT", 0, -2)
	r.msg:SetPoint("RIGHT", -6, 0)
	r.msg:SetWordWrap(false)
	r:SetScript("OnEnter", function(self)
		local e = self.item
		if not e then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(ownerName(e.owner) .. " · " .. e.where, 1, 0.82, 0)
		GameTooltip:AddLine(e.msg, 1, 1, 1, true)
		for line in tostring(e.stack or ""):gmatch("[^\n]+") do
			if line:find("AddOns", 1, true) then
				GameTooltip:AddLine((line:gsub("Interface\\AddOns\\", "")), 0.6, 0.6, 0.6, true)
			end
		end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- Klick: ganzer Fehler samt Stelle im Code unten ins Kopierfeld, markiert (Strg+C)
	r:SetScript("OnMouseUp", function(self)
		if self.item and errPage.ShowCopy then errPage.ShowCopy(self.item) end
	end)
	return r
end

-- ein Fehler als Klartext zum Kopieren (seit 0.22.0)
function Kit.ErrorText(e)
	if type(e) ~= "table" then return "" end
	local out = {}
	out[#out + 1] = string.format("%dx %s · %s (%s bis %s, v%s)", e.n or 1, ownerName(e.owner), e.where or "?", e.first or "?", e.last or "?", e.v or "?")
	out[#out + 1] = tostring(e.msg or "")
	for line in tostring(e.stack or ""):gmatch("[^\n]+") do
		out[#out + 1] = "    " .. line:gsub("Interface\\AddOns\\", "")
	end
	return table.concat(out, "\n")
end

local function allErrorsText()
	local list, parts = Kit.Errors(), {}
	for i = 1, #list do parts[#parts + 1] = Kit.ErrorText(list[i]) end
	return table.concat(parts, "\n\n")
end

local function errFill(r, e, idx)
	r.bg:SetColorTexture(unpack(idx % 2 == 0 and C.rowAlt or { 0, 0, 0, 0 }))
	r.head:SetText(string.format("|cffff6060%dx|r %s · %s  |cff9d9d9d%s bis %s, v%s|r", e.n, ownerName(e.owner), e.where, e.first, e.last, e.v or "?"))
	r.msg:SetText(e.msg)
end

hub:AddPage("Fehler", function(p)
	local intro = W.Label(p, "Fehler aus allen Kaboom-Addons, neueste zuerst. Klick auf einen Fehler: er steht unten markiert, Strg+C kopiert ihn.", "GameFontHighlightSmall")
	intro:SetPoint("TOPLEFT", 4, -4)
	intro:SetPoint("RIGHT", -212, 0)
	local clear = W.Button(p, "Liste leeren", 96, 22)
	clear:SetPoint("TOPRIGHT", -4, -2)
	clear:SetScript("OnClick", function() Kit.ClearErrors() end)
	local all = W.Button(p, "Alle kopieren", 100, 22)
	all:SetPoint("RIGHT", clear, "LEFT", -6, 0)
	all:SetScript("OnClick", function() if errPage.ShowCopy then errPage.ShowCopy(nil) end end)
	W.Tip(all, "Alle kopieren", "Alle Fehler mit der Stelle im Code unten ins Feld, markiert. Dann Strg+C.")
	local copy = W.CopyBox(p)
	copy:SetPoint("BOTTOMLEFT", 0, 0)
	copy:SetPoint("BOTTOMRIGHT", 0, 0)
	copy:SetHeight(120)
	errPage.copy = copy
	errPage.ShowCopy = function(e)
		local text = e and Kit.ErrorText(e) or allErrorsText()
		if text == "" then text = "Keine Fehler aufgezeichnet." end
		errPage.picked = true
		copy:SetText(text)
		copy:SelectAll()
	end
	local box = W.Box(p)
	box:SetPoint("TOPLEFT", 0, -32)
	box:SetPoint("BOTTOMRIGHT", copy, "TOPRIGHT", 0, 6)
	local list = W.List(box, ERR_H, errRow, errFill)
	list:SetPoint("TOPLEFT", 6, -6)
	list:SetPoint("BOTTOMRIGHT", -6, 6)
	errPage.list = list
	local empty = W.Label(box, "Keine Fehler aufgezeichnet.", "GameFontDisable", "CENTER")
	empty:SetPoint("CENTER")
	errPage.empty = empty
end, function(full)
	if not full then return end
	local list = Kit.Errors()
	errPage.list:SetData(list)
	errPage.empty:SetShown(#list == 0)
	-- Hinweis nur, solange nichts ausgewählt ist (ein neuer Fehler soll die Auswahl nicht wegwischen)
	if #list == 0 then errPage.picked = nil end
	if errPage.copy and not errPage.picked then
		errPage.copy:SetText(#list == 0 and "" or "Fehler anklicken oder „Alle kopieren“, dann Strg+C.")
	end
end)

Kit:Listen("ERRORS", function() if hub.current == "Fehler" then hub:Refresh(true) end end)
Kit:Listen("ADDONS", function() if hub.current == "Addons" then hub:Refresh(true) end end)
Kit:Listen("PRICES", function() if hub.current == "Addons" then hub:Refresh(true) end end)

---------------------------------------------------------------------------
-- Reiter "Hilfe" (seit 0.16.0): kopierbarer Bericht mit Versionen und Fehlern zum Melden.
-- Sendet nichts: der Spieler kopiert den Text selbst und schickt ihn, wohin er will.
---------------------------------------------------------------------------
Kit.ISSUES_URL = "https://github.com/Kaboomboy12/kaboom-support/issues" -- öffentliches Repo nur für Meldungen
local helpPage = {}
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
local NumAddOns = (C_AddOns and C_AddOns.GetNumAddOns) or _G.GetNumAddOns
local AddOnInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or _G.GetAddOnInfo
local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded

function Kit.Report()
	local out = {}
	local function add(fmt, ...) out[#out + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt end
	add("Kaboom-Bericht vom %s", date("%d.%m.%Y %H:%M"))
	local v, build, bdate, toc = GetBuildInfo()
	add("Spiel: %s (Build %s, %s), Interface %s, Sprache %s", tostring(v), tostring(build), tostring(bdate), tostring(toc), GetLocale and GetLocale() or "?")
	add("Stil: %s, Schrift %d %%", W.Style() == "modern" and "Modern" or "Klassisch", math.floor(((Kit.opt and Kit.opt.fontScale) or 1) * 100 + 0.5))
	add("")
	add("Kaboom-Addons:")
	local seen = {}
	if NumAddOns and AddOnInfo then
		for i = 1, NumAddOns() do
			local name = AddOnInfo(i)
			if name and (name:find("^Kaboom") or name == "ScalableLoot") then
				seen[name] = true
				local loaded = IsLoaded and IsLoaded(name)
				add("- %s %s%s", name, (GetMeta and GetMeta(name, "Version")) or "?", loaded and "" or " (nicht geladen)")
			end
		end
	end
	for _, name in ipairs(Kit.addonOrder or {}) do
		if not seen[name] then add("- %s %s", name, Kit.addons[name].version or "?") end
	end
	add("")
	local list = Kit.Errors()
	if #list == 0 then
		add("Fehler: keine aufgezeichnet.")
	else
		add("Fehler (neueste zuerst, %d insgesamt):", #list)
		for i = 1, math.min(5, #list) do
			local e = list[i]
			add("%d) %dx %s · %s (v%s, %s bis %s)", i, e.n, ownerName(e.owner), e.where, e.v or "?", e.first, e.last)
			add("   %s", e.msg)
			local shown = 0
			for line in tostring(e.stack or ""):gmatch("[^\n]+") do
				if line:find("AddOns", 1, true) and not line:find("KaboomKit\\Core.lua", 1, true) then
					add("   %s", (line:gsub("Interface\\AddOns\\", "")))
					shown = shown + 1
					if shown >= 4 then break end
				end
			end
		end
	end
	add("")
	add("Was ist passiert? (bitte kurz beschreiben)")
	return table.concat(out, "\n")
end

hub:AddPage("Hilfe", function(p)
	W.Title(p, "Hilfe & Fehler melden", 4, -4)
	local intro = W.Label(p, "Etwas klappt nicht? Klick auf „Bericht erstellen“, dann Strg+C zum Kopieren. Den Text mit einer kurzen Beschreibung als Meldung auf GitHub oder als Kommentar auf der CurseForge-Seite des Addons einfügen. Der Bericht enthält nur Versionen, Einstellungen und Fehler, keine Namen oder Chats. Es wird nichts von selbst verschickt.", "GameFontHighlightSmall")
	intro:SetPoint("TOPLEFT", 4, -24)
	intro:SetPoint("RIGHT", -4, 0)
	local make = W.Button(p, "Bericht erstellen", 140, 22)
	make:SetPoint("TOPLEFT", 4, -72)
	make:SetScript("OnClick", function()
		helpPage.box:SetText(Kit.Report())
		helpPage.box:SelectAll()
	end)
	local linkLabel = W.Label(p, "Meldungen:", "GameFontNormalSmall")
	linkLabel:SetPoint("LEFT", make, "RIGHT", 14, 0)
	local link = W.Input(p, 300)
	link:SetPoint("LEFT", linkLabel, "RIGHT", 6, 0)
	link:SetPoint("RIGHT", p, "RIGHT", -4, 0)
	link:SetText(Kit.ISSUES_URL)
	link:SetCursorPosition(0)
	link:SetScript("OnTextChanged", function(self, user) if user then self:SetText(Kit.ISSUES_URL) self:HighlightText() end end)
	link:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
	W.Tip(link, "Link kopieren", "Anklicken und Strg+C, dann im Browser einfügen.")
	local box = W.CopyBox(p)
	box:SetPoint("TOPLEFT", 0, -102)
	box:SetPoint("BOTTOMRIGHT", 0, 0)
	helpPage.box = box
end, function(full)
	if full and helpPage.box then helpPage.box:SetText(Kit.Report()) end
end)

---------------------------------------------------------------------------
-- Chatbefehle
---------------------------------------------------------------------------
local function printErrors()
	local list = Kit.Errors()
	if #list == 0 then
		Kit.Print("Keine Fehler aufgezeichnet.")
		return
	end
	Kit.Print("%d verschiedene Fehler (neueste zuerst):", #list)
	for i = 1, math.min(8, #list) do
		local e = list[i]
		Kit.Print("|cffff6060%dx|r %s · %s: %s |cff9d9d9d(%s bis %s, v%s)|r", e.n, ownerName(e.owner), e.where, e.msg, e.first, e.last, e.v or "?")
		local shown = 0
		for line in tostring(e.stack or ""):gmatch("[^\n]+") do
			if line:find("AddOns", 1, true) and not line:find("KaboomKit\\Core.lua", 1, true) then
				DEFAULT_CHAT_FRAME:AddMessage("    |cff9d9d9d" .. line:gsub("Interface\\AddOns\\", "") .. "|r")
				shown = shown + 1
				if shown >= 3 then break end
			end
		end
	end
end

SLASH_KABOOM1 = "/kaboom"
SlashCmdList.KABOOM = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "fehler" or msg == "errors" then
		printErrors()
	elseif msg == "fehler leer" then
		Kit.ClearErrors()
		Kit.Print("Fehlerliste geleert.")
	elseif msg == "bericht" or msg == "report" then
		if not Kit.db then return end
		hub:Show("Hilfe")
	elseif msg == "task" or msg == "tasks" or msg == "taskmanager" then
		if not Kit.db then return end
		Kit.Call("Taskmanager", Kit.Tasks.Toggle, Kit.Tasks)
	elseif msg == "hilfe" or msg == "help" then
		Kit.Print("/kaboom - Übersicht · /kaboom task - Taskmanager · /kaboom fehler - Fehler anzeigen · /kaboom fehler leer · /kaboom bericht - Fehlerbericht zum Kopieren")
	else
		if not Kit.db then return end
		hub:Toggle()
	end
end

---------------------------------------------------------------------------
-- Knopf an der Minikarte (seit 0.9.0): Bombe, Klick öffnet die Übersicht.
-- Sitzt unten rechts, ziehbar, abschaltbar. Linksklick: Übersicht, Rechtsklick: Menü mit allen Kaboom-Addons
-- (auch wenn deren eigener Knopf aus ist).
---------------------------------------------------------------------------
function Kit.AddonMenu(anchor)
	local entries = { { text = "Übersicht (/kaboom)", onClick = function() hub:Toggle() end } }
	for _, name in ipairs(Kit.addonOrder) do
		local a = Kit.addons[name]
		if a.open then
			entries[#entries + 1] = { text = a.title, onClick = function() Kit.Call(a.name, a.open) end }
		end
	end
	W.Menu(anchor, entries)
end
function Kit.UpdateMinimapButton()
	if not Kit.opt then return end
	local on = Kit.opt.minimapButton ~= false
	if Kit.minimapButton then
		Kit.minimapButton:SetShown(on)
		return
	end
	if not on then return end
	Kit.opt.minimap = Kit.opt.minimap or {}
	Kit.minimapButton = W.MinimapButton({
		name = "KaboomKitMinimapButton",
		icon = "Interface\\Icons\\INV_Misc_Bomb_04",
		title = "Kaboom",
		tip = "Linksklick: Übersicht öffnen oder schließen (/kaboom).\nRechtsklick: ein Kaboom-Addon öffnen.",
		angle = 315,
		store = function() return Kit.opt.minimap end,
		onClick = function(self, button)
			if button == "RightButton" then Kit.AddonMenu(self) else hub:Toggle() end
		end,
	})
end
Kit:Listen("LOADED", function()
	Kit.opt.minimap = Kit.opt.minimap or {}
	-- Platz bis 0.10.0 war unten links (250°): auf den neuen Standard unten rechts umstellen
	if not Kit.opt.minimapMoved then
		Kit.opt.minimapMoved = true
		Kit.opt.minimap.angle = nil
	end
	Kit.UpdateMinimapButton()
end)

Kit:On("PLAYER_LOGIN", function()
	local n = #Kit.addonOrder
	Kit.Print("v%s geladen%s. /kaboom öffnet die Übersicht.", Kit.VERSION, n > 0 and string.format(" (%d Addon%s)", n, n == 1 and "" or "s") or "")
end)
