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
FB.Trades = nil
assert(loadfile("../../KaboomCapital/Widgets.lua"))("KaboomCapital", ns)
assert(loadfile("../../KaboomCapital/Inventory.lua"))("KaboomCapital", ns)
assert(loadfile("../../KaboomCapital/Window.lua"))("KaboomCapital", ns)
assert(loadfile("../../KaboomCapital/Analyse.lua"))("KaboomCapital", ns)
assert(loadfile("../../KaboomCapital/Portfolio.lua"))("KaboomCapital", ns)
local I = FB.Inventory
local hold = { list = { { id = 1, n = 10, price = 1100 }, { id = 2, n = 2, price = 50000 } }, gold = 5000 }
local vals, snaps, fh = I:HourSeries(hold, 24)
print("hours", #vals, fh == FB.HourNow() - 23, vals[1], vals[24])
I.Holdings = function() FB.R.pfHours = { [FB.HourNow()] = 120000, [FB.HourNow() - 5] = 110000 } FB.R.pfDays = { [tonumber(date("%Y%m%d"))] = 120000 } FB.R.pfGoldDays = { [tonumber(date("%Y%m%d"))] = 5000 } FB.R.pfGoldHours = { [FB.HourNow()] = 5000 } return { list = { { id = 1, n = 10, price = 1100, value = 11000, name = "Ding1" }, { id = 2, n = 2, price = 50000, value = 100000, name = "Ding2" } }, gold = 5000, total = 116000, chars = {}, goldBy = {}, misc = { value = 0, list = {} } } end
FB:ShowWindow("Analyse")
FB.AnalyseUI.ShowPortfolio()
local P = FB.PortfolioUI
print("built", P.built, P.center and P.center:IsShown())
local last
local orig = P.chart.SetSpec
P.chart.SetSpec = function(self, spec) last = spec return orig(self, spec) end
P.chart._spec = nil
P:Refresh(true)
print("pfHours", FB.R.pfHours and next(FB.R.pfHours))
for i = 1, 3 do M.run(P.seg.buttons[i], "OnClick") local ch for _, h in ipairs(P.heads) do if h.key == "chg" then ch = h.label._props.text or h.text end end
print("range", P.range, ch, last and (last.n or last.empty), last and last.xLabels and last.xLabels[1] and last.xLabels[1][2], last and last.hover and last.hover(24)[1], last and last.hover and M.dump(last.hover(last.n or 1))) end
local function lastSpec() for _, l in ipairs(M.log) do end end
print("errors", #(FB.db.errors or {}))
for _, e in ipairs(FB.db.errors or {}) do print(e.msg or e.m or e[1] or e.text) end
