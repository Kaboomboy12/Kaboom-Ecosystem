-- Vergleichstest Capital Widgets.lua: alle Bausteine in beiden Stilen bauen und bedienen, Endzustand aller Elemente ausgeben.
local M = dofile("uimock.lua")
local log = M.logf
C_AddOns = { GetAddOnMetadata = function() return "t" end }
for i = 1, 9 do M.items[i] = { name = "Ding" .. i } end
assert(loadfile("../../KaboomCapital/Core.lua"))("KaboomCapital", {})
local FB = ScalableLoot
FB.db = { errors = {} }
FB.opt = { fontScale = 1.2, style = "classic" }
FB.Print = function(fmt, ...) log("PRINT " .. (select("#", ...) > 0 and fmt:format(...) or fmt)) end
FB.PauseLooks = function(_, s) log("pause " .. s) end
ChatFrameUtil = { InsertLink = function() end }
ChatEdit_InsertLink = function() end
StackSplitFrame = M.newObj("Frame", "StackSplitFrame")
assert(loadfile(arg[1] or "../../KaboomCapital/Widgets.lua"))("KaboomCapital", {})
local W = FB.W
log("consts " .. M.dump({ W.QUESTION, W.LINE_TEX, W.DOT_TEX, W.SMALL_BONUS, W.STYLES }))

local function build(tag)
	W.ApplyStyle()
	log("== " .. tag .. " classic=" .. tostring(W.Classic()) .. " C=" .. M.dump(W.C))
	local root = CreateFrame("Frame", nil, UIParent)
	W.Fill(root, { 1, 0, 0, 1 }, "ARTWORK")
	local box = W.Box(root) log("box bg " .. tostring(box.bg and box.bg._id))
	W.Edge(root, { 0, 1, 0, 1 }) root:SetEdge({ 0, 0, 1, 1 }) M.run(root, "OnShow")
	W.Title(root, "Titel") W.Title(root, "T2", 5, -3)
	local l = W.Label(root, "Hallo", "GameFontHighlight", "RIGHT")
	local b = W.Button(root, "Knopf mit langem Text", 60, 20, tag .. "Btn")
	b:SetText("kurz") b:SetLook({ 1, 0.82, 0, 1 }, W.C.gold) b:SetLook() b:SetLook({ 0.2, 0.2, 0.2, 1 })
	W.Button(root)
	local e = W.Input(root, 90, true, 5) W.Input(root)
	M.run(e, "OnEditFocusGained") M.run(e, "OnEditFocusLost")
	local s = W.Input(root, 150)
	local ph = W.Placeholder(s, "Suchen …")
	local x = W.SearchClear(s)
	s:SetText("abc") log("x shown " .. tostring(x:IsShown()) .. " ph " .. tostring(ph:IsShown()))
	s:SetFocus() M.run(s, "OnEscapePressed") log("after esc1 '" .. s:GetText() .. "' focus " .. tostring(s:HasFocus()))
	M.run(s, "OnEscapePressed") log("after esc2 focus " .. tostring(s:HasFocus()))
	s:SetText("q") M.run(x, "OnEnter") M.run(x, "OnMouseDown") M.run(x, "OnMouseUp") M.run(x, "OnLeave") M.run(x, "OnClick")
	log("after x '" .. s:GetText() .. "' " .. tostring(x:IsShown()))
	local c = W.Check(root, "Prüfen") c:SetLabel("Anderes") c:SetLabel(nil)
	local m = W.MoneyInput(root)
	for _, v in ipairs({ 0, -5, 7, 150, 10001, 1234567 }) do m:Set(v) log("money " .. v .. " " .. m.g:GetText() .. "|" .. m.s:GetText() .. "|" .. m.c:GetText() .. " = " .. m:Get()) end
	M.run(m.g, "OnTabPressed") log("focus " .. tostring(M.focus and M.focus._id))
	local sel = {}
	local seg = W.Seg(root, { "Eins", "Zweiundzwanzig", "Drei" }, function(i) sel[#sel + 1] = i end)
	M.run(seg.buttons[2], "OnClick") seg:Select(3)
	W.Seg(root, { "A", "B" }, nil, { 40, 50 })
	log("seg " .. M.dump(sel) .. " idx " .. seg.index)
	W.Tip(b, "Titel", "Text") M.run(b, "OnEnter") M.run(b, "OnLeave") W.Tip(l, "Nur Titel") M.run(l, "OnEnter")
	-- Liste
	local made = 0
	local list = W.List(root, 20, function(f) made = made + 1 local r = CreateFrame("Button", nil, f) r.t = W.Label(r, "") return r end,
		function(r, item, idx) r.t:SetText(item .. "@" .. idx) end)
	list:SetSize(200, 100)
	local data = {} for i = 1, 23 do data[i] = "z" .. i end
	list:SetData(data) log("list off " .. list.offset .. " made " .. made)
	list:ScrollBy(3) list:ScrollBy(100) log("list off " .. list.offset)
	list:ScrollTo(2) log("list off " .. list.offset) list:ScrollTo(20) log("list off " .. list.offset)
	M.run(list, "OnMouseWheel", 1) log("wheel " .. list.offset)
	local children = {}
	for _, o in ipairs(M.objs) do if o._parent == list and o._frame then children[#children + 1] = o end end
	local bar = children[1]
	local up, down
	for _, o in ipairs(M.objs) do if o._parent == bar and o._type == "Button" then if up then down = down or o else up = o end end end
	M.run(up, "OnMouseDown") log("up " .. list.offset) local tick = up._scripts.OnUpdate tick(up, 0.2) tick(up, 0.2) log("held " .. list.offset) M.run(up, "OnMouseUp")
	M.run(down, "OnMouseDown") M.run(down, "OnHide")
	M.cy = 50 M.run(bar, "OnMouseDown") log("page " .. list.offset) M.cy = 900 M.run(bar, "OnMouseDown") log("page " .. list.offset)
	local track
	for _, o in ipairs(M.objs) do if o._parent == bar and o._type == "Frame" then track = o end end
	local thumb
	for _, o in ipairs(M.objs) do if o._parent == track then thumb = o end end
	M.cy = 300 M.run(thumb, "OnMouseDown") M.mouseDown = true M.cy = 250 thumb._scripts.OnUpdate(thumb, 0.1) log("drag " .. list.offset)
	M.mouseDown = false thumb._scripts.OnUpdate(thumb, 0.1) log("drag stop " .. tostring(thumb._scripts.OnUpdate))
	list:SetData({ "a", "b" }) list:SetData(nil) M.run(list, "OnSizeChanged")
	-- Menü
	local clicks = {}
	local entries = { { text = "A", onClick = function() clicks[#clicks + 1] = "A" end }, { text = "B lang lang lang lang lang lang lang lang", checked = true, color = { 1, 0, 0 } },
		{ text = "C", checked = false, disabled = true, keepOpen = true, onClick = function() clicks[#clicks + 1] = "C" end } }
	W.Menu(b, entries)
	local menu = ScalableLootMenu
	log("menu " .. M.objline(menu))
	W.Menu(b, entries) log("toggle " .. tostring(menu:IsShown()))
	M.cx, M.cy = 1900, 30 W.Menu(nil, function() return entries end, true)
	local rows = {}
	for _, o in ipairs(M.objs) do if o._parent == menu and o._type == "Button" then rows[#rows + 1] = o end end
	M.run(rows[1], "OnClick") M.run(rows[3], "OnClick") log("clicks " .. M.dump(clicks) .. " shown " .. tostring(menu:IsShown()))
	M.run(menu, "OnShow") local mu = menu._scripts.OnUpdate mu(menu, 0.05) mu(menu, 0.6) mu(menu, 0.7) log("idle " .. tostring(menu:IsShown()))
	M.mouseOver = menu menu:Show() mu(menu, 2) M.mouseOver = nil log("over " .. tostring(menu:IsShown()))
	W.CloseMenu()
	b._props.Left = { 1850 } b._props.Top = { 50 } W.Menu(b, entries) W.CloseMenu()
	-- Diagramm
	local ch = W.Chart(root, {})
	ch:SetSize(300, 150)
	ch:SetSpec({ empty = "Keine Daten" })
	local spec = { n = 6, yFormat = function(v) return string.format("%.0f", v) end, xLabels = { { 1, "Mo" }, { 4, "Do" } },
		lines = { { vals = { 10, 12, nil, 15, 14, 16 }, bridge = { 1, 1, 1, 0.5 } }, { vals = { nil, 5, nil, nil, 6, nil }, dots = true, color = { 1, 0, 0, 1 }, width = 1 } },
		bars = { { vals = { 3, nil, 5, -2, 1, 2 }, gap = true, color = function(v) if v < 0 then return { 1, 0, 0, 1 } end end } },
		hlines = { { 11, { 0, 1, 0, 1 }, true }, { 13, { 1, 1, 0, 1 } }, { 999, { 1, 1, 1, 1 } } },
		hover = function(i) return { "Kopf " .. i, { "L", "R" }, "Rest" } end, floor0 = true }
	ch:SetSpec(spec)
	ch:Hide() ch:SetSpec(spec) log("stale " .. tostring(ch.stale)) ch:Show() M.run(ch, "OnShow")
	local painter
	for _, o in ipairs(M.objs) do if o._frame and o._parent == nil and o._scripts.OnUpdate and not o._name then painter = o end end
	if painter and painter._shown then painter._scripts.OnUpdate(painter, 0) end
	M.run(ch, "OnSizeChanged") if painter and painter._shown then painter._scripts.OnUpdate(painter, 0) end
	ch:SetSpec({ n = 3, yMin = 0, yMax = 10, lines = { { vals = { 1, 2, 3 } } } })
	local mini = W.Chart(root, { mini = true }) mini:SetSize(80, 20) mini:SetSpec({ n = 4, lines = { { vals = { 4, 4, 4, 4 } } } })
	local plot = ch.plot
	ch:SetSpec(spec)
	M.run(plot, "OnEnter") M.cx = 160 plot._scripts.OnUpdate(plot, 0.1) plot._scripts.OnUpdate(plot, 0.1) M.cx = 20 plot._scripts.OnUpdate(plot, 0.1)
	M.run(plot, "OnLeave")
	W.ApplyFontScale()
	return root
end

build("klassisch")
FB.opt.style = "modern"
FB.opt.fontScale = 0.9
build("modern")
M.noTemplates = true
FB.opt.style = "classic"
build("ohne Vorlagen")
M.noTemplates = false
log("onepixel " .. W.OnePixel(UIParent) .. " F " .. tostring(W.F("GibtsNicht")) .. " " .. tostring(W.F() == W.F("GameFontNormal")))
log("NewFrame " .. W.NewFrame("Frame", nil, UIParent, "X")._id)

-- Namen auflösen
C_AuctionHouse.SendBrowseQuery = function(q) log("query " .. M.dump(q)) end
C_AuctionHouse.GetItemKeyInfo = function(k) if k.itemID == 5 then return { itemName = "Ding5" } end end
local results = {}
C_AuctionHouse.GetBrowseResults = function() return results end
local function done(id, name) log("done " .. tostring(id) .. " " .. tostring(name)) end
local function fail(why) log("fail " .. why) end
W.Resolve("", done, fail) W.Resolve("3", done, fail) W.Resolve("Ding4", done, fail)
W.Resolve("Unbekannt", done, fail)
FB.Scan = { ahOpen = true }
W.Resolve("Gold", done, fail, function() log("wait") end) log("resolving " .. tostring(W.Resolving()))
W.Resolve("Gold", done, fail)
results = { { itemKey = { itemID = 5 } }, { itemKey = { itemID = 6 } }, { itemKey = {} } }
M.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
M.items[6] = { name = "Goldbarren" } M.fire("GET_ITEM_INFO_RECEIVED")
M.advance(5)
W.Resolve("Golda", done, fail) M.items[7] = { name = "Golda" } results = { { itemKey = { itemID = 7 } } } M.fire("ITEM_KEY_ITEM_INFO_RECEIVED")
W.Resolve("Gol", done, fail) M.items[8] = { name = "Goldene Sache" } results = { { itemKey = { itemID = 6 } }, { itemKey = { itemID = 8 } } } M.fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED") M.advance(5)
W.Resolve("Zzz", done, fail) results = {} M.advance(5)
W.Resolve("Yyy", done, fail) results = { { itemKey = { itemID = 1 } } } M.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") M.advance(5)
W.Resolve("Fail", done, fail) M.fire("AUCTION_HOUSE_BROWSE_FAILURE") M.advance(5)
W.Resolve("Zu", done, fail) M.fire("AUCTION_HOUSE_CLOSED") log("closed " .. tostring(W.Resolving())) M.advance(5)
W.Resolve("Gol", done, fail) results = { { itemKey = { itemID = 8 } } } M.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") M.advance(5)
C_AuctionHouse.SendBrowseQuery = function() error("nein") end
W.Resolve("Err", done, fail) results = {} M.advance(5)
-- Links annehmen
local box = W.Input(UIParent, 100)
W.AcceptLinks(box, function(id, name) log("link " .. tostring(id) .. " " .. tostring(name)) end)
StackSplitFrame:Show()
ChatFrameUtil.InsertLink("|Hitem:4::|h[Ding4]|h")
box:SetFocus()
ChatFrameUtil.InsertLink("kein link") ChatFrameUtil.InsertLink("|Hitem:4::|h[Ding4]|h") log("split " .. tostring(StackSplitFrame:IsShown()))
box:SetFocus() ChatFrameUtil.InsertLink("|Hitem:5::|h[Ding5]|h")
M.now = M.now + 1 box:SetFocus() ChatEdit_InsertLink("|Hitem:6::|h[X]|h") M.advance(1)
M.cursorKind, M.cursorID = "item", 3 M.run(box, "OnReceiveDrag") M.cursorKind, M.cursorID = "item", 2 M.run(box, "OnMouseDown") M.run(box, "OnMouseDown")

for _, l in ipairs(M.log) do print(l) end
for _, l in ipairs(M.uidump()) do print(l) end
