-- Kaboom Abenteurerrucksack: Packlisten für Raids und Abenteuer.
-- Listen mit Gegenständen und Wunschmenge, Zählung in Taschen, Bank und Post (gekauft, noch nicht abgeholt),
-- Rezepte (gelernt beim Öffnen des Berufefensters) für „Zutaten kaufen“.
-- Bank.lua holt Fehlendes aus der Bank, Shop.lua kauft am AH (ein Klick des Spielers pro Kauf).
-- Spricht mit niemandem: keine Addon-Nachrichten, kein Chat an andere, keine Post.
local Kit = KaboomKit
local ADDON = ...
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 2 or not (Kit.W and Kit.W.GameFrame) then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local B = Kit.NewAddon(ADDON, {
	title = "Kaboom Abenteurerrucksack",
	desc = "Packliste für Raids und Abenteuer: an der Bank alles mit einem Klick holen, am AH das Fehlende kaufen.",
	icon = "Interface\\Icons\\INV_Misc_Bag_08",
	open = function() KaboomBackpack:Toggle() end,
})
_G.KaboomBackpack = B

local OPT_DEFAULTS = {
	button = true,    -- Knopf an der Minikarte
	autoBank = true,  -- an der Bank von selbst öffnen (seit 0.7.3 immer, nicht nur wenn etwas zu holen ist)
	autoAH = true,    -- am AH von selbst öffnen (Seite Einkaufen), wenn etwas fehlt
	mode = "ready",   -- Einkaufen: "ready" = fertige Sachen, "mats" = Zutaten zum Herstellen
}
local POST_KEEP = 7 * 86400 -- gekaufte Sachen in der Post so lange mitzählen

---------------------------------------------------------------------------
-- Zählen
---------------------------------------------------------------------------
local GIC = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
local function gic(id, ...)
	if not (GIC and id) then return 0 end
	local ok, v = pcall(GIC, id, ...)
	return ok and tonumber(v) or 0
end
-- Taschen: eigene Zählung (Bank.lua, bei jeder Taschenänderung), sonst die Spielzählung
function B:Bags(id)
	local c = self.bagCount
	if c then return c[id] or 0 end
	return gic(id)
end
-- Bank: beim letzten Bankbesuch gemerkt (db.bank, je Charakter + Kriegsmeute), sonst die Spielzählung
function B:BankCount(id)
	local key = self.CharKey and self:CharKey()
	local mine = key and self.db and self.db.bank[key]
	if mine then
		local acct = self.db.bank["#Kriegsmeute"]
		return (mine.items[id] or 0) + (acct and acct.items[id] or 0)
	end
	local bags = gic(id)
	local all = math.max(gic(id, true), gic(id, true, false, true), gic(id, true, false, true, true))
	return math.max(0, all - bags)
end
function B:BankKnown() return self.db and self.db.bank[self:CharKey()] ~= nil end
function B:CharKey() return UnitGUID and UnitGUID("player") or ((UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")) end
function B:Post(id)
	local p = self.db and self.db.post[id]
	return p and p.n or 0
end
function B:AddPost(id, n)
	local post = self.db.post
	local p = post[id] or { n = 0 }
	p.n, p.at, p.bags = p.n + n, time(), self:Bags(id)
	post[id] = p
	self:Fire("CHANGED")
end
-- Was in den Taschen dazukommt, ist (vermutlich) aus der Post: dort abziehen
local function settlePost()
	local post, now, changed = B.db.post, time(), false
	for id, p in pairs(post) do
		local bags = B:Bags(id)
		if bags > (p.bags or bags) then
			p.n = p.n - (bags - p.bags)
			changed = true
		end
		p.bags = bags
		if p.n <= 0 or now - (p.at or 0) > POST_KEEP then
			post[id] = nil
			changed = true
		end
	end
	return changed
end

---------------------------------------------------------------------------
-- Listen: db.lists = { { name, items = { { id, want } } } }, db.cur
---------------------------------------------------------------------------
function B:List() return self.db.lists[self.db.cur] or self.db.lists[1] end
function B:Lists() return self.db.lists end
function B:SelectList(i)
	if self.db.lists[i] then self.db.cur = i end
	self:Fire("CHANGED")
end
function B:NewList(name)
	name = strtrim(name or "")
	if name == "" then name = "Liste " .. (#self.db.lists + 1) end
	local lists = self.db.lists
	lists[#lists + 1] = { name = name, items = {} }
	self.db.cur = #lists
	self:Fire("CHANGED")
	return lists[#lists]
end
function B:CopyList(i)
	local src = self.db.lists[i or self.db.cur]
	if not src then return end
	local copy = self:NewList(src.name .. " (Kopie)")
	for _, e in ipairs(src.items) do copy.items[#copy.items + 1] = { id = e.id, want = e.want } end
	self:Fire("CHANGED")
end
function B:RenameList(i, name)
	name = strtrim(name or "")
	local l = self.db.lists[i]
	if l and name ~= "" then l.name = name end
	self:Fire("CHANGED")
end
function B:DeleteList(i)
	local lists = self.db.lists
	if not lists[i] then return end
	local gone = table.remove(lists, i)
	-- Papierkorb (seit 0.7.1): gelöschte Rucksäcke lassen sich zurückholen
	local trash = self.db.trash
	table.insert(trash, 1, { list = gone, at = time() })
	for k = #trash, 11, -1 do trash[k] = nil end
	if #lists == 0 then lists[1] = { name = "Raid", items = {} } end
	if self.db.cur > #lists then self.db.cur = #lists end
	self:Fire("CHANGED")
end

function B:Entry(id)
	for i, e in ipairs(self:List().items) do
		if e.id == id then return e, i end
	end
end

-- Schrittweite für Plus/Minus: Essen, Munition usw. in ganzen Stapeln, Tränke und Fläschchen einzeln
function B:StackSize(id)
	local s = C_Item and C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id)
	if not s and Kit.GetItemInfo then s = select(8, Kit.GetItemInfo(id)) end
	return tonumber(s) or 1
end
function B:Step(id)
	local e = self:Entry(id)
	local cat = (e and e.cat and self.CAT_BY_NAME[e.cat]) or (self.CAT_OF and self.CAT_OF[id])
	local step = cat and cat.step or 1
	if step == "stack" then
		local s = self:StackSize(id)
		return (s and s > 1) and s or 20
	end
	return step
end

function B:Add(id, want)
	if not id then return end
	Kit.RequestItem(id)
	local e = self:Entry(id)
	if e then
		if want then e.want = want end
	else
		local items = self:List().items
		e = { id = id, cat = self:GuessCategory(id) }
		self:IndexItem(id)
		self:Learn(id)
		items[#items + 1] = e
		e.want = want or self:Step(id)
	end
	self:Fire("CHANGED")
end
function B:Remove(id)
	local _, i = self:Entry(id)
	if i then table.remove(self:List().items, i) end
	self:Fire("CHANGED")
end
-- dir = +1/-1, times = Anzahl Schritte (Umschalt = 5)
function B:Change(id, dir, times)
	local e = self:Entry(id)
	if not e then return end
	local step = self:Step(id)
	local v = e.want + dir * step * (times or 1)
	-- krumme Mengen beim ersten Schritt auf den Stapel runden
	if step > 1 and e.want % step ~= 0 then
		v = dir > 0 and (math.floor(e.want / step) + (times or 1)) * step or (math.ceil(e.want / step) - (times or 1)) * step
	end
	e.want = math.max(0, v)
	self:Fire("CHANGED")
end
-- „Immer behalten“ gilt seit 0.7.4 für alle Rucksäcke gleich (db.keep[itemID] = Menge)
function B:Keep(id) return (self.db and self.db.keep[id]) or 0 end
function B:SetKeep(id, n)
	n = math.max(0, math.floor(tonumber(n) or 0))
	self.db.keep[id] = n > 0 and n or nil
	self:Fire("CHANGED")
end
function B:SetWant(id, n)
	local e = self:Entry(id)
	if e then e.want = math.max(0, math.floor(tonumber(n) or 0)) end
	self:Fire("CHANGED")
end

---------------------------------------------------------------------------
-- Kategorien (Tränke, Fläschchen, Buff-Essen …): aus den Vorschlägen, sonst aus der Art des Gegenstands.
-- Jeder Eintrag merkt sich seine Kategorie (e.cat) und kann umsortiert werden.
---------------------------------------------------------------------------
local OTHER = "Sonstiges"
function B:GuessCategory(id)
	local cat = self.CAT_OF[id]
	if cat then return cat.name end
	local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
	local classID, subID
	if instant then
		local ok, _, _, _, _, _, c, s = pcall(instant, id)
		if ok then classID, subID = c, s end
	end
	if classID == 6 then return "Munition" end
	if classID == 5 then return "Reagenzien" end
	if classID == 0 then
		if subID == 1 then return "Tränke" end
		if subID == 2 then return "Elixiere" end
		if subID == 3 then return "Fläschchen" end
		if subID == 5 then return "Essen & Trinken" end
		if subID == 6 then return "Waffenöle & Steine" end
		if subID == 7 then return "Verbände & Sprengstoff" end
	end
	return OTHER
end
function B:CategoryOf(e)
	if not e.cat or not self.CAT_BY_NAME[e.cat] then e.cat = self:GuessCategory(e.id) end
	return e.cat
end
function B:SetCategory(id, cat)
	local e = self:Entry(id)
	if e and self.CAT_BY_NAME[cat] then e.cat = cat end
	self:Fire("CHANGED")
end
function B:ToggleCollapsed(cat)
	self.db.collapsed[cat] = not self.db.collapsed[cat] or nil
	self:Fire("CHANGED")
end

-- Packliste mit Überschriften: { head = Kategorie, n, missing, collapsed } und darunter die Einträge
function B:Grouped()
	local by = {}
	for _, s in ipairs(self:Statuses()) do
		local cat = s.cat
		by[cat] = by[cat] or {}
		table.insert(by[cat], s)
	end
	local out = {}
	for _, cat in ipairs(self.CATS) do
		local list = by[cat]
		if list then
			local missing = 0
			for _, s in ipairs(list) do if s.missing > 0 then missing = missing + 1 end end
			local collapsed = self.db.collapsed[cat] and true or false
			out[#out + 1] = { head = cat, n = #list, missing = missing, collapsed = collapsed }
			if not collapsed then
				table.sort(list, function(a, b)
					local na, nb = Kit.ItemName(a.id) or "", Kit.ItemName(b.id) or ""
					if na ~= nb then return na < nb end
					return a.id < b.id
				end)
				for _, s in ipairs(list) do out[#out + 1] = s end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Lernen: Was du mindestens zweimal einpackst und das nicht in den Vorschlägen steht,
-- kommt im Auswahlfenster unter „Oft mitgenommen“ dazu (db.usage, db.learned).
---------------------------------------------------------------------------
B.LEARN_AFTER = 2
function B:Learn(id)
	if not self.db or self.CAT_OF[id] then return end
	local u = self.db.usage
	u[id] = (u[id] or 0) + 1
	if u[id] >= self.LEARN_AFTER and not self.db.learned[id] then
		self.db.learned[id] = time()
		self.Print("%s steht jetzt in den Vorschlägen (oft mitgenommen).", Kit.ColoredName(id))
	end
end
function B:Learned()
	local out = {}
	for id in pairs(self.db.learned) do out[#out + 1] = id end
	table.sort(out, function(a, b) return (Kit.ItemName(a) or "") < (Kit.ItemName(b) or "") end)
	return out
end
function B:Unlearn(id)
	self.db.learned[id] = nil
	self.db.usage[id] = nil
	self:Fire("CHANGED")
end

-- Stand eines Eintrags: { id, want, bags, bank, post, missing (nach Taschen und Post), fromBank }
function B:Status(e)
	local s = { id = e.id, want = e.want, cat = self:CategoryOf(e), bags = self:Bags(e.id), bank = self:BankCount(e.id), post = self:Post(e.id) }
	s.missing = math.max(0, e.want - s.bags - s.post)
	s.fromBank = math.min(s.missing, s.bank)
	s.short = s.missing - s.fromBank -- fehlt auch nach der Bank noch
	s.keep = self:Keep(e.id) -- „Immer behalten“ (seit 0.7.0): bleibt beim Einlagern in den Taschen
	return s
end
function B:Statuses()
	local out = {}
	for _, e in ipairs(self:List().items) do out[#out + 1] = self:Status(e) end
	return out
end

---------------------------------------------------------------------------
-- Rezepte: db.recipes[itemID] = { m = hergestellte Menge, r = { { id, n } }, p = Beruf }
-- gelernt beim Öffnen des Berufefensters (jeder Charakter, alle Berufe), account-weit gespeichert
---------------------------------------------------------------------------
local function idOf(link) return link and tonumber(tostring(link):match("item:(%d+)")) end
local function made(lo, hi)
	lo, hi = tonumber(lo) or 1, tonumber(hi) or tonumber(lo) or 1
	if lo < 1 then lo = 1 end
	if hi < lo then hi = lo end
	return (lo + hi) / 2
end

function B:Recipe(id) return self.db.recipes[id] end

local function store(out, m, reagents, prof)
	if not out or #reagents == 0 then return 0 end
	B.db.recipes[out] = { m = m, r = reagents, p = prof }
	return 1
end

local function learnModern()
	local T = C_TradeSkillUI
	if not (T and T.GetAllRecipeIDs and T.GetRecipeSchematic) then return 0 end
	local ok, ids = pcall(T.GetAllRecipeIDs)
	if not ok or type(ids) ~= "table" then return 0 end
	local prof
	if T.GetBaseProfessionInfo then
		local okp, info = pcall(T.GetBaseProfessionInfo)
		prof = okp and info and info.professionName
	end
	local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
	local n = 0
	for _, rid in ipairs(ids) do
		local learned = true
		if T.GetRecipeInfo then
			local oki, info = pcall(T.GetRecipeInfo, rid)
			learned = not (oki and info and info.learned == false)
		end
		local oks, sch = pcall(T.GetRecipeSchematic, rid, false)
		if learned and oks and sch and sch.outputItemID and sch.outputItemID > 0 then
			local r = {}
			for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
				local isBasic = basic == nil or slot.reagentType == nil or slot.reagentType == basic
				local rg = slot.reagents and slot.reagents[1]
				if isBasic and slot.required ~= false and rg and rg.itemID then
					r[#r + 1] = { id = rg.itemID, n = slot.quantityRequired or 1 }
				end
			end
			n = n + store(sch.outputItemID, made(sch.quantityMin, sch.quantityMax), r, prof)
		end
	end
	return n
end

local function learnTrade()
	if not (GetNumTradeSkills and GetTradeSkillInfo) then return 0 end
	local prof = GetTradeSkillLine and GetTradeSkillLine()
	local n = 0
	for i = 1, GetNumTradeSkills() or 0 do
		local _, kind = GetTradeSkillInfo(i)
		if kind and kind ~= "header" and kind ~= "subheader" then
			local out = idOf(GetTradeSkillItemLink and GetTradeSkillItemLink(i))
			local r = {}
			for k = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0) do
				local _, _, count = GetTradeSkillReagentInfo(i, k)
				local id = idOf(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, k))
				if id then r[#r + 1] = { id = id, n = count or 1 } end
			end
			n = n + store(out, made(GetTradeSkillNumMade and GetTradeSkillNumMade(i)), r, prof)
		end
	end
	return n
end

local function learnCraft()
	if not (GetNumCrafts and GetCraftInfo) then return 0 end
	local prof = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()
	local n = 0
	for i = 1, GetNumCrafts() or 0 do
		local _, _, kind = GetCraftInfo(i)
		if kind and kind ~= "header" then
			local out = idOf(GetCraftItemLink and GetCraftItemLink(i))
			local r = {}
			for k = 1, (GetCraftNumReagents and GetCraftNumReagents(i) or 0) do
				local _, _, count = GetCraftReagentInfo(i, k)
				local id = idOf(GetCraftReagentItemLink and GetCraftReagentItemLink(i, k))
				if id then r[#r + 1] = { id = id, n = count or 1 } end
			end
			n = n + store(out, 1, r, prof)
		end
	end
	return n
end

local learnSoon, learnedAt = false, -100
local function learnLater(fn)
	if learnSoon or GetTime() - learnedAt < 10 then return end -- Listen-Ereignisse kommen oft: höchstens alle 10 s
	learnSoon = true
	learnedAt = GetTime()
	C_Timer.After(1, function()
		learnSoon = false
		if B.Call("Rezepte", fn) then B:Fire("CHANGED") end
	end)
end
B:On("TRADE_SKILL_SHOW", function() learnedAt = -100 learnLater(function() learnModern() learnTrade() end) end)
B:On("TRADE_SKILL_LIST_UPDATE", function() learnLater(function() learnModern() learnTrade() end) end)
B:On("TRADE_SKILL_UPDATE", function() learnLater(learnTrade) end)
B:On("CRAFT_SHOW", function() learnedAt = -100 learnLater(learnCraft) end)
B:On("CRAFT_UPDATE", function() learnLater(learnCraft) end)

---------------------------------------------------------------------------
-- Einkaufsliste
-- mode "ready": fehlende Sachen selbst; "mats": für Sachen mit bekanntem Rezept die Zutaten.
-- Was in der Bank liegt, zählt als vorhanden (erst holen, dann kaufen).
-- Ergebnis: { { id, n (zu kaufen), need, have, vendor = Händlerpreis|nil, for = { Namen } } }
---------------------------------------------------------------------------
function B:ShoppingList(mode)
	mode = mode or self.opt.mode
	local need, order, forWhat = {}, {}, {}
	local function want(id, n, label)
		if n <= 0 then return end
		if not need[id] then
			need[id] = 0
			order[#order + 1] = id
		end
		need[id] = need[id] + n
		if label then
			forWhat[id] = forWhat[id] or {}
			table.insert(forWhat[id], label)
		end
	end
	for _, s in ipairs(self:Statuses()) do
		local r = mode == "mats" and self:Recipe(s.id)
		if s.short > 0 and r then
			local crafts = math.ceil(s.short / math.max(1, r.m or 1))
			for _, rg in ipairs(r.r) do want(rg.id, rg.n * crafts, s.id) end
		elseif s.short > 0 then
			want(s.id, s.short)
		end
	end
	local out = {}
	for _, id in ipairs(order) do
		local onList = self:Entry(id)
		local have = onList and 0 or (self:Bags(id) + self:Post(id) + self:BankCount(id))
		local n = need[id] - have
		if n > 0 then
			out[#out + 1] = { id = id, n = n, need = need[id], have = have, vendor = Kit.VendorBuy and Kit.VendorBuy(id), ["for"] = forWhat[id] }
		end
	end
	return out
end

-- grobe Kosten der Einkaufsliste: Summe, Anzahl ohne Preis
function B:Estimate(list)
	local sum, unknown = 0, 0
	for _, l in ipairs(list) do
		local p = l.vendor or Kit.Price(l.id)
		if p then sum = sum + p * l.n else unknown = unknown + 1 end
	end
	return sum, unknown
end

---------------------------------------------------------------------------
-- Vorschläge beim Tippen: Namen aus Vorschlägen, allen Listen, Rezepten, Taschen/Bank
-- und (falls geladen) allen Gegenständen mit Preisen aus Kaboom Capital / Capital Lite.
---------------------------------------------------------------------------
-- Sparsam: Der Index wird einmal aufgebaut, wenn das Eingabefeld den Fokus bekommt (nicht beim Tippen).
-- Kleine Quellen sofort, die vielen Capital-Gegenstände in Häppchen über mehrere Bilder verteilt.
-- Beim Tippen werden keine Gegenstandsdaten nachgeladen; eine längere Eingabe sucht nur in den
-- Treffern der kürzeren weiter.
local index = { list = {}, seen = {}, version = 0 }
local CHUNK = 400
local feeder = CreateFrame("Frame")
feeder:Hide()

local function addName(id, prio, request)
	if type(id) ~= "number" or index.seen[id] then return end
	local name = Kit.ItemName(id)
	if not name then
		if request then Kit.RequestItem(id) index.retry = true end
		return
	end
	index.seen[id] = true
	index.list[#index.list + 1] = { id = id, name = name, low = Kit.NormName(name), prio = prio }
	index.version = index.version + 1
end
B.IndexItem = function(_, id) addName(id, 1, false) end

local function smallSources()
	for _, cat in ipairs(B.CATALOG) do for _, id in ipairs(cat.items) do addName(id, 1, true) end end
	for _, l in ipairs(B.db.lists) do for _, e in ipairs(l.items) do addName(e.id, 1, true) end end
	for id in pairs(B.db.learned) do addName(id, 1, true) end
	for out, r in pairs(B.db.recipes) do
		addName(out, 2)
		for _, rg in ipairs(r.r) do addName(rg.id, 3) end
	end
	for id in pairs(B.bagCount or {}) do addName(id, 2) end
	for _, b in pairs(B.db.bank) do for id in pairs(b.items or {}) do addName(id, 2) end end
end

-- große Quellen: nur Gegenstände, deren Name das Spiel schon kennt; nichts nachladen
local function bigQueue()
	local q = {}
	-- Kaboom Capital oder (seit Lite 1.0.0) Capital Lite: gleiches Datenformat
	local FB = _G.ScalableLoot or _G.KaboomCapitalLiteFB
	local R = FB and FB.R
	if R then
		for _, key in ipairs({ "full", "fullNeutral", "hist" }) do local t = R[key]
			if type(t) == "table" then for id in pairs(t) do q[#q + 1] = id end end
		end
	end
	return q
end
feeder:SetScript("OnUpdate", B.SafeUpdate("Vorschläge", function(self)
	local q, i = index.queue, index.qi or 1
	if not q then self:Hide() return end
	local stop = math.min(#q, i + CHUNK - 1)
	for k = i, stop do addName(q[k], 4, false) end
	index.qi = stop + 1
	if index.qi > #q then index.queue, index.qi = nil, nil self:Hide() end
end))

function B:PrepareIndex()
	if not self.db then return end
	if not index.small or index.retry then
		index.retry = nil
		smallSources()
		index.small = true
	end
	if not index.big then
		index.big = true
		index.queue, index.qi = bigQueue(), 1
		feeder:Show()
	end
end

local last = { text = nil, hits = nil, version = -1 }
function B:Suggestions(text)
	self:PrepareIndex()
	local low = Kit.NormName(text)
	local words = {}
	for w in low:gmatch("%S+") do words[#words + 1] = w end
	if #words == 0 then return {} end
	-- weitergetippt? dann nur in den letzten Treffern suchen
	local pool = index.list
	if last.text and last.version == index.version and low:sub(1, #last.text) == last.text then pool = last.hits end
	local hits = {}
	for _, e in ipairs(pool) do
		local ok = true
		for _, w in ipairs(words) do
			if not e.low:find(w, 1, true) then ok = false break end
		end
		if ok then hits[#hits + 1] = e end
	end
	last.text, last.hits, last.version = low, hits, index.version
	local first = words[1]
	local sorted = hits
	if #hits > 1 then
		sorted = {}
		for i, h in ipairs(hits) do sorted[i] = h end
		table.sort(sorted, function(a, b)
			local sa, sb = a.low:sub(1, #first) == first, b.low:sub(1, #first) == first
			if sa ~= sb then return sa end
			if a.prio ~= b.prio then return a.prio < b.prio end
			return a.low < b.low
		end)
	end
	local out = {}
	for i = 1, math.min(10, #sorted) do
		local h = sorted[i]
		local onList = self:Entry(h.id) and "  |cff40e040(auf der Liste)|r" or ""
		-- Name aus dem Index nehmen: das Spiel vergisst Gegenstandsdaten manchmal wieder (dann käme „item:123“)
		local q = Kit.ItemQuality(h.id)
		local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
		local name = (c and c.hex or "|cffffffff") .. h.name .. "|r"
		if not Kit.ItemName(h.id) then Kit.RequestItem(h.id) end
		out[i] = { text = name .. "  |cff9d9d9d" .. self:GuessCategory(h.id) .. "|r" .. onList, icon = Kit.ItemIcon(h.id), value = h.id }
	end
	return out
end
function B:ForgetIndex() index.retry = true end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
B:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomBackpackDB = KaboomBackpackDB or {}
	local db = KaboomBackpackDB
	db.version = 1
	db.opt = db.opt or {}
	for k, v in pairs(OPT_DEFAULTS) do
		if db.opt[k] == nil then db.opt[k] = v end
	end
	db.lists = db.lists or {}
	if #db.lists == 0 then db.lists[1] = { name = "Raid", items = {} } end
	db.cur = db.cur or 1
	if not db.lists[db.cur] then db.cur = 1 end
	db.recipes = db.recipes or {}
	db.post = db.post or {}
	db.bank = db.bank or {}           -- [Charakter-GUID | "#Kriegsmeute"] = { items = { [itemID] = n }, at }
	db.collapsed = db.collapsed or {} -- zugeklappte Kategorien
	db.usage = db.usage or {}         -- [itemID] = wie oft neu in eine Liste aufgenommen
	db.learned = db.learned or {}     -- [itemID] = time(): eigene Vorschläge („Oft mitgenommen“)
	db.window = db.window or {}
	db.minimap = db.minimap or {}
	db.keep = db.keep or {}           -- [itemID] = Menge, die beim Einlagern immer in den Taschen bleibt (alle Rucksäcke, seit 0.7.4)
	for _, l in ipairs(db.lists) do   -- alte Werte je Liste (0.7.0–0.7.3) übernehmen
		for _, e in ipairs(l.items or {}) do
			if e.keep then db.keep[e.id] = math.max(db.keep[e.id] or 0, e.keep) e.keep = nil end
		end
	end
	db.trash = db.trash or {}         -- gelöschte Rucksäcke { list, at }, höchstens 10 (seit 0.7.1)
	-- Sicherung beim Einloggen (seit 0.7.1): Stand aller Rucksäcke, wie sie gespeichert waren
	local hasItems = false
	for _, l in ipairs(db.lists) do if #l.items > 0 then hasItems = true end end
	if hasItems then db.snapshot = { lists = B.Copy(db.lists), at = time() } end
	B.db, B.opt = db, db.opt
	B:MakeButton()
	B:Fire("LOADED")
end)

-- Taschen ändern sich oft schubweise: höchstens alle 0,3 s neu rechnen
local bagSoon = false
B:On("BAG_UPDATE_DELAYED", function()
	if bagSoon or not B.db then return end
	bagSoon = true
	C_Timer.After(0.3, function()
		bagSoon = false
		B.Call("Taschen zählen", B.CountBags, B)
		if B:BankOpen() then B.Call("Bank zählen", B.CountBank, B) end
		B.Call("Taschen", settlePost)
		B:Fire("CHANGED")
	end)
end)
B:On("PLAYER_ENTERING_WORLD", function()
	if not B.db then return end
	B.Call("Taschen zählen", B.CountBags, B)
	for id in pairs(B.db.post) do Kit.RequestItem(id) end
	B:Fire("CHANGED")
end)

-- Knopf an der Minikarte: Rucksack, Klick öffnet/schließt das Fenster
function B:MakeButton()
	if self.button then
		self.button:SetShown(self.opt.button)
		return
	end
	if not self.opt.button then return end
	self.button = Kit.W.MinimapButton({
		name = "KaboomBackpackMinimapButton",
		icon = "Interface\\Icons\\INV_Misc_Bag_08",
		title = "Kaboom Abenteurerrucksack",
		tip = "Klick: Packliste öffnen oder schließen.",
		angle = 70,
		store = function() return B.db.minimap end,
		onClick = function() B:Toggle() end,
	})
end
function B:SetButton(on)
	self.opt.button = on and true or false
	self:MakeButton()
end
B:MinimapOption(function() return B.opt and B.opt.button and true or false end, function(on) B:SetButton(on) end)

SLASH_KABOOMBACKPACK1 = "/rucksack"
SLASH_KABOOMBACKPACK2 = "/packliste"
SLASH_KABOOMBACKPACK3 = "/kpack"
SlashCmdList.KABOOMBACKPACK = function(msg)
	if not B.db then return end
	msg = strtrim(msg or "")
	local low = strlower(msg)
	if low == "bank" then B:Fetch()
	elseif low == "kaufen" or low == "ah" then B:Toggle(true, "shop")
	elseif low == "export" then B:Share("export")
	elseif low == "import" then B:Share("import")
	elseif low ~= "" then
		local id = Kit.ParseItem(msg)
		if id then B:Add(id) B:Toggle(true, "pack") else B.Print("Gegenstand nicht gefunden: %s", msg) end
	else B:Toggle() end
end

---------------------------------------------------------------------------
-- Rucksack-Motiv je Liste (seit 0.5.0): l.bag = Index in B.BAGS
---------------------------------------------------------------------------
function B:BagIcon(k)
	local b = self.BAGS and self.BAGS[k]
	if not b then return "Interface\\Icons\\INV_Misc_Bag_08" end
	local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	return (get and get(b.id)) or b.tex
end
function B:ListBag(i)
	local l = self.db.lists[i or self.db.cur]
	if not l then return 1 end
	if not (l.bag and self.BAGS[l.bag]) then
		-- noch kein Motiv: der Reihe nach vergeben, damit die Register verschieden aussehen
		local idx = 1
		for j, x in ipairs(self.db.lists) do if x == l then idx = j end end
		l.bag = (idx - 1) % #self.BAGS + 1
	end
	return l.bag
end
function B:SetListBag(i, k)
	local l = self.db.lists[i or self.db.cur]
	if l and self.BAGS[k] then l.bag = k self:Fire("CHANGED") end
end

---------------------------------------------------------------------------
-- Export und Import (seit 0.6.0): Liste als lesbarer Text zum Kopieren, z. B. damit ein Gildenleiter
-- eine Mindestliste vorgibt. Nur Text: es wird nichts gesendet und nichts ausgeführt, nur Zahlen gelesen.
-- Format:  Kaboom Rucksack: <Name>
--          <Nummer> x<Menge> <Name zum Lesen>
---------------------------------------------------------------------------
B.EXPORT_HEAD = "Kaboom Rucksack:"
function B:Export(i)
	local l = self.db.lists[i or self.db.cur]
	if not l then return "" end
	local out = { self.EXPORT_HEAD .. " " .. l.name }
	for _, e in ipairs(l.items) do
		if (e.want or 0) > 0 then
			out[#out + 1] = ("%d x%d %s"):format(e.id, e.want, Kit.ItemName(e.id) or "")
		end
	end
	return table.concat(out, "\n")
end

-- Text lesen: gibt name, { { id, n }, ... } zurück. Versteht auch Gegenstands-Links („[Name] x5“).
function B:ParseImport(text)
	text = tostring(text or "")
	local name = text:match("Kaboom Rucksack:%s*([^\r\n]+)")
	if name then name = strtrim((name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
	local items, seen = {}, {}
	for line in (text .. "\n"):gmatch("([^\r\n]*)[\r\n]") do
		if not line:find("Kaboom Rucksack:", 1, true) then
			local id = tonumber(line:match("|Hitem:(%d+)") or line:match("^%s*(%d+)"))
			local n = tonumber(line:match("[xX×]%s*(%d+)") or line:match("^%s*%d+%s+(%d+)")) or 1
			if id and id > 0 and id < 10000000 and n > 0 then
				n = math.min(n, 9999)
				if seen[id] then
					seen[id].n = math.max(seen[id].n, n)
				else
					seen[id] = { id = id, n = n }
					items[#items + 1] = seen[id]
				end
			end
		end
	end
	return name, items
end

-- mode "new" = als neuen Rucksack anlegen, "merge" = in den aktuellen: Menge mindestens so hoch wie vorgegeben
function B:Import(text, mode)
	local name, items = self:ParseImport(text)
	if #items == 0 then
		self.Print("Im Text wurde keine Liste gefunden. Bitte den ganzen exportierten Text einfügen.")
		return false
	end
	local list
	if mode == "merge" then
		list = self:List()
	else
		list = self:NewList(name and name ~= "" and name or "Vorgabe")
	end
	local raised, added = 0, 0
	for _, it in ipairs(items) do
		Kit.RequestItem(it.id)
		local e
		for _, x in ipairs(list.items) do if x.id == it.id then e = x end end
		if e then
			if (e.want or 0) < it.n then e.want = it.n raised = raised + 1 end
		else
			list.items[#list.items + 1] = { id = it.id, want = it.n, cat = self:GuessCategory(it.id) }
			self:IndexItem(it.id)
			added = added + 1
		end
	end
	self:Fire("CHANGED")
	if mode == "merge" then
		self.Print("Vorgabe übernommen: %d neu, %d Mengen erhöht (nichts wurde verringert).", added, raised)
	else
		self.Print("Rucksack „%s“ importiert: %d Sachen.", list.name, added)
	end
	return true
end

---------------------------------------------------------------------------
-- Sichern und Zurückholen (seit 0.7.1)
-- Das Spiel schreibt gespeicherte Daten erst beim Neuladen der Oberfläche oder beim Ausloggen auf die Platte.
---------------------------------------------------------------------------
function B.Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = B.Copy(v) end
	return out
end
function B:Restore(entry)
	if not (entry and entry.list) then return end
	local l = B.Copy(entry.list)
	local lists = self.db.lists
	-- einzige leere Standardliste ersetzen, sonst anhängen
	if #lists == 1 and #lists[1].items == 0 and lists[1].name == "Raid" then lists[1] = l else lists[#lists + 1] = l end
	for i, x in ipairs(lists) do if x == l then self.db.cur = i end end
	for k, t in ipairs(self.db.trash) do if t == entry then table.remove(self.db.trash, k) break end end
	self.Print("Rucksack „%s“ ist wieder da (%d Sachen).", l.name or "?", #(l.items or {}))
	self:Fire("CHANGED")
end
function B:RestoreSnapshot()
	local snap = self.db.snapshot
	if not snap then return end
	local have = {}
	for _, l in ipairs(self.db.lists) do have[l.name] = true end
	local n = 0
	for _, l in ipairs(snap.lists) do
		if not have[l.name] then
			self.db.lists[#self.db.lists + 1] = B.Copy(l)
			n = n + 1
		end
	end
	self.Print(n > 0 and ("%d Rucksäcke vom letzten Einloggen zurückgeholt.") or "Alle Rucksäcke vom letzten Einloggen sind schon da.", n)
	self:Fire("CHANGED")
end
