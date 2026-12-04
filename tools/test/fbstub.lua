-- Minimaler Ersatz für Core.lua (FB), damit einzelne Dateien von Kaboom Capital allein getestet werden können.
local M = MOCK
local FB = { handlers = {}, listeners = {}, printed = {} }
ScalableLoot = FB
function FB:On(ev, fn) self.handlers[ev] = self.handlers[ev] or {} table.insert(self.handlers[ev], fn) end
function FB:Listen(msg, fn) self.listeners[msg] = self.listeners[msg] or {} table.insert(self.listeners[msg], fn) end
function FB:Fire(msg, ...) for _, fn in ipairs(self.listeners[msg] or {}) do fn(...) end end
function FB.Event(ev, ...) for _, fn in ipairs(FB.handlers[ev] or {}) do fn(...) end end
function FB.NormName(s) return (tostring(s or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
function FB.ItemName(id) local it = M.items[id] return it and it.name end
function FB.ParseItem(s) if type(s) == "number" then return s end local id = s and tostring(s):match("item:(%d+)") return id and tonumber(id) end
function FB.CharKey() return (M.player or "Testa") .. " - " .. (M.realm or "Testrealm") end
FB.analyse = {}
function FB:Analyse() return self.analyse end
function FB.Print(fmt, ...) table.insert(FB.printed, select("#", ...) > 0 and fmt:format(...) or fmt) end
function FB.Call(where, fn, ...) return fn(...) end
FB.R = { trades = {}, seenMail = {}, chars = {} }
FB.opt = { trades = { mode = "merge", exclude = {} } }
return FB
