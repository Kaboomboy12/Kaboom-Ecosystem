-- Kaboom Abenteuerrucksack: Packlisten für Raids und Abenteuer.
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
	title = "Kaboom Abenteuerrucksack",
	desc = "Packliste für Raids und Abenteuer: an der Bank alles mit einem Klick holen, am AH das Fehlende kaufen.",
	icon = "Interface\\Icons\\INV_Misc_Bag_08",
	open = function() KaboomBackpack:Toggle() end,
})
_G.KaboomBackpack = B

local OPT_DEFAULTS = {
	button = true,    -- Knopf an der Minikarte
	autoBank = true,  -- an der Bank von selbst öffnen, wenn dort etwas für die Liste liegt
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
function B:Bags(id) return gic(id) end
-- Bank inkl. Materiallager und Kriegsmeutenbank (das Spiel kennt die Bank nach dem ersten Besuch)
function B:BankCount(id)
	local bags = gic(id)
	local all = math.max(gic(id, true), gic(id, true, false, true), gic(id, true, false, true, true))
	return math.max(0, all - bags)
end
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
	table.remove(lists, i)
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
	local cat = self.CAT_OF and self.CAT_OF[id]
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
		items[#items + 1] = { id = id, want = want or self:Step(id) }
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
function B:SetWant(id, n)
	local e = self:Entry(id)
	if e then e.want = math.max(0, math.floor(tonumber(n) or 0)) end
	self:Fire("CHANGED")
end

-- Stand eines Eintrags: { id, want, bags, bank, post, missing (nach Taschen und Post), fromBank }
function B:Status(e)
	local s = { id = e.id, want = e.want, bags = self:Bags(e.id), bank = self:BankCount(e.id), post = self:Post(e.id) }
	s.missing = math.max(0, e.want - s.bags - s.post)
	s.fromBank = math.min(s.missing, s.bank)
	s.short = s.missing - s.fromBank -- fehlt auch nach der Bank noch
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
	db.window = db.window or {}
	db.minimap = db.minimap or {}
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
		B.Call("Taschen", settlePost)
		B:Fire("CHANGED")
	end)
end)
B:On("PLAYER_ENTERING_WORLD", function()
	if B.db then for id in pairs(B.db.post) do Kit.RequestItem(id) end end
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
		title = "Kaboom Abenteuerrucksack",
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
	elseif low ~= "" then
		local id = Kit.ParseItem(msg)
		if id then B:Add(id) B:Toggle(true, "pack") else B.Print("Gegenstand nicht gefunden: %s", msg) end
	else B:Toggle() end
end
