-- The Revived card's Show in row, "nocombat and not bg" to start with, for new installs only
-- (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/revivedruledefault.lua < /dev/null
-- 2026-12-16, the user: the Revived card showed in a fight and in a battleground. A new
-- install and a Reset read the rule; a player from before keeps it unset (shows
-- everywhere, as it did): their settings, saved profiles (wrapped or not) and reset points
-- get "" where unset, a rule they set stays, once (Migrations.lua revivedRuleOldV1).
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Balanced", liveProfile = "Balanced",
	frameRules = {},
	profiles = { Mine = {}, Set = { frameRules = { ["card:revived"] = "combat" } },
		Cleared = { frameRules = { ["card:revived"] = "" } },
		Wrapped = { settings = {} } },
	profileResetPoints = { Balanced = {} },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
Check("the start rule", ns.RULE_DEFAULTS["card:revived"] == "nocombat and not bg",
	tostring(ns.RULE_DEFAULTS["card:revived"]))
Check("not taken for a new install", ns.newInstall ~= true)
Check("player from before: live rule stays unset (\"\")", db.frameRules["card:revived"] == "",
	tostring(db.frameRules["card:revived"]))
Check("...a saved copy that left it out: \"\"", db.profiles.Mine.frameRules["card:revived"] == "")
Check("...in a wrapped copy", db.profiles.Wrapped.settings.frameRules["card:revived"] == "")
Check("...a copy with their own rule keeps it", db.profiles.Set.frameRules["card:revived"] == "combat or calm")
Check("...a copy that cleared it keeps \"\"", db.profiles.Cleared.frameRules["card:revived"] == "")
Check("...in a reset point", db.profileResetPoints.Balanced.frameRules["card:revived"] == "")
Check("the update marked done", db.revivedRuleOldV1 == true)
db.frameRules["card:revived"] = "world"
ns.RunMigrations()
Check("a rule set after the update: stays", db.frameRules["card:revived"] == "world")

-- A new install: nothing saved, the rule on, left alone.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("a new install is taken as one", fresh.newInstall == true)
Check("...reads the rule", fresh.db.frameRules["card:revived"] == "nocombat and not bg",
	tostring(fresh.db.frameRules["card:revived"]))
Check("...marked done", fresh.db.revivedRuleOldV1 == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
