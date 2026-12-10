-- The welcome window's Cinematic layout and the Style pages it turns on for
-- its looks (Profiles/Welcome.lua's LayoutPagesOn / LayoutPagesOff: Unit
-- Frames, and Nameplates on WoW Forever), every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-welcome-style-pages-settle.md):
--   python -I Tools/offline/run.py Tools/offline/welcomestylepagesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomestylepagesmatrix.lua forever --base <ref>
-- A fresh load per cell, both pages off (their defaults). Enable Style
-- (styleGeneral) on or off as the layout goes on, and as it goes off; then
-- Enable Style on and the layout on and off once more. Each cell:
--   on: the pages after the layout went on (uf, plates: 1 on, 0 off), and
--       whether the settings were bumped and the plates refreshed after the
--       pages went on (bump, plates refreshed: y/n; refresh n/a on retail);
--   off: the pages after it went off, and whether the window's mark is kept;
--   again: the pages after the second on and off.
-- The rule: a page the layout turned on goes off with it while it's still at
-- the game's look; when it can't be turned off yet (Enable Style off), the
-- mark stays, so the next time the layout goes off it does.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"

local function Load()
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		rawset(_G, "CinematicDB", nil)
		rawset(_G, "CinematicCharDB", nil)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
	end)
	ns.db.gameSettingsNoticeSeen = true -- (agreed before: no page 0)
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
local function Flip(ns, key) ns.WelcomeForever.Rows()[key].control:Click() end
local function Pages(db)
	return ("uf=%d plates=%d"):format(db.ufStyle == true and 1 or 0, db.handlePlateStyle == true and 1 or 0)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "welcome-style-pages",
	fixed = { client = client },
	dims = {
		{ "styleon", { "on", "off" } }, -- (Enable Style as the layout goes on)
		{ "styleoff", { "on", "off" } }, -- (Enable Style as the layout goes off)
	},
	cell = function(c)
		local ns = Load()
		local db = ns.db
		db.ufStyle, db.handlePlateStyle = false, false
		ns.WelcomeForever.Show()
		-- (What the settings bump and the plates' refresh saw: the pages as they were then.)
		local bumpSaw, plateSaw
		local bump, plates = ns.BumpSettings, ns.RefreshPlateHealthStyle
		ns.BumpSettings = function(...)
			bumpSaw = Pages(db)
			return bump(...)
		end
		ns.RefreshPlateHealthStyle = function(...)
			plateSaw = db.handlePlateStyle == true
			return plates(...)
		end
		db.styleGeneral = c.styleon == "on"
		bumpSaw, plateSaw = nil, nil
		Flip(ns, "layout")
		local on = Pages(db)
		local seen = { ("on: %s bump=%s plates refreshed=%s"):format(on, bumpSaw == on and "y" or "n",
			client == "retail" and "n/a" or plateSaw and "y" or "n") }
		db.styleGeneral = c.styleoff == "on"
		Flip(ns, "layout")
		seen[2] = ("off: %s mark=%s"):format(Pages(db), type(db.welcomeStyleOn) == "table" and "y" or "n")
		db.styleGeneral = true
		Flip(ns, "layout")
		Flip(ns, "layout")
		seen[3] = "again: " .. Pages(db)
		ns.BumpSettings, ns.RefreshPlateHealthStyle = bump, plates
		return table.concat(seen, " > ")
	end,
	pins = {
		-- (On: both pages on Forever, Unit Frames on retail; bumped and the plates refreshed after.)
		-- (Off with Enable Style on: back off, mark gone; again the same.)
		{ client == "retail" and "" or "client=none",
			"on: uf=1 plates=0 bump=y plates refreshed=n/a > off: uf=0 plates=0 mark=n > again: uf=0 plates=0" },
		{ client == "forever" and "" or "client=none",
			"on: uf=1 plates=1 bump=y plates refreshed=y > off: uf=0 plates=0 mark=n > again: uf=0 plates=0" },
		-- (Off with Enable Style off: the pages can't be settled yet, the mark stays; the next off does it.)
		{ client == "retail" and "styleoff=off" or "client=none",
			"on: uf=1 plates=0 bump=y plates refreshed=n/a > off: uf=1 plates=0 mark=y > again: uf=0 plates=0" },
		{ client == "forever" and "styleoff=off" or "client=none",
			"on: uf=1 plates=1 bump=y plates refreshed=y > off: uf=1 plates=1 mark=y > again: uf=0 plates=0" },
	},
})
-- luacheck: pop
