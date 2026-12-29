-- The update tick asleep at rest, old code against new (dev tool, offline,
-- Lua 5.1 via Tools/offline/run.py, the replay bench):
--   python -I Tools/offline/run.py Tools/offline/tickrestmatrix.lua < /dev/null
-- Since 2026-12-03 (the rest sleep) the update tick (Core.lua) takes its
-- OnUpdate off while it waits and a timer brings it back at its wait; its
-- second half runs at rest only when something it goes by changed, or a
-- second after its last run; the frames watch's durability, pet happiness and
-- Edit Mode come by their events; the camera speed watch sleeps once all's
-- let go. ns.perfOld.tickSleep / restSleep / watchEvents / speedWatch: as
-- before. Each recorded minute with your saved settings, then a wake probe
-- of its own made the same way in both, runs twice, each in a process of its
-- own: the old code, then the new.
--   Same: after every whole frames pass that left every frame settled, the
--     faded frames' alphas, CineMode, the effects wanted and the game's
--     settings (each change of them listed once, in order): the same list
--     old and new.
--   Asleep: the new tick ran far fewer frames, and its second half fewer times.
--   Wakes: after a quiet stretch, each probe (a fight starting, your target
--     changing, a modifier key, the mouse moving, the settings changed, a
--     durability alert, a camera press) brings what it should (a whole pass,
--     the tick, the hover probe, the speed watch) no later than the old code
--     did, a frame's slack at most. A loop left asleep where the old one ran
--     is a FAIL.
-- Child run: tickrestmatrix.lua <scenario> old|new (prints SIG, LAT and COUNT lines).
local SCENARIOS = {
	"Tools/sim/scenarios/calibrate-still-forever.lua",
	"Tools/sim/scenarios/calibrate-quest-forever.lua",
}
-- (2026-12-04: asleep between a scan's pieces, the plates' fade step and the
-- second half's plates-only runs too: ns.perfOld.scanSleep / plateFadeOnly /
-- restPlatesOnly, the same settled states old and new.)
local OLD = { tickSleep = true, restSleep = true, watchEvents = true, speedWatch = true, padGate = true,
	scanSleep = true, plateFadeOnly = true, restPlatesOnly = true }

local childScenario, childMode = arg and arg[1], arg and arg[2]

if childMode == "old" or childMode == "new" then
	local Bench = dofile("Tools/sim/bench.lua")
	local function SavedFile()
		local list = io.popen('dir /b /s "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\WTF\\Account\\CinematicDev.lua" 2>nul')
		local found
		for line in (list and list:lines() or function() end) do
			line = line:gsub("\r", "")
			if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
		end
		if list then list:close() end
		return found
	end
	local scenario = dofile(childScenario)
	local bench = Bench.New({ client = "forever", fps = 30, saved = SavedFile(),
		frameMap = Bench.FrameMap(scenario, "forever"), plateMap = scenario.plateMap })
	local ns = bench.ns
	-- (A tooltip's own line count, as the game's: the stand-in's answered nothing, and Effects.lua's NoteLines stopped there
	-- with the saved settings of 2026-12-29.)
	local _, methods = debug.getupvalue(getmetatable(CreateFrame("Frame")).__index, 1)
	assert(type(methods) == "table" and methods.GetNumLines, "the stand-in's methods")
	methods.NumLines = methods.GetNumLines
	if childMode == "old" then ns.perfOld = OLD end
	-- (Why each whole pass ran: printed as WHY lines. Slash.lua's shape.)
	ns.framePassTimes = { passes = 0, entries = 0, setup = 0, hover = 0, events = 0, target = 0, apply = 0,
		after = 0, mouseMoved = 0, why = {}, unsettled = {}, unsettledLast = {}, flips = {} }
	-- (Each change of the settled state, in order: alphas, CineMode, effects, the game's settings.)
	local sigs, last = {}, nil
	local parts = {}
	local function Sig()
		for i = #parts, 1, -1 do parts[i] = nil end
		parts[1] = "cine=" .. tostring(ns.lastCinematic)
		for _, entry in ipairs(ns.managed) do
			local a = entry.alpha
			parts[#parts + 1] = ("%s=%s"):format(tostring(entry.name or entry.group),
				type(a) == "number" and ("%.2f"):format(a) or tostring(a))
		end
		local wanted = ns.effectWanted or {}
		local keys = {}
		for key in pairs(wanted) do keys[#keys + 1] = key end
		table.sort(keys)
		for _, key in ipairs(keys) do parts[#parts + 1] = key .. "=" .. tostring(wanted[key]) end
		local cvars = {}
		for name, value in pairs(bench.cvars or {}) do cvars[#cvars + 1] = name .. "=" .. tostring(value) end
		table.sort(cvars)
		for _, pair in ipairs(cvars) do parts[#parts + 1] = (pair:gsub("%s", "_")) end
		return table.concat(parts, " ")
	end
	local passes = 0
	-- (TRM_WAKES=1: each ns.WakeFramesAt asked, with the frame, the time asked and its reason.)
	if os.getenv("TRM_WAKES") and ns.WakeFramesAt then
		local wake = ns.WakeFramesAt
		ns.WakeFramesAt = function(t, why, ...)
			print(("WAKEAT frame=%d now=%.2f t=%.2f %s"):format(bench.frameNo or 0, GetTime(), t, tostring(why)))
			return wake(t, why, ...)
		end
	end
	-- (Settled: no frame fading and nothing of the second half moving (a
	-- music fade sampled mid-way differs by when it ran). Sampled after each
	-- whole pass and each second-half run: a fade ending between passes.)
	local function Sample()
		if ns.framesSettled and not (ns.idleTick.RestMoving and ns.idleTick.RestMoving()) then
			local sig = Sig()
			if sig ~= last then
				last = sig
				sigs[#sigs + 1] = (bench.frameNo or 0) .. " " .. sig
			end
		end
	end
	local whole = ns.UpdateFrames
	ns.UpdateFrames = function(...)
		local r = whole(...)
		passes = passes + 1
		-- (TRM_TRACE=<frame name>: that frame's alpha at each whole pass, why it ran.)
		local trace = os.getenv("TRM_TRACE")
		if trace then
			local from, to = tonumber(os.getenv("TRM_FROM") or ""), tonumber(os.getenv("TRM_TO") or "")
			if from and bench.frameNo >= from and bench.frameNo <= to then
				print(("PASS %d settled=%s moving=%s why=%s"):format(bench.frameNo, tostring(ns.framesSettled),
					tostring(ns.idleTick.RestMoving()), tostring(ns.framePassTimes.lastWhy)))
			end
			for _, entry in ipairs(ns.managed) do
				if entry.name == trace and entry.alpha ~= entry.traced then
					entry.traced = entry.alpha
					print(("TRACE %d %.2f %s %s"):format(bench.frameNo or 0, entry.alpha or -1,
						tostring(ns.framePassTimes.lastWhy), tostring(ns.framesSettled)))
				end
			end
		end

		Sample()
		return r
	end
	local probes = 0
	local probe = ns.HoverProbe
	if probe then
		ns.HoverProbe = function(...)
			probes = probes + 1
			return probe(...)
		end
	end
	-- (Why the second half ran: printed as RAN lines.)
	local ranWhy = {}
	local restDue = ns.idleTick.RestDue
	ns.idleTick.RestDue = function(now, fight, cinematic, restElapsed)
		local rest = ns.idleTick.rest
		local dirty, why = rest.dirty, ns.idleTick.RestWhy(fight, cinematic)
		-- (Every answer passed on: its plates' elapsed and plates-only too, 2026-12-04.)
		local run, elapsed, platesElapsed, platesOnly = restDue(now, fight, cinematic, restElapsed)
		if run then
			local key = platesOnly and "plates only" or why or (dirty and "dirty") or "timer"
			ranWhy[key] = (ranWhy[key] or 0) + 1
		end
		return run, elapsed, platesElapsed, platesOnly
	end
	local rests = 0
	local taxi = ns.UpdateTaxi
	ns.UpdateTaxi = function(...)
		rests = rests + 1
		local r = taxi(...)
		Sample()
		return r
	end
	-- (Frames counted by the bench's own steps: frameNo.)
	bench.frameNo = 0
	local step = bench.Step
	local asleepFrames, frames = 0, 0
	bench.Step = function(self, dt)
		bench.frameNo = bench.frameNo + 1
		frames = frames + 1
		if ns.TickAsleep and ns.TickAsleep() then asleepFrames = asleepFrames + 1 end
		return step(self, dt)
	end
	bench:Play(scenario)
	local dt = 1 / 30
	local P = bench.state.player
	local function Quiet(n) for _ = 1, n do bench:Step(dt) end end
	-- Frames till check() says yes, at most limit (limit + 1: never).
	local function Until(check, limit)
		for i = 1, limit do
			bench:Step(dt)
			if check() then return i end
		end
		return limit + 1
	end
	local function Lat(name, n) print(("LAT %s %d"):format(name, n)) end
	-- (Out of any fight the recording left, settled.)
	if P.combat then
		P.combat = false
		bench:Fire("PLAYER_REGEN_ENABLED")
	end
	-- (And the mouse let go: the quest minute recorded 2026-12-05 ends turning
	-- the camera, which rightly keeps the speed watch awake.)
	if P.mouselook then
		P.mouselook = false
		bench:Fire("PLAYER_STOPPED_LOOKING")
	end
	Quiet(600)
	print(("STATE cine=%s asleep=%s"):format(tostring(ns.lastCinematic), tostring(ns.TickAsleep and ns.TickAsleep())))
	-- 1 Your target changing (a frames wake): the whole pass.
	local from = passes
	bench:Fire("PLAYER_TARGET_CHANGED")
	Lat("target", Until(function() return passes > from end, 30))
	Quiet(300)
	-- 2 The settings changed: the whole pass.
	from = passes
	ns.BumpSettings()
	Lat("settings", Until(function() return passes > from end, 30))
	Quiet(300)
	-- 3 A modifier key down: the tick runs (its pace busy).
	local runs = ns.idleTick.runs
	bench.mods.LSHIFT = true
	bench:Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	Lat("modifier", Until(function() return ns.idleTick.runs > runs end, 30))
	Quiet(10)
	bench.mods.LSHIFT = nil
	bench:Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
	Quiet(300)
	-- 4 The mouse moving (in CineMode): the hover probe or the pass.
	from = passes
	local probed = probes
	bench.state.cursor = { (bench.state.cursor[1] or 0) + 300, (bench.state.cursor[2] or 0) + 200 }
	Lat("mouse", Until(function() return probes > probed or passes > from end, 30))
	Quiet(300)
	-- 5 A durability alert: the whole pass (the watch, or its event now).
	from = passes
	local alert = _G.GetInventoryAlertStatus
	_G.GetInventoryAlertStatus = function(slot) return slot == 5 and 1 or 0 end
	bench:Fire("UPDATE_INVENTORY_DURABILITY")
	Lat("durability", Until(function() return passes > from end, 30))
	_G.GetInventoryAlertStatus = alert
	bench:Fire("UPDATE_INVENTORY_DURABILITY")
	Quiet(300)
	-- 6 A camera press: the speed watch awake and the press passed on.
	local took = 0
	local playerTook = ns.PlayerTookCamera
	ns.PlayerTookCamera = function(...)
		took = took + 1
		return playerTook(...)
	end
	if _G.CameraOrSelectOrMoveStart then _G.CameraOrSelectOrMoveStart() end
	Lat("camerapress", Until(function() return took > 0 end, 30))
	if _G.CameraOrSelectOrMoveStop then _G.CameraOrSelectOrMoveStop() end
	ns.PlayerTookCamera = playerTook
	Quiet(300)
	-- 7 A fight starting: the whole pass with the fight on.
	from = passes
	P.combat = true
	bench:Fire("PLAYER_REGEN_DISABLED")
	Lat("fight", Until(function() return passes > from end, 30))
	Quiet(60)
	P.combat = false
	bench:Fire("PLAYER_REGEN_ENABLED")
	Quiet(900)
	-- The camera speed watch with a gamepad set up but not in use (Forever:
	-- GamePadEnable 1, the gamepad UI off): asleep (new; the old gate kept it
	-- awake, run q866c); the game saying the pad's in use wakes it, and it
	-- sleeps again once it says not. PAD lines: asleep or not after each.
	local cvars = bench.cvars or {}
	local wasPad = cvars.GamePadEnable
	cvars.GamePadEnable = "1"
	bench:Fire("CVAR_UPDATE", "GamePadEnable", "1")
	Quiet(90)
	print("PAD enabledIdle " .. tostring(ns.SpeedWatchAsleep and ns.SpeedWatchAsleep() or false))
	bench:Fire("GAME_PAD_ACTIVE_CHANGED", true)
	Quiet(30)
	print("PAD active " .. tostring(ns.SpeedWatchAsleep and ns.SpeedWatchAsleep() or false))
	bench:Fire("GAME_PAD_ACTIVE_CHANGED", false)
	Quiet(90)
	print("PAD inactive " .. tostring(ns.SpeedWatchAsleep and ns.SpeedWatchAsleep() or false))
	-- (Asleep, it doesn't run at all. Run q6e70 saw it run 4.4 times a second
	-- at rest; run qa976 showed those runs were wakes (the bench's own and
	-- camera presses). Asleep its OnUpdate is cleared, so asleep at both ends with no wake
	-- between (ns.NoteLoopWake, counted) means no run: 90 quiet frames, none.)
	local noteWake, watchWakes = ns.NoteLoopWake, 0
	ns.NoteLoopWake = function(who, ...)
		if who == "Camera speed watch" then watchWakes = watchWakes + 1 end
		if noteWake then return noteWake(who, ...) end
	end
	local asleepBefore = ns.SpeedWatchAsleep and ns.SpeedWatchAsleep()
	Quiet(90)
	ns.NoteLoopWake = noteWake
	local quietRan = not (asleepBefore and ns.SpeedWatchAsleep() and watchWakes == 0)
	print("PAD quietRuns " .. (quietRan and "yes" or "no"))
	cvars.GamePadEnable = wasPad
	local errors = 0
	for _, count in pairs(bench.count.errors) do errors = errors + count end
	for i, sig in ipairs(sigs) do print(("SIG %d %s"):format(i, sig)) end
	print(("COUNT frames=%d asleep=%d runs=%d passes=%d rests=%d errorcount=%d"):format(frames, asleepFrames,
		ns.idleTick.runs, passes, rests, errors))
	for e, count in pairs(bench.count.errors) do print("ERROR " .. count .. "x " .. tostring(e)) end
	for why, count in pairs(ns.framePassTimes.why) do print(("WHY %d %s"):format(count, why)) end
	for why, count in pairs(ranWhy) do print(("WHY rest ran %d %s"):format(count, why)) end
	os.exit(0)
end

-- The driver: each scenario old then new, one process at a time.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local lua = os.getenv("CINE_LUA")
Check("run through Tools/offline/run.py (CINE_LUA set)", lua ~= nil)
local function Child(path, mode)
	local out = { sigs = {}, lat = {}, errors = {} }
	local pipe = lua and io.popen(lua .. " Tools/offline/tickrestmatrix.lua " .. path .. " " .. mode)
	for line in (pipe and pipe:lines() or function() end) do
		local i, at, sig = line:match("^SIG (%d+) (%d+) (.*)$")
		local name, n = line:match("^LAT (%S+) (%d+)$")
		if i then
			out.sigs[tonumber(i)] = { at = tonumber(at), sig = sig }
		elseif name then
			out.lat[name] = tonumber(n)
		elseif line:find("^PAD ") then
			local key, value = line:match("^PAD (%S+) (%S+)$")
			out.pad = out.pad or {}
			if key then out.pad[key] = value end
		elseif line:find("^COUNT ") then
			out.count = line
			for key, value in line:gmatch("(%w+)=(%d+)") do out[key] = tonumber(value) end
		elseif line:find("^WHY ") then
			print("    " .. mode .. " " .. line)
		elseif line:find("^STATE ") then
			out.state = line
		elseif line:find("^ERROR ") then
			out.errors[#out.errors + 1] = line
		end
	end
	if pipe then pipe:close() end
	return out
end
local sameStates = {} -- (each minute's answer, for the matrix's cells below)
for _, path in ipairs(SCENARIOS) do
	local name = path:match("([^/]+)%.lua$")
	local old = Child(path, "old")
	local new = Child(path, "new")
	print(("  %s old: %s %s"):format(name, tostring(old.count), tostring(old.state)))
	print(("  %s new: %s %s"):format(name, tostring(new.count), tostring(new.state)))
	Check(name .. ": both ran to the end", old.count ~= nil and new.count ~= nil)
	Check(name .. ": no errors either way", #old.errors == 0 and #new.errors == 0,
		table.concat(old.errors, "; ") .. " | " .. table.concat(new.errors, "; "))
	-- Same settled states at the same times: each state one run held a
	-- second or more (HELD frames) the other reached within SLACK frames of
	-- it, and the last state the same. (Not the bare order: a state of a
	-- frame or two, sampled or not by a pass a frame either side, isn't a
	-- difference; one held a second the other never shows is.)
	local HELD, SLACK = 30, 36
	local SAFE_FRAMES = 150 + SLACK -- (framesPass.SAFE, 5 s at the bench's 30 frames a second)
	local function Diff(a, b)
		local o, w = {}, {}
		for part in (a or ""):gmatch("%S+") do o[#o + 1] = part end
		for part in (b or ""):gmatch("%S+") do w[#w + 1] = part end
		local diffs = {}
		for j = 1, math.max(#o, #w) do
			if o[j] ~= w[j] then diffs[#diffs + 1] = tostring(o[j]):sub(1, 80) .. " -> " .. tostring(w[j]):sub(1, 80) end
			if #diffs >= 4 then break end
		end
		return table.concat(diffs, ", ")
	end
	-- (Whether sig is a's and b's mixed: each part one of theirs, part for part.)
	local function Between(sig, a, b)
		local p, q, r = {}, {}, {}
		for part in sig:gmatch("%S+") do p[#p + 1] = part end
		for part in a:gmatch("%S+") do q[#q + 1] = part end
		for part in b:gmatch("%S+") do r[#r + 1] = part end
		if #p ~= #q or #p ~= #r then return false end
		for k = 1, #p do
			if p[k] ~= q[k] and p[k] ~= r[k] then return false end
		end
		return true
	end
	-- (ahead: from's state may be skipped when to reached from's next state
	-- no later than from did: to ahead, as old's frames pass safety timer
	-- landing later than new's, quest run frame 5947. Only old -> new: new
	-- skipping ahead is fine, new behind never.)
	local function Missing(from, to, fromName, toName, ahead)
		for i, s in ipairs(from) do
			local endAt = from[i + 1] and from[i + 1].at or math.huge
			if endAt - s.at >= HELD then
				local found = false
				for j, t in ipairs(to) do
					local tEnd = to[j + 1] and to[j + 1].at or math.huge
					-- (Held over some of the time around it.)
					if t.sig == s.sig and t.at <= s.at + SLACK and tEnd >= s.at - SLACK then found = true break end
					-- (old -> new: a change with no event of its own (a hold's end: the
					-- game's recovery window, no wake) waits for the frames pass's safety
					-- timer, framesPass.SAFE 5 s: a pass either side of the hold's end by
					-- where a scan's pieces left the tick, so new may reach it up to that
					-- timer later than old. Adding a scanner (3e99c76c's, FindGroupTargeting)
					-- moved the phase 120 frames here; asleep or awake, the same bound.)
					if ahead and t.sig == s.sig and t.at > s.at + SLACK and t.at <= s.at + SAFE_FRAMES and tEnd >= s.at - SLACK then
						found = true
						break
					end
					if ahead and from[i + 1] and t.sig == from[i + 1].sig and t.at <= from[i + 1].at then
						found = true
						break
					end
					-- (new -> old: old reaching new's state later, while new still
					-- held it, is new ahead too; old earlier than SLACK is new late.)
					if not ahead and t.sig == s.sig and t.at >= s.at - SLACK and t.at <= endAt then
						found = true
						break
					end
					-- (new -> old: new settled midway between two old states, part of
					-- old's next change made, the rest still to come: each part old's
					-- before or old's after, held while old went from one to the
					-- other. A fight's end, quest run frame 8048: the names on, then
					-- the pet frame faded; old went through both in one pass. The
					-- user OK'd this, 2026-12-03.)
					local nextT = to[j + 1]
					if not ahead and nextT and s.at >= t.at - SLACK and s.at <= nextT.at + SLACK
						and Between(s.sig, t.sig, nextT.sig) then
						found = true
						break
					end
				end
				if not found then
					return ("%s #%d at frame %d (held %s frames) never in %s; nearest %s state: %s"):format(fromName, i,
						s.at, endAt == math.huge and "to the end" or tostring(endAt - s.at), toName, toName,
						(function()
							local near
							for _, t in ipairs(to) do if t.at <= s.at + SLACK then near = t end end
							return near and Diff(s.sig, near.sig) or "none"
						end)())
				end
			end
		end
	end
	local miss = Missing(old.sigs, new.sigs, "old", "new", true) or Missing(new.sigs, old.sigs, "new", "old")
	local lastSame = #old.sigs > 0 and old.sigs[#old.sigs].sig == (new.sigs[#new.sigs] or {}).sig
	sameStates[name:match("calibrate%-(%a+)") or name] = (#old.sigs > 0 and not miss and lastSame) and "same settled states"
		or "settled states differ"
	Check(name .. ": the same settled states at the same times, old and new", #old.sigs > 0 and not miss and lastSame,
		("%d states old, %d new; %s"):format(#old.sigs, #new.sigs, miss
			or (lastSame and "all held states match" or ("last differs: " .. Diff((old.sigs[#old.sigs] or {}).sig,
				(new.sigs[#new.sigs] or {}).sig)))))
	-- Asleep: the new tick ran on far fewer frames, its second half less often.
	Check(name .. ": the old tick never slept", (old.asleep or -1) == 0, old.count)
	-- (Standing still the whole minute: most frames. Questing (walking, a fight): a good share.)
	local share = name:find("still") and 0.5 or 0.25
	Check(("%s: the new tick slept over %.0f%% of frames"):format(name, share * 100),
		(new.asleep or 0) > (new.frames or 1) * share, new.count)
	-- (The quest run walks and fights, where it keeps its 0.1 s: 75% of old.)
	local restShare = name:find("still") and 0.6 or 0.75
	Check(name .. ": the second half ran less often", (new.rests or 0) < (old.rests or 0) * restShare, ("%s -> %s"):format(
		tostring(old.rests), tostring(new.rests)))
	-- Wakes: each no later than the old code's, a frame's slack (two for the mouse: its 0.06 s look).
	for _, probe in ipairs({ "target", "settings", "modifier", "mouse", "durability", "camerapress", "fight" }) do
		local o, n = old.lat[probe], new.lat[probe]
		-- (And the modifier: it comes at the tick's next run, up to 0.1 s (3 frames) away by where a scan's
		-- piece left the tick; an added scanner (3e99c76c's) moved that phase, 1 -> 3 frames here.)
		local slack = (probe == "mouse" or probe == "modifier") and 2 or 1
		-- (The old code never woke for it either (the scene there holds a camera press back, as fishing or the
		-- quest camera do): nothing to compare, said so.)
		local never = o ~= nil and o > 30 and n ~= nil and n > 30
		Check(("%s: %s woke it no later than the old code%s"):format(name, probe, never and " (neither did, here)" or ""),
			o ~= nil and n ~= nil and (never or (n <= 30 and n <= o + slack)),
			("old %s frames, new %s"):format(tostring(o), tostring(n)))
	end
	-- The speed watch's gamepad gate (new): a pad set up, not in use: asleep;
	-- in use: awake; not again: asleep. (Old: awake throughout.)
	local pad, oldPad = new.pad or {}, old.pad or {}
	Check(name .. ": gamepad set up, not in use: the speed watch asleep (new; old awake)",
		pad.enabledIdle == "true" and oldPad.enabledIdle == "false",
		("old %s, new %s"):format(tostring(oldPad.enabledIdle), tostring(pad.enabledIdle)))
	Check(name .. ": the game says the pad's in use: the speed watch awake", pad.active == "false",
		tostring(pad.active))
	Check(name .. ": the pad not in use again: the speed watch asleep", pad.inactive == "true", tostring(pad.inactive))
	Check(name .. ": asleep, the speed watch doesn't run at all (90 quiet frames)", pad.quietRuns == "no",
		tostring(pad.quietRuns))
end
-- The same answer as cells (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-04-tick-scan-sleep.md): every sleep the old
-- code (OLD above) lacks leaves the settled states as they were, each minute.
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tick-sleep-states",
	fixed = { client = "forever" },
	dims = { { "minute", { "still", "quest" } } },
	cell = function(c) return sameStates[c.minute] or "not run" end,
	pins = { { "", "same settled states" } },
})
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
