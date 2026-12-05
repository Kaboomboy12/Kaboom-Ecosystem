-- Abenteurerrucksack: Liste, Bank holen, Einkaufen (Massenware + Einzelauktion), Zutaten
local M = dofile("uimock.lua")
C_AddOns = { GetAddOnMetadata = function() return "1" end }
ChatFrameUtil = { InsertLink = function() end }
StaticPopup_Show = function() end
InCombatLockdown = function() return false end
CursorHasItem = function() return M.cursor ~= nil end
M.money = 10000000
Minimap = M.newObj("Frame", "Minimap") Minimap._frame = true
-- Gegenstände: 13510 Fläschchen (Stapel 1? hier 5), 13931 Suppe (Stapel 20), 8846 Kraut, 3372 Phiole
M.items[13510] = { name = "Fläschchen der Titanen" }
M.items[13931] = { name = "Nachtflossensuppe" }
M.items[13446] = { name = "Erheblicher Heiltrank" }
M.items[8846] = { name = "Kraut" }
M.items[18256] = { name = "Phiole" }
local STACK = { [13510] = 5, [13931] = 20, [13446] = 5, [8846] = 20, [18256] = 20 }
C_Item.GetItemMaxStackSizeByID = function(id) return STACK[id] or 1 end
-- Taschen: bag 0 (16 Plätze), Bank -1 (28)
local bags = { [0] = {}, [-1] = {} }
Enum = { BagIndex = { Backpack = 0, Bank = -1, ReagentBag = 5 }, AuctionHouseSortOrder = { Price = 0 } }
NUM_BAG_SLOTS = 0
local SIZE = { [0] = 16, [-1] = 28 }
local function count(id, inclBank)
	local n = 0
	for b, t in pairs(bags) do
		if b >= 0 or inclBank then for _, s in pairs(t) do if s.id == id then n = n + s.n end end end
	end
	return n
end
C_Item.GetItemCount = function(id, bank) return count(id, bank) end
C_Container = {
	GetContainerNumSlots = function(b) return SIZE[b] or 0 end,
	GetContainerNumFreeSlots = function(b) local n = 0 for i = 1, SIZE[b] or 0 do if not bags[b][i] then n = n + 1 end end return n, 0 end,
	GetContainerItemInfo = function(b, s) local x = bags[b] and bags[b][s] return x and { itemID = x.id, stackCount = x.n, isLocked = false } end,
	PickupContainerItem = function(b, s)
		local x = bags[b][s]
		if M.cursor then
			if x and x.id == M.cursor.id then x.n = x.n + M.cursor.n else bags[b][s] = M.cursor end
			local src = M.cursor.src
			if src.left then bags[src.b][src.s].n = src.left elseif x and x.id ~= M.cursor.id then bags[src.b][src.s] = x else bags[src.b][src.s] = nil end
			M.cursor = nil
		elseif x then M.cursor = { id = x.id, n = x.n, src = { b = b, s = s } } end
	end,
	SplitContainerItem = function(b, s, n)
		local x = bags[b][s]
		M.cursor = { id = x.id, n = n, src = { b = b, s = s, left = x.n - n } }
	end,
}
ClearCursor = function() M.cursor = nil end
bags[0][1] = { id = 13931, n = 5 }
bags[-1][1] = { id = 13931, n = 20 }
bags[-1][2] = { id = 13931, n = 20 }
bags[-1][3] = { id = 13510, n = 2 }
bags[-1][4] = { id = 8846, n = 7 }

UnitGUID = function() return "Player-1" end
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Tasks", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
M.fire("ADDON_LOADED", "KaboomKit")
for _, f in ipairs({ "Core", "Data", "Bank", "Shop", "UI" }) do assert(loadfile("../../KaboomBackpack/" .. f .. ".lua"))("KaboomBackpack") end
M.fire("ADDON_LOADED", "KaboomBackpack")
M.fire("PLAYER_LOGIN")
local B = KaboomBackpack
local function show(tag)
	local t = {}
	for _, s in ipairs(B:Statuses()) do t[#t + 1] = ("%d:%d/%d bank%d post%d fehlt%d"):format(s.id, s.bags, s.want, s.bank, s.post, s.missing) end
	print(tag, table.concat(t, " | "))
end
M.fire("PLAYER_ENTERING_WORLD")
B:Add(13931)              -- Essen: Schritt = Stapel 20
B:Change(13931, 1)        -- 40
B:Add(13510)              -- Fläschchen: 1
B:Change(13510, 1, 2)     -- 3
B:Add(13446, 4)           -- Heiltrank 4
show("Liste")
B:Toggle(true)
-- Bank
M.fire("BANKFRAME_OPENED")
M.advance(1)
B:Fetch()
for i = 1, 60 do M.advance(0.2) M.run(_G.KaboomBackpackFrame, "OnUpdate", 0.2) end
-- Mover läuft als eigener Frame: alle Frames mit OnUpdate anstoßen
for _ = 1, 40 do
	for _, o in ipairs(M.objs) do if o._scripts.OnUpdate and o._shown then o._scripts.OnUpdate(o, 0.2) end end
	M.advance(0.2)
end
show("nach Bank")
local nb = {} for s, x in pairs(bags[0]) do nb[#nb + 1] = s .. "=" .. x.id .. "x" .. x.n end table.sort(nb) print("Taschen", table.concat(nb, " "))
-- Einlagern mit „Immer behalten“: 25 Suppe bleiben, Rest in die Bank
B:SetKeep(13931, 25)
local before = {} for id in pairs({[13931]=1,[13510]=1,[13446]=1}) do before[id] = B:Bags(id) end
B:Store()
for _ = 1, 60 do
	for _, o in ipairs(M.objs) do if o._scripts.OnUpdate and o._shown then o._scripts.OnUpdate(o, 0.2) end end
	M.advance(0.2)
end
B:CountBags()
print("Einlagern vorher", before[13931], before[13510], before[13446], "nachher", B:Bags(13931), B:Bags(13510), B:Bags(13446))
-- wieder holen, damit der Rest des Tests gleich bleibt
B:SetKeep(13931, 0)
B:Fetch()
for _ = 1, 60 do
	for _, o in ipairs(M.objs) do if o._scripts.OnUpdate and o._shown then o._scripts.OnUpdate(o, 0.2) end end
	M.advance(0.2)
end
B:CountBags()
print("wieder geholt", B:Bags(13931), B:Bags(13510), B:Bags(13446))
-- Einkaufen fertig
print("Einkauf fertig:") for _, l in ipairs(B:ShoppingList("ready")) do print(" ", l.id, l.n) end
-- Rezept: Heiltrank = 2 Kraut + 1 Phiole, ergibt 1
B.db.recipes[13446] = { m = 1, r = { { id = 8846, n = 2 }, { id = 18256, n = 1 } }, p = "Alchemie" }
print("Einkauf Zutaten:") for _, l in ipairs(B:ShoppingList("mats")) do print(" ", l.id, l.n, l.vendor) end
-- AH: Fläschchen Massenware, Heiltrank Einzelauktion
local searched = {}
C_AuctionHouse = {
	IsThrottledMessageSystemReady = function() return true end,
	MakeItemKey = function(id) return { itemID = id } end,
	SendSearchQuery = function(key) searched[#searched + 1] = key.itemID end,
	GetNumCommoditySearchResults = function() return 2 end,
	GetCommoditySearchResultInfo = function(id, i) return ({ { unitPrice = 50000, quantity = 1 }, { unitPrice = 60000, quantity = 10 } })[i] end,
	GetNumItemSearchResults = function() return 2 end,
	GetItemSearchResultInfo = function(k, i) return ({ { auctionID = 7, quantity = 5, buyoutAmount = 25000 }, { auctionID = 8, quantity = 1, buyoutAmount = 4000 } })[i] end,
	StartCommoditiesPurchase = function(id, n) print("Start", id, n) end,
	ConfirmCommoditiesPurchase = function(id, n) print("Confirm", id, n) end,
	PlaceBid = function(a, m) print("PlaceBid", a, m) end,
}
assert(loadfile("../../KaboomBackpack/Shop.lua"))("KaboomBackpack") -- neu laden mit AH-Nachbildung
M.fire("BANKFRAME_CLOSED")
M.fire("AUCTION_HOUSE_SHOW")
M.advance(1)
B.opt.mode = "ready"
B:ShowPage("shop")
for _ = 1, 4 do
	for _, o in ipairs(M.objs) do if o._scripts.OnUpdate and o._shown then o._scripts.OnUpdate(o, 0.6) end end
	M.advance(0.6)
	local id = searched[#searched]
	if id == 13510 then M.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 13510) elseif id == 13446 then M.fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 13446 }) end
end
print("gesucht", table.concat(searched, ","))
for _, l in ipairs(B:ShopLines()) do print(" Zeile", l.id, l.n, l.state, l.cost, l.got) end
B:SetBuyQty(13510, 8)
for _, l in ipairs(B:ShopLines()) do print(" Zeile eigene Menge", l.id, l.n, l.need, l.state, l.cost, l.got, l.clicks) end
local nxt = B:NextBuy() print("als Nächstes", nxt and nxt.id)
B:BuyClick()
M.fire("COMMODITY_PRICE_UPDATED", 55000, 470000)
M.fire("COMMODITY_PURCHASE_SUCCEEDED")
show("nach Kauf 1")
B:BuyClick()
M.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 8)
show("nach Kauf 2")
M.advance(1)
for _, o in ipairs(M.objs) do if o._scripts.OnUpdate and o._shown then o._scripts.OnUpdate(o, 0.6) end end
print("Knopf", _G.KaboomBackpackFrame and "", (function() for _, o in ipairs(M.objs) do local t = o._props.Text and o._props.Text[1] if type(t) == "string" and t:find("^Kaufen") or (type(t)=="string" and t:find("Nichts zu kaufen")) then return t end end end)())
-- Post kommt an
bags[0][9] = { id = 13510, n = 1 }
M.fire("BAG_UPDATE_DELAYED") M.advance(0.5)
show("Post angekommen")
-- Menüs und Tooltips
local anchor = UIParent
B:ListMenu(anchor) B:OptionsMenu(anchor) B:SuggestMenu(anchor)
M.advance(0.1)
for _, o in ipairs(M.objs) do
	if o._scripts.OnEnter and o.item then o._scripts.OnEnter(o) end
end
B:ShowPage("pack")
for _, o in ipairs(M.objs) do
	if o._scripts.OnEnter and o.item then o._scripts.OnEnter(o) end
end
B:NewList("MC") B:CopyList() B:DeleteList(2) B:RenameList(1, "BWL")
print("Listen", #B:Lists(), B:List().name)
B:SelectList(1)
B:AskListName("new") _G.KaboomBackpackFrame:GetChildren() -- Feld offen
for _, o in ipairs(M.objs) do if o.mode == "new" then o:SetText("Geschmolzener Kern") M.run(o, "OnEnterPressed") end end
print("Listen nach Neu", #B:Lists(), B:List().name)
B:SelectList(1)
print("Bank bekannt", B:BankKnown(), "Bank Suppe", B:BankCount(13931))
for _, r in ipairs(B:Grouped()) do print(" Gruppe", r.head or "", r.id or "", r.missing or "", r.collapsed) end
for _, e in ipairs(B:Suggestions("erhebl")) do print(" Vorschlag", e.value, e.text) end
for _, e in ipairs(B:Suggestions("flä tit")) do print(" Vorschlag2", e.value, e.text) end
B:ToggleCollapsed("Tränke")
for _, r in ipairs(B:Grouped()) do print(" Gruppe zu", r.head or "", r.id or "") end
B:SetCategory(13510, "Sonstiges")
print("Kategorie", B:CategoryOf(B:Entry(13510)))
SlashCmdList.KABOOMBACKPACK("13446")
B:Help()

B:ShowPage("pack")
B:PrepareIndex() for _, o in ipairs(M.objs) do if o._scripts.OnUpdate and o._shown then o._scripts.OnUpdate(o, 0.1) end end
local add
for _, o in ipairs(M.objs) do if o._type == "EditBox" and o._scripts.OnArrowPressed then add = o end end
add:SetFocus() add:SetText("erhebl")
M.run(add, "OnTextChanged", true)
M.advance(0.3)
local shown = 0
for _, o in ipairs(M.objs) do if o._props.Text and type(o._props.Text[1])=="string" and o._props.Text[1]:find("Erheblicher") and o._parent and o._parent._parent and o._parent._parent._props.FrameStrata then shown = shown + 1 end end
print("Vorschlagszeilen", shown)
M.run(add, "OnArrowPressed", "DOWN")
M.run(add, "OnEnterPressed")
print("nach Enter Liste hat", #B:List().items)
B:Picker(true)
local icons = 0 for _, o in ipairs(M.objs) do if o.id and o.sel and o._shown then icons = icons + 1 end end
print("Auswahl Symbole", icons)
for _, o in ipairs(M.objs) do if o.id == 274274 and o.sel then M.run(o, "OnClick", "LeftButton") break end end
print("Natur-Fläschchen auf Liste", B:Entry(274274) ~= nil)
M.items[99999] = { name = "Eigenes Ding" }
B:Add(99999) B:Remove(99999) B:Add(99999)
print("gelernt", #B:Learned())
B:Picker(false)
-- Export / Import
local txt = B:Export()
print("Export:\n" .. txt)
local nm, its = B:ParseImport(txt)
print("Parse", nm, #its)
local before = #B:Lists()
B:Import(txt .. "\n|cff1eff00|Hitem:13446::::|h[Erheblicher Heiltrank]|h|r x7\nUnsinn ohne Zahl", "new")
print("Import neu", #B:Lists() == before + 1, B:List().name, #B:List().items, B:Entry(13446) and B:Entry(13446).want)
B:SetWant(13446, 2)
B:Import("Kaboom Rucksack: X\n13446 x5\n", "merge")
print("Mindestens", B:Entry(13446).want)
print("leer", B:Import("hallo", "new"))
B:Share("export") B:Share("import")
-- Papierkorb
local n0 = #B:Lists()
B:NewList("Weg") B:Add(13446, 3) B:DeleteList(B.db.cur)
print("Papierkorb", #B.db.trash, #B:Lists() == n0)
B:Restore(B.db.trash[1])
print("zurück", B:List().name, #B:List().items, #B.db.trash)
-- Immer behalten: Fenster + Auswahl
B:KeepWindow(true)
for _, o in ipairs(M.objs) do if o.id == 274274 and o.sel and o._shown then M.run(o, "OnClick", "LeftButton") break end end
print("Behalten per Auswahl", B:Keep(274274), B:Entry(274274) ~= nil)
B:KeepWindow(false)
print("Chat:") for _, c in ipairs(M.chat or {}) do print(" ", c) end
print("errors", #(KaboomKitDB.errors or {}))
for _, e in ipairs(KaboomKitDB.errors or {}) do print(e.where, e.msg) end
