-- Vergleichstest Capital Window.lua: Hauptfenster bauen (Stil aus arg[2]), andocken, Reiter, AH-Vergleich, Endzustand ausgeben.
local M = dofile("uimock.lua")
local log = M.logf
local style = arg[2] or "classic"
C_AddOns = { GetAddOnMetadata = function() return "t" end }
for i = 1, 9 do M.items[i] = { name = "Ding" .. i, q = (i == 4) and 0 or 2 } end
M.templates.PortraitFrameTemplate = function(o) o.NineSlice = CreateFrame("Frame", nil, o) o.CloseButton = CreateFrame("Button", nil, o) o.Bg = o:CreateTexture(nil, "BACKGROUND") end
M.templates.PanelTabButtonTemplate = function(o) o.Left = o:CreateTexture(nil, "BACKGROUND") o.Text = o:CreateFontString(nil, "OVERLAY") o:SetFontString(o.Text) end
M.templates.AuctionHouseFrameDisplayModeTabTemplate = function(o) o.Text = o:CreateFontString(nil, "OVERLAY") o:SetFontString(o.Text) end
for _, n in ipairs({ "PanelTemplates_TabResize", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab", "SetPortraitToTexture" }) do
	_G[n] = function(b, ...) local a = {} for i = 1, select("#", ...) do a[i] = tostring((select(i, ...))) end log(n .. " #" .. b._id .. " " .. table.concat(a, ",")) end
end
UISpecialFrames = {}
ITEM_QUALITY_COLORS = { [2] = { hex = "|cff1eff00" } }
UnitFactionGroup = function() return "Alliance", "Allianz" end
assert(loadfile("../../KaboomCapital/Core.lua"))("KaboomCapital", {})
local FB = ScalableLoot
FB.db = { errors = {} }
FB.opt = { fontScale = 1, style = style, dock = true }
FB.Print = function(fmt, ...) log("PRINT " .. (select("#", ...) > 0 and fmt:format(...) or fmt)) end
FB.R = { analyse = {} }
for i = 1, 6 do FB.R.analyse[i] = { itemID = i } end
FB.R.analyse[6].archived = true
FB.PauseLooks = function() end
assert(loadfile("../../KaboomCapital/Widgets.lua"))("KaboomCapital", {})
-- Daten anderer Dateien
local now = M.now
local prices = {
	faction = { [1] = { 1000, now - 3600, 5 }, [2] = { 500, now - 100, 9 }, [3] = { 2000, now - 40 * 86400 }, [4] = { 900, now }, [5] = { 50, now }, [6] = { 999, now } },
	neutral = { [1] = { 800, now - 7200, 2 }, [2] = { 600, now - 50 }, [3] = { 1500, now }, [4] = { 100, now }, [5] = { 40, now }, [6] = { 1, now } },
}
FB.History = {
	house = "faction", scanHouse = "faction",
	HouseName = function(h) return h == "neutral" and "Neutral" or "Allianz" end,
	SetHouse = function(_, h) log("SetHouse " .. h) FB.History.house = h end,
	Price = function(_, id, h) local p = prices[h][id] if p then return p[1], p[2], p[3] end end,
}
FB.Scan = { ahOpen = false, lastRoundAt = nil, Pending = function() return M.pending or 0 end, FullStatus = function() return M.fullStatus end }
FB.ScanNow = function() log("ScanNow") return true end
FB.FullScan = function(_, v) log("FullScan " .. tostring(v)) end
FB.FullScanReady = function() return M.fullReady end
FB.SetActive = function(_, on) log("SetActive " .. tostring(on)) end
FB.ShiftItem = function(_, id) log("ShiftItem " .. id) return M.shift end
FB.AnalyseUI = { ItemMenu = function(_, id) log("ItemMenu " .. id) end }
FB.Tour = { Menu = function() log("TourMenu") end }
FB:Listen("WINDOW_OPEN", function() log("WINDOW_OPEN") end)
assert(loadfile(arg[1] or "../../KaboomCapital/Window.lua"))("KaboomCapital", {})
local UI = FB.UI
UI:AddPage("Analyse", function(f) log("build Analyse") W_A = FB.W.Label(f, "A") end, function(full) log("refresh Analyse " .. tostring(full)) end, function() log("show Analyse") end, function(on) log("compact Analyse " .. tostring(on)) end)
UI:AddPage("Portfolio", function(f) log("build Portfolio") end, function(full) log("refresh Portfolio " .. tostring(full)) end)
UI:AddPage("Optionen", function() error("kaputt", 0) end)
log("pages " .. M.dump(UI.order))

-- ohne Realm geht nichts
local R = FB.R FB.R = nil FB:ShowWindow() log("no R " .. tostring(FB:WindowShown())) FB.R = R
FB:ToggleWindow()
log("shown " .. tostring(FB:WindowShown()))
local frame = ScalableLootFrame
frame._scripts.OnUpdate(frame, 0.05) frame._scripts.OnUpdate(frame, 0.06)
UI:ShowPage("Portfolio") UI:ShowPage("Gibtsnicht") log("current " .. UI.current)
-- Auktionshaus öffnen: Reiter anhängen, andocken
local ahf = M.newObj("Frame", "AuctionHouseFrame", UIParent) ahf._frame = true
ahf._props.Left = { 100 } ahf._props.Top = { 900 } ahf._props.Width = { 800 } ahf._props.Height = { 600 }
local t1 = M.newObj("Button", nil, ahf) t1._props.Left = { 110 } t1._props.Width = { 80 }
local t2 = M.newObj("Button", nil, ahf) t2._props.Left = { 193 } t2._props.Width = { 80 }
ahf.Tabs = { t1, t2 }
M.fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
FB.Scan.ahOpen = true FB.Scan.lastRoundAt = now - 60 M.pending = 3 M.fullStatus = "Komplettscan läuft" M.fullReady = true
M.fire("AUCTION_HOUSE_SHOW") M.advance(0)
M.run(ahf, "OnShow") M.advance(0)
frame._scripts.OnUpdate(frame, 0.2)
FB.History.house = "neutral" frame._scripts.OnUpdate(frame, 0.2)
local tab = ScalableLootAuctionTab
M.run(tab, "OnClick") log("after tab " .. tostring(FB:WindowShown())) M.run(tab, "OnClick")
M.run(tab, "OnEnter") M.run(tab, "OnLeave")
-- Knöpfe der Leiste
local function byText(t) for _, o in ipairs(M.objs) do if o._type == "Button" and o:GetText() == t then return o end end end
M.run(byText("Aktualisieren"), "OnClick") M.run(byText("Alles scannen"), "OnClick") M.run(byText("?"), "OnClick")
-- Wegziehen löst vom AH, Andocken setzt zurück
local drags = {}
for _, o in ipairs(M.objs) do if o._scripts.OnDragStart then drags[#drags + 1] = o end end
M.run(drags[1], "OnDragStart") M.run(drags[1], "OnDragStop") log("opt.window " .. M.dump(FB.opt.window))
frame._scripts.OnUpdate(frame, 0.2)
M.run(byText("Andocken"), "OnClick")
M.run(drags[2], "OnDragStart") M.run(drags[2], "OnDragStop")
-- Größe ziehen
for _, o in ipairs(M.objs) do if o._props.NormalTexture and o._parent == frame then M.run(o, "OnMouseDown") M.run(o, "OnMouseUp") end end
-- Reiter klicken
for _, o in ipairs(M.objs) do if o._type == "Button" and (o:GetText() == "Optionen" or o:GetText() == "Analyse") and o._parent == frame then M.run(o, "OnClick") end end
-- AH-Vergleich
M.run(byText("AH-Vergleich"), "OnClick")
local cmp = UI.compare
log("cmp data " .. M.dump(cmp.data))
cmp.list:SetSize(700, 200) cmp.list:Update()
local seg = FB.TT.cmpSeg
for i = 2, 3 do M.run(seg.buttons[i], "OnClick") log("mode " .. i .. " " .. M.dump(cmp.data)) end
cmp.list:Update()
local row = cmp.list.rows[1]
M.run(row, "OnEnter") M.run(row, "OnLeave") M.run(row, "OnClick", "LeftButton") M.shift = true M.run(row, "OnClick", "LeftButton") M.run(row, "OnClick", "RightButton")
row.item = nil M.run(row, "OnEnter") M.run(row, "OnClick", "LeftButton")
FB.History.house = "faction" frame._scripts.OnUpdate(frame, 0.2)
UI:ShowPage("Portfolio") log("cmp after page " .. tostring(cmp.panel:IsShown()))
M.run(byText("AH-Vergleich"), "OnClick") M.run(byText("Neu berechnen"), "OnClick") M.run(byText("Schließen"), "OnClick")
-- ohne Daten
FB.R.analyse = {} M.run(byText("AH-Vergleich"), "OnClick") M.run(byText("AH-Vergleich"), "OnClick")
-- AH schließen
FB.Scan.ahOpen = false M.fire("AUCTION_HOUSE_CLOSED") frame._scripts.OnUpdate(frame, 0.2)
FB.opt.dock = false FB.Scan.ahOpen = true FB:ShowWindow("Analyse") M.fire("AUCTION_HOUSE_SHOW") M.advance(0)
frame:Hide() FB:ShowWindow() FB:ToggleWindow() FB:ShowStandardAH() UI.RestoreBlizzard()
log("dock fn " .. tostring(UI.Dock ~= nil) .. " compact " .. tostring(UI.compact))
log("special " .. M.dump(UISpecialFrames))
-- 1.6.1: AH-Knöpfe bleiben im Vergleich aktiv, Klick schließt den Vergleich
FB:ShowWindow("Analyse")
local houseLog = {}
local setHouse = FB.History.SetHouse
FB.History.SetHouse = function(self, h) houseLog[#houseLog + 1] = h if setHouse then return setHouse(self, h) end end
M.run(FB.TT.cmpBtn, "OnClick")
local cmp = _G.ScalableLootCompare
local enabled = FB.TT.houseSeg.buttons[2]:IsEnabled()
local before = cmp:IsShown()
M.run(FB.TT.houseSeg.buttons[2], "OnClick")
log("vergleich offen " .. tostring(before) .. " knopf aktiv " .. tostring(enabled) .. " nach Klick offen " .. tostring(cmp:IsShown()) .. " haus " .. tostring(houseLog[#houseLog]))
-- 1.6.3: aus den Optionen führt ein AH-Knopf zurück zur Hauptseite
FB.UI:ShowPage("Optionen")
local was = FB.UI.current
M.run(FB.TT.houseSeg.buttons[1], "OnClick")
log("optionen -> " .. was .. " nach AH-Klick " .. tostring(FB.UI.current) .. " haus " .. tostring(houseLog[#houseLog]))
FB.History.SetHouse = setHouse
for _, l in ipairs(M.log) do print(l) end
for _, l in ipairs(M.uidump()) do print(l) end
for _, e in ipairs(FB.db.errors) do print("ERR " .. e.where .. " " .. e.msg) end
