local FB = ScalableLoot
local AH = C_AuctionHouse
local SORT = (Enum and Enum.AuctionHouseSortOrder) or {}
local BROWSE_SORTS = {
{ sortOrder = SORT.Price or 0, reverseSort = false },
{ sortOrder = SORT.Name or 1, reverseSort = false },
}
local ANSWER_TIMEOUT = 1.5
local STUCK = 2
local ROUND_EVERY = 600
local ROUND_BATCH = 40
local S = {
ahOpen = false,
active = false,
msg = nil,
sampled = {},
}
FB.Scan = S
local notReadySince
local function serverReady()
if not AH.IsThrottledMessageSystemReady then return true end
if AH.IsThrottledMessageSystemReady() then
notReadySince = nil
return true
end
local now = GetTime()
notReadySince = notReadySince or now
if now - notReadySince >= STUCK then
notReadySince = now
return true
end
return false
end
local USER_PAUSE = 120
local ours = false
local function foreignBrowse()
if ours then return end
if S.msg then S.msg.spoiled = true end
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + USER_PAUSE)
end
for _, fn in ipairs({ "SendBrowseQuery", "SearchForItemKeys", "SendSearchQuery" }) do
if type(AH[fn]) == "function" then hooksecurefunc(AH, fn, foreignBrowse) end
end
local function userBusy()
local a = _G.AuctionHouseFrame
if not (a and a:IsShown()) then return false end
for _, k in ipairs({ "CommoditiesBuyFrame", "ItemBuyFrame", "ItemSellFrame", "CommoditiesSellFrame", "WoWTokenResults" }) do
local f = a[k]
if f and f:IsShown() then return true end
end
return false
end
local function sendRound(now)
if not AH.SearchForItemKeys or S.noLook then return end
if now - (S.lastRoundCheck or 0) < 1 then return end
S.lastRoundCheck = now
local keys, ids, n = {}, {}, 0
for _, id in ipairs((FB:TrackedIDs())) do
if now - (S.sampled[id] or -1e9) >= ROUND_EVERY then
n = n + 1
keys[n] = AH.MakeItemKey(id)
ids[id] = true
if n >= ROUND_BATCH then break end
end
end
if n == 0 then return end
S.msg = { ids = ids, at = now, house = FB.History.scanHouse }
ours = true
local ok = pcall(AH.SearchForItemKeys, keys, BROWSE_SORTS)
ours = false
if not ok then
S.msg = nil
for id in pairs(ids) do S.sampled[id] = now end
end
end
local RETRY = 60
local function readResults()
local m = S.msg
if not m then return end
local now = GetTime()
S.lastRoundAt = time()
m.seen = m.seen or {}
if m.house ~= FB.History.scanHouse then m.spoiled = true end
local results = (AH.GetBrowseResults and AH.GetBrowseResults()) or {}
local hits = 0
for _, r in ipairs(results) do
local id = r.itemKey and r.itemKey.itemID
if id and m.ids[id] then
hits = hits + 1
if not m.seen[id] and not m.spoiled then
m.seen[id] = true
if r.minPrice and r.minPrice > 0 then
S.sampled[id] = now
FB.History:Sample(id, r.minPrice, r.totalQuantity, m.house)
else
S.sampled[id] = now - ROUND_EVERY + RETRY
end
end
end
end
if hits == 0 and #results > 0 then m.spoiled = true end
local missing = false
for id in pairs(m.ids) do if not m.seen[id] then missing = true break end end
local full = not AH.HasFullBrowseResults or AH.HasFullBrowseResults()
if missing and not full and not m.spoiled and AH.RequestMoreBrowseResults then
m.at = now
ours = true
pcall(AH.RequestMoreBrowseResults)
ours = false
return
end
for id in pairs(m.ids) do
if not m.seen[id] then S.sampled[id] = now - ROUND_EVERY + RETRY end
end
S.msg = nil
FB:Fire("DATA")
end
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", readResults)
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", readResults)
function FB:ScanNow()
if not S.ahOpen then
FB.Print("Aktualisieren geht nur bei offenem Auktionshaus.")
return false
end
wipe(S.sampled)
S.pauseUntil = 0
S.msg = nil
return true
end
function S.Pending()
if not S.ahOpen then return 0 end
local now, n = GetTime(), 0
for _, id in ipairs((FB:TrackedIDs())) do
if now - (S.sampled[id] or -1e9) >= ROUND_EVERY then n = n + 1 end
end
return n
end
local function pump()
if not (S.ahOpen and S.active) then return end
local now = GetTime()
local m = S.msg
if m and now - m.at > ANSWER_TIMEOUT then
for id in pairs(m.ids) do
if not (m.seen and m.seen[id]) then S.sampled[id] = now - ROUND_EVERY + RETRY end
end
S.msg = nil
end
if S.msg or now < (S.pauseUntil or 0) or userBusy() then return end
if not serverReady() then return end
sendRound(now)
end
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", FB.SafeUpdate("Abfrage", pump))
FB:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() if S.active then pump() end end)
FB:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function() S.msg = nil end)
function FB:SetActive(on)
S.active = on and true or false
if S.active and S.ahOpen then driver:Show() else driver:Hide() end
end
function FB:PauseLooks(seconds)
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + (seconds or 1))
end
FB:On("AUCTION_HOUSE_SHOW", function()
S.ahOpen = true
S.msg = nil
if FB.History.houseChanged then
FB.History.houseChanged = false
wipe(S.sampled)
end
if S.active then driver:Show() end
end)
FB:On("AUCTION_HOUSE_CLOSED", function()
S.ahOpen = false
S.msg = nil
driver:Hide()
end)
local function keyInfo(itemID)
if not (AH.MakeItemKey and AH.GetItemKeyInfo) then return nil end
local key = AH.MakeItemKey(itemID)
local ok, info = pcall(AH.GetItemKeyInfo, key)
return key, ok and info or nil
end
local function searchByName(a, itemID)
local name = FB.ItemName(itemID)
local bar = a.SearchBar
if not (name and bar) then return false end
local mode = _G.AuctionHouseFrameDisplayMode
if mode and a.SetDisplayMode then pcall(a.SetDisplayMode, a, mode.Buy) end
if bar.SetSearchText and bar.StartSearch then
bar:SetSearchText(name)
bar:StartSearch()
return true
end
local box = bar.SearchBox
if box and box.SetText and bar.SearchButton then
box:SetText(name)
bar.SearchButton:Click()
return true
end
return false
end
-- Shift-Linksklick in ScalableLoot: Name in die Suchleiste des Auktionshauses setzen
-- (ohne zu suchen). Ist das AH zu und ein Chat-Eingabefeld offen, kommt der Link in den Chat.
function FB:ShiftItem(itemID)
if not (itemID and IsShiftKeyDown()) then return false end
local name = FB.ItemName(itemID)
if not name then FB.RequestItem(itemID) return true end
local a = _G.AuctionHouseFrame
if a and a:IsShown() and a.SearchBar then
local mode = _G.AuctionHouseFrameDisplayMode
if mode and a.SetDisplayMode and a.GetDisplayMode and a:GetDisplayMode() ~= mode.Buy then pcall(a.SetDisplayMode, a, mode.Buy) end
local bar = a.SearchBar
if bar.SetSearchText then
bar:SetSearchText(name)
elseif bar.SearchBox and bar.SearchBox.SetText then
bar.SearchBox:SetText(name)
end
return true
end
local _, link = FB.GetItemInfo(itemID)
local insert = (_G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink) or _G.ChatEdit_InsertLink
if link and insert and insert(link) then return true end
FB.Print("Shift-Klick setzt den Namen ins Suchfeld, wenn das Auktionshaus offen ist.")
return true
end
function FB:BuyInAH(itemID, tries)
local a = _G.AuctionHouseFrame
if not (S.ahOpen and a and a:IsShown()) then
FB.Print("Zum Kaufen erst das Auktionshaus öffnen.")
return
end
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + USER_PAUSE)
S.msg = nil
local key, info = keyInfo(itemID)
if key and info and a.SelectBrowseResult then
local last = FB.History and FB.History:Last(itemID)
local price = last and last.p
local ok = pcall(a.SelectBrowseResult, a, { itemKey = key, minPrice = price or 0, totalQuantity = 0 })
if ok then return end
end
if key and not info and (tries or 0) < 3 then
C_Timer.After(0.4, function() FB:BuyInAH(itemID, (tries or 0) + 1) end)
return
end
if not searchByName(a, itemID) then
FB.Print("Konnte das Auktionshaus nicht steuern. Bitte den Gegenstand dort selbst suchen.")
end
end
local FAV_WAIT = 3
local fav
local function favFinish()
local F = fav
fav = nil
if not F then return end
local parts = {}
if F.added > 0 then parts[#parts + 1] = F.added .. " neu" end
if F.back > 0 then parts[#parts + 1] = F.back .. " aus dem Archiv zurück" end
if #F.full > 0 then parts[#parts + 1] = #F.full .. " passen nicht mehr (Liste voll): " .. table.concat(F.full, ", ") end
if #parts > 0 then
FB.Print("AH-Favoriten: %s.", table.concat(parts, " · "))
elseif F.manual then
FB.Print("AH-Favoriten: alle %d sind schon in der Liste.", F.seenN)
end
end
local function favTake(id, F)
if not id or (F and F.seen[id]) then return end
if F then F.seen[id] = true F.seenN = F.seenN + 1 end
local e = FB:FindAnalyse(id)
if e then
if e.archived then
FB:SetArchived(id, false)
if F then F.back = F.back + 1 end
end
return
end
local ok = FB:AddAnalyse(id)
if F then
if ok then F.added = F.added + 1 else F.full[#F.full + 1] = FB.ItemName(id) or ("item:" .. id) end
end
end
local function favRead()
local F = fav
if not F then return end
for _, r in ipairs((AH.GetBrowseResults and AH.GetBrowseResults()) or {}) do
local key = r.itemKey
if key and key.itemID and (not AH.IsFavoriteItem or AH.IsFavoriteItem(key)) then favTake(key.itemID, F) end
end
end
local function favStart(manual)
if fav then fav.manual = fav.manual or manual return end
fav = { manual = manual, seen = {}, seenN = 0, added = 0, back = 0, full = {} }
local mine = fav
C_Timer.After(FAV_WAIT, function()
if fav == mine then
favRead()
favFinish()
end
end)
end
if type(AH.SearchForFavorites) == "function" then
hooksecurefunc(AH, "SearchForFavorites", function()
if ours then return end
if S.msg then S.msg.spoiled = true end
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + FAV_WAIT + 1)
if FB.opt and FB.opt.favSync ~= false and FB.R then favStart(false) end
end)
end
if type(AH.SetFavoriteItem) == "function" then
hooksecurefunc(AH, "SetFavoriteItem", function(key, on)
if not (FB.R and FB.opt and FB.opt.favSync ~= false and type(key) == "table" and key.itemID) then return end
FB.Call("Favorit", function()
if on then
local had = FB:FindAnalyse(key.itemID)
favTake(key.itemID)
if not FB:FindAnalyse(key.itemID) then
FB.Print("Liste voll (%d): %s nicht übernommen.", FB.MAX_ANALYSE, FB.ItemName(key.itemID) or "Gegenstand")
elseif not had then
FB.Print("%s aus den AH-Favoriten übernommen.", FB.ItemName(key.itemID) or "Gegenstand")
end
else
local e = FB:FindAnalyse(key.itemID)
if e and not e.archived then
FB:SetArchived(key.itemID, true)
FB.Print("%s ins Archiv gelegt (Stern entfernt). Der Verlauf bleibt.", FB.ItemName(key.itemID) or "Gegenstand")
end
end
end)
end)
end
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() favRead() end)
FB:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() favRead() end)
FB:On("AUCTION_HOUSE_CLOSED", function() if fav then favRead() favFinish() end end)
function FB:ImportFavorites(manual)
if not (S.ahOpen and AH.SearchForFavorites) then
if manual then FB.Print("Zum Übernehmen der Favoriten erst das Auktionshaus öffnen.") end
return
end
if AH.HasFavorites and not AH.HasFavorites() then
if manual then FB.Print("Im Auktionshaus sind keine Favoriten gespeichert.") end
return
end
if fav then return end
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + FAV_WAIT + 1)
S.msg = nil
favStart(manual)
local ok = pcall(AH.SearchForFavorites, BROWSE_SORTS)
if not ok then
fav = nil
if manual then FB.Print("Das Auktionshaus hat die Favoriten-Abfrage abgelehnt. Bitte gleich nochmal.") end
end
end
-- Unterwegs hinzugefügt (seit 1.2.0): Stern im AH setzen, sobald es offen ist; bis dahin merken.
local function setStar(itemID)
if not (AH.SetFavoriteItem and AH.MakeItemKey) then return false end
local key = AH.MakeItemKey(itemID)
if not key then return false end
if AH.IsFavoriteItem and AH.IsFavoriteItem(key) then return true end
return pcall(AH.SetFavoriteItem, key, true)
end
function FB:QueueFavorite(itemID)
local e = FB:FindAnalyse(itemID)
if not (e and FB.opt and FB.opt.favSync ~= false) then return end
if S.ahOpen and setStar(itemID) then
e.favPending = nil
else
e.favPending = true
end
end
function FB:FlushFavorites()
if not S.ahOpen then return end
local done = {}
for _, e in ipairs(FB:Analyse()) do
if e.favPending and not e.archived then
if setStar(e.itemID) then
e.favPending = nil
done[#done + 1] = e.name or FB.ItemName(e.itemID) or ("item:" .. e.itemID)
end
elseif e.favPending then
e.favPending = nil
end
end
if #done > 0 then FB.Print("Als AH-Favorit markiert: %s.", table.concat(done, ", ")) end
end
FB:On("AUCTION_HOUSE_SHOW", function()
C_Timer.After(6, function()
if S.ahOpen and FB.R and FB.opt and FB.opt.favSync ~= false then
FB.Call("Favoriten nachtragen", FB.FlushFavorites, FB)
end
end)
end)
FB:On("AUCTION_HOUSE_SHOW", function()
C_Timer.After(1.5, function()
if S.ahOpen and FB.R and FB.opt and FB.opt.favSync ~= false and not fav then
FB.Call("Favoriten-Abgleich", FB.ImportFavorites, FB, false)
end
end)
end)
-- Komplettscan über ReplicateItems: alle Auktionen auf einmal (vom Spiel alle 15 Min. erlaubt).
local FS = { state = "idle" }
S.full = FS
local FULL_COOLDOWN = 15 * 60 + 5
local FULL_AUTO = 3600
local CHUNK = 1500
local proc = CreateFrame("Frame")
proc:Hide()
local function finish()
proc:Hide()
local H = FB.History
local agg, house = FS.agg, FS.house
local n = H:StoreFull(agg, house)
local _, trackedSet = FB:TrackedIDs()
for id, a in pairs(agg) do
if trackedSet[id] then
S.sampled[id] = GetTime()
H:Sample(id, a.min, a.qty, house)
end
end
FS.state, FS.agg = "idle", nil
FS.doneAt = time()
FB.Print("Komplettscan fertig: %s Gegenstände (%s).", FB.Num(n), H.HouseName(house))
FB:Fire("DATA")
end
proc:SetScript("OnUpdate", FB.SafeUpdate("Komplettscan", function()
local total = FS.total or 0
local i = FS.i or 0
local stop = math.min(total, i + CHUNK)
local agg = FS.agg
while i < stop do
local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = AH.GetReplicateItemInfo(i)
count = tonumber(count) or 0
buyout = tonumber(buyout) or 0
if itemID and count > 0 and buyout > 0 then
local unit = buyout / count
local a = agg[itemID]
if not a then
agg[itemID] = { min = unit, qty = count }
else
if unit < a.min then a.min = unit end
a.qty = a.qty + count
end
end
i = i + 1
end
FS.i = i
if i >= total then finish() end
end))
function FB:FullScanReady()
if not (S.ahOpen and AH.ReplicateItems and FB.R) then return false end
return time() - (FB.R.fullAt or 0) >= FULL_COOLDOWN
end
function FB:FullScan(manual)
if not (S.ahOpen and AH.ReplicateItems) then
if manual then FB.Print("Komplettscan geht nur bei offenem Auktionshaus.") end
return false
end
if FS.state ~= "idle" then
if manual then FB.Print("Komplettscan läuft schon.") end
return false
end
local wait = FULL_COOLDOWN - (time() - (FB.R.fullAt or 0))
if wait > 0 then
if manual then FB.Print("Komplettscan erst wieder in %d Min. möglich (Spielgrenze).", math.ceil(wait / 60)) end
return false
end
FS.state, FS.at, FS.house = "wait", GetTime(), FB.History.scanHouse
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + 30)
ours = true
local ok = pcall(AH.ReplicateItems)
ours = false
if not ok then
FS.state = "idle"
return false
end
FB.R.fullAt = time()
if manual then FB.Print("Komplettscan gestartet, das dauert einen Moment ...") end
C_Timer.After(90, function()
if FS.state == "wait" then
FS.state = "idle"
FB.Print("Komplettscan: keine Antwort vom Auktionshaus.")
end
end)
return true
end
FB:On("REPLICATE_ITEM_LIST_UPDATE", function()
if FS.state ~= "wait" then return end
if FS.house ~= FB.History.scanHouse then FS.state = "idle" return end
FS.state = "read"
FS.total = AH.GetNumReplicateItems and AH.GetNumReplicateItems() or 0
FS.i, FS.agg = 0, {}
S.pauseUntil = math.max(S.pauseUntil or 0, GetTime() + 10)
proc:Show()
end)
FB:On("AUCTION_HOUSE_CLOSED", function()
if FS.state ~= "idle" then
proc:Hide()
FS.state, FS.agg = "idle", nil
end
end)
FB:On("AUCTION_HOUSE_SHOW", function()
C_Timer.After(6, function()
if FB.opt and FB.opt.fullAuto ~= false and FB.R and time() - (FB.R.fullAt or 0) >= FULL_AUTO then
FB.Call("Komplettscan", FB.FullScan, FB, false)
end
end)
end)
function S.FullStatus()
if FS.state == "wait" then return "Komplettscan wartet auf das AH ..." end
if FS.state == "read" then return string.format("Komplettscan %d %%", math.floor((FS.i or 0) / math.max(1, FS.total or 1) * 100)) end
return nil
end
