-- Keep open's Tracking Humanoids default check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/humanoidsdefault.lua < /dev/null
-- A new install (and a Reset, which loads DEFAULTS) starts with it ticked (was off). A player
-- from before who never touched it keeps it off (settings, saved profile copies, reset
-- points); one who set it keeps theirs. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema" }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

Check("new install default is on", ns.DEFAULTS.minimapKeepHumanoids == true, ns.DEFAULTS.minimapKeepHumanoids)
Check("other kinds stay off", ns.DEFAULTS.minimapKeepOre == false and ns.DEFAULTS.minimapKeepFish == false)

local old = {
	profiles = { Mine = { combatOnEnter = true }, Set = { minimapKeepHumanoids = true }, Wrapped = { settings = {} } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
ns.HumanoidsKeepForOld(old)
Check("old settings keep off", rawget(old, "minimapKeepHumanoids") == false, rawget(old, "minimapKeepHumanoids"))
Check("old profile copy keeps off", old.profiles.Mine.minimapKeepHumanoids == false, old.profiles.Mine.minimapKeepHumanoids)
Check("profile's own value stays", old.profiles.Set.minimapKeepHumanoids == true, old.profiles.Set.minimapKeepHumanoids)
Check("wrapped copy keeps off", old.profiles.Wrapped.settings.minimapKeepHumanoids == false, old.profiles.Wrapped.settings.minimapKeepHumanoids)
Check("reset point keeps off", old.profileResetPoints.Cinema.minimapKeepHumanoids == false, old.profileResetPoints.Cinema.minimapKeepHumanoids)

local own = { minimapKeepHumanoids = true }
ns.HumanoidsKeepForOld(own)
Check("a set value stays", own.minimapKeepHumanoids == true, own.minimapKeepHumanoids)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
