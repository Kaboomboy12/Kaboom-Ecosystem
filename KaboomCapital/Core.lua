local ADDON = ...
local FB = {}
_G.ScalableLoot = FB
FB.NAME = "Kaboom Capital"
FB.MAX_ANALYSE = 100
FB.TT = {} -- Ziele für die Führung (Bedienung), von den Seiten eingetragen
_G.BINDING_HEADER_SCALABLELOOT = "Kaboom Capital"
_G.BINDING_NAME_SCALABLELOOT_WINDOW = "Fenster öffnen / schließen"
FB.TOOLTIP_LINES = {
{ key = "kurs", label = "Kurs jetzt" },
{ key = "avg7", label = "Ø 7 Tage" },
{ key = "avg30", label = "Ø 30 Tage" },
{ key = "range7", label = "Tief / Hoch 7 Tage" },
{ key = "stock", label = "Bestand" },
{ key = "cheap", label = "Billigste Zeit" },
{ key = "age", label = "Stand der Daten" },
{ key = "wish", label = "Deine Preiswarnung" },
{ key = "tags", label = "Tags" },
{ key = "ekavg", label = "Ø Einkauf" },
{ key = "vkavg", label = "Ø Verkauf" },
{ key = "ekqty", label = "Insgesamt eingekauft" },
{ key = "vkqty", label = "Insgesamt verkauft" },
{ key = "profit", label = "Gewinn je Stück" },
{ key = "vendor", label = "Händlerpreis", def = true },
{ key = "overvendor", label = "Mehr als beim Händler", def = true },
{ key = "trend", label = "Trend 14 Tage (Mini-Graph)", def = true },
{ key = "inv", label = "Dein Bestand je Charakter", def = true },
{ key = "worth", label = "Wert deines Bestands", def = true },
{ key = "breakeven", label = "Deine Kosten / Gewinnschwelle", def = true },
{ key = "usedin", label = "Verwendet in (deine Rezepte)", def = true },
}
function FB.TooltipDefaults()
local lines = {}
for i, l in ipairs(FB.TOOLTIP_LINES) do lines[i] = { key = l.key, on = l.def and true or false } end
return {
lines = lines,
when = "always",
onlyTracked = true,
header = true,
compact = false,
coins = true,
stack = true,
sep = true,
labelColor = "gray",
}
end
local OPT_DEFAULTS = {
fontScale = 1.1,
style = "classic",
dock = true,
favSync = true,
aucImport = true,
trades = nil,
tooltip = nil,
window = nil,
}
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
FB.VERSION = (GetMeta and GetMeta(ADDON, "Version")) or "?"
local earlyErrors = {}
local function errorStore() return (FB.db and FB.db.errors) or earlyErrors end
local function trace(e)
return { msg = tostring(e), stack = debugstack and debugstack(2, 10, 0) or "" }
end
function FB.ReportError(info, where)
if type(info) ~= "table" then info = { msg = tostring(info), stack = "" } end
where = where or "?"
local list = errorStore()
local key = where .. "|" .. info.msg
local now = date("%d.%m. %H:%M:%S")
for _, e in ipairs(list) do
if e.key == key then
e.n, e.last = e.n + 1, now
return
end
end
table.insert(list, 1, { key = key, where = where, msg = info.msg, stack = info.stack,
n = 1, first = now, last = now, v = FB.VERSION })
while #list > 20 do table.remove(list) end
if FB.Print then FB.Print("|cffff6060Fehler in %s:|r %s  |cff9d9d9d(/sloot fehler)|r", where, info.msg) end
pcall(geterrorhandler(), info.msg)
end
function FB.Call(where, fn, ...)
local n, a = select("#", ...), { ... }
local ok, info = xpcall(function() return fn(unpack(a, 1, n)) end, trace)
if not ok then FB.ReportError(info, where) end
return ok
end
function FB.SafeUpdate(where, fn)
local s, e
local function call() return fn(s, e) end
return function(self, elapsed)
s, e = self, elapsed
local ok, info = xpcall(call, trace)
if not ok then FB.ReportError(info, type(where) == "function" and where() or where) end
end
end
function FB.PrintErrors()
local list = errorStore()
if #list == 0 then
FB.Print("Keine Fehler aufgezeichnet.")
return
end
FB.Print("%d verschiedene Fehler (neueste zuerst):", #list)
for i = 1, math.min(8, #list) do
local e = list[i]
FB.Print("|cffff6060%dx|r %s: %s |cff9d9d9d(%s bis %s, v%s)|r", e.n, e.where, e.msg, e.first, e.last, e.v or "?")
local shown = 0
for line in tostring(e.stack or ""):gmatch("[^\n]+") do
if line:find("KaboomCapital", 1, true) then
DEFAULT_CHAT_FRAME:AddMessage("    |cff9d9d9d" .. line:gsub("Interface\\AddOns\\", "") .. "|r")
shown = shown + 1
if shown >= 3 then break end
end
end
end
end
local eventFrame = CreateFrame("Frame")
local handlers = {}
function FB:On(event, fn)
if not handlers[event] then
local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
if not ok then return false end
handlers[event] = {}
end
table.insert(handlers[event], fn)
return true
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
local list = handlers[event]
if not list then return end
for i = 1, #list do
FB.Call(event, list[i], ...)
end
end)
local listeners = {}
function FB:Listen(msg, fn)
listeners[msg] = listeners[msg] or {}
table.insert(listeners[msg], fn)
end
function FB:Fire(msg, ...)
local list = listeners[msg]
if not list then return end
for i = 1, #list do
FB.Call("Nachricht " .. msg, list[i], ...)
end
end
local PREFIX = "|cfff0c040Kaboom Capital|r: "
function FB.Print(fmt, ...)
local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. text)
end
local GOLD, SILVER = 10000, 100
function FB.Money(copper)
copper = math.floor(tonumber(copper) or 0)
local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
if fn then
local ok, text = pcall(fn, copper)
if ok and text then return text end
end
return FB.MoneyPlain(copper)
end
function FB.MoneyPlain(copper)
copper = math.floor(tonumber(copper) or 0)
local neg = copper < 0
copper = math.abs(copper)
local g = math.floor(copper / GOLD)
local s = math.floor((copper % GOLD) / SILVER)
local c = copper % SILVER
local parts = {}
if g > 0 then parts[#parts + 1] = FB.Num(g) .. "g" end
if s > 0 then parts[#parts + 1] = s .. "s" end
if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "k" end
return (neg and "-" or "") .. table.concat(parts, " ")
end
function FB.MoneyColored(copper)
copper = math.floor(tonumber(copper) or 0)
local neg = copper < 0
copper = math.abs(copper)
local g = math.floor(copper / GOLD)
local s = math.floor((copper % GOLD) / SILVER)
local c = copper % SILVER
local parts = {}
if g > 0 then parts[#parts + 1] = FB.Num(g) .. "|cffffd100g|r" end
if s > 0 then parts[#parts + 1] = s .. "|cffc7c7cfs|r" end
if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "|cffeda55fk|r" end
return (neg and "-" or "") .. table.concat(parts, " ")
end
function FB.SplitMoney(copper)
copper = math.floor(tonumber(copper) or 0)
return math.floor(copper / GOLD), math.floor((copper % GOLD) / SILVER), copper % SILVER
end
function FB.JoinMoney(g, s, c)
return (tonumber(g) or 0) * GOLD + (tonumber(s) or 0) * SILVER + (tonumber(c) or 0)
end
function FB.Num(n)
n = math.floor((tonumber(n) or 0) + 0.5)
local neg = n < 0
n = math.abs(n)
local s
if BreakUpLargeNumbers then s = BreakUpLargeNumbers(n) else s = tostring(n) end
return (neg and "-" or "") .. s
end
function FB.Pct(p)
if not p then return "" end
local sign = p > 0.05 and "+" or (p < -0.05 and "-" or "±")
return sign .. (string.format("%.1f", math.abs(p)):gsub("%.", ",")) .. " %"
end
function FB.HourNow() return math.floor(time() / 3600) end
function FB.HourOfDay(hourIdx) return tonumber(date("%H", hourIdx * 3600)) end
function FB.Weekday(hourIdx)
local w = tonumber(date("%w", hourIdx * 3600))
return w == 0 and 7 or w
end
FB.DAYS = { "Mo", "Di", "Mi", "Do", "Fr", "Sa", "So" }
function FB.HourRange(from, len)
local to = from + len
local function two(h) return string.format("%02d", h % 24) end
return two(from) .. "-" .. (to == 24 and "24" or two(to)) .. " Uhr"
end
function FB.Ago(seconds)
seconds = math.max(0, seconds or 0)
if seconds < 90 then return "gerade eben" end
if seconds < 3600 then return string.format("vor %d Min.", math.floor(seconds / 60 + 0.5)) end
if seconds < 86400 * 2 then return string.format("vor %d Std.", math.floor(seconds / 3600 + 0.5)) end
return string.format("vor %d Tagen", math.floor(seconds / 86400 + 0.5))
end
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
FB.GetItemInfo = GetItemInfo
function FB.ItemName(itemID)
if not itemID then return nil end
if C_Item and C_Item.GetItemNameByID then
local n = C_Item.GetItemNameByID(itemID)
if n then return n end
end
return (GetItemInfo(itemID))
end
function FB.ItemIcon(itemID)
if not itemID then return nil end
if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(itemID) end
if GetItemIcon then return GetItemIcon(itemID) end
return select(5, GetItemInfoInstant(itemID))
end
function FB.MaxStack(itemID)
if C_Item and C_Item.GetItemMaxStackSizeByID then
local n = C_Item.GetItemMaxStackSizeByID(itemID)
if n then return n end
end
return select(8, GetItemInfo(itemID))
end
function FB.RequestItem(itemID)
if itemID and C_Item and C_Item.RequestLoadItemDataByID then
pcall(C_Item.RequestLoadItemDataByID, itemID)
end
end
function FB.NormName(text)
text = strlower(strtrim(text or ""))
return (text:gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end
function FB.ParseItem(text)
text = strtrim(text or "")
if text == "" then return nil end
local id = tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%d+$"))
if id then return id, FB.ItemName(id) or text:match("%[(.-)%]") end
local name, link = GetItemInfo(text)
if link then
id = tonumber(link:match("item:(%d+)"))
if id then return id, name end
end
return nil, text
end
local NumSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
local LinkAt = (C_Container and C_Container.GetContainerItemLink) or _G.GetContainerItemLink
local function lastBag() return (_G.NUM_BAG_SLOTS or 4) + ((_G.NUM_REAGENTBAG_SLOTS or 0)) end
function FB.FindInBagsByName(text)
local want = FB.NormName(text)
if want == "" or not LinkAt then return nil end
for bag = 0, lastBag() do
for slot = 1, (NumSlots(bag) or 0) do
local link = LinkAt(bag, slot)
local name = link and link:match("%[(.-)%]")
if name and FB.NormName(name) == want then
return tonumber(link:match("item:(%d+)")), name
end
end
end
return nil
end
function FB:Analyse() return self.R and self.R.analyse or {} end
function FB:FindAnalyse(itemID)
for i, e in ipairs(self:Analyse()) do if e.itemID == itemID then return e, i end end
return nil
end
function FB:TrackedIDs()
local ids, seen = {}, {}
for _, e in ipairs(self:Analyse()) do
if e.itemID and not e.archived and not seen[e.itemID] then seen[e.itemID] = true ids[#ids + 1] = e.itemID end
end
return ids, seen
end
function FB:AddAnalyse(itemID, name)
if not itemID then return nil, "Kein Gegenstand." end
local e = self:FindAnalyse(itemID)
if e then return e end
local list = self:Analyse()
if #list >= FB.MAX_ANALYSE then return nil, "Die Liste ist voll (" .. FB.MAX_ANALYSE .. ")." end
e = { itemID = itemID, name = name or FB.ItemName(itemID), tags = {} }
list[#list + 1] = e
FB.RequestItem(itemID)
self:Fire("LISTS")
return e
end
function FB:RemoveAnalyse(itemID)
local _, i = self:FindAnalyse(itemID)
if i then table.remove(self:Analyse(), i) end
self:Fire("LISTS")
end
function FB:SetArchived(itemID, on)
local e = self:FindAnalyse(itemID)
if not e then return end
e.archived = on and true or nil
self:Fire("LISTS")
end
function FB:ArchivedCount()
local n = 0
for _, e in ipairs(self:Analyse()) do if e.archived then n = n + 1 end end
return n
end
local PALETTE = {
{ 0.25, 0.81, 0.44 }, { 0.94, 0.75, 0.25 }, { 1, 0.48, 0.35 }, { 0.35, 0.64, 1 },
{ 0.71, 0.55, 1 }, { 0.88, 0.48, 0.85 }, { 0.31, 0.82, 0.77 }, { 0.79, 0.64, 0.48 },
}
FB.PALETTE = PALETTE
function FB:Tags() return self.db and self.db.tags or {} end
function FB:TagByID(id)
for _, t in ipairs(self:Tags()) do if t.id == id then return t end end
return nil
end
function FB.TagColorCode(tag)
local c = tag and tag.color or { 1, 1, 1 }
return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end
function FB:TagText(entry, sep)
if not entry or not entry.tags then return "" end
local out = {}
for _, tag in ipairs(self:Tags()) do
if entry.tags[tag.id] then out[#out + 1] = FB.TagColorCode(tag) .. tag.name .. "|r" end
end
return table.concat(out, sep or "  ")
end
function FB:AddTag(name, colorIndex)
name = strtrim(name or "")
if name == "" then return nil, "Name fehlt." end
for _, t in ipairs(self:Tags()) do
if FB.NormName(t.name) == FB.NormName(name) then return nil, "Den Tag gibt es schon." end
end
local db = self.db
db.nextTag = (db.nextTag or 0) + 1
local c = PALETTE[colorIndex or ((#db.tags % #PALETTE) + 1)]
local tag = { id = db.nextTag, name = name, color = { c[1], c[2], c[3] } }
db.tags[#db.tags + 1] = tag
self:Fire("LISTS")
return tag
end
function FB:RenameTag(id, name)
local tag = self:TagByID(id)
name = strtrim(name or "")
if not tag or name == "" then return end
tag.name = name
self:Fire("LISTS")
end
function FB:RecolorTag(id)
local tag = self:TagByID(id)
if not tag then return end
local idx = 1
for i, c in ipairs(PALETTE) do
if math.abs(c[1] - tag.color[1]) < 0.01 and math.abs(c[2] - tag.color[2]) < 0.01 and math.abs(c[3] - tag.color[3]) < 0.01 then idx = i end
end
local c = PALETTE[(idx % #PALETTE) + 1]
tag.color = { c[1], c[2], c[3] }
self:Fire("LISTS")
end
function FB:DeleteTag(id)
local tags = self.db.tags
for i = #tags, 1, -1 do if tags[i].id == id then table.remove(tags, i) end end
for _, realm in pairs(self.db.realms) do
for _, e in ipairs(realm.analyse or {}) do if e.tags then e.tags[id] = nil end end
end
self:Fire("LISTS")
end
function FB:TagCount(id)
local n = 0
for _, e in ipairs(self:Analyse()) do if e.tags and e.tags[id] then n = n + 1 end end
return n
end
local function realmKey()
return (GetRealmName() or "?") .. " - " .. (UnitFactionGroup("player") or "?")
end
-- WoW Forever: Charaktere haben Vor- und Nachnamen. UnitName liefert evtl. nur den Vornamen,
-- deshalb werden mehrere Quellen gefragt und der längste Name genommen, der mit dem Vornamen beginnt.
local function nameCandidates()
local out = {}
local function add(label, fn, ...)
if type(fn) ~= "function" then return end
local ok, a, b = pcall(fn, ...)
if ok and type(a) == "string" and a ~= "" then out[#out + 1] = { label, a } end
end
add("UnitName", UnitName, "player")
add("UnitNameUnmodified", _G.UnitNameUnmodified, "player")
add("UnitFullName", _G.UnitFullName, "player")
add("GetUnitName", _G.GetUnitName, "player", false)
if C_PlayerInfo then
add("C_PlayerInfo.GetName", C_PlayerInfo.GetName, "player")
add("C_PlayerInfo.GetFullName", C_PlayerInfo.GetFullName, "player")
add("C_PlayerInfo.GetSurname", C_PlayerInfo.GetSurname, "player")
end
add("UnitPVPName", _G.UnitPVPName, "player")
return out
end
FB.NameCandidates = nameCandidates
local fullName
function FB.FullName()
if fullName then return fullName end
local first = UnitName("player")
if not first or first == "" then return nil end
local best = first
for _, c in ipairs(nameCandidates()) do
local label, n = c[1], c[2]
if label == "C_PlayerInfo.GetSurname" then
if not n:find(first, 1, true) then n = first .. " " .. n end
end
if label ~= "UnitPVPName" and #n > #best and n:sub(1, #first) == first and not n:find(" %- ") then best = n end
end
best = best:gsub("[%c]", " "):gsub("%s+", " ")
best = strtrim(best)
if first ~= UNKNOWNOBJECT then fullName = best end
return best
end
function FB.CharKey()
return (FB.FullName() or UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
end
local function migrateCharKey(R)
local realm = GetRealmName() or "?"
local old = (UnitName("player") or "?") .. " - " .. realm
local new = FB.CharKey()
if old == new then return end
local function move(t)
if type(t) == "table" and t[old] ~= nil and t[new] == nil then
t[new] = t[old]
t[old] = nil
end
end
move(R.inv)
move(R.chars)
if FB.opt and FB.opt.trades then move(FB.opt.trades.exclude) end
local done = R.keyMoved or {}
R.keyMoved = done
if not done[old] then
done[old] = new
for _, e in ipairs(R.trades or {}) do if e.c == old then e.c = new end end
end
end
FB:On("ADDON_LOADED", function(name)
if name ~= ADDON then return end
ScalableLootDB = ScalableLootDB or {}
local db = ScalableLootDB
db.version = 1
db.disabled = nil
db.inst = nil
db.opt = db.opt or {}
for k, v in pairs(OPT_DEFAULTS) do
if db.opt[k] == nil and v ~= nil then db.opt[k] = v end
end
db.opt.tooltip = db.opt.tooltip or FB.TooltipDefaults()
local known, have = {}, {}
for _, l in ipairs(FB.TOOLTIP_LINES) do known[l.key] = true end
local lines = db.opt.tooltip.lines
for i = #lines, 1, -1 do
if not known[lines[i].key] then table.remove(lines, i) else have[lines[i].key] = true end
end
for _, l in ipairs(FB.TOOLTIP_LINES) do
if not have[l.key] then table.insert(lines, { key = l.key, on = l.def and true or false }) end
end
if not db.opt.tooltip.v2 then
db.opt.tooltip.v2 = true
db.opt.tooltip.onlyTracked = false
for _, l in ipairs(lines) do
if l.key == "kurs" or l.key == "stock" or l.key == "age" then l.on = true end
end
end
db.opt.trades = db.opt.trades or { mode = "merge", exclude = {} }
db.opt.trades.exclude = db.opt.trades.exclude or {}
db.tags = db.tags or {}
db.realms = db.realms or {}
db.errors = db.errors or {}
for i = #earlyErrors, 1, -1 do table.insert(db.errors, 1, earlyErrors[i]) end
FB.db = db
FB.opt = db.opt
-- Seit 1.60.1-13 heißt der Ordner KaboomCapital: ohne umbenannte Speicherdatei startet es leer
FB.freshDB = next(db.realms) == nil
end)
FB:On("PLAYER_LOGIN", function()
local db = FB.db
if not db then return end
local key = realmKey()
db.realms[key] = db.realms[key] or {}
local R = db.realms[key]
R.analyse = R.analyse or {}
R.hist = R.hist or {}
R.trades = R.trades or {}
R.chars = R.chars or {}
R.seenMail = R.seenMail or {}
FB.Call("Namen", migrateCharKey, R)
R.chars[FB.CharKey()] = true
FB.R = R
FB.realmKey = key
-- einmalig (1.60.1-09): "Hammer des Nordwinds" kam durch einen Klick in "Alle" ungewollt in die Liste
if not R.cleanNordwind then
R.cleanNordwind = true
for i = #R.analyse, 1, -1 do
local e = R.analyse[i]
local n = FB.NormName(e.name or FB.ItemName(e.itemID) or "")
if n == "hammer des nordwinds" and not e.wish and not (e.tags and next(e.tags)) then
table.remove(R.analyse, i)
FB.Print("\"Hammer des Nordwinds\" von der Liste entfernt (war ungewollt hinzugekommen).")
end
end
end
for _, e in ipairs(R.analyse) do FB.RequestItem(e.itemID) end
FB:Fire("LOADED")
FB.Print("Version %s geladen. Fenster: /sloot", tostring(FB.VERSION))
local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
if isLoaded and isLoaded("ScalableLoot") then
FB.Print("|cffff6060Der alte Ordner \"ScalableLoot\" ist noch im AddOns-Ordner.|r Bitte WoW beenden und den Ordner ScalableLoot löschen, sonst stören sich beide.")
end
if FB.freshDB then
FB.Print("|cffffd100Keine alten Daten gefunden.|r Falls du ScalableLoot vorher benutzt hast: WoW beenden, im Ordner WTF\\Account\\<Konto>\\SavedVariables die Datei ScalableLoot.lua in KaboomCapital.lua umbenennen, WoW starten.")
end
end)
SLASH_SCALABLELOOT1 = "/sloot"
SLASH_SCALABLELOOT2 = "/scalableloot"
SlashCmdList.SCALABLELOOT = function(msg)
msg = strlower(strtrim(msg or ""))
if msg == "fehler" or msg == "errors" then
FB.PrintErrors()
return
elseif msg == "fehler leer" then
if FB.db then wipe(FB.db.errors) end
wipe(earlyErrors)
FB.Print("Fehlerliste geleert.")
return
end
if not FB.R then return end
if msg == "auctionator" then
local db = _G.AUCTIONATOR_PRICE_DATABASE
if type(db) ~= "table" then
FB.Print("Auctionator-Datenbank nicht gefunden (Auctionator nicht geladen?).")
else
local keys = {}
for k in pairs(db) do keys[#keys + 1] = tostring(k) end
FB.Print("Auctionator-Bereiche: %s", table.concat(keys, ", "))
local n = FB.History:ImportAuctionator(false)
if n == 0 then FB.Print("Keine neuen Tage übernommen.") end
FB.History:CopyAuctionator(true)
end
return
elseif msg:find("^bestand") then
local q = strtrim(msg:sub(8))
if q == "" then FB.Print("/sloot bestand <Name oder Item-ID>") else FB.Inventory:Diagnose(q) end
return
elseif msg == "mastercraft" then
FB.Trades:ImportMastercraft(true)
return
elseif msg == "name" then
FB.Print("Erkannter Name: %s", tostring(FB.FullName()))
for _, c in ipairs(nameCandidates()) do FB.Print("  %s = %s", c[1], c[2]) end
return
elseif msg == "bericht" or msg == "hilfe" or msg == "bedienung" then
if FB.ShowWindow then
FB:ShowWindow("Optionen")
if FB.OptionsUI then FB.OptionsUI:Select(msg == "bericht" and "Fehlerbericht" or "Bedienung") end
end
return
elseif msg == "help" then
FB.Print("/sloot - Fenster · /sloot bericht - Fehlerbericht · /sloot hilfe - Bedienung · /sloot fehler")
else
if FB.ToggleWindow then FB:ToggleWindow() end
end
end
