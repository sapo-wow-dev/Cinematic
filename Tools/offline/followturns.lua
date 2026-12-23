-- Follow Turns (Camera/FollowTurns.lua, the Controls page's Follow tab) on a
-- stand-in game: its tab's switch and Show in row decide whether the Auto-run
-- and RP Walk cameras follow your turns (ns.FollowTurnsOn); Wait and Speed
-- scale the glide around each camera's own numbers (0 changes nothing);
-- Quicker while steering is a tick (on); the built-in cameras' Follow step
-- carries them; the key flips the tab's switch; the row starts as the two
-- camera words; the binding is named and in Bindings.xml.
--   python -I Tools/offline/run.py Tools/offline/followturns.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return math.abs(a - b) < 1e-6 end

local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	UnitAffectingCombat = function() return false end -- (the stand-in's own says "stub": a fight)
end)
local now = 1000
GetTime = function() return now end
local printed = {}
ns.Print = function(text) printed[#printed + 1] = tostring(text) end
local db = ns.db
db.profileChosen, db.offUntilPicked, db.cameraModes = true, nil, true
local ROW, TAB = ns.FOLLOW_TURNS_ROW, ns.FOLLOW_TURNS_TAB_KEY

-- Defaults: what it was before the tab (nothing changes for a player).
Check("defaults: tab on, Speed 0, steering on, corners as each camera did, Always off", ns.DEFAULTS[TAB] == true
	and ns.DEFAULTS.followRunSpeed == 0 and ns.DEFAULTS.followWalkSpeed == 0 and ns.DEFAULTS.followRunSteer == true
	and ns.DEFAULTS.followWalkSteer == true and ns.DEFAULTS.followRunCorners == true and ns.DEFAULTS.followWalkCorners == false
	and ns.DEFAULTS.followTurnAlways == false)
Check("its row starts as the two camera words", ns.RULE_DEFAULTS[ROW] == "cam_run or cam_walk", ns.RULE_DEFAULTS[ROW])
Check("the camera words are words", ns.RULE_WORDS.cam_run ~= nil and ns.RULE_WORDS.cam_walk ~= nil)
Check("Always is the row's own setting", ns.CINE_SHOW_SETTING[ROW] == "followTurnAlways")
Check("the toc lists the file", io.open("Cinematic.toc"):read("*a"):find("Camera\\FollowTurns.lua", 1, true) ~= nil)
Check("the key's binding is in Bindings.xml and named", io.open("Bindings.xml"):read("*a"):find(
	'name="CINEMATIC_FOLLOWTURNS"', 1, true) ~= nil and BINDING_NAME_CINEMATIC_FOLLOWTURNS ~= nil, BINDING_NAME_CINEMATIC_FOLLOWTURNS)

-- Speed: 1 at 0, a quarter more or less a step, a camera each.
db.followRunSpeed, db.followWalkSpeed = 0, 0
Check("speed: 1 and 1 at 0", ns.FollowTurnsSpeed("run") == 1 and ns.FollowTurnsSpeed("walk") == 1)
db.followRunSpeed, db.followWalkSpeed = 2, -3
Check("speed: Auto-run +2 is 1.25^2, RP Walk -3 is 1.25^-3", Near(ns.FollowTurnsSpeed("run"), 1.5625)
	and Near(ns.FollowTurnsSpeed("walk"), 1 / 1.953125), ns.FollowTurnsSpeed("run") .. ", " .. ns.FollowTurnsSpeed("walk"))
db.followRunSpeed, db.followWalkSpeed = nil, nil
Check("speed: unset is 1", ns.FollowTurnsSpeed("run") == 1 and ns.FollowTurnsSpeed("walk") == 1)

-- The steering switch, a camera each.
db.followRunSteer, db.followWalkSteer = nil, nil
Check("steering: on unless set false", ns.FollowTurnsSteer("run") == true and ns.FollowTurnsSteer("walk") == true)
db.followRunSteer = false
Check("steering: off for one camera only", ns.FollowTurnsSteer("run") == false and ns.FollowTurnsSteer("walk") == true)
db.followRunSteer = nil

-- The big-turn switch: what each camera did before (Auto-run on, RP Walk off).
db.followRunCorners, db.followWalkCorners = nil, nil
Check("corners: Auto-run on, RP Walk off to start", ns.FollowTurnsCorners("run") == true and ns.FollowTurnsCorners("walk") == false)
db.followWalkCorners = true
Check("corners: RP Walk's switch turns it on", ns.FollowTurnsCorners("walk") == true)
db.followRunCorners = false
Check("corners: Auto-run's switch turns it off", ns.FollowTurnsCorners("run") == false)
db.followRunCorners, db.followWalkCorners = nil, nil

-- On or off: the tab, then the row (Always, or its rule).
db.frameRules = db.frameRules or {}
now = now + 120 -- (the Calm Timer from load long run out: no fight in what the rows read)
db[TAB] = true
db.frameRules[ROW] = ""
db.followTurnAlways = true
ns.FollowTurnsAsk()
Check("tab on, Always: follows", ns.FollowTurnsOn() == true)
db[TAB] = false
ns.FollowTurnsAsk()
Check("tab off: no follow, whatever the row says", ns.FollowTurnsOn() == false)
db[TAB] = true
db.followTurnAlways = false
db.frameRules[ROW] = "combat" -- (no fight: the rule says no)
ns.FollowTurnsAsk()
now = now + 1
Check("a rule that's false: no follow", ns.FollowTurnsOn() == false)
db.frameRules[ROW] = "not combat"
ns.FollowTurnsAsk()
now = now + 1
Check("a rule that's true: follows", ns.FollowTurnsOn() == true)
-- (Kept a quarter of a second: a change inside it isn't read till the ask.)
db.frameRules[ROW] = "combat"
local same = ns.FollowTurnsOn()
Check("the row is kept a quarter second", same == true)
now = now + 0.6 -- (the rows' own answers are kept half a second too, Frames.lua's SHOWN_KEEP)
Check("...then read again", ns.FollowTurnsOn() == false)
db.frameRules[ROW] = ""
db.followTurnAlways = true
ns.FollowTurnsAsk()
now = now + 0.6

-- The key flips the tab's switch and says so.
db[TAB] = true
Cinematic_ToggleFollowTurns()
Check("key: tab off, and said", db[TAB] == false and printed[#printed] and printed[#printed]:find("Follow Turns", 1, true), printed[#printed])
Check("key: off, no follow", ns.FollowTurnsOn() == false)
Cinematic_ToggleFollowTurns()
Check("key again: tab on, and said", db[TAB] == true and printed[#printed] and printed[#printed]:find("Follow Turns", 1, true))
Check("key again: follows", ns.FollowTurnsOn() == true)

-- Each camera's own tab switch under Glide back.
db.followTurnAlways = true
db["tabOn:Shoulder Cam/followtabs:walk"] = false
ns.FollowTurnsAsk()
Check("a camera's own switch off: it doesn't follow, the other does", ns.FollowTurnsOn("walk") == false and ns.FollowTurnsOn("run") == true)
db["tabOn:Shoulder Cam/followtabs:walk"] = nil
ns.FollowTurnsAsk()
Check("...and on again", ns.FollowTurnsOn("walk") == true)

-- The built-in cameras' Follow step carries the numbers.
local function FollowStep(id)
	local script = ns.FindCameraScript and ns.FindCameraScript(id)
	local found
	local function Look(list)
		for _, step in ipairs(list or {}) do
			if step.k == "follow" then found = step end
			if step.steps then Look(step.steps) end
		end
	end
	Look(script and script.steps)
	return found
end
local runStep, walkStep = FollowStep("run"), FollowStep("walk")
Check("the Auto-run Cam's Follow step is there", runStep ~= nil)
Check("the RP Walk Cam's Follow step is there", walkStep ~= nil)
if runStep and walkStep then
	Check("0 steps: each camera's own numbers (auto-run 0.5 / 1 / 70, RP walk 1.5 / 1.6 / 40)",
		Near(runStep.after, 0.5) and Near(runStep.lazy, 1) and Near(runStep.top, 70)
		and Near(walkStep.after, 1.5) and Near(walkStep.lazy, 1.6) and Near(walkStep.top, 40),
		("%s %s %s | %s %s %s"):format(runStep.after, runStep.lazy, runStep.top, walkStep.after, walkStep.lazy, walkStep.top))
	Check("steering on by default in both", runStep.steer == "yes" and walkStep.steer == "yes")
	Check("corners: Auto-run yes, RP Walk no, as before", runStep.corners == "yes" and walkStep.corners == "no")
	db.followRunSpeed, db.followWalkSpeed, db.followRunSteer, db.followWalkSteer = 2, 2, false, false
	db.followWalkCorners, db.followRunCorners = true, false
	db.runGlideDelay, db.walkGlideDelay = 1, 2
	runStep, walkStep = FollowStep("run"), FollowStep("walk")
	Check("Wait is each camera's own GlideDelay, in seconds", Near(runStep.after, 1) and Near(walkStep.after, 2),
		runStep.after .. ", " .. walkStep.after)
	Check("Speed +2: lazier / 1.5625, top and accel * 1.5625", Near(runStep.lazy, 1 / 1.5625) and Near(runStep.top, 70 * 1.5625)
		and Near(walkStep.top, 40 * 1.5625), runStep.lazy .. ", " .. runStep.top)
	Check("steering switch off: the step's steer is no", runStep.steer == "no" and walkStep.steer == "no")
	Check("corners switches: Auto-run off, RP Walk on", runStep.corners == "no" and walkStep.corners == "yes")
	db.followRunSpeed, db.followWalkSpeed, db.followRunSteer, db.followWalkSteer = nil, nil, nil, nil
	db.followWalkCorners, db.followRunCorners, db.runGlideDelay, db.walkGlideDelay = nil, nil, nil, nil
end

-- A player's own off on the camera's script page still holds (no value moves).
Check("the old gates are untouched: runSwingBehind and walkSwingBehind still default on",
	ns.DEFAULTS.runSwingBehind == true and ns.DEFAULTS.walkSwingBehind == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
