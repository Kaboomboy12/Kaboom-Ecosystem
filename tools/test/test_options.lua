-- Vergleichstest Capital Options.lua: alle Unterseiten bauen und bedienen (Stil aus arg[2]), Endzustand ausgeben.
local M = dofile("uimock.lua")
local log = M.logf
local style = arg[2] or "classic"
C_AddOns = { GetAddOnMetadata = function() return "1.5.1" end, GetNumAddOns = function() return 3 end,
	GetAddOnInfo = function(i) return ({ "KaboomCapital", "Auctionator", "KaboomKit" })[i] end, IsAddOnLoaded = function(i) return i ~= 2 or M.aucLoaded end }
for i = 1, 9 do M.items[i] = { name = "Ding" .. i } end
C_Item.GetItemMaxStackSizeByID = function(id) return id == 1 and 20 or 1 end
M.templates.PortraitFrameTemplate = function(o) o.NineSlice = CreateFrame("Frame", nil, o) o.CloseButton = CreateFrame("Button", nil, o) o.Bg = o:CreateTexture(nil, "BACKGROUND") end
M.templates.PanelTabButtonTemplate = function(o) o.Left = o:CreateTexture(nil, "BACKGROUND") o.Text = o:CreateFontString(nil, "OVERLAY") o:SetFontString(o.Text) end
M.templates.GameTooltipTemplate = function(o) o.SetOwner = function() end o.SetItemByID = function() if M.tipHook then M.tipHook() end end o.NumLines = function() return 4 end end
UISpecialFrames = {}
ReloadUI = function() log("ReloadUI") end
assert(loadfile("../../KaboomCapital/Core.lua"))("KaboomCapital", {})
local FB = ScalableLoot
FB.db = { errors = {}, tags = {}, realms = {} }
FB.opt = { fontScale = 1.1, style = style, dock = true, trades = { mode = "merge", exclude = { ["Alt - Testrealm"] = true } }, tooltip = FB.TooltipDefaults() }
FB.Print = function(fmt, ...) log("PRINT " .. (select("#", ...) > 0 and fmt:format(...) or fmt)) end
FB.R = { analyse = { { itemID = 1, tags = { [5] = true } }, { itemID = 2, archived = true }, { itemID = 3 } }, hist = { [1] = {}, [2] = {} }, full = { [1] = {} }, trades = { {}, {} }, inv = { ["Testa - Testrealm"] = { bags = { [7] = 1 } } } }
FB.db.realms.x = FB.R
FB.PauseLooks = function() end
assert(loadfile("../../KaboomCapital/Widgets.lua"))("KaboomCapital", {})
FB.History = { house = "faction", scanHouse = "faction", HouseName = function(h) return h end, SetHouse = function() end, Price = function() end,
	ImportAuctionator = function(_, q) log("ImportAuctionator " .. tostring(q)) return 0 end }
FB.Scan = { ahOpen = false }
FB.SetActive = function() end
FB.FullScanReady = function() return false end
FB.Trades = { Chars = function() return M.chars or { "Testa - Testrealm", "Alt - Testrealm" } end, Invalidate = function() log("Trades:Invalidate") end }
FB.Tooltip = { stat = { calls = 0, added = 0, hook = "TooltipDataProcessor", skip = {} },
	Build = function(_, id, stack) if M.tipFail then error("kaputt", 0) end local l = { { "Kurs", tostring(id) .. (stack and " x20" or "") } } if id == 1 then l[2] = { "nur links" } end return l end }
FB.UpdateMinimapButton = function() log("UpdateMinimapButton") end
FB.minimapButton = { Place = function() log("Place") end }
assert(loadfile("../../KaboomCapital/Window.lua"))("KaboomCapital", {})
assert(loadfile(arg[1] or "../../KaboomCapital/Options.lua"))("KaboomCapital", {})
local O = FB.OptionsUI
FB:ShowWindow("Optionen")
local function byText(t, n)
	n = n or 1
	for _, o in ipairs(M.objs) do if (o._type == "Button" or o._type == "CheckButton") and (o:GetText() == t or (o.label and o.label:GetText() == t) or (type(o.text) == "table" and o.text.GetText and o.text:GetText() == t)) then n = n - 1 if n == 0 then return o end end end
	log("NICHT GEFUNDEN " .. t)
	return M.newObj("Frame")
end
local function click(t, n) M.run(byText(t, n), "OnClick", "LeftButton") end
local function toggle(t) local c = byText(t) c:SetChecked(not c:GetChecked()) M.run(c, "OnClick") end
-- Allgemein
click(">") click(">") click("<") log("font " .. FB.opt.fontScale) for i = 1, 8 do click(">") end log("font " .. FB.opt.fontScale) click("Reset") log("font " .. FB.opt.fontScale)
click("Modern") click("Jetzt neu laden") click("Klassisch")
for _, t in ipairs({ "Bei offenem Auktionshaus rechts daneben andocken", "AH-Favoriten koppeln: neuer Stern = anlegen, Stern weg = Archiv",
	"Verlauf aus Auctionator übernehmen (Tageswerte, nur wenn Auctionator geladen ist)", "Komplettscan beim Öffnen des AH (höchstens einmal pro Stunde)",
	"Kauf- und Verkaufsgelegenheiten links unter der Liste anzeigen", "Händlerkäufe für \"Deine Kosten\" mitzählen", "Goldmünze an der Minikarte (Klick öffnet das Portfolio)" }) do
	toggle(t) toggle(t)
end
FB.AnalyseUI = { dirtyList = false }
toggle("Kauf- und Verkaufsgelegenheiten links unter der Liste anzeigen") log("dirty " .. tostring(FB.AnalyseUI.dirtyList))
FB.opt.minimap = { angle = 40 } click("Zurücksetzen") log("angle " .. tostring(FB.opt.minimap.angle))
KaboomKit = {} O.Refresh()
log("opt " .. M.dump(FB.opt))
-- Tags
click("Tags")
local tagInput
for _, o in ipairs(M.objs) do if o._type == "EditBox" and o._parent == O.sub.Tags then tagInput = o end end
tagInput:SetText("Farm") click("Anlegen") tagInput:SetText("farm") M.run(tagInput, "OnEnterPressed") tagInput:SetText("") click("Anlegen")
local sw = {}
for _, o in ipairs(M.objs) do if o._parent == O.sub.Tags and o._type == "Button" and o._props.Width and o._props.Width[1] == 18 then sw[#sw + 1] = o end end
M.run(sw[4], "OnClick") tagInput:SetText("Kräuter") click("Anlegen")
FB:AddTag("Erz") FB:AddTag("Stoff")
log("tags " .. M.dump(FB.db.tags))
local tagList
for _, o in ipairs(M.objs) do if o._parent == O.sub.Tags and o.rows then tagList = o end end
tagList:SetSize(500, 300) tagList:Update()
local r = tagList.rows[2]
M.run(r.swatch, "OnClick") M.run(r.ren, "OnClick") r.edit:SetText("Kraut") M.run(r.ren, "OnClick")
M.run(r.ren, "OnClick") M.run(r.edit, "OnEscapePressed") M.run(r.ren, "OnClick") r.edit:SetText("Neu") M.run(r.edit, "OnEnterPressed")
M.run(r.del, "OnClick") M.advance(4) M.run(r.del, "OnClick") M.run(r.del, "OnClick")
M.run(r.swatch, "OnEnter")
r.item = nil M.run(r.swatch, "OnClick") M.run(r.ren, "OnClick") M.run(r.del, "OnClick")
log("tags " .. M.dump(FB.db.tags))
-- Tooltip
click("Tooltip")
local o = FB.opt.tooltip
local tipRows = {}
for _, ob in ipairs(M.objs) do if ob._parent == O.sub.Tooltip and ob._type == "Button" and ob._props.NormalTexture then tipRows[#tipRows + 1] = ob end end
M.run(tipRows[1], "OnClick") M.run(tipRows[4], "OnClick") M.run(tipRows[#tipRows], "OnClick") M.run(tipRows[#tipRows - 1], "OnClick")
local checks = {}
for _, ob in ipairs(M.objs) do if ob._parent == O.sub.Tooltip and ob._type == "CheckButton" then checks[#checks + 1] = ob end end
checks[2]:SetChecked(true) M.run(checks[2], "OnClick")
for i = #FB.TOOLTIP_LINES + 1, #checks do checks[i]:SetChecked(not checks[i]:GetChecked()) M.run(checks[i], "OnClick") end
click("Nur mit Umschalttaste") click("Nie") click("Immer")
local colors = {}
for _, ob in ipairs(M.objs) do if ob._parent == O.sub.Tooltip and ob._type == "Button" and ob._props.Width and ob._props.Width[1] == 20 and not ob._props.NormalTexture then colors[#colors + 1] = ob end end
M.run(colors[3], "OnClick")
log("tt " .. M.dump(FB.opt.tooltip))
FB.AnalyseUI.sel = 5 O.Refresh() FB.AnalyseUI.sel = nil
click("Alle Zeilen aus") click("Auf Standard zurück")
FB.R.analyse = {} O.Refresh() FB.R.analyse = { { itemID = 1, tags = { [5] = true } }, { itemID = 2, archived = true }, { itemID = 3 } }
FB:Fire("DATA") FB:Fire("LISTS")
-- Geschäfte
click("Geschäfte")
click("Einzeln: nur der Charakter, mit dem du gerade spielst") click("Zusammen: die angehakten Charaktere zusammenführen")
M.chars = { "Testa - Testrealm", "Alt - Testrealm", "Dritte - Testrealm" } O.Refresh()
local c2 = byText("Alt - Testrealm") c2:SetChecked(true) M.run(c2, "OnClick") c2:SetChecked(false) M.run(c2, "OnClick")
log("exclude " .. M.dump(FB.opt.trades))
-- Fehlerbericht
click("Fehlerbericht")
click("Alles markieren")
FB.db.errors[1] = { n = 2, where = "Analyse", msg = "oops", v = "1.5.1", first = "a", last = "b", stack = "Interface\\AddOns\\KaboomCapital\\Analyse.lua:5: x\nfremd\n  Interface/AddOns/KaboomCapital/Core.lua:9\nKaboomCapital 3\nKaboomCapital 4" }
FB.Tooltip.stat.skip = { kampf = 3, versteckt = 1 }
M.tipHook = function() FB.Tooltip.stat.calls = FB.Tooltip.stat.calls + 1 end
click("Fehlersuche starten")
click("Alles markieren")
FB.Tooltip.stat.calls = 5 FB.Tooltip.stat.added = 4 FB.Tooltip.stat.last = "ok"
M.tipHook = function() FB.Tooltip.stat.calls = FB.Tooltip.stat.calls + 1 FB.Tooltip.stat.added = FB.Tooltip.stat.added + 1 end
FB.opt.tooltip.when = "never" M.tipFail = true
click("Fehlersuche starten")
M.tipFail = false FB.UI.pages.Optionen.buildOk = false FB.opt.tooltip.when = "weird"
click("Fehlersuche starten")
local edit
for _, ob in ipairs(M.objs) do if ob._type == "EditBox" and ob._props.MultiLine then edit = ob end end
M.userInput = true edit:SetText("überschrieben") M.userInput = false
M.run(edit, "OnEditFocusGained") log("report " .. tostring(edit:GetText()))
click("Fehlerliste leeren") M.advance(4) click("Fehlerliste leeren") click("Sicher?")
log("errors " .. #FB.db.errors)
-- Bedienung / Führungen
click("Bedienung")
FB.TT.search = byText("Fehlersuche starten")
FB.TT.listSeg = byText("Alles markieren")
O.sub.Fehlerbericht:Show() O.sub.Optionen = nil
click("Liste")
local tourUI
for _, ob in ipairs(M.objs) do if ob._props.FrameStrata and ob._props.FrameStrata[1] == "FULLSCREEN" then tourUI = ob end end
M.advance(1)
if tourUI then tourUI._scripts.OnUpdate(tourUI, 0.2) end
click("Weiter") M.advance(1) click("Zurück") click("Beenden")
FB.Tour.Menu(byText("?")) click("Führung: Fenster") M.advance(2) click("Weiter") M.advance(2)
FB.Tour.Start("gibtsnicht") FB.Tour.Stop()
log("tours " .. #FB.Tour.list)
click("Allgemein")
for _, l in ipairs(M.log) do print(l) end
for _, l in ipairs(M.uidump()) do print(l) end
for _, e in ipairs(FB.db.errors) do print("ERR " .. e.where .. " " .. e.msg) end
