-- The welcome window's Cinematic layout leaves the nameplates' and your cast
-- bar's looks alone, and puts back the ones an old version's window dressed
-- (Profiles/Welcome.lua's OldLooksOff / LayoutPagesOff: the Style pages Unit
-- Frames, and Nameplates on WoW Forever), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix cards
-- Tools/audits/2026-12-10-welcome-style-pages-settle.md and
-- 2026-12-13-welcome-plate-theme-not-picked.md):
--   python -I Tools/offline/run.py Tools/offline/welcomestylepagesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomestylepagesmatrix.lua forever --base <ref>
-- A fresh load per cell. The looks (look): off, both pages off at the game's
-- theme; "yours", both pages on with Quick Settings' Cinematic theme, picked by
-- you before the layout; "window", the same but marked once the layout is on,
-- as 2026-12-10 to v2.1.55 saved it; "windowedit", that with your own change to
-- each; "otherprofile", marked on a profile you aren't on. Enable Style
-- (styleGeneral) on or off as the layout goes on, and as it goes off; then
-- Enable Style on and the layout on and off once more. Each cell, with the
-- layout on > off > on and off again: each page (uf, plates: 1 on, 0 off) and
-- its theme (+ if edited; retail has none for nameplates), and once off,
-- whether the window's mark is kept.
-- The rule: the layout never turns a page on or picks a theme. One an old
-- version's window did goes back with the layout off, unless you changed it
-- since; when the page can't be turned off yet (Enable Style off), the mark
-- stays, so the next time the layout goes off it does.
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
-- (Retail has no Cinematic layout row since 2026-12-25; players who have it on keep it: written as the row did.)
local function Flip(ns, key)
	local row = ns.WelcomeForever.Rows()[key]
	if key == "layout" and not row then
		return ns.WelcomeForever.Set("layout", ns.WelcomeForever.State().layout ~= "cine")
	end
	row.control:Click()
end
local function Looks(ns)
	local db = ns.db
	local key, edited = ns.CastQuickThemeNow()
	local uf = ("uf=%d/%s%s"):format(db.ufStyle == true and 1 or 0, key, edited and "+" or "")
	local plates = " plates=" .. (db.handlePlateStyle == true and 1 or 0)
	if client == "retail" then return uf .. plates end
	key, edited = ns.PlateQuickThemeNow()
	return uf .. plates .. "/" .. key .. (edited and "+" or "")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "welcome-style-pages",
	fixed = { client = client },
	dims = {
		{ "look", { "off", "yours", "window", "windowedit", "otherprofile" } },
		{ "styleon", { "on", "off" } }, -- (Enable Style as the layout goes on)
		{ "styleoff", { "on", "off" } }, -- (Enable Style as the layout goes off)
	},
	cell = function(c)
		local ns = Load()
		local db = ns.db
		db.ufStyle, db.handlePlateStyle = false, false
		local function Dress()
			db.ufStyle = true
			ns.CastQuickPickTheme("cinematic")
			if client == "retail" then return end
			db.handlePlateStyle = true
			ns.PlateQuickPickTheme("cinematic")
		end
		-- (After the window's first open, which starts a new install's "My setup" from the defaults.)
		ns.WelcomeForever.Show()
		if c.look == "yours" then Dress() end
		db.styleGeneral = c.styleon == "on"
		Flip(ns, "layout")
		if c.look ~= "off" and c.look ~= "yours" then
			Dress()
			local where = c.look == "otherprofile" and "Another profile" or ns.ActiveProfile()
			db.welcomeStyleOn = { ufStyle = where, handlePlateStyle = client ~= "retail" and where or nil }
			if c.look == "windowedit" then
				db.playerCastTimer = true
				if client ~= "retail" then ns.StyleKeyPut("plateCastTimer", true) end
			end
		end
		local seen = { "on: " .. Looks(ns) }
		db.styleGeneral = c.styleoff == "on"
		Flip(ns, "layout")
		seen[2] = ("off: %s mark=%s"):format(Looks(ns), type(db.welcomeStyleOn) == "table" and "y" or "n")
		db.styleGeneral = true
		Flip(ns, "layout")
		Flip(ns, "layout")
		seen[3] = "again: " .. Looks(ns)
		return table.concat(seen, " > ")
	end,
	pins = client == "retail" and {
		{ "look=off", "on: uf=0/game plates=0 > off: uf=0/game plates=0 mark=n > again: uf=0/game plates=0" },
		{ "look=yours",
			"on: uf=1/cinematic plates=0 > off: uf=1/cinematic plates=0 mark=n > again: uf=1/cinematic plates=0" },
		{ "look=window", "on: uf=1/cinematic plates=0 > off: uf=0/game plates=0 mark=n > again: uf=0/game plates=0" },
		{ "look=window styleoff=off",
			"on: uf=1/cinematic plates=0 > off: uf=1/game plates=0 mark=y > again: uf=0/game plates=0" },
		{ "look=windowedit",
			"on: uf=1/cinematic+ plates=0 > off: uf=1/cinematic+ plates=0 mark=n > again: uf=1/cinematic+ plates=0" },
		{ "look=windowedit styleoff=off",
			"on: uf=1/cinematic+ plates=0 > off: uf=1/cinematic+ plates=0 mark=y > again: uf=1/cinematic+ plates=0" },
		{ "look=otherprofile",
			"on: uf=1/cinematic plates=0 > off: uf=1/cinematic plates=0 mark=n > again: uf=1/cinematic plates=0" },
		{ "look=otherprofile styleoff=off",
			"on: uf=1/cinematic plates=0 > off: uf=1/cinematic plates=0 mark=y > again: uf=1/cinematic plates=0" },
	} or {
		-- (Never touched: off, or yours.)
		{ "look=off",
			"on: uf=0/game plates=0/game > off: uf=0/game plates=0/game mark=n > again: uf=0/game plates=0/game" },
		{ "look=yours", "on: uf=1/cinematic plates=1/cinematic > off: uf=1/cinematic plates=1/cinematic mark=n"
			.. " > again: uf=1/cinematic plates=1/cinematic" },
		-- (An old version's window's: the game's with the layout off, and not back on with it.)
		{ "look=window", "on: uf=1/cinematic plates=1/cinematic > off: uf=0/game plates=0/game mark=n"
			.. " > again: uf=0/game plates=0/game" },
		-- (Enable Style off: the pages can't be settled yet, the mark stays; the next off does it.)
		{ "look=window styleoff=off", "on: uf=1/cinematic plates=1/cinematic > off: uf=1/game plates=1/game mark=y"
			.. " > again: uf=0/game plates=0/game" },
		-- (Changed since: yours.)
		{ "look=windowedit", "on: uf=1/cinematic+ plates=1/cinematic+ > off: uf=1/cinematic+ plates=1/cinematic+ mark=n"
			.. " > again: uf=1/cinematic+ plates=1/cinematic+" },
		{ "look=windowedit styleoff=off", "on: uf=1/cinematic+ plates=1/cinematic+ > off: uf=1/cinematic+ "
			.. "plates=1/cinematic+ mark=y > again: uf=1/cinematic+ plates=1/cinematic+" },
		-- (Dressed on another profile: this one's left.)
		{ "look=otherprofile", "on: uf=1/cinematic plates=1/cinematic > off: uf=1/cinematic plates=1/cinematic mark=n"
			.. " > again: uf=1/cinematic plates=1/cinematic" },
		{ "look=otherprofile styleoff=off", "on: uf=1/cinematic plates=1/cinematic > off: uf=1/cinematic "
			.. "plates=1/cinematic mark=y > again: uf=1/cinematic plates=1/cinematic" },
	},
})
-- luacheck: pop
