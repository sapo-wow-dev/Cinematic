-- Smart Style's rows to start with (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/smartdefaults.lua < /dev/null
-- 2026-12-09, the user's Forever settings: the Ultra responsive nameplates
-- rows, every one unticked but Default's, as a new install's and a Reset's
-- ("the only rule i want on is default", "the idea is to simplify"). A player
-- from before keeps their rows, names and rules; the Cinema profiles (Ultra
-- responsive nameplates) keep theirs ticked. Loads twice: a fresh install,
-- then a player from before. Says PASS or FAIL per check.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (": " .. tostring(detail)) or ""))
end

local ORDER = "tapped,targetOutOfRange,target,mouseover,focus,allPast40,allPast28,allIn11,npc,aggroother,aggro"
local SHOW = { tapped = "tappedMarkShow", targetOutOfRange = "targetOutOfRangeMarkShow", target = "targetArrowShow",
	mouseover = "mouseoverMarkShow", focus = "focusMarkShow", allPast40 = "allPast40MarkShow",
	allPast28 = "allPast28MarkShow", allIn11 = "allIn11MarkShow", npc = "npcMarkShow",
	aggroother = "aggrootherMarkShow", aggro = "aggroMarkShow" }

-- luacheck: push ignore 111 112 113 121 122
-- A fresh install.
CinematicDB = nil
local ns = dofile("Tools/offline/load.lua")("forever")
-- luacheck: pop
local db = ns.db
Check("fresh: the rows in the user's order", db.markOrder == ORDER, db.markOrder)
local on = {}
for id in ORDER:gmatch("[^,]+") do
	local value = ns.TargetMarkSetting("Show", id)
	if value then on[#on + 1] = id end
end
Check("fresh: every row unticked", #on == 0, table.concat(on, ","))
Check("fresh: Default ticked", ns.TargetMarkSetting("Show", "others") and true or false)
Check("fresh: Smart Style on", db.plateMarks == true)
Check("fresh: the rows' names", ns.MarkRowOwnName(db, "allPast40") == "Fade 40"
	and ns.MarkRowOwnName(db, "npc") == "Fade non elite"
	and ns.MarkRowOwnName(db, "targetOutOfRange") == "Target out of range"
	and ns.MarkRowOwnName(db, "aggroother") == "Aggro not on you" and ns.MarkRowOwnName(db, "target") == nil)
Check("fresh: Fade non elite's rule", db.frameRules.npcWhen == "combat and elite40", db.frameRules.npcWhen)
Check("fresh: Fade non elite's rule reads (out of a fight: no fit)", ns.RuleTest("npcWhen") ~= nil
	and ns.RuleShows("npcWhen", {}) == false)
-- Their looks the module's: ticking one gives Cinema's.
local looks = {
	{ "targetOutOfRange", "Alpha", 0.5 }, { "targetOutOfRange", "Style", "arrow" },
	{ "targetOutOfRange", "PlateColor", "custom" }, { "allPast40", "Alpha", 0.5 }, { "allPast28", "Alpha", 0.8 },
	{ "allIn11", "Alpha", 0.95 }, { "allPast40", "Style", "none" }, { "npc", "Alpha", 0.5 },
	{ "npc", "PlateWidth", 0.7 }, { "aggroother", "Style", "none" }, { "aggroother", "PlateColor", "custom" },
	{ "aggro", "Style", "none" }, { "tapped", "PlateColor", "custom" }, { "focus", "Style", "diamond" },
}
for _, look in ipairs(looks) do
	local value = ns.TargetMarkSetting(look[2], look[1])
	Check("fresh: " .. look[1] .. "'s " .. look[2], value == look[3], tostring(value))
end
Check("fresh: Target out of range's bar colored", db.targetOutOfRangeColorBar == true)
Check("fresh: Mouseover in fights", db.mouseoverWhen == false and db.mouseoverWhenCombat == true)
Check("fresh: Fade 40 in fights, enemies and friends", db.allPast40When == false and db.allPast40WhenCombat
	and db.allPast40WhenEnemy and db.allPast40WhenFriendly)
-- Plates fit only Default's row: nothing else ticked.
-- The Cinema profiles (Almost always: Ultra responsive nameplates) keep theirs ticked.
local base = ns.ProfileBase("Cinema")
local off = {}
for id, key in pairs(SHOW) do
	if not base[key] then off[#off + 1] = id end
end
table.sort(off)
Check("Cinema: every row still ticked", #off == 0, table.concat(off, ","))
Check("Cinema: the same order", base.markOrder == ORDER)

-- luacheck: push ignore 111 112 113 121 122
-- A player from before: their own rows (a Normal NPC row of theirs, Always),
-- every setting saved as Core fills them, no names, no rule.
local old = { markOrder = "target,mouseover,focus,aggro,npc", targetArrowShow = true, mouseoverMarkShow = true,
	focusMarkShow = true, aggroMarkShow = true, npcMarkShow = true, npcWhen = true, npcMarkAlpha = 1,
	aggroMarkStyle = "same", markNames = {}, frameRules = {}, profile = "Mine", liveProfile = "Mine",
	plateNameFriendsV2 = true,
	-- (Their own profile saved as changes from the old defaults: their Normal
	-- NPC row; a built-in Cinema copy; a reset point.)
	profiles = { Mine = { markOrder = "target,mouseover,focus,aggro,npc", npcMarkShow = true, npcWhen = true },
		Cinema = { combatOnEnter = true } },
	profileResetPoints = { Mine = { combatOnEnter = true } } }
CinematicDB = old
local ns2 = dofile("Tools/offline/load.lua")("forever")
-- luacheck: pop
local db2 = ns2.db
Check("before: their order kept", db2.markOrder == "target,mouseover,focus,aggro,npc", db2.markOrder)
Check("before: their rows still ticked", db2.targetArrowShow and db2.mouseoverMarkShow and db2.focusMarkShow
	and db2.aggroMarkShow and db2.npcMarkShow and true or false)
Check("before: their Normal NPC row's own (no name, no rule, Always)", ns2.MarkRowOwnName(db2, "npc") == nil
	and db2.frameRules.npcWhen == "" and db2.npcWhen == true and db2.npcMarkAlpha == 1,
	tostring(db2.markNames.npc) .. " / " .. tostring(db2.frameRules.npcWhen))
Check("before: Aggro on you's mark kept", db2.aggroMarkStyle == "same", db2.aggroMarkStyle)
local mine, point, cinema = db2.profiles.Mine, db2.profileResetPoints.Mine, db2.profiles.Cinema
Check("before: their profile's rows the old defaults' where unset", mine.targetArrowShow == true
	and mine.mouseoverMarkShow == true and mine.focusMarkShow == true and mine.aggroMarkShow == true
	and mine.aggroMarkStyle == "same" and mine.npcMarkAlpha == 1 and mine.mouseoverWhen == true)
Check("before: their profile's own order and rows kept", mine.markOrder == "target,mouseover,focus,aggro,npc"
	and mine.npcMarkShow == true and mine.npcWhen == true)
Check("before: their profile's Normal NPC row no name, no rule", mine.markNames and mine.markNames.npc == ""
	and mine.frameRules and mine.frameRules.npcWhen == "", tostring(mine.markNames and mine.markNames.npc))
Check("before: the reset point the old order", point.markOrder == "target,mouseover,focus,aggro"
	and point.targetArrowShow == true, point.markOrder)
Check("before: the Cinema copy left to its built-in", cinema.markOrder == nil and cinema.targetArrowShow == nil
	and cinema.markNames == nil)
Check("before: once (marked done)", db2.smartRowsOldV1 == true)

print(fails == 0 and "all passed" or (fails .. " failed"))
