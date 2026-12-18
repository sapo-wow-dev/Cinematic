-- Hide the game's breath bar default check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/breathbardefault.lua < /dev/null
-- A new install starts with it off (was on). A player from before who never
-- touched it keeps it on (settings, saved profile copies, reset points); one
-- who set it keeps theirs. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema" }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

Check("new install default is off", ns.DEFAULTS.lowBreathHideBar == false, ns.DEFAULTS.lowBreathHideBar)

local old = {
	profiles = { Mine = { combatOnEnter = true }, Set = { lowBreathHideBar = false }, Wrapped = { settings = {} } },
	profileResetPoints = { Cinema = { combatOnEnter = true } },
}
ns.BreathBarKeepForOld(old)
Check("old settings keep on", rawget(old, "lowBreathHideBar") == true, rawget(old, "lowBreathHideBar"))
Check("old profile copy keeps on", old.profiles.Mine.lowBreathHideBar == true, old.profiles.Mine.lowBreathHideBar)
Check("profile's own value stays", old.profiles.Set.lowBreathHideBar == false, old.profiles.Set.lowBreathHideBar)
Check("wrapped copy keeps on", old.profiles.Wrapped.settings.lowBreathHideBar == true, old.profiles.Wrapped.settings.lowBreathHideBar)
Check("reset point keeps on", old.profileResetPoints.Cinema.lowBreathHideBar == true, old.profileResetPoints.Cinema.lowBreathHideBar)

local own = { lowBreathHideBar = false }
ns.BreathBarKeepForOld(own)
Check("a set value stays", own.lowBreathHideBar == false, own.lowBreathHideBar)

-- Then off for everyone, existing players too (breathBarOffV1): every saved true becomes false.
local kept = {
	lowBreathHideBar = true,
	profiles = { Mine = { lowBreathHideBar = true }, Set = { lowBreathHideBar = false }, Bare = { combatOnEnter = true },
		Wrapped = { settings = { lowBreathHideBar = true } } },
	profileResetPoints = { Cinema = { lowBreathHideBar = true } },
}
ns.BreathBarOffForAll(kept)
Check("off: live settings", kept.lowBreathHideBar == false, kept.lowBreathHideBar)
Check("off: profile copy", kept.profiles.Mine.lowBreathHideBar == false, kept.profiles.Mine.lowBreathHideBar)
Check("off: a false stays", kept.profiles.Set.lowBreathHideBar == false, kept.profiles.Set.lowBreathHideBar)
Check("off: a copy without it gets nothing", rawget(kept.profiles.Bare, "lowBreathHideBar") == nil)
Check("off: wrapped copy", kept.profiles.Wrapped.settings.lowBreathHideBar == false, kept.profiles.Wrapped.settings.lowBreathHideBar)
Check("off: reset point", kept.profileResetPoints.Cinema.lowBreathHideBar == false, kept.profileResetPoints.Cinema.lowBreathHideBar)
local chain = { profiles = { Mine = { combatOnEnter = true } } }
ns.BreathBarKeepForOld(chain)
ns.BreathBarOffForAll(chain)
Check("keep then off ends off (old version straight to now)", chain.lowBreathHideBar == false and chain.profiles.Mine.lowBreathHideBar == false)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
