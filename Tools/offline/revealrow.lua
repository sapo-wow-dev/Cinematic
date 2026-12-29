-- The Minimap page's Reveal row, in place of Not on flight paths (offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/revealrow.lua < /dev/null
-- 2026-12-01: the box (minimapHideOnTaxi) and the ping time slider
-- (minimapPingTime) went. The Reveal row starts with the rule "not taxi";
-- Keep open's Tracking row with "(combat or world) and not taxi". The
-- update: box unticked = both rows' rules cleared (ticks); ticked or never
-- set = the Tracking row's own ticks made a rule with "and not taxi", unless
-- it had a rule. In saved profile copies and reset points too, once; a new
-- install takes the defaults. Then each row's rule on and off a flight path.
-- Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
local TRACK, REVEAL = "minimap:tracking", "minimap:reveal"
-- luacheck: push ignore 111 112 113
CinematicDB = {
	profile = "Cinema", liveProfile = "Cinema", handleMinimap = true, plateNameFriendsV2 = true,
	minimapPingTime = 12, minimapNodesByCursor = false,
	-- (Older updates done, as a real player's: else they set the box back first.)
	minimapNodesOffV1 = true, nodesShowInV1 = true,
	worldShow = { [TRACK] = true }, cityShow = { [TRACK] = true }, combatShow = { [TRACK] = false },
	profiles = {
		Off = { minimapHideOnTaxi = false },
		Ticks = { minimapHideOnTaxi = true, instanceShow = { [TRACK] = true }, worldShow = { [TRACK] = false } },
		Sparse = { handleMinimap = true },
		HadRule = { frameRules = { [TRACK] = "city" } },
		Wrapped = { settings = { minimapHideOnTaxi = false } },
		DotsOn = { minimapNodesByCursor = true },
	},
	profileResetPoints = { Cinema = { minimapHideOnTaxi = false } },
}
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

Check("the row keys", ns.MINIMAP_REVEAL_ROW == REVEAL and ns.MINIMAP_TRACKING_ROW == TRACK)
Check("Reveal row starts with not taxi", ns.RULE_DEFAULTS[REVEAL] == "not taxi", ns.RULE_DEFAULTS[REVEAL])
Check("Tracking row starts with its old ticks and not taxi",
	ns.RULE_DEFAULTS[TRACK] == "(combat or calm or world) and not taxi", ns.RULE_DEFAULTS[TRACK])
Check("no Not on flight paths or ping time defaults", ns.DEFAULTS.minimapHideOnTaxi == nil
	and ns.DEFAULTS.minimapPingTime == nil)
Check("a ping holds it 30 s", ns.MINIMAP_PING_TIME == 30, ns.MINIMAP_PING_TIME)

local db = ns.db
local rules = db.frameRules or {}
Check("box never set (on): Reveal row takes not taxi", rules[REVEAL] == "not taxi", rules[REVEAL])
Check("...Tracking row: its own ticks, and not taxi", rules[TRACK] == "(world or city) and not taxi", rules[TRACK])
Check("...old settings gone", db.minimapHideOnTaxi == nil and db.minimapPingTime == nil)
local off = db.profiles.Off.frameRules or {}
Check("box unticked (a profile): both rules cleared", off[REVEAL] == "" and off[TRACK] == "",
	tostring(off[REVEAL]) .. " / " .. tostring(off[TRACK]))
local ticks = db.profiles.Ticks.frameRules or {}
Check("box ticked (a profile): its own ticks and not taxi", ticks[TRACK] == "(combat or calm or instance) and not taxi",
	ticks[TRACK])
local sparse = db.profiles.Sparse.frameRules or {}
Check("a sparse profile: nothing of its own written", sparse[TRACK] == nil or sparse[TRACK] == ns.RULE_DEFAULTS[TRACK],
	sparse[TRACK])
Check("a rule already: kept, as it was", db.profiles.HadRule.frameRules[TRACK] == "city and not taxi", db.profiles.HadRule.frameRules[TRACK])
local wrapped = db.profiles.Wrapped.settings.frameRules or {}
Check("a wrapped profile unticked: cleared", wrapped[REVEAL] == "" and wrapped[TRACK] == "")
local point = db.profileResetPoints.Cinema.frameRules or {}
Check("a reset point unticked: cleared", point[REVEAL] == "" and point[TRACK] == "")
Check("the update marked done", db.minimapRevealRowV1 == true)
db.frameRules[TRACK] = "world"
ns.RunMigrations()
Check("set after the update: stays", db.frameRules[TRACK] == "world", db.frameRules[TRACK])
db.frameRules[TRACK] = "(world or city) and not taxi"

-- Nearby Dots: its tick in Reveal for (minimapNodesByCursor) is its switch,
-- as its box was: off stays off, its row untouched (2026-12-01).
local DOTS = ns.MINIMAP_DOTS_ROW
Check("Nearby Dots off before: still off, its row untouched", db.minimapNodesByCursor == false
	and db.frameRules[DOTS] == nil and db.worldShow[DOTS] == nil, tostring(db.minimapNodesByCursor))
Check("its row's defaults show (open world)", ns.DotsRowAnywhere({}) == true)
Check("a rule of never: nowhere", ns.DotsRowAnywhere({ frameRules = { [DOTS] = "never" } }) == false)
Check("nothing ticked: nowhere", ns.DotsRowAnywhere({ worldShow = { [DOTS] = false } }) == false)

local fresh, newInstall, realDb = {}, ns.newInstall, ns.db
ns.newInstall, ns.db = true, fresh
ns.RunMigrations()
ns.db, ns.newInstall = realDb, newInstall
Check("new install: no rule written (the defaults fill in)", fresh.frameRules == nil
	or fresh.frameRules[TRACK] == nil, fresh.frameRules and fresh.frameRules[TRACK])

-- The rows' rules on and off a flight path (the facts the game's would give).
if ns.RuleShows and ns.RuleFacts then
	-- (A copy: the shared facts are filled again from the stand-in's answers.)
	local facts = {}
	for k, v in pairs(ns.RuleFacts(false)) do facts[k] = v end
	facts.taxi, facts.world, facts.combat = false, true, false
	Check("Reveal row: off a flight path, shows", ns.RuleShows(REVEAL, facts) == true)
	facts.taxi = true
	Check("Reveal row: on a flight path, doesn't", ns.RuleShows(REVEAL, facts) == false)
	facts.taxi = false
	Check("Tracking row: open world off a flight path, shows", ns.RuleShows(TRACK, facts) == true)
	facts.taxi = true
	Check("Tracking row: on a flight path, doesn't", ns.RuleShows(TRACK, facts) == false)
else
	Check("ns.RuleShows and ns.RuleFacts there", false)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
