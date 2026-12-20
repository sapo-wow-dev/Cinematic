-- The one-time step that turns Smart off where Nameplate Style's old Show in
-- row could show nothing (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/smartrowoffmatrix.lua [forever|retail] < /dev/null
-- Each case: a saved store, and whether Smart goes off in it. PASS or FAIL.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local CINEMA
for _, profile in ipairs(ns.BUILTIN_PROFILES or {}) do
	if ns.ProfileHasModule(profile.name, "pure-plates") then CINEMA = profile.name break end
end
Check("a built-in has the Cinema nameplates module", CINEMA ~= nil, CINEMA)
CINEMA = CINEMA or "Cinema"

local ROW, TAB = "platemark:show", "tabOn:Nameplates:PlateStyleShow"
local function Live(store, profile)
	local db = { profile = profile or "Mine" }
	for k, v in pairs(store) do db[k] = v end
	ns.SmartOffWhereNeverShown(db)
	return db.plateMarks == false
end
local CASES = {
	{ "live, nothing ticked: off", { targetArrowAlways = false, combatShow = {}, frameRules = {} }, true },
	{ "live, never had the settings: off", {}, true },
	{ "live, Always: kept", { targetArrowAlways = true }, false },
	{ "live, In combat: kept", { targetArrowAlways = false, combatShow = { [ROW] = true } }, false },
	{ "live, Tar enemy: kept", { targetArrowAlways = false, enemyShow = { [ROW] = true } }, false },
	{ "live, a rule: kept", { targetArrowAlways = false, frameRules = { [ROW] = "combat" } }, false },
	{ "live, a cleared rule: off", { targetArrowAlways = false, frameRules = { [ROW] = "" } }, true },
	{ "live, another row's tick: off", { targetArrowAlways = false, combatShow = { cooldowns = true } }, true },
	{ "live, Style tab off over Always: off", { targetArrowAlways = true, [TAB] = false }, true },
}
for _, case in ipairs(CASES) do
	Check(case[1], Live(case[2]) == case[3])
end
Check("live on Cinema, false since the update: kept", not Live({ targetArrowAlways = false }, CINEMA))

local db = { profile = "Mine", targetArrowAlways = true,
	profiles = { [CINEMA] = {}, Mine2 = {}, Wrapped = { settings = { enemyShow = { [ROW] = true } } },
		Off = { plateMarks = false } },
	profileResetPoints = { [CINEMA] = { targetArrowAlways = false } },
	profileBackups = { Mine = { { settings = { targetArrowAlways = false } }, { settings = { targetArrowAlways = true } } } },
	deletedProfiles = { { backups = { { settings = {} } } } },
}
ns.SmartOffWhereNeverShown(db)
Check("the live one kept", db.plateMarks == nil)
Check("a Cinema copy silent about Always: kept", db.profiles[CINEMA].plateMarks == nil)
Check("your own copy with nothing: off", db.profiles.Mine2.plateMarks == false)
Check("a wrapped copy with a tick: kept", db.profiles.Wrapped.settings.plateMarks == nil)
Check("one already off: left", db.profiles.Off.plateMarks == false)
Check("a Cinema reset point unticked by hand: off", db.profileResetPoints[CINEMA].plateMarks == false)
Check("a backup with nothing: off", db.profileBackups.Mine[1].settings.plateMarks == false)
Check("a backup with Always: kept", db.profileBackups.Mine[2].settings.plateMarks == nil)
Check("a deleted profile's backup: off", db.deletedProfiles[1].backups[1].settings.plateMarks == false)

Check("the step ran at login", ns.db.smartRowOffV1 == true)
Check("a new install keeps Smart's default", ns.db.plateMarks == true)

print(fails == 0 and "smartrowoffmatrix: all passed" or ("smartrowoffmatrix: " .. fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
