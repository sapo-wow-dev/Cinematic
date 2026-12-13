-- The Follow HUD off by default, and existing players keeping theirs (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/followhudkeep.lua [forever|retail] < /dev/null
-- 2026-12-13, the user: Frames follow you (shoulderCamFrames) off to start
-- with; everyone who has Cinematic already keeps what they had, the Shoulder
-- Cam on or off (the user, the same day: "make sure no existing users settings
-- are changed"). Migrations.lua's followHudKeepV1: live settings, the
-- other input's kept copy, saved profiles and reset points (the built-ins'
-- old picks too), backups, deleted profiles' backups, older shared codes;
-- once, never a new install. Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local CAM, FRAMES = "shoulderCam", "shoulderCamFrames"
local function Backup(settings) return { { time = 1, why = "save", settings = settings } } end
-- (A player from before: the live settings hold the old default, written at login.)
CinematicDB = {
	profile = "Mine", liveProfile = "Mine", combatOnEnter = true, plateNameFriendsV2 = true,
	[CAM] = true, [FRAMES] = true, profileChosen = true,
	profiles = { Mine = { [CAM] = true }, Off = { combatOnEnter = true } },
}
local ns = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local db = ns.db
Check("the default: off", ns.DEFAULTS[FRAMES] == false)
Check("not taken for a new install", ns.newInstall ~= true)
Check("done at login", db.followHudKeepV1 == true)
Check("live, Shoulder Cam on: still sliding", db[FRAMES] == true, db[FRAMES])
Check("its saved copy too", db.profiles.Mine[FRAMES] == true)
Check("a copy with the Shoulder Cam off: as it was too", db.profiles.Off[FRAMES] == true)

-- The live settings: the Shoulder Cam on, off, and off until a profile's picked.
local function Live(cam, frames, waiting)
	local pretend = { [CAM] = cam, [FRAMES] = frames, offUntilPicked = waiting,
		padStash = { gamepad = { keys = { [FRAMES] = true, handleCast = true } }, broken = 3 } }
	ns.FollowHudKeep(pretend)
	return pretend
end
local t = Live(true, true)
Check("cam on, frames on: as they were", t[FRAMES] == true and t.padStash.gamepad.keys[FRAMES] == true)
t = Live(true, false)
Check("cam on, frames off by the player: still off", t[FRAMES] == false)
t = Live(false, true)
Check("cam off: as they were, the kept copy's too", t[FRAMES] == true and t.padStash.gamepad.keys[FRAMES] == true
	and t.padStash.gamepad.keys.handleCast == true)
t = Live(false, true, { [CAM] = true })
Check("no profile picked yet, the cam on under that: still sliding", t[FRAMES] == true)
t = Live(true, true, { [CAM] = false })
Check("...off under that: as it was", t[FRAMES] == true)
t = Live(false, false)
Check("cam off, frames off by the player: still off", t[FRAMES] == false)
t = Live(false, nil)
Check("last here before the setting came: as v2.1.55 had it, on", t[FRAMES] == true)

-- Every saved profile comes back as it was: what it put live before (the old
-- base under it) is what it puts live now.
local OLD_PICKS = {
	Cinema = { layout = { forever = "retail", retail = "pure" } },
	["Shoulder Cam"] = { layout = { forever = "shoulder", retail = "ownprd" }, frames = "prd" },
}
local names = { "A player's own" }
for _, name in ipairs({ "Cinema", "Shoulder Cam", "Subtle", "Balanced", "Auto-Hide UI", "Pure Cinema", "Full" }) do names[#names + 1] = name end
for _, list in ipairs({ "profiles", "profileResetPoints" }) do
	for _, name in ipairs(names) do
		for _, copy in ipairs({ {}, { [CAM] = true }, { [CAM] = false }, { [CAM] = true, [FRAMES] = false }, { editModeLayout = "Mine" } }) do
			local was = ns.RawProfileBase(name, { [FRAMES] = true }, OLD_PICKS)
			for key, value in pairs(copy) do was[key] = value end
			local saved = {}
			for key, value in pairs(copy) do saved[key] = value end
			ns.FollowHudKeep({ [CAM] = false, [list] = { [name] = saved } })
			local now = ns.RawProfileBase(name)
			for key, value in pairs(saved) do now[key] = value end
			local off = {}
			for key, value in pairs(was) do
				if ns.SerialValue(now[key]) ~= ns.SerialValue(value) then off[#off + 1] = key end
			end
			for key in pairs(now) do if was[key] == nil then off[#off + 1] = key .. " new" end end
			table.sort(off)
			local label = ns.SerialValue(copy)
			Check(("%s: %s %s comes back as it was"):format(list, name, label), #off == 0, table.concat(off, " "))
		end
	end
end

-- Backups and older codes: stored against the defaults.
t = { [CAM] = false, profileBackups = { A = Backup({ [CAM] = true }), B = Backup({}), C = Backup({ [CAM] = true, [FRAMES] = false }) },
	deletedProfiles = { { name = "Gone", backups = Backup({ [CAM] = true }) } } }
ns.FollowHudKeep(t)
Check("a backup with the cam on: sliding", t.profileBackups.A[1].settings[FRAMES] == true)
Check("...off: as it was too", t.profileBackups.B[1].settings[FRAMES] == true)
Check("...with the player's own off: kept", t.profileBackups.C[1].settings[FRAMES] == false)
Check("a deleted profile's backup", t.deletedProfiles[1].backups[1].settings[FRAMES] == true)
Check("broken saves don't stop it", pcall(ns.FollowHudKeep, { profiles = { A = 3, B = { settings = "x" } }, profileBackups = { A = 3 },
	deletedProfiles = { 4 }, profileResetPoints = "x", padStash = 3 }))

-- Its Text on You row (2026-12-13), ticked to start with: whoever had Frames follow
-- you on keeps their combat text where it was (WoW Forever; retail has no row).
local TEXT = "shoulderCamFollowSelfText"
Check("text row: the default ticked", ns.DEFAULTS[TEXT] == true)
Check("text row: live, the frames on before: unticked, forever only", db[TEXT] == (client == "retail") and db.followTextKeepV1 == true, db[TEXT])
Check("text row: that player's saved copy", tostring(db.profiles.Mine[TEXT]) == (client == "retail" and "nil" or "false"), db.profiles.Mine[TEXT])
Check("text row: a copy with the cam off: unticked too, for when it's on",
	tostring(db.profiles.Off[TEXT]) == (client == "retail" and "nil" or "false"), db.profiles.Off[TEXT])
local function Text(store)
	ns.FollowTextKeep(store)
	return store[TEXT]
end
Check("text row: frames off: the default", Text({ [FRAMES] = false }) == nil)
Check("text row: their own tick stays", Text({ [FRAMES] = true, [TEXT] = true }) == true)
Check("text row: on for the other input: unticked", Text({ [FRAMES] = false, padStash = { gamepad = { keys = { [FRAMES] = true } }, broken = 3 } }) == false)
t = { [FRAMES] = false, profileResetPoints = { A = { settings = { [FRAMES] = true } }, B = {} },
	profileBackups = { A = Backup({ [FRAMES] = true }), B = Backup({}) }, deletedProfiles = { { backups = Backup({ [FRAMES] = true }) } } }
ns.FollowTextKeep(t)
Check("text row: a reset point, a backup, a deleted profile's", t.profileResetPoints.A.settings[TEXT] == false
	and t.profileBackups.A[1].settings[TEXT] == false and t.deletedProfiles[1].backups[1].settings[TEXT] == false)
Check("text row: those with the frames off: nothing written", t.profileResetPoints.B[TEXT] == nil and t.profileBackups.B[1].settings[TEXT] == nil)
Check("text row: broken saves don't stop it", pcall(ns.FollowTextKeep, { profiles = { A = 3, B = { settings = "x" } },
	profileBackups = { A = 3 }, deletedProfiles = { 4 }, profileResetPoints = "x", padStash = 3 }))
local function ReadText(since, settings)
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings[TEXT]
end
Check("text row: a code from before, the cam on: unticked", ReadText(20261214, { [CAM] = true }) == false)
Check("text row: ...off: unticked too", ReadText(20261214, { combatOnEnter = false }) == false)
Check("text row: a code from now: as written", ReadText(20261215, { [CAM] = true, [FRAMES] = true }) == nil)

local function Read(since, settings)
	local got = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings }))
	return got.settings[FRAMES]
end
Check("a code from before, the cam on: sliding", Read(20261214, { [CAM] = true }) == true)
Check("...off: as theirs was", Read(20261214, { combatOnEnter = false }) == true)
Check("...the player's own off: kept", Read(20261214, { [CAM] = true, [FRAMES] = false }) == false)
Check("a code from now: as written", Read(20261215, { [CAM] = true }) == nil)
local code = ns.ExportProfile(ns.ActiveProfile(), true)
Check("a code made here keeps its slide", ns.ReadSharedProfile(code).settings[FRAMES] == true)

-- The Profiles page: a built-in nobody changed isn't "(changed)" by what the
-- update kept, while the Shoulder Cam is off.
local realActive, realDb = ns.ActiveProfile, {}
for _, name in ipairs({ "Subtle", "Balanced", "Cinema" }) do
	for key, value in pairs(ns.ProfileBase(name)) do
		if realDb[key] == nil then realDb[key] = { db[key] } end
		db[key] = value
	end
	ns.ActiveProfile = function() return name end
	db[CAM], db[FRAMES] = false, false
	Check(name .. " untouched: not changed", ns.ProfileChanged() == false)
	db[FRAMES], db[TEXT] = true, false
	Check(name .. " with the kept ones, cam off: not changed", ns.ProfileChanged() == false)
	db[CAM] = true
	Check(name .. " with the cam turned on: changed", ns.ProfileChanged() == true)
	db[CAM], db.combatOnEnter = false, not db.combatOnEnter
	Check(name .. " with a setting of the player's: changed", ns.ProfileChanged() == true)
end
ns.ActiveProfile = realActive
for key, was in pairs(realDb) do db[key] = was[1] end

-- Once, and never a new install.
local asked = 0
local keep = ns.FollowHudKeep
ns.FollowHudKeep = function(...) asked = asked + 1 return keep(...) end
db.followHudKeepV1 = nil
ns.newInstall = true
ns.RunMigrations()
Check("a new install: marked done, nothing run", db.followHudKeepV1 == true and asked == 0, asked)
ns.newInstall = nil
ns.RunMigrations()
Check("done once: not again", asked == 0, asked)
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
