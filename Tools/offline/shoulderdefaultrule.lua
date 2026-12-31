-- Shoulder Cam's Show in row (shoulder:cam): its rule to start with (offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/shoulderdefaultrule.lua < /dev/null
-- 2026-12-31 (user): "not indoors", off inside dungeons too; it was "not
-- indoors or instance", and "(not indoors and not mounted) or instance" before
-- 2026-12-03. Existing players keep what they had till they reset: live
-- settings, saved profiles, reset points, backups, older shared codes, one
-- with no rule of its own too (Migrations.lua's shoulderNotIndoorsV1). A fresh
-- install and a reset take the new one. Then the rule read in each place.
-- Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
local ROW = "shoulder:cam"
local OLD = "(not indoors and not mounted) or instance"
local WAS = "not indoors or instance"
local NEW = "not indoors"
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema",
	frameRules = { [ROW] = OLD },
	profiles = {
		HadOld = { frameRules = { [ROW] = OLD } },
		Own = { frameRules = { [ROW] = "not combat" } },
		Cleared = { frameRules = { [ROW] = "" } },
		HadWas = { frameRules = { [ROW] = WAS } },
		Sparse = { shoulderCam = true },
		Others = { frameRules = { minimap = "city" } },
		Wrapped = { settings = { shoulderCam = true } },
		Cinema = { shoulderCam = true },
	},
	profileBackups = { Sparse = { { settings = { shoulderCam = true } } } },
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
Check("...a saved profile with the last default keeps it", Rule("HadWas") == WAS, Rule("HadWas"))
Check("a profile with no rules of its own keeps the last default", Rule("Sparse") == WAS, Rule("Sparse"))
Check("...one with other rows' rules too", Rule("Others") == WAS, Rule("Others"))
Check("...a wrapped one", db.profiles.Wrapped.settings.frameRules[ROW] == WAS)
Check("...a backup", db.profileBackups.Sparse[1].settings.frameRules[ROW] == WAS)
Check("...a built-in's copy", Rule("Cinema") == WAS, Rule("Cinema"))
-- (One with no rules at all as the update reaches it: the built-in's others written with it, not lost.)
local bare, base, lost = {}, ns.ProfileBase("Cinema")
ns.ShoulderRuleOldForImport(bare, base)
for key, rule in pairs(base.frameRules) do
	if key ~= ROW and bare.frameRules[key] ~= rule then lost = key .. " (" .. rule .. ")" end
end
Check("...the built-in's other rules with it", bare.frameRules[ROW] == WAS and not lost, lost)
Check("...the built-in itself unchanged", base.frameRules[ROW] == NEW, base.frameRules[ROW])
Check("the update marked done", db.shoulderNotIndoorsV1 == true)
db.frameRules[ROW] = nil
ns.RunMigrations()
Check("...and it runs once", db.frameRules[ROW] == nil, db.frameRules[ROW])
db.frameRules[ROW] = OLD

for _, since in ipairs({ 20270201, 20270202 }) do
	local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = { shoulderCam = true } }))
	local rule = read and read.settings.frameRules and read.settings.frameRules[ROW]
	local want
	if since < 20270202 then want = WAS end
	Check("a shared code of " .. since .. " with no rule", read and rule == want, rule)
end

-- A Reset of a built-in with no reset point of the player's own: the new one.
ns.SwitchProfileLayout = function() end
db.profileResetPoints = {}
Check("a Reset runs", ns.ResetProfile() == true)
Check("...and gives the new default", ns.db.frameRules[ROW] == NEW, ns.db.frameRules[ROW])

-- A fresh install (no saved settings): the new default.
-- luacheck: push ignore 111 112 113
CinematicDB = nil
-- luacheck: pop
local fresh = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("a fresh install takes the new default", fresh.db.frameRules[ROW] == NEW, fresh.db.frameRules[ROW])
Check("...marked done", fresh.db.shoulderNotIndoorsV1 == true)

-- Read in each place.
local test = ns.CompileRule(NEW)
Check("the rule compiles", type(test) == "function")
local function Shows(indoors, instance, mounted)
	return test and test({ indoors = indoors, instance = instance, mounted = mounted }) and true or false
end
Check("outdoors: on", Shows(false, false, false))
Check("outdoors on a mount: on", Shows(false, false, true))
Check("indoors in the open world: off", not Shows(true, false, false))
Check("indoors on a mount in the open world: off", not Shows(true, false, true))
Check("indoors in an instance: off", not Shows(true, true, false))
Check("outdoors in an instance: on", Shows(false, true, false))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
