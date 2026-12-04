-- Kaboom Professions: Kasten unter dem Rezept und Gewinnspalte in der Rezeptliste.
-- Hängt sich nur an die offiziellen Berufefenster (neu: ProfessionsFrame, alt: TradeSkillFrame / CraftFrame).
-- Klassisch = Pergament, Modern = flach und dunkel (W.Paper schaltet selbst um).
local Kit = KaboomKit
if not (type(Kit) == "table" and Kit.addons and Kit.addons.KaboomProfessions) then return end -- ohne KaboomKit nichts tun (Meldung kommt aus Core.lua)
local P = Kit.addons.KaboomProfessions
local W = Kit.W
local C = W.C

local ROW_H, PAD, MAX_ROWS = 16, 8, 10
local GREEN, RED, GREY = "|cff3fbf4f", "|cffd04030", "|cff9a9a9a"

local function modern() return W.PaperModern and W.PaperModern() end
local function money(c)
	c = math.floor((c or 0) + 0.5)
	if modern() then return Kit.MoneyColored(c) end
	return Kit.MoneyPlain(c)
end
local function signed(c)
	c = math.floor((c or 0) + 0.5)
	local col = c >= 0 and GREEN or RED
	return col .. (c >= 0 and "+" or "-") .. Kit.MoneyPlain(math.abs(c)) .. "|r"
end
local function ink(fs, soft)
	if not modern() and W.Ink then W.Ink(fs, soft and C.inkSoft or C.ink) end
	return fs
end

---------------------------------------------------------------------------
-- Der Kasten
---------------------------------------------------------------------------
local panels = {} -- je Fenster einer: modern, trade, craft

local function line(parent, font, justify)
	local fs = W.Label(parent, "", font or "GameFontHighlightSmall", justify)
	fs:SetWordWrap(false)
	return fs
end

local function makePanel(key, parent, width)
	local f = W.Paper(parent)
	f:SetSize(width, 100)
	f:SetFrameLevel(parent:GetFrameLevel() + 5)
	f.title = ink(line(f, "GameFontNormal"))
	f.title:SetPoint("TOPLEFT", PAD, -PAD)
	f.title:SetText("Kosten und Gewinn")
	if not modern() then W.Ink(f.title, C.inkTitle) end
	f.rows = {}
	for i = 1, MAX_ROWS do
		local r = CreateFrame("Frame", nil, f)
		r:SetHeight(ROW_H)
		r:SetPoint("TOPLEFT", PAD, -(PAD + 18 + (i - 1) * ROW_H))
		r:SetPoint("RIGHT", -PAD, 0)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(ROW_H - 2, ROW_H - 2)
		r.icon:SetPoint("LEFT")
		r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		r.value = ink(line(r, nil, "RIGHT"))
		r.value:SetPoint("RIGHT")
		r.name = ink(line(r))
		r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
		r.name:SetPoint("RIGHT", r.value, "LEFT", -6, 0)
		r:EnableMouse(true)
		r:SetScript("OnEnter", function(self)
			if not self.data then return end
			local d = self.data
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink("item:" .. d.id)
			GameTooltip:AddLine(" ")
			if d.each then
				GameTooltip:AddDoubleLine("Stückpreis (" .. (d.src == "händler" and "Händler" or "AH") .. ")", Kit.MoneyColored(d.each), 1, 1, 1, 1, 1, 1)
			else
				GameTooltip:AddLine("Kein Preis bekannt – einmal im AH scannen (Kaboom Capital) oder beim Händler ansehen.", 0.8, 0.8, 0.8, true)
			end
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.rows[i] = r
	end
	f.rule = f:CreateTexture(nil, "ARTWORK")
	f.rule:SetHeight(1)
	f.rule:SetPoint("LEFT", PAD, 0)
	f.rule:SetPoint("RIGHT", -PAD, 0)
	local function sumLine()
		local l = ink(line(f))
		local v = ink(line(f, nil, "RIGHT"))
		v:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
		v:SetPoint("TOP", l, "TOP")
		return l, v
	end
	f.costL, f.costV = sumLine()
	f.outL, f.outV = sumLine()
	f.diffL, f.diffV = sumLine()
	f.note = ink(line(f), true)
	f.note:SetWordWrap(true)
	f.note:SetPoint("RIGHT", -PAD, 0)
	f.diffL:SetFontObject(W.F("GameFontNormal"))
	f.diffV:SetFontObject(W.F("GameFontNormal"))
	panels[key] = f
	return f
end

local function place(fs, f, y)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
end

-- Kasten mit Rechnung füllen; gibt die Höhe zurück
local function fillPanel(f, c, name)
	if not c then f:Hide() return 0 end
	if not modern() then f.rule:SetColorTexture(0.35, 0.22, 0.08, 0.5) else f.rule:SetColorTexture(1, 1, 1, 0.12) end
	local y = PAD + 18
	for i, r in ipairs(f.rows) do
		local d = c.rows[i]
		r.data = d
		if d then
			local nm = d.name or Kit.ItemName(d.id)
			if not nm then Kit.RequestItem(d.id) end
			r.icon:SetTexture(d.icon or Kit.ItemIcon(d.id))
			r.name:SetText((d.count > 1 and (d.count .. "× ") or "") .. (nm or "…"))
			if d.total then
				r.value:SetText(money(d.total) .. (d.src == "händler" and (GREY .. " H|r") or ""))
			else
				r.value:SetText(GREY .. "–|r")
			end
			r:Show()
			y = y + ROW_H
		else
			r:Hide()
		end
	end
	if #c.rows == 0 then y = y + ROW_H end
	y = y + 4
	f.rule:ClearAllPoints()
	f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
	f.rule:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	y = y + 5

	place(f.costL, f, y)
	f.costL:SetText("Herstellungskosten")
	if c.missing > 0 then
		f.costV:SetText((c.cost > 0 and ("mind. " .. money(c.cost)) or (GREY .. "–|r")))
	else
		f.costV:SetText(money(c.cost))
	end
	y = y + ROW_H

	place(f.outL, f, y)
	if c.out then
		local made = c.made or 1
		local n = (made ~= 1) and (" (" .. (made % 1 == 0 and tostring(made) or string.format("%.1f", made)) .. " Stück)") or ""
		f.outL:SetText("AH-Preis fertig" .. n)
		f.outV:SetText(c.outTotal and money(c.outTotal) or (GREY .. "–|r"))
	else
		f.outL:SetText("AH-Preis fertig")
		f.outV:SetText(GREY .. "kein Gegenstand|r")
	end
	y = y + ROW_H + 2

	place(f.diffL, f, y)
	f.diffL:SetText("Unterschied")
	local note
	if c.diff then
		f.diffV:SetText(signed(c.diff))
		if c.diff >= 0 then
			note = "Selbst herstellen ist " .. Kit.MoneyPlain(c.diff) .. " billiger als kaufen."
		else
			note = "Kaufen ist " .. Kit.MoneyPlain(-c.diff) .. " billiger als herstellen."
		end
		note = note .. " Beim Verkauf nach 5 % AH-Gebühr: " .. signed(c.afterFee) .. "."
	else
		f.diffV:SetText(GREY .. "–|r")
		if not c.out then
			note = "Stellt keinen Gegenstand her, darum kein AH-Vergleich."
		elseif c.missing > 0 then
			note = "Für " .. c.missing .. (c.missing == 1 and " Zutat" or " Zutaten") .. " fehlt ein Preis."
		else
			note = "Für den fertigen Gegenstand fehlt ein AH-Preis."
		end
	end
	y = y + ROW_H + 4
	place(f.note, f, y)
	f.note:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
	f.note:SetText(note)
	y = y + math.max(ROW_H, (f.note:GetStringHeight() or ROW_H)) + PAD
	f:SetHeight(y)
	f:Show()
	return y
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
	row:SetText(signed(c.diff))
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
				if id then listValue(frame.kaboomProfit, P:CalcCached("m" .. id, function() return P:RecipeModern(id) end)) end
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
