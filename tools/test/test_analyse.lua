-- Vergleichstest Capital Analyse.lua: Liste, Gruppen, Suche, Auswahl, Gelegenheiten, Preiswarnung, Detailseite,
-- Diagramme, Editor; Stil aus arg[2]. Mit echtem Core/History und erfundenen Preisen.
local M = dofile("uimock.lua")
local log = function(s) M.logf(s) if os.getenv("DBG") then io.stderr:write(s, "\n") end end
local style = arg[2] or "classic"
C_AddOns = { GetAddOnMetadata = function() return "1.5.1" end, IsAddOnLoaded = function() return false end }
M.now = os.time({ year = 2026, month = 12, day = 1, hour = 10, min = 5 })
for i = 1, 12 do M.items[i] = { name = "Ding" .. i, q = (i == 9) and 0 or 2 } end
M.items[3].name = "Goldbarren"
C_Item.GetItemQualityByID = function(id) local it = M.items[id] return it and it.q end
ITEM_QUALITY_COLORS = { [2] = { hex = "|cff1eff00" } }
M.templates.PortraitFrameTemplate = function(o) o.NineSlice = CreateFrame("Frame", nil, o) o.CloseButton = CreateFrame("Button", nil, o) o.Bg = o:CreateTexture(nil, "BACKGROUND") end
M.templates.PanelTabButtonTemplate = function(o) o.Left = o:CreateTexture(nil, "BACKGROUND") o.Text = o:CreateFontString(nil, "OVERLAY") o:SetFontString(o.Text) end
UISpecialFrames = {}
UnitFactionGroup = function() return "Alliance", "Allianz" end
GetSubZoneText = function() return "" end GetZoneText = function() return "" end GetMinimapZoneText = function() return "" end
C_Map = { GetBestMapForUnit = function() return nil end }
local ns = {}
assert(loadfile("../../KaboomCapital/Core.lua"))("KaboomCapital", ns)
local FB = ScalableLoot
assert(loadfile("../../KaboomCapital/History.lua"))("KaboomCapital", ns)
ScalableLootDB = { opt = { style = style, fontScale = 1, deals = true, trades = { mode = "merge", exclude = {} } }, tags = { { id = 1, name = "Farm", color = { 0.25, 0.81, 0.44 } }, { id = 2, name = "Erz", color = { 1, 0.48, 0.35 } } }, nextTag = 2,
	realms = { ["Testrealm - Alliance"] = { analyse = {
		{ itemID = 1, name = "Ding1", tags = { [1] = true }, wish = 1200 }, { itemID = 2, name = "Ding2", tags = { [1] = true, [2] = true } },
		{ itemID = 3, name = "Goldbarren", tags = {}, wish = 50 }, { itemID = 4, name = "Ding4", tags = {}, archived = true }, { itemID = 5, tags = { [9] = true } },
	}, hist = {} } } }
M.fire("ADDON_LOADED", "KaboomCapital")
M.fire("PLAYER_LOGIN")
FB.Print = function(fmt, ...) log("PRINT " .. (select("#", ...) > 0 and fmt:format(...) or fmt)) end
local H = FB.History
-- 30 Tage Verlauf für 1-3, stündlich wechselnd
local start = M.now - 30 * 86400
local saveNow = M.now
for t = start, saveNow, 3600 do
	M.now = t
	local h = tonumber(os.date("%H", t))
	H:Sample(1, 1000 + h * 10 + (t % 7) * 5, 100 + h, "faction")
	if t % 2 == 0 then H:Sample(2, 50000 - h * 300, 20 + (t % 5), "faction") end
	if t > saveNow - 3 * 86400 then H:Sample(3, 300 + (t % 11), 5, "faction") end
end
M.now = saveNow
H:Sample(1, 600, 90, "faction") H:Sample(2, 90000, 8, "faction")
H:FlushAll()
FB.R.full = { [6] = { t = M.now, p = 500, q = 50, d = { [tonumber(os.date("%Y%m%d", M.now))] = "500,50" } } }
FB.R.hist[7] = { h = {}, d = {} }
FB.PauseLooks = function() end
FB.Scan = { ahOpen = false }
FB.SetActive = function() end
FB.FullScanReady = function() return false end
FB.ShiftItem = function(_, id) log("ShiftItem " .. id) return M.shift end
FB.BuyInAH = function(_, id) log("BuyInAH " .. id) end
FB.QueueFavorite = function(_, id) log("QueueFavorite " .. id) end
FB.Trades = { Summary = function(_, id) return { buyQ = id == 1 and 10 or 0, buyM = 9000, buyAvg = id == 1 and 900 or nil, sellQ = id == 1 and 4 or 0, sellM = 5000, sellAvg = id == 1 and 1250 or nil,
	profit = id == 1 and 350 or (id == 2 and -20 or nil), since = id == 1 and M.now - 86400 * 3 or nil } end }
assert(loadfile("../../KaboomCapital/Widgets.lua"))("KaboomCapital", ns)
assert(loadfile("../../KaboomCapital/Window.lua"))("KaboomCapital", ns)
assert(loadfile(arg[1] or "../../KaboomCapital/Analyse.lua"))("KaboomCapital", ns)
assert(loadfile("../../KaboomCapital/Peek.lua"))("KaboomCapital", ns)
local A = FB.AnalyseUI
FB:ShowWindow("Analyse")
local frame = ScalableLootFrame
local function tick() frame._scripts.OnUpdate(frame, 0.2) end
local list = FB.TT.list
list:SetSize(290, 900)
local function rows()
	local out = {}
	for i, r in ipairs(list.rows) do if r:IsShown() and r.item then out[#out + 1] = i .. ":" .. (r.item.name or r.item.key or (r.item.deal and ("deal" .. r.item.itemID)) or (r.item.alert and ("alert" .. r.item.itemID)) or r.item.text or "?") end end
	return table.concat(out, " | ")
end
local function rowWhere(test) for _, r in ipairs(list.rows) do if r:IsShown() and r.item and test(r.item) then return r end end end
local function step(label) A.dirtyList = true tick() M.advance(2) tick() log("== " .. label .. ": " .. rows()) end
step("start")
log("zu beim Start", tostring(A.dealsClosed), tostring(A.sellsClosed), tostring(A.alertsClosed))
A.dealsClosed, A.sellsClosed, A.alertsClosed = nil, nil, nil
step("abschnitte offen")
-- Gruppen öffnen, sortieren
for _, key in ipairs({ "all", 1, "untagged", "archive" }) do local r = rowWhere(function(it) return it.head and it.key == key end) if r then M.run(r, "OnClick", "LeftButton") end end
step("groups open")
local farm = rowWhere(function(it) return it.head and it.key == 1 end)
M.run(farm.sort, "OnEnter") M.run(farm.sort, "OnClick") step("sort desc") M.run(farm.sort, "OnClick") step("sort asc") M.run(farm.sort, "OnClick")
-- Kauf-/Verkaufsgelegenheiten, Preiswarnung
local dealsHead = rowWhere(function(it) return it.deals end)
if dealsHead then M.run(dealsHead, "OnEnter") M.run(dealsHead.range, "OnClick") M.run(dealsHead.scope, "OnClick") M.run(dealsHead.range, "OnEnter") M.run(dealsHead.scope, "OnEnter") step("deals 24h all") M.run(dealsHead, "OnClick") step("deals closed") M.run(rowWhere(function(it) return it.deals end), "OnClick") step("deals open") end
local deal = rowWhere(function(it) return it.deal end)
if deal then M.run(deal, "OnEnter") M.run(deal, "OnMouseWheel", -1) M.run(deal, "OnClick", "RightButton") M.run(deal, "OnClick", "LeftButton") step("deal clicked") end
local alertsHead = rowWhere(function(it) return it.alerts end)
M.run(alertsHead, "OnEnter") M.run(alertsHead, "OnClick") step("alerts closed") M.run(rowWhere(function(it) return it.alerts end), "OnClick") step("alerts open")
local alert = rowWhere(function(it) return it.alert end)
M.run(alert, "OnEnter") M.run(alert, "OnClick", "LeftButton") step("alert open")
-- Gegenstand wählen: Preis, alle Zeiträume, Bestand
local item = rowWhere(function(it) return it.itemID == 1 and not it.deal and not it.alert end)
M.run(item, "OnEnter") M.run(item, "OnClick", "LeftButton") step("sel 1")
for r = 1, 4 do M.run(FB.TT.segRange.buttons[r], "OnClick") step("range " .. r) end
M.run(FB.TT.segView.buttons[2], "OnClick") step("stock view")
for r = 1, 4 do M.run(FB.TT.segRange.buttons[r], "OnClick") step("stock range " .. r) end
M.run(FB.TT.segView.buttons[1], "OnClick")
for _, c in ipairs({ A.supplyCheck, A.avgCheck, A.hlCheck, A.estCheck }) do c:SetChecked(false) M.run(c, "OnClick") step("check off") c:SetChecked(true) M.run(c, "OnClick") end
local plot = FB.TT.chart.plot
M.run(plot, "OnEnter") M.cx = 150 plot._scripts.OnUpdate(plot, 0.1) M.run(plot, "OnLeave")
-- Tag-Menü, Glocke, Archiv, Entfernen
M.run(FB.TT.tagBtn, "OnClick")
local menu = ScalableLootMenu
local function menuRow(i) local n = 0 for _, o in ipairs(M.objs) do if o._parent == menu and o._type == "Button" then n = n + 1 if n == i then return o end end end end
M.run(menuRow(2), "OnClick") step("tag toggled") W_ = nil
M.run(A.bellBtn, "OnEnter") M.run(A.bellBtn, "OnClick") step("editor")
A.RefreshEditor()
FB.W.CloseMenu()
-- Editor: vorhandenen speichern
local saveBtn
for _, o in ipairs(M.objs) do if o._type == "Button" and o:GetText() == "Speichern" then saveBtn = o end end
M.run(saveBtn, "OnClick") step("saved")
-- Editor: neuen anlegen über Namen
A.OpenEditor(nil) step("new editor")
local box
for _, o in ipairs(M.objs) do if o._type == "EditBox" and o._props.Width and o._props.Width[1] == 196 then box = o end end
box:SetText("Ding8") box:ClearFocus()
for _, o in ipairs(M.objs) do if o._type == "Button" and o:GetText() == "Anlegen" and o._shown then saveBtn = o end end
M.run(saveBtn, "OnClick") step("created 8")
A.OpenEditor(nil) box:SetText("Unbekanntes") M.run(saveBtn, "OnClick") step("unknown")
for _, o in ipairs(M.objs) do if o._type == "Button" and o:GetText() == "Abbrechen" then M.run(o, "OnClick") end end
FB:Fire("GET_ITEM_INFO_RECEIVED")
A.Select(1) step("sel again")
M.run(A.archiveBtn, "OnClick") step("archived") M.run(A.archiveBtn, "OnClick")
local removeBtn
for _, o in ipairs(M.objs) do if o._type == "Button" and o:GetText() == "Entfernen" then removeBtn = o end end
A.Select(8) step("sel 8") M.run(removeBtn, "OnClick") M.advance(4) M.run(removeBtn, "OnClick") M.run(removeBtn, "OnClick") step("removed 8")
-- Suche, auch außerhalb der Liste
local search = FB.TT.search
search:SetText("gold") step("search gold")
search:SetText("ding") step("search ding")
local more = rowWhere(function(it) return it.preview end)
if more then M.run(more, "OnClick", "LeftButton") step("preview") M.run(A.addBtn, "OnClick") step("added preview") end
local moreHead = rowWhere(function(it) return it.head and it.key == "more" end)
if moreHead then M.run(moreHead, "OnClick") step("more closed") end
search:SetText("") step("search cleared")
-- Tag-Filter (Chips)
local chips = FB.TT.chips
for _, o in ipairs(M.objs) do if o._parent == chips and o._type == "Button" and o._shown then M.run(o, "OnClick") step("chip " .. tostring(o:GetText())) end end
-- Auswählen, Häkchen, Sammelaktionen
M.run(A.selBtn, "OnClick") step("select mode")
local r1 = rowWhere(function(it) return it.itemID == 2 and not it.deal and not it.alert end)
r1.check:SetChecked(true) M.run(r1.check, "OnClick")
IsShiftKeyDown = function() return true end
local r2 = rowWhere(function(it) return it.itemID == 3 and not it.deal and not it.alert end)
if r2 then r2.check:SetChecked(true) M.run(r2.check, "OnClick") end
IsShiftKeyDown = function() return false end
step("checked " .. M.dump(A.CheckedIDs()))
M.run(A.bulkTag, "OnClick") M.run(menuRow(1), "OnClick") step("bulk tag")
A.allCheck:SetChecked(true) M.run(A.allCheck, "OnClick") step("all checked")
for _, o in ipairs(M.objs) do if o._type == "Button" and o:GetText() == "Archivieren" and o._parent == A.bulk then M.run(o, "OnClick") end end step("bulk archive")
A.allCheck:SetChecked(false) M.run(A.allCheck, "OnClick")
M.run(A.selBtn, "OnClick") step("select off")
-- Menü am Gegenstand
A.ItemMenu(UIParent, 6) M.run(menuRow(1), "OnClick") step("menu add 6")
A.ItemMenu(UIParent, 2) M.run(menuRow(3), "OnClick") step("menu remove 2") A.ItemMenu(UIParent, 7) M.run(menuRow(3), "OnClick") step("menu wish 7")
A.ShortPrice(nil) log("short " .. M.dump({ A.ShortPrice(5), A.ShortPrice(12345), A.ShortPrice(123456789), A.ShortPct(nil), A.ShortPct(3.21), A.ShortPct(-45.6) }))
-- Kompakt, Ereignisse, Portfolio
FB.UI.pages.Analyse.compact(true) step("compact") FB.UI.pages.Analyse.compact(false)
A.ShowPortfolio() step("portfolio")
local pfRow = rowWhere(function(it) return it.pf end) M.run(pfRow, "OnEnter") M.run(pfRow, "OnClick", "LeftButton")
FB:Fire("DATA") FB:Fire("INV") FB:Fire("LISTS") FB:Fire("WINDOW_OPEN") step("events")
M.shift = true M.run(rowWhere(function(it) return it.itemID and not it.head end), "OnClick", "LeftButton") M.shift = false
M.run(list.rows[2], "OnMouseWheel", -1)
FB.opt.deals = false step("no deals")
FB.R.analyse = {} step("empty")
FB.opt.deals = true A.dealsClosed, A.sellsClosed, A.alertsClosed = nil, nil, nil step("leere liste mit puffer")
-- 1.9.0: AH-Vorschau
do
	local ah = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
	ah.SelectBrowseResult = function() end
	ah:Show()
	M.fire("AUCTION_HOUSE_SHOW")
	FB.R.analyse = FB.R.analyse or {}
	local wasShown = ScalableLootFrame:IsShown()
	ScalableLootFrame:Hide()
	ah:SelectBrowseResult({ itemKey = { itemID = 1 } })
	local pk = _G.KaboomCapitalPeek
	log("vorschau zu: " .. tostring(pk and pk:IsShown()) .. " id " .. tostring(FB.AHPeek.id) .. " info " .. tostring(FB.AHPeek.info and FB.AHPeek.info:GetText()))
	for r = 1, 3 do M.run(FB.AHPeek.seg.buttons[r], "OnClick") log("vorschau range " .. r .. " " .. tostring(FB.AHPeek.chart.spec and (FB.AHPeek.chart.spec.n or FB.AHPeek.chart.spec.empty))) end
	FB.opt.ahPeekBars = true FB.AHPeek:Draw()
	local sp = FB.AHPeek.chart.spec
	log("balken " .. tostring(sp and sp.bars ~= nil) .. " ymin " .. tostring(sp and sp.yMin))
	FB.opt.ahPeekBars = nil
	ScalableLootFrame:Show()
	ah:SelectBrowseResult({ itemKey = { itemID = 777 } })
	log("capital offen: sel " .. tostring(A.sel) .. " vorschau " .. tostring(pk:IsShown()) .. " preview " .. tostring(A.previews[777] ~= nil))
	M.fire("AUCTION_HOUSE_CLOSED")
end
for _, l in ipairs(M.log) do print(l) end
for _, l in ipairs(M.uidump()) do print(l) end
for _, e in ipairs(FB.db.errors) do print("ERR " .. e.where .. " " .. e.msg) end
