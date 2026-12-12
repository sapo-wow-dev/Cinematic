-- The camera scripts' watcher with Enable Cameras off (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-11-25-script-watcher-loop.md):
--   python -I Tools/offline/run.py Tools/offline/scriptwatchermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/scriptwatchermatrix.lua forever --base <ref>
-- CameraScripts.lua's per-frame watcher (it works out which scene's on and
-- starts, steps and ends a script): Enable Cameras on or off, with a script
-- playing or nothing. Each cell: whether its loop runs ("loop on"/"loop off").
-- The rule: with Enable Cameras off and nothing of a script left, no loop
-- (the in-game gating test, 2026-11-25: it ran every frame, 90 times in a step).
local client = arg and arg[1] or "forever"
local made = {}
local cvars = { cameraDistanceMaxZoomFactor = "1.9" }
local camZoom = 10
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCameraZoom = function() return camZoom end
	UnitAffectingCombat = function() return false end
	IsIndoors = function() return false end
	-- (No mouse on the camera: the loader's stub answers "stub", which counted as held once a script's
	-- input read asked for the hold itself, ns.GetLastCameraInput, 2026-12-07.)
	IsMouselooking = function() return false end
	IsMouseButtonDown = function() return false end
	-- luacheck: pop
	local create = CreateFrame
	CreateFrame = function(...) -- luacheck: ignore 121
		local frame = create(...)
		local info = debug.getinfo(2, "Sl")
		if info then made[#made + 1] = { frame = frame, at = tostring(info.source):gsub("\\", "/") .. ":" .. info.currentline } end
		return frame
	end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local function FrameAt(file, pattern)
	local n = 0
	for line in io.lines(file) do
		n = n + 1
		if line:find(pattern) then
			for _, each in ipairs(made) do
				if each.at:find(file .. ":" .. n, 1, true) then return each.frame end
			end
		end
	end
	error("matrix: no frame made at " .. file .. " " .. pattern)
end
-- (The file's CreateFrame is its timed one since 2a418e08, so the frame isn't
-- found by where it was made: the file hands it over.)
local watcher = ns.cameraScriptWatcher or FrameAt("Camera/CameraScripts.lua", "^local watcher = CreateFrame")
local db = ns.db
local now = 100
GetTime = function() return now end -- luacheck: ignore 121
db.enabled = true
-- (No scene's trigger on: standing in no one's scene, as at rest with no camera
-- row. The loader's stubs put you on a flight (UnitOnTaxi answers "stub"); its
-- truthy IsMouselooking kept that scene from starting, as if your mouse held the
-- camera, till the honest mouse stubs above, 2026-12-07. Gives the put-back.)
local SCENES = { "ActiveEvent", "CustomKeyScene", "CustomInteractScene", "CustomTravelScene", "SkyridingNow",
	"OnTaxi", "DeathCinematicWanted", "IsRPWalking", "IsAutoRunning", "QuestTalkNow" }
local function NoScene()
	local kept = {}
	for _, name in ipairs(SCENES) do
		kept[name] = ns[name]
		ns[name] = function() return nil end
	end
	return function() for name, fn in pairs(kept) do ns[name] = fn end end
end
-- (Frames of a stopped script's zoom speed easing back to yours: 1.5 s,
-- CameraScripts.lua's ZOOM_RELEASE_TIME. The watcher runs meanwhile, rightly.)
local function EaseBack()
	for _ = 1, 32 do
		now = now + 0.05
		local update = watcher._scripts and watcher._scripts.OnUpdate
		if update then pcall(update, watcher, 0.05) end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "script-watcher-loop",
	fixed = { client = client },
	dims = {
		-- (zoomedOut last: on the old code its held zoom max outlives the cell.)
		{ "script", { "none", "playing", "zoomedOut" } },
		{ "cameras", { "on", "off" } },
		-- (The camera director's latest decision: seen (a watcher frame has
		-- looked at it) or new (decided since): asleep between decisions, the
		-- replay bench's engine map, 2026-12-01.)
		{ "decision", { "seen", "new" } },
		-- (The director running (CineMode's orbit: Core.lua starts it) or not:
		-- off, the watcher works the trigger out each frame itself.)
		{ "director", { "on", "off" } },
	},
	cell = function(c)
		-- (A zoomed-out stop: no scene starts after it, so what's left is the held max.)
		local putBack = c.script == "zoomedOut" and NoScene()
		ns.StopCameraScript()
		camZoom = 10
		db.cameraModes, db.cameraScenes = true, true
		-- (A cell before's held zoom max let go: one frame with the camera back in.)
		ns.SyncFeatureLoops()
		local update = watcher._scripts and watcher._scripts.OnUpdate
		if update then pcall(update, watcher, 0.05) end
		if c.script == "playing" or c.script == "zoomedOut" then
			-- (A slow zoom of its own, played as by hand: still going 2 s later.)
			local zoom = ns.NewCameraScriptStep("zoom")
			zoom.to, zoom.secs, zoom.past = 30, 20, "yes"
			local script = { id = "watcherTest", name = "Watcher test", steps = { zoom }, ending = {}, rules = {} }
			if ns.PlayCameraScript(script) ~= true then
				if putBack then putBack() end
				return "didn't play"
			end
			-- (Stopped with the camera still out past where it began: its raised zoom
			-- max held till you zoom back in. Run 6 of the in-game gating test.)
			if c.script == "zoomedOut" then
				-- (A second of its frames first: its zoom step raises the max.)
				for _ = 1, 20 do
					now = now + 0.05
					local update = watcher._scripts and watcher._scripts.OnUpdate
					if update then pcall(update, watcher, 0.05) end
				end
				camZoom = 30
				ns.StopCameraScript()
				EaseBack()
			end
		end
		db.cameraModes = c.cameras == "on"
		if ns.BumpSettings then ns.BumpSettings() end -- (code before 25707856 has none; set by hand: the kept "a camera wanted" answer asks again, as the menu's change would)
		now = now + 2
		ns.SyncFeatureLoops()
		ns.SetDirectorRunning(c.director == "on")
		ns.SyncFeatureLoops()
		-- (Seen: one watcher frame looks at the decision. New: one comes after.)
		local frame = watcher._scripts and watcher._scripts.OnUpdate
		if frame then pcall(frame, watcher, 0.05) end
		if c.decision == "new" then ns.DirectorSettingsChanged() end
		ns.SyncFeatureLoops()
		local on = watcher._scripts and watcher._scripts.OnUpdate ~= nil
		ns.SetDirectorRunning(false)
		ns.StopCameraScript()
		if putBack then putBack() end
		return on and "loop on" or "loop off"
	end,
	pins = {
		{ "", "loop on" },
		{ "cameras=off script=none", "loop off" },
		{ "cameras=off script=zoomedOut", "loop off" },
		-- (Nothing playing and the director's decision seen: asleep till the
		-- next one. "script=none" isn't asleep here: a scene's script starts.)
		{ "cameras=on script=zoomedOut decision=seen director=on", "loop off" },
	},
})

-- One run per decision (2026-12-03 idle keepers): woken by a director decision
-- with nothing to start, the watcher worked it out in one frame, then spent a
-- second frame finding nothing new before it slept: 2 runs per decision (/perf,
-- "Camera script watcher" 0.21 a frame). Now it sleeps at the end of the first.
-- Old way: ns.perfOld.scriptWatcher. (A script played and stopped by hand
-- with the camera back in: no zoom max held, nothing starts at the decision.)
local function RunsPerDecision(oldWay)
	ns.perfOld = oldWay and { scriptWatcher = true } or nil
	-- (No scene's trigger, from the start: none starts while it settles either.)
	local putBack = NoScene()
	ns.StopCameraScript()
	camZoom = 10
	db.cameraModes, db.cameraScenes = true, true
	if ns.BumpSettings then ns.BumpSettings() end
	ns.SyncFeatureLoops()
	local zoom = ns.NewCameraScriptStep("zoom")
	zoom.to, zoom.secs, zoom.past = 30, 20, "yes"
	ns.PlayCameraScript({ id = "watcherTest", name = "Watcher test", steps = { zoom }, ending = {}, rules = {} })
	for _ = 1, 20 do
		now = now + 0.05
		local update = watcher._scripts and watcher._scripts.OnUpdate
		if update then pcall(update, watcher, 0.05) end
	end
	ns.StopCameraScript() -- (camera back in: no zoom max held; its trigger stopped, so nothing starts)
	now = now + 2
	ns.SetDirectorRunning(true)
	ns.SyncFeatureLoops()
	for _ = 1, 200 do -- (settled first: its zoom eased back, asleep on the decision seen)
		local update = watcher._scripts and watcher._scripts.OnUpdate
		if not update then break end
		now = now + 0.05
		pcall(update, watcher, 0.05)
	end
	ns.DirectorSettingsChanged() -- (a new decision)
	ns.SyncFeatureLoops()
	local runs = 0
	for _ = 1, 5 do
		local update = watcher._scripts and watcher._scripts.OnUpdate
		if not update then break end
		runs = runs + 1
		now = now + 0.05
		pcall(update, watcher, 0.05)
	end
	local asleep = not (watcher._scripts and watcher._scripts.OnUpdate)
	putBack()
	ns.SetDirectorRunning(false)
	ns.perfOld = nil
	return runs, asleep
end
local oldRuns = RunsPerDecision(true)
local newRuns, newAsleep = RunsPerDecision(false)
local runFails = 0
local function RCheck(name, ok, detail)
	if not ok then runFails = runFails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. detail .. ")")
end
RCheck("old way: 2 runs per decision with nothing to start", oldRuns == 2, oldRuns .. " runs")
RCheck("one run per decision with nothing to start, then asleep", newRuns == 1 and newAsleep,
	newRuns .. " runs, asleep " .. tostring(newAsleep))

-- Decisions that change nothing (2026-12-03, run qa976: standing still it woke
-- on every director decision, 4.5 a second in CineMode, 5.6 out, to find
-- nothing): settled (no trigger on, nothing playing), a decision wakes it only
-- if its trigger changed (ns.ScriptWatcherDecided); old way
-- (ns.perfOld.scriptWatcherWake) on every one. Then a trigger coming on (the
-- Skyriding Cam's, stood in) wakes it, and its run acts on it.
local function Decisions(oldWay)
	ns.perfOld = oldWay and { scriptWatcherWake = true } or nil
	ns.StopCameraScript()
	camZoom = 10
	db.cameraModes, db.cameraScenes = true, true
	if ns.BumpSettings then ns.BumpSettings() end
	local stubbed = {}
	local sky = false
	for _, name in ipairs({ "ActiveEvent", "CustomKeyScene", "CustomInteractScene", "CustomTravelScene", "SkyridingNow",
		"OnTaxi", "DeathCinematicWanted", "IsRPWalking", "IsAutoRunning", "QuestTalkNow" }) do
		stubbed[name] = ns[name]
		ns[name] = function() return nil end
	end
	ns.SkyridingNow = function() return sky end
	ns.SetDirectorRunning(true)
	ns.SyncFeatureLoops()
	local function Settle()
		for _ = 1, 200 do
			local update = watcher._scripts and watcher._scripts.OnUpdate
			if not update then return end
			now = now + 0.05
			pcall(update, watcher, 0.05)
		end
	end
	ns.DirectorSettingsChanged()
	ns.SyncFeatureLoops()
	Settle()
	-- (A script stopped above is held back till its trigger's been off 2 s,
	-- CameraScripts.lua's OFF_CLEAR, not settled till then: retail's Skyriding one.)
	for _ = 1, 10 do
		now = now + 0.3
		ns.WakeDirector("test")
		ns.DirectorStep()
		ns.SyncFeatureLoops()
		Settle()
	end
	-- (Five decisions, nothing changed: each a step of the director's with a wake.)
	local woken = 0
	for _ = 1, 5 do
		now = now + 0.3
		ns.WakeDirector("test")
		ns.DirectorStep()
		ns.SyncFeatureLoops()
		if watcher._scripts and watcher._scripts.OnUpdate then woken = woken + 1 end
		Settle()
	end
	-- (The Skyriding Cam's trigger on: one decision.)
	sky = true
	now = now + 0.3
	ns.WakeDirector("test")
	ns.DirectorStep()
	ns.SyncFeatureLoops()
	local wokeForSky = watcher._scripts and watcher._scripts.OnUpdate ~= nil
	local update = watcher._scripts and watcher._scripts.OnUpdate
	if update then now = now + 0.05 pcall(update, watcher, 0.05) end
	local seenSky = ns.ScriptTriggerNow() == "Skyride"
	for name, fn in pairs(stubbed) do ns[name] = fn end
	ns.StopCameraScript()
	ns.SetDirectorRunning(false)
	ns.perfOld = nil
	return woken, wokeForSky and true or false, seenSky
end
local oldWoken = Decisions(true)
local newWoken, newSky, newSeen = Decisions(false)
RCheck("old way: woken on each of 5 decisions that change nothing", oldWoken == 5, oldWoken .. " of 5")
RCheck("settled: none of 5 decisions that change nothing wakes it", newWoken == 0, newWoken .. " of 5")
RCheck("a trigger coming on (Skyriding Cam's): woken by that decision, its run sees it", newSky and newSeen,
	("woken %s, seen %s"):format(tostring(newSky), tostring(newSeen)))
if runFails > 0 then os.exit(1) end
