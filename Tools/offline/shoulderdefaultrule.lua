-- Shoulder Cam's Show in row (shoulder:cam): its rule to start with (offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/shoulderdefaultrule.lua < /dev/null
-- 2026-12-03 (user): "not indoors or instance", on mounts too; it was
-- "(not indoors and not mounted) or instance". Existing players keep what
-- they had (the default was saved into their settings as they loaded, and no
-- update moves it) till they reset; a fresh install, a profile with no rule
-- of its own and a reset take the new one. Then the rule read in each place.
-- Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
local ROW = "shoulder:cam"
local OLD = "(not indoors and not mounted) or instance"
local NEW = "not indoors or instance"
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema",
	frameRules = { [ROW] = OLD },
	profiles = {
		HadOld = { frameRules = { [ROW] = OLD } },
		Own = { frameRules = { [ROW] = "not combat" } },
		Cleared = { frameRules = { [ROW] = "" } },
		Sparse = { shoulderCam = true },
	},
	profileResetPoints = { Cinema = { frameRules = { [ROW] = OLD } } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

Check("the default is " .. NEW, ns.RULE_DEFAULTS[ROW] == NEW, ns.RULE_DEFAULTS[ROW])
local db = ns.db
Check("an existing player with the old default keeps it", db.frameRules[ROW] == OLD, db.frameRules[ROW])
local function Rule(name) return (db.profiles[name].frameRules or {})[ROW] end
Check("...a saved profile with it keeps it", Rule("HadOld") == OLD, Rule("HadOld"))
Check("...a reset point with it keeps it", db.profileResetPoints.Cinema.frameRules[ROW] == OLD)
Check("a rule of the player's own says the same", Rule("Own") == "nocombat", Rule("Own"))
Check("a rule cleared on purpose stays cleared", Rule("Cleared") == "", Rule("Cleared"))
Check("a sparse profile: nothing of its own written", Rule("Sparse") == nil, Rule("Sparse"))

-- A fresh install (no saved settings): the new default.
-- luacheck: push ignore 111 112 113
CinematicDB = nil
-- luacheck: pop
local fresh = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("a fresh install takes the new default", fresh.db.frameRules[ROW] == NEW, fresh.db.frameRules[ROW])

-- Read in each place (not binds tighter than or).
local test = ns.CompileRule(NEW)
Check("the rule compiles", type(test) == "function")
local function Shows(indoors, instance, mounted)
	return test and test({ indoors = indoors, instance = instance, mounted = mounted }) and true or false
end
Check("outdoors: on", Shows(false, false, false))
Check("outdoors on a mount: on", Shows(false, false, true))
Check("indoors in the open world: off", not Shows(true, false, false))
Check("indoors on a mount in the open world: off", not Shows(true, false, true))
Check("indoors in an instance: on", Shows(true, true, false))
Check("in an instance on a mount: on", Shows(true, true, true))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
