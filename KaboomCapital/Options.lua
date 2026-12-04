local FB = ScalableLoot
local W = FB.W
local C = W.C
local Label = W.Label
local O = { current = "Allgemein", sub = {} }
FB.OptionsUI = O
local NAV = { "Allgemein", "Tags", "Tooltip", "Geschäfte", "Bedienung", "Fehlerbericht" }
local navButtons = {}
local gen = {}
local function buildGeneral(f)
W.Title(f, "Allgemein", 14, -12)
local fh = Label(f, "Schriftgröße (alle Texte von Kaboom Capital)", "GameFontNormalSmall")
fh:SetPoint("TOPLEFT", 16, -44)
local smaller = W.Button(f, "<", 22, 22)
smaller:SetPoint("TOPLEFT", 16, -62)
gen.font = Label(f, "", "GameFontHighlight", "CENTER")
gen.font:SetPoint("LEFT", smaller, "RIGHT", 4, 0)
gen.font:SetWidth(70)
local bigger = W.Button(f, ">", 22, 22)
bigger:SetPoint("LEFT", gen.font, "RIGHT", 4, 0)
local resetFont = W.Button(f, "Reset", 52, 22)
resetFont:SetPoint("LEFT", bigger, "RIGHT", 6, 0)
W.Tip(resetFont, "Reset", "Zurück auf 110 % (kleine Schriften 120 %).")
gen.fontSmall = Label(f, "", "GameFontDisableSmall")
gen.fontSmall:SetPoint("LEFT", resetFont, "RIGHT", 10, 0)
local function setScale(v)
v = math.max(0.8, math.min(1.6, math.floor(v * 10 + 0.5) / 10))
FB.opt.fontScale = v
W.ApplyFontScale()
O.Refresh()
end
smaller:SetScript("OnClick", function() setScale((FB.opt.fontScale or 1) - 0.1) end)
bigger:SetScript("OnClick", function() setScale((FB.opt.fontScale or 1) + 0.1) end)
resetFont:SetScript("OnClick", function() setScale(1.1) end)
local sh = Label(f, "Aussehen", "GameFontNormalSmall")
sh:SetPoint("TOPLEFT", 16, -100)
local keys = {}
local labels = {}
for i, st in ipairs(W.STYLES) do keys[i] = st.key labels[i] = st.text end
gen.style = W.Seg(f, labels, function(i)
FB.opt.style = keys[i]
O.Refresh()
end, { 90, 80 })
gen.style:SetPoint("TOPLEFT", 16, -118)
gen.styleKeys = keys
gen.reload = W.Button(f, "Jetzt neu laden", 130, 22)
gen.reload:SetPoint("LEFT", gen.style, "RIGHT", 10, 0)
gen.reload:SetScript("OnClick", function() ReloadUI() end)
W.Tip(gen.reload, "Neu laden", "Der Stil wird beim Laden aufgebaut. Lädt die Oberfläche neu (wie /reload).")
gen.styleHint = Label(f, "", "GameFontDisableSmall")
gen.styleHint:SetPoint("LEFT", gen.reload, "RIGHT", 10, 0)
gen.dock = W.Check(f, "Bei offenem Auktionshaus rechts daneben andocken")
gen.dock:SetPoint("TOPLEFT", 18, -152)
gen.dock:SetScript("OnClick", function(self)
FB.opt.dock = self:GetChecked() and true or false
if FB.opt.dock and FB.UI.Dock then FB.UI.Dock() end
end)
gen.fav = W.Check(f, "AH-Favoriten koppeln: neuer Stern = anlegen, Stern weg = Archiv")
gen.fav:SetPoint("TOPLEFT", 18, -174)
gen.fav:SetScript("OnClick", function(self) FB.opt.favSync = self:GetChecked() and true or false end)
gen.auc = W.Check(f, "Verlauf aus Auctionator übernehmen (Tageswerte, nur wenn Auctionator geladen ist)")
gen.auc:SetPoint("TOPLEFT", 18, -196)
gen.auc:SetScript("OnClick", function(self)
FB.opt.aucImport = self:GetChecked() and true or false
if FB.opt.aucImport then FB.History:ImportAuctionator(false) end
end)
gen.full = W.Check(f, "Komplettscan beim Öffnen des AH (höchstens einmal pro Stunde)")
gen.full:SetPoint("TOPLEFT", 18, -218)
gen.full:SetScript("OnClick", function(self) FB.opt.fullAuto = self:GetChecked() and true or false end)
gen.deals = W.Check(f, "Kauf- und Verkaufsgelegenheiten links unter der Liste anzeigen")
gen.deals:SetPoint("TOPLEFT", 18, -244)
gen.deals:SetScript("OnClick", function(self)
FB.opt.deals = self:GetChecked() and true or false
if FB.AnalyseUI then FB.AnalyseUI.dirtyList = true end
end)
gen.vendor = W.Check(f, "Händlerkäufe für \"Deine Kosten\" mitzählen")
gen.vendor:SetPoint("TOPLEFT", 18, -270)
gen.vendor:SetScript("OnClick", function(self) FB.opt.trades.vendor = self:GetChecked() and true or false end)
gen.minimap = W.Check(f, "Goldmünze an der Minikarte (Klick öffnet das Portfolio)")
gen.minimap:SetPoint("TOPLEFT", 18, -296)
gen.minimap:SetScript("OnClick", function(self)
FB.opt.minimapButton = self:GetChecked() and true or false
if FB.UpdateMinimapButton then FB:UpdateMinimapButton() end
end)
gen.minimapReset = W.Button(f, "Zurücksetzen", 100, 20)
gen.minimapReset:SetPoint("LEFT", gen.minimap.label, "RIGHT", 10, 0)
gen.minimapReset:SetScript("OnClick", function()
if FB.opt.minimap then FB.opt.minimap.angle = nil end
if FB.minimapButton then FB.minimapButton:Place() end
end)
W.Tip(gen.minimapReset, "Zurücksetzen", "Setzt die Goldmünze an ihren Platz links unten an der Minikarte zurück.")
local info = Label(f, "", "GameFontHighlightSmall")
info:SetPoint("TOPLEFT", 16, -328)
info:SetPoint("RIGHT", -16, 0)
info:SetJustifyV("TOP")
info:SetSpacing(4)
info:SetText(table.concat({
"|cffffd100Auktionshaus|r",
"Der Reiter \"Kaboom Capital\" unten am Auktionshaus öffnet dieses Fenster rechts daneben. Das Auktionshaus bleibt nutzbar. Rechtsklick auf einen Gegenstand > \"Im AH kaufen\" springt direkt zu seinen Angeboten. Gekauft wird nur per eigenem Klick.",
" ",
"|cffffd100Daten|r",
"Solange das Auktionshaus und Kaboom Capital offen sind, fragt eine Abfragerunde alle 10 Minuten alle Gegenstände der Analyse ab. Nach einer eigenen Suche im Auktionshaus und während Kaufen oder Verkaufen offen ist, ruht sie 2 Minuten, damit nichts überschrieben wird.",
" ",
"|cffffd100Tasten|r",
"Esc > Optionen > Tastaturbelegung > AddOns > Kaboom Capital: Fenster öffnen.",
" ",
"|cff9d9d9dKaboom Capital|r",
"|cff9d9d9dVersion " .. tostring(FB.VERSION) .. "|r",
}, "\n"))
end
local function refreshGeneral()
local cur = W.Style()
for i, k in ipairs(gen.styleKeys) do if k == cur then gen.style:Select(i) end end
local changed = W.UIStyle and W.UIStyle ~= cur
gen.reload:SetShown(changed)
gen.styleHint:SetText(changed and "Wirkt nach dem Neuladen." or "")
gen.dock:SetChecked(FB.opt.dock ~= false)
gen.fav:SetChecked(FB.opt.favSync ~= false)
gen.auc:SetChecked(FB.opt.aucImport ~= false)
gen.full:SetChecked(FB.opt.fullAuto ~= false)
gen.deals:SetChecked(FB.opt.deals ~= false)
gen.vendor:SetChecked(FB.opt.trades.vendor ~= false)
gen.minimap:SetChecked(FB.opt.minimapButton ~= false)
local hasKit = FB.UpdateMinimapButton and _G.KaboomKit and true or false
gen.minimap:SetShown(hasKit)
gen.minimapReset:SetShown(hasKit and FB.opt.minimapButton ~= false)
local fs = FB.opt.fontScale or 1
gen.font:SetText(math.floor(fs * 100 + 0.5) .. " %")
gen.fontSmall:SetText("kleine Schriften " .. math.floor((fs + W.SMALL_BONUS) * 100 + 0.5) .. " %")
end
local tg = {}
local newColor = 1
local function tagRow(parent)
local r = CreateFrame("Frame", nil, parent)
r.bg = W.Fill(r, C.rowAlt)
r.swatch = CreateFrame("Button", nil, r)
r.swatch:SetSize(16, 16)
r.swatch:SetPoint("LEFT", 8, 0)
r.swatch.tex = r.swatch:CreateTexture(nil, "ARTWORK")
r.swatch.tex:SetAllPoints()
W.Edge(r.swatch, C.btnEdge)
W.Tip(r.swatch, "Farbe", "Klick: nächste Farbe.")
r.name = Label(r, "", "GameFontHighlight")
r.name:SetPoint("LEFT", 34, 0)
r.name:SetWidth(200)
r.edit = W.Input(r, 200)
r.edit:SetPoint("LEFT", 30, 0)
r.edit:Hide()
r.count = Label(r, "", "GameFontDisableSmall", "RIGHT")
r.count:SetPoint("LEFT", 240, 0)
r.count:SetWidth(110)
r.del = W.Button(r, "Löschen", 80, 20)
r.del:SetPoint("RIGHT", -6, 0)
r.del:SetLook(C.red, C.redEdge)
r.ren = W.Button(r, "Umbenennen", 96, 20)
r.ren:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
r.swatch:SetScript("OnClick", function() if r.item then FB:RecolorTag(r.item.id) end end)
r.ren:SetScript("OnClick", function()
if not r.item then return end
if r.edit:IsShown() then
FB:RenameTag(r.item.id, r.edit:GetText())
r.edit:Hide()
r.name:Show()
r.ren:SetText("Umbenennen")
else
r.edit:SetText(r.item.name)
r.edit:Show()
r.name:Hide()
r.edit:SetFocus()
r.ren:SetText("Übernehmen")
end
end)
r.edit:SetScript("OnEnterPressed", function() r.ren:Click() end)
r.edit:SetScript("OnEscapePressed", function()
r.edit:Hide()
r.name:Show()
r.ren:SetText("Umbenennen")
end)
r.del:SetScript("OnClick", function(self)
if not r.item then return end
if self.armed and GetTime() - self.armed < 3 then
self.armed = nil
FB:DeleteTag(r.item.id)
else
self.armed = GetTime()
self:SetText("Sicher?")
C_Timer.After(3, function() self.armed = nil self:SetText("Löschen") end)
end
end)
W.Tip(r.del, "Tag löschen", "Zweimal klicken. Der Tag verschwindet bei allen Gegenständen, die Gegenstände bleiben.")
return r
end
local function fillTagRow(r, t)
r.swatch.tex:SetColorTexture(t.color[1], t.color[2], t.color[3], 1)
if not r.edit:IsShown() then r.name:SetText(t.name) end
local n = FB:TagCount(t.id)
r.count:SetText(n == 1 and "1 Gegenstand" or (n .. " Gegenstände"))
end
local function buildTags(f)
W.Title(f, "Tags", 14, -12)
local note = Label(f, "Nur du vergibst Tags. Das Addon setzt keine von selbst. Vergeben wird ein Tag in der Analyse am Gegenstand über \"+TAG\".", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 16, -34)
note:SetPoint("RIGHT", -16, 0)
tg.input = W.Input(f, 200)
tg.input:SetPoint("BOTTOMLEFT", 16, 40)
W.Placeholder(tg.input, "Neuer Tag ...")
tg.swatches = {}
for i, c in ipairs(FB.PALETTE) do
local b = CreateFrame("Button", nil, f)
b:SetSize(18, 18)
b:SetPoint("LEFT", tg.input, "RIGHT", 10 + (i - 1) * 22, 0)
local t = b:CreateTexture(nil, "ARTWORK")
t:SetAllPoints()
t:SetColorTexture(c[1], c[2], c[3], 1)
W.Edge(b, C.btnEdge)
b:SetScript("OnClick", function() newColor = i O.Refresh() end)
tg.swatches[i] = b
end
tg.add = W.Button(f, "Anlegen", 90, 22)
tg.add:SetPoint("LEFT", tg.input, "RIGHT", 10 + #FB.PALETTE * 22 + 6, 0)
tg.add:SetLook({ 1, 0.82, 0, 0.14 }, C.gold)
tg.hint = Label(f, "", "GameFontDisableSmall")
tg.hint:SetPoint("BOTTOMLEFT", 16, 18)
local function add()
local tag, why = FB:AddTag(tg.input:GetText(), newColor)
if tag then
tg.input:SetText("")
tg.input:ClearFocus()
tg.hint:SetText("|cff40ff40Angelegt: " .. tag.name .. "|r")
else
tg.hint:SetText("|cffff6060" .. (why or "") .. "|r")
end
end
tg.add:SetScript("OnClick", add)
tg.input:SetScript("OnEnterPressed", add)
local head = Label(f, "TAG", "GameFontDisableSmall")
head:SetPoint("TOPLEFT", 34, -66)
tg.list = W.List(f, 30, tagRow, fillTagRow)
tg.list:SetPoint("TOPLEFT", 12, -82)
tg.list:SetPoint("BOTTOMRIGHT", -12, 72)
tg.empty = Label(f, "Noch keine Tags. Unten einen Namen eingeben, Farbe wählen, Anlegen.", "GameFontDisableSmall", "CENTER")
tg.empty:SetPoint("TOP", 0, -110)
end
local function refreshTags()
tg.list:SetData(FB:Tags())
tg.empty:SetShown(#FB:Tags() == 0)
for i, b in ipairs(tg.swatches) do b:SetEdge(i == newColor and C.gold or C.btnEdge) end
end
local tt = { rows = {}, preview = {} }
local LABEL_COLORS = {
{ key = "gray", rgb = { 0.64, 0.67, 0.73 } },
{ key = "gold", rgb = { 1, 0.82, 0 } },
{ key = "white", rgb = { 1, 1, 1 } },
{ key = "blue", rgb = { 0.35, 0.64, 1 } },
}
FB.LABEL_COLORS = LABEL_COLORS
local function labelOf(key)
for _, l in ipairs(FB.TOOLTIP_LINES) do if l.key == key then return l.label end end
return key
end
local function moveLine(i, d)
local lines = FB.opt.tooltip.lines
local j = i + d
if j < 1 or j > #lines then return end
lines[i], lines[j] = lines[j], lines[i]
O.Refresh()
end
local function previewBox(parent)
local b = CreateFrame("Frame", nil, parent)
W.Fill(b, { 0.035, 0.047, 0.11, 0.97 })
W.Edge(b, { 0.34, 0.4, 0.54, 1 })
b.left, b.right = {}, {}
for i = 1, 22 do
local l = Label(b, "", "GameFontHighlightSmall")
l:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 14)
l:SetWidth(170)
l:SetWordWrap(false)
local r = Label(b, "", "GameFontHighlightSmall", "RIGHT")
r:SetPoint("TOPRIGHT", -10, -8 - (i - 1) * 14)
r:SetWidth(150)
r:SetWordWrap(false)
b.left[i], b.right[i] = l, r
end
return b
end
local function buildTooltip(f)
W.Title(f, "Tooltip", 14, -12)
local note = Label(f, "Der Tooltip zeigt nur gespeicherte Werte (Listen-Scans und Komplettscan) und fragt nie selbst das Auktionshaus.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 16, -34)
note:SetPoint("RIGHT", -16, 0)
local h1 = Label(f, "ZEILEN UND REIHENFOLGE", "GameFontDisableSmall")
h1:SetPoint("TOPLEFT", 16, -58)
for i = 1, #FB.TOOLTIP_LINES do
local y = -74 - (i - 1) * (#FB.TOOLTIP_LINES > 16 and 20 or 24)
local row = {}
row.check = W.Check(f, "")
row.check:SetPoint("TOPLEFT", 18, y)
row.check:SetScript("OnClick", function(self)
local l = FB.opt.tooltip.lines[i]
if l then l.on = self:GetChecked() and true or false end
O.Refresh()
end)
row.up = CreateFrame("Button", nil, f)
row.up:SetSize(16, 16)
row.up:SetPoint("TOPLEFT", 208, y + 1)
row.up:SetNormalTexture("Interface\\Buttons\\Arrow-Up-Up")
row.up:SetPushedTexture("Interface\\Buttons\\Arrow-Up-Down")
row.up:SetDisabledTexture("Interface\\Buttons\\Arrow-Up-Disabled")
row.up:SetScript("OnClick", function() moveLine(i, -1) end)
row.down = CreateFrame("Button", nil, f)
row.down:SetSize(16, 16)
row.down:SetPoint("LEFT", row.up, "RIGHT", 4, 0)
row.down:SetNormalTexture("Interface\\Buttons\\Arrow-Down-Up")
row.down:SetPushedTexture("Interface\\Buttons\\Arrow-Down-Down")
row.down:SetDisabledTexture("Interface\\Buttons\\Arrow-Down-Disabled")
row.down:SetScript("OnClick", function() moveLine(i, 1) end)
tt.rows[i] = row
end
local X = 268
local h2 = Label(f, "WANN", "GameFontDisableSmall")
h2:SetPoint("TOPLEFT", X, -58)
tt.when = {}
local whens = { { "always", "Immer" }, { "shift", "Nur mit Umschalttaste" }, { "never", "Nie" } }
for i, w in ipairs(whens) do
local c = W.Check(f, w[2])
c:SetPoint("TOPLEFT", X, -74 - (i - 1) * 22)
c:SetScript("OnClick", function() FB.opt.tooltip.when = w[1] O.Refresh() end)
tt.when[i] = { c = c, key = w[1] }
end
tt.only = W.Check(f, "Nur beobachtete Gegenstände")
tt.only:SetPoint("TOPLEFT", X, -146)
tt.only:SetScript("OnClick", function(self) FB.opt.tooltip.onlyTracked = self:GetChecked() and true or false O.Refresh() end)
W.Tip(tt.only, "Nur beobachtete Gegenstände", "Nur Gegenstände aus der Analyse und solche, mit denen du gehandelt hast.")
local h3 = Label(f, "WIE", "GameFontDisableSmall")
h3:SetPoint("TOPLEFT", X, -180)
local function opt(y, key, text, tip)
local c = W.Check(f, text)
c:SetPoint("TOPLEFT", X, y)
c:SetScript("OnClick", function(self) FB.opt.tooltip[key] = self:GetChecked() and true or false O.Refresh() end)
if tip then W.Tip(c, text, tip) end
return c
end
tt.header = opt(-196, "header", "Kopfzeile \"Kaboom Capital\"")
tt.compact = opt(-218, "compact", "Kompakt in einer Zeile")
tt.coins = opt(-240, "coins", "Münzfarben")
tt.stack = opt(-262, "stack", "Taste gedrückt: ganzer Stapel",
"Mit gedrückter Umschalttaste zeigen Preise und Mengen den Wert für einen vollen Stapel. Steht \"Wann\" auf \"Nur mit Umschalttaste\", ist es die Alt-Taste.")
tt.sep = opt(-284, "sep", "Trennlinie vor deinen Geschäften")
local h4 = Label(f, "Farbe der Bezeichnungen", "GameFontDisableSmall")
h4:SetPoint("TOPLEFT", X, -316)
tt.colors = {}
for i, lc in ipairs(LABEL_COLORS) do
local b = CreateFrame("Button", nil, f)
b:SetSize(20, 20)
b:SetPoint("TOPLEFT", X + (i - 1) * 26, -332)
local t = b:CreateTexture(nil, "ARTWORK")
t:SetAllPoints()
t:SetColorTexture(lc.rgb[1], lc.rgb[2], lc.rgb[3], 1)
W.Edge(b, C.btnEdge)
b:SetScript("OnClick", function() FB.opt.tooltip.labelColor = lc.key O.Refresh() end)
tt.colors[i] = { b = b, key = lc.key }
end
local allOff = W.Button(f, "Alle Zeilen aus", 150, 22)
allOff:SetPoint("TOPLEFT", X, -370)
allOff:SetScript("OnClick", function()
for _, l in ipairs(FB.opt.tooltip.lines) do l.on = false end
O.Refresh()
end)
local reset = W.Button(f, "Auf Standard zurück", 150, 22)
reset:SetPoint("TOPLEFT", X, -398)
reset:SetScript("OnClick", function()
FB.opt.tooltip = FB.TooltipDefaults()
O.Refresh()
end)
local PX = 500
tt.previewTitle = Label(f, "VORSCHAU", "GameFontDisableSmall")
tt.previewTitle:SetPoint("TOPLEFT", PX, -58)
tt.previewTitle:SetPoint("RIGHT", -16, 0)
tt.previewTitle:SetWordWrap(false)
tt.p1 = previewBox(f)
tt.p1:SetPoint("TOPLEFT", PX, -74)
tt.p1:SetPoint("RIGHT", -16, 0)
tt.p2label = Label(f, "", "GameFontDisableSmall")
tt.p2 = previewBox(f)
tt.p2:SetPoint("RIGHT", -16, 0)
end
local function fillPreview(box, lines, label)
local n = #lines
for i = 1, #box.left do
local l = lines[i]
if l then
box.left[i]:SetText(l[1] or "")
box.right[i]:SetText(l[2] or "")
box.left[i]:SetWidth(l[2] and 170 or 320)
else
box.left[i]:SetText("")
box.right[i]:SetText("")
end
end
box:SetHeight(math.max(30, n * 14 + 16))
end
local function previewItem()
local A = FB.AnalyseUI
local id = A and A.sel
if not id then
local ids = FB:TrackedIDs()
id = ids[1]
end
return id
end
local function refreshTooltip()
local o = FB.opt.tooltip
for i, row in ipairs(tt.rows) do
local l = o.lines[i]
if l then
row.check:SetChecked(l.on)
row.check:SetLabel(labelOf(l.key))
row.check.label:SetFontObject(W.F(l.on and "GameFontHighlightSmall" or "GameFontDisableSmall"))
row.up:SetEnabled(i > 1)
row.down:SetEnabled(i < #o.lines)
row.check:Show() row.up:Show() row.down:Show()
else
row.check:Hide() row.up:Hide() row.down:Hide()
end
end
for _, w in ipairs(tt.when) do w.c:SetChecked(o.when == w.key) end
tt.only:SetChecked(o.onlyTracked)
tt.header:SetChecked(o.header)
tt.compact:SetChecked(o.compact)
tt.coins:SetChecked(o.coins)
tt.stack:SetChecked(o.stack)
tt.sep:SetChecked(o.sep)
tt.stack:SetLabel(o.when == "shift" and "Alt-Taste: ganzer Stapel" or "Umschalttaste: ganzer Stapel")
for _, c in ipairs(tt.colors) do c.b:SetEdge(o.labelColor == c.key and C.gold or C.btnEdge) end
local id = previewItem()
if not (id and FB.Tooltip) then
tt.previewTitle:SetText("VORSCHAU: erst einen Gegenstand in der Analyse anlegen")
tt.p1:Hide() tt.p2:Hide() tt.p2label:Hide()
return
end
local name = FB.ItemName(id) or ("item:" .. id)
tt.previewTitle:SetText("VORSCHAU mit " .. name)
local lines = FB.Tooltip:Build(id, false)
table.insert(lines, 1, { "|cffffffff" .. name .. "|r" })
if #lines == 1 then lines[2] = { "|cff9d9d9d(keine Zeile an: der Tooltip bleibt unverändert)|r" } end
fillPreview(tt.p1, lines)
tt.p1:Show()
if o.stack and (FB.MaxStack(id) or 1) > 1 then
tt.p2label:ClearAllPoints()
tt.p2label:SetPoint("TOPLEFT", tt.p1, "BOTTOMLEFT", 0, -8)
tt.p2label:SetText(o.when == "shift" and "mit Alt-Taste" or "mit Umschalttaste")
tt.p2:ClearAllPoints()
tt.p2:SetPoint("TOPLEFT", tt.p2label, "BOTTOMLEFT", 0, -4)
tt.p2:SetPoint("RIGHT", -16, 0)
local lines2 = FB.Tooltip:Build(id, true)
table.insert(lines2, 1, { "|cffffffff" .. name .. "|r" })
fillPreview(tt.p2, lines2)
tt.p2label:Show()
tt.p2:Show()
else
tt.p2label:Hide()
tt.p2:Hide()
end
end
local gs = { chars = {} }
local function buildTrades(f)
W.Title(f, "Geschäfte", 14, -12)
local note = Label(f, "Gezählt werden nur Geschäfte im Auktionshaus, keine Händler. Verkaufspreise nach Abzug der Auktionshausgebühr.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 16, -34)
note:SetPoint("RIGHT", -16, 0)
gs.merge = W.Check(f, "Zusammen: die angehakten Charaktere zusammenführen")
gs.merge:SetPoint("TOPLEFT", 18, -62)
gs.merge:SetScript("OnClick", function() FB.opt.trades.mode = "merge" FB.Trades:Invalidate() O.Refresh() end)
gs.single = W.Check(f, "Einzeln: nur der Charakter, mit dem du gerade spielst")
gs.single:SetPoint("TOPLEFT", 18, -84)
gs.single:SetScript("OnClick", function() FB.opt.trades.mode = "single" FB.Trades:Invalidate() O.Refresh() end)
local h = Label(f, "DEINE CHARAKTERE AUF DIESEM REALM", "GameFontDisableSmall")
h:SetPoint("TOPLEFT", 16, -118)
gs.head = h
gs.info = Label(f, "", "GameFontHighlightSmall")
gs.info:SetPoint("BOTTOMLEFT", 16, 16)
gs.info:SetPoint("RIGHT", -16, 0)
gs.info:SetJustifyV("BOTTOM")
gs.info:SetSpacing(4)
gs.info:SetText(table.concat({
"|cffffd100Woher die Zahlen kommen|r",
"Einkäufe: im Moment des Kaufs im Standard-AH (Rohstoffe und Sofortkäufe).",
"Verkäufe: aus der Auktionshaus-Post. Sobald du den Briefkasten öffnest, liest Kaboom Capital die Rechnungen \"Auktion erfolgreich\".",
"Die Aufzeichnung beginnt mit Kaboom Capital, rückwirkend gibt es nichts.",
}, "\n"))
gs.f = f
end
local function refreshTrades()
local o = FB.opt.trades
gs.merge:SetChecked(o.mode ~= "single")
gs.single:SetChecked(o.mode == "single")
local me = FB.CharKey()
for i, key in ipairs(FB.Trades:Chars()) do
local c = gs.chars[i]
if not c then
c = W.Check(gs.f, "")
c:SetPoint("TOPLEFT", 18, -136 - (i - 1) * 22)
gs.chars[i] = c
end
c:SetLabel(key .. (key == me and "  |cff9d9d9d(du)|r" or ""))
c:SetChecked(not o.exclude[key])
c:SetEnabled(o.mode ~= "single")
c:SetAlpha(o.mode == "single" and 0.5 or 1)
c:SetScript("OnClick", function(self)
o.exclude[key] = (not self:GetChecked()) or nil
FB.Trades:Invalidate()
end)
c:Show()
end
end
-- Fehlerbericht: Selbsttest und kopierbarer Bericht. Es wird nichts verschickt, der Spieler kopiert selbst.
local rp = { checks = {} }
local function loadedAddons()
local A = C_AddOns or {}
local num = A.GetNumAddOns or _G.GetNumAddOns
local info = A.GetAddOnInfo or _G.GetAddOnInfo
local loaded = A.IsAddOnLoaded or _G.IsAddOnLoaded
local out = {}
if not (num and info and loaded) then return out end
local okN, n = pcall(num)
for i = 1, tonumber(okN and n) or 0 do
local name = info(i)
if name and name ~= "KaboomCapital" and loaded(i) then out[#out + 1] = name end
end
table.sort(out)
return out
end
local function probeItem()
for _, e in ipairs(FB:Analyse()) do if e.itemID then return e.itemID end end
local inv = FB.R and FB.R.inv and FB.R.inv[FB.CharKey()]
if inv and inv.bags then for id in pairs(inv.bags) do return id end end
return 6948
end
-- echter Tooltip im Hintergrund: läuft die Anbindung wirklich?
local testTip
local function liveTooltipTest(id)
local T = FB.Tooltip
if not (T and T.stat) then return false, "Tooltip.lua nicht geladen" end
if not testTip then
testTip = W.NewFrame("GameTooltip", "ScalableLootTestTip", UIParent, "GameTooltipTemplate")
end
if not (testTip and testTip.SetOwner) then return nil, "Testfenster nicht verfügbar" end
local before, added = T.stat.calls, T.stat.added
testTip:SetOwner(UIParent, "ANCHOR_NONE")
local ok = pcall(function()
if testTip.SetItemByID then testTip:SetItemByID(id) else testTip:SetHyperlink("item:" .. id) end
end)
local lines = testTip.NumLines and testTip:NumLines() or 0
testTip:Hide()
if not ok then return false, "Spiel hat den Test-Tooltip abgelehnt" end
if T.stat.calls == before then return false, "Kaboom Capital wurde vom Tooltip nicht aufgerufen (Anbindung " .. tostring(T.stat.hook) .. ")" end
if T.stat.added == added then return false, "aufgerufen, aber keine Zeilen ergänzt: " .. tostring(T.stat.last) end
return true, "Zeilen ergänzt (" .. lines .. " Zeilen im Test-Tooltip)"
end
local function runChecks()
local out = {}
local function add(ok, title, text) out[#out + 1] = { ok = ok, title = title, text = text } end
add(FB.db ~= nil and FB.R ~= nil, "Datenbank", (FB.db and FB.R) and "geladen" or "fehlt (FB.db/FB.R)")
local bad = {}
for _, n in ipairs(FB.UI.order or {}) do
local p = FB.UI.pages[n]
if p and p.frame and p.buildOk == false then bad[#bad + 1] = n end
end
add(#bad == 0, "Fensterseiten", #bad == 0 and "alle aufgebaut" or ("Fehler beim Aufbau: " .. table.concat(bad, ", ")))
local T = FB.Tooltip
local st = T and T.stat
add(st and st.hook ~= nil, "Tooltip-Anbindung", st and tostring(st.hook) or "fehlt")
if st then
if st.calls == 0 then
add(nil, "Tooltips seit dem Laden", "noch keiner gezeigt")
else
add(st.added > 0, "Tooltips seit dem Laden", string.format("%d× gefragt, %d× ergänzt, zuletzt: %s", st.calls, st.added, tostring(st.last)))
end
end
local o = FB.opt and FB.opt.tooltip
if o then
local on = 0
for _, l in ipairs(o.lines or {}) do if l.on then on = on + 1 end end
local when = ({ always = "immer", shift = "nur mit Umschalttaste", never = "nie" })[o.when] or tostring(o.when)
add(o.when ~= "never" and on > 0, "Tooltip-Einstellung", when .. ", " .. on .. " Zeilen an" .. (o.onlyTracked and ", nur Liste" or ""))
end
local id = probeItem()
local okB, res = pcall(T.Build, T, id)
if not okB then
add(false, "Tooltip-Inhalt", "Fehler: " .. tostring(res))
else
add(#res > 0 or nil, "Tooltip-Inhalt", #res .. " Zeilen für " .. (FB.ItemName(id) or ("item:" .. id)))
end
local okL, why = liveTooltipTest(id)
add(okL, "Tooltip-Test im Spiel", why)
local known, dangling = {}, 0
for _, t in ipairs(FB:Tags()) do known[t.id] = true end
for _, e in ipairs(FB:Analyse()) do
for tid in pairs(e.tags or {}) do if not known[tid] then dangling = dangling + 1 end end
end
add(dangling == 0, "Tags", #FB:Tags() .. " Tags" .. (dangling > 0 and (", " .. dangling .. " Verweise auf gelöschte Tags") or ", alle Verweise gültig"))
local errs = FB.db and FB.db.errors or {}
add(#errs == 0, "Fehlerliste", #errs == 0 and "leer" or (#errs .. " verschiedene Fehler aufgezeichnet"))
return out
end
local function countKeys(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local function buildReport(checks)
local L = {}
local function add(s) L[#L + 1] = s end
local ver, build = GetBuildInfo()
add("=== Kaboom Capital-Bericht ===")
add(string.format("Addon %s · Spiel %s (%s) · %s · Stil %s · Schrift %d %%", tostring(FB.VERSION), tostring(ver), tostring(build),
tostring(GetLocale and GetLocale() or "?"), tostring(W.Style()), math.floor(((FB.opt and FB.opt.fontScale) or 1) * 100 + 0.5)))
add("Erstellt: " .. date("%d.%m.%Y %H:%M"))
add("-- Prüfungen --")
for _, c in ipairs(checks) do
add(string.format("[%s] %s: %s", c.ok == true and "OK" or (c.ok == false and "!!" or "--"), c.title, c.text))
end
local st = FB.Tooltip and FB.Tooltip.stat
if st and next(st.skip) then
local parts = {}
for why, n in pairs(st.skip) do parts[#parts + 1] = why .. " " .. n .. "×" end
table.sort(parts)
add("Tooltip ohne Zeilen: " .. table.concat(parts, ", "))
end
local o = FB.opt and FB.opt.tooltip
if o then
local on = {}
for _, l in ipairs(o.lines or {}) do if l.on then on[#on + 1] = l.key end end
add("Tooltip-Zeilen an: " .. table.concat(on, ", "))
end
local R = FB.R or {}
local arch = 0
for _, e in ipairs(FB:Analyse()) do if e.archived then arch = arch + 1 end end
add("-- Daten --")
add(string.format("Liste %d (Archiv %d) · Tags %d · Verlauf %d/%d · Komplettscan %d/%d · Geschäfte %d · Charaktere %d",
#FB:Analyse(), arch, #FB:Tags(), countKeys(R.hist), countKeys(R.histNeutral), countKeys(R.full), countKeys(R.fullNeutral),
#(R.trades or {}), countKeys(R.inv)))
local pages = {}
for _, n in ipairs(FB.UI.order or {}) do
local p = FB.UI.pages[n]
pages[#pages + 1] = n .. " " .. ((p.buildOk == false and "Fehler") or (p.frame and "ok") or "nicht aufgebaut")
end
add("Seiten: " .. table.concat(pages, " · ") .. " · aktuell " .. tostring(FB.UI.current))
add("-- Andere Addons --")
add(table.concat(loadedAddons(), ", "))
local errs = FB.db and FB.db.errors or {}
add("-- Fehler (" .. #errs .. ") --")
for i = 1, math.min(10, #errs) do
local e = errs[i]
add(string.format("%d) %d× %s: %s (v%s, %s bis %s)", i, e.n or 1, tostring(e.where), tostring(e.msg), tostring(e.v), tostring(e.first), tostring(e.last)))
local shown = 0
for line in tostring(e.stack or ""):gmatch("[^\n]+") do
if line:find("KaboomCapital", 1, true) then
line = line:gsub("Interface[\\/]AddOns[\\/]KaboomCapital[\\/]", ""):gsub("^%s+", "")
add("   " .. line:sub(1, 140))
shown = shown + 1
if shown >= 3 then break end
end
end
end
add("=== Ende ===")
return table.concat(L, "\n")
end
local function buildReportPage(f)
W.Title(f, "Fehlerbericht", 14, -12)
local note = Label(f, "Wenn etwas nicht funktioniert: \"Fehlersuche starten\" klicken. Kaboom Capital prüft sich selbst und schreibt unten einen Bericht. \"Alles markieren\", dann Strg+C, und den Text weitergeben. Es wird nichts automatisch verschickt, der Bericht enthält keine Charakternamen.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 16, -34)
note:SetPoint("RIGHT", -16, 0)
rp.run = W.Button(f, "Fehlersuche starten", 150, 24)
rp.run:SetPoint("TOPLEFT", 16, -72)
rp.run:SetLook({ 1, 0.82, 0, 0.14 }, C.gold)
rp.mark = W.Button(f, "Alles markieren", 120, 24)
rp.mark:SetPoint("LEFT", rp.run, "RIGHT", 8, 0)
rp.clear = W.Button(f, "Fehlerliste leeren", 130, 24)
rp.clear:SetPoint("LEFT", rp.mark, "RIGHT", 8, 0)
rp.hint = Label(f, "", "GameFontDisableSmall")
rp.hint:SetPoint("LEFT", rp.clear, "RIGHT", 10, 0)
rp.hint:SetPoint("RIGHT", f, "RIGHT", -16, 0)
for i = 1, 10 do
local l = Label(f, "", "GameFontHighlightSmall")
l:SetPoint("TOPLEFT", 18, -104 - (i - 1) * 16)
l:SetPoint("RIGHT", f, "RIGHT", -16, 0)
l:SetWordWrap(false)
rp.checks[i] = l
end
local box = W.Box(f)
box:SetPoint("TOPLEFT", 12, -270)
box:SetPoint("BOTTOMRIGHT", -12, 12)
local sf = CreateFrame("ScrollFrame", nil, box)
sf:SetPoint("TOPLEFT", 8, -6)
sf:SetPoint("BOTTOMRIGHT", -8, 6)
local edit = CreateFrame("EditBox", nil, sf)
edit:SetMultiLine(true)
edit:SetAutoFocus(false)
edit:SetFontObject(W.F("GameFontHighlightSmall"))
edit:SetWidth(400)
edit:SetText("Noch kein Bericht. Oben \"Fehlersuche starten\" klicken.")
sf:SetScrollChild(edit)
sf:SetScript("OnSizeChanged", function(self, w) edit:SetWidth(math.max(100, (w or 400) - 4)) end)
sf:EnableMouseWheel(true)
sf:SetScript("OnMouseWheel", function(self, d)
local maxV = math.max(0, edit:GetHeight() - self:GetHeight())
self:SetVerticalScroll(math.max(0, math.min(maxV, self:GetVerticalScroll() - d * 30)))
end)
edit:SetScript("OnEscapePressed", edit.ClearFocus)
edit:SetScript("OnTextChanged", function(self, user)
if user and rp.text then self:SetText(rp.text) self:HighlightText() end
end)
edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
box:EnableMouse(true)
box:SetScript("OnMouseDown", function() edit:SetFocus() end)
rp.edit = edit
rp.run:SetScript("OnClick", function()
local ok = FB.Call("Fehlersuche", function()
local checks = runChecks()
for i, l in ipairs(rp.checks) do
local c = checks[i]
if c then
local mark = c.ok == true and "|cff40ff40OK|r" or (c.ok == false and "|cffff6060!!|r" or "|cff9d9d9d--|r")
l:SetText(mark .. "  |cffffd100" .. c.title .. ":|r " .. c.text)
else
l:SetText("")
end
end
rp.text = buildReport(checks)
edit:SetText(rp.text)
sf:SetVerticalScroll(0)
end)
rp.hint:SetText(ok and "|cff40ff40Bericht erstellt.|r" or "|cffff6060Die Fehlersuche selbst ist gestolpert, siehe Bericht.|r")
if not ok then
local okR, text = pcall(buildReport, {})
rp.text = okR and text or ("=== Kaboom Capital-Bericht ===\nBericht fehlgeschlagen: " .. tostring(text))
edit:SetText(rp.text)
end
end)
rp.mark:SetScript("OnClick", function()
if not rp.text then rp.hint:SetText("Erst \"Fehlersuche starten\".") return end
edit:SetFocus()
edit:HighlightText()
rp.hint:SetText("Markiert. Jetzt Strg+C drücken.")
end)
rp.clear:SetScript("OnClick", function(self)
if self.armed and GetTime() - self.armed < 3 then
self.armed = nil
if FB.db then wipe(FB.db.errors) end
self:SetText("Fehlerliste leeren")
rp.hint:SetText("Fehlerliste geleert.")
else
self.armed = GetTime()
self:SetText("Sicher?")
C_Timer.After(3, function() self.armed = nil self:SetText("Fehlerliste leeren") end)
end
end)
end
-- Bedienung: Führung im echten Fenster. Alles außer dem erklärten Feld wird abgedunkelt,
-- das Feld leuchtet, daneben eine Sprechblase. Manche Schritte warten, bis du es selbst machst.
local Tour = {}
FB.Tour = Tour
local function A() return FB.AnalyseUI end
local function rowWhere(test)
local list = FB.TT.list
if not (list and list.rows) then return nil end
for _, r in ipairs(list.rows) do
if r:IsVisible() and r.item and test(r.item) then return r end
end
end
local function isItemRow(it) return it.itemID and not it.head and not it.deal and not it.alert and not it.pf end
local function openAnalyse() FB:ShowWindow("Analyse") end
local function openItem()
openAnalyse()
local a = A()
if a and (a.pf or not a.sel) then
local r = rowWhere(isItemRow)
local id = (r and r.item.itemID) or (FB:Analyse()[1] and FB:Analyse()[1].itemID)
if id then a.Select(id) end
end
end
local function menuOpen() return _G.ScalableLootMenu and _G.ScalableLootMenu:IsShown() end
local TOURS = {
{ key = "liste", name = "Liste", steps = {
{ prep = openAnalyse, t = "search", text = "Suchfeld: Tipp einen Teil des Namens ein, die Liste filtert sofort." },
{ t = "listSeg", text = "Zeitraum für die Prozentspalte rechts in der Liste." },
{ t = function() return rowWhere(function(it) return it.head and not it.pf and not it.deals and not it.alerts end) end,
text = "Gruppe: Klick klappt sie auf oder zu. Der Doppelpfeil rechts sortiert nach der stärksten Veränderung." },
{ t = function() return rowWhere(isItemRow) end, wait = menuOpen,
text = "Mitmachen: Rechtsklick auf diesen Gegenstand.", done = "Genau. Hier kannst du im AH kaufen, eine Preiswarnung setzen oder ihn von der Liste entfernen." },
{ t = function() return rowWhere(isItemRow) end, text = "Linksklick öffnet den Gegenstand rechts. Shift-Linksklick setzt seinen Namen ins Suchfeld des Auktionshauses." },
{ t = "selBtn", text = "Auswählen blendet Haken ein. So taggst oder archivierst du mehrere Gegenstände auf einmal." },
{ t = "chips", text = "Tag-Filter: Klick auf einen Tag zeigt nur seine Gegenstände." },
} },
{ key = "gegenstand", name = "Gegenstand", steps = {
{ prep = openItem, t = "tagBtn", text = "+TAG: Tags an diesen Gegenstand hängen. Jeder Tag wird links eine eigene Gruppe." },
{ t = "bell", text = "Glocke: Preiswarnung festlegen. Fällt der Preis darunter, steht er links unter \"Preiswarnung\"." },
{ t = "segView", text = "Preis oder Bestand im Diagramm zeigen." },
{ t = "segRange", text = "Zeitraum des Diagramms." },
{ t = "checks", text = "Zusatzlinien: Hoch/Tief, Ø 7 Tage und Angebot (Menge im AH) als Balken." },
{ t = "chart", text = "Fahr mit der Maus über das Diagramm: Der Tooltip zeigt die Werte genau zu diesem Zeitpunkt." },
} },
{ key = "portfolio", name = "Portfolio", steps = {
{ prep = function() openAnalyse() A().ShowPortfolio() end, t = function() return rowWhere(function(it) return it.pf end) end,
text = "\"Portfolio\" ganz oben in der Liste öffnet diese Übersicht." },
{ t = "pfArc", text = "Gesamtwert aller Bestände: Taschen, Bank, Post und eigene Auktionen aller Charaktere." },
{ t = "pfSeg", text = "Zeitraum der Wertentwicklung." },
{ t = "pfChart", text = "Gold: dein Wert an dem Tag, Käufe und Verkäufe zählen mit. Blau: dein heutiger Bestand mit den Preisen von damals, zeigt nur, was die Preise ausmachen." },
{ t = "pfHead", text = "Tabelle: Klick auf eine Spalte sortiert. Ø Kauf, Einkauf und G/V kommen aus deinen aufgezeichneten Käufen." },
{ t = "pfStack", text = "Verteilung: woraus dein Wert besteht, nach Tag oder Charakter." },
} },
{ key = "kauf", name = "Kaufgelegenheiten", steps = {
{ prep = openAnalyse, t = function() return rowWhere(function(it) return it.deals end) end,
text = "Kaufgelegenheiten: Gegenstände, die gerade am stärksten unter ihrem Schnitt liegen." },
{ t = function() local r = rowWhere(function(it) return it.deals end) return r and r.scope end,
text = "Liste: nur deine Gegenstände. Alle: zusätzlich wertvolle Gegenstände aus dem Komplettscan." },
{ t = function() local r = rowWhere(function(it) return it.deals end) return r and r.range end,
text = "Verglichen wird mit dem Schnitt der letzten 24 Stunden oder 7 Tage." },
{ t = function() return rowWhere(function(it) return it.deal end) end,
text = "Mausrad über den Einträgen blättert weiter. Klick öffnet den Gegenstand, Rechtsklick: Im AH kaufen." },
} },
{ key = "warnung", name = "Preiswarnung", steps = {
{ prep = openItem, t = "bell", text = "Mit der Glocke legst du für den geöffneten Gegenstand eine Preiswarnung fest." },
{ t = function() return rowWhere(function(it) return it.alerts end) end,
text = "Hier stehen alle Gegenstände mit Preiswarnung. Erreichte oben und grün, mit Abstand in Prozent." },
} },
{ key = "fenster", name = "Fenster", steps = {
{ prep = openAnalyse, t = "houseSeg", text = "Welches Auktionshaus du ansiehst. Am offenen AH wählt Kaboom Capital das richtige selbst." },
{ t = "cmpBtn", text = "AH-Vergleich: was im anderen Auktionshaus billiger ist, auch nach Gebühr." },
{ t = "fullBtn", text = "Alles scannen: alle Auktionen auf einmal, höchstens alle 15 Minuten." },
{ t = "scanBtn", text = "Aktualisieren: fragt deine Liste sofort ab, sonst alle 10 Minuten." },
{ t = "dockBtn", text = "Andocken: setzt das Fenster wieder rechts neben das Auktionshaus." },
} },
{ key = "vergleich", name = "AH-Vergleich", steps = {
{ prep = function()
openAnalyse()
local c = FB.UI.compare
if not (c and c.panel and c.panel:IsShown()) and FB.TT.cmpBtn then FB.TT.cmpBtn:Click() end
end, t = "cmpSeg", text = "Welche Richtung: was im neutralen AH billiger ist, was im eigenen, oder beides." },
{ t = "cmpHead", text = "Beide Preise mit Alter der Daten, der Unterschied und rechts der Gewinn je Stück nach AH-Gebühr beim Weiterverkauf." },
{ t = "cmpList", text = "Rechtsklick auf eine Zeile: Im AH kaufen. Shift-Klick setzt den Namen ins Suchfeld." },
} },
}
local byKey = {}
for _, t in ipairs(TOURS) do byKey[t.key] = t end
Tour.list = TOURS

local ui
local function buildUI()
ui = CreateFrame("Frame", nil, UIParent)
ui:SetAllPoints(UIParent)
ui:SetFrameStrata("FULLSCREEN")
ui:Hide()
ui.dim = {}
for i = 1, 4 do
local t = ui:CreateTexture(nil, "BACKGROUND")
t:SetColorTexture(0, 0, 0, 0.6)
ui.dim[i] = t
end
ui.glow = CreateFrame("Frame", nil, ui)
W.Edge(ui.glow, C.gold)
local gf = W.Fill(ui.glow, { 1, 0.82, 0, 0.10 }, "ARTWORK")
gf:SetBlendMode("ADD")
local b = CreateFrame("Frame", nil, ui)
b:SetFrameStrata("FULLSCREEN_DIALOG")
b:SetSize(270, 110)
b:EnableMouse(true)
W.Fill(b, { 0.06, 0.06, 0.07, 0.97 })
W.Edge(b, C.gold)
b.title = Label(b, "", "GameFontNormal")
b.title:SetPoint("TOPLEFT", 10, -8)
b.count = Label(b, "", "GameFontDisableSmall", "RIGHT")
b.count:SetPoint("TOPRIGHT", -10, -9)
b.text = Label(b, "", "GameFontHighlight")
b.text:SetPoint("TOPLEFT", 10, -28)
b.text:SetPoint("RIGHT", -10, 0)
b.text:SetJustifyV("TOP")
b.text:SetSpacing(2)
b.back = W.Button(b, "Zurück", 70, 20)
b.back:SetPoint("BOTTOMLEFT", 8, 8)
b.next = W.Button(b, "Weiter", 80, 20)
b.next:SetPoint("BOTTOMRIGHT", -8, 8)
b.stop = W.Button(b, "Beenden", 74, 20)
b.stop:SetPoint("RIGHT", b.next, "LEFT", -6, 0)
b.back:SetScript("OnClick", function() Tour.Go(-1) end)
b.next:SetScript("OnClick", function() Tour.Go(1) end)
b.stop:SetScript("OnClick", function() Tour.Stop() end)
ui.bubble = b
ui:SetScript("OnUpdate", FB.SafeUpdate("Bedienung", function(self, elapsed)
Tour.clock = (Tour.clock or 0) + elapsed
self.glow:SetAlpha(0.55 + 0.45 * math.sin(Tour.clock * 5))
Tour.tick = (Tour.tick or 0) + elapsed
if Tour.tick < 0.15 then return end
Tour.tick = 0
Tour.Place()
local s = Tour.cur and Tour.cur.steps[Tour.i]
if s and s.wait and not Tour.waitDone and s.wait() then
Tour.waitDone = true
Tour.Text()
end
if not (FB:WindowShown()) then Tour.Stop() end
end))
end
local function resolve(s)
local t = s.t
if type(t) == "function" then t = t() elseif type(t) == "string" then t = FB.TT[t] if type(t) == "function" then t = t() end end
if t and t.IsVisible and t:IsVisible() and (t:GetWidth() or 0) > 1 and (t:GetHeight() or 0) > 1 and t:GetLeft() and t:GetRight() and t:GetTop() and t:GetBottom() then return t end
end
function Tour.Place()
local s = Tour.cur and Tour.cur.steps[Tour.i]
local target = s and resolve(s)
if not target then return end
local us = UIParent:GetEffectiveScale()
local ts = target:GetEffectiveScale() / us
local l, r = target:GetLeft() * ts - 3, target:GetRight() * ts + 3
local btm, top = target:GetBottom() * ts - 3, target:GetTop() * ts + 3
local W_, H_ = UIParent:GetWidth(), UIParent:GetHeight()
local d = ui.dim
d[1]:ClearAllPoints() d[1]:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, top) d[1]:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
d[2]:ClearAllPoints() d[2]:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 0, btm) d[2]:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
d[3]:ClearAllPoints() d[3]:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, btm) d[3]:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l, top)
d[4]:ClearAllPoints() d[4]:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", r, btm) d[4]:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", W_, top)
ui.glow:ClearAllPoints()
ui.glow:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, btm)
ui.glow:SetSize(r - l, top - btm)
local b = ui.bubble
local bw, bh = b:GetWidth(), b:GetHeight()
local x, y
if r + 12 + bw <= W_ then
x, y = r + 12, top
elseif l - 12 - bw >= 0 then
x, y = l - 12 - bw, top
else
x = math.max(4, math.min(W_ - bw - 4, l))
y = (btm - 12 - bh >= 0) and (btm - 12) or (top + 12 + bh)
end
y = math.max(bh + 4, math.min(H_ - 4, y))
b:ClearAllPoints()
b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end
function Tour.Text()
local s = Tour.cur.steps[Tour.i]
local b = ui.bubble
b.title:SetText(Tour.cur.name)
b.count:SetText(Tour.i .. " / " .. #Tour.cur.steps)
local txt = s.text
if s.wait then
txt = Tour.waitDone and ("|cff40ff40" .. (s.done or "Gut gemacht.") .. "|r") or (txt .. "\n|cff9d9d9d(Weiter geht auch ohne.)|r")
end
b.text:SetText(txt)
b:SetHeight(math.max(96, (b.text:GetStringHeight() or 30) + 64))
b.back:SetEnabled(Tour.i > 1)
b.next:SetText(Tour.i == #Tour.cur.steps and "Fertig" or "Weiter")
end
local function show(i)
Tour.i = i
Tour.waitDone = false
Tour.Text()
Tour.Place()
end
-- Schritt i zeigen; ist sein Feld (noch) nicht sichtbar, kurz warten und sonst überspringen
local function try(i, dir, waited)
if not Tour.cur then return end
local steps = Tour.cur.steps
if i < 1 then return end
if i > #steps then Tour.Stop() return end
local s = steps[i]
if not waited and s.prep then FB.Call("Bedienung", s.prep) end
if resolve(s) then show(i) return end
if not waited then
C_Timer.After(0.2, function() try(i, dir, true) end)
return
end
try(i + dir, dir, false)
end
function Tour.Go(dir)
if not Tour.cur then return end
W.CloseMenu()
try(Tour.i + dir, dir, false)
end
function Tour.Start(key)
local t = byKey[key]
if not t then return end
if not ui then buildUI() end
FB:ShowWindow()
Tour.cur, Tour.i = t, 0
for _, d in ipairs(ui.dim) do d:ClearAllPoints() end
ui.bubble:ClearAllPoints()
ui:Show()
Tour.Go(1)
end
function Tour.Stop()
Tour.cur = nil
if ui then ui:Hide() end
end
function Tour.Menu(anchor)
local entries = {}
for _, t in ipairs(TOURS) do
entries[#entries + 1] = { text = "Führung: " .. t.name, onClick = function() Tour.Start(t.key) end }
end
W.Menu(anchor, entries)
end
local function buildHelp(f)
W.Title(f, "Bedienung", 14, -12)
local note = Label(f, "Jede Führung zeigt dir im echten Fenster Schritt für Schritt, wo was ist: alles andere wird abgedunkelt, das Feld leuchtet, daneben steht eine kurze Erklärung. Manche Schritte warten, bis du es selbst ausprobierst. Starten auch über die \"?\"-Knöpfe im Fenster.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", 16, -34)
note:SetPoint("RIGHT", -16, 0)
for i, t in ipairs(TOURS) do
local b = W.Button(f, t.name, 160, 24)
b:SetPoint("TOPLEFT", 16, -76 - (i - 1) * 30)
b:SetScript("OnClick", function() Tour.Start(t.key) end)
local d = Label(f, #t.steps .. " Schritte", "GameFontDisableSmall")
d:SetPoint("LEFT", b, "RIGHT", 10, 0)
end
end
local function selectSub(name)
O.current = name
for n, f in pairs(O.sub) do f:SetShown(n == name) end
for n, b in pairs(navButtons) do
if n == name then b:SetLook({ 1, 0.82, 0, 0.1 }, C.gold) else b:SetLook() end
end
O.Refresh()
end
function O:Select(name) selectSub(name) end
function O.Refresh()
if not O.built then return end
local c = O.current
if c == "Allgemein" then refreshGeneral()
elseif c == "Tags" then refreshTags()
elseif c == "Tooltip" then refreshTooltip()
elseif c == "Geschäfte" then refreshTrades() end
end
local function build(page)
local nav = W.Box(page)
nav:SetPoint("TOPLEFT")
nav:SetPoint("BOTTOMLEFT")
nav:SetWidth(170)
for i, name in ipairs(NAV) do
local b = W.Button(nav, name, 150, 26)
b:SetPoint("TOPLEFT", 10, -10 - (i - 1) * 32)
b:SetScript("OnClick", function() selectSub(name) end)
navButtons[name] = b
end
local box = W.Box(page)
box:SetPoint("TOPLEFT", nav, "TOPRIGHT", 6, 0)
box:SetPoint("BOTTOMRIGHT")
for _, name in ipairs(NAV) do
local f = CreateFrame("Frame", nil, box)
f:SetAllPoints()
f:Hide()
O.sub[name] = f
end
buildGeneral(O.sub["Allgemein"])
buildTags(O.sub["Tags"])
buildTooltip(O.sub["Tooltip"])
buildTrades(O.sub["Geschäfte"])
buildReportPage(O.sub["Fehlerbericht"])
buildHelp(O.sub["Bedienung"])
O.built = true
selectSub(O.current)
end
local lastRefresh = 0
FB.UI:AddPage("Optionen", build, function(force)
if force or GetTime() - lastRefresh > 1 then
lastRefresh = GetTime()
O.Refresh()
end
end)
FB:Listen("LISTS", function() O.Refresh() end)
FB:Listen("DATA", function() if O.current == "Tooltip" then O.Refresh() end end)
