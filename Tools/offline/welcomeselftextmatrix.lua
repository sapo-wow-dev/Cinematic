-- The welcome window's Text on You with the Cinematic layout and the
-- Shoulder Cam (Profiles/Welcome.lua's SelfTextWith), across profiles (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-welcome-selftext-profile.md):
--   python -I Tools/offline/run.py Tools/offline/welcomeselftextmatrix.lua < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomeselftextmatrix.lua forever --base <ref>
-- WoW Forever only (retail has no Text on You). Each cell a fresh load, the
-- game settings agreed. A profile of your own, "Mine B", made first with
-- Text on You on or off; back on the first profile, Text on You on (yours)
-- or off; the window's Cinematic layout and Shoulder Cam on (the window turns
-- Text on You on if it's off). Then, on the same profile, on Mine B, or on
-- Mine B and back again, the layout switched off. Each cell: the live
-- profile's Text on You after it ("on"/"off").
-- The rule: off with the pair only where this window turned it on, on that
-- profile; a page you turned on yourself, on any profile, stays.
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
		{ "yours", { "on", "off" } }, -- (Text on You on the first profile before the pair: yours)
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
		if db.selfTextStyle ~= true then return "the pair didn't turn it on" end
		if c.off ~= "same" then ns.SetProfile("Mine B") end
		if c.off == "back" then ns.SetProfile(first) end
		Flip(ns, "layout")
		return db.selfTextStyle == true and "on" or "off"
	end,
	pins = {
		{ "off=same yours=on", "on" },
		{ "off=same yours=off", "off" }, -- (the window's: off with the pair)
		{ "off=back yours=on", "on" },
		{ "off=back yours=off", "off" }, -- (back on the profile it turned it on on)
		{ "off=b b=on", "on" }, -- (yours, on Mine B: stays)
		{ "off=b b=off", "off" },
	},
})
-- luacheck: pop
