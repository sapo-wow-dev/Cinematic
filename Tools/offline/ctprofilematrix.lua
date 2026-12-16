-- Combat Text Style's texts' own settings and the nameplates' own cast bar settings in profiles,
-- share strings and backups, with Style loaded and left out (the audit kit's matrix,
-- Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/ctprofilematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ctprofilematrix.lua forever --base <ref>
-- None of them has a DEFAULTS entry: Core's MarkRowDefault names their default for the profile
-- code. Until 2026-12-16 it knew a text's own settings only for spells (ct_sp:...), so a miss
-- word or a school's own color stayed on as another profile loaded and was left out of codes
-- and backups; and with Style left out it knew neither spells' nor the cast bars' (their
-- helpers ran only with Style loaded). Card Tools/audits/2026-12-16-ct-cast-profiles.md.
-- Each cell: the setting after (mine: the value set; none: nothing saved).
-- luacheck: push ignore 111 112 113

local client = arg and arg[1] or "forever"
local ns, db
-- (Style left out as a player does it, from its page: Modules.lua keeps a copy of its defaults
-- in the saved settings, ns.SetModuleWanted, and puts them back while it's out.)
local kept
local function Load(saved)
	return dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		_G.CinematicDB = saved
		_G.CinematicCharDB = nil
	end)
end
local function Start(style)
	if style == "out" and not kept then
		local was = Load(nil)
		was.SetModuleWanted("style", false)
		kept = CinematicDB.moduleDefaults
		assert(kept and kept.style and kept.style["ct_miss_Show"] ~= nil, "Style's defaults kept")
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
	ns.ResetLayouts = function() return true end
	db.profiles = db.profiles or {}
end

-- (word: a miss's own word; look: a school's own color and a miss's own font; spell: a spell's
-- own size; cast: the nameplates' own cast bar width; all: All texts' size, which has a default,
-- as the neighbor that works.)
local KEYS = {
	word = "ct_missMiss_Word", color = "ct_spellFire_R", font = "ct_spellMissDodge_Font",
	spell = "ct_sp:Fireball_Size", cast = "plateCastWidth_PLATE", all = "combatTextSize",
}
local MINE = { word = "Whiff", color = 0.37, font = "marcellus", spell = 1.37, cast = 137, all = 1.37 }

local n, now = 0, nil
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "ct-cast-profiles",
	fixed = { client = client },
	dims = {
		{ "style", { "in", "out" } },
		{ "setting", { "word", "color", "font", "spell", "cast", "all" } },
		{ "own", { "set", "none" } },
		{ "path", { "switchback", "carry", "lost", "export", "oldstring", "backup", "reset", "changed",
			"resetsettings" } },
	},
	cell = function(c)
		n = n + 1
		if now ~= c.style then
			now = c.style
			Start(now)
			assert(ns.ModuleLoaded("style") == (now == "in"), "Style loaded")
		end
		local key, mine = KEYS[c.setting], MINE[c.setting]
		local function Word()
			local value = db[key]
			if c.setting == "all" and value == ns.DEFAULTS[key] then value = nil end
			return value == nil and "none" or value == mine and "mine" or tostring(value)
		end
		local name, other = "Balanced", "Subtle"
		if ns.ActiveProfile() ~= name then ns.SetProfile(name) end
		ns.ResetProfile()
		for what, each in pairs(KEYS) do if what ~= "all" then db[each] = nil end end
		ns.SaveProfile()
		db.profiles[other] = nil
		local changedBefore = ns.ProfileChanged()
		if c.own == "set" then db[key] = mine end
		if c.path == "changed" then
			return ("changed=%s"):format(changedBefore and "already" or ns.ProfileChanged() and "yes" or "no")
		elseif c.path == "resetsettings" then
			-- (Reset Settings: a built-in keeps what you made in it, not looks.)
			ns.SaveProfile()
			local live = CinematicDB
			ns.ResetAddon(true)
			local after = CinematicDB and CinematicDB.profiles and CinematicDB.profiles[name]
			CinematicDB, db.profiles = live, {}
			return "kept=" .. tostring(after and after[key] ~= nil or false)
		elseif c.path == "switchback" then
			ns.SetProfile(other)
			ns.SetProfile(name)
		elseif c.path == "carry" then
			ns.SetProfile(other)
		elseif c.path == "lost" then
			ns.SetProfile(other)
			db[key] = nil
			ns.SetProfile(name)
		elseif c.path == "export" then
			local read, why = ns.ReadSharedProfile(ns.ExportProfile(name))
			if not read then return "not read: " .. tostring(why) end
			db[key] = nil
			if not ns.AddSharedProfile("Ct" .. n, read.settings) then return "not added" end
		elseif c.path == "oldstring" then
			local settings = { mouseover = true }
			if c.own == "set" then settings[key] = mine end
			local read, why = ns.ReadSharedProfile(ns.PackShared("CINE", 1,
				{ format = 1, version = "v2.1.30", name = "Old" .. n, settings = settings }))
			if not read then return "not read: " .. tostring(why) end
			db[key] = nil
			if not ns.AddSharedProfile("Old" .. n, read.settings) then return "not added" end
			return ("%s skipped=%d"):format(Word(), read.skipped)
		elseif c.path == "backup" then
			ns.SaveProfile()
			db.profileBackups = {}
			ns.BackupProfile(name, "daily")
			db[key] = nil
			if not ns.RestoreBackup(name, 1) then return "not restored" end
		elseif c.path == "reset" then
			ns.ResetProfile()
		end
		return Word()
	end,
	pins = {
		-- (What you set stays with the profile, and comes along; another profile doesn't get it.)
		{ "own=set", "mine" },
		{ "own=none", "none" },
		{ "path=carry", "none" },
		{ "path=reset", "none" },
		{ "path=oldstring own=set", "mine skipped=0" },
		{ "path=oldstring own=none", "none skipped=0" },
		{ "path=changed own=set", "changed=yes" },
		{ "path=changed own=none", "changed=no" },
		{ "path=resetsettings", "kept=false" },
	},
})
-- luacheck: pop
