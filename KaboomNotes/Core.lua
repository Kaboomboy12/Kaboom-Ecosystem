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
	title = "Notizen",
	desc = "Notizzettel mit Aufgaben zum Abhaken und freiem Text. Erinnert beim Einloggen und im Gasthaus.",
	icon = "Interface\\Icons\\INV_Scroll_03",
	open = function() KaboomNotes:Toggle() end,
})
_G.KaboomNotes = N

local OPT_DEFAULTS = {
	onLogin = true,     -- beim Einloggen öffnen
	onRest = true,      -- beim Betreten eines Ruhegebiets (Gasthaus, Hauptstadt) öffnen
	onlyFilled = true,  -- nur öffnen, wenn offene Aufgaben oder Text drauf sind
	button = true,      -- Knopf an der Minikarte
	hideDone = false,   -- erledigte Aufgaben ausblenden
}

---------------------------------------------------------------------------
-- To-do-Listen und Notizen (getrennt, seit 0.4.0)
-- db.sheets[i] = { name, todos = { { t = "Text", done = true|nil } } }   (To-do-Listen, aktuelle: db.cur)
-- db.notes[i]  = { name, text }                                           (Notizen, aktuelle: db.curNote)
---------------------------------------------------------------------------
function N:Sheets() return self.db.sheets end
function N:Current()
	local s = self.db.sheets
	if not s[self.db.cur] then self.db.cur = 1 end
	return s[self.db.cur]
end
function N:Select(i)
	if self.db.sheets[i] then
		self.db.cur = i
		self:Fire("CHANGED")
	end
end
function N:NewSheet(name)
	local s = self.db.sheets
	s[#s + 1] = { name = (name and name ~= "") and name or ("To-do " .. (#s + 1)), todos = {} }
	self.db.cur = #s
	self:Fire("CHANGED")
end
function N:RenameSheet(name)
	if name and strtrim(name) ~= "" then
		self:Current().name = strtrim(name)
		self:Fire("CHANGED")
	end
end
function N:DeleteSheet()
	local s = self.db.sheets
	table.remove(s, self.db.cur)
	if #s == 0 then s[1] = { name = "Allgemein To-do", todos = {} } end
	self.db.cur = math.min(self.db.cur, #s)
	self:Fire("CHANGED")
end

-- Notizen
function N:Notes() return self.db.notes end
function N:CurrentNote()
	local n = self.db.notes
	if not n[self.db.curNote] then self.db.curNote = 1 end
	return n[self.db.curNote]
end
function N:SelectNote(i)
	if self.db.notes[i] then
		self.db.curNote = i
		self:Fire("CHANGED")
	end
end
function N:NewNote(name)
	local n = self.db.notes
	n[#n + 1] = { name = (name and name ~= "") and name or ("Notiz " .. (#n + 1)), text = "" }
	self.db.curNote = #n
	self:Fire("CHANGED")
end
function N:RenameNote(name)
	if name and strtrim(name) ~= "" then
		self:CurrentNote().name = strtrim(name)
		self:Fire("CHANGED")
	end
end
function N:DeleteNote()
	local n = self.db.notes
	table.remove(n, self.db.curNote)
	if #n == 0 then n[1] = { name = "Allgemein", text = "" } end
	self.db.curNote = math.min(self.db.curNote, #n)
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
	for _, s in ipairs(self.db.sheets) do
		for _, e in ipairs(s.todos) do
			if not e.done then open = open + 1 end
		end
	end
	for _, n in ipairs(self.db.notes) do
		if strtrim(n.text or "") ~= "" then filled = true end
	end
	return open, filled or open > 0
end

---------------------------------------------------------------------------
-- Erinnerung: öffnen beim Einloggen und beim Betreten eines Ruhegebiets
---------------------------------------------------------------------------
local wasResting
local function remind(why)
	if InCombatLockdown() then return end
	local _, filled = N:Counts()
	if N.opt.onlyFilled and not filled then return end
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
	if #db.sheets == 0 then db.sheets[1] = { name = "Allgemein To-do", todos = {} } end
	if #db.notes == 0 then db.notes[1] = { name = "Allgemein", text = "" } end
	db.cur = db.cur or 1
	db.curNote = db.curNote or 1
	db.window = db.window or {}
	db.minimap = db.minimap or {}
	N.db, N.opt = db, db.opt
	N:MakeButton()
	N:MinimapOption(function() return N.opt.button and true or false end, function(on)
		N.opt.button = on
		N:MakeButton()
	end)
	N:Fire("LOADED")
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
		title = "Notizen",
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
