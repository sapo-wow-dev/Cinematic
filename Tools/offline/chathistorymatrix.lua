-- Chat history at login by its tick (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-chat-history-page.md):
--   python -I Tools/offline/run.py Tools/offline/chathistorymatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/chathistorymatrix.lua forever --base <ref>
-- A saved line from the last session, then the login with Keep chat history
-- ticked or not. Each cell: whether
-- the line was shown again in the chat window and whether it's still saved.
-- The rule: the tick off wipes it. (No page switch over it since 2026-12-28.)
local client = arg and arg[1] or "forever"
-- (Quality of Life loaded: a new install starts without it since 2026-12-09, Modules.lua's OFF_FOR_NEW.)
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local db = ns.db
local shown
local frame = _G.ChatFrame1 or wow.CreateFrame("Frame", "ChatFrame1", UIParent)
rawset(frame, "AddMessage", function(_, text) if text == "a line from last time" then shown = true end end)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "chat-history-login",
	fixed = { client = client },
	dims = {
		{ "tick", { "on", "off" } },
	},
	cell = function(c)
		shown = false
		ns.chardb.chatHistory = { [1] = { { time(), "a line from last time" } } }
		db.chatHistory = c.tick == "on"
		db.handleQuality = true -- (v2.1.78's page switch, off to start with there: for a diff against that code; nothing reads it now.)
		wow.Fire("PLAYER_LOGIN")
		local kept = ns.chardb.chatHistory and ns.chardb.chatHistory[1] and #ns.chardb.chatHistory[1] > 0
		return ("shown=%s kept=%s"):format(shown and "yes" or "no", kept and "yes" or "no")
	end,
	pins = {
		{ "tick=on", "shown=yes kept=yes" },
		{ "tick=off", "shown=no kept=no" },
	},
})
