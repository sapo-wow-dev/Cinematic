-- The camera director's guard while a camera script plays (Camera/Director.lua
-- OnUpdate), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/directorscript.lua [forever|retail] < /dev/null
-- /perf 2026-12-05 walkreal: walking with the run camera playing, the guard
-- stepped the director every frame (17 a second in a 10 s window, every frame
-- on a long auto-run), only for the script's mouse steering. Now it steps at
-- the walking pace (TICK apart) and reads the mouse steering every frame
-- between. Checked, a second at 60 fps walking with a script playing and the
-- orbit asleep: old (ns.perfOld.directorScriptStep) 60 steps; new about 10,
-- and the mouse steering read on every frame the director didn't step; a wake
-- still steps it that frame. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns = dofile("Tools/offline/load.lua")(client)
GetTime = function() return now end
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local steps, steers = 0, 0
ns.DirectorStep = function() steps = steps + 1 end
ns.UpdateMouseSteer = function() steers = steers + 1 end
ns.NoteHeldCameraInput = function() end
ns.PlayingCameraScript = function() return "run" end
ns.OrbitAsleep = function() return true end
ns.DirectorLive = function() return true end
local pace = { moving = true, quiet = true }
ns.Pace = function() return pace end

local frame = ns.directorFrame
local function Second(old)
	ns.perfOld = old and { directorScriptStep = true } or nil
	steps, steers = 0, 0
	for _ = 1, 60 do
		now = now + 1 / 60
		frame:SetScript("OnUpdate", frame:GetScript("OnUpdate")) -- (kept on: the script keeps it awake)
		local script = frame:GetScript("OnUpdate")
		if script then script(frame, 1 / 60) end
	end
	ns.perfOld = nil
	return steps, steers
end
-- (Running and live, as with a camera picked: its loop on.)
ns.AnyCameraWanted = function() return true end
ns.SetDirectorRunning(true)
if not frame:GetScript("OnUpdate") and frame:GetScript("OnEvent") then
	frame:GetScript("OnEvent")(frame, "PLAYER_FLAGS_CHANGED", "player")
end
Check(frame:GetScript("OnUpdate") ~= nil, "the guard's loop on")
local oldSteps = Second(true)
local newSteps, newSteers = Second(false)
print(("STEPS a second, a script playing, walking: old %d, new %d (steering read %d frames between)"):format(oldSteps,
	newSteps, newSteers))
Check(oldSteps == 60, ("old: stepped every frame (%d)"):format(oldSteps))
Check(newSteps >= 8 and newSteps <= 12, ("new: stepped at the walking pace (%d)"):format(newSteps))
Check(newSteps + newSteers == 60, ("new: the mouse steering read every frame it didn't step (%d + %d)"):format(newSteps,
	newSteers))
-- (A wake between steps: stepped on that frame, not at the next pace step.)
for _ = 1, 3 do
	now = now + 1 / 60
	frame:GetScript("OnUpdate")(frame, 1 / 60)
end
steps = 0
frame:GetScript("OnEvent")(frame, "PLAYER_FLAGS_CHANGED", "player")
now = now + 1 / 60
frame:GetScript("OnUpdate")(frame, 1 / 60)
Check(steps == 1, ("a wake between steps: stepped that frame (%d)"):format(steps))
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
