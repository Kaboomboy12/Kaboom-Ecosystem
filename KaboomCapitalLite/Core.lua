-- Kaboom Capital Lite: nur AH-Preise für die anderen Kaboom-Addons (Professions, Looter).
-- * Komplettscan (ReplicateItems) beim Öffnen des AH, höchstens einmal pro Stunde von selbst, sonst per Knopf/Befehl
-- * Preise beim normalen Stöbern im AH (Suchergebnisse) werden mitgenommen
-- * Gibt die Preise über Kit.RegisterPriceSource weiter (Kit.Price). Händlerpreise liefert KaboomKit selbst.
-- Nur lesen: kein Kaufen, kein Verkaufen, keine Nachrichten an andere.
-- Ist das volle Kaboom Capital aktiv, bleibt Lite komplett still (Capital hat dieselben Preise und mehr).
local Kit = KaboomKit
local ADDON = ...
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 2 then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local AH = C_AuctionHouse
local FULL_COOLDOWN = 15 * 60 + 5 -- Spielgrenze für den Komplettscan
local FULL_AUTO = 3600            -- von selbst höchstens einmal pro Stunde
local CHUNK = 1500                -- Auktionen je Bild beim Auslesen

local CL = Kit.NewAddon(ADDON, {
	title = "Kaboom Capital Lite",
	desc = "Nur AH-Preise für Professions und Looter: Komplettscan und Preise beim Stöbern. Ohne Verlauf und Analyse.",
	icon = "Interface\\Icons\\INV_Misc_Coin_04",
	open = function() KaboomCapitalLite:Status() end,
})
_G.KaboomCapitalLite = CL

local function capitalActive()
	if _G.ScalableLoot then return true end
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
	return loaded and loaded("KaboomCapital") and true or false
end

---------------------------------------------------------------------------
-- Daten: db.realms["Realm - Fraktion"] = { p = { [itemID] = Kupfer }, t = { [itemID] = time() }, fullAt, fullN }
---------------------------------------------------------------------------
local function realmKey() return (GetRealmName() or "?") .. " - " .. (UnitFactionGroup("player") or "?") end
function CL:Realm()
	local key = realmKey()
	local r = self.db.realms[key]
	if not r then
		r = { p = {}, t = {} }
		self.db.realms[key] = r
	end
	return r
end
local function store(r, id, price, at)
	if not (id and price and price > 0) then return end
	r.p[id] = math.floor(price + 0.5)
	r.t[id] = at
end

function CL:Price(itemID)
	if not (self.db and itemID) then return nil end
	local r = self:Realm()
	local p = r.p[itemID]
	if p then return p, r.t[itemID] end
end

---------------------------------------------------------------------------
-- Preise beim Stöbern
---------------------------------------------------------------------------
local ahOpen = false
local function readBrowse()
	if not (CL.active and AH and AH.GetBrowseResults) then return end
	local r, now, n = CL:Realm(), time(), 0
	for _, res in ipairs(AH.GetBrowseResults() or {}) do
		local id = res.itemKey and res.itemKey.itemID
		if id and res.minPrice and res.minPrice > 0 then
			store(r, id, res.minPrice, now)
			n = n + 1
		end
	end
	if n > 0 then Kit:Fire("PRICES") end
end
local function readCommodity(itemID)
	if not (CL.active and itemID and AH and AH.GetCommoditySearchResultInfo) then return end
	local ok, info = pcall(AH.GetCommoditySearchResultInfo, itemID, 1)
	if ok and info and info.unitPrice and info.unitPrice > 0 then
		store(CL:Realm(), itemID, info.unitPrice, time())
		Kit:Fire("PRICES")
	end
end

---------------------------------------------------------------------------
-- Komplettscan
---------------------------------------------------------------------------
local FS = { state = "idle" }
local proc = CreateFrame("Frame")
proc:Hide()

local function finish()
	proc:Hide()
	local r, now, n = CL:Realm(), time(), 0
	for id, a in pairs(FS.agg) do
		store(r, id, a, now)
		n = n + 1
	end
	r.fullN = n
	FS.state, FS.agg = "idle", nil
	CL.Print("Komplettscan fertig: %s Gegenstände.", Kit.Num(n))
	CL:UpdateButton()
	Kit:Fire("PRICES")
end
proc:SetScript("OnUpdate", CL.SafeUpdate("Komplettscan", function()
	local total, i, agg = FS.total or 0, FS.i or 0, FS.agg
	local stop = math.min(total, i + CHUNK)
	while i < stop do
		local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = AH.GetReplicateItemInfo(i)
		count, buyout = tonumber(count) or 0, tonumber(buyout) or 0
		if itemID and count > 0 and buyout > 0 then
			local unit = buyout / count
			if not agg[itemID] or unit < agg[itemID] then agg[itemID] = unit end
		end
		i = i + 1
	end
	FS.i = i
	if i >= total then finish() end
end))

function CL:FullWait()
	return math.max(0, FULL_COOLDOWN - (time() - (self:Realm().fullAt or 0)))
end
function CL:FullScan(manual)
	if not self.active then return false end
	if not (ahOpen and AH and AH.ReplicateItems) then
		if manual then self.Print("Komplettscan geht nur bei offenem Auktionshaus.") end
		return false
	end
	if FS.state ~= "idle" then
		if manual then self.Print("Komplettscan läuft schon.") end
		return false
	end
	local wait = self:FullWait()
	if wait > 0 then
		if manual then self.Print("Komplettscan erst wieder in %d Min. möglich (Spielgrenze).", math.ceil(wait / 60)) end
		return false
	end
	FS.state = "wait"
	if not pcall(AH.ReplicateItems) then
		FS.state = "idle"
		return false
	end
	self:Realm().fullAt = time()
	self.Print("Komplettscan gestartet, das dauert einen Moment ...")
	self:UpdateButton()
	C_Timer.After(90, function()
		if FS.state == "wait" then
			FS.state = "idle"
			CL.Print("Komplettscan: keine Antwort vom Auktionshaus.")
			CL:UpdateButton()
		end
	end)
	return true
end

---------------------------------------------------------------------------
-- Knopf am Auktionshaus (oberhalb des Fensters, rechts)
---------------------------------------------------------------------------
function CL:UpdateButton()
	local b = self.button
	if not b then return end
	local label
	if FS.state == "wait" then label = "Scan wartet ..."
	elseif FS.state == "read" then label = string.format("Scan %d %%", math.floor((FS.i or 0) / math.max(1, FS.total or 1) * 100))
	else
		local wait = self:FullWait()
		label = wait > 0 and string.format("Scan in %d Min.", math.ceil(wait / 60)) or "Komplettscan"
	end
	if b.GetText and b:GetText() == label then return end
	b:SetText(label)
end
function CL:MakeButton()
	if self.button or not _G.AuctionHouseFrame then return end
	local b = Kit.W.Button(_G.AuctionHouseFrame, "Komplettscan", 130, 22)
	b:SetPoint("BOTTOMRIGHT", _G.AuctionHouseFrame, "TOPRIGHT", -8, 4)
	b:SetScript("OnClick", function() CL:FullScan(true) end)
	Kit.W.Tip(b, "Kaboom Capital Lite", "Liest alle Auktionen auf einmal und merkt sich den günstigsten Preis je Gegenstand. Das Spiel erlaubt das alle 15 Minuten. Von selbst passiert es höchstens einmal pro Stunde beim Öffnen des AH.")
	local t = 0
	b:SetScript("OnUpdate", function(_, dt)
		t = t + dt
		if t > 1 then t = 0; CL:UpdateButton() end
	end)
	self.button = b
	self:UpdateButton()
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------
CL:On("AUCTION_HOUSE_SHOW", function()
	ahOpen = true
	if not CL.active then return end
	CL:MakeButton()
	if CL.button then CL.button:Show() end
	C_Timer.After(6, function()
		if ahOpen and CL.opt.fullAuto and time() - (CL:Realm().fullAt or 0) >= FULL_AUTO then
			CL.Call("Komplettscan", CL.FullScan, CL, false)
		end
	end)
end)
CL:On("AUCTION_HOUSE_CLOSED", function()
	ahOpen = false
	if not CL.active then C_Timer.After(5, function() CL.Call("Übernahme", CL.SyncFromCapital, CL) end) end
	if FS.state ~= "idle" then
		proc:Hide()
		FS.state, FS.agg = "idle", nil
	end
end)
CL:On("REPLICATE_ITEM_LIST_UPDATE", function()
	if FS.state ~= "wait" then return end
	FS.state = "read"
	FS.total = AH.GetNumReplicateItems and AH.GetNumReplicateItems() or 0
	FS.i, FS.agg = 0, {}
	proc:Show()
end)
CL:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", readBrowse)
CL:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", readBrowse)
CL:On("COMMODITY_SEARCH_RESULTS_UPDATED", readCommodity)

CL:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomCapitalLiteDB = KaboomCapitalLiteDB or {}
	local db = KaboomCapitalLiteDB
	db.version = 1
	db.opt = db.opt or {}
	if db.opt.fullAuto == nil then db.opt.fullAuto = true end
	db.realms = db.realms or {}
	CL.db, CL.opt = db, db.opt
end)

CL:On("PLAYER_LOGIN", function()
	if capitalActive() then
		CL.active = false
		if not CL.opt.warned then
			CL.Print("Das volle Kaboom Capital ist aktiv, darum scannt Capital Lite nicht selbst. Es übernimmt still die Preise von Capital, damit sie da sind, wenn du Capital ausschaltest.")
			CL.opt.warned = true
		end
		C_Timer.After(20, function() CL.Call("Übernahme", CL.SyncFromCapital, CL) end)
		return
	end
	CL.opt.warned = nil
	CL.active = true
	-- Preise für alle Kaboom-Addons (das volle Capital meldet sich mit 80 und hätte Vorrang)
	Kit.RegisterPriceSource("Kaboom Capital Lite", function(itemID) return CL:Price(itemID) end, 60)
	if next(CL:Realm().p) == nil then
		CL.Print("Noch keine AH-Preise. Am Auktionshaus auf „Komplettscan“ (über dem AH-Fenster) klicken, dann sind die Preise für Professions und Looter da.")
	end
end)

---------------------------------------------------------------------------
-- Übernahme aus dem vollen Capital (seit 0.2.0): Solange Capital aktiv ist, schreibt Lite still dessen
-- aktuelle Preise in die eigene Liste mit (kurz nach dem Einloggen und nach jedem AH-Besuch, in Häppchen).
-- So hat Lite sofort Preise, wenn man Capital später ausschaltet.
---------------------------------------------------------------------------
local SYNC_CHUNK = 300
local SY = {}
local syncer = CreateFrame("Frame")
syncer:Hide()
syncer:SetScript("OnUpdate", CL.SafeUpdate("Übernahme", function()
	local FB, H = _G.ScalableLoot, nil
	H = FB and FB.History
	if not (H and H.Price and CL.db) then syncer:Hide() return end
	local r, ids, i = CL:Realm(), SY.ids, SY.i
	local stop = math.min(#ids, i + SYNC_CHUNK)
	while i < stop do
		i = i + 1
		local id = ids[i]
		local ok, p, t = pcall(H.Price, H, id, "faction")
		if not (ok and p) then ok, p, t = pcall(H.Price, H, id, "neutral") end
		if ok and p and p > 0 then
			t = t or time()
			if not r.t[id] or t >= r.t[id] then store(r, id, p, t) SY.n = SY.n + 1 end
		end
	end
	SY.i = i
	if i >= #ids then
		syncer:Hide()
		r.syncAt, r.syncN = time(), SY.n
	end
end))

function CL:SyncFromCapital()
	if syncer:IsShown() or not self.db or not capitalActive() then return false end
	local FB = _G.ScalableLoot
	local R = FB and FB.R
	if not (R and FB.History and FB.History.Price) then return false end
	local seen, ids = {}, {}
	for _, key in ipairs({ "hist", "histNeutral", "full", "fullNeutral" }) do
		local t = R[key]
		if type(t) == "table" then
			for id in pairs(t) do
				id = tonumber(id)
				if id and not seen[id] then seen[id] = true ids[#ids + 1] = id end
			end
		end
	end
	SY.ids, SY.i, SY.n = ids, 0, 0
	if #ids > 0 then syncer:Show() end
	return true
end

---------------------------------------------------------------------------
-- Tooltip (seit 0.2.0): AH-Preis aus Lite mit Alter, bei Stapeln auch Stapelpreis. Nur wenn Lite aktiv ist
-- (sonst zeigt Capital seine eigenen Zeilen). Abschaltbar mit /clite tooltip.
---------------------------------------------------------------------------
local function tipLine(tooltip, itemID)
	if not (CL.active and CL.opt and CL.opt.tooltip ~= false and itemID) then return end
	local p, t = CL:Price(itemID)
	local age = t and Kit.Ago and Kit.Ago(time() - t) or ""
	if not p then return end
	tooltip:AddDoubleLine("AH-Preis |cff9d9d9d(" .. age .. ")|r", Kit.MoneyColored(p), 1, 0.82, 0, 1, 1, 1)
	local owner = tooltip.GetOwner and tooltip:GetOwner()
	local count = owner and owner.count
	if type(count) == "number" and count > 1 then
		tooltip:AddDoubleLine("  Stapel (" .. count .. ")", Kit.MoneyColored(p * count), 1, 0.82, 0, 1, 1, 1)
	end
end
local function tipID(tooltip, data)
	if data and data.id then return data.id end
	if not tooltip.GetItem then return nil end
	local _, link = tooltip:GetItem()
	local id = link and link:match("item:(%d+)")
	return id and tonumber(id)
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if tooltip.IsForbidden and tooltip:IsForbidden() then return end
		CL.Call("Tooltip", tipLine, tooltip, tipID(tooltip, data))
	end)
else
	for _, frameName in ipairs({ "GameTooltip", "ItemRefTooltip" }) do
		local frame = _G[frameName]
		if frame and frame.HookScript then
			frame:HookScript("OnTooltipSetItem", function(self) CL.Call("Tooltip", tipLine, self, tipID(self)) end)
		end
	end
end

---------------------------------------------------------------------------
-- Befehle
---------------------------------------------------------------------------
function CL:Status()
	if not self.db then return end
	if not self.active then
		local r = self:Realm()
		self.Print("Scannt nicht selbst, weil das volle Kaboom Capital aktiv ist. Von Capital übernommen: %s Preise (%s).",
			Kit.Num(r.syncN or 0), r.syncAt and Kit.Ago(time() - r.syncAt) or "noch nie")
		return
	end
	local r, n = self:Realm(), 0
	for _ in pairs(r.p) do n = n + 1 end
	self.Print("%s Preise gespeichert (%s). Letzter Komplettscan: %s.", Kit.Num(n), realmKey(),
		r.fullAt and (Kit.Ago and Kit.Ago(time() - r.fullAt) or date("%d.%m. %H:%M", r.fullAt)) or "noch nie")
	self.Print("/clite scan – Komplettscan (AH offen), /clite auto – automatischer Scan an/aus (jetzt: %s), /clite tooltip – AH-Preis im Tooltip an/aus (jetzt: %s)", self.opt.fullAuto and "an" or "aus", self.opt.tooltip ~= false and "an" or "aus")
end

SLASH_KABOOMCAPITALLITE1 = "/clite"
SlashCmdList.KABOOMCAPITALLITE = function(msg)
	if not CL.db then return end
	msg = strlower(strtrim(msg or ""))
	if msg == "scan" then
		CL:FullScan(true)
	elseif msg == "tooltip" then
		CL.opt.tooltip = CL.opt.tooltip == false
		CL.Print("AH-Preis im Tooltip: %s", CL.opt.tooltip and "an" or "aus")
	elseif msg == "auto" then
		CL.opt.fullAuto = not CL.opt.fullAuto
		CL.Print("Automatischer Komplettscan: %s", CL.opt.fullAuto and "an" or "aus")
	else
		CL:Status()
	end
end
