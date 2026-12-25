-- The welcome window's Cinematic layout and Shoulder Cam switches and the
-- frames (UI Auto Fade's choice) they leave, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-welcome-shoulder-twin.md):
--   python -I Tools/offline/run.py Tools/offline/welcomeframesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomeframesmatrix.lua forever --base <ref>
-- A fresh load per cell: the frames picked before (Cinema's Almost always
-- (pure), its Shoulder Cam twin (prd), the switch's own two (cinelayout,
-- cinelayoutprd) or Between fights (standard)), the Shoulder Cam on or off
-- before; then the layout switched on, the Shoulder Cam flipped, the layout
-- switched off. Each cell: the frames after each of the three, "a > b > c".
-- The rule (ProfileChoices.lua, Welcome.lua's ApplyFrames): on keeps Cinema's
-- own or the switch's, whichever's picked, as your portrait's twin (pure,
-- cinelayout); the Shoulder Cam flip changes nothing (2026-12-13: only the
-- camera); off gives Between fights. The player has the personal resource
-- display on themselves here, whom it used to give the twins.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local PARTS = { "cinelayout", "cinelayoutprd", "pure", "prd", "standard" }

local function Load()
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		rawset(_G, "CinematicDB", nil)
		rawset(_G, "CinematicCharDB", nil)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
		-- (The game's personal resource display setting kept as the game keeps it; "1": the player's own.)
		local was, self = GetCVar, "1"
		rawset(_G, "GetCVar", function(name) if name == "nameplateShowSelf" then return self end return was(name) end)
		rawset(_G, "SetCVar", function(name, v) if name == "nameplateShowSelf" then self = tostring(v) end end)
	end)
	ns.db.gameSettingsNoticeSeen = true
	ns.db.shoulderCamNoticed = true -- (the Shoulder Cam's box agreed before: no ask)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	-- (Forever's plate numbers at Large, as welcomeforever.lua: the layout's plate theme reads them.)
	rawset(_G, "NamePlateSetupOptions", rawget(_G, "NamePlateSetupOptions") or { healthBarHeight = 16.25,
		healthBarFontHeight = 17.5, castBarHeight = 7.5, castIconHeight = 12.5, castBarFontHeight = 12.5,
		useClassicHealthBar = false, verticalScale = 1.25 })
	rawset(_G, "NamePlateConstants", rawget(_G, "NamePlateConstants") or { SELECTED_BORDER_OFFSETS = { topLeftX = -3,
		topLeftY = 2, bottomRightX = 0, bottomRightY = 2 } })
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	InCombatLockdown = function() return false end
	ns.ShowPopup = function() end
	ns.AskModulesReload = function() return true end
	ns.Print = function() end
	return ns
end
local function Frames(ns)
	for _, part in ipairs(PARTS) do
		if ns.SlotPartMatches("frames", part) then return part end
	end
	return "other"
end
-- (Retail has no Cinematic layout row since 2026-12-25; players who have it on keep it: written as the row did.)
local function Flip(ns, key)
	local row = ns.WelcomeForever.Rows()[key]
	if key == "layout" and not row then
		return ns.WelcomeForever.Set("layout", ns.WelcomeForever.State().layout ~= "cine")
	end
	row.control:Click()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "welcome-frames",
	fixed = { client = client },
	dims = {
		{ "frames", { "pure", "prd", "cinelayout", "cinelayoutprd", "standard" } },
		{ "shoulder", { "off", "on" } },
	},
	cell = function(c)
		local ns = Load()
		ns.WelcomeForever.Show()
		ns.ApplyPart("frames", c.frames)
		if Frames(ns) ~= c.frames then return "start not " .. c.frames .. ": " .. Frames(ns) end
		if c.shoulder == "on" then Flip(ns, "shoulder") end
		if (ns.db.shoulderCam == true) ~= (c.shoulder == "on") then return "Shoulder Cam not " .. c.shoulder end
		local seen = {}
		Flip(ns, "layout")
		seen[1] = Frames(ns)
		Flip(ns, "shoulder")
		seen[2] = Frames(ns)
		Flip(ns, "layout")
		seen[3] = Frames(ns)
		return table.concat(seen, " > ")
	end,
	pins = {
		{ "frames=pure", "pure > pure > standard" },
		{ "frames=prd", "pure > pure > standard" },
		{ "frames=cinelayout", "cinelayout > cinelayout > standard" },
		{ "frames=cinelayoutprd", "cinelayout > cinelayout > standard" },
		{ "frames=standard", "cinelayout > cinelayout > standard" },
	},
})
-- luacheck: pop
