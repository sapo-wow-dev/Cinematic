-- Roll Vision's Popup location (rollPlace) after its default went from Under
-- the rolls ("down") to Right on 2026-12-11, every way a player's settings
-- come back (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-roll-place-default.md):
--   python -I Tools/offline/run.py Tools/offline/rollplacedefaultmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rollplacedefaultmatrix.lua forever --base <ref>
-- saved: what the settings from before hold: none (it was the default, so left
-- out), a place, or the two ticks from before the setting (v2.0.86 and older).
-- path: how they come back. The real update steps run (ns.RunMigrations) and
-- the real switch, Reset, restore, login and import; each cell is the live
-- setting after it.
-- The rule: from before and none = Under, as it was then; a saved place always
-- stays; a new install, a profile picked fresh, and one saved or shared after
-- the update with none = the default: Under again since 2026-12-21, when the
-- card became part of the drop popup (saved "right" written for who had it).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
pcall(ns.SetProfile, "Cinema")

local SAVED = {
	none = {}, down = { rollPlace = "down" }, right = { rollPlace = "right" }, left = { rollPlace = "left" },
	separate = { rollPlace = "separate" }, tickapart = { rollSeparate = true }, tickbeside = { rollBeside = true },
}
-- (The settings from before: theirs, and one more so none's empty.)
local function Saved(c)
	local t = { rollMaxPanels = 3 }
	for k, v in pairs(SAVED[c.saved]) do t[k] = v end
	return t
end
-- A login's update on saved settings from before (or a new install's).
local function Update(new)
	local was = ns.newInstall
	ns.newInstall = new or false
	ns.db.rollPlaceOldV1 = nil
	ns.RunMigrations()
	ns.newInstall = was
end
local function Switch(name)
	local _, err = pcall(ns.SetProfile, name)
	if ns.ActiveProfile() ~= name then error("not loaded: " .. tostring(err), 0) end
end

local n = 0
local Path = {}
-- The live settings (none there: from before v2.0.87), then the login's defaults.
local function Live(c, new)
	local db = ns.db
	db.rollPlace = nil
	for k, v in pairs(SAVED[c.saved]) do db[k] = v end
	Update(new)
	if db.rollPlace == nil then db.rollPlace = ns.ProfileBase().rollPlace end -- (Core.lua, at login)
end
function Path.live(c) Live(c) end
function Path.newinstall(c) Live(c, true) end
function Path.profile(c, name)
	ns.db.profiles[name] = Saved(c)
	Update()
	Switch(name)
end
function Path.builtin(c)
	ns.db.profiles["Subtle"] = Saved(c)
	Update()
	Switch("Subtle")
end
function Path.character(c, name)
	ns.db.profiles[name] = Saved(c)
	Update()
	CinematicCharDB = ns.chardb or CinematicCharDB or {}
	CinematicCharDB.profile = name
	ns.InitProfiles()
	if ns.ActiveProfile() ~= name then error("not loaded", 0) end
end
-- (A reset point from before; another place picked since; Reset.)
function Path.point(c, name)
	ns.db.profiles[name] = Saved(c)
	ns.db.profileResetPoints = { [name] = Saved(c) }
	Update()
	Switch(name)
	ns.db.rollPlace = "left"
	ns.ResetProfile()
end
function Path.backup(c, name)
	ns.db.profiles[name] = {}
	ns.db.profileBackups = { [name] = { { time = time(), version = "2.1.52", why = "daily", settings = Saved(c) } } }
	Update()
	if not ns.RestoreBackup(name, 1) then error("not restored", 0) end
end
function Path.deleted(c, name)
	ns.db.deletedProfiles = { { name = name, time = time(),
		backups = { { time = time(), version = "2.1.52", why = "delete", settings = Saved(c) } } } }
	Update()
	if not ns.RestoreDeleted(1) then error("not restored", 0) end
end
-- (A code from v2.1.52, from before codes were dated, and one made now.)
local function Import(name, code)
	local read, why = ns.ReadSharedProfile(code)
	if not read then error("not read: " .. tostring(why), 0) end
	ns.AddSharedProfile(name, read.settings)
	if ns.ActiveProfile() ~= name then error("not added", 0) end
end
local function OldCode(c, since)
	return ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = Saved(c) })
end
function Path.code2152(c, name) Import(name, OldCode(c, 20261211)) end
function Path.codeold(c, name) Import(name, OldCode(c, nil)) end
function Path.codenow(c, name)
	ns.db.profiles["Maker"] = Saved(c)
	Import(name, ns.ExportProfile("Maker", true))
end
-- (Saved after the update, none = the new default; and the update doesn't run twice.)
function Path.after(c, name)
	Update()
	ns.db.profiles[name] = Saved(c)
	ns.RunMigrations()
	Switch(name)
end
-- (No copy of it yet: picked fresh, or Reset with no reset point.)
function Path.fresh()
	Update()
	Switch("Subtle")
end
function Path.reset(c, name)
	ns.db.profiles[name] = Saved(c)
	Update()
	Switch(name)
	ns.ResetProfile()
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "roll-place-default",
	fixed = { client = client },
	dims = {
		{ "saved", { "none", "down", "right", "left", "separate", "tickapart", "tickbeside" } },
		{ "path", { "live", "newinstall", "profile", "builtin", "character", "point", "backup", "deleted",
			"code2152", "codeold", "codenow", "after", "fresh", "reset" } },
	},
	cell = function(c)
		n = n + 1
		if ns.chardb then ns.chardb.profile = nil end
		ns.db.profile = "Cinema"
		Switch("Cinema")
		local db = ns.db
		db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles = {}, nil, nil, nil
		db.rollPlace, db.rollSeparate, db.rollBeside = ns.DEFAULTS.rollPlace, nil, nil
		Path[c.path](c, "Mine" .. n)
		return tostring(ns.db.rollPlace)
	end,
	pins = {
		-- (From before: none was Under; a place stays; the old ticks are what they said.)
		{ "saved=none", "down" },
		{ "saved=down", "down" },
		{ "saved=right", "right" },
		{ "saved=left", "left" },
		{ "saved=separate", "separate" },
		{ "saved=tickapart", "separate" },
		{ "saved=tickbeside", "right" },
		-- (A new install, and one saved or shared after the update: none is
		-- the default, Under again since 2026-12-21 with the Classic card. The
		-- old ticks aren't settings there: none. The live settings' and, at a
		-- login, a saved profile's are turned over by the older step.)
		{ "saved=none path=newinstall", "down" },
		{ "saved=none path=after", "down" },
		{ "saved=none path=codenow", "down" },
		{ "saved=tickapart path=codenow", "down" },
		{ "saved=tickbeside path=codenow", "down" },
		-- (Fresh, or Reset with no reset point: the default.)
		{ "path=fresh", "down" },
		{ "path=reset", "down" },
	},
})
os.exit((cells.fails or 0) == 0 and 0 or 1)
-- luacheck: pop
