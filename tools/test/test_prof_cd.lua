-- Kaboom Professions: Berufs-Cooldowns (Merken, Liste, Fenster, Test, Reiter)
local M = dofile("uimock.lua")
C_AddOns = { GetAddOnMetadata = function() return "1" end }
local timers = {}
C_Timer = { After = function(t, fn) timers[#timers + 1] = fn end, NewTicker = function(t, fn) M.ticker = fn return { Cancel = function() end } end }
local function flush() local n = 0 while #timers > 0 and n < 50 do local t = timers timers = {} for _, f in ipairs(t) do f() end n = n + 1 end end
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Hub" }) do assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit") end
M.fire("ADDON_LOADED", "KaboomKit")
for _, f in ipairs({ "Core", "UI", "Cooldowns" }) do assert(loadfile("../../KaboomProfessions/" .. f .. ".lua"))("KaboomProfessions") end
M.fire("ADDON_LOADED", "KaboomProfessions")
local P = KaboomProfessions
local CD = P.CD
UnitGUID = function() return "Player-1-AAA" end
UnitName = function() return "Ufthak" end
UnitClass = function() return "Schamane", "SHAMAN" end
GetRealmName = function() return "Forever" end
local now = 1000
GetTime = function() return now end
local T0 = os.time()
time = function(...) if select("#", ...) > 0 then return os.time(...) end return T0 + now end
local cds = { [18560] = { 0, 0 } }
C_Spell = { GetSpellCooldown = function(id) local c = cds[id] or { 0, 0 } return { startTime = c[1], duration = c[2] } end,
	GetSpellName = function(id) return ({ [18560] = "Mondstoff", [99999] = "Engagiertes Studium" })[id] end, GetSpellTexture = function() return 1 end }
IsPlayerSpell = function(id) return id == 18560 end
C_Item = C_Item or {}
C_Item.GetItemCount = function(id) return id == 15846 and 1 or 0 end
GetItemCooldown = function(id) if id == 15846 then return now - 10, 71 * 3600, 1 end return 0, 0, 1 end
C_Container = nil
InCombatLockdown = function() return false end
M.fire("PLAYER_LOGIN")
M.fire("PLAYER_ENTERING_WORLD")
flush()
local c = P.db.cd.chars["Player-1-AAA"]
for k, e in pairs(c.list) do print("Eintrag", k, e.kind, e.out, e.readyAt and e.readyAt - time(), e.notified) end
-- Engagiertes Studium wird gewirkt (unbekannte ID, 23 Std.)
cds[99999] = { now, 23 * 3600 }
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 99999)
flush()
print("Studium", c.list.s99999 and c.list.s99999.readyAt - time())
-- Ruhestein (1 Std.) darf nicht rein
cds[8690] = { now, 3600 }
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 8690)
flush()
print("Ruhestein", c.list.s8690)
-- Test: nach 10 s Fenster
CD.Test(10)
M.ticker()
print("vor Ablauf Fenster:", _G.KaboomProfessionsReady and _G.KaboomProfessionsReady:IsShown())
now = now + 11
M.ticker()
print("nach Ablauf Fenster:", _G.KaboomProfessionsReady and _G.KaboomProfessionsReady:IsShown())
print("Tooltip:", _G.KaboomProfessionsReadyTip and _G.KaboomProfessionsReadyTip:IsShown())
CD.Dismiss(false)
local n = 0 for k in pairs(c.list) do if k:find("test") then n = n + 1 end end
print("Fenster nach OK:", _G.KaboomProfessionsReady:IsShown(), "Testeinträge:", n)
-- Twink-Daten: Salz bereit
P.db.cd.chars["Player-1-BBB"] = { name = "Twinkie", class = "MAGE", realm = "Forever", list = { i15846 = { kind = "item", id = 15846, out = 8150, readyAt = time() - 5 } } }
M.ticker()
print("Twink-Fenster:", _G.KaboomProfessionsReady:IsShown())
CD.Dismiss(true)
-- Liste als Fenster
CD.Toggle()
flush()
print("Liste offen:", _G.KaboomProfessionsCooldowns:IsShown())
-- Reiter im Berufebuch
local book = CreateFrame("Frame", "ProfessionsBookFrame", UIParent)
book:SetSize(750, 670)
local t1 = CreateFrame("CheckButton", nil, book) t1:SetSize(36, 36) t1._props.Left = { 765 } t1._props.Top = { 450 } t1:Show()
local t2 = CreateFrame("CheckButton", nil, book) t2:SetSize(36, 36) t2._props.Left = { 765 } t2._props.Top = { 400 } t2:Show()
CD.Debug()
M.fire("ADDON_LOADED", "Blizzard_ProfessionsBook")
book:Show()
flush()
local tab = _G.KaboomProfessionsCooldownTab
local p = tab._points.TOPLEFT
print("Reiter:", tab:IsShown(), p and (p[1] == t2) , p and p[3], tab:GetWidth())
M.run(tab, "OnClick")
print("Seite offen:", tab:GetChecked())
M.run(t1, "OnClick")
print("anderer Reiter → Seite zu:", not tab:GetChecked())
for _, e in ipairs(M.errors or {}) do print("FEHLER", e) end
for _, e in ipairs(Kit and Kit.Errors and Kit.Errors() or KaboomKit.Errors()) do print("KITFEHLER", e.msg or e.err or e[1] or tostring(e)) end
-- 0.3.1: laufender Cooldown im Zauberbuch (vor der Installation gewirkt, 11 Std. übrig)
Enum = Enum or {}
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 2 } end,
	GetSpellBookItemInfo = function(i) return { spellID = ({ 77777, 8690 })[i] } end }
cds[77777] = { now - 12 * 3600, 23 * 3600 }
c.list.s99999 = nil
CD.ScanSpellbook()
print("Zauberbuch 11 Std.:", c.list.s77777 and math.floor((c.list.s77777.readyAt - time()) / 3600), "Ruhestein:", c.list.s8690)
-- 0.3.2: Reiter gehören nicht zum Buch (EnumerateFrames) + Buch per Maus lernen
local frames = {}
EnumerateFrames = function(f) if not f then return frames[1] end for i, x in ipairs(frames) do if x == f then return frames[i + 1] end end end
local book2 = CreateFrame("Frame", "ForeverProfBook", UIParent) book2:SetSize(750, 670) book2:Show()
local u1 = CreateFrame("CheckButton", "SideTabA", UIParent) u1:SetSize(40, 40) u1._props.Left = { 762 } u1._props.Top = { 480 } u1:Show()
local u2 = CreateFrame("CheckButton", "SideTabB", UIParent) u2:SetSize(40, 40) u2._props.Left = { 762 } u2._props.Top = { 430 } u2:Show()
frames = { book2, u1, u2 }
GetMouseFoci = function() return { u2 } end
u2.GetParent = function() return book2 end
CD.Debug()
local tab = _G.KaboomProfessionsCooldownTab
print("gelernt:", P.db.cd.bookName, "Reiter an:", tab:GetParent() == book2, tab:GetWidth())
-- 0.3.3: Buch unter fremdem Namen über ShowUIPanel / Titel „Berufe“
local book3 = CreateFrame("Frame", "ForeverBerufeBuch", UIParent) book3:SetSize(750, 670)
book3.TitleText = book3:CreateFontString() book3.TitleText:SetText("Berufe")
print("sieht aus wie Buch:", CD.LooksLikeBook(book3), CD.LooksLikeBook(UIParent))
