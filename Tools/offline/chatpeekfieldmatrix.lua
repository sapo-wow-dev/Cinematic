-- What the Chat page's "A message shows" line offers, by whose chat it is (the audit kit's matrix, 2026-12-26 checkup):
--   python -I Tools/offline/run.py Tools/offline/chatpeekfieldmatrix.lua [forever|retail] < /dev/null
-- Another addon's chat always brings up the window (ns.ChatPeekLinesOnly, UI/Chat.lua): the switch does nothing there, so
-- it's away, and the window's own parts can be picked whatever it was left at.
-- Each cell: the switch and the parts' chips, there or not.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, whose = ns.db, "game"
ns.ChatIsDefault = function() return whose == "game" end
ns.MakeLazyPages("chatpeekfield")
local P = assert(ns.showPages and ns.showPages["HUD:chat"], "the Chat page is there")
local line = assert(P.lineOf.chatpeek, "its line is there")
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "chat-peek-field-" .. client,
	fixed = { client = client },
	dims = { { "chat", { "game", "addon" } }, { "lines", { "on", "off" } }, { "peek", { "on", "off" } } },
	cell = function(c)
		whose = c.chat
		db.handleChat, db.chatPeek, db.chatPeekLinesOnly = true, c.peek == "on", c.lines == "on"
		ns.BumpSettings()
		P.Open(line, false)
		P.Open(line, true)
		local function Up(key)
			local control = P.controls[key]
			return control ~= nil and control:GetParent():IsShown() and true or false
		end
		return ("switch=%s parts=%s"):format(Up("chatPeekLinesOnly") and "there" or "away", Up("chatPeekTabs") and "there" or "away")
	end,
	expect = function(c)
		-- (The line off: opened, it shows what it has all the same, as every line does.)
		return ("switch=%s parts=%s"):format(c.chat == "game" and "there" or "away",
			(c.chat == "addon" or c.lines == "off") and "there" or "away")
	end,
})
