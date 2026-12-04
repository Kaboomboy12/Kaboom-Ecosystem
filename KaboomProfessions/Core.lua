-- Kaboom Professions: rechnet für Rezepte im Berufefenster Kosten und Gewinn aus (nur lesen).
-- Zutaten: Händlerpreis, wenn bekannt (beim Händler gesehen oder fester Richtwert), sonst AH-Preis über Kit.Price
-- (z. B. Kaboom Capital, auch Komplettscan-Tageswerte). Fertiger Gegenstand: AH-Preis über Kit.Price.
-- Unterstützt das neue Berufefenster (C_TradeSkillUI) und die alten Fenster (TradeSkillFrame, CraftFrame).
local Kit = KaboomKit
local ADDON = ...
-- Benötigt KaboomKit (in der .toc unter ## Dependencies). Fehlt der Baukasten ganz, lädt WoW dieses Addon gar nicht
-- und zeigt es in der Addon-Liste als „Abhängigkeit fehlt“. Ist er zu alt, kommt hier eine Meldung statt eines Fehlers.
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 1 then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local P = Kit.NewAddon(ADDON, {
	title = "Professions",
	desc = "Im Berufefenster: Preise der Zutaten, Herstellungskosten, AH-Preis des fertigen Gegenstands und der Unterschied.",
	icon = "Interface\\Icons\\Trade_BlackSmithing",
	open = function() KaboomProfessions:Help() end,
})
_G.KaboomProfessions = P

P.AH_CUT = 0.05 -- Gebühr des Auktionshauses beim Verkauf

local OPT_DEFAULTS = {
	panel = true,   -- Kasten unter dem Rezept
	column = true,  -- Gewinn in der Rezeptliste
}

-- Feste Richtwerte für typische Händlerware (Kupfer je Stück). Werden ersetzt, sobald man den
-- Gegenstand bei einem Händler sieht (db.vendor).
local VENDOR_SEED = {
	[2320] = 10,    -- Grober Faden
	[2321] = 100,   -- Feiner Faden
	[4291] = 500,   -- Seidenfaden
	[8343] = 2000,  -- Schwerer Seidenfaden
	[14341] = 5000, -- Runenfaden
}

---------------------------------------------------------------------------
-- Preise
---------------------------------------------------------------------------
function P:VendorBuy(itemID)
	local v = self.db and self.db.vendor[itemID]
	if v then return v end
	return VENDOR_SEED[itemID]
end

-- Stückpreis einer Zutat: preis, quelle ("händler"/"ah"/nil)
function P:ReagentPrice(itemID)
	local v = self:VendorBuy(itemID)
	local ah = Kit.Price(itemID)
	if v and (not ah or v <= ah) then return v, "händler" end
	if ah then return ah, "ah" end
	return nil
end

-- Händlerpreise merken, wenn ein Händler offen ist (nur unbegrenzte Ware gegen Gold)
local function merchantInfo(i)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
		if ok and type(info) == "table" then
			return info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
		end
	end
	if GetMerchantItemInfo then
		local _, _, price, qty, avail, _, _, ext = GetMerchantItemInfo(i)
		return price, qty, avail, ext
	end
end
local function scanMerchant()
	if not (P.db and GetMerchantNumItems) then return end
	local n = 0
	for i = 1, GetMerchantNumItems() or 0 do
		local id = GetMerchantItemID and GetMerchantItemID(i)
		if not id and GetMerchantItemLink then
			local link = GetMerchantItemLink(i)
			id = link and tonumber(link:match("item:(%d+)"))
		end
		local price, qty, avail, ext = merchantInfo(i)
		if id and price and price > 0 and not ext and (avail == nil or avail < 0) then
			P.db.vendor[id] = math.floor(price / math.max(1, qty or 1) + 0.5)
			n = n + 1
		end
	end
	if n > 0 then P:Fire("PRICES") end
end
P:On("MERCHANT_SHOW", function() C_Timer.After(0.5, function() P.Call("Händler", scanMerchant) end) end)
P:On("MERCHANT_UPDATE", function() P.Call("Händler", scanMerchant) end)

---------------------------------------------------------------------------
-- Rezepte lesen
-- Ergebnis: { name, out = itemID|nil, made = Stück (Durchschnitt), reagents = { { id, count, name, icon } } }
---------------------------------------------------------------------------
local function idOf(link) return link and tonumber(link:match("item:(%d+)")) end

local function madeOf(lo, hi)
	lo, hi = tonumber(lo) or 1, tonumber(hi) or tonumber(lo) or 1
	if lo < 1 then lo = 1 end
	if hi < lo then hi = lo end
	return (lo + hi) / 2
end

-- Neues Berufefenster
function P:RecipeModern(recipeID)
	if not (recipeID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
	local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
	if not ok or not sch then return nil end
	local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
	local r = { name = sch.name, out = sch.outputItemID, made = madeOf(sch.quantityMin, sch.quantityMax), reagents = {} }
	for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
		local isBasic = (basic == nil or slot.reagentType == nil or slot.reagentType == basic)
		if isBasic and slot.required ~= false then
			local rg = slot.reagents and slot.reagents[1]
			if rg and rg.itemID then
				r.reagents[#r.reagents + 1] = { id = rg.itemID, count = slot.quantityRequired or 1 }
			end
		end
	end
	if r.out and r.out <= 0 then r.out = nil end
	return r
end

-- Altes Fenster (TradeSkillFrame)
function P:RecipeTrade(index)
	if not (index and GetTradeSkillInfo) then return nil end
	local name, kind = GetTradeSkillInfo(index)
	if not name or kind == "header" or kind == "subheader" then return nil end
	local r = { name = name, out = idOf(GetTradeSkillItemLink and GetTradeSkillItemLink(index)), reagents = {} }
	r.made = madeOf(GetTradeSkillNumMade and GetTradeSkillNumMade(index))
	for i = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(index) or 0) do
		local rname, icon, count = GetTradeSkillReagentInfo(index, i)
		local id = idOf(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(index, i))
		if id then r.reagents[#r.reagents + 1] = { id = id, count = count or 1, name = rname, icon = icon } end
	end
	return r
end

-- Altes Fenster für Verzauberkunst (CraftFrame)
function P:RecipeCraft(index)
	if not (index and GetCraftInfo) then return nil end
	local name, _, kind = GetCraftInfo(index)
	if not name or kind == "header" then return nil end
	local r = { name = name, out = idOf(GetCraftItemLink and GetCraftItemLink(index)), made = 1, reagents = {} }
	for i = 1, (GetCraftNumReagents and GetCraftNumReagents(index) or 0) do
		local rname, icon, count = GetCraftReagentInfo(index, i)
		local id = idOf(GetCraftReagentItemLink and GetCraftReagentItemLink(index, i))
		if id then r.reagents[#r.reagents + 1] = { id = id, count = count or 1, name = rname, icon = icon } end
	end
	return r
end

---------------------------------------------------------------------------
-- Rechnen
-- Ergebnis: { rows = { { id, count, each, total, src } }, cost, missing, out, made, outEach, outTotal, diff, afterFee }
---------------------------------------------------------------------------
function P:Calc(r)
	if not r then return nil end
	local c = { rows = {}, cost = 0, missing = 0, out = r.out, made = r.made or 1 }
	for _, rg in ipairs(r.reagents) do
		local each, src = self:ReagentPrice(rg.id)
		local row = { id = rg.id, count = rg.count, name = rg.name, icon = rg.icon, each = each, src = src }
		if each then
			row.total = each * rg.count
			c.cost = c.cost + row.total
		else
			c.missing = c.missing + 1
		end
		c.rows[#c.rows + 1] = row
	end
	if r.out then
		c.outEach = Kit.Price(r.out)
		if c.outEach then
			c.outTotal = c.outEach * c.made
			if c.missing == 0 then
				c.diff = c.outTotal - c.cost
				c.afterFee = c.outTotal * (1 - self.AH_CUT) - c.cost
			end
		end
	end
	return c
end

-- Kurzer Zwischenspeicher für die Liste (wird bei neuen Preisen geleert)
local cache = {}
function P:CalcCached(key, getRecipe)
	local e = cache[key]
	if e and GetTime() - e.at < 20 then return e.c end
	local c = self:Calc(getRecipe())
	cache[key] = { at = GetTime(), c = c }
	return c
end
function P:ClearCache() wipe(cache) end
P:Listen("PRICES", function() P:ClearCache() end)
Kit:Listen("PRICES", function() P:ClearCache(); P:Fire("PRICES") end)

---------------------------------------------------------------------------
-- Start, Befehle
---------------------------------------------------------------------------
P:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomProfessionsDB = KaboomProfessionsDB or {}
	local db = KaboomProfessionsDB
	db.version = 1
	db.opt = db.opt or {}
	for k, v in pairs(OPT_DEFAULTS) do
		if db.opt[k] == nil then db.opt[k] = v end
	end
	db.vendor = db.vendor or {}
	P.db, P.opt = db, db.opt
	P:Fire("LOADED")
end)

function P:Help()
	self.Print("Zeigt im Berufefenster unter dem Rezept Kosten, AH-Preis und Unterschied.")
	self.Print("/kprof kasten – Kasten unter dem Rezept an/aus (jetzt: %s)", self.opt and self.opt.panel and "an" or "aus")
	self.Print("/kprof liste – Gewinn in der Rezeptliste an/aus (jetzt: %s)", self.opt and self.opt.column and "an" or "aus")
end

SLASH_KABOOMPROFESSIONS1 = "/kprof"
SLASH_KABOOMPROFESSIONS2 = "/berufe"
SlashCmdList.KABOOMPROFESSIONS = function(msg)
	if not P.db then return end
	msg = strlower(strtrim(msg or ""))
	if msg == "kasten" then
		P.opt.panel = not P.opt.panel
		P.Print("Kasten unter dem Rezept: %s", P.opt.panel and "an" or "aus")
		P:Fire("PRICES")
	elseif msg == "liste" then
		P.opt.column = not P.opt.column
		P.Print("Gewinn in der Rezeptliste: %s", P.opt.column and "an" or "aus")
		P:Fire("PRICES")
	else
		P:Help()
	end
end
