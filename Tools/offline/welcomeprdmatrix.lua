-- The welcome window's Cinematic layout and Shoulder Cam together, by whose
-- the game's personal resource display is (the audit kit's matrix,
-- Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/welcomeprdmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomeprdmatrix.lua forever --base <ref>
-- The user 2026-12-13: "a lot of people are getting confused by the shoulder
-- cam layout if they don't use PRD". The rule (Profiles/Welcome.lua's
-- ApplyLayout, ns.OwnPrdOn): the Shoulder Cam's layout, the display in place
-- of your portrait, only for a player who has the display on themselves. Off,
-- or on only because a profile of ours turned it on (ours): the Cinematic
-- layout's own and your portrait, the display never turned on. Frames follow
-- you either way. Text on You never turned on by either.
-- A fresh load per cell, the two switched on in either order, then the one
-- switched on last off and on again, then both off. Each cell: the pair on >
-- the pair again > both off, as "Edit Mode layout, who fights bring up, the
-- game's setting, Frames follow you, Text on You".
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"

local function Load(own)
	local self = own == "off" and "0" or "1"
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		rawset(_G, "CinematicDB", nil)
		rawset(_G, "CinematicCharDB", nil)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
		local was = GetCVar
		rawset(_G, "GetCVar", function(name) if name == "nameplateShowSelf" then return self end return was(name) end)
		rawset(_G, "SetCVar", function(name, v) if name == "nameplateShowSelf" then self = tostring(v) end end)
	end)
	ns.db.gameSettingsNoticeSeen = true
	ns.db.shoulderCamNoticed = true -- (the Shoulder Cam's box agreed before: no ask)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	rawset(_G, "NamePlateSetupOptions", rawget(_G, "NamePlateSetupOptions") or { healthBarHeight = 16.25,
		healthBarFontHeight = 17.5, castBarHeight = 7.5, castIconHeight = 12.5, castBarFontHeight = 12.5,
		useClassicHealthBar = false, verticalScale = 1.25 })
	rawset(_G, "NamePlateConstants", rawget(_G, "NamePlateConstants") or { SELECTED_BORDER_OFFSETS = { topLeftX = -3,
		topLeftY = 2, bottomRightX = 0, bottomRightY = 2 } })
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.Click = function(frame, button)
		local fn = frame:GetScript("OnClick")
		if fn then fn(frame, button or "LeftButton") end
	end
	InCombatLockdown = function() return false end
	ns.ShowPopup = function() end
	ns.AskModulesReload = function() return true end
	ns.Print = function() end
	return ns
end
local function Flip(ns, key) ns.WelcomeForever.Rows()[key].control:Click() end
local function State(ns)
	local db = ns.db
	-- (Fights bring up the display only where the game has it on.)
	local prd = ns.IsCombatShowOn("prd") and GetCVar("nameplateShowSelf") == "1"
	local portrait = ns.IsCombatShowOn("player")
	local kept = db.prHealthPlayer == 1 and db.prPowerPlayer == 1
	return ("%s, %s%s, setting %s, follow %s, text %s"):format(
		(db.editModeLayout or "") == "" and "yours" or db.editModeLayout,
		prd and portrait and "both" or prd and "PRD" or portrait and "portrait" or "neither",
		kept == portrait and "" or " (kept up unlike fights)", GetCVar("nameplateShowSelf"),
		db.shoulderCamFrames and "on" or "off", db.selfTextStyle and "on" or "off")
end

local retail = client == "retail"
local CINE = retail and "yours" or "Retail Inspired"
local OVER = retail and "yours" or "Shoulder Cam"
local TEXT = "off" -- (not the window's to turn on, the user 2026-12-13)
local PRD_PAIR = OVER .. ", PRD, setting 1, follow on, text " .. TEXT
local PLAIN_PAIR = CINE .. ", portrait, setting 0, follow on, text " .. TEXT
-- (Your own display, with the pair off: both up, your choice, 2026-12-10.)
local OWN_OFF = "yours, both, setting 1, follow off, text off"
local PLAIN_OFF = "yours, portrait, setting 0, follow off, text off"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "welcome-prd",
	fixed = { client = client },
	dims = {
		{ "prd", { "off", "own", "ours" } },
		{ "last", { "layout", "shoulder" } }, -- (the one switched on second)
	},
	cell = function(c)
		local ns = Load(c.prd)
		ns.WelcomeForever.Show()
		local first = c.last == "layout" and "shoulder" or "layout"
		if c.prd == "ours" then
			-- (The pair as it was made before 2026-12-13: our layout, the display turned on by it.)
			Flip(ns, first)
			Flip(ns, c.last)
			ns.ProfileSwitchMarks().prdTurnedOn = true
			Flip(ns, c.last)
			Flip(ns, first)
		end
		local seen = {}
		Flip(ns, first)
		Flip(ns, c.last)
		seen[1] = State(ns)
		Flip(ns, c.last)
		Flip(ns, c.last)
		seen[2] = State(ns)
		Flip(ns, c.last)
		Flip(ns, first)
		seen[3] = State(ns)
		return table.concat(seen, " > ")
	end,
	pins = {
		{ "prd=own", PRD_PAIR .. " > " .. PRD_PAIR .. " > " .. OWN_OFF },
		{ "prd=off", PLAIN_PAIR .. " > " .. PLAIN_PAIR .. " > " .. PLAIN_OFF },
		{ "prd=ours", PLAIN_PAIR .. " > " .. PLAIN_PAIR .. " > " .. PLAIN_OFF },
	},
})
-- luacheck: pop
