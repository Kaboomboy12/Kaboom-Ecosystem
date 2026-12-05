-- Kaboom Capital Lite (von Hand gepflegt): Anbindung an KaboomKit, Knopf „Komplettscan“ am AH,
-- Preise beim Stöbern des Spielers, Chatbefehle /clite.
-- Alles andere (Verlauf, Komplettscan, Tooltip, kleiner AH-Graph) kommt 1:1 aus Kaboom Capital (tools/make-lite.py).
-- Nur lesen: kein Kaufen, kein Verkaufen, keine Nachrichten an andere.
local Kit = _G.KaboomKit
local ADDON = ...
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 2 then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local ICON = "Interface\\Icons\\INV_Misc_Coin_04"

---------------------------------------------------------------------------
-- Volles Capital aktiv: Lite bleibt aus, meldet sich nur in der Übersicht
---------------------------------------------------------------------------
if KaboomCapitalLiteOff then
	local A = Kit.NewAddon(ADDON, {
		title = "Kaboom Capital Lite",
		desc = "Aus, weil das volle Kaboom Capital aktiv ist (Capital kann alles, was Lite kann).",
		icon = ICON,
		open = function() if _G.ScalableLoot and _G.ScalableLoot.ShowWindow then _G.ScalableLoot:ShowWindow() end end,
	})
	A:On("PLAYER_LOGIN", function()
		KaboomCapitalLiteDB = KaboomCapitalLiteDB or {}
		if not KaboomCapitalLiteDB.warnedOff then
			KaboomCapitalLiteDB.warnedOff = true
			A.Print("Das volle Kaboom Capital ist aktiv, darum bleibt Capital Lite aus. Du kannst Lite deaktivieren.")
		end
	end)
	SLASH_KABOOMCAPITALLITE1 = "/clite"
	SlashCmdList.KABOOMCAPITALLITE = function()
		A.Print("Aus, weil das volle Kaboom Capital aktiv ist. Capital: /sloot")
	end
	return
end

local FB = KaboomCapitalLiteFB
local W = FB.W
local H = FB.History
local AH = C_AuctionHouse

local KA = Kit.NewAddon(ADDON, {
	title = "Kaboom Capital Lite",
	desc = "Kaboom Capital ohne Hauptfenster: AH-Preise mit Verlauf, Komplettscan, alle Tooltip-Zeilen und der kleine Graph am AH.",
	icon = ICON,
	open = function() if FB.LiteStatus then FB.LiteStatus() end end,
})
FB.Kaboom = KA

-- Preise für die anderen Kaboom-Addons (Professions, Looter, Rucksack): Fraktions-AH, sonst neutral
Kit.RegisterPriceSource("Kaboom Capital Lite", function(itemID)
	if not (FB.R and H and H.Price) then return nil end
	local p, t = H:Price(itemID, "faction")
	if not p then p, t = H:Price(itemID, "neutral") end
	return p, t
end, 60)

-- Fehler zusätzlich in die gemeinsame Liste (ohne zweite Chat-Meldung)
local report = FB.ReportError
FB.ReportError = function(info, where)
	report(info, where)
	pcall(Kit.ReportError, type(info) == "table" and info or { msg = tostring(info), stack = "" }, where, ADDON, true)
end

-- Sollte Capital doch nach Lite geladen sein: Hinweis, beide zusammen zeigen alles doppelt
FB:On("PLAYER_LOGIN", function()
	if _G.ScalableLoot then
		FB.Print("|cffff6060Kaboom Capital und Capital Lite sind beide an.|r Bitte eins davon ausschalten (Capital kann alles, was Lite kann).")
	end
end)

-- Aussehen: Stil und Schriftgröße kommen aus KaboomKit (/kaboom)
FB:Listen("LOADED", function()
	if not (Kit.opt and FB.opt) then return end
	FB.opt.style = Kit.opt.style or FB.opt.style
	FB.opt.fontScale = Kit.opt.fontScale or FB.opt.fontScale
	if W.ApplyFontScale then pcall(W.ApplyFontScale) end
	if KaboomCapitalLiteMigrated then
		FB.Print("Neu: Lite hat jetzt Verlauf, alle Tooltip-Zeilen und den kleinen Graph am AH. Die alten Lite-Preise wurden geleert, bitte am AH einmal „Komplettscan“ klicken.")
		KaboomCapitalLiteMigrated = nil
	elseif not next(FB.R.hist or {}) and not next(FB.R.full or {}) then
		FB.Print("Noch keine AH-Preise. Am Auktionshaus oben auf „Komplettscan“ klicken, dann sind Preise, Tooltip und Graph da.")
	end
end)
if Kit.W and Kit.W.ApplyFontScale then
	local kitApply = Kit.W.ApplyFontScale
	Kit.W.ApplyFontScale = function(...)
		kitApply(...)
		if FB.opt and Kit.opt then
			FB.opt.fontScale = Kit.opt.fontScale
			pcall(W.ApplyFontScale)
		end
	end
end

---------------------------------------------------------------------------
-- Preise beim Stöbern: was der Spieler selbst im AH sucht, kommt in den Verlauf
-- (Capital nimmt nur die Antworten auf seine eigenen Abfragen; Lite hat keine Liste, also das hier)
---------------------------------------------------------------------------
local function readBrowse()
	if not (FB.R and AH and AH.GetBrowseResults) then return end
	if FB.Scan and FB.Scan.msg then return end -- eigene Abfrage läuft, die wertet Scanner.lua aus
	local house, n = H.scanHouse, 0
	for _, row in ipairs(AH.GetBrowseResults() or {}) do
		local id = row.itemKey and row.itemKey.itemID
		if id and row.minPrice and row.minPrice > 0 then
			H:Sample(id, row.minPrice, row.totalQuantity, house)
			n = n + 1
		end
	end
	if n > 0 then
		FB.MarkScan(house)
		FB:Fire("DATA")
	end
end
local function readCommodity(itemID)
	if not (FB.R and itemID and AH and AH.GetCommoditySearchResultInfo) then return end
	local ok, info = pcall(AH.GetCommoditySearchResultInfo, itemID, 1)
	if not (ok and info and info.unitPrice and info.unitPrice > 0) then return end
	local qty
	if AH.GetCommoditySearchResultsQuantity then
		local okQ, q = pcall(AH.GetCommoditySearchResultsQuantity, itemID)
		if okQ then qty = q end
	end
	H:Sample(itemID, info.unitPrice, qty, H.scanHouse)
	FB:Fire("DATA")
end
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", readBrowse)
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", readBrowse)
FB:On("COMMODITY_SEARCH_RESULTS_UPDATED", readCommodity)

---------------------------------------------------------------------------
-- Knopf „Komplettscan“ oben rechts über dem AH-Fenster
---------------------------------------------------------------------------
local FULL_WAIT = 15 * 60 + 5
local button
local function buttonText()
	local status = FB.Scan and FB.Scan.FullStatus and FB.Scan.FullStatus()
	if status then return status:gsub("^Komplettscan ", "Scan "):gsub("wartet auf das AH %.%.%.", "wartet ...") end
	local left = FULL_WAIT - (time() - ((FB.R and FB.R.fullAt) or 0))
	if left > 0 then return string.format("Scan in %d Min.", math.ceil(left / 60)) end
	return "Komplettscan"
end
local function makeButton()
	if button or not _G.AuctionHouseFrame then return end
	local b = Kit.W.Button(_G.AuctionHouseFrame, "Komplettscan", 130, 22)
	b:SetPoint("BOTTOMRIGHT", _G.AuctionHouseFrame, "TOPRIGHT", -8, 4)
	b:SetScript("OnClick", function() FB.Call("Komplettscan", FB.FullScan, FB, true) end)
	Kit.W.Tip(b, "Kaboom Capital Lite", "Liest alle Auktionen auf einmal: Preis und Bestand je Gegenstand für den Verlauf. Das Spiel erlaubt das alle 15 Minuten. Von selbst passiert es höchstens einmal pro Stunde beim Öffnen des AH.")
	local t = 0
	b:SetScript("OnUpdate", function(self, dt)
		t = t + dt
		if t < 1 then return end
		t = 0
		local label = buttonText()
		if self:GetText() ~= label then self:SetText(label) end
	end)
	b:SetText(buttonText())
	button = b
end
FB:On("AUCTION_HOUSE_SHOW", function() FB.Call("Komplettscan-Knopf", makeButton) end)

---------------------------------------------------------------------------
-- Chatbefehle
---------------------------------------------------------------------------
function FB.LiteStatus()
	if not FB.R then return end
	local n, full = 0, 0
	for _ in pairs(FB.R.hist or {}) do n = n + 1 end
	for _ in pairs(FB.R.full or {}) do full = full + 1 end
	local tip = FB.opt.tooltip or {}
	FB.Print("%s Gegenstände mit Verlauf, %s aus dem Komplettscan. Letzter Komplettscan: %s.", FB.Num(n), FB.Num(full),
		FB.R.fullAt and FB.Ago(time() - FB.R.fullAt) or "noch nie")
	FB.Print("/clite scan – Komplettscan (AH offen) · /clite auto – automatischer Scan an/aus (jetzt: %s) · /clite tooltip – Tooltip an/aus (jetzt: %s) · /clite graph – Graph am AH an/aus (jetzt: %s) · /clite fehler",
		FB.opt.fullAuto ~= false and "an" or "aus", tip.when ~= "never" and "an" or "aus", FB.opt.ahPeek ~= false and "an" or "aus")
end

SLASH_KABOOMCAPITALLITE1 = "/clite"
SlashCmdList.KABOOMCAPITALLITE = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "fehler" or msg == "errors" then return FB.PrintErrors() end
	if not (FB.R and FB.opt) then return end
	if msg == "scan" then
		FB.Call("Komplettscan", FB.FullScan, FB, true)
	elseif msg == "auto" then
		FB.opt.fullAuto = FB.opt.fullAuto == false
		FB.Print("Automatischer Komplettscan: %s", FB.opt.fullAuto and "an" or "aus")
	elseif msg == "tooltip" then
		local tip = FB.opt.tooltip
		tip.when = tip.when == "never" and "always" or "never"
		FB.Print("Kaboom-Zeilen im Tooltip: %s", tip.when == "never" and "aus" or "an")
	elseif msg == "graph" then
		FB.opt.ahPeek = FB.opt.ahPeek == false
		FB.Print("Graph am Auktionshaus: %s", FB.opt.ahPeek and "an" or "aus")
	else
		FB.LiteStatus()
	end
end
