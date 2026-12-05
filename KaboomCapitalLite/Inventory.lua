-- AUTOMATISCH ERZEUGT aus KaboomCapital/Inventory.lua mit tools/make-lite.py – nicht von Hand ändern,
-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.
if KaboomCapitalLiteOff then return end
local FB = KaboomCapitalLiteFB
local H = FB.History
local I = {}
FB.Inventory = I
I.ACCOUNT = "#Kriegsmeute"
local NumSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
local bankOpen = false
local function slotInfo(bag, slot)
if C_Container and C_Container.GetContainerItemInfo then
local info = C_Container.GetContainerItemInfo(bag, slot)
if type(info) == "table" then return info.itemID, info.stackCount end
return nil
end
if _G.GetContainerItemInfo then
local _, count, _, _, _, _, link, _, _, id = _G.GetContainerItemInfo(bag, slot)
if not id and link then id = tonumber(link:match("item:(%d+)")) end
return id, count
end
end
local function countBags(bags)
local out, slots = {}, 0
for _, bag in ipairs(bags) do
local ok, n = pcall(NumSlots, bag)
n = ok and n or 0
slots = slots + n
for slot = 1, n do
local id, c = slotInfo(bag, slot)
if id then out[id] = (out[id] or 0) + (c or 1) end
end
end
return out, slots
end
local function carried()
local n = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((_G.NUM_BAG_SLOTS or 4) + (_G.NUM_REAGENTBAG_SLOTS or 0))
local E = Enum and Enum.BagIndex
if E and type(E.ReagentBag) == "number" and E.ReagentBag > n then n = E.ReagentBag end
return n
end
local function bagList()
local t = {}
for b = 0, carried() do t[#t + 1] = b end
return t
end
local function bankLists()
local char, acct, seen = {}, {}, {}
for _, b in ipairs(bagList()) do seen[b] = true end
local function add(list, b)
if type(b) == "number" and not seen[b] then
seen[b] = true
list[#list + 1] = b
end
end
local E = Enum and Enum.BagIndex
if E then
for k, v in pairs(E) do
if type(k) == "string" and k:find("^Account") then add(acct, v) end
end
for k, v in pairs(E) do
if type(k) == "string" and k:find("[Bb]ank") and not k:find("^Account") then add(char, v) end
end
end
if not E then
add(char, _G.BANK_CONTAINER or -1)
local reagentOk = true
if _G.IsReagentBankUnlocked then reagentOk = IsReagentBankUnlocked() end
if reagentOk then add(char, _G.REAGENTBANK_CONTAINER or -3) end
local first = carried() + 1
for b = first, first + (_G.NUM_BANKBAGSLOTS or 7) - 1 do add(char, b) end
end
return char, acct
end
local function store(key)
local R = FB.R
if not R then return nil end
R.inv = R.inv or {}
local e = R.inv[key]
if not e then
e = {}
R.inv[key] = e
end
if key == FB.CharKey() and not e.cls and UnitClass then
local _, cls = UnitClass("player")
e.cls = cls
end
return e
end
local function changed()
I.version = (I.version or 0) + 1
FB:Fire("INV")
end
local GIC = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
local function gic(id, ...)
if not GIC then return nil end
local ok, v = pcall(GIC, id, ...)
return ok and tonumber(v) or nil
end
-- Bank und Kriegsmeutenbank über die Spielzählung (funktioniert auch ohne offene Bank,
-- sobald das Spiel die Bank kennt). Nur für Gegenstände der Liste.
local function bankFromGame(e)
if not GIC then return end
local bank, acct, anyB, anyA = {}, {}, false, false
for _, id in ipairs((FB:TrackedIDs())) do
local b = gic(id) or 0
local wb = gic(id, true, false, true) or b
local wa = gic(id, true, false, true, true) or wb
if wb - b > 0 then bank[id] = wb - b anyB = true end
if wa - wb > 0 then acct[id] = wa - wb anyA = true end
end
e.bankG = bank
e.bank = nil
e.tk = time()
if anyA then
local k = store(I.ACCOUNT)
k.bankG = acct
k.tk = time()
end
end
function I:ScanBags()
local e = store(FB.CharKey())
if not e then return end
e.bags = countBags(bagList())
e.tb = time()
FB.Call("Bestand (Spiel)", bankFromGame, e)
changed()
end
function I:ScanMoney()
local e = store(FB.CharKey())
if not e or not GetMoney then return end
local m = GetMoney()
if m ~= e.money then
e.money = m
e.tm = time()
changed()
end
end
local function accountMoney()
if not (C_Bank and C_Bank.FetchDepositedMoney and Enum and Enum.BankType and Enum.BankType.Account) then return end
local ok, m = pcall(C_Bank.FetchDepositedMoney, Enum.BankType.Account)
if ok and type(m) == "number" then
local k = store(I.ACCOUNT)
k.money = m
k.tm = time()
end
end
function I:ScanBank()
if not bankOpen then return end
local e = store(FB.CharKey())
if not e then return end
local char, acct = bankLists()
local items, slots = countBags(char)
if slots > 0 then
e.bank = items
e.tk = time()
end
accountMoney()
if #acct > 0 then
local a, aslots = countBags(acct)
if aslots > 0 then
local k = store(I.ACCOUNT)
k.bank = a
k.tk = time()
end
end
changed()
end
function I:ScanMail()
local e = store(FB.CharKey())
if not e or not GetInboxNumItems then return end
local n = GetInboxNumItems() or 0
local list = {}
local maxA = _G.ATTACHMENTS_MAX_RECEIVE or 16
for i = 1, n do
for a = 1, maxA do
local name, id, _, count = GetInboxItem(i, a)
if name then
if type(id) ~= "number" and GetInboxItemLink then
local link = GetInboxItemLink(i, a)
id = link and tonumber(link:match("item:(%d+)"))
end
if type(id) == "number" then list[id] = (list[id] or 0) + (tonumber(count) or 1) end
end
end
end
e.mail = list
e.tp = time()
changed()
end
I.BankFromGame = bankFromGame
local function ownedRead()
local AH = C_AuctionHouse
if not (AH and AH.GetNumOwnedAuctions and AH.GetOwnedAuctionInfo) then return end
local e = store(FB.CharKey())
if not e then return end
local list = {}
local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
for i = 1, AH.GetNumOwnedAuctions() or 0 do
local a = AH.GetOwnedAuctionInfo(i)
local id = a and a.itemKey and a.itemKey.itemID
if id and a.status ~= sold then
list[id] = (list[id] or 0) + (a.quantity or 1)
end
end
local house = H.scanHouse or "faction"
e.ah = e.ah or {}
e.ah[house] = list
e.ta = time()
changed()
end
local function ownedQuery()
local AH = C_AuctionHouse
if FB.Scan and FB.Scan.ahOpen and AH and AH.QueryOwnedAuctions then
pcall(AH.QueryOwnedAuctions, {})
end
end
local pending = {}
local function later(key, delay, fn)
if pending[key] then return end
pending[key] = true
C_Timer.After(delay, function()
pending[key] = nil
FB.Call("Bestand", fn)
end)
end
local function bagsLater() later("bags", 1, function() I:ScanBags() end) end
local function bankLater() later("bank", 1, function() I:ScanBank() end) end
FB:Listen("LOADED", function()
local R = FB.R
if R and not R.bankFix1 then
R.bankFix1 = true
for key, e in pairs(R.inv or {}) do
if key ~= I.ACCOUNT then e.bank = nil end
end
end
end)
FB:Listen("LOADED", function() C_Timer.After(3, function() FB.Call("Bestand", function() I:ScanBags() I:ScanMoney() end) end) end)
FB:On("PLAYER_MONEY", function() later("money", 1, function() I:ScanMoney() end) end)
FB:On("ACCOUNT_MONEY", function() if bankOpen then later("acctmoney", 1, function() accountMoney() changed() end) end end)
FB:On("BAG_UPDATE_DELAYED", function()
bagsLater()
if bankOpen then bankLater() end
end)
-- Bank für alle anderen Gegenstände mit AH-Preis (aus dem Komplettscan), in Portionen.
local miscRun
function I:ScanBankMisc()
if miscRun or not GIC or not FB.R then return end
local _, tracked = FB:TrackedIDs()
local ids = {}
for id in pairs(FB.R.full or {}) do if not tracked[id] then ids[#ids + 1] = id end end
if #ids == 0 then return end
miscRun = true
local bank, acct, i = {}, {}, 1
local function step()
local stop = math.min(#ids, i + 399)
for k = i, stop do
local id = ids[k]
local wa = gic(id, true, false, true, true) or 0
if wa > 0 then
local b = gic(id) or 0
local wb = gic(id, true, false, true) or b
if wb - b > 0 then bank[id] = wb - b end
if wa - wb > 0 then acct[id] = wa - wb end
end
end
i = stop + 1
if i <= #ids then
C_Timer.After(0.05, function() FB.Call("Bestand (Divers)", step) end)
return
end
miscRun = nil
local e = store(FB.CharKey())
if e then e.bankM = bank end
local k = store(I.ACCOUNT)
if k and next(acct) then k.bankM = acct end
changed()
end
FB.Call("Bestand (Divers)", step)
end
FB:Listen("LOADED", function() C_Timer.After(20, function() I:ScanBankMisc() end) end)
local function openBank()
bankOpen = true
later("bank", 0.5, function() I:ScanBank() I:ScanBags() end)
later("bankmisc", 3, function() I:ScanBankMisc() end)
end
local function closeBank()
if bankOpen then FB.Call("Bestand", function() I:ScanBank() end) end
bankOpen = false
end
FB:On("BANKFRAME_OPENED", openBank)
FB:On("BANKFRAME_CLOSED", closeBank)
local function isBanker(kind)
local P = Enum and Enum.PlayerInteractionType
if not P then return false end
return kind == P.Banker or kind == P.AccountBanker or kind == P.CharacterBanker
end
FB:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if isBanker(kind) then openBank() end end)
FB:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if isBanker(kind) then closeBank() end end)
for _, ev in ipairs({ "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BANK_TAB_SETTINGS_UPDATED" }) do
FB:On(ev, function() if bankOpen then bankLater() end end)
end
local mailOpen = false
FB:On("MAIL_SHOW", function() mailOpen = true later("mail", 1, function() I:ScanMail() end) end)
FB:On("MAIL_INBOX_UPDATE", function() if mailOpen then later("mail", 0.5, function() I:ScanMail() end) end end)
FB:On("MAIL_CLOSED", function()
if mailOpen then FB.Call("Bestand", function() I:ScanMail() end) end
mailOpen = false
end)
FB:Listen("LISTS", function() later("bags", 1, function() I:ScanBags() end) end)
FB:On("OWNED_AUCTIONS_UPDATED", function() later("owned", 0.3, ownedRead) end)
FB:On("AUCTION_HOUSE_SHOW", function() C_Timer.After(3, function() FB.Call("Bestand", ownedQuery) end) end)
for _, ev in ipairs({ "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_CANCELED", "AUCTION_HOUSE_AUCTIONS_EXPIRED" }) do
FB:On(ev, function() later("ownedq", 2, ownedQuery) end)
end
-- Alte Einträge nur mit Vornamen ("Ufthak - Realm"), wenn es denselben Charakter mit vollem Namen gibt.
function I.ShadowKeys()
local skip = {}
local inv = FB.R and FB.R.inv or {}
for key in pairs(inv) do
local first, realm = key:match("^(%S+) %- (.+)$")
if first then
for other in pairs(inv) do
if other ~= key and other:sub(1, #first + 1) == first .. " " and other:sub(-#realm - 3) == " - " .. realm then
skip[key] = true
end
end
end
end
return skip
end
local function countIn(list, id)
local n = 0
for _, bag in ipairs(list) do
local ok, slots = pcall(NumSlots, bag)
for slot = 1, (ok and slots or 0) do
local sid, c = slotInfo(bag, slot)
if sid == id then n = n + (c or 1) end
end
end
return n
end
function I:Diagnose(text)
local P = FB.Print
local id = tonumber(text)
if not id then
local q = FB.NormName(text or "")
for _, e in ipairs(FB:Analyse()) do
local n = FB.NormName(e.name or FB.ItemName(e.itemID) or "")
if q ~= "" and n:find(q, 1, true) then id = e.itemID break end
end
end
if not id then P("Gegenstand nicht in deiner Liste gefunden: %s", tostring(text)) return end
P("Bestand-Diagnose: %s (ID %d)", FB.ItemName(id) or "?", id)
local GIC = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
if GIC then
local function g(...) local ok, v = pcall(GIC, id, ...) return ok and v or "?" end
P("  Spiel zählt: Taschen %s · +Bank %s · +Kriegsmeute %s", tostring(g()), tostring(g(true, false, true)), tostring(g(true, false, true, true)))
end
local char, acct = bankLists()
P("  Jetzt gelesen: Taschen %d (Fächer %s) · Bank %d · Kriegsmeute %d%s", countIn(bagList(), id), table.concat(bagList(), ","),
countIn(char, id), countIn(acct, id), bankOpen and "" or " (Bank zu)")
local want = FB.NormName(FB.ItemName(id) or "")
local others = {}
for _, bag in ipairs(bagList()) do
local ok, slots = pcall(NumSlots, bag)
for slot = 1, (ok and slots or 0) do
local sid, c = slotInfo(bag, slot)
if sid and sid ~= id and want ~= "" and FB.NormName(FB.ItemName(sid) or "") == want then
others[sid] = (others[sid] or 0) + (c or 1)
end
end
end
for sid, c in pairs(others) do P("  |cffff6060Gleicher Name, andere ID %d: %d Stück in den Taschen|r", sid, c) end
local skip = I.ShadowKeys()
for key, e in pairs(FB.R and FB.R.inv or {}) do
local m = 0
for _, list in pairs(e.ah or {}) do m = m + (list[id] or 0) end
P("  %s%s: Taschen %d · Bank %d (Spiel: %d, Divers: %d) · AH %d · Post %d", key, skip[key] and " |cff9d9d9d(alt, ignoriert)|r" or "",
(e.bags or {})[id] or 0, (e.bank or {})[id] or 0, (e.bankG or {})[id] or 0, (e.bankM or {})[id] or 0, m, (e.mail or {})[id] or 0)
end
end
function I.CharName(key)
if key == I.ACCOUNT then return "Kriegsmeutenbank" end
return (key:match("^(.-) %- ") or key)
end
function I.ClassRGB(key)
if key == I.ACCOUNT then return 0, 0.8, 1 end
local e = FB.R and FB.R.inv and FB.R.inv[key]
local cls = e and e.cls
local cc = cls and ((_G.CUSTOM_CLASS_COLORS and _G.CUSTOM_CLASS_COLORS[cls]) or (_G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[cls]))
if cc then return cc.r, cc.g, cc.b end
return 0.85, 0.85, 0.85
end
function I.CharColored(key)
local r, g, b = I.ClassRGB(key)
return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, I.CharName(key))
end
function I:Chars()
local out = {}
for k in pairs(FB.R and FB.R.inv or {}) do out[#out + 1] = k end
table.sort(out)
return out
end
function I:Raw(key) return FB.R and FB.R.inv and FB.R.inv[key] end
local function priceOf(id)
local last = H:Last(id, "faction")
if last and last.p and last.p > 0 then return last.p, last.t end
local now = FB.HourNow()
for h = now, now - 72, -1 do
local r = H:Row(id, h, "faction")
if r and (r.min or r.avg) then return r.min or r.avg, h * 3600 end
end
return nil
end
I.PriceOf = priceOf
function I:Holdings()
local R = FB.R
local out = { items = {}, list = {}, total = 0, chars = {}, priced = 0, gold = 0, goldBy = {} }
if not R then return out end
local _, tracked = FB:TrackedIDs()
local misc = {}
local function addMisc(id, char, n)
if not n or n <= 0 then return end
local m = misc[id]
if not m then
m = { id = id, n = 0, by = {} }
misc[id] = m
end
m.n = m.n + n
m.by[char] = (m.by[char] or 0) + n
end
local function add(id, char, where, n)
if not tracked[id] then
if where ~= "bankM" then addMisc(id, char, n) end
return
end
if not n or n <= 0 then return end
local it = out.items[id]
if not it then
it = { id = id, n = 0, by = {} }
out.items[id] = it
out.list[#out.list + 1] = it
end
it.n = it.n + n
local b = it.by[char]
if not b then
b = { bags = 0, bank = 0, ah = 0, mail = 0 }
it.by[char] = b
end
b[where] = b[where] + n
end
local skip = I.ShadowKeys()
for key, e in pairs(R.inv or {}) do
if skip[key] then
elseif e.money and e.money > 0 then
out.gold = out.gold + e.money
out.goldBy[key] = e.money
end
for id, n in pairs(e.bags or {}) do add(id, key, "bags", n) end
for id, n in pairs(e.bankG or e.bank or {}) do add(id, key, "bank", n) end
for id, n in pairs(e.bankM or {}) do if not tracked[id] then addMisc(id, key, n) end end
for id, n in pairs(e.mail or {}) do add(id, key, "mail", n) end
for _, list in pairs(e.ah or {}) do
for id, n in pairs(list) do add(id, key, "ah", n) end
end
end
for _, it in ipairs(out.list) do
local p, pt = priceOf(it.id)
it.price, it.priceAt = p, pt
it.value = p and p * it.n or 0
if p then out.priced = out.priced + 1 end
out.total = out.total + it.value
local entry = FB:FindAnalyse(it.id)
it.name = (entry and entry.name) or FB.ItemName(it.id) or ("item:" .. it.id)
it.entry = entry
-- Einkaufspreis wie im Tooltip "Deine Kosten": gleitender Durchschnitt (Kauf mischt, Verkauf senkt nur die Menge)
local cost = FB.Trades and FB.Trades:Cost(it.id)
if cost and cost.avg and cost.avg > 0 then
it.buyAvg, it.bought = cost.avg, cost.bought
it.cost = cost.avg * it.n
if p then
it.gain = (p - cost.avg) / cost.avg * 100
it.gv = it.value - it.cost
end
end
for char, b in pairs(it.by) do
local c = out.chars[char] or 0
out.chars[char] = c + (p and p * (b.bags + b.bank + b.ah + b.mail) or 0)
end
end
out.misc = { list = {}, value = 0 }
local old = time() - 14 * 86400
local Instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
for id, m in pairs(misc) do
local p, pt = H:Price(id, "faction")
local cls = Instant and select(6, Instant(id))
if p and p > 0 and (pt or 0) >= old and cls ~= 2 and cls ~= 4 then
m.price = p
m.value = p * m.n
m.name = FB.ItemName(id)
if not m.name then
FB.RequestItem(id)
m.name = "item:" .. id
end
out.misc.list[#out.misc.list + 1] = m
out.misc.value = out.misc.value + m.value
for char, n in pairs(m.by) do out.chars[char] = (out.chars[char] or 0) + p * n end
end
end
out.items_total = out.total
out.total = out.total + out.gold + out.misc.value
for key, m in pairs(out.goldBy) do out.chars[key] = (out.chars[key] or 0) + m end
if out.total > 0 then
R.pfDays = R.pfDays or {}
R.pfDays[tonumber(date("%Y%m%d"))] = math.floor(out.total + 0.5)
-- Goldanteil daneben (seit 1.7.0): blaue Linie „davon Gold“ im Verlauf
R.pfGoldDays = R.pfGoldDays or {}
R.pfGoldDays[tonumber(date("%Y%m%d"))] = math.floor((out.gold or 0) + 0.5)
-- Stundenwerte für die 24-Std-Ansicht (2 Tage aufheben)
local hour = FB.HourNow()
R.pfHours = R.pfHours or {}
R.pfHours[hour] = math.floor(out.total + 0.5)
for h in pairs(R.pfHours) do if h < hour - 48 then R.pfHours[h] = nil end end
R.pfGoldHours = R.pfGoldHours or {}
R.pfGoldHours[hour] = math.floor((out.gold or 0) + 0.5)
for h in pairs(R.pfGoldHours) do if h < hour - 48 then R.pfGoldHours[h] = nil end end
end
return out
end
function I:DaySeries(hold, days)
local now = FB.HourNow()
local todayStart = now - (tonumber(date("%H")) or 0)
local firstDay = todayStart - (days - 1) * 24
local sums, has = {}, {}
for d = 1, days do sums[d] = 0 end
for _, it in ipairs(hold.list) do
local daily = {}
for d = 1, days do
local from = firstDay + (d - 1) * 24
local b = H.Bucket(H:Series(it.id, from, math.min(now, from + 23), "faction"), 24)[1]
daily[d] = b and (b.avg or b.min) or nil
end
daily[days] = it.price or daily[days]
local carry
for d = 1, days do if daily[d] then carry = daily[d] break end end
for d = 1, days do
if daily[d] then
carry = daily[d]
has[d] = true
end
if carry then sums[d] = sums[d] + carry * it.n end
end
end
local vals, snaps, golds = {}, {}, {}
local pf = FB.R and FB.R.pfDays or {}
local pg = FB.R and FB.R.pfGoldDays or {}
for d = 1, days do
vals[d] = has[d] and (sums[d] + (hold.gold or 0) + (hold.misc and hold.misc.value or 0)) or nil
local key = tonumber(date("%Y%m%d", (firstDay + (d - 1) * 24 + 12) * 3600))
snaps[d] = pf[key]
golds[d] = pg[key]
end
return vals, snaps, firstDay, golds
end
-- Wie DaySeries, aber stündlich: Wert des heutigen Bestands zu jeder der letzten `hours` Stunden
function I:HourSeries(hold, hours)
local now = FB.HourNow()
local firstHour = now - hours + 1
local sums, has = {}, {}
for k = 1, hours do sums[k] = 0 end
for _, it in ipairs(hold.list) do
local rows = H:Series(it.id, firstHour, now, "faction")
local hourly = {}
for k = 1, hours do
local r = rows[k]
hourly[k] = r and (r.avg or r.min) or nil
end
hourly[hours] = it.price or hourly[hours]
local carry
for k = 1, hours do if hourly[k] then carry = hourly[k] break end end
for k = 1, hours do
if hourly[k] then
carry = hourly[k]
has[k] = true
end
if carry then sums[k] = sums[k] + carry * it.n end
end
end
local vals, snaps, golds = {}, {}, {}
local pf = FB.R and FB.R.pfHours or {}
local pg = FB.R and FB.R.pfGoldHours or {}
for k = 1, hours do
vals[k] = has[k] and (sums[k] + (hold.gold or 0) + (hold.misc and hold.misc.value or 0)) or nil
snaps[k] = pf[firstHour + k - 1]
golds[k] = pg[firstHour + k - 1]
end
return vals, snaps, firstHour, golds
end
-- Bekannte Rezepte: beim Öffnen eines Berufsfensters die Reagenzien der erlernten Rezepte merken (account-weit).
local usedIndex
local function recipes()
local db = FB.db
if not db then return {} end
db.recipes = db.recipes or {}
return db.recipes
end
local function remember(prof, name, ids)
if not (prof and name and #ids > 0) then return end
local key = prof .. ":" .. name
local r = recipes()[key] or { n = name, p = prof, c = {} }
r.r = ids
r.c = r.c or {}
r.c[FB.CharKey()] = true
recipes()[key] = r
usedIndex = nil
end
local function idOf(link) return link and tonumber(link:match("item:(%d+)")) end
local function scanTradeSkills()
local n = 0
if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic then
local prof
if C_TradeSkillUI.GetBaseProfessionInfo then
local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
prof = ok and info and info.professionName
end
local ok, list = pcall(C_TradeSkillUI.GetAllRecipeIDs)
for _, rid in ipairs(ok and list or {}) do
local okI, info = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
if okI and info and info.learned then
local okS, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, rid, false)
local ids = {}
for _, slot in ipairs(okS and sch and sch.reagentSlotSchematics or {}) do
for _, rg in ipairs(slot.reagents or {}) do
if rg.itemID then ids[#ids + 1] = rg.itemID end
end
end
remember(prof or (info.categoryID and tostring(info.categoryID)) or "Beruf", info.name, ids)
n = n + 1
end
end
if n > 0 then return n end
end
if GetNumTradeSkills and GetTradeSkillInfo then
local prof = GetTradeSkillLine and GetTradeSkillLine() or "Beruf"
for i = 1, GetNumTradeSkills() or 0 do
local name, kind = GetTradeSkillInfo(i)
if name and kind ~= "header" and kind ~= "subheader" then
local ids = {}
for r = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0) do
local id = idOf(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, r))
if id then ids[#ids + 1] = id end
end
remember(prof, name, ids)
n = n + 1
end
end
end
return n
end
local function scanCrafts()
if not (GetNumCrafts and GetCraftInfo) then return end
local prof = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine() or (GetCraftSkillLine and GetCraftSkillLine(1)) or "Beruf"
for i = 1, GetNumCrafts() or 0 do
local name, _, kind = GetCraftInfo(i)
if name and kind ~= "header" then
local ids = {}
for r = 1, (GetCraftNumReagents and GetCraftNumReagents(i) or 0) do
local id = idOf(GetCraftReagentItemLink and GetCraftReagentItemLink(i, r))
if id then ids[#ids + 1] = id end
end
remember(prof, name, ids)
end
end
end
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED" }) do
FB:On(ev, function() later("trade", 1.5, scanTradeSkills) end)
end
for _, ev in ipairs({ "CRAFT_SHOW", "CRAFT_UPDATE" }) do
FB:On(ev, function() later("craft", 1.5, scanCrafts) end)
end
function I:UsedIn(id)
if not usedIndex then
usedIndex = {}
for _, r in pairs(recipes()) do
for _, rid in ipairs(r.r or {}) do
usedIndex[rid] = usedIndex[rid] or {}
table.insert(usedIndex[rid], r)
end
end
for _, list in pairs(usedIndex) do table.sort(list, function(a, b) return a.n < b.n end) end
end
return usedIndex[id]
end
-- Bestand eines beliebigen Gegenstands je Charakter (Taschen, Bank, Post, AH).
function I:Where(id)
local out, total = {}, 0
local R = FB.R
if not R then return out, 0 end
local me = FB.CharKey()
local skip = I.ShadowKeys()
for key, e in pairs(R.inv or {}) do
if not skip[key] then
local b = { key = key, bags = (e.bags or {})[id] or 0, bank = ((e.bankG or e.bank) or {})[id] or 0, mail = (e.mail or {})[id] or 0, ah = 0 }
for _, list in pairs(e.ah or {}) do b.ah = b.ah + (list[id] or 0) end
if key == me then
local bg = gic(id) or b.bags
local wb = gic(id, true, false, true) or bg
if wb - bg > b.bank then b.bank = wb - bg end
end
local sum = b.bags + b.bank + b.mail + b.ah
if sum > 0 then
b.sum = sum
out[#out + 1] = b
total = total + sum
end
end
end
table.sort(out, function(a, c) return a.sum > c.sum end)
return out, total
end
