-- Kaboom Kit: Hauptfenster mit Reitern, im selben Look wie ScalableLoot
-- Jedes Addon baut sein Fenster mit Kit.NewWindow und hängt Seiten an.
--
--   local win = Kit.NewWindow(A, {
--       name = "KaboomFarmFrame",     -- eindeutiger Rahmen-Name (ESC schließt)
--       title = "Kaboom Farm",
--       icon = "Interface\\Icons\\...",
--       w = 900, h = 560, minW = 700, minH = 420,
--       store = function() return A.db.window end,  -- Tabelle für Lage und Größe
--       bar = function(bar, win) ... end,           -- eigene Knöpfe in der Leiste oben
--       tick = function(win) ... end,               -- alle 0,1 s, solange offen
--   })
--   win:AddPage("Übersicht", build(frame), refresh(full), onShow)
--   win:Toggle()  /  win:Show("Übersicht")  /  win:SetStatus("Text")
local Kit = KaboomKit
local W = Kit.W
local C = W.C

local TAB_W = 96
W.TAB_GAP = 4 -- Abstand zwischen den unteren Reitern (wie in WoW, ohne Überlappung)
local Win = {}
Win.__index = Win

function Kit.NewWindow(A, opts)
	local self = setmetatable({}, Win)
	self.A = A or Kit
	self.opts = opts or {}
	self.pages, self.order, self.tabs = {}, {}, {}
	self.current = nil
	return self
end

function Win:AddPage(name, build, refresh, onShow)
	self.pages[name] = { build = build, refresh = refresh, onShow = onShow }
	table.insert(self.order, name)
	if not self.current then self.current = name end
end

local function call(self, where, fn, ...)
	return self.A.Call and self.A.Call(where, fn, ...) or Kit.Call(where, fn, ...)
end

function Win:Store()
	local s = self.opts.store and self.opts.store()
	return type(s) == "table" and s or nil
end

function Win:MinSize()
	local o = self.opts
	return o.minW or 640, o.minH or 400
end

function Win:SavedSize()
	local s = self:Store() or {}
	local minW, minH = self:MinSize()
	return math.max(minW, s.w or self.opts.w or minW), math.max(minH, s.h or self.opts.h or minH)
end

function Win:SavePos()
	local s, f = self:Store(), self.frame
	if not (s and f) then return end
	local point, _, _, x, y = f:GetPoint(1)
	s.point, s.x, s.y, s.w, s.h = point, x, y, f:GetWidth(), f:GetHeight()
end

local function setBounds(f, minW, minH)
	if f.SetResizeBounds then
		f:SetResizeBounds(minW, minH, 1900, 1200)
	elseif f.SetMinResize then
		f:SetMinResize(minW, minH)
	end
end

local function makeClassicFrame(name, title, icon)
	local f = W.NewFrame("Frame", name, UIParent, "PortraitFrameTemplate")
	if not (f.NineSlice or f.CloseButton or f.Bg) then return f, false end
	if f.SetTitle then
		f:SetTitle(title)
	else
		local t = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
		if t then t:SetText(title) end
	end
	if f.SetPortraitToAsset then
		pcall(f.SetPortraitToAsset, f, icon)
	else
		local p = f.portrait or (f.PortraitContainer and f.PortraitContainer.portrait)
		if p and SetPortraitToTexture then pcall(SetPortraitToTexture, p, icon) end
	end
	if f.CloseButton then f.CloseButton:SetScript("OnClick", function() f:Hide() end) end
	return f, true
end

function Win:MakeClassicTabs()
	local list = {}
	for i, name in ipairs(self.order) do
		local t = W.NewFrame("Button", self.frameName .. "Tab" .. i, self.frame, "PanelTabButtonTemplate")
		if not (t.Left or t.LeftActive or t.Text or t:GetFontString()) then return false end
		t:SetID(i)
		t:SetText(name)
		local fs = t.Text or t:GetFontString()
		local tw = math.max(TAB_W, math.floor(((fs and fs:GetStringWidth()) or 50) + 40))
		t.fixedW = tw
		if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0, tw) end
		t:SetWidth(tw)
		if i == 1 then
			t:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", 14, 2)
		else
			t:SetPoint("LEFT", list[i - 1], "RIGHT", W.TAB_GAP, 0)
		end
		t:SetScript("OnClick", function()
			if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
			self:ShowPage(name)
		end)
		list[i] = t
		self.tabs[name] = t
	end
	self.frame.Tabs = list
	self.frame.numTabs = #list
	return true
end

function Win:MakeModernTabs()
	local list = {}
	for i, name in ipairs(self.order) do
		local t = W.Button(self.frame, name, TAB_W, 24)
		t.modernTab = true
		if i == 1 then
			t:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", 14, -2)
		else
			t:SetPoint("LEFT", list[i - 1], "RIGHT", 4, 0)
		end
		t:SetScript("OnClick", function() self:ShowPage(name) end)
		list[i] = t
		self.tabs[name] = t
	end
end

function Win:ShowPage(name)
	if not self.pages[name] then name = self.order[1] end
	if not name then return end
	self.current = name
	for n, p in pairs(self.pages) do
		if p.frame then p.frame:SetShown(n == name) end
	end
	for n, b in pairs(self.tabs) do
		if self.classicTabs then
			if n == name then
				if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, b) end
			elseif PanelTemplates_DeselectTab then
				pcall(PanelTemplates_DeselectTab, b)
			end
			if b.fixedW then
				if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0, b.fixedW) end
				b:SetWidth(b.fixedW)
			end
		elseif b.modernTab then
			if n == name then b:SetLook({ 1, 0.82, 0, 0.14 }, C.gold) else b:SetLook() end
		end
	end
	W.CloseMenu()
	local p = self.pages[name]
	if p.onShow then call(self, "Seite " .. name, p.onShow) end
	if p.refresh then call(self, "Seite " .. name, p.refresh, true) end
end

function Win:Build()
	if self.frame then return end
	W.ApplyStyle()
	local o = self.opts
	local title = o.title or self.A.title or Kit.NAME
	local icon = o.icon or self.A.icon or W.QUESTION
	local fname = o.name or ("Kaboom" .. tostring(self.A.name) .. "Frame")
	self.frameName = fname
	local f, classic
	if W.Classic() then
		f, classic = makeClassicFrame(fname, title, icon)
	else
		f = CreateFrame("Frame", fname, UIParent)
	end
	self.frame, self.classicFrame = f, classic
	local s = self:Store() or {}
	local minW, minH = self:MinSize()
	f:SetSize(self:SavedSize())
	f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 0, s.y or 30)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetResizable(true)
	setBounds(f, minW, minH)
	f:EnableMouse(true)
	f:Hide()
	if not classic then
		W.Fill(f, C.window)
		W.Edge(f, C.boxEdge)
		local head = CreateFrame("Frame", nil, f)
		head:SetPoint("TOPLEFT", 1, -1)
		head:SetPoint("TOPRIGHT", -1, -1)
		head:SetHeight(22)
		W.Fill(head, C.bar)
		local t = W.Label(head, title, "GameFontNormal", "CENTER")
		t:SetPoint("CENTER")
		local close = W.Button(head, "X", 22, 18)
		close:SetPoint("RIGHT", -3, 0)
		close:SetScript("OnClick", function() f:Hide() end)
		W.Tip(close, "Schließen")
		local ic = f:CreateTexture(nil, "OVERLAY")
		ic:SetTexture(icon)
		ic:SetSize(42, 42)
		ic:SetPoint("TOPLEFT", 8, -6)
		ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end
	tinsert(UISpecialFrames, fname)

	local function startMove() f:StartMoving() end
	local function stopMove()
		f:StopMovingOrSizing()
		self:SavePos()
	end
	local drag = CreateFrame("Frame", nil, f)
	drag:SetPoint("TOPLEFT", 58, 0)
	drag:SetPoint("TOPRIGHT", -28, 0)
	drag:SetHeight(22)
	drag:EnableMouse(true)
	drag:RegisterForDrag("LeftButton")
	drag:SetScript("OnDragStart", startMove)
	drag:SetScript("OnDragStop", stopMove)

	-- Leiste oben: links eigene Knöpfe des Addons, rechts der Statustext
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT", 58, -24)
	bar:SetPoint("TOPRIGHT", -10, -24)
	bar:SetHeight(30)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", startMove)
	bar:SetScript("OnDragStop", stopMove)
	self.bar = bar
	local status = W.Label(bar, "", "GameFontHighlightSmall", "RIGHT")
	status:SetPoint("RIGHT", -4, 0)
	status:SetWordWrap(false)
	self.status = status
	if o.bar then call(self, "Leiste", o.bar, bar, self) end
	if not self.barLeft then status:SetPoint("LEFT", 4, 0) end

	if classic then self.classicTabs = self:MakeClassicTabs() end
	if not self.classicTabs and #self.order > 1 then self:MakeModernTabs() end

	local content = CreateFrame("Frame", nil, f)
	content:SetPoint("TOPLEFT", 12, -60)
	content:SetPoint("BOTTOMRIGHT", -10, 12)
	self.content = content

	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(f:GetFrameLevel() + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", stopMove)

	for _, name in ipairs(self.order) do
		local p = self.pages[name]
		p.frame = CreateFrame("Frame", nil, content)
		p.frame:SetAllPoints(content)
		p.frame:Hide()
		p.buildOk = call(self, "Aufbau " .. name, p.build, p.frame, self)
	end

	local acc = 0
	local owner = self.A.SafeUpdate or Kit.SafeUpdate
	f:SetScript("OnUpdate", owner(function() return "Seite " .. tostring(self.current) end, function(_, elapsed)
		acc = acc + elapsed
		if acc < 0.1 then return end
		acc = 0
		local p = self.pages[self.current]
		if p and p.refresh then p.refresh(false) end
		if o.tick then o.tick(self) end
	end))
	f:HookScript("OnShow", function()
		self:ShowPage(self.current)
		if o.onShow then call(self, "Fenster", o.onShow, self) end
	end)
	f:HookScript("OnHide", function()
		W.CloseMenu()
		if o.onHide then call(self, "Fenster", o.onHide, self) end
	end)
end

-- Für o.bar: Knöpfe links in die Leiste setzen; gibt die Stelle für den nächsten zurück
function Win:BarAdd(widget, gap)
	local x = self.barLeft or 0
	widget:ClearAllPoints()
	widget:SetPoint("LEFT", self.bar, "LEFT", x, 0)
	self.barLeft = x + widget:GetWidth() + (gap or 6)
	self.status:ClearAllPoints()
	self.status:SetPoint("RIGHT", -4, 0)
	self.status:SetPoint("LEFT", self.barLeft + 6, 0)
	return widget
end

function Win:SetStatus(text)
	if self.status then self.status:SetText(text or "") end
end

function Win:Show(page)
	self:Build()
	if page then self.current = page end
	if self.frame:IsShown() then self:ShowPage(self.current) else self.frame:Show() end
end
function Win:Hide() if self.frame then self.frame:Hide() end end
function Win:IsShown() return self.frame and self.frame:IsShown() end
function Win:Toggle()
	if self:IsShown() then self:Hide() else self:Show() end
end
-- Seite neu zeichnen, wenn sie gerade offen ist
function Win:Refresh(full)
	if not self:IsShown() then return end
	local p = self.pages[self.current]
	if p and p.refresh then call(self, "Seite " .. self.current, p.refresh, full ~= false) end
end
