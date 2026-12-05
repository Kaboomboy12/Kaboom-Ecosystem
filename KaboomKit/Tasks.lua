-- Kaboom Kit: Taskmanager (seit 0.17.0). Zeigt, wie viel Rechenzeit und Speicher jedes geladene Addon braucht,
-- auch fremde Addons. Eigenes Fenster, nur auf Wunsch geöffnet (Knopf im Reiter "Addons" oder /kaboom task).
--
-- Leistung: Gemessen wird nur, solange das Fenster offen ist (Rechenzeit einmal pro Sekunde). Den Speicher misst
-- das Spiel nur auf Knopfdruck und einmal beim Öffnen, weil UpdateAddOnMemoryUsage das Bild kurz anhält
-- (das zählt der Profiler dann Kaboom Kit an: bis 0.17.0 kamen so die "Hänger" des Kits zustande).
-- Die Rechenzeit kommt aus dem eingebauten Addon-Profiler des Spiels (C_AddOnProfiler), der ohnehin immer läuft;
-- scriptProfile wird nie eingeschaltet. Ist das Fenster zu, macht dieser Teil gar nichts.
--
-- Abschalten: Rechtsklick auf ein Addon merkt es zum Abschalten vor (gilt für alle Charaktere, wie in der
-- Addon-Liste des Spiels); wirksam nach "Neu laden". Kaboom Kit selbst lässt sich hier nicht abschalten.
local Kit = KaboomKit
local W = Kit.W
local C = W.C

local T = {}
Kit.Tasks = T

local ROW_H = 20
local CPU_EVERY = 1
local P = C_AddOnProfiler
local M = Enum and Enum.AddOnProfilerMetric or {}
local HAS_CPU = P and P.GetAddOnMetric and M.RecentAverageTime ~= nil

local COLS = {
	{ key = "cpu", label = "Jetzt", w = 62, tip = "Rechenzeit pro Bild im Schnitt der letzten 60 Bilder (Millisekunden)." },
	{ key = "share", label = "Anteil", w = 52, tip = "Anteil an der Rechenzeit aller Addons zusammen." },
	{ key = "avg", label = "Ø seit Laden", w = 74, tip = "Rechenzeit pro Bild im Schnitt seit dem Einloggen oder /reload." },
	{ key = "peak", label = "Spitze", w = 62, tip = "Längste Zeit in einem einzigen Bild seit dem Laden." },
	{ key = "hang", label = "Hänger", w = 54, tip = "Wie oft das Addon in einem Bild länger als 50 ms gebraucht hat (spürbares Ruckeln). Ohne die Ladephase nach Einloggen oder /reload: dort brauchen alle Addons kurz viel Zeit." },
	{ key = "mem", label = "Speicher", w = 70, tip = "Arbeitsspeicher des Addons (Stand: letzte Messung, Knopf unten links)." },
}

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
local function numAddOns() return (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)() end
local function addonInfo(i)
	if C_AddOns and C_AddOns.GetAddOnInfo then return C_AddOns.GetAddOnInfo(i) end
	return GetAddOnInfo(i)
end
local function isLoaded(i)
	if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(i) end
	return IsAddOnLoaded(i)
end
local function metric(name, m)
	if not (HAS_CPU and m) then return nil end
	local ok, v = pcall(P.GetAddOnMetric, name, m)
	if ok and type(v) == "number" then return v end
end

local rows, byName = {}, {}

-- Hänger ohne Ladephase: 10 s nach dem Laden einmal den Zählerstand je Addon merken und später abziehen.
-- Kostet einmalig ein paar Abfragen, danach nichts mehr.
local hangBase
local loadAt -- GetTime() beim ersten Laden (für den Ø des Taskmanagers)
local function takeBaseline()
	if not HAS_CPU or not M.CountTimeOver50Ms then return end
	hangBase = {}
	for i = 1, numAddOns() do
		local name = addonInfo(i)
		if name and isLoaded(i) then
			local ok, v = pcall(P.GetAddOnMetric, name, M.CountTimeOver50Ms)
			if ok and type(v) == "number" then hangBase[name] = v end
		end
	end
end
Kit:On("PLAYER_ENTERING_WORLD", function()
	if not loadAt and GetTime then loadAt = GetTime() end
	if hangBase or not C_Timer then return end
	C_Timer.After(10, function() Kit.Call("Taskmanager", takeBaseline) end)
end)
local pending = {} -- [name] = true (abschalten) / false (einschalten) beim nächsten Neuladen

local function collect()
	local seen = {}
	for i = 1, numAddOns() do
		local name, title = addonInfo(i)
		if name and isLoaded(i) then
			seen[name] = true
			local r = byName[name]
			if not r then
				r = { name = name }
				byName[name] = r
				rows[#rows + 1] = r
			end
			r.title = (title and title ~= "" and title or name)
			r.plain = strlower((r.title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
		end
	end
	for i = #rows, 1, -1 do
		if not seen[rows[i].name] then
			byName[rows[i].name] = nil
			table.remove(rows, i)
		end
	end
end

-- Taskmanager als eigene Zeile (seit 0.18.0): Was das Fenster selbst kostet, misst es mit debugprofilestop und
-- zieht es von der Kit-Zeile ab. So sieht man, dass ein hoher Kit-Wert nur vom offenen Taskmanager kommt.
local own = { total = 0, peak = 0, hang = 0 } -- total = ms seit dem Laden, peak = teuerstes Bild, hang = Bilder > 50 ms
local tmRow = { name = "|Taskmanager", title = "Kaboom Taskmanager", plain = "kaboom taskmanager", virtual = true }
local kitBase -- Spitze/Hänger des Kits beim ersten Öffnen, bevor der Taskmanager selbst etwas gemessen hat

function own.add(ms)
	own.total = own.total + ms
	if ms > own.peak then own.peak = ms end
	if ms > 50 then own.hang = own.hang + 1 end
end

local function splitOwn(kit)
	local fps = GetFramerate and GetFramerate() or 60
	if not fps or fps < 1 then fps = 60 end
	local r = tmRow
	-- Eine Messung pro Sekunde: im Schnitt der letzten Bilder macht das (Dauer je Messung / Bilder pro Sekunde) aus
	r.cpu = own.last and own.last / fps or nil
	local frames = loadAt and GetTime and (GetTime() - loadAt) * fps
	r.avg = (frames and frames > 0) and own.total / frames or nil
	r.peak = own.peak > 0 and own.peak or nil
	r.hang = own.hang
	if not kit then return end
	if kit.cpu and r.cpu then r.cpu = math.min(r.cpu, kit.cpu) kit.cpu = kit.cpu - r.cpu end
	if kit.avg and r.avg then r.avg = math.min(r.avg, kit.avg) kit.avg = kit.avg - r.avg end
	if kit.hang then kit.hang = math.max(0, kit.hang - own.hang) end
	-- Spitze: Liegt die Kit-Spitze nur so hoch wie die des Taskmanagers, gilt der Wert von vor dem Öffnen
	if kit.peak and kitBase and own.peak > 0 and kit.peak <= own.peak + 1 then kit.peak = kitBase.peak end
end

local total = {}
local function measureCPU()
	local sum = 0
	for _, r in ipairs(rows) do
		r.cpu = metric(r.name, M.RecentAverageTime)
		r.avg = metric(r.name, M.SessionAverageTime)
		r.peak = metric(r.name, M.PeakTime)
		r.hang = metric(r.name, M.CountTimeOver50Ms)
		if r.hang and hangBase then r.hang = math.max(0, r.hang - (hangBase[r.name] or 0)) end
		sum = sum + (r.cpu or 0)
	end
	local kit = byName.KaboomKit
	if kit and not kitBase then kitBase = { peak = kit.peak } end
	splitOwn(kit)
	tmRow.share = (tmRow.cpu and sum > 0) and (tmRow.cpu / sum * 100) or nil
	for _, r in ipairs(rows) do r.share = (r.cpu and sum > 0) and (r.cpu / sum * 100) or nil end
	total.cpu = sum
	if HAS_CPU and P.GetApplicationMetric then
		local ok, v = pcall(P.GetApplicationMetric, M.RecentAverageTime)
		total.app = ok and type(v) == "number" and v or nil
	end
end

local function measureMem()
	if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
	UpdateAddOnMemoryUsage()
	local sum = 0
	for _, r in ipairs(rows) do
		r.mem = GetAddOnMemoryUsage(r.name)
		sum = sum + (r.mem or 0)
	end
	total.mem = sum
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------
local GREY = "|cff9d9d9d"
local function ms(v, warn, bad)
	if not v then return GREY .. "–|r" end
	local col = v >= bad and "|cffff6060" or (v >= warn and "|cffffd100" or "|cffffffff")
	return col .. (v < 10 and string.format("%.2f", v) or string.format("%.0f", v)):gsub("%.", ",") .. "|r"
end
local function memText(kb)
	if not kb then return GREY .. "–|r" end
	local col = kb >= 100000 and "|cffff6060" or (kb >= 20000 and "|cffffd100" or "|cffffffff")
	if kb >= 1024 then return col .. string.format("%.1f MB", kb / 1024):gsub("%.", ",") .. "|r" end
	return col .. string.format("%.0f KB", kb) .. "|r"
end
local function pct(v)
	if not v then return GREY .. "–|r" end
	local col = v >= 40 and "|cffff6060" or (v >= 15 and "|cffffd100" or "|cffffffff")
	return col .. string.format("%.0f %%", v) .. "|r"
end

local ui = { sort = "cpu", desc = true }

local function cellText(r, key)
	if key == "cpu" then return ms(r.cpu, 0.5, 2)
	elseif key == "share" then return pct(r.share)
	elseif key == "avg" then return ms(r.avg, 0.5, 2)
	elseif key == "peak" then return ms(r.peak, 20, 50)
	elseif key == "hang" then
		if not r.hang then return GREY .. "–|r" end
		return (r.hang > 0 and "|cffff6060" or GREY) .. tostring(r.hang) .. "|r"
	elseif key == "mem" then return memText(r.mem) end
end

local function rowMenu(owner, r)
	if r.virtual then
		W.Menu(owner, { { text = "Fenster schließen: dann kostet der Taskmanager nichts", onClick = function() T:Toggle(false) end } }, true)
		return
	end
	if r.name == "KaboomKit" then
		W.Menu(owner, { { text = "Kaboom Kit lässt sich hier nicht abschalten", disabled = true } }, true)
		return
	end
	local off = pending[r.name] == true
	W.Menu(owner, {
		{ text = off and "Doch nicht abschalten" or "Beim nächsten Neuladen abschalten", onClick = function()
			if off then
				if C_AddOns and C_AddOns.EnableAddOn then C_AddOns.EnableAddOn(r.name) elseif EnableAddOn then EnableAddOn(r.name) end
				pending[r.name] = nil
			else
				if C_AddOns and C_AddOns.DisableAddOn then C_AddOns.DisableAddOn(r.name) elseif DisableAddOn then DisableAddOn(r.name) end
				pending[r.name] = true
			end
			T:Refresh()
		end },
	}, true)
end

local function makeRow(list)
	local r = CreateFrame("Button", nil, list)
	r.bg = r:CreateTexture(nil, "BACKGROUND")
	r.bg:SetAllPoints()
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	r.cols = {}
	local right = -4
	for i = #COLS, 1, -1 do
		local c = COLS[i]
		local l = W.Label(r, "", "GameFontHighlightSmall", "RIGHT")
		l:SetPoint("RIGHT", right, 0)
		l:SetWidth(c.w)
		r.cols[c.key] = l
		right = right - c.w - 4
	end
	r.name = W.Label(r, "", "GameFontHighlightSmall", "LEFT")
	r.name:SetPoint("LEFT", 6, 0)
	r.name:SetPoint("RIGHT", right, 0)
	r.name:SetWordWrap(false)
	r:RegisterForClicks("RightButtonUp")
	r:SetScript("OnClick", function(self) if self.item then rowMenu(self, self.item) end end)
	r:SetScript("OnEnter", function(self)
		local it = self.item
		if not it then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(it.title)
		if it.virtual then
			GameTooltip:AddLine("Dieses Fenster. Kostet nur, solange es offen ist; geschlossen misst es nichts. Das Spiel rechnet diese Zeit Kaboom Kit zu, hier ist sie herausgerechnet und steht extra.", 0.8, 0.8, 0.8, true)
			GameTooltip:AddLine("Spitze und Hänger kommen meist von „Speicher messen“ (das Spiel stockt dabei kurz).", 0.6, 0.6, 0.6, true)
			GameTooltip:Show()
			return
		end
		GameTooltip:AddDoubleLine("Ordner", it.name, 0.8, 0.8, 0.8, 1, 1, 1)
		if pending[it.name] then GameTooltip:AddLine("Wird beim nächsten Neuladen abgeschaltet.", 1, 0.38, 0.38, true) end
		if it.name == "KaboomKit" then
			GameTooltip:AddLine("Ohne den Taskmanager (eigene Zeile). Enthält sehr wahrscheinlich die Spielereignisse aller Kaboom-Addons, die über das Kit laufen (Looter, Notizen, Würfel, Professions, Capital Lite): das Spiel rechnet sie dem Kit zu, weil das Kit sie verteilt.", 0.8, 0.8, 0.8, true)
		end
		if not hangBase then GameTooltip:AddLine("Hänger enthalten noch die Ladephase (wird 10 s nach dem Laden herausgerechnet).", 0.6, 0.6, 0.6, true) end
		GameTooltip:AddLine("Rechtsklick: abschalten", 0.5, 0.8, 1)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return r
end

local function fillRow(r, it, idx)
	r.bg:SetColorTexture(1, 1, 1, idx % 2 == 0 and 0.03 or 0)
	local title = it.title
	if pending[it.name] then title = "|cffff6060" .. it.plain .. " (aus nach Neuladen)|r" end
	if it.name == "KaboomKit" then title = title .. GREY .. " (ohne Taskmanager)|r" end
	if it.virtual then title = "|cffffd100" .. it.title .. "|r" .. GREY .. " (nur solange offen)|r" end
	r.name:SetText(title)
	for _, c in ipairs(COLS) do r.cols[c.key]:SetText(cellText(it, c.key)) end
end

local function visibleRows()
	local out = {}
	local q = ui.search and strlower(ui.search) or ""
	local all = { tmRow }
	for _, r in ipairs(rows) do all[#all + 1] = r end
	for _, r in ipairs(all) do
		if q == "" or r.plain:find(q, 1, true) or strlower(r.name):find(q, 1, true) then out[#out + 1] = r end
	end
	local key, desc = ui.sort, ui.desc
	table.sort(out, function(a, b)
		local x, y
		if key == "name" then x, y = a.plain, b.plain
		else x, y = a[key] or -1, b[key] or -1 end
		if x == y then return a.plain < b.plain end
		if desc then return x > y end
		return x < y
	end)
	return out
end

function T:Refresh()
	if not (ui.frame and ui.frame:IsShown()) then return end
	ui.list:SetData(visibleRows())
	for _, h in ipairs(ui.heads) do h.label:SetText(h.text .. (h.key == ui.sort and (ui.desc and " v" or " ^") or "")) end
	local parts = {}
	parts[#parts + 1] = #rows .. " Addons geladen"
	if HAS_CPU then
		parts[#parts + 1] = "Addons zusammen " .. ms(total.cpu, 3, 8) .. " ms pro Bild"
		if total.app and total.app > 0 then
			parts[#parts + 1] = string.format("%.0f %% der Bildzeit", (total.cpu or 0) / total.app * 100)
		end
	end
	if total.mem then parts[#parts + 1] = "Speicher " .. memText(total.mem) end
	if ui.own then parts[#parts + 1] = GREY .. "Taskmanager selbst " .. (string.format("%.2f", ui.own):gsub("%.", ",")) .. " ms je Sekunde|r" end
	ui.sum:SetText(table.concat(parts, "  ·  "))
	if ui.memLabel then
		ui.memLabel:SetText((ui.memAt and ("Speicher von " .. date("%H:%M:%S", ui.memAt) .. (ui.memCost and string.format(" (Messung %.0f ms)", ui.memCost) or "")) or "") .. " · Werte beginnen nach /reload neu.")
	end
	local n = 0
	for _ in pairs(pending) do n = n + 1 end
	ui.reload:SetShown(n > 0)
	ui.reload:SetText(n > 0 and ("Neu laden (" .. n .. " aus)") or "Neu laden")
end

-- Eigenverbrauch: Dauer jeder Messung in ms (gleitender Schnitt), damit man sieht, was der Taskmanager selbst kostet
local clock = debugprofilestop
local function tick(force, withMem)
	if force or not ui.lastCPU or GetTime() - ui.lastCPU >= CPU_EVERY then
		ui.lastCPU = GetTime()
		local t0 = clock and clock()
		collect()
		measureCPU()
		T:Refresh()
		if t0 then
			local dt = clock() - t0
			ui.own = ui.own and (ui.own * 0.8 + dt * 0.2) or dt
			own.last = ui.own
			own.add(dt)
		end
	end
	if withMem then
		local t0 = clock and clock()
		measureMem()
		if t0 then ui.memCost = clock() - t0 own.add(ui.memCost) end
		ui.memAt = time()
		T:Refresh()
	end
end

local function build()
	if ui.frame then return end
	W.ApplyStyle()
	Kit.db.tasks = Kit.db.tasks or {}
	local s = Kit.db.tasks
	local f = W.GameFrame({
		name = "KaboomKitTasks", title = "Kaboom Taskmanager",
		icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
		w = s.w or 640, h = s.h or 460,
		onClose = function() T:Toggle(false) end,
	})
	f:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 0, s.y or 0)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, _, x, y = self:GetPoint()
		s.point, s.x, s.y = p, x, y
	end)
	if UISpecialFrames then tinsert(UISpecialFrames, "KaboomKitTasks") end
	ui.frame = f
	local inset = f.inset

	local hint = W.Label(f, "", "GameFontHighlightSmall")
	if f.kitReal then hint:SetPoint("TOPLEFT", 62, -32) else hint:SetPoint("TOPLEFT", inset, "TOPLEFT", 6, 18) end
	hint:SetPoint("RIGHT", -12, 0)
	hint:SetWordWrap(false)
	hint:SetText(HAS_CPU and "Misst nur, solange dieses Fenster offen ist. Rechtsklick auf ein Addon: abschalten."
		or "Dein Spiel liefert keine Rechenzeit je Addon. Gezeigt wird nur der Speicher.")

	ui.sum = W.Label(inset, "", "GameFontHighlightSmall")
	ui.sum:SetPoint("TOPLEFT", 8, -8)
	ui.sum:SetPoint("RIGHT", -200, 0)
	ui.sum:SetWordWrap(false)

	local search = W.Input and W.Input(inset, 120)
	if search then
		search:SetPoint("TOPRIGHT", -8, -4)
		search:SetScript("OnTextChanged", function(self) ui.search = self:GetText() T:Refresh() end)
		if W.SearchClear then W.SearchClear(search) end
		W.Tip(search, "Suchen", "Addon nach Namen filtern.")
	end

	ui.reload = W.Button(inset, "Neu laden", 130, 20)
	ui.reload:SetPoint("BOTTOMRIGHT", -8, 8)
	ui.reload:SetScript("OnClick", function() ReloadUI() end)
	W.Tip(ui.reload, "Neu laden", "Lädt die Oberfläche neu, damit vorgemerkte Addons aus sind.")
	ui.reload:Hide()
	local memBtn = W.Button(inset, "Speicher messen", 120, 20)
	memBtn:SetPoint("BOTTOMLEFT", 8, 8)
	memBtn:SetScript("OnClick", function() tick(false, true) end)
	W.Tip(memBtn, "Speicher messen", "Fragt den Speicher aller Addons neu ab. Das Spiel stockt dabei kurz, darum nur auf Knopfdruck (und einmal beim Öffnen).")
	ui.memLabel = W.Label(inset, "", "GameFontDisableSmall")
	ui.memLabel:SetPoint("LEFT", memBtn, "RIGHT", 8, 0)
	ui.memLabel:SetPoint("RIGHT", ui.reload, "LEFT", -8, 0)
	ui.memLabel:SetWordWrap(false)

	-- Spaltenköpfe
	local head = CreateFrame("Frame", nil, inset)
	head:SetPoint("TOPLEFT", 4, -30)
	head:SetPoint("RIGHT", -4 - 14, 0)
	head:SetHeight(18)
	ui.heads = {}
	local function headBtn(text, key, justify, tip)
		local b = CreateFrame("Button", nil, head)
		b:SetHeight(18)
		b.label = W.Label(b, text, "GameFontNormalSmall", justify)
		b.label:SetAllPoints()
		b.key, b.text = key, text
		b:SetScript("OnClick", function()
			if ui.sort == key then ui.desc = not ui.desc else ui.sort, ui.desc = key, key ~= "name" end
			T:Refresh()
		end)
		if tip then W.Tip(b, text, tip) end
		ui.heads[#ui.heads + 1] = b
		return b
	end
	local right = -4
	for i = #COLS, 1, -1 do
		local c = COLS[i]
		local b = headBtn(c.label, c.key, "RIGHT", c.tip)
		b:SetPoint("RIGHT", right, 0)
		b:SetWidth(c.w)
		right = right - c.w - 4
	end
	local nb = headBtn("Addon", "name", "LEFT")
	nb:SetPoint("LEFT", 6, 0)
	nb:SetPoint("RIGHT", right, 0)

	ui.list = W.List(inset, ROW_H, makeRow, fillRow)
	ui.list:SetPoint("TOPLEFT", 4, -50)
	ui.list:SetPoint("BOTTOMRIGHT", -4, 34)

	W.SizeGrip(f, 560, 300, 1000, 900, function(_, w, h)
		s.w, s.h = math.floor(w + 0.5), math.floor(h + 0.5)
	end)

	-- Gemessen wird nur hier: OnUpdate läuft nur, solange das Fenster sichtbar ist.
	f:SetScript("OnUpdate", Kit.SafeUpdate("Taskmanager", function() tick(false) end))
end

function T:Toggle(show)
	if not Kit.db then return end
	build()
	if show == nil then show = not ui.frame:IsShown() end
	ui.frame:SetShown(show)
	if show then tick(true, not ui.memAt) end
end
