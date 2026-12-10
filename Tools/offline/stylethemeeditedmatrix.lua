-- A theme "with your changes" or not, by the pages' switches (StyleThemes.lua's
-- ns.StyleThemeEdited and EditsOver, read through ns.AddMyStyleTheme with your
-- changes), every state (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-10-style-theme-edited-switches.md):
--   python -I Tools/offline/run.py Tools/offline/stylethemeeditedmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylethemeeditedmatrix.lua forever --base <ref>
-- A theme picked (one of ours, or The game's), then one page's switch on or
-- off: the Minimap's and the Nameplates' (on with a theme of ours since
-- 952d39f4, turned off at the game's look by ns.SettleStyleToGame), and Unit
-- Frames' as it was before.
-- Each cell: whether the theme reads edited, and the switch a theme of yours
-- made from it with your changes would hold ("-": none).
-- The rule (the user, 2026-12-10): the Minimap's and the Nameplates' switches
-- aren't judged: a theme of ours with either page off isn't "with your
-- changes" for that. Unit Frames' is, as before.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
InCombatLockdown = function() return false end
pcall(ns.SetProfile, "Cinema")

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-theme-edited",
	fixed = { client = client },
	dims = {
		{ "theme", { "reel", "game" } },
		{ "page", { "minimapStyle", "handlePlateStyle", "ufStyle" } },
		{ "switch", { "on", "off" } },
	},
	cell = function(c)
		pcall(ns.SetProfile, "Cinema")
		ns.ApplyStyleTheme(c.theme, true)
		local db = ns.db
		db[c.page] = c.switch == "on"
		ns.BumpSettings()
		local edited = ns.StyleThemeEdited() and "yes" or "no"
		local saved = "-"
		local key = ns.AddMyStyleTheme(c.theme, "Matrix", true)
		local store = CinematicDB.styleMyThemes
		if key and store and store.list[#store.list] then
			local value = store.list[#store.list].settings[c.page]
			if value ~= nil then saved = tostring(value) end
			store.list[#store.list] = nil
			if ns.MyStyleThemesChanged then ns.MyStyleThemesChanged() end
		elseif not key then
			saved = "not made"
		end
		return ("edited=%s saved=%s"):format(edited, saved)
	end,
	pins = {
		-- (As the theme has it, or a switch not judged: not edited.)
		{ "", "edited=no saved=-" },
		-- (Unit Frames off on a theme of ours: your change, as before.)
		{ "theme=reel page=ufStyle switch=off", "edited=yes saved=false" },
	},
})
-- luacheck: pop
