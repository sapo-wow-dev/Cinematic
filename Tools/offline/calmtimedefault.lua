-- Calm Timer default check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/calmtimedefault.lua < /dev/null
-- A new install starts the Calm Timer at 30 seconds (was 60). A player from
-- before who never moved it keeps 60 (settings, saved profile copies, reset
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

Check("new install default is 30", ns.DEFAULTS.calmTime == 30, ns.DEFAULTS.calmTime)

local old = {
	profiles = { Mine = { combatOnEnter = true }, Set = { calmTime = 10 }, Wrapped = { settings = {} } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
ns.CalmTimeKeepForOld(old)
Check("old settings keep 60", rawget(old, "calmTime") == 60, rawget(old, "calmTime"))
Check("old profile copy keeps 60", old.profiles.Mine.calmTime == 60, old.profiles.Mine.calmTime)
Check("profile's own value stays", old.profiles.Set.calmTime == 10, old.profiles.Set.calmTime)
Check("wrapped copy keeps 60", old.profiles.Wrapped.settings.calmTime == 60, old.profiles.Wrapped.settings.calmTime)
Check("reset point keeps 60", old.profileResetPoints.Cinema.calmTime == 60, old.profileResetPoints.Cinema.calmTime)

local own = { calmTime = 5 }
ns.CalmTimeKeepForOld(own)
Check("a set value stays", own.calmTime == 5, own.calmTime)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
