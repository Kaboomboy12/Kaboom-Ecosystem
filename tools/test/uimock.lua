-- Aufzeichnende Nachbildung für Oberflächen-Code (lua5.1), baut auf mock.lua auf.
-- Jedes Element (Frame, Textur, Text, Linie, Schrift) merkt sich seinen Endzustand.
-- M.uidump() gibt alle Elemente in Erzeugungsreihenfolge aus → Vergleich alt/neu.
local M = dofile("mock.lua")
M.objs = {}
geterrorhandler = function() return function(e) if M.logf then M.logf("ERRHANDLER " .. tostring(e)) end end end
M.log = {}
local function log(s) M.log[#M.log + 1] = s end
M.logf = log

local Obj = {}
local objMeta

local function ref(v)
	if type(v) == "table" and rawget(v, "_id") then return "#" .. v._id end
	if type(v) == "function" then return "fn" end
	return v
end

local function new(kind, name, parent)
	local o = { _id = #M.objs + 1, _type = kind, _name = name, _parent = parent, _props = {}, _points = {}, _scripts = {}, _shown = true, _calls = {} }
	setmetatable(o, objMeta)
	M.objs[#M.objs + 1] = o
	if name then _G[name] = o end
	return o
end
M.newObj = new

-- Ankerpunkte normalisieren: point, rel, relPoint, x, y
function Obj:SetPoint(point, a, b, c, d)
	local rel, relPoint, x, y
	if type(a) == "number" then x, y = a, b
	elseif a == nil then
	else
		rel = a
		if type(b) == "string" then relPoint, x, y = b, c, d else x, y = b, c end
	end
	if type(rel) == "string" then rel = _G[rel] or rel end
	self._points[point] = { ref(rel or self._parent or "?"), relPoint or point, x or 0, y or 0 }
end
function Obj:RegisterEvent(ev)
	if M.badEvents and M.badEvents[ev] then error("unbekanntes Ereignis " .. ev) end
	M.events[ev] = M.events[ev] or {}
	table.insert(M.events[ev], self)
end
function Obj:ClearAllPoints() self._points = {} end
function Obj:SetAllPoints(rel)
	rel = rel or self._parent
	self:SetPoint("TOPLEFT", rel, "TOPLEFT", 0, 0)
	self:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
end
function Obj:GetNumPoints() local n = 0 for _ in pairs(self._points) do n = n + 1 end return n end
function Obj:SetSize(w, h) self._props.Width = { w } self._props.Height = { h or w } end
function Obj:GetSize() return self:GetWidth(), self:GetHeight() end
function Obj:GetWidth() local v = self._props.Width return v and v[1] or (M.defaultW or 200) end
function Obj:GetHeight() local v = self._props.Height return v and v[1] or (M.defaultH or 200) end
function Obj:Show() if not self._shown then self._shown = true local s = self._scripts.OnShow if s then s(self) end end end
function Obj:Hide() if self._shown then self._shown = false local s = self._scripts.OnHide if s then s(self) end end end
function Obj:SetShown(on) if on then self:Show() else self:Hide() end end
function Obj:IsShown() return self._shown end
function Obj:IsVisible()
	local o = self
	while o do
		if type(o) ~= "table" or not rawget(o, "_id") then return true end
		if not o._shown then return false end
		o = o._parent
	end
	return true
end
function Obj:SetScript(ev, fn) self._scripts[ev] = fn end
function Obj:GetScript(ev) return self._scripts[ev] end
function Obj:HookScript(ev, fn)
	local old = self._scripts[ev]
	self._scripts[ev] = function(...) if old then old(...) end return fn(...) end
end
function Obj:HasScript() return true end
function Obj:SetText(t)
	local old = self._props.Text and self._props.Text[1]
	self._props.Text = { t }
	local fs = rawget(self, "_fontString")
	if fs then fs:SetText(t) end
	if self._type == "EditBox" then
		local s = self._scripts.OnTextChanged
		local byUser = M.userInput or false
		M.userInput = false
		if s then s(self, byUser) end
	end
end
function Obj:SetFormattedText(fmt, ...) self:SetText(fmt:format(...)) end
function Obj:GetText()
	local v = self._props.Text
	if v then return v[1] end
	if self._type == "EditBox" then return "" end
	return nil
end
function Obj:GetStringWidth() local t = self:GetText() return t and #tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 6 or 0 end
function Obj:GetStringHeight() return 12 end
function Obj:GetUnboundedStringWidth() return self:GetStringWidth() end
function Obj:GetNumber() return tonumber(self:GetText()) or 0 end
function Obj:SetFontString(fs) self._fontString = fs self._props.FontString = { fs } end
function Obj:GetFontString() return rawget(self, "_fontString") end
function Obj:SetFocus()
	if M.focus == self then return end
	if M.focus then M.focus:ClearFocus() end
	M.focus = self
	local s = self._scripts.OnEditFocusGained if s then s(self) end
end
function Obj:ClearFocus()
	if M.focus ~= self then return end
	M.focus = nil
	local s = self._scripts.OnEditFocusLost if s then s(self) end
end
function Obj:HasFocus() return M.focus == self end
function Obj:SetChecked(v) self._props.Checked = { v and true or false } end
function Obj:GetChecked() local v = self._props.Checked return v and v[1] or false end
function Obj:IsMouseOver() return M.mouseOver == self end
function Obj:GetEffectiveScale() return 1 end
function Obj:GetScale() return 1 end
function Obj:GetLeft() local v = self._props.Left return v and v[1] or 10 end
function Obj:GetRight() return self:GetLeft() + self:GetWidth() end
function Obj:GetTop() local v = self._props.Top return v and v[1] or 500 end
function Obj:GetBottom() return self:GetTop() - self:GetHeight() end
function Obj:GetRect() return self:GetLeft(), self:GetBottom(), self:GetWidth(), self:GetHeight() end
function Obj:GetCenter() return self:GetLeft() + self:GetWidth() / 2, self:GetTop() - self:GetHeight() / 2 end
function Obj:GetParent() return self._parent end
function Obj:SetParent(p) self._parent = p self._props.Parent = { p } end
function Obj:GetName() return self._name end
function Obj:GetObjectType() return self._type end
function Obj:IsObjectType(t) return self._type == t end
function Obj:GetTextInsets() local v = self._props.TextInsets if v then return unpack(v, 1, 4) end return 0, 0, 0, 0 end
function Obj:GetFont() local v = self._props.Font if v then return unpack(v, 1, 3) end return "Fonts\\FRIZQT__.TTF", 12, "" end
function Obj:CopyFontObject(o) local p, s, f = o:GetFont() self._props.Font = { p, s, f } end
function Obj:SetFont(p, s, f) self._props.Font = { p, s, f } return true end
function Obj:GetFontObject() local v = self._props.FontObject return v and v[1] end
function Obj:GetNormalTexture() return nil end
function Obj:GetFrameLevel() local v = self._props.FrameLevel return v and v[1] or 1 end
function Obj:GetFrameStrata() local v = self._props.FrameStrata return v and v[1] or "MEDIUM" end
function Obj:IsEnabled() local v = self._props.Enabled return not v or v[1] ~= false end
function Obj:Enable() self._props.Enabled = { true } end
function Obj:Disable() self._props.Enabled = { false } end
function Obj:SetEnabled(on) self._props.Enabled = { on and true or false } end
function Obj:GetAlpha() local v = self._props.Alpha return v and v[1] or 1 end
function Obj:GetVerticalScroll() return 0 end
function Obj:GetVerticalScrollRange() return 0 end
function Obj:GetChildren() local out = {} for _, o in ipairs(M.objs) do if o._parent == self and o._frame then out[#out + 1] = o end end return unpack(out) end
function Obj:GetRegions() return end
function Obj:GetDrawLayer() local v = self._props.DrawLayer return v and v[1] or "ARTWORK" end
function Obj:IsDragging() return false end
function Obj:GetID() local v = self._props.ID return v and v[1] or 0 end
function Obj:GetAtlas() local v = self._props.Atlas return v and v[1] end
function Obj:SetAtlas(a, ...) if M.noAtlas then return false end self._props.Atlas = { a, ... } return true end
function Obj:GetTexture() local v = self._props.Texture return v and v[1] end

local function child(kind)
	return function(self, name, layer, template, sub)
		local o = new(kind, name, self)
		o._layer = layer
		if layer then o._props.DrawLayer = { layer, sub } end
		return o
	end
end
Obj.CreateTexture = child("Texture")
Obj.CreateFontString = child("FontString")
Obj.CreateLine = child("Line")
Obj.CreateMaskTexture = child("MaskTexture")
function Obj:CreateAnimationGroup() return new("AnimationGroup", nil, self) end
function Obj:CreateAnimation(kind) return new("Animation:" .. tostring(kind), nil, self) end

local VERBS = { "Enable", "Disable", "Register", "Unregister", "Lock", "Unlock", "Start", "Stop", "Play", "Clear", "Add", "Raise", "Lower",
	"Highlight", "Unhighlight", "Click", "Insert", "Scroll", "Update", "Refresh", "Cancel", "Release", "Acquire", "Adjust", "Finish", "Restart", "Pause" }
objMeta = {
	__index = function(t, k)
		local f = Obj[k]
		if f then return f end
		if type(k) ~= "string" then return nil end
		if k:sub(1, 3) == "Set" then
			return function(self, ...) self._props[k:sub(4)] = { ... } end
		end
		if k:sub(1, 3) == "Get" then
			return function(self) local v = self._props[k:sub(4)] if v then return unpack(v) end end
		end
		if k:sub(1, 2) == "Is" or k:sub(1, 3) == "Has" or k:sub(1, 3) == "Can" then return function() return false end end
		for _, verb in ipairs(VERBS) do
			if k:sub(1, #verb) == verb then return function(self, ...) self._calls[k] = { ... } end end
		end
		return nil
	end,
}

CreateFrame = function(kind, name, parent, template)
	if M.noTemplates and template then error("kein Template " .. template) end
	local o = new(kind, name, parent)
	o._frame = true
	o._template = template
	if template then
		for t in tostring(template):gmatch("[^,%s]+") do
			local make = M.templates[t]
			if make then make(o) end
		end
	end
	return o
end
M.templates = {
	InsetFrameTemplate = function(o) o.Bg = o:CreateTexture(nil, "BACKGROUND") o.NineSlice = CreateFrame("Frame", nil, o) end,
	UIPanelButtonTemplate = function(o)
		o.Left = o:CreateTexture(nil, "BACKGROUND") o.Middle = o:CreateTexture(nil, "BACKGROUND") o.Right = o:CreateTexture(nil, "BACKGROUND")
		o.Text = o:CreateFontString(nil, "OVERLAY") o:SetFontString(o.Text)
	end,
}
CreateFont = function(name) local o = new("Font", name) return o end
UIParent = new("Frame", "UIParent") UIParent._frame = true
UIParent._props.Width = { 1920 } UIParent._props.Height = { 1080 }
GameTooltip = new("GameTooltip", "GameTooltip") GameTooltip._frame = true
GameTooltip._shown = false
for _, m in ipairs({ "AddLine", "AddDoubleLine", "SetOwner", "ClearLines", "SetText", "SetItemByID", "SetHyperlink" }) do
	GameTooltip[m] = function(self, ...) local a = { m } for i = 1, select("#", ...) do a[#a + 1] = tostring(ref((select(i, ...)))) end log("TT " .. table.concat(a, " ")) if m == "SetOwner" then self._owner = ... end end
end
GameTooltip.Show = function(self) self._shown = true log("TT Show") end
GameTooltip.Hide = function(self) self._shown = false log("TT Hide") end
GameTooltip.GetOwner = function(self) return self._owner end
for _, n in ipairs({ "GameFontNormal", "GameFontNormalSmall", "GameFontHighlight", "GameFontHighlightSmall", "GameFontDisable", "GameFontDisableSmall",
	"GameFontNormalLarge", "GameFontHighlightLarge", "GameFontNormalHuge", "GameFontRed", "GameFontGreen", "GameFontNormalMed3", "NumberFontNormal",
	"GameFontHighlightMedium", "GameFontNormalMed2", "GameFontHighlightHuge", "SystemFont_Shadow_Med1", "GameFontWhite", "GameFontNormalOutline", "QuestFont", "QuestTitleFont" }) do
	local f = new("Font", n) f._props.Font = { "Fonts\\FRIZQT__.TTF", n:find("Small") and 10 or (n:find("Large") and 16 or 12), "" }
end
GetCursorPosition = function() return M.cx or 100, M.cy or 100 end
IsMouseButtonDown = function() return M.mouseDown or false end
GetCursorInfo = function() return M.cursorKind, M.cursorID end
ClearCursor = function() M.cursorKind, M.cursorID = nil, nil log("ClearCursor") end
PixelUtil = { GetNearestPixelSize = function(v) return v end }
PlaySound = function(s) log("Sound " .. tostring(s)) end
SOUNDKIT = setmetatable({}, { __index = function(_, k) return k end })

-- Alle Elemente in Erzeugungsreihenfolge
local function val(v)
	v = ref(v)
	if type(v) == "number" then
		if v == math.floor(v) then return string.format("%d", v) end
		return string.format("%.4f", v)
	end
	if type(v) == "table" then return M.dump(v) end
	return tostring(v)
end
function M.objline(o)
	local parts = { "#" .. o._id, o._type }
	if o._name then parts[#parts + 1] = "name=" .. o._name end
	if o._parent then parts[#parts + 1] = "in=" .. val(o._parent) end
	if o._template then parts[#parts + 1] = "tpl=" .. o._template end
	if not o._shown then parts[#parts + 1] = "HIDDEN" end
	local keys = {}
	for k in pairs(o._props) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local a = {}
		local v = o._props[k]
		for i = 1, table.maxn(v) do a[i] = val(v[i]) end
		parts[#parts + 1] = k .. "(" .. table.concat(a, ",") .. ")"
	end
	local pts = {}
	for p, d in pairs(o._points) do pts[#pts + 1] = p .. ":" .. val(d[1]) .. "." .. d[2] .. "@" .. val(d[3]) .. "," .. val(d[4]) end
	table.sort(pts)
	if #pts > 0 then parts[#parts + 1] = "pts[" .. table.concat(pts, " ") .. "]" end
	local sc = {}
	for k in pairs(o._scripts) do sc[#sc + 1] = k end
	table.sort(sc)
	if #sc > 0 then parts[#parts + 1] = "on[" .. table.concat(sc, ",") .. "]" end
	local calls = {}
	for k, v in pairs(o._calls) do local a = {} for i = 1, table.maxn(v) do a[i] = val(v[i]) end calls[#calls + 1] = k .. "(" .. table.concat(a, ",") .. ")" end
	table.sort(calls)
	if #calls > 0 then parts[#parts + 1] = "did[" .. table.concat(calls, " ") .. "]" end
	return table.concat(parts, " ")
end
function M.uidump(from)
	local out = {}
	for i = from or 1, #M.objs do out[#out + 1] = M.objline(M.objs[i]) end
	return out
end
-- Skript eines Elements auslösen
function M.run(o, ev, ...)
	local s = o._scripts[ev]
	if s then return s(o, ...) end
end
return M
