-- Kaboom Looter: zählt Gold und Beute einer Farm-Runde (nur eigene Beute, nur lesen).
-- Zustände: "run" (zählt), "pause" (zählt nicht, startet beim nächsten Kampf von selbst wieder),
--           "stop" (zählt nicht, bleibt aus, bis man selbst startet).
-- Werte der Gegenstände: Kit.Price (z. B. Kaboom Capital), sonst Händlerpreis.
local Kit = KaboomKit
local ADDON = ...
-- Benötigt KaboomKit (in der .toc unter ## Dependencies). Fehlt der Baukasten ganz, lädt WoW dieses Addon gar nicht
-- und zeigt es in der Addon-Liste als „Abhängigkeit fehlt“. Ist er zu alt, kommt hier eine Meldung statt eines Fehlers.
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 1 then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local L = Kit.NewAddon(ADDON, {
	title = "Kaboom Looter",
	desc = "Zählt beim Farmen Gold und Beute: Zeit, Gold, Wert der Gegenstände, Gold pro Stunde. Pause startet beim nächsten Kampf von selbst wieder.",
	icon = "Interface\\Icons\\INV_Misc_Bag_10",
	open = function() KaboomLooter:Toggle() end,
})
_G.KaboomLooter = L

local OPT_DEFAULTS = {
	list = true,        -- Liste der Gegenstände rechts zeigen
	vendor = true,      -- ohne Marktpreis den Händlerpreis nehmen
	shown = true,       -- Fenster offen (wird gemerkt)
	alpha = 0.85,       -- Transparenz des Fensters (1 = deckend)
	button = true,      -- Knopf an der Minikarte
}

---------------------------------------------------------------------------
-- Sitzung
-- db.s = { state, elapsed (Sek. bis zum letzten Anhalten), startedAt (time() beim Start),
--          money (Kupfer), items = { [itemID] = Anzahl }, hidden = { [itemID] = true } }
---------------------------------------------------------------------------
local function newSession() return { state = "stop", elapsed = 0, money = 0, items = {}, hidden = {} } end

function L:State() return self.s and self.s.state or "stop" end
function L:Elapsed()
	local s = self.s
	if not s then return 0 end
	return s.elapsed + ((s.state == "run" and s.startedAt) and math.max(0, time() - s.startedAt) or 0)
end
local function fold(s)
	if s.state == "run" and s.startedAt then s.elapsed = s.elapsed + math.max(0, time() - s.startedAt) end
	s.startedAt = nil
end

function L:Start()
	local s = self.s
	if s.state == "run" then return end
	s.state, s.startedAt = "run", time()
	self:Fire("CHANGED")
end
function L:Pause()
	local s = self.s
	if s.state == "pause" then return end
	fold(s)
	s.state = "pause"
	self:Fire("CHANGED")
end
function L:Stop()
	local s = self.s
	if s.state == "stop" then return end
	fold(s)
	s.state = "stop"
	self:Fire("CHANGED")
end
function L:Reset()
	local state = self:State()
	self.db.s = newSession()
	self.s = self.db.s
	if state == "run" then self.s.state, self.s.startedAt = "run", time() end
	self:Fire("CHANGED")
end
function L:HideItem(itemID)
	self.s.hidden[itemID] = true
	self:Fire("CHANGED")
end

---------------------------------------------------------------------------
-- Werte
---------------------------------------------------------------------------
-- Stückpreis, Quelle ("markt"/"händler"/nil)
function L:Value(itemID)
	local p = Kit.Price(itemID)
	if p then return p, "markt" end
	if self.opt.vendor then
		local v = Kit.VendorPrice(itemID)
		if v and v > 0 then return v, "händler" end
	end
	return 0, nil
end

-- Liste: { itemID, n, each, total, src }, nach Gesamtwert sortiert; dazu Summe und teuerster Fund
function L:Summary()
	local list, sum, best = {}, 0, nil
	for id, n in pairs(self.s.items) do
		if not self.s.hidden[id] then
			local each, src = self:Value(id)
			local e = { itemID = id, n = n, each = each, total = each * n, src = src }
			list[#list + 1] = e
			sum = sum + e.total
			if each > 0 and (not best or each > best.each) then best = e end
		end
	end
	table.sort(list, function(a, b)
		if a.total ~= b.total then return a.total > b.total end
		return a.itemID < b.itemID
	end)
	return list, sum, best
end

function L:PerHour(total)
	local t = self:Elapsed()
	if t < 60 then return nil end
	return total * 3600 / t
end

---------------------------------------------------------------------------
-- Beute erkennen
---------------------------------------------------------------------------
-- Spiel-Texte ("Ihr erhaltet Beute: %s." usw.) in Suchmuster umwandeln
local function toPattern(fmt)
	if type(fmt) ~= "string" then return nil end
	fmt = fmt:gsub("%%%d%$", "%%")                       -- %1$s -> %s
	fmt = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")  -- Sonderzeichen schützen
	fmt = fmt:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
	return "^" .. fmt .. "$"
end
local PAT_MULTI = toPattern(_G.LOOT_ITEM_SELF_MULTIPLE)
local PAT_ONE = toPattern(_G.LOOT_ITEM_SELF)

local function addItem(link, n)
	local id = tonumber(tostring(link):match("item:(%d+)"))
	if not id then return end
	local s = L.s
	s.items[id] = (s.items[id] or 0) + (n or 1)
	s.hidden[id] = nil
	Kit.RequestItem(id)
	L:Fire("CHANGED")
end

L:On("CHAT_MSG_LOOT", function(msg)
	if L:State() ~= "run" or type(msg) ~= "string" then return end
	-- geschützte Chatzeilen („secret“, z. B. in Instanzen) darf ein Addon nicht auswerten: überspringen (seit 0.5.3)
	if issecretvalue and issecretvalue(msg) then return end
	if canaccessvalue and not canaccessvalue(msg) then return end
	local link, n
	if PAT_MULTI then link, n = msg:match(PAT_MULTI) end
	if not link and PAT_ONE then link = msg:match(PAT_ONE) end
	if link then addItem(link, tonumber(n) or 1) end
end)

-- Gold: Zuwachs, solange das Beutefenster offen ist (oder gleich danach), oder passend zu einer
-- Beute-Geld-Meldung (Anteil in der Gruppe). Quest-Belohnungen und Verkäufe zählen nicht.
local lastMoney, looting, lootClosedAt, moneyMsgAt, pending = nil, false, 0, 0, nil
local function count(delta)
	if L:State() ~= "run" or delta <= 0 then return end
	L.s.money = L.s.money + delta
	L:Fire("CHANGED")
end
L:On("PLAYER_ENTERING_WORLD", function() lastMoney = GetMoney() end)
L:On("LOOT_OPENED", function() looting = true end)
L:On("LOOT_CLOSED", function() looting, lootClosedAt = false, GetTime() end)
L:On("CHAT_MSG_MONEY", function()
	moneyMsgAt = GetTime()
	if pending and GetTime() - pending.t < 1.5 then count(pending.delta) end
	pending = nil
end)
L:On("PLAYER_MONEY", function()
	local now = GetMoney()
	local delta = now - (lastMoney or now)
	lastMoney = now
	if delta <= 0 then return end
	local t = GetTime()
	if looting or t - lootClosedAt < 1.5 or t - moneyMsgAt < 1.5 then
		count(delta)
	else
		pending = { delta = delta, t = t }
	end
end)

-- Pause: beim nächsten Kampf läuft die Zählung von selbst wieder an
L:On("PLAYER_REGEN_DISABLED", function()
	if L:State() == "pause" then
		L:Start()
		L.Print("Kampf – Zählung läuft wieder.")
	end
end)

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
L:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomLooterDB = KaboomLooterDB or {}
	local db = KaboomLooterDB
	db.version = 1
	db.opt = db.opt or {}
	for k, v in pairs(OPT_DEFAULTS) do
		if db.opt[k] == nil then db.opt[k] = v end
	end
	db.window = db.window or {}
	db.s = db.s or newSession()
	db.s.items, db.s.hidden = db.s.items or {}, db.s.hidden or {}
	-- Offline-Zeit nicht mitzählen: beim Abmelden angehalten, hier weiter
	if db.s.state == "run" then db.s.startedAt = time() end
	db.minimap = db.minimap or {}
	L.db, L.opt, L.s = db, db.opt, db.s
	L:MakeButton()
	L:Fire("LOADED")
end)
L:On("PLAYER_LOGOUT", function()
	local s = L.s
	if s and s.state == "run" then fold(s) end
end)

-- Knopf an der Minikarte (seit 0.3.0): Beutel, Klick öffnet/schließt das Fenster
function L:MakeButton()
	if self.button then
		self.button:SetShown(self.opt.button)
		return
	end
	if not self.opt.button then return end
	self.button = Kit.W.MinimapButton({
		name = "KaboomLooterMinimapButton",
		icon = "Interface\\Icons\\INV_Misc_Bag_10",
		title = "Kaboom Looter",
		tip = "Klick: Looter-Fenster öffnen oder schließen.",
		angle = 115,
		store = function() return L.db.minimap end,
		onClick = function() L:Toggle() end,
	})
end
function L:SetButton(on)
	self.opt.button = on and true or false
	self:MakeButton()
end
L:MinimapOption(function() return L.opt and L.opt.button and true or false end, function(on) L:SetButton(on) end)

SLASH_KABOOMLOOTER1 = "/looter"
SLASH_KABOOMLOOTER2 = "/kloot"
SlashCmdList.KABOOMLOOTER = function(msg)
	if not L.db then return end
	msg = strlower(strtrim(msg or ""))
	if msg == "start" then L:Start()
	elseif msg == "pause" then L:Pause()
	elseif msg == "stop" then L:Stop()
	elseif msg == "reset" or msg == "zurücksetzen" then L:Reset()
	else L:Toggle() end
end
