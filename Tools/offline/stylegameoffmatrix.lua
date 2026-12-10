-- The Style hub's Interface pages Off at the game's look (StylePages.lua's
-- STYLE_GAME_OFF and ns.SettleStyleToGame; Migrations.lua's
-- ns.StyleGameOffForOld, ns.StyleGameOffForImport, ns.StyleGameOffOnce;
-- StyleThemes.lua's pick), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-interface-style-game-off.md):
--   python -I Tools/offline/run.py Tools/offline/stylegameoffmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/stylegameoffmatrix.lua forever --base <ref>
-- Each Interface page, its look the game's (its defaults) or one setting of
-- its own changed, reached each way a player gets there: a fresh install, an
-- update (the live settings had the page on), a profile copy saved before
-- (the switch unset there meant on), a shared code from before, The game's
-- theme picked with the page on, a theme of ours picked, the profile reset.
-- Each cell: the page's switch, and whether its own look is drawn (the page on
-- and the changed setting still there).
-- The rule (the user, 2026-12-10): a page at the game's look reads Off; a page
-- you dressed keeps its look (never lost to this); a theme of ours turns its
-- pages on; The game's theme puts every look it reaches back and turns those
-- pages off.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
pcall(ns.SetProfile, "Cinema")

-- One setting of each page's own, changed (the value: not its default, and
-- drawn by the page: its own check says changed).
local CHANGE = {
	ufStyle = { "ufTexture", "flat" },
	prdStyle = { "prdTexture", "flat" },
	rfStyle = { "rfTexture", "flat" },
	abStyle = { "abShape", "round" },
	cdmStyle = { "cdmRingScale", 1.6 },
	combatTextStyle = { "combatTextDamageBy", "ours" },
	handlePlateStyle = { "plateAuraNumbers", false },
	bubblesStyle = { "bubblesBack", "dark" },
	tooltipStyle = { "tooltipBack", "dark" },
	minimapStyle = { "mmSquare", true },
}
local PAGES = { "ufStyle", "prdStyle", "rfStyle", "abStyle", "cdmStyle", "combatTextStyle", "handlePlateStyle",
	"bubblesStyle", "tooltipStyle", "minimapStyle" }

-- (Combat Text's defaults draw ours: its game's look is every "By" the game's.)
local GAME = { combatTextDamageBy = "game", combatTextHealBy = "game", combatTextPetBy = "game" }
-- Every page and its setting back as a fresh install has them (Combat Text's at
-- the game's), The game's theme. (ns.db each time: a profile load can put in another table.)
local function Fresh()
	-- (Every look a theme of ours wrote in a cell before back as the game's.)
	ns.ApplyStyleTheme("game", true)
	local db = ns.db
	for _, page in ipairs(PAGES) do
		local change = CHANGE[page]
		db[change[1]] = ns.DEFAULTS[change[1]]
		db[page] = ns.DEFAULTS[page]
	end
	for key, value in pairs(GAME) do db[key] = value end
	db.styleGeneral, db.styleTheme = true, "game"
	ns.BumpSettings()
end

local n = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-game-off",
	fixed = { client = client },
	dims = {
		{ "page", PAGES },
		{ "look", { "game", "changed" } },
		{ "path", { "fresh", "update", "copy", "import", "themegame", "themeours", "reset" } },
	},
	cell = function(c)
		n = n + 1
		pcall(ns.SetProfile, "Cinema")
		Fresh()
		local db = ns.db
		local key, value = CHANGE[c.page][1], CHANGE[c.page][2]
		if ns.DEFAULTS[c.page] == nil then return "no page here" end
		local changed = c.look == "changed"
		local mine = changed and { [key] = value } or {}
		if c.path == "fresh" then
			if changed then db[key] = value end
		elseif c.path == "update" then
			-- (The live settings from before: every switch written, on.)
			db[c.page] = true
			if changed then db[key] = value end
			db.styleGameOffV1, db.styleGameOffCopiesV1 = nil, true
			local was = ns.newInstall
			ns.newInstall = false
			if ns.StyleGameOffOnce then ns.StyleGameOffOnce() end
			ns.newInstall = was
		elseif c.path == "copy" or c.path == "import" then
			-- (Saved before: the switch left out, as it equalled the old default.)
			local name = "Mine" .. n
			db.profiles = db.profiles or {}
			if c.path == "copy" then
				for k, v in pairs(GAME) do mine[k] = mine[k] or v end
				db.profiles[name] = mine
				if ns.StyleGameOffForOld then ns.StyleGameOffForOld(db) end
			else
				for k, v in pairs(GAME) do mine[k] = mine[k] or v end
				if ns.StyleGameOffForImport then ns.StyleGameOffForImport(mine) end
				db.profiles[name] = mine
			end
			local _, err = pcall(ns.SetProfile, name)
			if ns.ActiveProfile() ~= name then return "not loaded: " .. tostring(err) end
		elseif c.path == "themegame" or c.path == "themeours" then
			if c.path == "themegame" then db[c.page] = true end
			if changed then db[key] = value end
			ns.ApplyStyleTheme(c.path == "themegame" and "game" or "reel", true)
		elseif c.path == "reset" then
			-- (A copy of your own with the page on and dressed, reset: its base's.)
			local name = "Mine" .. n
			db.profiles = db.profiles or {}
			db.profiles[name] = { [c.page] = true }
			if changed then db.profiles[name][key] = value end
			pcall(ns.SetProfile, name)
			ns.ResetProfile()
		end
		ns.BumpSettings()
		db = ns.db
		local on = ns.StyleOn(c.page) and "on" or "off"
		local dressed = (ns.StyleOn(c.page) and db[key] == value) and "yes" or "no"
		return ("switch=%s dressed=%s"):format(on, dressed)
	end,
	pins = {
		-- (At the game's look: off, whichever way.)
		{ "look=game", "switch=off dressed=no" },
		-- (Dressed before the update, saved so, or shared so: kept on, drawn.)
		{ "look=changed path=update", "switch=on dressed=yes" },
		{ "look=changed path=copy", "switch=on dressed=yes" },
		{ "look=changed path=import", "switch=on dressed=yes" },
		-- (A fresh install's page off: a setting changed under it isn't drawn till it's on.)
		{ "look=changed path=fresh", "switch=off dressed=no" },
		-- (A profile reset: its base's, the game's look, off.)
		{ "path=reset", "switch=off dressed=no" },
		-- (The game's theme: every look it reaches back to the game's, the page
		-- off. One it doesn't reach (the ring's size, the minimap's square, the
		-- plates' aura numbers, Combat Text's who draws): kept, on.)
		{ "path=themegame", "switch=off dressed=no" },
		{ "path=themegame look=changed page=cdmStyle", "switch=on dressed=yes" },
		{ "path=themegame look=changed page=minimapStyle", "switch=on dressed=yes" },
		{ "path=themegame look=changed page=handlePlateStyle", "switch=on dressed=yes" },
		{ "path=themegame look=changed page=combatTextStyle", "switch=on dressed=yes" },
		-- (A theme of ours: its pages on, its own look over the setting it
		-- writes; one it doesn't write (the minimap's square, the plates' aura
		-- numbers) kept. The ring's and Combat Text's pages it doesn't turn on.)
		{ "path=themeours", "switch=on dressed=no" },
		{ "path=themeours look=changed page=minimapStyle", "switch=on dressed=yes" },
		{ "path=themeours look=changed page=handlePlateStyle", "switch=on dressed=yes" },
		{ "path=themeours page=cdmStyle", "switch=off dressed=no" },
		{ "path=themeours page=combatTextStyle", "switch=off dressed=no" },
		-- (Combat Text Style was off to start before too: a copy or code
		-- without its switch is off, as it was.)
		{ "page=combatTextStyle path=copy", "switch=off dressed=no" },
		{ "page=combatTextStyle path=import", "switch=off dressed=no" },
	},
})
-- luacheck: pop
