-- The update that puts the Nameplates rows' looks into saved profiles (Migrations.lua's
-- ns.RowLooksIntoProfiles; the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/rowlookupdatematrix.lua [forever|retail] < /dev/null
-- Until then the looks were in no profile, so the ones in use stayed on whatever was
-- loaded. The rule: after the update a player sees what they saw before it, whatever they
-- load next. So every cell is the same on the old code (no update there) and the new.
-- The states: Style loaded or left out, a look in use or none, a value lying unused in the
-- saved copy or not, and what's loaded after the update: a profile used before, a built-in
-- never used, one saved under its old name, your own, a reset point, a backup, a deleted
-- profile. Each cell: the look after, and whether the profile's own setting came through.
-- luacheck: push ignore 111 112 113

local client = arg and arg[1] or "forever"
local ns, db
local function Start(style)
	ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		_G.CinematicDB = style == "out" and { loadStyle = false } or nil
		_G.CinematicCharDB = nil
	end)
	db = ns.db
	ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)
	for _, name in ipairs({ "RefreshOptions", "BuildManagedList", "RestartTimers", "RefreshTint", "ApplyBubbles",
		"ApplyUnitFrameParts", "RefreshActionBarStyle", "RefreshMinimapStyle", "RefreshQuestTrackerStyle",
		"RefreshInterfaceRecolor", "ApplyShoulderCam", "ApplyWheelSwitches", "ApplyFrameLinks",
		"SplitAddonRows", "Reload" }) do
		if ns[name] then ns[name] = function() end end
	end
end

local KEY, MINE, STALE = "targetArrowLookFont", "marcellus", "skurri"
local OTHER = "combatFadeDelay" -- (any plain setting: the profile's own)
local now
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "row-look-update",
	fixed = { client = client },
	dims = {
		{ "style", { "in", "out" } },
		{ "look", { "set", "none" } },
		{ "saved", { "clean", "stale" } },
		{ "load", { "used", "unused", "renamed", "own", "point", "backup", "deleted" } },
	},
	cell = function(c)
		if now ~= c.style then
			now = c.style
			Start(now)
			assert(ns.ModuleLoaded("style") == (now == "in"), "Style loaded")
			for key, value in pairs(ns.DEFAULTS) do
				if key:find("Delay$") and type(value) == "number" and (ns.DEFAULTS[OTHER] == nil) then OTHER = key end
			end
		end
		local mark = ns.DEFAULTS[OTHER] + 3
		local function Copy()
			return { [OTHER] = mark, [KEY] = c.saved == "stale" and STALE or nil }
		end
		-- (As a player's settings before the update: on Balanced.)
		db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles = {}, {}, {}, {}
		db.profile, db.liveProfile, db.profileChosen, db.offUntilPicked = "Balanced", "Balanced", true, nil
		ns.chardb.profile = nil
		db[KEY], db[OTHER] = c.look == "set" and MINE or nil, ns.DEFAULTS[OTHER]
		local to = "Subtle"
		if c.load == "used" then db.profiles.Subtle = Copy()
		elseif c.load == "renamed" then db.profiles["VFX Only"] = Copy()
		elseif c.load == "own" then db.profiles.Mine = Copy() to = "Mine"
		elseif c.load == "point" then db.profileResetPoints.Balanced = Copy()
		elseif c.load == "backup" then db.profileBackups.Balanced = { { time = 1, settings = Copy() } }
		elseif c.load == "deleted" then
			db.deletedProfiles[1] = { name = "Gone", time = 1, backups = { { time = 1, settings = Copy() } } }
		end
		-- The update, where this code has it; then the login's own step.
		if ns.RowLooksIntoProfiles then ns.RowLooksIntoProfiles(db) end
		ns.InitProfiles()
		local done
		if c.load == "point" then done = ns.ResetProfile()
		elseif c.load == "backup" then done = ns.RestoreBackup("Balanced", 1)
		elseif c.load == "deleted" then done = ns.RestoreDeleted(1)
		else done = ns.SetProfile(to) end
		if not done then return "not loaded" end
		local look = db[KEY]
		look = look == nil and "none" or look == MINE and "mine" or look == STALE and "stale" or tostring(look)
		return ("look=%s own=%s"):format(look, db[OTHER] == mark and "kept" or "lost")
	end,
	pins = {
		{ "look=set", "look=mine own=kept" },
		{ "look=none", "look=none own=kept" },
		-- (A built-in never used has nothing of its own saved.)
		{ "look=set load=unused", "look=mine own=lost" },
		{ "look=none load=unused", "look=none own=lost" },
	},
})
-- luacheck: pop
