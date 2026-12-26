-- Say and yell against their speech bubbles (UI/Chat.lua's PeekUnlessBubble): with the old "Not while its bubble shows" on
-- (everyone, unless they'd turned it off) a line waits for its bubble; off, it brings the chat up at once, as it did for that
-- player before its switch went (2026-12-26). The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/bubblewaitmatrix.lua [forever|retail] < /dev/null
-- Each cell: "peeks" (the chat comes up at once) or "waits".
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local bubbles = "1"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local get, bool = GetCVar, GetCVarBool
	GetCVar = function(name) if name == "chatBubbles" then return bubbles end return get(name) end
	GetCVarBool = function(name) if name == "chatBubbles" then return bubbles == "1" end return bool and bool(name) end
end)
local db = ns.db
local function Upvalue(fn, name)
	for i = 1, 200 do
		local key, value = debug.getupvalue(fn, i)
		if not key then return end
		if key == name then return value, i end
	end
end
local Peek = Upvalue(Upvalue(ns.ChatTestFilter, "ChatPeekFilter"), "PeekUnlessBubble")
local peeks = 0
debug.setupvalue(Peek, select(2, Upvalue(Peek, "PeekWindow")), function() peeks = peeks + 1 end)
local waiting = Upvalue(Peek, "waiting")
local frame = wow.CreateFrame("Frame", "BubbleWaitMatrixWindow")
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "bubble-wait-" .. client,
	fixed = { client = client },
	dims = { { "saved", { "none", "on", "off" } }, { "bubbles", { "on", "off" } },
		{ "line", { "SAY", "YELL", "MONSTER_SAY", "MONSTER_YELL", "WHISPER" } } },
	cell = function(c)
		db.chatHideBubbled = ({ on = true, off = false })[c.saved]
		if c.saved == "none" then db.chatHideBubbled = ns.DEFAULTS.chatHideBubbled end
		bubbles = c.bubbles == "on" and "1" or "0"
		peeks = 0
		for i = #waiting, 1, -1 do waiting[i] = nil end
		Peek(frame, "CHAT_MSG_" .. c.line, "hello there", "Someone", "Player-1-00000001")
		return peeks > 0 and "peeks" or #waiting > 0 and "waits" or "nothing"
	end,
	pins = {
		{ "", "waits" },
		{ "bubbles=off", "peeks" },
		{ "line=WHISPER", "peeks" },
		{ "saved=off", "peeks" },
	},
})
