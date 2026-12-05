-- Kit Fehlerliste: Klick auf Fehler bzw. „Alle kopieren“ legt Klartext markiert ins Kopierfeld
local M = dofile("uimock.lua")
UISpecialFrames = {}
C_AddOns = { GetAddOnMetadata = function() return "1" end, GetNumAddOns = function() return 0 end }
local hub
for _, f in ipairs({ "Core", "Widgets", "Window", "Paper", "Tasks", "Hub" }) do
	if f == "Hub" then
		local orig = KaboomKit.NewWindow
		KaboomKit.NewWindow = function(...) hub = orig(...) return hub end
	end
	assert(loadfile("../../KaboomKit/" .. f .. ".lua"))("KaboomKit")
end
M.fire("ADDON_LOADED", "KaboomKit")
M.fire("PLAYER_LOGIN")
local Kit = KaboomKit
Kit.ReportError({ msg = "Core.lua:12: attempt to index nil", stack = "Interface\\AddOns\\KaboomNotes\\Core.lua:12: in function <x>\n[C]: ?" }, "Laden", "KaboomNotes", true)
Kit.ReportError({ msg = "zweiter", stack = "" }, "Klick", "KaboomLooter", true)
local t = Kit.ErrorText(Kit.Errors()[2])
print(t)
assert(t:find("attempt to index nil", 1, true) and t:find("KaboomNotes\\Core.lua:12", 1, true))
hub:Show("Fehler")
-- Kopierfeld und Zeilen finden
local copyEdit, rows = nil, {}
for _, o in ipairs(M.objs) do
	if o._type == "EditBox" and o._props and o._props.MultiLine then copyEdit = copyEdit or o end
	if o.item and o.head then rows[#rows + 1] = o end
end
print("Zeilen", #rows, "Kopierfeld", copyEdit ~= nil)
local function txt() return copyEdit and copyEdit:GetText() end
print("vorher:", txt())
local r = rows[2]
r:GetScript("OnMouseUp")(r, "LeftButton")
print("nach Klick:", txt())
assert(txt():find(r.item.msg, 1, true))
for _, o in ipairs(M.objs) do
	if o._type == "Button" and o.GetText and o:GetText() == "Alle kopieren" then o:GetScript("OnClick")(o) end
end
print("alle:", txt())
assert(txt():find("zweiter", 1, true) and txt():find("attempt", 1, true))
print("ok")
