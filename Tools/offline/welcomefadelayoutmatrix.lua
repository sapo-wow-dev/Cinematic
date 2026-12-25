-- The welcome window's Auto-hide UI and Cinematic layout switches in every order, with Exit CineMode's "off
-- in dungeons, raids, PvP, groups" ticks on or not (fix card Tools/audits/2026-12-13-welcome-layout-autohide.md):
--   python -I Tools/offline/run.py Tools/offline/welcomefadelayoutmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomefadelayoutmatrix.lua forever --base <ref>
-- A fresh load per cell, then the clicks (F Auto-hide UI, L Cinematic layout, O the window opened again).
-- After each: Auto-hide UI as saved (F+ / F-), the layout switch (L+ / L-), the frames that came with it
-- (cine / own: buffs in fights, the Tooltips page), and BAD for a switch that doesn't say what's saved.
-- The rule (the user 2026-12-13, "cinematic layout seems to apply autohide UI"): only a click on
-- Auto-hide UI changes it, the layout never touches the ticks, and off takes its frames back with it.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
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
-- (Retail has no Cinematic layout row since 2026-12-25; players who have it on keep it: written as the row did.)
local function Flip(ns, key)
	local row = ns.WelcomeForever.Rows()[key]
	if key == "layout" and not row then
		return ns.WelcomeForever.Set("layout", ns.WelcomeForever.State().layout ~= "cine")
	end
	row.control:Click()
end
local SOLO = { "offInDungeons", "offInRaids", "offInPvP", "offInBGs", "offInParty", "offInRaidGroup" }

-- Auto-hide UI as clicked, the layout as clicked: what the rule wants after these clicks.
local function Want(clicks, solo)
	local fade, layout, out = true, false, {}
	for click in clicks:gmatch(".") do
		if click == "F" then fade = not fade elseif click == "L" then layout = not layout end
		out[#out + 1] = ("F%s L%s %s"):format(fade and "+" or "-", layout and "+" or "-", layout and "cine" or "own")
	end
	return table.concat(out, " > ") .. (solo == "on" and " | ticks on" or " | ticks off")
end

local CLICKS = { "L", "LL", "FL", "FLO", "FLL", "FLOL", "FLF", "FLFL", "LF", "LFO", "LFL", "LFOL", "LFF", "LFFL" }
local pins = {}
for _, clicks in ipairs(CLICKS) do
	for _, solo in ipairs({ "off", "on" }) do
		pins[#pins + 1] = { ("clicks=%s solo=%s"):format(clicks, solo), Want(clicks, solo) }
	end
end

dofile("Tools/offline/matrix.lua").Run({
	name = "welcome-fade-layout",
	fixed = { client = client },
	dims = { { "clicks", CLICKS }, { "solo", { "off", "on" } } },
	cell = function(c)
		local ns = Load()
		local db = ns.db
		ns.WelcomeForever.Show()
		-- (Once it's open: opening it puts a new player on a profile of their own, which starts them unticked.)
		for _, key in ipairs(SOLO) do db[key] = c.solo == "on" end
		local seen = {}
		for click in c.clicks:gmatch(".") do
			if click == "O" then ns.WelcomeForever.Show() else Flip(ns, click == "F" and "fade" or "layout") end
			local rows = ns.WelcomeForever.Rows()
			local buffs, tips = ns.IsCombatShowOn("buffs"), db.handleTooltips
			local frames = not buffs and tips and "cine" or buffs and tips == ns.DEFAULTS.handleTooltips and "own" or "mixed"
			seen[#seen + 1] = ("F%s L%s %s%s"):format(db.fadeUI and "+" or "-", ns.WelcomeForever.State().layout == "cine" and "+" or "-", frames,
				rows.fade.control.on ~= db.fadeUI and " BAD" or "")
		end
		local on = 0
		for _, key in ipairs(SOLO) do if db[key] == true then on = on + 1 end end
		return table.concat(seen, " > ") .. (on == #SOLO and " | ticks on" or on == 0 and " | ticks off" or " | ticks " .. on)
	end,
	pins = pins,
})
-- luacheck: pop
