-- Kaboom Abenteurerrucksack: an der Bank mit einem Klick alles Benötigte in die Taschen holen.
-- Bewegt einen Stapel nach dem anderen (wie Taschen-Sortierer), wartet jeweils, bis das Spiel fertig ist.
-- Nur so viel, wie auf der Liste fehlt; angebrochene Stapel werden geteilt.
-- Im Modus „Zutaten kaufen“ kommen auch Zutaten für Fehlendes mit (falls in der Bank).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomBackpack) then return end
local B = Kit.addons.KaboomBackpack

local Ct = C_Container or {}
local NumSlots = Ct.GetContainerNumSlots or _G.GetContainerNumSlots
local NumFree = Ct.GetContainerNumFreeSlots or _G.GetContainerNumFreeSlots
local Pickup = Ct.PickupContainerItem or _G.PickupContainerItem
local Split = Ct.SplitContainerItem or _G.SplitContainerItem

local STEP = 0.15     -- Sekunden zwischen zwei Bewegungen
local GIVE_UP = 60    -- spätestens dann aufhören
local STUCK = 3       -- so lange auf das Spiel warten, dann nächster Versuch

local bankOpen = false
function B:BankOpen() return bankOpen end

local function slotInfo(bag, slot)
	if Ct.GetContainerItemInfo then
		local info = Ct.GetContainerItemInfo(bag, slot)
		if type(info) == "table" then return info.itemID, info.stackCount or 1, info.isLocked end
		return nil
	end
	if _G.GetContainerItemInfo then
		local _, count, locked, _, _, _, link, _, _, id = _G.GetContainerItemInfo(bag, slot)
		if not id and link then id = tonumber(link:match("item:(%d+)")) end
		return id, count or 1, locked
	end
end
local function slots(bag)
	local ok, n = pcall(NumSlots, bag)
	return ok and n or 0
end

-- Taschen am Körper (ohne Materialtasche), Bank und Kriegsmeutenbank
local function carried() return _G.NUM_BAG_SLOTS or 4 end
local function bagList()
	local t = {}
	for b = 0, carried() do t[#t + 1] = b end
	return t
end
local function bankList()
	local list, seen = {}, {}
	for b = 0, carried() do seen[b] = true end
	local E = Enum and Enum.BagIndex
	if E and E.ReagentBag then seen[E.ReagentBag] = true end
	local function add(b)
		if type(b) == "number" and not seen[b] then
			seen[b] = true
			list[#list + 1] = b
		end
	end
	if E then
		for k, v in pairs(E) do
			if type(k) == "string" and k:find("[Bb]ank") and not k:find("^Account") then add(v) end
		end
		for k, v in pairs(E) do
			if type(k) == "string" and k:find("^Account") then add(v) end
		end
	else
		add(_G.BANK_CONTAINER or -1)
		local first = carried() + 1
		for b = first, first + (_G.NUM_BANKBAGSLOTS or 6) - 1 do add(b) end
	end
	return list
end
B.BankBags = bankList

---------------------------------------------------------------------------
-- Zählen: Taschen bei jeder Änderung, Bank bei offener Bank (gemerkt in db.bank, auch für später)
---------------------------------------------------------------------------
local function countList(list)
	local out, total = {}, 0
	for _, bag in ipairs(list) do
		local n = slots(bag)
		total = total + n
		for slot = 1, n do
			local id, c = slotInfo(bag, slot)
			if id then out[id] = (out[id] or 0) + (c or 1) end
		end
	end
	return out, total
end
local function liveCount(id, list)
	local n = 0
	for _, bag in ipairs(list or bagList()) do
		for slot = 1, slots(bag) do
			local sid, c = slotInfo(bag, slot)
			if sid == id then n = n + (c or 1) end
		end
	end
	return n
end

function B:CountBags()
	local list = bagList()
	local E = Enum and Enum.BagIndex
	if E and type(E.ReagentBag) == "number" and E.ReagentBag > carried() then list[#list + 1] = E.ReagentBag end
	local items, total = countList(list)
	self.bagCount = total > 0 and items or nil
end

function B:CountBank()
	if not (bankOpen and self.db) then return end
	local char, acct = {}, {}
	for _, b in ipairs(bankList()) do
		local isAcct = false
		local E = Enum and Enum.BagIndex
		if E then
			for k, v in pairs(E) do
				if v == b and type(k) == "string" and k:find("^Account") then isAcct = true end
			end
		end
		if isAcct then acct[#acct + 1] = b else char[#char + 1] = b end
	end
	local items, total = countList(char)
	if total > 0 then self.db.bank[self:CharKey()] = { items = items, at = time() } end
	if #acct > 0 then
		local a, atotal = countList(acct)
		if atotal > 0 then self.db.bank["#Kriegsmeute"] = { items = a, at = time() } end
	end
end

-- normale Tasche (keine Köcher, Seelentaschen usw.)
local function plainBag(bag)
	if bag == 0 then return true end
	if not NumFree then return true end
	local ok, _, family = pcall(NumFree, bag)
	return ok and (family == nil or family == 0)
end

-- Einlagern (seit 0.7.0): aus Taschen + Materialtasche in die Charakterbank (nicht Kriegsmeute: Seelengebundenes ginge dort nicht)
local function storeSources()
	local list = bagList()
	local E = Enum and Enum.BagIndex
	if E and type(E.ReagentBag) == "number" and E.ReagentBag > carried() then list[#list + 1] = E.ReagentBag end
	return list
end
local function charBank()
	local out = {}
	local E = Enum and Enum.BagIndex
	for _, b in ipairs(bankList()) do
		local acct = false
		if E then for k, v in pairs(E) do if v == b and type(k) == "string" and k:find("^Account") then acct = true end end end
		if not acct then out[#out + 1] = b end
	end
	return out
end

-- Was beim Einlagern in den Taschen bleibt: „Immer behalten“ (e.keep), sonst 0
function B:StorePlan()
	local target, total = {}, 0
	for _, e in ipairs(self:List().items) do
		local bags = self:Bags(e.id)
		local keep = self:Keep(e.id)
		if bags > keep then
			target[e.id] = keep
			total = total + bags - keep
		end
	end
	return target, total
end

---------------------------------------------------------------------------
-- Plan: Ziel = so viele Stück in den Taschen
---------------------------------------------------------------------------
function B:FetchPlan()
	local target, total = {}, 0
	local mats = self.opt.mode == "mats"
	local short = {}
	for _, s in ipairs(self:Statuses()) do
		if s.fromBank > 0 then
			target[s.id] = s.bags + s.fromBank
			total = total + s.fromBank
		end
		if s.short > 0 then short[#short + 1] = s end
	end
	-- Zutaten für das, was auch nach der Bank noch fehlt
	if mats then
		local need = {}
		for _, s in ipairs(short) do
			local r = self:Recipe(s.id)
			if r then
				local crafts = math.ceil(s.short / math.max(1, r.m or 1))
				for _, rg in ipairs(r.r) do need[rg.id] = (need[rg.id] or 0) + rg.n * crafts end
			end
		end
		for id, n in pairs(need) do
			if not target[id] and not self:Entry(id) then
				local bags = self:Bags(id)
				local take = math.min(math.max(0, n - bags), self:BankCount(id))
				if take > 0 then
					target[id] = bags + take
					total = total + take
				end
			end
		end
	end
	return target, total
end

---------------------------------------------------------------------------
-- Bewegen
---------------------------------------------------------------------------
local run -- { target, moved, started, last = { slots }, lastAt, noRoom }
local mover = CreateFrame("Frame")
mover:Hide()

local function findSource(id, banks)
	local best
	for _, bag in ipairs(banks) do
		for slot = 1, slots(bag) do
			local sid, count, locked = slotInfo(bag, slot)
			if sid == id and not locked then
				-- kleinere Stapel zuerst, damit volle Stapel ganz bleiben
				if not best or count < best.count then best = { bag = bag, slot = slot, count = count } end
			end
		end
	end
	return best
end

local function findTarget(id, amount, list)
	local max = B:StackSize(id)
	local empty
	for _, bag in ipairs(list or bagList()) do
		if plainBag(bag) then
			for slot = 1, slots(bag) do
				local sid, count, locked = slotInfo(bag, slot)
				if not sid then
					if not empty then empty = { bag = bag, slot = slot } end
				elseif sid == id and not locked and count + amount <= max then
					return { bag = bag, slot = slot }
				end
			end
		end
	end
	return empty
end

local function busy()
	if CursorHasItem and CursorHasItem() then return true end
	local last = run.last
	if not last then return false end
	for _, p in ipairs(last) do
		local _, _, locked = slotInfo(p.bag, p.slot)
		if locked then return true end
	end
	return false
end

local function finish(why)
	mover:Hide()
	local r = run
	run = nil
	if CursorHasItem and CursorHasItem() then ClearCursor() end
	if not r then return end
	B:CountBags()
	B:CountBank()
	local left = 0
	for _, s in ipairs(B:Statuses()) do left = left + (s.missing > 0 and 1 or 0) end
	if r.dir == "out" then
		if why == "full" then
			B.Print("Bank voll – %s Stück eingelagert.", Kit.Num(r.moved))
		elseif why == "closed" then
			B.Print("Bank geschlossen – %s Stück eingelagert.", Kit.Num(r.moved))
		elseif why == "time" then
			B.Print("Abgebrochen (dauerte zu lange) – %s Stück eingelagert.", Kit.Num(r.moved))
		else
			B.Print("In die Bank gelegt: %s Stück. „Immer behalten“ ist in den Taschen geblieben.", Kit.Num(r.moved))
		end
	elseif why == "full" then
		B.Print("Taschen voll – %s Stück geholt. Mach Platz und klick nochmal.", Kit.Num(r.moved))
	elseif why == "closed" then
		B.Print("Bank geschlossen – %s Stück geholt.", Kit.Num(r.moved))
	elseif why == "time" then
		B.Print("Abgebrochen (dauerte zu lange) – %s Stück geholt.", Kit.Num(r.moved))
	elseif left > 0 then
		B.Print("Aus der Bank geholt: %s Stück. Es fehlen noch %d Sachen – am AH kannst du sie kaufen.", Kit.Num(r.moved), left)
	else
		B.Print("Aus der Bank geholt: %s Stück. Alles eingepackt!", Kit.Num(r.moved))
	end
	B:Fire("CHANGED")
	B:Fire("FETCH")
end

local function moveStack(src, dst, amount)
	if amount < src.count then
		Split(src.bag, src.slot, amount)
	else
		Pickup(src.bag, src.slot)
	end
	Pickup(dst.bag, dst.slot)
	if CursorHasItem and CursorHasItem() then ClearCursor() end
	run.last = { src, dst }
	run.lastAt = GetTime()
	run.moved = run.moved + amount
end

local function nextStore()
	local from, to = storeSources(), charBank()
	for id, keep in pairs(run.target) do
		local have = liveCount(id, from)
		if have > keep then
			local src = findSource(id, from)
			if src then
				local amount = math.min(src.count, have - keep)
				local dst = findTarget(id, amount, to)
				if not dst then return "full" end
				moveStack(src, dst, amount)
				return "moved"
			end
		end
		run.target[id] = nil
	end
	return "done"
end

local function nextMove()
	if run.dir == "out" then return nextStore() end
	local banks = bankList()
	for id, want in pairs(run.target) do
		local have = liveCount(id) -- nicht die gemerkte Zahl: die hinkt beim Holen hinterher
		if have < want then
			local src = findSource(id, banks)
			if src then
				local amount = math.min(src.count, want - have)
				local dst = findTarget(id, amount)
				if not dst then return "full" end
				if amount < src.count then
					Split(src.bag, src.slot, amount)
				else
					Pickup(src.bag, src.slot)
				end
				Pickup(dst.bag, dst.slot)
				if CursorHasItem and CursorHasItem() then ClearCursor() end
				run.last = { src, dst }
				run.lastAt = GetTime()
				run.moved = run.moved + amount
				return "moved"
			end
			run.target[id] = nil -- nichts mehr davon in der Bank
			return "skip"
		end
		run.target[id] = nil
	end
	return "done"
end

local acc = 0
mover:SetScript("OnUpdate", B.SafeUpdate("Bank", function(_, e)
	acc = acc + e
	if acc < STEP then return end
	acc = 0
	if not run then mover:Hide() return end
	if not bankOpen then return finish("closed") end
	local t = GetTime()
	if t - run.started > GIVE_UP then return finish("time") end
	if t - (run.lastAt or 0) < 0.3 then return end -- dem Spiel Zeit zum Zählen lassen
	if busy() and t - (run.lastAt or 0) < STUCK then return end
	local what = nextMove()
	if what == "done" then return finish("done") end
	if what == "full" then return finish("full") end
end))

function B:Fetch()
	if not self.db then return end
	if not bankOpen then
		self.Print("Geh zur Bank, dann holt der Rucksack alles mit einem Klick.")
		return
	end
	if run then return end
	if InCombatLockdown and InCombatLockdown() then return end
	self:CountBags()
	self:CountBank()
	local target, total = self:FetchPlan()
	if total == 0 then
		self.Print("In der Bank liegt nichts, was auf der Liste fehlt.")
		return
	end
	run = { target = target, moved = 0, started = GetTime() }
	acc = STEP
	mover:Show()
	self:Fire("CHANGED")
end
function B:Fetching() return run ~= nil end
function B:Storing() return run ~= nil and run.dir == "out" end

-- Sachen der Liste wieder in die Bank legen; „Immer behalten“ bleibt in den Taschen (seit 0.7.0)
function B:Store()
	if not self.db then return end
	if not bankOpen then
		self.Print("Geh zur Bank, dann legt der Rucksack die Sachen der Liste mit einem Klick hinein.")
		return
	end
	if run then return end
	if InCombatLockdown and InCombatLockdown() then return end
	self:CountBags()
	local target, total = self:StorePlan()
	if total == 0 then
		self.Print("Nichts einzulagern: von der Liste ist nichts über „Immer behalten“ hinaus in den Taschen.")
		return
	end
	run = { dir = "out", target = target, moved = 0, started = GetTime() }
	acc = STEP
	mover:Show()
	self:Fire("CHANGED")
end

-- Bank auf/zu: alte Ereignisse (BANKFRAME_*) und neue (PLAYER_INTERACTION_MANAGER_FRAME_*, Banker/Kriegsmeute).
-- Seit 0.7.3 öffnet der Rucksack an der Bank immer (wenn eingeschaltet), nicht nur, wenn etwas zu holen ist.
local function onBankOpen()
	if bankOpen then return end
	bankOpen = true
	B.Call("Bank zählen", B.CountBank, B)
	C_Timer.After(0.3, function() B.Call("Bank zählen", B.CountBank, B) B:Fire("CHANGED") end)
	B:Fire("CHANGED")
	if B.db and B.opt.autoBank then
		C_Timer.After(0.2, function()
			if bankOpen then B:Toggle(true, "pack") end
		end)
	end
end
local function onBankClose()
	if not bankOpen then return end
	bankOpen = false
	B:Fire("CHANGED")
end
local PIT = Enum and Enum.PlayerInteractionType or {}
local function isBank(kind)
	return kind ~= nil and (kind == PIT.Banker or kind == PIT.AccountBanker or kind == PIT.CharacterBanker)
end
B:On("BANKFRAME_OPENED", onBankOpen)
B:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if isBank(kind) then onBankOpen() end end)
B:On("PLAYERBANKSLOTS_CHANGED", function()
	B.Call("Bank zählen", B.CountBank, B)
	B:Fire("CHANGED")
end)
B:On("BANKFRAME_CLOSED", onBankClose)
B:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if isBank(kind) then onBankClose() end end)
