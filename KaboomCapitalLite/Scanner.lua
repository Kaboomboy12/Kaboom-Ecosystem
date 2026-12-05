-- AUTOMATISCH ERZEUGT aus KaboomCapital/Scanner.lua mit tools/make-lite.py – nicht von Hand ändern,
-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.
if KaboomCapitalLiteOff then return end
-- Kaboom Capital: Abfragen beim Auktionshaus.
-- 1. Runden: alle 10 Minuten werden die beobachteten Gegenstände in Gruppen zu 40 abgefragt,
--    nur solange AH und Fenster offen sind und der Spieler nicht selbst sucht, kauft oder verkauft.
-- 2. Komplettscan (ReplicateItems): alle Auktionen auf einmal, vom Spiel höchstens alle 15 Minuten erlaubt.
-- 3. AH-Favoriten und die eigene Liste abgleichen.
-- Gekauft oder verkauft wird hier nie etwas; BuyInAH öffnet nur die Kaufansicht für den Spieler.
local FB = KaboomCapitalLiteFB
local AH = C_AuctionHouse

local ROUND_INTERVAL = 600   -- so lange gilt ein Preis als frisch
local ROUND_SIZE = 40        -- Gegenstände je Anfrage
local REPLY_WAIT = 1.5       -- so lange auf eine Antwort warten
local RETRY_AFTER = 60       -- ohne Ergebnis: in einer Minute nochmal
local READY_GRACE = 2        -- meldet der Server zu lange „nicht bereit“, trotzdem versuchen
local PLAYER_PAUSE = 120     -- nach einer eigenen Suche des Spielers so lange ruhen
local FAVORITE_WAIT = 3

local order = (Enum and Enum.AuctionHouseSortOrder) or {}
local SORTING = {
	{ sortOrder = order.Price or 0, reverseSort = false },
	{ sortOrder = order.Name or 1, reverseSort = false },
}

local Scan = { ahOpen = false, active = false, msg = nil, sampled = {} }
FB.Scan = Scan

local function now() return GetTime() end
local function holdOff(seconds)
	Scan.pauseUntil = math.max(Scan.pauseUntil or 0, now() + seconds)
end
-- Gegenstand in RETRY_AFTER Sekunden erneut fragen
local function retrySoon(id, t) Scan.sampled[id] = t - ROUND_INTERVAL + RETRY_AFTER end
local function isDue(id, t) return t - (Scan.sampled[id] or -1e9) >= ROUND_INTERVAL end

-- Anfragen, die von uns selbst kommen, sollen nicht als Suche des Spielers zählen
local selfCall = false
local function quietly(fn, ...)
	selfCall = true
	local ok = pcall(fn, ...)
	selfCall = false
	return ok
end

---------------------------------------------------------------------------
-- Rücksicht auf den Spieler und den Server
---------------------------------------------------------------------------
local busySince
local function serverAccepts()
	if not AH.IsThrottledMessageSystemReady then return true end
	if AH.IsThrottledMessageSystemReady() then
		busySince = nil
		return true
	end
	local t = now()
	if not busySince then busySince = t end
	if t - busySince < READY_GRACE then return false end
	busySince = t
	return true
end

local function playerSearched()
	if selfCall then return end
	if Scan.msg then Scan.msg.spoiled = true end
	holdOff(PLAYER_PAUSE)
end
for _, api in ipairs({ "SendBrowseQuery", "SearchForItemKeys", "SendSearchQuery" }) do
	if type(AH[api]) == "function" then hooksecurefunc(AH, api, playerSearched) end
end

local TRADE_PANELS = { "CommoditiesBuyFrame", "ItemBuyFrame", "ItemSellFrame", "CommoditiesSellFrame", "WoWTokenResults" }
local function playerTrading()
	local frame = _G.AuctionHouseFrame
	if not (frame and frame:IsShown()) then return false end
	for _, key in ipairs(TRADE_PANELS) do
		local panel = frame[key]
		if panel and panel:IsShown() then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Runden
---------------------------------------------------------------------------
local function askNextGroup(t)
	if not AH.SearchForItemKeys or Scan.noLook then return end
	if t - (Scan.lastRoundCheck or 0) < 1 then return end
	Scan.lastRoundCheck = t
	local keys, wanted = {}, {}
	for _, id in ipairs((FB:TrackedIDs())) do
		if isDue(id, t) then
			keys[#keys + 1] = AH.MakeItemKey(id)
			wanted[id] = true
			if #keys >= ROUND_SIZE then break end
		end
	end
	if #keys == 0 then return end
	Scan.msg = { ids = wanted, at = t, house = FB.History.scanHouse }
	if not quietly(AH.SearchForItemKeys, keys, SORTING) then
		-- abgelehnt: diese Gruppe erst in der nächsten Runde wieder
		Scan.msg = nil
		for id in pairs(wanted) do Scan.sampled[id] = t end
	end
end

-- Letzter Scan je AH (seit 1.6.2, gespeichert): R.scanAt = { faction = time(), neutral = time() }
function FB.MarkScan(house)
	if not (FB.R and house) then return end
	FB.R.scanAt = FB.R.scanAt or {}
	FB.R.scanAt[house] = time()
end

local function takeAnswer()
	local msg = Scan.msg
	if not msg then return end
	local t = now()
	Scan.lastRoundAt = time()
	msg.seen = msg.seen or {}
	-- AH gewechselt: Ergebnisse gehören nicht zu dieser Anfrage
	if msg.house ~= FB.History.scanHouse then msg.spoiled = true else FB.MarkScan(msg.house) end
	local results = (AH.GetBrowseResults and AH.GetBrowseResults()) or {}
	local ours = 0
	for _, row in ipairs(results) do
		local id = row.itemKey and row.itemKey.itemID
		if id and msg.ids[id] then
			ours = ours + 1
			if not msg.spoiled and not msg.seen[id] then
				msg.seen[id] = true
				if row.minPrice and row.minPrice > 0 then
					Scan.sampled[id] = t
					FB.History:Sample(id, row.minPrice, row.totalQuantity, msg.house)
				else
					retrySoon(id, t)
				end
			end
		end
	end
	-- lauter fremde Ergebnisse: das war die Suche des Spielers, nicht unsere
	if #results > 0 and ours == 0 then msg.spoiled = true end
	local incomplete = false
	for id in pairs(msg.ids) do
		if not msg.seen[id] then incomplete = true break end
	end
	local allThere = not AH.HasFullBrowseResults or AH.HasFullBrowseResults()
	if incomplete and not allThere and not msg.spoiled and AH.RequestMoreBrowseResults then
		msg.at = t
		quietly(AH.RequestMoreBrowseResults)
		return
	end
	for id in pairs(msg.ids) do
		if not msg.seen[id] then retrySoon(id, t) end
	end
	Scan.msg = nil
	FB:Fire("DATA")
end
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", takeAnswer)
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", takeAnswer)

function Scan.Pending()
	if not Scan.ahOpen then return 0 end
	local t, count = now(), 0
	for _, id in ipairs((FB:TrackedIDs())) do
		if isDue(id, t) then count = count + 1 end
	end
	return count
end

function FB:ScanNow()
	if not Scan.ahOpen then
		FB.Print("Aktualisieren geht nur bei offenem Auktionshaus.")
		return false
	end
	wipe(Scan.sampled)
	Scan.pauseUntil = 0
	Scan.msg = nil
	return true
end

local function step()
	if not (Scan.ahOpen and Scan.active) then return end
	local t = now()
	local msg = Scan.msg
	if msg and t - msg.at > REPLY_WAIT then
		-- keine Antwort: was fehlt, später nochmal
		for id in pairs(msg.ids) do
			if not (msg.seen and msg.seen[id]) then retrySoon(id, t) end
		end
		Scan.msg = nil
	end
	if Scan.msg or t < (Scan.pauseUntil or 0) or playerTrading() or not serverAccepts() then return end
	askNextGroup(t)
end

local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", FB.SafeUpdate("Abfrage", step))
FB:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() if Scan.active then step() end end)
FB:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() Scan.msg = nil end)

function FB:SetActive(on)
	Scan.active = on and true or false
	ticker:SetShown(Scan.active and Scan.ahOpen)
end
function FB:PauseLooks(seconds) holdOff(seconds or 1) end

FB:On("AUCTION_HOUSE_SHOW", function()
	Scan.ahOpen = true
	Scan.msg = nil
	local History = FB.History
	if History.houseChanged then
		-- anderes AH als zuletzt: alles frisch abfragen
		History.houseChanged = false
		wipe(Scan.sampled)
	end
	if Scan.active then ticker:Show() end
end)
FB:On("AUCTION_HOUSE_CLOSED", function()
	Scan.ahOpen = false
	Scan.msg = nil
	ticker:Hide()
end)

---------------------------------------------------------------------------
-- Dem Spieler zeigen, wo er kaufen kann (er kauft selbst)
---------------------------------------------------------------------------
local function itemKeyAndInfo(itemID)
	if not (AH.MakeItemKey and AH.GetItemKeyInfo) then return nil end
	local key = AH.MakeItemKey(itemID)
	local ok, info = pcall(AH.GetItemKeyInfo, key)
	return key, (ok and info) or nil
end

local function toBuyMode(frame, onlyIfOther)
	local modes = _G.AuctionHouseFrameDisplayMode
	if not (modes and frame.SetDisplayMode) then return end
	if onlyIfOther and not (frame.GetDisplayMode and frame:GetDisplayMode() ~= modes.Buy) then return end
	pcall(frame.SetDisplayMode, frame, modes.Buy)
end

local function searchFor(frame, itemID)
	local name = FB.ItemName(itemID)
	local bar = frame.SearchBar
	if not (name and bar) then return false end
	toBuyMode(frame, false)
	if bar.SetSearchText and bar.StartSearch then
		bar:SetSearchText(name)
		bar:StartSearch()
		return true
	end
	if bar.SearchBox and bar.SearchBox.SetText and bar.SearchButton then
		bar.SearchBox:SetText(name)
		bar.SearchButton:Click()
		return true
	end
	return false
end

-- Shift-Linksklick: Name ins AH-Suchfeld (ohne zu suchen); bei geschlossenem AH als Link in den Chat
function FB:ShiftItem(itemID)
	if not (itemID and IsShiftKeyDown()) then return false end
	local name = FB.ItemName(itemID)
	if not name then
		FB.RequestItem(itemID)
		return true
	end
	local frame = _G.AuctionHouseFrame
	if frame and frame:IsShown() and frame.SearchBar then
		toBuyMode(frame, true)
		local bar = frame.SearchBar
		if bar.SetSearchText then
			bar:SetSearchText(name)
		elseif bar.SearchBox and bar.SearchBox.SetText then
			bar.SearchBox:SetText(name)
		end
		return true
	end
	local _, link = FB.GetItemInfo(itemID)
	local insertLink = (_G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink) or _G.ChatEdit_InsertLink
	if link and insertLink and insertLink(link) then return true end
	FB.Print("Shift-Klick setzt den Namen ins Suchfeld, wenn das Auktionshaus offen ist.")
	return true
end

function FB:BuyInAH(itemID, attempt)
	local frame = _G.AuctionHouseFrame
	if not (Scan.ahOpen and frame and frame:IsShown()) then
		FB.Print("Zum Kaufen erst das Auktionshaus öffnen.")
		return
	end
	holdOff(PLAYER_PAUSE)
	Scan.msg = nil
	attempt = attempt or 0
	local key, info = itemKeyAndInfo(itemID)
	if key and info and frame.SelectBrowseResult then
		local last = FB.History and FB.History:Last(itemID)
		if pcall(frame.SelectBrowseResult, frame, { itemKey = key, minPrice = (last and last.p) or 0, totalQuantity = 0 }) then return end
	end
	if key and not info and attempt < 3 then
		-- Gegenstandsdaten noch nicht geladen: kurz warten
		C_Timer.After(0.4, function() FB:BuyInAH(itemID, attempt + 1) end)
		return
	end
	if not searchFor(frame, itemID) then
		FB.Print("Konnte das Auktionshaus nicht steuern. Bitte den Gegenstand dort selbst suchen.")
	end
end

---------------------------------------------------------------------------
-- AH-Favoriten ↔ Liste
---------------------------------------------------------------------------
local favRun -- laufender Abgleich: { manual, seen, seenN, added, back, full }

local function favReport()
	local run = favRun
	favRun = nil
	if not run then return end
	local bits = {}
	if run.added > 0 then bits[#bits + 1] = run.added .. " neu" end
	if run.back > 0 then bits[#bits + 1] = run.back .. " aus dem Archiv zurück" end
	if #run.full > 0 then bits[#bits + 1] = #run.full .. " passen nicht mehr (Liste voll): " .. table.concat(run.full, ", ") end
	if #bits > 0 then
		FB.Print("AH-Favoriten: %s.", table.concat(bits, " · "))
	elseif run.manual then
		FB.Print("AH-Favoriten: alle %d sind schon in der Liste.", run.seenN)
	end
end

-- Gegenstand in die Liste holen (oder aus dem Archiv zurück); run zählt mit
local function adopt(itemID, run)
	if not itemID then return end
	if run then
		if run.seen[itemID] then return end
		run.seen[itemID] = true
		run.seenN = run.seenN + 1
	end
	local entry = FB:FindAnalyse(itemID)
	if entry then
		if entry.archived then
			FB:SetArchived(itemID, false)
			if run then run.back = run.back + 1 end
		end
		return
	end
	local ok = FB:AddAnalyse(itemID)
	if not run then return end
	if ok then
		run.added = run.added + 1
	else
		run.full[#run.full + 1] = FB.ItemName(itemID) or ("item:" .. itemID)
	end
end

local function favCollect()
	local run = favRun
	if not run then return end
	for _, row in ipairs((AH.GetBrowseResults and AH.GetBrowseResults()) or {}) do
		local key = row.itemKey
		if key and key.itemID and (not AH.IsFavoriteItem or AH.IsFavoriteItem(key)) then adopt(key.itemID, run) end
	end
end

local function favBegin(manual)
	if favRun then
		favRun.manual = favRun.manual or manual
		return
	end
	local run = { manual = manual, seen = {}, seenN = 0, added = 0, back = 0, full = {} }
	favRun = run
	C_Timer.After(FAVORITE_WAIT, function()
		if favRun ~= run then return end
		favCollect()
		favReport()
	end)
end

local function favSyncOn() return FB.opt and FB.opt.favSync ~= false end

if type(AH.SearchForFavorites) == "function" then
	hooksecurefunc(AH, "SearchForFavorites", function()
		if selfCall then return end
		-- der Spieler hat die Favoriten aufgerufen: mitlesen
		if Scan.msg then Scan.msg.spoiled = true end
		holdOff(FAVORITE_WAIT + 1)
		if favSyncOn() and FB.R then favBegin(false) end
	end)
end

if type(AH.SetFavoriteItem) == "function" then
	hooksecurefunc(AH, "SetFavoriteItem", function(key, on)
		if not (FB.R and favSyncOn() and type(key) == "table" and key.itemID) then return end
		FB.Call("Favorit", function()
			local id = key.itemID
			local label = FB.ItemName(id) or "Gegenstand"
			if on then
				local before = FB:FindAnalyse(id)
				adopt(id)
				if not FB:FindAnalyse(id) then
					FB.Print("Liste voll (%d): %s nicht übernommen.", FB.MAX_ANALYSE, label)
				elseif not before then
					FB.Print("%s aus den AH-Favoriten übernommen.", label)
				end
			else
				local entry = FB:FindAnalyse(id)
				if entry and not entry.archived then
					FB:SetArchived(id, true)
					FB.Print("%s ins Archiv gelegt (Stern entfernt). Der Verlauf bleibt.", label)
				end
			end
		end)
	end)
end

FB:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", favCollect)
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", favCollect)
FB:On("AUCTION_HOUSE_CLOSED", function()
	if not favRun then return end
	favCollect()
	favReport()
end)

function FB:ImportFavorites(manual)
	if not (Scan.ahOpen and AH.SearchForFavorites) then
		if manual then FB.Print("Zum Übernehmen der Favoriten erst das Auktionshaus öffnen.") end
		return
	end
	if AH.HasFavorites and not AH.HasFavorites() then
		if manual then FB.Print("Im Auktionshaus sind keine Favoriten gespeichert.") end
		return
	end
	if favRun then return end
	holdOff(FAVORITE_WAIT + 1)
	Scan.msg = nil
	favBegin(manual)
	if not quietly(AH.SearchForFavorites, SORTING) then
		favRun = nil
		if manual then FB.Print("Das Auktionshaus hat die Favoriten-Abfrage abgelehnt. Bitte gleich nochmal.") end
	end
end

-- Unterwegs zur Liste hinzugefügt: Stern setzen, sobald das AH offen ist
local function star(itemID)
	if not (AH.SetFavoriteItem and AH.MakeItemKey) then return false end
	local key = AH.MakeItemKey(itemID)
	if not key then return false end
	if AH.IsFavoriteItem and AH.IsFavoriteItem(key) then return true end
	return pcall(AH.SetFavoriteItem, key, true)
end

function FB:QueueFavorite(itemID)
	local entry = FB:FindAnalyse(itemID)
	if not (entry and favSyncOn()) then return end
	entry.favPending = not (Scan.ahOpen and star(itemID)) or nil
end

function FB:FlushFavorites()
	if not Scan.ahOpen then return end
	local marked = {}
	for _, entry in ipairs(FB:Analyse()) do
		if entry.favPending then
			if entry.archived then
				entry.favPending = nil
			elseif star(entry.itemID) then
				entry.favPending = nil
				marked[#marked + 1] = entry.name or FB.ItemName(entry.itemID) or ("item:" .. entry.itemID)
			end
		end
	end
	if #marked > 0 then FB.Print("Als AH-Favorit markiert: %s.", table.concat(marked, ", ")) end
end

FB:On("AUCTION_HOUSE_SHOW", function()
	C_Timer.After(6, function()
		if Scan.ahOpen and FB.R and favSyncOn() then FB.Call("Favoriten nachtragen", FB.FlushFavorites, FB) end
	end)
end)
FB:On("AUCTION_HOUSE_SHOW", function()
	C_Timer.After(1.5, function()
		if Scan.ahOpen and FB.R and favSyncOn() and not favRun then FB.Call("Favoriten-Abgleich", FB.ImportFavorites, FB, false) end
	end)
end)

---------------------------------------------------------------------------
-- Komplettscan
---------------------------------------------------------------------------
local FULL_WAIT = 15 * 60 + 5 -- Spielgrenze plus Sicherheit
local FULL_AUTO_EVERY = 3600
local ROWS_PER_FRAME = 1500
local full = { state = "idle" } -- idle → wait (Anfrage raus) → read (Ergebnisse lesen) → idle
Scan.full = full

local reader = CreateFrame("Frame")
reader:Hide()

local function fullDone()
	reader:Hide()
	local History = FB.History
	local items, house = full.agg, full.house
	local count = History:StoreFull(items, house)
	local _, watched = FB:TrackedIDs()
	for id, it in pairs(items) do
		if watched[id] then
			Scan.sampled[id] = now()
			History:Sample(id, it.min, it.qty, house)
		end
	end
	full.state, full.agg = "idle", nil
	full.doneAt = time()
	FB.MarkScan(house)
	FB.Print("Komplettscan fertig: %s Gegenstände (%s).", FB.Num(count), History.HouseName(house))
	FB:Fire("DATA")
end

-- in Portionen lesen, damit das Spiel nicht hängt; je Gegenstand billigster Stückpreis und Gesamtmenge
reader:SetScript("OnUpdate", FB.SafeUpdate("Komplettscan", function()
	local total, row = full.total or 0, full.i or 0
	local last = math.min(total, row + ROWS_PER_FRAME)
	local items = full.agg
	for index = row, last - 1 do
		local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = AH.GetReplicateItemInfo(index)
		count, buyout = tonumber(count) or 0, tonumber(buyout) or 0
		if itemID and count > 0 and buyout > 0 then
			local each = buyout / count
			local it = items[itemID]
			if it then
				it.min = math.min(it.min, each)
				it.qty = it.qty + count
			else
				items[itemID] = { min = each, qty = count }
			end
		end
	end
	full.i = last
	if last >= total then fullDone() end
end))

function FB:FullScanReady()
	if not (Scan.ahOpen and AH.ReplicateItems and FB.R) then return false end
	return time() - (FB.R.fullAt or 0) >= FULL_WAIT
end

function FB:FullScan(manual)
	local function say(...) if manual then FB.Print(...) end end
	if not (Scan.ahOpen and AH.ReplicateItems) then
		say("Komplettscan geht nur bei offenem Auktionshaus.")
		return false
	end
	if full.state ~= "idle" then
		say("Komplettscan läuft schon.")
		return false
	end
	local left = FULL_WAIT - (time() - (FB.R.fullAt or 0))
	if left > 0 then
		say("Komplettscan erst wieder in %d Min. möglich (Spielgrenze).", math.ceil(left / 60))
		return false
	end
	full.state, full.at, full.house = "wait", now(), FB.History.scanHouse
	holdOff(30)
	if not quietly(AH.ReplicateItems) then
		full.state = "idle"
		return false
	end
	FB.R.fullAt = time()
	say("Komplettscan gestartet, das dauert einen Moment ...")
	C_Timer.After(90, function()
		if full.state ~= "wait" then return end
		full.state = "idle"
		FB.Print("Komplettscan: keine Antwort vom Auktionshaus.")
	end)
	return true
end

FB:On("REPLICATE_ITEM_LIST_UPDATE", function()
	if full.state ~= "wait" then return end
	if full.house ~= FB.History.scanHouse then
		full.state = "idle"
		return
	end
	full.state = "read"
	full.total = (AH.GetNumReplicateItems and AH.GetNumReplicateItems()) or 0
	full.i, full.agg = 0, {}
	holdOff(10)
	reader:Show()
end)
FB:On("AUCTION_HOUSE_CLOSED", function()
	if full.state == "idle" then return end
	reader:Hide()
	full.state, full.agg = "idle", nil
end)
FB:On("AUCTION_HOUSE_SHOW", function()
	C_Timer.After(6, function()
		if not (FB.opt and FB.opt.fullAuto ~= false and FB.R) then return end
		if time() - (FB.R.fullAt or 0) >= FULL_AUTO_EVERY then FB.Call("Komplettscan", FB.FullScan, FB, false) end
	end)
end)

function Scan.FullStatus()
	if full.state == "wait" then return "Komplettscan wartet auf das AH ..." end
	if full.state == "read" then
		return string.format("Komplettscan %d %%", math.floor((full.i or 0) / math.max(1, full.total or 1) * 100))
	end
	return nil
end
