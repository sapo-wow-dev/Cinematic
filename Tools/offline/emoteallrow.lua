-- Emote Vision's one Show in row over every moment, and a row of its own for each moment
-- (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emoteallrow.lua [forever|retail] < /dev/null
-- 2026-12-16, the user: a master row ("emote:all") gates every card, "not bg" to start with for
-- new installs only; the boss kill's two moments (Dungeon, Boss) had no row and now have one.
-- Says PASS or FAIL per check:
--   1 every moment has a row key, an Always setting and its default (a moment added later
--     without one fails here), and the Always of each starts ticked or not as it did
--   2 with every row saying yes a moment waits for nothing; the master saying no stops
--     EVERY moment (the boss kill's two too), and so does a moment's own row alone
--   3 a boss kill's card still waits for its "after" time
--   4 the start rule: "not bg", read by the real rows: a battleground says no to every
--     moment, the open world says yes
--   5 players from before: unset ("") in their settings, saved profiles (wrapped or not) and
--     reset points, a rule they set stays, once (Migrations.lua emoteAllRuleOldV1); a new
--     install reads "not bg" and is left alone
-- luacheck: push ignore 111 112 113 121 122
CinematicDB = {
	profile = "Balanced", liveProfile = "Balanced",
	frameRules = {},
	profiles = { Mine = {}, Set = { frameRules = { ["emote:all"] = "combat" } },
		Cleared = { frameRules = { ["emote:all"] = "" } },
		Wrapped = { settings = {} } },
	profileResetPoints = { Balanced = {} },
}
local ns = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever", "CinematicDev.toc", function()
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	InCombatLockdown = function() return false end
	IsInInstance = function() return false, "none" end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
db.enabled, db.visions, db.emoteVision = true, true, true
ns.IsCineModeOn = function() return true end
ns.BumpSettings()

-- 1: every moment has its row
local keys = ns.EmoteVisionRowKeys()
Check("the row keys are there", #keys > 10, #keys)
local moments = {}
for _, key in ipairs(keys) do
	if key ~= "emote:all" then moments[#moments + 1] = key:sub(7) end
	Check("row " .. key .. " has its Always setting", type(ns.CINE_SHOW_SETTING[key]) == "string",
		tostring(ns.CINE_SHOW_SETTING[key]))
	Check("...and its default", ns.DEFAULTS[ns.CINE_SHOW_SETTING[key]] ~= nil)
end
Check("the boss kill's Dungeon or Boss is listed", (function()
	for _, id in ipairs(moments) do if id == "Boss" then return true end end
end)())
Check("the master's Always starts ticked", ns.DEFAULTS.emoteVisionAllAlways == true)
Check("the Boss row's Always starts ticked", ns.DEFAULTS.emoteVisionAlwaysBoss == true)
Check("the start rule", ns.RULE_DEFAULTS["emote:all"] == "not bg", tostring(ns.RULE_DEFAULTS["emote:all"]))

-- 2 and 3: the answers, the rows set by hand
local rows = {}
local RowOnNow = ns.RowOnNow
ns.RowOnNow = function(row, ...)
	if rows[row] ~= nil then return rows[row] end
	return RowOnNow(row, ...)
end
local function Why(id, after) return ns.EmoteVisionWhy({ kind = id, after = after }) end
for _, key in ipairs(keys) do rows[key] = true end
for _, id in ipairs(moments) do
	Check(id .. ": every row yes, nothing to wait for", Why(id) == nil, Why(id))
end
rows["emote:all"] = false
for _, id in ipairs(moments) do
	local why = Why(id)
	Check(id .. ": the master row says no", type(why) == "string" and why:find("Emote Vision Show in row", 1, true), why)
end
rows["emote:all"] = true
for _, id in ipairs(moments) do
	rows["emote:" .. id] = false
	local why = Why(id)
	Check(id .. ": its own row says no", type(why) == "string" and why:find("its Show in row", 1, true), why)
	rows["emote:" .. id] = true
end
for _, id in ipairs(moments) do
	if id == "Boss" or id == "Dungeon" then
		Check(id .. ": waits for its after time", Why(id, GetTime() + 30) == "just killed", Why(id, GetTime() + 30))
		Check(id .. ": then none", Why(id, GetTime() - 1) == nil, Why(id, GetTime() - 1))
	end
end

-- 4: the start rule, read by the real rule code (a battleground and not)
ns.RowOnNow = RowOnNow
db.frameRules = db.frameRules or {}
db.frameRules["emote:all"] = "not bg"
ns.BumpSettings()
Check("the world: the start rule says yes", ns.RuleShows("emote:all", { world = true, bg = false }) == true,
	tostring(ns.RuleShows("emote:all", { world = true, bg = false })))
Check("a battleground or arena: no", ns.RuleShows("emote:all", { bg = true, battleground = true }) == false,
	tostring(ns.RuleShows("emote:all", { bg = true, battleground = true })))

-- 5: players from before, and a new install
db.frameRules["emote:all"] = nil
Check("not taken for a new install", ns.newInstall ~= true)
ns.db.emoteAllRuleOldV1 = nil
ns.RunMigrations()
Check("player from before: live rule stays unset (\"\")", db.frameRules["emote:all"] == "", tostring(db.frameRules["emote:all"]))
Check("...a saved copy that left it out: \"\"", db.profiles.Mine.frameRules["emote:all"] == "")
Check("...in a wrapped copy", db.profiles.Wrapped.settings.frameRules["emote:all"] == "")
Check("...a copy with their own rule keeps it", db.profiles.Set.frameRules["emote:all"] == "combat or calm")
Check("...a copy that cleared it keeps \"\"", db.profiles.Cleared.frameRules["emote:all"] == "")
Check("...in a reset point", db.profileResetPoints.Balanced.frameRules["emote:all"] == "")
Check("the update marked done", db.emoteAllRuleOldV1 == true)
db.frameRules["emote:all"] = "world"
ns.RunMigrations()
Check("a rule set after the update: stays", db.frameRules["emote:all"] == "world")

CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever")
Check("a new install is taken as one", fresh.newInstall == true)
Check("...reads the rule", fresh.db.frameRules["emote:all"] == "not bg", tostring(fresh.db.frameRules["emote:all"]))
Check("...marked done", fresh.db.emoteAllRuleOldV1 == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
