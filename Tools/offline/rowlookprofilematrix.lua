-- The Nameplates rows' Look settings (PlateRowLook.lua's KEYS: targetArrowLook*, <row>MarkLook*)
-- in profiles, share strings and backups (the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/rowlookprofilematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rowlookprofilematrix.lua forever --base <ref>
-- They have no DEFAULTS entry, and until 2026-12-13 Core's MarkRowDefault didn't know them, so
-- the profile code never saw them: one profile's look stayed on as another's loaded. The
-- states: Style loaded or left out (Modules.lua), whose look (your target's, Default's, a row
-- added on the page, and Name Style's row as the neighbor that works), which kind of value
-- (a word, a number), set or not, and what's done.
-- Each cell: the setting after (mine: the value set; none: Default's).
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
	ns.ResetLayouts = function() return true end
	db.profiles = db.profiles or {}
end

local KEYS = {
	target = { word = "targetArrowLookFont", number = "targetArrowLookTextSize" },
	default = { word = "othersMarkLookFont", number = "othersMarkLookTextSize" },
	added = { word = "npcEnemy2MarkLookFont", number = "npcEnemy2MarkLookTextSize" },
	namestyle = { word = "nameLookFriendsFont", number = "nameLookFriendsGlowR" },
}
local MINE = { word = "marcellus", number = 0.37 } -- (no profile's)

local n, now = 0, nil
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "row-look-profiles",
	fixed = { client = client },
	dims = {
		{ "style", { "in", "out" } },
		{ "row", { "target", "default", "added", "namestyle" } },
		{ "value", { "word", "number" } },
		{ "own", { "set", "none" } },
		{ "path", { "switchback", "carry", "lost", "export", "oldstring", "backup", "reset", "changed", "resetsettings" } },
	},
	cell = function(c)
		n = n + 1
		if now ~= c.style then
			now = c.style
			Start(now)
			assert(ns.ModuleLoaded("style") == (now == "in"), "Style loaded")
		end
		local key, mine = KEYS[c.row][c.value], MINE[c.value]
		local function Word()
			local value = db[key]
			return value == nil and "none" or value == mine and "mine" or tostring(value)
		end
		local name, other = "Balanced", "Subtle"
		if ns.ActiveProfile() ~= name then ns.SetProfile(name) end
		ns.ResetProfile()
		for _, keys in pairs(KEYS) do db[keys.word], db[keys.number] = nil, nil end
		ns.SaveProfile()
		db.profiles[other] = nil
		local changedBefore = ns.ProfileChanged()
		if c.own == "set" then db[key] = mine end
		if c.path == "changed" then
			return ("changed=%s"):format(changedBefore and "already" or ns.ProfileChanged() and "yes" or "no")
		elseif c.path == "resetsettings" then
			ns.SaveProfile()
			local live = CinematicDB
			ns.ResetAddon(true)
			local kept = CinematicDB and CinematicDB.profiles and CinematicDB.profiles[name]
			CinematicDB, db.profiles = live, {}
			return "kept=" .. tostring(kept and kept[key] ~= nil or false)
		elseif c.path == "switchback" then
			ns.SetProfile(other)
			ns.SetProfile(name)
		elseif c.path == "carry" then
			ns.SetProfile(other)
		elseif c.path == "lost" then
			-- (The look taken off on the other profile: yours still has it on going back.)
			ns.SetProfile(other)
			db[key] = nil
			ns.SetProfile(name)
		elseif c.path == "export" then
			local read, why = ns.ReadSharedProfile(ns.ExportProfile(name))
			if not read then return "not read: " .. tostring(why) end
			db[key] = nil
			if not ns.AddSharedProfile("Look" .. n, read.settings) then return "not added" end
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
		-- (What you set stays with the profile, and comes along.)
		{ "own=set", "mine" },
		{ "own=none", "none" },
		-- (Another profile doesn't get it, and Reset takes it off.)
		{ "path=carry", "none" },
		{ "path=reset", "none" },
		{ "path=oldstring own=set", "mine skipped=0" },
		{ "path=oldstring own=none", "none skipped=0" },
		{ "path=changed own=set", "changed=yes" },
		{ "path=changed own=none", "changed=no" },
		-- (Name Style's rows were never in "(changed)": as it is.)
		{ "path=changed row=namestyle", "changed=no" },
		-- (Reset Settings: a built-in keeps what you made in it, not looks. Name Style's rows' are
		-- kept, as they were.)
		{ "path=resetsettings", "kept=false" },
		{ "path=resetsettings row=namestyle own=set", "kept=true" },
	},
})
-- luacheck: pop
