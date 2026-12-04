-- Kaboom Notizen: Daten, Erinnerung beim Einloggen / im Ruhegebiet, Minikarten-Knopf, Chatbefehle
local Kit = KaboomKit
local ADDON = ...
-- Benötigt KaboomKit (in der .toc unter ## Dependencies). Fehlt der Baukasten ganz, lädt WoW dieses Addon gar nicht
-- und zeigt es in der Addon-Liste als „Abhängigkeit fehlt“. Ist er zu alt, kommt hier eine Meldung statt eines Fehlers.
if type(Kit) ~= "table" or not Kit.NewAddon or (Kit.API or 0) < 1 then
	DEFAULT_CHAT_FRAME:AddMessage("|cffff5040" .. tostring(ADDON) .. "|r braucht das Addon |cfff0c040KaboomKit|r (aktuelle Version). Bitte KaboomKit installieren bzw. aktualisieren.")
	return
end

local N = Kit.NewAddon(ADDON, {
	title = "Kaboom Notizen",
	desc = "Notizzettel mit Aufgaben zum Abhaken und freiem Text. Erinnert beim Einloggen und im Gasthaus.",
	icon = "Interface\\Icons\\INV_Scroll_03",
	open = function() KaboomNotes:Toggle() end,
})
_G.KaboomNotes = N

local OPT_DEFAULTS = {
	onLogin = true,     -- beim Einloggen öffnen
	onRest = true,      -- beim Betreten eines Ruhegebiets (Gasthaus, Hauptstadt) öffnen
	perChar = false,    -- jeder Charakter hat eigene To-dos und Notizen (seit 0.8.0)
	button = true,      -- Knopf an der Minikarte
	hideDone = false,   -- erledigte Aufgaben ausblenden
}

---------------------------------------------------------------------------
-- To-do-Listen und Notizen (getrennt, seit 0.4.0)
-- db.sheets[i] = { name, todos = { { t = "Text", done = true|nil } } }   (To-do-Listen, aktuelle: db.cur)
-- db.notes[i]  = { name, text }                                           (Notizen, aktuelle: db.curNote)
-- Seit 0.8.0 wahlweise je Charakter: db.chars[UnitGUID] = { who, sheets, cur, notes, curNote } (gleicher Aufbau).
-- N.d zeigt auf die gerade benutzten Daten (gemeinsam = db selbst). Beim Umschalten wird nichts gelöscht.
---------------------------------------------------------------------------
local function fill(d)
	d.sheets = d.sheets or {}
	d.notes = d.notes or {}
	if #d.sheets == 0 then d.sheets[1] = { name = "Allgemein To-do", todos = {} } end
	if #d.notes == 0 then d.notes[1] = { name = "Allgemein", text = "" } end
	d.cur = d.cur or 1
	d.curNote = d.curNote or 1
	return d
end
local function copy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = copy(v) end
	return c
end
local function charKey() return UnitGUID and UnitGUID("player") end
-- Daten auswählen: gemeinsam oder die des Charakters. Neuer Charakter bekommt beim ersten Umschalten
-- eine Kopie der gemeinsamen Zettel (nur der, an dem man umschaltet), alle anderen starten leer.
function N:UseData(copyShared)
	local db = self.db
	local key = charKey()
	if self.opt.perChar and key then
		db.chars = db.chars or {}
		local c = db.chars[key]
		if not c then
			c = copyShared and { sheets = copy(db.sheets), notes = copy(db.notes), cur = db.cur, curNote = db.curNote } or {}
			db.chars[key] = c
		end
		c.who = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
		self.d = fill(c)
	else
		self.d = db
	end
end
function N:SetPerChar(on)
	self.opt.perChar = on and true or false
	self:UseData(true)
	self:Fire("CHANGED")
end
function N:IsPerChar() return self.d ~= self.db end

function N:Sheets() return self.d.sheets end
function N:Current()
	local s = self.d.sheets
	if not s[self.d.cur] then self.d.cur = 1 end
	return s[self.d.cur]
end
function N:Select(i)
	if self.d.sheets[i] then
		self.d.cur = i
		self:Fire("CHANGED")
	end
end
function N:NewSheet(name)
	local s = self.d.sheets
	s[#s + 1] = { name = (name and name ~= "") and name or ("To-do " .. (#s + 1)), todos = {} }
	self.d.cur = #s
	self:Fire("CHANGED")
end
function N:RenameSheet(name)
	if name and strtrim(name) ~= "" then
		self:Current().name = strtrim(name)
		self:Fire("CHANGED")
	end
end
function N:DeleteSheet()
	local s = self.d.sheets
	table.remove(s, self.d.cur)
	if #s == 0 then s[1] = { name = "Allgemein To-do", todos = {} } end
	self.d.cur = math.min(self.d.cur, #s)
	self:Fire("CHANGED")
end

-- Notizen
function N:Notes() return self.d.notes end
function N:CurrentNote()
	local n = self.d.notes
	if not n[self.d.curNote] then self.d.curNote = 1 end
	return n[self.d.curNote]
end
function N:SelectNote(i)
	if self.d.notes[i] then
		self.d.curNote = i
		self:Fire("CHANGED")
	end
end
function N:NewNote(name)
	local n = self.d.notes
	n[#n + 1] = { name = (name and name ~= "") and name or ("Notiz " .. (#n + 1)), text = "" }
	self.d.curNote = #n
	self:Fire("CHANGED")
end
function N:RenameNote(name)
	if name and strtrim(name) ~= "" then
		self:CurrentNote().name = strtrim(name)
		self:Fire("CHANGED")
	end
end
function N:DeleteNote()
	local n = self.d.notes
	table.remove(n, self.d.curNote)
	if #n == 0 then n[1] = { name = "Allgemein", text = "" } end
	self.d.curNote = math.min(self.d.curNote, #n)
	self:Fire("CHANGED")
end

function N:AddTodo(text)
	text = strtrim(text or "")
	if text == "" then return end
	local t = self:Current().todos
	t[#t + 1] = { t = text }
	self:Fire("CHANGED")
end
function N:SetTodo(i, text)
	local e = self:Current().todos[i]
	text = strtrim(text or "")
	if e and text ~= "" then
		e.t = text
		self:Fire("CHANGED")
	end
end
function N:ToggleTodo(i)
	local e = self:Current().todos[i]
	if e then
		e.done = (not e.done) or nil
		self:Fire("CHANGED")
	end
end
function N:MoveTodo(i, d)
	local t = self:Current().todos
	local j = i + d
	if t[i] and t[j] then
		t[i], t[j] = t[j], t[i]
		self:Fire("CHANGED")
	end
end
function N:DeleteTodo(i)
	if table.remove(self:Current().todos, i) then self:Fire("CHANGED") end
end
function N:ClearDone()
	local t, keep = self:Current().todos, {}
	for _, e in ipairs(t) do if not e.done then keep[#keep + 1] = e end end
	self:Current().todos = keep
	self:Fire("CHANGED")
end

-- Zählt über alle Zettel: offene Aufgaben, und ob irgendwo Text steht
function N:Counts()
	local open, filled = 0, false
	for _, s in ipairs(self.d.sheets) do
		for _, e in ipairs(s.todos) do
			if not e.done then open = open + 1 end
		end
	end
	for _, n in ipairs(self.d.notes) do
		if strtrim(n.text or "") ~= "" then filled = true end
	end
	return open, filled or open > 0
end

---------------------------------------------------------------------------
-- Erinnerung: öffnen beim Einloggen und beim Betreten eines Ruhegebiets
---------------------------------------------------------------------------
local wasResting
-- Öffnet nur, wenn etwas auf den Zetteln steht (offene Aufgabe oder Notiztext).
-- Einzige Ausnahme: der allererste Start nach der Installation, einmal zur Begrüßung.
local function remind(why)
	if InCombatLockdown() then return end
	local _, filled = N:Counts()
	if not filled then
		if why == "login" and not N.db.welcomed then
			N.db.welcomed = true
			N:Show("welcome")
		end
		return
	end
	N.db.welcomed = true
	N:Show(why)
end

N:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	local first = wasResting == nil
	wasResting = IsResting() and true or false
	-- ältere Clients geben isLogin nicht mit: dann zählt das erste Mal als Einloggen
	local login = isLogin or (isLogin == nil and first)
	if login and not isReload and N.opt.onLogin then
		C_Timer.After(3, function() N.Call("Erinnerung", remind, "login") end)
	end
end)

N:On("PLAYER_UPDATE_RESTING", function()
	local now = IsResting() and true or false
	if now and wasResting == false and N.opt.onRest then
		C_Timer.After(0.5, function() N.Call("Erinnerung", remind, "rest") end)
	end
	if wasResting ~= nil then wasResting = now end
end)

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
N:On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	KaboomNotesDB = KaboomNotesDB or {}
	local db = KaboomNotesDB
	db.opt = db.opt or {}
	for k, v in pairs(OPT_DEFAULTS) do
		if db.opt[k] == nil then db.opt[k] = v end
	end
	db.opt.onlyFilled = nil -- seit 0.8.0 festes Verhalten
	-- Wer schon Zettel hatte, bekommt keine Begrüßung mehr
	if db.welcomed == nil and db.version then db.welcomed = true end
	db.sheets = db.sheets or {}
	db.notes = db.notes or {}
	-- 0.4.0: freier Text der Zettel wird zu eigenen Notizen, "Allgemein" heißt "Allgemein To-do"
	if (db.version or 1) < 2 then
		for _, sh in ipairs(db.sheets) do
			if strtrim(sh.text or "") ~= "" then
				db.notes[#db.notes + 1] = { name = sh.name == "Allgemein" and "Allgemein" or sh.name, text = sh.text }
			end
			sh.text = nil
			if sh.name == "Allgemein" then sh.name = "Allgemein To-do" end
		end
	end
	db.version = 2
	fill(db)
	db.window = db.window or {}
	db.minimap = db.minimap or {}
	N.db, N.opt = db, db.opt
	N.d = db -- bis zum Einloggen gemeinsam; PLAYER_LOGIN wählt ggf. die Daten des Charakters
	N:MakeButton()
	N:MinimapOption(function() return N.opt.button and true or false end, function(on)
		N.opt.button = on
		N:MakeButton()
	end)
	N:Fire("LOADED")
end)

N:On("PLAYER_LOGIN", function()
	N:UseData(false)
	N:Fire("CHANGED")
end)

function N:MakeButton()
	if self.button then
		self.button:SetShown(self.opt.button)
		return
	end
	if not self.opt.button then return end
	self.button = Kit.W.MinimapButton({
		name = "KaboomNotesMinimapButton",
		icon = "Interface\\Icons\\INV_Scroll_03",
		title = "Kaboom Notizen",
		tip = "Klick: Notizzettel öffnen oder schließen.",
		angle = 160,
		store = function() return N.db.minimap end,
		onClick = function() N:Toggle() end,
	})
end

SLASH_KABOOMNOTES1 = "/notiz"
SLASH_KABOOMNOTES2 = "/notizen"
SlashCmdList.KABOOMNOTES = function(msg)
	if not N.db then return end
	msg = strtrim(msg or "")
	if msg ~= "" then
		N:AddTodo(msg)
		N.Print("Aufgabe notiert: %s", msg)
	else
		N:Toggle()
	end
end
