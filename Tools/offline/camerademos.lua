-- The Camera list's demos (Camera/CameraDemos.lua), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/many.py --clients camerademos
-- Each played from its eye on pretend time: its steps named and lit in turn, the window all the way out and back, its end by
-- itself, no setting changed; what stops or greys one (Stop, your mouse, skyriding, Cinematic off). The camera script itself is a stand-in
-- here (its steps cleaned by the real code, then walked by their times): the real camera is the in-game step's
-- (/cine debug overview camerademos).
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local fails = 0
local function Check(ok, name, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, timers = 100, {}
GetTime = function() return now end
C_Timer.NewTicker = function(every, fn)
	local t = { next = now + every, every = every, fn = fn, Cancel = function(self) self.cancelled = true end }
	timers[#timers + 1] = t
	return t
end
local loops = {}
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, clear) loops[frame] = fn return SetOnUpdate(frame, fn, clear) end

-- The stand-in camera script: { script, paths, leaves = { path, from, to }, over, ending }.
local GAP = 0.35
local cam, played, zoom, input = nil, {}, 12, 0
local function Lay(run, steps, at, paths)
	for _, step in ipairs(steps) do
		if step.k == "together" then
			local most = at
			for _, each in ipairs(step.steps) do most = math.max(most, Lay(run, { each }, at, paths)) end
			at = most
		elseif step.steps then
			at = Lay(run, step.steps, at, paths)
		else
			run.leaves[#run.leaves + 1] = { path = paths[step], from = at, to = at + step.secs }
			at = at + step.secs + GAP
		end
	end
	return at
end
local function Ending(run)
	run.leaves, run.ending = {}, true
	run.over = Lay(run, run.script.ending, now, run.paths)
end
ns.PlayCameraScript = function(script)
	local paths = {}
	local clean = ns.CleanCameraScript(script, script.id, nil, paths)
	cam = { script = clean, paths = paths, leaves = {} }
	cam.stepsOver = Lay(cam, clean.steps, now, paths)
	played[#played + 1] = script
	return true
end
ns.PlayingCameraScript = function() return cam and cam.script end
ns.EndCameraScript = function() if cam and not cam.ending then Ending(cam) end end
ns.CameraScriptActivePaths = function()
	if not cam then return nil end
	local lit = {}
	for _, leaf in ipairs(cam.leaves) do if now >= leaf.from and now < leaf.to then lit[leaf.path] = true end end
	return lit, cam.script.id
end
ns.GetLastCameraInput = function() return input end
GetCameraZoom = function() return zoom end

local function Run(seconds, each)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		now = now + 0.05
		if cam and not cam.ending and now >= cam.stepsOver then Ending(cam) end
		if cam and cam.ending and now >= cam.over then cam = nil end
		local due = {}
		for frame, fn in pairs(loops) do due[#due + 1] = { frame, fn } end
		for _, d in ipairs(due) do if d[1]:IsShown() then d[2](d[1], 0.05) end end
		for _, t in ipairs(timers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
		if each then each() end
	end
end
local function Snapshot()
	local out = {}
	for k, v in pairs(ns.db) do if type(v) ~= "table" then out[k] = v end end
	return out
end
local function Changed(a)
	local b = Snapshot()
	for k, v in pairs(a) do if b[k] ~= v then return k end end
	for k in pairs(b) do if a[k] == nil then return k end end
end

local db, alpha = ns.db, 1
db.enabled = true
local window = CreateFrame("Frame")
window.SetAlpha = function(_, a) alpha = a end
window.GetAlpha = function() return alpha end
local function Click(key)
	local eye = ns.MakeDemoEye(CreateFrame("Button"), key, { notice = true, hide = true, fade = function() return window end })
	eye:GetScript("OnClick")(eye)
end
-- Plays key to its end; watch(run) each frame while it does. Gives the steps lit, in turn, and its length.
local function Whole(key, label, watch)
	Check(ns.ShowMeAvailable(key) and ns.ShowMeBlocked(key, true) == nil, label .. ": can play", ns.ShowMeBlocked(key, true))
	local name, line = ns.DemoInfo(key)
	Check(name and line, label .. ": named", name)
	local was, started, lit = Snapshot(), now, { 1 }
	local Step = ns.DemoNoticeStep
	ns.DemoNoticeStep = function(i, words) if lit[#lit] ~= i then lit[#lit + 1] = i end return Step(i, words) end
	Click(key)
	Check(ns.ShowMeRunning(key) and alpha == 0 and ns.DemoNotice():IsShown(), label .. ": plays, the notice up, the window out", alpha)
	local run, last = ns.DemoPlaying(), now
	if not run then ns.DemoNoticeStep = Step return lit, 0 end
	Run(70, function()
		if ns.ShowMeRunning(key) then
			last = now
			if watch then watch(run) end
		end
	end)
	ns.DemoNoticeStep = Step
	Check(not ns.ShowMeRunning(key) and ns.showMeEndedBy == "itself" and alpha == 1 and not ns.DemoNotice():IsShown(),
		label .. ": ends by itself, the window back", ("%.1f s"):format(last - started))
	Check(cam == nil and not (run.card and run.card:IsShown()), label .. ": nothing left playing")
	Check(Changed(was) == nil and db.showMeRestore == nil, label .. ": no setting changed", Changed(was))
	return lit, last - started
end
local function Names(key)
	local out = {}
	for i, step in ipairs((ns.DemoSteps[key]())) do out[i] = step.name end
	return table.concat(out, ", ")
end
local function Kinds(steps, out)
	out = out or {}
	for _, step in ipairs(steps) do
		out[step.k] = (out[step.k] or 0) + 1
		if step.steps then Kinds(step.steps, out) end
	end
	return out
end

-- Skyriding Cam: only where there's skyriding.
if client ~= "retail" then
	Check(not ns.ShowMeAvailable("camSkyride"), "Skyriding Cam: no demo here")
elseif not ns.SkyrideDemoMoments then
	Check(false, "Skyriding Cam: its moments are there")
else
	local lit, secs = Whole("camSkyride", "Skyriding Cam")
	Check(table.concat(lit, ",") == "1,2,3,4", "Skyriding Cam: each moment lit in turn", table.concat(lit, ","))
	Check(Names("camSkyride") == "Take off, Surge Forward, Aerial Halt, Landing", "Skyriding Cam: its moments", Names("camSkyride"))
	Check(secs > 8 and secs < 20, "Skyriding Cam: not too long", secs)
	local script = played[#played]
	Check(script.rules.window == "ignore", "Skyriding Cam: the open Settings window doesn't pause it")
	Check(not Kinds(script.steps).tilt and Kinds(script.steps).rotate == 2 and script.ending[1].zoom == "yes",
		"Skyriding Cam: no tilt into the ground; round and back; the zoom back at the end")
	db.skyrideSurge, db.skyrideCam = false, false
	lit = Whole("camSkyride", "Skyriding Cam off, no surge")
	Check(Names("camSkyride") == "Take off, Aerial Halt, Landing" and #lit == 3, "Skyriding Cam, no surge: left out", Names("camSkyride"))
	db.skyrideCamZoomOut, db.skyrideHalt = false, false
	Whole("camSkyride", "Skyriding Cam, every moment off")
	Check(Names("camSkyride") == "Take off, Surge Forward, Aerial Halt, Landing", "Skyriding Cam, every moment off: all shown", Names("camSkyride"))
	db.skyrideSurge, db.skyrideCam, db.skyrideCamZoomOut, db.skyrideHalt = nil, nil, nil, nil
	for _, key in ipairs({ "skyrideSurge", "skyrideCam", "skyrideCamZoomOut", "skyrideHalt" }) do
		if db[key] == nil then db[key] = ns.DEFAULTS[key] end
	end
	zoom = db.skyrideCamDistance
	lit = Whole("camSkyride", "Skyriding Cam, already that far out")
	Check(#lit == 3, "Skyriding Cam, already that far out: no empty take off", #lit)
	zoom = 12
	local Now = ns.SkyridingNow
	ns.SkyridingNow = function() return true end
	Check(ns.ShowMeBlocked("camSkyride", true) ~= nil, "Skyriding Cam: greyed while you skyride")
	ns.SkyridingNow = Now
end

-- Quick Cams
do
	local first = #played
	local lit = Whole("camQuick", "Quick Cams")
	Check(table.concat(lit, ",") == "1,2,3" and #played == first + 3, "Quick Cams: three in turn, each lit", table.concat(lit, ","))
	Check(Names("camQuick") == "Look back, Portrait, Zoom out", "Quick Cams: named", Names("camQuick"))
	Check(played[#played].rules.window == "ignore", "Quick Cams: the open Settings window doesn't pause them")
	db.quickEmote_back, db.quickCams = "WAVE", false
	local sent = 0
	local Emote = ns.CamEmote
	ns.CamEmote = function() sent = sent + 1 end
	Whole("camQuick", "Quick Cams off, with an emote")
	Check(sent == 0, "Quick Cams: no emote sent for a demo", sent)
	ns.CamEmote = Emote
	db.quickEmote_back, db.quickCams = ns.DEFAULTS.quickEmote_back, ns.DEFAULTS.quickCams
	-- Your mouse on the camera: the script ends, and no next cam starts.
	Click("camQuick")
	Run(1)
	local count = #played
	input, cam = now, nil
	Run(1)
	Check(not ns.ShowMeRunning("camQuick") and #played == count and alpha == 1, "Quick Cams, you take the camera: over, no next one", #played - count)
	-- One cut short with no input seen (its own Stop key).
	Click("camQuick")
	Run(1)
	count, cam = #played, nil
	Run(1)
	Check(not ns.ShowMeRunning("camQuick") and #played == count, "Quick Cams, one cut short: over, no next one")
	-- Stop: sent back, not left turned round.
	Click("camQuick")
	Run(1)
	ns.StopShowMe()
	Check(cam and cam.ending and alpha == 1, "Quick Cams, Stop: the camera goes back")
	Check(ns.ShowMeBlocked("camQuick", true) ~= nil, "Quick Cams: greyed till it's back")
	Run(5)
	Check(ns.ShowMeBlocked("camQuick", true) == nil, "Quick Cams: back, playable again")
	Click("camQuick")
	Run(1)
	db.enabled = false
	ns.StopShowMe()
	Run(5)
	Check(ns.ShowMeBlocked("camQuick", true) ~= nil and ns.ShowMeBlocked("camControls", true) == nil, "Cinematic off: the real camera's greyed, the picture's not")
	db.enabled = true
end

-- Controls
do
	local pans, turned, near, far, says = {}, 0, 99, 0, {}
	local Step = ns.DemoNoticeStep
	ns.DemoNoticeStep = function(i, words) if words ~= "" then says[words] = i end return Step(i, words) end
	local hooked
	local lit, secs = Whole("camControls", "Controls", function(run)
		if hooked then return end
		hooked = true
		local Put, Zoom, Face = run.view.Put, run.view.Zoom, run.view.you.SetFacing
		run.view.Put = function(pan, ...) pans[#pans + 1] = pan return Put(pan, ...) end
		run.view.Zoom = function(yards) near, far = math.min(near, yards), math.max(far, yards) return Zoom(yards) end
		run.view.you.SetFacing = function(self, facing) turned = math.max(turned, math.abs(facing - math.pi)) return Face(self, facing) end
	end)
	ns.DemoNoticeStep = Step
	Check(table.concat(lit, ",") == "1,2,3,4", "Controls: each tab lit in turn", table.concat(lit, ","))
	Check(Names("camControls") == "Turning, Follow Turns, Mouse Look, Wheel Zoom", "Controls: named as the tabs", Names("camControls"))
	Check(secs > 15 and secs < 22, "Controls: not too long", secs)
	local least, most, jump, last = 0, 0, 0, 0
	for _, pan in ipairs(pans) do
		least, most, jump, last = math.min(least, pan), math.max(most, pan), math.max(jump, math.abs(pan - last)), pan
	end
	Check(least <= -200 and most >= 200, "Controls: the view goes to both people", ("%.0f to %.0f"):format(least, most))
	Check(jump < 45, "Controls: the view never jumps, from one part to the next too", ("%.0f px in a frame"):format(jump))
	Check(turned > 1.2 and turned < 1.6, "Controls: you turn, the view holds", ("%.0f degrees"):format(math.deg(turned)))
	Check(near < 5 and far > 20, "Controls: the wheel goes in and out", ("%.0f to %.0f yards"):format(near, far))
	Check(says.Talking == 1 and says.Targeted == 1 and says["4 yards"] == 4 and says["22 yards"] == 4, "Controls: the notice says it")
end

-- One over another.
Click("camControls")
Run(2)
Click("camQuick")
Check(ns.ShowMeRunning("camQuick") and not ns.ShowMeRunning("camControls") and alpha == 0, "one over another: only the new one")
Run(1)
ns.StopShowMe()
Run(5)
Check(cam == nil and ns.DemoPlaying() == nil and alpha == 1, "stopped: all gone")

print(fails == 0 and "ALL PASS" or ("FAILED: " .. fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
