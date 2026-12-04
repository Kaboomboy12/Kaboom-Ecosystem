local FB = ScalableLoot
local H = {}
FB.History = H
local KEEP_HOURS = 24 * 32
local KEEP_DAYS = 400
local GAP = 900
local CACHE_FOR = 60
local cur = { faction = {}, neutral = {} }
local cache = { faction = {}, neutral = {} }
H.house = "faction"
H.scanHouse = "faction"
local NEUTRAL_MAPS = { [1446] = true, [1434] = true, [1452] = true }
local NEUTRAL_NAMES = {
["gadgetzan"] = true, ["beutebucht"] = true, ["booty bay"] = true,
["ewige warte"] = true, ["everlook"] = true,
}
function H.DetectHouse()
local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
if id and NEUTRAL_MAPS[id] then return "neutral" end
for _, fn in ipairs({ GetSubZoneText, GetZoneText, GetMinimapZoneText }) do
local n = fn and fn()
if n and NEUTRAL_NAMES[strlower(n)] then return "neutral" end
end
return "faction"
end
function H.HouseName(house)
if (house or H.house) == "neutral" then return "Neutrales AH" end
local _, loc = UnitFactionGroup("player")
return (loc or "Fraktions") .. "-AH"
end
local function all(house)
if not FB.R then return nil end
if house == "neutral" then
FB.R.histNeutral = FB.R.histNeutral or {}
return FB.R.histNeutral
end
return FB.R.hist
end
H.Store = all
function H:SetHouse(house)
if house ~= "neutral" then house = "faction" end
if house == H.house then return end
H.house = house
FB:Fire("DATA")
end
local function store(id, house)
local all = all(house)
local e = all[id]
if not e then
e = { h = {}, d = {} }
all[id] = e
end
return e
end
local function pack(r)
local s = string.format("%d,%d,%d,%d,%d,%d,%d",
math.floor((r.min or 0) + 0.5), math.floor((r.avg or 0) + 0.5), r.np or 0,
math.floor((r.q or 0) + 0.5), r.nq or 0, math.floor((r.inn or 0) + 0.5), math.floor((r.out or 0) + 0.5))
if r.imp then s = s .. ",1" end
return s
end
local function unpackRow(s)
local a, b, c, d, e, f, g, imp = strsplit(",", s)
local r = {
min = tonumber(a) or 0, avg = tonumber(b) or 0, np = tonumber(c) or 0,
q = tonumber(d) or 0, nq = tonumber(e) or 0, inn = tonumber(f) or 0, out = tonumber(g) or 0,
}
if imp == "1" then r.imp = true end
if r.min <= 0 then r.min = nil end
if r.avg <= 0 or r.np == 0 then r.avg = nil end
if r.nq == 0 then r.q = nil end
return r
end
local function rowFromCur(c)
return {
min = c.min, avg = c.nP > 0 and c.sumP / c.nP or nil, np = c.nP,
q = c.nQ > 0 and c.sumQ / c.nQ or nil, nq = c.nQ, inn = c.inn, out = c.out,
}
end
local function flush(id, house)
local c = cur[house][id]
if not c or not FB.R then return end
store(id, house).h[c.hour] = pack(rowFromCur(c))
end
function H:FlushAll()
for house, list in pairs(cur) do
for id in pairs(list) do flush(id, house) end
end
end
function H:Sample(id, price, qty, house)
if not (FB.R and id) then return end
house = house or H.scanHouse
local now = time()
local hour = math.floor(now / 3600)
local e = store(id, house)
local c = cur[house][id]
if c and c.hour ~= hour then
flush(id, house)
c = nil
end
if not c then
c = { hour = hour, min = nil, sumP = 0, nP = 0, sumQ = 0, nQ = 0, inn = 0, out = 0 }
local old = e.h[hour]
if old and old:sub(-2) ~= ",1" then
local o = unpackRow(old)
c.min = o.min
c.sumP, c.nP = (o.avg or 0) * o.np, o.np
c.sumQ, c.nQ = (o.q or 0) * o.nq, o.nq
c.inn, c.out = o.inn, o.out
end
cur[house][id] = c
end
qty = qty or 0
if price and price > 0 then
if not c.min or price < c.min then c.min = price end
c.sumP, c.nP = c.sumP + price, c.nP + 1
end
c.sumQ, c.nQ = c.sumQ + qty, c.nQ + 1
local last = e.last
if last and last.q and now - (last.t or 0) <= GAP then
local d = qty - last.q
if d > 0 then c.inn = c.inn + d elseif d < 0 then c.out = c.out - d end
end
e.last = { t = now, p = (price and price > 0) and price or nil, q = qty }
if house == "faction" and not c.impChecked then
c.impChecked = true
local d = date("*t", now)
local first = math.floor(time({ year = d.year, month = d.month, day = d.day, hour = 0 }) / 3600)
local s = e.h[first + 12]
if s and s:sub(-2) == ",1" then e.h[first + 12] = nil end
end
cache[house][id] = nil
H.dirty = true
H.lastAt = now
end
function H:Last(id, house)
local list = all(house or H.house)
local e = list and list[id]
local l = e and e.last
if l and l.p and l.p <= 0 then l.p = nil end
if not (l and l.p) and not e and H.useFull[id] then
local f = H.FullStore and H.FullStore(house or H.house)
f = f and f[id]
if f and f.p then return { p = f.p, q = f.q, t = f.t } end
end
return l
end
-- Gegenstände ohne eigenen Stunden-Verlauf (z. B. Vorschau aus der Suche, seit 1.2.1): Tageswerte aus dem
-- Komplettscan, als ein Punkt pro Tag (12 Uhr, heute höchstens die aktuelle Stunde).
H.useFull = {}
local function fullRow(id, hour, house)
local st = H.FullStore(house)
local fe = st and st[id]
if not (fe and fe.d) then return nil end
local start = hour - (FB.HourOfDay(hour) or 0)
local target = math.min(start + 12, FB.HourNow())
if hour ~= target then return nil end
local s = fe.d[tonumber(date("%Y%m%d", hour * 3600))]
if not s then return nil end
local a, c = strsplit(",", s)
local p, q = tonumber(a), tonumber(c)
if not p then return nil end
return { min = p, avg = p, q = q, np = 1, nq = 0, inn = 0, out = 0 }
end
function H:Row(id, hour, house)
house = house or H.house
local c = cur[house][id]
if c and c.hour == hour then return rowFromCur(c) end
local list = all(house)
local e = list and list[id]
local s = e and e.h[hour]
if s then return unpackRow(s) end
-- ohne eigenen Verlauf (nie auf der Liste gescannt): Tageswerte aus dem Komplettscan.
-- Nur für Gegenstände, die gerade angezeigt werden (H.useFull), damit Massenrechnungen schnell bleiben.
if not e and H.useFull[id] then return fullRow(id, hour, house) end
return nil
end
function H:Series(id, fromHour, toHour, house)
local out = {}
for hour = fromHour, toHour do
out[#out + 1] = self:Row(id, hour, house) or false
end
return out
end
function H.Bucket(series, size)
if size <= 1 then return series end
local out = {}
for i = 1, #series, size do
local agg, sumP, np, sumQ, nq, inn, outv = nil, 0, 0, 0, 0, 0, 0
local min
for k = i, math.min(#series, i + size - 1) do
local r = series[k]
if r then
agg = true
if r.min and (not min or r.min < min) then min = r.min end
if r.avg then sumP, np = sumP + r.avg * r.np, np + r.np end
if r.q then sumQ, nq = sumQ + r.q * r.nq, nq + r.nq end
inn, outv = inn + (r.inn or 0), outv + (r.out or 0)
end
end
if agg then
out[#out + 1] = { min = min, avg = np > 0 and sumP / np or nil, np = np,
q = nq > 0 and sumQ / nq or nil, nq = nq, inn = inn, out = outv }
else
out[#out + 1] = false
end
end
return out
end
function H:Stats(id, hours, house)
house = house or H.house
local now = GetTime()
local c = cache[house][id]
if c and now - c.at < CACHE_FOR and c.stats[hours] then return c.stats[hours] end
if not c or now - c.at >= CACHE_FOR then
c = { at = now, stats = {} }
cache[house][id] = c
end
local toHour = FB.HourNow()
local fromHour = toHour - hours + 1
local s = { inn = 0, out = 0, n = 0 }
local sum, n = 0, 0
for hour = fromHour, toHour do
local r = self:Row(id, hour, house)
if r then
s.n = s.n + 1
if r.avg then
sum, n = sum + r.avg, n + 1
if not s.high or r.avg > s.high then s.high = r.avg end
if not s.firstP then s.firstP, s.firstAt = r.avg, hour end
s.lastP, s.lastAt = r.avg, hour
end
if r.min and (not s.low or r.min < s.low) then s.low = r.min end
if r.q then
if not s.firstQ then s.firstQ, s.firstQAt = r.q, hour end
s.lastQ, s.lastQAt = r.q, hour
if not s.qHigh or r.q > s.qHigh then s.qHigh, s.qHighAt = r.q, hour end
if not s.qLow or r.q < s.qLow then s.qLow, s.qLowAt = r.q, hour end
end
s.inn, s.out = s.inn + (r.inn or 0), s.out + (r.out or 0)
end
end
s.avg = n > 0 and sum / n or nil
c.stats[hours] = s
return s
end
local function bestWindow(vals, len, wantMax)
local bestFrom, bestVal
for from = 0, 23 do
local sum, n = 0, 0
for k = 0, len - 1 do
local v = vals[(from + k) % 24]
if v then sum, n = sum + v, n + 1 end
end
if n >= len - 1 then
local v = sum / n
if not bestVal or (wantMax and v > bestVal) or (not wantMax and v < bestVal) then
bestFrom, bestVal = from, v
end
end
end
if not bestFrom then return nil end
return { from = bestFrom, len = len, val = bestVal, label = FB.HourRange(bestFrom, len) }
end
H.BestWindow = bestWindow
function H:Profile(id, house)
house = house or H.house
local now = GetTime()
local c = cache[house][id]
if c and now - c.at < CACHE_FOR and c.profile then return c.profile end
if not c or now - c.at >= CACHE_FOR then
c = { at = now, stats = {} }
cache[house][id] = c
end
local toHour = FB.HourNow()
local fromHour = toHour - 30 * 24 + 1
local days = {}
local rows = {}
for hour = fromHour, toHour do
local r = self:Row(id, hour, house)
if r then
local day = date("%Y%m%d", hour * 3600)
rows[#rows + 1] = { hour = hour, r = r, day = day }
local d = days[day]
if not d then d = { sum = 0, n = 0, hour = hour } days[day] = d end
if r.avg then d.sum, d.n = d.sum + r.avg, d.n + 1 end
if r.imp then d.imp = true end
end
end
local pSum, pN, sSum, sN, iSum, oSum, ioN = {}, {}, {}, {}, {}, {}, {}
for h = 0, 23 do pSum[h], pN[h], sSum[h], sN[h], iSum[h], oSum[h], ioN[h] = 0, 0, 0, 0, 0, 0, 0 end
for _, x in ipairs(rows) do
local h = FB.HourOfDay(x.hour)
local d = days[x.day]
if x.r.avg and d.n >= 3 then
local mean = d.sum / d.n
if mean > 0 then pSum[h], pN[h] = pSum[h] + (x.r.avg / mean - 1) * 100, pN[h] + 1 end
end
if x.r.q and not x.r.imp then sSum[h], sN[h] = sSum[h] + x.r.q, sN[h] + 1 end
if x.r.nq and x.r.nq > 1 then
iSum[h], oSum[h], ioN[h] = iSum[h] + (x.r.inn or 0), oSum[h] + (x.r.out or 0), ioN[h] + 1
end
end
local p = { price = {}, stock = {}, inn = {}, out = {}, week = {}, days = 0 }
for h = 0, 23 do
p.price[h] = pN[h] > 0 and pSum[h] / pN[h] or nil
p.stock[h] = sN[h] > 0 and sSum[h] / sN[h] or nil
p.inn[h] = ioN[h] > 0 and iSum[h] / ioN[h] or nil
p.out[h] = ioN[h] > 0 and oSum[h] / ioN[h] or nil
end
local all, allN = 0, 0
for _, d in pairs(days) do
p.days = p.days + 1
if d.n >= 3 or (d.imp and d.n >= 1) then all, allN = all + d.sum / d.n, allN + 1 end
end
if allN > 0 then
local mean = all / allN
local wSum, wN = {}, {}
for _, d in pairs(days) do
if d.n >= 3 or (d.imp and d.n >= 1) then
local w = FB.Weekday(d.hour)
wSum[w], wN[w] = (wSum[w] or 0) + (d.sum / d.n / mean - 1) * 100, (wN[w] or 0) + 1
end
end
for w = 1, 7 do p.week[w] = wN[w] and wSum[w] / wN[w] or nil end
end
p.cheap = bestWindow(p.price, 4, false)
p.dear = bestWindow(p.price, 4, true)
p.inMax = bestWindow(p.inn, 4, true)
p.outMax = bestWindow(p.out, 4, true)
p.stockHigh = bestWindow(p.stock, 4, true)
p.stockLow = bestWindow(p.stock, 4, false)
local function range(a, b)
local sum, n = 0, 0
for h = a, b - 1 do if p.stock[h] then sum, n = sum + p.stock[h], n + 1 end end
return n > 0 and sum / n or nil
end
p.morning, p.evening = range(6, 12), range(18, 24)
local order = {}
for w = 1, 7 do if p.week[w] then order[#order + 1] = w end end
table.sort(order, function(a, b) return p.week[a] < p.week[b] end)
p.cheapDays = order
c.profile = p
return p
end
function H:Prune()
if not FB.R then return end
local nowHour = FB.HourNow()
local cutHour = nowHour - KEEP_HOURS
local cutDay = tonumber(date("%Y%m%d", time() - KEEP_DAYS * 86400))
for _, house in ipairs({ "faction", "neutral" }) do
for _, e in pairs(all(house)) do
local byDay = {}
for hour, s in pairs(e.h) do
if hour < cutHour then
local day = tonumber(date("%Y%m%d", hour * 3600))
byDay[day] = byDay[day] or {}
table.insert(byDay[day], unpackRow(s))
e.h[hour] = nil
end
end
for day, list in pairs(byDay) do
if e.d[day] then table.insert(list, unpackRow(e.d[day])) end
local merged = H.Bucket(list, #list)[1]
if merged then e.d[day] = pack(merged) end
end
for day in pairs(e.d) do
if day < cutDay then e.d[day] = nil end
end
end
end
end
local lastPruneHour
FB:Listen("LOADED", function()
H:Prune()
lastPruneHour = FB.HourNow()
end)
local function tick()
if not FB.R then return end
local hour = FB.HourNow()
if hour ~= lastPruneHour then
lastPruneHour = hour
H:FlushAll()
H:Prune()
end
if H.dirty then
H.dirty = false
FB:Fire("DATA")
end
end
C_Timer.NewTicker(60, function() FB.Call("Verlauf", tick) end)
FB:On("PLAYER_LOGOUT", function() H:FlushAll() end)
function H:CleanZeroToday()
local R = FB.R
if not R or R.zeroFix1 then return end
R.zeroFix1 = true
local d = date("*t")
local first = math.floor(time({ year = d.year, month = d.month, day = d.day, hour = 0 }) / 3600)
local n = 0
for _, e in pairs(R.hist or {}) do
for h = first, first + 23 do
local s = e.h[h]
if s then
local r = unpackRow(s)
if r.np == 0 and (r.q or 0) == 0 then e.h[h] = nil n = n + 1 end
end
end
end
wipe(cache.faction)
if n > 0 then H.dirty = true end
end
function H:CleanImported()
local R = FB.R
if not R or R.impFix1 then return end
R.impFix1 = true
local td = date("*t")
local today = math.floor(time({ year = td.year, month = td.month, day = td.day, hour = 0 }) / 3600)
local n = 0
for _, e in pairs(R.hist or {}) do
local days = {}
for h, s in pairs(e.h) do
local first = h - FB.HourOfDay(h)
local dd = days[first] or {}
days[first] = dd
if s:sub(-2) == ",1" then dd.imp = h else dd.own = true end
end
for first, dd in pairs(days) do
if dd.imp and (dd.own or first >= today) then e.h[dd.imp] = nil n = n + 1 end
end
end
wipe(cache.faction)
if n > 0 then H.dirty = true end
end
FB:Listen("LOADED", function()
FB.Call("Bereinigung", H.CleanZeroToday, H)
FB.Call("Bereinigung", H.CleanImported, H)
end)
FB:On("AUCTION_HOUSE_SHOW", function()
local house = H.DetectHouse()
if house ~= H.scanHouse then
H:FlushAll()
H.houseChanged = true
end
H.scanHouse = house
H:SetHouse(house)
end)
-- Auctionator: Tageswerte aus Auctionators Preisdatenbank übernehmen (nur lesen).
local function aucDay0()
local K = Auctionator and Auctionator.Constants
if K and type(K.SCAN_DAY_0) == "number" then return K.SCAN_DAY_0 end
return time({ year = 2020, month = 1, day = 1, hour = 0 })
end
local function aucRealm()
local db = _G.AUCTIONATOR_PRICE_DATABASE
if type(db) ~= "table" then return nil end
local realm = GetRealmName() or ""
local fac = UnitFactionGroup("player") or ""
local best, bestScore
for k, v in pairs(db) do
if type(k) == "string" and type(v) == "table" and k:sub(1, 2) ~= "__" then
local score
if k == realm then score = 3
elseif k == realm .. "_" .. fac or k == realm .. " " .. fac or k == realm .. "-" .. fac then score = 4
elseif k:find(realm, 1, true) == 1 then score = 2 end
if score and (not bestScore or score > bestScore) then best, bestScore = v, score end
end
end
return best
end
local function aucDays(realmDB, itemID)
local e = realmDB[tostring(itemID)] or realmDB[itemID]
if type(e) ~= "table" then return nil end
local lo, hi, av = e.l, e.h, e.a
if type(lo) ~= "table" and type(hi) ~= "table" then return nil end
local out = {}
local function put(tbl, field)
if type(tbl) ~= "table" then return end
for day, v in pairs(tbl) do
day, v = tonumber(day), tonumber(v)
if day and v then
out[day] = out[day] or {}
out[day][field] = v
end
end
end
put(lo, "lo") put(hi, "hi") put(av, "q")
return out
end
-- Auctionator-Tage nach Datum (JJJJMMTT): live aus Auctionator, sonst aus der eigenen Kopie (R.aucCopy).
local function dkey(t) return tonumber(date("%Y%m%d", t)) end
local function aucByDate(id)
if not (FB.opt and FB.opt.aucImport ~= false and FB.R) then return nil end
local db = aucRealm()
local out
if db then
local days = aucDays(db, id)
if days then
local day0 = aucDay0()
out = {}
for day, v in pairs(days) do out[dkey(day0 + day * 86400 + 12 * 3600)] = v end
end
end
local cp = FB.R.aucCopy and FB.R.aucCopy[id]
if cp then
out = out or {}
for k, raw in pairs(cp) do
if not out[k] then
local a, b = strsplit(",", raw)
a, b = tonumber(a), tonumber(b)
if a then out[k] = { lo = a, q = b } end
end
end
end
return out
end
H.AucByDate = aucByDate
-- Einmalige (und bei jedem Login aufgefrischte) Kopie der Auctionator-Tagespreise der letzten 32 Tage,
-- damit Auctionator danach deaktiviert werden kann.
local copyRun
function H:CopyAuctionator(verbose)
if copyRun or not FB.R or (FB.opt and FB.opt.aucImport == false) then return end
local db = aucRealm()
if not db then
if verbose then FB.Print("Auctionator-Daten nicht gefunden (Auctionator nicht aktiv?).") end
return
end
local ids = {}
for k in pairs(db) do
local id = tonumber(k)
if id then ids[#ids + 1] = id end
end
local R = FB.R
R.aucCopy = R.aucCopy or {}
local cut = dkey(time() - 32 * 86400)
local today = dkey(time())
local day0 = aucDay0()
local i, items, daysN = 1, 0, 0
copyRun = true
local function step()
local stop = math.min(#ids, i + 299)
for k = i, stop do
local id = ids[k]
local days = aucDays(db, id)
if days then
local dst, any = R.aucCopy[id] or {}, false
for day, v in pairs(days) do
local key = dkey(day0 + day * 86400 + 12 * 3600)
local pv = v.lo or v.hi
if key >= cut and key < today and pv and pv > 0 then
dst[key] = v.q and string.format("%d,%d", pv, v.q) or tostring(math.floor(pv))
any = true
daysN = daysN + 1
end
end
if any then
R.aucCopy[id] = dst
items = items + 1
end
end
end
i = stop + 1
if i <= #ids then
C_Timer.After(0.05, function() FB.Call("Auctionator-Kopie", step) end)
return
end
for id, dst in pairs(R.aucCopy) do
for key in pairs(dst) do if key < cut then dst[key] = nil end end
if not next(dst) then R.aucCopy[id] = nil end
end
R.aucCopyAt = time()
copyRun = nil
FB.Print("Auctionator-Daten gesichert: %d Gegenstände, %d Tage. Auctionator kann jetzt deaktiviert werden.", items, daysN)
end
FB.Call("Auctionator-Kopie", step)
end
FB:Listen("LOADED", function() C_Timer.After(12, function() H:CopyAuctionator(false) end) end)
local function hasDay(e, firstHour)
for h = firstHour, firstHour + 23 do
if e.h[h] then return true end
end
return false
end
function H:ImportAuctionator(quiet)
if not (FB.R and FB.opt and FB.opt.aucImport ~= false) then return 0 end
if not aucRealm() and not FB.R.aucCopy then
if not quiet then FB.Print("Auctionator-Daten nicht gefunden.") end
return 0
end
local cutHour = FB.HourNow() - 24 * 32
local td = date("*t")
local todayFirst = math.floor(time({ year = td.year, month = td.month, day = td.day, hour = 0 }) / 3600)
local rows, items = 0, 0
for _, entry in ipairs(FB:Analyse()) do
local days = aucByDate(entry.itemID)
if days then
local e = store(entry.itemID, "faction")
local added = 0
for key, v in pairs(days) do
local y, m, d = math.floor(key / 10000), math.floor(key / 100) % 100, key % 100
local first = math.floor(time({ year = y, month = m, day = d, hour = 0 }) / 3600)
local price = v.lo or v.hi
if price and price > 0 and first >= cutHour and first < todayFirst and not hasDay(e, first) then
local avg = (v.lo and v.hi) and (v.lo + v.hi) / 2 or price
e.h[first + 12] = pack({ min = v.lo or price, avg = avg, np = 1, q = v.q, nq = v.q and 1 or 0, inn = 0, out = 0, imp = true })
added = added + 1
end
end
if added > 0 then
rows, items = rows + added, items + 1
cache.faction[entry.itemID] = nil
end
end
end
if rows > 0 then
H.dirty = true
FB.Print("Auctionator-Verlauf übernommen: %d Tage bei %d Gegenständen.", rows, items)
end
return rows
end
local function runImport()
FB.Call("Auctionator-Import", H.ImportAuctionator, H, true)
end
FB:Listen("LOADED", function() C_Timer.After(5, runImport) end)
local importPending = false
FB:Listen("LISTS", function()
if importPending then return end
importPending = true
C_Timer.After(3, function() importPending = false runImport() end)
end)
-- Komplettscan: Tageswerte für alle Gegenstände im AH (30 Tage), getrennt je Auktionshaus.
local FULL_DAYS = 30
local function fullStore(house)
if not FB.R then return nil end
if house == "neutral" then
FB.R.fullNeutral = FB.R.fullNeutral or {}
return FB.R.fullNeutral
end
FB.R.full = FB.R.full or {}
return FB.R.full
end
H.FullStore = fullStore
function H:StoreFull(agg, house)
local st = fullStore(house)
if not st then return 0 end
local now = time()
local day = tonumber(date("%Y%m%d", now))
local n = 0
for id, a in pairs(agg) do
local e = st[id]
if not e then
e = { d = {} }
st[id] = e
end
e.p, e.q, e.t = a.min, a.qty, now
e.d[day] = string.format("%d,%d", math.floor(a.min + 0.5), a.qty)
n = n + 1
end
H.fullAt = now
if H.InvalidateDeals then H:InvalidateDeals() end
return n
end
function H:FullLast(id, house)
local st = fullStore(house or H.house)
return st and st[id] or nil
end
-- Bester bekannter Preis (eigener Listen-Scan oder Komplettscan, der neuere zählt).
function H:Price(id, house)
house = house or H.house
local last = self:Last(id, house)
local full = self:FullLast(id, house)
local p, t, q
if last and last.p then p, t, q = last.p, last.t, last.q end
if full and full.p and (not t or (full.t or 0) > t) then p, t, q = full.p, full.t, full.q end
return p, t, q
end
-- Tagespreise der letzten n Tage (ältester zuerst); Listen-Verlauf hat Vorrang, sonst Komplettscan.
local dailyCache = {}
function H:Daily(id, days, house)
house = house or H.house
local ck = id .. ":" .. days .. ":" .. house
local c = dailyCache[ck]
if c and GetTime() - c.at < 60 then return c.p, c.q end
local p, q = self:DailyRaw(id, days, house)
dailyCache[ck] = { at = GetTime(), p = p, q = q }
return p, q
end
function H:DailyRaw(id, days, house)
local out, qty = {}, {}
local st = fullStore(house)
local fe = st and st[id]
local ad
if (house or H.house) == "faction" then ad = aucByDate(id) end
local now = FB.HourNow()
local today = now - (tonumber(date("%H")) or 0)
for d = 1, days do
local from = today - (days - d) * 24
local b = H.Bucket(self:Series(id, from, math.min(now, from + 23), house), 24)[1] or nil -- leere Tage kommen als false
local p, q = b and (b.avg or b.min), b and b.q
if not p and fe then
local key = tonumber(date("%Y%m%d", (from + 12) * 3600))
local s = fe.d[key]
if s then
local a, c = strsplit(",", s)
p, q = tonumber(a), tonumber(c)
end
end
if not p and ad and d < days then
local v = ad[dkey((from + 12) * 3600)]
if v and (v.lo or v.hi) then p, q = v.lo or v.hi, v.q end
end
out[d], qty[d] = p, q
end
return out, qty
end
local function pruneFull()
local cut = tonumber(date("%Y%m%d", time() - FULL_DAYS * 86400))
local old = time() - 60 * 86400
for _, house in ipairs({ "faction", "neutral" }) do
local st = fullStore(house)
for id, e in pairs(st or {}) do
for day in pairs(e.d) do if day < cut then e.d[day] = nil end end
if (e.t or 0) < old then st[id] = nil end
end
end
end
FB:Listen("LOADED", function() FB.Call("Komplettscan aufräumen", pruneFull) end)
-- Kaufgelegenheiten: aktueller Tiefstpreis gegen den Schnitt der letzten 7 Tage (nur eigene Scans, ohne Auctionator-Tage).
local dealCache, sellCache
function H:InvalidateDeals() dealCache = nil sellCache = nil end
-- Liste geändert (hinzugefügt, entfernt, archiviert): Kaufgelegenheiten sofort neu berechnen
FB:Listen("LISTS", function() dealCache = nil end)
-- Eigener Bestand aller Charaktere (Taschen, Bank, Post), ohne eigene Auktionen: { [itemID] = Anzahl }
function H.OwnedCounts()
local out = {}
local R = FB.R
if not (R and R.inv) then return out end
local I = FB.Inventory
local skip = I and I.ShadowKeys and I.ShadowKeys() or {}
for key, e in pairs(R.inv) do
if not skip[key] then
for _, t in ipairs({ e.bags, e.bankG or e.bank, e.bankM, e.mail }) do
for id, n in pairs(t or {}) do
if type(n) == "number" and n > 0 then out[id] = (out[id] or 0) + n end
end
end
end
end
return out
end
-- dir = "up": Verkaufsgelegenheiten (Preis deutlich ÜBER dem Schnitt), eigener Bestand wird immer geprüft und steht oben.
FB:Listen("LISTS", function() sellCache = nil end)
function H:Deals(n, mode, scope, dir)
n = n or 5
mode = mode == "24h" and "24h" or "7d"
scope = scope == "all" and "all" or "list"
local up = dir == "up"
local house = H.house
local cache = dealCache
if up then cache = sellCache end -- nicht "up and sellCache or dealCache": bei leerem sellCache käme sonst die Kaufliste
if cache and cache.house == house and cache.mode == mode and cache.scope == scope and GetTime() - cache.at < 120 then return cache.list, cache.stats end
local stats = { cand = 0, fresh = 0, hist = 0 }
local list = {}
local st = fullStore(house) or {}
local histAll = all(house) or {}
local now = FB.HourNow()
local today = now - (tonumber(date("%H")) or 0)
local cand = {}
for _, e in ipairs(FB:Analyse()) do if not e.archived then cand[e.itemID] = true end end
local owned = up and H.OwnedCounts() or {}
for id in pairs(owned) do cand[id] = true end
local extra = {}
if scope == "all" then
for id in pairs(st) do if not cand[id] then cand[id] = true extra[id] = true end end
end
local Quality = (C_Item and C_Item.GetItemQualityByID) or function(i) return (select(3, FB.GetItemInfo(i))) end
local Instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local reqN = 0
local maxAge = time() - 6 * 3600
local useAuc = house == "faction"
stats.auc = 0
for id in pairs(cand) do
stats.cand = stats.cand + 1
local p, t, q = self:Price(id, house)
local isExtra = extra[id]
local junk = false
if isExtra then
local qual = Quality and Quality(id)
local sell = select(11, FB.GetItemInfo(id))
local cls, sub = select(6, Instant(id))
if qual == nil or sell == nil then
if reqN < 200 then reqN = reqN + 1 FB.RequestItem(id) end
junk = true
elseif qual < 1 or (cls == 15 and sub == 0) or (p and sell > 0 and p < sell * 2) then
junk = true
end
end
if not junk and p and p >= 1000 and t and t >= maxAge and (q or 0) >= (isExtra and 1 or 5) then
stats.fresh = stats.fresh + 1
local sum, days, qSum, qN = 0, 0, 0, 0
local fe = st[id]
local he = histAll[id]
local ref, need = nil, 4
if mode == "24h" then
local s, c, qs, qc = 0, 0, 0, 0
if he then
for h = now - 24, now - 1 do
local raw = he.h[h]
if raw then
local r = unpackRow(raw)
if r and not r.imp and r.min and r.min > 0 then
s, c = s + r.min, c + 1
if r.q then qs, qc = qs + r.q, qc + 1 end
end
end
end
end
if c >= 2 then
sum, days, qSum, qN = s / c, 1, qs, qc
elseif fe and fe.d then
local raw = fe.d[tonumber(date("%Y%m%d", (today - 12) * 3600))]
if raw then
local a, b = strsplit(",", raw)
a, b = tonumber(a), tonumber(b)
if a then sum, days = a, 1 end
if b then qSum, qN = b, 1 end
end
end
need = 1
end
for d = 1, (mode == "24h" and 0 or 7) do
local from = today - d * 24
local v, vq
if he then
local s, c, qs, qc = 0, 0, 0, 0
for h = from, from + 23 do
local raw = he.h[h]
if raw then
local r = unpackRow(raw)
if r and not r.imp and r.min and r.min > 0 then
s, c = s + r.min, c + 1
if r.q then qs, qc = qs + r.q, qc + 1 end
end
end
end
if c > 0 then v = s / c end
if qc > 0 then vq = qs / qc end
end
if not v and fe and fe.d then
local raw = fe.d[tonumber(date("%Y%m%d", (from + 12) * 3600))]
if raw then
local a, b = strsplit(",", raw)
v, vq = tonumber(a), tonumber(b)
end
end
if v then
sum, days = sum + v, days + 1
if vq then qSum, qN = qSum + vq, qN + 1 end
end
end
local src
if days < need and useAuc then
local ad = aucByDate(id)
if ad then
local s2, c2, qs2, qc2 = 0, 0, 0, 0
local back = mode == "24h" and 1 or 7
for k = 1, back do
local v = ad[dkey(time() - k * 86400)]
local pv = v and (v.lo or v.hi)
if pv and pv > 0 then
s2, c2 = s2 + pv, c2 + 1
if v.q then qs2, qc2 = qs2 + v.q, qc2 + 1 end
end
end
if c2 >= need then
sum, days, qSum, qN, src = s2, c2, qs2, qc2, "auc"
end
end
end
local supplyOk = (qN > 0 and qSum / qN >= 10) or (qN == 0 and (q or 0) >= 10)
if isExtra then supplyOk = sum / math.max(1, days) >= 100000 end
if days >= need and supplyOk then
if src then stats.auc = stats.auc + 1 end
stats.hist = stats.hist + 1
ref = sum / days
local drop = (p - ref) / ref * 100
if up then
if drop >= (isExtra and 30 or 15) then
local own = owned[id]
list[#list + 1] = { itemID = id, p = p, q = q, ref = ref, drop = drop, days = days, t = t, src = src, extra = isExtra,
own = own, proceeds = own and p * own * 0.95 or nil, sell = true }
end
elseif drop <= (isExtra and -30 or -10) then
list[#list + 1] = { itemID = id, p = p, q = q, ref = ref, drop = drop, days = days, t = t, src = src, extra = isExtra }
end
end
end
end
if up then
table.sort(list, function(a, b)
if (a.own and true) ~= (b.own and true) then return a.own and true or false end
return a.drop > b.drop
end)
else
table.sort(list, function(a, b) return a.drop < b.drop end)
end
for i = #list, n + 1, -1 do list[i] = nil end
local c = { house = house, mode = mode, scope = scope, at = GetTime(), list = list, stats = stats }
if up then sellCache = c else dealCache = c end
return list, stats
end
