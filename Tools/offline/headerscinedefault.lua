-- The Cameras and Visions headings start on CineMode (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/headerscinedefault.lua [forever|retail] < /dev/null
-- 2026-12-18, the user: "the 4 main triple options should be CineMode, new installs/resets only".
-- A new install and a Reset read CineMode (ticks off); a player from before keeps them on
-- (Migrations.lua headersCineV1, ns.HeadersOnKeep). Says PASS or FAIL.
-- luacheck: push ignore 111 112 113
local client = arg and arg[1] or "forever"
CINE_NEW_HEADER_TICKS = true -- (this check is about the new start: Tools/offline/load.lua leaves the ticks off)
CinematicDB = {
	profile = "Balanced", liveProfile = "Balanced",
	profiles = { Mine = { combatFadeDelay = 3 }, Theirs = { outsideCineHeal = false }, Wrapped = { settings = { combatFadeDelay = 3 } } },
	profileResetPoints = { Balanced = { combatFadeDelay = 3 } },
	profileBackups = { Mine = { { settings = { combatFadeDelay = 3 } } } },
	deletedProfiles = { { name = "Gone", time = 1, backups = { { time = 1, settings = { combatFadeDelay = 3 } } } } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function All(store, want)
	for _, tick in ipairs(ns.HEADER_TICKS) do
		if store[tick] ~= want then return false, tick end
	end
	return true
end

local db = ns.db
ns.SwitchProfileLayout = function() end
Check("thirteen ticks: Cameras and twelve Visions", #ns.HEADER_TICKS == 13)
Check("every default is off", All(ns.DEFAULTS, false))
Check("Shoulder and Skyriding keep their own on; music's off since 2026-12-26",
	ns.DEFAULTS.outsideCineShoulder == true and ns.DEFAULTS.outsideCineSkyride == true and ns.DEFAULTS.outsideCineMusic == false)
Check("not taken for a new install", ns.newInstall ~= true)
Check("player from before: live settings stay on", All(db, true))
Check("...a saved copy that left them out: on", All(db.profiles.Mine, true))
Check("...in a wrapped copy", All(db.profiles.Wrapped.settings, true))
Check("...one saved Off keeps it", db.profiles.Theirs.outsideCineHeal == false and db.profiles.Theirs.outsideCineDamage == true)
Check("...in a reset point", All(db.profileResetPoints.Balanced, true))
Check("...in a backup", All(db.profileBackups.Mine[1].settings, true))
Check("...in a deleted profile's backup", All(db.deletedProfiles[1].backups[1].settings, true))
Check("...a shared code from before: on", (function() local s = {} ns.HeadersOnForImport(s) return All(s, true) end)())
Check("...a shared code that says Off: Off",
	(function() local s = { outsideCineCameras = false } ns.HeadersOnForImport(s) return s.outsideCineCameras == false end)())
Check("the update marked done", db.headersCineV1 == true)
db.outsideCineCameras = false
ns.RunMigrations()
Check("turned off after the update: stays", db.outsideCineCameras == false)

CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
Check("a new install is taken as one", fresh.newInstall == true)
Check("...reads CineMode on every heading tick", All(fresh.db, false) or (function()
	for _, tick in ipairs(fresh.HEADER_TICKS) do
		local v = fresh.db[tick]
		if v == nil then v = fresh.DEFAULTS[tick] end
		if v ~= false then return false end
	end
	return true
end)())
Check("...marked done", fresh.db.headersCineV1 == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
