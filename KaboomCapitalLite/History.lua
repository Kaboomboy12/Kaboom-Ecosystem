-- AUTOMATISCH ERZEUGT aus KaboomCapital/History.lua mit tools/make-lite.py – nicht von Hand ändern,
-- sondern in Kaboom Capital ändern und das Skript neu laufen lassen.
if KaboomCapitalLiteOff then return end
-- Kaboom Capital: Preis- und Mengenverlauf je Gegenstand.
-- Speicher je Auktionshaus (R.hist = Fraktion, R.histNeutral = neutral), je Gegenstand:
--   h[Stunde seit 1970] = "min,avg,np,q,nq,inn,out[,1]"   (32 Tage; ,1 = aus Auctionator übernommen)
--   d[JJJJMMTT]         = gleicher Aufbau, zusammengefasst  (400 Tage)
--   last                = { t, p, q } letzte Beobachtung
-- min = Tiefstpreis, avg = Ø der Tiefstpreise (np Proben), q = Ø Menge (nq Proben),
-- inn/out = neu eingestellte bzw. verschwundene Menge zwischen zwei nahen Proben.
-- Dazu: Komplettscan-Tageswerte (R.full / R.fullNeutral), Auctionator-Übernahme (nur lesen),
-- Statistik, „typischer Tag“ und Kauf-/Verkaufsgelegenheiten.
local FB = KaboomCapitalLiteFB
local History = {}
FB.History = History

local HOURS_KEPT = 32 * 24
local DAYS_KEPT = 400
local NEAR = 900        -- zwei Proben innerhalb von 15 Min. ergeben Zu-/Abgang
local MEMO_TTL = 60
local DAY = 86400

History.house = "faction"     -- angezeigtes AH
History.scanHouse = "faction" -- AH, an dem gerade gescannt wird

local open = { faction = {}, neutral = {} } -- laufende Stunde je Gegenstand (noch nicht gespeichert)
local memo = { faction = {}, neutral = {} } -- Statistik/Profil, kurz zwischengespeichert

local function dayKey(t) return tonumber(date("%Y%m%d", t)) end
local function midnightHour(t)
	local d = date("*t", t)
	return math.floor(time({ year = d.year, month = d.month, day = d.day, hour = 0 }) / 3600)
end

---------------------------------------------------------------------------
-- Welches Auktionshaus?
---------------------------------------------------------------------------
local NEUTRAL_MAP_IDS = { [1446] = true, [1434] = true, [1452] = true } -- Tanaris, Schlingendorntal, Winterquell
local NEUTRAL_PLACES = { gadgetzan = true, beutebucht = true, ["booty bay"] = true, ["ewige warte"] = true, everlook = true }

function History.DetectHouse()
	local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	if mapID and NEUTRAL_MAP_IDS[mapID] then return "neutral" end
	for _, getter in ipairs({ GetSubZoneText, GetZoneText, GetMinimapZoneText }) do
		local place = getter and getter()
		if place and NEUTRAL_PLACES[strlower(place)] then return "neutral" end
	end
	return "faction"
end

function History.HouseName(house)
	if (house or History.house) == "neutral" then return "Neutrales AH" end
	local _, factionName = UnitFactionGroup("player")
	return (factionName or "Fraktions") .. "-AH"
end

local function bucketOf(house)
	local R = FB.R
	if not R then return nil end
	if house == "neutral" then
		R.histNeutral = R.histNeutral or {}
		return R.histNeutral
	end
	return R.hist
end
History.Store = bucketOf

function History:SetHouse(house)
	house = house == "neutral" and "neutral" or "faction"
	if house == History.house then return end
	History.house = house
	FB:Fire("DATA")
end

local function itemRecord(id, house)
	local list = bucketOf(house)
	local rec = list[id]
	if not rec then
		rec = { h = {}, d = {} }
		list[id] = rec
	end
	return rec
end

---------------------------------------------------------------------------
-- Zeilen als Text speichern und lesen
---------------------------------------------------------------------------
local function round(x) return math.floor((x or 0) + 0.5) end
local function encode(row)
	local text = string.format("%d,%d,%d,%d,%d,%d,%d", round(row.min), round(row.avg), row.np or 0,
		round(row.q), row.nq or 0, round(row.inn), round(row.out))
	return row.imp and (text .. ",1") or text
end
local function decode(text)
	local f = { strsplit(",", text) }
	local row = {}
	row.min, row.avg, row.np = tonumber(f[1]) or 0, tonumber(f[2]) or 0, tonumber(f[3]) or 0
	row.q, row.nq = tonumber(f[4]) or 0, tonumber(f[5]) or 0
	row.inn, row.out = tonumber(f[6]) or 0, tonumber(f[7]) or 0
	if f[8] == "1" then row.imp = true end
	-- Nullen bedeuten „keine Angabe“
	if row.min <= 0 then row.min = nil end
	if row.avg <= 0 or row.np == 0 then row.avg = nil end
	if row.nq == 0 then row.q = nil end
	return row
end
local function imported(text) return text:sub(-2) == ",1" end

local function rowOfOpen(acc)
	return {
		min = acc.min, np = acc.priceN, nq = acc.qtyN, inn = acc.inn, out = acc.out,
		avg = acc.priceN > 0 and acc.priceSum / acc.priceN or nil,
		q = acc.qtyN > 0 and acc.qtySum / acc.qtyN or nil,
	}
end

local function save(id, house)
	local acc = open[house][id]
	if acc and FB.R then itemRecord(id, house).h[acc.hour] = encode(rowOfOpen(acc)) end
end

function History:FlushAll()
	for house, items in pairs(open) do
		for id in pairs(items) do save(id, house) end
	end
end

---------------------------------------------------------------------------
-- Eine Beobachtung aufnehmen
---------------------------------------------------------------------------
function History:Sample(id, price, qty, house)
	if not (FB.R and id) then return end
	house = house or History.scanHouse
	local t = time()
	local hour = math.floor(t / 3600)
	local rec = itemRecord(id, house)
	local acc = open[house][id]
	if acc and acc.hour ~= hour then
		save(id, house)
		acc = nil
	end
	if not acc then
		acc = { hour = hour, priceSum = 0, priceN = 0, qtySum = 0, qtyN = 0, inn = 0, out = 0 }
		-- Stunde schon gespeichert (z. B. nach /reload)? Dann dort weitermachen, Auctionator-Zeilen nicht
		local stored = rec.h[hour]
		if stored and not imported(stored) then
			local row = decode(stored)
			acc.min = row.min
			acc.priceSum, acc.priceN = (row.avg or 0) * row.np, row.np
			acc.qtySum, acc.qtyN = (row.q or 0) * row.nq, row.nq
			acc.inn, acc.out = row.inn, row.out
		end
		open[house][id] = acc
	end
	qty = qty or 0
	local hasPrice = price and price > 0
	if hasPrice then
		if not acc.min or price < acc.min then acc.min = price end
		acc.priceSum, acc.priceN = acc.priceSum + price, acc.priceN + 1
	end
	acc.qtySum, acc.qtyN = acc.qtySum + qty, acc.qtyN + 1
	local prev = rec.last
	if prev and prev.q and t - (prev.t or 0) <= NEAR then
		local change = qty - prev.q
		if change > 0 then acc.inn = acc.inn + change end
		if change < 0 then acc.out = acc.out - change end
	end
	rec.last = { t = t, p = hasPrice and price or nil, q = qty }
	-- eigener Scan heute: übernommene Auctionator-Zeile dieses Tages ist überholt
	if house == "faction" and not acc.dropImport then
		acc.dropImport = true
		local noon = midnightHour(t) + 12
		local old = rec.h[noon]
		if old and imported(old) then rec.h[noon] = nil end
	end
	memo[house][id] = nil
	History.dirty = true
	History.lastAt = t
end

---------------------------------------------------------------------------
-- Lesen
---------------------------------------------------------------------------
History.useFull = {} -- [itemID] = true: angezeigt, ohne eigenen Verlauf → Tageswerte aus dem Komplettscan

function History:Last(id, house)
	house = house or History.house
	local list = bucketOf(house)
	local rec = list and list[id]
	local last = rec and rec.last
	if last and last.p and last.p <= 0 then last.p = nil end
	if not (last and last.p) and not rec and History.useFull[id] then
		local fullList = History.FullStore and History.FullStore(house)
		local f = fullList and fullList[id]
		if f and f.p then return { p = f.p, q = f.q, t = f.t } end
	end
	return last
end

-- ein Punkt pro Tag aus dem Komplettscan (12 Uhr, heute höchstens die laufende Stunde)
local function rowFromFull(id, hour, house)
	local list = History.FullStore(house)
	local f = list and list[id]
	if not (f and f.d) then return nil end
	local shown = math.min(hour - (FB.HourOfDay(hour) or 0) + 12, FB.HourNow())
	if hour ~= shown then return nil end
	local text = f.d[dayKey(hour * 3600)]
	if not text then return nil end
	local p, q = strsplit(",", text)
	p, q = tonumber(p), tonumber(q)
	if not p then return nil end
	return { min = p, avg = p, q = q, np = 1, nq = 0, inn = 0, out = 0 }
end

function History:Row(id, hour, house)
	house = house or History.house
	local acc = open[house][id]
	if acc and acc.hour == hour then return rowOfOpen(acc) end
	local list = bucketOf(house)
	local rec = list and list[id]
	local text = rec and rec.h[hour]
	if text then return decode(text) end
	if not rec and History.useFull[id] then return rowFromFull(id, hour, house) end
	return nil
end

function History:Series(id, fromHour, toHour, house)
	local rows = {}
	for hour = fromHour, toHour do rows[#rows + 1] = self:Row(id, hour, house) or false end
	return rows
end

-- Je `size` aufeinanderfolgende Zeilen zu einer zusammenfassen (leere bleiben false)
local function merge(rows, first, last)
	local m, any = { np = 0, nq = 0, inn = 0, out = 0 }, false
	local priceSum, qtySum = 0, 0
	for k = first, last do
		local r = rows[k]
		if r then
			any = true
			if r.min and (not m.min or r.min < m.min) then m.min = r.min end
			if r.avg then priceSum, m.np = priceSum + r.avg * r.np, m.np + r.np end
			if r.q then qtySum, m.nq = qtySum + r.q * r.nq, m.nq + r.nq end
			m.inn, m.out = m.inn + (r.inn or 0), m.out + (r.out or 0)
		end
	end
	if not any then return false end
	if m.np > 0 then m.avg = priceSum / m.np end
	if m.nq > 0 then m.q = qtySum / m.nq end
	return m
end
function History.Bucket(rows, size)
	if size <= 1 then return rows end
	local grouped = {}
	for i = 1, #rows, size do grouped[#grouped + 1] = merge(rows, i, math.min(#rows, i + size - 1)) end
	return grouped
end

local function memoFor(house, id)
	local t = GetTime()
	local m = memo[house][id]
	if not m or t - m.at >= MEMO_TTL then
		m = { at = t, stats = {} }
		memo[house][id] = m
	end
	return m
end

function History:Stats(id, hours, house)
	house = house or History.house
	local m = memoFor(house, id)
	if m.stats[hours] then return m.stats[hours] end
	local s = { inn = 0, out = 0, n = 0 }
	local priceSum, priceN = 0, 0
	local last = FB.HourNow()
	for hour = last - hours + 1, last do
		local r = self:Row(id, hour, house)
		if r then
			s.n = s.n + 1
			if r.avg then
				priceSum, priceN = priceSum + r.avg, priceN + 1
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
			s.inn = s.inn + (r.inn or 0)
			s.out = s.out + (r.out or 0)
		end
	end
	if priceN > 0 then s.avg = priceSum / priceN end
	m.stats[hours] = s
	return s
end

---------------------------------------------------------------------------
-- „Typischer Tag“: Abweichung je Tagesstunde und Wochentag über 30 Tage
---------------------------------------------------------------------------
-- bestes Zeitfenster aus `len` Stunden (über Mitternacht hinweg), höchstens eine Stunde darf fehlen
local function window(byHour, len, highest)
	local start, score
	for from = 0, 23 do
		local sum, n = 0, 0
		for k = 0, len - 1 do
			local v = byHour[(from + k) % 24]
			if v then sum, n = sum + v, n + 1 end
		end
		if n >= len - 1 then
			local v = sum / n
			local better = not score or (highest and v > score) or (not highest and v < score)
			if better then start, score = from, v end
		end
	end
	if not start then return nil end
	return { from = start, len = len, val = score, label = FB.HourRange(start, len) }
end
History.BestWindow = window

local function meanOf(sums, counts, h) return counts[h] > 0 and sums[h] / counts[h] or nil end

function History:Profile(id, house)
	house = house or History.house
	local m = memoFor(house, id)
	if m.profile then return m.profile end
	local last = FB.HourNow()
	local perDay, samples = {}, {}
	for hour = last - 30 * 24 + 1, last do
		local r = self:Row(id, hour, house)
		if r then
			local day = date("%Y%m%d", hour * 3600)
			samples[#samples + 1] = { hour = hour, row = r, day = day }
			local d = perDay[day]
			if not d then
				d = { sum = 0, n = 0, hour = hour }
				perDay[day] = d
			end
			if r.avg then d.sum, d.n = d.sum + r.avg, d.n + 1 end
			if r.imp then d.imp = true end
		end
	end
	local devSum, devN, qtySum, qtyN, innSum, outSum, flowN = {}, {}, {}, {}, {}, {}, {}
	for h = 0, 23 do
		devSum[h], devN[h], qtySum[h], qtyN[h], innSum[h], outSum[h], flowN[h] = 0, 0, 0, 0, 0, 0, 0
	end
	for _, s in ipairs(samples) do
		local h, r, d = FB.HourOfDay(s.hour), s.row, perDay[s.day]
		-- Preis relativ zum Tagesschnitt (nur Tage mit mindestens 3 Stunden)
		if r.avg and d.n >= 3 then
			local dayMean = d.sum / d.n
			if dayMean > 0 then devSum[h], devN[h] = devSum[h] + (r.avg / dayMean - 1) * 100, devN[h] + 1 end
		end
		if r.q and not r.imp then qtySum[h], qtyN[h] = qtySum[h] + r.q, qtyN[h] + 1 end
		if r.nq and r.nq > 1 then
			innSum[h], outSum[h], flowN[h] = innSum[h] + (r.inn or 0), outSum[h] + (r.out or 0), flowN[h] + 1
		end
	end
	local p = { price = {}, stock = {}, inn = {}, out = {}, week = {}, days = 0 }
	for h = 0, 23 do
		p.price[h] = meanOf(devSum, devN, h)
		p.stock[h] = meanOf(qtySum, qtyN, h)
		p.inn[h] = meanOf(innSum, flowN, h)
		p.out[h] = meanOf(outSum, flowN, h)
	end
	-- Wochentage: Tagesschnitt relativ zum Schnitt aller Tage
	local function usable(d) return d.n >= 3 or (d.imp and d.n >= 1) end
	local total, totalN = 0, 0
	for _, d in pairs(perDay) do
		p.days = p.days + 1
		if usable(d) then total, totalN = total + d.sum / d.n, totalN + 1 end
	end
	if totalN > 0 then
		local overall = total / totalN
		local wdSum, wdN = {}, {}
		for _, d in pairs(perDay) do
			if usable(d) then
				local wd = FB.Weekday(d.hour)
				wdSum[wd] = (wdSum[wd] or 0) + (d.sum / d.n / overall - 1) * 100
				wdN[wd] = (wdN[wd] or 0) + 1
			end
		end
		for wd = 1, 7 do
			if wdN[wd] then p.week[wd] = wdSum[wd] / wdN[wd] end
		end
	end
	p.cheap, p.dear = window(p.price, 4, false), window(p.price, 4, true)
	p.inMax, p.outMax = window(p.inn, 4, true), window(p.out, 4, true)
	p.stockHigh, p.stockLow = window(p.stock, 4, true), window(p.stock, 4, false)
	local function avgStock(fromH, toH)
		local sum, n = 0, 0
		for h = fromH, toH - 1 do
			if p.stock[h] then sum, n = sum + p.stock[h], n + 1 end
		end
		return n > 0 and sum / n or nil
	end
	p.morning, p.evening = avgStock(6, 12), avgStock(18, 24)
	local days = {}
	for wd = 1, 7 do if p.week[wd] then days[#days + 1] = wd end end
	table.sort(days, function(a, b) return p.week[a] < p.week[b] end)
	p.cheapDays = days
	m.profile = p
	return p
end

---------------------------------------------------------------------------
-- Aufräumen: alte Stunden zu Tagen zusammenfassen, sehr alte Tage löschen
---------------------------------------------------------------------------
function History:Prune()
	if not FB.R then return end
	local oldestHour = FB.HourNow() - HOURS_KEPT
	local oldestDay = dayKey(time() - DAYS_KEPT * DAY)
	for _, house in ipairs({ "faction", "neutral" }) do
		for _, rec in pairs(bucketOf(house)) do
			local byDay = {}
			for hour, text in pairs(rec.h) do
				if hour < oldestHour then
					local day = dayKey(hour * 3600)
					byDay[day] = byDay[day] or {}
					byDay[day][#byDay[day] + 1] = decode(text)
					rec.h[hour] = nil
				end
			end
			for day, rows in pairs(byDay) do
				if rec.d[day] then rows[#rows + 1] = decode(rec.d[day]) end
				-- ein einzelner Eintrag bleibt, wie er ist (behält die Import-Markierung)
				local merged = rows[1]
				if #rows > 1 then merged = merge(rows, 1, #rows) end
				if merged then rec.d[day] = encode(merged) end
			end
			for day in pairs(rec.d) do
				if day < oldestDay then rec.d[day] = nil end
			end
		end
	end
end

local prunedHour
FB:Listen("LOADED", function()
	History:Prune()
	prunedHour = FB.HourNow()
end)

C_Timer.NewTicker(60, function()
	FB.Call("Verlauf", function()
		if not FB.R then return end
		local hour = FB.HourNow()
		if hour ~= prunedHour then
			prunedHour = hour
			History:FlushAll()
			History:Prune()
		end
		if History.dirty then
			History.dirty = false
			FB:Fire("DATA")
		end
	end)
end)
FB:On("PLAYER_LOGOUT", function() History:FlushAll() end)

-- Einmalige Reparaturen alter Daten (Merker in R, laufen je Realm nur einmal)
function History:CleanZeroToday()
	local R = FB.R
	if not R or R.zeroFix1 then return end
	R.zeroFix1 = true
	local first = midnightHour(time())
	local removed = 0
	for _, rec in pairs(R.hist or {}) do
		for hour = first, first + 23 do
			local text = rec.h[hour]
			if text then
				local row = decode(text)
				if row.np == 0 and (row.q or 0) == 0 then
					rec.h[hour] = nil
					removed = removed + 1
				end
			end
		end
	end
	wipe(memo.faction)
	if removed > 0 then History.dirty = true end
end

-- Auctionator-Zeilen an Tagen mit eigenen Daten (oder heute/später) entfernen
function History:CleanImported()
	local R = FB.R
	if not R or R.impFix1 then return end
	R.impFix1 = true
	local today = midnightHour(time())
	local removed = 0
	for _, rec in pairs(R.hist or {}) do
		local days = {}
		for hour, text in pairs(rec.h) do
			local first = hour - FB.HourOfDay(hour)
			local info = days[first] or {}
			days[first] = info
			if imported(text) then info.importHour = hour else info.own = true end
		end
		for first, info in pairs(days) do
			if info.importHour and (info.own or first >= today) then
				rec.h[info.importHour] = nil
				removed = removed + 1
			end
		end
	end
	wipe(memo.faction)
	if removed > 0 then History.dirty = true end
end

FB:Listen("LOADED", function()
	FB.Call("Bereinigung", History.CleanZeroToday, History)
	FB.Call("Bereinigung", History.CleanImported, History)
end)

FB:On("AUCTION_HOUSE_SHOW", function()
	local here = History.DetectHouse()
	if here ~= History.scanHouse then
		History:FlushAll()
		History.houseChanged = true
	end
	History.scanHouse = here
	History:SetHouse(here)
end)

---------------------------------------------------------------------------
-- Auctionator (nur lesen): AUCTIONATOR_PRICE_DATABASE[Realm][itemID] = { l = {Tag=Tief}, h = {Tag=Hoch}, a = {Tag=Menge} }
---------------------------------------------------------------------------
local function auctionatorEpoch()
	local consts = Auctionator and Auctionator.Constants
	if consts and type(consts.SCAN_DAY_0) == "number" then return consts.SCAN_DAY_0 end
	return time({ year = 2020, month = 1, day = 1, hour = 0 })
end

local function auctionatorRealm()
	local db = _G.AUCTIONATOR_PRICE_DATABASE
	if type(db) ~= "table" then return nil end
	local realm = GetRealmName() or ""
	local faction = UnitFactionGroup("player") or ""
	local exact = { [realm .. "_" .. faction] = 4, [realm .. " " .. faction] = 4, [realm .. "-" .. faction] = 4, [realm] = 3 }
	local pick, rank
	for key, data in pairs(db) do
		if type(key) == "string" and type(data) == "table" and key:sub(1, 2) ~= "__" then
			local r = exact[key] or (key:find(realm, 1, true) == 1 and 2) or nil
			if r and (not rank or r > rank) then pick, rank = data, r end
		end
	end
	return pick
end

-- { [Tag seit Epoche] = { lo, hi, q } }
local function auctionatorDays(realmData, itemID)
	local entry = realmData[tostring(itemID)] or realmData[itemID]
	if type(entry) ~= "table" then return nil end
	if type(entry.l) ~= "table" and type(entry.h) ~= "table" then return nil end
	local days = {}
	local function collect(src, field)
		if type(src) ~= "table" then return end
		for day, value in pairs(src) do
			day, value = tonumber(day), tonumber(value)
			if day and value then
				days[day] = days[day] or {}
				days[day][field] = value
			end
		end
	end
	collect(entry.l, "lo")
	collect(entry.h, "hi")
	collect(entry.a, "q")
	return days
end

-- Auctionator-Tage nach JJJJMMTT: live, sonst aus der eigenen Kopie R.aucCopy[itemID][JJJJMMTT] = "tief,menge"
local function auctionatorByDate(id)
	if not (FB.opt and FB.opt.aucImport ~= false and FB.R) then return nil end
	local result
	local realmData = auctionatorRealm()
	local days = realmData and auctionatorDays(realmData, id)
	if days then
		local epoch = auctionatorEpoch()
		result = {}
		for day, v in pairs(days) do result[dayKey(epoch + day * DAY + 12 * 3600)] = v end
	end
	local copy = FB.R.aucCopy and FB.R.aucCopy[id]
	if copy then
		result = result or {}
		for key, text in pairs(copy) do
			if not result[key] then
				local lo, q = strsplit(",", text)
				lo, q = tonumber(lo), tonumber(q)
				if lo then result[key] = { lo = lo, q = q } end
			end
		end
	end
	return result
end
History.AucByDate = auctionatorByDate

-- Kopie der Auctionator-Tage (32 Tage) anlegen, damit Auctionator abgeschaltet werden kann
local copying
function History:CopyAuctionator(verbose)
	if copying or not FB.R or (FB.opt and FB.opt.aucImport == false) then return end
	local realmData = auctionatorRealm()
	if not realmData then
		if verbose then FB.Print("Auctionator-Daten nicht gefunden (Auctionator nicht aktiv?).") end
		return
	end
	local ids = {}
	for key in pairs(realmData) do
		local id = tonumber(key)
		if id then ids[#ids + 1] = id end
	end
	local R = FB.R
	R.aucCopy = R.aucCopy or {}
	local oldest, today = dayKey(time() - 32 * DAY), dayKey(time())
	local epoch = auctionatorEpoch()
	local nextIndex, itemCount, dayCount = 1, 0, 0
	copying = true
	local function batch()
		local stop = math.min(#ids, nextIndex + 299)
		for k = nextIndex, stop do
			local id = ids[k]
			local days = auctionatorDays(realmData, id)
			if days then
				local target, found = R.aucCopy[id] or {}, false
				for day, v in pairs(days) do
					local key = dayKey(epoch + day * DAY + 12 * 3600)
					local price = v.lo or v.hi
					if key >= oldest and key < today and price and price > 0 then
						target[key] = v.q and string.format("%d,%d", price, v.q) or tostring(math.floor(price))
						found = true
						dayCount = dayCount + 1
					end
				end
				if found then
					R.aucCopy[id] = target
					itemCount = itemCount + 1
				end
			end
		end
		nextIndex = stop + 1
		if nextIndex <= #ids then
			C_Timer.After(0.05, function() FB.Call("Auctionator-Kopie", batch) end)
			return
		end
		for id, target in pairs(R.aucCopy) do
			for key in pairs(target) do
				if key < oldest then target[key] = nil end
			end
			if not next(target) then R.aucCopy[id] = nil end
		end
		R.aucCopyAt = time()
		copying = nil
		FB.Print("Auctionator-Daten gesichert: %d Gegenstände, %d Tage. Auctionator kann jetzt deaktiviert werden.", itemCount, dayCount)
	end
	FB.Call("Auctionator-Kopie", batch)
end
FB:Listen("LOADED", function() C_Timer.After(12, function() History:CopyAuctionator(false) end) end)

-- Für vergangene Tage ohne eigene Daten eine Zeile um 12 Uhr aus Auctionator eintragen (nur Fraktions-AH)
function History:ImportAuctionator(quiet)
	if not (FB.R and FB.opt and FB.opt.aucImport ~= false) then return 0 end
	if not auctionatorRealm() and not FB.R.aucCopy then
		if not quiet then FB.Print("Auctionator-Daten nicht gefunden.") end
		return 0
	end
	local earliest = FB.HourNow() - 32 * 24
	local todayStart = midnightHour(time())
	local added, itemsTouched = 0, 0
	for _, entry in ipairs(FB:Analyse()) do
		local days = auctionatorByDate(entry.itemID)
		if days then
			local rec = itemRecord(entry.itemID, "faction")
			local here = 0
			for key, v in pairs(days) do
				local start = math.floor(time({ year = math.floor(key / 10000), month = math.floor(key / 100) % 100, day = key % 100, hour = 0 }) / 3600)
				local price = v.lo or v.hi
				local ownData = false
				for hour = start, start + 23 do
					if rec.h[hour] then ownData = true break end
				end
				if price and price > 0 and start >= earliest and start < todayStart and not ownData then
					local avg = price
					if v.lo and v.hi then avg = (v.lo + v.hi) / 2 end
					rec.h[start + 12] = encode({ min = v.lo or price, avg = avg, np = 1, q = v.q, nq = v.q and 1 or 0, inn = 0, out = 0, imp = true })
					here = here + 1
				end
			end
			if here > 0 then
				added, itemsTouched = added + here, itemsTouched + 1
				memo.faction[entry.itemID] = nil
			end
		end
	end
	if added > 0 then
		History.dirty = true
		FB.Print("Auctionator-Verlauf übernommen: %d Tage bei %d Gegenständen.", added, itemsTouched)
	end
	return added
end

local function importQuietly() FB.Call("Auctionator-Import", History.ImportAuctionator, History, true) end
FB:Listen("LOADED", function() C_Timer.After(5, importQuietly) end)
local importQueued = false
FB:Listen("LISTS", function()
	if importQueued then return end
	importQueued = true
	C_Timer.After(3, function()
		importQueued = false
		importQuietly()
	end)
end)

---------------------------------------------------------------------------
-- Komplettscan: je Gegenstand letzter Preis/Menge und Tageswerte (30 Tage)
---------------------------------------------------------------------------
local FULL_DAYS = 30
local function fullList(house)
	local R = FB.R
	if not R then return nil end
	if house == "neutral" then
		R.fullNeutral = R.fullNeutral or {}
		return R.fullNeutral
	end
	R.full = R.full or {}
	return R.full
end
History.FullStore = fullList

function History:StoreFull(items, house)
	local list = fullList(house)
	if not list then return 0 end
	local t = time()
	local today = dayKey(t)
	local count = 0
	for id, it in pairs(items) do
		local rec = list[id]
		if not rec then
			rec = { d = {} }
			list[id] = rec
		end
		rec.p, rec.q, rec.t = it.min, it.qty, t
		rec.d[today] = string.format("%d,%d", math.floor(it.min + 0.5), it.qty)
		count = count + 1
	end
	History.fullAt = t
	if History.InvalidateDeals then History:InvalidateDeals() end
	return count
end

function History:FullLast(id, house)
	local list = fullList(house or History.house)
	return list and list[id] or nil
end

-- Neuester bekannter Preis: eigener Scan oder Komplettscan
function History:Price(id, house)
	house = house or History.house
	local p, t, q
	local last = self:Last(id, house)
	if last and last.p then p, t, q = last.p, last.t, last.q end
	local f = self:FullLast(id, house)
	if f and f.p and (not t or (f.t or 0) > t) then p, t, q = f.p, f.t, f.q end
	return p, t, q
end

-- Tagespreise der letzten n Tage (ältester zuerst): eigener Verlauf, sonst Komplettscan, sonst Auctionator
local dailyMemo = {}
function History:Daily(id, days, house)
	house = house or History.house
	local key = id .. ":" .. days .. ":" .. house
	local hit = dailyMemo[key]
	if hit and GetTime() - hit.at < 60 then return hit.p, hit.q end
	local prices, qtys = self:DailyRaw(id, days, house)
	dailyMemo[key] = { at = GetTime(), p = prices, q = qtys }
	return prices, qtys
end

function History:DailyRaw(id, days, house)
	local prices, qtys = {}, {}
	local list = fullList(house)
	local f = list and list[id]
	local auc = (house or History.house) == "faction" and auctionatorByDate(id) or nil
	local nowHour = FB.HourNow()
	local todayStart = nowHour - (tonumber(date("%H")) or 0)
	for i = 1, days do
		local start = todayStart - (days - i) * 24
		local merged = merge(self:Series(id, start, math.min(nowHour, start + 23), house), 1, math.min(nowHour, start + 23) - start + 1)
		local p, q
		if merged then p, q = merged.avg or merged.min, merged.q end
		if not p and f then
			local text = f.d[dayKey((start + 12) * 3600)]
			if text then
				local a, b = strsplit(",", text)
				p, q = tonumber(a), tonumber(b)
			end
		end
		if not p and auc and i < days then
			local v = auc[dayKey((start + 12) * 3600)]
			if v and (v.lo or v.hi) then p, q = v.lo or v.hi, v.q end
		end
		prices[i], qtys[i] = p, q
	end
	return prices, qtys
end

FB:Listen("LOADED", function()
	FB.Call("Komplettscan aufräumen", function()
		local oldestDay = dayKey(time() - FULL_DAYS * DAY)
		local stale = time() - 60 * DAY
		for _, house in ipairs({ "faction", "neutral" }) do
			local list = fullList(house)
			for id, rec in pairs(list or {}) do
				for day in pairs(rec.d) do
					if day < oldestDay then rec.d[day] = nil end
				end
				if (rec.t or 0) < stale then list[id] = nil end
			end
		end
	end)
end)

---------------------------------------------------------------------------
-- Kauf- und Verkaufsgelegenheiten
---------------------------------------------------------------------------
local buyMemo, sellMemo
function History:InvalidateDeals()
	buyMemo, sellMemo = nil, nil
end
FB:Listen("LISTS", function() buyMemo = nil end)

-- Eigener Bestand aller Charaktere (Taschen, Bank, Post; ohne eigene Auktionen)
function History.OwnedCounts()
	local counts = {}
	local R = FB.R
	if not (R and R.inv) then return counts end
	local inv = FB.Inventory
	local hidden = (inv and inv.ShadowKeys and inv.ShadowKeys()) or {}
	for charKey, place in pairs(R.inv) do
		if not hidden[charKey] then
			for _, where in ipairs({ place.bags, place.bankG or place.bank, place.bankM, place.mail }) do
				for id, n in pairs(where or {}) do
					if type(n) == "number" and n > 0 then counts[id] = (counts[id] or 0) + n end
				end
			end
		end
	end
	return counts
end
FB:Listen("LISTS", function() sellMemo = nil end)

-- Ø Tiefstpreis und Ø Menge einer Stundenspanne aus dem eigenen Verlauf (ohne Auctionator-Zeilen)
local function ownAverage(rec, fromHour, toHour)
	local pSum, pN, qSum, qN = 0, 0, 0, 0
	for hour = fromHour, toHour do
		local text = rec.h[hour]
		if text then
			local r = decode(text)
			if not r.imp and r.min and r.min > 0 then
				pSum, pN = pSum + r.min, pN + 1
				if r.q then qSum, qN = qSum + r.q, qN + 1 end
			end
		end
	end
	return pSum, pN, qSum, qN
end

local function fullDay(f, t)
	if not (f and f.d) then return nil end
	local text = f.d[dayKey(t)]
	if not text then return nil end
	local a, b = strsplit(",", text)
	return tonumber(a), tonumber(b)
end

-- Schrott ausfiltern (nur bei „Alle“): unbekannt, grau, Plunder, kaum über Händlerpreis
local qualityOf = (C_Item and C_Item.GetItemQualityByID) or function(i) return (select(3, FB.GetItemInfo(i))) end
local instantInfo = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant

-- n Einträge; mode "7d"/"24h"; scope "list"/"all"; dir "up" = Verkaufsgelegenheiten
function History:Deals(n, mode, scope, dir)
	n = n or 5
	mode = (mode == "24h") and "24h" or "7d"
	scope = (scope == "all") and "all" or "list"
	local selling = dir == "up"
	local house = History.house
	local cached = buyMemo
	if selling then cached = sellMemo end
	if cached and cached.house == house and cached.mode == mode and cached.scope == scope and GetTime() - cached.at < 120 then
		return cached.list, cached.stats
	end

	local stats = { cand = 0, fresh = 0, hist = 0, auc = 0 }
	local found = {}
	local fulls = fullList(house) or {}
	local own = bucketOf(house) or {}
	local nowHour = FB.HourNow()
	local todayStart = nowHour - (tonumber(date("%H")) or 0)

	local candidates, outside = {}, {}
	for _, e in ipairs(FB:Analyse()) do
		if not e.archived then candidates[e.itemID] = true end
	end
	local owned = selling and History.OwnedCounts() or {}
	for id in pairs(owned) do candidates[id] = true end
	if scope == "all" then
		for id in pairs(fulls) do
			if not candidates[id] then
				candidates[id] = true
				outside[id] = true
			end
		end
	end

	local requested = 0
	local freshSince = time() - 6 * 3600
	for id in pairs(candidates) do
		stats.cand = stats.cand + 1
		local price, seenAt, supply = self:Price(id, house)
		local extra = outside[id]
		local junk = false
		if extra then
			local quality = qualityOf and qualityOf(id)
			local vendor = select(11, FB.GetItemInfo(id))
			local classID, subID = select(6, instantInfo(id))
			if quality == nil or vendor == nil then
				if requested < 200 then
					requested = requested + 1
					FB.RequestItem(id)
				end
				junk = true
			elseif quality < 1 or (classID == 15 and subID == 0) or (price and vendor > 0 and price < vendor * 2) then
				junk = true
			end
		end
		if not junk and price and price >= 1000 and seenAt and seenAt >= freshSince and (supply or 0) >= (extra and 1 or 5) then
			stats.fresh = stats.fresh + 1
			local sum, days, qSum, qN = 0, 0, 0, 0
			local f, rec = fulls[id], own[id]
			local needDays = 4
			if mode == "24h" then
				needDays = 1
				local s, c, qs, qc = 0, 0, 0, 0
				if rec then s, c, qs, qc = ownAverage(rec, nowHour - 24, nowHour - 1) end
				if c >= 2 then
					sum, days, qSum, qN = s / c, 1, qs, qc
				else
					local a, b = fullDay(f, (todayStart - 12) * 3600)
					if a then sum, days = a, 1 end
					if b then qSum, qN = b, 1 end
				end
			else
				for back = 1, 7 do
					local start = todayStart - back * 24
					local v, vq
					if rec then
						local s, c, qs, qc = ownAverage(rec, start, start + 23)
						if c > 0 then v = s / c end
						if qc > 0 then vq = qs / qc end
					end
					if not v then v, vq = fullDay(f, (start + 12) * 3600) end
					if v then
						sum, days = sum + v, days + 1
						if vq then qSum, qN = qSum + vq, qN + 1 end
					end
				end
			end
			-- zu wenig eigene Tage: Auctionator-Tage (nur Fraktions-AH)
			local source
			if days < needDays and house == "faction" then
				local auc = auctionatorByDate(id)
				if auc then
					local s, c, qs, qc = 0, 0, 0, 0
					for back = 1, (mode == "24h") and 1 or 7 do
						local v = auc[dayKey(time() - back * DAY)]
						local pv = v and (v.lo or v.hi)
						if pv and pv > 0 then
							s, c = s + pv, c + 1
							if v.q then qs, qc = qs + v.q, qc + 1 end
						end
					end
					if c >= needDays then sum, days, qSum, qN, source = s, c, qs, qc, "auc" end
				end
			end
			local enough
			if extra then
				enough = sum / math.max(1, days) >= 100000
			elseif qN > 0 then
				enough = qSum / qN >= 10
			else
				enough = (supply or 0) >= 10
			end
			if days >= needDays and enough then
				if source then stats.auc = stats.auc + 1 end
				stats.hist = stats.hist + 1
				local ref = sum / days
				local change = (price - ref) / ref * 100
				local row = { itemID = id, p = price, q = supply, ref = ref, drop = change, days = days, t = seenAt, src = source, extra = extra }
				if selling then
					if change >= (extra and 30 or 15) then
						local have = owned[id]
						row.own, row.sell = have, true
						row.proceeds = have and price * have * 0.95 or nil
						found[#found + 1] = row
					end
				elseif change <= (extra and -30 or -10) then
					found[#found + 1] = row
				end
			end
		end
	end
	if selling then
		-- eigener Bestand zuerst, dann der stärkste Anstieg
		table.sort(found, function(a, b)
			local ao, bo = a.own ~= nil, b.own ~= nil
			if ao ~= bo then return ao end
			return a.drop > b.drop
		end)
	else
		table.sort(found, function(a, b) return a.drop < b.drop end)
	end
	for i = #found, n + 1, -1 do found[i] = nil end
	local entry = { house = house, mode = mode, scope = scope, at = GetTime(), list = found, stats = stats }
	if selling then sellMemo = entry else buyMemo = entry end
	return found, stats
end
