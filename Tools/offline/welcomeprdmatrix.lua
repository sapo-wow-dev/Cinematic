-- The welcome window's Cinematic layout and Shoulder Cam together, by whose
-- the game's personal resource display is (the audit kit's matrix,
-- Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/welcomeprdmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomeprdmatrix.lua forever --base <ref>
-- The user 2026-12-13: "a lot of people are getting confused by the shoulder
-- cam layout if they don't use PRD", and the same day: one layout only. The
-- rule (Profiles/Welcome.lua's ApplyLayout): the Shoulder Cam switch is only
-- the camera. With the Cinematic layout it's what the layout gives alone: its
-- own layout, your portrait in fights, the display left as you have it (both
-- up with your own on), no Frames follow you: the Follow HUD tab turns that
-- on. Text on You never turned on by either. Then Frames follow you ticked
-- by the player: neither switch turns it off, the rest is as without it.
-- A fresh load per cell, the two switched on in either order, then the one
-- switched on last off and on again, then both off. Each cell: the pair on >
-- the pair again > both off > the Follow HUD and the pair, as "Edit Mode layout, who fights bring up, the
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
-- (Retail has no Cinematic layout row since 2026-12-25; players who have it on keep it: written as the row did.)
local function Flip(ns, key)
	local row = ns.WelcomeForever.Rows()[key]
	if key == "layout" and not row then
		return ns.WelcomeForever.Set("layout", ns.WelcomeForever.State().layout ~= "cine")
	end
	row.control:Click()
end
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
local TEXT = "off" -- (not the window's to turn on, the user 2026-12-13)
-- (Your own display on: its rows as you have them, and your portrait. On
-- Forever the layout's frames leave the display's fight rows down.)
local PRD_PAIR = CINE .. (retail and ", both" or ", portrait") .. ", setting 1, follow on, text " .. TEXT
local PLAIN_PAIR = CINE .. ", portrait, setting 0, follow on, text " .. TEXT
local function Unfollow(pair) return (pair:gsub("follow on", "follow off")) end
-- (Your own display, with the pair off: both up, your choice, 2026-12-10.)
local OWN_OFF = "yours, both, setting 1, follow on, text off"
local PLAIN_OFF = "yours, portrait, setting 0, follow on, text off"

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
		-- (On to start with. The Follow HUD off by the player, then the pair again.)
		ns.db.shoulderCamFrames = false
		Flip(ns, first)
		Flip(ns, c.last)
		seen[4] = State(ns)
		return table.concat(seen, " > ")
	end,
	pins = {
		{ "prd=own", PRD_PAIR .. " > " .. PRD_PAIR .. " > " .. OWN_OFF .. " > " .. Unfollow(PRD_PAIR) },
		{ "prd=off", PLAIN_PAIR .. " > " .. PLAIN_PAIR .. " > " .. PLAIN_OFF .. " > " .. Unfollow(PLAIN_PAIR) },
		{ "prd=ours", PLAIN_PAIR .. " > " .. PLAIN_PAIR .. " > " .. PLAIN_OFF .. " > " .. Unfollow(PLAIN_PAIR) },
	},
})

-- A player both switches put on the old pair before 2026-12-13 (Forever: the
-- Shoulder Cam layout; retail: your own with the display in your portrait's
-- place), their frames sliding. Opening the window changes nothing. Either
-- switch flipped moves them off it: Forever to the Cinematic layout (or your
-- own with the layout switch off), your portrait back in fights, the display
-- only theirs; the slide stays as it was. Each cell: opened > flipped > back.
Matrix.Run({
	name = "welcome-old-pair",
	fixed = { client = client },
	dims = {
		{ "prd", { "off", "own" } },
		{ "flip", { "layout", "shoulder" } },
	},
	cell = function(c)
		local ns = Load(c.prd)
		ns.db.profileChosen, ns.db.offUntilPicked = true, nil
		ns.ApplyPart("layout", retail and "ownprd" or "shoulder")
		ns.ApplyPart("frames", "cinelayoutprd")
		ns.ApplyPart("camera", "all")
		ns.db.shoulderCam, ns.db.shoulderCamFrames, ns.db.cameraModes = true, true, true
		ns.SaveProfile()
		ns.SettingsChanged(true)
		ns.WelcomeForever.Show()
		local W = ns.WelcomeForever.Rows()
		if not (ns.WelcomeForever.State().layout == "cine" and W.shoulder.control.on) then return "the switches don't read it as both on" end
		local seen = { State(ns) }
		Flip(ns, c.flip)
		seen[2] = State(ns)
		Flip(ns, c.flip)
		seen[3] = State(ns)
		return table.concat(seen, " > ")
	end,
	pins = (function()
		local was = (retail and "yours" or "Shoulder Cam") .. ", PRD, setting 1, follow on, text off"
		local function Now(layout, up, setting, text) return ("%s, %s, setting %s, follow on, text %s"):format(layout, up, setting, text) end
		local out = {}
		for _, prd in ipairs({ "off", "own" }) do
			local setting = prd == "own" and "1" or "0"
			local cineUp = retail and prd == "own" and "both" or "portrait"
			local ownUp = prd == "own" and "both" or "portrait"
			out[#out + 1] = { "flip=shoulder prd=" .. prd, was .. " > " .. Now(CINE, cineUp, setting, "off") .. " > "
				.. Now(CINE, cineUp, setting, TEXT) }
			out[#out + 1] = { "flip=layout prd=" .. prd, was .. " > " .. Now("yours", ownUp, setting, "off") .. " > "
				.. Now(CINE, cineUp, setting, TEXT) }
		end
		return out
	end)(),
})
-- luacheck: pop
