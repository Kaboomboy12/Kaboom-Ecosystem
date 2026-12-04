-- Vergleichstest Core: Formatierung, Gegenstände, Liste, Tags, Fehlerliste, Ereignisse, Start (DB-Aufbau), Namen, Chatbefehle.
local M = dofile("mock.lua")
local out = {}
local function P(label, v) out[#out + 1] = label .. " " .. M.dump(v) end
M.now = os.time({ year = 2026, month = 12, day = 1, hour = 10, min = 5 })
for i = 1, 12 do M.items[i] = { name = "Ding" .. i, q = 2, vendor = i * 10 } end
M.items[50] = { name = "Hammer des Nordwinds" }
C_Item.GetItemMaxStackSizeByID = function(id) if id == 3 then return nil end return id * 5 end
C_Item.GetItemInfo = function(id)
	local key = tonumber(id) or id
	if type(key) == "string" then for i, it in pairs(M.items) do if it.name == key then key = i break end end end
	local it = M.items[key]
	if it then return it.name, "|Hitem:" .. key .. "|h[" .. it.name .. "]|h", 2, 1, 1, "", "", 77, "", 1, 0, 7 end
end
C_Container = {
	GetContainerNumSlots = function(bag) return bag <= 1 and 3 or 0 end,
	GetContainerItemLink = function(bag, slot) if bag == 1 and slot == 2 then return "|cff|Hitem:7::|h[Ärger Ding]|h|r" end end,
}
C_AddOns = {
	GetAddOnMetadata = function(a, k) return k == "Version" and "1.5.0" or nil end,
	IsAddOnLoaded = function(n) return n == M.oldLoaded end,
}
-- Name: Vorname + Nachname über verschiedene Quellen
M.player = "Testa"
C_PlayerInfo = { GetSurname = function() return "Kugelblitz" end, GetName = function() return "Testa" end }
UnitPVPName = function() return "Hauptmann Testa der Große" end
UnitFullName = function() return "Testa", "Testrealm" end
UNKNOWNOBJECT = "Unbekannt"
-- Registrierung: ein Ereignis wird abgelehnt
local reg = getmetatable(CreateFrame("Frame")).__index
local realCreate = CreateFrame
CreateFrame = function(kind, name)
	local f = realCreate(kind, name)
	local base = f.RegisterEvent
	rawset(f, "RegisterEvent", function(self, ev) if ev == "GIBTS_NICHT" then error("unbekannt") end return base(self, ev) end)
	return f
end
local errs = {}
geterrorhandler = function() return function(e) errs[#errs + 1] = e end end
debugstack = function() return "Interface\\AddOns\\KaboomCapital\\Core.lua:1: hier\nanderes\nInterface\\AddOns\\KaboomCapital\\X.lua:2\nKaboomCapital 3\nKaboomCapital 4" end

M.load(arg[1] or "../../KaboomCapital/Core.lua")
local FB = ScalableLoot
P("name/version", { FB.NAME, FB.VERSION, FB.MAX_ANALYSE, BINDING_HEADER_SCALABLELOOT, BINDING_NAME_SCALABLELOOT_WINDOW })
P("tooltip lines", FB.TOOLTIP_LINES)
P("tooltip defaults", FB.TooltipDefaults())
-- Formatierung
for _, c in ipairs({ 0, 5, 99, 100, 101, 10000, 12345, 1234567, -2050, 10000000000, 99.7, "x", nil }) do
	P("money " .. tostring(c), { FB.MoneyPlain(c), FB.MoneyColored(c), FB.Money(c), { FB.SplitMoney(c) } })
end
P("join", { FB.JoinMoney(1, 2, 3), FB.JoinMoney("4", nil, "x") })
BreakUpLargeNumbers = function(n) local s = tostring(n) return (s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")) end
C_CurrencyInfo = { GetCoinTextureString = function(c) return "COIN" .. c end }
P("num", { FB.Num(1234567.6), FB.Num(-5000), FB.Num(nil), FB.Num(999) })
P("money coin", { FB.Money(12345), FB.MoneyPlain(123456789) })
C_CurrencyInfo = { GetCoinTextureString = function() error("x") end }
P("money coin err", FB.Money(5))
C_CurrencyInfo = nil
for _, p in ipairs({ 0, 0.04, 0.06, -0.06, -0.04, 12.345, -7.25, 100 }) do P("pct " .. p, FB.Pct(p)) end
P("pct nil", FB.Pct(nil))
local h = math.floor(M.now / 3600)
P("hours", { FB.HourNow() == h, FB.HourOfDay(h), FB.Weekday(h), FB.Weekday(h + 24 * 5), FB.DAYS })
P("range", { FB.HourRange(0, 3), FB.HourRange(22, 2), FB.HourRange(23, 3), FB.HourRange(9, 1) })
for _, s in ipairs({ -5, 0, 89, 90, 1800, 3599, 3600, 5400, 86400, 172799, 172800, 1000000 }) do P("ago " .. s, FB.Ago(s)) end
P("ago nil", FB.Ago(nil))
-- Gegenstände
P("itemname", { FB.ItemName(1), FB.ItemName(99), FB.ItemName(nil) })
P("icon", { FB.ItemIcon(1), FB.ItemIcon(nil) })
P("stack", { (FB.MaxStack(2)), (FB.MaxStack(3)) }) -- nur der erste Wert zählt
P("norm", { FB.NormName("  ÄrgER Öl Über  "), FB.NormName(nil) })
P("parse", { { FB.ParseItem("") }, { FB.ParseItem("  12 ") }, { FB.ParseItem("|Hitem:4::|h[Vier]|h") }, { FB.ParseItem("|Hitem:99::|h[Neu]|h") },
	{ FB.ParseItem("Ding5") }, { FB.ParseItem("Quatsch") }, { FB.ParseItem(nil) } })
P("bags", { { FB.FindInBagsByName("ärger ding") }, { FB.FindInBagsByName("nix") }, { FB.FindInBagsByName("  ") } })
-- Fehler vor dem Laden der DB
P("call ok", FB.Call("t", function(a, b, c) out[#out + 1] = "args " .. tostring(a) .. tostring(b) .. tostring(c) end, 1, nil, 3))
FB.Call("früh", function() error("früher Fehler", 0) end)
-- Ereignisse
P("on bad", FB:On("GIBTS_NICHT", function() end))
P("on good", FB:On("BAG_UPDATE", function(...) out[#out + 1] = "bag " .. M.dump({ ... }) end))
FB:On("BAG_UPDATE", function() error("kaputt", 0) end)
FB:On("BAG_UPDATE", function() out[#out + 1] = "bag2" end)
M.fire("BAG_UPDATE", 3, "x")
M.fire("NIX")
FB:Listen("TEST", function(a) out[#out + 1] = "listen " .. tostring(a) end)
FB:Listen("TEST", function() error({}) end)
FB:Fire("TEST", 7) FB:Fire("NIEMAND")
local su = FB.SafeUpdate("upd", function(s, e) if e > 1 then error("zu groß", 0) end out[#out + 1] = "upd " .. tostring(s) .. e end)
su("S", 0.5) su("S", 2)
su = FB.SafeUpdate(function() return "dyn" end, function() error("dyn", 0) end) su(1, 1)
FB.ReportError("plain text") FB.ReportError({ msg = "tbl", stack = "s" }, "w") M.now = M.now + 61 FB.ReportError("plain text") FB.Call("früh", function() error("früher Fehler", 0) end)
-- Datenbank: alte Daten mit Resten
ScalableLootDB = { version = 0, disabled = true, inst = 5, opt = { fontScale = 1.3, tooltip = { lines = { { key = "kurs", on = false }, { key = "weg", on = true }, { key = "stock", on = false }, { key = "trend", on = false } } } },
	realms = { ["Testrealm - Alliance"] = { analyse = { { itemID = 1, name = "Ding1" }, { itemID = 50, name = "Hammer des Nordwinds" }, { itemID = 2, name = "Ding2", archived = true } },
		inv = { ["Testa - Testrealm"] = { bags = {} } }, chars = { ["Testa - Testrealm"] = true }, trades = { { c = "Testa - Testrealm", n = 1 }, { c = "Andere - Testrealm" } } } } }
M.fire("ADDON_LOADED", "Anderes")
P("db before", ScalableLootDB.opt.fontScale ~= nil and FB.db == nil)
M.fire("ADDON_LOADED", "KaboomCapital")
P("db", ScalableLootDB)
P("fresh", FB.freshDB)
FB:Listen("LOADED", function() out[#out + 1] = "LOADED " .. tostring(FB.R ~= nil) end)
P("fullname", FB.FullName())
M.oldLoaded = "ScalableLoot"
M.fire("PLAYER_LOGIN")
P("realm", { FB.realmKey, FB.R })
P("charkey", FB.CharKey())
P("candidates", FB.NameCandidates())
-- Liste
FB:Listen("LISTS", function() out[#out + 1] = "LISTS" end)
P("add", { FB:AddAnalyse(nil) })
P("add 3", { FB:AddAnalyse(3) }) P("add 3 again", { FB:AddAnalyse(3, "egal") }) P("add 4", { FB:AddAnalyse(4, "Vier") })
P("find", { FB:FindAnalyse(4) }) P("find no", { FB:FindAnalyse(77) })
FB:SetArchived(4, true) FB:SetArchived(77, true)
P("archived", FB:ArchivedCount())
P("tracked", { FB:TrackedIDs() })
FB:SetArchived(4, false)
FB:RemoveAnalyse(3) FB:RemoveAnalyse(77)
P("analyse", FB:Analyse())
for i = 1, 120 do FB:AddAnalyse(100 + i) end
P("full", { #FB:Analyse(), FB:AddAnalyse(999) })
-- Tags
P("tag empty", { FB:AddTag("  ") })
P("tag a", { FB:AddTag("Farm") }) P("tag dup", { FB:AddTag(" farm ") }) P("tag b", { FB:AddTag("Kräuter", 3) })
for i = 1, 8 do FB:AddTag("T" .. i) end
P("tags", FB:Tags())
FB:RenameTag(2, "  Kräuter2 ") FB:RenameTag(2, " ") FB:RenameTag(99, "x")
FB:RecolorTag(2) FB:RecolorTag(8) FB:RecolorTag(99)
P("tag2", FB:TagByID(2)) P("tag8", FB:TagByID(8)) P("tag none", FB:TagByID(99))
FB:Analyse()[1].tags = { [1] = true, [2] = true }
FB:Analyse()[2].tags = { [2] = true }
P("tagtext", { FB:TagText(FB:Analyse()[1]), FB:TagText(FB:Analyse()[1], ", "), FB:TagText(nil), FB:TagText({}) })
P("tagcount", { FB:TagCount(2), FB:TagCount(1), FB:TagCount(5) })
P("colorcode", { FB.TagColorCode(nil), FB.TagColorCode({ color = { 0.5, 0, 1 } }) })
FB:DeleteTag(2)
P("after delete", { FB:Tags(), FB:Analyse()[1].tags, FB:Analyse()[2].tags })
P("palette", FB.PALETTE)
-- Chatbefehle
FB.ShowWindow = function(_, page) out[#out + 1] = "show " .. page end
FB.ToggleWindow = function() out[#out + 1] = "toggle" end
FB.OptionsUI = { Select = function(_, p) out[#out + 1] = "select " .. p end }
FB.Inventory = { Diagnose = function(_, q) out[#out + 1] = "diag " .. q end }
FB.Trades = { ImportMastercraft = function(_, v) out[#out + 1] = "mc " .. tostring(v) end }
FB.History = { ImportAuctionator = function(_, q) out[#out + 1] = "imp " .. tostring(q) return 0 end, CopyAuctionator = function(_, v) out[#out + 1] = "copy " .. tostring(v) end }
for _, cmd in ipairs({ "", "  FEHLER ", "errors", "bestand", "bestand  Ding1", "mastercraft", "name", "bericht", "hilfe", "Bedienung", "help", "auctionator", "irgendwas" }) do
	out[#out + 1] = "CMD [" .. cmd .. "]"
	SlashCmdList.SCALABLELOOT(cmd)
end
AUCTIONATOR_PRICE_DATABASE = { a = {} }
SlashCmdList.SCALABLELOOT("auctionator")
P("slash", { SLASH_SCALABLELOOT1, SLASH_SCALABLELOOT2 })
SlashCmdList.SCALABLELOOT("fehler leer")
P("errors after clear", FB.db.errors)
SlashCmdList.SCALABLELOOT("fehler")
P("errhandler", errs)
-- frische DB (leer), zweiter Start
M.chat = {}
for i = 1, 25 do FB.ReportError("viele " .. i, "x") end
P("max errors", #FB.db.errors)
ScalableLootDB = nil M.events = {} M.oldLoaded = nil
M.load(arg[1] or "../../KaboomCapital/Core.lua")
local FB2 = ScalableLoot
M.fire("ADDON_LOADED", "KaboomCapital") M.fire("PLAYER_LOGIN")
P("fresh db", { FB2.freshDB, ScalableLootDB })
FB2:AddTag("A") P("db tag", ScalableLootDB.tags)
P("errhandler", errs)
for _, l in ipairs(out) do print(l) end
for _, l in ipairs(M.chat or {}) do print("CHAT " .. l) end
