-- Follow Turns (Camera/FollowTurns.lua, the Controls page's Follow tab) on a
-- stand-in game: a standalone feature for where no camera of ours has the view
-- (the user, 2026-12-23). Its tab's switch and Show in row decide it
-- (ns.FollowAnywhereOn: starts off); Wait and Speed are steps (0 = Default);
-- Quicker while steering is a tick (on), Quicker after a big turn another (off).
-- The Auto-run Cam and the RP Walk Cam follow as their own settings say, as
-- they always did: this tab never gates them, and their numbers are fixed.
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

-- Defaults: the tab ships off (so nothing runs for anyone), Always ticked for when it is turned on, steering tick on.
Check("defaults: tab off, Always on, Wait 0 s, Speed 40 deg/s, corners off, steering on", ns.DEFAULTS[TAB] == false
	and ns.DEFAULTS.followAnyAlways == true and ns.DEFAULTS.followAnyWait == 0 and ns.DEFAULTS.followAnySpeed == 40
	and ns.DEFAULTS.followAnyCorners == false and ns.DEFAULTS.followAnySteer == true)
Check("its row has no rule to start (Always only)", ns.RULE_DEFAULTS[ROW] == nil, ns.RULE_DEFAULTS[ROW])
Check("Always is the row's own setting", ns.CINE_SHOW_SETTING[ROW] == "followAnyAlways")
Check("the toc lists the file", io.open("Cinematic.toc"):read("*a"):find("Camera\\FollowTurns.lua", 1, true) ~= nil)
Check("no key: no binding, no toggle function, no name", io.open("Bindings.xml"):read("*a"):find(
	"CINEMATIC_FOLLOWTURNS", 1, true) == nil and rawget(_G, "Cinematic_ToggleFollowTurns") == nil and rawget(_G, "BINDING_NAME_CINEMATIC_FOLLOWTURNS") == nil)
Check("the Recenter key: a binding, its name, its global, the orbit's and the script follow's calls", io.open("Bindings.xml"):read("*a"):find(
	"CINEMATIC_FOLLOW_RECENTER", 1, true) ~= nil and type(Cinematic_FollowRecenter) == "function"
	and BINDING_NAME_CINEMATIC_FOLLOW_RECENTER ~= nil and type(ns.FollowRecenter) == "function"
	and type(ns.FollowerRecenter) == "function" and type(ns.GetTurnOffset) == "function")
do -- (The binding's own code, as the game runs it on the key: it must reach the orbit's call.)
	local xml = io.open("Bindings.xml"):read("*a")
	local body = xml:match('<Binding name="CINEMATIC_FOLLOW_RECENTER"[^>]*>(.-)</Binding>')
	local fn = body and loadstring(body)
	local real, hits = ns.FollowRecenter, 0
	ns.FollowRecenter = function() hits = hits + 1 end
	local ok, err = pcall(fn or function() error("no body") end)
	ns.FollowRecenter = real
	Check("the Recenter binding's code runs and reaches ns.FollowRecenter (once)", ok and hits == 1, tostring(err) .. " hits " .. hits)
	Check("its key's tab switch is on by default (Cinematic_KeyOn)", Cinematic_KeyOn("CINEMATIC_FOLLOW_RECENTER") == true)
end
Check("nothing of the first draft is left: no per-camera Follow settings", ns.DEFAULTS.followRunSpeed == nil
	and ns.DEFAULTS.followWalkSpeed == nil and ns.DEFAULTS.followTurnAlways == nil
	and ns.DEFAULTS["tabOn:Shoulder Cam/followtabs:run"] == nil)

-- The two cameras: fixed numbers, never gated by this tab.
db.followAnySpeed, db.followAnySteer, db.followAnyCorners = 3, false, true
Check("cameras: Speed 1, steering on, Auto-run corners on, RP Walk off, whatever this tab says",
	ns.FollowTurnsSpeed("run") == 1 and ns.FollowTurnsSpeed("walk") == 1 and ns.FollowTurnsSteer("run") == true
	and ns.FollowTurnsSteer("walk") == true and ns.FollowTurnsCorners("run") == true and ns.FollowTurnsCorners("walk") == false)
db[TAB] = false
Check("cameras: the tab's switch off doesn't stop them", ns.FollowTurnsOn("run") == true and ns.FollowTurnsOn("walk") == true)
db[TAB] = true
db.followAnySpeed, db.followAnySteer, db.followAnyCorners = nil, nil, nil

-- Anywhere's numbers: real values (Wait in seconds, Speed in degrees per second; the glide's own numbers are for 40).
db.followAnySpeed = 40
Check("any speed: 1 at the default 40 deg/s", ns.FollowTurnsSpeed("any") == 1)
db.followAnySpeed = 80
Check("any speed: 80 deg/s is twice", Near(ns.FollowTurnsSpeed("any"), 2))
db.followAnySpeed = 20
Check("any speed: 20 deg/s is half", Near(ns.FollowTurnsSpeed("any"), 0.5))
db.followAnySpeed = 500
Check("any speed: capped at 120 deg/s", Near(ns.FollowTurnsSpeed("any"), 3))
db.followAnySpeed = 0
Check("any speed: a stale 0 (the old steps) reads as the default", ns.FollowTurnsSpeed("any") == 1)
db.followAnySpeed = nil
Check("any speed: unset is the default", ns.FollowTurnsSpeed("any") == 1)
db.followAnyWait = nil
Check("any wait: 0 seconds when unset", ns.FollowAnywhereWait() == 0)
db.followAnyWait = 2.5
Check("any wait: 2.5 is 2.5 seconds", Near(ns.FollowAnywhereWait(), 2.5))
db.followAnyWait = -5
Check("any wait: a stale -5 reads as 0", ns.FollowAnywhereWait() == 0)
db.followAnyWait = 9
Check("any wait: capped at 5 seconds", Near(ns.FollowAnywhereWait(), 5))
db.followAnyWait = nil
db.followAnySteer = nil
Check("any steering: on unless set false", ns.FollowTurnsSteer("any") == true)
db.followAnySteer = false
Check("any steering: the switch turns it off", ns.FollowTurnsSteer("any") == false)
db.followAnySteer = nil
db.followAnyCorners = nil
Check("any corners: off to start", ns.FollowTurnsCorners("any") == false)
db.followAnyCorners = true
Check("any corners: the switch turns it on", ns.FollowTurnsCorners("any") == true)
db.followAnyCorners = nil

-- On or off: the tab, then the row (Always, or its rule).
db.frameRules = db.frameRules or {}
now = now + 120 -- (the Calm Timer from load long run out: no fight in what the rows read)
db[TAB] = true
db.frameRules[ROW] = ""
db.followAnyAlways = false
ns.FollowTurnsAsk()
Check("starts off: tab on, Always off, no rule: no follow", ns.FollowAnywhereOn() == false)
db.followAnyAlways = true
ns.FollowTurnsAsk()
Check("Always ticked: follows", ns.FollowAnywhereOn() == true)
db[TAB] = false
ns.FollowTurnsAsk()
Check("tab off: no follow, whatever the row says", ns.FollowAnywhereOn() == false)
db[TAB] = true
db.followAnyAlways = false
db.frameRules[ROW] = "combat" -- (no fight: the rule says no)
ns.FollowTurnsAsk()
now = now + 1
Check("a rule that's false: no follow", ns.FollowAnywhereOn() == false)
db.frameRules[ROW] = "not combat"
ns.FollowTurnsAsk()
now = now + 1
Check("a rule that's true: follows", ns.FollowAnywhereOn() == true)
-- (Kept a quarter of a second: a change inside it isn't read till the ask.)
db.frameRules[ROW] = "combat"
local same = ns.FollowAnywhereOn()
Check("the row is kept a quarter second", same == true)
now = now + 0.6 -- (the rows' own answers are kept half a second too, Frames.lua's SHOWN_KEEP)
Check("...then read again", ns.FollowAnywhereOn() == false)
db.frameRules[ROW] = ""
ns.FollowTurnsAsk()

-- The built-in cameras' Follow step keeps each camera's own numbers (nothing of this tab).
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
	db.followAnySpeed, db.followAnySteer, db.followAnyCorners, db.followAnyAlways = 4, false, true, true
	runStep, walkStep = FollowStep("run"), FollowStep("walk")
	Check("each camera's own numbers (auto-run 0.5 / 1 / 70, RP walk 1.5 / 1.6 / 40), this tab's settings changing none",
		Near(runStep.after, 0.5) and Near(runStep.lazy, 1) and Near(runStep.top, 70)
		and Near(walkStep.after, 1.5) and Near(walkStep.lazy, 1.6) and Near(walkStep.top, 40),
		("%s %s %s | %s %s %s"):format(runStep.after, runStep.lazy, runStep.top, walkStep.after, walkStep.lazy, walkStep.top))
	Check("steering on in both, corners Auto-run yes, RP Walk no, as before",
		runStep.steer == "yes" and walkStep.steer == "yes" and runStep.corners == "yes" and walkStep.corners == "no")
	db.runGlideDelay, db.walkGlideDelay = 1, 2
	runStep, walkStep = FollowStep("run"), FollowStep("walk")
	Check("Wait is each camera's own GlideDelay, in seconds", Near(runStep.after, 1) and Near(walkStep.after, 2),
		runStep.after .. ", " .. walkStep.after)
	db.runGlideDelay, db.walkGlideDelay = nil, nil
	db.followAnySpeed, db.followAnySteer, db.followAnyCorners, db.followAnyAlways = nil, nil, nil, nil
end

-- A player's own off on the camera's script page still holds (no value moves).
Check("the old gates are untouched: runSwingBehind and walkSwingBehind still default on",
	ns.DEFAULTS.runSwingBehind == true and ns.DEFAULTS.walkSwingBehind == true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
