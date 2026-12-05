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
print("kein Tooltip:", _G.KaboomProfessionsReadyTip == nil)
print("Hinweis-Text:", _G.KaboomProfessionsReady.name:GetText(), "Symbol:", _G.KaboomProfessionsReady.icon:GetTexture())
for k, e in pairs(c.list) do if e.test then print("Name Test:", CD.Label(e)) end end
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
-- Berufefenster wie auf Forever (Blizzard_Professions, Camelot): ProfessionsFrame mit Reitern rechts
hooksecurefunc = function(a, b, c)
	if type(a) == "table" then local old = a[b] a[b] = function(...) local r = { old(...) } c(...) return unpack(r) end
	else local old = _G[a] _G[a] = function(...) old(...) b(...) end end
end
M.templates.LargeSideTabButtonTemplate = function(o)
	o.Background = o:CreateTexture(nil, "BACKGROUND") o.Background:SetAtlas("common-sidetab")
	o.Icon = o:CreateTexture(nil, "ARTWORK")
	o.SelectedTexture = o:CreateTexture(nil, "OVERLAY") o.SelectedTexture:Hide()
	o.SetChecked = function(self, c) self.SelectedTexture:SetShown(c) self._checked = c end
	o.SetCustomOnMouseUpHandler = function(self, fn) self.customMouseUpHandler = fn end
	o.SetFillToInterior = function(self, v) self.fillToInterior = v self.Icon:SetSize(50, 50) end
	o:SetScript("OnMouseUp", function(self, button) if self.customMouseUpHandler then self.customMouseUpHandler(self, button, true) end end)
end
local PF = CreateFrame("Frame", "ProfessionsFrame", UIParent)
PF:SetSize(750, 594)
PF.title = PF:CreateFontString() PF.title:SetText("Kochkunst")
PF.portrait = PF:CreateTexture() PF.portrait:SetTexture(133971)
function PF:GetTitleText() return self.title end
function PF:GetPortrait() return self.portrait end
PF.CraftingPage = CreateFrame("Frame", nil, PF) PF.CraftingPage:Show()
PF.BookPage = CreateFrame("Frame", nil, PF) PF.BookPage:Hide()
PF.ProfessionsOverviewTab = CreateFrame("Frame", nil, PF, "LargeSideTabButtonTemplate") PF.ProfessionsOverviewTab:Show()
PF.rightProfessionTabs = {}
for i = 1, 7 do local t = CreateFrame("Frame", nil, PF, "LargeSideTabButtonTemplate") t:SetShown(i <= 5) PF.rightProfessionTabs[i] = t end
function PF:RightTabSelected(t) for _, x in ipairs(self.rightProfessionTabs) do x:SetChecked(x == t) end self.ProfessionsOverviewTab:SetChecked(t == self.ProfessionsOverviewTab) end
function PF:RefreshRightTabs() end
function PF:SelectBookPage() self.BookPage:Show() self.CraftingPage:Hide() self.title:SetText("Berufe") self:RightTabSelected(self.ProfessionsOverviewTab) end
local cook = PF.rightProfessionTabs[5]
PF:RightTabSelected(cook)
M.fire("ADDON_LOADED", "Blizzard_Professions")
PF:Show() M.run(PF, "OnShow")
flush()
local tab = _G.KaboomProfessionsCooldownTab
local p = tab._points.TOPLEFT
print("Reiter: Vorlage", tab.Background ~= nil, "Uhr", tab.Icon:GetTexture(), tab.Icon:GetWidth(), "unter Kochkunst", p and p[2], p and p[3], p and p[4])
M.run(tab, "OnMouseUp", "LeftButton")
local pn = _G.KaboomProfessionsCooldownPage
print("Seite offen:", pn:IsShown(), "Titel:", PF.title:GetText(), "Spielseite unsichtbar:", PF.CraftingPage:GetAlpha(), "Kochkunst-Leuchten aus:", cook.SelectedTexture:GetAlpha(), "Uhr gewählt:", tab.SelectedTexture:IsShown())
M.run(tab, "OnMouseUp", "LeftButton")
print("nochmal Uhr → bleibt offen:", pn:IsShown())
-- Klick auf Kochkunst (gleicher Beruf, Spiel ruft nur RightTabSelected)
PF:RightTabSelected(cook)
print("Kochkunst → Seite zu:", not pn:IsShown(), "Titel zurück:", PF.title:GetText(), "Spielseite da:", PF.CraftingPage:GetAlpha(), "Leuchten da:", cook.SelectedTexture:GetAlpha(), "Uhr nicht gewählt:", not tab.SelectedTexture:IsShown())
M.run(tab, "OnMouseUp", "LeftButton")
PF:SelectBookPage()
print("Übersicht → Seite zu:", not pn:IsShown(), "Titel vom Spiel:", PF.title:GetText())
M.run(tab, "OnMouseUp", "LeftButton")
PF:Hide() M.run(PF, "OnHide")
print("Fenster zu → Seite zu:", not pn:IsShown())
-- Liste mit „Kein Charakter“
local data = {}
for _, v in ipairs({ CD.KNOWN }) do end
local miss = 0 for _, k in ipairs(CD.KNOWN) do if not CD.HasAnyone(k) then miss = miss + 1 end end
print("bekannt:", #CD.KNOWN, "fehlen:", miss, "Mondstoff vorhanden:", CD.HasAnyone(CD.KNOWN[2]), "Legionit fehlt:", not CD.HasAnyone(CD.KNOWN[4]))
CD.Debug()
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
