-- The welcome window's Text on You with the Cinematic layout and the
-- Shoulder Cam (Profiles/Welcome.lua's OldSelfTextOff), across profiles (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix cards
-- Tools/audits/2026-12-09-welcome-selftext-profile.md and
-- 2026-12-13-welcome-selftext-not-turned-on.md):
--   python -I Tools/offline/run.py Tools/offline/welcomeselftextmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomeselftextmatrix.lua forever --base <ref>
-- WoW Forever only (retail has no Text on You). Each cell a fresh load, the
-- game settings agreed. A profile of your own, "Mine B", made first with
-- Text on You on or off; back on the first profile, Text on You on (yours)
-- or off; the window's Cinematic layout and Shoulder Cam on. "window": then
-- on and marked, as v2.1.49 to v2.1.55 saved it when the pair went on. Then,
-- on the same profile, on Mine B, or on Mine B and back again, the layout
-- switched off and on again. Each cell: the live profile's Text on You with
-- the pair on > the layout off > on again ("on"/"off").
-- The rule (the user 2026-12-13): the window never turns it on. Off with the
-- pair only where an old version's window turned it on, on that profile; a
-- page you turned on yourself, on any profile, stays.
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")

local function Load()
	local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
		rawset(_G, "CinematicDB", nil)
		rawset(_G, "CinematicCharDB", nil)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
	end)
	ns.db.gameSettingsNoticeSeen = true -- (agreed before: no page 0)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	rawset(_G, "NamePlateSetupOptions", rawget(_G, "NamePlateSetupOptions") or { healthBarHeight = 16.25,
		healthBarFontHeight = 17.5, castBarHeight = 7.5, castIconHeight = 12.5, castBarFontHeight = 12.5,
		useClassicHealthBar = false, verticalScale = 1.25 })
	rawset(_G, "NamePlateConstants", rawget(_G, "NamePlateConstants") or { SELECTED_BORDER_OFFSETS = { topLeftX = -3,
		topLeftY = 2, bottomRightX = 0, bottomRightY = 2 } })
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.SetAlpha = function(self, a) rawset(self, "_alpha", a) end
	wow.Methods.GetAlpha = function(self) return rawget(self, "_alpha") or 1 end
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
local function Flip(ns, key) ns.WelcomeForever.Rows()[key].control:Click() end

Matrix.Run({
	name = "welcome-selftext-profile",
	fixed = { client = "forever" },
	dims = {
		{ "yours", { "on", "off", "window" } }, -- (Text on You on the first profile: yours, off, an old version's window's)
		{ "b", { "on", "off" } }, -- (Text on You on Mine B)
		{ "off", { "same", "b", "back" } }, -- (where the pair goes off: the first profile, Mine B, B and back)
	},
	cell = function(c)
		local ns = Load()
		local db = ns.db
		if not ns.SetProfile(ns.ActiveProfile()) then return "no profile" end
		local first = ns.ActiveProfile()
		if not ns.NewProfile("Mine B") then return "no Mine B" end
		db.selfTextStyle = c.b == "on"
		ns.SetProfile(first)
		db.selfTextStyle = c.yours == "on"
		ns.WelcomeForever.Show()
		Flip(ns, "layout")
		Flip(ns, "shoulder")
		StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER.OnAccept()
		first = ns.ActiveProfile() -- (the window's first switch on a built-in makes a profile of your own)
		if c.yours == "window" then
			db.selfTextStyle, db.welcomeSelfTextOn, db.welcomeSelfTextProfile = true, true, first
		end
		local function Now() return db.selfTextStyle == true and "on" or "off" end
		local seen = { Now() }
		if c.off ~= "same" then ns.SetProfile("Mine B") end
		if c.off == "back" then ns.SetProfile(first) end
		Flip(ns, "layout")
		seen[2] = Now()
		Flip(ns, "layout")
		seen[3] = Now()
		return table.concat(seen, " > ")
	end,
	pins = {
		{ "off=same yours=on", "on > on > on" },
		{ "off=same yours=off", "off > off > off" }, -- (the pair never turns it on)
		{ "off=same yours=window", "on > off > off" }, -- (an old version's: off with the pair, as then)
		{ "off=back yours=on", "on > on > on" },
		{ "off=back yours=off", "off > off > off" },
		{ "off=back yours=window", "on > off > off" }, -- (back on the profile it turned it on on)
		{ "off=b b=on yours=on", "on > on > on" }, -- (yours, on Mine B: stays)
		{ "off=b b=on yours=off", "off > on > on" },
		{ "off=b b=on yours=window", "on > on > on" },
		{ "off=b b=off yours=on", "on > off > off" },
		{ "off=b b=off yours=off", "off > off > off" },
		{ "off=b b=off yours=window", "on > off > off" },
	},
})
-- luacheck: pop
