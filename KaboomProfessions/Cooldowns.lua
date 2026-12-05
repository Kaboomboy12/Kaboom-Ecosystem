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
-- Alle bekannten langen Cooldowns auf Forever (für „Kein Charakter“ unten auf der Seite, seit 0.3.11).
-- Quelle: Spiel-Tooltips (Salzstreuer 71 Std., Mondstoff 95 Std., Arkanit/Legionit 47 Std., Essenzen 23 Std.,
-- Eisen zu Gold / Mithril zu Echtsilber 1 Std.) plus Engagiertes Studium aus den Vermächtnissen.
CD.KNOWN = {
	{ kind = "item", id = 15846, prof = "Lederverarbeitung" },               -- Salzstreuer
	{ kind = "spell", id = 18560, prof = "Schneiderei" },                    -- Mondstoff
	{ kind = "spell", id = 17187, prof = "Alchemie" },                       -- Transmutieren: Arkanit
	{ names = { "Transmutieren: Legionit", "Transmute: Legionite" }, prof = "Alchemie", icon = "Interface\\Icons\\Trade_Alchemy" },
	{ kind = "spell", id = 17559, prof = "Alchemie" },
	{ kind = "spell", id = 17560, prof = "Alchemie" },
	{ kind = "spell", id = 17561, prof = "Alchemie" },
	{ kind = "spell", id = 17562, prof = "Alchemie" },
	{ kind = "spell", id = 17563, prof = "Alchemie" },
	{ kind = "spell", id = 17564, prof = "Alchemie" },
	{ kind = "spell", id = 17565, prof = "Alchemie" },
	{ kind = "spell", id = 17566, prof = "Alchemie" },
	{ kind = "spell", id = 11479, prof = "Alchemie" },
	{ kind = "spell", id = 11480, prof = "Alchemie" },
	{ names = { "Engagiertes Studium", "Dedicated Study" }, prof = "Vermächtnisse", icon = "Interface\\Icons\\INV_Misc_Book_09" },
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

-- Name/Symbol eines Eintrags aus CD.KNOWN
function CD.KnownLabel(k)
	if k.kind == "item" then
		local n = Kit.ItemName(k.id)
		if not n then Kit.RequestItem(k.id) end
		return n or ("Gegenstand " .. k.id)
	elseif k.kind == "spell" then
		return spellName(k.id) or ("Zauber " .. k.id)
	end
	return k.names[1]
end
function CD.KnownIcon(k)
	return (k.kind == "item" and Kit.ItemIcon(k.id)) or (k.kind == "spell" and spellIcon(k.id)) or k.icon or CD.ICON
end
-- Hat irgendein Charakter diesen Cooldown schon?
function CD.HasAnyone(k)
	for _, c in pairs(D.chars) do
		if k.kind == "item" and c.list["i" .. k.id] then return true end
		if k.kind == "spell" and c.list["s" .. k.id] then return true end
		if k.names then
			for _, e in pairs(c.list) do
				if not e.test then
					local l = CD.Label(e)
					for _, n in ipairs(k.names) do if l == n or e.name == n then return true end end
				end
			end
		end
	end
	return false
end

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
	-- Bekannte Cooldowns, die (noch) kein Charakter hat
	local missing = {}
	for _, k in ipairs(CD.KNOWN) do
		if not CD.HasAnyone(k) then missing[#missing + 1] = { missing = true, k = k } end
	end
	if #missing > 0 then
		out[#out + 1] = { head = true, missingHead = true }
		for _, r in ipairs(missing) do out[#out + 1] = r end
	end
	return out, #chars
end

local function rowMenu(row)
	local d = row.data
	if not d or d.missing or d.missingHead then return end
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
		if d.missingHead then
			GameTooltip:AddLine("Kein Charakter")
			GameTooltip:AddLine("Diese Cooldowns kennt das Addon, aber keiner deiner Charaktere hat sie bisher benutzt oder gelernt.", 1, 1, 1, true)
			GameTooltip:Show()
			return
		elseif d.missing then
			local k = d.k
			if k.kind == "item" then GameTooltip:SetItemByID(k.id)
			elseif k.kind == "spell" and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(k.id)
			else GameTooltip:AddLine(k.names[1]) end
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine("Beruf:", k.prof or "?", 1, 0.82, 0, 1, 1, 1)
			GameTooltip:AddLine("Noch bei keinem Charakter.", 0.6, 0.6, 0.6)
			GameTooltip:Show()
			return
		elseif d.head then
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
	if d.missingHead then
		row.icon:Hide()
		row.name:ClearAllPoints()
		row.name:SetPoint("LEFT", 6, 0)
		row.name:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
		row.name:SetFontObject("GameFontNormal")
		row.name:SetText(GREY .. "Kein Charakter|r")
		row.time:SetText("")
		return
	elseif d.missing then
		row.icon:Show()
		row.icon:SetTexture(CD.KnownIcon(d.k))
		row.icon:SetDesaturated(true)
		row.name:ClearAllPoints()
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.name:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
		row.name:SetFontObject("GameFontDisable")
		row.name:SetText(CD.KnownLabel(d.k))
		row.time:SetText(GREY .. (d.k.prof or "") .. "|r")
		return
	end
	row.icon:SetDesaturated(false)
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
-- Reiter „Cooldowns“ im Berufefenster (seit 0.3.11 direkt am echten Fenster)
-- Forever (Spielart „Camelot“): Das Berufebuch ist `ProfessionsFrame` aus Blizzard_Professions. Reiter rechts:
-- ProfessionsOverviewTab + rightProfessionTabs (Vorlage LargeSideTabButtonTemplate, Klick über OnMouseUp),
-- Seiten: CraftingPage und BookPage. Jeder Reiter-Klick endet in ProfessionsFrame:RightTabSelected(tab).
-- Unser Reiter nutzt dieselbe Vorlage (sieht genau gleich aus). Unsere Seite liegt über den Seiten des Spiels,
-- die solange nur unsichtbar (Alpha 0) sind: kein Hide, nichts in Blizzard-Tabellen schreiben → kein Taint.
---------------------------------------------------------------------------
local tab, pane, frame
local hidePane
local saved = {}

local function shown(r)
	local ok, v = pcall(r.IsShown, r)
	return ok and not secret(v) and v
end

-- Höchste Ebene unter einem Rahmen (Kinder bis Tiefe 10), damit die Seite über allem im Fenster liegt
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

local function blizzTabs()
	local list = {}
	if not frame then return list end
	local o = rawget(frame, "ProfessionsOverviewTab")
	if o then list[#list + 1] = o end
	local r = rawget(frame, "rightProfessionTabs")
	if type(r) == "table" then for _, t in ipairs(r) do list[#list + 1] = t end end
	return list
end
CD.BlizzTabs = blizzTabs

-- Seiten des Spiels und deren Auswahl-Leuchten unsichtbar bzw. wieder sichtbar
local PAGES = { "CraftingPage", "BookPage" }
local function setGamePages(alpha)
	if not frame then return end
	for _, key in ipairs(PAGES) do
		local pg = rawget(frame, key)
		if type(pg) == "table" and pg.SetAlpha then pcall(pg.SetAlpha, pg, alpha) end
	end
	for _, t in ipairs(blizzTabs()) do
		local sel = rawget(t, "SelectedTexture")
		if type(sel) == "table" and sel.SetAlpha then pcall(sel.SetAlpha, sel, alpha) end
	end
end

local function titleText()
	local ok, fs = pcall(function() return frame:GetTitleText() end)
	if ok and type(fs) == "table" and fs.GetText then return fs end
end
local function portrait()
	local ok, p = pcall(function() return frame:GetPortrait() end)
	if ok and type(p) == "table" and p.GetTexture then return p end
end
local function setPortrait(p, tex)
	if SetPortraitToTexture then
		if pcall(SetPortraitToTexture, p, tex) then return end
	end
	pcall(p.SetTexture, p, tex)
end

local function setTitle()
	local fs, p = titleText(), portrait()
	if fs then
		local okT, t = pcall(fs.GetText, fs)
		saved.title = okT and not secret(t) and t or nil
		fs:SetText("Berufs-Cooldowns")
	end
	if p then
		local okP, tex = pcall(p.GetTexture, p)
		saved.portrait = okP and not secret(tex) and tex or nil
		setPortrait(p, CD.ICON)
		local okN, now = pcall(p.GetTexture, p)
		saved.ours = okN and now or nil
	end
end
-- nur zurücksetzen, wenn das Spiel inzwischen nichts Eigenes gesetzt hat (z. B. „Berufe“ beim Übersichts-Reiter)
local function restoreTitle()
	local fs, p = titleText(), portrait()
	if fs and saved.title then
		local okT, t = pcall(fs.GetText, fs)
		if okT and t == "Berufs-Cooldowns" then fs:SetText(saved.title) end
	end
	if p and saved.portrait then
		local okN, now = pcall(p.GetTexture, p)
		if okN and now == saved.ours then setPortrait(p, saved.portrait) end
	end
	wipe(saved)
end

function hidePane()
	local was = pane and pane.open
	if pane then pane:Hide() pane.open = nil end
	if tab and tab.SetChecked then pcall(tab.SetChecked, tab, false) end
	if was then
		setGamePages(1)
		restoreTitle()
	end
end
CD.HidePane = hidePane

local function makePane()
	pane = CreateFrame("Frame", "KaboomProfessionsCooldownPage", frame)
	pane:EnableMouse(true)
	pane:EnableMouseWheel(true)
	-- kein eigener Grund: Durch die Seite sieht man den Hintergrund des Berufefensters (wie die Übersicht)
	makeView(pane)
	pane:Hide()
end

local function showPane()
	if not frame then return end
	if not pane then makePane() end
	pane:ClearAllPoints()
	pane:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -58)
	pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 6)
	pane:SetFrameLevel(math.min(topLevel(frame) + 20, 9000))
	setGamePages(0)
	if not pane.open then setTitle() end
	pane.open = true
	pane:Show()
	pcall(tab.SetChecked, tab, true)
	P.Call("Cooldowns anzeigen", CD.Refresh)
end
CD.ShowPane = showPane

local function tabClick()
	if pane and pane.open then return end -- wie die Reiter des Spiels: nochmal klicken ändert nichts
	local ok, err = pcall(showPane)
	if not ok then
		P.Print("Cooldown-Seite konnte nicht öffnen: %s", tostring(err))
		if Kit.ReportError then Kit.ReportError(err, "Cooldown-Reiter", "KaboomProfessions", true) end
	end
end

local function makeTab()
	local ok, t = pcall(CreateFrame, "Frame", "KaboomProfessionsCooldownTab", frame, "LargeSideTabButtonTemplate")
	if not ok or not t then
		P.Print("Cooldown-Reiter: Vorlage des Spiels fehlt (%s).", tostring(t))
		return
	end
	tab = t
	tab.tooltipText = "Berufs-Cooldowns"
	if tab.Icon then
		tab.Icon:SetTexture(CD.ICON)
		if tab.SetFillToInterior then
			pcall(tab.SetFillToInterior, tab, true) -- wie die Berufe-Reiter (Symbol füllt das Innere)
		else
			tab.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
			tab.Icon:SetSize(50, 50)
		end
	end
	if tab.SetCustomOnMouseUpHandler then
		tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
			if button == "LeftButton" and upInside then P.Call("Cooldown-Reiter", tabClick) end
		end)
	else
		tab:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then P.Call("Cooldown-Reiter", tabClick) end end)
	end
	pcall(tab.SetChecked, tab, false)
end

-- Reiter unter den letzten sichtbaren Reiter des Spiels (gleicher Abstand wie dort: 2)
local function placeTab()
	if not frame then return end
	if not (P.opt and P.opt.cdTab) then
		if tab then tab:Hide() end
		hidePane()
		return
	end
	if not tab then makeTab() end
	if not tab then return end
	local last
	for _, t in ipairs(blizzTabs()) do if shown(t) then last = t end end
	tab:ClearAllPoints()
	if last then
		tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2)
	else
		tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -60)
	end
	tab:Show()
end
CD.PlaceTab = placeTab

local function attach()
	local f = _G.ProfessionsFrame
	if frame or type(f) ~= "table" or not usable(f) then return end
	frame = f
	if type(rawget(f, "RightTabSelected")) == "function" or f.RightTabSelected then
		hooksecurefunc(f, "RightTabSelected", function(_, t) if t ~= tab then P.Call("Cooldown-Reiter", hidePane) end end)
	end
	if f.RefreshRightTabs then
		hooksecurefunc(f, "RefreshRightTabs", function() P.Call("Cooldown-Reiter", placeTab) end)
	end
	if f.SelectBookPage then
		hooksecurefunc(f, "SelectBookPage", function() P.Call("Cooldown-Reiter", hidePane) end)
	end
	f:HookScript("OnShow", function()
		P.Call("Cooldown-Reiter", placeTab)
		C_Timer.After(0.5, function() P.Call("Cooldowns lesen", CD.ScanSpellbook) end)
	end)
	f:HookScript("OnHide", function() P.Call("Cooldown-Reiter", hidePane) end)
	placeTab()
end
CD.Attach = attach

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

-- /kprof rahmen: Stand der Anbindung (zur Fehlersuche)
function CD.Debug()
	P.Print("Kaboom Professions %s – Berufefenster:", Kit.GetMeta and Kit.GetMeta("KaboomProfessions", "Version") or "?")
	if not _G.ProfessionsFrame then
		P.Print("ProfessionsFrame noch nicht geladen (einmal das Berufefenster öffnen).")
		return
	end
	attach()
	local n = 0
	for _, t in ipairs(blizzTabs()) do if shown(t) then n = n + 1 end end
	P.Print("ProfessionsFrame %s, %d Reiter sichtbar", shown(frame) and "offen" or "zu", n)
	if tab then
		P.Print("Taschenuhr-Reiter: %s, Seite %s", shown(tab) and "sichtbar" or "versteckt", pane and pane:IsShown() and "offen" or "zu")
	else
		P.Print("Taschenuhr-Reiter: noch nicht angelegt")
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
	P.Call("Cooldown-Reiter", CD.Attach)
	C_Timer.NewTicker(2, function() P.Call("Cooldowns prüfen", CD.Tick) end)
end)
P:On("PLAYER_ENTERING_WORLD", function()
	me()
	scanSoon(5)
	C_Timer.After(7, function() P.Call("Cooldowns lesen", CD.ScanSpellbook) end)
	C_Timer.After(6, bagsSoon)
end)
P:On("ADDON_LOADED", function(name)
	if name == "Blizzard_Professions" then P.Call("Cooldown-Reiter", CD.Attach) end
end)
P:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
	-- zuerst auf geschützte Werte prüfen, erst dann vergleichen (seit 0.3.12)
	if secret(unit) or secret(spellID) or unit ~= "player" or not D or not spellID then return end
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
