-- Kaboom Greed/Need Observer: beobachtet das Würfeln um Gruppenbeute (nur lesen, nichts wird gesendet).
-- Quelle: START_LOOT_ROLL (neue Beute) und die Loot-Meldungen im Chat (CHAT_MSG_LOOT), deren Muster aus den
-- Texten des Spiels gebaut werden (LOOT_ROLL_NEED usw.), damit es in jeder Sprache passt.
local Kit = KaboomKit
local ADDON = ...
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 1 then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local R = Kit.NewAddon(ADDON, {
	title = "Kaboom Greed/Need Observer",
	desc = "Wer hat Bedarf, Gier oder Passen gewählt, was wurde gewürfelt, wer fehlt noch. Öffnet sich ab grüner Beute.",
	icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
	open = function() KaboomRolls:Toggle() end,
})
_G.KaboomRolls = R

local KEEP = 30 -- so viele Würfelrunden bleiben gespeichert
local OPT_DEFAULTS = {
	minQuality = 2, -- ab dieser Qualität öffnen (2 = grün)
	button = true,  -- Knopf an der Minikarte
	alpha = 1,      -- Deckkraft des Fensters (0,4–1), seit 0.6.0
	fade = 120,     -- Sekunden nach der letzten fertigen Runde, dann blendet das Fenster aus (0 = nie), seit 0.6.0
	scale = 0.9,    -- Größe des ganzen Fensters (0,7–1,1), seit 0.7.0
}

R.CHOICES = {
	need = { text = "Bedarf", color = "ffff6040", order = 1 },
	greed = { text = "Gier", color = "ff40d040", order = 2 },
	tmog = { text = "Transmog", color = "ffff80ff", order = 3 },
	de = { text = "Entzaubern", color = "ffb070ff", order = 4 },
	pass = { text = "Passen", color = "ff9d9d9d", order = 5 },
}

---------------------------------------------------------------------------
-- Muster aus den Spieltexten bauen (auch mit %1$s-Reihenfolge)
---------------------------------------------------------------------------
local function esc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local function build(fmt, order)
	if type(fmt) ~= "string" or fmt == "" then return nil end
	local out, fields, pos, seq = {}, {}, 1, 0
	while true do
		local s, e, n, kind = fmt:find("%%(%d*)%$?([sd])", pos)
		if not s then break end
		out[#out + 1] = esc(fmt:sub(pos, s - 1))
		seq = seq + 1
		fields[#fields + 1] = order[tonumber(n) or seq]
		out[#out + 1] = kind == "d" and "(%d+)" or "(.-)"
		pos = e + 1
	end
	out[#out + 1] = esc(fmt:sub(pos))
	return { pat = "^" .. table.concat(out) .. "$", fields = fields }
end

local PATTERNS -- Reihenfolge wichtig: eigene ("Ihr ...") vor allgemeinen
local function patterns()
	if PATTERNS then return PATTERNS end
	PATTERNS = {}
	local function add(key, order, kind, choice)
		local p = build(_G[key], order)
		if p then
			p.kind, p.choice, p.key = kind, choice, key
			PATTERNS[#PATTERNS + 1] = p
		end
	end
	add("LOOT_ROLL_YOU_WON", { "item" }, "won")
	add("LOOT_ROLL_NEED_SELF", { "item" }, "choice", "need")
	add("LOOT_ROLL_GREED_SELF", { "item" }, "choice", "greed")
	add("LOOT_ROLL_DISENCHANT_SELF", { "item" }, "choice", "de")
	add("LOOT_ROLL_PASSED_SELF", { "item" }, "choice", "pass")
	add("LOOT_ROLL_PASSED_SELF_AUTO", { "item" }, "choice", "pass")
	add("LOOT_ROLL_ALL_PASSED", { "item" }, "allpass")
	add("LOOT_ROLL_ROLLED_NEED", { "roll", "item", "player" }, "roll", "need")
	add("LOOT_ROLL_ROLLED_GREED", { "roll", "item", "player" }, "roll", "greed")
	add("LOOT_ROLL_ROLLED_DE", { "roll", "item", "player" }, "roll", "de")
	add("LOOT_ROLL_NEED", { "player", "item" }, "choice", "need")
	add("LOOT_ROLL_GREED", { "player", "item" }, "choice", "greed")
	add("LOOT_ROLL_DISENCHANT", { "player", "item" }, "choice", "de")
	add("LOOT_ROLL_PASSED_AUTO", { "player", "item" }, "choice", "pass")
	add("LOOT_ROLL_PASSED_AUTO_FEMALE", { "player", "item" }, "choice", "pass")
	add("LOOT_ROLL_PASSED", { "player", "item" }, "choice", "pass")
	add("LOOT_ROLL_WON", { "player", "item" }, "won")
	return PATTERNS
end
R.BuildPattern = build -- für Tests

---------------------------------------------------------------------------
-- Namen
---------------------------------------------------------------------------
local function clean(name)
	name = tostring(name or "")
	name = name:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%[%]]", "")
	return strtrim(name)
end
local function norm(name) return strlower((clean(name):gsub("%-.*$", ""))) end
local function first(name) return (norm(name):match("^(%S+)")) end

local function selfName() return clean(UnitName("player")) end

-- Gruppenmitglieder: { name, class }
local function members()
	local out = {}
	local function add(unit)
		if UnitExists(unit) then
			local n = GetUnitName and GetUnitName(unit, true) or UnitName(unit)
			local _, class = UnitClass(unit)
			if n then out[#out + 1] = { name = clean(n), class = class } end
		end
	end
	if IsInRaid and IsInRaid() then
		for i = 1, 40 do add("raid" .. i) end
	else
		add("player")
		for i = 1, 4 do add("party" .. i) end
	end
	return out
end

-- Den Namen aus dem Chat einem Eintrag der Runde zuordnen
local function findEntry(drop, name)
	local n, f = norm(name), first(name)
	for _, e in ipairs(drop.list) do
		if norm(e.name) == n then return e end
	end
	for _, e in ipairs(drop.list) do
		if first(e.name) == f then return e end
	end
	local e = { name = clean(name) }
	drop.list[#drop.list + 1] = e
	return e
end

---------------------------------------------------------------------------
-- Würfelrunden
-- drop = { rollID, link, itemID, icon, quality, name, count, at, ends, done, list = { { name, class, choice, roll, won } } }
---------------------------------------------------------------------------
function R:Drops() return self.db.drops end

local function itemIDOf(link) return link and tonumber(link:match("item:(%d+)")) end
-- Name eines Gegenstands aus Link oder "[Name]"
local function itemNameOf(item)
	item = tostring(item or "")
	return strlower(strtrim(item:match("%[(.-)%]") or clean(item)))
end
local function sameItem(d, item)
	local id = itemIDOf(item)
	if id and d.itemID then return d.itemID == id end
	local n = itemNameOf(item)
	return n ~= "" and (itemNameOf(d.link) == n or strlower(d.name or "") == n)
end

-- jüngste noch offene Runde mit diesem Gegenstand (bei gleichen Gegenständen die, in der der Spieler noch fehlt)
local function dropFor(item, who, need)
	if not item then return nil end
	local fallback
	for _, d in ipairs(R.db.drops) do
		if not d.done and not d.test and sameItem(d, item) then
			if not who then return d end
			local e
			local n = norm(who)
			for _, x in ipairs(d.list) do if norm(x.name) == n then e = x break end end
			if not e or not e[need] then return d end
			fallback = fallback or d
		end
	end
	if fallback then return fallback end
	-- schon beendet? dann die jüngste mit diesem Gegenstand (spät eintreffende Meldungen)
	for _, d in ipairs(R.db.drops) do if not d.test and sameItem(d, item) then return d end end
end

function R:StartRoll(rollID, rollTime)
	if not (rollID and GetLootRollItemInfo) then return end
	local icon, name, count, quality = GetLootRollItemInfo(rollID)
	local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
	-- geschützte Werte („secret“) weder vergleichen noch speichern (seit 0.7.4)
	local function plain(v)
		if v ~= nil and ((issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v))) then return nil end
		return v
	end
	icon, name, count, quality, link = plain(icon), plain(name), plain(count), plain(quality), plain(link)
	if not (link or name) then return end
	for _, d in ipairs(self.db.drops) do if d.rollID == rollID and not d.done then return end end
	-- schon aus den Würfel-Daten angelegt? dann nur ergänzen
	local id = itemIDOf(link)
	for _, d in ipairs(self.db.drops) do
		if d.hist and not d.rollID and not d.done and id and d.itemID == id then
			d.rollID = rollID
			d.ends = rollTime and (time() + math.floor(rollTime / 1000 + 0.5)) or d.ends
			for _, m in ipairs(members()) do findEntry(d, m.name).class = m.class end
			self:Fire("CHANGED")
			return
		end
	end
	local d = {
		rollID = rollID, link = link, itemID = itemIDOf(link), icon = icon, quality = quality or 1, name = name,
		count = count or 1, at = time(), ends = rollTime and (time() + math.floor(rollTime / 1000 + 0.5)) or nil, list = {},
	}
	for _, m in ipairs(members()) do d.list[#d.list + 1] = { name = m.name, class = m.class } end
	table.insert(self.db.drops, 1, d)
	self:Fire("NEWDROP")
	for i = #self.db.drops, KEEP + 1, -1 do self.db.drops[i] = nil end
	self:Fire("CHANGED")
	if (quality or 0) >= (self.opt.minQuality or 2) then self:Show(d) end
	if C_Timer then C_Timer.After(0.5, function() R.Call("Würfel-Daten", R.SyncHistory, R) end) end
end

-- Ersatzmuster, falls der Server eigene Texte schickt, die nicht den Spieltexten entsprechen
-- (z. B. Forever: "X hat für [Ding] Gier ausgewählt", "Wurf für eigenen Bedarf: 14 für [Ding] von X",
-- "Gewonnen von X: [Ding]"). Liefert kind, player, item, choice, roll.
local function choiceOf(word)
	word = strlower(word or "")
	if word:find("bedarf") or word:find("need") then return "need" end
	if word:find("gier") or word:find("greed") or word:find("gold") then return "greed" end
	if word:find("entzauber") or word:find("disenchant") then return "de" end
	if word:find("pass") or word:find("verzicht") then return "pass" end
end
local LINK = "(|c.-|r)" -- Gegenstand als Link
local PLAIN = "(%[.-%])" -- oder nur als [Name]
local FALLBACKS = {
	function(m) local w, item, c = m:match("^(.-) hat für " .. LINK .. " (.-) ausgewählt") if w then return "choice", w, item, choiceOf(c) end end,
	function(m) local w, item = m:match("^(.-) hat für " .. LINK .. " gepasst") if w then return "choice", w, item, "pass" end end,
	function(m) local w, item = m:match("^(.-) verzichtet auf " .. LINK) if w then return "choice", w, item, "pass" end end,
	function(m) local c, r, item, w = m:match("^Wurf für (.-): (%d+) für " .. LINK .. " von (.-)%.?$") if c then return "roll", w, item, choiceOf(c), r end end,
	function(m) local w, item = m:match("^Gewonnen von (.-): " .. LINK) if w then return "won", w, item end end,
	function(m) local w, item = m:match("^(.-) gewinnt: " .. LINK) if w then return "won", w, item end end,
	function(m) local item = m:match("^Alle haben für " .. LINK .. " gepasst") if item then return "allpass", nil, item end end,
	function(m) local w, c, item = m:match("^(.-) has selected (.-) for: " .. LINK) if w then return "choice", w, item, choiceOf(c) end end,
	function(m) local w, item = m:match("^(.-) passed on: " .. LINK) if w then return "choice", w, item, "pass" end end,
	function(m) local c, r, item, w = m:match("^(.-) Roll %- (%d+) for " .. LINK .. " by (.-)%.?$") if c then return "roll", w, item, choiceOf(c), r end end,
	function(m) local w, item = m:match("^(.-) won: " .. LINK) if w then return "won", w, item end end,
}
-- dieselben Muster noch einmal für Gegenstände ohne Link
for i = 1, #FALLBACKS do
	local f = FALLBACKS[i]
	FALLBACKS[#FALLBACKS + 1] = function(m)
		if m:find("|H", 1, true) then return end -- hat schon einen Link, oben geprüft
		return f((m:gsub("(%[.-%])", function(x) return "|cff000000" .. x .. "|r" end)))
	end
end

local function selfWord(w)
	w = strlower(w or "")
	return w == "ihr" or w == "du" or w == "you"
end

local function apply(kind, who, item, choice, roll)
	if who and selfWord(who) then who = selfName() end
	if kind == "allpass" then
		local d = dropFor(item)
		if d then d.done, d.allPassed = true, true end
	elseif kind == "won" then
		local d = dropFor(item)
		if d then
			local e = findEntry(d, who)
			e.won = true
			d.done, d.winner = true, e.name
		end
	elseif kind == "choice" then
		if not choice then return false end
		local d = dropFor(item, who, "choice")
		if d then findEntry(d, who).choice = choice end
	elseif kind == "roll" then
		local d = dropFor(item, who, "roll")
		if d then
			local e = findEntry(d, who)
			e.roll = tonumber(roll)
			e.choice = e.choice or choice
		end
	end
	return true
end

-- Vorspann wie "[Beute]: ", Kanal-Link oder Zeitstempel entfernen
local function strip(msg)
	msg = msg:gsub("|Hchannel:[^|]*|h(.-)|h", "%1")
	for _ = 1, 4 do
		local before = msg
		msg = msg:gsub("^%s+", ""):gsub("^|c%x%x%x%x%x%x%x%x(%[[^%]|]-%])|r", "%1")
		msg = msg:gsub("^%[[^%]|]-%]:?%s*", "", 1):gsub("^%d+:%d+:?%d*%s*", "", 1)
		if msg == before then break end
	end
	return strtrim(msg)
end

-- Zeilen, die nach Würfeln aussehen, aber nicht erkannt wurden (für /wuerfel log)
local HINTS = { "bedarf", "gier", "gepasst", "passt", "wurf", "gewonnen", "gewinnt", "need", "greed", "roll", "won" }
local function remember(msg, src)
	if msg:find("Kaboom", 1, true) then return end
	local low = strlower(msg)
	for _, h in ipairs(HINTS) do
		if low:find(h, 1, true) then
			local u = R.db.unknown
			table.insert(u, 1, { t = time(), src = src, msg = msg })
			for i = #u, 20 + 1, -1 do u[i] = nil end
			return
		end
	end
end

function R:ParseLoot(msg, src)
	if type(msg) ~= "string" or msg == "" then return end
	msg = strip(msg)
	for _, p in ipairs(patterns()) do
		local caps = { msg:match(p.pat) }
		if caps[1] then
			local v = {}
			for i, f in ipairs(p.fields) do v[f] = caps[i] end
			local who = v.player and clean(v.player) or (p.kind ~= "allpass" and selfName() or nil)
			apply(p.kind, who, v.item, p.choice, v.roll)
			self:Fire("CHANGED")
			return p.key
		end
	end
	for i, f in ipairs(FALLBACKS) do
		local kind, who, item, choice, roll = f(msg)
		if kind and apply(kind, who and clean(who), item, choice, roll) then
			self:Fire("CHANGED")
			return "fallback" .. i
		end
	end
	if self.db and self.db.unknown then remember(msg, src) end
end

-- Jede Zeile nur einmal auswerten, auch wenn sie über mehrere Wege oder in mehreren Chatfenstern ankommt
local seen, printing, seenCount = {}, false, 0
local function feed(msg, src)
	if printing or not R.db or type(msg) ~= "string" then return end
	-- geschützte Werte ("secret strings") darf ein Addon weder vergleichen noch lesen: überspringen
	if issecretvalue and issecretvalue(msg) then return end
	if canaccessvalue and not canaccessvalue(msg) then return end
	if msg == "" or msg:find("Kaboom", 1, true) then return end -- eigene Ausgaben und Fehlermeldungen
	local key = strip(msg)
	local now = GetTime()
	if seen[key] and now - seen[key] < 3 then return end
	-- alte Einträge wegräumen, sonst wächst die Liste mit jeder Beutezeile (seit 0.7.4)
	seenCount = seenCount + 1
	if seenCount > 200 then
		for k, t in pairs(seen) do if now - t >= 3 then seen[k] = nil end end
		seenCount = 0
	end
	seen[key] = now
	R:ParseLoot(msg, src)
end
R.Feed = feed -- für Tests

-- Zusammenfassung: Anzahl je Wahl und wie viele noch fehlen
function R:Summary(d)
	local s = { need = 0, greed = 0, tmog = 0, de = 0, pass = 0, open = 0 }
	for _, e in ipairs(d.list) do
		if e.choice then s[e.choice] = s[e.choice] + 1 else s.open = s.open + 1 end
	end
	return s
end

R:On("START_LOOT_ROLL", function(rollID, rollTime) R:StartRoll(rollID, rollTime) end)
---------------------------------------------------------------------------
-- Würfel-Daten des Spiels (C_LootHistory, wie das Beute-Fenster von Blizzard).
-- Der Chat liefert die Zeilen inzwischen oft geschützt ("secret"), darum ist das die Hauptquelle.
---------------------------------------------------------------------------
local STATE = { [0] = "need", [1] = "need", [2] = "tmog", [3] = "greed", [5] = "pass" } -- 4 = noch nicht
local function readable(v)
	if v == nil then return true end
	if issecretvalue and issecretvalue(v) then return false end
	if canaccessvalue and not canaccessvalue(v) then return false end
	return true
end
local function val(v) if readable(v) then return v end end

local function histDrop(key, link)
	for _, d in ipairs(R.db.drops) do if d.hist == key then return d end end
	local id = itemIDOf(link)
	for _, d in ipairs(R.db.drops) do
		if not d.hist and not d.done and not d.test and (d.itemID == id or not id) then
			d.hist = key
			return d
		end
	end
end

local function syncDrop(encounterID, info)
	if type(info) ~= "table" then return false end
	local listKey = val(info.lootListKey) or val(info.lootListID)
	local link = val(info.itemHyperlink)
	if listKey == nil or not link then return false end
	local key = tostring(encounterID) .. ":" .. tostring(listKey)
	local d = histDrop(key, link)
	if not d then
		-- Runde ohne START_LOOT_ROLL (z. B. nach /reload): nur anlegen, wenn sie noch läuft
		if val(info.winner) or val(info.allPassed) then return false end
		local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		local name, quality, icon
		if getInfo then
			local ok, n, _, q, _, _, _, _, _, _, ic = pcall(getInfo, link)
			if ok then name, quality, icon = n, q, ic end
		end
		d = { hist = key, link = link, itemID = itemIDOf(link), icon = icon, quality = quality or 1,
			name = name or link:match("%[(.-)%]"), count = 1, at = time(), list = {} }
		local start, dur = val(info.startTime), val(info.duration)
		if type(start) == "number" and type(dur) == "number" and GetTime then
			local left = math.floor((start + dur) / 1000 - GetTime() + 0.5)
			if left > 0 and left < 600 then d.ends = time() + left end
		end
		table.insert(R.db.drops, 1, d)
		for i = #R.db.drops, KEEP + 1, -1 do R.db.drops[i] = nil end
		R:Fire("NEWDROP")
		if (d.quality or 0) >= (R.opt.minQuality or 2) then R:Show(d) end
	end
	for _, r in ipairs(val(info.rollInfos) or {}) do
		local who = val(r.playerName)
		if who then
			local e = findEntry(d, who)
			e.class = e.class or val(r.playerClass)
			local st = val(r.state)
			if st ~= nil then e.choice = STATE[st] end
			local roll = val(r.roll)
			if roll then e.roll = roll end
			if val(r.isWinner) then e.won = true d.winner = e.name d.done = true end
		end
	end
	local w = val(info.winner)
	if type(w) == "table" and val(w.playerName) then
		local e = findEntry(d, val(w.playerName))
		e.won = true
		d.winner, d.done = e.name, true
	end
	if val(info.allPassed) then d.done, d.allPassed = true, true end
	return true
end

function R:SyncHistory(encounterID)
	local H = C_LootHistory
	if not (self.db and H and H.GetSortedDropsForEncounter) then return 0 end
	local ids = {}
	if encounterID then
		ids[1] = encounterID
	elseif H.GetAllEncounterInfos then
		for _, enc in ipairs(H.GetAllEncounterInfos() or {}) do
			local id = val(enc.encounterID)
			if id then ids[#ids + 1] = id end
		end
	end
	local n = 0
	for _, id in ipairs(ids) do
		local drops = H.GetSortedDropsForEncounter(id)
		if type(drops) == "table" then
			for _, info in ipairs(drops) do if syncDrop(id, info) then n = n + 1 end end
		end
	end
	if n > 0 then self:Fire("CHANGED") end
	return n
end
R:On("LOOT_HISTORY_UPDATE_DROP", function(encounterID) R:SyncHistory(encounterID) end)
R:On("LOOT_HISTORY_UPDATE_ENCOUNTER", function(encounterID) R:SyncHistory(encounterID) end)
R:On("LOOT_HISTORY_ROLL_CHANGED", function() R:SyncHistory() end)
R:On("LOOT_HISTORY_ROLL_COMPLETE", function() R:SyncHistory() end)
R:On("LOOT_ROLLS_COMPLETE", function() R:SyncHistory() end)

-- Ersatzweg über den Chat: nur Beute-Meldungen und nur, solange eine Runde läuft.
-- (Bis 0.4.0 wurden alle Chat-Kanäle und jedes Chatfenster mitgelesen; das kostete bei vollem Handelschat
-- viel Rechenzeit, seit die Würfel-Daten des Spiels die Hauptquelle sind, ist es unnötig.)
local function anyOpen()
	local now = time()
	for i = 1, math.min(#R.db.drops, 6) do
		local d = R.db.drops[i]
		if not d.done and not d.test and now - (d.at or 0) < 600 then return true end
	end
	return false
end
R:On("CHAT_MSG_LOOT", function(msg) if R.db and anyOpen() then feed(msg, "CHAT_MSG_LOOT") end end)

---------------------------------------------------------------------------
-- Testwurf: 5 erfundene Spieler, zufällige Wahl (oder gar nicht), Würfe treffen nacheinander ein.
-- Spielt nur im eigenen Fenster, sendet und würfelt nichts im Spiel.
---------------------------------------------------------------------------
-- Erfundene epische Beute: fester Name, Qualität und Symbol, ganz ohne Spieldaten
local TEST_ITEMS = {
	{ "Klinge des Probewurfs", "Interface\\Icons\\INV_Sword_39" },
	{ "Helm der falschen Würfel", "Interface\\Icons\\INV_Helmet_08" },
	{ "Stab des Zufalls", "Interface\\Icons\\INV_Staff_13" },
	{ "Umhang der Testgruppe", "Interface\\Icons\\INV_Misc_Cape_18" },
}
local TEST_PEOPLE = {
	{ "Brakus", "WARRIOR" }, { "Elwyn", "PRIEST" }, { "Morgana", "MAGE" }, { "Thoral", "HUNTER" }, { "Kira", "ROGUE" },
	{ "Fenrik", "PALADIN" }, { "Lyssa", "DRUID" }, { "Grimbold", "WARLOCK" }, { "Tamsin", "SHAMAN" },
}
local testN = 0
function R:Test(n)
	if not self.db then return end
	n = math.max(1, math.min(tonumber(n) or 1, 4))
	self:Fire("TESTGROUP")
	if n > 1 then
		for _ = 1, n do self:TestOne() end
		self.Print("Testwurf mit " .. n .. " Gegenständen gestartet: erfundene Spieler, Ergebnis nach 10 Sekunden.")
	else
		self:TestOne()
		self.Print("Testwurf gestartet: 5 erfundene Spieler, Ergebnis nach 10 Sekunden.")
	end
end
function R:TestOne()
	testN = testN + 1
	local it = TEST_ITEMS[math.random(#TEST_ITEMS)]
	local d = {
		rollID = "test" .. testN, test = true, icon = it[2], quality = 4, name = it[1] .. " (Test)", count = 1,
		at = time(), ends = time() + 12, list = {},
	}
	-- 5 zufällige Mitspieler
	local pool = {}
	for i, p in ipairs(TEST_PEOPLE) do pool[i] = p end
	for i = 1, 5 do
		local k = math.random(i, #pool)
		pool[i], pool[k] = pool[k], pool[i]
		d.list[i] = { name = pool[i][1], class = pool[i][2] }
	end
	table.insert(self.db.drops, 1, d)
	for i = #self.db.drops, KEEP + 1, -1 do self.db.drops[i] = nil end
	self:Fire("NEWDROP")
	self:Fire("CHANGED")
	self:Show(d)
	-- Wahl: ob jemand Bedarf nimmt, ist Zufall; manche würfeln gar nicht
	local CH = { "need", "greed", "greed", "pass", "none" }
	for _, e in ipairs(d.list) do
		local pick = CH[math.random(#CH)]
		if pick ~= "none" then
			C_Timer.After(0.5 + math.random() * 7, function()
				if d.done then return end
				e.choice = pick
				R:Fire("CHANGED")
			end)
		end
	end
	-- Ende: Würfe und Gewinner (Bedarf schlägt Gier)
	C_Timer.After(10, function()
		local best
		for _, e in ipairs(d.list) do
			if e.choice == "need" or e.choice == "greed" then
				e.roll = math.random(100)
				local rank = (e.choice == "need" and 1000 or 0) + e.roll
				if not best or rank > best.rank then best = { e = e, rank = rank } end
			end
		end
		d.done = true
		if best then
			best.e.won = true
			d.winner = best.e.name
		else
			d.allPassed = true
		end
		R:Fire("CHANGED")
	end)
end

---------------------------------------------------------------------------
-- Start, Knopf an der Minikarte, Befehle
---------------------------------------------------------------------------
R:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomRollsDB = KaboomRollsDB or {}
	local db = KaboomRollsDB
	db.version = 1
	db.opt = db.opt or {}
	for k, v in pairs(OPT_DEFAULTS) do
		if db.opt[k] == nil then db.opt[k] = v end
	end
	db.drops = db.drops or {}
	db.unknown = db.unknown or {}
	-- nach dem Neuladen gibt es zu alten Runden keine Meldungen mehr
	for _, d in ipairs(db.drops) do d.done = true end
	db.window = db.window or {}
	db.minimap = db.minimap or {}
	R.db, R.opt = db, db.opt
	R:MakeButton()
	R:Fire("LOADED")
end)

function R:MakeButton()
	if self.button then
		self.button:SetShown(self.opt.button)
		return
	end
	if not self.opt.button then return end
	self.button = Kit.W.MinimapButton({
		name = "KaboomRollsMinimapButton",
		icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
		title = "Kaboom Greed/Need Observer",
		tip = "Klick: Würfelfenster öffnen oder schließen.",
		angle = 250,
		store = function() return R.db.minimap end,
		onClick = function() R:Toggle() end,
	})
end
function R:SetButton(on)
	self.opt.button = on and true or false
	self:MakeButton()
end
R:MinimapOption(function() return R.opt and R.opt.button and true or false end, function(on) R:SetButton(on) end)

SLASH_KABOOMROLLS1 = "/wuerfel"
SLASH_KABOOMROLLS2 = "/rolls"
SlashCmdList.KABOOMROLLS = function(msg)
	if not R.db then return end
	msg = strlower(strtrim(msg or ""))
	if msg == "test" or msg:match("^test %d$") then
		R.Call("Testwurf", R.Test, R, tonumber(msg:match("%d")))
	elseif msg == "log" then
		local H = C_LootHistory
		local encs = H and H.GetAllEncounterInfos and H.GetAllEncounterInfos() or {}
		R.Print("Würfel-Daten des Spiels: " .. (H and H.GetSortedDropsForEncounter and "vorhanden" or "fehlen")
			.. ", Kämpfe " .. #encs .. ", übernommen " .. R:SyncHistory())
		local u = R.db.unknown
		if #u == 0 then R.Print("Keine unerkannten Würfelzeilen.") return end
		printing = true
		R.Print("Unerkannte Würfelzeilen (älteste zuerst):")
		for i = #u, 1, -1 do
			DEFAULT_CHAT_FRAME:AddMessage(date("%H:%M ", u[i].t) .. "<" .. tostring(u[i].src) .. "> " .. (u[i].msg:gsub("|", "||")))
		end
		printing = false
	elseif msg == "leer" then
		wipe(R.db.drops)
		R:Fire("CHANGED")
		R.Print("Liste geleert.")
	else
		R:Toggle()
	end
end
