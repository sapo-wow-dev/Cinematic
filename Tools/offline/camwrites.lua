-- The cameras' setting writes, /perf 2026-12-06 (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/camwrites.lua < /dev/null
-- Every SetCVar costs the game ~0.7 ms (its CVAR_UPDATE listeners: the XP
-- bar redraws), and each one woke our update tick's second half, the camera
-- director, the Shoulder Cam's self select and its resting driver. Checked:
--   1. The Shoulder Cam's turn strengths (talk turn, target turn) follow
--      their smooth curve (ns.ShoulderTurnStrength), NOT steps: the game's
--      focus follows the strength, so a step is a snap on screen (20 steps,
--      v2.1.45-v2.1.48, made both turns stutter: a player's report
--      2026-12-09). 0 and 1 exact, never down on the way up, no frame of a
--      3 s ease at 60 fps moving it more than the curve does.
--   2. Our own camera writes known (ns.IsOwnCameraWrite): ours while the
--      setting holds what we wrote, any case of its name; not once someone
--      else changed it; never a setting we never wrote; not with
--      ns.perfOld.ownCameraWake. Each CVAR_UPDATE listener asks it first.
--   3. The camera scripts' turn speeds: past 5% AND a step of at least
--      MIN_STEP; a sway from the lowest setting to 175 and back sends far
--      fewer writes than 5% alone, and still turns within 1% of the distance.
--   4. Quest Cam's zoom ease back: past a 15% step, not every frame.
--   5. Chat Cam's debug log: off unless chatCamDebugOn.
-- PASS or FAIL lines, then ALL PASSED or N FAILED.
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Read(path)
	local file = io.open(path)
	local text = file and file:read("*a") or ""
	if file then file:close() end
	return text
end

-- luacheck: push ignore 111 112 113 121 122
-- (The game's GetCVar/SetCVar ignore the name's case; the writes counted by name.)
local cvars, writes, made = {}, {}, {}
local clock = 100
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetCVar = function(name) return type(name) == "string" and cvars[name:lower()] or "0" end
	SetCVar = function(name, value)
		cvars[name:lower()] = tostring(value)
		writes[name] = (writes[name] or 0) + 1
	end
	GetTime = function() return clock end
	GetCameraZoom = function() return 10 end
	UnitAffectingCombat = function() return false end
	GetPlayerFacing = function() return 1 end
	for _, way in ipairs({ "Left", "Right", "Up", "Down", "In", "Out" }) do
		_G["MoveView" .. way .. "Start"] = function() end
		_G["MoveView" .. way .. "Stop"] = function() end
	end
	-- (Which file made each frame: the camera script watcher's found by its line.)
	local create = CreateFrame
	CreateFrame = function(...)
		local frame = create(...)
		local info = debug.getinfo(2, "Sl")
		if info then made[#made + 1] = { frame = frame, at = tostring(info.source):gsub("\\", "/") .. ":" .. info.currentline } end
		return frame
	end
end)
-- luacheck: pop
ns.perfOld = nil

-- 1. Turn strengths on their smooth curve, not in steps.
do
	local Strength = ns.ShoulderTurnStrength
	Check(type(Strength) == "function", "ns.ShoulderTurnStrength there")
	if Strength then
		Check(Strength(0) == 0 and Strength(1) == 1, ("0 -> %s, 1 -> %s (exact ends)"):format(Strength(0), Strength(1)))
		local frames, worst, off, last, down, values, text = 180, 0, 0, nil, false, 0, nil
		for i = 0, frames do -- (3 s at 60 fps)
			local share = i / frames
			local k = Strength(share)
			local curve = share * share * (3 - 2 * share)
			off = math.max(off, math.abs(k - curve))
			if last then
				if k < last then down = true end
				worst = math.max(worst, k - last)
			end
			last = k
			local now = ("%.3f"):format(k) -- (talk yaw 1; as SetTalkShare formats it)
			if now ~= text then values, text = values + 1, now end
		end
		-- (The curve's steepest frame is 1.5/180 ~= 0.0083; a 0.05 step is 6 times that.)
		Check(off < 1e-9 and worst <= 1.5 / frames + 1e-9,
			("smooth: at most %.4f a frame, %.4f off the curve (steps would be 0.05)"):format(worst, off))
		Check(not down, "the strength never goes down on the way up")
		Check(values > 100, ("a 3 s turn: %d values a setting (each a write; a step's ~21 stutters)"):format(values))
	end
	local text = Read("Camera/ShoulderCam.lua")
	local talk = text:match("local function SetTalkShare%(yours, share%)%s*local k = ([%w_.]+)%(share%)")
	local aim = text:match("local function SetAimShare%(yours, share%)%s*local k = ([%w_.]+)%(share%)")
	Check(talk == "ns.ShoulderTurnStrength" and aim == talk, ("both turns go by it (talk %s, target %s)"):format(
		tostring(talk), tostring(aim)))
end

-- 2. Our own camera writes.
do
	Check(type(ns.IsOwnCameraWrite) == "function" and type(ns.NoteOwnCameraWrite) == "function",
		"ns.IsOwnCameraWrite and ns.NoteOwnCameraWrite there")
	ns.SetHeldSpeed("camwrites", "cameraYawMoveSpeed", 37.5)
	Check(GetCVar("cameraYawMoveSpeed") == "37.50", ("the speed written (%s)"):format(tostring(GetCVar("cameraYawMoveSpeed"))))
	Check(ns.IsOwnCameraWrite("cameraYawMoveSpeed"), "a speed we wrote: ours")
	Check(ns.IsOwnCameraWrite("CAMERAYAWMOVESPEED"), "...whatever the case of its name (the game's event's)")
	ns.perfOld = { ownCameraWake = true }
	Check(not ns.IsOwnCameraWrite("cameraYawMoveSpeed"), "ns.perfOld.ownCameraWake: never ours (as before)")
	ns.perfOld = nil
	cvars.camerayawmovespeed = "90"
	Check(not ns.IsOwnCameraWrite("cameraYawMoveSpeed"), "changed by someone else after: not ours")
	Check(not ns.IsOwnCameraWrite("cameraPitchMoveSpeed"), "a setting we never wrote: not ours")
	Check(not ns.IsOwnCameraWrite(nil) and not ns.IsOwnCameraWrite(5), "no name: not ours")
	ns.NoteOwnCameraWrite("test_cameraOverShoulder", "1.20")
	cvars.test_cameraovershoulder = "1.2"
	Check(ns.IsOwnCameraWrite("test_cameraOverShoulder"), "the game's own way of writing the number back (1.2): ours")
	ns.ReleaseSpeed("camwrites", "cameraYawMoveSpeed")
	-- (Each listener asks first: the update tick, the director, the self select, the resting driver.)
	local core, director, shoulder = Read("Core.lua"), Read("Camera/Director.lua"), Read("Camera/ShoulderCam.lua")
	-- (Other wakes' filters may sit between since 611b38fd: the skip first, then the mark.)
	local skipAt = core:find('if event == "CVAR_UPDATE" and ns%.IsOwnCameraWrite%(name%) then return end')
	local markAt = skipAt and core:find("idleTick%.rest%.dirty = true", skipAt)
	Check(skipAt ~= nil and markAt ~= nil and markAt - skipAt < 2000,
		"the update tick's watch skips our own writes before it marks its second half")
	Check(director:find('if event == "CVAR_UPDATE" and ns%.IsOwnCameraWrite and ns%.IsOwnCameraWrite%(name%) then return end%s*'
		.. 'local padOnly') ~= nil, "the director's events skip our own writes before a rouse")
	Check(shoulder:find('if event == "CVAR_UPDATE" and ns%.IsOwnCameraWrite and ns%.IsOwnCameraWrite%(name%) then return end%s*'
		.. 'stand%.Soon') ~= nil, "the self select skips our own writes")
	Check(shoulder:find('elseif drive%.asleep and not %(ns%.IsOwnCameraWrite and ns%.IsOwnCameraWrite%(name%)%) then') ~= nil,
		"the resting driver skips our own speed writes")
	-- (The write is timed while the profiler records, since 8527d483.)
	Check(shoulder:find("ns%.NoteOwnCameraWrite%(cvar, value%) end%s*if ns%.profiling then [^\n]- else SetCVar%(cvar, value%) end") ~= nil,
		"the Shoulder Cam's writes noted as ours")
end

-- 3. The camera scripts' turn speeds: a minimum step.
do
	local text = Read("Camera/CameraScripts.lua")
	local change = tonumber(text:match("local CHANGE = ([%d.]+)"))
	local minStep = tonumber(text:match("math%.abs%(setting %- m%.sent%) >= ([%d.]+) or"))
	Check(change == 0.05 and minStep and minStep >= 1, ("the turn's write asks 5%% and a step of %s or more"):format(
		tostring(minStep)))
	if change and minStep then
		-- (A slow sway: the setting from the lowest (1) up to 30 and back over
		-- 3 s, eased, at 93 fps, four sways: the low end, where the step
		-- counts. The distance turned adds up the setting sent, as the
		-- scripts do.)
		local function Sway(step)
			local sent, count, done, wanted = 1, 0, 0, 0
			local fps, T = 93, 3
			for _ = 1, 4 do
				for i = 1, T * fps do
					local p = math.min(i / fps, T - i / fps) / (T / 2)
					p = p * p * (3 - 2 * p)
					local setting = math.max(1, 30 * p)
					wanted = wanted + setting / fps
					local diff = math.abs(setting - sent)
					if diff > sent * change and diff >= step then sent, count = setting, count + 1 end
					done = done + sent / fps
				end
			end
			return count, done, wanted
		end
		local old = Sway(0)
		local new, done, wanted = Sway(minStep)
		Check(new < old, ("four slow sways to 30: %d writes (5%% alone %d)"):format(new, old))
		Check(math.abs(done - wanted) / wanted < 0.01, ("the speed sent stays on the curve: %.1f of %.1f (within 1%%)"):format(
			done, wanted))
	end
	-- (The built-in run and walk cameras played, standing in, 60 s at 93 fps
	-- after 5 s in: each speed setting's writes a second, old (5% alone,
	-- ns.perfOld.scriptMinStep) and new.)
	local watcher
	local at = 0
	for line in io.lines("Camera/CameraScripts.lua") do
		at = at + 1
		if line:find("^local watcher = CreateFrame") then
			for _, each in ipairs(made) do
				if each.at:find("Camera/CameraScripts.lua:" .. at, 1, true) then watcher = each.frame end
			end
		end
	end
	Check(watcher ~= nil, "the camera script watcher's frame found")
	if watcher and ns.PlayCameraScript and ns.CameraScriptToPlay then
		ns.db.enabled, ns.db.outsideCineCameras = true, true
		ns.ClaimCamera = function() return true end
		local fps = 93
		local function Play(which, old)
			cvars.camerayawmovespeed, cvars.camerapitchmovespeed, cvars.camerazoomspeed = "180", "90", "20"
			ns.perfOld = old and { scriptMinStep = true } or nil
			if ns.StopCameraScript then pcall(ns.StopCameraScript) end
			ns.PlayCameraScript(ns.CameraScriptToPlay(which))
			if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
			local errors = 0
			local function Run(seconds)
				for _ = 1, seconds * fps do
					clock = clock + 1 / fps
					local update = watcher._scripts and watcher._scripts.OnUpdate
					if update and not pcall(update, watcher, 1 / fps) then errors = errors + 1 end
				end
			end
			Run(5)
			for k in pairs(writes) do writes[k] = 0 end
			Run(60)
			local playing = ns.PlayingCameraScript and ns.PlayingCameraScript() ~= nil
			local total = 0
			for name, n in pairs(writes) do if name:find("Speed$") then total = total + n end end
			ns.perfOld = nil
			return total / 60, writes.cameraYawMoveSpeed or 0, playing, errors
		end
		for _, which in ipairs({ "run", "walk" }) do
			local old, oldYaw, playedOld, errOld = Play(which, true)
			local new, newYaw, played, err = Play(which, false)
			print(("     %s camera: speed writes %.1f -> %.1f a second (turn %d -> %d in 60 s)"):format(which, old, new, oldYaw,
				newYaw))
			Check(playedOld and played and errOld == 0 and err == 0, ("%s camera played the minute through, no errors"):format(which))
			Check(new <= old, ("%s camera: no more writes than before (%.1f a second, was %.1f)"):format(which, new, old))
		end
	end
end

-- 4. Quest Cam's zoom ease back: past a 15% step.
do
	local text = Read("Camera/QuestCam.lua")
	local step = tonumber(text:match("local ZOOM_RELEASE_CHANGE = ([%d.]+)"))
	Check(step and step <= 0.15, ("its step %s"):format(tostring(step)))
	Check(text:find("release%.sent %* ZOOM_RELEASE_CHANGE") ~= nil, "the ease back asks it")
	if step then
		local from, to, fps = 0.5, 20, 80
		local sent, writes, worst = nil, 0, 0
		for i = 1, 1.5 * fps - 1 do
			local f = i / (1.5 * fps)
			local speed = from * (to / from) ^ (f * f)
			if not sent or math.abs(speed - sent) > sent * step then sent, writes = speed, writes + 1 end
			worst = math.max(worst, math.abs(speed - sent) / speed)
		end
		Check(writes <= 30, ("an ease back %.1f -> %d: %d writes (was %d, one a frame)"):format(from, to, writes, 1.5 * fps - 1))
		Check(worst <= step + 0.01, ("the speed sent within %.0f%% of the curve (%.1f%%)"):format(step * 100, worst * 100))
	end
end

-- 5. Chat Cam's debug log: off unless asked.
do
	local text = Read("Camera/ChatCam.lua")
	Check(text:find("if not debugLog%.started or not ns%.db%.chatCamDebugOn then") ~= nil, "its readings only with chatCamDebugOn")
	Check(text:find("if not ns%.db%.chatCamDebugOn then%s*%-%-[^\n]*\n%s*ns%.db%.chatCamDebug, ns%.db%.chatCamDebugOff = nil, nil")
		~= nil, "a line heard with it off starts nothing, and lets go of a log saved before")
	Check(not text:find("chatCamDebugOff and") and not text:find("not ns%.db%.chatCamDebugOff"), "the old off key read nowhere")
	Check(ns.db.chatCamDebugOn == nil, "off on a fresh install")
end

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
