-- Kaboom Professions: Preiszeilen im Berufefenster und Gewinnspalte in der Rezeptliste.
-- Hängt sich nur an die offiziellen Berufefenster (neu: ProfessionsFrame, alt: TradeSkillFrame / CraftFrame).
-- Seit 0.2.0 schlicht eingebettet wie die Texte des Fensters selbst: kein Rahmen, kein Hintergrund,
-- Spielschrift (Beschriftung gold, Werte weiß), Gold mit Münzsymbolen. Einzelpreise der Zutaten im Tooltip.
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomProfessions) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local P = Kit.addons.KaboomProfessions
local W = Kit.W

local ROW_H = 14
local GREEN, RED, GREY = "|cff40c040", "|cffe04030", "|cff9d9d9d"

local function money(c) return Kit.Money(math.floor((c or 0) + 0.5)) end
local function signed(c)
	c = math.floor((c or 0) + 0.5)
	return (c >= 0 and (GREEN .. "+") or (RED .. "-")) .. "|r" .. Kit.Money(math.abs(c))
end
local function signedPlain(c)
	c = math.floor((c or 0) + 0.5)
	return (c >= 0 and GREEN .. "+" or RED .. "-") .. Kit.MoneyPlain(math.abs(c)) .. "|r"
end

---------------------------------------------------------------------------
-- Die Preiszeilen (drei Zeilen + ggf. Hinweis), ohne eigenen Rahmen
---------------------------------------------------------------------------
local panels = {} -- je Fenster einer: modern, trade, craft

local function makePanel(key, parent, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, ROW_H * 3)
	f:EnableMouse(true)
	-- je Zeile ein Text: goldene Beschriftung, Betrag direkt dahinter (wie die Zeilen des Fensters)
	f.lines = {}
	for i = 1, 5 do
		local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		l:SetPoint("RIGHT", f, "RIGHT", 0, 0)
		l:SetJustifyH("LEFT")
		l:SetWordWrap(false)
		f.lines[i] = l
	end
	-- Einzelpreise der Zutaten im Tooltip
	f:SetScript("OnEnter", function(self)
		local c = self.calc
		if not c then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Kaboom Professions")
		for _, d in ipairs(c.rows) do
			local nm = d.name or Kit.ItemName(d.id) or ("item:" .. d.id)
			local val = d.total and (Kit.Money(d.total) .. (d.src == "händler" and (GREY .. " (Händler)|r") or "")) or (GREY .. "kein Preis|r")
			GameTooltip:AddDoubleLine(d.count .. "× " .. nm, val, 1, 1, 1, 1, 1, 1)
		end
		if c.diff then
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine("Nach 5 % AH-Gebühr", signed(c.afterFee), 1, 0.82, 0, 1, 1, 1)
		end
		GameTooltip:AddLine("Preise: Kaboom Capital bzw. Capital Lite, Händlerware zum Händlerpreis.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	panels[key] = f
	return f
end

-- Zeilen mit Rechnung füllen; gibt die Höhe zurück
local GOLD_L = "|cffffd100"
local function put(f, i, label, value)
	f.lines[i]:SetText(GOLD_L .. label .. "|r " .. value)
	f.lines[i]:Show()
end
local function fillPanel(f, c)
	f.calc = c
	if not c then f:Hide() return 0 end
	for _, l in ipairs(f.lines) do l:Hide() end
	local n = 0
	local cost
	if c.missing > 0 then
		cost = c.cost > 0 and (GREY .. "mind.|r " .. money(c.cost)) or (GREY .. "–|r")
	else
		cost = money(c.cost)
	end
	n = n + 1 put(f, n, "Herstellungskosten:", cost)
	if c.out then
		local made = c.made or 1
		local lab = made ~= 1 and ("AH-Preis (" .. (made % 1 == 0 and tostring(made) or string.format("%.1f", made)) .. " St.):") or "AH-Preis:"
		n = n + 1 put(f, n, lab, c.outTotal and money(c.outTotal) or (GREY .. "–|r"))
	else
		n = n + 1 put(f, n, "AH-Preis:", GREY .. "stellt keinen Gegenstand her|r")
	end
	if c.diff then
		n = n + 1 put(f, n, "Gewinn:", signed(c.diff))
		n = n + 1 put(f, n, "Nach 5 % AH-Gebühr:", signed(c.afterFee))
	else
		n = n + 1 put(f, n, "Gewinn:", GREY .. "–|r")
		local note
		if c.out and c.missing > 0 then
			note = "Preis fehlt für " .. c.missing .. (c.missing == 1 and " Zutat." or " Zutaten.")
		elseif c.out then
			note = "Kein AH-Preis für den fertigen Gegenstand."
		end
		if note then
			n = n + 1
			f.lines[n]:SetText(GREY .. note .. "|r")
			f.lines[n]:Show()
		end
	end
	local h = ROW_H * n
	f:SetHeight(h)
	f:Show()
	return h
end

---------------------------------------------------------------------------
-- Neues Berufefenster (ProfessionsFrame)
---------------------------------------------------------------------------
local modernRecipeID
local function modernForm()
	local pf = _G.ProfessionsFrame
	return pf and pf.CraftingPage and pf.CraftingPage.SchematicForm
end
local function updateModern()
	local form = modernForm()
	if not form then return end
	local f = panels.modern or makePanel("modern", form, 300)
	if not (P.opt and P.opt.panel) or not modernRecipeID or not form:IsShown() then f:Hide() return end
	-- Unter die Zutaten, sonst unten links
	local anchor = form.OptionalReagents and form.OptionalReagents:IsShown() and form.OptionalReagents
		or form.Reagents and form.Reagents:IsShown() and form.Reagents
	f:ClearAllPoints()
	if anchor then
		f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -14)
	else
		f:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 14, 14)
	end
	fillPanel(f, P:Calc(P:RecipeModern(modernRecipeID)))
end

local function listValue(row, c)
	if not (P.opt and P.opt.column) or not c or not c.diff then
		row:SetText("")
		return
	end
	row:SetText(signedPlain(c.diff))
end

-- Rezeptliste: Gewinn links neben fremden Spalten (andere Addons), Rezeptname davor mit „…“ kürzen
local function otherTexts(frame, out)
	for _, r in ipairs({ frame:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "FontString" then out[#out + 1] = r end
	end
	for _, ch in ipairs({ frame:GetChildren() }) do
		if ch:IsShown() then
			for _, r in ipairs({ ch:GetRegions() }) do
				if r.GetObjectType and r:GetObjectType() == "FontString" then out[#out + 1] = r end
			end
		end
	end
	return out
end
local function layoutRow(frame)
	local fs = frame.kaboomProfit
	if not fs then return end
	local label = frame.Label or frame.Text or (frame.GetFontString and frame:GetFontString())
	local fl, fr = frame:GetLeft(), frame:GetRight()
	if not (fl and fr) then return false end
	-- fremde Texte im rechten Teil der Zeile suchen (z. B. Preise anderer Addons)
	local edge = fr - (frame.kaboomPad or 26)
	for _, r in ipairs(otherTexts(frame, {})) do
		if r ~= fs and r ~= label and r:IsShown() and (r:GetText() or "") ~= "" then
			-- nur rechtsbündige Spalten am Zeilenende zählen, nicht Texte direkt hinter dem Namen
			local l, rr = r:GetLeft(), r:GetRight()
			if l and rr and rr > fr - 40 and l > fl + (fr - fl) * 0.4 and l - 6 < edge then edge = l - 6 end
		end
	end
	fs:ClearAllPoints()
	fs:SetPoint("RIGHT", frame, "LEFT", edge - fl, 0)
	-- Rezeptname vor dem Gewinn abschneiden
	if label and label.GetLeft and label:GetLeft() then
		local stop = edge - ((fs:GetText() or "") ~= "" and (fs:GetStringWidth() + 6) or 0)
		local avail = math.floor(stop - label:GetLeft())
		if avail > 30 and label:GetStringWidth() > avail then
			label:SetWordWrap(false)
			label:SetWidth(avail)
		end
	end
	return true
end
local function layoutSoon(frame)
	if layoutRow(frame) == false then
		C_Timer.After(0, function() P.Call("Rezeptliste", layoutRow, frame) end)
	else
		-- andere Addons füllen ihre Spalte oft erst danach: einen Moment später noch einmal
		C_Timer.After(0.05, function() P.Call("Rezeptliste", layoutRow, frame) end)
	end
end

local function hookModern()
	local form = modernForm()
	if not form or form.kaboomHooked then return end
	form.kaboomHooked = true
	if form.Init then
		hooksecurefunc(form, "Init", function(_, recipeInfo)
			modernRecipeID = recipeInfo and recipeInfo.recipeID
			P.Call("Rezept anzeigen", updateModern)
		end)
	end
	form:HookScript("OnShow", function() P.Call("Rezept anzeigen", updateModern) end)
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected", function(_, recipeInfo)
			modernRecipeID = recipeInfo and recipeInfo.recipeID or modernRecipeID
			P.Call("Rezept anzeigen", updateModern)
		end, P)
	end
	-- Gewinn in der Rezeptliste
	local list = _G.ProfessionsFrame.CraftingPage.RecipeList
	local box = list and list.ScrollBox
	if box and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
		-- je nach Spielversion kommt (frame, data) oder (owner, frame, data)
		ScrollUtil.AddInitializedFrameCallback(box, function(a, b, c)
			local frame, node = a, b
			if a == P or (c ~= nil and type(b) == "table" and b.GetObjectType) then frame, node = b, c end
			if not (frame and frame.CreateFontString) then return end
			P.Call("Rezeptliste", function()
				if not frame.kaboomProfit then
					frame.kaboomProfit = frame:CreateFontString(nil, "OVERLAY")
					frame.kaboomProfit:SetFontObject(W.F("GameFontHighlightSmall"))
					frame.kaboomProfit:SetPoint("RIGHT", frame, "RIGHT", -26, 0)
					frame.kaboomProfit:SetJustifyH("RIGHT")
				end
				local data = node and node.GetData and node:GetData()
				local info = data and data.recipeInfo
				if not info or not info.recipeID or info.learned == false then frame.kaboomProfit:SetText("") return end
				local id = info.recipeID
				listValue(frame.kaboomProfit, P:CalcCached("m" .. id, function() return P:RecipeModern(id) end))
				layoutSoon(frame)
			end)
		end, P, true)
	end
end

---------------------------------------------------------------------------
-- Altes Berufefenster (TradeSkillFrame) und Verzauberkunst (CraftFrame)
---------------------------------------------------------------------------
local OLD = {
	trade = {
		frame = "TradeSkillFrame", child = "TradeSkillDetailScrollChildFrame", scroll = "TradeSkillDetailScrollFrame",
		reagent = "TradeSkillReagent", button = "TradeSkillSkill", shown = "TRADE_SKILLS_DISPLAYED",
		select = function() return GetTradeSkillSelectionIndex and GetTradeSkillSelectionIndex() end,
		recipe = function(i) return P:RecipeTrade(i) end,
		info = function(i) local name, kind = GetTradeSkillInfo(i) return name, kind end,
		hooks = { "TradeSkillFrame_SetSelection", "TradeSkillFrame_Update" },
	},
	craft = {
		frame = "CraftFrame", child = "CraftDetailScrollChildFrame", scroll = "CraftDetailScrollFrame",
		reagent = "CraftReagent", button = "Craft", shown = "CRAFTS_DISPLAYED",
		select = function() return GetCraftSelectionIndex and GetCraftSelectionIndex() end,
		recipe = function(i) return P:RecipeCraft(i) end,
		info = function(i) local name, _, kind = GetCraftInfo(i) return name, kind end,
		hooks = { "CraftFrame_SetSelection", "CraftFrame_Update" },
	},
}

local function updateOldPanel(key)
	local o = OLD[key]
	local child = _G[o.child]
	if not child then return end
	local f = panels[key] or makePanel(key, child, 290)
	local idx = o.select()
	if not (P.opt and P.opt.panel) or not idx or idx < 1 then f:Hide() return end
	-- Unter die letzte sichtbare Zutat
	local last
	for i = 1, 12 do
		local b = _G[o.reagent .. i]
		if b and b:IsShown() then last = b end
	end
	f:ClearAllPoints()
	if last then
		f:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10)
	else
		f:SetPoint("TOPLEFT", child, "TOPLEFT", 8, -120)
	end
	local h = fillPanel(f, P:Calc(o.recipe(idx)))
	-- Platz zum Scrollen schaffen
	if h > 0 and f:GetTop() and child:GetTop() then
		local need = child:GetTop() - f:GetTop() + h + 10
		if need > (child:GetHeight() or 0) then child:SetHeight(need) end
		local scroll = _G[o.scroll]
		if scroll and scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
	end
end

local function updateOldList(key)
	local o = OLD[key]
	local n = _G[o.shown] or 8
	for i = 1, n do
		local b = _G[o.button .. i]
		if b then
			if not b.kaboomProfit then
				b.kaboomProfit = b:CreateFontString(nil, "OVERLAY")
				b.kaboomProfit:SetFontObject(W.F("GameFontHighlightSmall"))
				b.kaboomProfit:SetPoint("RIGHT", b, "RIGHT", -4, 0)
				b.kaboomProfit:SetJustifyH("RIGHT")
			end
			local idx = b:IsShown() and b:GetID()
			local name, kind
			if idx and idx > 0 then name, kind = o.info(idx) end
			if not name or not idx or idx < 1 or kind == "header" or kind == "subheader" then
				b.kaboomProfit:SetText("")
			else
				listValue(b.kaboomProfit, P:CalcCached(key .. idx .. ":" .. name, function() return o.recipe(idx) end))
				b.kaboomPad = 4
				layoutSoon(b)
			end
		end
	end
end

local function updateOld(key)
	local o = OLD[key]
	local frame = _G[o.frame]
	if not (frame and frame:IsShown()) then return end
	P.Call("Rezept anzeigen", updateOldPanel, key)
	P.Call("Rezeptliste", updateOldList, key)
end

local function hookOld(key)
	local o = OLD[key]
	if o.hooked or not _G[o.frame] then return end
	o.hooked = true
	for _, fn in ipairs(o.hooks) do
		if type(_G[fn]) == "function" then
			hooksecurefunc(fn, function() updateOld(key) end)
		end
	end
	_G[o.frame]:HookScript("OnShow", function() C_Timer.After(0, function() updateOld(key) end) end)
end

---------------------------------------------------------------------------
-- Anbinden, sobald die Fenster geladen sind
---------------------------------------------------------------------------
local function hookAll()
	if _G.ProfessionsFrame then hookModern() end
	if _G.TradeSkillFrame then hookOld("trade") end
	if _G.CraftFrame then hookOld("craft") end
end

local function refreshAll()
	P:ClearCache()
	if panels.modern then P.Call("Rezept anzeigen", updateModern) end
	local pf = _G.ProfessionsFrame
	local box = pf and pf.CraftingPage and pf.CraftingPage.RecipeList and pf.CraftingPage.RecipeList.ScrollBox
	if box and box.ForEachFrame then
		box:ForEachFrame(function(frame)
			if frame.kaboomProfit and frame.GetElementData then
				local node = frame:GetElementData()
				local data = node and node.GetData and node:GetData()
				local id = data and data.recipeInfo and data.recipeInfo.recipeID
				if id then
					listValue(frame.kaboomProfit, P:CalcCached("m" .. id, function() return P:RecipeModern(id) end))
					layoutSoon(frame)
				end
			end
		end)
	end
	updateOld("trade")
	updateOld("craft")
end

P:On("ADDON_LOADED", function(name)
	if name == "Blizzard_Professions" or name == "Blizzard_TradeSkillUI" or name == "Blizzard_CraftUI" then
		P.Call("Berufefenster anbinden", hookAll)
	end
end)
P:On("PLAYER_LOGIN", function() P.Call("Berufefenster anbinden", hookAll) end)
P:On("TRADE_SKILL_SHOW", function()
	P.Call("Berufefenster anbinden", hookAll)
	C_Timer.After(0.2, function() P.Call("Berufefenster", refreshAll) end)
end)
P:On("CRAFT_SHOW", function()
	P.Call("Berufefenster anbinden", hookAll)
	C_Timer.After(0.2, function() P.Call("Berufefenster", refreshAll) end)
end)

-- Neue Preise oder nachgeladene Gegenstandsdaten: neu rechnen (gebündelt)
local pending
local function soon()
	if pending then return end
	pending = true
	C_Timer.After(0.3, function()
		pending = nil
		P.Call("Berufefenster", refreshAll)
	end)
end
P:Listen("PRICES", soon)
P:On("GET_ITEM_INFO_RECEIVED", function()
	local pf = _G.ProfessionsFrame
	if (pf and pf:IsShown()) or (_G.TradeSkillFrame and _G.TradeSkillFrame:IsShown()) or (_G.CraftFrame and _G.CraftFrame:IsShown()) then soon() end
end)
