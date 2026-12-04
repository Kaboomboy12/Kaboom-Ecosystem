local FB = ScalableLoot
local W = FB.W
local C = W.C
local H = FB.History
local Label = W.Label
local A = { sel = nil, view = 1, range = 3, filterTag = nil, search = "", editing = false, editID = nil, checked = {} }
FB.AnalyseUI = A
local LIST_W, RIGHT_W = 290, 270
local ROW_H = 42
local RANGES = {
{ label = "Heute", bucket = 1 },
{ label = "3 Tage", hours = 72, bucket = 3 },
{ label = "7 Tage", hours = 168, bucket = 6 },
{ label = "30 Tage", hours = 720, bucket = 24 },
}
local NO_DATA = "Noch keine Daten für diesen Zeitraum.\nKaboom Capital sammelt, solange das Auktionshaus\noffen und das Kaboom-Capital-Fenster vorn ist."
local function rangeSpan(r)
local toHour = FB.HourNow()
local def = RANGES[r]
local bucket = def.bucket or 1
local from
if not def.hours then
from = toHour - date("*t").hour
else
from = toHour - def.hours + 1
end
if bucket > 1 then from = from - (FB.HourOfDay(from) % bucket) end
return from, toHour, bucket
end
local function rangeHours(r)
local from, to = rangeSpan(r)
return to - from + 1
end
local function money(v) return v and FB.MoneyPlain(v) or "-" end
local function num(v) return v and FB.Num(v) or "-" end
local function nowPrice(id)
local last = H:Last(id)
if last then return last.p, last.q end
return nil
end
-- Vorschau: Gegenstände mit gespeicherten Preisen, die nicht auf der Liste stehen (Suche, seit 1.2.0)
A.previews = {}
local function selEntry()
if not A.sel then return nil end
return FB:FindAnalyse(A.sel) or A.previews[A.sel]
end
-- Suche über alle gespeicherten Preise (eigene Scans und Komplettscan, beide AHs), ohne die Liste.
-- Namen werden einmal je Gegenstand gemerkt; höchstens 40 Treffer.
local nameCache = {}
local function knownName(id)
local n = nameCache[id]
if n == nil then
local raw = FB.ItemName(id)
if not raw then return nil end
n = FB.NormName(raw)
nameCache[id] = n
end
return n
end
function A.SearchStored(q, limit)
local out, seen = {}, {}
for _, e in ipairs(FB:Analyse()) do seen[e.itemID] = true end
local R = FB.R
if not R then return out end
for _, store in ipairs({ R.hist or {}, R.histNeutral or {}, R.full or {}, R.fullNeutral or {} }) do
for id in pairs(store) do
if type(id) == "number" and not seen[id] then
seen[id] = true
local n = knownName(id)
if n and n:find(q, 1, true) then
out[#out + 1] = id
if #out >= (limit or 40) then return out end
end
end
end
end
return out
end
function A.AddPreview(itemID)
local e, err = FB:AddAnalyse(itemID, FB.ItemName(itemID))
if not e then FB.Print(err or "Konnte den Gegenstand nicht hinzufügen.") return end
A.previews[itemID] = nil
if FB.QueueFavorite then FB:QueueFavorite(itemID) end
FB.Print("%s zur Liste hinzugefügt (Ohne Tag).", FB.ItemName(itemID) or ("item:" .. itemID))
A.Select(itemID)
end
function A.ItemMenu(anchor, itemID)
GameTooltip:Hide()
local open = FB.Scan and FB.Scan.ahOpen
local entries = {}
if not FB:FindAnalyse(itemID) then
entries[#entries + 1] = { text = "Zur Liste hinzufügen und öffnen", onClick = function()
A.AddPreview(itemID)
end }
end
entries[#entries + 1] = { text = open and "Im AH kaufen" or "Im AH kaufen (AH ist zu)", disabled = not open, onClick = function() FB:BuyInAH(itemID) end }
entries[#entries + 1] = { text = "Preiswarnung festlegen", onClick = function()
if not FB:FindAnalyse(itemID) then
FB:AddAnalyse(itemID, FB.ItemName(itemID))
A.previews[itemID] = nil
if FB.QueueFavorite then FB:QueueFavorite(itemID) end
end
if A.OpenEditor then A.OpenEditor(itemID) end
end }
if FB:FindAnalyse(itemID) then
entries[#entries + 1] = { text = "|cffff6060Von der Liste entfernen|r", onClick = function()
FB:RemoveAnalyse(itemID)
if A.sel == itemID then A.sel = nil end
FB.Print("%s von der Liste entfernt.", FB.ItemName(itemID) or ("item:" .. itemID))
A.dirtyList, A.dirtyDetail = true, true
end }
end
W.Menu(anchor, entries, true)
end
local function hourLabel(hourIdx)
return FB.DAYS[FB.Weekday(hourIdx)] .. " " .. date("%d.%m. %H:00", hourIdx * 3600)
end
local listFrame, chipsFrame, chips, listHead, list
local center, headIcon, headName, headTags, tagBtn, valBig, valSub, segView, segRange
local chartMain, chartIO, infoPrice, infoStock, emptyCenter, editBtn, removeBtn
local rightPrice, rightStock
local ip = {}
local is = {}
local rp = {}
local rs = {}
local ed = {}
local function markDirty() A.dirtyList, A.dirtyDetail = true, true end
local function filtered()
local out = {}
local q = FB.NormName(A.search or "")
for _, e in ipairs(FB:Analyse()) do
local ok = true
if A.filterTag == "archive" then
if not e.archived then ok = false end
elseif e.archived then
ok = false
elseif A.filterTag == "untagged" then
if e.tags and next(e.tags) then ok = false end
elseif A.filterTag and not (e.tags and e.tags[A.filterTag]) then
ok = false
end
if ok and q ~= "" then
local n = FB.NormName(e.name or FB.ItemName(e.itemID) or "")
if not n:find(q, 1, true) then ok = false end
end
if ok then out[#out + 1] = e end
end
return out
end
function A.CheckedIDs()
local ids = {}
for _, e in ipairs(filtered()) do
if A.checked[e.itemID] then ids[#ids + 1] = e.itemID end
end
return ids
end
function A.CheckChanged()
local n = #A.CheckedIDs()
if A.bulk then
A.bulk:SetShown(n > 0)
if list then list:SetPoint("BOTTOMRIGHT", -4, n > 0 and 38 or 8) end
for _, b in ipairs(A.bottomBtns or {}) do b:SetShown(n == 0) end
A.bulkTag:SetText("Tag setzen (" .. n .. ")")
end
A.dirtyList = true
end
function A.SetSelectMode(on)
A.selectMode = on and true or false
if not on then wipe(A.checked) A.lastCheck = nil end
if A.allCheck then A.allCheck:SetShown(A.selectMode) end
if A.selBtn then
A.selBtn:SetText(A.selectMode and "Fertig" or "Auswählen")
if A.selectMode then A.selBtn:SetLook({ 1, 0.82, 0, 0.14 }, C.gold) else A.selBtn:SetLook() end
end
A.CheckChanged()
end
function A.ClearChecks()
wipe(A.checked)
A.lastCheck = nil
W.CloseMenu()
A.CheckChanged()
end
function A.ToggleCheck(id, index, on)
if IsShiftKeyDown() and A.lastCheck and list and list.data and A.lastData == list.data then
local a, b = math.min(A.lastCheck, index), math.max(A.lastCheck, index)
for i = a, b do
local e = list.data[i]
if e and not e.head then A.checked[e.itemID] = on or nil end
end
else
A.checked[id] = on or nil
end
A.lastCheck = index
A.lastData = list and list.data
A.CheckChanged()
end
function A.BulkTagMenu(anchor)
local ids = A.CheckedIDs()
if #ids == 0 then A.ClearChecks() return end
W.Menu(anchor, function()
local entries = {}
for _, t in ipairs(FB:Tags()) do
local all = #ids > 0
for _, id in ipairs(ids) do
local e = FB:FindAnalyse(id)
if not (e and e.tags and e.tags[t.id]) then all = false break end
end
entries[#entries + 1] = {
text = (all and "Entfernen: " or "Setzen: ") .. t.name, checked = all, color = t.color,
onClick = function()
for _, id in ipairs(ids) do
local e = FB:FindAnalyse(id)
if e then
e.tags = e.tags or {}
e.tags[t.id] = (not all) or nil
end
end
FB.Print("Tag \"%s\" bei %d Gegenständen %s.", t.name, #ids, all and "entfernt" or "gesetzt")
A.ClearChecks()
FB:Fire("LISTS")
end,
}
end
if #entries == 0 then
entries[1] = { text = "Noch keine Tags: Optionen > Tags", onClick = function()
FB.UI:ShowPage("Optionen")
if FB.OptionsUI then FB.OptionsUI:Select("Tags") end
end }
end
return entries
end)
end
local ITEM_H = 26
function A.ShortPrice(v)
if not v or v <= 0 then return "-" end
if v >= 10000 then
local g, s = FB.SplitMoney(v)
if g >= 1000 then return FB.Num(g) .. "g" end
return g .. "g " .. s .. "s"
end
return FB.MoneyPlain(v)
end
function A.ShortPct(p)
if not p then return "" end
if math.abs(p) >= 10 then
return (p > 0 and "+" or "-") .. string.format("%.0f", math.abs(p)) .. " %"
end
return FB.Pct(p)
end
function A.GroupSort(key)
local gs = FB.opt and FB.opt.groupSort
return gs and gs[key]
end
function A.CycleGroupSort(key)
FB.opt.groupSort = FB.opt.groupSort or {}
local cur = FB.opt.groupSort[key]
FB.opt.groupSort[key] = (cur == nil and "desc") or (cur == "desc" and "asc") or nil
A.dirtyList = true
end
-- Veränderung im Zeitraum: erster gegen letzten Messwert. Gibt es im Zeitraum nur einen Messzeitpunkt,
-- dient der Tageswert vom Beginn des Zeitraums (eigene Daten, Komplettscan oder Auctionator) als Vergleich.
function A.ChangeFor(id, hours, view)
local st = H:Stats(id, hours)
if view == 2 then
if st.firstQ and st.lastQ and st.firstQ > 0 and st.firstQAt ~= st.lastQAt then return (st.lastQ - st.firstQ) / st.firstQ * 100 end
return nil
end
if st.firstP and st.lastP and st.firstP > 0 and st.firstAt ~= st.lastAt then
return (st.lastP - st.firstP) / st.firstP * 100
end
local now = H:Price(id)
if not now then return nil end
local days = math.max(2, math.ceil(hours / 24) + 1)
local vals = H:Daily(id, days)
local ref
for d = 1, days - 1 do if vals[d] then ref = vals[d] break end end
if ref and ref > 0 then return (now - ref) / ref * 100 end
return nil
end
function A.SortItems(items, key)
local dir = A.GroupSort(key)
if not dir then return items end
local out, val = {}, {}
for i, e in ipairs(items) do
out[i] = e
local v = A.ChangeFor(e.itemID, A.ListHours(), A.view)
val[e] = v
end
table.sort(out, function(a, b)
local x, y = val[a], val[b]
if x == nil and y == nil then return (a.name or "") < (b.name or "") end
if x == nil then return false end
if y == nil then return true end
if x == y then return (a.name or "") < (b.name or "") end
if dir == "desc" then return x > y end
return x < y
end)
return out
end
local LIST_RANGES = {
{ label = "1 Std", hours = 2 },
{ label = "24 Std", hours = 25 },
{ label = "7 Tage", hours = 168 },
{ label = "30 Tage", hours = 720 },
}
-- Preiswarnung: Gegenstände der Liste mit Wunschpreis, deren aktueller Preis (höchstens 12 Std. alt) ihn erreicht.
function A.Alerts()
local out, hit = {}, 0
local old = time() - 12 * 3600
for _, e in ipairs(FB:Analyse()) do
if not e.archived and (e.wish or 0) > 0 then
local p, t, q = H:Price(e.itemID)
local fresh = p and t and t >= old
local reached = fresh and p <= e.wish
if reached then hit = hit + 1 end
out[#out + 1] = { itemID = e.itemID, p = p, t = t, q = q, wish = e.wish, fresh = fresh, reached = reached,
pct = p and (p - e.wish) / e.wish * 100 or nil }
end
end
table.sort(out, function(a, b)
if a.reached ~= b.reached then return a.reached and true or false end
local x, y = a.pct or math.huge, b.pct or math.huge
if x == y then return a.itemID < b.itemID end
return x < y
end)
return out, hit
end
local function treeData()
local q = FB.NormName(A.search or "")
local searching = q ~= ""
local function match(e)
if not searching then return true end
local n = FB.NormName(e.name or FB.ItemName(e.itemID) or "")
return n:find(q, 1, true) ~= nil
end
local groups = {}
local allItems, untagged, archived = {}, {}, {}
local byTag = {}
for _, t in ipairs(FB:Tags()) do byTag[t.id] = {} end
for _, e in ipairs(FB:Analyse()) do
if match(e) then
if e.archived then
archived[#archived + 1] = e
else
allItems[#allItems + 1] = e
local any = false
for tid in pairs(e.tags or {}) do
if byTag[tid] then byTag[tid][#byTag[tid] + 1] = e any = true end
end
if not any then untagged[#untagged + 1] = e end
end
end
end
groups[#groups + 1] = { key = "all", name = "Alle", items = allItems }
for _, t in ipairs(FB:Tags()) do
groups[#groups + 1] = { key = t.id, name = t.name, color = t.color, tag = t, items = byTag[t.id] }
end
groups[#groups + 1] = { key = "untagged", name = "Ohne Tag", items = untagged }
if #archived > 0 then groups[#groups + 1] = { key = "archive", name = "Archiv", items = archived, dim = true } end
local out = { { head = true, pf = true, key = "pf", name = "Portfolio" } }
for _, g in ipairs(groups) do
if not searching or #g.items > 0 then
local open = A.open[g.key] or (searching and g.key ~= "all")
out[#out + 1] = { head = true, key = g.key, name = g.name, tag = g.tag, n = #g.items, open = open, dim = g.dim }
if open then
for _, e in ipairs(A.SortItems(g.items, g.key)) do out[#out + 1] = e end
end
end
end
-- Suche auch außerhalb der Liste: gespeicherte Preise aus beiden AHs
if searching and #q >= 2 then
local more = A.SearchStored(q, 40)
A.previews = {}
if #more > 0 then
local open = A.open.more ~= false
out[#out + 1] = { head = true, key = "more", name = "Nicht auf deiner Liste", n = #more, open = open, dim = true }
if open then
local rows = {}
for _, id in ipairs(more) do
local pe = { itemID = id, name = FB.ItemName(id), tags = {}, preview = true }
H.useFull[id] = true
A.previews[id] = pe
rows[#rows + 1] = pe
end
table.sort(rows, function(a, b) return (a.name or "") < (b.name or "") end)
for _, pe in ipairs(rows) do out[#out + 1] = pe end
end
end
else
for id in pairs(A.previews) do if id ~= A.sel then A.previews[id] = nil end end
end
if not searching and FB.opt.deals ~= false then
local deals, dst = H:Deals(25, FB.opt.dealRange, FB.opt.dealScope)
out[#out + 1] = { head = true, deals = true, section = 11, key = "deals", name = "Kaufgelegenheiten", n = #deals, open = not A.dealsClosed }
if not A.dealsClosed then
local maxOff = math.max(0, #deals - 5)
A.dealOffset = math.max(0, math.min(A.dealOffset or 0, maxOff))
A.dealMax = maxOff
for i = A.dealOffset + 1, math.min(#deals, A.dealOffset + 5) do
local d = deals[i]
out[#out + 1] = { deal = d, itemID = d.itemID, rank = i }
end
if #deals > 5 then
out[#out + 1] = { dealEmpty = true, dealScroll = true, text = string.format("%d–%d von %d · Mausrad hier zum Blättern", A.dealOffset + 1, math.min(#deals, A.dealOffset + 5), #deals) }
end
if #deals == 0 then
dst = dst or { cand = 0, fresh = 0, hist = 0 }
local lines
if dst.fresh == 0 then
lines = { "Keine frischen Preise (höchstens 6 Std. alt).", "Öffne das AH und drücke „Alles scannen“." }
elseif dst.hist == 0 then
lines = { "Noch zu wenig Verlauf für den Vergleich.", FB.opt.dealRange == "24h" and "Füllt sich ab morgen mit dem Komplettscan." or "Füllt sich nach ein paar Tagen Komplettscan." }
else
lines = { "Nichts mindestens 10 % unter Schnitt.", FB.Num(dst.hist) .. " von " .. FB.Num(dst.fresh) .. " mit frischem Preis geprüft." }
end
for _, l in ipairs(lines) do out[#out + 1] = { dealEmpty = true, text = l } end
end
end
end
-- Verkaufsgelegenheiten: Preis deutlich über dem Schnitt, eigener Bestand zuerst (seit 1.4.0)
if not searching and FB.opt.deals ~= false then
local sells, sst = H:Deals(25, FB.opt.dealRange, FB.opt.dealScope, "up")
out[#out + 1] = { head = true, sells = true, section = 7, key = "sells", name = "Verkaufsgelegenheiten", n = #sells, open = not A.sellsClosed }
if not A.sellsClosed then
local maxOff = math.max(0, #sells - 5)
A.sellOffset = math.max(0, math.min(A.sellOffset or 0, maxOff))
A.sellMax = maxOff
for i = A.sellOffset + 1, math.min(#sells, A.sellOffset + 5) do
local d = sells[i]
out[#out + 1] = { deal = d, sell = true, itemID = d.itemID, rank = i }
end
if #sells > 5 then
out[#out + 1] = { dealEmpty = true, dealScroll = true, sell = true, text = string.format("%d–%d von %d · Mausrad hier zum Blättern", A.sellOffset + 1, math.min(#sells, A.sellOffset + 5), #sells) }
end
if #sells == 0 then
sst = sst or { fresh = 0, hist = 0 }
local lines
if sst.fresh == 0 then
lines = { "Keine frischen Preise (höchstens 6 Std. alt).", "Öffne das AH und drücke „Alles scannen“." }
elseif sst.hist == 0 then
lines = { "Noch zu wenig Verlauf für den Vergleich." }
else
lines = { "Nichts mindestens 15 % über Schnitt.", FB.Num(sst.hist) .. " von " .. FB.Num(sst.fresh) .. " mit frischem Preis geprüft." }
end
for _, l in ipairs(lines) do out[#out + 1] = { dealEmpty = true, sell = true, text = l } end
end
end
end
if not searching then
local alerts, hit = A.Alerts()
out[#out + 1] = { head = true, alerts = true, section = 7, key = "alerts", name = "Preiswarnung", n = hit, total = #alerts, open = not A.alertsClosed }
if not A.alertsClosed then
for _, al in ipairs(alerts) do out[#out + 1] = { alert = al, itemID = al.itemID } end
if #alerts == 0 then
out[#out + 1] = { dealEmpty = true, text = "Noch keine Preiswarnung gesetzt." }
out[#out + 1] = { dealEmpty = true, text = "Glocke am Gegenstand oder Rechtsklick > Preiswarnung." }
end
end
end
return out
end
A.open = A.open or {}
local function makeRow(parent)
local r = CreateFrame("Button", nil, parent)
r.bg = W.Fill(r, C.rowAlt)
local hl = r:CreateTexture(nil, "HIGHLIGHT")
hl:SetAllPoints()
hl:SetColorTexture(1, 1, 1, 0.06)
r.headEdge = CreateFrame("Frame", nil, r)
r.headEdge:SetAllPoints()
W.Edge(r.headEdge, C.boxEdge)
r.arrow = Label(r, "", "GameFontNormal")
r.arrow:SetPoint("LEFT", 8, 0)
r.arrow:SetWidth(12)
r.headText = Label(r, "", "GameFontNormal")
r.headText:SetPoint("LEFT", r.arrow, "RIGHT", 4, 0)
r.headText:SetPoint("RIGHT", -62, 0)
r.headText:SetWordWrap(false)
r.headCount = Label(r, "", "GameFontDisableSmall", "RIGHT")
r.headCount:SetPoint("RIGHT", -8, 0)
r.sort = CreateFrame("Button", nil, r)
r.sort:SetSize(16, 18)
r.sort:SetPoint("RIGHT", r.headCount, "LEFT", -6, 0)
r.sort.up = r.sort:CreateTexture(nil, "ARTWORK")
r.sort.up:SetTexture("Interface\\Buttons\\UI-SortArrow")
r.sort.up:SetTexCoord(0, 0.5625, 1, 0)
r.sort.up:SetSize(9, 7)
r.sort.up:SetPoint("TOP", 0, -1)
r.sort.down = r.sort:CreateTexture(nil, "ARTWORK")
r.sort.down:SetTexture("Interface\\Buttons\\UI-SortArrow")
r.sort.down:SetTexCoord(0, 0.5625, 0, 1)
r.sort.down:SetSize(9, 7)
r.sort.down:SetPoint("BOTTOM", 0, 1)
local shl = r.sort:CreateTexture(nil, "HIGHLIGHT")
shl:SetAllPoints()
shl:SetColorTexture(1, 1, 1, 0.12)
r.sort:SetScript("OnClick", function()
if r.item and r.item.head and not r.item.pf then A.CycleGroupSort(r.item.key) end
end)
r.sort:SetScript("OnEnter", function(self)
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Nach Veränderung sortieren")
local d = r.item and A.GroupSort(r.item.key)
local now = d == "desc" and "größte Steigerung zuerst" or d == "asc" and "größter Fall zuerst" or "Reihenfolge der Liste"
GameTooltip:AddLine("Jetzt: " .. now, 1, 1, 1)
GameTooltip:AddLine("Klicken wechselt: größte Steigerung, größter Fall, Liste.", 0.8, 0.8, 0.8, true)
GameTooltip:Show()
end)
r.sort:SetScript("OnLeave", function() GameTooltip:Hide() end)
r.note = Label(r, "", "GameFontDisableSmall")
r.note:SetPoint("LEFT", 12, 0)
r.note:SetPoint("RIGHT", -6, 0)
r.note:SetWordWrap(false)
r.note:Hide()
r.range = CreateFrame("Button", nil, r)
r.range:SetSize(56, 18)
r.range:SetPoint("RIGHT", -6, 0)
r.range.text = Label(r.range, "", "GameFontNormalSmall", "RIGHT")
r.range.text:SetPoint("RIGHT", -2, 0)
local rhl = r.range:CreateTexture(nil, "HIGHLIGHT")
rhl:SetAllPoints()
rhl:SetColorTexture(1, 1, 1, 0.12)
r.range:SetScript("OnClick", function()
FB.opt.dealRange = FB.opt.dealRange == "24h" and "7d" or "24h"
A.dirtyList = true
end)
r.range:SetScript("OnEnter", function(self)
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Vergleich umschalten")
GameTooltip:AddLine("Klicken wechselt zwischen 24 Std und 7 Tagen. Verglichen wird der Preis jetzt mit dem Schnitt im gewählten Zeitraum.", 1, 1, 1, true)
GameTooltip:Show()
end)
r.range:SetScript("OnLeave", function() GameTooltip:Hide() end)
r.range:Hide()
r.scope = CreateFrame("Button", nil, r)
r.scope:SetSize(42, 18)
r.scope:SetPoint("RIGHT", r.range, "LEFT", -2, 0)
r.scope.text = Label(r.scope, "", "GameFontNormalSmall", "RIGHT")
r.scope.text:SetPoint("RIGHT", -2, 0)
local shl2 = r.scope:CreateTexture(nil, "HIGHLIGHT")
shl2:SetAllPoints()
shl2:SetColorTexture(1, 1, 1, 0.12)
r.scope:SetScript("OnClick", function()
FB.opt.dealScope = FB.opt.dealScope == "all" and "list" or "all"
A.dirtyList = true
end)
r.scope:SetScript("OnEnter", function(self)
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Liste oder alle Gegenstände")
GameTooltip:AddLine("Liste: nur deine Gegenstände, ab 10 % unter Schnitt.", 1, 1, 1, true)
GameTooltip:AddLine("Alle: zusätzlich alles aus dem Komplettscan, aber nur wertvolle Sachen (Schnitt mindestens 10 Gold, nicht grau) mit mindestens 30 % Preissturz. Bei Ausrüstung unterscheidet der Preis keine Gegenstandsstufen, also vor dem Kauf genau ansehen.", 0.8, 0.8, 0.8, true)
GameTooltip:Show()
end)
r.scope:SetScript("OnLeave", function() GameTooltip:Hide() end)
r.scope:Hide()
r.check = W.Check(r, "")
r.check:SetPoint("LEFT", 14, 0)
r.check:SetHitRectInsets(-3, -3, -4, -4)
r.check:SetScript("OnClick", function(self)
if r.item and not r.item.head then A.ToggleCheck(r.item.itemID, r.index, self:GetChecked()) end
end)
r.icon = r:CreateTexture(nil, "ARTWORK")
r.icon:SetSize(20, 20)
r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
r.name = Label(r, "", "GameFontHighlightSmall")
r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
r.name:SetPoint("RIGHT", -120, 0)
r.name:SetWordWrap(false)
r.value = Label(r, "", "GameFontHighlightSmall", "RIGHT")
r.value:SetPoint("RIGHT", -54, 0)
r.value:SetWidth(64)
r.value:SetWordWrap(false)
r.change = Label(r, "", "GameFontHighlightSmall", "RIGHT")
r.change:SetPoint("RIGHT", -4, 0)
r.change:SetWidth(50)
r.change:SetWordWrap(false)
r.extra = Label(r, "", "GameFontHighlightSmall", "RIGHT")
r.extra:SetPoint("RIGHT", -118, 0)
r.extra:SetWidth(56)
r.extra:SetWordWrap(false)
r.extra:Hide()
r:EnableMouseWheel(true)
r:SetScript("OnMouseWheel", function(self, delta)
local it = self.item
if it and (it.deal or it.dealScroll) and it.sell then
if (A.sellMax or 0) > 0 then
A.sellOffset = math.max(0, math.min(A.sellMax, (A.sellOffset or 0) - delta))
A.dirtyList = true
end
return
end
if it and (it.deal or it.dealScroll) and (A.dealMax or 0) > 0 then
A.dealOffset = math.max(0, math.min(A.dealMax, (A.dealOffset or 0) - delta))
A.dirtyList = true
return
end
local p = self:GetParent()
if p and p.ScrollBy then p:ScrollBy(-delta * 2) end
end)
r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
r:SetScript("OnClick", function(self, button)
local it = self.item
if not it then return end
if button == "LeftButton" and it.itemID and not it.head and FB:ShiftItem(it.itemID) then return end
if it.pf then
A.ShowPortfolio()
return
end
if it.spacer or it.dealEmpty then return end
if it.deals then
A.dealsClosed = not A.dealsClosed or nil
A.dirtyList = true
return
end
if it.sells then
A.sellsClosed = not A.sellsClosed or nil
A.dirtyList = true
return
end
if it.alerts then
A.alertsClosed = not A.alertsClosed or nil
A.dirtyList = true
return
end
if it.alert then
if button == "RightButton" then A.ItemMenu(self, it.itemID) return end
A.Select(it.itemID)
return
end
if it.deal then
if button == "RightButton" then A.ItemMenu(self, it.itemID) return end
-- nicht auf der Liste: nichts still hinzufügen, sondern das Menü zeigen
if not FB:FindAnalyse(it.itemID) then A.ItemMenu(self, it.itemID) return end
A.Select(it.itemID)
return
end
if it.head and it.key == "more" then
A.open.more = (A.open.more == false) and nil or false
A.dirtyList = true
return
end
if it.head then
A.open[it.key] = not A.open[it.key] or nil
if A.search ~= "" and not A.open[it.key] then A.open[it.key] = nil end
A.dirtyList = true
return
end
A.sel = it.itemID
A.pf = false
A.editing, A.editID = false, nil
A.dirtyList, A.dirtyDetail = true, true
if button == "RightButton" then A.ItemMenu(self, it.itemID) end
end)
r:SetScript("OnEnter", function(self)
if not self.item then return end
if self.item.pf then
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Portfolio")
GameTooltip:AddLine("Gesamtwert deiner Bestände (Taschen, Bank, eigene Auktionen) aller Charaktere.", 1, 1, 1, true)
GameTooltip:Show()
return
end
if self.item.spacer then return end
if self.item.alerts then
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Preiswarnung")
GameTooltip:AddLine("Alle Gegenstände mit Preiswarnung: Spalten Preiswarnung, aktueller Preis und Abstand. Erreichte Warnungen (Preis höchstens 12 Std. alt und auf oder unter der Warnung) stehen oben, hell hinterlegt und grün. Festlegen: Glocke am Gegenstand oder Rechtsklick > Preiswarnung festlegen. Es wird nichts gekauft und nichts verschickt.", 1, 1, 1, true)
GameTooltip:Show()
return
end
if self.item.sells or (self.item.dealEmpty and self.item.sell) then
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Verkaufsgelegenheiten")
GameTooltip:AddLine("Gegenstände, deren Preis jetzt ungewöhnlich hoch über dem Schnitt der letzten 24 Std oder 7 Tage liegt (rechts umschaltbar). Was du besitzt (Taschen, Bank, Post aller Charaktere), steht oben, mit dem möglichen Erlös nach 5 % AH-Gebühr. „Liste“ prüft deine Gegenstände und deinen Bestand, „Alle“ zusätzlich wertvolle Gegenstände aus dem Komplettscan. Es wird nichts verkauft.", 1, 1, 1, true)
GameTooltip:AddLine("Bedingungen: Preis höchstens 6 Std. alt, mindestens 5 im Angebot, mindestens 10 Silber, mindestens 15 % über Schnitt (bei „Alle“ 30 %). Ein hoher Preis bei wenig Angebot kann schnell wieder fallen.", 0.8, 0.8, 0.8, true)
GameTooltip:Show()
return
end
if self.item.deals or self.item.dealEmpty then
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Kaufgelegenheiten")
GameTooltip:AddLine("Bis zu 25 Gegenstände, deren Preis jetzt am stärksten unter dem Schnitt der letzten 24 Std oder 7 Tage liegt (rechts umschaltbar). 5 sind sichtbar, mit dem Mausrad über den Einträgen blätterst du weiter. „Liste“ prüft deine Gegenstände, „Alle“ zusätzlich wertvolle Gegenstände aus dem Komplettscan. Grundlage sind deine eigenen Scans (Liste und Komplettscan). Fehlt eigener Verlauf, nimmt es am Fraktions-AH den Verlauf aus Auctionator (nur lesen).", 1, 1, 1, true)
GameTooltip:AddLine("Bedingungen: Preis höchstens 6 Std. alt, mindestens 5 im Angebot und im Schnitt 10, mindestens 10 Silber, mindestens 10 % unter Schnitt. Verlauf: bei 7 Tagen mindestens 4 Tage, bei 24 Std mindestens 2 Stunden aus der Liste, ein Komplettscan von gestern oder ein Auctionator-Tag von gestern.", 0.8, 0.8, 0.8, true)
GameTooltip:Show()
return
end
if self.item.head then return end
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:SetItemByID(self.item.itemID)
local al = self.item.alert
if al then
GameTooltip:AddLine(" ")
GameTooltip:AddDoubleLine("Jetzt", al.p and FB.MoneyPlain(al.p) or "-", 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine("Preiswarnung bei", FB.MoneyPlain(al.wish), 1, 0.82, 0, 1, 1, 1)
if al.pct then GameTooltip:AddDoubleLine("Abstand", (al.pct > 0 and "+" or "") .. string.format("%.1f", al.pct):gsub("%.", ",") .. " %", 1, 0.82, 0, 1, 1, 1) end
if al.reached then GameTooltip:AddLine("Preiswarnung erreicht!", 0.25, 1, 0.25) elseif not al.fresh then GameTooltip:AddLine("Kein aktueller Preis (älter als 12 Std.).", 0.6, 0.6, 0.6) end
GameTooltip:AddDoubleLine("Im Angebot", FB.Num(al.q or 0) .. " St.", 1, 0.82, 0, 1, 1, 1)
if al.t then GameTooltip:AddDoubleLine("Stand", FB.Ago(time() - al.t), 1, 0.82, 0, 1, 1, 1) end
GameTooltip:AddLine("Klick: öffnen · Rechtsklick: Im AH kaufen oder Warnung ändern", 0.6, 0.6, 0.6, true)
end
local d = self.item.deal
if d then
GameTooltip:AddLine(" ")
GameTooltip:AddDoubleLine("Jetzt", FB.MoneyPlain(d.p), 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine((FB.opt.dealRange == "24h" and "Schnitt 24 Std" or ("Schnitt " .. d.days .. " Tage")) .. (d.src == "auc" and " (Auctionator)" or ""), FB.MoneyPlain(d.ref), 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine("Im Angebot", FB.Num(d.q or 0) .. " St.", 1, 0.82, 0, 1, 1, 1)
if d.sell then
GameTooltip:AddDoubleLine("Über Schnitt", "+" .. A.ShortPct(d.drop):gsub("^%+", ""), 1, 0.82, 0, 0.25, 1, 0.25)
if d.own then
GameTooltip:AddDoubleLine("Dein Bestand", FB.Num(d.own) .. " St.", 1, 0.82, 0, 1, 1, 1)
GameTooltip:AddDoubleLine("Erlös nach 5 % Gebühr", FB.MoneyPlain(d.proceeds), 1, 0.82, 0, 1, 1, 1)
else
GameTooltip:AddLine("Nicht in deinem Bestand.", 0.6, 0.6, 0.6)
end
end
GameTooltip:AddLine(FB:FindAnalyse(d.itemID) and "Klick: öffnen · Rechtsklick: Menü" or "Nicht auf deiner Liste. Klick: Menü (zur Liste hinzufügen, Im AH kaufen)", 0.6, 0.6, 0.6, true)
end
GameTooltip:Show()
end)
r:SetScript("OnLeave", function() GameTooltip:Hide() end)
return r
end
local function inset(r, top)
r.bg:ClearAllPoints()
r.bg:SetPoint("TOPLEFT", 0, -top)
r.bg:SetPoint("BOTTOMRIGHT", 0, 0)
r.headEdge:ClearAllPoints()
r.headEdge:SetPoint("TOPLEFT", 0, -top)
r.headEdge:SetPoint("BOTTOMRIGHT", 0, 0)
end
local function fillRow(r, e)
local top = e.section or 0
inset(r, top)
r.arrow:SetPoint("LEFT", 8, -top / 2)
r.headCount:SetPoint("RIGHT", -8, -top / 2)
r.range:SetPoint("RIGHT", -6, -top / 2)
r.extra:Hide()
r.name:SetPoint("RIGHT", -120, 0)
if e.spacer or e.dealEmpty then
r.headEdge:Hide() r.arrow:Hide() r.headCount:Hide() r.sort:Hide() r.range:Hide() r.scope:Hide()
r.icon:Hide() r.name:Hide() r.value:Hide() r.change:Hide() r.check:Hide()
r.bg:SetColorTexture(0, 0, 0, 0)
r.headText:Hide()
r.note:SetShown(e.dealEmpty and true or false)
r.note:SetText(e.text or "")
return
end
r.note:Hide()
local head = e.head and true or false
r.headEdge:SetShown(head)
r.arrow:SetShown(head)
r.headText:SetShown(head)
r.headCount:SetShown(head)
r.sort:SetShown(head and not e.pf)
r.range:Hide()
r.scope:Hide()
r.icon:SetShown(not head)
r.name:SetShown(not head)
r.value:SetShown(not head)
r.change:SetShown(not head)
r.check:SetShown(not head and A.selectMode)
if head and e.pf then
local on = A.PortfolioOn and A.PortfolioOn()
r.bg:SetColorTexture(unpack(on and C.rowSel or C.head))
r.arrow:SetText("")
r.headText:SetText("|cffffd100Portfolio|r")
local P = FB.PortfolioUI
r.headCount:SetText(P and P.lastTotal and (FB.Num(P.lastTotal / 10000) .. "g") or "")
return
end
if head then
r.headText:SetPoint("RIGHT", r, "RIGHT", -62, 0)
if e.deals or e.sells then r.headText:SetPoint("RIGHT", r.scope, "LEFT", -4, 0) end
r.bg:SetColorTexture(unpack(C.head))
r.arrow:SetText(e.open and "-" or "+")
local name = e.name
if e.tag then name = FB.TagColorCode(e.tag) .. e.name .. "|r"
elseif e.dim then name = "|cff9d9d9d" .. e.name .. "|r" end
r.headText:SetText(name)
r.headCount:SetText(e.n)
if e.alerts then
r.bg:SetColorTexture(0.30, 0.20, 0.07, 0.95)
r.headText:SetText("|cffffb347Preiswarnung|r")
r.headCount:SetText((e.n > 0 and ("|cff40ff40" .. e.n .. "|r") or "0") .. "|cff9d9d9d / " .. (e.total or 0) .. "|r")
r.sort:Hide()
return
end
if e.sells then
r.bg:SetColorTexture(0.12, 0.26, 0.12, 0.95)
r.headText:SetText("|cff8fe08fVerkaufsgelegenheiten|r")
r.headCount:SetText("")
r.sort:Hide()
r.range:Show()
r.range.text:SetText(FB.opt.dealRange == "24h" and "24 Std" or "7 Tage")
r.scope:Show()
r.scope.text:SetText(FB.opt.dealScope == "all" and "|cffff9933Alle|r" or "Liste")
return
end
if e.deals then
r.bg:SetColorTexture(0.10, 0.22, 0.30, 0.95)
r.headText:SetText("|cff7fd4ffKaufgelegenheiten|r")
r.headCount:SetText("")
r.sort:Hide()
r.range:Show()
r.range.text:SetText(FB.opt.dealRange == "24h" and "24 Std" or "7 Tage")
r.scope:Show()
r.scope.text:SetText(FB.opt.dealScope == "all" and "|cffff9933Alle|r" or "Liste")
return
end
local d = A.GroupSort(e.key)
r.sort.up:SetShown(d ~= "desc")
r.sort.down:SetShown(d ~= "asc")
local a = d and 1 or 0.45
r.sort.up:SetAlpha(a)
r.sort.down:SetAlpha(a)
if d == "desc" then r.sort.down:SetPoint("BOTTOM", 0, 5)
elseif d == "asc" then r.sort.up:SetPoint("TOP", 0, -5)
else
r.sort.up:SetPoint("TOP", 0, -1)
r.sort.down:SetPoint("BOTTOM", 0, 1)
end
return
end
local id = e.itemID
if not e.name or e.name:find("^item:") then e.name = FB.ItemName(id) or e.name end
r.icon:ClearAllPoints()
if A.selectMode then
r.icon:SetPoint("LEFT", r.check, "RIGHT", 6, 0)
else
r.icon:SetPoint("LEFT", 18, 0)
end
r.icon:SetTexture(FB.ItemIcon(id) or W.QUESTION)
r.name:SetText(e.name or ("item:" .. id))
r.bg:SetColorTexture(unpack((A.sel == id and not (A.PortfolioOn and A.PortfolioOn())) and C.rowSel or C.rowAlt))
r.check:SetChecked(A.checked[id] and true or false)
if e.alert then
local al = e.alert
r.check:Hide()
r.bg:SetColorTexture(unpack(al.reached and C.rowSel or C.rowAlt))
r.name:SetPoint("RIGHT", -176, 0)
r.extra:Show()
r.extra:SetText("|cffffd100" .. A.ShortPrice(al.wish) .. "|r")
r.value:SetText(al.p and ((al.fresh and "" or "|cff9d9d9d") .. A.ShortPrice(al.p) .. (al.fresh and "" or "|r")) or "-")
if al.pct then
r.change:SetText((al.reached and "|cff40ff40" or "|cff9d9d9d") .. (al.pct > 0 and "+" or "") .. A.ShortPct(al.pct):gsub("^%+", "") .. "|r")
else
r.change:SetText("")
end
return
end
if e.deal then
r.check:Hide()
r.bg:SetColorTexture(unpack(C.rowAlt))
r.value:SetText(A.ShortPrice(e.deal.p))
if e.sell then
r.change:SetText("|cff40ff40+" .. A.ShortPct(e.deal.drop):gsub("^%+", "") .. "|r")
if e.deal.own then
r.name:SetPoint("RIGHT", -176, 0)
r.extra:Show()
r.extra:SetText("|cffffd100" .. A.ShortPrice(e.deal.proceeds) .. "|r")
end
else
r.change:SetText("|cffff6060" .. A.ShortPct(e.deal.drop) .. "|r")
end
local qual = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
local qc = qual and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[qual]
local nm = e.name or FB.ItemName(id) or ("item:" .. id)
if qc and qc.hex then nm = qc.hex .. nm .. "|r" end
r.name:SetText((e.deal.extra and "|cff9d9d9d+|r " or "") .. nm)
return
end
local price, qty = nowPrice(id)
if A.view == 2 then
r.value:SetText(qty and FB.Num(qty) or "-")
else
r.value:SetText(A.ShortPrice(price))
end
local p = A.ChangeFor(id, A.ListHours(), A.view)
if p then
local col = math.abs(p) < 0.05 and "|cff9d9d9d" or (p > 0 and "|cff40ff40" or "|cffff6060")
r.change:SetText(col .. A.ShortPct(p) .. "|r")
else
r.change:SetText("|cff9d9d9d–|r")
end
end
local chipPool = {}
local function rebuildChips()
for _, b in ipairs(chipPool) do b:Hide() end
if A.filterTag and A.filterTag ~= "archive" and A.filterTag ~= "untagged" and not FB:TagByID(A.filterTag) then A.filterTag = nil end
local archived = FB:ArchivedCount()
if A.filterTag == "archive" and archived == 0 then A.filterTag = nil end
local untagged = 0
for _, e in ipairs(FB:Analyse()) do
if not e.archived and not (e.tags and next(e.tags)) then untagged = untagged + 1 end
end
local entries = { { id = nil, name = "Alle" }, { id = "untagged", name = "Ohne (" .. untagged .. ")" } }
for _, t in ipairs(FB:Tags()) do entries[#entries + 1] = { id = t.id, name = t.name, color = t.color } end
if archived > 0 then entries[#entries + 1] = { id = "archive", name = "|cff9d9d9dArchiv (" .. archived .. ")|r" } end
local x, y, row = 0, 0, 1
local maxW = chipsFrame:GetWidth()
if not maxW or maxW < 50 then maxW = LIST_W - 20 end
for i, e in ipairs(entries) do
local b = chipPool[i]
if not b then
b = W.Button(chipsFrame, "", 40, 18)
chipPool[i] = b
end
local text = e.color and (FB.TagColorCode(e) .. e.name .. "|r") or e.name
b:SetText(text)
local w = (b:GetFontString():GetStringWidth() or 30) + 16
b:SetWidth(w)
if x > 0 and x + w > maxW then
x, y, row = 0, y - 21, row + 1
end
if row <= 2 then
b:ClearAllPoints()
b:SetPoint("TOPLEFT", x, y)
local on = A.filterTag == e.id
if on then b:SetLook({ 1, 0.82, 0, 0.14 }, C.gold) else b:SetLook() end
b:SetScript("OnClick", function()
if A.filterTag ~= e.id then A.ClearChecks() end
A.filterTag = e.id
list.offset = 0
rebuildChips()
A.dirtyList = true
end)
b:Show()
x = x + w + 4
end
end
end
local function buildList(box)
W.Title(box, "Gegenstände")
listHead = Label(box, "", "GameFontDisableSmall", "RIGHT")
listHead:SetPoint("TOPRIGHT", -10, -11)
local search = W.Input(box, 10)
search:SetPoint("TOPLEFT", 8, -30)
search:SetPoint("TOPRIGHT", -8, -30)
FB.TT.search = search
search:SetScript("OnTextChanged", function(self)
local q = self:GetText() or ""
if q ~= A.search then A.ClearChecks() end
A.search = q
if list then list.offset = 0 end
A.dirtyList = true
end)
W.Placeholder(search, "Suchen ...")
if W.SearchClear then W.SearchClear(search) end
local lr = {}
for i, r in ipairs(LIST_RANGES) do lr[i] = r.label end
local listSeg = W.Seg(box, lr, function(i)
A.listRange = i
if FB.opt then FB.opt.listRange = i end
A.dirtyList = true
end, { 48, 54, 56, 60 })
listSeg:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
A.listRange = (FB.opt and FB.opt.listRange) or 3
listSeg:Select(A.listRange)
W.Tip(listSeg, "Zeitraum der Liste", "Für welchen Zeitraum die Prozent-Veränderung rechts in der Liste gilt.")
A.listSeg = listSeg
FB.TT.listSeg = listSeg
A.ListHours = function() return LIST_RANGES[A.listRange or 3].hours end
chipsFrame = CreateFrame("Frame", nil, box)
FB.TT.chips = chipsFrame
chipsFrame:SetPoint("TOPLEFT", 8, -58)
chipsFrame:SetPoint("TOPRIGHT", -8, -58)
chipsFrame:SetHeight(40)
chipsFrame:SetScript("OnSizeChanged", rebuildChips)
chipsFrame:Hide()
local bulk = CreateFrame("Frame", nil, box)
bulk:SetPoint("BOTTOMLEFT", 8, 8)
bulk:SetPoint("BOTTOMRIGHT", -8, 8)
bulk:SetHeight(24)
bulk:Hide()
A.bulk = bulk
local bTag = W.Button(bulk, "Tag setzen", 10, 24)
bTag:SetPoint("LEFT")
bTag:SetPoint("RIGHT", bulk, "LEFT", 104, 0)
bTag:SetScript("OnClick", function(self) A.BulkTagMenu(self) end)
W.Tip(bTag, "Tag setzen", "Tag für alle angehakten Gegenstände an- oder abschalten.")
local bArch = W.Button(bulk, "Archivieren", 10, 24)
bArch:SetPoint("LEFT", bTag, "RIGHT", 4, 0)
bArch:SetPoint("RIGHT", bulk, "LEFT", 194, 0)
bArch:SetScript("OnClick", function()
local ids = A.CheckedIDs()
local allArch = true
for _, id in ipairs(ids) do local e = FB:FindAnalyse(id) if e and not e.archived then allArch = false end end
for _, id in ipairs(ids) do FB:SetArchived(id, not allArch) end
A.ClearChecks()
end)
W.Tip(bArch, "Archivieren", "Alle angehakten Gegenstände ins Archiv legen (oder zurückholen, wenn alle schon im Archiv sind).")
local bClear = W.Button(bulk, "Abwählen", 10, 24)
bClear:SetPoint("LEFT", bArch, "RIGHT", 4, 0)
bClear:SetPoint("RIGHT")
bClear:SetScript("OnClick", function() A.ClearChecks() end)
A.bulkTag = bTag
A.bottomBtns = {}
local selBtn = W.Button(box, "Auswählen", 74, 18)
selBtn:SetPoint("TOPRIGHT", listHead, "TOPLEFT", -8, 3)
selBtn:SetScript("OnClick", function() A.SetSelectMode(not A.selectMode) end)
W.Tip(selBtn, "Auswählen", "Blendet Haken vor den Gegenständen ein, um mehrere auf einmal zu taggen oder zu archivieren.")
A.selBtn = selBtn
FB.TT.selBtn = selBtn
local allCheck = W.Check(box, "")
allCheck:SetPoint("RIGHT", selBtn, "LEFT", -8, 0)
allCheck:Hide()
allCheck:SetScript("OnClick", function(self)
if self:GetChecked() then
for _, e in ipairs(filtered()) do A.checked[e.itemID] = true end
else
wipe(A.checked)
end
A.CheckChanged()
end)
W.Tip(allCheck, "Alle anhaken", "Hakt alle Gegenstände an, die gerade in der Liste stehen (Suche und Tag-Filter gelten). Shift-Klick auf einen Haken hakt einen ganzen Bereich an.")
A.allCheck = allCheck
list = W.List(box, ITEM_H, makeRow, fillRow)
FB.TT.list = list
list:SetPoint("TOPLEFT", A.listSeg, "BOTTOMLEFT", 0, -6)
list:SetPoint("BOTTOMRIGHT", -4, 8)
A.emptyList = Label(box, "Noch leer.\n\nSetz im Auktionshaus einen Stern\nbei einem Gegenstand, dann erscheint\ner hier automatisch.", "GameFontDisableSmall", "CENTER")
A.emptyList:SetPoint("TOP", list, "TOP", 0, -30)
end
local function infoRow(parent, y, label)
local l = Label(parent, label, "GameFontDisableSmall")
l:SetPoint("TOPLEFT", 10, y)
return l
end
local function valueAt(parent, x, y, w)
local v = Label(parent, "", "GameFontHighlightSmall", "RIGHT")
v:SetPoint("TOPRIGHT", parent, "TOPLEFT", x, y)
v:SetWidth(w or 110)
return v
end
local pendingSave = false
local function edSetItem(itemID, name)
ed.itemID = itemID
ed.name = itemID and (name or FB.ItemName(itemID)) or nil
if itemID then
FB.RequestItem(itemID)
if ed.name then ed.box:SetText(ed.name) end
ed.hint:SetText("")
end
end
local function edResolve()
local text = strtrim(ed.box:GetText() or "")
if text == "" then edSetItem(nil) return end
if ed.itemID and text == ed.name then return end
ed.itemID = nil
W.Resolve(text, function(id, name)
edSetItem(id, name)
if pendingSave then
pendingSave = false
if ed.Save then ed.Save() end
end
end, function(why)
pendingSave = false
ed.hint:SetText(why)
end, function()
ed.hint:SetText("Suche im Auktionshaus ...")
end)
end
function A.OpenEditor(itemID)
if not ed.frame then return end
local e = itemID and FB:FindAnalyse(itemID)
pendingSave = false
A.editing = true
A.editID = e and e.itemID or nil
if e then
edSetItem(e.itemID, e.name)
ed.box:SetText(e.name or FB.ItemName(e.itemID) or ("item:" .. e.itemID))
ed.wish:Set(e.wish)
ed.hint:SetText("")
else
edSetItem(nil)
ed.box:SetText("")
ed.wish:Set(0)
ed.hint:SetText("Gegenstand: Shift-Klick, hineinziehen oder Name.")
end
if e then ed.box:Disable() else ed.box:Enable() end
ed.box:SetAlpha(e and 0.6 or 1)
markDirty()
if not e then ed.box:SetFocus() end
end
local function closeEditor()
pendingSave = false
A.editing, A.editID = false, nil
ed.box:ClearFocus()
markDirty()
end
local function save()
ed.box:ClearFocus()
if not ed.itemID then edResolve() end
if not ed.itemID then
if W.Resolving() then
pendingSave = true
ed.hint:SetText("Suche im Auktionshaus ... wird danach gespeichert.")
else
ed.hint:SetText("Erst einen Gegenstand wählen (Shift-Klick).")
end
return
end
local e = FB:FindAnalyse(ed.itemID)
if not e then
local why
e, why = FB:AddAnalyse(ed.itemID, ed.name)
if not e then
ed.hint:SetText("|cffff6060" .. (why or "") .. "|r")
return
end
end
local wish = ed.wish:Get()
e.wish = wish > 0 and wish or nil
e.archived = nil
A.sel = e.itemID
closeEditor()
FB:Fire("LISTS")
end
ed.Save = save
function A.RefreshEditor()
if not ed.frame then return end
local id = ed.itemID
ed.title:SetText(A.editID and "Gegenstand bearbeiten" or "Gegenstand anlegen")
ed.icon:SetTexture((id and FB.ItemIcon(id)) or W.QUESTION)
if id then
ed.head:SetText(FB.ItemName(id) or ed.name or ("item:" .. id))
else
ed.head:SetText("|cff9d9d9dNeuer Gegenstand|r")
end
ed.saveBtn:SetText(A.editID and "Speichern" or "Anlegen")
end
local function buildEditor(box)
local X, LW = 12, 92
local f = CreateFrame("Frame", nil, box)
f:SetAllPoints()
f:Hide()
ed.frame = f
ed.title = W.Title(f, "Gegenstand anlegen")
local iconFrame = CreateFrame("Frame", nil, f)
iconFrame:SetSize(42, 42)
iconFrame:SetPoint("TOPLEFT", X, -30)
W.Edge(iconFrame, C.btnEdge)
ed.icon = iconFrame:CreateTexture(nil, "ARTWORK")
ed.icon:SetPoint("TOPLEFT", 1, -1)
ed.icon:SetPoint("BOTTOMRIGHT", -1, 1)
ed.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
ed.head = Label(f, "", "GameFontHighlightLarge")
ed.head:SetPoint("LEFT", iconFrame, "RIGHT", 10, 0)
ed.head:SetPoint("RIGHT", -X, 0)
ed.head:SetWordWrap(false)
local function field(y, text)
local l = Label(f, text, "GameFontNormal", "RIGHT")
l:SetPoint("TOPRIGHT", f, "TOPLEFT", X + LW, y - 4)
return l
end
local FX = X + LW + 10
field(-86, "Name")
ed.box = W.Input(f, 196)
ed.box:SetPoint("TOPLEFT", FX, -82)
ed.box:SetScript("OnEditFocusLost", function(self) self:SetEdge(C.inputEdge) edResolve() end)
ed.box:SetScript("OnTextChanged", function(self, user)
if user and ed.itemID and self:GetText() ~= ed.name then ed.itemID = nil end
end)
W.AcceptLinks(ed.box, function(id, name) edSetItem(id, name) end)
field(-116, "Preiswarnung")
ed.wish = W.MoneyInput(f)
ed.wish:SetPoint("TOPLEFT", FX, -112)
local note = Label(f, "Liegt der Preis auf oder unter diesem Wert, erscheint der Gegenstand links unter „Preiswarnung“. Im Preis-Graph als gestrichelte Linie. Darf leer bleiben.", "GameFontDisableSmall")
note:SetPoint("TOPLEFT", FX, -140)
note:SetPoint("RIGHT", -X, 0)
ed.saveBtn = W.Button(f, "Anlegen", 120, 24)
ed.saveBtn:SetPoint("TOPLEFT", FX, -164)
ed.saveBtn:SetLook({ 1, 0.82, 0, 0.14 }, C.gold)
ed.saveBtn:SetScript("OnClick", save)
local cancel = W.Button(f, "Abbrechen", 90, 24)
cancel:SetPoint("LEFT", ed.saveBtn, "RIGHT", 4, 0)
cancel:SetScript("OnClick", closeEditor)
ed.hint = Label(f, "", "GameFontDisableSmall")
ed.hint:SetPoint("TOPLEFT", X, -198)
ed.hint:SetPoint("RIGHT", -X, 0)
end
local function buildCenter(box)
center = box
local iconFrame = CreateFrame("Frame", nil, box)
iconFrame:SetSize(38, 38)
iconFrame:SetPoint("TOPLEFT", 10, -10)
W.Edge(iconFrame, C.btnEdge)
iconFrame:EnableMouse(true)
iconFrame:SetScript("OnMouseUp", function(self, button)
local e = selEntry()
if e and button == "RightButton" then A.ItemMenu(self, e.itemID) end
end)
iconFrame:SetScript("OnEnter", function(self)
local e = selEntry()
if not e then return end
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:SetItemByID(e.itemID)
GameTooltip:AddLine("Rechtsklick: Im AH kaufen", 0.5, 0.8, 1)
GameTooltip:Show()
end)
iconFrame:SetScript("OnLeave", function() GameTooltip:Hide() end)
headIcon = iconFrame:CreateTexture(nil, "ARTWORK")
headIcon:SetPoint("TOPLEFT", 1, -1)
headIcon:SetPoint("BOTTOMRIGHT", -1, 1)
headIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
headName = Label(box, "", "GameFontHighlightLarge")
headName:SetPoint("TOPLEFT", iconFrame, "TOPRIGHT", 10, -2)
headName:SetPoint("RIGHT", -190, 0)
headName:SetWordWrap(false)
headTags = Label(box, "", "GameFontHighlightSmall")
headTags:SetPoint("BOTTOMLEFT", iconFrame, "BOTTOMRIGHT", 10, 2)
tagBtn = W.Button(box, "+TAG", 48, 18)
FB.TT.tagBtn = tagBtn
tagBtn:SetPoint("LEFT", headTags, "RIGHT", 8, 0)
tagBtn:SetScript("OnClick", function(self)
local e = selEntry()
if not e then return end
W.Menu(self, function()
local entries = {}
for _, t in ipairs(FB:Tags()) do
entries[#entries + 1] = {
text = t.name, checked = (e.tags and e.tags[t.id]) and true or false, color = t.color, keepOpen = true,
onClick = function()
e.tags = e.tags or {}
e.tags[t.id] = (not e.tags[t.id]) or nil
FB:Fire("LISTS")
end,
}
end
if #entries == 0 then
entries[1] = { text = "Noch keine Tags: Optionen > Tags", onClick = function()
FB.UI:ShowPage("Optionen")
if FB.OptionsUI then FB.OptionsUI:Select("Tags") end
end }
end
return entries
end)
end)
A.bellBtn = W.Button(box, "", 32, 24)
A.bellBtn:SetPoint("LEFT", tagBtn, "RIGHT", 6, 0)
FB.TT.bell = A.bellBtn
A.bellBtn.fallback = Label(A.bellBtn, "|cffffd100!|r", "GameFontNormal", "CENTER")
A.bellBtn.fallback:SetPoint("CENTER")
A.bellBtn.icon = A.bellBtn:CreateTexture(nil, "OVERLAY", nil, 7)
A.bellBtn.icon:SetSize(22, 22)
A.bellBtn.icon:SetPoint("CENTER")
A.bellBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Bell_01")
A.bellBtn.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
A.bellBtn:SetScript("OnClick", function()
local e = selEntry()
if e and A.OpenEditor then A.OpenEditor(e.itemID) end
end)
A.bellBtn:SetScript("OnEnter", function(self)
local e = selEntry()
GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
GameTooltip:AddLine("Preiswarnung")
if e and (e.wish or 0) > 0 then
GameTooltip:AddDoubleLine("Aktuell bei", FB.MoneyPlain(e.wish), 1, 0.82, 0, 1, 1, 1)
else
GameTooltip:AddLine("Noch keine gesetzt.", 0.6, 0.6, 0.6)
end
GameTooltip:AddLine("Klicken zum Festlegen oder Ändern.", 1, 1, 1, true)
GameTooltip:Show()
end)
A.bellBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
valBig = Label(box, "", "GameFontHighlightLarge", "RIGHT")
valBig:SetPoint("TOPRIGHT", -12, -12)
valSub = Label(box, "", "GameFontHighlightSmall", "RIGHT")
valSub:SetPoint("TOPRIGHT", -12, -34)
segView = W.Seg(box, { "Preis", "Bestand" }, function(i)
A.view = i
markDirty()
end, { 64, 72 })
segView:SetPoint("TOPLEFT", 10, -60)
FB.TT.segView = segView
local labels = {}
for i, r in ipairs(RANGES) do labels[i] = r.label end
segRange = W.Seg(box, labels, function(i)
A.range = i
markDirty()
end, { 56, 60, 60, 64 })
segRange:SetPoint("TOPRIGHT", -10, -60)
FB.TT.segRange = segRange
segRange:Select(A.range)
editBtn = W.Button(box, "Bearbeiten", 100, 24)
editBtn:SetPoint("BOTTOMLEFT", 10, 10)
editBtn:SetLook({ 1, 0.82, 0, 0.14 }, C.gold)
editBtn:SetScript("OnClick", function()
local e = selEntry()
if e and A.OpenEditor then A.OpenEditor(e.itemID) end
end)
W.Tip(editBtn, "Bearbeiten", "Name und Preiswarnung ändern.")
A.archiveBtn = W.Button(box, "Archivieren", 92, 24)
A.archiveBtn:SetPoint("BOTTOMRIGHT", -106, 10)
A.archiveBtn:SetScript("OnClick", function()
local e = selEntry()
if not e then return end
FB:SetArchived(e.itemID, not e.archived)
markDirty()
end)
W.Tip(A.archiveBtn, "Archivieren", "Blendet den Gegenstand aus der Liste aus (Filter \"Archiv\" zeigt ihn) und fragt ihn nicht mehr ab. Der Verlauf bleibt. \"Zurückholen\" schaltet ihn wieder ein.")
removeBtn = W.Button(box, "Entfernen", 90, 24)
removeBtn:SetPoint("BOTTOMRIGHT", -10, 10)
removeBtn:SetScript("OnClick", function(self)
local e = selEntry()
if not e then return end
if self.armed and GetTime() - self.armed < 3 then
self.armed = nil
FB:RemoveAnalyse(e.itemID)
A.sel = nil
markDirty()
else
self.armed = GetTime()
self:SetText("Sicher?")
C_Timer.After(3, function() self.armed = nil self:SetText("Entfernen") end)
end
end)
W.Tip(removeBtn, "Aus Analyse entfernen", "Zweimal klicken. Der gespeicherte Verlauf bleibt erhalten.")
A.addBtn = W.Button(box, "Zur Liste hinzufügen", 150, 24)
A.addBtn:SetPoint("BOTTOMRIGHT", -10, 10)
A.addBtn:SetLook({ 1, 0.82, 0, 0.14 }, C.gold)
A.addBtn:SetScript("OnClick", function()
local e = selEntry()
if e and e.preview then A.AddPreview(e.itemID) end
end)
W.Tip(A.addBtn, "Zur Liste hinzufügen", "Nimmt den Gegenstand in deine Liste auf. Ist das Auktionshaus offen, bekommt er gleich den Favoriten-Stern, sonst beim nächsten Besuch im AH. Ab dann wird er regelmäßig abgefragt.")
A.addBtn:Hide()
infoPrice = CreateFrame("Frame", nil, box)
infoPrice:SetPoint("BOTTOMLEFT", 10, 42)
infoPrice:SetPoint("BOTTOMRIGHT", -10, 42)
infoPrice:SetHeight(112)
W.Fill(infoPrice, C.input)
W.Edge(infoPrice, C.inputEdge)
local t1 = Label(infoPrice, "Deine Geschäfte", "GameFontNormalSmall")
t1:SetPoint("TOPLEFT", 10, -8)
ip.since = Label(infoPrice, "", "GameFontDisableSmall", "RIGHT")
ip.since:SetPoint("TOPRIGHT", -10, -8)
local cols = { { "Stück", 0.46 }, { "Gold", 0.72 }, { "Ø je Stück", 0.98 } }
ip.cols = {}
for k, c in ipairs(cols) do
local l = Label(infoPrice, c[1], "GameFontDisableSmall", "RIGHT")
l:SetWidth(110)
ip.cols[k] = l
end
ip.rows = {}
for r, name in ipairs({ "Eingekauft", "Verkauft", "Gewinn je Stück" }) do
local y = -28 - r * 17
local row = { label = infoRow(infoPrice, y, name), v = {}, y = y }
for k = 1, 3 do
row.v[k] = Label(infoPrice, "", "GameFontHighlightSmall", "RIGHT")
row.v[k]:SetWidth(130)
end
ip.rows[r] = row
end
ip.note = Label(infoPrice, "Verkauf nach Gebühr · Verkäufe aus der Auktionshaus-Post", "GameFontDisableSmall")
ip.note:SetPoint("BOTTOMLEFT", 10, 6)
local function placeCols(self)
local w = self:GetWidth() or 0
if w < 50 then return end
for k, c in ipairs(cols) do
ip.cols[k]:ClearAllPoints()
ip.cols[k]:SetPoint("TOPRIGHT", self, "TOPLEFT", w * c[2] - 10, -28)
for _, row in ipairs(ip.rows) do
row.v[k]:ClearAllPoints()
row.v[k]:SetPoint("TOPRIGHT", self, "TOPLEFT", w * c[2] - 10, row.y)
end
end
end
infoPrice:SetScript("OnSizeChanged", placeCols)
infoPrice:HookScript("OnShow", placeCols)
infoStock = CreateFrame("Frame", nil, box)
infoStock:SetPoint("BOTTOMLEFT", 10, 42)
infoStock:SetPoint("BOTTOMRIGHT", -10, 42)
infoStock:SetHeight(112)
W.Fill(infoStock, C.input)
W.Edge(infoStock, C.inputEdge)
local t2 = Label(infoStock, "Im Zeitraum", "GameFontNormalSmall")
t2:SetPoint("TOPLEFT", 10, -8)
local names = { "Rein", "Raus", "Differenz", "Höchster Bestand", "Niedrigster Bestand" }
for r, name in ipairs(names) do
local l = infoRow(infoStock, -12 - r * 17, name)
local v = Label(infoStock, "", "GameFontHighlightSmall", "RIGHT")
v:SetPoint("TOPRIGHT", -10, -12 - r * 17)
v:SetWidth(240)
is[r] = v
is["l" .. r] = l
end
chartIO = W.Chart(box)
chartIO:SetPoint("BOTTOMLEFT", infoStock, "TOPLEFT", 0, 8)
chartIO:SetPoint("BOTTOMRIGHT", infoStock, "TOPRIGHT", 0, 8)
chartIO:SetHeight(96)
A.ioTitle = Label(box, "Rein und Raus je Stunde", "GameFontDisableSmall")
A.ioTitle:SetPoint("BOTTOMLEFT", chartIO, "TOPLEFT", 0, 2)
chartMain = W.Chart(box)
FB.TT.chart = chartMain
chartMain:SetPoint("TOPLEFT", 10, -100)
chartMain:SetPoint("RIGHT", -10, 0)
A.mainTitle = Label(box, "", "GameFontDisableSmall")
A.mainTitle:SetPoint("BOTTOMLEFT", chartMain, "TOPLEFT", 0, 4)
A.estCheck = W.Check(box, "Linie schätzen")
A.estCheck:SetPoint("BOTTOMRIGHT", chartMain, "TOPRIGHT", -100, 3)
A.estCheck:SetScript("OnClick", function(self)
FB.opt.estimateLine = self:GetChecked() and true or false
markDirty()
end)
W.Tip(A.estCheck, "Linie schätzen", "Verbindet die Messungen über Zeiten ohne Daten (Auktionshaus zu) mit einer gestrichelten rosa Linie. Das ist eine Schätzung, keine Messung. Über die letzte Messung hinaus wird nichts gezeichnet.")
A.supply = W.Chart(box)
A.supply:SetPoint("BOTTOMLEFT", infoPrice, "TOPLEFT", 0, 8)
A.supply:SetPoint("BOTTOMRIGHT", infoPrice, "TOPRIGHT", 0, 8)
A.supply:SetHeight(58)
A.supplyTitle = Label(box, "Angebot (Stück im AH)", "GameFontDisableSmall")
A.supplyTitle:SetPoint("BOTTOMLEFT", A.supply, "TOPLEFT", 0, 2)
local function optCheck(text, key, x, tip)
local c = W.Check(box, text)
c:SetPoint("BOTTOMRIGHT", chartMain, "TOPRIGHT", x, 3)
c:SetScript("OnClick", function(self)
FB.opt[key] = self:GetChecked() and true or false
markDirty()
end)
W.Tip(c, text, tip)
return c
end
A.supplyCheck = optCheck("Angebot", "chartSupply", -205, "Zeigt unter dem Preis kleine Balken mit der Menge im Auktionshaus. Wenig Angebot kündigt oft steigende Preise an.")
A.avgCheck = optCheck("Ø 7 Tage", "chartAvg", -290, "Orange Linie: gleitender Durchschnitt der letzten 7 Tage. Liegt der Preis darunter, ist er gerade günstiger als normal.")
FB.TT.checks = function() return A.hlCheck end
A.hlCheck = optCheck("Hoch/Tief", "chartHL", -380, "Grüne Linie: tiefster Preis im gewählten Zeitraum. Rote Linie: höchster Preis.")
emptyCenter = Label(box, "Wähle links einen Gegenstand.\nNeue Gegenstände: im Auktionshaus einen Stern setzen.", "GameFontDisable", "CENTER")
emptyCenter:SetPoint("CENTER")
buildEditor(box)
end
local function layoutCenter()
chartMain:ClearAllPoints()
chartMain:SetPoint("TOPLEFT", 10, -104)
chartMain:SetPoint("RIGHT", -10, 0)
if A.view == 2 then
chartMain:SetPoint("BOTTOM", A.ioTitle, "TOP", 0, 8)
elseif FB.opt.chartSupply ~= false then
chartMain:SetPoint("BOTTOM", A.supplyTitle, "TOP", 0, 6)
else
chartMain:SetPoint("BOTTOM", infoPrice, "TOP", 0, 10)
end
end
local function hourBars(parent, height, mirrored)
local c = W.Chart(parent, { padRight = 4, padBottom = 14 })
c:SetHeight(height)
return c
end
local function buildRight(box)
rightPrice = CreateFrame("Frame", nil, box)
rightPrice:SetAllPoints()
rp.title = W.Title(rightPrice, "Auf einen Blick")
local labels = { "Jetzt", "Durchschnitt", "Günstigster", "Teuerster" }
rp.v = {}
for i, l in ipairs(labels) do
local a = Label(rightPrice, l, "GameFontDisableSmall")
a:SetPoint("TOPLEFT", 12, -14 - i * 18)
rp.v[i] = Label(rightPrice, "", "GameFontHighlightSmall", "RIGHT")
rp.v[i]:SetPoint("TOPRIGHT", -12, -14 - i * 18)
end
local t = Label(rightPrice, "Wann ist es billig?", "GameFontNormal")
t:SetPoint("TOPLEFT", 10, -112)
local s = Label(rightPrice, "Abweichung vom Tagesschnitt, 30 Tage", "GameFontDisableSmall")
s:SetPoint("TOPLEFT", 10, -128)
local h1 = Label(rightPrice, "nach Uhrzeit", "GameFontDisableSmall")
h1:SetPoint("TOPLEFT", 10, -146)
rp.hour = hourBars(rightPrice, 74)
rp.hour:SetPoint("TOPLEFT", 10, -160)
rp.hour:SetPoint("TOPRIGHT", -10, -160)
local h2 = Label(rightPrice, "nach Wochentag", "GameFontDisableSmall")
h2:SetPoint("TOPLEFT", 10, -242)
rp.week = hourBars(rightPrice, 64)
rp.week:SetPoint("TOPLEFT", 10, -256)
rp.week:SetPoint("TOPRIGHT", -10, -256)
local legend = Label(rightPrice, "|cff40d070billiger|r  ·  |cffff5f4ateurer|r  ·  |cff8a8f96grau: keine Daten|r", "GameFontDisableSmall")
legend:SetPoint("TOPLEFT", 10, -326)
local tb = CreateFrame("Frame", nil, rightPrice)
tb:SetPoint("TOPLEFT", 10, -344)
tb:SetPoint("BOTTOMRIGHT", -10, 10)
W.Fill(tb, C.input)
W.Edge(tb, C.inputEdge)
rp.text = Label(tb, "", "GameFontHighlightSmall")
rp.text:SetPoint("TOPLEFT", 8, -8)
rp.text:SetPoint("BOTTOMRIGHT", -8, 8)
rp.text:SetJustifyV("TOP")
rp.text:SetSpacing(3)
rightStock = CreateFrame("Frame", nil, box)
rightStock:SetAllPoints()
W.Title(rightStock, "Typischer Tag · 30 Tage")
local a = Label(rightStock, "Bestand nach Uhrzeit", "GameFontDisableSmall")
a:SetPoint("TOPLEFT", 10, -32)
rs.stock = hourBars(rightStock, 74)
rs.stock:SetPoint("TOPLEFT", 10, -46)
rs.stock:SetPoint("TOPRIGHT", -10, -46)
local b = Label(rightStock, "Rein und Raus nach Uhrzeit", "GameFontDisableSmall")
b:SetPoint("TOPLEFT", 10, -130)
rs.io = hourBars(rightStock, 100)
rs.io:SetPoint("TOPLEFT", 10, -144)
rs.io:SetPoint("TOPRIGHT", -10, -144)
local tb2 = CreateFrame("Frame", nil, rightStock)
tb2:SetPoint("TOPLEFT", 10, -254)
tb2:SetPoint("BOTTOMRIGHT", -10, 10)
W.Fill(tb2, C.input)
W.Edge(tb2, C.inputEdge)
rs.text = Label(tb2, "", "GameFontHighlightSmall")
rs.text:SetPoint("TOPLEFT", 8, -8)
rs.text:SetPoint("BOTTOMRIGHT", -8, 8)
rs.text:SetJustifyV("TOP")
rs.text:SetSpacing(3)
end
local function xLabelsFor(r, from, bucket, n)
local out = {}
if r == 1 then
for i = 1, n do
local h = FB.HourOfDay(from + (i - 1))
if h % 6 == 0 then out[#out + 1] = { i, h .. " Uhr" } end
end
return out
end
local every = (r == 4) and 5 or 1
local dayNo = 0
for i = 1, n do
local hourIdx = from + (i - 1) * bucket
local hod = FB.HourOfDay(hourIdx)
if hod <= 12 and hod + bucket > 12 then
dayNo = dayNo + 1
if (dayNo - 1) % every == 0 then
local text = (r == 4) and date("%d.%m.", hourIdx * 3600) or FB.DAYS[FB.Weekday(hourIdx)]
out[#out + 1] = { i, text }
end
end
end
return out
end
local function estimate()
if FB.opt.estimateLine == false then return nil end
return C.estimate
end
local function drawMain(id, e)
local from, to, bucket = rangeSpan(A.range)
local series = H.Bucket(H:Series(id, from, to), bucket)
local n = #series
local any = false
for _, row in ipairs(series) do if row then any = true break end end
local limit = e and e.wish or 0
local xl = xLabelsFor(A.range, from, bucket, n)
local function when(i)
local hourIdx = from + (i - 1) * bucket
local day = FB.DAYS[FB.Weekday(hourIdx)] .. " " .. date("%d.%m.", hourIdx * 3600)
if bucket >= 24 then return day end
if bucket > 1 then return day .. " " .. FB.HourRange(FB.HourOfDay(hourIdx), bucket) end
return hourLabel(hourIdx)
end
if A.view == 2 then
A.mainTitle:SetText("Bestand (Stück)")
local q, inn, out = {}, {}, {}
for i, row in ipairs(series) do
if row then
q[i] = row.q
inn[i] = row.inn
out[i] = -(row.out or 0)
end
end
if not any then
chartMain:SetSpec({ empty = NO_DATA })
chartIO:SetSpec({ empty = " " })
return
end
chartMain:SetSpec({
n = n, floor0 = true, lines = { { vals = q, color = C.lineBlue, bridge = estimate(), dots = true } }, yFormat = function(v) return FB.Num(v) end,
xLabels = xl,
hover = function(i)
local row = series[i]
if not row then return { when(i), "keine Daten" } end
return { when(i), { "Bestand", num(row.q) }, { "Rein", "+" .. num(row.inn) }, { "Raus", "-" .. num(row.out) } }
end,
})
chartIO:SetSpec({
n = n, bars = { { vals = inn, color = C.up }, { vals = out, color = C.down } },
yFormat = function(v) return (v > 0 and "+" or "") .. FB.Num(v) end, xLabels = xl,
hover = function(i)
local row = series[i]
if not row then return { when(i), "keine Daten" } end
return { when(i), { "Rein", "+" .. num(row.inn) }, { "Raus", "-" .. num(row.out) } }
end,
})
else
A.mainTitle:SetText("Preis" .. (limit > 0 and "   |cffffd100- - -|r Preiswarnung" or ""))
if not any then
chartMain:SetSpec({ empty = NO_DATA })
A.supply:SetSpec({ empty = " " })
return
end
local p = {}
for i, row in ipairs(series) do if row then p[i] = row.avg end end
local hl = {}
if limit > 0 then hl[#hl + 1] = { limit, C.gold, true } end
local lines = { { vals = p, color = C.lineBlue, bridge = estimate(), dots = true } }
local ma
if FB.opt.chartAvg ~= false then
ma = {}
local raw = H:Series(id, from - 167, to)
local pre, cnt = {}, {}
local sP, sC = 0, 0
for k, r in ipairs(raw) do
if r and r.avg then sP, sC = sP + r.avg, sC + 1 end
pre[k], cnt[k] = sP, sC
end
for i = 1, n do
local last = math.min(#raw, 168 + (i - 1) * bucket + bucket - 1)
local first = last - 167
local c = cnt[last] - (first > 1 and cnt[first - 1] or 0)
if c > 0 and p[i] then ma[i] = (pre[last] - (first > 1 and pre[first - 1] or 0)) / c end
end
table.insert(lines, 1, { vals = ma, color = { 1, 0.6, 0.2, 0.9 } })
end
if FB.opt.chartHL ~= false then
local st = H:Stats(id, rangeHours(A.range))
if st.low then hl[#hl + 1] = { st.low, { 0.35, 0.85, 0.4, 0.8 } } end
if st.high then hl[#hl + 1] = { st.high, { 0.95, 0.4, 0.4, 0.8 } } end
end
local legend = "Preis"
if limit > 0 then legend = legend .. "   |cffffd100- - -|r Preiswarnung" end
if ma then legend = legend .. "   |cffff9933--|r Ø 7 Tage" end
A.mainTitle:SetText(legend)
if FB.opt.chartSupply ~= false then
local q = {}
for i, row in ipairs(series) do if row then q[i] = row.q end end
A.supply:SetSpec({
n = n, floor0 = true, bars = { { vals = q, color = { 0.35, 0.64, 1, 0.7 } } }, yFormat = function(v) return FB.Num(v) end, xLabels = xl,
hover = function(i)
local row = series[i]
if not row then return { when(i), "keine Daten" } end
return { when(i), { "Angebot", num(row.q) } }
end,
})
end
chartMain:SetSpec({
n = n, floor0 = true, lines = lines, hlines = hl,
yFormat = function(v) return FB.MoneyPlain(v) end, xLabels = xl,
hover = function(i)
local row = series[i]
if not row then return { when(i), "keine Daten" } end
local t = { when(i), { "Ø Preis", money(row.avg) }, { "Tiefster", money(row.min) }, { "Angebot", num(row.q) } }
if ma and ma[i] then t[#t + 1] = { "Ø 7 Tage", money(ma[i]) } end
return t
end,
})
end
end
local function drawInfo(id, e)
local hours = rangeHours(A.range)
if A.view == 2 then
local s = H:Stats(id, hours)
is[1]:SetText(s.n > 0 and ("|cff40ff40+" .. FB.Num(s.inn) .. "|r") or "-")
is[2]:SetText(s.n > 0 and ("|cffff6060-" .. FB.Num(s.out) .. "|r") or "-")
local d = s.inn - s.out
is[3]:SetText(s.n > 0 and ((d >= 0 and "+" or "") .. FB.Num(d)) or "-")
is[4]:SetText(s.qHigh and (FB.Num(s.qHigh) .. "  |cff9d9d9d(" .. hourLabel(s.qHighAt) .. ")|r") or "-")
is[5]:SetText(s.qLow and (FB.Num(s.qLow) .. "  |cff9d9d9d(" .. hourLabel(s.qLowAt) .. ")|r") or "-")
return
end
local t = FB.Trades:Summary(id, e and e.name)
local mode = FB.opt.trades.mode == "single" and "nur dieser Charakter" or "alle Charaktere"
ip.since:SetText((t and t.since) and ("seit " .. date("%d.%m.%Y", t.since) .. " · " .. mode) or mode)
local rows = ip.rows
rows[1].v[1]:SetText(t.buyQ > 0 and FB.Num(t.buyQ) or "-")
rows[1].v[2]:SetText(t.buyQ > 0 and FB.MoneyPlain(t.buyM) or "-")
rows[1].v[3]:SetText(money(t.buyAvg))
rows[2].v[1]:SetText(t.sellQ > 0 and FB.Num(t.sellQ) or "-")
rows[2].v[2]:SetText(t.sellQ > 0 and FB.MoneyPlain(t.sellM) or "-")
rows[2].v[3]:SetText(money(t.sellAvg))
rows[3].v[1]:SetText("")
if t.profit then
local col = t.profit >= 0 and "|cff40ff40" or "|cffff6060"
rows[3].v[2]:SetText(col .. "bisher " .. FB.MoneyPlain(t.profit * t.sellQ) .. "|r")
rows[3].v[3]:SetText(col .. FB.MoneyPlain(t.profit) .. "|r")
else
rows[3].v[2]:SetText("")
rows[3].v[3]:SetText("-")
end
end
local function hourColors(v) return v < 0 and C.up or C.down end
local function drawRight(id)
local p = H:Profile(id)
local hourXL = { { 1, "0" }, { 7, "6" }, { 13, "12" }, { 19, "18 Uhr" } }
if A.view == 2 then
local stock, inn, out = {}, {}, {}
local any = false
for h = 0, 23 do
stock[h + 1] = p.stock[h]
inn[h + 1] = p.inn[h]
out[h + 1] = p.out[h] and -p.out[h] or nil
if p.stock[h] then any = true end
end
if not any then
rs.stock:SetSpec({ empty = "Noch keine Daten." })
rs.io:SetSpec({ empty = " " })
rs.text:SetText("Für den typischen Tag braucht Kaboom Capital Daten aus mehreren Tagen und Uhrzeiten.")
return
end
rs.stock:SetSpec({ n = 24, bars = { { vals = stock, color = C.barBlue, gap = true } }, xLabels = hourXL,
hover = function(i) return { FB.HourRange(i - 1, 1), { "Ø Bestand", num(p.stock[i - 1]) } } end })
rs.io:SetSpec({ n = 24, bars = { { vals = inn, color = C.up, gap = true }, { vals = out, color = C.down } }, xLabels = hourXL,
hover = function(i) return { FB.HourRange(i - 1, 1), { "Ø Rein", "+" .. num(p.inn[i - 1]) }, { "Ø Raus", "-" .. num(p.out[i - 1]) } } end })
local lines = {}
local function add(title, win, fmt)
if win then
lines[#lines + 1] = string.format("|cffffd100%s|r  %s", title, win.label)
lines[#lines + 1] = "|cff9d9d9d" .. string.format(fmt, FB.Num(win.val)) .. "|r"
end
end
add("Am meisten rein", p.inMax, "Ø +%s Stück pro Std.")
add("Am meisten raus", p.outMax, "Ø -%s Stück pro Std.")
add("Bestand am höchsten", p.stockHigh, "Ø %s Stück")
add("Bestand am niedrigsten", p.stockLow, "Ø %s Stück")
lines[#lines + 1] = " "
lines[#lines + 1] = "Morgens (06-12 Uhr)  Ø " .. num(p.morning)
lines[#lines + 1] = "Abends (18-24 Uhr)  Ø " .. num(p.evening)
lines[#lines + 1] = " "
lines[#lines + 1] = "|cff9d9d9dRaus = Käufe, abgelaufene und zurückgezogene Angebote zusammen.|r"
rs.text:SetText(table.concat(lines, "\n"))
return
end
local hour, week = {}, {}
local any = false
for h = 0, 23 do
hour[h + 1] = p.price[h]
if p.price[h] then any = true end
end
local anyWeek = false
for w = 1, 7 do week[w] = p.week[w] if p.week[w] then anyWeek = true end end
local weekXL = {}
for w = 1, 7 do weekXL[w] = { w, FB.DAYS[w] } end
if not any and not anyWeek then
rp.hour:SetSpec({ empty = "Noch keine Daten." })
rp.week:SetSpec({ empty = " " })
rp.text:SetText("Für 'Wann ist es billig?' braucht Kaboom Capital Daten aus mehreren Tagen und Uhrzeiten.")
return
end
if any then
rp.hour:SetSpec({ n = 24, bars = { { vals = hour, color = hourColors, gap = true } }, xLabels = hourXL,
hover = function(i) return { FB.HourRange(i - 1, 1), { "zum Tagesschnitt", FB.Pct(p.price[i - 1]) } } end })
else
rp.hour:SetSpec({ empty = "Nach Uhrzeit: kommt mit eigenen Scans\n(mind. 3 Scans an einem Tag)." })
end
rp.week:SetSpec({ n = 7, bars = { { vals = week, color = hourColors, gap = true } }, xLabels = weekXL,
hover = function(i) return { FB.DAYS[i], { "zum Schnitt", FB.Pct(p.week[i]) } } end })
local lines = {}
if p.cheap then
lines[#lines + 1] = "|cffffd100Am billigsten|r  " .. p.cheap.label
lines[#lines + 1] = "|cff9d9d9dØ " .. FB.Pct(p.cheap.val) .. " zum Tagesschnitt|r"
end
if p.dear then
lines[#lines + 1] = "|cffffd100Am teuersten|r  " .. p.dear.label
lines[#lines + 1] = "|cff9d9d9dØ " .. FB.Pct(p.dear.val) .. " zum Tagesschnitt|r"
end
if p.cheapDays and #p.cheapDays > 0 then
local names = {}
for i = 1, math.min(2, #p.cheapDays) do names[i] = FB.DAYS[p.cheapDays[i]] end
lines[#lines + 1] = "Günstigste Tage: " .. table.concat(names, ", ")
end
lines[#lines + 1] = "|cff9d9d9dDaten aus " .. p.days .. " Tagen|r"
if not any then lines[#lines + 1] = "|cff9d9d9dUhrzeit fehlt noch: Auctionator liefert nur Tageswerte.|r" end
rp.text:SetText(table.concat(lines, "\n"))
end
local function refreshHeader(id, e)
local price, qty = nowPrice(id)
local stats = H:Stats(id, rangeHours(A.range))
if A.view == 2 then
valBig:SetText(qty and (FB.Num(qty) .. " Stück") or "-")
local f, l = stats.firstQ, stats.lastQ
if f and l and f > 0 then
local pc = (l - f) / f * 100
valSub:SetText((pc >= 0 and "|cff40ff40" or "|cffff6060") .. FB.Pct(pc) .. "|r  |cff9d9d9d" .. RANGES[A.range].label .. "|r")
else valSub:SetText("") end
else
valBig:SetText(price and FB.Money(price) or "-")
local f, l = stats.firstP, stats.lastP
if f and l and f > 0 then
local pc = (l - f) / f * 100
valSub:SetText((pc >= 0 and "|cff40ff40" or "|cffff6060") .. FB.Pct(pc) .. "|r  |cff9d9d9d" .. RANGES[A.range].label .. "|r")
else valSub:SetText("") end
rp.title:SetText("Auf einen Blick · " .. RANGES[A.range].label)
rp.v[1]:SetText(money(price))
rp.v[2]:SetText(money(stats.avg))
rp.v[3]:SetText(money(stats.low))
rp.v[4]:SetText(money(stats.high))
end
end
function A.PortfolioOn()
local P = FB.PortfolioUI
return P and P.built and not A.editing and (A.pf or not selEntry()) and true or false
end
function A.ShowPortfolio()
A.pf = true
A.editing, A.editID = false, nil
markDirty()
end
function A.Select(id)
A.sel = id
A.pf = false
A.editing, A.editID = false, nil
markDirty()
end
local function refreshDetail()
local e = selEntry()
if not e then A.sel = nil end
local pfOn = A.PortfolioOn()
local P = FB.PortfolioUI
if P and P.built then P:SetShown(pfOn) end
local show = e ~= nil and not pfOn
local editing = A.editing and true or false
ed.frame:SetShown(editing)
if editing then show = false end
for _, f in ipairs({ headName, headTags, tagBtn, A.bellBtn, valBig, valSub, segView, segRange, chartMain, editBtn, removeBtn, A.archiveBtn, A.mainTitle, A.estCheck }) do
f:SetShown(show)
end
if not show then A.addBtn:Hide() end
headIcon:GetParent():SetShown(show)
emptyCenter:SetShown(not show and not editing and not pfOn)
infoPrice:SetShown(show and A.view == 1)
infoStock:SetShown(show and A.view == 2)
chartIO:SetShown(show and A.view == 2)
local sup = show and A.view == 1 and FB.opt.chartSupply ~= false
A.supply:SetShown(sup)
A.supplyTitle:SetShown(sup)
for _, c in ipairs({ A.supplyCheck, A.avgCheck, A.hlCheck }) do c:SetShown(show and A.view == 1) end
A.supplyCheck:SetChecked(FB.opt.chartSupply ~= false)
A.avgCheck:SetChecked(FB.opt.chartAvg ~= false)
A.hlCheck:SetChecked(FB.opt.chartHL ~= false)
A.ioTitle:SetShown(show and A.view == 2)
rightPrice:SetShown(show and A.view == 1)
rightStock:SetShown(show and A.view == 2)
if editing then A.RefreshEditor() end
if pfOn then
P:Refresh(false)
A.dirtyList = true
end
if not show then return end
layoutCenter()
local id = e.itemID
H.useFull[id] = true
headIcon:SetTexture(FB.ItemIcon(id) or W.QUESTION)
headName:SetText(e.name or FB.ItemName(id) or ("item:" .. id))
local tags = FB:TagText(e, "  ")
headTags:SetText((tags ~= "" and tags or "|cff9d9d9dkein Tag|r") .. (e.archived and "  |cff9d9d9d· archiviert|r" or ""))
local on = (e.wish or 0) > 0
A.bellBtn.icon:SetDesaturated(not on)
A.bellBtn.icon:SetAlpha(on and 1 or 0.9)
A.archiveBtn:SetText(e.archived and "Zurückholen" or "Archivieren")
-- Vorschau (nicht auf der Liste): nur ansehen, Knöpfe der Liste aus, dafür "Zur Liste hinzufügen"
local pv = e.preview and true or false
for _, f in ipairs({ tagBtn, A.bellBtn, editBtn, removeBtn, A.archiveBtn }) do if pv then f:Hide() end end
A.addBtn:SetShown(pv)
if pv then headTags:SetText("|cff9d9d9dnicht auf deiner Liste · gespeicherte Preise|r") end
segView:Select(A.view)
A.estCheck:SetChecked(FB.opt.estimateLine ~= false)
segRange:Select(A.range)
refreshHeader(id, e)
drawMain(id, e)
drawInfo(id, e)
drawRight(id)
end
local lastLight = 0
local function refresh(force)
if force then markDirty() end
if A.dirtyList then
A.dirtyList = false
local data = filtered()
listHead:SetText(#FB:Analyse() .. " von " .. FB.MAX_ANALYSE)
list:SetData(treeData())
local all = #data > 0
for _, e in ipairs(data) do if not A.checked[e.itemID] then all = false break end end
A.allCheck:SetChecked(all)
A.emptyList:SetShown(#FB:Analyse() == 0)
end
if A.dirtyDetail then
A.dirtyDetail = false
refreshDetail()
lastLight = GetTime()
elseif GetTime() - lastLight > 1 then
lastLight = GetTime()
if A.editing then
A.RefreshEditor()
elseif A.PortfolioOn() then
local before = FB.PortfolioUI.computedAt
FB.PortfolioUI:Refresh(false)
if FB.PortfolioUI.computedAt ~= before then A.dirtyList = true end
else
local e = selEntry()
if e then refreshHeader(e.itemID, e) end
end
end
end
local function build(page)
local listBox = W.Box(page)
listBox:SetPoint("TOPLEFT")
listBox:SetPoint("BOTTOMLEFT")
listBox:SetWidth(LIST_W)
local right = W.Box(page)
right:SetPoint("TOPRIGHT")
right:SetPoint("BOTTOMRIGHT")
right:SetWidth(RIGHT_W)
local mid = W.Box(page)
mid:SetPoint("TOPLEFT", listBox, "TOPRIGHT", 6, 0)
mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", -6, 0)
A.SetCompact = function(on)
right:SetShown(not on)
mid:ClearAllPoints()
mid:SetPoint("TOPLEFT", listBox, "TOPRIGHT", 6, 0)
if on then
mid:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
else
mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", -6, 0)
end
end
buildList(listBox)
buildCenter(mid)
buildRight(right)
if FB.PortfolioUI then FB.Call("Portfolio", FB.PortfolioUI.Build, FB.PortfolioUI, mid, right) end
rebuildChips()
A.pf = true
markDirty()
end
FB.UI:AddPage("Analyse", build, refresh, function() markDirty() end, function(on)
if A.SetCompact then A.SetCompact(on) end
markDirty()
end)
FB:Listen("DATA", function() markDirty() end)
FB:Listen("WINDOW_OPEN", function() A.pf = true A.editing, A.editID = false, nil markDirty() end)
FB:Listen("INV", function() markDirty() end)
FB:Listen("LISTS", function()
if chipsFrame then rebuildChips() end
markDirty()
end)
FB:On("GET_ITEM_INFO_RECEIVED", function(itemID)
A.dirtyList = true
if A.editing and ed.itemID == itemID and not ed.name then edSetItem(itemID) end
end)
