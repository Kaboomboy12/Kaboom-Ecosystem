-- Kaboom Kit: Übersichtsfenster (/kaboom)
-- Reiter: Addons (alle installierten Kaboom-Addons), Aussehen (gilt für alle), Fehler (aus allen Addons)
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
	local prices = W.Label(p, "", "GameFontDisableSmall")
	prices:SetPoint("BOTTOMLEFT", 4, 6)
	prices:SetPoint("RIGHT", -4, 0)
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

	W.Title(p, "Minikarte", 4, -186)
	local mm = W.Check(p, "Kaboom-Bombe an der Minikarte (Klick öffnet diese Übersicht)")
	mm:SetPoint("TOPLEFT", 6, -208)
	mm:SetScript("OnClick", function(self)
		Kit.opt.minimapButton = self:GetChecked() and true or false
		Kit.UpdateMinimapButton()
		look.mmReset:SetShown(Kit.opt.minimapButton)
	end)
	look.mm = mm
	local mmReset = W.Button(p, "Zurücksetzen", 100, 20)
	mmReset:SetPoint("LEFT", mm.label, "RIGHT", 10, 0)
	mmReset:SetScript("OnClick", function()
		Kit.opt.minimap.angle = nil
		if Kit.minimapButton then Kit.minimapButton:Place() end
	end)
	W.Tip(mmReset, "Zurücksetzen", "Setzt die Bombe an ihren Platz unten links an der Minikarte zurück.")
	look.mmReset = mmReset
end, nil, function()
	look.mm:SetChecked(Kit.opt.minimapButton ~= false)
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
	return r
end

local function errFill(r, e, idx)
	r.bg:SetColorTexture(unpack(idx % 2 == 0 and C.rowAlt or { 0, 0, 0, 0 }))
	r.head:SetText(string.format("|cffff6060%dx|r %s · %s  |cff9d9d9d%s bis %s, v%s|r", e.n, ownerName(e.owner), e.where, e.first, e.last, e.v or "?"))
	r.msg:SetText(e.msg)
end

hub:AddPage("Fehler", function(p)
	local intro = W.Label(p, "Fehler aus allen Kaboom-Addons, neueste zuerst. Maus darüber zeigt die Stelle im Code. Zum Melden: /kaboom fehler und den Chat-Text schicken.", "GameFontHighlightSmall")
	intro:SetPoint("TOPLEFT", 4, -4)
	intro:SetPoint("RIGHT", -110, 0)
	local clear = W.Button(p, "Liste leeren", 96, 22)
	clear:SetPoint("TOPRIGHT", -4, -2)
	clear:SetScript("OnClick", function() Kit.ClearErrors() end)
	local box = W.Box(p)
	box:SetPoint("TOPLEFT", 0, -32)
	box:SetPoint("BOTTOMRIGHT", 0, 0)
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
end)

Kit:Listen("ERRORS", function() if hub.current == "Fehler" then hub:Refresh(true) end end)
Kit:Listen("ADDONS", function() if hub.current == "Addons" then hub:Refresh(true) end end)
Kit:Listen("PRICES", function() if hub.current == "Addons" then hub:Refresh(true) end end)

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
	elseif msg == "hilfe" or msg == "help" then
		Kit.Print("/kaboom - Übersicht · /kaboom fehler - Fehler anzeigen · /kaboom fehler leer")
	else
		if not Kit.db then return end
		hub:Toggle()
	end
end

---------------------------------------------------------------------------
-- Knopf an der Minikarte (seit 0.9.0): Bombe, Klick öffnet die Übersicht.
-- Sitzt unten links (Notizen-Schriftrolle links oben, Kaboom-Capital-Münze links), ziehbar, abschaltbar.
---------------------------------------------------------------------------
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
		tip = "Klick: Übersicht aller Kaboom-Addons öffnen oder schließen (/kaboom).",
		angle = 250,
		store = function() return Kit.opt.minimap end,
		onClick = function() hub:Toggle() end,
	})
end
Kit:Listen("LOADED", function()
	Kit.opt.minimap = Kit.opt.minimap or {}
	Kit.UpdateMinimapButton()
end)

Kit:On("PLAYER_LOGIN", function()
	local n = #Kit.addonOrder
	Kit.Print("v%s geladen%s. /kaboom öffnet die Übersicht.", Kit.VERSION, n > 0 and string.format(" (%d Addon%s)", n, n == 1 and "" or "s") or "")
end)
