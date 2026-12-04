-- Anbindung an das Kaboom-Ökosystem (KaboomKit). Läuft nur, wenn KaboomKit geladen ist;
-- ohne KaboomKit arbeitet Kaboom Capital wie bisher allein.
--  * erscheint in der Übersicht /kaboom
--  * stellt seine Preise (Fraktions-AH, sonst neutrales AH) über Kit.Price allen Kaboom-Addons zur Verfügung (nur lesen)
--  * Fehler landen zusätzlich in der gemeinsamen Fehlerliste
--  * Stil (Klassisch/Modern) und Schriftgröße gelten gemeinsam für alle Kaboom-Addons
-- Ordner, Chatbefehle und gespeicherte Daten (ScalableLootDB) bleiben unverändert.
local FB = ScalableLoot
local Kit = _G.KaboomKit
if type(Kit) ~= "table" or not Kit.NewAddon then return end

local W = FB.W
local KA = Kit.NewAddon("KaboomCapital", {
	title = "Kaboom Capital",
	desc = "Auktionshaus-Analyse: Preise und Verlauf, Portfolio, Kauf- und Verkaufsgelegenheiten, Preiswarnung, Tooltip.",
	icon = "Interface\\Icons\\INV_Misc_Coin_02",
	open = function() if FB.ShowWindow then FB:ShowWindow() end end,
})
FB.Kaboom = KA

-- Preise für andere Addons: zuerst Fraktions-AH, sonst neutrales AH
Kit.RegisterPriceSource("Kaboom Capital", function(itemID)
	if not (FB.R and FB.History and FB.History.Price) then return nil end
	local p, t = FB.History:Price(itemID, "faction")
	if not p then p, t = FB.History:Price(itemID, "neutral") end
	return p, t
end, 80)

-- Fehler zusätzlich in die gemeinsame Liste (ohne zweite Chat-Meldung)
local report = FB.ReportError
FB.ReportError = function(info, where)
	report(info, where)
	pcall(Kit.ReportError, type(info) == "table" and info or { msg = tostring(info), stack = "" }, where, "KaboomCapital", true)
end

---------------------------------------------------------------------------
-- Gemeinsames Aussehen
-- Beim ersten Start mit KaboomKit übernimmt der Baukasten die Einstellungen von Kaboom Capital.
-- Danach gilt: was zuletzt geändert wurde (hier in den Optionen oder in /kaboom), gilt für beide.
---------------------------------------------------------------------------
local busy
local function pushFont()
	if busy or not (Kit.opt and FB.opt) then return end
	busy = true
	Kit.opt.fontScale = FB.opt.fontScale
	if Kit.W and Kit.W.ApplyFontScale then pcall(Kit.W.ApplyFontScale) end
	busy = false
end
local function pullFont()
	if busy or not (Kit.opt and FB.opt) then return end
	busy = true
	FB.opt.fontScale = Kit.opt.fontScale
	pcall(W.ApplyFontScale)
	busy = false
end

local slApply = W.ApplyFontScale
W.ApplyFontScale = function(...)
	slApply(...)
	pushFont()
end
if Kit.W and Kit.W.ApplyFontScale then
	local kitApply = Kit.W.ApplyFontScale
	Kit.W.ApplyFontScale = function(...)
		kitApply(...)
		pullFont()
	end
end

local seen = {}
FB:Listen("LOADED", function()
	if not (Kit.db and Kit.opt and FB.opt) then return end
	if not Kit.db.capitalSynced then
		Kit.db.capitalSynced = true
		Kit.opt.style = FB.opt.style or Kit.opt.style
		Kit.opt.fontScale = FB.opt.fontScale or Kit.opt.fontScale
		if Kit.W and Kit.W.ApplyFontScale then pcall(Kit.W.ApplyFontScale) end
	else
		FB.opt.style = Kit.opt.style
		pullFont()
	end
	seen.style = FB.opt.style
end)

-- Stil wird erst beim Neuladen wirksam: beim Abmelden/Neuladen abgleichen, wer ihn geändert hat
FB:On("PLAYER_LOGOUT", function()
	if not (Kit.opt and FB.opt and seen.style) then return end
	if FB.opt.style ~= seen.style then
		Kit.opt.style = FB.opt.style
	elseif Kit.opt.style ~= seen.style then
		FB.opt.style = Kit.opt.style
	end
end)

---------------------------------------------------------------------------
-- Knopf an der Minikarte (Goldmünze): Klick öffnet das Portfolio, Rechtsklick das Fenster wie zuletzt.
-- Sitzt standardmäßig links unten (Notizen-Schriftrolle links oben), lässt sich um die Minikarte ziehen.
-- Abschaltbar unter Optionen > Allgemein; Lage in FB.opt.minimap.angle.
---------------------------------------------------------------------------
local function portfolioOpen()
	local A = FB.AnalyseUI
	return FB.WindowShown and FB:WindowShown() and FB.UI and FB.UI.current == "Analyse"
		and A and A.PortfolioOn and A.PortfolioOn()
end

function FB:OpenPortfolio()
	if not FB.R then return end
	if portfolioOpen() then FB:ToggleWindow() return end
	FB:ShowWindow("Analyse")
	local A = FB.AnalyseUI
	if A and A.ShowPortfolio then A.ShowPortfolio() end
end

function FB:UpdateMinimapButton()
	if not (FB.opt and Kit.W and Kit.W.MinimapButton) then return end
	local on = FB.opt.minimapButton ~= false
	if FB.minimapButton then
		FB.minimapButton:SetShown(on)
		return
	end
	if not on then return end
	FB.opt.minimap = FB.opt.minimap or {}
	FB.minimapButton = Kit.W.MinimapButton({
		name = "KaboomCapitalMinimapButton",
		icon = "Interface\\Icons\\INV_Misc_Coin_02",
		title = "Kaboom Capital",
		tip = "Klick: Portfolio öffnen oder schließen.\nRechtsklick: Fenster öffnen oder schließen.",
		angle = 205,
		store = function() return FB.opt.minimap end,
		onClick = function(_, button)
			if button == "RightButton" then FB:ToggleWindow() else FB:OpenPortfolio() end
		end,
	})
end

FB:Listen("LOADED", function() FB:UpdateMinimapButton() end)
KA:MinimapOption(function() return FB.opt and FB.opt.minimapButton ~= false end, function(on)
	if not FB.opt then return end
	FB.opt.minimapButton = on
	FB:UpdateMinimapButton()
end)
