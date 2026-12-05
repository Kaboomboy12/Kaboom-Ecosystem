-- Kaboom Capital – Kern: Nachrichten und Ereignisse, Fehlerliste, Zahlen- und Geldtexte,
-- Gegenstands-Hilfen, Analyse-Liste, Tags, Speicherdaten und Chatbefehle.
local addonName = ...

local FB = {}
_G.ScalableLoot = FB

FB.NAME = "Kaboom Capital"
FB.MAX_ANALYSE = 100
FB.TT = {} -- Ziele für die Führung (Bedienung), von den Seiten eingetragen

_G.BINDING_HEADER_SCALABLELOOT = FB.NAME
_G.BINDING_NAME_SCALABLELOOT_WINDOW = "Fenster öffnen / schließen"

local readMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
FB.VERSION = (readMeta and readMeta(addonName, "Version")) or "?"

---------------------------------------------------------------------------
-- Tooltip-Zeilen (Reihenfolge = Reihenfolge im Tooltip und in den Optionen)
-- Spalte 3: standardmäßig an
---------------------------------------------------------------------------
local LINE_TABLE = {
	{ "kurs", "Kurs jetzt" }, { "avg7", "Ø 7 Tage" }, { "avg30", "Ø 30 Tage" },
	{ "range7", "Tief / Hoch 7 Tage" }, { "stock", "Bestand im AH" }, { "stocktrend", "Bestand im AH: nimmt zu / ab (7 Tage)", true }, { "cheap", "Billigste Zeit" },
	{ "age", "Stand der Daten" }, { "wish", "Deine Preiswarnung" }, { "tags", "Tags" },
	{ "ekavg", "Ø Einkauf" }, { "vkavg", "Ø Verkauf" }, { "ekqty", "Insgesamt eingekauft" },
	{ "vkqty", "Insgesamt verkauft" }, { "profit", "Gewinn je Stück" },
	{ "vendor", "Händlerpreis", true }, { "overvendor", "Händler · AH mit Empfehlung", true },
	{ "trend", "Trend 14 Tage (Mini-Graph)", true }, { "inv", "Dein Bestand je Charakter", true },
	{ "worth", "Wert deines Bestands", true }, { "breakeven", "Deine Kosten / Gewinnschwelle", true },
	{ "usedin", "Verwendet in (deine Rezepte)", true },
}
FB.TOOLTIP_LINES = {}
for i, row in ipairs(LINE_TABLE) do
	FB.TOOLTIP_LINES[i] = { key = row[1], label = row[2], def = row[3] }
end

local function lineSwitch(line) return { key = line.key, on = line.def == true } end

function FB.TooltipDefaults()
	local switches = {}
	for i, line in ipairs(FB.TOOLTIP_LINES) do switches[i] = lineSwitch(line) end
	return {
		lines = switches, when = "always", onlyTracked = true, header = true, compact = false,
		coins = true, stack = true, sep = true, labelColor = "gray",
	}
end

-- Grundwerte der Optionen (nil = bleibt leer, wird woanders angelegt)
local OPTION_START = { fontScale = 1.1, style = "classic", dock = true, favSync = true, aucImport = true }

---------------------------------------------------------------------------
-- Fehlerliste: gleiche Fehler werden gezählt statt wiederholt, höchstens 20
---------------------------------------------------------------------------
local MAX_ERRORS = 20
local beforeLoad = {} -- Fehler, bevor die Speicherdaten da sind

local function errorList()
	if FB.db and FB.db.errors then return FB.db.errors end
	return beforeLoad
end

local function catch(err)
	local stack = ""
	if debugstack then stack = debugstack(2, 10, 0) end
	return { msg = tostring(err), stack = stack }
end

function FB.ReportError(info, where)
	if type(info) ~= "table" then info = { msg = tostring(info), stack = "" } end
	where = where or "?"
	local list = errorList()
	local id = where .. "|" .. info.msg
	local stamp = date("%d.%m. %H:%M:%S")
	for _, known in ipairs(list) do
		if known.key == id then
			known.n = known.n + 1
			known.last = stamp
			return
		end
	end
	table.insert(list, 1, {
		key = id, where = where, msg = info.msg, stack = info.stack,
		n = 1, first = stamp, last = stamp, v = FB.VERSION,
	})
	for i = #list, MAX_ERRORS + 1, -1 do list[i] = nil end
	if FB.Print then FB.Print("|cffff6060Fehler in %s:|r %s  |cff9d9d9d(/sloot fehler)|r", where, info.msg) end
	pcall(geterrorhandler(), info.msg)
end

-- fn geschützt aufrufen; ein Fehler landet in der Liste. Gibt true zurück, wenn alles lief.
function FB.Call(where, fn, ...)
	local count, args = select("#", ...), { ... }
	local ok, info = xpcall(function() return fn(unpack(args, 1, count)) end, catch)
	if not ok then FB.ReportError(info, where) end
	return ok
end

-- Geschützte OnUpdate-Funktion; where darf auch eine Funktion sein, die den Ort liefert
function FB.SafeUpdate(where, fn)
	local frame, elapsed
	local function run() return fn(frame, elapsed) end
	return function(self, dt)
		frame, elapsed = self, dt
		local ok, info = xpcall(run, catch)
		if ok then return end
		if type(where) == "function" then FB.ReportError(info, where()) else FB.ReportError(info, where) end
	end
end

local function printStack(stack)
	local count = 0
	for line in tostring(stack or ""):gmatch("[^\n]+") do
		if count >= 3 then return end
		if line:find("KaboomCapital", 1, true) then
			local short = line:gsub("Interface\\AddOns\\", "")
			DEFAULT_CHAT_FRAME:AddMessage("    |cff9d9d9d" .. short .. "|r")
			count = count + 1
		end
	end
end

function FB.PrintErrors()
	local list = errorList()
	if #list == 0 then return FB.Print("Keine Fehler aufgezeichnet.") end
	FB.Print("%d verschiedene Fehler (neueste zuerst):", #list)
	for i = 1, math.min(#list, 8) do
		local e = list[i]
		FB.Print("|cffff6060%dx|r %s: %s |cff9d9d9d(%s bis %s, v%s)|r", e.n, e.where, e.msg, e.first, e.last, e.v or "?")
		printStack(e.stack)
	end
end

---------------------------------------------------------------------------
-- Spielereignisse (FB:On) und interne Nachrichten (FB:Listen / FB:Fire)
---------------------------------------------------------------------------
local listener = CreateFrame("Frame")
local byEvent = {}

function FB:On(event, fn)
	local list = byEvent[event]
	if not list then
		if not pcall(listener.RegisterEvent, listener, event) then return false end
		list = {}
		byEvent[event] = list
	end
	list[#list + 1] = fn
	return true
end

listener:SetScript("OnEvent", function(_, event, ...)
	local list = byEvent[event]
	if not list then return end
	for i = 1, #list do FB.Call(event, list[i], ...) end
end)

local byMessage = {}
function FB:Listen(msg, fn)
	local list = byMessage[msg] or {}
	byMessage[msg] = list
	list[#list + 1] = fn
end

function FB:Fire(msg, ...)
	local list = byMessage[msg]
	if not list then return end
	local where = "Nachricht " .. msg
	for i = 1, #list do FB.Call(where, list[i], ...) end
end

function FB.Print(fmt, ...)
	local text = fmt
	if select("#", ...) > 0 then text = fmt:format(...) end
	DEFAULT_CHAT_FRAME:AddMessage("|cfff0c040Kaboom Capital|r: " .. text)
end

---------------------------------------------------------------------------
-- Zahlen und Geld
---------------------------------------------------------------------------
local COPPER_PER_GOLD, COPPER_PER_SILVER = 10000, 100

local function toCopper(v) return math.floor(tonumber(v) or 0) end

function FB.SplitMoney(copper)
	copper = toCopper(copper)
	local gold = math.floor(copper / COPPER_PER_GOLD)
	local silver = math.floor((copper % COPPER_PER_GOLD) / COPPER_PER_SILVER)
	return gold, silver, copper % COPPER_PER_SILVER
end

function FB.JoinMoney(g, s, c)
	return (tonumber(g) or 0) * COPPER_PER_GOLD + (tonumber(s) or 0) * COPPER_PER_SILVER + (tonumber(c) or 0)
end

function FB.Num(n)
	n = math.floor((tonumber(n) or 0) + 0.5)
	local sign = ""
	if n < 0 then sign, n = "-", -n end
	if BreakUpLargeNumbers then return sign .. BreakUpLargeNumbers(n) end
	return sign .. tostring(n)
end

-- Geld als Text: Gold, Silber, Kupfer; leere Stellen fallen weg, 0 wird „0k“
local function moneyText(copper, goldMark, silverMark, copperMark)
	copper = toCopper(copper)
	local sign = ""
	if copper < 0 then sign, copper = "-", -copper end
	local g, s, c = FB.SplitMoney(copper)
	local parts = {}
	if g > 0 then parts[#parts + 1] = FB.Num(g) .. goldMark end
	if s > 0 then parts[#parts + 1] = s .. silverMark end
	if c > 0 or not parts[1] then parts[#parts + 1] = c .. copperMark end
	return sign .. table.concat(parts, " ")
end

function FB.MoneyPlain(copper) return moneyText(copper, "g", "s", "k") end
function FB.MoneyColored(copper) return moneyText(copper, "|cffffd100g|r", "|cffc7c7cfs|r", "|cffeda55fk|r") end

-- Mit Münzbildchen, wenn das Spiel das kann
function FB.Money(copper)
	copper = toCopper(copper)
	local coins = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
	if coins then
		local ok, text = pcall(coins, copper)
		if ok and text then return text end
	end
	return FB.MoneyPlain(copper)
end

-- Prozent mit Vorzeichen und Komma: „+12,3 %“, kleine Werte „±0,0 %“
function FB.Pct(p)
	if not p then return "" end
	local sign = "±"
	if p > 0.05 then sign = "+" elseif p < -0.05 then sign = "-" end
	local digits = string.format("%.1f", math.abs(p)):gsub("%.", ",")
	return sign .. digits .. " %"
end

---------------------------------------------------------------------------
-- Zeit
---------------------------------------------------------------------------
FB.DAYS = { "Mo", "Di", "Mi", "Do", "Fr", "Sa", "So" }

function FB.HourNow() return math.floor(time() / 3600) end
function FB.HourOfDay(hour) return tonumber(date("%H", hour * 3600)) end
-- 1 = Montag … 7 = Sonntag
function FB.Weekday(hour)
	local day = tonumber(date("%w", hour * 3600))
	if day == 0 then return 7 end
	return day
end

function FB.HourRange(from, len)
	local to = from + len
	local endText = (to == 24) and "24" or string.format("%02d", to % 24)
	return string.format("%02d", from % 24) .. "-" .. endText .. " Uhr"
end

function FB.Ago(sec)
	sec = math.max(sec or 0, 0)
	local function r(x) return math.floor(x + 0.5) end
	if sec < 90 then return "gerade eben"
	elseif sec < 3600 then return string.format("vor %d Min.", r(sec / 60))
	elseif sec < 2 * 86400 then return string.format("vor %d Std.", r(sec / 3600)) end
	return string.format("vor %d Tagen", r(sec / 86400))
end

---------------------------------------------------------------------------
-- Gegenstände
---------------------------------------------------------------------------
local itemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local itemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
FB.GetItemInfo = itemInfo

function FB.ItemName(id)
	if not id then return nil end
	local byID = C_Item and C_Item.GetItemNameByID
	local name = byID and byID(id)
	if name then return name end
	return (itemInfo(id))
end

function FB.ItemIcon(id)
	if not id then return nil end
	if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
	if GetItemIcon then return GetItemIcon(id) end
	local _, _, _, _, icon = itemInfoInstant(id)
	return icon
end

function FB.MaxStack(id)
	local byID = C_Item and C_Item.GetItemMaxStackSizeByID
	local n = byID and byID(id)
	if n then return n end
	local _, _, _, _, _, _, _, stack = itemInfo(id)
	return stack
end

function FB.RequestItem(id)
	if not id then return end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- Vergleichbarer Name: klein, ohne Rand; große Umlaute von Hand (strlower kennt sie nicht)
local UMLAUT_LOWER = { ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü" }
function FB.NormName(text)
	local s = strlower(strtrim(text or ""))
	for big, small in pairs(UMLAUT_LOWER) do s = s:gsub(big, small) end
	return s
end

-- Text → itemID, Name. Versteht Links, reine Zahlen und Namen, die das Spiel kennt.
function FB.ParseItem(text)
	text = strtrim(text or "")
	if text == "" then return nil end
	local id = tonumber(text:match("item:(%d+)") or text:match("^%d+$"))
	if id then return id, FB.ItemName(id) or text:match("%[(.-)%]") end
	local name, link = itemInfo(text)
	local linked = link and tonumber(link:match("item:(%d+)"))
	if linked then return linked, name end
	return nil, text
end

local slotsIn = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
local linkIn = (C_Container and C_Container.GetContainerItemLink) or _G.GetContainerItemLink

-- In den eigenen Taschen nach einem Namen suchen → itemID, Name
function FB.FindInBagsByName(text)
	local wanted = FB.NormName(text)
	if wanted == "" or not linkIn then return nil end
	local bags = (_G.NUM_BAG_SLOTS or 4) + (_G.NUM_REAGENTBAG_SLOTS or 0)
	for bag = 0, bags do
		for slot = 1, slotsIn(bag) or 0 do
			local link = linkIn(bag, slot)
			local name = link and link:match("%[(.-)%]")
			if name and FB.NormName(name) == wanted then return tonumber(link:match("item:(%d+)")), name end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Analyse-Liste (je Realm/Fraktion)
---------------------------------------------------------------------------
function FB:Analyse()
	if self.R and self.R.analyse then return self.R.analyse end
	return {}
end

function FB:FindAnalyse(id)
	local list = self:Analyse()
	for i = 1, #list do
		if list[i].itemID == id then return list[i], i end
	end
	return nil
end

-- itemIDs der aktiven (nicht archivierten) Einträge; zweiter Wert: Menge als Tabelle
function FB:TrackedIDs()
	local ids, set = {}, {}
	for _, e in ipairs(self:Analyse()) do
		local id = e.itemID
		if id and not e.archived and not set[id] then
			set[id] = true
			ids[#ids + 1] = id
		end
	end
	return ids, set
end

function FB:AddAnalyse(id, name)
	if not id then return nil, "Kein Gegenstand." end
	local existing = self:FindAnalyse(id)
	if existing then return existing end
	local list = self:Analyse()
	if #list >= FB.MAX_ANALYSE then return nil, "Die Liste ist voll (" .. FB.MAX_ANALYSE .. ")." end
	local entry = { itemID = id, name = name or FB.ItemName(id), tags = {} }
	table.insert(list, entry)
	FB.RequestItem(id)
	self:Fire("LISTS")
	return entry
end

function FB:RemoveAnalyse(id)
	local _, pos = self:FindAnalyse(id)
	if pos then table.remove(self:Analyse(), pos) end
	self:Fire("LISTS")
end

function FB:SetArchived(id, on)
	local entry = self:FindAnalyse(id)
	if not entry then return end
	if on then entry.archived = true else entry.archived = nil end
	self:Fire("LISTS")
end

function FB:ArchivedCount()
	local count = 0
	for _, e in ipairs(self:Analyse()) do
		if e.archived then count = count + 1 end
	end
	return count
end

---------------------------------------------------------------------------
-- Tags (account-weit), Farben reihum aus der Palette
---------------------------------------------------------------------------
FB.PALETTE = {
	{ 0.25, 0.81, 0.44 }, { 0.94, 0.75, 0.25 }, { 1, 0.48, 0.35 }, { 0.35, 0.64, 1 },
	{ 0.71, 0.55, 1 }, { 0.88, 0.48, 0.85 }, { 0.31, 0.82, 0.77 }, { 0.79, 0.64, 0.48 },
}
local PALETTE = FB.PALETTE

local function copyColor(c) return { c[1], c[2], c[3] } end

function FB:Tags()
	if self.db and self.db.tags then return self.db.tags end
	return {}
end

function FB:TagByID(id)
	for _, tag in ipairs(self:Tags()) do
		if tag.id == id then return tag end
	end
	return nil
end

function FB.TagColorCode(tag)
	local c = (tag and tag.color) or { 1, 1, 1 }
	local function byte(x) return math.floor(x * 255) end
	return string.format("|cff%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3]))
end

function FB:TagText(entry, sep)
	local marks = entry and entry.tags
	if not marks then return "" end
	local parts = {}
	for _, tag in ipairs(self:Tags()) do
		if marks[tag.id] then parts[#parts + 1] = FB.TagColorCode(tag) .. tag.name .. "|r" end
	end
	return table.concat(parts, sep or "  ")
end

function FB:AddTag(name, colorIndex)
	name = strtrim(name or "")
	if name == "" then return nil, "Name fehlt." end
	local wanted = FB.NormName(name)
	for _, tag in ipairs(self:Tags()) do
		if FB.NormName(tag.name) == wanted then return nil, "Den Tag gibt es schon." end
	end
	local db = self.db
	db.nextTag = (db.nextTag or 0) + 1
	local color = PALETTE[colorIndex or (#db.tags % #PALETTE + 1)]
	local tag = { id = db.nextTag, name = name, color = copyColor(color) }
	table.insert(db.tags, tag)
	self:Fire("LISTS")
	return tag
end

function FB:RenameTag(id, name)
	local tag = self:TagByID(id)
	name = strtrim(name or "")
	if tag and name ~= "" then
		tag.name = name
		self:Fire("LISTS")
	end
end

-- Nächste Farbe der Palette (nach der, die der Tag gerade hat)
function FB:RecolorTag(id)
	local tag = self:TagByID(id)
	if not tag then return end
	local current = 1
	for i = 1, #PALETTE do
		local p, c = PALETTE[i], tag.color
		local same = true
		for k = 1, 3 do
			if math.abs(p[k] - c[k]) >= 0.01 then same = false end
		end
		if same then current = i end
	end
	tag.color = copyColor(PALETTE[current % #PALETTE + 1])
	self:Fire("LISTS")
end

function FB:DeleteTag(id)
	local tags = self.db.tags
	for i = #tags, 1, -1 do
		if tags[i].id == id then table.remove(tags, i) end
	end
	for _, realm in pairs(self.db.realms) do
		for _, e in ipairs(realm.analyse or {}) do
			if e.tags then e.tags[id] = nil end
		end
	end
	self:Fire("LISTS")
end

function FB:TagCount(id)
	local count = 0
	for _, e in ipairs(self:Analyse()) do
		if e.tags and e.tags[id] then count = count + 1 end
	end
	return count
end

---------------------------------------------------------------------------
-- Charaktername
-- WoW Forever: Charaktere haben Vor- und Nachnamen. UnitName liefert evtl. nur den Vornamen,
-- deshalb werden mehrere Quellen gefragt und der längste Name genommen, der mit dem Vornamen beginnt.
---------------------------------------------------------------------------
local NAME_SOURCES = {
	{ "UnitName", function() return UnitName end, "player" },
	{ "UnitNameUnmodified", function() return _G.UnitNameUnmodified end, "player" },
	{ "UnitFullName", function() return _G.UnitFullName end, "player" },
	{ "GetUnitName", function() return _G.GetUnitName end, "player", false },
	{ "C_PlayerInfo.GetName", function() return C_PlayerInfo and C_PlayerInfo.GetName end, "player" },
	{ "C_PlayerInfo.GetFullName", function() return C_PlayerInfo and C_PlayerInfo.GetFullName end, "player" },
	{ "C_PlayerInfo.GetSurname", function() return C_PlayerInfo and C_PlayerInfo.GetSurname end, "player" },
	{ "UnitPVPName", function() return _G.UnitPVPName end, "player" },
}

local function nameCandidates()
	local found = {}
	for _, src in ipairs(NAME_SOURCES) do
		local fn = src[2]()
		if type(fn) == "function" then
			local ok, value = pcall(fn, src[3], src[4])
			if ok and type(value) == "string" and value ~= "" then found[#found + 1] = { src[1], value } end
		end
	end
	return found
end
FB.NameCandidates = nameCandidates

local knownName
function FB.FullName()
	if knownName then return knownName end
	local first = UnitName("player")
	if not first or first == "" then return nil end
	local best = first
	for _, cand in ipairs(nameCandidates()) do
		local source, value = cand[1], cand[2]
		-- der Nachname allein bekommt den Vornamen vorangestellt
		if source == "C_PlayerInfo.GetSurname" and not value:find(first, 1, true) then value = first .. " " .. value end
		local usable = source ~= "UnitPVPName" and value:sub(1, #first) == first and not value:find(" %- ")
		if usable and #value > #best then best = value end
	end
	best = best:gsub("%c", " ")
	best = strtrim((best:gsub("%s+", " ")))
	if first ~= UNKNOWNOBJECT then knownName = best end
	return best
end

function FB.CharKey()
	return (FB.FullName() or UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
end

local function currentRealmKey()
	return (GetRealmName() or "?") .. " - " .. (UnitFactionGroup("player") or "?")
end

-- Daten, die noch unter „Vorname - Realm“ liegen, auf den vollen Namen umziehen
local function moveToFullName(R)
	local realm = GetRealmName() or "?"
	local oldKey = (UnitName("player") or "?") .. " - " .. realm
	local newKey = FB.CharKey()
	if oldKey == newKey then return end
	local function relocate(t)
		if type(t) ~= "table" or t[oldKey] == nil or t[newKey] ~= nil then return end
		t[newKey], t[oldKey] = t[oldKey], nil
	end
	relocate(R.inv)
	relocate(R.chars)
	if FB.opt and FB.opt.trades then relocate(FB.opt.trades.exclude) end
	R.keyMoved = R.keyMoved or {}
	if R.keyMoved[oldKey] then return end
	R.keyMoved[oldKey] = newKey
	for _, t in ipairs(R.trades or {}) do
		if t.c == oldKey then t.c = newKey end
	end
end

---------------------------------------------------------------------------
-- Speicherdaten anlegen und auffrischen
---------------------------------------------------------------------------
-- Tooltip-Zeilen an die aktuelle Liste anpassen: Unbekanntes weg, Neues hinten an
local function refreshTooltipLines(tip)
	local valid = {}
	for _, line in ipairs(FB.TOOLTIP_LINES) do valid[line.key] = true end
	local present = {}
	local lines = tip.lines
	for i = #lines, 1, -1 do
		local key = lines[i].key
		if valid[key] then present[key] = true else table.remove(lines, i) end
	end
	-- Neue Zeile hinter ihren Vorgänger aus der Liste setzen (sonst ans Ende), seit 1.8.0
	for i, line in ipairs(FB.TOOLTIP_LINES) do
		if not present[line.key] then
			local at = #lines + 1
			local prev = FB.TOOLTIP_LINES[i - 1]
			if prev then
				for k, l in ipairs(lines) do if l.key == prev.key then at = k + 1 break end end
			end
			table.insert(lines, at, lineSwitch(line))
			present[line.key] = true
		end
	end
	-- Umstellung 2: Tooltip für alle Gegenstände, Kurs/Bestand/Stand immer an
	if tip.v2 then return end
	tip.v2 = true
	tip.onlyTracked = false
	for _, l in ipairs(lines) do
		if l.key == "kurs" or l.key == "stock" or l.key == "age" then l.on = true end
	end
end

---------------------------------------------------------------------------
-- Gemeinsame Daten (seit 1.12.0): Ist KaboomKit da, liegen die Daten je Realm (Verlauf, Komplettscan,
-- Liste, Geschäfte …) in KaboomCapitalData, dem Speicher von KaboomKit. Kaboom Capital und Capital Lite
-- nutzen so dieselben Daten (nie gleichzeitig, Lite bleibt bei aktivem Capital aus) und nichts liegt doppelt.
-- Sicherheit beim Umzug: die eigenen Daten bleiben eine Sitzung lang als realmsBackup stehen und werden erst
-- gelöscht, wenn sie beim nächsten Start nachweislich aus dem Kit-Speicher zurückkamen.
-- Ohne KaboomKit bleibt alles wie früher in der eigenen Datei.
---------------------------------------------------------------------------
local SHARED_ITEMS = { hist = true, histNeutral = true, full = true, fullNeutral = true }
local function count(t)
	local n = 0
	if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
	return n
end
-- a bekommt alles aus b, was a noch fehlt (bei Preisen je Gegenstand)
local function fillRealm(a, b)
	for k, v in pairs(b) do
		local cur = a[k]
		if cur == nil then
			a[k] = v
		elseif SHARED_ITEMS[k] and type(cur) == "table" and type(v) == "table" then
			for id, rec in pairs(v) do if cur[id] == nil then cur[id] = rec end end
		elseif type(cur) == "number" and type(v) == "number" and type(k) == "string" and k:find("At$") then
			a[k] = math.max(cur, v)
		elseif type(cur) == "table" and type(v) == "table" and next(cur) == nil then
			a[k] = v
		end
	end
	return a
end
local function mergeInto(sharedRealms, own)
	for key, R in pairs(own or {}) do
		local S = sharedRealms[key]
		if type(R) == "table" and S ~= R then
			if type(S) ~= "table" then
				sharedRealms[key] = R
			elseif count(R.hist) + count(R.full) > count(S.hist) + count(S.full) then
				sharedRealms[key] = fillRealm(R, S) -- die größere Sammlung bleibt die Grundlage
			else
				fillRealm(S, R)
			end
		end
	end
end
local function kitStoresData()
	if type(_G.KaboomKit) ~= "table" then return false end
	-- Kit ab 0.23.1 sagt es selbst; das Spiel liefert "SavedVariables" aus der .toc nicht (blieb deshalb in 1.12.0 aus)
	if _G.KaboomKit.CAPITAL_DATA == true then return true end
	local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
	local sv = meta and meta("KaboomKit", "SavedVariables")
	return type(sv) == "string" and sv:find("KaboomCapitalData", 1, true) ~= nil
end
function FB.ShareRealms(db)
	local own = rawget(db, "realms")
	if not kitStoresData() then
		if db.sharedRealms and count(own) == 0 then
			if type(db.realmsBackup) == "table" then own = db.realmsBackup else FB.sharedMissing = true end
		end
		db.realms = own or {}
		return
	end
	local shared = _G.KaboomCapitalData
	if type(shared) ~= "table" then
		shared = {}
		_G.KaboomCapitalData = shared
	end
	shared.realms = type(shared.realms) == "table" and shared.realms or {}
	local fromKit = next(shared.realms) ~= nil -- kam aus der Kit-Datei: die Ablage dort klappt
	mergeInto(shared.realms, own)
	if db.sharedRealms and fromKit then
		db.realmsBackup = nil -- Umzug bestätigt: nichts mehr doppelt
	else
		if type(db.realmsBackup) == "table" then mergeInto(shared.realms, db.realmsBackup) end
		if count(own) > 0 then db.realmsBackup = own end
	end
	db.sharedRealms = true
	rawset(db, "realms", nil)
	-- db.realms zeigt auf die gemeinsamen Daten, wird aber nicht in der eigenen Datei gespeichert
	setmetatable(db, { __index = { realms = shared.realms } })
end

local function setUpDatabase()
	ScalableLootDB = ScalableLootDB or {}
	local db = ScalableLootDB
	db.version = 1
	db.disabled, db.inst = nil, nil -- Reste aus alten Versionen
	local opt = db.opt or {}
	db.opt = opt
	for key, value in pairs(OPTION_START) do
		if opt[key] == nil then opt[key] = value end
	end
	opt.tooltip = opt.tooltip or FB.TooltipDefaults()
	refreshTooltipLines(opt.tooltip)
	opt.trades = opt.trades or { mode = "merge", exclude = {} }
	opt.trades.exclude = opt.trades.exclude or {}
	db.tags = db.tags or {}
	db.realms = rawget(db, "realms") or {}
	FB.ShareRealms(db)
	db.errors = db.errors or {}
	-- Fehler aus der Ladezeit vorn einreihen (Reihenfolge bleibt)
	for i = #beforeLoad, 1, -1 do table.insert(db.errors, 1, beforeLoad[i]) end
	FB.db, FB.opt = db, opt
	-- Seit 1.60.1-13 heißt der Ordner KaboomCapital: ohne umbenannte Speicherdatei startet es leer
	FB.freshDB = next(db.realms) == nil
end

FB:On("ADDON_LOADED", function(name)
	if name == addonName then setUpDatabase() end
end)

-- einmalig (1.60.1-09): "Hammer des Nordwinds" kam durch einen Klick in "Alle" ungewollt in die Liste
local function dropUnwantedHammer(R)
	if R.cleanNordwind then return end
	R.cleanNordwind = true
	for i = #R.analyse, 1, -1 do
		local e = R.analyse[i]
		local plain = FB.NormName(e.name or FB.ItemName(e.itemID) or "")
		local untouched = not e.wish and not (e.tags and next(e.tags))
		if plain == "hammer des nordwinds" and untouched then
			table.remove(R.analyse, i)
			FB.Print("\"Hammer des Nordwinds\" von der Liste entfernt (war ungewollt hinzugekommen).")
		end
	end
end

FB:On("PLAYER_LOGIN", function()
	local db = FB.db
	if not db then return end
	local key = currentRealmKey()
	local R = db.realms[key] or {}
	db.realms[key] = R
	for _, field in ipairs({ "analyse", "hist", "trades", "chars", "seenMail" }) do
		R[field] = R[field] or {}
	end
	FB.Call("Namen", moveToFullName, R)
	R.chars[FB.CharKey()] = true
	FB.R, FB.realmKey = R, key
	dropUnwantedHammer(R)
	for _, e in ipairs(R.analyse) do FB.RequestItem(e.itemID) end
	FB:Fire("LOADED")
	if FB.sharedMissing then
		FB.Print("|cffff6060Die AH-Daten liegen bei Kaboom Kit, das gerade nicht geladen ist.|r Bitte Kaboom Kit einschalten und neu laden, sonst fehlen Verlauf und Preise.")
	end
	FB.Print("Version %s geladen. Fenster: /sloot", tostring(FB.VERSION))
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
	if loaded and loaded("ScalableLoot") then
		FB.Print("|cffff6060Der alte Ordner \"ScalableLoot\" ist noch im AddOns-Ordner.|r Bitte WoW beenden und den Ordner ScalableLoot löschen, sonst stören sich beide.")
	end
	if FB.freshDB then
		FB.Print("|cffffd100Keine alten Daten gefunden.|r Falls du ScalableLoot vorher benutzt hast: WoW beenden, im Ordner WTF\\Account\\<Konto>\\SavedVariables die Datei ScalableLoot.lua in KaboomCapital.lua umbenennen, WoW starten.")
	end
end)

---------------------------------------------------------------------------
-- Chatbefehle
---------------------------------------------------------------------------
local function auctionatorCommand()
	local priceDB = _G.AUCTIONATOR_PRICE_DATABASE
	if type(priceDB) ~= "table" then
		return FB.Print("Auctionator-Datenbank nicht gefunden (Auctionator nicht geladen?).")
	end
	local names = {}
	for k in pairs(priceDB) do names[#names + 1] = tostring(k) end
	FB.Print("Auctionator-Bereiche: %s", table.concat(names, ", "))
	if FB.History:ImportAuctionator(false) == 0 then FB.Print("Keine neuen Tage übernommen.") end
	FB.History:CopyAuctionator(true)
end

local function openOptionsPage(page)
	if not FB.ShowWindow then return end
	FB:ShowWindow("Optionen")
	if FB.OptionsUI then FB.OptionsUI:Select(page) end
end

-- Befehle, die erst nach dem Einloggen gehen (brauchen Realm-Daten)
local COMMANDS = {
	auctionator = auctionatorCommand,
	mastercraft = function() FB.Trades:ImportMastercraft(true) end,
	name = function()
		FB.Print("Erkannter Name: %s", tostring(FB.FullName()))
		for _, cand in ipairs(nameCandidates()) do FB.Print("  %s = %s", cand[1], cand[2]) end
	end,
	bericht = function() openOptionsPage("Fehlerbericht") end,
	hilfe = function() openOptionsPage("Bedienung") end,
	bedienung = function() openOptionsPage("Bedienung") end,
	help = function()
		FB.Print("/sloot - Fenster · /sloot bericht - Fehlerbericht · /sloot hilfe - Bedienung · /sloot fehler")
	end,
}

SLASH_SCALABLELOOT1 = "/sloot"
SLASH_SCALABLELOOT2 = "/scalableloot"
SlashCmdList.SCALABLELOOT = function(input)
	local cmd = strlower(strtrim(input or ""))
	if cmd == "fehler" or cmd == "errors" then return FB.PrintErrors() end
	if cmd == "fehler leer" then
		if FB.db then wipe(FB.db.errors) end
		wipe(beforeLoad)
		return FB.Print("Fehlerliste geleert.")
	end
	if not FB.R then return end
	if COMMANDS[cmd] then return COMMANDS[cmd]() end
	if cmd:sub(1, 7) == "bestand" then
		local query = strtrim(cmd:sub(8))
		if query == "" then return FB.Print("/sloot bestand <Name oder Item-ID>") end
		return FB.Inventory:Diagnose(query)
	end
	if FB.ToggleWindow then FB:ToggleWindow() end
end
