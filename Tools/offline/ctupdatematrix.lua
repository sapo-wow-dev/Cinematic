-- The update that puts Combat Text Style's texts' own looks into saved profiles (Migrations.lua's
-- ns.TextLooksIntoProfiles; the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/ctupdatematrix.lua [forever|retail] < /dev/null
-- Until then a text's own look (a miss's word, a school's color) was in no profile, so the one
-- in use stayed on whatever was loaded. The rule: after the update a player sees what they saw
-- before it, whatever they load next: every text cell the same on the old code and the new.
-- A spell's own settings were each profile's already: the update leaves them alone (the
-- profile's own comes through). With Style left out the old code lost those on a switch: the
-- cells that change, declared in card Tools/audits/2026-12-16-ct-cast-profiles.md.
-- The states: Style loaded or left out (from its page), which setting, one in use or none, a
-- value lying in the saved copy or not, and what's loaded after the update.
-- Each cell: the setting after, and whether the profile's own plain setting came through.
-- luacheck: push ignore 111 112 113

local client = arg and arg[1] or "forever"
local ns, db
local kept -- (Style's defaults, as its page keeps them when it's turned off: Modules.lua)
local function Load(saved)
	return dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		_G.CinematicDB = saved
		_G.CinematicCharDB = nil
	end)
end
local function Start(style)
	if style == "out" and not kept then
		Load(nil).SetModuleWanted("style", false)
		kept = CinematicDB.moduleDefaults
	end
	ns = Load(style == "out" and { loadStyle = false, moduleDefaults = kept } or nil)
	db = ns.db
	ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)
	for _, name in ipairs({ "RefreshOptions", "BuildManagedList", "RestartTimers", "RefreshTint", "ApplyBubbles",
		"ApplyUnitFrameParts", "RefreshActionBarStyle", "RefreshMinimapStyle", "RefreshQuestTrackerStyle",
		"RefreshInterfaceRecolor", "ApplyShoulderCam", "ApplyWheelSwitches", "ApplyFrameLinks",
		"SplitAddonRows", "Reload" }) do
		if ns[name] then ns[name] = function() end end
	end
end

local KEYS = { word = "ct_missMiss_Word", color = "ct_spellFire_R", spell = "ct_sp:Fireball_Size" }
local MINES = { word = "Whiff", color = 0.37, spell = 1.37 }
local STALES = { word = "Oops", color = 0.11, spell = 1.11 }
local OTHER = "combatFadeDelay" -- (any plain setting: the profile's own)
local now
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "ct-update",
	fixed = { client = client },
	dims = {
		{ "style", { "in", "out" } },
		{ "setting", { "word", "color", "spell" } },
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
		local KEY, MINE, STALE = KEYS[c.setting], MINES[c.setting], STALES[c.setting]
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
		if ns.TextLooksIntoProfiles then ns.TextLooksIntoProfiles(db) end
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
		-- (A text's look in use stays on whatever is loaded.)
		{ "setting=word look=set", "look=mine own=kept" },
		{ "setting=color look=set", "look=mine own=kept" },
		-- (One lying in a saved copy was never loaded: dropped.)
		{ "setting=word look=none", "look=none own=kept" },
		{ "setting=color look=none", "look=none own=kept" },
		-- (A built-in never used has nothing of its own saved.)
		{ "setting=word look=set load=unused", "look=mine own=lost" },
		{ "setting=color look=set load=unused", "look=mine own=lost" },
		{ "look=none load=unused", "look=none own=lost" },
		-- (A spell's own setting is the profile's: one only in use goes as another profile loads.)
		{ "setting=spell saved=clean", "look=none own=kept" },
		{ "setting=spell load=unused", "look=none own=lost" },
		-- (A spell's own setting is the profile's: one lying in the copy loaded comes through.)
		{ "setting=spell saved=stale load=used", "look=stale own=kept" },
		{ "setting=spell saved=stale load=own", "look=stale own=kept" },
		{ "setting=spell saved=stale load=point", "look=stale own=kept" },
		{ "setting=spell saved=stale load=backup", "look=stale own=kept" },
		{ "setting=spell saved=stale load=deleted", "look=stale own=kept" },
		{ "setting=spell saved=stale load=renamed", "look=stale own=kept" },
	},
})
-- luacheck: pop
