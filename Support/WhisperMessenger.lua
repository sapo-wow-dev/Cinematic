-- Cinematic: Whisper Messenger, your whispers in a messenger window of its
-- own. Its floating icon (with its unread number and the preview of a new
-- whisper, both inside it) is a row on the Addons page, and comes up with the
-- Chat hover group. Its minimap icon is a button on the minimap: it goes with
-- the Addon buttons row, as any addon's. Its window and popups are left alone.
--
-- The icon sets its own alpha, for the mouse, an unread whisper and its
-- transparency setting, so it's hooked: faded, it's ours times its own.
--
-- It's kept up while:
--  * a whisper is unread, as chat is for the game's whisper tabs (the Chat
--    page's Keep chat up until whispers are read). Told by its unread badge
--    being shown: it hands out no total. Its badge off in its settings: no
--    telling, so not kept up;
--  * its window is open: the icon sits in the window's header then, and faded
--    it would leave a hole there.
-- (Notes on the addon: Tools/addon-kit/addons/WhisperMessenger.md.)
local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("Support/WhisperMessenger.lua")
local L = ns.L

local ICON, WINDOW = "WhisperMessengerToggleIcon", "WhisperMessengerWindow"

table.insert(ns.ADDON_FRAMES, {
	key = "wmIcon", addon = "WhisperMessenger", suite = "Whisper Messenger",
	label = "Whisper Messenger icon", short = "Whisper Messenger icon",
	about = L["its floating icon"],
	note = L["Stays up while a whisper is unread, if the Chat page keeps chat up until whispers are read."],
	names = { ICON }, hookAlpha = true,
})

-- Its unread badge: the one child of the icon with a single text of its own
-- (the glow and the lock have none, the preview has three).
local function FindBadge(icon)
	for _, child in ipairs({ icon:GetChildren() }) do
		local texts = 0
		for _, region in ipairs({ child:GetRegions() }) do
			if region:GetObjectType() == "FontString" then texts = texts + 1 end
		end
		if texts == 1 then return child end
	end
end

ns.WhenAddonLoads("WhisperMessenger", function()
	local icon, badge, window
	local function Wake() ns.WakeFramesPass("whisper messenger") end
	local function Watch(frame)
		frame:HookScript("OnShow", Wake)
		frame:HookScript("OnHide", Wake)
	end

	-- (The icon is made as it loads, or once picked in its settings; the
	-- window the first time it's opened. Each looked for till found.)
	local function Find()
		if not icon and type(_G[ICON]) == "table" then
			icon = _G[ICON]
			badge = FindBadge(icon)
			if badge then Watch(badge) end
			-- (It moves into the window's header, and back, with this: seen
			-- at once, the first time the window's opened too.)
			hooksecurefunc(icon, "SetFrameStrata", function()
				if not window then Find() end
				Wake()
			end)
		end
		if not window and type(_G[WINDOW]) == "table" then
			window = _G[WINDOW]
			Watch(window)
		end
	end
	ns.AddScanner(Find)

	-- Asked on each frames pass while it would be faded, so only reads.
	local UNREAD, OPEN = L["Whisper Messenger has an unread whisper"], L["Whisper Messenger's window is open"]
	ns.KEEP_UP[ICON] = function()
		if window and ns.Flag(window:IsShown()) then return OPEN end
		if badge and ns.db.chatUntilWhisperRead and ns.PageOn("handleChat") and ns.Flag(badge:IsShown()) then
			return UNREAD, "Chat", "chatUntilWhisperRead"
		end
	end
end)
