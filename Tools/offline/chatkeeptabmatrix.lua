-- Keep the chat tab picked (chatKeepTab, UI/ChatCopy.lua) at login, every
-- state (the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/chatkeeptabmatrix.lua [forever|retail] < /dev/null
-- Window 5 ("Cinespam", docked) was picked last session. Then a login: the
-- tick on or off, the Quality of life page on or off, window 5 as it was,
-- renamed or closed since, and the game's windows docked before
-- PLAYER_LOGIN or only at a later UPDATE_CHAT_WINDOWS (the game picks
-- window 1 as it docks it, FloatingChatFrame.lua:523). After it, tab 3 is
-- clicked. Each cell: the tab picked after the login, then what's saved
-- after the click.
-- The rule (2026-12-10): tick and page on, window 5 still there and docked
-- = picked again; anything else = the game's window 1. A click is saved
-- only with the tick and page on; the tick off wipes what's saved.

-- luacheck: globals GENERAL_CHAT_DOCK FCF_SelectDockFrame FCFDock_SelectWindow FCFDock_GetSelectedWindow
-- luacheck: globals GetChatWindowInfo NUM_CHAT_WINDOWS hooksecurefunc

local client = arg and arg[1] or "forever"
local chatInfo = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		rawset(tbl, name, function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end)
	end
	-- (Quality of Life loaded: a fresh install leaves it out, Modules.lua.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	NUM_CHAT_WINDOWS = 10
	GENERAL_CHAT_DOCK = { selected = nil }
	function FCFDock_SelectWindow(dock, chatFrame) dock.selected = chatFrame end
	function FCFDock_GetSelectedWindow(dock) return dock.selected end
	function FCF_SelectDockFrame(chatFrame) FCFDock_SelectWindow(GENERAL_CHAT_DOCK, chatFrame) end
	function GetChatWindowInfo(id)
		local info = chatInfo[id]
		if not info then return "" end
		return info.name, 14, 0, 0, 0, 1, true, false, info.docked
	end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

local windows = {}
for id = 1, 5 do
	-- (Frames of their own: the stand-in's ChatFrameN globals are one stub.)
	local frame = wow.CreateFrame("Frame", nil, UIParent)
	rawset(frame, "GetID", function() return id end)
	rawset(_G, "ChatFrame" .. id, frame)
	windows[id] = frame
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "chat-keep-tab-login",
	fixed = { client = client },
	dims = {
		{ "tick", { "on", "off" } },
		{ "page", { "on", "off" } },
		{ "tab", { "kept", "renamed", "closed" } },
		{ "docked", { "before login", "after login" } },
	},
	cell = function(c)
		db.chatKeepTab = c.tick == "on"
		db.handleQuality = c.page == "on"
		ns.chardb.chatTab = { id = 5, name = "Cinespam" }
		for id = 1, 5 do
			chatInfo[id] = { name = id == 1 and "General" or ("Tab" .. id), docked = true }
			rawset(windows[id], "isDocked", nil)
		end
		chatInfo[5].name = c.tab == "renamed" and "Other" or "Cinespam"
		if c.tab == "closed" then chatInfo[5] = { name = "", docked = false } end
		GENERAL_CHAT_DOCK.selected = nil
		-- (The game's docking: every docked window, window 1 picked as it's docked.)
		local function Dock()
			for id = 1, 5 do
				if chatInfo[id].docked then
					rawset(windows[id], "isDocked", true)
					if id == 1 then FCFDock_SelectWindow(GENERAL_CHAT_DOCK, windows[1]) end
				end
			end
		end
		ns.ChatTabResetLogin()
		if c.docked == "before login" then Dock() end
		wow.Fire("PLAYER_LOGIN")
		if c.docked == "after login" then
			Dock()
			wow.Fire("UPDATE_CHAT_WINDOWS")
		end
		wow.Fire("PLAYER_ENTERING_WORLD", true, false)
		local picked = "none"
		for id = 1, 5 do
			if GENERAL_CHAT_DOCK.selected == windows[id] then picked = "ChatFrame" .. id end
		end
		FCF_SelectDockFrame(windows[3])
		local saved = ns.chardb.chatTab
		return ("picked=%s saved=%s"):format(picked,
			saved and ("" .. tostring(saved.id)) or "none")
	end,
	pins = {
		{ "tick=on page=on tab=kept", "picked=ChatFrame5 saved=3" },
		{ "tick=on page=on tab=renamed", "picked=ChatFrame1 saved=3" },
		{ "tick=on page=on tab=closed", "picked=ChatFrame1 saved=3" },
		{ "tick=on page=off", "picked=ChatFrame1 saved=5" },
		{ "tick=off", "picked=ChatFrame1 saved=none" },
	},
})
