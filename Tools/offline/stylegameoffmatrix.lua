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
-- theme picked with the page on, a theme of ours picked, the profile reset,
-- a reset point saved before then Reset (on a profile of your own and on a
-- built-in), a backup saved before restored, a deleted profile from before
-- restored (fix card Tools/audits/2026-12-10-style-game-off-points.md), the
-- update with Enable Style off then on at the next login (card
-- 2026-12-10-style-game-off-style-off.md), a character's own copy from before
-- loaded at login, the account's loaded on unticking Character profile (card
-- 2026-12-10-style-game-off-character.md).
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
	tooltipStyle = { "tooltipBack", "dark" },
	minimapStyle = { "mmSquare", true },
	chatStyle = { "chatLookBack", "none" },
}
local PAGES = { "ufStyle", "prdStyle", "rfStyle", "abStyle", "cdmStyle", "combatTextStyle", "handlePlateStyle",
	"tooltipStyle", "minimapStyle", "chatStyle" }

-- (Combat Text's defaults draw ours: its game's look is every "By" the game's.)
local GAME = { combatTextDamageBy = "game", combatTextHealBy = "game", combatTextPetBy = "game" }
-- (A flat copy: the offline stand-in's CopyTable is a stub.)
local function Copy(t)
	local copy = {}
	for k, v in pairs(t) do copy[k] = v end
	return copy
end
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
		{ "path", { "fresh", "update", "copy", "import", "themegame", "themeours", "reset", "point", "pointbuiltin",
			"backup", "deleted", "styleoff", "character", "account" } },
	},
	cell = function(c)
		n = n + 1
		-- (A character's own profile and the account's from a cell before: back.)
		if ns.chardb then ns.chardb.profile = nil end
		ns.db.profile = "Cinema"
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
		elseif c.path == "styleoff" then
			-- (The update with Enable Style off at that login; turned on, then
			-- the next login.)
			db[c.page] = true
			if changed then db[key] = value end
			db.styleGameOffV1, db.styleGameOffCopiesV1 = nil, true
			local was = ns.newInstall
			ns.newInstall = false
			db.styleGeneral = false
			if ns.StyleGameOffOnce then ns.StyleGameOffOnce() end
			db.styleGeneral = true
			if ns.StyleGameOffOnce then ns.StyleGameOffOnce() end
			ns.newInstall = was
		elseif c.path == "character" or c.path == "account" then
			-- (A copy saved before, pinned on by the update, which another
			-- character's login already finished. character: this character
			-- has it as its own, loaded at login (ns.InitProfiles), then the
			-- login. account: this character on Cinema as its own, the
			-- account's this copy; Character profile unticked.)
			for k, v in pairs(GAME) do mine[k] = mine[k] or v end
			local name = "Mine" .. n
			db.profiles = db.profiles or {}
			db.profiles[name] = mine
			if ns.StyleGameOffForOld then ns.StyleGameOffForOld(db) end
			db.styleGameOffV1, db.styleGameOffCopiesV1 = true, true
			if c.path == "character" then
				CinematicCharDB = ns.chardb or CinematicCharDB or {}
				CinematicCharDB.profile = name
				ns.InitProfiles()
				if ns.StyleGameOffOnce then ns.StyleGameOffOnce() end
			else
				ns.chardb.profile = "Cinema"
				db.profile = name
				ns.SetCharacterProfile(false)
			end
			if ns.ActiveProfile() ~= name then return "not loaded" end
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
		elseif c.path == "point" or c.path == "pointbuiltin" then
			-- (A reset point saved before: the switch left out, as it equalled
			-- the old default; since then the look undone and the page turned
			-- off; then Reset.)
			for k, v in pairs(GAME) do mine[k] = mine[k] or v end
			local name = c.path == "point" and "Mine" .. n or "Cinema"
			db.profiles = db.profiles or {}
			db.profileResetPoints = db.profileResetPoints or {}
			if c.path == "point" then db.profiles[name] = Copy(mine) end
			db.profileResetPoints[name] = Copy(mine)
			if ns.StyleGameOffForOld then ns.StyleGameOffForOld(db) end
			pcall(ns.SetProfile, name)
			db = ns.db
			db[key], db[c.page] = ns.DEFAULTS[key], false
			ns.ResetProfile()
			ns.BumpSettings()
			db = ns.db
			local on = ns.StyleOn(c.page) and "on" or "off"
			local dressed = (ns.StyleOn(c.page) and db[key] == value) and "yes" or "no"
			ns.ForgetResetPoint(name)
			return ("switch=%s dressed=%s"):format(on, dressed)
		elseif c.path == "backup" or c.path == "deleted" then
			-- (A backup saved before, against the defaults: the switch left out
			-- as it equalled the old default. Restored as a new profile.)
			for k, v in pairs(GAME) do mine[k] = mine[k] or v end
			local name = "Mine" .. n
			local list = { { time = time(), version = "2.1.49", why = "daily", settings = Copy(mine) } }
			if c.path == "backup" then
				db.profiles = db.profiles or {}
				db.profiles[name] = {}
				db.profileBackups = db.profileBackups or {}
				db.profileBackups[name] = list
			else
				db.deletedProfiles = db.deletedProfiles or {}
				table.insert(db.deletedProfiles, 1, { name = name, time = time(), backups = list })
			end
			if ns.StyleGameOffForOld then ns.StyleGameOffForOld(db) end
			local new = c.path == "backup" and ns.RestoreBackup(name, 1) or ns.RestoreDeleted(1)
			if not new or ns.ActiveProfile() ~= new then return "not restored" end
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
		-- (Chat Style: no theme has a look for chat, 2026-12-28.)
		{ "path=themegame look=changed page=chatStyle", "switch=on dressed=yes" },
		{ "path=themeours page=chatStyle", "switch=off dressed=no" },
		-- (Combat Text Style was off to start before too: a copy or code
		-- without its switch is off, as it was.)
		{ "page=combatTextStyle path=copy", "switch=off dressed=no" },
		{ "page=combatTextStyle path=import", "switch=off dressed=no" },
		-- (A reset point, a backup or a deleted profile saved before: a page
		-- dressed there comes back on with its look.)
		{ "look=changed path=point", "switch=on dressed=yes" },
		{ "look=changed path=pointbuiltin", "switch=on dressed=yes" },
		{ "look=changed path=backup", "switch=on dressed=yes" },
		{ "look=changed path=deleted", "switch=on dressed=yes" },
		{ "page=combatTextStyle path=point", "switch=off dressed=no" },
		{ "page=combatTextStyle path=pointbuiltin", "switch=off dressed=no" },
		{ "page=combatTextStyle path=backup", "switch=off dressed=no" },
		{ "page=combatTextStyle path=deleted", "switch=off dressed=no" },
		-- (The update with Enable Style off: as the update, once it's on.)
		{ "look=changed path=styleoff", "switch=on dressed=yes" },
		-- (Nameplates "at the game's look" on Cinema, whose base shows your
		-- target's arrow Always: the page draws it, so it stays on. The user
		-- 2026-12-10, card 2026-12-10-style-game-off-plate-marks.md.)
		{ "page=handlePlateStyle look=game path=update", "switch=on dressed=no" },
		{ "page=handlePlateStyle look=game path=themegame", "switch=on dressed=no" },
		{ "page=handlePlateStyle look=game path=pointbuiltin", "switch=on dressed=no" },
		{ "page=handlePlateStyle look=game path=styleoff", "switch=on dressed=no" },
		-- (A character's own copy loaded at login, or the account's on
		-- unticking Character profile: as a profile picked.)
		{ "look=changed path=character", "switch=on dressed=yes" },
		{ "look=changed path=account", "switch=on dressed=yes" },
		{ "page=combatTextStyle path=character", "switch=off dressed=no" },
		{ "page=combatTextStyle path=account", "switch=off dressed=no" },
	},
})
-- luacheck: pop
