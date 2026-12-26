-- Follow Turns (Camera/FollowTurns.lua, the Controls page's Follow tab) on a
-- stand-in game: a standalone feature for where no camera of ours has the view
-- (the user, 2026-12-23). Its tab's switch and Show in row decide it
-- (ns.FollowAnywhereOn: starts off); one slider, Smoothness (the saved Speed). Wait, Follow while turning,
-- Drift back and the two Quicker settings have no control since 2026-12-24; a value saved before still counts.
-- During the Auto-run Cam and the RP Walk Cam too (the user, 2026-12-25: their own switches went).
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
Check("defaults: tab off, Always on, Wait 0 s, Speed 40 deg/s, corners on, steering on", ns.DEFAULTS[TAB] == false
	and ns.DEFAULTS.followAnyAlways == true and ns.DEFAULTS.followAnyWait == 0 and ns.DEFAULTS.followAnySpeed == 40
	and ns.DEFAULTS.followAnyCorners == true and ns.DEFAULTS.followAnySteer == true)
Check("its row has no rule to start (Always only)", ns.RULE_DEFAULTS[ROW] == nil, ns.RULE_DEFAULTS[ROW])
Check("Always is the row's own setting", ns.CINE_SHOW_SETTING[ROW] == "followAnyAlways")
Check("the toc lists the file", io.open("Cinematic.toc"):read("*a"):find("Camera\\FollowTurns.lua", 1, true) ~= nil)
Check("no key: no binding, no toggle function, no name", io.open("Bindings.xml"):read("*a"):find(
	"CINEMATIC_FOLLOWTURNS", 1, true) == nil and rawget(_G, "Cinematic_ToggleFollowTurns") == nil and rawget(_G, "BINDING_NAME_CINEMATIC_FOLLOWTURNS") == nil)
Check("no Recenter key (tried and removed 2026-12-24): no binding, global or name", io.open("Bindings.xml"):read("*a"):find(
	"FOLLOW_RECENTER", 1, true) == nil and rawget(_G, "Cinematic_FollowRecenter") == nil
	and rawget(_G, "BINDING_NAME_CINEMATIC_FOLLOW_RECENTER") == nil and ns.FollowRecenter == nil and ns.ViewBehind == nil)
Check("nothing of the first draft is left: no per-camera Follow settings", ns.DEFAULTS.followRunSpeed == nil
	and ns.DEFAULTS.followWalkSpeed == nil and ns.DEFAULTS.followTurnAlways == nil
	and ns.DEFAULTS["tabOn:Shoulder Cam/followtabs:run"] == nil)

-- Which cameras it stays out for: any but the two it runs along with, whose name also lingers around their script.
do
	local rides, script, taxi = false, nil, false
	local was = { ns.activeCam, ns.CameraScriptRides, ns.PlayingCameraScript, ns.OnTaxi }
	ns.CameraScriptRides = function() return rides end
	ns.PlayingCameraScript = function() return script end
	ns.OnTaxi = function() return taxi end
	for _, c in ipairs({
		{ nil, false, nil, false, false, "no camera" }, { "run", true, {}, false, false, "the Auto-run Cam's script" },
		{ "walk", true, {}, false, false, "the RP Walk Cam's script" }, { "run", false, nil, false, false, "auto-run, its script just over" },
		{ "run", false, {}, false, true, "a script of yours that follows by itself" }, { "idle", false, {}, false, true, "the AFK camera" },
		{ "quest", false, nil, false, true, "the quest camera" }, { nil, false, nil, true, true, "a flight" },
	}) do
		ns.activeCam, rides, script, taxi = c[1], c[2], c[3], c[4]
		Check(("stays out: %s: %s"):format(c[6], tostring(c[5])), ns.FollowTurnsStaysOut() == c[5])
	end
	ns.activeCam, ns.CameraScriptRides, ns.PlayingCameraScript, ns.OnTaxi = was[1], was[2], was[3], was[4]
end
db[TAB] = true

-- Follow while turning (followAnyChase): 0 is Off to start; a stale or odd number reads inside 5..180.
Check("chase: 30 degrees to start", ns.DEFAULTS.followAnyChase == 30)
db.followAnyChase = nil
Check("chase: unset is the default, 30", ns.FollowTurnsChase() == 30)
db.followAnyChase = 45
Check("chase: 45 reads 45", ns.FollowTurnsChase() == 45)
db.followAnyChase = 2
Check("chase: 2 reads the least, 5", ns.FollowTurnsChase() == 5)
db.followAnyChase = 500
Check("chase: capped at 180", ns.FollowTurnsChase() == 180)
db.followAnyChase = -10
Check("chase: below 0 is Off", ns.FollowTurnsChase() == 0)
db.followAnyChase = "x"
Check("chase: junk is the default, 30", ns.FollowTurnsChase() == 30)
db.followAnyChase = nil

-- Drift back (followAnyDrift): seconds after a fight, 3 to start; 0 is Off; 0..10.
Check("drift: 3 seconds to start", ns.DEFAULTS.followAnyDrift == 3)
db.followAnyDrift = nil
Check("drift: unset is the default, 3", ns.FollowTurnsDrift() == 3)
db.followAnyDrift = 0
Check("drift: 0 is Off", ns.FollowTurnsDrift() == 0)
db.followAnyDrift = 6.5
Check("drift: 6.5 reads 6.5", ns.FollowTurnsDrift() == 6.5)
db.followAnyDrift = 99
Check("drift: capped at 10", ns.FollowTurnsDrift() == 10)
db.followAnyDrift = -4
Check("drift: below 0 is Off", ns.FollowTurnsDrift() == 0)
db.followAnyDrift = "x"
Check("drift: junk is the default, 3", ns.FollowTurnsDrift() == 3)
db.followAnyDrift = nil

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
-- Smoothness (2026-12-24): the same saved Speed, shown as the seconds a 180 takes to come round. Nothing is
-- migrated, so nothing may be written till the slider is moved.
Check("smoothness: 1.5 s to start", ("%.1f"):format(ns.FollowTurnsSmoothness()) == "1.5", ns.FollowTurnsSmoothness())
Check("smoothness: reading it saves nothing", rawget(db, "followAnySpeed") == nil or db.followAnySpeed == 40)
do
	local last = math.huge
	for speed = 10, 120, 5 do -- (every Speed the old slider could save)
		db.followAnySpeed = speed
		local seconds = ns.FollowTurnsSmoothness()
		Check(("smoothness: a saved Speed of %d stays, %.1f s, quicker than the one before"):format(speed, seconds),
			db.followAnySpeed == speed and seconds < last and seconds > 0.2 and seconds < 7.5)
		last = seconds
	end
	for tenths = 7, 40 do -- (every step of the slider)
		ns.SetFollowTurnsSmoothness(tenths / 10)
		local got = ns.FollowTurnsSmoothness()
		Check(("smoothness: %.1f s saved reads back"):format(tenths / 10), ("%.1f"):format(got) == ("%.1f"):format(tenths / 10),
			("%.3f, Speed %.1f"):format(got, db.followAnySpeed))
	end
	ns.SetFollowTurnsSmoothness(1.5)
	Check("smoothness: 1.5 s is the default Speed itself", db.followAnySpeed == 40)
end
db.followAnySpeed = nil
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
Check("any corners: on to start", ns.FollowTurnsCorners("any") == true)
db.followAnyCorners = false
Check("any corners: the switch turns it off", ns.FollowTurnsCorners("any") == false)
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

-- The built-in RP walk and auto-run cameras have no Follow step of their own, whatever a player saved for it. The
-- Skyriding camera keeps its.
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
for _, cam in ipairs({ "run", "walk" }) do
	Check(cam .. ": the built-in script is there", ns.FindCameraScript(cam) ~= nil)
	for _, saved in ipairs({ "nothing", "on", "off" }) do
		db[cam .. "SwingBehind"] = saved == "on" or (saved == "nothing" and nil)
		Check(("%s: no Follow step, %s saved for the old switch"):format(cam, saved), FollowStep(cam) == nil)
	end
	db[cam .. "SwingBehind"] = nil
	Check(cam .. ": the old switch and its Wait have no default left",
		ns.DEFAULTS[cam .. "SwingBehind"] == nil and ns.DEFAULTS[cam .. "GlideDelay"] == nil)
end
local autoCams = io.open("Camera/AutoCamsPage.lua"):read("*a")
Check("the Auto Cams page has no Follow your turns", autoCams:find("Follow your turns", 1, true) == nil
	and autoCams:find("SwingBehind", 1, true) == nil)
if ns.isRetail then Check("Skyriding keeps its own Follow step", FollowStep("skyride") ~= nil) end

-- Follow while moving (the user, 2026-12-24): needs the game's Camera Following Style on Never adjust
-- camera, or Respect Blizzard setting off (CineMode holds it). Both switches default on.
Check("Follow while moving and Respect default on", ns.DEFAULTS.followMoveOn == true and ns.DEFAULTS.followMoveRespect == true)
do
	local style, real = "0", GetCVar
	GetCVar = function(name) if name == "cameraSmoothStyle" then return style end return real(name) end
	db[TAB] = false
	Check("moving: the tab off is off", ns.FollowMovingState() == "off")
	db[TAB] = true
	for _, c in ipairs({
		{ "0", true, true, "works" }, { "0", false, true, "works" }, { "1", true, true, "blocked" },
		{ "4", true, true, "blocked" }, { "2", true, true, "blocked" }, { "1", false, true, "works" },
		{ "4", false, true, "works" }, { "2", false, true, "works" }, { "0", true, false, "idle" },
		{ "1", true, false, "idle" },
	}) do
		style, db.followMoveRespect, db.followMoveOn = c[1], c[2], c[3]
		local got = ns.FollowMovingState()
		Check(("moving: style %s, Respect %s, Follow while moving %s: %s"):format(c[1], tostring(c[2]), tostring(c[3]), c[4]),
			got == c[4], got)
	end
	local tab = ns.followTurnsTab
	if tab then
		style, db.followMoveRespect, db.followMoveOn = "1", true, true
		tab.warn.Refresh()
		Check("the message shows when it can't work", tab.warnBox:IsShown() and tab.warn:GetHeight() > 6)
		style = "0"
		tab.warn.Refresh()
		Check("the message hides when Never adjust camera is on", not tab.warnBox:IsShown() and tab.warn:GetHeight() == 6)
	end
	GetCVar = real
	db[TAB], db.followMoveRespect, db.followMoveOn = nil, nil, nil
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
