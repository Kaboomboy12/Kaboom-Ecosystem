-- Vergleichstest Capital Widgets.lua: alle Bausteine in beiden Stilen bauen und bedienen, Endzustand aller Elemente ausgeben.
local M = dofile("uimock.lua")
local log = M.logf
C_AddOns = { GetAddOnMetadata = function() return "t" end }
for i = 1, 9 do M.items[i] = { name = "Ding" .. i } end
assert(loadfile("../../KaboomKit/Core.lua"))("KaboomKit")
local FB = KaboomKit
FB.db = { errors = {} }
FB.opt = { fontScale = 1.2, style = "classic" }
FB.Print = function(fmt, ...) log("PRINT " .. (select("#", ...) > 0 and fmt:format(...) or fmt)) end
ChatFrameUtil = { InsertLink = function() end }
ChatEdit_InsertLink = function() end
StackSplitFrame = M.newObj("Frame", "StackSplitFrame")
assert(loadfile(arg[1] or "../../KaboomKit/Widgets.lua"))("KaboomCapital", {})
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
	local menu = KaboomKitMenu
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

-- Kit-Bausteine
local host = CreateFrame("Frame", nil, UIParent) host:SetSize(400, 300)
local done = function(f, w, h) log("size " .. tostring(w) .. "x" .. tostring(h)) end
local grip = W.SizeGrip(host, nil, 90, nil, nil, done) M.run(grip, "OnMouseDown") M.run(grip, "OnMouseUp")
W.SizeGrip(CreateFrame("Frame", nil, UIParent), 50)
for _, st in ipairs({ "classic", "modern" }) do
	FB.opt.style = st W.ApplyStyle()
	local cb = W.CloseButton(host, function(self) log("close " .. st) end) M.run(cb, "OnClick")
	local cb2 = W.CloseButton(host) M.run(cb2, "OnClick")
	local cbx = W.CloseButton(host, function() error("zu") end) M.run(cbx, "OnClick")
	local box = W.CopyBox(host) box:SetText("Zeile 1\nZeile 2") box:SelectAll() box:SetText(nil)
	M.userInput = true box.edit:SetText("getippt") log("copy " .. box.edit:GetText())
	M.run(box.edit, "OnEditFocusGained") M.run(box, "OnMouseDown") M.run(box.scroll, "OnSizeChanged", 20) M.run(box.scroll, "OnSizeChanged", 300)
end
Minimap = M.newObj("Frame", "Minimap") Minimap:SetSize(140, 140)
local store = {}
local mm = W.MinimapButton({ name = "TestMM", icon = "ic", title = "Test", tip = "Hilfe", onClick = function(_, btn) log("mm click " .. tostring(btn)) end, store = function() return store end, angle = 45 })
W.MinimapButton({ title = nil })
M.run(mm, "OnEnter") M.run(mm, "OnClick", "LeftButton") M.run(mm, "OnMouseDown", "RightButton") M.run(mm, "OnMouseUp")
IsMouseButtonDown = function() return true end
M.cx, M.cy = 10, 10 M.run(mm, "OnMouseDown", "LeftButton") local up = mm._scripts.OnUpdate up(mm, 0.1) M.cx, M.cy = 11, 11 up(mm, 0.1)
M.cx, M.cy = 200, 300 up(mm, 0.1) M.run(mm, "OnEnter") M.run(mm, "OnMouseUp") M.run(mm, "OnClick", "LeftButton") log("angle " .. string.format("%.3f", store.angle or -1))
IsMouseButtonDown = function() return false end M.run(mm, "OnMouseDown", "LeftButton") mm._scripts.OnUpdate(mm, 0.1) M.run(mm, "OnHide")
mm:Place(90)
for _, real in ipairs({ true, false }) do
	M.noTemplates = not real
	local gf = W.GameFrame({ name = "GF" .. tostring(real), title = "Titel", icon = "Interface\\Icons\\X", w = 300, h = 200, onClose = function() log("gf close") end })
	M.run(gf.close, "OnClick") log("gf real " .. tostring(gf.kitReal))
	local gf2 = W.GameFrame() M.run(gf2.close, "OnClick") log("gf2 shown " .. tostring(gf2:IsShown()))
end
M.noTemplates = false
C_Texture = { GetAtlasInfo = function(n) if n == "questlog-main-background" then return {} end end }
W.GameFrame({ title = "Atlas" })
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
