-- Kaboom Professions: lange Berufs-Cooldowns (seit 0.3.0) für alle eigenen Charaktere.
-- Merkt sich je Charakter, wann z. B. Salzstreuer (Tiefsteinsalz), Mondstoff, Transmutationen oder
-- „Engagiertes Studium“ (Vermächtnis) wieder bereit sind. Nur lesen, nichts wird gewirkt oder benutzt.
-- Anzeige: eigener Reiter unter den Reitern des Berufebuchs (Taschenuhr), sonst /kprof cd als Fenster.
-- Ist etwas bereit, kommt ein kleiner Hinweis: Symbol (z. B. Salzstreuer) und Charakter. Test: /kprof test
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomProfessions) then return end
local P = Kit.addons.KaboomProfessions
local W = Kit.W

local CD = {}
P.CD = CD

CD.MIN_LONG = 6 * 3600 -- nur Cooldowns ab 6 Stunden zählen (Ruhestein & Co. bleiben draußen)
CD.ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"

-- Bekannte Cooldowns auf Forever (Zauber → hergestellter Gegenstand). Alles andere ab 6 Std.
-- (z. B. Legionit, Engagiertes Studium) wird beim ersten Wirken von selbst erkannt.
CD.SPELLS = {
	[18560] = 14342, -- Mondstoff
	[17187] = 12360, -- Transmutieren: Arkanit
	[17559] = 7078,  -- Luft zu Feuer
	[17560] = 7076,  -- Feuer zu Erde
	[17561] = 7080,  -- Erde zu Wasser
	[17562] = 7082,  -- Wasser zu Luft
	[17563] = 7080,  -- Untod zu Wasser
	[17564] = 12808, -- Wasser zu Untod
	[17565] = 7076,  -- Leben zu Erde
	[17566] = 12803, -- Erde zu Leben
	[11479] = 3577,  -- Transmutieren: Eisen zu Gold (Forever 1 Std.)
	[11480] = 6037,  -- Transmutieren: Mithril zu Echtsilber (Forever 1 Std.)
}
-- Gegenstände mit eigenem Cooldown: Gegenstand → was dabei herauskommt
CD.ITEMS = {
	[15846] = { out = 15409, spell = 19566 }, -- Salzstreuer: Tiefsteinsalz → Raffiniertes Tiefsteinsalz
}
local ITEM_SPELL = {}
for id, v in pairs(CD.ITEMS) do ITEM_SPELL[v.spell] = id end

local GREEN, GREY = "|cff40c040", "|cff9d9d9d"
local D -- = P.db.cd

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local function secret(v) return issecretvalue and issecretvalue(v) end
-- Rahmen, die ein Addon anfassen darf (geschützte/verbotene Spielfenster werfen sonst Fehler, seit 0.3.4)
local function usable(f)
	if type(f) ~= "table" or type(f.IsForbidden) ~= "function" then return false end
	local ok, forbidden = pcall(f.IsForbidden, f)
	return ok and not forbidden
end

local function spellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, id)
		if ok and n then return n end
	end
	if GetSpellInfo then
		local ok, n = pcall(GetSpellInfo, id)
		if ok and n then return n end
	end
end
local function spellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then
		local ok, t = pcall(C_Spell.GetSpellTexture, id)
		if ok and t then return t end
	end
	if GetSpellInfo then
		local ok, _, _, t = pcall(GetSpellInfo, id)
		if ok and t then return t end
	end
end

-- Restzeit aus Start/Dauer (Spielzeit); nil = unbekannt, 0 = kein Cooldown
local function rest(s, d)
	if s == nil or d == nil or secret(s) or secret(d) then return nil end
	s, d = tonumber(s), tonumber(d)
	if not s or not d then return nil end
	if s == 0 or d <= 0 then return 0, 0 end
	local now = GetTime()
	-- vor einem PC-Neustart begonnene Cooldowns meldet das Spiel mit Start in der Zukunft (Überlauf um 2^32 ms)
	if s > now + 1 then s = s - 4294967.296 end
	local left = s + d - now
	if left <= 0 then return 0, d end
	if left > d + 60 then return nil end
	return left, d
end

local function spellCD(id)
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, t = pcall(C_Spell.GetSpellCooldown, id)
		if ok and type(t) == "table" then return rest(t.startTime, t.duration) end
		return nil
	end
	if GetSpellCooldown then
		local ok, s, d = pcall(GetSpellCooldown, id)
		if ok then return rest(s, d) end
	end
end

local function itemCD(id)
	local fn = (C_Container and C_Container.GetItemCooldown) or _G.GetItemCooldown
	if not fn then return nil end
	local ok, s, d = pcall(fn, id)
	if ok then return rest(s, d) end
end

local function itemCount(id)
	local fn = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
	if not fn then return 0 end
	local ok, n = pcall(fn, id)
	return ok and tonumber(n) or 0
end

local function knowsSpell(id)
	for _, fn in ipairs({ _G.IsPlayerSpell, _G.IsSpellKnown }) do
		local ok, yes = pcall(fn, id)
		if ok and yes then return true end
	end
	return false
end

-- Was ein Rezept herstellt (neues Berufefenster), sonst nil
local function outputOf(spellID)
	if CD.SPELLS[spellID] then return CD.SPELLS[spellID] end
	if C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic then
		local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, spellID, false)
		if ok and sch and sch.outputItemID and sch.outputItemID > 0 then return sch.outputItemID end
	end
end

local function fullName()
	local name = UnitName("player") or "?"
	if C_PlayerInfo and C_PlayerInfo.GetSurname then
		local ok, s = pcall(C_PlayerInfo.GetSurname)
		if ok and type(s) == "string" and s ~= "" and not secret(s) and not s:find(name, 1, true) then name = name .. " " .. s end
	end
	return name
end

local function me()
	if not D then return nil end
	local guid = UnitGUID("player")
	if not guid or secret(guid) then return nil end
	local c = D.chars[guid]
	if not c then
		c = { list = {} }
		D.chars[guid] = c
	end
	c.name = fullName()
	c.realm = GetRealmName()
	c.class = select(2, UnitClass("player"))
	c.seen = time()
	return c, guid
end

function CD.Days(sec)
	sec = math.max(0, math.floor(sec or 0))
	local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
	if d > 0 then return ("%d T. %d Std."):format(d, h) end
	if h > 0 then return ("%d Std. %02d Min."):format(h, m) end
	if m > 0 then return ("%d Min."):format(m) end
	return ("%d Sek."):format(sec)
end

function CD.ClassName(c)
	local col = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
	local name = c.name or "?"
	if col and col.colorStr then return "|c" .. col.colorStr .. name .. "|r" end
	return name
end

-- Anzeigename und Symbol eines Eintrags (seit 0.3.10): immer das, was den Cooldown hat,
-- also das Werkzeug (z. B. Salzstreuer) bzw. der Zauber (z. B. Transmutieren: Arkanit), nicht das Ergebnis
function CD.Label(e)
	local name
	if e.kind == "item" then
		name = Kit.ItemName(e.id)
		if not name then Kit.RequestItem(e.id) end
	elseif e.kind == "spell" then
		name = spellName(e.id)
	end
	return name or e.tool or e.name or "?"
end
function CD.Icon(e)
	return (e.kind == "item" and Kit.ItemIcon(e.id)) or (e.kind == "spell" and spellIcon(e.id)) or CD.ICON
end
-- Was dabei herauskommt (nur Info im Tooltip)
function CD.Source(e)
	local out = e.out and Kit.ItemName(e.out)
	if out and out ~= CD.Label(e) then return out end
end

-- Tooltip eines Eintrags auf einem GameTooltip: Werkzeug bzw. Zauber
function CD.SetTooltip(tip, e)
	if e.kind == "item" then
		tip:SetItemByID(e.id)
	elseif e.kind == "spell" and tip.SetSpellByID then
		tip:SetSpellByID(e.id)
	elseif e.out then
		tip:SetItemByID(e.out)
	else
		tip:SetText(e.name or "?")
	end
end

---------------------------------------------------------------------------
-- Merken
---------------------------------------------------------------------------
local function changed() if CD.Refresh then P.Call("Cooldowns anzeigen", CD.Refresh) end end

-- left/d: Restzeit/Dauer in Sekunden; left = 0 → bereit (nur für schon bekannte bzw. neu entdeckte)
local function record(c, key, kind, id, left, d)
	if D.ignore[key] then return end
	local e = c.list[key]
	if not e then
		e = { kind = kind, id = id }
		c.list[key] = e
		if left <= 0 then e.readyAt, e.notified = 0, true end -- neu entdeckt und schon bereit: kein Fenster
	end
	e.out = e.out or (kind == "item" and CD.ITEMS[id] and CD.ITEMS[id].out) or (kind == "spell" and outputOf(id)) or nil
	e.name = (kind == "item" and Kit.ItemName(id)) or (kind == "spell" and spellName(id)) or e.name
	if left > 0 then
		local ready = time() + math.floor(left + 0.5)
		if math.abs((e.readyAt or 0) - ready) > 90 then
			e.readyAt, e.dur, e.notified = ready, d, nil
			changed()
		end
	end
end

local function checkSpell(c, id, discover)
	local left, d = spellCD(id)
	if not left then return end
	if left > 0 and (d >= CD.MIN_LONG or (CD.SPELLS[id] and d > 120)) then
		record(c, "s" .. id, "spell", id, left, d)
	elseif discover and left == 0 and not c.list["s" .. id] then
		record(c, "s" .. id, "spell", id, 0, 0)
		changed()
	end
end

local function checkItem(c, id, discover)
	local left, d = itemCD(id)
	if not left then return end
	if left > 0 and (d >= CD.MIN_LONG or (CD.ITEMS[id] and d > 120)) then
		record(c, "i" .. id, "item", id, left, d)
	elseif discover and left == 0 and not c.list["i" .. id] then
		record(c, "i" .. id, "item", id, 0, 0)
		changed()
	end
end

-- Alles für den eingeloggten Charakter nachsehen
function CD.Scan()
	local c = me()
	if not c then return end
	for id in pairs(CD.SPELLS) do
		if c.list["s" .. id] or knowsSpell(id) then checkSpell(c, id, true) end
	end
	for id in pairs(CD.ITEMS) do
		if c.list["i" .. id] or itemCount(id) > 0 then checkItem(c, id, true) end
	end
	for key, e in pairs(c.list) do
		if not e.test then
			if e.kind == "spell" then checkSpell(c, e.id) elseif e.kind == "item" then checkItem(c, e.id) end
		end
	end
end

-- Namen für Cooldowns ohne feste Nummer (seit 0.3.1): werden beim Einloggen nachgesehen
CD.NAMES = { "Engagiertes Studium", "Dedicated Study", "Transmutieren: Legionit", "Transmute: Legionite" }

-- Zauberbuch nach laufenden Cooldowns ab 6 Std. absuchen (findet z. B. Engagiertes Studium,
-- das schon vor der Installation gewirkt wurde). Nur beim Einloggen und beim Öffnen des Buchs.
function CD.ScanSpellbook()
	local c = me()
	if not c then return end
	local ids = {}
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo then
		local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		local okN, n = pcall(C_SpellBook.GetNumSpellBookSkillLines)
		for line = 1, (okN and tonumber(n) or 0) do
			local ok, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, line)
			if ok and type(info) == "table" then
				local from = (info.itemIndexOffset or 0) + 1
				for i = from, from + (info.numSpellBookItems or 0) - 1 do
					local ok2, it = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
					local id = ok2 and type(it) == "table" and (it.spellID or it.actionID)
					if id and not secret(id) then ids[#ids + 1] = id end
				end
			end
		end
	elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
		for tabI = 1, GetNumSpellTabs() do
			local _, _, offset, num = GetSpellTabInfo(tabI)
			for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
				local ok, _, id = pcall(GetSpellBookItemInfo, i, BOOKTYPE_SPELL or "spell")
				if ok and id and not secret(id) then ids[#ids + 1] = id end
			end
		end
	end
	-- Berufe-Buch (Berufszauber) und Namensliste
	if GetProfessions and GetProfessionInfo and GetSpellBookItemInfo then
		for _, prof in ipairs({ GetProfessions() }) do
			if prof then
				local ok, _, _, _, _, num, offset = pcall(GetProfessionInfo, prof)
				for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
					local ok2, _, id = pcall(GetSpellBookItemInfo, i, BOOKTYPE_SPELL or "spell")
					if ok and ok2 and id and not secret(id) then ids[#ids + 1] = id end
				end
			end
		end
	end
	for _, name in ipairs(CD.NAMES) do
		local id
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, name)
			id = ok and type(info) == "table" and info.spellID
		elseif GetSpellInfo then
			local ok, _, _, _, _, _, _, sid = pcall(GetSpellInfo, name)
			id = ok and sid
		end
		if id and not secret(id) then ids[#ids + 1] = id end
	end
	for _, id in ipairs(ids) do
		if type(id) == "number" and id > 0 then checkSpell(c, id, false) end
	end
end

-- Taschen nach fremden Gegenständen mit langem Cooldown absuchen
function CD.ScanBags()
	local c = me()
	if not c then return end
	local slots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
	local getID = (C_Container and C_Container.GetContainerItemID) or _G.GetContainerItemID
	if not (slots and getID) then return end
	local seen = {}
	for bag = 0, 4 do
		for slot = 1, (slots(bag) or 0) do
			local id = getID(bag, slot)
			if id and not secret(id) and not seen[id] then
				seen[id] = true
				checkItem(c, id, CD.ITEMS[id] ~= nil)
			end
		end
	end
end

-- Offenes Berufefenster: Rezepte mit langem Cooldown
function CD.ScanTrade()
	local c = me()
	if not c then return end
	if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs then
		local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
		if ok and type(ids) == "table" then
			for _, id in ipairs(ids) do
				local known = CD.SPELLS[id] ~= nil
				local cd = C_TradeSkillUI.GetRecipeCooldown and select(2, pcall(C_TradeSkillUI.GetRecipeCooldown, id))
				if known or (type(cd) == "number" and not secret(cd) and cd > 60) then
					local info = C_TradeSkillUI.GetRecipeInfo and select(2, pcall(C_TradeSkillUI.GetRecipeInfo, id))
					if not (type(info) == "table" and info.learned == false) then checkSpell(c, id, known) end
				end
			end
		end
	end
	if GetNumTradeSkills and GetTradeSkillCooldown then
		local ok, n = pcall(GetNumTradeSkills)
		for i = 1, (ok and tonumber(n) or 0) do
			local okc, cd = pcall(GetTradeSkillCooldown, i)
			local link = GetTradeSkillRecipeLink and select(2, pcall(GetTradeSkillRecipeLink, i))
			local id = type(link) == "string" and tonumber(link:match("enchant:(%d+)"))
			if id and (CD.SPELLS[id] or (okc and type(cd) == "number" and cd > 60)) then checkSpell(c, id, CD.SPELLS[id] ~= nil) end
		end
	end
end

---------------------------------------------------------------------------
-- Fenster „Cooldown bereit“
---------------------------------------------------------------------------
local queue = {} -- { c = Charakter, key, e }
local popup

local function inQueue(e)
	for _, q in ipairs(queue) do if q.e == e then return true end end
end

-- Hinweis „bereit“ (seit 0.3.10): nur das Symbol des Werkzeugs bzw. Zaubers (z. B. Salzstreuer) und
-- der Charakter, mit leuchtendem Rand, bis man draufklickt. Kein Tooltip.
local function makePopup()
	popup = CreateFrame("Button", "KaboomProfessionsReady", UIParent)
	popup:SetFrameStrata("DIALOG")
	popup:SetClampedToScreen(true)
	popup:SetSize(160, 48)
	popup:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	popup:SetScript("OnClick", function() CD.Dismiss(false) end)
	-- Leuchtrand (pulsiert)
	local glow = popup:CreateTexture(nil, "BACKGROUND", nil, -1)
	glow:SetPoint("TOPLEFT", -5, 5)
	glow:SetPoint("BOTTOMRIGHT", 5, -5)
	glow:SetColorTexture(1, 0.78, 0.1, 1)
	popup.glow = glow
	local bg = popup:CreateTexture(nil, "BACKGROUND", nil, 1)
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.04, 0.03, 0.92)
	local ag = popup:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetTarget(glow)
	a:SetFromAlpha(0.15)
	a:SetToAlpha(0.95)
	a:SetDuration(0.7)
	popup.anim = ag
	-- Symbol
	local icon = popup:CreateTexture(nil, "ARTWORK")
	icon:SetSize(40, 40)
	icon:SetPoint("LEFT", 4, 0)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	popup.icon = icon
	-- Charakter
	local name = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	name:SetPoint("LEFT", icon, "RIGHT", 10, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	popup.name = name
	popup:HookScript("OnHide", function() ag:Stop() end)
end

local function showFirst()
	local q = queue[1]
	if not q then
		if popup then popup:Hide() end
		return
	end
	if not popup then makePopup() end
	local e = q.e
	popup.icon:SetTexture(CD.Icon(e))
	local realm = q.c.realm and q.c.realm ~= GetRealmName() and (GREY .. " (" .. q.c.realm .. ")|r") or ""
	popup.name:SetText(CD.ClassName(q.c) .. realm .. (e.test and (GREY .. " (Test)|r") or ""))
	popup:SetWidth(4 + 40 + 10 + math.max(popup.name:GetStringWidth() or 80, 40) + 14)
	popup:ClearAllPoints()
	popup:SetPoint("TOP", UIParent, "TOP", 0, -140)
	popup:Show()
	popup.anim:Play()
end
CD.ShowFirst = showFirst

-- Eintrag erledigt; all = alle in der Warteschlange
function CD.Dismiss(all)
	repeat
		local q = table.remove(queue, 1)
		if q then
			q.e.notified = true
			if q.e.test then q.c.list[q.key] = nil end
		end
	until all == false or #queue == 0
	if all then wipe(queue) end
	changed()
	showFirst()
end

local function sound()
	local id = SOUNDKIT and (SOUNDKIT.READY_CHECK or SOUNDKIT.ALARM_CLOCK_WARNING_3) or 8960
	pcall(PlaySound, id, "Master")
end

-- Alle Charaktere: was ist gerade bereit geworden?
function CD.Tick()
	if not D then return end
	local now, added = time(), false
	for _, c in pairs(D.chars) do
		for key, e in pairs(c.list) do
			if (e.readyAt or 0) > 0 and e.readyAt <= now and not e.notified and not inQueue(e) then
				if P.opt.cdPopup or e.test then
					queue[#queue + 1] = { c = c, key = key, e = e }
					added = true
				else
					e.notified = true
				end
				P.Print("%s ist bereit (%s).", CD.Label(e), CD.ClassName(c))
			end
		end
	end
	if added then
		sound()
		showFirst()
		changed()
	end
end

-- Test: in 10 Sekunden ist der Salzstreuer beim eingeloggten Charakter bereit
function CD.Test(sec)
	local c = me()
	if not c then return end
	sec = sec or 10
	local key = "test" .. (D.testN or 0)
	D.testN = (D.testN or 0) + 1
	Kit.RequestItem(15409)
	Kit.RequestItem(15846)
	c.list[key] = { kind = "item", id = 15846, out = 15409, name = "Salzstreuer", tool = "Salzstreuer", readyAt = time() + sec, dur = 71 * 3600, test = true }
	P.Print("Test: In %d Sekunden ist der Salzstreuer bei %s bereit, dann kommt der Hinweis.", sec, CD.ClassName(c))
	changed()
end

---------------------------------------------------------------------------
-- Liste (im Berufebuch als Reiter oder als eigenes Fenster)
---------------------------------------------------------------------------
local ROW_H = 22

local function rowsData()
	local out = {}
	local myGuid = UnitGUID("player")
	local chars = {}
	for guid, c in pairs(D.chars) do
		if next(c.list) then chars[#chars + 1] = { guid = guid, c = c } end
	end
	table.sort(chars, function(a, b)
		if (a.guid == myGuid) ~= (b.guid == myGuid) then return a.guid == myGuid end
		return (a.c.name or "") < (b.c.name or "")
	end)
	for _, ch in ipairs(chars) do
		out[#out + 1] = { head = true, c = ch.c, guid = ch.guid }
		local list = {}
		for key, e in pairs(ch.c.list) do list[#list + 1] = { c = ch.c, guid = ch.guid, key = key, e = e } end
		table.sort(list, function(a, b)
			local ra, rb = a.e.readyAt or 0, b.e.readyAt or 0
			if ra ~= rb then return ra < rb end
			return a.key < b.key
		end)
		for _, r in ipairs(list) do out[#out + 1] = r end
	end
	return out
end

local function rowMenu(row)
	local d = row.data
	if not d then return end
	local entries
	if d.head then
		entries = { { text = "Charakter aus der Liste entfernen", onClick = function()
			D.chars[d.guid] = nil
			changed()
		end } }
	else
		entries = {
			{ text = "Nicht mehr anzeigen", onClick = function()
				d.c.list[d.key] = nil
				if not d.e.test then D.ignore[d.key] = true end
				changed()
			end },
			{ text = "Als erledigt markieren (kein Fenster)", disabled = d.e.notified, onClick = function()
				d.e.notified = true
				changed()
			end },
		}
	end
	W.Menu(row, entries, true)
end

local function makeRow(list)
	local row = CreateFrame("Button", nil, list)
	row:SetHeight(ROW_H)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", 14, 0)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.time:SetPoint("RIGHT", -8, 0)
	row.time:SetJustifyH("RIGHT")
	row.name:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then rowMenu(self) return end
		local d = self.data
		if d and not d.head and d.e.out and IsModifiedClick and IsModifiedClick("CHATLINK") then
			local link = select(2, Kit.GetItemInfo(d.e.out))
			if link then ChatEdit_InsertLink(link) end
		end
	end)
	row:SetScript("OnEnter", function(self)
		local d = self.data
		if not d then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if d.head then
			GameTooltip:AddLine(CD.ClassName(d.c))
			if d.c.realm then GameTooltip:AddLine(d.c.realm, 0.7, 0.7, 0.7) end
			if d.c.seen then GameTooltip:AddLine("Zuletzt eingeloggt: " .. Kit.Ago(time() - d.c.seen), 0.7, 0.7, 0.7) end
		else
			CD.SetTooltip(GameTooltip, d.e)
			GameTooltip:AddLine(" ")
			local src = CD.Source(d.e)
			if src then GameTooltip:AddDoubleLine("Ergibt:", src, 1, 0.82, 0, 1, 1, 1) end
			GameTooltip:AddDoubleLine("Charakter:", CD.ClassName(d.c), 1, 0.82, 0, 1, 1, 1)
			local r = d.e.readyAt or 0
			if r > time() then
				GameTooltip:AddDoubleLine("Bereit am:", date("%d.%m. %H:%M", r), 1, 0.82, 0, 1, 1, 1)
			end
		end
		GameTooltip:AddLine("Rechtsklick: Menü", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

local function fillRow(row, d)
	row.data = d
	if d.head then
		row.icon:Hide()
		row.name:ClearAllPoints()
		row.name:SetPoint("LEFT", 6, 0)
		row.name:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
		local realm = d.c.realm and d.c.realm ~= GetRealmName() and (GREY .. "  " .. d.c.realm .. "|r") or ""
		row.name:SetFontObject("GameFontNormal")
		row.name:SetText(CD.ClassName(d.c) .. realm)
		row.time:SetText(d.guid == UnitGUID("player") and (GREY .. "eingeloggt|r") or "")
		return
	end
	row.icon:Show()
	row.icon:SetTexture(CD.Icon(d.e))
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
	row.name:SetFontObject("GameFontHighlight")
	row.name:SetText(CD.Label(d.e) .. (d.e.test and (GREY .. " (Test)|r") or ""))
	local left = (d.e.readyAt or 0) - time()
	if left <= 0 then
		row.time:SetText(GREEN .. "Bereit|r")
	else
		row.time:SetText(CD.Days(left))
	end
end

-- Inhalt (Überschrift, Liste, Knöpfe) auf einer Fläche aufbauen
local views = {}
local function makeView(parent)
	local v = CreateFrame("Frame", nil, parent)
	v:SetAllPoints()
	local title = v:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 12, -12)
	title:SetText("Berufs-Cooldowns")
	local sub = v:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	sub:SetPoint("RIGHT", v, "RIGHT", -12, 0)
	sub:SetJustifyH("LEFT")
	sub:SetText("Alle deine Charaktere. Twinks erscheinen, sobald du dich einmal mit ihnen eingeloggt hast.")

	v.list = W.List(v, ROW_H, makeRow, fillRow)
	v.list:SetPoint("TOPLEFT", 6, -52)
	v.list:SetPoint("BOTTOMRIGHT", -6, 40)

	v.empty = v:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	v.empty:SetPoint("TOPLEFT", 14, -64)
	v.empty:SetPoint("RIGHT", v, "RIGHT", -14, 0)
	v.empty:SetJustifyH("LEFT")
	v.empty:SetText("Noch keine Cooldowns bekannt.\n\nÖffne einmal dein Berufefenster oder benutze Salzstreuer, Mondstoff, Transmutationen oder Engagiertes Studium – dann erscheinen sie hier.")

	local test = W.Button(v, "Fenster testen", 110, 22)
	test:SetPoint("BOTTOMRIGHT", -10, 10)
	test:SetScript("OnClick", function() CD.Test(10) end)
	W.Tip(test, "Fenster testen", "Tut so, als wäre in 10 Sekunden der Salzstreuer bereit.")

	local check = W.Check(v, "Fenster, wenn ein Cooldown bereit ist")
	check:SetPoint("BOTTOMLEFT", 12, 14)
	check:SetScript("OnClick", function(self) P.opt.cdPopup = self:GetChecked() and true or false end)
	v.check = check

	local acc = 0
	v:SetScript("OnUpdate", function(self, el)
		acc = acc + el
		if acc < 1 then return end
		acc = 0
		self.list:Update()
	end)
	v:SetScript("OnShow", function(self) P.Call("Cooldowns anzeigen", CD.Refresh) end)
	views[#views + 1] = v
	return v
end

function CD.Refresh()
	if not D then return end
	local data = rowsData()
	for _, v in ipairs(views) do
		if v:IsVisible() then
			v.list:SetData(data)
			v.empty:SetShown(#data == 0)
			v.check:SetChecked(P.opt.cdPopup)
		end
	end
end

-- Eigenes Fenster (/kprof cd), falls das Berufebuch fehlt oder man es so lieber hat
local alone
function CD.Toggle()
	if CD.MakeAlone then CD.MakeAlone() end
	alone:SetShown(not alone:IsShown())
end

---------------------------------------------------------------------------
-- Reiter im Berufebuch (unter den vorhandenen Reitern rechts)
---------------------------------------------------------------------------
CD.BOOKS = { "ProfessionsBookFrame", "SpellBookFrame" }
local tab, pane, paneBook
local hookedTabsRef = {} -- Reiter des Buchs (werden nie ausgeblendet)
local hidePane
local restoreChecked = {}

-- vorhandene Reiter rechts am Buch suchen (Knöpfe, die rechts herausragen)
-- Bildschirmlage eines Rahmens (unabhängig von Skalierung): links, rechts, oben, unten
local function rect(f)
	local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
	if not (l and r and t and b) then return nil end
	local sc = f:GetEffectiveScale() or 1
	return l * sc, r * sc, t * sc, b * sc
end

-- Ist f ein Reiter rechts am Buch? (Knopf, sichtbar, 20–70 px, links am rechten Buchrand)
local function checkSideTab(f, bl, br, bt, bb)
	if not usable(f) or f == tab or f == pane or f == alone then return false end
	-- sichtbar? Geschützte Antwort zählt als sichtbar (Lage wird unten trotzdem geprüft)
	local vis = f:IsVisible()
	if not secret(vis) and not vis then return false end
	local l, r, t, b = rect(f)
	if not l or secret(l) or secret(t) then return false end
	local sc = f:GetEffectiveScale() or 1
	local w, h = (r - l) / sc, (t - b) / sc
	if w < 20 or w > 80 or h < 20 or h > 80 then return false end
	return l >= br - 24 and l <= br + 60 and t <= bt + 5 and b >= bb - 5
end
-- in pcall: manche Spielfenster liefern geschützte Werte (secret), die man nicht prüfen darf (seit 0.3.5)
local function isSideTab(f, bl, br, bt, bb)
	local ok, yes = pcall(checkSideTab, f, bl, br, bt, bb)
	return ok and yes == true
end

-- vorhandene Reiter rechts am Buch suchen: erst unter dem Buch, sonst unter allen Rahmen (seit 0.3.2)
local function sideTabs(book)
	local out = {}
	local bl, br, bt, bb = rect(book)
	if not bl then return out end
	local seen = {}
	local function walk(fr, depth)
		for _, ch in ipairs({ fr:GetChildren() }) do
			local okS, shown = pcall(ch.IsShown, ch)
			if usable(ch) and ch ~= tab and ch ~= pane and okS and not secret(shown) and shown then
				if not seen[ch] and isSideTab(ch, bl, br, bt, bb) then seen[ch] = true out[#out + 1] = ch end
				if depth < 4 then walk(ch, depth + 1) end
			end
		end
	end
	walk(book, 1)
	if #out == 0 and EnumerateFrames then
		local f = EnumerateFrames()
		local n = 0
		while f and n < 20000 do
			n = n + 1
			if not seen[f] and isSideTab(f, bl, br, bt, bb) then seen[f] = true out[#out + 1] = f end
			f = EnumerateFrames(f)
		end
	end
	table.sort(out, function(x, y) return select(3, rect(x)) > select(3, rect(y)) end)
	-- Teile desselben Reiters (Symbol, Rahmen, Knopf) zusammenfassen: je Höhe der größte (seit 0.3.7)
	local merged = {}
	for _, f in ipairs(out) do
		local l, r, t, b = rect(f)
		local last = merged[#merged]
		if last and math.abs(last.t - t) < 12 then
			if (r - l) * (t - b) > last.area then last.f, last.area = f, (r - l) * (t - b) end
		else
			merged[#merged + 1] = { f = f, t = t, area = (r - l) * (t - b) }
		end
	end
	local res = {}
	for i, m in ipairs(merged) do res[i] = m.f end
	return res
end
CD.SideTabs = sideTabs

-- Höchste Ebene unter einem Rahmen (alle Kinder bis Tiefe 10), damit Reiter/Seite darüber liegen, aber in der
-- Schicht des Buchs bleiben und nicht über anderen Fenstern schweben (seit 0.3.9, Tiefe 10 seit 0.3.10)
local function topLevel(f, depth)
	local okL, best = pcall(f.GetFrameLevel, f)
	best = (okL and type(best) == "number") and best or 0
	if (depth or 0) >= 10 then return best end
	local okC, kids = pcall(function() return { f:GetChildren() } end)
	if okC then
		for _, ch in ipairs(kids) do
			if usable(ch) and ch ~= tab and ch ~= pane then
				local l = topLevel(ch, (depth or 0) + 1)
				if l > best then best = l end
			end
		end
	end
	return best
end

-- Inhalt des Buchs, solange unsere Seite offen ist, unsichtbar machen (seit 0.3.10): alles, was ganz in der
-- Fläche der Seite liegt (Berufe-Leisten, Knöpfe …), bekommt Alpha 0; Rahmen, Titel, X und Reiter bleiben.
local faded = {} -- Rahmen → alte Durchsichtigkeit
local function rectOf(f)
	local ok, l, b, w, h = pcall(f.GetRect, f)
	if not ok or secret(l) or secret(w) or not (l and w) then return end
	local sc = f:GetEffectiveScale() or 1
	return l * sc, (l + w) * sc, (b + h) * sc, b * sc
end
local function fadeInside(f, pl, pr, pt, pb, depth)
	local okC, kids = pcall(function() return { f:GetChildren() } end)
	if not okC then return end
	for _, ch in ipairs(kids) do
		if usable(ch) and ch ~= pane and ch ~= tab and not hookedTabsRef[ch] then
			local l, r, t, b = rectOf(ch)
			if l and r - l > 0 and t - b > 0 then
				local inside = l >= pl - 6 and r <= pr + 6 and t <= pt + 6 and b >= pb - 6
				local overlaps = l < pr and r > pl and b < pt and t > pb
				if inside then
					if faded[ch] == nil then
						local okA, al = pcall(ch.GetAlpha, ch)
						faded[ch] = (okA and type(al) == "number" and not secret(al)) and al or 1
						pcall(ch.SetAlpha, ch, 0)
					end
				elseif overlaps and depth < 4 then
					fadeInside(ch, pl, pr, pt, pb, depth + 1)
				end
			end
		end
	end
end
local function fadeBook(book)
	local pl, pr, pt, pb = rectOf(pane)
	if pl then fadeInside(book, pl, pr, pt, pb, 0) end
end
local function unfadeBook()
	for f, al in pairs(faded) do pcall(f.SetAlpha, f, al) end
	wipe(faded)
end

local showPane
function hidePane()
	if pane then pane:Hide() end
	unfadeBook()
	if tab then tab:SetChecked(false) end
end

-- eigenes Fenster nur noch für /kprof cd
local function makeAlone()
	if alone then return end
	alone = W.GameFrame({ name = "KaboomProfessionsCooldowns", title = "Berufs-Cooldowns", icon = CD.ICON, w = 360, h = 420 })
	alone:SetPoint("CENTER")
	alone:SetScript("OnDragStop", alone.StopMovingOrSizing)
	makeView(alone.inset)
	if UISpecialFrames then tinsert(UISpecialFrames, "KaboomProfessionsCooldowns") end
end
CD.MakeAlone = makeAlone

-- Seite „Cooldowns“ im Berufebuch: deckt den Inhalt unter der Titelleiste ab, wie ein Reiter des Spiels
function showPane(book)
	if not pane then
		pane = CreateFrame("Frame", "KaboomProfessionsCooldownPage", book)
		pane:EnableMouse(true)
		-- deckender Grund, damit nichts vom Buch durchscheint (seit 0.3.10)
		local base = pane:CreateTexture(nil, "BACKGROUND", nil, -8)
		base:SetAllPoints()
		base:SetColorTexture(0.09, 0.07, 0.05, 1)
		local bg = pane:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		if W.HasAtlas and W.HasAtlas("QuestLog-main-background") then
			bg:SetAtlas("QuestLog-main-background", false)
			local dim = pane:CreateTexture(nil, "BORDER")
			dim:SetAllPoints()
			dim:SetColorTexture(0, 0, 0, 0.55)
		else
			bg:SetColorTexture(0.1, 0.08, 0.06, 1)
		end
		makeView(pane)
		-- was das Spiel später wieder einblendet oder neu anlegt, ebenfalls ausblenden
		local acc = 0
		pane:HookScript("OnUpdate", function(self, el)
			acc = acc + el
			if acc < 0.5 then return end
			acc = 0
			if paneBook then
				for f in pairs(faded) do
					local okA, al = pcall(f.GetAlpha, f)
					if okA and type(al) == "number" and not secret(al) and al > 0 then pcall(f.SetAlpha, f, 0) end
				end
				pcall(fadeBook, paneBook)
			end
		end)
	end
	pane:SetParent(book)
	pane:ClearAllPoints()
	pane:SetPoint("TOPLEFT", book, "TOPLEFT", 8, -50)
	pane:SetPoint("BOTTOMRIGHT", book, "BOTTOMRIGHT", -8, 8)
	local okS, st = pcall(book.GetFrameStrata, book)
	if okS and type(st) == "string" then pane:SetFrameStrata(st) end
	pane:SetFrameLevel(math.min(topLevel(book) + 20, 9000))
	paneBook = book
	pane:Show()
	unfadeBook()
	fadeBook(book)
	tab:SetChecked(true)
	P.Call("Cooldowns anzeigen", CD.Refresh)
end

local function tabClick(self)
	local book = self.book
	if not book then return end
	if pane and pane:IsShown() then
		hidePane()
	else
		local ok, err = pcall(showPane, book)
		if not ok then
			P.Print("Cooldown-Seite konnte nicht öffnen: %s", tostring(err))
			if Kit.ReportError then Kit.ReportError(err, "Cooldown-Reiter", "KaboomProfessions", true) end
		end
	end
	if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
end

local function makeTab()
	tab = CreateFrame("CheckButton", "KaboomProfessionsCooldownTab", UIParent)
	tab:SetSize(32, 32)
	tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	tab:EnableMouse(true)
	tab.icon = tab:CreateTexture(nil, "ARTWORK")
	tab.icon:SetTexture(CD.ICON)
	tab.pool = {}
	tab:SetScript("OnClick", function(self) P.Call("Cooldown-Reiter", tabClick, self) end)
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Berufs-Cooldowns")
		GameTooltip:AddLine("Kaboom Professions: alle Charaktere", 1, 1, 1)
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Eigenschaften einer Grafik des Nachbar-Reiters lesen (alles geschützt; geheime Werte → nil)
local function clean(...)
	local n = select("#", ...)
	local t = { ... }
	for i = 1, n do if secret(t[i]) then return nil end end
	return t
end
local function texInfo(t, ox, oy, bsc)
	local okP, par = pcall(t.GetParent, t)
	if not okP or not usable(par) then return end
	local okR, l, b, w, h = pcall(t.GetRect, t)
	if not okR or secret(l) or secret(w) or not (l and w and w > 0 and h > 0) then return end
	local sc = par:GetEffectiveScale() or 1
	local info = {
		l = (l * sc - ox) / bsc, t = ((b + h) * sc - oy) / bsc,
		w = w * sc / bsc, h = h * sc / bsc,
	}
	local okL, layer, sub = pcall(t.GetDrawLayer, t)
	if okL and not secret(layer) then info.layer, info.sub = layer, (not secret(sub)) and sub or 0 end
	if t.GetAtlas then
		local okA, at = pcall(t.GetAtlas, t)
		if okA and type(at) == "string" and at ~= "" and not secret(at) then info.atlas = at end
	end
	local okT, file = pcall(t.GetTexture, t)
	if okT and file and not secret(file) then info.file = file end
	if not info.atlas and not info.file then return end
	local okC, c = pcall(function() return clean(t:GetTexCoord()) end)
	if okC and c and #c == 8 then info.coord = c end
	local okB, blend = pcall(t.GetBlendMode, t)
	if okB and type(blend) == "string" and not secret(blend) then info.blend = blend end
	local okV, v = pcall(function() return clean(t:GetVertexColor()) end)
	if okV and v and #v >= 3 then info.color = v end
	local okD, des = pcall(function() return t.IsDesaturated and t:IsDesaturated() end)
	if okD and des and not secret(des) then info.desat = true end
	return info
end
local function applyTex(tx, info)
	tx:ClearAllPoints()
	tx:SetPoint("TOPLEFT", tab, "TOPLEFT", info.l, info.t)
	tx:SetSize(info.w, info.h)
	if info.layer then pcall(tx.SetDrawLayer, tx, info.layer, info.sub or 0) end
	if info.atlas and W.HasAtlas and W.HasAtlas(info.atlas) then
		tx:SetAtlas(info.atlas, false)
	elseif info.file then
		tx:SetTexture(info.file)
	end
	if info.coord then pcall(tx.SetTexCoord, tx, unpack(info.coord)) end
	if info.blend then pcall(tx.SetBlendMode, tx, info.blend) end
	if info.color then pcall(tx.SetVertexColor, tx, info.color[1], info.color[2], info.color[3], info.color[4] or 1) end
	if tx.SetDesaturated then pcall(tx.SetDesaturated, tx, info.desat and true or false) end
	tx:Show()
end

-- Reiter genau wie der Nachbar-Reiter bauen (seit 0.3.10): alle Grafiken des letzten Reiters (Rahmen,
-- Hintergrund, Glanz) werden 1:1 übernommen, nur das Symbol ist die Taschenuhr. Ergebnis: Anzahl Grafiken.
local function shown(r)
	local ok, v = pcall(r.IsShown, r)
	return ok and not secret(v) and v
end
-- Glanz bei Maus und Häkchen wie beim Nachbarn (ohne Angaben: Standard-Glanz)
local function hilite(hl, ck)
	if hl and (hl.file or hl.atlas) then
		if hl.atlas then tab:SetHighlightAtlas(hl.atlas, hl.blend or "ADD") else tab:SetHighlightTexture(hl.file, hl.blend or "ADD") end
		local t = tab:GetHighlightTexture()
		if type(t) == "table" and t.ClearAllPoints then t:ClearAllPoints() t:SetPoint("TOPLEFT", tab, "TOPLEFT", hl.l, hl.t) t:SetSize(hl.w, hl.h) if hl.coord then pcall(t.SetTexCoord, t, unpack(hl.coord)) end end
	else
		tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local t = tab:GetHighlightTexture()
		if type(t) == "table" and t.ClearAllPoints then t:ClearAllPoints() t:SetAllPoints(tab.icon) end
	end
	if ck and (ck.file or ck.atlas) then
		if ck.atlas then tab:SetCheckedAtlas(ck.atlas) else tab:SetCheckedTexture(ck.file) end
		local t = tab:GetCheckedTexture()
		if type(t) == "table" and t.ClearAllPoints then t:ClearAllPoints() t:SetPoint("TOPLEFT", tab, "TOPLEFT", ck.l, ck.t) t:SetSize(ck.w, ck.h) if ck.coord then pcall(t.SetTexCoord, t, unpack(ck.coord)) end if ck.blend then pcall(t.SetBlendMode, t, ck.blend) end end
	else
		tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight", "ADD")
		local t = tab:GetCheckedTexture()
		if type(t) == "table" and t.ClearAllPoints then t:ClearAllPoints() t:SetAllPoints(tab.icon) end
	end
end

local function cloneTab(last, w, h, bsc)
	for _, tx in ipairs(tab.pool) do tx:Hide() end
	local L, _, T = rect(last)
	if not L then return 0 end
	local ox, oy = L, T -- links oben des Nachbarn (Bildschirm)
	local skip, special = {}, {}
	local iconInfo
	local srcs = { last }
	local okC, kids = pcall(function() return { last:GetChildren() } end)
	if okC then for _, k in ipairs(kids) do if usable(k) then srcs[#srcs + 1] = k end end end
	for _, src in ipairs(srcs) do
		for _, key in ipairs({ "Highlight", "Checked", "Pushed", "Normal" }) do
			local getter = src["Get" .. key .. "Texture"]
			if getter then
				local ok, t = pcall(getter, src)
				if ok and type(t) == "table" then
					skip[t] = true
					if key == "Normal" then
						if not iconInfo and shown(t) then iconInfo = texInfo(t, ox, oy, bsc) end
					elseif not special[key] then
						special[key] = texInfo(t, ox, oy, bsc)
					end
				end
			end
		end
		if not iconInfo then
			for _, f in ipairs({ "icon", "Icon", "IconTexture", "iconTexture" }) do
				local t = rawget(src, f)
				if type(t) == "table" and t.GetTexture and not skip[t] then
					skip[t] = true
					iconInfo = texInfo(t, ox, oy, bsc)
					break
				end
			end
		end
	end
	local list = {}
	for _, src in ipairs(srcs) do
		local okR, regs = pcall(function() return { src:GetRegions() } end)
		if okR then
			for _, r in ipairs(regs) do
				if not skip[r] and r.IsObjectType and r:IsObjectType("Texture") and shown(r) then
					local info = texInfo(r, ox, oy, bsc)
					if info then list[#list + 1] = info end
				end
			end
		end
	end
	-- Kein eindeutiges Symbol: die größte fast quadratische Grafik ohne Atlas auf ARTWORK
	if not iconInfo then
		local best, bi = 0
		for i, info in ipairs(list) do
			local q = info.w / info.h
			if not info.atlas and info.layer == "ARTWORK" and q > 0.8 and q < 1.25 and info.w * info.h > best
				and info.w <= w + 2 and info.h <= h + 2 then
				best, bi = info.w * info.h, i
			end
		end
		if bi then iconInfo = table.remove(list, bi) end
	end
	for i, info in ipairs(list) do
		local tx = tab.pool[i]
		if not tx then
			tx = tab:CreateTexture(nil, "BACKGROUND")
			tab.pool[i] = tx
		end
		applyTex(tx, info)
	end
	-- Symbol an der Stelle des Nachbar-Symbols
	tab.icon:ClearAllPoints()
	if iconInfo then
		tab.icon:SetPoint("TOPLEFT", tab, "TOPLEFT", iconInfo.l, iconInfo.t)
		tab.icon:SetSize(iconInfo.w, iconInfo.h)
		pcall(tab.icon.SetDrawLayer, tab.icon, iconInfo.layer or "ARTWORK", iconInfo.sub or 0)
		if iconInfo.coord then pcall(tab.icon.SetTexCoord, tab.icon, unpack(iconInfo.coord)) end
	else
		tab.icon:SetAllPoints()
		tab.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end
	tab.cloned = #list
	local okH = pcall(hilite, special.Highlight, special.Checked)
	if not okH then pcall(hilite) end
	return #list
end

-- Ersatz, wenn es keinen Nachbar-Reiter gibt bzw. nichts zu übernehmen war: Symbol mit Rand
local function layoutTab(w, h)
	tab:SetSize(w, h)
	local inset = math.floor(math.min(w, h) * 0.12 + 0.5)
	local tx = tab.pool[1]
	if not tx then tx = tab:CreateTexture(nil, "OVERLAY") tab.pool[1] = tx end
	tx:ClearAllPoints()
	tx:SetAllPoints()
	tx:SetDrawLayer("OVERLAY")
	tx:SetTexCoord(0, 1, 0, 1)
	if W.HasAtlas and W.HasAtlas("UI-HUD-ActionBar-IconFrame") then
		tx:SetAtlas("UI-HUD-ActionBar-IconFrame", false)
	else
		tx:SetTexture("Interface\\Buttons\\UI-Quickslot2")
		tx:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	end
	tx:Show()
	for i = 2, #tab.pool do tab.pool[i]:Hide() end
	tab.icon:ClearAllPoints()
	tab.icon:SetPoint("TOPLEFT", inset, -inset)
	tab.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	tab.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight", "ADD")
	for _, t in ipairs({ tab:GetHighlightTexture(), tab:GetCheckedTexture() }) do
		if type(t) == "table" and t.ClearAllPoints then t:ClearAllPoints() t:SetAllPoints(tab.icon) end
	end
	tab.cloned = 0
end

local hookedTabs = {}
local function placeTab(book)
	if not usable(book) then return end
	if not (P.opt and P.opt.cdTab) then
		if tab then tab:Hide() end
		return
	end
	if not tab then makeTab() end
	tab.book = book
	tab:SetParent(book) -- gleiche Schicht und Größe wie das Buch, verschwindet mit ihm
	tab:SetScale(1)
	local okS, st = pcall(book.GetFrameStrata, book)
	if okS and type(st) == "string" then tab:SetFrameStrata(st) end
	tab:ClearAllPoints()
	local tabs = sideTabs(book)
	local last = tabs[#tabs]
	local bsc = book:GetEffectiveScale() or 1
	local lvl = topLevel(book)
	if last then
		local l, r, t, b = rect(last)
		local w, h = (r - l) / bsc, (t - b) / bsc
		local gap = 4
		local prev = tabs[#tabs - 1]
		if prev then
			local _, _, _, pb = rect(prev)
			if pb then gap = math.max(0, (pb - t) / bsc) end
		end
		tab:SetSize(w, h)
		local okClone, n = pcall(cloneTab, last, w, h, bsc)
		if not okClone then CD.cloneErr = n end
		if not okClone or (n or 0) == 0 then layoutTab(w, h) end
		tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -gap)
		local okL, ll = pcall(last.GetFrameLevel, last)
		if okL and type(ll) == "number" and ll > lvl then lvl = ll end
	else
		layoutTab(36, 36)
		tab:SetPoint("TOPLEFT", book, "TOPRIGHT", 0, -48)
	end
	tab:SetFrameLevel(lvl + 2)
	tab:SetChecked(pane ~= nil and pane:IsShown())
	tab:Show()
	-- Klick auf einen anderen Reiter schließt unsere Seite
	for _, b in ipairs(tabs) do
		hookedTabsRef[b] = true
		if not hookedTabs[b] then
			hookedTabs[b] = true
			pcall(function()
				if b:HasScript("OnClick") then
					b:HookScript("OnClick", function() if pane and pane:IsShown() then hidePane() end end)
				end
			end)
		end
	end
end

local hookedBooks = {}
local function hookBook(book)
	if not book or hookedBooks[book] or not book.HookScript then return end
	hookedBooks[book] = true
	book:HookScript("OnShow", function(self)
		C_Timer.After(0.5, function() P.Call("Cooldowns lesen", CD.ScanSpellbook) end)
		C_Timer.After(0, function() P.Call("Cooldown-Reiter", placeTab, self) end)
		C_Timer.After(0.3, function() if self:IsShown() then P.Call("Cooldown-Reiter", placeTab, self) end end)
		C_Timer.After(1.2, function() if self:IsShown() then P.Call("Cooldown-Reiter", placeTab, self) end end)
	end)
	book:HookScript("OnHide", function(self)
		if paneBook == self then hidePane() end
		if tab and tab.book == self then tab:Hide() end
	end)
	if book:IsShown() then P.Call("Cooldown-Reiter", placeTab, book) end
end
-- Sieht ein Fenster wie das Berufebuch aus? (Name oder Titel „Berufe“, seit 0.3.3)
local function titleOf(f)
	local fs = rawget(f, "TitleText")
	local tc = rawget(f, "TitleContainer")
	if not fs and type(tc) == "table" then fs = rawget(tc, "TitleText") end
	if type(fs) == "table" and usable(fs) and type(fs.GetText) == "function" then
		local ok, t = pcall(fs.GetText, fs)
		if ok and type(t) == "string" and not secret(t) then return t end
	end
end
local BOOK_TITLES = {}
for _, key in ipairs({ "PROFESSIONS_BUTTON", "TRADE_SKILLS", "TRADESKILLS" }) do
	if type(_G[key]) == "string" then BOOK_TITLES[_G[key]] = true end
end
BOOK_TITLES["Berufe"], BOOK_TITLES["Professions"] = true, true
local function looksLikeBook(f)
	if not usable(f) or not (f.GetName and f.HookScript) or f == pane or f == alone or f == popup then return false end
	local name = f:GetName() or ""
	if name:find("^Kaboom") then return false end
	if name:find("ProfessionsBook") or name:find("SpellBook") or name:find("ProfessionBook") then return true end
	local t = titleOf(f)
	return t ~= nil and BOOK_TITLES[t] == true
end
CD.LooksLikeBook = looksLikeBook

local function hookBooks()
	if D and D.bookName then hookBook(_G[D.bookName]) end
	for _, name in ipairs(CD.BOOKS) do hookBook(_G[name]) end
end

-- Jedes Blizzard-Fenster, das über ShowUIPanel aufgeht, prüfen (findet das Buch auch unter fremdem Namen)
local function onPanel(f)
	if type(f) ~= "table" or hookedBooks[f] or not looksLikeBook(f) then return end
	local name = f:GetName()
	if D and name and name ~= "" then D.bookName = name end
	hookBook(f)
	C_Timer.After(0, function() if f:IsShown() then P.Call("Cooldown-Reiter", placeTab, f) end end)
end
if hooksecurefunc and _G.ShowUIPanel then
	hooksecurefunc("ShowUIPanel", function(f) P.Call("Cooldown-Reiter", onPanel, f) end)
end
-- Ersatz: alle Fenster direkt unter UIParent nach dem Buch absuchen (beim Einloggen und bei /kprof rahmen)
function CD.FindBook()
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if looksLikeBook(f) then onPanel(f) end
	end
end

-- oberster Rahmen unter UIParent
local function topOf(f)
	local guard = 0
	while usable(f) and f:GetParent() and f:GetParent() ~= UIParent and usable(f:GetParent()) and guard < 30 do
		f = f:GetParent()
		guard = guard + 1
	end
	return f
end

-- /kprof rahmen: was wurde gefunden (zur Fehlersuche). Mit der Maus über einem Reiter des Buchs
-- (z. B. dem Huhn) merkt es sich zusätzlich das Buch, an das der Reiter gehört.
function CD.Debug()
	P.Print("Kaboom Professions %s – Suche nach dem Berufebuch:", Kit.GetMeta and Kit.GetMeta("KaboomProfessions", "Version") or "?")
	local f = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
	if usable(f) and f ~= WorldFrame then
		local chain, x = {}, f
		for _ = 1, 8 do
			if not usable(x) or x == UIParent then break end
			chain[#chain + 1] = (x.GetName and x:GetName() or "?") .. "/" .. (x.GetObjectType and x:GetObjectType() or "?")
			x = x.GetParent and x:GetParent()
		end
		P.Print("Unter der Maus: %s", table.concat(chain, " < "))
		local top = topOf(f)
		local name = top and top.GetName and top:GetName()
		local isButton = f.IsObjectType and (f:IsObjectType("Button") or f:IsObjectType("CheckButton"))
		if D and isButton and f ~= tab and name and _G[name] == top and not name:find("^ChatFrame") then
			D.bookName = name
			P.Print("Gemerkt: Der Reiter kommt an |cffffd100%s|r.", name)
			hookBook(top)
			if top:IsShown() then P.Call("Cooldown-Reiter", placeTab, top) end
		end
	end
	local list = {}
	if D and D.bookName then list[#list + 1] = D.bookName end
	for _, n in ipairs(CD.BOOKS) do list[#list + 1] = n end
	for _, name in ipairs(list) do
		local book = _G[name]
		if book then
			local tabs = book:IsShown() and sideTabs(book) or {}
			P.Print("%s: %s, %d Reiter rechts gefunden", name, book:IsShown() and "offen" or "zu", #tabs)
			for i, b in ipairs(tabs) do
				local par = b:GetParent()
				P.Print("  %d. %s (%dx%d, gehört zu %s)", i, b:GetName() or "ohne Namen", b:GetWidth() or 0, b:GetHeight() or 0, par and par.GetName and par:GetName() or "?")
			end
			if tab and tab.cloned then P.Print("  Taschenuhr: %d Grafiken vom Nachbarn übernommen%s", tab.cloned, CD.cloneErr and (" (Fehler: " .. tostring(CD.cloneErr) .. ")") or "") end
		else
			P.Print("%s: nicht geladen", name)
		end
	end
	CD.FindBook()
	local open = {}
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if usable(f) and f:IsShown() and f:GetName() and (titleOf(f) or f:GetName():find("Book") or f:GetName():find("Profession")) then
			open[#open + 1] = f:GetName() .. (titleOf(f) and (" „" .. titleOf(f) .. "“") or "")
		end
	end
	if #open > 0 then P.Print("Offene Fenster: %s", table.concat(open, ", ", 1, math.min(#open, 8))) end
	if tab then
		P.Print("Taschenuhr-Reiter: %s, an %s", tab:IsVisible() and "sichtbar" or "versteckt", tab:GetParent() and tab:GetParent():GetName() or "?")
	else
		P.Print("Taschenuhr-Reiter: noch nicht angelegt (Buch nicht erkannt)")
	end
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------
local scanPending, bagPending
local function scanSoon(delay)
	if scanPending or not D then return end
	scanPending = true
	C_Timer.After(delay or 1, function()
		scanPending = nil
		P.Call("Cooldowns lesen", CD.Scan)
	end)
end
local function bagsSoon()
	if bagPending or not D or InCombatLockdown() then return end
	bagPending = true
	C_Timer.After(2, function()
		bagPending = nil
		P.Call("Cooldowns lesen", CD.ScanBags)
	end)
end

P:Listen("LOADED", function()
	local db = P.db
	db.cd = db.cd or {}
	D = db.cd
	D.chars = D.chars or {}
	D.ignore = D.ignore or {}
	-- Testeinträge von früher wegräumen
	for _, c in pairs(D.chars) do
		c.list = c.list or {}
		for key, e in pairs(c.list) do
			if e.test then c.list[key] = nil end
			if e.kind == "item" and CD.ITEMS[e.id] then e.out = CD.ITEMS[e.id].out end -- 0.3.9: Raffiniertes Tiefsteinsalz
		end
	end
end)

P:On("PLAYER_LOGIN", function()
	hookBooks()
	C_Timer.After(3, function() P.Call("Cooldown-Reiter", CD.FindBook) end)
	C_Timer.NewTicker(2, function() P.Call("Cooldowns prüfen", CD.Tick) end)
end)
P:On("PLAYER_ENTERING_WORLD", function()
	me()
	scanSoon(5)
	C_Timer.After(7, function() P.Call("Cooldowns lesen", CD.ScanSpellbook) end)
	C_Timer.After(6, bagsSoon)
end)
P:On("ADDON_LOADED", function(name)
	if type(name) == "string" and name:find("^Blizzard_") then P.Call("Cooldown-Reiter", hookBooks) end
end)
P:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
	if unit ~= "player" or not D or not spellID or secret(spellID) then return end
	C_Timer.After(1, function()
		local c = me()
		if not c then return end
		if ITEM_SPELL[spellID] then
			checkItem(c, ITEM_SPELL[spellID])
		else
			checkSpell(c, spellID, CD.SPELLS[spellID] ~= nil)
		end
	end)
end)
P:On("SPELL_UPDATE_COOLDOWN", function() scanSoon(1) end)
P:On("BAG_UPDATE_COOLDOWN", bagsSoon)
P:On("TRADE_SKILL_SHOW", function() C_Timer.After(1, function() P.Call("Cooldowns lesen", CD.ScanTrade) end) end)
P:On("TRADE_SKILL_LIST_UPDATE", function()
	if CD.tradePending then return end
	CD.tradePending = true
	C_Timer.After(1, function()
		CD.tradePending = nil
		P.Call("Cooldowns lesen", CD.ScanTrade)
	end)
end)
P:On("GET_ITEM_INFO_RECEIVED", function()
	if popup and popup:IsShown() and not CD.popupPending then
		CD.popupPending = true
		C_Timer.After(0.2, function() CD.popupPending = nil if popup:IsShown() then P.Call("Cooldown-Hinweis", CD.ShowFirst) end end)
	end
	if (pane and pane:IsVisible()) or (alone and alone:IsShown()) then
		if not CD.itemPending then
			CD.itemPending = true
			C_Timer.After(0.5, function() CD.itemPending = nil changed() end)
		end
	end
end)
