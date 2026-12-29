-- /cine debug perf [steps]: performance without playing (dev copy only). The
-- user, 2026-11-22: "getting tired of all these 2 min tests that turn out
-- wrong". Each step puts the game in the state it measures itself and times
-- the real code there, in a second or two: no fight to find, no quest to
-- kill for, no profiler run to wait out. Steps:
--   1 cine        CineMode on (Start in CineMode; stand still if it waits)
--   2 frames      the frames pass, ns.UpdateFrames, one a frame x 60, and
--                 its parts (frames pass: targets, applying...)
--   3 listfull    the combat list worked out afresh, x 60 (its parts too)
--   4 listkept    the combat list as kept between passes, x 60
--   5 plates      the plates pass, ns.UpdatePlates, x 60
--   6 friendrows  the friendly plate rows, ns.plates.FriendRowsTicked, x 60
--   7 questwalk   the tracker's first quest revealed alone (no kill): the
--                 quest walk, ns.QuestFocusTick, x 60 once settled
--   8 questlive   that focus held 10 s with the profiler on: whether the game
--                 puts the tracker's alphas back itself (the walk's probe)
--   9 shoulderfollow  the Shoulder Cam's Frames follow you loop, x 60 (with
--                 Shoulder Cam and Frames follow you on; its garbage per call);
--                 then its driver resting standing still, woken by a shoulder
--                 swap (and swapped back)
--  10 ringlook    the Cooldown Manager's drain ring look, x 60 (with a ring set
--                 on a tracked buff); then a buff's hidden tooltip read for
--                 both numbers, one build against the old one each
--  11 idleloops   the loops moved off the frame loop: asleep standing still
--  12 idle        standing still 20 s in CineMode and 20 s out: our share of
--                 the frame as the game's AddOns list counts it, and its parts
--  13 cdmwalk     the Cooldown Manager's icon walk alone (all icons, shown
--                 only), each icon's spell, one UpdateReadyOnly pass, one
--                 drain ring look: KB a call each (for the replay bench)
--  14 partsplit   the game's timer, GetNamePlates, Enemies in yd fade's look,
--                 the Plate marks When check, rule facts afresh, UpdateReadyOnly's
--                 pieces, and BuildManagedListStep part by part: KB a call each
--  15 partsplit2  the server message watch, mouse hover over every frame,
--                 UpdateReadyOnly's passes in 10 s and a forced one, the camera
--                 director's scene and step: KB a call each (for the replay bench)
--  16 turn        the camera turned by the test in short bursts, standing
--                 still: frame times (worst, p95, over 16/33/50 ms), our ms a
--                 frame each frame (the game's profiler), garbage, plates come
--                 and gone, CVar writes; then the same with each of the day's
--                 performance changes turned back (ns.perfOld), with Shoulder
--                 Cam off, and once profiled (rows, busy reasons, counts)
--  17 rangesplit  Range Vision: each look's draw alone (a preview's), the
--                 screen's looks, Range Hint's layout, motion, state copy and
--                 ask: ms and KB a call; then 10 s standing still with an enemy
--                 targeted: what ran each second (needs an enemy targeted)
--  18 tickpace    the 2026-12-03 fixes, each against its old code (ns.perfOld):
--                 the tick's second half's runs and ms a second with the tick
--                 busy, the quest tracker's fade in the steps (whole passes),
--                 the plate keeper's sweep, the marks When check, the ready
--                 icons between passes (ms a call)
--  19 floor       the frame (step 16's figures) with Cinematic paused, plate
--                 layout off, Range Vision off and CineMode off, each beside
--                 as is: standing still, and two short turning pairs
--  20 inert       Style off, then on with every page on and every look at
--                 its default (the game's), then off: our ms a frame and
--                 garbage standing still, each; on must cost what off does
--                 (Tools/inert-plan.md, Tools/sim/inert.py offline)
--  21 walkpace    the update tick walking (stood in) and with a target
--                 change a second, each against its old code (ns.perfOld.walk,
--                 .settle): ticks a second and our ms a frame; then UpdateCVars,
--                 UpdateTaxi and UpdateReadyOnly with nothing changing, a call
--  22 fightpace   the update tick in a fight you start (a dummy or any mob,
--                 hands off after): its fade in's time, then old
--                 (ns.perfOld.fight) and new twice: ticks and frames passes a
--                 second, our ms a frame
--     otherloops  every update loop outside the update tick, standing still,
--                 walking (stood in) and in a fight you start: each one's ms a
--                 frame, runs a second, KB a second, every frame or not
--  passtimer      the frames pass's safety timer: the faded frames whose alpha
--                 keeps changing (who calls SetAlpha); old (ns.perfOld.passTimer)
--                 against new standing still and walking (passes a second, our
--                 ms a frame); the new code profiled (why each pass ran, what
--                 its timer passes changed, what the watch woke it for); every
--                 faded frame still faded at the end
--  restloops      standing still, CineMode on then off: every OnUpdate of ours
--                 set on a shown frame (so running every frame), by its profiler
--                 name, frame name and ns path; what kept the speed watch and
--                 Quest cam up; each window timed first (every loop's ms a
--                 frame and KB a second, the update tick apart); what the
--                 plate parts keeper holds and how many plates are up
--  ticklook      the update tick asleep out of CineMode: its look ("Core.lua
--                 timer") 8 s old (ns.perfOld.offLook, ~10 a second) and 8 s
--                 new (~1); then a tooltip, a Show me demo and chat typing
--                 (you: Enter, then Escape) each wake it at once
--  reststill      standing still asleep (2026-12-03, the rest sleep): in
--                 CineMode, then out of it, each 10 s with the rest-sleep
--                 fixes turned back (ns.perfOld) and 10 s as they are (our ms
--                 a frame, the game's profiler, ours off), then 15 s recorded:
--                 every OnUpdate, ticker, timer and loop that ran, its runs a
--                 second and what woke it ("loop woke" counts). FAIL: anything
--                 of ours running every frame, or a frame script running more
--                 than twice a second with no wake noted; the Copy chat
--                 button's row at 0 a second, the mouse off chat
--  nearshown      the Enemies in yd fade with the Enemies rows on Always,
--                 CineMode on, standing still: 10 s recorded the old way
--                 (ns.perfOld.nearShown), 10 s the new; its runs a second
--                 and ms (new: ~0, asleep)
--  guardrest      the camera director's guard standing still, CineMode on
--                 then off: 6 s its old rest pace (ns.perfOld.directorQuiet),
--                 6 s the new recorded (out of CineMode after 6 s with every
--                 rest fix turned back, as reststill): runs, timer steps and
--                 decisions a second, every start and every frame awake by
--                 why, stray runs, what kept the orbit awake
--  camwrites      the cameras' setting writes (/perf 2026-12-06), standing
--                 still: one write's cost (ms) for a turn speed, the zoom
--                 speed and (Shoulder Cam on) a turn strength, each as
--                 someone else's and as ours; then the run camera played 12 s
--                 with the day's fixes turned back (ns.perfOld.scriptMinStep,
--                 .ownCameraWake, .directorScriptRest), 12 s with only the
--                 director's guard awake as before, and 12 s as they are,
--                 recorded: writes a second by setting, our ms a frame, the
--                 update tick's second half's runs, the director's wakes, its
--                 guard's runs and ms, its decisions a second
--  orbitguard     the camera director's guard while the AFK camera plays (the
--                 test starts it): 3 pairs of 4 s windows recorded, the guard
--                 awake beside the orbit as before (ns.perfOld.directorOrbitRest)
--                 and resting on its timer: its runs and ms, ours, decisions
--  chathover     the Copy chat button on a real hover (you rest the mouse
--                 on chat, then move off): asleep before, shown on the
--                 hover, gone and asleep again within 4 s after
--  profilerpage   the Profiler page's own cost: windows on it as is, with its
--                 old redraw, its graph or parts table hidden, nothing redrawn,
--                 each against another page; each redraw alone, new and old
--  hoverprobe     the mouse's hover path in CineMode, the cursor stood in:
--                 the old probe split by kind, the probe x 60 old and new
--                 (ms, KB, asks), then the mouse walking onto a faded frame,
--                 old (ns.perfOld.hover) and new twice: ticks, cursor reads,
--                 probes and passes a second, our ms a frame, the hover's delay
--  fightcost      a fight you start (a dummy or any mob, hands off after): the
--                 fixed loops' and the update tick's ms a frame and the tick's
--                 runs a second, with the 2026-12-03 fight fixes turned back
--                 (ns.perfOld) and as they are, 12 alternating 2 s windows;
--                 our whole ms a frame beside them; then 10 s recorded:
--                 each part's ms a frame, calls a second, ms a call, KB a
--                 second; which cast bars run their per-frame hook
--  fightsavings  a fight you start: the four fixes of 2026-12-28 against
--                 their old code (icon search, range scan, name fades, the
--                 frames pass): ms and passes a second in 12 alternating
--                 windows, the same icons found, what the fight's look missed
-- Every timing is one call a frame (a frame's caches start fresh, as in
-- play), with its garbage counted exactly (collection paused around the call).
-- Results: CinematicDB.perfResults[step] (the latest) and perfHistory (every
-- run); Tools/perf/analyze.py compares each with the last on this client.
-- Into CinematicDB.perfTestLog. Offline: Tools/offline/perftest.lua.
local addonName, ns = ...

local CALLS = 60
local HISTORY_KEEP = 300

local function Within(r, seconds, check)
	local untilAt = GetTime() + seconds
	local answer = check()
	while not answer and GetTime() < untilAt do
		r:Sleep(0.25)
		answer = check()
	end
	return answer
end

-- (The client as the addon names it, ns.CLIENT, and its build number.)
local function Client()
	return ns.CLIENT or (ns.isRetail and "retail" or "forever"), select(4, GetBuildInfo())
end

-- The Plate parts grid's Threat row as off, for the keeper's glow tests: every
-- plate's threat glows then held faded (any plate, friendly too; the glow itself
-- needn't be showing), wherever you are. q5d6d (Stormwind) and q01f9 (a fight) held
-- none: the row shows there by its own columns. Gives the undo; a /reload puts it
-- back too (the queue's own reload at its end).
local function ThreatRowOff()
	local Wanted = ns.PlateRowWanted
	-- (Every kind's row too, "Part<kind>Threat": a kind with parts of its own
	-- reads its own row. q1dc8, Stormwind: 0 held with only PartThreat off.)
	ns.PlateRowWanted = function(row, ...)
		if type(row) == "string" and row:find("^Part") and row:find("Threat$") then return false end
		return Wanted(row, ...)
	end
	return function() ns.PlateRowWanted = Wanted end
end

-- The test's own profile stopped without its report in the log or chat,
-- and ns.lastProfile put back as it was: that's the Profiler page's last
-- recording, saved at logout and read by Tools/perf/analyze.py. Its summary.
local function StopQuiet(before)
	local log, print = ns.Log, ns.Print
	ns.Log = function(category, ...) if category ~= "cpu" then return log(category, ...) end end
	ns.Print = function() end
	pcall(ns.StopProfile)
	ns.Log, ns.Print = log, print
	local mine = ns.lastProfile
	ns.lastProfile = before
	return mine
end

-- The profiler's parts of the calls just timed: rows under the bench's own
-- section.
local function PartsOf(profile, section)
	local out = {}
	-- (KB a call: the row's KB a second over its calls a second. 2026-12-03,
	-- the frames pass's parts: ms and KB each.)
	local fps = profile and profile.fps or 0
	for _, row in ipairs(profile and profile.sections or {}) do
		if row.name == section then
			for _, child in ipairs(row.children or {}) do
				local perSecond = (child.calls or 0) * fps
				out[#out + 1] = { name = child.name, average = child.average, worst = child.worst, calls = child.calls,
					kbCall = perSecond > 0 and (child.kb or 0) / perSecond or nil }
			end
		end
	end
	table.sort(out, function(a, b) return (a.average or 0) * (a.calls or 0) > (b.average or 0) * (b.calls or 0) end)
	return out
end

local function Save(result)
	local db = ns.db
	db.perfResults = db.perfResults or {}
	db.perfHistory = db.perfHistory or {}
	db.perfResults[result.step] = result
	local history = db.perfHistory
	history[#history + 1] = result
	while #history > HISTORY_KEEP do table.remove(history, 1) end
end

-- fn timed CALLS times, one a frame. before(i) runs first each time, not
-- timed nor counted. With parts: the profiler on (normal, not deep) around
-- it, so ns.ProfileAdd's parts inside are read back. A result line logged
-- and saved; the result handed back (nil: it errored, logged).
local function Bench(r, step, label, fn, opts)
	opts = opts or {}
	local calls = opts.calls or CALLS
	local section = "perf: " .. step
	local timed = ns.Profiled(section, fn)
	local profiling = opts.parts and ns.StartProfile and not (ns.IsProfiling and ns.IsProfiling())
	local before = ns.lastProfile
	if profiling then ns.StartProfile(calls / 10 + 30, true, false) end
	local times, kb, gcs, failed = {}, 0, 0, nil
	for i = 1, calls do
		if opts.before then opts.before(i) end
		collectgarbage("stop")
		local m0, t0 = collectgarbage("count"), debugprofilestop()
		local ok, err = pcall(timed, i)
		local t1, m1 = debugprofilestop(), collectgarbage("count")
		collectgarbage("restart")
		if not ok then
			failed = tostring(err)
			break
		end
		times[#times + 1] = t1 - t0
		if m1 >= m0 then kb = kb + (m1 - m0) else gcs = gcs + 1 end
		r:Sleep(0)
	end
	local parts = {}
	if profiling then
		parts = PartsOf(StopQuiet(before), section)
	end
	if failed then
		r:Fail(("%s: errored after %d calls: %s"):format(label, #times, failed))
		return nil
	end
	table.sort(times)
	local n, sum = #times, 0
	for _, t in ipairs(times) do sum = sum + t end
	local client, build = Client()
	local result = {
		step = step, label = label, at = time(), client = client, build = build, calls = n,
		avg = n > 0 and sum / n or 0, p50 = times[math.max(1, math.floor(n * 0.5))] or 0,
		p95 = times[math.max(1, math.floor(n * 0.95))] or 0, worst = times[n] or 0,
		kbCall = n > 0 and kb / n or 0, note = opts.note, inCine = ns.lastCinematic and true or false,
		managed = #(ns.managed or {}), plates = C_NamePlate and C_NamePlate.GetNamePlates
			and #C_NamePlate.GetNamePlates() or 0, parts = {},
	}
	for i = 1, math.min(#parts, opts.partsKept or 12) do result.parts[i] = parts[i] end
	r:Log(("%s: %.3f ms a call (p50 %.3f, p95 %.3f, worst %.2f), %.2f KB a call, %d calls%s"):format(label,
		result.avg, result.p50, result.p95, result.worst, result.kbCall, n,
		gcs > 0 and (", %d with a collection step (their memory left out)"):format(gcs) or ""))
	for _, part in ipairs(result.parts) do
		r:Log(("    %s: %.3f ms a call, worst %.2f%s"):format(part.name, part.average or 0, part.worst or 0,
			part.kbCall and (", %.2f KB a call"):format(part.kbCall) or ""))
	end
	Save(result)
	r:Pass(("%s timed (%.3f ms a call)"):format(label, result.avg))
	return result
end

-- Every update loop of ours timed over a window (otherloops, restloops): each
-- by the file:line that set it (Diagnostics.lua ns.loopAudit: every
-- ns.SetOnUpdate / ns.FeatureLoop / ns.HookOnUpdate, the update tick, the
-- orbit), the camera director's raw guard wrapped here, its steps apart; ms a
-- frame, runs a second, KB a second, share of frames. old: ns.perfOld for the
-- window. Logs a line a loop, gives the window's figures.
local LOOP_TICK, LOOP_DIRECTOR = "Core.lua main tick", "Director.lua camera director guard (raw)"
-- (The director's steps timed apart from its guard: the guard's row holds
-- them too, so the guard alone is its row less this one.)
local LOOP_STEPS = "Director.lua steps (in the guard's row too)"
local loopWindow = {}
-- (A label from a Dev/ file: the kit's own, left out of the sums.)
function loopWindow.Dev(label)
	local file = tostring(label):match("([%w_]+)%.lua") or ""
	return file:find("Test$") or file:find("^TestKit") or file:find("^TestQueue") or file:find("Probe$")
		or file == "JumpWatch" or file == "MouseTurn" or file == "Sweep" or file == "ErrorWindow"
end
function loopWindow.Run(r, label, seconds, old)
	local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
		and Enum.AddOnProfilerMetric.LastTime
	local frames, sum, counted, fighting = 0, 0, 0, 0
	local director = ns.directorFrame
	local step = ns.DirectorStep
	if step then
		ns.DirectorStep = function(...)
			if not ns.loopAudit then return step(...) end
			local kb0, t0 = collectgarbage("count"), debugprofilestop()
			local scene = step(...)
			ns.LoopAuditAdd(LOOP_STEPS, debugprofilestop() - t0, collectgarbage("count") - kb0)
			return scene
		end
	end
	ns.perfOld = old
	local orig, wrap, installed
	wrap = function(self, elapsed)
		local kb0, t0 = collectgarbage("count"), debugprofilestop()
		if orig ~= installed then orig(self, elapsed) end
		local ms = debugprofilestop() - t0
		ns.LoopAuditAdd(LOOP_DIRECTOR, ms, collectgarbage("count") - kb0)
	end
	-- (Kept for putBack: a step cut short stops it, and the audit.)
	local reader = CreateFrame("Frame")
	ns.perfLoopsReader = reader
	reader:SetScript("OnUpdate", function()
		frames = frames + 1
		if InCombatLockdown() then fighting = fighting + 1 end
		-- (The director sets its script as it wakes: wrapped again each time.
		-- Its frame's SetScript is Modules.lua's timed one, which puts in a
		-- wrapper of wrap, not wrap: compared with what the frame holds after
		-- our SetScript, or orig became that wrapper and wrap called itself
		-- until a stack overflow, every frame (q82ba froze the game).)
		local now = director and director:GetScript("OnUpdate")
		if now and now ~= installed and now ~= wrap then
			orig = now
			director:SetScript("OnUpdate", wrap)
			installed = director:GetScript("OnUpdate")
		end
		if metric then
			local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
			if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
				sum, counted = sum + value, counted + 1
			end
		end
	end)
	ns.loopAudit = {}
	r:Sleep(seconds)
	local audit = ns.loopAudit or {}
	ns.loopAudit = nil
	ns.perfOld = nil
	if step then ns.DirectorStep = step end
	reader:SetScript("OnUpdate", nil)
	ns.perfLoopsReader = nil
	if director and orig and director:GetScript("OnUpdate") == installed then director:SetScript("OnUpdate", orig) end
	local n = math.max(1, frames)
	local rows, loopsMs, loopsKb = {}, 0, 0
	for name, row in pairs(audit) do
		local item = { label = name, msFrame = row.ms / n, perSecond = row.calls / seconds,
			kbSecond = (row.kb or 0) / seconds, share = row.calls / n, worst = row.worst,
			collected = row.collected or 0, dev = loopWindow.Dev(name) and true or nil }
		rows[#rows + 1] = item
		if name ~= LOOP_TICK and name ~= LOOP_STEPS and not item.dev then
			loopsMs, loopsKb = loopsMs + item.msFrame, loopsKb + item.kbSecond
		end
	end
	table.sort(rows, function(a, b) return a.msFrame > b.msFrame end)
	local tick = audit[LOOP_TICK]
	local result = { label = label, seconds = seconds, frames = frames, fps = frames / seconds,
		us = counted > 0 and sum / counted or nil, tick = tick and tick.ms / n or 0,
		tickKb = tick and (tick.kb or 0) / seconds or 0, tickShare = tick and tick.calls / n or 0,
		loopsMs = loopsMs, loopsKb = loopsKb, rows = rows,
		fight = frames > 0 and fighting / frames or 0, cine = ns.lastCinematic and true or false,
		moving = ns.playerMoving and true or false }
	r:Log(("%s: %.0f fps, us %s ms a frame (the game's profiler); the update tick %.3f ms a frame %.1f KB a "
		.. "second; the other loops %.3f ms a frame %.1f KB a second in all; CineMode %s, in a fight %.0f%% "
		.. "of it"):format(label, result.fps, result.us and ("%.3f"):format(result.us) or "?", result.tick,
		result.tickKb, loopsMs, loopsKb, tostring(result.cine), result.fight * 100))
	for i, row in ipairs(rows) do
		if i > 45 then r:Log(("    ... %d more"):format(#rows - 45)) break end
		if row.label ~= LOOP_TICK then
			r:Log(("    %s: %.4f ms a frame, %.1f runs a second (%s), %.2f KB a second, worst %.2f ms%s%s")
				:format(row.label, row.msFrame, row.perSecond,
					row.share >= 0.95 and "EVERY FRAME" or ("%.0f%% of frames"):format(row.share * 100),
					row.kbSecond, row.worst, row.collected > 0 and (", %d with a collection"):format(row.collected) or "",
					row.dev and " (the test's own)" or ""))
		end
	end
	return result
end

-- Turning (step 16): figures a frame while a window measures. The meter
-- reads the game's profiler for us each frame (LastTime: this frame's) and
-- every SetCVar by name (hooked once, counted only while measuring).
local turn = { meter = CreateFrame("Frame"), cvars = {}, hooked = false }
turn.meter:Hide()
ns.perfTurnMeter = turn.meter -- (Tools/offline/perftest.lua steps its frames)
local function TurnHook()
	if turn.hooked then return end
	turn.hooked = true
	local function Count(name)
		local m = turn.m
		if m and type(name) == "string" then
			m.cvarWrites = m.cvarWrites + 1
			turn.cvars[name] = (turn.cvars[name] or 0) + 1
		end
	end
	hooksecurefunc("SetCVar", Count)
	if C_CVar and C_CVar.SetCVar then hooksecurefunc(C_CVar, "SetCVar", Count) end
	local plates = CreateFrame("Frame")
	plates:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	plates:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	plates:SetScript("OnEvent", function()
		local m = turn.m
		if m then m.plateEvents = m.plateEvents + 1 end
	end)
end
-- The first minute after load, a second at a time: frames, our ms (the game's
-- AddOns figure), Lua memory made, collections seen, and the game's events
-- (every one: RegisterAllEvents, this minute only). The turn step's first
-- window cost 2-7 ms a frame more and 3-8 MB a second in every run started
-- soon after a /reload, about 15-19 s after load whatever the window did (runs
-- q85ff, q9e16, qc9ff, q0450); a run started 44 s in (qc4cd) had none. This
-- says when it starts and ends and what the game was sending then. (Not the
-- explore count's walk: 5 ms once, q0450. It was the Profiles page's choices
-- worked out ahead, Profiles.lua's ns.WarmPartValues, 15 s after login: each a
-- whole copy of the defaults, q0df8 15-18 s: 3-4 ms a frame, 8-9 MB a second,
-- no events. LoadVerdict holds it down.)
local LOAD_SECONDS = 60
-- (at: when this file loaded, with the addon; the offline bench sets its own.)
local loadLine = { kbLast = collectgarbage("count"), at = GetTime() }
local loadWatch = CreateFrame("Frame")
loadWatch:RegisterAllEvents()
ns.perfLoadLine, ns.perfLoadWatch = loadLine, loadWatch -- (Tools/offline/perftest.lua)
local function SinceLoad() return GetTime() - loadLine.at end
loadWatch:SetScript("OnEvent", function(_, event)
	local b = math.floor(SinceLoad())
	local bucket = loadLine[b]
	if not bucket then return end
	bucket.events = bucket.events + 1
	bucket.names[event] = (bucket.names[event] or 0) + 1
end)
loadWatch:SetScript("OnUpdate", function()
	local since = SinceLoad()
	if since >= LOAD_SECONDS then
		loadWatch:UnregisterAllEvents()
		loadWatch:SetScript("OnUpdate", nil)
		return
	end
	local b = math.floor(since)
	local bucket = loadLine[b]
	if not bucket then
		bucket = { frames = 0, ms = 0, kb = 0, collections = 0, events = 0, names = {} }
		loadLine[b] = bucket
	end
	bucket.frames = bucket.frames + 1
	local metric = ns.ProfileGameMetric
	local ms = math.max(0, metric and metric("addon", "LastTime") or 0)
	bucket.ms = bucket.ms + ms
	local kb = collectgarbage("count")
	local made = kb - loadLine.kbLast
	if made >= 0 then bucket.kb = bucket.kb + made else bucket.collections = bucket.collections + 1 end
	loadLine.kbLast = kb
	-- (Each frame of ours over 15 ms, the first 40: when, how long, what it made.)
	if ms > 15 then
		local slow = loadLine.slow or {}
		loadLine.slow = slow
		if #slow < 40 then slow[#slow + 1] = ("%.2f s %.1f ms %.0f KB"):format(since, ms, math.max(0, made)) end
	end
end)
-- The login, deep-profiled: from PLAYER_LOGIN to 4 s after the loading
-- screen goes (the game's busiest seconds of ours: q4c34 26.5 ms a frame
-- over the first second in the world, q0df8 12.5; the bench's own load
-- only ~30 ms, so it's the game's side of our calls). Only when a queued
-- perf run with the turn step is waiting (it starts right after the
-- /reload): every ns function timed, the turn step logs it.
local loginProfile = CreateFrame("Frame")
ns.perfLoginProfile = loginProfile -- (Tools/offline/perftest.lua)
loginProfile:RegisterEvent("PLAYER_LOGIN")
loginProfile:RegisterEvent("LOADING_SCREEN_DISABLED")
loginProfile:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		local done = type(CinematicDB) == "table" and CinematicDB.testQueueDone or {}
		local wanted
		-- (The turn step by its key or its number now: a run queued by key
		-- keeps it, and the number moved once steps were added before it.)
		local turnAt = 18
		local def = ns.TestKit and ns.TestKit.Has and ns.TestKit.Has("perf")
		for i, step in ipairs(def and def.steps or {}) do if step.key == "turn" then turnAt = i end end
		for _, entry in ipairs(type(ns.TestQueueList) == "table" and ns.TestQueueList or {}) do
			local words = " " .. tostring(entry.args) .. " "
			if entry.test == "perf" and not done[entry.id] and (words:find(" turn ", 1, true)
				or words:find(" " .. turnAt .. " ", 1, true)) then
				wanted = entry.id
			end
		end
		if wanted and ns.StartProfile and ns.StartProfile(60, true, true) then
			loadLine.loginProfile = { id = wanted, startedAt = SinceLoad() }
		else
			self:UnregisterAllEvents()
		end
	elseif loadLine.loginProfile and not loadLine.loginProfile.stopAt then
		loadLine.loginProfile.stopAt = SinceLoad() + 4
		self:UnregisterAllEvents()
		C_Timer.After(4, function()
			loadLine.loginProfile.summary = StopQuiet(ns.lastProfile) or false
		end)
	end
end)
-- The minute after load, logged a line a second (those measured so far).
local function LogLoadLine(r)
	r:Log(("the minute after load (a line a second; now %.0f s since load):"):format(SinceLoad()))
	for b = 0, LOAD_SECONDS - 1 do
		local bucket = loadLine[b]
		if bucket and bucket.frames > 0 then
			local names = {}
			for name, count in pairs(bucket.names) do names[#names + 1] = { name, count } end
			table.sort(names, function(x, y) return x[2] > y[2] end)
			local top = {}
			for i = 1, math.min(4, #names) do top[i] = names[i][1] .. " " .. names[i][2] end
			r:Log(("  %2d s: %d frames, us %.2f ms a frame, %.0f KB made, %d collections, %d events (%s)"):format(b,
				bucket.frames, bucket.ms / bucket.frames, bucket.kb, bucket.collections, bucket.events,
				table.concat(top, ", ")))
		end
	end
	r:Log("  our frames over 15 ms after load: " .. (loadLine.slow and table.concat(loadLine.slow, "; ") or "none"))
end
-- The Profiles page's choices worked out after login (Profiles.lua's warm,
-- ns.partWarm): its own work, and the seconds it ran in the minute's lines
-- (q0df8: 8-9 MB a second from 15 to 18 s; otherwise 0.1-2 MB).
local function LoadVerdict(r)
	local warm = ns.partWarm
	if not (warm and warm.started) then
		r:Log("the choices' warm: not started (a blank slate, or not this build)")
	else
		r:Log(("the choices' warm: started %.1f s after load, %s, %d steps, longest %.2f ms, %.0f ms in all")
			:format(warm.started - loadLine.at, warm.done and ("done at %.1f s"):format(warm.done - loadLine.at)
			or "not done", warm.steps, warm.longest, warm.work))
	end
	if not (warm and warm.done) then return end
	-- (Its own work: q4c34 37 ms in all, longest step 5.2 ms. Before, each step a
	-- whole copy of the defaults: 3-4 ms of every frame for 3 s, q0df8.)
	-- (The offline bench's clock is the wall's (CINE_CLOCK): many runs at once preempt a step and it reads
	-- 15 ms with the same work (54 ms in all, 16 at once). There it's work that's judged, and a step over
	-- 10 ms may be one in twenty; in the game the longest step stays the limit.)
	local slow = warm.over or 0
	local longestOk = rawget(_G, "CINE_CLOCK") and slow <= math.max(1, warm.steps / 20) or warm.longest < 10
	r:Verdict(warm.work < 150 and longestOk, ("the choices' warm: %.0f ms of work in all, longest step "
		.. "%.2f ms, %d steps over 10 ms (under 150 and 10)"):format(warm.work, warm.longest, slow))
	-- (The seconds it ran, each under 4 MB made. A second the game made plates in
	-- isn't the warm's: the step's own crowd setup, 9.3 MB at 17 s in q4c34.)
	local worst, at, judged = 0, nil, 0
	for b = math.floor(warm.started - loadLine.at), math.floor(warm.done - loadLine.at) do
		local bucket = loadLine[b]
		if bucket and bucket.frames > 0 and not bucket.names.NAME_PLATE_CREATED then
			judged = judged + 1
			if bucket.kb > worst then worst, at = bucket.kb, b end
		end
	end
	if judged == 0 then return r:Log("the seconds the warm ran weren't measured (the run started later): not judged") end
	r:Verdict(worst < 4096, ("while the warm ran, no second made 4 MB or more (the most: %.0f KB at %d s; %d "
		.. "seconds judged)"):format(worst, at, judged))
end
turn.meter:SetScript("OnUpdate", function(_, elapsed)
	local m = turn.m
	if not m then return end
	local n = m.n + 1
	m.n = n
	m.frame[n] = elapsed * 1000
	local metric = ns.ProfileGameMetric
	m.ours[n] = metric and metric("addon", "LastTime") or -1
	m.all[n] = metric and metric("overall", "LastTime") or -1
	local kb = collectgarbage("count")
	if kb >= m.kbLast then m.kbMade = m.kbMade + kb - m.kbLast else m.collections = m.collections + 1 end
	m.kbLast = kb
	if ns.ShoulderDriveResting and ns.ShoulderDriveResting() then m.resting = m.resting + 1 end
end)
local function TurnStart()
	TurnHook()
	for k in pairs(turn.cvars) do turn.cvars[k] = nil end
	turn.m = { n = 0, frame = {}, ours = {}, all = {}, kbLast = collectgarbage("count"), kbMade = 0, collections = 0,
		resting = 0, plateEvents = 0, cvarWrites = 0, at = GetTime() }
	turn.meter:Show()
end
local function Pct(list, share)
	local sorted = {}
	for i = 1, #list do sorted[i] = list[i] end
	table.sort(sorted)
	return sorted[math.max(1, math.ceil(#sorted * share))] or 0
end
-- The window's figures: logged, and handed back for the comparison lines.
local function TurnStop(r, label)
	turn.meter:Hide()
	local m = turn.m
	turn.m = nil
	if not m or m.n == 0 then
		r:Log(label .. ": nothing measured")
		return nil
	end
	local seconds = math.max(0.1, GetTime() - m.at)
	local sum, over16, over33, over50, oursSum, allSum, oursOver2, oursIn33 = 0, 0, 0, 0, 0, 0, 0, 0
	for i = 1, m.n do
		local ms = m.frame[i]
		sum, oursSum, allSum = sum + ms, oursSum + math.max(0, m.ours[i]), allSum + math.max(0, m.all[i])
		if ms > 16.7 then over16 = over16 + 1 end
		if ms > 33.4 then over33 = over33 + 1 oursIn33 = oursIn33 + math.max(0, m.ours[i]) end
		if ms > 50 then over50 = over50 + 1 end
		if m.ours[i] > 2 then oursOver2 = oursOver2 + 1 end
	end
	local f = {
		label = label, frames = m.n, fps = m.n / seconds, avg = sum / m.n, p95 = Pct(m.frame, 0.95),
		worst = Pct(m.frame, 1), over16 = over16, over33 = over33, over50 = over50,
		ours = oursSum / m.n, oursP95 = Pct(m.ours, 0.95), oursWorst = Pct(m.ours, 1), oursOver2 = oursOver2,
		all = allSum / m.n, kbs = m.kbMade / seconds, collections = m.collections,
		resting = m.resting / m.n, plates = m.plateEvents / seconds, cvars = m.cvarWrites / seconds,
	}
	local cvars = {}
	for name, count in pairs(turn.cvars) do cvars[#cvars + 1] = ("%s %d"):format(name, count) end
	table.sort(cvars)
	r:Log(("%s: %d frames, %.0f fps; frame %.1f ms average, p95 %.1f, worst %.1f; over 16 ms %d, over 33 %d, over 50 %d"
		.. "; us %.3f ms a frame (p95 %.2f, worst %.2f, %d frames over 2 ms; %.2f ms a frame in the frames over 33),"
		.. " all addons %.3f; Lua memory made %.0f KB a second (every addon), %d collection steps seen; Shoulder Cam driver resting %.0f%%"
		.. " of frames; plates come or gone %.1f a second; CVar writes %.1f a second%s; plate setup %s"):format(label, f.frames, f.fps,
		f.avg, f.p95, f.worst, over16, over33, over50, f.ours, f.oursP95, f.oursWorst, oursOver2,
		over33 > 0 and oursIn33 / over33 or 0, f.all, f.kbs, f.collections, f.resting * 100, f.plates, f.cvars,
		#cvars > 0 and (" (" .. table.concat(cvars, ", ") .. ")") or "", tostring(turn.setup or "none")))
	return f
end
-- A profiled turning window's rows, what kept the pace busy, the keepers' counts.
local function LogProfile(r, label, summary)
	if not summary then return r:Log(label .. ": no profile") end
	local rows = {}
	for _, row in ipairs(summary.sections or {}) do
		rows[#rows + 1] = row
		for _, child in ipairs(row.children or {}) do
			rows[#rows + 1] = { name = "  > " .. child.name, ms = child.ms, calls = child.calls,
				worst = child.worst, kb = child.kb }
		end
	end
	table.sort(rows, function(a, b) return (a.ms or 0) > (b.ms or 0) end)
	r:Log(("%s: %.3f ms a frame in the rows at %.0f fps, %.1f KB a second"):format(label,
		summary.total or 0, summary.fps or 0, summary.kb or 0))
	for i = 1, math.min(20, #rows) do
		local row = rows[i]
		r:Log(("  %s: %.4f ms a frame, %.2f calls a frame, worst %.2f ms, %.1f KB a second"):format(row.name,
			row.ms or 0, row.calls or 0, row.worst or 0, row.kb or 0))
	end
	table.sort(rows, function(a, b) return (a.worst or 0) > (b.worst or 0) end)
	local worst = {}
	for i = 1, math.min(8, #rows) do worst[i] = ("%s %.2f"):format(rows[i].name, rows[i].worst or 0) end
	r:Log("  worst single calls (ms): " .. table.concat(worst, "; "))
	table.sort(rows, function(a, b) return (a.kb or 0) > (b.kb or 0) end)
	local garbage = {}
	for i = 1, math.min(8, #rows) do garbage[i] = ("%s %.1f"):format(rows[i].name, rows[i].kb or 0) end
	r:Log("  most garbage (KB a second): " .. table.concat(garbage, "; "))
	local counts = {}
	for name, perFrame in pairs(summary.counts or {}) do
		if name:find("^tick busy:") or name:find("^plate keeper:") or name:find("^plate parts:")
			or name:find("^slow checks") then
			counts[#counts + 1] = ("%s %.2f"):format(name, perFrame)
		end
	end
	table.sort(counts)
	r:Log("  counts a frame: " .. (#counts > 0 and table.concat(counts, "; ") or "none"))
end

-- The camera turning (MoveViewLeftStart/Right at a share of its yaw speed),
-- or stopped.
local function TurnCamera(way, speed)
	pcall(MoveViewLeftStop)
	pcall(MoveViewRightStop)
	turn.turning = way
	if way == "left" then pcall(MoveViewLeftStart, speed) elseif way == "right" then pcall(MoveViewRightStart, speed) end
end

-- A play recording (the play steps), as ns.ProfilerCommand makes it: the
-- settings pages still waiting made first, then seconds recorded. Kept as the
-- Profiler page's last (saved on the reload: analyze.py --all archives it).
-- fn(r) runs while it records. Its headline and frames over 5 ms by owner
-- (Profiler.lua NoteFrameEnd) go in the log. Returns the summary, or nil.
local function PlayRecording(r, seconds, fn)
	if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
	if not ns.ProfilerCommand then return r:Skip("no Profiler page (ProfilerPage.lua)") end
	r:Set("profilerDetailed", false) -- (normal, not deep: the real cost)
	ns.ProfilerCommand(tostring(seconds))
	if not Within(r, 90, function() return ns.IsProfiling() end) then
		return r:Fail("the recording didn't start in 90 s")
	end
	local plates = C_NamePlate and C_NamePlate.GetNamePlates and #C_NamePlate.GetNamePlates() or 0
	r:Log(("recording %d s: CineMode %s, %d plates, in combat %s"):format(seconds, tostring(ns.lastCinematic), plates,
		tostring(InCombatLockdown())))
	fn(r)
	Within(r, seconds + 30, function() return not ns.IsProfiling() end)
	local p = ns.lastProfile
	if not (p and p.lines and not ns.IsProfiling()) then return r:Fail("no recording at the end") end
	local logging
	for _, line in ipairs(p.lines) do
		if line:find("^cpu profile") or line:find("^measured") or line:find("^frames with measured")
			or line:find("^game's profiler") or line:find("^at the ") then
			r:Log(line)
		end
		if line:find("^frames over 5 ms") then logging = true
		elseif not line:find("^    ") then logging = false end
		if logging then r:Log(line) end
	end
	r:Log(("ANSWER recording finished %s: fps %.0f, ours %.3f ms a frame (Tools/perf/history/<client>-%s.json)")
		:format(tostring(p.finished), p.fps or 0, p.total or 0, tostring(p.finished)))
	r:Verdict(p.spikeOwners ~= nil, "the recording names owners of its frames over 5 ms")
	return p
end

-- The 12-03 fight spike fixes' old ways (ns.perfOld keys): the ring's tooltips
-- all in one look, CVar writes of the same value, the unit frame parts in the
-- fight's end frame, enemy names off as the fight ends (the Calm Timer).
local FIGHT_FIXES = { "ringTipAll", "cvarSameWrite", "partsRegenNow", "namesDropAtCalm" }

-- A fight anywhere, its own recording (60 s from the fight's start). The
-- settings pages still waiting are made before it (as the recording would),
-- so their builds don't land in the fight. (The playfight steps.)
local function FightRecording(r)
	if ns.MakeLazyPagesSoon then
		local made = false
		if ns.MakeLazyPagesSoon("a CPU recording", nil, function() made = true end) then
			r:Prompt("Hands off: the settings pages still waiting are being made first.", nil, 20, nil, true)
			Within(r, 90, function() return made end)
		end
	end
	if not InCombatLockdown() then
		r:WaitFor("Your turn: start a fight (any mob, anywhere). The recording starts with it.",
			{ events = { "PLAYER_REGEN_DISABLED" } })
	end
	local fights = 0
	local p = PlayRecording(r, 60, function()
		r:Prompt("Your turn: keep fighting, one mob after another, for a minute.", nil, 60)
		local untilAt = GetTime() + 60
		local was = true
		while GetTime() < untilAt and ns.IsProfiling() do
			local now = InCombatLockdown()
			if now and not was then fights = fights + 1 end
			was = now
			r:Sleep(0.5)
		end
	end)
	if p then
		r:Log(("ANSWER fights started after the first: %d"):format(fights))
	end
end

local function TrackerEntry()
	local tracker = _G.ObjectiveTrackerFrame
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == tracker then return entry end
	end
end

ns.TestKit.Define({
	name = "perf",
	key = "perfTest",
	title = "Performance, without playing",
	about = "times the hot code in the state it needs, set up by the test: frames pass, combat list, plates, "
		.. "quest walk (nothing to do but stand still)",
	cineMode = true,
	gamepad = false, -- (mouse and keyboard: the loops it times are those of the mouse UI)
	settings = { "perfPlateNames", "perfShoulderCam", "perfReadyIcons", "enabled", "idleOrbit", "scriptBuiltIns", "fadeUI", "questRevealOnProgress", "questRevealOnlyThat", "handleQuests", "questRevealTime",
		"chatCopyButton", "handleTooltips", "outsideCinePlates", "outsideCineLetterbox", "outsideCineTint",
		"outsideCineVignette", "outsideCineWeather" },
	context = function()
		local client, build = Client()
		return ("client %s %s, in CineMode %s, managed frames %d, plates %d, fps %.0f, tracked quests %s"):format(
			client, tostring(build), tostring(ns.lastCinematic), #(ns.managed or {}),
			C_NamePlate and C_NamePlate.GetNamePlates and #C_NamePlate.GetNamePlates() or 0, GetFramerate(),
			tostring(C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()))
	end,
	steps = {
		{ key = "cine", title = "CineMode on", run = function(r)
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Set("enabled", true)
			r:Set("fadeUI", true)
			local on = Within(r, 8, function() return ns.lastCinematic end)
			if not on then
				-- (handsOff: nothing to do but wait; the scan counted it an ask and
				-- the queue flagged every perf run Needs you, 2026-12-03.)
				r:WaitFor("Stand still a moment: CineMode comes on", { handsOff = true,
					check = function() return ns.lastCinematic end })
				on = ns.lastCinematic
			end
			-- (Why it's off only when it is: ns.cineOffWhy keeps its "an error"
			-- placeholder while CineMode is on.)
			r:Verdict(on, on and "CineMode on" or ("CineMode on (why off: %s)"):format(tostring(ns.cineOffWhy)))
			r:Sleep(1.5) -- (its fade done: the passes settled)
		end },
		-- (2026-12-17, the By feature tab: one short recording, normal not deep, the tick's parts by their
		-- own time and rolled up by feature, with the tick's own code left over. Nothing to do but stand.)
		{ key = "ownfeatures", title = "cost by feature, own times", seconds = 14, run = function(r)
			if not ns.lastCinematic then return r:Skip("CineMode not on") end
			if not (ns.StartProfile and ns.ProfileRollup) then return r:Skip("no profiler rollup") end
			local before = ns.lastProfile
			if not ns.StartProfile(14, true, false) then return r:Skip("a recording is already running") end
			r:Sleep(10)
			local summary = StopQuiet(before)
			if not (summary and summary.sections) then return r:Verdict(false, "no recording came back") end
			local list, total, approx = ns.ProfileRollup(summary)
			local sum = 0
			for _, f in ipairs(list) do sum = sum + f.ms end
			r:Log(("recorded %.0f s at %.0f fps: %.3f ms a frame in our rows, the features add to %.3f"):format(
				summary.seconds or 10, summary.fps or 0, total or 0, sum))
			for _, f in ipairs(list) do
				local top = f.parts and f.parts[1]
				r:Log(("  %-26s %.3f ms  %s"):format(f.name, f.ms, top and ("%s %.3f"):format(top.name, top.ms) or ""))
			end
			for _, s in ipairs(summary.sections) do
				if s.name == "Update tick" then
					local own, kids = s.own or 0, 0
					for _, c in ipairs(s.children or {}) do
						kids = kids + (c.own or 0)
						if (c.own or c.ms) > 0.01 then
							r:Log(("  tick part %-34s ms %.3f own %.3f x%.1f"):format(c.name, c.ms, c.own or -1, c.calls or 0))
						end
					end
					r:Log(("the tick %.3f ms: its own code %.3f, its parts' own %.3f, together %.3f"):format(s.ms, own, kids, own + kids))
					r:Verdict(math.abs(own + kids - s.ms) < 0.02 * s.ms + 0.002 and not approx,
						"the tick's own and its parts' own add up to the tick")
				end
			end
		end },
		-- (2026-12-17, Performance mode, PerfMode.lua: the three levers' loops recorded 10 s with every lever
		-- off and 10 s with every lever on, the same place: each loop's ms a frame and calls, what each saves.)
		{ key = "perflevers", title = "Performance mode levers, off and on", seconds = 26, run = function(r)
			if not ns.lastCinematic then return r:Skip("CineMode not on") end
			if not (ns.StartProfile and ns.ProfileRollup and ns.PERF_LEVERS) then return r:Skip("no Performance mode") end
			local function Record(label)
				local before = ns.lastProfile
				if not ns.StartProfile(14, true, false) then return nil end
				r:Sleep(10)
				local summary = StopQuiet(before)
				if not (summary and summary.sections) then return nil end
				local costs = {}
				for _, f in ipairs((ns.ProfileRollup(summary))) do
					for _, part in ipairs(f.parts) do costs[part.name] = part.ms end
				end
				r:Log(("%s: recorded at %.0f fps, %.3f ms a frame in our rows"):format(label, summary.fps or 0, summary.total or 0))
				return costs, summary
			end
			for _, lever in ipairs(ns.PERF_LEVERS) do r:Set(lever.key, false) end
			local off, offSummary = Record("levers off")
			for _, lever in ipairs(ns.PERF_LEVERS) do r:Set(lever.key, true) end
			r:Sleep(1)
			local on, onSummary = Record("levers on")
			if not (off and on) then return r:Verdict(false, "a recording didn't come back") end
			local worse = false
			for _, lever in ipairs(ns.PERF_LEVERS) do
				local a, b = off[lever.part] or 0, on[lever.part] or 0
				r:Log(("  %-30s off %.4f ms, on %.4f ms, saves %.4f"):format(lever.part, a, b, a - b))
				if b > a * 1.5 + 0.003 then worse = true end
			end
			r:Log(("whole addon: off %.3f ms, on %.3f ms"):format(offSummary.total or 0, onSummary.total or 0))
			r:Verdict(not worse, "no lever's loop costs more with it on")
		end },
		{ key = "frames", title = "frames pass", seconds = 3, run = function(r)
			if not ns.lastCinematic then return r:Skip("CineMode not on") end
			-- (Every part, its ms and KB a call: 2026-12-03 /perf, the whole
			-- pass's cost found part by part before it's cut.)
			local parted = Bench(r, "frames", "frames pass (ns.UpdateFrames)", function() ns.UpdateFrames(true, 1 / 60) end,
				{ parts = true, partsKept = 24 })
			-- (And bare, the profiler off: its parts read the clock ~7 times an
			-- entry, ~1,200 times a pass. The real cost is this one.)
			local bare = Bench(r, "framesbare", "frames pass, profiler off (ns.UpdateFrames)",
				function() ns.UpdateFrames(true, 1 / 60) end)
			if parted and bare then
				local named = 0
				for _, part in ipairs(parted.parts) do
					if not part.name:find("^frames pass: applying: ") and part.name ~= "GetCombatShownFrames"
						and part.name:find("^frames pass: ") then
						named = named + (part.average or 0)
					end
				end
				r:Log(("  ANSWER: a pass %.3f ms bare, %.3f timed (the timers' own %.3f); parts named %.3f of the "
					.. "timed, %.3f unnamed; %.2f KB a call"):format(bare.avg, parted.avg, parted.avg - bare.avg, named,
					parted.avg - named, bare.kbCall))
			end
			-- (As in play: settled passes come a second apart, past the 0.6 s the
			-- mouse's answers are kept, so each asks every frame afresh. A pass
			-- a frame kept them: the bench's hover read 0.07 ms, play's ~0.6.)
			if ns.ForgetHoverAnswers then
				local forget = { parts = true, partsKept = 24, before = ns.ForgetHoverAnswers }
				local fresh = Bench(r, "framesfresh", "frames pass, hover asked afresh (as a second apart)",
					function() ns.UpdateFrames(true, 1 / 60) end, forget)
				local freshBare = Bench(r, "framesfreshbare", "frames pass, hover asked afresh, profiler off",
					function() ns.UpdateFrames(true, 1 / 60) end, { before = ns.ForgetHoverAnswers })
				if fresh and freshBare and bare then
					r:Log(("  ANSWER: hover asked afresh %.3f ms a pass bare (kept: %.3f), %.2f KB a call"):format(
						freshBare.avg, bare.avg, freshBare.kbCall))
				end
			end
			-- (The dirty set, 2026-12-03: the old code, every frame each pass
			-- (ns.perfOld.frames), against the new, bare, in this same run; and
			-- the new code's passes: whole or not, frames left standing.)
			local d = ns.framesDirty
			if d then
				local f0, p0, l0, why0 = d.full, d.partial, d.left, {}
				for key, n in pairs(d.why or {}) do why0[key] = n end
				local new = Bench(r, "framesdirtynew", "frames pass, dirty set (new), profiler off",
					function() ns.UpdateFrames(true, 1 / 60) end)
				local full, partial, left = d.full - f0, d.partial - p0, d.left - l0
				local whys = {}
				for key, n in pairs(d.why or {}) do
					if n > (why0[key] or 0) then whys[#whys + 1] = ("%s %d"):format(key, n - (why0[key] or 0)) end
				end
				table.sort(whys)
				r:Log("  whole passes, why: " .. (#whys > 0 and table.concat(whys, ", ") or "none"))
				local hadOld = ns.perfOld
				ns.perfOld = hadOld or {}
				local was = ns.perfOld.frames
				ns.perfOld.frames = true
				local old = Bench(r, "framesdirtyold", "frames pass, every frame (old), profiler off",
					function() ns.UpdateFrames(true, 1 / 60) end)
				local oldFresh = ns.ForgetHoverAnswers and Bench(r, "framesdirtyoldfresh",
					"frames pass, every frame (old), hover asked afresh, profiler off",
					function() ns.UpdateFrames(true, 1 / 60) end, { before = ns.ForgetHoverAnswers })
				ns.perfOld.frames = was
				ns.perfOld = hadOld -- (nil as it was: the turn step checks)
				local newFresh = ns.ForgetHoverAnswers and Bench(r, "framesdirtynewfresh",
					"frames pass, dirty set (new), hover asked afresh, profiler off",
					function() ns.UpdateFrames(true, 1 / 60) end, { before = ns.ForgetHoverAnswers })
				if new and old then
					r:Log(("  ANSWER: dirty set: %.3f -> %.3f ms a pass (worst %.2f -> %.2f), %.2f -> %.2f KB; hover "
						.. "afresh %s -> %s ms; passes whole %d, not %d, frames left standing %.0f a pass not whole "
						.. "(of %d)"):format(old.avg, new.avg, old.worst, new.worst, old.kbCall, new.kbCall,
						oldFresh and ("%.3f"):format(oldFresh.avg) or "-", newFresh and ("%.3f"):format(newFresh.avg) or "-",
						full, partial, partial > 0 and left / partial or 0, #(ns.managed or {})))
					-- (No pass reached the frames' walk at all, resting with no row
					-- fading (ns.FramesPassWanted): nothing to judge, said.)
					if full + partial == 0 then
						r:Log("  the dirty set: no pass reached the frames' walk (resting, no row fades?)")
					else
						r:Verdict(partial > 0 and left > 0, ("the dirty set left frames standing: %d passes not "
							.. "whole of %d"):format(partial, full + partial))
					end
				end
			end
		end },
		{ key = "listfull", title = "combat list, worked out afresh", seconds = 3, run = function(r)
			if not ns.CombatShownFrames then return r:Skip("ns.CombatShownFrames missing") end
			Bench(r, "listfull", "combat list afresh (GetCombatShownFrames)", function() ns.CombatShownFrames() end,
				{ parts = true, before = function() if ns.ForgetCombatShown then ns.ForgetCombatShown() end end })
		end },
		{ key = "listkept", title = "combat list, kept", seconds = 3, run = function(r)
			if not ns.CombatShownFrames then return r:Skip("ns.CombatShownFrames missing") end
			ns.CombatShownFrames()
			Bench(r, "listkept", "combat list kept (GetCombatShownFrames)", function() ns.CombatShownFrames() end)
		end },
		{ key = "plates", title = "plates pass", seconds = 3, run = function(r)
			if not ns.UpdatePlates then return r:Skip("ns.UpdatePlates missing") end
			Bench(r, "plates", "plates pass (ns.UpdatePlates)", function()
				ns.UpdatePlates(ns.PlatesCinematic and ns.PlatesCinematic(true) or true, 1 / 60)
			end, { note = "plates shown: " .. (C_NamePlate and #C_NamePlate.GetNamePlates() or 0) })
		end },
		{ key = "friendrows", title = "friendly plate rows", seconds = 3, run = function(r)
			local p = ns.plates
			if not (p and p.FriendRowsTicked) then return r:Skip("FriendRowsTicked missing") end
			local suffix = ns.PlateSuffix and ns.PlateSuffix() or ""
			Bench(r, "friendrows", "friendly plate rows (FriendRowsTicked)", function() p.FriendRowsTicked(suffix) end)
		end },
		{ key = "questwalk", title = "quest walk, a quest shown alone", seconds = 5, run = function(r)
			if not (ns.PerfQuestReveal and ns.QuestFocusTick) then return r:Skip("the quest hooks are missing") end
			local entry = TrackerEntry()
			if not entry then return r:Skip("the quest tracker isn't a managed frame here") end
			if not ns.lastCinematic then return r:Skip("CineMode not on: the tracker isn't faded") end
			r:Set("handleQuests", true)
			r:Set("questRevealOnProgress", true)
			r:Set("questRevealOnlyThat", true)
			r:Set("questRevealTime", 60) -- (held through the steps: no reveal again, which walks for 2 s)
			local id = ns.PerfQuestReveal()
			if not id then return r:Skip("no quest drawn in the tracker (track one)") end
			local on = Within(r, 3, function() return (ns.PerfQuestFocusState()) end)
			r:Verdict(on, ("quest %s revealed alone (focus on %s)"):format(tostring(id), tostring(on)))
			local settled = Within(r, 4, function() local _, others = ns.PerfQuestFocusState() return others == 0 end)
			local _, others = ns.PerfQuestFocusState()
			r:Log(("the others faded: %s (alpha %s)"):format(tostring(settled), tostring(others)))
			r.questID = id
			-- (Past the 2 s a reveal walks for: the settled passes, walked once a
			-- second since 2026-11-22.)
			r:Sleep(2.5)
			Bench(r, "questwalk", "quest walk settled (ns.QuestFocusTick)", function()
				ns.QuestFocusTick(entry, false, 1 / 60, false)
			end, { parts = true, note = "quest " .. tostring(id) })
		end },
		{ key = "questlive", title = "quest walk held 10 s: does the game put alphas back?", seconds = 12,
			run = function(r)
			if not (ns.PerfQuestReveal and ns.StartProfile and r.questID) then
				return r:Skip("no quest walk to hold (step questwalk first)")
			end
			if not ns.lastCinematic then return r:Skip("CineMode not on") end
			if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a profiler recording is already running") end
			local before = ns.lastProfile
			ns.StartProfile(30, true, false)
			local heldFrom = GetTime()
			r:Sleep(10) -- (the reveal held by questRevealTime: walked as play would)
			local held = GetTime() - heldFrom
			local profile = StopQuiet(before)
			local counts = {}
			for _, line in ipairs(profile and profile.lines or {}) do
				local name, n = line:match("^count (quest .+): ([%d.]+) a frame")
				if name then counts[name] = tonumber(n) end
			end
			local frames = (profile and profile.fps or 0) * (profile and profile.seconds or 0)
			local function Total(name) return (counts[name] or 0) * frames end
			local changed, set, same = Total("quest tracker walk: the game changed it"),
				Total("quest tracker walk: set"), Total("quest tracker walk: already so")
			local walks, settledWalks = Total("quest focus walks: a quest shown alone"), Total("quest focus walks: settled")
			local walked, skipped = Total("quest focus: walked"), Total("quest focus: walk skipped")
			local client, build = Client()
			local result = { step = "questlive", label = "quest walk held 10 s", at = time(), client = client,
				build = build, walks = walks, settledWalks = settledWalks, gameChanged = changed, set = set,
				alreadySo = same, seconds = profile and profile.seconds, quest = r.questID, walked = walked,
				skipped = skipped }
			Save(result)
			r:Log(("passes %.0f (settled %.0f): the tracker walked %.0f, skipped %.0f; parts: the game changed it "
				.. "%.0f, set %.0f, already so %.0f"):format(walks, settledWalks, walked, skipped, changed, set, same))
			for name, n in pairs(counts) do
				if name:find("^quest focus: walked for ") then r:Log(("    %s: %.0f"):format(name, n * frames)) end
			end
			r:Verdict(walks > 0, "the walk ran while the quest was held")
			-- (Settled, it walks once a second (Frames.lua focus.WALK_EVERY), not
			-- every pass: counted against the seconds held, not the passes. The
			-- settled frames pass itself runs about once a second now, so
			-- "skipped more than walked" failed with the walk as meant: 9 of 10
			-- passes, 2026-11-30.)
			r:Verdict(walked <= held + 2, ("settled: the tracker walked %.0f times in %.0f s (once a second: up to %.0f), "
				.. "%.0f passes"):format(walked, held, held + 2, walked + skipped))
			-- (The answer the skip-when-settled fix needs: not a pass or fail.)
			if walks == 0 then
				r:Log("ANSWER: none (no walk ran)")
			elseif changed == 0 then
				r:Log(("ANSWER: in %.0f walks (of %.0f passes) the game never put a part's alpha back (%.0f set, "
					.. "%.0f already so): walking only while something changes is safe"):format(
					walked > 0 and walked or walks, walks, set, same))
			else
				r:Log(("ANSWER: the game put %.0f parts' alpha back in 10 s (%.0f walks): walk on its redraws too")
					:format(changed, walks))
			end
		end },
		-- (2026-12-03: the stand-in rebuilt every 0.2 s with nothing changed,
		-- the quest tracker focus 0.8 -> 7.6 KB/s in a recording; now on a
		-- change or every 2 s. Drawn for a tracked quest, one call a frame.)
		{ key = "queststandin", title = "quest stand-in, nothing changing", seconds = 3, handsOff = true,
			run = function(r)
			if not (ns.QuestStandIn and ns.QuestStandInHide) then return r:Skip("the quest stand-in is missing") end
			local tracker, section = _G.ObjectiveTrackerFrame, _G.QuestObjectiveTracker
			local id
			for _, blocks in pairs(type(section) == "table" and type(section.usedBlocks) == "table" and section.usedBlocks
				or {}) do
				if type(blocks) == "table" then
					for questID in pairs(blocks) do
						if type(questID) == "number" then id = id or questID end
					end
				end
			end
			if not (tracker and id) then return r:Skip("no quest drawn in the tracker (track one)") end
			local quests = { id }
			local drawn = ns.QuestStandIn(tracker, quests, nil)
			r:Verdict(drawn, ("a stand-in drawn for quest %d (%s)"):format(id,
				drawn and "drawn" or tostring(ns.questStandInProblem)))
			if drawn then
				local result = Bench(r, "queststandin", "quest stand-in, nothing changing (ns.QuestStandIn)", function()
					ns.QuestStandIn(tracker, quests, nil)
				end, { note = "quest " .. id })
				-- (60 calls, one a frame, ~1 s: 0 or 1 rebuild; the old code
				-- rebuilt every 0.2 s, ~5.)
				if result then
					r:Verdict(result.kbCall < 0.1, ("%.3f KB a call (under 0.1: no rebuild each 0.2 s)"):format(result.kbCall))
				end
			end
			ns.QuestStandInHide()
		end },
		-- (2026-12-03: each fight's end was one 8-10 ms frames pass, 4-5 ms
		-- of it "applying"; the bench can't say (its frames take no clicks).
		-- A fight's start gives the faded bars their clicks back (protected
		-- in it); the first pass after turns them off again, walking each
		-- bar and all below it. Timed here as that pass does it, out of a
		-- fight: the clicks given back first, not timed.)
		{ key = "clickswalk", title = "the faded bars' clicks turned off again, as after a fight", seconds = 3,
			handsOff = true, run = function(r)
			if not (ns.UpdateEntryClicks and ns.EntryClicksBack) then return r:Skip("the click helpers are missing") end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			-- (2026-12-17: every faded group's frames now, not only the bars:
			-- hidden frames let clicks through. Left out as Frames.lua does.)
			local SKIP = { prd = true, prdpower = true, prdmana = true, waypoint = true, gamepadreticle = true,
				minimap = true, minimapheader = true, raidplayers = true, raidpets = true }
			local bars, barCount = {}, 0
			for _, entry in ipairs(ns.managed or {}) do
				if (entry.alpha or 1) == 0 and entry.frame and entry.frame.SetMouseClickEnabled
					and not SKIP[entry.group] and not entry.manaSecret and not entry.standInSecret
					and not entry.hiddenFloor then
					bars[#bars + 1] = entry
					if entry.group == "bars" or entry.group == "sidebars" then barCount = barCount + 1 end
				end
			end
			if #bars == 0 then return r:Skip("nothing faded right out in CineMode") end
			r:Log(("faded frames timed: %d (%d of them action bars)"):format(#bars, barCount))
			local frames = 0
			local result = Bench(r, "clickswalk", ("%d faded bars' clicks off (ns.UpdateEntryClicks)"):format(#bars),
				function()
					frames = 0
					for _, entry in ipairs(bars) do
						ns.UpdateEntryClicks(entry, 0)
						frames = frames + #(entry.clicksOff or {})
					end
				end, { before = function()
					for _, entry in ipairs(bars) do ns.EntryClicksBack(entry) end
				end })
			if result then
				r:Log(("ANSWER: %d faded bars, %d frames turned off a walk: %.2f ms a walk (worst %.2f), %.2f KB"):format(
					#bars, frames, result.avg, result.worst, result.kbCall))
				r:Verdict(frames > 0, ("the walk turned %d frames' clicks off"):format(frames))
			end
		end },
		-- (2026-12-05: each fight's end laid ~120 action buttons' flashes out
		-- again in its frame, a new function and two names each. Now pinned
		-- ones are left be, and a fight's end pins a second on. The whole look
		-- timed new (all pinned already) against old, ns.perfOld.flashPin.)
		{ key = "flashpin", title = "the action buttons' flashes pinned, as after a fight", seconds = 3,
			handsOff = true, run = function(r)
			if not ns.PinButtonFlashes then return r:Skip("the flash pinning is missing") end
			if InCombatLockdown() then return r:Skip("in a fight: out of combat first") end
			ns.PinButtonFlashes()
			local new = Bench(r, "flashpin", "the flashes looked over, all pinned (ns.PinButtonFlashes)",
				ns.PinButtonFlashes)
			-- (Not in a pcall: Bench waits a frame between calls, and a wait
			-- can't cross a pcall in Lua 5.1: q0b0c's old half never ran.)
			local keep = ns.perfOld
			ns.perfOld = { flashPin = true }
			local old = Bench(r, "flashpin-old", "the flashes laid out again, old (ns.perfOld.flashPin)",
				ns.PinButtonFlashes)
			ns.perfOld = keep
			if not old then r:Fail("the old half didn't time") end
			if new and old then
				r:Log(("ANSWER: the flashes after a fight: old %.3f ms, %.2f KB; new %.3f ms, %.2f KB"):format(old.avg,
					old.kbCall, new.avg, new.kbCall))
				r:Verdict(new.avg < old.avg, ("new %.3f ms against old %.3f"):format(new.avg, old.avg))
			end
		end },
		-- (2026-11-30: ~7 KB a frame of garbage, its point reads: 273-692 KB/s.)
		{ key = "shoulderfollow", title = "Shoulder Cam: Frames follow you", seconds = 3, run = function(r)
			-- (The frames' part of the Shoulder Cam driver since 2026-12-02: its own loop before.)
			local run = ns.ShoulderFollowStep
			if not run then return r:Skip("the follower is missing") end
			if not (ns.Setting("shoulderCam") and ns.GetDB().shoulderCamFrames) then
				return r:Skip("Shoulder Cam or its Frames follow you is off")
			end
			Bench(r, "shoulderfollow", "Shoulder Cam follower (Frames follow you)", function() run(nil, 1 / 60) end)
			-- The driver (2026-12-02: the poller and the follower as one loop
			-- that rests while nothing moves). Standing still it rests; a
			-- shoulder swap wakes it at once and the offset glides across;
			-- settled again, it rests. Swapped back after, to your side.
			local State, swap = ns.ShoulderDriveState, ns.ShoulderSwapButton
			if not (State and swap) then return r:Log("the Shoulder Cam driver is missing: rest not checked") end
			-- (Better each round, run q0c16: the chat cam zoomed the camera back
			-- out during the count, and the driver rightly woke for it (185 of
			-- 296 resting). So the count waits for the zoom to hold still a
			-- second first (8 s at most), and counts only frames the zoom held.)
			local lastZoom, stillSince = nil, GetTime()
			local calm = Within(r, 8, function()
				local zoom = GetCameraZoom()
				if zoom ~= lastZoom then lastZoom, stillSince = zoom, GetTime() end
				return GetTime() - stillSince >= 1
			end)
			if not calm then
				r:Log(("the camera kept zooming for 8 s (zoom %.2f, held by %s): rest not counted"):format(GetCameraZoom(),
					tostring(ns.CameraHolder and ns.CameraHolder("talk"))))
			else
				local frames, resting, zoomed, prev = 0, 0, 0, GetCameraZoom()
				local watch = CreateFrame("Frame")
				watch:SetScript("OnUpdate", function()
					local zoom = GetCameraZoom()
					if zoom ~= prev then
						zoomed, prev = zoomed + 1, zoom
					else
						frames = frames + 1
						if State().resting then resting = resting + 1 end
					end
				end)
				r:Sleep(3)
				watch:SetScript("OnUpdate", nil)
				r:Verdict(frames > 0 and resting >= frames * 0.9, ("standing still the driver rests: %d of %d frames "
					.. "the zoom held (%d more it moved on)"):format(resting, frames, zoomed))
			end
			local before = GetCVar("test_cameraOverShoulder")
			swap:Click()
			r:Sleep(0.1)
			local awake, moved = not State().resting, GetCVar("test_cameraOverShoulder") ~= before
			r:Verdict(awake and moved, ("a shoulder swap wakes it: awake %s, the offset %s -> %s"):format(tostring(awake),
				tostring(before), tostring(GetCVar("test_cameraOverShoulder"))))
			local settled = Within(r, (tonumber(ns.GetDB().shoulderCamSwapTime) or 1.5) + 2, function()
				return State().resting
			end)
			r:Verdict(settled, ("settled on the other shoulder it rests again (offset %s)"):format(
				tostring(GetCVar("test_cameraOverShoulder"))))
			swap:Click()
			Within(r, (tonumber(ns.GetDB().shoulderCamSwapTime) or 1.5) + 2, function() return State().resting end)
			r:Log(("back on your side: offset %s, resting %s"):format(tostring(GetCVar("test_cameraOverShoulder")),
				tostring(State().resting)))
			-- (2026-12-02: which part of the frames' look (4 a second) and of the
			-- full look (5 a second) costs: each timed alone, one call a frame x
			-- CALLS, standing still. Logged only, not kept as results.)
			-- (Better each round, 2026-12-02: runs in other places at other frame
			-- rates read as other costs a frame, so the place, the fps and each
			-- whole's cost a second are logged; the wholes are kept as results,
			-- for Tools/perf/analyze.py to compare run with run; and timing must
			-- leave the Shoulder Cam as it was.)
			local parts = ns.ShoulderTimingParts and ns.ShoulderTimingParts()
			if not parts then return end
			local fps = GetFramerate()
			local offsetBefore = GetCVar("test_cameraOverShoulder")
			-- (Your model, for the check after: a druid's form read again mid-run
			-- changed the offset, not the timing, q0c16.)
			local modelBefore = ns.ShoulderModelKey and ns.ShoulderModelKey()
			r:Log(("Shoulder Cam's parts, standing still in %s at %.0f fps (avg / p50 / p95 ms a call, KB a call):")
				:format(tostring(GetRealZoneText and GetRealZoneText() or "?"), fps))
			local wholes = {}
			for _, part in ipairs(parts) do
				local times, kb = {}, 0
				for _ = 1, CALLS do
					collectgarbage("stop")
					local m0, t0 = collectgarbage("count"), debugprofilestop()
					local ok = pcall(part[2])
					local t1, m1 = debugprofilestop(), collectgarbage("count")
					collectgarbage("restart")
					if not ok then break end
					times[#times + 1] = t1 - t0
					if m1 >= m0 then kb = kb + (m1 - m0) end
					r:Sleep(0)
				end
				table.sort(times)
				local n, sum = #times, 0
				for _, t in ipairs(times) do sum = sum + t end
				r:Log(("  %s: %.4f / %.4f / %.4f ms, %.2f KB%s"):format(part[1], n > 0 and sum / n or 0,
					times[math.max(1, math.floor(n * 0.5))] or 0, times[math.max(1, math.floor(n * 0.95))] or 0,
					n > 0 and kb / n or 0, n < CALLS and (" (errored after %d)"):format(n) or ""))
				if part[3] and n > 0 then
					local client, build = Client()
					local result = { step = part[3], label = "Shoulder Cam " .. part[1], at = time(), client = client,
						build = build, calls = n, avg = sum / n, p50 = times[math.max(1, math.floor(n * 0.5))],
						p95 = times[math.max(1, math.floor(n * 0.95))], worst = times[n], kbCall = kb / n,
						inCine = ns.lastCinematic and true or false, managed = #(ns.managed or {}), plates = 0, parts = {},
						note = ("%.0f fps, %s"):format(fps, tostring(GetRealZoneText and GetRealZoneText() or "?")) }
					Save(result)
					wholes[part[3]] = result.avg
				end
			end
			-- (A second's worth of each, whatever the frame rate: the frames' look
			-- 4 times, the full look 5 times, the zoom every frame.)
			local look, check, zoom = wholes.shoulderlook or 0, wholes.shouldercheck or 0, wholes.shoulderzoom or 0
			r:Log(("  a second's worth: the frames' look %.3f ms (x4), the full look %.3f ms (x5), the zoom %.3f ms (x%.0f): "
				.. "%.3f ms a second, %.4f ms a frame at %.0f fps"):format(look * 4, check * 5, zoom * fps, fps,
				look * 4 + check * 5 + zoom * fps, (look * 4 + check * 5 + zoom * fps) / math.max(1, fps), fps))
			local offsetAfter = GetCVar("test_cameraOverShoulder")
			local modelAfter = ns.ShoulderModelKey and ns.ShoulderModelKey()
			if modelAfter ~= modelBefore then
				r:Log(("your model changed while timing (%s -> %s): the offset %s -> %s for it, not checked"):format(
					tostring(modelBefore), tostring(modelAfter), tostring(offsetBefore), tostring(offsetAfter)))
			else
				r:Verdict(State().resting and offsetAfter == offsetBefore, ("timing left it as it was: resting %s, offset "
					.. "%s -> %s (model %s)"):format(tostring(State().resting), tostring(offsetBefore), tostring(offsetAfter),
					tostring(modelAfter)))
			end
		end },
		-- (2026-11-30: 4.1 KB and 0.51 ms a look in a recording, ~4 a second.)
		{ key = "ringlook", title = "Cooldown Manager drain ring look", seconds = 3, run = function(r)
			if not ns.CooldownRingUpdate then return r:Skip("the drain ring is missing") end
			local any = ns.CooldownRowAny and ns.CooldownRowAny("ring", function(v) return v ~= nil and v ~= "off" end)
			if not any then return r:Skip("no ring set on a tracked buff (the Cooldown Manager's Buffs tab)") end
			Bench(r, "ringlook", "drain ring look (ns.CooldownRingUpdate)", function() ns.CooldownRingUpdate() end)
			-- (2026-12-04: a buff's hidden tooltip read for both numbers, as
			-- a look does for a buff with no size: one build now, one per
			-- number before (ns.perfOld.ringTipEach). Standing still it was
			-- 16 of 28 KB/s, recording forever-1796405615.)
			if not ns.CooldownRingTipForget then return r:Skip("the tooltip reset is missing") end
			if InCombatLockdown() then return r:Skip("in a fight: no tooltip is built there") end
			local spell
			ns.EachCooldownIcon(function(icon, _, bar)
				if spell or bar ~= "BuffIconCooldownViewer" then return end
				local info = ns.IconCooldownInfo and ns.IconCooldownInfo(icon)
				local id = type(info) == "table" and info.spellID
				spell = type(id) == "number" and not (issecretvalue and issecretvalue(id)) and id or nil
			end, true)
			if not spell then return r:Skip("no tracked buff's spell readable") end
			local function Read()
				ns.CooldownRingTipForget(spell)
				ns.CooldownRingDescriptionSize(spell)
				ns.CooldownRingDescriptionCharges(spell)
			end
			Bench(r, "ringtip", "a buff's tooltip read for both numbers", Read)
			ns.perfOld = ns.perfOld or {}
			ns.perfOld.ringTipEach = true
			Bench(r, "ringtip-old", "a buff's tooltip read for both numbers, old (one build each)", Read)
			ns.perfOld.ringTipEach = nil
			ns.CooldownRingTipForget(spell)
		end },
		-- The loops moved off the frame loop (the replay bench's engine map,
		-- 2026-12-01): standing still in CineMode, each runs in under half the
		-- frames (each ran every frame before); and a campfire's tooltip
		-- wakes the campfire watch. (Its camera script wake and plate fades:
		-- Tools/offline/scriptwatchermatrix.lua, campfireloopmatrix.lua,
		-- platedistance.lua, and the bench.)
		{ key = "idleloops", title = "idle loops asleep: camera script watcher, campfire, enemies in yd, heal vision",
			seconds = 6,
			run = function(r)
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local function Rates(seconds)
					-- (Quiet, and the Profiler page's last recording left as it was: StopQuiet.)
					local before = ns.lastProfile
					ns.StartProfile(seconds + 5, true, false)
					r:Sleep(seconds)
					local summary = StopQuiet(before) or {}
					local rates = {}
					for _, row in ipairs(summary.sections or {}) do
						rates[row.name] = (rates[row.name] or 0) + (row.calls or 0) * (summary.fps or 0)
						for _, child in ipairs(row.children or {}) do
							rates[child.name] = (rates[child.name] or 0) + (child.calls or 0) * (summary.fps or 0)
						end
					end
					return rates, summary.fps or 0
				end
				local rates, fps = Rates(3)
				r:Log(("standing still %.0f fps: camera script watcher %.1f a second, campfire %.1f, enemies in yd %.1f, "
					.. "heal vision %.1f"):format(fps, rates["Camera script watcher"] or 0, rates["Campfire sit button"] or 0,
						rates["Enemies in yd fade"] or 0, rates["Heal Vision loop"] or 0))
				-- (Heal Vision's: solo, no member frame to fade; in a group it
				-- runs every frame for the mouse over its frames.)
				local loops = { "Camera script watcher", "Campfire sit button", "Enemies in yd fade" }
				if not IsInGroup() then loops[#loops + 1] = "Heal Vision loop" end
				for _, name in ipairs(loops) do
					local rate = rates[name] or 0
					r:Verdict(fps > 0 and rate < fps / 2, ("%s: %.1f runs a second, under half of %.0f frames"):format(name,
						rate, fps))
				end
				-- (A campfire's tooltip, as the world's: the watch wakes for it.)
				if not (ns.CampfireWatchWanted and ns.CampfireWatchWanted()) then
					return r:Skip("the campfire watch isn't wanted here (its button off, no Campfire scene)")
				end
				GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
				GameTooltip:SetText("Campfire")
				GameTooltip:Show()
				local woke = Rates(1)
				GameTooltip:Hide()
				local rate = woke["Campfire sit button"] or 0
				r:Log(("campfire tooltip up a second: campfire watch %.1f runs a second (it rests again once the "
					.. "cursor moves off where the tooltip showed)"):format(rate))
				r:Verdict(rate > 0, ("a campfire's tooltip wakes the campfire watch (%.1f runs a second)"):format(rate))
			end },
		-- Standing still, doing nothing: what the game's AddOns list shows for
		-- us (its share: ours over the frame less the other addons, AddonList.lua
		-- GetAddonMetricPercent) and what it's made of, in CineMode and out. A
		-- plain recording, not a deep one (a deep one wraps every function and
		-- reads several times high). (The user, 2026-12-02: "standing in the
		-- open doing nothing and seeing a base 6% cpu"; other addons near 0.)
		{ key = "idle", title = "standing still: our share of the frame and its parts, in CineMode and out",
			seconds = 50,
			run = function(r)
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local function Share(game)
					local rest = game and (game.app - game.overall + game.addon) or 0
					return rest > 0 and game.addon * 100 / rest or nil
				end
				local function Measure(label, seconds)
					local before = ns.lastProfile
					ns.StartProfile(seconds + 5, true, false)
					r:Sleep(seconds)
					local summary = StopQuiet(before) or {}
					local game = summary.game
					local share = Share(game)
					r:Log(("%s, standing still %.0f s at %.0f fps: the game's profiler, us %.3f ms a frame (%s of the "
						.. "frame as the AddOns list counts it), all addons %.3f, the whole frame %.2f ms; measured "
						.. "by us %.3f ms a frame, %.1f KB a second; us %.1f ms a second"):format(label, seconds, summary.fps or 0,
						game and game.addon or -1, share and ("%.1f%%"):format(share) or "?", game and game.overall or -1,
						game and game.app or -1, summary.total or 0, summary.kb or 0,
						(game and game.addon or 0) * (summary.fps or 0)))
					-- (What the game counts that no row shows: the profiler's own
					-- wrapping (its calibrated cost a call x calls a frame) and the rest,
					-- untimed. With the settings window's state: open, its pages' loops run.)
					local calls = 0
					for _, row in ipairs(summary.sections or {}) do
						calls = calls + (row.calls or 0)
						for _, child in ipairs(row.children or {}) do calls = calls + (child.calls or 0) end
					end
					local own = (summary.overhead or 0) * calls
					local panel = _G.SettingsPanel
					r:Log(("  not in the rows: %.3f ms a frame; the profiler's own wrapping about %.3f of it (%.1f timed calls "
						.. "a frame, %.2f microseconds each), untimed %.3f; settings window open: ours %s, the game's %s")
						:format((game and game.addon or 0) - (summary.total or 0), own, calls, (summary.overhead or 0) * 1000,
						(game and game.addon or 0) - (summary.total or 0) - own,
						tostring(ns.OurSettingsShown and ns.OurSettingsShown() or false),
						tostring(panel and ns.Flag(panel:IsShown()) or false)))
					-- (Every row and its parts, the biggest first: what runs while nothing happens.)
					local rows = {}
					for _, row in ipairs(summary.sections or {}) do
						rows[#rows + 1] = { name = row.name, ms = row.ms or 0, calls = row.calls or 0, kb = row.kb or 0 }
						for _, child in ipairs(row.children or {}) do
							rows[#rows + 1] = { name = "  > " .. child.name, ms = child.ms or 0, calls = child.calls or 0,
								kb = child.kb or 0, parent = row.name }
						end
					end
					-- (What kept the loops at the full pace, ns.Pace's "tick busy: <why>"
					-- counts, a share of the frames each: in a city the tick ran its jobs
					-- every other frame, run q6dba 2026-12-02.)
					local busy = {}
					for name, perFrame in pairs(summary.counts or {}) do
						local why = name:match("^tick busy: (.+)$")
						if why then busy[#busy + 1] = { why = why, share = perFrame } end
					end
					table.sort(busy, function(a, b) return a.share > b.share end)
					local parts = {}
					for i = 1, math.min(8, #busy) do
						parts[#parts + 1] = ("%s %.0f%%"):format(busy[i].why, busy[i].share * 100)
					end
					r:Log(("  the pace busy (of the frames): %s"):format(#parts > 0 and table.concat(parts, ", ")
						or "never (quiet all through)"))
					-- (The plate keepers' counts a frame: how many they hold, poll and put back.)
					local plates = {}
					for name, perFrame in pairs(summary.counts or {}) do
						if name:find("^plate keeper:") or name:find("^plate parts:") or name:find("^frames not settled:") then
							plates[#plates + 1] = ("%s %.2f"):format(name, perFrame)
						end
					end
					table.sort(plates)
					if #plates > 0 then r:Log("  plate keepers and frames not settled, a frame: " .. table.concat(plates, "; ")) end
					table.sort(rows, function(a, b) return a.ms > b.ms end)
					for i = 1, math.min(25, #rows) do
						local row = rows[i]
						r:Log(("  %s: %.4f ms a frame, %.2f calls a frame, %.1f KB a second%s"):format(row.name, row.ms,
							row.calls, row.kb, row.parent and (" (under " .. row.parent .. ")") or ""))
					end
					return game, share
				end
				if InCombatLockdown() then return r:Skip("in a fight: standing still is measured out of one") end
				local marks0 = ns.ShoulderFollowMarks and ns.ShoulderFollowMarks()
				local inGame, inShare = Measure(ns.lastCinematic and "in CineMode" or "out of CineMode (it was off)", 20)
				if marks0 then
					local marks1, hooked = ns.ShoulderFollowMarks()
					r:Log(("  Shoulder Cam follower's move hooks: fired %d times in the 20 s (ours and anyone's), %d frames "
						.. "hooked"):format(marks1 - marks0, hooked))
				end
				-- (The game's figure for us with our profiler off: no wrapping,
				-- so what players pay. Read each frame from a frame of the test's.)
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				if metric then
					local sum, frames = 0, 0
					local reader = CreateFrame("Frame")
					reader:SetScript("OnUpdate", function()
						local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
						if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
							sum, frames = sum + value, frames + 1
						end
					end)
					r:Sleep(10)
					reader:SetScript("OnUpdate", nil)
					-- (And ms a second: runs at other fps compare by it, not by ms a frame
					-- alone (q2b27 at 38 fps, q0491 at 27, 2026-12-02).)
					r:Log(("standing still, our profiler off: the game's profiler, us %.3f ms a frame, %.1f ms a second "
						.. "(%d frames, 10 s, %.0f fps)"):format(frames > 0 and sum / frames or -1, sum / 10, frames, frames / 10))
				end
				-- (Our real garbage, the profiler off (its own rows' strings and
				-- wrappers count in its KB a second): our memory's growth with the
				-- collection paused for 10 s, the game's count for this addon.)
				local update, get = _G.UpdateAddOnMemoryUsage, _G.GetAddOnMemoryUsage
				if update and get then
					collectgarbage("collect")
					collectgarbage("stop")
					update()
					local kb0 = get(addonName)
					r:Sleep(10)
					update()
					local kb1 = get(addonName)
					collectgarbage("restart")
					r:Log(("standing still, the profiler off: our garbage %.1f KB a second (%s, 10 s, collection paused)")
						:format((kb1 - kb0) / 10, addonName))
				end
				-- (Whose garbage, exactly: a recording with the collection paused,
				-- so no collection step inside a row eats into its count (with it
				-- running, qa801 gave the frames pass ~27 KB a call; timed alone,
				-- step 2, 1.2). Every row and part by KB, the biggest first.)
				do
					collectgarbage("collect")
					collectgarbage("stop")
					local before = ns.lastProfile
					ns.StartProfile(15, true, false)
					r:Sleep(10)
					local summary = StopQuiet(before) or {}
					collectgarbage("restart")
					local rows = {}
					for _, row in ipairs(summary.sections or {}) do
						rows[#rows + 1] = { name = row.name, kb = row.kb or 0, calls = row.calls or 0 }
						for _, child in ipairs(row.children or {}) do
							rows[#rows + 1] = { name = "  > " .. child.name, kb = child.kb or 0, calls = child.calls or 0,
								parent = row.name }
						end
					end
					table.sort(rows, function(a, b) return a.kb > b.kb end)
					r:Log(("standing still, garbage by row (collection paused, 10 s at %.0f fps): %.1f KB a second in the rows")
						:format(summary.fps or 0, summary.kb or 0))
					for i = 1, math.min(20, #rows) do
						local row = rows[i]
						local perCall = row.calls > 0 and (summary.fps or 0) > 0 and row.kb / (row.calls * summary.fps) or 0
						r:Log(("  %s: %.2f KB a second, %.2f calls a frame, %.3f KB a call%s"):format(row.name, row.kb,
							row.calls, perCall, row.parent and (" (under " .. row.parent .. ")") or ""))
					end
				end
				local wasOn = ns.lastCinematic
				if wasOn and Cinematic_ToggleCineMode then
					Cinematic_ToggleCineMode()
					Within(r, 4, function() return not ns.lastCinematic end)
					r:Sleep(2) -- (its fade done)
					Measure("out of CineMode", 20)
					Cinematic_ToggleCineMode()
					Within(r, 4, function() return ns.lastCinematic end)
				end
				-- (The AddOns list's Average: the whole session since the login or /reload.)
				local session = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and C_AddOnProfiler.GetAddOnMetric(ns.ADDON_NAME or "CinematicDev", Enum.AddOnProfilerMetric.SessionAverageTime)
				r:Log(("the AddOns list's Average (this session since login or /reload): %s ms a frame"):format(tostring(session)))
				if not (inGame and inShare) then return r:Skip("the game's profiler gave no figures (not on this client)") end
				r:Verdict(true, ("standing still: %.1f%% of the frame, %.3f ms a frame (the game's profiler)"):format(inShare,
					inGame.addon))
			end },
		-- Standing still as you are (2026-12-07, "standing in stormwind cpu usage
		-- used to be really low but now its back to normal"): for when the
		-- Profiler's readout looks high. Nothing set up or switched (CineMode
		-- stays as it is), only the settings window closed (the Profiler page
		-- costs ~0.3-0.7 ms a frame by itself). 12 s of the game's own figure
		-- for us, our profiler off (what players pay, the readout's number),
		-- then 12 s recorded for the parts. Saved to perfHistory as step
		-- "standing" with the zone, and compared with the last like run here
		-- (same zone, CineMode, plates and faded frames near): analyze.py --bench
		-- lines them up too.
		{ key = "standing", title = "standing still as you are: our ms a frame (the readout's figure), its parts, "
				.. "against the last time here", seconds = 30, handsOff = true,
			run = function(r)
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if InCombatLockdown() then return r:Skip("in a fight: standing still is measured out of one") end
				local panel = _G.SettingsPanel
				local wasOpen = panel and ns.Flag(panel:IsShown()) or false
				if wasOpen then ns.TestKit.CloseSettings() end
				r:Sleep(2) -- (the close's fade and the readout's own second settled)
				local zone = GetRealZoneText and GetRealZoneText() or "?"
				local sub = GetSubZoneText and GetSubZoneText() or ""
				local plates = C_NamePlate and C_NamePlate.GetNamePlates and #C_NamePlate.GetNamePlates() or 0
				local managed = #(ns.managed or {})
				local inCine = ns.lastCinematic and true or false
				r:Log(("where: %s%s, CineMode %s, %d plates, %d faded frames, settings window was open %s, version %s")
					:format(zone, sub ~= "" and (" (" .. sub .. ")") or "", tostring(inCine), plates, managed, tostring(wasOpen),
					tostring(ns.Version and ns.Version())))
				-- (1) The game's figure, our profiler off: LastTime each frame and the
				-- frame's own time, so the share is the readout's (ours / the frame).
				-- (ns.perfStandingMetric: Tools/offline/perftest.lua's stand-in figure.)
				local Metric = ns.perfStandingMetric or (C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric)
				local which = Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.LastTime
					or (ns.perfStandingMetric and 1)
				if not (Metric and which) then return r:Skip("the game's profiler gives no figures on this client") end
				local name = ns.ADDON_NAME or addonName
				local times, frameMs = {}, 0
				local reader = CreateFrame("Frame")
				ns.perfStandingReader = reader -- (offline: the stand-in runs its frames)
				reader:SetScript("OnUpdate", function(_, elapsed)
					local ok, value = pcall(Metric, name, which)
					if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
						times[#times + 1] = value
						frameMs = frameMs + elapsed * 1000
					end
				end)
				r:Sleep(12)
				reader:SetScript("OnUpdate", nil)
				local n = #times
				if n < 30 then return r:Skip(("only %d frames read: the game's profiler gave no figures"):format(n)) end
				local sum = 0
				for i = 1, n do sum = sum + times[i] end
				table.sort(times)
				local avg, fps = sum / n, n * 1000 / frameMs
				local share = sum * 100 / frameMs
				local p50, p95, worst = times[math.ceil(n * 0.5)], times[math.ceil(n * 0.95)], times[n]
				-- (The readout's own figure right now: the game's recent averages.)
				local readout = ns.ProfileGameMetric and ns.ProfileGameMetric("addon", "RecentAverageTime")
				local readApp = ns.ProfileGameMetric and ns.ProfileGameMetric("app", "RecentAverageTime")
				r:Log(("the game's figure, our profiler off, 12 s: %.3f ms a frame (median %.3f, 95th %.3f, worst %.2f), "
					.. "%.1f%% of the frame at %.0f fps, %.1f ms a second; the readout now says %s"):format(avg, p50, p95, worst,
					share, fps, avg * fps, (type(readout) == "number" and type(readApp) == "number" and readApp > 0)
					and ("%.1f%%"):format(readout * 100 / readApp) or "?"))
				-- (2) The parts: 12 s recorded (normal, not deep), every row by its ms.
				ns.perfStandingReader = nil
				local before = ns.lastProfile
				ns.StartProfile(17, true, false)
				ns.perfStandingRecording = true -- (offline: the stand-in times a part meanwhile)
				r:Sleep(12)
				ns.perfStandingRecording = nil
				local summary = StopQuiet(before) or {}
				local rows = {}
				for _, row in ipairs(summary.sections or {}) do
					rows[#rows + 1] = { name = row.name, average = row.ms or 0, worst = row.worst or 0, calls = row.calls or 0 }
				end
				table.sort(rows, function(a, b) return a.average > b.average end)
				local parts = {}
				for i = 1, math.min(10, #rows) do parts[i] = rows[i] end
				r:Log(("recorded 12 s at %.0f fps: %.3f ms a frame in our rows, %.1f KB a second"):format(summary.fps or 0,
					summary.total or 0, summary.kb or 0))
				-- (3) The last like run here, and each part against it.
				local last
				for i = #(ns.db.perfHistory or {}), 1, -1 do
					local old = ns.db.perfHistory[i]
					if old.step == "standing" and old.zone == zone and old.inCine == inCine and old.client == (Client())
						and math.abs((old.plates or 0) - plates) <= math.max(2, 0.25 * math.max(old.plates or 0, plates))
						and math.abs((old.managed or 0) - managed) <= math.max(5, 0.25 * math.max(old.managed or 0, managed)) then
						last = old
						break
					end
				end
				local oldPart = {}
				for _, part in ipairs(last and last.parts or {}) do oldPart[part.name] = part.average end
				for _, part in ipairs(parts) do
					local was = oldPart[part.name]
					r:Log(("  %s: %.4f ms a frame, %.2f calls a frame%s"):format(part.name, part.average, part.calls,
						was and ("; last time %.4f (%+.4f)"):format(was, part.average - was) or (last and "; not in the last run's top" or "")))
				end
				local client, build = Client()
				Save({ step = "standing", label = ("Standing still, %s, %s (ms a frame)"):format(zone,
						inCine and "CineMode" or "normal UI"), client = client, build = build, at = time(),
					avg = avg, p50 = p50, p95 = p95, worst = worst, kbCall = 0, share = share, fps = fps, zone = zone,
					inCine = inCine, plates = plates, managed = managed, version = ns.Version and ns.Version() or nil,
					parts = parts })
				if not last then
					return r:Verdict(true, ("standing still in %s: %.3f ms a frame (%.1f%%), the first one here, kept to "
						.. "compare with next time"):format(zone, avg, share))
				end
				-- (Up to 0.03 ms or 15% is noise between windows; past both, slower.)
				local rise = avg - (last.avg or 0)
				r:Verdict(rise <= math.max(0.03, 0.15 * (last.avg or 0)), ("standing still in %s: %.3f ms a frame now, "
					.. "%.3f on %s (version %s): %+.3f ms (%+.0f%%)"):format(zone, avg, last.avg or 0,
					date("%m-%d %H:%M", last.at or 0), tostring(last.version), rise,
					(last.avg or 0) > 0 and rise * 100 / last.avg or 0))
			end },
		-- The Cooldown Manager's icon walk and what goes over it, each alone, KB
		-- a call (collection paused): for the replay bench, which walks the same
		-- icons yet makes far less (UpdateReadyOnly 0.04 vs 0.49 KB a call,
		-- Drain ring 0.06 vs 0.83, run qdb57; the sim session, 2026-12-02).
		{ key = "cdmwalk", title = "Cooldown Manager icon walk and its users, KB a call", seconds = 8,
			run = function(r)
				if not (ns.EachCooldownIcon and ns.CooldownIconSpellOf) then return r:Skip("no Cooldown Manager walk") end
				local icons = {}
				ns.EachCooldownIcon(function(icon) icons[#icons + 1] = icon end, true)
				r:Log(("icons walked (all): %d"):format(#icons))
				if #icons == 0 then return r:Skip("no Cooldown Manager icons shown") end
				local function Noop() end
				Bench(r, "cdmwalk-all", "icon walk, all icons (ns.EachCooldownIcon(noop, true))", function()
					ns.EachCooldownIcon(Noop, true)
				end)
				Bench(r, "cdmwalk-shown", "icon walk, all=false (ns.EachCooldownIcon(noop, false))", function()
					ns.EachCooldownIcon(Noop, false)
				end)
				Bench(r, "cdmwalk-spell", "each icon's spell (ns.CooldownIconSpellOf: ItemSpell, its GetSpellID)",
					function()
						for i = 1, #icons do ns.CooldownIconSpellOf(icons[i]) end
					end)
				if ns.UpdateReadyOnly then
					Bench(r, "cdmwalk-ready", "one UpdateReadyOnly pass (ns.UpdateReadyOnly(0.1))", function()
						ns.UpdateReadyOnly(0.1)
					end)
				end
				if ns.CooldownRingUpdate then
					Bench(r, "cdmwalk-ring", "one Drain ring watcher look (ns.CooldownRingUpdate)", function()
						ns.CooldownRingUpdate()
					end)
				end
			end },
		-- Four jobs the replay bench makes less garbage for than the game
		-- (qdb57, KB a call: UpdateReadyOnly 0.489 vs 0.095, Plate marks When
		-- check 2.49 vs 0.32, BuildManagedListStep 1.94 vs 0.97, Enemies in yd
		-- fade 0.47 vs 0.13): their pieces, each alone, ms and KB a call
		-- (collection paused). The sim session, 2026-12-02.
		{ key = "partsplit", title = "four jobs split into pieces, KB a call (for the replay bench)", seconds = 15,
			run = function(r)
				local function Noop() end
				Bench(r, "split-timer", "the game's timer: C_Timer.After(60, f), f made once", function()
					C_Timer.After(60, Noop)
				end)
				Bench(r, "split-plates", "C_NamePlate.GetNamePlates()", function() C_NamePlate.GetNamePlates() end)
				if ns.plates and ns.plates.NearUpdate then
					Bench(r, "split-near", "Enemies in yd fade: one full look (ns.plates.NearUpdate, nearAt 0)", function()
						ns.plates.NearUpdate(nil, 0.01)
					end, { before = function() ns.plates.nearAt = 0 end })
				end
				if ns.plateMarkCheck and ns.plateMarkCheck.WhenTick then
					-- (The whole check, its walk's steps too: since 2026-12-03 spread 8 plates a frame.)
					Bench(r, "split-marks", "Plate marks When check, one call (ns.plateMarkCheck.WhenTick)", function()
						(ns.plateMarkCheck.WhenTickAll or ns.plateMarkCheck.WhenTick)()
					end)
				end
				if ns.RefreshRuleFacts and ns.RuleFactsNow then
					Bench(r, "split-facts", "rule facts worked out afresh (ns.RefreshRuleFacts, then ns.RuleFactsNow)",
						function()
							ns.RefreshRuleFacts()
							ns.RuleFactsNow()
						end)
				end
				for _, name in ipairs({ "CooldownViewersShown", "CenterCooldownIcons" }) do
					if ns[name] then Bench(r, "split-" .. name, "UpdateReadyOnly's ns." .. name .. "()", function() ns[name]() end) end
				end
				if ns.SlideCooldownIcons then
					Bench(r, "split-SlideCooldownIcons", "UpdateReadyOnly's ns.SlideCooldownIcons(0.1)", function()
						ns.SlideCooldownIcons(0.1)
					end)
				end
				-- BuildManagedListStep: one whole round from its start, KB a part.
				if ns.BuildManagedListStep and ns.BuildManagedListPart then
					local guard = 0
					repeat guard = guard + 1 until ns.BuildManagedListStep() or guard > 200 -- (to a round's start)
					local kbByPart, msByPart, order = {}, {}, {}
					guard = 0
					local done
					repeat
						guard = guard + 1
						collectgarbage("stop")
						local m0, t0 = collectgarbage("count"), debugprofilestop()
						done = ns.BuildManagedListStep()
						local t1, m1 = debugprofilestop(), collectgarbage("count")
						collectgarbage("restart")
						local part = tostring(ns.BuildManagedListPart() or "?")
						if not kbByPart[part] then order[#order + 1] = part end
						kbByPart[part] = (kbByPart[part] or 0) + math.max(0, m1 - m0)
						msByPart[part] = (msByPart[part] or 0) + (t1 - t0)
						r:Sleep(0)
					until done or guard > 200
					local total = 0
					for _, part in ipairs(order) do
						total = total + kbByPart[part]
						r:Log(("  BuildManagedListStep part %s: %.3f KB, %.3f ms (one round)"):format(part, kbByPart[part],
							msByPart[part]))
					end
					r:Log(("BuildManagedListStep, one round of %d steps: %.3f KB in all"):format(guard, total))
					r:Verdict(done == true, ("BuildManagedListStep round weighed (%d steps)"):format(guard))
				end
			end },
		-- The four the replay bench is still off on (baseline q7560, KB a call
		-- game vs bench: Server message watch 0.544 vs 0, frames pass: mouse
		-- hover 1.40 vs 0.36, UpdateReadyOnly 0.435 vs 0.06, Camera director
		-- 0.409 vs 0.19): their pieces, ms and KB a call. The sim session, 2026-12-02.
		{ key = "partsplit2", title = "four more jobs split into pieces, KB a call (for the replay bench)", seconds = 25,
			run = function(r)
				-- (1) Server message watch.
				local counts = {}
				for i = 1, (NUM_CHAT_WINDOWS or 10) do
					local chat = _G["ChatFrame" .. i]
					if chat and chat.GetNumMessages then
						counts[#counts + 1] = ("%d=%s"):format(i, tostring(tonumber(chat:GetNumMessages()) or "?"))
					end
				end
				r:Log("chat windows' GetNumMessages: " .. table.concat(counts, ", "))
				local chatOne = _G.ChatFrame1
				local counted = chatOne and chatOne.GetNumMessages and tonumber(chatOne:GetNumMessages()) ~= nil
				if not counted then r:Log("server message look: skipped, the chat gives no message count (offline stand-in)") end
				if ns.ServerMessageLook and counted then
					Bench(r, "split2-serverlook", "Server message watch, one look (ns.ServerMessageLook)", function()
						ns.ServerMessageLook()
					end)
				end
				local chat1 = _G.ChatFrame1
				local lines = chat1 and chat1.GetNumMessages and tonumber(chat1:GetNumMessages()) or 0
				if chat1 and chat1.GetMessageInfo and lines > 0 then
					Bench(r, "split2-msginfo", "ChatFrame1:GetMessageInfo(its last line) alone", function()
						chat1:GetMessageInfo(lines)
					end)
				end
				-- (2) Mouse hover.
				if ns.MouseFocus then
					Bench(r, "split2-focus", "ns.MouseFocus() (GetMouseFoci) alone", function() ns.MouseFocus() end)
				end
				if ns.FrameEntryHovered then
					r:Log(("managed entries: %d"):format(#(ns.managed or {})))
					Bench(r, "split2-hovered", "tickTables.Hovered over every managed entry once", function()
						local focus = ns.MouseFocus and ns.MouseFocus()
						for _, entry in ipairs(ns.managed or {}) do ns.FrameEntryHovered(entry, focus) end
					end)
				end
				-- (3) UpdateReadyOnly: how often a call does a pass and a full walk, standing still.
				local pace = ns.readyPace
				if pace then
					pace.calls, pace.passes, pace.walks = 0, 0, 0
					r:Sleep(10)
					r:Log(("UpdateReadyOnly over 10 s standing still: %d calls, %d passes, %d full icon walks"):format(
						pace.calls or 0, pace.passes or 0, pace.walks or 0))
					if ns.UpdateReadyOnly then
						Bench(r, "split2-readyforced", "UpdateReadyOnly, a pass forced (ns.readyPace.due = true)", function()
							ns.UpdateReadyOnly(0.1)
						end, { before = function() pace.due = true end })
					end
				end
				-- (4) Camera director.
				if ns.DecideScene then
					Bench(r, "split2-decide", "ns.DecideScene once (as the director asks it)", function()
						ns.DecideScene(ns.lastCinematic, GetTime(), ns.OnTaxi(), ns.IsPlayerActive())
					end)
				end
				if ns.DirectorStep then
					Bench(r, "split2-director", "the director's own step once (ns.DirectorStep)", function()
						ns.DirectorStep()
					end)
				end
			end },
		-- /perf 2026-12-04, old code and new in this same run, hands off:
		-- (1) the frames pass with the mouse still, its kept hover answers
		-- only aged (calm passes come ~1 s apart, past the 0.6 s they're
		-- kept): every frame asked afresh (ns.perfOld.hoverAged) against
		-- brought up to date the probe's way; the same frames hovered after
		-- either. (2) a nameplate-style cast bar (made here, real regions)
		-- sized 1.2 x 1.5, restyled as each cast event does: its effects'
		-- walk with new tables (ns.perfOld.castWiden) against none.
		{ key = "hover1204", title = "hover answers aged and the cast bar's sizing, old and new", seconds = 15,
			handsOff = true, run = function(r)
				-- (1)
				if not ns.lastCinematic then
					r:Log("  hover: CineMode not on, skipped")
				elseif ns.ForgetHoverAnswers then
					local function Hovered()
						local list = {}
						for _, entry in ipairs(ns.managed or {}) do
							if entry.hoverWas then list[#list + 1] = entry.name or tostring(entry.frame) end
						end
						table.sort(list)
						return table.concat(list, ",")
					end
					local old = Bench(r, "hoveraged-old", "frames pass, hover answers aged, asked afresh (old), profiler off",
						function() ns.UpdateFrames(true, 1 / 60) end, { before = function()
							ns.perfOld = { hoverAged = true }
							ns.ForgetHoverAnswers()
						end })
					ns.perfOld = nil
					local oldSet = Hovered()
					local new = Bench(r, "hoveraged", "frames pass, hover answers aged, the probe's way, profiler off",
						function() ns.UpdateFrames(true, 1 / 60) end, { before = ns.ForgetHoverAnswers })
					local newSet = Hovered()
					if old and new then
						r:Log(("  ANSWER: hover aged: %.3f -> %.3f ms a pass (worst %.2f -> %.2f), %.2f -> %.2f KB"):format(
							old.avg, new.avg, old.worst, new.worst, old.kbCall, new.kbCall))
						r:Verdict(newSet == oldSet, ("the same frames hovered after either: %s%s"):format(
							newSet ~= "" and newSet or "none", newSet == oldSet and "" or ("; old: " .. oldSet)))
						r:Verdict(new.avg <= old.avg, ("hover aged costs no more: %.3f, old %.3f ms a pass"):format(new.avg,
							old.avg))
					end
					-- (Its split, 2026-12-04: q7e38 saved ~0.36 ms, not the ~0.6 the
					-- probe's own over the world gave. Each aged pass came past the
					-- boxes' 0.5 s, so each was measured again: the same pass with
					-- the boxes kept as now, counted, then kept for good. The gap
					-- is their measuring.)
					local probe = ns.hoverProbeState and ns.hoverProbeState()
					if probe and ns.HoverBoxAge then
						local counts = { asked = 0, boxed = 0, kept = 0, measured = 0 }
						local function Counted(label, key)
							for k in pairs(counts) do counts[k] = 0 end
							probe.counts = counts
							local result = Bench(r, key, label, function() ns.UpdateFrames(true, 1 / 60) end,
								{ before = ns.ForgetHoverAnswers })
							probe.counts = nil
							local per = {}
							for _, k in ipairs({ "asked", "boxed", "kept", "measured" }) do
								per[#per + 1] = ("%s %.1f"):format(k, counts[k] / 60)
							end
							r:Log(("  %s: a pass %s"):format(label, table.concat(per, ", ")))
							return result, counts.measured / 60
						end
						-- (As in play: passes a second apart, past every box's 0.5 s, so
						-- each measured again. The bench's passes a frame apart left
						-- them fresh: q8aee measured 0.7 a pass, both ways the same.)
						-- (q87b0: every box measured again cost 0.34 ms and 1.1 KB a pass,
						-- more than asking afresh. Now these passes keep them 5 s
						-- (BOX_AGE_STILL): at a second apart, one pass in five measures.
						-- The bench's passes a frame apart can't age them, so both ends
						-- are timed, still age 0 (every pass, as the 0.5 s was) and
						-- kept, and play's figure worked out from them.)
						local _, still = ns.HoverBoxAge(nil, 0)
						local now, measuredNow = Counted("hover aged, every box measured again (as a second apart)",
							"hoveraged-boxes")
						ns.HoverBoxAge(nil, 1e9)
						local kept, measuredKept = Counted("hover aged, boxes kept", "hoveraged-boxeskept")
						ns.HoverBoxAge(nil, still)
						if now and kept then
							local box = now.avg - kept.avg
							local play = kept.avg + box / still -- (a pass a second: one in `still` measures)
							r:Log(("  ANSWER: hover aged split: boxes measured again %.1f a pass, %.3f -> %.3f ms a pass "
								.. "kept (%.3f ms theirs); kept %d s, at a pass a second: ~%.3f ms a pass, against the old "
								.. "way's %.3f"):format(measuredNow, now.avg, kept.avg, box, still, play, old and old.avg or 0))
							r:Verdict(measuredKept < measuredNow or measuredNow == 0, ("boxes kept: measured %.1f a pass, "
								.. "against %.1f"):format(measuredKept, measuredNow))
							if old then
								r:Verdict(play <= old.avg, ("the aged pass with boxes kept %d s, at a pass a second, costs less "
									.. "than asking afresh: ~%.3f < %.3f ms"):format(still, play, old.avg))
							end
						end
					end
				end
				-- (2)
				local Apply, Look = ns.StylePlateCastBar, ns.PlateCastLook
				if not (Apply and Look) then
					return r:Log("  cast bar: Style not loaded, skipped")
				end
				local holder = CreateFrame("Frame", nil, UIParent)
				holder:SetSize(200, 30)
				holder:SetPoint("CENTER", UIParent, "CENTER", 0, -2000) -- (off screen)
				local bar = CreateFrame("StatusBar", nil, holder)
				bar:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
				bar:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
				bar:SetHeight(8)
				bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
				for i, key in ipairs({ "Icon", "Spark", "Background", "Border", "BorderShield", "Flash", "TextBorder",
					"Shine", "Glow1", "Glow2", "Glow3", "Glow4" }) do
					local t = bar:CreateTexture(nil, "ARTWORK")
					t:SetSize(i > 5 and 180 or 10, 10)
					t:SetPoint("LEFT", bar, "LEFT", 0, 0)
					bar[key] = t
				end
				bar.Text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				bar.Text:SetPoint("CENTER")
				local real = Look()
				local sized = setmetatable({ plateCastWidth = 1.2, plateCastHeight = 1.5, plateCastFill = "flat" },
					{ __index = real })
				local function Restyle() Apply(bar, sized, nil, true) end
				local old = Bench(r, "castwiden-old", "a sized cast bar restyled (old)", Restyle, { before = function()
					ns.perfOld = { castWiden = true }
				end })
				ns.perfOld = nil
				local oldWidths = {}
				for _, key in ipairs({ "Glow1", "Glow2", "Flash", "Spark" }) do oldWidths[key] = bar[key]:GetWidth() end
				local new = Bench(r, "castwiden", "a sized cast bar restyled", Restyle)
				local same = true
				for key, width in pairs(oldWidths) do
					if math.abs(bar[key]:GetWidth() - width) > 0.05 then same = false end
				end
				holder:Hide()
				if old and new then
					r:Log(("  ANSWER: cast bar sized: %.3f -> %.3f ms a restyle, %.2f -> %.2f KB"):format(old.avg, new.avg,
						old.kbCall, new.kbCall))
					r:Verdict(same, "the cast bar's pieces the same widths after either")
					r:Verdict(new.kbCall < old.kbCall * 0.25, ("a sized cast bar's restyle makes far less garbage: %.2f KB, old %.2f")
						:format(new.kbCall, old.kbCall))
				end
			end },
		-- The garbage cut (/perf garbage, 2026-12-03): each fixed maker timed
		-- with its old code (ns.perfOld.<name>) and its new, one after the
		-- other in this run, ms and KB a call; plus counts the fixes go by.
		-- Hands off, standing anywhere (a target and nameplates make more of
		-- it run).
		{ key = "garbage", title = "garbage cut: each fixed maker, old code and new, KB a call", seconds = 60,
			handsOff = true, run = function(r)
				local results = {}
				-- Times fn with ns.perfOld = { [flag] = true } and then without.
				local function OldNew(name, label, flag, fn, before)
					local old = Bench(r, "garbage-" .. name .. "-old", label .. ", old", fn, {
						before = function(i)
							ns.perfOld = { [flag] = true }
							if before then before(i) end
						end })
					ns.perfOld = nil
					local new = Bench(r, "garbage-" .. name, label, fn, { before = before })
					ns.perfOld = nil
					if old and new then
						results[#results + 1] = { name = name, old = old, new = new }
						r:Log(("  %s: %.3f -> %.3f KB a call, %.3f -> %.3f ms a call"):format(name, old.kbCall,
							new.kbCall, old.avg, new.avg))
					end
					return old, new
				end
				-- (1) Camera rows' scene groups, the second's check due each call.
				if ns.SceneGroupState and ns.SceneGroupsAged then
					OldNew("scenegroups", "camera rows' scene groups, the second's check (ns.SceneGroupState)",
						"sceneGroups", function() ns.SceneGroupState() end, function() ns.SceneGroupsAged() end)
					OldNew("cameraoff", "ns.IsCameraOffHere(\"death\"), the second's check due", "sceneGroups",
						function() ns.IsCameraOffHere("death") end, function() ns.SceneGroupsAged() end)
				end
				-- (2) The tint redrawn at its levels now.
				if ns.ApplyTintNow then
					OldNew("tint", "the tint redrawn (ApplyTint, ns.ApplyTintNow)", "tint", function() ns.ApplyTintNow() end)
				end
				-- (3) A whole quest givers look.
				if ns.QuestGiverLookOnce then
					local low = ns.questGiverLow
					r:Log(("quest givers: learned low-level givers %d"):format((function()
						local n = 0
						for _ in pairs(ns.db.lowLevelGivers or {}) do n = n + 1 end
						return n
					end)()))
					OldNew("questlook", "one whole quest givers look (ns.QuestGiverLookOnce)", "questLook",
						function() ns.QuestGiverLookOnce() end)
					if low and low.Shown and low.ShownKept then
						local okLive, live = pcall(low.Shown)
						r:Verdict(okLive and live == low.ShownKept(), ("low-level quests shown: kept %s, read now %s"):format(
							tostring(low.ShownKept()), tostring(live)))
					end
				end
				-- (4) The ready pass after a cast of a spell on no icon (Auto Attack's
				-- cooldown event): old, every kept cooldown forgotten.
				local kept = ns.cooldownKept
				if kept and ns.UpdateReadyOnly and ns.readyPace then
					OldNew("readycast", "UpdateReadyOnly after a SPELL_UPDATE_COOLDOWN of another spell", "cooldownForget",
						function() ns.UpdateReadyOnly(0.1) end, function()
							kept.Forget(nil, "SPELL_UPDATE_COOLDOWN", 6603, nil, nil)
							ns.readyPace.due = true
						end)
					local count = 0
					for _ in pairs(kept.at) do count = count + 1 end
					local named = 0
					for _, name in pairs(kept.name) do if name then named = named + 1 end end
					r:Log(("cooldowns kept: %d, %d with a name"):format(count, named))
				end
				-- (5) Enemies in yd's rings read again (as after a bar or form event).
				local ringsOf = ns.YardsRings and ns.YardsRings()
				if ringsOf and ns.UnitWithinYards then
					local unit = UnitExists("target") and "target" or "player"
					OldNew("rings", "a ring ask after a bar event (ns.UnitWithinYards, " .. unit .. ", 30 yd)", "rings",
						function() ns.UnitWithinYards(unit, 30) end, function() ringsOf.dirty = true end)
					local count = ns.ringCount
					r:Log(("rings: %d reads, %d changed the rings"):format(count and count.reads or -1,
						count and count.changes or -1))
					-- (And over 5 s as it plays: how often the events read them again.)
					local before = count and count.reads or 0
					r:Sleep(5)
					r:Log(("rings: %d reads in 5 s of play"):format((count and count.reads or 0) - before))
				end
				-- (6) Unit frames dressed again (all six).
				if ns.RefreshUnitStyle then
					OldNew("unitdress", "every unit frame dressed (ns.RefreshUnitStyle)", "unitDress",
						function() ns.RefreshUnitStyle() end)
				end
				-- (7) The tooltip's name read and compared.
				local tip = ns.tooltipNameRead
				if tip then
					OldNew("tooltipname", "the tooltip's name read and compared", "tooltipName", function()
						tip.Same(tip.Name(), "x")
					end)
				end
				-- (8) The frame guesser's new addons, ours left out now. (The frames
				-- list's kept child lists measured no gain, qb0e7: reverted.)
				if ns.NewAddons then
					ns.perfOld = { ownAddons = true }
					local oldList = table.concat(ns.NewAddons(), ", ")
					ns.perfOld = nil
					local newList = table.concat(ns.NewAddons(), ", ")
					r:Log(("frame guesser, addons still looked for: old [%s], now [%s]"):format(oldList, newList))
					r:Verdict(not newList:find("Cinematic", 1, true), "none of ours looked for")
				end
				local saved = 0
				for _, row in ipairs(results) do
					r:Verdict(row.new.kbCall <= row.old.kbCall + 0.01, ("%s: %.3f -> %.3f KB a call"):format(row.name,
						row.old.kbCall, row.new.kbCall))
					saved = saved + (row.old.kbCall - row.new.kbCall)
				end
				r:Log(("garbage cut: %.2f KB a call less over %d makers (each at its own rate)"):format(saved, #results))
			end },
		-- The 12-05 /perf fixes (recording 06:27), old code and new in this run:
		-- the detached parts walk with each part asked once (a faded bar's
		-- parts walked, nothing taken), and the quest log read by quest ID, not
		-- GetInfo (every entry's ID, then every title: KB a walk). The tooltip
		-- hold's own runs and the plates' flags latch: offline (idletick.lua,
		-- platefadeonly.lua) and the next recording's counts ("tick rest ran:
		-- tooltip only", "plates pass whole: ...").
		{ key = "perf1205", title = "the 12-05 fixes: detached parts walk, quest log by ID, old and new", seconds = 12,
			handsOff = true, run = function(r)
				local function OldNew(name, label, flag, fn)
					ns.perfOld = { [flag] = true }
					local old = Bench(r, "perf1205-" .. name .. "-old", label .. ", old", fn)
					ns.perfOld = nil
					local new = Bench(r, "perf1205-" .. name, label, fn)
					if old and new then
						r:Log(("  %s: %.3f -> %.3f ms a call, %.2f -> %.2f KB a call"):format(name, old.avg, new.avg,
							old.kbCall, new.kbCall))
					end
					return old, new
				end
				-- (1) The walk: the biggest bar there is, as its fade out starts one.
				local root, rootName
				for _, name in ipairs({ "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "PlayerFrame" }) do
					local frame = _G[name]
					if type(frame) == "table" and frame.GetChildren then root, rootName = frame, name break end
				end
				if root and ns.DetachedWalkBench then
					ns.perfOld = { detachedOrder = true }
					local oldNodes, oldFound = ns.DetachedWalkBench(root)
					ns.perfOld = nil
					local nodes, found = ns.DetachedWalkBench(root)
					r:Log(("detached walk of %s: %d parts visited, %d found (old %d, %d)"):format(rootName,
						nodes, found, oldNodes, oldFound))
					r:Verdict(nodes == oldNodes and found == oldFound, "the walk visits and finds the same parts old and new")
					local old, new = OldNew("walk", "one detached parts walk of " .. rootName, "detachedOrder",
						function() ns.DetachedWalkBench(root) end)
					-- (Judged where the clock measured it: the stand-in's reads 0.)
					if old and new and old.avg > 0.005 then
						r:Verdict(new.avg < old.avg * 0.8, ("the walk at least a fifth faster: %.3f -> %.3f ms"):format(old.avg,
							new.avg))
					end
				else
					r:Log("detached walk: no bar to walk")
				end
				-- (2) The quest log, every entry by ID and by title.
				local log = C_QuestLog
				local entries = log and log.GetNumQuestLogEntries and log.GetNumQuestLogEntries() or 0
				if type(entries) ~= "number" then entries = 0 end -- (the stand-in's isn't one)
				r:Log(("quest log: %d entries"):format(entries))
				if entries > 0 and ns.LogQuestID then
					local ids, oldIDs, titles, oldTitles = {}, {}, {}, {}
					for i = 1, entries do
						ids[i] = tostring(ns.LogQuestID(i))
						titles[i] = tostring(ns.LogQuestTitle(i))
					end
					ns.perfOld = { questLogInfo = true }
					for i = 1, entries do
						oldIDs[i] = tostring(ns.LogQuestID(i))
						oldTitles[i] = tostring(ns.LogQuestTitle(i))
					end
					ns.perfOld = nil
					local sameIDs, sameTitles = table.concat(ids, ",") == table.concat(oldIDs, ","),
						table.concat(titles, "|") == table.concat(oldTitles, "|")
					r:Verdict(sameIDs, "the same quest IDs by ID as by GetInfo, headers nil both ways")
					r:Verdict(sameTitles, "the same quest titles by ID as by GetInfo")
					if not sameIDs then r:Log("  by ID: " .. table.concat(ids, ",") .. "; by GetInfo: " .. table.concat(oldIDs, ",")) end
					if not sameTitles then
						r:Log("  by ID: " .. table.concat(titles, "|") .. "; by GetInfo: " .. table.concat(oldTitles, "|"))
					end
					local old, new = OldNew("questids", "every quest log entry's quest ID", "questLogInfo", function()
						for i = 1, entries do ns.LogQuestID(i) end
					end)
					if old and new then
						r:Verdict(new.kbCall * 2 < old.kbCall + 0.01, ("quest IDs' garbage at least halved: %.2f -> %.2f KB")
							:format(old.kbCall, new.kbCall))
					end
					OldNew("questtitles", "every quest log entry's title", "questLogInfo", function()
						for i = 1, entries do ns.LogQuestTitle(i) end
					end)
				end
			end },
		-- The second garbage cut (/perf, 2026-12-04, recording 00:47): each
		-- fixed maker with its old code (ns.perfOld) and its new in this run,
		-- KB a call; then the counts the leads still open go by
		-- (ns.garbageCount: range spell reads, full rule facts workings out,
		-- Cooldown Manager info and spell cooldown asks), 15 s hands off and
		-- 25 s in a fight. (The fight's ticks in kept tables, fix 1: offline
		-- only, Tools/offline/combatshownhold.lua.)
		{ key = "garbage2", title = "garbage cut 2: fixed makers old and new, and the open leads' counts in a fight",
			seconds = 90,
			say = "Out of a fight, hands off while it benches (about 30 s). Then start a fight when asked (a training "
				.. "dummy, or any mob) and hands off: auto attack keeps it going about 25 s.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: start it out of one (it asks for the fight)") end
				local results = {}
				local function OldNew(name, label, flag, fn, opts)
					opts = opts or {}
					local before = opts.before
					local old = Bench(r, "garbage2-" .. name .. "-old", label .. ", old", fn, { calls = opts.calls,
						before = function(i)
							ns.perfOld = { [flag] = true }
							if before then before(i) end
						end })
					ns.perfOld = nil
					local new = Bench(r, "garbage2-" .. name, label, fn, { calls = opts.calls, before = before })
					ns.perfOld = nil
					if old and new then
						results[#results + 1] = { name = name, old = old, new = new }
						r:Log(("  %s: %.3f -> %.3f KB a call, %.3f -> %.3f ms a call"):format(name, old.kbCall,
							new.kbCall, old.avg, new.avg))
					end
				end
				-- (2) A whole frames list round: the Issue Reporter looked for only
				-- where it can load (old: UIParent's children walked each round).
				if ns.BuildManagedListStep then
					r:Log(("Issue Reporter possible here: %s"):format(tostring(ns.IssueReporterPossible())))
					local function Round()
						local guard = 0
						repeat guard = guard + 1 until ns.BuildManagedListStep() or guard > 200
					end
					OldNew("listround", "a whole frames list round (BuildManagedListStep to its end)", "issueReporter",
						Round, { calls = 20 })
				end
				-- (3) A quest areas look: the map's corners kept (old: the game
				-- asked for each spot's world place, a new vector each).
				local look = ns.questLook
				if look and look.Look and ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly() then
					local okQuests, quests = pcall(C_QuestLog.GetQuestsOnMap, C_Map.GetBestMapForUnit("player") or 0)
					r:Log(("quests on this map: %d"):format(okQuests and type(quests) == "table" and #quests or -1))
					OldNew("questlook", "a quest areas look (QuestsOnMinimap)", "questCorners", function() look.Look() end)
					r:Verdict(look.corners ~= nil, "the map's corners kept here (readable)")
				else
					r:Log("quest areas look: not on this client (the cursor sweep answers here)")
				end
				-- (4) A full rule facts working out: the axes' sets swapped (old:
				-- new ones; the closures are made once either way).
				if ns.RefreshRuleFacts then
					OldNew("rulefacts", "a full rule facts working out (ns.RefreshRuleFacts)", "axisSets",
						function() ns.RefreshRuleFacts() end)
				end
				-- (5) The cooldown place groups read (each mended: Anywhere's table
				-- kept now).
				if ns.CooldownPlaceGroups then
					Bench(r, "garbage2-placegroups", "the cooldown place groups read (ns.CooldownPlaceGroups)",
						function() ns.CooldownPlaceGroups() end)
				end
				-- (6) Cut 3: the plate marks walk's plates from the kept units, one
				-- kept list (old: the game's new list each check).
				local markCheck = ns.plateMarkCheck
				if markCheck and markCheck.PlatesUp and C_NamePlate and C_NamePlate.GetNamePlates then
					local game, kept = {}, {}
					-- (Each plate named: its unit, which list has it, and whether the
					-- game gives it back for its unit. Run q12d6 failed with 1 plate
					-- each side and nothing said.)
					-- (Forever's plates have no namePlateUnitToken, only UnitFrame.unit:
					-- run qe687. The walk reads either, so this does too.)
					local function Unit(plate)
						return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
					end
					local function Name(plate)
						local token = Unit(plate)
						local back = type(token) == "string" and C_NamePlate.GetNamePlateForUnit(token)
						return ("%s%s"):format(tostring(token), back == plate and "" or " (not its unit's plate)")
					end
					for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
						if Unit(plate) then game[plate] = true end -- (a plate with a unit)
					end
					local same, ours, said = true, 0, {}
					for _, plate in ipairs(markCheck.PlatesUp()) do
						ours = ours + 1
						kept[plate] = true
						if not game[plate] then same = false said[#said + 1] = "kept only: " .. Name(plate) end
					end
					for plate in pairs(game) do
						if not kept[plate] then same = false said[#said + 1] = "game only: " .. Name(plate) end
					end
					local units = {}
					for unit in pairs(markCheck.units) do units[#units + 1] = unit end
					r:Verdict(same, ("plate marks walk: the kept units' plates are the game's list (%d plates, counted %d; "
						.. "units kept %s)%s"):format(ours, markCheck.up, table.concat(units, ","),
						#said > 0 and (": " .. table.concat(said, "; ")) or ""))
					OldNew("markplates", "the plate marks walk's plates (ns.plateMarkCheck.PlatesUp)", "markList",
						function() markCheck.PlatesUp() end)
				end
				for _, row in ipairs(results) do
					r:Verdict(row.new.kbCall <= row.old.kbCall + 0.01, ("%s: %.3f -> %.3f KB a call"):format(row.name,
						row.old.kbCall, row.new.kbCall))
				end
				-- Cut 3, checked against the old code where it matters (in a fight
				-- too): each Cooldown Manager icon's spell from its own info is the
				-- one the Cooldown Manager says; a spell the game says will be secret
				-- is (a plain answer never skipped).
				local function CdmIcons()
					local icons = {}
					for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
						"BuffBarCooldownViewer" }) do
						local viewer = _G[name]
						if viewer and viewer.GetChildren then
							for _, child in ipairs({ viewer:GetChildren() }) do
								if child.GetCooldownInfo then icons[#icons + 1] = child end
							end
						end
					end
					return icons
				end
				local function IconSpellsAgree(where)
					if not ns.CooldownIconSpellOf then return end
					local icons, differ, asked = CdmIcons(), {}, 0
					for _, icon in ipairs(icons) do
						local new = ns.CooldownIconSpellOf(icon)
						ns.perfOld = { itemInfo = true }
						local old = ns.CooldownIconSpellOf(icon)
						ns.perfOld = nil
						asked = asked + 1
						if new ~= old and old ~= nil then differ[#differ + 1] = ("%s/%s"):format(tostring(new), tostring(old)) end
					end
					r:Verdict(#differ == 0, ("%s: %d Cooldown Manager icons' spells as the Cooldown Manager says%s"):format(
						where, asked, #differ > 0 and (" (differ, new/old: " .. table.concat(differ, " ") .. ")") or ""))
				end
				local function SecretAgrees(where)
					local Should = C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret
					local kept = ns.cooldownKept
					if not (Should and kept and C_Spell and C_Spell.GetSpellCooldown) then
						return r:Log(("%s: no ShouldSpellCooldownBeSecret here (asked as before)"):format(where))
					end
					local agree, lost, extra, n = 0, {}, {}, 0
					for id in pairs(kept.at) do
						n = n + 1
						local okS, says = pcall(Should, id)
						local okC, info = pcall(C_Spell.GetSpellCooldown, id)
						if okS and okC and type(info) == "table" and not issecretvalue(says) then
							local secret = issecretvalue(info.startTime) or issecretvalue(info.duration)
							if says == true and not secret then lost[#lost + 1] = id
							elseif says ~= true and secret then extra[#extra + 1] = id
							else agree = agree + 1 end
						end
					end
					r:Verdict(#lost == 0, ("%s: of %d kept spells, %d as the game said; skipped though plain: %s; asked "
						.. "though secret (as before): %s"):format(where, n, agree, #lost > 0 and table.concat(lost, ",") or "none",
						#extra > 0 and table.concat(extra, ",") or "none"))
				end
				IconSpellsAgree("out of a fight")
				SecretAgrees("out of a fight")
				-- The open leads' counts: as it plays, hands off, then in a fight.
				local count = ns.garbageCount
				local function Counts(seconds)
					local was = {}
					for key, value in pairs(count) do was[key] = value end
					local t0 = GetTime()
					r:Sleep(seconds)
					local span = math.max(0.01, GetTime() - t0)
					local out = {}
					for key, value in pairs(count) do out[key] = (value - (was[key] or 0)) / span end
					return out
				end
				local function Say(where, rate)
					local perRead = rate.rangeReads > 0 and rate.rangeSpells / rate.rangeReads or 0
					r:Log(("ANSWER %s, a second: range spell reads %.2f (%.1f spells a read: ~%.1f KB a second of the game's "
						.. "spell tables at ~0.38 KB each), full rule facts %.2f, Cooldown Manager info asks %.2f (in a "
						.. "fight %.2f), spell cooldown asks %.2f (secret %.2f, not asked as secret %.2f)"):format(where,
						rate.rangeReads, perRead, rate.rangeSpells * 0.38, rate.factsFull, rate.cdmInfo, rate.cdmInfoFight,
						rate.spellCooldown, rate.spellCooldownSecret, rate.spellCooldownSkipped or 0))
				end
				Say("hands off out of a fight", Counts(15))
				r:Prompt("Your turn. Start a fight (a training dummy, or any mob), then hands off: auto attack keeps it going.")
				if not Within(r, 300, InCombatLockdown) then return r:Skip("no fight started in 5 minutes") end
				-- (Checked as the fight starts too: in q12d6 it ended inside the window.)
				r:Sleep(2)
				if InCombatLockdown() then
					IconSpellsAgree("as the fight starts")
					SecretAgrees("as the fight starts")
				end
				r:Prompt("Hands off: the fight counted about 25 s.", nil, 28, nil, true)
				local fight = Counts(25)
				if not InCombatLockdown() then r:Log("(the fight ended inside the window: its counts run short)") end
				Say("in a fight", fight)
				if InCombatLockdown() then
					IconSpellsAgree("in a fight")
					SecretAgrees("in a fight")
				end
				local client, build = Client()
				Save({ step = "garbage2", label = "garbage cut 2 and the open leads' counts", at = time(), client = client,
					build = build, fight = fight })
			end },
		-- Turning the camera standing still (the user, 2026-12-02: turning in
		-- Stormwind "really laggy", "a lot more jittery now" since the day's
		-- performance changes). Short bursts, the test turning (no long turning:
		-- a few seconds each, way and back). Each burst measured with our
		-- profiler off, then the same with the day's changes turned back
		-- (ns.perfOld: the plate keeper, the marks check, the tooltip hold, the
		-- pace's slower questions, Shoulder Cam's resting), with Shoulder Cam
		-- off, and once profiled for its rows.
		{ key = "turn", title = "turning the camera: frame times, and with each of the day's changes turned back",
			seconds = 75, say = "The test sets every kind of nameplate on (yours back after) and turns the camera by itself "
				.. "in short bursts (about 40 s in all). Hands off.",
			handsOff = true,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: turning is measured out of one") end
				-- (The login's deep profile, started for this run: its end waited for, then logged.)
				local login = loadLine.loginProfile
				if login then
					local waited = 0
					while login.summary == nil and waited < 15 do
						r:Sleep(0.5)
						waited = waited + 0.5
					end
					r:Log(("the login, deep-profiled for run %s: from %.1f s after load to %s"):format(login.id,
						login.startedAt, login.stopAt and ("%.1f s"):format(login.stopAt) or "the loading screen never went"))
					if login.summary then
						LogProfile(r, "the login, deep-profiled", login.summary)
					else
						r:Log("the login's profile: none saved")
					end
					loadLine.loginProfile = nil
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local SPEED, SETTLE, MEASURE = 0.75, 0.8, 2.5
				local shoulderOn = ns.db and ns.db.shoulderCam and true or false
				r:Log(("Shoulder Cam %s (Frames follow you %s), Range Vision %s (target %s), plates up %d, fps %.0f, "
					.. "Tooltips page %s"):format(tostring(shoulderOn), tostring(ns.db and ns.db.shoulderCamFrames),
					tostring(ns.RangeHintOn and ns.RangeHintOn()), tostring(UnitExists("target")),
					C_NamePlate and #C_NamePlate.GetNamePlates() or 0, GetFramerate(),
					tostring(ns.TooltipsHandled and ns.TooltipsHandled())))
				-- (What decides how many plates are up, by character: run 7c0d2c09 (druid 31) had 40, qdffd and
				-- qbab2 (mage 6, "a big crowd", the user) 5; qcc8b 40 vs qc4cd, q85ff 8 and q9e16 2 the same day.
				-- The game keeps plate settings per account and per character, so the step sets its own: the
				-- kit's crowd setup (every kind on, the farthest max distance), logged before and after each
				-- window, the player's own back after. Runs compare only with the same setup.)
				-- (Friendly players' plates, the rule of 2026-12-03, before the setup: written for the account
				-- only by an open-world Friends / Group members tick; else held only where a row shows them.)
				local fp = ns.plates and ns.plates.FRIEND_PLAYER_CVARS
				r:Log(("friendly player plates before the setup: %s, rows write them for the account %s, held here %s "
					.. "(rows want them here %s), ours on this character %s, yours %s"):format(
					tostring(GetCVar("nameplateShowFriendlyPlayers")),
					tostring(ns.plates and ns.plates.FriendPlayersOpenWorld and ns.plates.FriendPlayersOpenWorld()),
					tostring(fp and fp.active), tostring(ns.plates and ns.plates.FriendPlayersHere
						and ns.plates.FriendPlayersHere(ns.lastCinematic)),
					tostring(((ns.chardb or ns.db).cvarsOurs or {}).nameplateShowFriendlyPlayers),
					tostring((ns.db.cvarsBefore or {}).nameplateShowFriendlyPlayers)))
				local held = r:PlateSetup("crowd")
				if not held then return r:Skip("the crowd plate setup didn't take (logged above)") end
				turn.setup = "crowd"
				local way = "left"
				local results = {}
				local function Window(label, old, opts)
					opts = opts or {}
					if InCombatLockdown() then return nil end
					ns.perfOld = old
					if opts.before then opts.before() end
					held = r:PlateLine("before " .. label) and held
					if not opts.still then
						TurnCamera(way, SPEED)
						way = way == "left" and "right" or "left"
					end
					r:Sleep(opts.settle or SETTLE)
					local before = ns.lastProfile
					if opts.profiled then ns.StartProfile(MEASURE + 5, true, false) end
					TurnStart()
					r:Sleep(MEASURE)
					local f = TurnStop(r, label)
					local summary = opts.profiled and StopQuiet(before)
					TurnCamera(nil)
					ns.perfOld = nil
					if opts.after then opts.after() end
					held = r:PlateLine("after " .. label) and held
					if f then f.setup = "crowd" results[#results + 1] = f end
					r:Sleep(0.6) -- (the turn's ease out)
					return f, summary
				end
				local ALL = { plateKeeper = true, markCheck = true, tooltip = true, pace = true, shoulder = true }
				local base = Window("still (control)", nil, { still = true })
				-- (The first turning window cost more than the others in every run, cause not known: q85ff 7.1
				-- ms a frame with 8 MB/s garbage, q9e16 2.09 vs 0.6-1.2. Profiled on its own, before "as is",
				-- which so compares with its repeat. Runs before 2026-12-03 had "as is" first.)
				local _, firstSummary = Window("turning, first window (profiled: why the first costs more)", nil,
					{ profiled = true })
				LogProfile(r, "turning, first window, profiled", firstSummary)
				local turning = Window("turning, as is", nil)
				local allBack = Window("turning, the day's changes turned back", ALL)
				local again = Window("turning, as is (again)", nil)
				Window("turning, plate keeper as before (every plate every frame, no hooks)", { plateKeeper = true })
				Window("turning, Shoulder Cam never resting (as before)", { shoulder = true })
				Window("turning, marks check, tooltip hold, pace questions as before",
					{ markCheck = true, tooltip = true, pace = true })
				if shoulderOn then
					Window("turning, Shoulder Cam off", nil, { settle = 1.6, before = function()
						r:Set("shoulderCam", false)
						ns.ApplyShoulderCam()
					end, after = function()
						ns.db.shoulderCam = true
						ns.ApplyShoulderCam()
					end })
				end
				-- (Profiled: its rows, what kept the pace busy, the keepers' counts.)
				local _, summary = Window("turning, profiled (its own cost in: not compared)", nil, { profiled = true })
				LogProfile(r, "turning, profiled", summary)
				if not (base and turning and allBack and again) then return r:Skip("a fight cut the windows short") end
				-- (The answer: today's code against the day's changes turned back, both
				-- "as is" windows against it so drift shows.)
				r:Log(("ANSWER: turning, frame p95 %.1f / %.1f ms as is vs %.1f turned back (still %.1f); us %.3f / %.3f ms a "
					.. "frame vs %.3f, our worst %.2f / %.2f vs %.2f"):format(turning.p95, again.p95, allBack.p95, base.p95,
					turning.ours, again.ours, allBack.ours, turning.oursWorst, again.oursWorst, allBack.oursWorst))
				LogLoadLine(r)
				LoadVerdict(r)
				local client, build = Client()
				local _, class = UnitClass("player")
				Save({ step = "turn", label = "turning the camera", at = time(), client = client, build = build,
					windows = results, plates = C_NamePlate and #C_NamePlate.GetNamePlates() or 0,
					plateSetup = "crowd", plateSettings = ns.TestKit.PlateSettings(), character = UnitName("player"),
					class = class, zone = GetSubZoneText() })
				r:Verdict(#results >= 4, ("turning measured in %d windows"):format(#results))
				r:Verdict(held, "plate setup crowd held the whole run (logged before and after each window)")
				r:PlateSetupEnd()
				turn.setup = nil
			end },
		-- Range Vision's cost, look by look (the user, 2026-12-02: before, its
		-- looks' loop was 0.053 ms and 110.7 KB a second standing still, run
		-- q800f). Each look's draw alone on a Range Look Style preview stage
		-- (the same draw code as the screen's, no target needed; it reads every
		-- setting afresh, as with a settings window open: the most it costs),
		-- the screen's looks through the Test's walk in, Range Hint's layout,
		-- motion, state copy and range ask; then 10 s standing still with an
		-- enemy targeted: what ran (per frame, the slow watch, the game's range
		-- events, the once-a-second ask and what it caught).
		-- (The user, 2026-12-02, run q55ba: "i didnt know i needed to target an
		-- enemy, the test did not say that". It says so on screen at the step,
		-- in its title and its own box, not only in the queue's note.)
		{ key = "rangesplit", title = "Range Vision: each look's draw, and what runs standing still (needs an enemy targeted)",
			seconds = 45,
			run = function(r)
				local RH, RL = ns.RangeHint, ns.RangeLooks
				if not (RH and RL and ns.RangeLookPreview) then return r:Skip("Range Vision not loaded (Visions left out)") end
				r:Set("handleRangeHint", true) r:Set("outsideCineRange", true)
				ns.RangeHintRefresh()
				local s = RH.State()
				r:Log(("Range Vision on: the game's range event %s, target %s, why %s, range checks on %d"):format(
					tostring(s.eventMode), tostring(UnitExists("target")), tostring(s.why), s.checksOn or -1))
				-- (1) Each look's draw alone, on a hidden stage. Moments: mid-fade a step
				-- in (1.65 s), just in range for the one-shots (4.3 s), the click line's streak.
				local holder = CreateFrame("Frame", nil, UIParent)
				holder:SetSize(480, 170)
				holder:SetPoint("CENTER")
				holder:SetAlpha(0)
				local stage = ns.RangeLookPreview(holder, 480, "rangeLookTrail")
				stage:SetPoint("TOPLEFT", holder, "TOPLEFT")
				stage:SetScript("OnUpdate", nil) -- (stepped here only)
				-- (2026-12-05: the vignette in place of the warm edge, focus pull, top
				-- edge and edge flash; the ripple pulses out of range too.)
				local LOOKS = {
					{ "rangeLookTrail", 1.65 }, { "rangeLookRippleYou", 1.65 }, { "rangeLookRippleYou", 4.3, "-in" },
					{ "rangeLookBrackets", 1.65 }, { "rangeLookVignette", 1.65 }, { "rangeLookLetterbox", 1.65 },
					{ "rangeLookClickLine", 0.45 },
				}
				for _, each in ipairs(LOOKS) do
					local look, at = each[1], each[2]
					stage:SetLook(look)
					Bench(r, "range-" .. look .. (each[3] or ""), look .. "'s draw alone (a preview's frame)", function() stage.Step(0.01) end,
						{ before = function() stage:Seek(at) end })
				end
				stage:Hide()
				holder:Hide()
				-- (2) The screen's looks, one frame each, through the Test's walk in.
				RL.Test(true)
				Bench(r, "range-live", "the screen's looks, one frame (the Test's walk in, your looks on)", function()
					RL.Draw(0.01)
				end)
				RL.Test(false)
				-- (3) Range Hint's pieces.
				Bench(r, "range-redraw", "Range Hint's layout (RangeHintDraw)", function() RH.Redraw() end)
				Bench(r, "range-motion", "Range Hint's motion, one frame", function() RH.Motion(0.01) end)
				Bench(r, "range-state", "RangeHint.State() (the copy the looks read each frame before)", function()
					RH.State()
				end)
				Bench(r, "range-evaluate", "Range Hint's ask (Evaluate: your spell's range)", function() RH.Evaluate() end)
				ns.RangeHintRefresh()
				-- (4) Standing still with an enemy targeted: what runs.
				local function Enemy() return UnitExists("target") and UnitCanAttack("player", "target") end
				if not Enemy() then
					r:Prompt("Target an enemy now (any, near or far), then stand still", "The test waits 20 s for it.", 20)
					if not Within(r, 20, Enemy) then
						return r:Skip("no enemy targeted in 20 s: the standing-still part not measured")
					end
				end
				r:Prompt("Hands off: stand still 12 s, keep the enemy targeted", nil, 12, nil, true)
				r:Sleep(2) -- (the target's fades done)
				local st, before = RH.stats, {}
				for k, v in pairs(st) do before[k] = v end
				local drawn0, t0 = RL.State().drawn or 0, GetTime()
				local perFrameSeen, looksSeen = 0, 0
				for _ = 1, 50 do
					r:Sleep(0.2)
					if RH.State().perFrame then perFrameSeen = perFrameSeen + 1 end
					if RL.State().watching then looksSeen = looksSeen + 1 end
				end
				local secs = GetTime() - t0
				local function Per(k) return ((st[k] or 0) - (before[k] or 0)) / secs end
				local looksDrawn = ((RL.State().drawn or 0) - drawn0) / secs
				s = RH.State()
				r:Log(("standing still %.1f s, %s (%s): a second, Range Hint's checks %.1f, the game's range events %.1f, "
					.. "the target's own events %.1f, slow watch ticks %.1f, mark motion frames %.1f, looks drawn %.1f; the "
					.. "once-a-second ask caught %d change(s) the events missed; per-frame seen in %d of 50 looks, the "
					.. "looks' loop in %d of 50; range checks on %d"):format(secs, tostring(UnitName("target")),
					tostring(s.why), Per("checks"), Per("events"), Per("unitEvents"), Per("ticks"), Per("frames"),
					looksDrawn, (st.caught or 0) - (before.caught or 0), perFrameSeen, looksSeen, s.checksOn or -1))
				r:Verdict(s.eventMode and perFrameSeen <= 2 and looksSeen <= 10,
					("standing still: nothing each frame (Range Hint's motion seen %d of 50, the looks %d of 50)"):format(
					perFrameSeen, looksSeen))
			end },
		-- The /perf fixes of 2026-12-03, each against its old code (ns.perfOld),
		-- standing still in CineMode, hands off: 1 the tick's second half's own
		-- pace (walking stood in for by ns.playerMoving: the tick at full pace),
		-- its runs and ms a second; 2 the quest tracker fading on in the steps
		-- (sent down and up by the frames' key hook), whole passes vs steps; 3a
		-- the plate keeper's sweep, ms a call; 3b the marks When check, ms a
		-- call; 4 the ready icons' pass between passes, ms a call.
		{ key = "tickpace", title = "the 12-03 fixes: tick's second half, tracker steps, plate keeper, marks check, "
			.. "ready icons, each against its old code", seconds = 40, handsOff = true,
			say = "Stand still in CineMode; the test does the rest (about 30 s). Hands off.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local REST = { "UpdateTint", "UpdateLetterbox", "UpdateCVars", "UpdateReadyOnly", "WarmCombatShown",
					"UpdateMusic", "UpdatePlates", "UpdateTooltip", "UpdateTaxi" }
				-- 1: the second half's runs and its time, 3 s each way, the tick held busy.
				local function RestWindow(old)
					local kept, ms, runs = {}, 0, 0
					for _, name in ipairs(REST) do
						local fn = ns[name]
						kept[name] = fn
						if fn then
							ns[name] = function(...)
								local t0 = debugprofilestop()
								local a, b, c = fn(...)
								ms = ms + debugprofilestop() - t0
								return a, b, c
							end
						end
					end
					local due = ns.idleTick.RestDue
					ns.idleTick.RestDue = function(...)
						local go, e, platesElapsed, platesOnly = due(...)
						if go then runs = runs + 1 end
						return go, e, platesElapsed, platesOnly
					end
					ns.perfOld = old
					-- (ns.IsAutoRunning clears a stood-in walk within a frame: stubbed, as walkpace's.)
					local moving, autoRunning = ns.playerMoving, ns.IsAutoRunning
					ns.IsAutoRunning = function() return false end
					ns.playerMoving = true
					r:Sleep(3)
					ns.IsAutoRunning, ns.playerMoving = autoRunning, moving
					ns.perfOld = nil
					ns.idleTick.RestDue = due
					for name, fn in pairs(kept) do ns[name] = fn end
					return runs / 3, ms / 3
				end
				if ns.idleTick and ns.idleTick.RestDue then
					local oldRuns, oldMs = RestWindow({ rest = true })
					local newRuns, newMs = RestWindow(nil)
					r:Log(("ANSWER 1 tick's second half, the tick busy (walking stood in), nothing of its own moving: "
						.. "%.1f runs and %.3f ms a second (old %.1f runs, %.3f ms): %.3f ms a frame saved at %.0f fps"):format(
						newRuns, newMs, oldRuns, oldMs, (oldMs - newMs) / math.max(1, GetFramerate()), GetFramerate()))
					-- (The tick not running (offline, no frames): nothing to judge.)
					if oldRuns > 0 then
						r:Verdict(newRuns <= 12 and oldRuns >= 20, ("the second half paced: %.1f runs a second (old %.1f)")
							:format(newRuns, oldRuns))
					end
				else
					r:Log("1: idleTick.RestDue missing: skipped")
				end
				-- 2: the quest tracker down and up, whole passes against steps.
				local entry = TrackerEntry()
				if entry and ns.FrameForcedTarget and ns.UpdateFadingFrames then
					local function TrackerWindow(old)
						local forcedTarget, forceOn = ns.FrameForcedTarget, ns.frameForceOn
						local whole, steps, updateFrames, fading = 0, 0, ns.UpdateFrames, ns.UpdateFadingFrames
						ns.UpdateFrames = function(...) whole = whole + 1 return updateFrames(...) end
						ns.UpdateFadingFrames = function(...) steps = steps + 1 return fading(...) end
						ns.perfOld = old
						local goal
						ns.FrameForcedTarget = function(e, target)
							if goal and e == entry then return goal end
							return forcedTarget(e, target)
						end
						for _, g in ipairs({ 0, 1 }) do
							goal, ns.frameForceOn, ns.framesWake = g, true, "perf test"
							r:Sleep(2.5)
						end
						goal = nil
						ns.FrameForcedTarget, ns.frameForceOn, ns.framesWake = forcedTarget, forceOn, "perf test"
						ns.UpdateFrames, ns.UpdateFadingFrames, ns.perfOld = updateFrames, fading, nil
						r:Sleep(1)
						return whole, steps
					end
					local oldWhole, oldSteps = TrackerWindow({ cheap = true })
					local newWhole, newSteps = TrackerWindow(nil)
					r:Log(("ANSWER 2 the quest tracker down and up (5 s): %d whole passes, %d steps (old %d whole, %d steps)")
						:format(newWhole, newSteps, oldWhole, oldSteps))
					if oldWhole > 0 then
						r:Verdict(newWhole < oldWhole, ("tracker fades in the steps: %d whole passes (old %d)"):format(newWhole,
							oldWhole))
					end
				else
					r:Log("2: no quest tracker managed here: skipped")
				end
				-- 3a: the plate keeper's sweep.
				local kept = ns.platePartsKept
				if kept and kept.LetGoOrphans then
					local held = 0
					for _ in pairs(kept.held) do held = held + 1 end
					local note = ("plates %d, parts held %d"):format(C_NamePlate and #C_NamePlate.GetNamePlates() or 0, held)
					local old = Bench(r, "keeperold", "plate keeper sweep, old (the whole walk every sweep)",
						function() kept.LetGoOrphans(GetTime()) end, { note = note,
							before = function() ns.perfOld = { keeper = true } end })
					ns.perfOld = nil
					-- (The old calls just did the whole walk: the next is 10 s off, these are the cheap sweep.)
					local new = Bench(r, "keepernew", "plate keeper sweep, by unit frame", function()
						kept.LetGoOrphans(GetTime()) end, { note = note })
					if old and new then
						r:Log(("ANSWER 3a plate keeper sweep (%s): %.3f ms a call (old %.3f), 2 a second"):format(note,
							new.avg, old.avg))
					end
				end
				-- 3b: the marks When check.
				local mark = ns.plateMarkCheck
				if mark and mark.WhenTick then
					local Whole = mark.WhenTickAll or mark.WhenTick -- (its walk's steps too)
					local old = Bench(r, "marksold", "marks When check, old (every plate)", function() Whole() end,
						{ before = function() ns.perfOld = { markAggro = true } end })
					ns.perfOld = nil
					local new = Bench(r, "marksnew", "marks When check, plates that can't attack you left",
						function() Whole() end)
					if old and new then
						r:Log(("ANSWER 3b marks When check: %.3f ms a call (old %.3f), 2 a second"):format(new.avg, old.avg))
					end
				end
				-- 4: the ready icons between passes.
				if ns.UpdateReadyOnly then
					local old = Bench(r, "readyold", "ready icons, old (the loops every call)",
						function() ns.UpdateReadyOnly(1 / 60) end, { before = function() ns.perfOld = { ready = true } end })
					ns.perfOld = nil
					local new = Bench(r, "readynew", "ready icons, the loops only while one moves",
						function() ns.UpdateReadyOnly(1 / 60) end)
					if old and new then
						r:Log(("ANSWER 4 ready icons: %.3f ms and %.2f KB a call (old %.3f, %.2f KB); placed %d times"):format(
							new.avg, new.kbCall, old.avg, old.kbCall, ns.readyPace.centered or 0))
					end
				end
			end },
		-- The nameplate fixes of 2026-12-03 (ledger 35a-d), each against its old
		-- code (ns.perfOld), standing still in CineMode in a city: a the
		-- target/mouseover fade's tick, every plate vs the fading ones; b the
		-- Enemies in yd look, friends' kinds asked vs skipped; c the marks When
		-- check's worst frame, every plate in one vs 8 a frame; d the calm
		-- plates roll, every 0.5 s vs 2 s.
		{ key = "platefix", title = "the 12-03 nameplate fixes: fade tick, Enemies in yd, marks walk, calm roll, "
			.. "each against its old code", seconds = 40, handsOff = true,
			say = "Stand still in CineMode in a city with many nameplates; the test does the rest (about 30 s). Hands off.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local p = ns.plates
				-- (Run q4501 had 0 plates up in Stormwind: the character's plate
				-- settings. Friendly NPC and all plates turned on for the step,
				-- put back at its end; Forever has no nameplateShowFriends. Run
				-- q652f: those three already on, 3 plates up: players' plates too.)
				local PLATE_CVARS = { "nameplateShowAll", "nameplateShowFriendlyNPCs", "nameplateShowEnemies",
					"nameplateShowFriendlyPlayers", "nameplateShowEnemyPlayers" }
				local cvarsWere, cvarLine = {}, {}
				for _, name in ipairs(PLATE_CVARS) do
					cvarsWere[name] = GetCVar(name)
					cvarLine[#cvarLine + 1] = ("%s %s"):format(name, tostring(cvarsWere[name]))
				end
				r:Log("plate settings before: " .. table.concat(cvarLine, ", "))
				local function Plates() return C_NamePlate and #C_NamePlate.GetNamePlates() or 0 end
				if Plates() < 10 then
					-- (Run qe9fb's screenshot: a Stormwind crowd, no plates. In CineMode
					-- Cinematic holds friendly player plates off unless the Friends row is
					-- ticked for the open world (a76686ae): the row ticked Always for the
					-- run (the kit puts it back), the game's settings on too.)
					r:Set("plateAlwaysFriends", true)
					for _, name in ipairs(PLATE_CVARS) do
						if cvarsWere[name] ~= nil then pcall(SetCVar, name, "1") end
					end
					Within(r, 6, function() return Plates() >= 10 end)
					local after = {}
					for _, name in ipairs(PLATE_CVARS) do after[#after + 1] = ("%s %s"):format(name, tostring(GetCVar(name))) end
					r:Log("plate settings after: " .. table.concat(after, ", "))
				end
				local function PutBack()
					for name, was in pairs(cvarsWere) do
						if GetCVar(name) ~= was then pcall(SetCVar, name, was) end
					end
				end
				local note = ("plates %d"):format(Plates())
				r:Log(("platefix: %s, slow checks %s, target %s"):format(note, tostring(ns.SlowChecks and ns.SlowChecks()),
					tostring(UnitName("target"))))
				if Plates() < 5 then
					PutBack()
					return r:Skip(("only %d plates up with them turned on: a busier spot"):format(Plates()))
				end
				-- a: one fade tick's plate work, old (every plate) and new (the fading ones).
				if p and p.MarkFading and p.RefreshFading and ns.RefreshAllPlates then
					local old = Bench(r, "fadeold", "fade tick, old (every plate)", function() ns.RefreshAllPlates() end,
						{ note = note })
					local fading = 0
					local new = Bench(r, "fadenew", "fade tick, the fading plates only", function()
						p.MarkFading()
						p.RefreshFading()
						for _ in pairs(p.fading) do fading = fading + 1 end
						wipe(p.fading)
					end, { note = note })
					if old and new then
						r:Log(("ANSWER a fade tick (%s): %.3f ms a tick (old %.3f), %.1f plates fading a tick"):format(note,
							new.avg, old.avg, fading / new.calls))
					end
				end
				-- b: one Enemies in yd look (its row off: it returns at once; near plates 0 says so).
				if p and p.NearUpdate then
					local function Look() p.NearUpdate(nil, 0.01) end
					local old = Bench(r, "nearold", "Enemies in yd look, old (every plate's kind)", Look,
						{ note = note, before = function() p.nearAt = 0 ns.perfOld = { nearAll = true } end })
					ns.perfOld = nil
					local new = Bench(r, "nearnew", "Enemies in yd look, friends skipped", Look,
						{ note = note, before = function() p.nearAt = 0 end })
					if old and new then
						local near = 0
						for _ in pairs(p.nearPlates or {}) do near = near + 1 end
						r:Log(("ANSWER b Enemies in yd look (%s): %.3f ms a look (old %.3f); near plates %d"):format(note,
							new.avg, old.avg, near))
					end
				end
				-- c: the marks When check's first frame (old: the whole walk in it).
				local mark = ns.plateMarkCheck
				if mark and mark.WhenTick and mark.WalkStep then
					local old = Bench(r, "walkold", "marks When check's frame, old (every plate in one)",
						function() mark.WhenTick() end, { note = note, before = function() ns.perfOld = { markWalk = true } end })
					ns.perfOld = nil
					local new = Bench(r, "walknew", "marks When check's frame, 8 plates", function() mark.WhenTick() end,
						{ note = note })
					r:Sleep(0.5)
					if old and new then
						r:Log(("ANSWER c marks When check's frame (%s): %.3f ms avg, %.3f p95 (old %.3f avg, %.3f p95); "
							.. "walk started %s"):format(note, new.avg, new.p95, old.avg, old.p95, tostring(mark.walkAt ~= nil)))
					end
				end
				-- d: the calm plates roll, 6 s each way.
				if p and p.StartRoll and p.FilteredWait then
					local function Rolls(old)
						local start, rolls = p.StartRoll, 0
						p.StartRoll = function(...) rolls = rolls + 1 return start(...) end
						ns.perfOld = old
						r:Sleep(6)
						ns.perfOld, p.StartRoll = nil, start
						return rolls / 6
					end
					local oldRolls = Rolls({ plateRefreshEvery = true })
					local newRolls = Rolls(nil)
					r:Log(("ANSWER d calm plates roll (%s): %.2f a second (old %.2f), wait %.1f s"):format(note, newRolls,
						oldRolls, p.FilteredWait()))
					if oldRolls > 0.8 and ns.SlowChecks and ns.SlowChecks() then
						r:Verdict(newRolls < oldRolls, ("calm plates roll slowed: %.2f a second (old %.2f)"):format(newRolls,
							oldRolls))
					end
				end
				PutBack()
				r:Log("plate settings put back")
			end },
		-- What the game's frame costs with Cinematic out of it, against as is:
		-- run qfb78 (2026-12-02) put us at 1.5-2.5 ms of a 36-44 ms frame in
		-- Stormwind, the day's changes turned back no better, yet the frame
		-- rate standing still there went 38 -> 27 -> 28 fps over the day. Work
		-- the game does for our calls (layout after SetPoint, drawing) isn't in
		-- our ms: only a frame with us paused shows it. Mostly standing still
		-- (no turning needed for the frame rate), two short turning pairs.
		{ key = "floor", title = "the frame with Cinematic paused, plate layout off, Range Vision off, CineMode off",
			seconds = 75, say = "Standing still, then two short camera turns by the test. Hands off.", handsOff = true,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local MEASURE, results = 3, {}
				local paused = false
				local function Pause(on)
					if on == paused or not ns.Suspend then return end
					ns.suspendQuiet = true
					if on then ns.Suspend("perf test: the frame without us") else ns.Resume() end
					ns.suspendQuiet = nil
					paused, turn.paused = on, on
					-- (Resumed: CineMode back on the next tick, then its fade done before measuring.)
					if not on then
						Within(r, 4, function() return ns.lastCinematic end)
						r:Sleep(2)
					end
				end
				local function Window(label, opts)
					opts = opts or {}
					if InCombatLockdown() then return nil end
					if opts.before then opts.before() end
					if opts.turn then TurnCamera(opts.turn, 0.75) end
					r:Sleep(opts.settle or 2)
					TurnStart()
					r:Sleep(opts.turn and 2.5 or MEASURE)
					local f = TurnStop(r, label)
					TurnCamera(nil)
					if opts.after then opts.after() end
					if f then results[#results + 1] = f end
					r:Sleep(opts.turn and 0.6 or 0)
					return f
				end
				-- (Measured where you stand, no plate count asked for: run q5c28 waited for 20 plates with
				-- "def more than 20 people" around (the user) and 5 plates up; players have plates only with
				-- the friendly plate settings on, which Cinematic itself sets. Logged, so runs compare.)
				local cvars = {}
				for _, name in ipairs({ "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
					"nameplateShowEnemies", "nameplateShowAll", "nameplateMaxDistance" }) do
					cvars[#cvars + 1] = ("%s %s"):format(name, tostring(GetCVar(name)))
				end
				r:Log("plate settings now: " .. table.concat(cvars, ", "))
				local plateLayoutWas = ns.db.plateLayout
				local rangeWas = ns.db.handleRangeHint
				r:Log(("plate layout (Nameplate Style's) %s, Range Vision %s, plates up %d"):format(tostring(plateLayoutWas),
					tostring(rangeWas), C_NamePlate and #C_NamePlate.GetNamePlates() or 0))
				local a1 = Window("still, as is", { settle = 1 })
				local p1 = Window("still, Cinematic paused", { before = function() Pause(true) end, settle = 2.5,
					after = function() Pause(false) end })
				local a2 = Window("still, as is (again)", { settle = 2.5 })
				if plateLayoutWas then
					Window("still, plate layout off", { before = function()
						r:Set("plateLayout", false)
						if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
					end, after = function()
						ns.db.plateLayout = plateLayoutWas
						if ns.PlateLayoutChanged then ns.PlateLayoutChanged() end
					end })
				end
				if rangeWas then
					Window("still, Range Vision off", { before = function()
						r:Set("handleRangeHint", false)
						if ns.RangeHintRefresh then ns.RangeHintRefresh() end
					end, after = function()
						ns.db.handleRangeHint = rangeWas
						if ns.RangeHintRefresh then ns.RangeHintRefresh() end
					end })
				end
				if Cinematic_ToggleCineMode then
					Window("still, CineMode off", { before = function() Cinematic_ToggleCineMode() end, settle = 2.5,
						after = function()
							-- (Back on only once it was seen off: a toggle the tick hasn't taken yet isn't toggled twice.)
							local off = Within(r, 4, function() return not ns.lastCinematic end)
							r:Log(("  CineMode seen off: %s"):format(tostring(off)))
							if off then Cinematic_ToggleCineMode() end
						end })
				end
				local a3 = Window("still, as is (third)", { settle = 2.5 })
				local p2 = Window("still, Cinematic paused (again)", { before = function() Pause(true) end, settle = 2.5,
					after = function() Pause(false) end })
				local t1 = Window("turning, as is", { turn = "left", settle = 2 })
				local tp1 = Window("turning, Cinematic paused", { turn = "right", before = function() Pause(true) end,
					settle = 2, after = function() Pause(false) end })
				-- (The replay bench, city walk: c0d28d6 put the plate names' font on twice, 0 -> 12 SetFont a
				-- second, every plate coming and going. As before it, turning.)
				Window("turning, plate names' font set once (as before c0d28d6)", { turn = "right", settle = 2,
					before = function() ns.perfOld = { nameFont = true } end, after = function() ns.perfOld = nil end })
				local t2 = Window("turning, as is (again)", { turn = "left", settle = 2 })
				local tp2 = Window("turning, Cinematic paused (again)", { turn = "right", before = function() Pause(true) end,
					settle = 2, after = function() Pause(false) end })
				Pause(false)
				-- (Turning, profiled: each row's garbage and time, the plate layout loop's above all:
				-- 180 KB a second in qfb78, and the replay bench doesn't lay plates out as the game does.)
				if not InCombatLockdown() and ns.StartProfile and not (ns.IsProfiling and ns.IsProfiling()) then
					local before = ns.lastProfile
					ns.StartProfile(10, true, false)
					Window("turning, profiled (its own cost in: not compared)", { turn = "left", settle = 1 })
					local summary = StopQuiet(before) or {}
					local rows = {}
					for _, row in ipairs(summary.sections or {}) do
						rows[#rows + 1] = row
						for _, child in ipairs(row.children or {}) do
							rows[#rows + 1] = { name = "  > " .. child.name, ms = child.ms, calls = child.calls, kb = child.kb }
						end
					end
					table.sort(rows, function(a, b) return (a.kb or 0) > (b.kb or 0) end)
					r:Log(("turning, profiled: %.3f ms a frame in the rows, %.1f KB a second; by garbage:"):format(
						summary.total or 0, summary.kb or 0))
					for i = 1, math.min(12, #rows) do
						local row = rows[i]
						r:Log(("  %s: %.1f KB a second, %.4f ms a frame, %.2f calls a frame"):format(row.name, row.kb or 0,
							row.ms or 0, row.calls or 0))
					end
				end
				if not (a1 and p1 and a2 and a3 and p2 and t1 and tp1 and t2 and tp2) then
					return r:Skip("a fight cut the windows short")
				end
				local function Avg(list, key)
					local sum = 0
					for _, f in ipairs(list) do sum = sum + f[key] end
					return sum / #list
				end
				r:Log(("ANSWER: still, frame %.1f ms as is vs %.1f paused (fps %.0f vs %.0f); turning %.1f vs %.1f (p95 %.1f vs "
					.. "%.1f, over 33 ms %.0f vs %.0f a window); our own ms as is %.2f still, %.2f turning"):format(
					Avg({ a1, a2, a3 }, "avg"), Avg({ p1, p2 }, "avg"), Avg({ a1, a2, a3 }, "fps"), Avg({ p1, p2 }, "fps"),
					Avg({ t1, t2 }, "avg"), Avg({ tp1, tp2 }, "avg"), Avg({ t1, t2 }, "p95"), Avg({ tp1, tp2 }, "p95"),
					Avg({ t1, t2 }, "over33"), Avg({ tp1, tp2 }, "over33"), Avg({ a1, a2, a3 }, "ours"), Avg({ t1, t2 }, "ours")))
				local client, build = Client()
				Save({ step = "floor", label = "the frame without us", at = time(), client = client, build = build,
					windows = results })
				local back = Within(r, 4, function() return ns.lastCinematic end)
				r:Verdict(not ns.IsSuspended() and back and true or false,
					("Cinematic running again (%s) and CineMode on after (%s)"):format(tostring(not ns.IsSuspended()),
					tostring(back)))
			end },
		-- On but unchanged costs nothing (the user, 2026-12-03: "if I have styling on but everything
		-- defaulted to game, that should have no effect on performance"; Tools/inert-plan.md). Style
		-- off, then Style on with every page on and every look at its default (theme "game"), then off
		-- again: the game's profiler for us (ours off, ms a frame) and our garbage (collection paused),
		-- 10 s each, standing still. Offline, Tools/sim/inert.py proves the hooks and events; this is
		-- the game's own figure for the same.
		{ key = "inert", title = "Style on with everything at the game's look, against Style off",
			seconds = 100, say = "Standing still about a minute and a half. Hands off.", handsOff = true,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight") end
				if ns.ModuleLoaded and not ns.ModuleLoaded("style") then return r:Skip("Style isn't loaded") end
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				local update, get = _G.UpdateAddOnMemoryUsage, _G.GetAddOnMemoryUsage
				local function Window(label)
					r:Sleep(3) -- (the change's own work settled)
					local sum, frames = 0, 0
					local reader = CreateFrame("Frame")
					if metric then
						reader:SetScript("OnUpdate", function()
							local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
							if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
								sum, frames = sum + value, frames + 1
							end
						end)
					end
					r:Sleep(10)
					reader:SetScript("OnUpdate", nil)
					local kb
					if update and get then
						collectgarbage("collect")
						collectgarbage("stop")
						update()
						local kb0 = get(addonName)
						r:Sleep(10)
						update()
						kb = (get(addonName) - kb0) / 10
						collectgarbage("restart")
					end
					local ms = frames > 0 and sum / frames or nil
					r:Log(("%s: us %s ms a frame (the game's profiler, %d frames), garbage %s KB a second"):format(label,
						ms and ("%.3f"):format(ms) or "?", frames, kb and ("%.1f"):format(kb) or "?"))
					return { label = label, ms = ms, kb = kb }
				end
				-- (Every Style page's and tab's switch: its chain of switches reaches Enable Style.)
				local switches, isSwitch = {}, {}
				for key in pairs(ns.DEFAULTS) do
					local up = ns.PageSwitchOf(key)
					if up then isSwitch[up] = true end
				end
				for key, value in pairs(ns.DEFAULTS) do
					local up, steps, under = ns.PageSwitchOf(key), 0, false
					while up and steps < 10 do
						if up == "styleGeneral" then under = true break end
						up, steps = ns.PageSwitchOf(up), steps + 1
					end
					if under and type(value) == "boolean" and (isSwitch[key] or ns.PageSwitchOf(key) == "styleGeneral") then
						switches[#switches + 1] = key
					end
				end
				local function Refresh()
					if ns.BumpSettings then ns.BumpSettings() end
					if ns.RefreshAllStyles then pcall(ns.RefreshAllStyles) end
				end
				r:Set("styleGeneral", false)
				Refresh()
				local off1 = Window("Style off")
				-- (Every look at its default, the game's: the theme's keys as a snapshot lists them.)
				local looks = 0
				for key in pairs(ns.StyleSnapshot and ns.StyleSnapshot() or {}) do
					if key ~= "styleGeneral" and ns.DEFAULTS[key] ~= nil and ns.db[key] ~= ns.DEFAULTS[key] then
						r:Set(key, ns.DEFAULTS[key])
						looks = looks + 1
					end
				end
				-- (And the looks whose default isn't the game's set to it: the user's case is
				-- "everything defaulted to game". The same as Tools/sim/inert.lua's. Run
				-- q0ea1, 2026-12-03: without these, combat text and Text on You stayed ours.)
				local GAME = { styleTheme = "game", nameTheme = "game", plateTheme = "game", combatTextDamageBy = "game",
					combatTextHealBy = "game", combatTextPetBy = "game", selfTextBy = "game" }
				for key, value in pairs(GAME) do
					if ns.DEFAULTS[key] ~= nil then r:Set(key, value) end
				end
				for _, key in ipairs(switches) do r:Set(key, true) end
				r:Set("styleGeneral", true)
				Refresh()
				r:Log(("Style on: %d page and tab switches on, %d looks set back to their defaults"):format(#switches, looks))
				local on = Window("Style on, everything at the game's look")
				-- (What runs, by our own rows: a profiled 10 s, apart from the windows
				-- above so its wrapping isn't in their figures. Run q0ea1 failed with
				-- nothing to say why.)
				local function Profiled(label)
					if not ns.StartProfile or (ns.IsProfiling and ns.IsProfiling()) then return end
					local before = ns.lastProfile
					ns.StartProfile(15, true, false)
					r:Sleep(10)
					LogProfile(r, label, StopQuiet(before))
				end
				Profiled("Style on, profiled")
				r:Set("styleGeneral", false)
				Refresh()
				local off2 = Window("Style off (again)")
				Profiled("Style off, profiled")
				local client, build = Client()
				Save({ step = "inert", label = "Style on at the game's look vs off", at = time(), client = client,
					build = build, windows = { off1, on, off2 } })
				if not (off1.ms and on.ms and off2.ms) then return r:Skip("the game's profiler gave no figures") end
				local offMs, offKb = (off1.ms + off2.ms) / 2, ((off1.kb or 0) + (off2.kb or 0)) / 2
				local spread = math.abs(off1.ms - off2.ms)
				local okMs = on.ms <= offMs + math.max(0.02, spread, offMs * 0.1)
				local okKb = (on.kb or 0) <= offKb + math.max(1, math.abs((off1.kb or 0) - (off2.kb or 0)))
				r:Verdict(okMs and okKb, ("Style on at the game's look costs what off does: %.3f vs %.3f ms a frame (off's "
					.. "spread %.3f), %.1f vs %.1f KB a second"):format(on.ms, offMs, spread, on.kb or 0, offKb))
			end },
		-- The update tick's pace, 2026-12-03 (Core.lua ns.Pace), each against its
		-- old code (ns.perfOld): a walking (stood in) no longer holds the full
		-- pace, 10 ticks a second not ~33; b a hard wake (your target changing,
		-- stood in once a second) lets its hold go once nothing fades, not the
		-- longest fade time + 0.5 s. Ticks a second, and our ms a frame by the
		-- game's profiler. Then c the second half's parts left as they were
		-- (UpdateCVars, UpdateTaxi, UpdateReadyOnly) with nothing changing: ms
		-- and KB a call, to check they're cheap there.
		{ key = "walkpace", title = "the update tick walking and after a target change, each against its old code",
			seconds = 45, handsOff = true, say = "Stand still in CineMode, no target needed; about 40 s. Hands off.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				r:Set("offWhileMoving", false) -- (walking stood in: CineMode must stay on; put back by the kit)
				if not (ns.idleTick and ns.idleTick.SettleDone and ns.FramesPassWanted) then
					return r:Skip("the new pace isn't loaded (/reload)")
				end
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				-- (Ticks: ns.FramesPassWanted runs once in each, Core.lua. ms: the game's, each frame.)
				local function Window(label, old, setup, seconds)
					local ticks, sum, frames, wanted = 0, 0, 0, ns.FramesPassWanted
					ns.FramesPassWanted = function(...) ticks = ticks + 1 return wanted(...) end
					local reader = CreateFrame("Frame")
					local wakeAt = GetTime()
					reader:SetScript("OnUpdate", function()
						if setup and GetTime() >= wakeAt then
							wakeAt = GetTime() + 1
							setup()
						end
						if metric then
							local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
							if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
								sum, frames = sum + value, frames + 1
							end
						end
					end)
					ns.perfOld = old
					r:Sleep(seconds)
					ns.perfOld = nil
					reader:SetScript("OnUpdate", nil)
					ns.FramesPassWanted = wanted
					local result = { label = label, ticks = ticks / seconds, ms = frames > 0 and sum / frames or nil,
						fps = GetFramerate() }
					r:Log(("%s: %.1f ticks a second, us %s ms a frame (the game's profiler) at %.0f fps"):format(label,
						result.ticks, result.ms and ("%.3f"):format(result.ms) or "?", result.fps))
					return result
				end
				-- a: walking stood in (ns.playerMoving; the walk itself is events).
				-- (ns.IsAutoRunning asks the game, sees you standing and clears the
				-- flag within a frame (Core.lua): stubbed "not auto-running" for these
				-- windows. Run qebc5 2026-12-03: both windows read 9.8, the stand-in gone.)
				local moving, autoRunning = ns.playerMoving, ns.IsAutoRunning
				ns.IsAutoRunning = function() return false end
				ns.playerMoving = true
				r:Sleep(1)
				local walkOld = Window("a walking, old (full pace)", { walk = true }, nil, 6)
				local held = ns.playerMoving == true
				local walkNew = Window("a walking, new", nil, nil, 6)
				held = held and ns.playerMoving == true
				ns.IsAutoRunning, ns.playerMoving = autoRunning, moving
				r:Verdict(held, "walking stood in held through both windows (ns.playerMoving still true)")
				r:Sleep(1)
				-- b: a target change once a second (its wake, as Frames.lua's events set it).
				local function TargetWake() ns.framesWake = "PLAYER_TARGET_CHANGED" end
				local wakeOld = Window("b a target change a second, old (the whole hold)", { settle = true }, TargetWake, 6)
				local wakeNew = Window("b a target change a second, new", nil, TargetWake, 6)
				r:Sleep(1)
				-- c: the second half's parts left as they were, nothing changing.
				local cvars = Bench(r, "restcvars", "UpdateCVars, nothing changed", function()
					ns.UpdateCVars(ns.lastCinematic) end)
				local taxi = Bench(r, "resttaxi", "UpdateTaxi, on the ground", function() ns.UpdateTaxi() end)
				local ready = Bench(r, "restready", "UpdateReadyOnly between passes", function()
					ns.UpdateReadyOnly(0.1) end)
				local client, build = Client()
				Save({ step = "walkpace", label = "update tick pace walking and after a target change", at = time(),
					client = client, build = build, windows = { walkOld, walkNew, wakeOld, wakeNew } })
				r:Log(("ANSWER a walking: %.1f ticks a second (old %.1f), %s ms a frame (old %s)"):format(walkNew.ticks,
					walkOld.ticks, tostring(walkNew.ms and ("%.3f"):format(walkNew.ms)),
					tostring(walkOld.ms and ("%.3f"):format(walkOld.ms))))
				r:Log(("ANSWER b a target change a second: %.1f ticks a second (old %.1f), %s ms a frame (old %s)"):format(
					wakeNew.ticks, wakeOld.ticks, tostring(wakeNew.ms and ("%.3f"):format(wakeNew.ms)),
					tostring(wakeOld.ms and ("%.3f"):format(wakeOld.ms))))
				if cvars and taxi and ready then
					r:Log(("ANSWER c left as they were, a call: UpdateCVars %.4f ms %.2f KB, UpdateTaxi %.4f ms %.2f KB, "
						.. "UpdateReadyOnly %.4f ms %.2f KB"):format(cvars.avg, cvars.kbCall, taxi.avg, taxi.kbCall,
						ready.avg, ready.kbCall))
				end
				-- (The tick not running (offline, no frames): nothing to judge.)
				if walkOld.ticks > 0 then
					r:Verdict(walkOld.ticks >= 20 and walkNew.ticks <= 12, ("walking paced: %.1f ticks a second (old %.1f)")
						:format(walkNew.ticks, walkOld.ticks))
				end
				if wakeOld.ticks > 0 then
					r:Verdict(wakeNew.ticks < wakeOld.ticks * 0.7, ("a target change's hold let go: %.1f ticks a second "
						.. "(old %.1f)"):format(wakeNew.ticks, wakeOld.ticks))
				end
			end },
		-- The update tick in a fight, 2026-12-03 (Core.lua ns.Pace): a fight no
		-- longer holds the full pace on its own (53% of frames in the 12-03 10:24
		-- open world run, "tick busy: fight"). You start a fight (a training
		-- dummy or any mob) and keep it going hands off (auto attack); the fight's
		-- fade in timed from PLAYER_REGEN_DISABLED to every frame settled (new
		-- code), then windows old (ns.perfOld.fight) and new, twice, alternating:
		-- ticks a second, the frames pass's runs a second, our ms a frame.
		{ key = "fightpace", title = "the update tick in a fight, against its old code (you start a fight)",
			seconds = 60, say = "Start a fight (a training dummy or any mob), then hands off: auto attack keeps it going.",
			run = function(r)
				if not (ns.idleTick and ns.FramesPassWanted and ns.UpdateFrames) then
					return r:Skip("the new pace isn't loaded (/reload)")
				end
				if InCombatLockdown() then return r:Skip("in a fight already: out of one first (its start is timed)") end
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				-- The fight's fade in: from the event to every frame settled, the
				-- pass having started fading something (else nothing came in).
				local fade = { }
				local watch = CreateFrame("Frame")
				watch:RegisterEvent("PLAYER_REGEN_DISABLED")
				watch:SetScript("OnEvent", function() fade.startAt = fade.startAt or GetTime() end)
				watch:SetScript("OnUpdate", function()
					if not fade.startAt or fade.doneAt then return end
					local settled = ns.framesSettled and not ns.framesFadeOnly
					if not settled then
						fade.moved = true
					elseif fade.moved or GetTime() - fade.startAt > 1 then
						fade.doneAt = GetTime()
					end
				end)
				local cine = ns.lastCinematic
				-- (The ask is the step's own, its say; five minutes to start it.)
				if not Within(r, 300, InCombatLockdown) then
					watch:UnregisterAllEvents()
					watch:SetScript("OnUpdate", nil)
					return r:Skip("no fight started in 5 minutes")
				end
				r:Log("the fight started")
				r:Sleep(3) -- (its fade in done, ~3 s at most)
				watch:UnregisterAllEvents()
				watch:SetScript("OnUpdate", nil)
				-- (In the fight: the Combat fade in time.)
				local fadeTime = ns.FadeInTime and ns.FadeInTime() or ns.db.combatFadeInTime or 0
				local fadeIn = fade.startAt and fade.doneAt and fade.doneAt - fade.startAt or nil
				r:Log(("the fight's fade in: %s s from PLAYER_REGEN_DISABLED to settled (%s; combat fade in time %.2f s, "
					.. "CineMode %s at the start)"):format(fadeIn and ("%.2f"):format(fadeIn) or "?",
					fade.moved and "frames faded in" or "nothing faded", fadeTime, tostring(cine)))
				-- (Ticks: ns.FramesPassWanted runs once in each; frames passes: ns.UpdateFrames,
				-- Core.lua calls them through ns. ms: the game's, each frame. fight: frames in one.)
				local function Window(label, old, seconds)
					local ticks, passes, sum, frames, all, fighting = 0, 0, 0, 0, 0, 0
					local wanted, update = ns.FramesPassWanted, ns.UpdateFrames
					ns.FramesPassWanted = function(...) ticks = ticks + 1 return wanted(...) end
					ns.UpdateFrames = function(...) passes = passes + 1 return update(...) end
					local reader = CreateFrame("Frame")
					reader:SetScript("OnUpdate", function()
						all = all + 1
						if InCombatLockdown() then fighting = fighting + 1 end
						if metric then
							local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
							if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
								sum, frames = sum + value, frames + 1
							end
						end
					end)
					ns.perfOld = old
					r:Sleep(seconds)
					ns.perfOld = nil
					reader:SetScript("OnUpdate", nil)
					ns.FramesPassWanted, ns.UpdateFrames = wanted, update
					local result = { label = label, ticks = ticks / seconds, passes = passes / seconds,
						ms = frames > 0 and sum / frames or nil, fps = GetFramerate(), fight = all > 0 and fighting / all or nil }
					r:Log(("%s: %.1f ticks a second, %.1f frames passes a second, us %s ms a frame (the game's profiler) "
						.. "at %.0f fps, in the fight %.0f%% of it"):format(label, result.ticks, result.passes,
						result.ms and ("%.3f"):format(result.ms) or "?", result.fps, (result.fight or 0) * 100))
					return result
				end
				-- (Pairs, old then new, while the fight lasts: only pairs held in it
				-- (90% of frames each) are judged. Run q515c 2026-12-03: the mob died
				-- in the second pair, 23% / 0%, and failed a run whose first pair was clean.)
				local windows, pairsHeld = {}, {}
				for round = 1, 2 do
					if not InCombatLockdown() then
						r:Log(("the fight ended before pair %d: not measured"):format(round))
						break
					end
					local o = Window(("old %d (full pace the whole fight)"):format(round), { fight = true }, 6)
					local n = Window(("new %d"):format(round), nil, 6)
					windows[#windows + 1], windows[#windows + 2] = o, n
					-- (No frames counted (offline, no frames run): kept, nothing to judge by them.)
					if o.fight == nil or ((o.fight or 0) >= 0.9 and (n.fight or 0) >= 0.9) then
						pairsHeld[#pairsHeld + 1] = { o, n }
					else
						r:Log(("pair %d left out: in the fight %.0f%% / %.0f%% of frames"):format(round, (o.fight or 0) * 100,
							(n.fight or 0) * 100))
					end
				end
				local function Sum(side, key)
					local total, n = 0, 0
					for _, pair in ipairs(pairsHeld) do
						if pair[side][key] then total, n = total + pair[side][key], n + 1 end
					end
					return n > 0 and total / n or nil
				end
				local old = { ticks = Sum(1, "ticks") or 0, passes = Sum(1, "passes") or 0, ms = Sum(1, "ms"), fight = Sum(1, "fight") }
				local new = { ticks = Sum(2, "ticks") or 0, passes = Sum(2, "passes") or 0, ms = Sum(2, "ms"), fight = Sum(2, "fight") }
				local client, build = Client()
				Save({ step = "fightpace", label = "update tick pace in a fight", at = time(), client = client, build = build,
					windows = windows, fadeIn = fadeIn })
				local function Ms(v) return v and ("%.3f"):format(v) or "?" end
				r:Log(("ANSWER in a fight: %.1f ticks a second (old %.1f), %.1f frames passes a second (old %.1f), %s ms a "
					.. "frame (old %s)"):format(new.ticks, old.ticks, new.passes, old.passes, Ms(new.ms), Ms(old.ms)))
				r:Log(("ANSWER the fight's fade in (new code): %s s, combat fade in time %.2f s"):format(
					fadeIn and ("%.2f"):format(fadeIn) or "?", fadeTime))
				-- (One pair held in the fight at least. No frames counted (offline, no
				-- frames run): nothing to judge.)
				local held = #pairsHeld > 0
				if not (windows[1] and windows[1].fight == nil) then
					r:Verdict(held, ("a pair held in the fight: %d of %d"):format(#pairsHeld, #windows / 2))
				end
				if held and old.ticks > 0 then
					r:Verdict(old.ticks >= 20 and new.ticks < old.ticks * 0.7, ("a fight paced: %.1f ticks a second (old %.1f)")
						:format(new.ticks, old.ticks))
					r:Verdict(new.passes <= old.passes + 0.5, ("frames passes no more often: %.1f a second (old %.1f)")
						:format(new.passes, old.passes))
				end
				if fadeIn then
					-- (Not slower than the fade itself allows: its time, and a tick's wait and a frame either side.)
					r:Verdict(fadeIn <= fadeTime + 0.35, ("the fight's fade in on time: %.2f s (combat fade in time "
						.. "%.2f s)"):format(fadeIn, fadeTime))
				end
			end },
		-- The settle hold's audit, 2026-12-03 (Core.lua idleTick.SettleDone, 7bd34667):
		-- a its cost, us a call, each x60 one a frame, collection paused: ns.Pace
		-- outside a hold, in a hard wake's hold before its grace, after it with
		-- nothing moving (new, and old: ns.perfOld.settle), SettleDone and
		-- RestMoving alone, an empty call (the timer's own). b every hold watched
		-- while you change targets (a hard wake each), then CineMode off and on
		-- (the step's own snooze): when each part's moving flag goes up after the
		-- wake, when the hold lets go (or, a CineMode hold, would by SettleDone),
		-- and any part of the tick's second half moving after that (a late fade:
		-- the tick no longer at full pace for it).
		{ key = "settlecheck", title = "the settle hold: its cost a frame, and fades starting after it lets go",
			seconds = 50, say = "Stand still in CineMode near a few mobs or NPCs; about 50 s. Hands off till asked.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local idle = ns.idleTick
				if not (idle and idle.SettleDone and idle.RestMoving and ns.Pace) then
					return r:Skip("the settle hold isn't loaded (/reload)")
				end
				local P = ns.Pace()
				local kept = { until_ = idle.busyUntil, at = idle.busyAt, hard = idle.busyHard, why = idle.busyWhy }
				r:Log(("before: frames settled %s, fade-only %s, RestMoving %s, profiling %s"):format(
					tostring(ns.framesSettled), tostring(ns.framesFadeOnly), tostring(idle.RestMoving()),
					tostring(ns.profiling)))
				-- a: each case x60, one a frame; before() sets the hold, the pace's
				-- frame answer dropped (P.at) so it works it out again.
				local function Time(label, fn, before)
					local times, kb = {}, 0
					for i = 1, CALLS do
						if before then before() end
						collectgarbage("stop")
						local m0, t0 = collectgarbage("count"), debugprofilestop()
						fn()
						local t1, m1 = debugprofilestop(), collectgarbage("count")
						collectgarbage("restart")
						times[i] = (t1 - t0) * 1000
						if m1 > m0 then kb = kb + m1 - m0 end
						r:Sleep(0)
					end
					table.sort(times)
					local sum = 0
					for _, us in ipairs(times) do sum = sum + us end
					local result = { label = label, avg = sum / #times, median = times[math.floor(#times / 2) + 1],
						min = times[1], kbCall = kb / #times }
					r:Log(("%s: %.2f us avg, %.2f median, %.2f min, %.3f KB a call"):format(label, result.avg, result.median,
						result.min, result.kbCall))
					return result
				end
				local function NoHold() P.at = -1 idle.busyUntil = 0 end
				local function HoldEarly()
					P.at = -1
					local now = GetTime()
					idle.busyUntil, idle.busyAt, idle.busyHard = now + 2, now, true
				end
				local function HoldLate()
					P.at = -1
					local now = GetTime()
					idle.busyUntil, idle.busyAt, idle.busyHard = now + 2, now - 0.3, true
				end
				local cost = {}
				cost.empty = Time("empty call (the timer's own)", function() end, HoldLate)
				cost.outside = Time("ns.Pace, no hold", ns.Pace, NoHold)
				cost.early = Time("ns.Pace, a hard hold before its grace", ns.Pace, HoldEarly)
				cost.late = Time("ns.Pace, a hard hold after its grace, nothing moving (let go)", ns.Pace, HoldLate)
				ns.perfOld = { settle = true }
				cost.old = Time("ns.Pace, the same, old code (ns.perfOld.settle: held)", ns.Pace, HoldLate)
				ns.perfOld = nil
				cost.settle = Time("idleTick.SettleDone alone, after its grace", function() idle.SettleDone(GetTime()) end,
					HoldLate)
				cost.rest = Time("idleTick.RestMoving alone", idle.RestMoving, nil)
				idle.busyUntil, idle.busyAt, idle.busyHard, idle.busyWhy = kept.until_, kept.at, kept.hard, kept.why
				P.at = -1
				local moving = idle.RestMoving()
				r:Log(("ANSWER a cost, us a call less the empty call: no hold %.2f, before the grace %.2f, after it "
					.. "%.2f (old %.2f), SettleDone %.2f, RestMoving %.2f; garbage %.3f KB a call at most; RestMoving %s")
					:format(cost.outside.median - cost.empty.median, cost.early.median - cost.empty.median,
					cost.late.median - cost.empty.median, cost.old.median - cost.empty.median,
					cost.settle.median - cost.empty.median, cost.rest.median - cost.empty.median,
					math.max(cost.outside.kbCall, cost.early.kbCall, cost.late.kbCall, cost.settle.kbCall, cost.rest.kbCall),
					tostring(moving)))
				r:Verdict(math.max(cost.outside.kbCall, cost.early.kbCall, cost.late.kbCall, cost.settle.kbCall,
					cost.rest.kbCall) < 0.01, "no garbage a call")
				-- b: every hold watched, a frame at a time.
				local holds, current, watched = {}, nil, 0
				local watch = CreateFrame("Frame")
				local function Close()
					if current then holds[#holds + 1] = current end
					current = nil
				end
				watch:SetScript("OnUpdate", function()
					watched = watched + 1
					local now = GetTime()
					if idle.busyAt and (not current or idle.busyAt ~= current.at) and now - idle.busyAt < 0.5 then
						Close()
						current = { at = idle.busyAt, why = tostring(idle.busyWhy), hard = idle.busyHard and true or false,
							endAt = idle.busyAt + idle.Settle(), first = {}, order = {}, late = {}, lateOrder = {} }
					end
					local h = current
					if not h then return end
					if now > h.endAt then return Close() end
					local since = now - h.at
					local rest = idle.RestMoving()
					-- (The tint's Hot alone (a redraw marked, its time-of-day or drift
					-- refresh), not a blend: named apart, qa630 counted them as fades.)
					if rest == "tint" and not (ns.tintPace and ns.tintPace.busy) then rest = "tint redraw" end
					local frames = (not ns.framesSettled and "frames") or (ns.framesFadeOnly and "frames fade-only") or nil
					for _, what in ipairs({ rest or false, frames or false }) do
						if what and not h.first[what] then
							h.first[what] = since
							h.order[#h.order + 1] = what
						end
					end
					-- (Held: the hold kept now, let go while nothing moves; before it, busyUntil cut to now.)
					local heldNow = idle.Held and idle.Held(now) or (not idle.Held and now < idle.busyUntil)
					if h.hard and not h.goneAt and not heldNow then h.goneAt = since end
					-- (A CineMode or fight hold: when SettleDone would let it go, its other checks.)
					if not h.hard and not h.goneAt and since >= idle.SETTLE_GRACE and not rest and not frames then
						h.goneAt = since
					end
					if h.goneAt and rest and since > h.goneAt and not h.late[rest] then
						local p = ns.Pace()
						h.late[rest] = ("+%.2f s (pace %s)"):format(since, p.quiet and "quiet" or "full")
						-- (Quiet: stepping 10 a second, the harm. Full: something else kept it smooth.)
						if p.quiet and rest ~= "tint redraw" then h.quietLate = (h.quietLate or 0) + 1 end
						h.lateOrder[#h.lateOrder + 1] = rest
					end
				end)
				-- c (2026-12-04, the plates' fade step): through the Tab-targeting,
				-- the second half's runs (every part, or the plates only) and the
				-- plates' fade steps, and the tick's own runs, a second each.
				local restRuns, platesOnlyRuns = 0, 0
				-- (Why each whole run ran: RestWhy's answer before the run, or
				-- dirty / its 0.1 s; with the plates moving, why not plates only:
				-- not their fade step alone, or another part moving. q5c49 found
				-- 86% of the runs whole while targeting, unprofiled: no reasons.)
				local wholeWhy = {}
				local function Tally(key) wholeWhy[key] = (wholeWhy[key] or 0) + 1 end
				local due = idle.RestDue
				idle.RestDue = function(now, fight, cinematic, restElapsed)
					local rest = idle.rest
					local why = idle.RestWhy(fight, cinematic)
					local dirty, ranAt = rest.dirty, rest.ranAt
					local fadeOnly = ns.plates and ns.plates.fadeOnly
					local other = idle.RestMovingBesidesPlates and idle.RestMovingBesidesPlates()
					local go, e, platesElapsed, platesOnly = due(now, fight, cinematic, restElapsed)
					if go and platesOnly then
						platesOnlyRuns = platesOnlyRuns + 1
					elseif go then
						restRuns = restRuns + 1
						local key = tostring(why or (dirty and "dirty") or "its 0.1 s")
						if why == "plates" then
							key = key .. (dirty and ", dirty" or "") .. (not fadeOnly and ", not the fade step alone" or "")
								.. (other and (", " .. other .. " moving") or "")
								.. (now - ranAt >= idle.CINE - 0.01 and ", its 0.1 s due" or "")
						end
						Tally(key)
					end
					return go, e, platesElapsed, platesOnly
				end
				local steps0, runs0, at0 = ns.plates and ns.plates.fadeSteps or 0, idle.runs or 0, GetTime()
				r:Prompt("Your turn: Tab-target (and Esc) a few mobs or NPCs, about once a second, for 15 s.", nil, 15)
				r:Sleep(15)
				idle.RestDue = due
				local secs = math.max(GetTime() - at0, 1)
				local steps = (ns.plates and ns.plates.fadeSteps or 0) - steps0
				r:Log(("ANSWER c fade step: %.1f plates fade steps a second, the second half %.1f whole runs and %.1f plates-only "
					.. "a second, the tick's whole runs %.1f a second"):format(steps / secs, restRuns / secs,
					platesOnlyRuns / secs, ((idle.runs or 0) - runs0) / secs))
				local whys = {}
				for key, n in pairs(wholeWhy) do whys[#whys + 1] = { key, n } end
				table.sort(whys, function(a, b) return a[2] > b[2] end)
				for _, w in ipairs(whys) do
					r:Log(("ANSWER c whole run why: %.1f a second  %s"):format(w[2] / secs, w[1]))
				end
				r:Verdict(steps > 0 and platesOnlyRuns > 0, ("target fades stepped alone: %d fade steps, %d plates-only runs")
					:format(steps, platesOnlyRuns))
				r:Prompt("Hands off: the step turns CineMode off, then on again.", nil, 12, nil, true)
				r:Sleep(1)
				if ns.Snooze and ns.Unsnooze then
					ns.settleCheckSnoozed = true -- (putBack turns CineMode on again if the step is cut short)
					ns.Snooze(math.huge)
					r:Sleep(5)
					ns.Unsnooze()
					ns.settleCheckSnoozed = nil
					-- (CineMode comes back after its idle wait, not at once: qa630's 5 s
					-- saw only the hold of it going off.)
					local back = Within(r, 15, function() return ns.lastCinematic end)
					r:Log("CineMode back on: " .. tostring(back and true or false))
					r:Sleep(4)
				end
				watch:SetScript("OnUpdate", nil)
				Close()
				local hardLate, hardHolds, cineLate, cineHolds = 0, 0, 0, 0
				for i, h in ipairs(holds) do
					if i > 40 then r:Log(("... %d more holds"):format(#holds - 40)) break end
					local ups = {}
					for _, what in ipairs(h.order) do ups[#ups + 1] = ("%s +%.2f s"):format(what, h.first[what]) end
					local late = {}
					for _, what in ipairs(h.lateOrder) do late[#late + 1] = what .. " " .. h.late[what] end
					r:Log(("hold %d %s (%s): up %s; %s %s; late: %s"):format(i, h.why, h.hard and "hard" or "whole",
						#ups > 0 and table.concat(ups, ", ") or "nothing", h.hard and "let go" or "SettleDone would let go",
						h.goneAt and ("+%.2f s"):format(h.goneAt) or "never", #late > 0 and table.concat(late, ", ") or "none"))
					if h.hard then
						hardHolds = hardHolds + 1
						if (h.quietLate or 0) > 0 then hardLate = hardLate + 1 end
					else
						cineHolds = cineHolds + 1
						if (h.quietLate or 0) > 0 then cineLate = cineLate + 1 end
					end
				end
				local client, build = Client()
				Save({ step = "settlecheck", label = "settle hold cost and late fades", at = time(), client = client,
					build = build, cost = cost, holds = holds })
				r:Log(("ANSWER b holds: %d hard (%d with a part of the second half moving at the quiet pace after it let go), %d whole "
					.. "(CineMode or fight; %d with one moving after SettleDone would let go, at the quiet pace)"):format(hardHolds, hardLate,
					cineHolds, cineLate))
				-- (No frames ran (offline): nothing to judge, as walkpace.)
				if watched > 0 then
					r:Verdict(hardHolds > 0, ("hard holds seen: %d (target changes)"):format(hardHolds))
					r:Verdict(hardLate == 0, ("no hard hold let go before a fade of the second half stepping at the quiet "
						.. "pace: %d late"):format(hardLate))
				end
			end },
		-- The second-half fades' audit, 2026-12-03 (Tools/offline/restpacematrix.lua):
		-- ns.Pace reads idleTick.RestMoving only through a hold, so a fade of the
		-- tick's second half no hold covers steps once per quiet wait. Every
		-- frame of the step, each part's flag (RestMoving's, one at a time: the
		-- first that holds) and the pace: frames up, frames up with the pace
		-- quiet (what the candidate fix, the pace busy while RestMoving, would
		-- turn to full), spans (up without a break: the longest, a stuck flag
		-- shows as one long span), and the second half's runs in a quiet span
		-- (idleTick.rest.ranAt): the gap between them (the step a fade takes).
		-- Walking near mobs or NPCs (plates coming and going, your target),
		-- then hands off with CineMode off 6 s and on again. And RestMoving's cost.
		{ key = "restpace", title = "the tick's second half: its fades with the tick quiet (no hold), and stuck flags",
			seconds = 50, say = "In CineMode near a few mobs or NPCs, out of a fight; about 45 s.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local idle = ns.idleTick
				if not (idle and idle.RestMoving and idle.rest and ns.Pace) then
					return r:Skip("the second half's pace isn't loaded (/reload)")
				end
				-- a: RestMoving's cost, us a call (median of CALLS, one a frame), less an empty call.
				local function Median(fn)
					local times = {}
					for i = 1, CALLS do
						local t0 = debugprofilestop()
						fn()
						times[i] = (debugprofilestop() - t0) * 1000
						r:Sleep(0)
					end
					table.sort(times)
					return times[math.floor(#times / 2) + 1]
				end
				local empty = Median(function() end)
				local restUs = Median(idle.RestMoving) - empty
				-- (The fix, F1: idleTick.NoteRest once a second-half run, RestFading in it.)
				local noteUs = idle.NoteRest and (Median(idle.NoteRest) - empty) or nil
				r:Log(("ANSWER a idleTick.RestMoving: %.2f us a call (median, less the empty call %.2f); NoteRest %s us")
					:format(restUs, empty, noteUs and ("%.2f"):format(noteUs) or "(old code)"))
				-- b: every frame watched. (fading: idleTick.RestFading's frames, new code:
				-- with the tick quiet, and spans of them with more than 2 quiet frames,
				-- a frame or two of lag as NoteRest runs after the second half.)
				local parts, frames, quietFrames, upQuiet = {}, 0, 0, 0
				local fade = { frames = 0, quiet = 0, spans = 0, badSpans = 0, run = 0, names = {} }
				local span -- { what, at, quiet frames, runs, last run at, longest gap }
				local function Part(what)
					local p = parts[what]
					if not p then
						p = { frames = 0, quiet = 0, spans = 0, longest = 0, gaps = 0, gapMax = 0, gapSum = 0 }
						parts[what] = p
					end
					return p
				end
				local function EndSpan(now)
					if not span then return end
					local p = Part(span.what)
					p.longest = math.max(p.longest, now - span.at)
					span = nil
				end
				local watch = CreateFrame("Frame")
				watch:SetScript("OnUpdate", function()
					local now = GetTime()
					frames = frames + 1
					local p = ns.Pace()
					local quiet = p.quiet
					if quiet then quietFrames = quietFrames + 1 end
					local fading = idle.RestFading and idle.RestFading()
					if fading then
						if fade.run == 0 then fade.spans, fade.quietRun = fade.spans + 1, 0 end
						fade.frames, fade.run = fade.frames + 1, fade.run + 1
						if quiet then
							fade.quiet, fade.quietRun = fade.quiet + 1, fade.quietRun + 1
							if fade.quietRun == 3 then
								fade.badSpans = fade.badSpans + 1
								fade.names[fading] = (fade.names[fading] or 0) + 1
							end
						end
					else
						fade.run = 0
					end
					local what = idle.RestMoving()
					if what == "tint" and not (ns.tintPace and ns.tintPace.busy) then what = "tint redraw" end
					if span and span.what ~= what then EndSpan(now) end
					if not what then return end
					local part = Part(what)
					part.frames = part.frames + 1
					if not span then
						span = { what = what, at = now, ranAt = idle.rest.ranAt }
						part.spans = part.spans + 1
					end
					if quiet then
						part.quiet = part.quiet + 1
						upQuiet = upQuiet + 1
						-- (A second-half run while quiet: the gap since the last one, the fade's step.)
						if idle.rest.ranAt ~= span.ranAt then
							local gap = idle.rest.ranAt - span.ranAt
							if span.ranAt > 0 and gap < 2 then
								part.gaps, part.gapSum = part.gaps + 1, part.gapSum + gap
								part.gapMax = math.max(part.gapMax, gap)
							end
							span.ranAt = idle.rest.ranAt
						end
					else
						span.ranAt = idle.rest.ranAt
					end
				end)
				r:Prompt("Your turn: walk about near mobs or NPCs (their nameplates coming and going), Tab-target one or two, "
					.. "for 20 s.", nil, 20)
				r:Sleep(20)
				r:Prompt("Hands off: the step turns CineMode off for 6 s, then on again.", nil, 20, nil, true)
				r:Sleep(1)
				if ns.Snooze and ns.Unsnooze then
					ns.settleCheckSnoozed = true -- (putBack turns CineMode on again if the step is cut short)
					ns.Snooze(math.huge)
					r:Sleep(6)
					ns.Unsnooze()
					ns.settleCheckSnoozed = nil
					local back = Within(r, 15, function() return ns.lastCinematic end)
					r:Log("CineMode back on: " .. tostring(back and true or false))
					r:Sleep(4)
				end
				watch:SetScript("OnUpdate", nil)
				EndSpan(GetTime())
				local names = {}
				for what in pairs(parts) do names[#names + 1] = what end
				table.sort(names)
				for _, what in ipairs(names) do
					local p = parts[what]
					r:Log(("part %s: up %d frames, %d of them with the tick quiet; %d spans, longest %.2f s; second-half runs "
						.. "while quiet %d, gap avg %.3f s, max %.3f s"):format(what, p.frames, p.quiet, p.spans, p.longest,
						p.gaps, p.gaps > 0 and p.gapSum / p.gaps or 0, p.gapMax))
				end
				local client, build = Client()
				Save({ step = "restpace", label = "second-half fades with the tick quiet", at = time(), client = client,
					build = build, restUs = restUs, frames = frames, quietFrames = quietFrames, upQuiet = upQuiet, parts = parts })
				r:Log(("ANSWER b %d frames, %d quiet; a part of the second half moving on %d quiet frames (%.1f%% of all: what "
					.. "the candidate turns to full pace); RestMoving each frame would cost %.3f ms a second at %d fps")
					:format(frames, quietFrames, upQuiet, frames > 0 and upQuiet * 100 / frames or 0,
					restUs * GetFramerate() / 1000, GetFramerate()))
				r:Verdict(frames > 0, ("frames watched: %d"):format(frames))
				if idle.RestFading then
					local bad = {}
					for what, n in pairs(fade.names) do bad[#bad + 1] = what .. " x" .. n end
					table.sort(bad)
					r:Log(("ANSWER c (new code) fading: %d frames in %d spans (%.1f%% of all frames, now at full pace), %d of "
						.. "them quiet; spans quiet 3 frames or more: %d (%s)"):format(fade.frames, fade.spans,
						frames > 0 and fade.frames * 100 / frames or 0, fade.quiet, fade.badSpans,
						#bad > 0 and table.concat(bad, ", ") or "none"))
					r:Verdict(fade.badSpans == 0, ("no fade of the second half stepping at the quiet pace: %d spans"):format(
						fade.badSpans))
				end
			end },
		-- The frames pass's safety timer (Core.lua CINE_IDLE_PASS / CINE_SLOW_PASS),
		-- 2026-12-03: what a pass that came by its timer alone ever changes
		-- (Frames.lua tickTables.TimerProbe; run q0083: nothing but 7 faded
		-- frames' alpha put back), then the long timer with its wakes against
		-- the old one. Hands off; Window: one profiled window's counts.
		{ key = "passtimer", title = "the frames pass's timer: old against new, what its passes change, the reset alphas",
			seconds = 75, handsOff = true,
			say = "Stand still in CineMode, out of a fight; the test does the rest (about 70 s). Hands off.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if not (ns.StartProfile and ns.UpdateFrames) then return r:Skip("no profiler") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a profiler recording is already running") end
				local function Window(label, seconds, walk)
					local moving, autoRunning = ns.playerMoving, ns.IsAutoRunning
					if walk then
						-- (ns.IsAutoRunning clears a stood-in walk within a frame: stubbed, as walkpace's.)
						ns.IsAutoRunning = function() return false end
						ns.playerMoving = true
					end
					local slowAt = ns.SlowChecks and ns.SlowChecks()
					local before = ns.lastProfile
					ns.StartProfile(seconds + 5, true, false)
					r:Sleep(seconds)
					local profile = StopQuiet(before)
					if walk then ns.IsAutoRunning, ns.playerMoving = autoRunning, moving end
					local frames = (profile and profile.fps or 0) * (profile and profile.seconds or 0)
					local secs = profile and profile.seconds or seconds
					local ran, timer, lines = {}, {}, {}
					for _, line in ipairs(profile and profile.lines or {}) do
						-- (Its total, "(N in all)": a rare count reads 0.000 a frame.)
						local name, n, all = line:match("^count (.+): ([%d.]+) a frame %((%d+) in all%)")
						n = tonumber(all) or (tonumber(n) and tonumber(n) * frames)
						if name and n then
							local perSecond = n / math.max(1, secs)
							if name:find("^frames pass ran: ") then ran[name:sub(18)] = perSecond end
							if name:find("^frames pass timer") or name:find("^frames watch") then
								timer[name] = perSecond
								lines[#lines + 1] = name
							end
						end
					end
					table.sort(lines, function(a, b) return timer[a] > timer[b] end)
					local total = 0
					for _, n in pairs(ran) do total = total + n end
					r:Log(("%s (%.0f s, %.0f fps, slow checks %s at the start, %s at the end): %.2f whole passes a second, "
						.. "%.2f by its timer"):format(label, secs, profile and profile.fps or 0, tostring(slowAt),
						tostring(ns.SlowChecks and ns.SlowChecks()), total, ran["its timer"] or 0))
					for why, n in pairs(ran) do r:Log(("  ran: %s: %.2f a second"):format(why, n)) end
					-- (The rows this change touches: the watch, the pass, the tick.)
					local ROWS = { FramesWatch = true, UpdateFrames = true, ["Update tick"] = true, HoverProbe = true }
					for _, row in ipairs(profile and profile.sections or {}) do
						if ROWS[row.name] then
							r:Log(("  row %s: %.4f ms a frame, %.3f calls a frame, %.2f KB a second"):format(row.name,
								row.ms or 0, row.calls or 0, row.kb or 0))
						end
						for _, child in ipairs(row.children or {}) do
							if ROWS[child.name] or child.name:find("FramesWatch", 1, true) or child.name:find("UpdateFrames", 1, true) then
								r:Log(("  row %s > %s: %.4f ms a frame, %.3f calls a frame, %.2f KB a second"):format(row.name,
									child.name, child.ms or 0, child.calls or 0, child.kb or 0))
							end
						end
					end
					for _, name in ipairs(lines) do
						r:Log(("  %s: %.3f a second (%.0f in all)"):format(name, timer[name], timer[name] * secs))
					end
					return { label = label, seconds = secs, passes = total, timerPasses = ran["its timer"] or 0,
						changed = timer["frames pass timer: changed a frame"] or 0,
						alphaOnly = timer["frames pass timer: game alpha only"] or 0,
						nothing = timer["frames pass timer: nothing"] or 0, counts = timer }
				end
				-- a: the faded frames whose alpha keeps changing (run q0083: raidready
				-- and CompactPartyFrameMember1/5's Name, AggroHighlight and
				-- SelectionHighlight, at every timer pass, solo): what they are, and
				-- who calls SetAlpha on them, 10 s, hooked (a hook stays: a flag lets it go).
				local watched, names = {}, {}
				for _, entry in ipairs(ns.managed) do
					local name = tostring(entry.name or "")
					if ns.framesResetWatch and ns.framesResetWatch[entry] or name == "raidready"
						or name:find("^CompactPartyFrameMember%d") then
						watched[#watched + 1] = entry
					end
				end
				local probe = { on = true, callers = {}, calls = 0 }
				for i, entry in ipairs(watched) do
					if i > 12 then break end
					local frame = entry.frame
					r:Log(("reset probe: %s (%s): shown %s, visible %s, alpha read %s, ours %s (applied %s), own alpha %s, "
						.. "in the watch %s"):format(tostring(entry.name), tostring(entry.group), tostring(frame:IsShown()),
						tostring(frame:IsVisible()), tostring(frame:GetAlpha()), tostring(entry.alpha), tostring(entry.applied),
						tostring(entry.ownAlpha), tostring(ns.framesResetWatch and ns.framesResetWatch[entry] or false)))
					if not names[frame] then
						names[frame] = tostring(entry.name)
						hooksecurefunc(frame, "SetAlpha", function(_, alpha)
							if not probe.on or entry.settingAlpha then return end
							probe.calls = probe.calls + 1
							local at = (debugstack(3, 1, 0) or "?"):gsub("%s+$", "")
							local key = names[frame] .. " to " .. tostring(alpha) .. " by " .. at
							probe.callers[key] = (probe.callers[key] or 0) + 1
						end)
					end
				end
				r:Sleep(10)
				probe.on = false
				r:Log(("reset probe: %d frames watched, %d SetAlpha calls not ours in 10 s"):format(#watched, probe.calls))
				for key, n in pairs(probe.callers) do r:Log(("  %d x %s"):format(n, key)) end
				-- b: the pace, old (ns.perfOld.passTimer: 0.25 / 1 s) against new (5 s
				-- and the wakes), standing still and walking: whole passes a second,
				-- our ms a frame (the game's profiler).
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				local function Pace(label, old, walk, seconds)
					local moving, autoRunning = ns.playerMoving, ns.IsAutoRunning
					if walk then
						ns.IsAutoRunning = function() return false end
						ns.playerMoving = true
					end
					ns.perfOld = old
					r:Sleep(1)
					local passes, sum, frames = 0, 0, 0
					local update = ns.UpdateFrames
					ns.UpdateFrames = function(...) passes = passes + 1 return update(...) end
					local reader = CreateFrame("Frame")
					reader:SetScript("OnUpdate", function()
						if not metric then return end
						local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
						if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
							sum, frames = sum + value, frames + 1
						end
					end)
					r:Sleep(seconds)
					reader:SetScript("OnUpdate", nil)
					ns.UpdateFrames, ns.perfOld = update, nil
					if walk then ns.IsAutoRunning, ns.playerMoving = autoRunning, moving end
					local result = { label = label, passes = passes / seconds, ms = frames > 0 and sum / frames or nil }
					r:Log(("pace %s: %.2f whole passes a second, us %s ms a frame"):format(label, result.passes,
						result.ms and ("%.3f"):format(result.ms) or "?"))
					return result
				end
				-- (Old and new taken in turn, twice each, and averaged: run q5cbd's one
				-- window each read standing still new 0.540 ms against old 0.311 with
				-- fewer passes, walking the other way: one window is noise-prone.)
				local function Both(label, walk, seconds)
					local olds, news = {}, {}
					for round = 1, 2 do
						olds[round] = Pace(("%s, old timer %d"):format(label, round), { passTimer = true }, walk, seconds)
						news[round] = Pace(("%s, new %d"):format(label, round), nil, walk, seconds)
					end
					local function Avg(list)
						local passes, ms, n = 0, 0, 0
						for _, w in ipairs(list) do
							passes = passes + w.passes
							if w.ms then ms, n = ms + w.ms, n + 1 end
						end
						return { passes = passes / #list, ms = n > 0 and ms / n or nil }
					end
					return Avg(olds), Avg(news)
				end
				local pace = {}
				pace.stillOld, pace.stillNew = Both("standing still", false, 8)
				pace.walkOld, pace.walkNew = Both("walking (stood in)", true, 6)
				-- c: the new code profiled standing still: why each whole pass ran,
				-- what its timer passes changed, what the watch woke it for.
				local still = Window("standing still, new, profiled", 20, false)
				-- d: every faded frame still faded (none left up by the longer timer).
				local up = {}
				for _, entry in ipairs(ns.managed) do
					local alpha = entry.frame:GetAlpha()
					if entry.alpha == 0 and entry.applied == 0 and not entry.ownAlpha
						and not (issecretvalue and issecretvalue(alpha)) and alpha > 0.05 and entry.frame:IsVisible() then
						up[#up + 1] = ("%s %.2f"):format(tostring(entry.name or entry.group), alpha)
					end
				end
				local client, build = Client()
				Save({ step = "passtimer", label = "frames pass timer: old against new", at = time(), client = client,
					build = build, still = still, pace = pace, resetCalls = probe.calls })
				local function Ms(v) return v and ("%.3f"):format(v) or "?" end
				r:Log(("ANSWER standing still: %.2f whole passes a second (old %.2f), us %s ms a frame (old %s); walking "
					.. "%.2f (old %.2f), %s ms (old %s)"):format(pace.stillNew.passes, pace.stillOld.passes, Ms(pace.stillNew.ms),
					Ms(pace.stillOld.ms), pace.walkNew.passes, pace.walkOld.passes, Ms(pace.walkNew.ms), Ms(pace.walkOld.ms)))
				r:Log(("ANSWER the new timer's passes: %.2f a second, changed a frame %.3f, game alpha only %.3f, nothing %.3f"):format(
					still.timerPasses, still.changed, still.alphaOnly, still.nothing))
				if pace.stillOld.passes >= 0.8 then
					r:Verdict(pace.stillNew.passes <= 0.4, ("standing still, fewer whole passes: %.2f a second (old %.2f)"):format(
						pace.stillNew.passes, pace.stillOld.passes))
				end
				r:Verdict(#up == 0, ("every faded frame still faded at the end (%d up: %s)"):format(#up,
					table.concat(up, ", ", 1, math.min(#up, 8))))
			end },
		-- Every update loop outside the update tick, 2026-12-03: each loop set
		-- with ns.SetOnUpdate / ns.FeatureLoop / ns.HookOnUpdate (Diagnostics.lua
		-- times each by the file:line that set it, ns.loopAudit, with its KB),
		-- the orbit (Core.lua's own), and the camera director's guard (set raw:
		-- wrapped here for the window). Standing still 10 s, walking 10 s (stood
		-- in), then 10 s of a fight you start: each loop's ms a frame, runs a
		-- second, KB a second, and whether it ran every frame (never slept). Our
		-- whole ms a frame (the game's profiler) and the update tick's beside it.
		-- Since the 12-03 loop fixes (run qa69e's plan): each state twice, 8 s
		-- with the fixes turned back (ns.perfOld) and 8 s as they are, and the
		-- director's steps timed apart from its guard.
		{ key = "otherloops", title = "every update loop outside the update tick: standing, walking, in a fight",
			seconds = 100,
			say = "Stand still out of a fight, hands off about 35 s; then start a fight (a training dummy or any mob) "
				.. "and leave it to auto attack.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first (the fight comes last)") end
				if ns.loopAudit then return r:Skip("another loop measure is running") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				r:Set("offWhileMoving", false) -- (walking stood in: CineMode must stay on; put back by the kit)
				local TICK, DIRECTOR, STEPS = LOOP_TICK, LOOP_DIRECTOR, LOOP_STEPS
				local function Window(label, seconds, old) return loopWindow.Run(r, label, seconds, old) end
				-- Each state twice: the 12-03 loop fixes turned back (ns.perfOld: no
				-- minimap sweep in a fight, the director's walking step, the Shoulder
				-- Cam's resting look, the Cooldown Missing / ring / stacks looks, the
				-- target colors' pass), then as they are. The table is the new ones'.
				local OLD = { fightSweep = true, walkStep = true, shoulderPoll = true, cdmPoll = true, targetPaint = true }
				local SECONDS = 8
				r:Prompt("Hands off: standing still 16 s, then a walk stood in 16 s.", nil, 36, nil, true)
				r:Sleep(1)
				local stillOld = Window("a standing still, old (fixes turned back)", SECONDS, OLD)
				local still = Window("a standing still", SECONDS)
				local moving, autoRunning = ns.playerMoving, ns.IsAutoRunning
				-- (ns.IsAutoRunning clears a stood-in walk within a frame: stubbed, as walkpace's.)
				ns.perfAutoRunning = autoRunning -- (putBack: a step cut short gets it back)
				ns.IsAutoRunning = function() return false end
				ns.playerMoving = true
				r:Sleep(1)
				local walkOld = Window("b walking (stood in), old", SECONDS, OLD)
				local walk = Window("b walking (stood in)", SECONDS)
				local held = ns.playerMoving == true
				ns.IsAutoRunning, ns.playerMoving, ns.perfAutoRunning = autoRunning, moving, nil
				r:Verdict(held, "walking stood in held through its windows (ns.playerMoving still true)")
				r:Prompt("Your turn. Start a fight (a training dummy or any mob), then hands off: auto attack keeps it going.")
				local fight, fightOld
				if Within(r, 300, InCombatLockdown) then
					r:Prompt("Hands off: the fight's loops measured 16 s.", nil, 20, nil, true)
					r:Sleep(3) -- (its fade in done)
					fightOld = Window("c in a fight, old", SECONDS, OLD)
					fight = Window("c in a fight", SECONDS)
					-- (No frames counted (offline, no frames run): nothing to judge.)
					if fight.frames > 0 then
						r:Verdict(fight.fight >= 0.9 and fightOld.fight >= 0.9, ("the fight held through its windows (%.0f%% / "
							.. "%.0f%% of frames)"):format(fightOld.fight * 100, fight.fight * 100))
					end
				else
					r:Log("no fight started in 5 minutes: the fight window left out")
				end
				-- Old against new, the fixed loops' files (ms a frame, runs a second, KB a second).
				local FIXED = { "Director.lua", "NodeSweep.lua", "ShoulderCam.lua", "CooldownMissing.lua", "CooldownRing.lua",
					"CooldownStacks.lua", "PlateParts.lua" }
				local function FileSum(window, file)
					local ms, runs, kb = 0, 0, 0
					for _, row in ipairs(window and window.rows or {}) do
						if row.label ~= STEPS and tostring(row.label):find(file, 1, true) == 1 then
							ms, runs, kb = ms + row.msFrame, runs + row.perSecond, kb + row.kbSecond
						end
					end
					return ms, runs, kb
				end
				local function RowOf(window, label)
					for _, row in ipairs(window and window.rows or {}) do
						if row.label == label then return row end
					end
				end
				local fixedOld, fixedNew = 0, 0
				for _, pair in ipairs({ { "still", stillOld, still }, { "walking", walkOld, walk }, { "fight", fightOld, fight } }) do
					local name, old, new = pair[1], pair[2], pair[3]
					if old and new then
						local parts = {}
						for _, file in ipairs(FIXED) do
							local oms, oruns, okb = FileSum(old, file)
							local nms, nruns, nkb = FileSum(new, file)
							fixedOld, fixedNew = fixedOld + oms, fixedNew + nms
							parts[#parts + 1] = ("%s %.4f -> %.4f ms (%.1f -> %.1f runs/s, %.1f -> %.1f KB/s)"):format(file, oms, nms,
								oruns, nruns, okb, nkb)
						end
						r:Log(("ANSWER old -> new, %s: %s"):format(name, table.concat(parts, "; ")))
						local function Split(window)
							local guard, steps = RowOf(window, DIRECTOR), RowOf(window, STEPS)
							return guard and guard.msFrame or 0, steps and steps.msFrame or 0, steps and steps.perSecond or 0
						end
						local og, os, osr = Split(old)
						local ng, nsn, nsr = Split(new)
						r:Log(("ANSWER director, %s: guard alone %.4f -> %.4f ms a frame, its steps %.4f -> %.4f (%.1f -> %.1f a "
							.. "second); all loops %.3f -> %.3f, us %s -> %s"):format(name, og - os, ng - nsn, os, nsn, osr, nsr,
							old.loopsMs, new.loopsMs, old.us and ("%.3f"):format(old.us) or "?", new.us and ("%.3f"):format(new.us) or "?"))
					end
				end
				-- (Offline no frames run: nothing to judge.)
				if still.frames > 0 then
					r:Verdict(fixedNew < fixedOld, ("the fixed loops cost less: %.4f ms a frame over the windows, old %.4f")
						:format(fixedNew, fixedOld))
					local oms, oruns = FileSum(walkOld, "Director.lua")
					local nms, nruns = FileSum(walk, "Director.lua")
					local oStepsRow, nStepsRow = RowOf(walkOld, STEPS), RowOf(walk, STEPS)
					local oSteps, nSteps = oStepsRow and oStepsRow.perSecond or 0, nStepsRow and nStepsRow.perSecond or 0
					local walkCams = ns.DirectorWalkCamsWanted and ns.DirectorWalkCamsWanted()
					local orbitAwake = ns.OrbitAsleep and not ns.OrbitAsleep()
					r:Log(("walking director: %.4f -> %.4f ms a frame, %.1f -> %.1f guard runs a second, %.1f -> %.1f steps a "
						.. "second; a Walk or Run camera picked %s, the orbit awake %s"):format(oms, nms, oruns, nruns, oSteps, nSteps,
						tostring(walkCams), tostring(orbitAwake)))
					-- (A Walk or Run camera picked, or the orbit awake (it steps it every frame): as before, by design.
					-- No ns.DirectorWalkCamsWanted (nil): the walk step isn't in this build, nothing to judge.)
					if walkCams == false and not orbitAwake and oSteps > 0 then
						r:Verdict(nSteps < oSteps * 0.6, ("walking, the director steps less often: %.1f a second (old %.1f)")
							:format(nSteps, oSteps))
					end
				end
				if fight and fightOld and fight.frames > 0 then
					local oms = FileSum(fightOld, "NodeSweep.lua")
					local nms = FileSum(fight, "NodeSweep.lua")
					r:Verdict(nms <= oms * 0.5 or oms < 0.002, ("in a fight, the minimap sweep: %.4f ms a frame (old %.4f)")
						:format(nms, oms))
				end
				-- The table: every loop by its cost in the dearest window.
				local windows = { still, walk, fight }
				local names, byName = {}, {}
				for w, window in pairs(windows) do
					for _, row in ipairs(window.rows) do
						if row.label ~= TICK and not row.dev then
							local entry = byName[row.label]
							if not entry then
								entry = { label = row.label, top = 0 }
								byName[row.label] = entry
								names[#names + 1] = entry
							end
							entry[w] = row
							if row.msFrame > entry.top then entry.top = row.msFrame end
						end
					end
				end
				table.sort(names, function(a, b) return a.top > b.top end)
				local function Cell(row)
					if not row then return "-" end
					return ("%.4f ms %.1f KB/s %s"):format(row.msFrame, row.kbSecond,
						row.share >= 0.95 and "every frame" or ("%.0f%%"):format(row.share * 100))
				end
				r:Log("ANSWER table (still | walking | fight): ms a frame, KB a second, share of frames it ran")
				for i, entry in ipairs(names) do
					if i > 40 then r:Log(("ANSWER ... %d more, under %.4f ms a frame"):format(#names - 40, entry.top)) break end
					r:Log(("ANSWER %s: %s | %s | %s"):format(entry.label, Cell(entry[1]), Cell(entry[2]), Cell(entry[3])))
				end
				local function Sums(window)
					if not window then return "-" end
					return ("%.3f ms a frame, %.1f KB/s (the tick %.3f; us %s)"):format(window.loopsMs, window.loopsKb, window.tick,
						window.us and ("%.3f"):format(window.us) or "?")
				end
				r:Log(("ANSWER other loops in all: still %s | walking %s | fight %s"):format(Sums(still), Sums(walk), Sums(fight)))
				local client, build = Client()
				local function Slim(window)
					if not window then return nil end
					local copy = {}
					for k, v in pairs(window) do copy[k] = v end
					local rows = {}
					for i = 1, math.min(#window.rows, 40) do rows[i] = window.rows[i] end
					copy.rows = rows
					return copy
				end
				Save({ step = "otherloops", label = "update loops outside the update tick", at = time(), client = client,
					build = build, still = Slim(still), walk = Slim(walk), fight = Slim(fight), stillOld = Slim(stillOld),
					walkOld = Slim(walkOld), fightOld = Slim(fightOld) })
				if still.frames > 0 then
					r:Verdict(#names > 0, ("loops timed: %d outside the update tick"):format(#names))
				end
			end },
		-- A fight's cost, 2026-12-03 (the fight fixes: the Text on You board,
		-- the combat text numbers' step and the plate cast bars' hook set only
		-- what changed; the target colors' every-frame painter put away; the
		-- update tick's hold after a cast or target change in a fight let go once
		-- its second half ran). In a fight you start: 12 short windows, the fixes
		-- turned back (ns.perfOld) and as they are, alternating old-new-new-old
		-- so the fight's swings land on both sides alike (run q9f9c: whole 5 s
		-- windows swung 0.41 to 0.57 ms a frame, more than the fixes). Each
		-- window times only the fixed loops (ns.loopAudit, by file) and the
		-- update tick (its runs a second and ms a frame); our whole ms a frame
		-- (the game's profiler) beside them. Then a normal CPU recording of 10 s:
		-- each part's ms a frame, calls a second, ms a call and KB a second (what
		-- the next fixes go by), and which cast bars ran their per-frame hook.
		{ key = "fightcost", title = "a fight's cost by part, the 12-03 fight fixes old against new",
			seconds = 70,
			say = "In a fight or not; if not, start one when asked (a training dummy, or any mob: a few near is better), "
				.. "then hands off: auto attack keeps it going about 45 s.",
			run = function(r)
				-- (Started where you are: a fight already on is measured as it is.
				-- Run q3814 skipped here, started mid-fight.)
				if ns.loopAudit then return r:Skip("another loop measure is running") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				local OLD = { selfTextBoard = true, ctStep = true, castHook = true, castHold = true }
				local TICK = "Core.lua main tick"
				-- (The fixed loops' files: each loop of theirs set with ns.SetOnUpdate,
				-- ns.FeatureLoop or ns.HookOnUpdate, timed by the file:line that set it.)
				local FILES = { "SelfTextStyle.lua", "CombatTextStyle.lua", "PlateCastStyle.lua", "PlateParts.lua" }
				local function FileOf(label)
					local file = tostring(label):match("([%w_]+%.lua)")
					for _, f in ipairs(FILES) do if f == file then return f end end
				end
				local sides = { old = { frames = 0, fightFrames = 0, seconds = 0, tickMs = 0, tickRuns = 0, files = {},
					probe = {}, us = 0, usN = 0, windows = 0 }, new = { frames = 0, fightFrames = 0, seconds = 0, tickMs = 0,
					tickRuns = 0, files = {}, probe = {}, us = 0, usN = 0, windows = 0 } }
				local dropped = 0
				local function Window(side, seconds)
					local frames, fighting, sum, counted = 0, 0, 0, 0
					ns.perfOld = side == "old" and OLD or nil
					if ns.WakeTick then ns.WakeTick("bench") end
					r:Sleep(0.25) -- (the switch settled: not counted)
					ns.plateCastProbe = {}
					local reader = CreateFrame("Frame")
					ns.perfLoopsReader = reader -- (putBack: a step cut short stops it, and the audit)
					reader:SetScript("OnUpdate", function()
						frames = frames + 1
						if InCombatLockdown() then fighting = fighting + 1 end
						if metric then
							local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
							if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
								sum, counted = sum + value, counted + 1
							end
						end
					end)
					ns.loopAudit = {}
					r:Sleep(seconds)
					local audit = ns.loopAudit or {}
					ns.loopAudit = nil
					reader:SetScript("OnUpdate", nil)
					ns.perfLoopsReader = nil
					ns.perfOld = nil
					local probe = ns.plateCastProbe or {}
					ns.plateCastProbe = nil
					-- (Only a window held in the fight throughout counts.)
					if frames == 0 or fighting < frames then dropped = dropped + 1 return end
					local s = sides[side]
					s.windows, s.frames, s.seconds = s.windows + 1, s.frames + frames, s.seconds + seconds
					s.us, s.usN = s.us + sum, s.usN + counted
					local tick = audit[TICK]
					if tick then s.tickMs, s.tickRuns = s.tickMs + tick.ms, s.tickRuns + tick.calls end
					for label, row in pairs(audit) do
						local file = FileOf(label)
						if file then
							local f = s.files[file] or { ms = 0, calls = 0, kb = 0 }
							s.files[file] = f
							f.ms, f.calls, f.kb = f.ms + row.ms, f.calls + row.calls, f.kb + (row.kb or 0)
						end
					end
					for id, count in pairs(probe) do s.probe[id] = (s.probe[id] or 0) + count end
				end
				if not InCombatLockdown() then
					r:Prompt("Your turn. Start a fight (a training dummy, or any mob), then hands off: auto attack keeps it going.")
					if not Within(r, 300, InCombatLockdown) then return r:Skip("no fight started in 5 minutes") end
				end
				r:Prompt("Hands off: the fight measured about 45 s.", nil, 50, nil, true)
				r:Sleep(2) -- (its fade in done)
				local SECONDS, ORDER = 2, { "old", "new", "new", "old", "old", "new", "new", "old", "old", "new", "new", "old" }
				for _, side in ipairs(ORDER) do
					if not InCombatLockdown() then break end
					Window(side, SECONDS)
				end
				for name, s in pairs(sides) do
					local n = math.max(1, s.frames)
					local secs = math.max(0.001, s.seconds)
					local parts, total = {}, 0
					for _, file in ipairs(FILES) do
						local f = s.files[file]
						if f then
							total = total + f.ms / n
							parts[#parts + 1] = ("%s %.4f ms a frame, %.1f runs a second, %.1f KB a second"):format(file, f.ms / n,
								f.calls / secs, f.kb / secs)
						end
					end
					s.fixed, s.tick, s.tickPerSecond = total, s.tickMs / n, s.tickRuns / secs
					s.usMs = s.usN > 0 and s.us / s.usN or nil
					local bars = {}
					for id, count in pairs(s.probe) do bars[#bars + 1] = ("%s %.1f"):format(id, count / secs) end
					table.sort(bars)
					r:Log(("%s: %d windows, %.0f fps; the fixed loops %.4f ms a frame; the update tick %.4f ms a frame, %.1f "
						.. "runs a second; us %s ms a frame (the game's profiler); cast bar hooks a second: %s"):format(name,
						s.windows, s.frames / secs, total, s.tick, s.tickPerSecond, s.usMs and ("%.3f"):format(s.usMs) or "?",
						#bars > 0 and table.concat(bars, ", ") or "none"))
					for _, line in ipairs(parts) do r:Log("    " .. line) end
				end
				local old, new = sides.old, sides.new
				r:Log(("ANSWER in a fight, the fixed loops and the tick: %.4f ms a frame (old %.4f), the tick %.1f runs a "
					.. "second (old %.1f); us %s (old %s); windows %d new, %d old, %d dropped (out of the fight)"):format(
					(new.fixed or 0) + (new.tick or 0), (old.fixed or 0) + (old.tick or 0), new.tickPerSecond or 0,
					old.tickPerSecond or 0, new.usMs and ("%.3f"):format(new.usMs) or "?",
					old.usMs and ("%.3f"):format(old.usMs) or "?", new.windows, old.windows, dropped))
				-- (The recording: its wrappers' cost is in it, apart from the windows above.)
				local summary
				if ns.StartProfile and InCombatLockdown() then
					local before = ns.lastProfile
					ns.StartProfile(15, true, false)
					r:Sleep(10)
					summary = StopQuiet(before)
				end
				if summary then
					local fps = summary.fps or 0
					local rows = {}
					for _, row in ipairs(summary.sections or {}) do
						rows[#rows + 1] = row
						for _, child in ipairs(row.children or {}) do
							rows[#rows + 1] = { name = "  > " .. child.name, ms = child.ms, calls = child.calls, kb = child.kb,
								worst = child.worst }
						end
					end
					table.sort(rows, function(a, b) return (a.ms or 0) > (b.ms or 0) end)
					r:Log(("ANSWER recorded in the fight: %.3f ms a frame in the rows at %.0f fps, %.1f KB a second"):format(
						summary.total or 0, fps, summary.kb or 0))
					for i = 1, math.min(40, #rows) do
						local row = rows[i]
						local calls = row.calls or 0
						r:Log(("  %s: %.4f ms a frame, %.1f calls a second, %.3f ms a call, %.1f KB a second, worst %.2f ms")
							:format(row.name, row.ms or 0, calls * fps, calls > 0 and (row.ms or 0) / calls or 0, row.kb or 0,
								row.worst or 0))
					end
					local counts = {}
					for name, perFrame in pairs(summary.counts or {}) do
						if perFrame * fps >= 0.2 then counts[#counts + 1] = ("%s %.1f"):format(name, perFrame * fps) end
					end
					table.sort(counts)
					r:Log("  counts a second: " .. (#counts > 0 and table.concat(counts, "; ") or "none"))
				else
					r:Log("no recording (the fight ended, or no profiler)")
				end
				local client, build = Client()
				Save({ step = "fightcost", label = "a fight's cost, the 12-03 fight fixes", at = time(), client = client,
					build = build, oldFixed = old.fixed, newFixed = new.fixed, oldTick = old.tick, newTick = new.tick,
					oldTickPerSecond = old.tickPerSecond, newTickPerSecond = new.tickPerSecond, oldMs = old.usMs, newMs = new.usMs,
					windows = { old = old.windows, new = new.windows, dropped = dropped } })
				if old.windows < 3 or new.windows < 3 then
					return r:Skip(("the fight held through %d old and %d new windows, 3 each needed (start a dummy fight)")
						:format(old.windows, new.windows))
				end
				r:Verdict(new.fixed < old.fixed, ("in a fight, the fixed loops cheaper: %.4f vs %.4f ms a frame"):format(new.fixed,
					old.fixed))
				r:Verdict(new.tickPerSecond < old.tickPerSecond, ("in a fight, the update tick runs less: %.1f vs %.1f a second")
					:format(new.tickPerSecond, old.tickPerSecond))
				r:Verdict(new.fixed + new.tick < old.fixed + old.tick, ("in a fight, the fixed loops and the tick cheaper: %.4f "
					.. "vs %.4f ms a frame"):format(new.fixed + new.tick, old.fixed + old.tick))
			end },
		-- Standing still asleep, 2026-12-03 (the rest sleep): at rest nothing
		-- of ours may wake every frame, and what runs at all runs for a reason
		-- (a wake noted, ns.NoteLoopWake) or on a slow timer. Each state twice
		-- with the profiler off (the game's own figure for us, a frame): the
		-- rest-sleep fixes turned back (ns.perfOld, OLD below), then as they
		-- are; then a CPU recording: each row's runs a second, and its wakes.
		-- The four fixes of 2026-12-28 (the recording of 15:36; ledger
		-- Tools/tests/fight-savings.md), in one fight you start: the icon walk
		-- and Range Vision's scan of your bars timed old and new at the same
		-- moment, with whether the walk finds the same icons; 12 short windows
		-- alternating old and new code (our whole ms a frame, the whole frames
		-- passes a second and the watch's time); at each new window's end the
		-- whole pass run, and any frame it moves that the look hadn't seen;
		-- then 10 s recorded.
		{ key = "fightsavings", title = "the 12-28 fight fixes old against new: icon search, range scan, name fades, frames pass",
			proven = "perf run q6cf6, 2026-12-28: 0.441 -> 0.382 ms a frame in a fight, passes 2.53 -> 0.86 a second",
			seconds = 60,
			say = "In a fight or not; if not, start one when asked (a training dummy, or any mob), "
				.. "then hands off: auto attack keeps it going about 50 s.",
			run = function(r)
				if ns.loopAudit then return r:Skip("another loop measure is running") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local OLD = { cdmWalk = true, rangeKept = true, nameFadeAll = true, fightWatch = true }
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				-- (The kit's putBack puts the counters off again if the step is cut short.)
				local update, watch = ns.UpdateFrames, ns.FramesWatch
				local passes, passMs, looks, lookMs = 0, 0, 0, 0
				ns.UpdateFrames = function(...)
					local at = debugprofilestop()
					update(...)
					passes, passMs = passes + 1, passMs + debugprofilestop() - at
				end
				ns.FramesWatch = function(...)
					local at = debugprofilestop()
					local wake = watch(...)
					looks, lookMs = looks + 1, lookMs + debugprofilestop() - at
					return wake
				end
				ns.perfSplitUndo = function() ns.UpdateFrames, ns.FramesWatch = update, watch end
				if not InCombatLockdown() then
					r:Prompt("Your turn. Start a fight (a training dummy, or any mob), then hands off: auto attack keeps it going.")
					if not Within(r, 300, InCombatLockdown) then return r:Skip("no fight started in 5 minutes") end
				end
				r:Prompt("Hands off: the fight measured about 50 s.", nil, 55, nil, true)
				r:Sleep(2) -- (its fade in done)
				-- (1) The same icons, old search and new, and each one's cost.
				local function Icons(old)
					ns.perfOld = old and OLD or nil
					local set, n = {}, 0
					local at = debugprofilestop()
					for _ = 1, 20 do ns.EachCooldownIcon(function() end) end
					local ms = (debugprofilestop() - at) / 20
					ns.EachCooldownIcon(function(icon, id, bar) set[icon] = tostring(bar) .. " " .. tostring(id) n = n + 1 end)
					ns.perfOld = nil
					return set, n, ms
				end
				local icons = { same = true, times = 0, old = 0, new = 0, most = 0 }
				local function CompareIcons()
					local was, n, oldMs = Icons(true)
					local is, m, newMs = Icons(false)
					icons.times, icons.old, icons.new = icons.times + 1, icons.old + oldMs, icons.new + newMs
					icons.most = math.max(icons.most, n)
					if n ~= m then icons.same = false end
					for icon, what in pairs(was) do
						if is[icon] ~= what then
							icons.same = false
							r:Log(("  icon differs: old %s, new %s"):format(what, tostring(is[icon])))
						end
					end
				end
				CompareIcons()
				-- (2) A look at your bars for the attack to go by.
				local RH, scan = ns.RangeHint, {}
				if RH and RH.Spells then
					for _, side in ipairs({ "old", "new" }) do
						ns.perfOld = side == "old" and OLD or nil
						RH.Spells() -- (kept answers filled)
						collectgarbage("stop")
						local kb, at = collectgarbage("count"), debugprofilestop()
						for _ = 1, 5 do RH.Spells() end
						scan[side] = { ms = (debugprofilestop() - at) / 5, kb = (collectgarbage("count") - kb) / 5 }
						collectgarbage("restart")
						ns.perfOld = nil
						r:Sleep(0.1)
					end
				end
				-- (3) The windows; at a new one's end, what the whole pass finds.
				local sides = { old = { us = 0, n = 0, passes = 0, passMs = 0, looks = 0, lookMs = 0, seconds = 0, windows = 0 },
					new = { us = 0, n = 0, passes = 0, passMs = 0, looks = 0, lookMs = 0, seconds = 0, windows = 0 } }
				local dropped, checks, missed, short, shortWhy = 0, 0, {}, 0, {}
				local function Window(side)
					ns.perfOld = side == "old" and OLD or nil
					r:Sleep(0.6) -- (the switch settled: not counted)
					local frames, fighting, sum, counted = 0, 0, 0, 0
					local reader = CreateFrame("Frame")
					ns.perfLoopsReader = reader
					reader:SetScript("OnUpdate", function()
						frames = frames + 1
						if InCombatLockdown() then fighting = fighting + 1 end
						if metric then
							local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
							if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
								sum, counted = sum + value, counted + 1
							end
						end
					end)
					passes, passMs, looks, lookMs = 0, 0, 0, 0
					local from = GetTime()
					r:Sleep(2.5)
					reader:SetScript("OnUpdate", nil)
					ns.perfLoopsReader = nil
					if frames == 0 or fighting < frames then
						dropped = dropped + 1
					else
						local s = sides[side]
						s.windows, s.us, s.n, s.passes = s.windows + 1, s.us + sum, s.n + counted, s.passes + passes
						s.passMs = s.passMs + passMs
						s.looks, s.lookMs, s.seconds = s.looks + looks, s.lookMs + lookMs, s.seconds + GetTime() - from
						if side == "new" and ns.framesFightShort then
							short = short + 1
							shortWhy[tostring(ns.framesFightShort)] = true
						end
					end
					-- (Settled, nothing the look itself finds now: then the pass should move nothing.)
					if side == "new" and InCombatLockdown() and ns.framesSettled and not ns.framesWake
						and not watch(true, false, true) then
						local targets = {}
						-- (A target drawn by a secret can't be compared: left out.)
						local function Plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end
						for _, entry in ipairs(ns.managed) do
							if Plain(entry.dirtyTarget) then targets[entry] = entry.dirtyTarget end
						end
						local n = passes
						ns.framesWake = "bench"
						if ns.WakeTick then ns.WakeTick("bench") end
						for _ = 1, 20 do
							if passes > n then break end
							r:Sleep(0.02)
						end
						if passes > n then
							checks = checks + 1
							for entry, target in pairs(targets) do
								if Plain(entry.dirtyTarget) and entry.dirtyTarget ~= target then
									missed[#missed + 1] = ("%s %s -> %s"):format(tostring(entry.name or entry.group), tostring(target),
										tostring(entry.dirtyTarget))
								end
							end
						end
					end
					ns.perfOld = nil
				end
				for _, side in ipairs({ "old", "new", "new", "old", "old", "new", "new", "old", "old", "new", "new", "old" }) do
					if not InCombatLockdown() then break end
					Window(side)
				end
				if InCombatLockdown() then CompareIcons() end
				for _, side in ipairs({ "old", "new" }) do
					local s = sides[side]
					local secs = math.max(0.001, s.seconds)
					s.ms = s.n > 0 and s.us / s.n or nil
					s.passRate = s.passes / secs
					s.both = (s.passMs + s.lookMs) / math.max(1, s.n)
					r:Log(("%s: %d windows, %.0f fps, us %s ms a frame (the game's profiler), %.2f whole frames passes a second, "
						.. "%.2f ms each, %.2f watch looks a second, %.3f ms each; passes and looks together %.4f ms a frame"):format(side, s.windows, s.n / secs, s.ms and ("%.3f"):format(s.ms)
						or "?", s.passRate, s.passMs / math.max(1, s.passes), s.looks / secs, s.looks > 0 and s.lookMs / s.looks or 0, s.both))
				end
				r:Log(("ANSWER icon search: %.3f -> %.3f ms a walk (%d icons shown, %d compares); range scan: %s"):format(
					icons.old / icons.times, icons.new / icons.times, icons.most, icons.times, scan.old
						and ("%.2f -> %.2f ms, %.1f -> %.1f KB"):format(scan.old.ms, scan.new.ms, scan.old.kb, scan.new.kb)
						or "Range Vision not loaded"))
				r:Log(("ANSWER frames pass: %.2f -> %.2f a second; the look missed %d frame(s) in %d checks%s; the old short timer "
					.. "kept in %d new windows; windows dropped %d"):format(sides.old.passRate, sides.new.passRate, #missed, checks,
					#missed > 0 and " (" .. table.concat(missed, ", ", 1, math.min(8, #missed)) .. ")" or "", short, dropped))
				-- (The recording: what's left, by part. The counters off first: the
				-- profiler knows the pass and the watch by their own functions.)
				ns.perfSplitUndo() ns.perfSplitUndo = nil
				if ns.StartProfile and InCombatLockdown() then
					local before = ns.lastProfile
					ns.StartProfile(15, true, false)
					r:Sleep(10)
					local summary = StopQuiet(before)
					local fps, counts = summary and summary.fps or 0, {}
					r:Log(("ANSWER recorded in the fight: %.3f ms a frame at %.0f fps, %.1f KB a second"):format(
						summary and summary.total or 0, fps, summary and summary.kb or 0))
					for _, row in ipairs(summary and summary.sections or {}) do
						if (row.ms or 0) >= 0.01 then
							r:Log(("  %s: %.4f ms a frame, %.1f calls a second, %.1f KB a second"):format(row.name, row.ms,
								(row.calls or 0) * fps, row.kb or 0))
						end
					end
					for name, perFrame in pairs(summary and summary.counts or {}) do
						if name:find("^frames pass ran") or name:find("^frames watch") or name:find("^plates all redone")
							or name:find("^plates of one kind") then
							counts[#counts + 1] = ("%s %.2f"):format(name, perFrame * fps)
						end
					end
					table.sort(counts)
					r:Log("  counts a second: " .. (#counts > 0 and table.concat(counts, "; ") or "none"))
				end
				local client, build = Client()
				Save({ step = "fightsavings", label = "the 12-28 fight fixes", at = time(), client = client, build = build,
					oldMs = sides.old.ms, newMs = sides.new.ms, oldPasses = sides.old.passRate, newPasses = sides.new.passRate,
					oldWalk = icons.old / icons.times, newWalk = icons.new / icons.times, scan = scan,
					windows = { old = sides.old.windows, new = sides.new.windows, dropped = dropped } })
				if icons.most > 0 then
					r:Verdict(icons.same, ("in a fight, the new icon search finds the same icons (%d)"):format(icons.most))
					r:Verdict(icons.new < icons.old, ("the icon search cheaper: %.3f vs %.3f ms"):format(icons.new / icons.times,
						icons.old / icons.times))
				else
					r:Skip("no Cooldown Manager icon shown in this fight: the icon search not compared")
				end
				if scan.old and scan.old.kb > 1 then
					r:Verdict(scan.new.kb < scan.old.kb, ("Range Vision's look at the bars makes less garbage: %.1f vs %.1f KB")
						:format(scan.new.kb, scan.old.kb))
				end
				if sides.old.windows < 3 or sides.new.windows < 3 then
					return r:Skip(("the fight held through %d old and %d new windows, 3 each needed"):format(sides.old.windows,
						sides.new.windows))
				end
				if checks == 0 then
					r:Skip("no new window ended with every frame settled: what the look misses not checked")
				else
					r:Verdict(#missed == 0, ("the fight look missed nothing the whole pass found (%d checks)"):format(checks))
				end
				if sides.old.passes == 0 then
					r:Skip("no whole frames pass ran in the old windows: nothing to compare")
				elseif short >= sides.new.windows then
					local why = {}
					for name in pairs(shortWhy) do why[#why + 1] = name end
					r:Skip("the old short timer kept, no passes to save, for: " .. table.concat(why, ", "))
				else
					r:Verdict(sides.new.passRate < sides.old.passRate, ("fewer whole frames passes: %.2f vs %.2f a second"):format(
						sides.new.passRate, sides.old.passRate))
					r:Verdict(sides.new.both < sides.old.both, ("the passes and looks together cheaper: %.4f vs %.4f ms a frame")
						:format(sides.new.both, sides.old.both))
				end
				if sides.old.ms and sides.new.ms then
					r:Verdict(sides.new.ms < sides.old.ms, ("in a fight, all of us cheaper: %.3f vs %.3f ms a frame"):format(
						sides.new.ms, sides.old.ms))
				end
			end },
		-- Fewer whole frames passes out of fights, 2026-12-29 (card 2026-12-29-fewer-frames-passes.md): your frame's
		-- fade out under secret health in the cheap steps (ns.perfOld.secretFade), and a small look before the pass
		-- for health, power and cooldown events (ns.perfOld.calmLook). Standing still: the fade started by code, the
		-- events' own wake set as their handler does. What only the game shows: real secret health drawn by the
		-- steps, and the real cost.
		{ key = "fewerpasses", title = "fewer whole frames passes out of fights: a hidden player frame's fade, and "
			.. "health, power and cooldown events, old against new", seconds = 40, handsOff = true,
			run = function(r)
				if ns.loopAudit then return r:Skip("another loop measure is running") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if InCombatLockdown() then return r:Skip("in a fight: this one is for out of fights") end
				local entry
				for _, each in ipairs(ns.managed) do if each.name == "PlayerFrame" then entry = each end end
				r:Set("personalResources", true)
				-- (Hidden at rest but for your health under 99%, which the game keeps secret on Forever.)
				ns.SetKeepUp(function(key, value) r:Set(key, value) end, "prHealthPlayer", 1, 0.99, 0.99)
				ns.SetKeepUp(function(key, value) r:Set(key, value) end, "prPowerPlayer", 0, 0, 0)
				local update, fading, look = ns.UpdateFrames, ns.UpdateFadingFrames, ns.CalmLook
				local passes, steps, looks, ms = 0, 0, 0, 0
				local function Timed(fn, count)
					return function(...)
						local at = debugprofilestop()
						local answer = fn(...)
						ms = ms + debugprofilestop() - at
						count()
						return answer
					end
				end
				ns.UpdateFrames = Timed(update, function() passes = passes + 1 end)
				ns.UpdateFadingFrames = Timed(fading, function() steps = steps + 1 end)
				ns.CalmLook = Timed(look, function() looks = looks + 1 end)
				ns.perfSplitUndo = function() ns.UpdateFrames, ns.UpdateFadingFrames, ns.CalmLook = update, fading, look end
				local function Settled() return Within(r, 8, function() return ns.framesSettled and not ns.framesWake end) end
				local function Wake(why)
					ns.framesWake = why
					if ns.WakeTick then ns.WakeTick(why) end
				end
				r:Prompt("Hands off, stand still: about 40 s.", nil, 45, nil, true)
				r:Sleep(4)
				-- (1) The fade.
				local proven, ended, kept = 0, 0, {}
				local function Fade(label)
					Settled()
					passes, steps, ms = 0, 0, 0
					ns.SetEntryAlpha(entry, 1)
					Wake("bench")
					local secret = false
					local gone = Within(r, 8, function()
						secret = secret or (entry.manaSecret ~= nil and entry.alpha > 0 and entry.alpha < 1)
						return entry.alpha == 0 and ns.framesSettled
					end)
					if secret then proven = proven + 1 end
					if gone and entry.curveDrawn then ended = ended + 1 end
					r:Log(("fade out, %s way: %d whole passes, %d steps, %.2f ms in all; under secret health %s, on the game's "
						.. "curve at the end %s"):format(label == "off" and "old" or "new", passes, steps, ms, tostring(secret),
						tostring(entry.curveDrawn or false)))
					kept[label] = { passes = passes, ms = ms }
					return ms
				end
				if not entry then
					r:Skip("no PlayerFrame of the game's managed here: the fade not proven")
				else
					Settled()
					if not entry.manaSecret then
						r:Skip("the player frame isn't under secret health here: the fade not proven")
					else
						ns.TestSteps.AB(r, { flag = "secretFade", measure = Fade,
							what = "your frame's fade out under secret health costs less (ms a fade)" })
						r:Verdict(proven == 2, "both fades were under secret health")
						r:Verdict(ended == 2, "both ended on the game's curve")
						r:Verdict(kept.on.passes < kept.off.passes, ("fewer whole passes in the fade: %d vs %d"):format(
							kept.on.passes, kept.off.passes))
					end
				end
				-- (2) The events: twenty, a quarter second apart, and after each look that said nothing the whole
				-- pass, which must move nothing (not counted).
				local checks, missed, ran = 0, {}, {}
				local function Plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end
				local function Events(label)
					Settled()
					local sum, n = 0, 0
					for i = 1, 20 do
						passes, looks, ms = 0, 0, 0
						local event = i % 3 == 0 and "SPELL_UPDATE_COOLDOWN" or i % 3 == 1 and "UNIT_HEALTH" or "UNIT_POWER_UPDATE"
						if label == "off" then
							Wake(event)
						else
							ns.framesLook = event
							if ns.WakeTick then ns.WakeTick(event) end
						end
						r:Sleep(0.25)
						sum, n = sum + ms, n + passes
						if label == "on" and looks > 0 and passes == 0 and ns.framesSettled then
							local targets = {}
							for _, each in ipairs(ns.managed) do
								if Plain(each.dirtyTarget) then targets[each] = each.dirtyTarget end
							end
							Wake("bench")
							if Within(r, 1, function() return passes > 0 end) then
								checks = checks + 1
								for each, target in pairs(targets) do
									if Plain(each.dirtyTarget) and each.dirtyTarget ~= target then
										missed[#missed + 1] = ("%s %s -> %s"):format(tostring(each.name or each.group), tostring(target),
											tostring(each.dirtyTarget))
									end
								end
							end
						end
					end
					ran[label] = n
					r:Log(("20 events, %s way: %d whole passes, %.2f ms in all"):format(label == "off" and "old" or "new", n, sum))
					return sum
				end
				-- (Passes that come anyway, with no event of ours: a second of them would hide what the look saves.)
				Settled()
				passes = 0
				r:Sleep(1)
				r:Log(("one second with no event: %d whole passes, settled %s, mouse on a frame %s"):format(passes,
					tostring(ns.framesSettled), tostring(ns.MouseFocus and ns.MouseFocus() ~= nil)))
				if passes > 6 then
					ns.perfSplitUndo() ns.perfSplitUndo = nil
					return r:Skip("whole passes come all the time here: the events not proven")
				end
				ns.TestSteps.AB(r, { flag = "calmLook", measure = Events,
					what = "twenty health, power and cooldown events that change nothing cost less (ms)" })
				if ran.off == 0 then
					r:Skip("no whole pass ran the old way: nothing to compare")
				else
					r:Verdict(ran.on < ran.off, ("fewer whole passes for them: %d vs %d"):format(ran.on, ran.off))
				end
				if checks == 0 then
					r:Skip("no look said nothing here: what it misses not checked")
				else
					r:Verdict(#missed == 0, ("the look missed nothing the whole pass found (%d checks)%s"):format(checks,
						#missed > 0 and ": " .. table.concat(missed, ", ", 1, math.min(8, #missed)) or ""))
				end
				ns.perfSplitUndo() ns.perfSplitUndo = nil
				Save({ step = "fewerpasses", label = "fewer frames passes", at = time(), fade = kept, events = ran })
			end },
		-- The update tick asleep out of CineMode, 2026-12-03 (Core.lua's
		-- idleTick.Sleep): reststill (run qa976) had its look ("Core.lua
		-- timer") 9.7 times a second there, for what has no event. Now one
		-- look at its wait's end (a second), and those wake it at once
		-- (ns.WakeTickLook). Out of CineMode, standing still: 8 s recorded
		-- the old way (ns.perfOld.offLook), 8 s the new; then each wake,
		-- asleep with the long look before: a tooltip shown and one given a
		-- unit with the Tooltips page on, a Show me demo (by code), chat
		-- typing (you: Enter, then Escape; the game's own call, not ours).
		{ key = "ticklook", title = "the update tick asleep out of CineMode: its looks old vs new, and what wakes it",
			seconds = 45, say = "Stand still out of a fight, mouse and keys untouched till it asks for Enter.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local idle = ns.idleTick
				if not (idle and idle.sleep and ns.TickAsleep and ns.WakeTickLook) then
					return r:Skip("the tick's long look isn't here (an older copy)")
				end
				local sleep = idle.sleep
				local function LongAsleep() return ns.TickAsleep() and sleep.every >= idle.OFF end
				r:Prompt("Hands off: standing still about 30 s (CineMode off), then Enter and Escape.", nil, 35, nil, true)
				Cinematic_ToggleCineMode()
				if not Within(r, 5, function() return not ns.lastCinematic end) then
					return r:Skip("CineMode didn't go off")
				end
				ns.settleCheckSnoozed = true -- (putBack turns CineMode on again if the step is cut short)
				-- (What's kept up outside CineMode holds the pace's wait at 0.1 s
				-- (ns.Pace): off for this step, the kit puts them back. Run qb6e0
				-- had one on: both windows ~7 a second, the one-second wait never seen.)
				local kept = {}
				for _, key in pairs(ns.OUTSIDE_EFFECT or {}) do
					if ns.db[key] then kept[#kept + 1], ns.db[key] = key, false end
				end
				if ns.db.outsideCinePlates then kept[#kept + 1], ns.db.outsideCinePlates = "outsideCinePlates", false end
				table.sort(kept)
				if #kept > 0 and ns.BumpSettings then ns.BumpSettings() end
				r:Log(("kept up outside CineMode, off for this step: %s"):format(#kept > 0 and table.concat(kept, ", ") or "none"))
				r:Sleep(3) -- (its fade done)
				local p = ns.Pace()
				r:Log(("out of CineMode: the pace's wait %s, mouse watched %s (unit parts hidden %s), Tooltips page %s, "
					.. "asleep %s, its look every %s s"):format(tostring(p.wait), tostring(p.readAt ~= nil),
					tostring(ns.AnyUnitPartHidden and ns.AnyUnitPartHidden()), tostring(ns.TooltipsHandled and ns.TooltipsHandled()),
					tostring(ns.TickAsleep()), tostring(sleep.every)))
				-- Its looks a second, recorded: the sleep's timer row ("Core.lua timer").
				local function Window(label, old)
					ns.perfOld = old
					if ns.WakeTick then ns.WakeTick("bench") end -- (asleep again with this pace)
					r:Sleep(1.5)
					local every = sleep.every
					local before = ns.lastProfile
					ns.StartProfile(13, true, false)
					r:Sleep(8)
					local summary = StopQuiet(before) or {}
					ns.perfOld = nil
					local fps, timer, ms = summary.fps or 0, 0, 0
					for _, row in ipairs(summary.sections or {}) do
						if row.name == "Core.lua timer" then timer, ms = (row.calls or 0) * fps, row.ms or 0 end
					end
					r:Log(("%s: Core.lua timer %.1f runs a second, %.4f ms a frame; all of ours %.4f ms a frame, %.0f fps; "
						.. "its look every %s s"):format(label, timer, ms, summary.total or 0, fps, tostring(every)))
					return timer
				end
				local oldRuns = Window("a old (ns.perfOld.offLook)", { offLook = true })
				local newRuns = Window("b new", nil)
				r:Log(("ANSWER Core.lua timer out of CineMode, old -> new: %.1f -> %.1f runs a second"):format(oldRuns, newRuns))
				local watched = p.wait ~= idle.OFF or p.readAt ~= nil
				if watched then
					r:Log("  (not at the one-second wait here: something's kept up outside CineMode or the mouse is watched)")
				else
					r:Verdict(newRuns <= 1.6, "new: the sleep looks about once a second out of CineMode")
					r:Verdict(oldRuns >= 5, "old: about 10 a second, as reststill saw")
				end
				-- Each wake: asleep with the long look, then the thing; awake at once?
				local function Probe(name, trigger, undo)
					local ready = Within(r, 3, LongAsleep)
					-- (What the tooltip's hooks saw: its OnShow sets ns.tooltipShownAt, Effects.lua.)
					local shownBefore, shownAt = GameTooltip:IsShown(), ns.tooltipShownAt
					local ok, err = pcall(trigger)
					local woke = not ns.TickAsleep()
					local hooked = ns.tooltipShownAt ~= shownAt
					-- (Not woken: the wake's own function called by hand, the hook or the function?)
					local byHand
					if not woke and ns.TickAsleep() and name:find("^tooltip") then
						idle.TooltipWake()
						byHand = not ns.TickAsleep()
					end
					if undo then pcall(undo) end
					r:Log(("ANSWER wake %s: asleep with the long look before %s, awake at once %s%s; the tooltip shown "
						.. "before %s, its hooks ran %s%s"):format(name, tostring(ready), tostring(woke),
						ok and "" or (", it failed: " .. tostring(err)), tostring(shownBefore), tostring(hooked),
						byHand == nil and "" or (", idleTick.TooltipWake by hand woke it " .. tostring(byHand))))
					if ready then r:Verdict(ok and woke, name .. " woke the tick at once") end
					r:Sleep(2)
				end
				ns.db.handleTooltips = true -- (the Tooltips page on: a tooltip holds the pace; the kit puts it back)
				if ns.TooltipsHandled and ns.TooltipsHandled() then
					GameTooltip:Hide() -- (one already up shows no OnShow: Show on a shown frame)
					r:Sleep(0.5)
					Probe("tooltip shown", function()
						GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
						GameTooltip:SetText("Cinematic test")
						GameTooltip:Show()
					end, function() GameTooltip:Hide() end)
					Probe("tooltip given a unit", function()
						GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
						GameTooltip:SetUnit("player")
					end, function() GameTooltip:Hide() end)
				else
					r:Log("  (the Tooltips page is off: a tooltip holds nothing, no wake to see)")
				end
				Probe("Show me demo", function()
					if not ns.ShowMe("plates", nil, true) then error("it didn't start: " .. tostring(ns.ShowMeBlocked("plates", true))) end
				end, function() ns.StopShowMe() end)
				-- Chat typing: the game's own ActivateChat (Enter), seen the first frame chat's open.
				local ready = Within(r, 3, LongAsleep)
				local wasLong, chatAt, wokeThen = false, nil, nil
				local reader = CreateFrame("Frame")
				ns.perfLoopsReader = reader -- (putBack stops it if the step's cut short)
				reader:SetScript("OnUpdate", function()
					if chatAt then return end
					if ns.IsChatActive() then
						chatAt, wokeThen = GetTime(), not ns.TickAsleep()
					else
						wasLong = LongAsleep()
					end
				end)
				local answer = r:WaitFor("Your turn: press Enter (chat opens), then Escape.", { seconds = 30,
					check = function() return chatAt and not ns.IsChatActive() and "done" or nil end })
				reader:SetScript("OnUpdate", nil)
				ns.perfLoopsReader = nil
				r:Log(("ANSWER wake chat typing: asleep with the long look before %s (at the prompt %s), awake the first frame "
					.. "chat was open %s; %s"):format(tostring(wasLong), tostring(ready), tostring(wokeThen), tostring(answer)))
				if wasLong then r:Verdict(wokeThen == true, "chat typing woke the tick at once") end
				ns.settleCheckSnoozed = nil
				Cinematic_ToggleCineMode()
				Within(r, 5, function() return ns.lastCinematic end)
				local client, build = Client()
				Save({ step = "ticklook", label = "the update tick's look out of CineMode", at = time(), client = client,
					build = build, oldRuns = oldRuns, newRuns = newRuns })
			end },
		{ key = "reststill", title = "standing still asleep: every loop that ran and what woke it, in CineMode and out",
			seconds = 90, handsOff = true, say = "Stand still out of a fight, mouse and keys untouched; about 90 s.",
			run = function(r)
				-- (A fight just before, another step's: its end waited for a while.
				-- Run q866c skipped here, straight after otherloops' fight.)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				-- (What the camera loops' gamepad gate reads, Core.lua's
				-- ns.PadCameraLive: they never slept on Forever by GamePadEnable.)
				r:Log(("gamepad: GamePadEnable %s, C_GamePad.IsEnabled %s, active device %s, gamepad UI %s; "
					.. "the pad gate %s (the game said active %s, %d change(s) heard)"):format(
					tostring(GetCVar("GamePadEnable")),
					tostring(C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()),
					tostring(C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()),
					tostring(ns.IsGamePadOn and ns.IsGamePadOn()), tostring(ns.PadCameraLive and ns.PadCameraLive()),
					tostring(ns.PadCameraActive and ns.PadCameraActive()), ns.PadCameraChanges and ns.PadCameraChanges() or 0))
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				-- (Every rest-sleep fix's old way; a fix set up once at login (a hook
				-- in place, a ticker gone) keeps its new way: the old figure is a
				-- floor of what it was.)
				local OLD = { tickSleep = true, restSleep = true, speedWatch = true, watchEvents = true, cdmNumbers = true,
					flashTicker = true, targetTimer = true, nearEmpty = true, markSleep = true, nameScaleEmpty = true,
					directorSleep = true, shoulderSleep = true, selfSelectHooks = true, triggersTicker = true, padGate = true,
					cdmHooks = true, stacksSleep = true, glowEvents = true, manaCostWindow = true, rangeKick = true,
					combatTextEvents = true, serverHook = true, chatCopies = true, chatCopyButton = true }
				local function Wake()
					if ns.WakeTick then ns.WakeTick("bench") end
					if ns.WakeSpeedWatch then ns.WakeSpeedWatch("bench") end
					if ns.SyncFeatureLoops then ns.SyncFeatureLoops() end
				end
				-- Our ms a frame by the game's profiler, ours off: what players pay.
				local function Metric(label, seconds, old)
					ns.perfOld = old
					Wake()
					r:Sleep(1)
					local sum, counted, frames = 0, 0, 0
					local reader = CreateFrame("Frame")
					ns.perfLoopsReader = reader -- (putBack stops it if the step's cut short)
					reader:SetScript("OnUpdate", function()
						frames = frames + 1
						if not metric then return end
						local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
						if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
							sum, counted = sum + value, counted + 1
						end
					end)
					r:Sleep(seconds)
					reader:SetScript("OnUpdate", nil)
					ns.perfLoopsReader = nil
					ns.perfOld = nil
					Wake()
					local ms = counted > 0 and sum / counted or nil
					r:Log(("%s: us %s ms a frame (the game's profiler), %.0f fps"):format(label, ms and ("%.4f"):format(ms) or "?",
						frames / seconds))
					return ms
				end
				-- A CPU recording: every row that ran, its runs a second, and what woke it.
				-- (A row an event or a hook started has its reason in its name: "<file>
				-- <EVENT>", "<file> hook <function>". Every other top row (an
				-- OnUpdate, a ticker or timer, a loop named by ns.Profiled) runs on
				-- its own and needs a wake noted to run often.)
				local function Loopish(name)
					return not (name:find(" [A-Z][A-Z0-9_]+$") or name:find(" hook ") or name:find("%(hook%)"))
				end
				local function Dev(name)
					local file = tostring(name):match("([%w_]+)%.lua") or ""
					-- (The measurement's own: the test's box (Frames.lua's, "Test kit
					-- box"), the recording's loop and its page's timer, each every
					-- frame of the recording. Runs q4350, q6e70, qff3e.)
					return file:find("Test$") or file:find("^TestKit") or file:find("^TestQueue") or file:find("Probe$")
						or file == "ErrorWindow" or file == "PerfTest" or file == "Profiler" or file == "ProfilerPage"
						or name == "Test kit box"
				end
				local function Recorded(label, seconds)
					local before = ns.lastProfile
					local ticks0 = ns.TickAsleep and ns.TickAsleep()
					ns.StartProfile(seconds + 5, true, false)
					r:Sleep(seconds)
					local summary = StopQuiet(before) or {}
					local fps = summary.fps or 0
					local wakes = {}
					for name, perFrame in pairs(summary.counts or {}) do
						local who, why = name:match("^loop woke: (.-) <%- (.+)$")
						if who then
							local list = wakes[who] or {}
							wakes[who] = list
							list[#list + 1] = ("%s %.1f/s"):format(why, perFrame * fps)
						end
					end
					local rows, bad, chatCopy = {}, {}, 0
					for _, row in ipairs(summary.sections or {}) do
						local name = tostring(row.name)
						local perSecond = (row.calls or 0) * fps
						if name:find("Chat copy button", 1, true) then chatCopy = chatCopy + perSecond end
						if not Dev(name) then
							rows[#rows + 1] = { name = name, perSecond = perSecond, share = row.calls or 0, ms = row.ms or 0,
								loop = Loopish(name) }
						end
					end
					table.sort(rows, function(a, b) return a.perSecond > b.perSecond end)
					r:Log(("%s: %.0f fps, measured %.4f ms a frame; the tick asleep at the start %s"):format(label, fps,
						summary.total or 0, tostring(ticks0)))
					for i, row in ipairs(rows) do
						if i > 40 then r:Log(("    ... %d more"):format(#rows - 40)) break end
						local woke
						for who, list in pairs(wakes) do
							if row.name:find(who, 1, true) then woke = table.concat(list, ", ") break end
						end
						local everyFrame = row.share >= 0.9
						local noReason = row.loop and row.perSecond > 2 and not woke
						r:Log(("    %s: %.1f runs a second (%s), %.4f ms a frame%s%s%s"):format(row.name, row.perSecond,
							everyFrame and "EVERY FRAME" or ("%.0f%% of frames"):format(row.share * 100), row.ms,
							woke and (", woken: " .. woke) or "", everyFrame and "  <- FAIL every frame" or "",
							noReason and "  <- no wake noted" or ""))
						if everyFrame or noReason then bad[#bad + 1] = row.name end
					end
					for who, list in pairs(wakes) do
						r:Log(("  ANSWER woke %s: %s"):format(who, table.concat(list, ", ")))
					end
					-- (Whether the mouse was on a chat window at the end: then awake for a reason.)
					return { fps = fps, total = summary.total, bad = bad, rows = #rows, chatCopy = chatCopy,
						chatHovered = ns.ChatCopyWanted and ns.ChatCopyWanted() }
				end
				r:Prompt("Hands off: standing still about 90 s (CineMode on, then off).", nil, 95, nil, true)
				r:Sleep(1.5)
				local results = { onOld = Metric("a CineMode on, old (fixes turned back)", 10, OLD) }
				results.onNew = Metric("a CineMode on", 10)
				results.on = Recorded("a CineMode on, recorded", 15)
				local snoozed = false
				if Cinematic_ToggleCineMode then
					Cinematic_ToggleCineMode()
					snoozed = Within(r, 5, function() return not ns.lastCinematic end)
					ns.settleCheckSnoozed = snoozed or nil -- (cut short: putBack lets go of the snooze)
					r:Sleep(2.5) -- (its fade done)
				end
				if snoozed then
					results.offOld = Metric("b CineMode off, old (fixes turned back)", 10, OLD)
					results.offNew = Metric("b CineMode off", 10)
					results.off = Recorded("b CineMode off, recorded", 15)
					ns.settleCheckSnoozed = nil
					Cinematic_ToggleCineMode()
					Within(r, 5, function() return ns.lastCinematic end)
				else
					r:Log("CineMode didn't go off: the off windows left out")
				end
				local function Pair(old, new)
					return ("%s -> %s ms a frame"):format(old and ("%.4f"):format(old) or "?", new and ("%.4f"):format(new) or "?")
				end
				r:Log(("ANSWER at rest, old -> new: CineMode on %s; off %s"):format(Pair(results.onOld, results.onNew),
					Pair(results.offOld, results.offNew)))
				local client, build = Client()
				Save({ step = "reststill", label = "standing still asleep", at = time(), client = client, build = build,
					onOld = results.onOld, onNew = results.onNew, offOld = results.offOld, offNew = results.offNew,
					onBad = results.on and results.on.bad, offBad = results.off and results.off.bad })
				for _, which in ipairs({ "on", "off" }) do
					local rec = results[which]
					if rec and rec.fps > 0 then
						r:Verdict(#rec.bad == 0, ("CineMode %s: nothing of ours every frame or running with no wake noted "
							.. "(%d rows; %s)"):format(which, rec.rows, #rec.bad > 0 and table.concat(rec.bad, ", ") or "none"))
					end
				end
				-- The Copy chat button's loop (2026-12-03): asleep till the game fades a
				-- chat window in (it looked 10 times a second, run qa976). Only where it's
				-- on: the dev copy's default.
				for _, which in ipairs({ "on", "off" }) do
					local rec = results[which]
					if rec and rec.fps > 0 and not ns.Setting("chatCopyButton") then
						r:Log("the Copy chat button is off here: its row not checked")
					elseif rec and rec.fps > 0 and rec.chatHovered then
						r:Log(("CineMode %s: Copy chat button awake, a chat window faded in or a button up (the mouse on "
							.. "chat?): %.1f runs a second, not checked"):format(which, rec.chatCopy))
					elseif rec and rec.fps > 0 then
						r:Verdict(rec.chatCopy == 0, ("CineMode %s: the Copy chat button asleep, the mouse off chat: %.1f runs a "
							.. "second (was 9.5)"):format(which, rec.chatCopy))
					end
				end
				if results.onOld and results.onNew then
					r:Verdict(results.onNew <= results.onOld, ("CineMode on costs no more than with the fixes turned back: %s")
						:format(Pair(results.onOld, results.onNew)))
				end
			end },
		-- The Copy chat button on a real hover, 2026-12-03: chat windows take no
		-- mouse, so it wakes as the game fades a window in (FCF_FadeInChatFrame,
		-- once the mouse rests there 0.2 s) or Glass says its chat is hovered
		-- (Support/Glass.lua), and sleeps again once that's over. Asleep before,
		-- the button shown on the hover, gone and asleep after (the game's
		-- fade-out 1 s after the mouse leaves, then the loops' once-a-second look).
		{ key = "chathover", title = "Copy chat button: shows on a hover, asleep before and after", seconds = 40,
			run = function(r)
				if not ns.ChatCopyWanted then return r:Skip("no Copy chat button in this copy") end
				if not ns.db.chatCopyButton then r:Set("chatCopyButton", true) end
				local function Shown()
					for chatFrame, button in pairs(ns.chatCopyButtons) do
						if ns.Flag(button:IsShown()) then return chatFrame end
					end
				end
				local asleep = Within(r, 3, function() return not ns.ChatCopyWanted() end)
				r:Log(("before: asleep %s (Glass loaded %s)"):format(tostring(asleep),
					tostring(((C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded)("Glass"))))
				local started, shownAt, where = GetTime(), nil, nil
				local answer = r:WaitFor("Rest the mouse on your chat window till the quill icon shows in its bottom "
					.. "right corner, then move the mouse off chat.", { seconds = 40, check = function()
					local chatFrame = Shown()
					if chatFrame and not shownAt then
						shownAt = GetTime()
						local panel = ns.chatPeekPanels and ns.chatPeekPanels[chatFrame]
						where = ("%s (%s, faded in %s)"):format(chatFrame:GetName() or "?",
							panel and ns.Flag(panel:IsVisible()) and "on its linked panel" or "the game's window",
							tostring(chatFrame.hasBeenFaded))
					end
					if shownAt and not chatFrame then return "moved off" end
					if GetTime() - started > 40 then return "time up" end
				end })
				r:Log(("answer %s; the button showed %s on %s"):format(tostring(answer),
					shownAt and ("%.1f s after the prompt"):format(shownAt - started) or "never", tostring(where)))
				local after = Within(r, 4, function() return not ns.ChatCopyWanted() end)
				r:Verdict(asleep, "asleep before the hover, the mouse off chat")
				r:Verdict(shownAt ~= nil, "the button showed with the mouse on the chat window")
				r:Verdict(answer == "moved off" and after,
					"gone with the mouse off, and asleep again within 4 s (the game's fade-out, then the look)")
			end },
		-- The Enemies in yd fade beside the enemy kinds' own rows, 2026-12-03:
		-- a kind they hold up whole gains nothing from it, so its plates aren't
		-- looked at, and with both its loop sleeps (Effects.lua NearCheckSkip).
		-- It looked 14 times a second at rest, ~0.02 ms a frame, run qa976.
		-- The Enemies rows on Always, CineMode on, standing still: 10 s
		-- recorded the old way (ns.perfOld.nearShown), 10 s the new.
		{ key = "nearshown", title = "Enemies in yd fade asleep with the Enemies rows on Always: old vs new",
			seconds = 40,
			say = "Stand still out of a fight with hostile mobs' nameplates in view (it asks you to walk there if none are); "
				.. "then hands off, about 35 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if not (ns.plates and ns.plates.NearKindShown) then return r:Skip("no gate in this copy") end
				r:Set("handlePlates", true)
				r:Set("plateAlwaysNearbyEnemies", true)
				r:Set("plateAlwaysEnemyNPCs", true)
				r:Set("plateAlwaysEnemies", true)
				local p = ns.plates
				local held = Within(r, 6, function() return p.NearKindShown("EnemyNPCs") and p.NearKindShown("Enemies") end)
				local function Enemies()
					local count = 0
					for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
						local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
						local kind = unit and ns.PlateKind(unit)
						if kind == "EnemyNPCs" or kind == "Enemies" then count = count + 1 end
					end
					return count
				end
				-- (No plate up: the old loop sleeps on its own (nearEmpty) and the
				-- old window shows nothing. Run qd65e, Hillsbrad with no plates.)
				if Enemies() == 0 then
					local answer = r:WaitFor("Walk till hostile mobs' nameplates are in view (no fight), then stand still.",
						{ seconds = 120, check = function() if Enemies() > 0 then return "in view" end end })
					if answer ~= "in view" then return r:Skip("no enemy nameplate came into view") end
					r:Sleep(2)
				end
				local enemies = Enemies()
				r:Log(("the kinds' levels: Enemy NPCs %.2f, enemy players %.2f; both held up whole %s; enemy plates %d")
					:format(p.KindLevel("EnemyNPCs"), p.KindLevel("Enemies"), tostring(held), enemies))
				if not held then return r:Skip("the Enemies rows didn't hold their plates up whole") end
				local function Recorded(label, old)
					ns.perfOld = old
					-- (Woken to start each window in its own way: old looks on, new sleeps at its first look.)
					p.nearShown, p.nearAt = nil, 0
					p.nearFrame:Show()
					r:Sleep(1)
					local before = ns.lastProfile
					ns.StartProfile(15, true, false)
					r:Sleep(10)
					local summary = StopQuiet(before) or {}
					local asleep = p.nearShown == true
					ns.perfOld = nil
					local fps, runs, ms, timer = summary.fps or 0, 0, 0, 0
					for _, row in ipairs(summary.sections or {}) do
						local name = tostring(row.name)
						if name:find("Enemies in yd fade", 1, true) and not name:find("loop woke", 1, true) then
							runs, ms = runs + (row.calls or 0) * fps, ms + (row.ms or 0)
						elseif name == "Effects.lua timer" then
							timer = (row.calls or 0) * fps
						end
					end
					r:Log(("%s: Enemies in yd fade %.1f runs a second, %.4f ms a frame; Effects.lua timer %.1f a second; "
						.. "asleep at the end %s; us %.4f ms a frame, %.0f fps"):format(label, runs, ms, timer,
						tostring(asleep), summary.total or 0, fps))
					return { runs = runs, ms = ms, asleep = asleep }
				end
				r:Prompt("Hands off: standing still about 25 s.", nil, 30, nil, true)
				local old = Recorded("a old (every plate looked at)", { nearShown = true })
				local new = Recorded("b new (the kinds held up: asleep)")
				r:Log(("ANSWER Enemies in yd fade at rest, Enemies rows on Always: %.1f -> %.1f runs a second, %.4f -> %.4f ms "
					.. "a frame"):format(old.runs, new.runs, old.ms, new.ms))
				if old.runs <= 2 then
					return r:Skip(("the old way hardly looked (%.1f runs a second): no plates kept it awake"):format(old.runs))
				end
				r:Verdict(old.runs > 2, ("the old way looked on: %.1f runs a second (was 13.8, qa976)"):format(old.runs))
				r:Verdict(new.runs < 0.5 and new.asleep, ("the new way asleep: %.1f runs a second, asleep %s"):format(new.runs,
					tostring(new.asleep)))
			end },
		-- The plate fixes of 2026-12-06 (/perf audit of the plates and the plate
		-- parts keeper), old against new, standing among plates in CineMode: the
		-- keeper's update loop polling a threat glow only while the game fades it
		-- (Forever), a removal letting go held parts only and finding its text by
		-- the plate, the fight read handed down to the rule facts, a plate's kind
		-- asked once a PlateAlphas call, a moved unit frame laid out on its plate
		-- now. 10 s recorded each way (ns.perfOld turns them back), the plate rows'
		-- ms a frame. Offline: platekeeper.lua, platepool.lua, platereads.lua,
		-- platelayout.lua; the replay bench: reads 3,799 -> 2,717 a second walking a
		-- busy street (calibrate-streetwalk-forever), the calls into the game the same.
		{ key = "platereads", title = "the 12-06 plate fixes: keeper glows, removals, fight and kind reads, old vs new",
			seconds = 40,
			say = "Stand still in a city among players and NPCs, CineMode on, out of a fight; then hands off, about 30 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local plates = #(C_NamePlate.GetNamePlates() or {})
				if plates < 5 then
					local answer = r:WaitFor("Walk till at least 5 nameplates are in view (no fight), then stand still.",
						{ seconds = 120, check = function()
							if #(C_NamePlate.GetNamePlates() or {}) >= 5 then return "in view" end
						end })
					if answer ~= "in view" then return r:Skip("fewer than 5 nameplates came into view") end
					r:Sleep(2)
				end
				local kept = ns.platePartsKept
				-- (A held threat glow needed for the keeper's window: q5d6d, Stormwind's 40
				-- plates, held none; q8ac9 held 4 by hostile mobs. Ask for them.)
				local function Glows()
					local n = 0
					for _ in pairs(kept and kept.polled or {}) do n = n + 1 end
					return n
				end
				-- (The Threat row off for the step: every plate's glows held, anywhere.)
				local undoThreat = ThreatRowOff()
				if kept and kept.glowWindowed then
					-- (q3a80: none held at 5 s, 8 by the first window: the row's fade out first.)
					local held = Within(r, 15, function() return Glows() > 0 end)
					r:Log(("the Threat row off for the step: %d threat glow part(s) held"):format(Glows()))
					if not held then
						r:Log("NOT EXERCISED no threat glow held even with the Threat row off")
						-- (Why, from the first plates: their kind, the rows' answers, their
						-- Threat pieces and alpha@ours. q1dc8, Stormwind: none held, cause
						-- not known.)
						r:Log(("  CineMode active %s, the Nameplates page on %s, PartThreat wanted %s"):format(
							tostring(ns.lastCinematic), tostring(ns.db.handlePlates), tostring(ns.PlateRowWanted("PartThreat"))))
						for i, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
							if i > 4 then break end
							local uf = plate.UnitFrame
							local okK, kind = pcall(ns.PlateKindOf or error, uf and uf.unit)
							local okD, text = pcall(ns.DescribePlateParts or error, uf)
							r:Log(("  plate %d %s: kind %s, Part%sThreat wanted %s; aggroHighlight %s; %s"):format(i,
								tostring(uf and uf.unit), tostring(okK and kind), tostring(okK and kind),
								tostring(okK and ns.PlateRowWanted("Part" .. tostring(kind) .. "Threat")),
								tostring(uf and uf.aggroHighlight ~= nil),
								okD and type(text) == "string" and (text:match("Threat=[^,]*") or "no Threat line") or "?"))
						end
					end
				end
				local ROWS = { keeper = "Plate parts keeper", sweep = "Plate parts sweep", events = "Plate parts events",
					tick = "Update tick", plates = "UpdatePlates" }
				-- (A held glow keeps the poll kind it was held with: q38de's new window
				-- still had the old window's 24 glows polled every frame, the loop on
				-- 100% for that alone. Each window marks the held glows its own way.)
				local THREAT = { "aggroHighlight", "aggroHighlightBase", "aggroHighlightAdditive", "aggroFlash" }
				local function Remark()
					for frame in pairs(kept and kept.polled or {}) do
						local unitFrame = kept.heldOn[frame]
						for _, field in ipairs(unitFrame and THREAT or {}) do
							if unitFrame[field] == frame then
								local kind = kept.Polled(unitFrame, "Threat")
								kept.polled[frame], kept.pollAlways[frame] = kind, kind == true or nil
								if kind == true then kept.keeper:Show() end
								break
							end
						end
					end
				end
				local function Recorded(label, old)
					ns.perfOld = old
					Remark()
					r:Sleep(1)
					local loopFrames, frames = 0, 0
					-- (Why the loop ran, each frame it did: a part polled every frame, a glow
					-- window open, or neither. And the glow hook's calls on held glows and the
					-- windows they opened: q3a80 had the new loop on 100% of frames.)
					local why = { always = 0, window = 0, neither = 0 }
					local counts = kept and kept.glowCounts or { calls = 0, opened = 0 }
					local calls0, opened0 = counts.calls, counts.opened
					local watch = CreateFrame("Frame")
					watch:SetScript("OnUpdate", function()
						frames = frames + 1
						if kept and kept.keeper:IsShown() then
							loopFrames = loopFrames + 1
							if next(kept.pollAlways) then
								why.always = why.always + 1
							elseif GetTime() < (kept.glowLatest or 0) then
								why.window = why.window + 1
							else
								why.neither = why.neither + 1
							end
						end
					end)
					local before = ns.lastProfile
					ns.StartProfile(15, true, false)
					r:Sleep(10)
					local summary = StopQuiet(before) or {}
					watch:SetScript("OnUpdate", nil)
					ns.perfOld = nil
					local got = { total = summary.total or 0, fps = summary.fps or 0,
						loopShare = frames > 0 and loopFrames / frames or 0 }
					for key, name in pairs(ROWS) do
						got[key] = 0
						for _, row in ipairs(summary.sections or {}) do
							if tostring(row.name) == name then got[key] = got[key] + (row.ms or 0) end
						end
					end
					-- (glows: polled only while a fade plays; the rest every frame.)
					local polled, glows = 0, 0
					for _, kind in pairs(kept and kept.polled or {}) do
						polled = polled + 1
						if kind == "glow" then glows = glows + 1 end
					end
					got.polled, got.glows, got.always = polled, glows, why.always
					r:Log(("%s: keeper loop %.4f ms a frame, on %.0f%% of frames; sweep %.4f; plate parts events %.4f; "
						.. "update tick %.4f; UpdatePlates %.4f; us %.4f ms a frame, %.0f fps; %d plates, %d parts polled "
						.. "(%d glows)"):format(label, got.keeper, got.loopShare * 100, got.sweep, got.events, got.tick,
						got.plates, got.total, got.fps, #(C_NamePlate.GetNamePlates() or {}), polled, glows)
					.. (" (%d every frame)"):format(polled - glows))
					r:Log(("  the loop's frames by why: a part polled every frame %d, a glow window open %d, neither %d; "
						.. "the glow hook: %d calls on held glows, %d windows opened"):format(why.always, why.window,
						why.neither, counts.calls - calls0, counts.opened - opened0))
					return got
				end
				r:Prompt("Hands off: standing still about 25 s.", nil, 30, nil, true)
				local old = Recorded("a old (ns.perfOld: every fix turned back)", { glowPoll = true, glowAnyCall = true, letGo = true,
					textWalk = true, fightRead = true, kindMemo = true, layoutOwner = true })
				local new = Recorded("b new")
				-- A fade the game plays, on one held glow's plate, standing (2026-12-06).
				-- Forever's source: a plate's threat highlight shows only in a party
				-- (GetAggroHighlightThreatSituation: nil when UnitInParty is false) and
				-- the flash only when your tanking flips against your role, so solo
				-- fights faded nothing (qddbd, q997f). The game's own options preview
				-- sets explicitThreatSituation / explicitAggroFlash, read before the
				-- party check: set here on one plate, the game's own functions called,
				-- its own fades played; our held alpha checked every frame, and the
				-- keeper's loop on while a fade plays, off once the window is over.
				-- (Fields on a game frame written from here: put back after; a
				-- BLOCKED line after the test would be this.)
				local forced
				for frame, kind in pairs(kept and kept.glowWindowed and kept.polled or {}) do
					local unitFrame = kind == "glow" and kept.heldOn[frame]
					if unitFrame and unitFrame.aggroHighlight and unitFrame.UpdateAggroHighlight and unitFrame.LoseAggroAnim
						and unitFrame.aggroFlash and not InCombatLockdown() then
						forced = unitFrame
						break
					end
				end
				if not forced then
					r:Log("NOT EXERCISED a forced fade: no held glow on a plate with the game's glow pieces")
				else
					local uf = forced
					local UpdateHighlight = _G.CompactUnitFrame_UpdateAggroHighlight
					local UpdateFlash = _G.CompactUnitFrame_UpdateAggroFlash
					local was = { uf.explicitThreatSituation, uf.displayAggroHighlight, uf.explicitAggroFlash,
						uf.displayAggroFlash }
					local parts = {}
					for frame, kind in pairs(kept.polled) do
						if kind == "glow" and kept.heldOn[frame] == uf then parts[#parts + 1] = frame end
					end
					local counts = kept.glowCounts or { calls = 0, opened = 0 }
					local function Phase(label, seconds, start)
						local p = { frames = 0, fading = 0, loopFading = 0, off = 0, offLongest = 0, loopAfter = 0, after = 0 }
						local offSince = {}
						local opened0 = counts.opened
						local watch = CreateFrame("Frame")
						watch:SetScript("OnUpdate", function()
							local now = GetTime()
							p.frames = p.frames + 1
							local fading = kept.GlowFading(uf)
							if fading then
								p.fading = p.fading + 1
								if kept.keeper:IsShown() then p.loopFading = p.loopFading + 1 end
							elseif now > (kept.glowLatest or 0) + 0.6 then
								-- (Past the window and the sweep: the loop should be off.)
								p.after = p.after + 1
								if kept.keeper:IsShown() then p.loopAfter = p.loopAfter + 1 end
							end
							for _, frame in ipairs(parts) do
								local alpha, want = frame:GetAlpha(), kept.held[frame]
								local secret = issecretvalue and issecretvalue(alpha)
								if not secret and want and math.abs(alpha - want) > 0.01 then
									p.off = p.off + 1
									offSince[frame] = offSince[frame] or now
									p.offLongest = math.max(p.offLongest, now - offSince[frame])
								else
									offSince[frame] = nil
								end
							end
						end)
						start()
						r:Sleep(seconds)
						watch:SetScript("OnUpdate", nil)
						p.opened = counts.opened - opened0
						r:Log(("  forced %s: %d frames, a fade playing on %d (the loop on %d of them), windows opened %d; "
							.. "after the window %d frames, the loop on %d; a held glow off ours %d part-frames, longest "
							.. "%.2f s"):format(label, p.frames, p.fading, p.loopFading, p.opened, p.after, p.loopAfter, p.off,
							p.offLongest))
						return p
					end
					-- (No pcall round it: r:Sleep yields, and a yield can't cross a pcall in
					-- Lua 5.1. An error leaves the fields set till the queue's /reload.)
					do
						uf.displayAggroHighlight = true
						UpdateHighlight(uf) -- (not shown yet: its state known, so the next fades)
						local fadeIn = Phase("highlight fade in (2 s)", 5, function()
							uf.explicitThreatSituation = 3
							UpdateHighlight(uf)
						end)
						local fadeOut = Phase("highlight fade out (2 s)", 5, function()
							uf.explicitThreatSituation = nil
							UpdateHighlight(uf)
						end)
						local flash = Phase("flash (0.5 s)", 4, function()
							uf.displayAggroFlash, uf.explicitAggroFlash = true, true
							UpdateFlash(uf)
							uf.explicitAggroFlash = nil
						end)
						for _, p in ipairs({ { "fade in", fadeIn }, { "fade out", fadeOut }, { "flash", flash } }) do
							local name, got = p[1], p[2]
							if got.fading == 0 then
								r:Log(("NOT EXERCISED the forced %s: the game played no fade"):format(name))
							else
								r:Verdict(got.opened > 0 and got.loopFading == got.fading, ("forced %s: a window opened (%d), the "
									.. "loop on every frame it played (%d of %d)"):format(name, got.opened, got.loopFading, got.fading))
								-- (Read in an OnUpdate whose order against the keeper's is not known: a
								-- frame off can be the read before the put back. The sweep's bound,
								-- as plateglowfight; the off count says which it is.)
								r:Verdict(got.offLongest <= 0.6, ("forced %s: our alpha kept on the glow while the game faded it "
									.. "(off %d part-frames, longest %.2f s)"):format(name, got.off, got.offLongest))
							end
							if got.after > 0 then
								r:Verdict(got.loopAfter == 0, ("forced %s: the loop off once the window was over (on %d of %d "
									.. "frames)"):format(name, got.loopAfter, got.after))
							end
						end
					end
					uf.explicitThreatSituation, uf.displayAggroHighlight, uf.explicitAggroFlash, uf.displayAggroFlash =
						was[1], was[2], was[3], was[4]
					pcall(UpdateHighlight, uf)
				end
				undoThreat()
				r:Log(("ANSWER the 12-06 plate fixes standing among plates: us %.4f -> %.4f ms a frame; keeper loop %.4f -> "
					.. "%.4f (on %.0f%% -> %.0f%% of frames); update tick %.4f -> %.4f; UpdatePlates %.4f -> %.4f"):format(
					old.total, new.total, old.keeper, new.keeper, old.loopShare * 100, new.loopShare * 100, old.tick, new.tick,
					old.plates, new.plates))
				-- (Threat glows are held only in or near a fight: none held, the keeper's
				-- loop isn't exercised and its verdicts would pass on two zeros. Run
				-- q5d6d, Stormwind, 40 plates, 0 polled: logged as not exercised.)
				if (old.polled or 0) == 0 and (new.polled or 0) == 0 then
					r:Log("NOT EXERCISED the keeper's glow window: no threat glow held in either window (a fight brings them)")
				else
					if kept and kept.glowWindowed then
						-- (q38de: the new window's glows still polled every frame, from the old.)
						r:Verdict(new.glows == new.polled and new.always == 0, ("Forever, new: every held glow polled only "
							.. "while it fades (%d of %d), the loop never on for a part polled every frame (%d frames)"):format(
							new.glows, new.polled, new.always))
						r:Verdict(new.loopShare <= old.loopShare, ("Forever: the keeper's loop on no more often (%.0f%% -> "
							.. "%.0f%% of frames)"):format(old.loopShare * 100, new.loopShare * 100))
					end
					r:Verdict(new.keeper <= old.keeper + 0.002, ("the keeper's loop no dearer: %.4f -> %.4f ms a frame"):format(
						old.keeper, new.keeper))
				end
				r:Verdict(true, ("ran both ways, no errors: us %.4f -> %.4f ms a frame"):format(old.total, new.total))
			end },
		-- The keeper's glow window in a fight (2026-12-06, row 56a): platereads ran
		-- standing (q5d6d) with no threat glow held, so the window went unproven.
		-- One short fight window, new code only (fights cost 20+ min: the "before"
		-- is history, q8ac9: the loop every frame while a glow was held, 0.011 ms):
		-- the share of frames the loop runs while glows are held, its ms, the windows
		-- the game's fades opened, and every held glow's alpha against ours each frame
		-- (a glow left off ours longer than the sweep's 0.5 s + a frame: FAIL).
		{ key = "plateglowfight", title = "the keeper's threat glow window in a fight (you start a fight among plates)",
			seconds = 60, say = "Start a fight with a mob or two among plates (any), CineMode on; keep fighting about 15 s.",
			run = function(r)
				local kept = ns.platePartsKept
				if not (kept and kept.glowUntil and kept.GlowStarted) then return r:Skip("the glow window isn't loaded (/reload)") end
				if not kept.glowWindowed then return r:Skip("not WoW Forever: glows polled every frame here, as before") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				-- (The Threat row off for the step: glows held in the fight, where the row
				-- showed them in q01f9.)
				local undoThreat = ThreatRowOff()
				if not InCombatLockdown() and not Within(r, 300, InCombatLockdown) then
					undoThreat()
					return r:Skip("no fight started in 5 minutes")
				end
				r:Sleep(1)
				-- (fadeFrames: frames a held glow's fade played, the only time the game
				-- moves its alpha. qddbd: 0 windows opened, so the window went unproven;
				-- and the kept.OpenGlow wrap missed the hook's opens, a local call.)
				local s = { frames = 0, glowFrames = 0, loopFrames = 0, off = 0, offLongest = 0, opened = 0, maxGlows = 0,
					fadeFrames = 0, hookOpened = 0 }
				local offSince = {}
				local Open = kept.OpenGlow
				kept.OpenGlow = function(...) s.opened = s.opened + 1 return Open(...) end
				local counts = kept.glowCounts or { calls = 0, opened = 0 }
				local opened0 = counts.opened
				local watch = CreateFrame("Frame")
				watch:SetScript("OnUpdate", function()
					local now = GetTime()
					s.frames = s.frames + 1
					local glows, fading = 0, false
					for frame, kind in pairs(kept.polled) do
						if kind == "glow" then
							glows = glows + 1
							local unitFrame = kept.heldOn[frame]
							if not fading and unitFrame and kept.GlowFading(unitFrame) then fading = true end
							local alpha, want = frame:GetAlpha(), kept.held[frame]
							local secret = issecretvalue and issecretvalue(alpha)
							if not secret and want and math.abs(alpha - want) > 0.01 then
								s.off = s.off + 1
								offSince[frame] = offSince[frame] or now
								s.offLongest = math.max(s.offLongest, now - offSince[frame])
							else
								offSince[frame] = nil
							end
						end
					end
					if glows > 0 then
						s.glowFrames = s.glowFrames + 1
						if kept.keeper:IsShown() then s.loopFrames = s.loopFrames + 1 end
					end
					s.maxGlows = math.max(s.maxGlows, glows)
					if fading then s.fadeFrames = s.fadeFrames + 1 end
				end)
				local before = ns.lastProfile
				ns.StartProfile(20, true, false)
				r:Sleep(15)
				local summary = StopQuiet(before) or {}
				watch:SetScript("OnUpdate", nil)
				kept.OpenGlow = Open
				s.hookOpened = counts.opened - opened0
				undoThreat()
				-- (Each plate's threat glows as they are now, still in the fight: their
				-- alpha and @ ours while held. q01f9 held none: why, from this.)
				for i, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
					if i > 4 then break end
					if plate.UnitFrame and ns.DescribePlateParts then
						local okD, text = pcall(ns.DescribePlateParts, plate.UnitFrame)
						local threat = okD and type(text) == "string" and text:match("Threat=[^,]*") or "?"
						r:Log(("  plate %d %s: %s"):format(i, tostring(plate.UnitFrame.unit), threat))
					end
				end
				local keeperMs = 0
				for _, row in ipairs(summary.sections or {}) do
					if tostring(row.name) == "Plate parts keeper" then keeperMs = keeperMs + (row.ms or 0) end
				end
				local share = s.glowFrames > 0 and s.loopFrames / s.glowFrames or 0
				r:Log(("in a fight %s: %d frames, glows held on %d (up to %d at once), the keeper's loop on %d of those "
					.. "(%.0f%%; before: every one, q8ac9), %.4f ms a frame; windows opened %d; a glow off ours %d glow-frames, "
					.. "longest %.2f s; us %.4f ms a frame, %.0f fps"):format(tostring(InCombatLockdown()), s.frames,
					s.glowFrames, s.maxGlows, s.loopFrames, share * 100, keeperMs, s.opened, s.off, s.offLongest,
					summary.total or 0, summary.fps or 0))
				if s.glowFrames == 0 then
					r:Log("NOT EXERCISED no threat glow held in the fight (the Threat part shown in fights, or no glow up)")
					return r:Verdict(true, "ran in a fight, no errors (no glow held: nothing to time)")
				end
				r:Log(("  a held glow's fade playing on %d frames; windows opened by the glow hook %d, by a first hold "
					.. "mid-fade %d"):format(s.fadeFrames, s.hookOpened, s.opened))
				if s.fadeFrames == 0 then
					r:Log("NOT EXERCISED the glow window: no held glow faded in the fight (the game never moved one's alpha)")
				else
					r:Verdict(s.hookOpened + s.opened > 0, ("a held glow's fade opened a window (%d frames fading, %d opened)")
						:format(s.fadeFrames, s.hookOpened + s.opened))
				end
				r:Verdict(share < 1, ("the keeper's loop not on every frame a glow is held: %.0f%% (before: 100%%)"):format(
					share * 100))
				r:Verdict(s.offLongest <= 0.6, ("no glow left off ours past the sweep: longest %.2f s"):format(s.offLongest))
			end },
		-- The Enemies in yd fade's enemy plates kept from events, and the yards
		-- rings after a bar slot's event, 2026-12-05 (fix cards Tools/audits/
		-- 2026-12-05-near-enemy-list.md and 2026-12-05-ring-slot-read.md).
		-- Wherever you are, standing still, the enemy kinds' own rows off (else
		-- the fade sleeps on them: nearshown): 8 s recorded the old way
		-- (ns.perfOld.nearList, ringSlot), 8 s the new, the plate list's reads
		-- (NearSync) counted against the plate and side events; in the new
		-- window, every second, the kept enemy list against the plates worked
		-- out afresh (a miss: a side changed with no event, not known before);
		-- then a yards ask after a bar slot's event, old vs new (Bench), and the
		-- slot events seen in play. Offline: Tools/offline/nearlistmatrix.lua,
		-- ringslotmatrix.lua, nearlistcost.lua.
		{ key = "nearlist", title = "Enemies in yd: enemy plates from events, and a bar slot's rings, old vs new",
			seconds = 40, handsOff = true,
			say = "Stand still out of a fight anywhere with nameplates in view (enemies' best); hands off about 35 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				local p = ns.plates
				if not (p and p.NearSync and p.nearEnemies) then return r:Skip("no event-kept enemy list in this copy") end
				r:Set("handlePlates", true)
				r:Set("plateAlwaysNearbyEnemies", true)
				for _, kind in ipairs({ "EnemyNPCs", "Enemies" }) do
					for _, row in ipairs({ "plateAlways", "plateInWorld", "plateCinematic", "plateCombat", "plateGroup",
						"plateCombatPvP" }) do
						r:Set(row .. kind, false)
					end
				end
				-- (The plate and side events, and the bar slots' events with their slots.)
				local seen = { added = 0, removed = 0, faction = 0, slots = 0, slotList = {}, slotKinds = 0 }
				local watch = CreateFrame("Frame")
				for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_FACTION",
					"ACTIONBAR_SLOT_CHANGED" }) do
					watch:RegisterEvent(event)
				end
				watch:SetScript("OnEvent", function(_, event, arg1)
					if event == "NAME_PLATE_UNIT_ADDED" then
						seen.added = seen.added + 1
					elseif event == "NAME_PLATE_UNIT_REMOVED" then
						seen.removed = seen.removed + 1
					elseif event == "UNIT_FACTION" then
						if arg1 == "player" or (type(arg1) == "string" and arg1:find("^nameplate")) then
							seen.faction = seen.faction + 1
						end
					else
						seen.slots = seen.slots + 1
						if seen.slotKinds < 12 and not seen.slotList[tostring(arg1)] then
							seen.slotList[tostring(arg1)] = true
							seen.slotKinds = seen.slotKinds + 1
						end
					end
				end)
				local syncs = 0
				local sync = p.NearSync
				p.NearSync = function(...)
					syncs = syncs + 1
					return sync(...)
				end
				-- (The enemy plates worked out afresh: unit -> kind.)
				local function Fresh()
					local fresh, count = {}, 0
					local own = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
					for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
						local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
						local kind = unit and plate ~= own and ns.PlateKind(unit)
						if kind == "EnemyNPCs" or kind == "Enemies" then fresh[unit], count = kind, count + 1 end
					end
					return fresh, count
				end
				local checks, misses, extras, wrong = 0, 0, 0, {}
				local function Compare()
					-- (Only between looks with nothing pending: a plate's event is
					-- read at the next look, up to 0.2 s on.)
					if p.nearSync or p.nearOff then return end
					local fresh = Fresh()
					checks = checks + 1
					for unit, kind in pairs(fresh) do
						if not p.nearEnemies[unit] or p.nearKinds[unit] ~= kind then
							misses = misses + 1
							if #wrong < 6 then wrong[#wrong + 1] = ("%s missed (%s, kept %s)"):format(unit, kind,
								tostring(p.nearKinds[unit])) end
						end
					end
					for unit in pairs(p.nearEnemies) do
						if not fresh[unit] then
							extras = extras + 1
							if #wrong < 6 then wrong[#wrong + 1] = ("%s kept, not an enemy now (%s)"):format(unit,
								tostring(ns.PlateKind(unit))) end
						end
					end
				end
				local _, enemies = Fresh()
				-- (No enemy plate up: both windows sleep and the list is never
				-- checked against anything. Run q3bf0, Ashenvale, 0 plates.)
				if enemies == 0 then
					local answer = r:WaitFor("Walk till hostile mobs' nameplates are in view (no fight), then stand still.",
						{ seconds = 120, check = function()
							local _, count = Fresh()
							if count > 0 then return "in view" end
						end })
					if answer ~= "in view" then
						p.NearSync = sync
						watch:UnregisterAllEvents()
						return r:Skip("no enemy nameplate came into view")
					end
					r:Sleep(2)
					_, enemies = Fresh()
				end
				r:Log(("plates up: %d, enemy plates %d"):format(#(C_NamePlate.GetNamePlates() or {}), enemies))
				r:Prompt("Hands off: standing still about 30 s.", nil, 35, nil, true)
				local function Recorded(label, old)
					ns.perfOld = old
					p.nearShown, p.nearAt, p.nearSync = nil, 0, true
					p.nearFrame:Show()
					r:Sleep(1)
					local before, events = ns.lastProfile, { seen.added, seen.removed, seen.faction }
					local syncsAt, readsAt, slotsAt = syncs, ns.ringCount and ns.ringCount.reads or 0, seen.slots
					ns.StartProfile(12, true, false)
					for _ = 1, 8 do
						r:Sleep(1)
						if not old then Compare() end
					end
					local summary = StopQuiet(before) or {}
					ns.perfOld = nil
					local fps, runs, ms, kb = summary.fps or 0, 0, 0, 0
					for _, row in ipairs(summary.sections or {}) do
						local name = tostring(row.name)
						if name:find("Enemies in yd fade", 1, true) and not name:find("loop woke", 1, true) then
							runs, ms, kb = runs + (row.calls or 0) * fps, ms + (row.ms or 0), kb + (row.kb or 0)
						end
					end
					local plateEvents = (seen.added - events[1]) + (seen.removed - events[2]) + (seen.faction - events[3])
					local out = { runs = runs, ms = ms, kb = kb, syncs = syncs - syncsAt, events = plateEvents,
						reads = (ns.ringCount and ns.ringCount.reads or 0) - readsAt, slots = seen.slots - slotsAt }
					r:Log(("%s: Enemies in yd fade %.1f runs a second, %.4f ms a frame, %.3f KB (profiler kb); "
						.. "plate list read %d times for %d plate/side events; rings read whole %d times for %d slot events; "
						.. "us %.4f ms a frame, %.0f fps"):format(label, runs, ms, kb, out.syncs, plateEvents, out.reads,
						out.slots, summary.total or 0, fps))
					return out
				end
				local old = Recorded("a old (list read every look; slot events read whole)", { nearList = true, ringSlot = true })
				local new = Recorded("b new (list from events; a slot event reads its slot)")
				p.NearSync = sync
				watch:UnregisterAllEvents()
				watch:SetScript("OnEvent", nil)
				r:Log(("ANSWER Enemies in yd fade, standing still: %.1f -> %.1f runs a second, %.4f -> %.4f ms a frame, "
					.. "plate list reads %d -> %d"):format(old.runs, new.runs, old.ms, new.ms, old.syncs, new.syncs))
				r:Log(("ANSWER kept enemy list vs worked out afresh: %d checks, %d missed, %d kept wrongly%s"):format(checks,
					misses, extras, #wrong > 0 and (": " .. table.concat(wrong, "; ")) or ""))
				local slots = {}
				for slot in pairs(seen.slotList) do slots[#slots + 1] = slot end
				table.sort(slots)
				r:Log(("ANSWER bar slot events in about 18 s of play: %d, slots %s; UNIT_FACTION on plates or you: %d")
					:format(seen.slots, #slots > 0 and table.concat(slots, ",") or "none", seen.faction))
				r:Verdict(checks > 0 and misses == 0 and extras == 0, ("the kept enemy list matched the plates: %d checks, "
					.. "%d missed, %d kept wrongly"):format(checks, misses, extras))
				r:Verdict(old.runs > 2 and new.syncs < old.syncs, ("enemy plates kept the fade looking (old %.1f runs a "
					.. "second), and the new way read the list less: %d -> %d"):format(old.runs, old.syncs, new.syncs))
				r:Verdict(new.syncs <= new.events + 1, ("new: the plate list read only after its events: %d reads for %d events"
					):format(new.syncs, new.events))
				-- A yards ask after a slot's event for a slot that didn't change
				-- (the common case: slot 1 as it is), old (a whole read) vs new.
				local ringsOf = ns.YardsRings and ns.YardsRings()
				local onEvent = ringsOf and ringsOf.watch and ringsOf.watch:GetScript("OnEvent")
				if onEvent then
					local unit = UnitExists("target") and "target" or "player"
					local function Ask() ns.UnitWithinYards(unit, 30) end
					local function SlotEvent() onEvent(ringsOf.watch, "ACTIONBAR_SLOT_CHANGED", 1) end
					local oldBench = Bench(r, "nearlist", "a yards ask after a bar slot's event, old (a whole read)", Ask,
						{ calls = 60, before = function() ns.perfOld = { ringSlot = true } SlotEvent() end })
					ns.perfOld = nil
					local newBench = Bench(r, "nearlist", "a yards ask after a bar slot's event, new (that slot alone)", Ask,
						{ calls = 60, before = function() ns.perfOld = nil SlotEvent() end })
					if oldBench and newBench then
						r:Log(("ANSWER a yards ask after a slot event: %.3f -> %.3f ms, %.3f -> %.3f KB a call"):format(
							oldBench.avg, newBench.avg, oldBench.kbCall, newBench.kbCall))
						r:Verdict(newBench.avg < oldBench.avg, ("a slot event's ask cheaper: %.3f -> %.3f ms"):format(
							oldBench.avg, newBench.avg))
					end
				end
			end },
		-- Every OnUpdate of ours set on a shown frame at rest, by name, 2026-12-03
		-- (reststill's rows "Frames.lua OnUpdate", Quest cam, the Camera speed
		-- watch ran every frame in run q4350; the bench can't make the game's
		-- state, so where each comes from was not known). Standing still, CineMode
		-- on then off: every frame (EnumerateFrames) whose own OnUpdate is set and
		-- that's shown, which runs it every frame, with its profiler name
		-- (ns.timedNames), its frame's name and where ns holds it; and what kept
		-- the speed watch and Quest cam up (their probes). Each window timed
		-- first (loopWindow.Run, 2026-12-05): every loop's ms a frame and KB a second.
		{ key = "restloops", title = "standing still: every OnUpdate of ours on a shown frame, by name, in CineMode and out",
			seconds = 30, handsOff = true, say = "Stand still out of a fight, mouse and keys untouched; about 25 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				-- (Where ns holds each frame, two levels down: built once a scan.)
				local function Paths()
					local at = {}
					local function IsFrame(v) return type(v) == "table" and type(v.GetObjectType) == "function" end
					for k, v in pairs(ns) do
						if IsFrame(v) then
							at[v] = at[v] or ("ns." .. tostring(k))
						elseif type(v) == "table" and k ~= "db" then
							for k2, v2 in pairs(v) do
								if IsFrame(v2) then at[v2] = at[v2] or ("ns." .. tostring(k) .. "." .. tostring(k2)) end
							end
						end
					end
					return at
				end
				local keptBy = {} -- [scan label] = parts the plate keeper held
				local function Scan(label)
					local at, names, ours, others = Paths(), ns.timedNames or {}, {}, 0
					local frame = EnumerateFrames()
					while frame do
						local ok, fn = pcall(function()
							if frame:IsForbidden() or not frame:IsVisible() then return nil end
							local meta = getmetatable(frame)
							local index = meta and meta.__index
							local get = type(index) == "table" and index.GetScript
								or type(index) == "function" and index(frame, "GetScript")
							return get and get(frame, "OnUpdate") -- (the game's own: not ns.TimedFile's, which hands back the handler)
						end)
						if ok and fn then
							local name = names[fn]
							if name or at[frame] then
								local okName, debugName = pcall(frame.GetDebugName, frame)
								ours[#ours + 1] = ("%s | frame %s | %s"):format(tostring(name or "? (not a timed wrapper)"),
									okName and tostring(debugName) or "?", at[frame] or "not on ns")
							else
								others = others + 1
							end
						end
						frame = EnumerateFrames(frame)
					end
					table.sort(ours)
					r:Log(("%s: %d OnUpdate(s) of ours on shown frames (%d others', the game's or addons')"):format(label,
						#ours, others))
					for _, line in ipairs(ours) do r:Log("    " .. line) end
					r:Log(("  speed watch: asleep %s, kept up by: %s"):format(
						tostring(ns.SpeedWatchAsleep and ns.SpeedWatchAsleep()),
						tostring(ns.SpeedWatchWhy and ns.SpeedWatchWhy() or "no probe")))
					r:Log(("  Quest cam: %s"):format(tostring(ns.QuestCamBusyWhy and ns.QuestCamBusyWhy() or "no probe")))
					-- (The plate parts keeper, 2026-12-05: q3015/q83ba had it running with
					-- CineMode off too, where the parts are left to the game. What it holds
					-- (each part's wanted and current alpha, its unit:part or "no plate",
					-- polled every frame or not) and how many plates are up.)
					local kept = ns.platePartsKept
					local okPlates, plates = pcall(C_NamePlate.GetNamePlates)
					-- (due: polled now. A threat glow on WoW Forever is polled only while
					-- the game fades it, 2026-12-06: its window open, glowUntil.)
					local polled, due, now = 0, 0, GetTime()
					for frame, kind in pairs(kept and kept.polled or {}) do
						polled = polled + 1
						local uf = kept.heldOn and kept.heldOn[frame]
						if kind == true or (uf and kept.glowUntil and (kept.glowUntil[uf] or 0) > now) then due = due + 1 end
					end
					-- (A window that closed this last moment: the loop hides at its next frame.)
					local justClosed = kept and kept.glowLatest and now - kept.glowLatest < 0.1 and now >= kept.glowLatest
					local count, lines = 0, ""
					if kept and kept.Describe then count, lines = kept.Describe() end
					-- (Held parts that aren't a plate's Level part: a plate look with its
					-- level off hides it in CineMode and out, by design (the user,
					-- 2026-12-06); every other part is the game's out of CineMode.)
					local levels, other = {}, 0
					for _, plate in ipairs(okPlates and type(plates) == "table" and plates or {}) do
						if plate.UnitFrame and ns.PlatePartFrames then
							for _, frame in ipairs(ns.PlatePartFrames(plate.UnitFrame, "Level")) do levels[frame] = true end
						end
					end
					for frame in pairs(kept and kept.held or {}) do
						if not levels[frame] then other = other + 1 end
					end
					keptBy[label] = { count = count, other = other, polled = polled, due = due, justClosed = justClosed,
						running = kept and kept.keeper and kept.keeper:IsShown() and true or false }
					r:Log(("  plate keeper: running %s, %d part(s) held (%d polled, %d of them now), %d plate(s) up: %s"):format(
						tostring(kept and kept.keeper and kept.keeper:IsShown()), count, polled, due,
						okPlates and type(plates) == "table" and #plates or -1, lines ~= "" and lines or "none"))
					r:Log(("  mouse: on the camera %s, pressed %s, mouselook %s, mouseover %s; the pad gate %s"):format(
						tostring(ns.IsMouseOnCamera and ns.IsMouseOnCamera()),
						tostring(ns.MouseCameraPressed and ns.MouseCameraPressed()),
						tostring(IsMouselooking and IsMouselooking()), tostring(UnitExists("mouseover")),
						tostring(ns.PadCameraLive and ns.PadCameraLive())))
					return ours
				end
				-- (Each window timed too, 2026-12-05: q3015 named the loops but gave
				-- no cost. loopWindow.Run: every loop of ours by ms a frame and KB a
				-- second, hooks and feature timers included; the scan after it says
				-- which of them sit on a shown frame.)
				if ns.loopAudit then return r:Skip("another loop measure is running") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local function Costs(window)
					local every = {}
					for _, row in ipairs(window.rows) do
						if row.label ~= LOOP_TICK and row.label ~= LOOP_STEPS and not row.dev and row.share >= 0.95 then
							every[#every + 1] = ("%s %.4f ms, %.2f KB/s"):format(row.label, row.msFrame, row.kbSecond)
						end
					end
					r:Log(("ANSWER %s: every frame: %s; the update tick %.4f ms a frame (%.0f%% of frames), %.2f KB/s; "
						.. "all our loops but the tick %.4f ms a frame, %.2f KB/s; us %s ms a frame, %.0f fps"):format(
						window.label, #every > 0 and table.concat(every, "; ") or "none", window.tick, window.tickShare * 100,
						window.tickKb, window.loopsMs, window.loopsKb, window.us and ("%.3f"):format(window.us) or "?",
						window.fps))
				end
				r:Prompt("Hands off: standing still about 25 s (CineMode on, then off).", nil, 30, nil, true)
				r:Sleep(2)
				local onCost = loopWindow.Run(r, "a CineMode on, timed", 6)
				Costs(onCost)
				local on = Scan("a CineMode on")
				local off, offCost
				if Cinematic_ToggleCineMode then
					Cinematic_ToggleCineMode()
					local snoozed = Within(r, 5, function() return not ns.lastCinematic end)
					ns.settleCheckSnoozed = snoozed or nil -- (cut short: putBack lets go of the snooze)
					if snoozed then
						r:Sleep(2)
						offCost = loopWindow.Run(r, "b CineMode off, timed", 6)
						Costs(offCost)
						off = Scan("b CineMode off")
						ns.settleCheckSnoozed = nil
						Cinematic_ToggleCineMode()
						Within(r, 5, function() return ns.lastCinematic end)
					else
						r:Log("CineMode didn't go off: the off scan left out")
					end
				end
				-- (Offline no frames run: nothing to judge.)
				if onCost.frames > 0 then
					r:Verdict(#onCost.rows > 0, ("CineMode on: the loops timed (%d rows over %d frames)"):format(#onCost.rows,
						onCost.frames))
				end
				if offCost and offCost.frames > 0 then
					r:Verdict(#offCost.rows > 0, ("CineMode off: the loops timed (%d rows over %d frames)"):format(
						#offCost.rows, offCost.frames))
				end
				-- (Outside CineMode the plate parts are the game's, but for a plate
				-- look's hidden level (by design): only Level parts held, none polled
				-- every frame. q265b: 18 held, all Level, 0 polled.)
				-- (The keeper's update loop only while a part is polled, 2026-12-06: q265b
				-- had it every frame for 18 Level parts, none polled. Its sweep: "Plate
				-- parts sweep", 2 a second on a timer, in the timed rows.)
				-- (2026-12-06: a held threat glow on Forever polled only while the game
				-- fades it: the loop runs only with a part due now.)
				for scanLabel, k in pairs(keptBy) do
					r:Verdict(k.running == (k.due > 0) or (k.running and k.justClosed), ("%s: the plate keeper's update loop "
						.. "runs only with a part polled now (running %s, %d polled, %d of them now, %d held)"):format(scanLabel,
						tostring(k.running), k.polled, k.due, k.count))
				end
				local offKept = off and keptBy["b CineMode off"]
				if offKept then
					r:Verdict(offKept.other == 0 and offKept.polled == 0, ("CineMode off: the plate parts keeper holds only "
						.. "Level parts, none polled (%d held, %d not Level, %d polled)"):format(offKept.count, offKept.other,
						offKept.polled))
				end
				r:Verdict(#on == 0, ("CineMode on: no OnUpdate of ours on a shown frame at rest (%d)"):format(#on))
				if off then
					r:Verdict(#off == 0, ("CineMode off: no OnUpdate of ours on a shown frame at rest (%d)"):format(#off))
				end
			end },
		-- The camera director's guard, 2026-12-03: run q9a59 had it alone at
		-- 0.035-0.044 ms a frame standing still, its steps 0.011. What of it:
		-- a each part it asks every frame, x60 one a frame (ns.Pace worked out
		-- afresh and kept, ns.NoteHeldCameraInput, ns.OrbitAsleep,
		-- ns.PlayingCameraScript), ms and KB a call; b standing still 8 s, the
		-- guard timed whole, and ns.Pace's fresh work counted by who paid for it
		-- (the guard, or the update tick / plate keeper after it): whether the
		-- guard's row is ns.Pace's, which the tick asks every frame anyway.
		{ key = "guardsplit", title = "the camera director's guard: its parts, and who pays for ns.Pace",
			seconds = 20, handsOff = true, say = "Stand still in CineMode, out of a fight; about 15 s. Hands off.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not (ns.Pace and ns.directorFrame and ns.NoteHeldCameraInput and ns.OrbitAsleep) then
					return r:Skip("the director or ns.Pace isn't loaded (Enable Cameras off?)")
				end
				local P = ns.Pace()
				local results = {}
				results.fresh = Bench(r, "guardpacefresh", "ns.Pace worked out afresh", ns.Pace,
					{ before = function() P.at = -1 end })
				results.kept = Bench(r, "guardpacekept", "ns.Pace kept (asked again the same frame)", ns.Pace,
					{ before = function() ns.Pace() end })
				-- (Since the guard fix, 2026-12-03: each old (ns.perfOld.guard: the
				-- gamepad CVar read every frame, the orbit's script read back) then new.)
				local OLD = { guard = true }
				ns.perfOld = OLD
				results.heldOld = Bench(r, "guardheldold", "ns.NoteHeldCameraInput, old", ns.NoteHeldCameraInput)
				results.orbitOld = Bench(r, "guardorbitold", "ns.OrbitAsleep, old", ns.OrbitAsleep)
				ns.perfOld = nil
				results.held = Bench(r, "guardheld", "ns.NoteHeldCameraInput", ns.NoteHeldCameraInput)
				results.orbit = Bench(r, "guardorbit", "ns.OrbitAsleep", ns.OrbitAsleep)
				if ns.PlayingCameraScript then
					results.script = Bench(r, "guardscript", "ns.PlayingCameraScript", ns.PlayingCameraScript)
				end
				-- (The orbit's kept answer matches its script: asleep exactly when no OnUpdate.)
				local truth = ns.orbitFrame and ns.orbitFrame:GetScript("OnUpdate") == nil
				r:Verdict(ns.OrbitAsleep() == truth, ("ns.OrbitAsleep's kept answer matches the orbit's script (%s, script "
					.. "says %s)"):format(tostring(ns.OrbitAsleep()), tostring(truth)))
				-- b: the guard whole, and ns.Pace's fresh work by who paid; old, then new.
				local director, pace = ns.directorFrame, ns.Pace
				local function Window(label, old)
				local m = { frames = 0, guardMs = 0, guardRuns = 0, inGuard = false, freshGuard = 0, freshGuardMs = 0,
					freshOther = 0, freshOtherMs = 0, label = label }
				ns.perfOld = old
				ns.perfPaceOrig = pace -- (putBack: a step cut short gets it back)
				ns.Pace = function(...)
					if P.at == GetTime() then return pace(...) end
					local t0 = debugprofilestop()
					local got = pace(...)
					local ms = debugprofilestop() - t0
					if m.inGuard then m.freshGuard, m.freshGuardMs = m.freshGuard + 1, m.freshGuardMs + ms
					else m.freshOther, m.freshOtherMs = m.freshOther + 1, m.freshOtherMs + ms end
					return got
				end
				-- (The director sets its script as it wakes: wrapped again each time,
				-- compared with what the frame holds after our SetScript, as otherloops'.)
				local orig, wrap, installed
				wrap = function(self, elapsed)
					m.inGuard = true
					local t0 = debugprofilestop()
					if orig ~= installed then orig(self, elapsed) end
					m.guardMs, m.guardRuns = m.guardMs + debugprofilestop() - t0, m.guardRuns + 1
					m.inGuard = false
				end
				local reader = CreateFrame("Frame")
				ns.perfLoopsReader = reader -- (putBack stops it)
				reader:SetScript("OnUpdate", function()
					m.frames = m.frames + 1
					local now = director:GetScript("OnUpdate")
					if now and now ~= installed and now ~= wrap then
						orig = now
						director:SetScript("OnUpdate", wrap)
						installed = director:GetScript("OnUpdate")
					end
				end)
				r:Sleep(8)
				reader:SetScript("OnUpdate", nil)
				ns.perfLoopsReader = nil
				ns.perfOld = nil
				ns.Pace, ns.perfPaceOrig = pace, nil
				if orig and director:GetScript("OnUpdate") == installed then director:SetScript("OnUpdate", orig) end
				local n = math.max(1, m.frames)
				m.guardFrame, m.paceFrame = m.guardMs / n, m.freshGuardMs / n
				r:Log(("b %s, standing still 8 s, %d frames: the guard %.4f ms a frame (%d runs); ns.Pace worked out afresh "
					.. "inside it %d times, %.4f ms a frame; elsewhere (the update tick, the plate keeper) %d times, %.4f ms a "
					.. "frame"):format(label, m.frames, m.guardFrame, m.guardRuns, m.freshGuard, m.paceFrame, m.freshOther,
					m.freshOtherMs / n))
				return m
				end
				local old = Window("old", OLD)
				local new = Window("new", nil)
				local function Ms(res) return res and ("%.4f"):format(res.avg) or "?" end
				r:Log(("ANSWER a call: ns.Pace afresh %s ms, kept %s, NoteHeldCameraInput %s (old %s), OrbitAsleep %s (old "
					.. "%s), PlayingCameraScript %s"):format(Ms(results.fresh), Ms(results.kept), Ms(results.held),
					Ms(results.heldOld), Ms(results.orbit), Ms(results.orbitOld), Ms(results.script)))
				r:Log(("ANSWER the guard %.4f ms a frame (old %.4f), of it ns.Pace's fresh work %.4f (old %.4f; the update "
					.. "tick asks it every frame anyway)"):format(new.guardFrame, old.guardFrame, new.paceFrame, old.paceFrame))
				local client, build = Client()
				Save({ step = "guardsplit", label = "camera director guard parts", at = time(), client = client, build = build,
					m = new, old = old })
				if new.frames > 0 then
					r:Verdict(new.guardRuns > 0, ("the guard timed: %d runs in %d frames"):format(new.guardRuns, new.frames))
				end
				-- (No time read (offline, the clock stands still): nothing to judge.)
				if old.guardFrame > 0 then
					r:Verdict(new.guardFrame - new.paceFrame < (old.guardFrame - old.paceFrame) * 0.7, ("the guard less "
						.. "ns.Pace: %.4f ms a frame, old %.4f"):format(new.guardFrame - new.paceFrame,
						old.guardFrame - old.paceFrame))
				end
			end },
		-- The camera director's guard at rest, 2026-12-03 (Camera/Director.lua):
		-- reststill (run qa976) had it on 36% of the frames out of CineMode with
		-- no wake noted, cause not known; and its rest stepped every quarter
		-- second for what had no event (now hooked or timed, a step a second for
		-- the rest). Standing still, CineMode on then off, each 6 s the old pace
		-- (ns.perfOld.directorQuiet), 6 s the new recorded; out of CineMode
		-- first 6 s with every rest fix turned back, as reststill's run before
		-- its recording. Each: the guard's runs, timer steps and decisions a
		-- second, every start by why, every frame awake by why (its own counts:
		-- stats.rest), stray runs; recorded, the pace's busy reasons too; what
		-- kept the orbit awake, once a second while it was.
		{ key = "guardrest", title = "the camera director's guard at rest: what kept it awake, its steps old vs new",
			seconds = 50, handsOff = true, say = "Stand still out of a fight, mouse and keys untouched; about 45 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local stats = ns.directorStats
				if not (stats and stats.rest and ns.DirectorLive) then
					return r:Skip("the director's rest counts aren't here (Cameras left out, or an older copy)")
				end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				r:Log(("director live %s, running %s; the pad gate %s; idleOrbitDelay %s"):format(tostring(ns.DirectorLive()),
					tostring(ns.DirectorRunning()), tostring(ns.PadCameraLive and ns.PadCameraLive()),
					tostring(ns.db.idleOrbitDelay)))
				-- (reststill's OLD: every rest fix's old way.)
				local OLD_ALL = { tickSleep = true, restSleep = true, speedWatch = true, watchEvents = true, cdmNumbers = true,
					flashTicker = true, targetTimer = true, nearEmpty = true, markSleep = true, nameScaleEmpty = true,
					directorSleep = true, shoulderSleep = true, selfSelectHooks = true, triggersTicker = true, padGate = true,
					cdmHooks = true, stacksSleep = true, glowEvents = true, manaCostWindow = true, rangeKick = true,
					combatTextEvents = true, serverHook = true, chatCopies = true, chatCopyButton = true,
					scriptWatcherWake = true }
				local rest = stats.rest
				local function Copy(map) local out = {} for k, v in pairs(map) do out[k] = v end return out end
				local function Diff(now, before)
					local parts, total = {}, 0
					for k, v in pairs(now) do
						local d = v - (before[k] or 0)
						if d > 0 then parts[#parts + 1], total = ("%s %d"):format(k, d), total + d end
					end
					table.sort(parts)
					return #parts > 0 and table.concat(parts, ", ") or "none", total
				end
				local function OrbitWhy()
					local o, s = ns.orbit or {}, ns.scene or {}
					return ("cam %s, level %s, back %s, returnPending %s, afkReturnDue %s, special %s, steering %s, idle %s, "
						.. "dead %s, taxi %s"):format(tostring(s.cam), tostring(o.level), tostring(o.back),
						tostring(o.returnPending), tostring(o.afkReturnDue), tostring(o.special), tostring(ns.mouseSteering),
						tostring(s.idle), tostring(s.dead), tostring(s.onTaxi))
				end
				local function Window(label, old, seconds, recorded)
					ns.perfOld = old
					r:Sleep(1)
					local b = { runs = rest.runs, timer = rest.timerSteps, sleeps = rest.sleeps, stray = rest.stray or 0,
						roused = Copy(rest.roused), awake = Copy(rest.awake), decides = stats.decides,
						tickChanges = stats.tickChanges }
					-- (The camera script watcher: decisions told, woken for, settled ones checked.)
					local told = ns.scriptWatcherDecided or { told = 0, checked = 0, woken = 0 }
					b.told, b.checked, b.woken = told.told, told.checked, told.woken
					local frames, orbitSeen, lastLook = 0, {}, 0
					local reader = CreateFrame("Frame")
					ns.perfLoopsReader = reader -- (putBack stops it)
					reader:SetScript("OnUpdate", function()
						frames = frames + 1
						local now = GetTime()
						if now - lastLook >= 1 and ns.OrbitAsleep and not ns.OrbitAsleep() then
							lastLook = now
							local why = OrbitWhy()
							orbitSeen[why] = (orbitSeen[why] or 0) + 1
						end
					end)
					local before, summary = ns.lastProfile, nil
					if recorded then ns.StartProfile(seconds + 5, true, false) end
					r:Sleep(seconds)
					if recorded then summary = StopQuiet(before) or {} end
					reader:SetScript("OnUpdate", nil)
					ns.perfLoopsReader = nil
					ns.perfOld = nil
					local runs, timer = rest.runs - b.runs, rest.timerSteps - b.timer
					local sleeps, stray = rest.sleeps - b.sleeps, (rest.stray or 0) - b.stray
					local roused = Diff(rest.roused, b.roused)
					local awake, awakeFrames = Diff(rest.awake, b.awake)
					local m = { label = label, frames = frames, runs = runs / seconds, timer = timer / seconds,
						decides = (stats.decides - b.decides) / seconds, sleeps = sleeps, stray = stray, awakeFrames = awakeFrames,
						balanced = runs == sleeps + awakeFrames, tickChanges = stats.tickChanges - b.tickChanges }
					r:Log(("%s, %d s, %d frames: the guard %.1f runs a second (%d rests, %d frames awake), timer steps %.1f a "
						.. "second, decisions %.1f a second, %d scene changes only a step saw; stray runs %d"):format(label,
						seconds, frames, m.runs, sleeps, awakeFrames, m.timer, m.decides, m.tickChanges, stray))
					m.watcherWoken = (told.woken - b.woken) / seconds
					r:Log(("%s: the camera script watcher told of %d decisions, woken for %.1f a second (%d settled ones "
						.. "checked here, settled)"):format(label, told.told - b.told, m.watcherWoken, told.checked - b.checked))
					r:Log(("  ANSWER %s: started by: %s"):format(label, roused))
					r:Log(("  ANSWER %s: awake frames by why: %s"):format(label, awake))
					for why, n in pairs(orbitSeen) do r:Log(("  ANSWER %s: orbit awake (%d s): %s"):format(label, n, why)) end
					if summary then
						local fps = summary.fps or 0
						local counts = {}
						for name, perFrame in pairs(summary.counts or {}) do
							if name:find("^director awake: ") or name:find("^loop woke: Camera director")
								or name:find("^loop woke: Camera script watcher") or name:find("^tick busy: ") then
								counts[#counts + 1] = ("%s %.1f/s"):format(name, perFrame * fps)
							end
						end
						table.sort(counts)
						for _, line in ipairs(counts) do r:Log("    recorded: " .. line) end
						for _, row in ipairs(summary.sections or {}) do
							local name = tostring(row.name)
							if name == "Camera director guard" or name == "Camera/Director.lua timer" or name == "Camera director"
								or name == "Camera script watcher" then
								r:Log(("    recorded: %s %.1f runs a second, %.4f ms a frame"):format(name, (row.calls or 0) * fps,
									row.ms or 0))
							end
						end
					end
					return m
				end
				r:Prompt("Hands off: standing still about 45 s (CineMode on, then off).", nil, 50, nil, true)
				r:Sleep(1.5)
				local res = {}
				-- (Old pace: the rest's quarter-second step, the watcher woken on every decision.)
				local OLD_PACE = { directorQuiet = true, scriptWatcherWake = true }
				res.onOld = Window("a CineMode on, old pace", OLD_PACE, 6)
				res.onNew = Window("a CineMode on, new", nil, 6, true)
				local snoozed = false
				if Cinematic_ToggleCineMode then
					Cinematic_ToggleCineMode()
					snoozed = Within(r, 5, function() return not ns.lastCinematic end)
					ns.settleCheckSnoozed = snoozed or nil -- (cut short: putBack lets go of the snooze)
					r:Sleep(2.5) -- (its fade done)
				end
				if snoozed then
					res.offAll = Window("b CineMode off, every rest fix turned back (as reststill)", OLD_ALL, 6)
					res.offOld = Window("b CineMode off, old pace", OLD_PACE, 6)
					res.offNew = Window("b CineMode off, new", nil, 8, true)
					ns.settleCheckSnoozed = nil
					Cinematic_ToggleCineMode()
					Within(r, 5, function() return ns.lastCinematic end)
				else
					r:Log("CineMode didn't go off: the off windows left out")
				end
				local client, build = Client()
				Save({ step = "guardrest", label = "camera director guard at rest", at = time(), client = client, build = build,
					onOld = res.onOld, onNew = res.onNew, offAll = res.offAll, offOld = res.offOld, offNew = res.offNew })
				for _, pair in ipairs({ { "on", res.onOld, res.onNew }, { "off", res.offOld, res.offNew } }) do
					local which, old, new = pair[1], pair[2], pair[3]
					if old and new then
						r:Log(("ANSWER CineMode %s at rest, old -> new: guard %.1f -> %.1f runs a second, timer steps %.1f -> %.1f, "
							.. "decisions %.1f -> %.1f"):format(which, old.runs, new.runs, old.timer, new.timer, old.decides,
							new.decides))
						r:Log(("ANSWER CineMode %s at rest: the camera script watcher woken %.1f -> %.1f a second"):format(which,
							old.watcherWoken or 0, new.watcherWoken or 0))
						r:Verdict((new.watcherWoken or 0) <= 0.5, ("CineMode %s: the camera script watcher hardly woken at rest "
							.. "(%.1f a second; old %.1f, was 4.5 on / 5.6 off in qa976)"):format(which, new.watcherWoken or 0,
							old.watcherWoken or 0))
						-- (Awake frames: a reason of the game's (the mouse, a fade): the timer's pace judged only at rest.)
						if new.awakeFrames < new.frames * 0.1 then
							r:Verdict(new.timer <= 1.5, ("CineMode %s: the rest's steps about once a second (%.1f a second; old "
								.. "pace %.1f)"):format(which, new.timer, old.timer))
						else
							r:Log(("CineMode %s: awake %d of %d frames (named above): the timer's pace not judged"):format(which,
								new.awakeFrames, new.frames))
						end
					end
				end
				for _, m in pairs(res) do
					r:Verdict(m.stray == 0 and m.balanced, ("%s: every guard run rested or was counted awake by why, no stray "
						.. "runs (stray %d)"):format(m.label, m.stray))
				end
			end },
		-- The cameras' setting writes, /perf 2026-12-06 (card
		-- Tools/audits/2026-12-06-camera-writes.md; offline
		-- Tools/offline/camwrites.lua). Each SetCVar costs the game, and each
		-- of ours woke the update tick's second half, the director, the
		-- Shoulder Cam's self select and its resting driver. Here: a write's
		-- cost by kind, as someone else's (ours wake) and as ours (noted:
		-- skipped); then the run camera old against new.
		{ key = "camwrites", title = "the cameras' setting writes: a write's cost, the run camera old against new",
			seconds = 60, handsOff = true, say = "Stand still out of a fight, mouse and keys untouched; about 55 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not (ns.PlayCameraScript and ns.CameraScriptToPlay and ns.StopCameraScript and ns.IsOwnCameraWrite) then
					return r:Skip("the camera scripts or ns.IsOwnCameraWrite aren't here (Cameras left out, or an older copy)")
				end
				r:Log(("CineMode %s, Shoulder Cam %s, director live %s"):format(tostring(ns.lastCinematic),
					tostring(ns.db.shoulderCam), tostring(ns.DirectorLive and ns.DirectorLive())))
				r:Prompt("Hands off: standing still about 55 s (the camera moves by itself).", nil, 60, nil, true)
				-- 1. One write's cost: 20 writes between yours and yours + a step,
				-- then yours put back. Noted as ours: our listeners skip it.
				local costs = {}
				local function WriteCost(cvar, step, ours)
					local yours = GetCVar(cvar)
					if yours == nil or tonumber(yours) == nil then return nil end
					local other = ("%.3f"):format(tonumber(yours) + step)
					local total, worst = 0, 0
					for i = 1, 20 do
						local value = i % 2 == 1 and other or yours
						if ours then ns.NoteOwnCameraWrite(cvar, value) end
						local t = debugprofilestop()
						SetCVar(cvar, value)
						local ms = debugprofilestop() - t
						total, worst = total + ms, math.max(worst, ms)
					end
					SetCVar(cvar, yours)
					return total / 20, worst
				end
				local kinds = { { "cameraYawMoveSpeed", 1, "a turn speed" }, { "cameraZoomSpeed", 1, "the zoom speed" } }
				if ns.db.shoulderCam then
					kinds[#kinds + 1] = { "test_cameraTargetFocusEnemyStrengthYaw", 0.05, "a Shoulder Cam turn strength" }
				else
					r:Log("Shoulder Cam off: its turn strength's write not timed (an experimental setting, written only with it on)")
				end
				for _, kind in ipairs(kinds) do
					local theirs, theirsWorst = WriteCost(kind[1], kind[2], false)
					r:Sleep(0.5)
					local ours, oursWorst = WriteCost(kind[1], kind[2], true)
					r:Sleep(0.5)
					if theirs then
						costs[kind[1]] = { theirs = theirs, ours = ours }
						r:Log(("ANSWER a write of %s (%s): %.3f ms (worst %.2f) as someone else's, %.3f ms (worst %.2f) as ours"):format(
							kind[3], kind[1], theirs, theirsWorst, ours or 0, oursWorst or 0))
					else
						r:Log(("%s: no number to write (%s)"):format(kind[1], tostring(GetCVar(kind[1]))))
					end
				end
				-- 2. The run camera played, old and new, recorded.
				local function Window(label, old)
					ns.perfOld = old
					local started, why = ns.PlayCameraScript(ns.CameraScriptToPlay("run"))
					r:Sleep(1)
					local playing = ns.PlayingCameraScript() ~= nil
					r:Log(("%s: PlayCameraScript gave %s %s; playing after 1 s %s"):format(label, tostring(started),
						tostring(why), tostring(playing)))
					local before = ns.lastProfile
					local decides = ns.directorStats and ns.directorStats.decides or 0
					ns.StartProfile(17, true, false)
					TurnStart()
					r:Sleep(12)
					local f = TurnStop(r, label)
					local summary = StopQuiet(before) or {}
					if f then f.decides = ((ns.directorStats and ns.directorStats.decides or 0) - decides) / 12 end
					ns.StopCameraScript()
					ns.perfOld = nil
					r:Sleep(2) -- (the speeds put back)
					if not (f and playing) then
						r:Log(label .. ": the run camera didn't play (" .. tostring(playing) .. ")")
						return nil
					end
					local fps = summary.fps or f.fps
					local counts = {}
					f.restRuns, f.directorWakes = 0, 0
					for name, perFrame in pairs(summary.counts or {}) do
						if name:find("^tick rest ran: ") then f.restRuns = f.restRuns + perFrame * fps end
						if name:find("^loop woke: Camera director") or name:find("^director awake: ") then
							f.directorWakes = f.directorWakes + perFrame * fps
						end
						if name:find("^tick rest ran: ") or name:find("^loop woke: ") or name:find("^director awake: ") then
							counts[#counts + 1] = ("%s %.1f/s"):format(name, perFrame * fps)
						end
					end
					table.sort(counts)
					for _, line in ipairs(counts) do r:Log("    recorded: " .. line) end
					-- (The director's guard: its runs a second and ms a frame, 2026-12-06.)
					f.guardRuns, f.guardMs = 0, 0
					for _, row in ipairs(summary.sections or {}) do
						if tostring(row.name) == "Camera director guard" then
							f.guardRuns, f.guardMs = (row.calls or 0) * fps, row.ms or 0
						end
					end
					r:Log(("ANSWER %s: speed writes %.1f a second, our %.3f ms a frame, the tick's second half %.1f runs a "
						.. "second, the director woken or awake %.1f a second; its guard %.1f runs a second, %.4f ms a frame; "
						.. "decisions %.1f a second"):format(label, f.cvars, f.ours, f.restRuns, f.directorWakes, f.guardRuns,
						f.guardMs, f.decides or 0))
					return f
				end
				local old = Window("run camera, old (5% alone, every write wakes, the guard awake)",
					{ scriptMinStep = true, ownCameraWake = true, directorScriptRest = true })
				-- (The 12-06 writes fixes as they are, the guard awake every frame as before: the guard's own share.)
				local guardOld = Window("run camera, the guard awake as before", { directorScriptRest = true })
				local new = Window("run camera, new", nil)
				local client, build = Client()
				Save({ step = "camwrites", label = "the cameras' setting writes", at = time(), client = client, build = build,
					costs = costs, old = old, guardOld = guardOld, new = new })
				if guardOld and new then
					r:Log(("ANSWER the guard while the run camera plays, awake -> resting: %.1f -> %.1f runs a second, %.4f -> "
						.. "%.4f ms a frame, decisions %.1f -> %.1f a second, ours %.3f -> %.3f ms a frame"):format(
						guardOld.guardRuns, new.guardRuns, guardOld.guardMs, new.guardMs, guardOld.decides or 0, new.decides or 0,
						guardOld.ours, new.ours))
					r:Verdict(guardOld.guardRuns > 0 and new.guardRuns * 2 <= guardOld.guardRuns, ("the guard rests while a script plays (%.1f runs a "
						.. "second, was %.1f)"):format(new.guardRuns, guardOld.guardRuns))
					r:Verdict(math.abs((new.decides or 0) - (guardOld.decides or 0)) <= 2, ("the director decides at the "
						.. "same pace (%.1f a second, was %.1f)"):format(new.decides or 0, guardOld.decides or 0))
				end
				if old and new then
					r:Log(("ANSWER run camera old -> new: writes %.1f -> %.1f a second, ours %.3f -> %.3f ms a frame, the tick's "
						.. "second half %.1f -> %.1f runs a second"):format(old.cvars, new.cvars, old.ours, new.ours, old.restRuns,
						new.restRuns))
					r:Verdict(new.cvars < old.cvars, ("the run camera writes less (%.1f a second, was %.1f)"):format(new.cvars,
						old.cvars))
					r:Verdict(new.restRuns <= old.restRuns, ("the tick's second half runs no more (%.1f a second, was %.1f)"):format(
						new.restRuns, old.restRuns))
				else
					r:Fail("a window didn't play the run camera: nothing compared")
				end
			end },
		-- The director's guard while a camera of ours plays (the orbit awake,
		-- stepping the director every frame itself), 2026-12-07 (ledger row 61;
		-- offline camerarestmatrix cell 20). The AFK camera started by setting
		-- the standing-still time back; then 3 pairs of 4 s windows recorded,
		-- the guard awake beside the orbit as before
		-- (ns.perfOld.directorOrbitRest) against it resting on its timer: its
		-- runs a second and ms a frame, our ms a frame, the game's figure,
		-- decisions a second, frames the orbit slept.
		{ key = "orbitguard", title = "the camera director's guard while the AFK camera plays, old against new",
			seconds = 45, handsOff = true,
			say = "Stand still in CineMode, out of a fight, mouse and keys untouched; the test starts the AFK camera "
				.. "(about 40 s). Hands off.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local stats = ns.directorStats
				if not (stats and stats.rest and ns.OrbitAsleep and ns.DirectorOrbitSlept) then
					return r:Skip("the director's orbit rest isn't here (Cameras left out, or an older copy)")
				end
				r:Prompt("Hands off: the AFK camera starts, about 40 s.", nil, 45, nil, true)
				r:Set("idleOrbit", true)
				-- (Started as the Cameras page's Test button does (CameraTests.lua): the
				-- key binding's way, whatever Stand still is set to. Run qa1b8: Stand
				-- still not set to the AFK camera, so standing still never ran it.)
				local afk = ns.CAMERA_TESTS and ns.CAMERA_TESTS["AFK Cam"]
				if not afk then return r:Skip("the AFK camera's test start isn't here (an older copy)") end
				-- (And ns.cameraTesting, as the Test button's runner sets it: run qb20d,
				-- the standing-still timer stopped afresh every update (still 0.08 s),
				-- ns.stillPausedBy logged below. The runner's own 15 s limit is too short
				-- here: set by hand, put back at the end and by putBack.)
				ns.cameraTesting, ns.perfCameraTesting = true, true
				-- (The kit keeps the standing-still timer fresh each second, so no AFK camera
				-- starts under a test: let go for this step. Runs qa1b8, qb20d, qf1ad.)
				r.afkAllowed = true
				-- (Our cameras play as their scripts (CameraScripts.lua ns.ScriptBuiltInsOn), the AFK
				-- one too, and a script's camera leaves the orbit asleep (Camera.lua ns.OrbitQuiet): run
				-- q4345, cam idle, orbit asleep. The orbit's own AFK camera only with the dev copy's
				-- switch off, /cine script builtins: r:Set, put back by the kit.)
				r:Set("scriptBuiltIns", false)
				local pausedBy = {}
				local started = afk.start()
				local up = started and Within(r, 8, function()
					local why = ns.stillPausedBy
					if why then pausedBy[why] = (pausedBy[why] or 0) + 1 end
					return not ns.OrbitAsleep() and ns.scene and ns.scene.idle
				end)
				local paused = {}
				for why, n in pairs(pausedBy) do paused[#paused + 1] = ("%s x%d"):format(tostring(why), n) end
				r:Log(("AFK camera: started %s, cam %s, idle %s, orbit awake %s, manual %s, still %s, Calm Timer over %s, "
					.. "paused by %s, window pauses %s, NPC window %s, menu window %s, moving %s, mouse on the camera %s"):format(
					tostring(started), tostring(ns.scene and ns.scene.cam), tostring(ns.scene and ns.scene.idle),
					tostring(not ns.OrbitAsleep()), tostring(ns.manualCam), tostring(ns.stillSince and GetTime() - ns.stillSince),
					tostring(ns.CombatWaitOver and ns.CombatWaitOver("idle", GetTime())),
					#paused > 0 and table.concat(paused, ", ") or "nothing",
					tostring(ns.WindowPausesCams and ns.WindowPausesCams()), tostring(ns.NPCWindowOpen and ns.NPCWindowOpen()),
					tostring(ns.MenuWindowOpen and ns.MenuWindowOpen()), tostring(ns.playerMoving),
					tostring(ns.IsMouseOnCamera and ns.IsMouseOnCamera())))
				r:Log(("AFK camera: built-ins as scripts %s, a script playing %s (%s)"):format(
					tostring(ns.ScriptBuiltInsOn and ns.ScriptBuiltInsOn()), tostring(ns.PlayingCameraScript() ~= nil),
					tostring(ns.PlayingCameraKey and ns.PlayingCameraKey(true))))
				if not up then
					afk.stop()
					ns.cameraTesting, ns.perfCameraTesting = false, nil
					return r:Fail("the AFK camera didn't start (named above): nothing measured")
				end
				r:Sleep(2)
				local rest = stats.rest
				local function Window(label, old)
					ns.perfOld = old
					r:Sleep(1.2) -- (the guard takes up the pace: at its next timer step at most)
					local b = { runs = rest.runs, timer = rest.timerSteps, decides = stats.decides,
						awake = rest.awake["orbit awake"] or 0 }
					local frames, asleep = 0, 0
					local reader = CreateFrame("Frame")
					ns.perfLoopsReader = reader -- (putBack stops it)
					reader:SetScript("OnUpdate", function()
						frames = frames + 1
						if ns.OrbitAsleep() then asleep = asleep + 1 end
					end)
					local before = ns.lastProfile
					ns.StartProfile(9, true, false)
					r:Sleep(4)
					local summary = StopQuiet(before) or {}
					reader:SetScript("OnUpdate", nil)
					ns.perfLoopsReader = nil
					ns.perfOld = nil
					local secs = summary.seconds or 4
					local fps = summary.fps or 0
					local m = { label = label, frames = frames, asleep = asleep, runs = (rest.runs - b.runs) / secs,
						timer = (rest.timerSteps - b.timer) / secs, decides = (stats.decides - b.decides) / secs,
						awake = (rest.awake["orbit awake"] or 0) - b.awake, guardRuns = 0, guardMs = 0, timerMs = 0,
						ours = summary.total or 0, game = summary.game and summary.game.addon }
					for _, row in ipairs(summary.sections or {}) do
						local name = tostring(row.name)
						if name == "Camera director guard" then m.guardRuns, m.guardMs = (row.calls or 0) * fps, row.ms or 0 end
						if name == "Camera/Director.lua timer" then m.timerMs = row.ms or 0 end
					end
					r:Log(("%s, %.1f s, %d frames (orbit asleep %d): the guard %.1f runs a second (%d frames awake for the "
						.. "orbit), timer steps %.1f a second, decisions %.1f a second; recorded: guard %.1f runs a second, "
						.. "%.4f ms a frame, its timer %.4f ms a frame; ours %.3f ms a frame, the game's %s"):format(label, secs,
						frames, asleep, m.runs, m.awake, m.timer, m.decides, m.guardRuns, m.guardMs, m.timerMs, m.ours,
						m.game and ("%.3f"):format(m.game) or "n/a"))
					return m
				end
				local sides = { old = {}, new = {} }
				for i = 1, 3 do
					sides.old[i] = Window(("old %d (the guard awake beside the orbit)"):format(i), { directorOrbitRest = true })
					sides.new[i] = Window(("new %d (the guard on its timer)"):format(i), nil)
				end
				afk.stop()
				ns.cameraTesting, ns.perfCameraTesting = false, nil
				local function Mean(list, field)
					local sum, n = 0, 0
					for _, m in ipairs(list) do
						if m[field] then sum, n = sum + m[field], n + 1 end
					end
					return n > 0 and sum / n or 0
				end
				local function Sum(list, field)
					local sum = 0
					for _, m in ipairs(list) do sum = sum + (m[field] or 0) end
					return sum
				end
				local o, n = {}, {}
				for _, f in ipairs({ "runs", "decides", "guardRuns", "guardMs", "timerMs", "ours", "game" }) do
					o[f], n[f] = Mean(sides.old, f), Mean(sides.new, f)
				end
				local slept = Sum(sides.old, "asleep") + Sum(sides.new, "asleep")
				r:Log(("ANSWER the guard while the AFK camera plays, old -> new (3 x 4 s each): %.1f -> %.1f runs a second, "
					.. "%.4f -> %.4f ms a frame (its timer %.4f -> %.4f), decisions %.1f -> %.1f a second, ours %.3f -> %.3f ms "
					.. "a frame, the game's %.3f -> %.3f"):format(o.guardRuns, n.guardRuns, o.guardMs, n.guardMs, o.timerMs,
					n.timerMs, o.decides, n.decides, o.ours, n.ours, o.game, n.game))
				local client, build = Client()
				Save({ step = "orbitguard", label = "the director's guard while the AFK camera plays", at = time(),
					client = client, build = build, old = sides.old, new = sides.new })
				r:Verdict(slept == 0, ("the AFK camera played through every window (orbit asleep %d frames)"):format(slept))
				r:Verdict(o.guardRuns > 0 and n.guardRuns * 4 <= o.guardRuns, ("the guard rests while the orbit steps the "
					.. "director (%.1f runs a second, was %.1f)"):format(n.guardRuns, o.guardRuns))
				r:Verdict(Sum(sides.new, "awake") == 0, ("no guard frame awake for the orbit, new (%d)"):format(
					Sum(sides.new, "awake")))
				r:Verdict(math.abs(n.decides - o.decides) <= 2, ("the director decides at the same pace (%.1f a second, was "
					.. "%.1f)"):format(n.decides, o.decides))
				r:Verdict(n.guardMs + n.timerMs <= o.guardMs + o.timerMs, ("the guard costs no more (%.4f ms a frame, was "
					.. "%.4f)"):format(n.guardMs + n.timerMs, o.guardMs + o.timerMs))
			end },
		-- The profiler's "(not timed)", 2026-12-03 (Modules.lua ns.TimedFile: a
		-- file's plain frames' events and scripts, hooks and timers timed as
		-- "<file> <EVENT>", "<file> hook <name>", "<file> timer"...). 30 s after
		-- the UI loaded (login builds left out), a normal recording standing still
		-- 30 s, then 30 s of a fight you start: each with the game's figure, ours,
		-- what's left not timed, its frames over 1 and 3 ms, and the top rows the
		-- new labels name (sections, and parts under older ones).
		{ key = "untimed", title = "what the profiler's \"(not timed)\" is: standing still, then in a fight",
			seconds = 75,
			say = "Stand still out of a fight, hands off about 30 s; then start a fight (a training dummy or any mob) "
				.. "and leave it to auto attack.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first (the fight comes last)") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.TimedFile then return r:Skip("ns.TimedFile isn't loaded (/reload)") end
				local since = GetTime() - (ns.profilerLoadedAt or 0)
				if since < 30 then
					r:Prompt("Hands off: waiting for the UI's first 30 s to pass (its builds left out).", nil, 30 - since, nil, true)
					r:Sleep(30 - since)
				end
				-- (A new label: "<file>.lua " then the event, script, hook or timer.
				-- ns.ProfiledLoop's are "loop File.lua:line", older ones plain words.)
				local function New(name)
					return name:find("^[%w_/]+%.lua ") ~= nil
				end
				local function Window(label, seconds)
					local before = ns.lastProfile
					ns.StartProfile(seconds + 10, true)
					r:Sleep(seconds)
					local p = StopQuiet(before) or {}
					local game = p.game and p.game.addon
					local frames = math.max(1, (p.fps or 0) * (p.seconds or 0))
					local counts = p.counts or {}
					local result = { label = label, seconds = p.seconds, fps = p.fps, ours = p.total, game = game,
						untimed = game and p.total and game - p.total, overhead = p.overhead,
						over1 = counts["not timed: frames with over 1 ms"], over3 = counts["not timed: frames with over 3 ms"],
						fight = InCombatLockdown(), rows = {} }
					-- (Every row a new label names: a section, or a part under an older one.)
					local newMs = 0
					for _, row in ipairs(p.sections or {}) do
						-- (An old label under a new one: a wrapper of timed code taken as untimed.
						-- Run qbe98: the Update tick under "Core.lua OnUpdate".)
						if row.name == "Update tick" then result.tickSection = true end
						if New(row.name) then
							for _, child in ipairs(row.children or {}) do
								if not New(child.name) and child.ms > row.ms * 0.5 and row.ms > 0.01 then
									result.wrapsOld = (result.wrapsOld and (result.wrapsOld .. ", ") or "")
										.. row.name .. " > " .. child.name
								end
							end
						end
						if New(row.name) then
							result.rows[#result.rows + 1] = { name = row.name, ms = row.ms, calls = row.calls, worst = row.worst }
							newMs = newMs + row.ms
						else
							for _, child in ipairs(row.children or {}) do
								if New(child.name) then
									result.rows[#result.rows + 1] = { name = child.name, under = row.name, ms = child.ms,
										calls = child.calls, worst = child.worst }
								end
							end
						end
					end
					table.sort(result.rows, function(a, b) return a.ms > b.ms end)
					result.newMs = newMs
					local function Ms(v) return v and ("%.3f"):format(v) or "?" end
					r:Log(("%s: the game %s ms a frame, ours %s, not timed %s (frames over 1 ms %s a frame, over 3 ms %s), "
						.. "%.0f fps, %d frames; the new labels' sections %s ms a frame"):format(label, Ms(game), Ms(p.total),
						Ms(result.untimed), Ms(result.over1), Ms(result.over3), p.fps or 0, frames, Ms(newMs)))
					for i, row in ipairs(result.rows) do
						if i > 20 then break end
						r:Log(("  %s: %s ms a frame, %.2f calls a frame, worst %.2f ms%s"):format(row.name, Ms(row.ms),
							row.calls or 0, row.worst or 0, row.under and (" (under " .. row.under .. ")") or ""))
					end
					return result
				end
				r:Prompt("Hands off: standing still, recorded 30 s.", nil, 30, nil, true)
				local still = Window("a standing still", 30)
				r:Prompt("Your turn. Start a fight (a training dummy or any mob), then hands off: auto attack keeps it going.")
				local fight
				if Within(r, 300, InCombatLockdown) then
					r:Prompt("Hands off: the fight recorded 30 s.", nil, 33, nil, true)
					r:Sleep(2) -- (its fade in done)
					fight = Window("b in a fight", 30)
				else
					r:Log("no fight started in 5 minutes: the fight window left out")
				end
				local client, build = Client()
				Save({ step = "untimed", label = "what (not timed) is", at = time(), client = client, build = build,
					still = still, fight = fight })
				for _, w in ipairs({ still, fight }) do
					r:Log(("ANSWER %s: not timed %s ms a frame (the game %s, ours %s); the new labels %s ms a frame"):format(
						w.label, w.untimed and ("%.3f"):format(w.untimed) or "?", w.game and ("%.3f"):format(w.game) or "?",
						w.ours and ("%.3f"):format(w.ours) or "?", ("%.3f"):format(w.newMs or 0)))
				end
				r:Verdict(#still.rows > 0, ("the new labels name rows standing still: %d"):format(#still.rows))
				for _, w in ipairs({ still, fight }) do
					r:Verdict(w.tickSection == true, ("%s: \"Update tick\" a section of its own"):format(w.label))
					r:Verdict(w.wrapsOld == nil, ("%s: no new label holding an old one's time (%s)"):format(w.label,
						w.wrapsOld or "none"))
				end
				if fight then
					r:Verdict(#fight.rows > 0, ("the new labels name rows in a fight: %d"):format(#fight.rows))
				end
			end },
		-- What the profiler's "not timed" is made of, 2026-12-07 (the user: "Not
		-- timed by anything - what?"; recording forever-1796662394: the game 0.345
		-- ms a frame, our rows 0.309). Standing still, hands off, each suspect
		-- measured apart by the game's own figure (C_AddOnProfiler LastTime, read
		-- each frame by a reader whose own time is taken out): the test's box and
		-- the queue panel (W0 against W1), the profiler itself (on against off), a
		-- section's bookkeeping outside its own time (a burst of wrapped no-op
		-- sections: the outer clock against its row), what the game charges to
		-- start one script of ours (300 empty OnUpdates, plain, then through
		-- ns.TimedFile's wrapper, profiler off), the Lua collector stopped (W3),
		-- the settings window open (W4), and W1 again at the end (W5: drift).
		{ key = "untimedsplit", title = "the profiler's \"not timed\" split: test box, profiler, bookkeeping, script "
			.. "starts, collector, settings window", seconds = 110, handsOff = true,
			say = "Stand still out of a fight, hands off mouse and keys; about 110 s. Leave the game running till the box says the step ended.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local P = C_AddOnProfiler
				local metric = P and P.GetAddOnMetric and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.LastTime
				if not metric then return r:Skip("the game's addon profiler isn't on this client") end
				local me = ns.ADDON_NAME or addonName
				local since = GetTime() - (ns.profilerLoadedAt or 0)
				-- (Past the load watcher's minute too: it runs untimed every frame till then, ns.perfLoadWatch,
				-- and was in the first windows of qdf04 and qc9cb.)
				local waitTo = LOAD_SECONDS + 2
				if since < waitTo then
					r:Prompt("Hands off: waiting for the UI's first minute to pass (its builds and the load watcher left out).", nil, waitTo - since, nil, true)
					r:Sleep(waitTo - since)
				end
				local clock = debugprofilestop
				local SECONDS, STARTS = 8, 300
				-- The reader: the game's figure for us, each frame (the tick before's).
				-- Its own time is ours and untimed: summed, and taken out below.
				local acc = { n = 0, sum = 0, sq = 0, own = 0 }
				local reader = CreateFrame("Frame")
				reader:SetScript("OnUpdate", function()
					local t0 = clock()
					local ok, v = pcall(P.GetAddOnMetric, me, metric)
					if ok and type(v) == "number" and not (issecretvalue and issecretvalue(v)) then
						acc.n, acc.sum, acc.sq = acc.n + 1, acc.sum + v, acc.sq + v * v
					end
					acc.own = acc.own + (clock() - t0)
				end)
				-- (300 plain frames and 300 made by ns.TimedFile, once a session.)
				local starters = ns.perfSplitFrames
				if not starters then
					starters = { plain = {}, timed = {} }
					local TimedCreate = ns.TimedFile and ns.TimedFile("PerfTest.lua untimedsplit")
					for i = 1, STARTS do
						starters.plain[i] = CreateFrame("Frame")
						starters.plain[i]:Hide()
						starters.timed[i] = TimedCreate and TimedCreate("Frame") or CreateFrame("Frame")
						starters.timed[i]:Hide()
					end
					ns.perfSplitFrames = starters
				end
				local empty = function() end
				local function Starters(list, on)
					for _, f in ipairs(list) do
						if on then
							f:SetScript("OnUpdate", empty)
							f:Show()
						else
							f:Hide()
							f:SetScript("OnUpdate", nil)
						end
					end
				end
				local Q = ns.TestQueue
				local trackerWas = Q and Q.tracker and Q.tracker:IsShown() and true or false
				-- (Cut short: the reader, the starters and the collector put back. putBack.)
				ns.perfSplitUndo = function()
					reader:SetScript("OnUpdate", nil)
					Starters(starters.plain, false)
					Starters(starters.timed, false)
					collectgarbage("restart")
					if trackerWas and Q.ShowTracker then Q.ShowTracker() end
				end
				-- (The box itself stays up, its countdown showing the run goes on: q7524,
				-- 2026-12-07, hidden it looked finished and the run was cut at 22 s by a
				-- reload. Its own OnUpdate is timed, "Test kit box" (Frames.lua); the
				-- buttons' holder (its glow) and the queue panel aren't.)
				local function HideTestUI()
					ns.TestKit.HideButtons()
					if trackerWas and Q.HideTracker then Q.HideTracker() end
				end
				local lines = {} -- (logged once the box is back: a log line may show it)
				local function Line(text) lines[#lines + 1] = text end
				local function Ms(v) return v and ("%.4f"):format(v) or "?" end
				-- A window: the reader's figures (the first 0.25 s left out: starting
				-- a recording calibrates, 2000 calls in one frame), and the recording's.
				local function Window(label, profiled)
					local before, p = ns.lastProfile, nil
					if profiled then ns.StartProfile(SECONDS + 10, true, false) end
					r:Sleep(0.25)
					acc.n, acc.sum, acc.sq, acc.own = 0, 0, 0, 0
					local t0 = GetTime()
					r:Sleep(SECONDS)
					local n, sum, sq, own, took = acc.n, acc.sum, acc.sq, acc.own, GetTime() - t0
					if profiled then p = StopQuiet(before) or {} end
					local w = { label = label, frames = n, fps = took > 0 and n / took or 0 }
					w.game = n > 0 and sum / n or nil
					w.se = n > 1 and math.sqrt(math.max(0, sq / n - w.game * w.game) / n) or nil
					w.reader = n > 0 and own / n or 0
					w.net = w.game and (w.game - w.reader) -- (the game's figure less the reader's own time)
					w.box = ns.padTestBox and ns.padTestBox:IsShown() or false
					if p then
						w.ours, w.sections, w.parts = p.total or 0, 0, 0
						w.overhead, w.overheadIn, w.kb = p.overhead, p.overheadIn, p.kb
						w.dev, w.prof, w.rows = 0, 0, {}
						for _, row in ipairs(p.sections or {}) do
							w.sections = w.sections + (row.calls or 0)
							for _, child in ipairs(row.children or {}) do w.parts = w.parts + (child.calls or 0) end
							local name = row.name or "?"
							-- (Rows only the dev copy has: the test kit's and the tests'. Rows
							-- only a recording has: the profiler's own watcher and countdown.)
							if name:find("Test") or name:find("Kit") or name:find("Queue") then
								w.dev = w.dev + (row.ms or 0)
							elseif name:find("Profiler") then
								w.prof = w.prof + (row.ms or 0)
							end
							if (row.ms or 0) >= 0.0005 then
								w.rows[#w.rows + 1] = ("%s %.4f (%.2f calls)"):format(name, row.ms or 0, row.calls or 0)
							end
						end
						w.gap = w.net and (w.net - w.ours)
					end
					Line(("%s: the game %s ms a frame (+-%s), reader's own %s, net %s; %s; %d frames, %.0f fps; box shown %s")
						:format(label, Ms(w.game), Ms(w.se), Ms(w.reader), Ms(w.net), p and ("ours %s, not timed %s, "
						.. "sections %.2f a frame, parts %.2f, dev rows %s, profiler rows %s, %.1f KB a second"):format(Ms(w.ours),
						Ms(w.gap), w.sections, w.parts, Ms(w.dev), Ms(w.prof), w.kb or 0) or "not recording", n, w.fps,
						tostring(w.box)))
					return w
				end
				r:Prompt("Hands off ~110 s, no /reload: the run goes on while this box counts down (its buttons hide for most of it).", nil, 110, nil, true)
				collectgarbage("collect")
				r:Sleep(0.5)
				local w0 = Window("W0 recording, the kit's buttons and queue panel up", true)
				HideTestUI()
				local w1 = Window("W1 recording, the kit's buttons and queue panel hidden", true)
				local w2 = Window("W2 not recording", false)
				Starters(starters.plain, true)
				local s1 = Window(("S1 not recording, %d plain empty OnUpdates"):format(STARTS), false)
				Starters(starters.plain, false)
				Starters(starters.timed, true)
				local s2 = Window(("S2 not recording, %d empty OnUpdates through ns.TimedFile's wrapper"):format(STARTS), false)
				Starters(starters.timed, false)
				local w2b = Window("W2b not recording, again", false)
				-- The burst: a wrapped no-op as a section, in one frame of a plain
				-- OnUpdate (the main thread: a section's pcall path, as the game runs it).
				local burst, burstDone = {}, false
				do
					local N = 2000
					local noop = ns.Profiled("(untimedsplit no-op)", empty)
					local function Loop(fn)
						local t0 = clock()
						for _ = 1, N do fn() end
						return (clock() - t0) / N
					end
					local f = ns.perfSplitBurst or CreateFrame("Frame")
					ns.perfSplitBurst = f
					f:SetScript("OnUpdate", function(self)
						self:SetScript("OnUpdate", nil)
						burst.plain = Loop(empty)
						burst.off = Loop(noop)
						local before = ns.lastProfile
						ns.StartProfile(30, true, false)
						burst.on = Loop(noop)
						local p = StopQuiet(before) or {}
						for _, row in ipairs(p.sections or {}) do
							if row.name == "(untimedsplit no-op)" then burst.inside = row.average end
						end
						burstDone = true
					end)
					Within(r, 3, function() return burstDone end)
				end
				collectgarbage("collect")
				r:Sleep(0.5)
				local kb0 = collectgarbage("count")
				collectgarbage("stop")
				local w3 = Window("W3 recording, the Lua collector stopped", true)
				local grew = collectgarbage("count") - kb0
				collectgarbage("restart")
				local w4
				if not InCombatLockdown() and ns.OpenOptions then
					ns.OpenOptions()
					r:Sleep(3) -- (its pages built)
					local shown = ns.OurSettingsShown and ns.OurSettingsShown()
					w4 = Window(("W4 recording, the settings window open (ours shown %s)"):format(tostring(shown)), true)
					ns.TestKit.CloseSettings()
					r:Sleep(1)
				end
				local w5 = Window("W5 recording, as W1 (drift)", true)
				reader:SetScript("OnUpdate", nil)
				if trackerWas and Q.ShowTracker then Q.ShowTracker() end
				ns.perfSplitUndo = nil
				r:Prompt("Hands off: working it out.", nil, 2, nil, true)
				for _, line in ipairs(lines) do r:Log(line) end
				for _, w in ipairs({ w1, w5 }) do
					r:Log(("rows of %s:"):format(w.label))
					for _, row in ipairs(w.rows) do r:Log("    " .. row) end
				end
				-- The split, ms a frame.
				local function Avg(a, b) return a and b and (a + b) / 2 or a or b end
				local function Se(a, b) return math.sqrt((a or 0) ^ 2 + (b or 0) ^ 2) end
				local offNet, offSe = Avg(w2.net, w2b.net), Se(w2.se, w2b.se) / 2
				local start = s1.net and offNet and (s1.net - offNet) / STARTS -- (ms a script started)
				local startSe = Se(s1.se, offSe) / STARTS
				local wrap = s2.net and s1.net and (s2.net - s1.net) / STARTS
				local wrapSe = Se(s2.se, s1.se) / STARTS
				local untimedCall = burst.on and burst.inside and (burst.on - burst.inside - (burst.plain or 0))
				r:Log(("burst, us a call: plain no-op %s, its wrapper not recording %s, recording %s, of it in its row %s; "
					.. "outside any row %s; the recording's calibration %s (in a part %s)"):format(
					Ms(burst.plain and burst.plain * 1000), Ms(burst.off and burst.off * 1000), Ms(burst.on and burst.on * 1000),
					Ms(burst.inside and burst.inside * 1000), Ms(untimedCall and untimedCall * 1000),
					Ms(w1.overhead and w1.overhead * 1000), Ms(w1.overheadIn and w1.overheadIn * 1000)))
				r:Log(("script start, us: %s (+-%s) a plain OnUpdate; ns.TimedFile's wrapper not recording adds %s (+-%s)")
					:format(Ms(start and start * 1000), Ms(startSe * 1000), Ms(wrap and wrap * 1000), Ms(wrapSe * 1000)))
				local gapBase = Avg(w1.gap, w5.gap)
				local sections = Avg(w1.sections, w5.sections) or 0
				local bookkeeping = untimedCall and untimedCall * sections
				-- (Each section is one start of a script of ours by the game; the
				-- reader is one more, outside the rows.)
				local starts = start and start * (sections + 1)
				local residual = gapBase and gapBase - (bookkeeping or 0) - (starts or 0)
				local profilerCost = Avg(w1.net, w5.net) and offNet and Avg(w1.net, w5.net) - offNet
				r:Log(("ANSWER not timed while recording (W1/W5): %s ms a frame (W1 %s, W5 %s)"):format(Ms(gapBase), Ms(w1.gap),
					Ms(w5.gap)))
				r:Log(("ANSWER   bookkeeping outside the rows: %s (%.2f sections a frame x %s us)"):format(Ms(bookkeeping),
					sections, Ms(untimedCall and untimedCall * 1000)))
				r:Log(("ANSWER   the game starting our scripts: %s (%.2f starts a frame x %s us)"):format(Ms(starts),
					sections + 1, Ms(start and start * 1000)))
				r:Log(("ANSWER   the rest, not split: %s"):format(Ms(residual)))
				r:Log(("ANSWER the kit's buttons and queue panel (W0 - W1): %s, of it timed %s"):format(
					Ms(w0.net and w1.net and w0.net - w1.net), Ms(w0.ours and w1.ours and w0.ours - w1.ours)))
				r:Log(("ANSWER the collector stopped (W1 - W3): not timed %s lower, ours %s lower, the game %s lower; "
					.. "%.0f KB made in it"):format(Ms(w1.gap and w3.gap and w1.gap - w3.gap),
					Ms(w1.ours and w3.ours and w1.ours - w3.ours), Ms(w1.net and w3.net and w1.net - w3.net), grew))
				if w4 then
					r:Log(("ANSWER the settings window open (W4 - W1): not timed %s higher, ours %s higher"):format(
						Ms(w4.gap and w1.gap and w4.gap - w1.gap), Ms(w4.ours and w1.ours and w4.ours - w1.ours)))
				end
				r:Log(("ANSWER the profiler itself (recording - not, W1/W5 - W2/W2b): %s ms a frame (+-%s); its rows %s"):format(
					Ms(profilerCost), Ms(Se(Avg(w1.se, w5.se), offSe)), Ms(Avg(w1.prof, w5.prof))))
				local player = offNet and offNet - (start or 0) - (Avg(w1.dev, w5.dev) or 0)
				r:Log(("ANSWER not recording, test UI hidden: the game %s ms a frame; less the reader's start and the dev "
					.. "rows (%s): %s; wrapped handlers not recording cost %s a frame more than plain"):format(Ms(offNet),
					Ms(Avg(w1.dev, w5.dev)), Ms(player), Ms(wrap and wrap * sections)))
				local client, build = Client()
				Save({ step = "untimedsplit", label = "the not timed split", at = time(), client = client, build = build,
					gap = gapBase, bookkeeping = bookkeeping, starts = starts, residual = residual, start = start, wrap = wrap,
					untimedCall = untimedCall, sections = sections, profiler = profilerCost, off = offNet, player = player,
					box = w0.net and w1.net and w0.net - w1.net, gc = w1.gap and w3.gap and w1.gap - w3.gap,
					settings = w4 and w4.gap and w1.gap and w4.gap - w1.gap })
				local up = w1.box and w2.box and s1.box and s2.box and w2b.box and w3.box and w5.box
				r:Verdict(up and true or false, "the test box stayed up through every window (the run seen going on)")
				r:Verdict(w1.frames > 100 and w2.frames > 100 and s1.frames > 100 and w5.frames > 100,
					("every window read the game's figure (W1 %d frames, W2 %d, S1 %d, W5 %d)"):format(w1.frames, w2.frames,
					s1.frames, w5.frames))
				r:Verdict(burst.inside ~= nil and sections > 0, "the burst's row and the sections a frame were read")
			end },
		-- What the settings window costs while open, 2026-12-07 (untimedsplit,
		-- run qdf04: open, the game's figure for us 0.36 ms a frame against 0.16
		-- closed, 0.125 of it in no row). Standing still: closed, then open at
		-- the page it opens on; then every OnUpdate running on a shown frame of
		-- ours that no timer covers (under our pages, on ns, or named Cinematic)
		-- timed by name for a third window, and the rows that grew. Frames under
		-- the game's settings window that aren't ours are only counted.
		{ key = "settingsopen", title = "the settings window open: what runs, timed by name, and what's left untimed",
			seconds = 62, handsOff = true,
			say = "Stand still out of a fight, hands off mouse and keys; about 60 s. The settings window opens and closes "
				.. "by itself.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not (ns.OpenOptions and ns.shownSettingsCanvases) then return r:Skip("no settings window to open") end
				local P = C_AddOnProfiler
				local metric = P and P.GetAddOnMetric and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.LastTime
				if not metric then return r:Skip("the game's addon profiler isn't on this client") end
				local me = ns.ADDON_NAME or addonName
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(1) end
				local since = GetTime() - (ns.profilerLoadedAt or 0)
				-- (Past the load watcher's minute too: it runs untimed every frame till then, ns.perfLoadWatch,
				-- and was in the first windows of qdf04 and qc9cb.)
				local waitTo = LOAD_SECONDS + 2
				if since < waitTo then
					r:Prompt("Hands off: waiting for the UI's first minute to pass (its builds and the load watcher left out).", nil, waitTo - since, nil, true)
					r:Sleep(waitTo - since)
				end
				local clock = debugprofilestop
				local SECONDS = 8
				local acc = { n = 0, sum = 0, sq = 0, own = 0 }
				local reader = CreateFrame("Frame")
				reader:SetScript("OnUpdate", function()
					local t0 = clock()
					local ok, v = pcall(P.GetAddOnMetric, me, metric)
					if ok and type(v) == "number" and not (issecretvalue and issecretvalue(v)) then
						acc.n, acc.sum, acc.sq = acc.n + 1, acc.sum + v, acc.sq + v * v
					end
					acc.own = acc.own + (clock() - t0)
				end)
				local wrapped = {} -- { frame, original, mine, rec }
				-- (The game's own SetScript / GetScript: not ns.TimedFile's, which
				-- wraps what it's given and hands back the handler.)
				local function Raw(frame, key)
					local meta = getmetatable(frame)
					local index = meta and meta.__index
					return type(index) == "table" and index[key] or type(index) == "function" and index(frame, key) or nil
				end
				local function Unwrap()
					for _, w in ipairs(wrapped) do
						local set, get = Raw(w.frame, "SetScript"), Raw(w.frame, "GetScript")
						if set and get and get(w.frame, w.script) == w.mine then set(w.frame, w.script, w.original) end
					end
					wipe(wrapped)
				end
				ns.perfSettingsUndo = function()
					reader:SetScript("OnUpdate", nil)
					Unwrap()
				end
				local function Window(label)
					local before = ns.lastProfile
					ns.StartProfile(SECONDS + 10, true, false)
					r:Sleep(0.25)
					acc.n, acc.sum, acc.sq, acc.own = 0, 0, 0, 0
					for _, w in ipairs(wrapped) do w.rec.ms, w.rec.n = 0, 0 end
					r:Sleep(SECONDS)
					local n, sum, sq, own = acc.n, acc.sum, acc.sq, acc.own
					local p = StopQuiet(before) or {}
					local w = { label = label, frames = n, rows = {} }
					w.game = n > 0 and sum / n or nil
					w.se = n > 1 and math.sqrt(math.max(0, sq / n - w.game * w.game) / n) or nil
					w.net = w.game and (w.game - own / n)
					w.ours = p.total or 0
					w.gap = w.net and (w.net - w.ours)
					w.kb, w.settings = p.kb or 0, p.settings
					for _, row in ipairs(p.sections or {}) do
						w.rows[row.name or "?"] = row
					end
					r:Log(("%s: the game %s ms a frame (+-%s), net of the reader %s, ours %s, not timed %s; %.1f KB a second; "
						.. "%d frames"):format(label, ("%.4f"):format(w.game or -1), ("%.4f"):format(w.se or -1),
						("%.4f"):format(w.net or -1), ("%.4f"):format(w.ours), ("%.4f"):format(w.gap or -1), w.kb, n))
					return w
				end
				r:Prompt("Hands off ~60 s, no /reload: the settings window opens and closes by itself (the Profiler page last).", nil, 60, nil, true)
				local closed = Window("a closed")
				ns.OpenOptions()
				r:Sleep(3) -- (its pages built)
				local pages = {}
				for canvas in pairs(ns.shownSettingsCanvases) do
					local ok, name = pcall(canvas.GetDebugName, canvas)
					pages[#pages + 1] = ok and tostring(name) or "?"
				end
				r:Log(("our pages shown: %d (%s)"):format(#pages, table.concat(pages, ", ")))
				local open = Window("b open")
				-- The scan: every shown frame with an OnUpdate, by owner.
				local onNs = {}
				for k, v in pairs(ns) do
					if type(v) == "table" and type(v.GetObjectType) == "function" then onNs[v] = tostring(k) end
				end
				local function Under(frame, set)
					local f, depth = frame, 0
					while f and depth < 40 do
						if set[f] then return true end
						local ok, parent = pcall(f.GetParent, f)
						f, depth = ok and parent or nil, depth + 1
					end
					return false
				end
				local panelSet = { [SettingsPanel or false] = true }
				local names = ns.timedNames or {}
				local counts = { timed = 0, mine = 0, panel = 0, other = 0 }
				local timedList = {}
				local frame = EnumerateFrames()
				-- (Capped: a list that never ends (the offline stand-in's) can't hang the step.)
				local scanned = 0
				while type(frame) == "table" and scanned < 200000 do
					scanned = scanned + 1
					-- (OnUpdate on shown frames; OnEvent on any of ours, shown or not:
					-- events reach hidden frames too. qd880 found one untimed OnUpdate,
					-- 0.006 of the 0.31 ms, so the OnEvents are timed here as well.)
					for _, script in ipairs({ "OnUpdate", "OnEvent" }) do
						local ok, fn, debugName = pcall(function()
							if frame:IsForbidden() or (script == "OnUpdate" and not frame:IsVisible()) then return nil end
							local get = Raw(frame, "GetScript")
							local handler = get and get(frame, script)
							if not handler then return nil end
							local okName, dn = pcall(frame.GetDebugName, frame)
							return handler, okName and tostring(dn) or "?"
						end)
						if ok and fn and frame ~= reader then
							local ours = Under(frame, ns.shownSettingsCanvases) or onNs[frame]
								or (debugName and debugName:find("Cinematic") ~= nil)
							local label = (onNs[frame] and type(onNs[frame]) == "string" and ("ns." .. onNs[frame] .. " ") or "")
								.. debugName:gsub("^SettingsPanel%.", ""):sub(1, 100) .. " " .. script
							if ours and (names[fn] or (ns.IsProfiledWrapper and ns.IsProfiledWrapper(fn))) then
								counts.timed = counts.timed + 1
								timedList[#timedList + 1] = tostring(names[fn] or "a timed wrapper") .. " | " .. label
							elseif ours then
								counts.mine = counts.mine + 1
								local set = Raw(frame, "SetScript")
								if set then
									local rec = { label = label, ms = 0, n = 0 }
									local original = fn
									local mine = function(...)
										local t0 = clock()
										original(...)
										rec.ms, rec.n = rec.ms + (clock() - t0), rec.n + 1
									end
									wrapped[#wrapped + 1] = { frame = frame, script = script, original = original, mine = mine,
										rec = rec }
									set(frame, script, mine)
								end
							elseif script == "OnUpdate" and Under(frame, panelSet) then
								counts.panel = counts.panel + 1
							elseif script == "OnUpdate" then
								counts.other = counts.other + 1
							end
						end
					end
					frame = EnumerateFrames(frame)
				end
				r:Log(("OnUpdates (shown frames) and OnEvents of ours: timed %d, untimed %d (now timed here); shown "
					.. "OnUpdates of the game's settings window %d, of everyone else %d"):format(counts.timed, counts.mine, counts.panel, counts.other))
				for _, line in ipairs(timedList) do r:Log("    timed already: " .. line) end
				local timedHere = Window("c open, ours untimed timed here")
				local perFrame = math.max(1, timedHere.frames)
				table.sort(wrapped, function(a, b) return a.rec.ms > b.rec.ms end)
				local found = 0
				for i, w in ipairs(wrapped) do
					found = found + w.rec.ms
					if i <= 30 then
						r:Log(("    untimed: %s: %.4f ms a frame, %.2f calls a frame"):format(w.rec.label, w.rec.ms / perFrame,
							w.rec.n / perFrame))
					end
				end
				found = found / perFrame
				-- (A label the same frame many times: the per-label sum.)
				local byLabel, labels = {}, {}
				for _, w in ipairs(wrapped) do
					local key = w.rec.label:gsub("%d+", "#")
					if not byLabel[key] then byLabel[key] = { ms = 0, n = 0, frames = 0 } labels[#labels + 1] = key end
					local b = byLabel[key]
					b.ms, b.n, b.frames = b.ms + w.rec.ms / perFrame, b.n + w.rec.n / perFrame, b.frames + 1
				end
				table.sort(labels, function(a, b) return byLabel[a].ms > byLabel[b].ms end)
				for i, key in ipairs(labels) do
					if i > 15 then break end
					local b = byLabel[key]
					r:Log(("    by kind: %s x%d: %.4f ms a frame, %.2f calls a frame"):format(key, b.frames, b.ms, b.n))
				end
				local untimedCount = #wrapped
				Unwrap()
				-- Our page drawn at alpha 0: still shown (its scripts, events and the
				-- settings gates as open), nothing of it drawn. Against b: what
				-- drawing our page costs us on the game's figure, if it's ours.
				local alphas = {}
				for canvas in pairs(ns.shownSettingsCanvases) do
					alphas[canvas] = canvas:GetAlpha()
					canvas:SetAlpha(0)
				end
				ns.perfSettingsUndo = function()
					reader:SetScript("OnUpdate", nil)
					for canvas, a in pairs(alphas) do canvas:SetAlpha(a) end
				end
				local clear = Window("e open, our page at alpha 0")
				for canvas, a in pairs(alphas) do canvas:SetAlpha(a) end
				r:Log(("ANSWER our page at alpha 0 (e against b): the game %s ms a frame, not timed %s, ours %s"):format(
					clear.net and open.net and ("%+.4f"):format(clear.net - open.net) or "?",
					clear.gap and open.gap and ("%+.4f"):format(clear.gap - open.gap) or "?",
					("%+.4f"):format(clear.ours - open.ours)))
				-- (2026-12-07, the user's screenshot: 0.87 ms a frame on the
				-- Profiler page itself, its graph and addon table redrawn each
				-- second. f: that page shown, against b's default page.)
				-- (Its canvas by page name, ns.settingsCanvases: canvases have no debug
				-- name of their own ("SettingsCanvas.<address>"), q054f's f never ran.)
				local profilerShown = false
				if not InCombatLockdown() then
					pcall(ns.OpenOptions, "Profiler")
					r:Sleep(3) -- (its body made, its graph's first samples drawn)
					local canvas = ns.settingsCanvases and ns.settingsCanvases.Profiler
					-- (IsVisible, not ns.shownSettingsCanvases: a hub's page shows inside the hub's canvas.)
					profilerShown = canvas ~= nil and canvas:IsVisible() and true or false
					r:Log(("Profiler page: canvas %s, shown %s"):format(tostring(canvas ~= nil), tostring(profilerShown)))
				end
				local prof = profilerShown and Window("f open, the Profiler page") or nil
				if prof then
					r:Log(("ANSWER the Profiler page (f against b): the game %s ms a frame, not timed %s, ours %s"):format(
						prof.net and open.net and ("%+.4f"):format(prof.net - open.net) or "?",
						prof.gap and open.gap and ("%+.4f"):format(prof.gap - open.gap) or "?",
						("%+.4f"):format(prof.ours - open.ours)))
					local more = {}
					for name, row in pairs(prof.rows) do
						local d = (row.ms or 0) - (open.rows[name] and open.rows[name].ms or 0)
						if d >= 0.001 then more[#more + 1] = { name = name, d = d, calls = row.calls or 0 } end
					end
					table.sort(more, function(a, b) return a.d > b.d end)
					for i, g in ipairs(more) do
						if i > 10 then break end
						r:Log(("    Profiler page row grew: %s +%.4f ms a frame (%.2f calls a frame)"):format(g.name, g.d, g.calls))
					end
				end
				ns.TestKit.CloseSettings()
				r:Sleep(1)
				local after = Window("d closed again")
				reader:SetScript("OnUpdate", nil)
				ns.perfSettingsUndo = nil
				-- The rows that grew with the window open (b against a and d).
				local grew = {}
				for name, row in pairs(open.rows) do
					local base = ((closed.rows[name] and closed.rows[name].ms or 0) + (after.rows[name] and after.rows[name].ms or 0)) / 2
					local more = (row.ms or 0) - base
					if more >= 0.001 then grew[#grew + 1] = { name = name, more = more, calls = row.calls or 0 } end
				end
				table.sort(grew, function(a, b) return a.more > b.more end)
				for i, g in ipairs(grew) do
					if i > 15 then break end
					r:Log(("    timed row grew: %s +%.4f ms a frame (%.2f calls a frame open)"):format(g.name, g.more, g.calls))
				end
				local function Ms(v) return v and ("%.4f"):format(v) or "?" end
				local baseNet = closed.net and after.net and (closed.net + after.net) / 2
				local baseGap = closed.gap and after.gap and (closed.gap + after.gap) / 2
				r:Log(("ANSWER open, the game: +%s ms a frame (open %s, closed %s/%s)"):format(
					Ms(open.net and baseNet and open.net - baseNet), Ms(open.net), Ms(closed.net), Ms(after.net)))
				r:Log(("ANSWER open, not timed: +%s ms a frame; our untimed OnUpdates and OnEvents found and timed: %s ms a frame (%d "
					.. "of them); left after them: %s"):format(Ms(open.gap and baseGap and open.gap - baseGap), Ms(found),
					untimedCount, Ms(timedHere.gap and baseGap and timedHere.gap - found - baseGap)))
				r:Log(("ANSWER open, timed rows: +%s ms a frame"):format(Ms(open.ours - (closed.ours + after.ours) / 2)))
				local client, build = Client()
				Save({ step = "settingsopen", label = "the settings window open", at = time(), client = client, build = build,
					game = open.net and baseNet and open.net - baseNet, gap = open.gap and baseGap and open.gap - baseGap,
					found = found, untimed = #wrapped, timed = counts.timed })
				r:Verdict(#pages > 0, ("the settings window opened at a page of ours (%d shown)"):format(#pages))
				r:Verdict(closed.frames > 100 and open.frames > 100 and timedHere.frames > 100 and after.frames > 100,
					"every window read the game's figure")
				r:Verdict(not (SettingsPanel and SettingsPanel:IsShown()), "the settings window closed again")
				r:Verdict(prof ~= nil and prof.frames > 100, "window f read the game's figure on the Profiler page")
				-- (The profiler's own split, Profiler.lua summary.settings: every frame of b open, of a and
				-- d closed, and its open side's untimed near the window's own.)
				local function Frames(w, key) return w.settings and w.settings[key] and w.settings[key].frames or -1 end
				r:Verdict(Frames(open, "open") > 100 and Frames(open, "closed") <= 2 and Frames(closed, "open") == 0
					and Frames(after, "open") == 0, ("the profiler split frames by the window: b open %d closed %d, a open %d, "
					.. "d open %d"):format(Frames(open, "open"), Frames(open, "closed"), Frames(closed, "open"), Frames(after, "open")))
				local side = open.settings and open.settings.open
				local sideGap = side and side.game and side.ours and side.game - side.ours
				r:Verdict(sideGap ~= nil and open.gap ~= nil and math.abs(sideGap - open.gap) < 0.05,
					("its open side's not timed %s near b's %s (the reader's own time apart)"):format(
					sideGap and ("%.4f"):format(sideGap) or "?", open.gap and ("%.4f"):format(open.gap) or "?"))
			end },
		-- The Profiler page's own cost, 2026-12-07 (the user's "why is the addon
		-- so much when settings are open?": q0c2f, the page 0.98 ms a frame
		-- against 0.28 on another page, 0.63 of it no timer of ours). Windows
		-- with the settings open: b another page; p the Profiler page; o the
		-- same, its old redraw (ns.perfOld.profilerPage: every bar anchored and
		-- every text set again each second); g its graph hidden; t its recorded
		-- parts table hidden; s nothing redrawn (ns.profilerPagePaused). Then each
		-- redraw alone x 20, new and old: ms and KB a call.
		{ key = "profilerpage", title = "the Profiler page's own cost: as is, old redraw, graph / parts table hidden, "
			.. "still; where its cost is (halves hidden); each redraw's ms a call", seconds = 125, handsOff = true,
			say = "Stand still out of a fight, hands off mouse and keys; about 2 minutes. The settings window opens at "
				.. "the Profiler page and closes by itself.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local P = C_AddOnProfiler
				local metric = P and P.GetAddOnMetric and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.LastTime
				if not metric then return r:Skip("the game's addon profiler isn't on this client") end
				if not (ns.OpenOptions and ns.db) then return r:Skip("no settings window to open") end
				local me = ns.ADDON_NAME or addonName
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() r:Sleep(1) end
				local since = GetTime() - (ns.profilerLoadedAt or 0)
				if since < LOAD_SECONDS + 2 then
					r:Prompt("Hands off: waiting for the UI's first minute to pass.", nil, LOAD_SECONDS + 2 - since, nil, true)
					r:Sleep(LOAD_SECONDS + 2 - since)
				end
				-- (The page samples only while its switch is on: on for the step, put back after.)
				local pageWas = ns.db.profilerPage
				ns.db.profilerPage = true
				local clock = debugprofilestop
				local SECONDS = 7
				local acc = { n = 0, sum = 0, own = 0 }
				local reader = CreateFrame("Frame")
				reader:SetScript("OnUpdate", function()
					local t0 = clock()
					local ok, v = pcall(P.GetAddOnMetric, me, metric)
					if ok and type(v) == "number" and not (issecretvalue and issecretvalue(v)) then
						acc.n, acc.sum = acc.n + 1, acc.sum + v
					end
					acc.own = acc.own + (clock() - t0)
				end)
				local parts, bisectUndo
				local pageCanvas = ns.settingsCanvases and ns.settingsCanvases.Profiler
				local function Undo()
					reader:SetScript("OnUpdate", nil)
					ns.profilerPagePaused = nil
					if bisectUndo then bisectUndo() bisectUndo = nil end
					if pageCanvas then
						pageCanvas:SetAlpha(1)
						if pageCanvas.content then pageCanvas.content:Show() end
					end
					if ns.perfOld then ns.perfOld.profilerPage = nil end
					if parts then
						parts.graph:Show()
						parts.partTable:Show()
					end
					ns.db.profilerPage = pageWas
				end
				ns.perfProfilerPageUndo = Undo
				local function Window(label, seconds)
					local before = ns.lastProfile
					ns.StartProfile((seconds or SECONDS) + 10, true, false)
					r:Sleep(0.25)
					acc.n, acc.sum, acc.own = 0, 0, 0
					r:Sleep(seconds or SECONDS)
					local n, sum, own = acc.n, acc.sum, acc.own
					local p = StopQuiet(before) or {}
					local w = { label = label, frames = n, ours = p.total or 0, kb = p.kb or 0 }
					w.net = n > 0 and (sum - own) / n or nil
					w.gap = w.net and w.net - w.ours
					r:Log(("%s: the game %s ms a frame (net of the reader), ours %.4f, not timed %s; %.1f KB a second; %d frames")
						:format(label, w.net and ("%.4f"):format(w.net) or "?", w.ours,
						w.gap and ("%.4f"):format(w.gap) or "?", w.kb, n))
					return w
				end
				r:Prompt("Hands off ~2 minutes, no /reload: the settings window opens at the Profiler page and closes by itself.",
					nil, 120, nil, true)
				ns.OpenOptions()
				r:Sleep(2)
				local other = Window("b open, another page")
				pcall(ns.OpenOptions, "Profiler")
				r:Sleep(3)
				parts = ns.profilerPageParts
				local canvas = ns.settingsCanvases and ns.settingsCanvases.Profiler
				pageCanvas = canvas
				local shown = canvas ~= nil and canvas:IsVisible() and parts ~= nil
				r:Log(("Profiler page shown %s; parts table rows %d, shown %s"):format(tostring(shown),
					parts and #parts.partTable.rows or -1, tostring(parts and parts.partTable:IsShown())))
				if not shown then
					Undo()
					ns.TestKit.CloseSettings()
					return r:Verdict(false, "the Profiler page opened")
				end
				local function Delta(w)
					return ("the game %s, not timed %s, ours %+.4f"):format(
						w.net and other.net and ("%+.4f"):format(w.net - other.net) or "?",
						w.gap and other.gap and ("%+.4f"):format(w.gap - other.gap) or "?", w.ours - other.ours)
				end
				-- (Old first: q12c3 took p first, right after the page opened, and
				-- read it 0.26 ms dearer than o; the late p2 below checks that.)
				ns.perfOld = ns.perfOld or {}
				ns.perfOld.profilerPage = true
				local old = Window("o the Profiler page, its old redraw")
				ns.perfOld.profilerPage = nil
				local new = Window("p the Profiler page")
				parts.graph:Hide()
				local noGraph = Window("g its graph hidden")
				parts.graph:Show()
				parts.partTable:Hide()
				local noTable = Window("t its recorded parts table hidden")
				parts.partTable:Show()
				ns.profilerPagePaused = true
				local still = Window("s nothing redrawn")
				ns.profilerPagePaused = nil
				-- (q12c3: the page cost +0.65 ms a frame with nothing redrawn, its
				-- graph hidden or its parts table hidden alike. Where it is: the page
				-- not drawn (alpha 0), its content hidden, then its content's height
				-- (below).)
				local canvasAlpha = canvas:GetAlpha()
				canvas:SetAlpha(0)
				local unseen = Window("a the page at alpha 0", 5)
				canvas:SetAlpha(canvasAlpha)
				local content = canvas.content
				local noContent
				if content then
					content:Hide()
					noContent = Window("c its scrolled content hidden", 5)
					content:Show()
				end
				-- (Hiding the content took all the cost (c); which of its parts holds
				-- it: below, with the redraw paused.)
				local hidden = {}
				local fullHeight = content and content:GetHeight()
				local function ShowAgain()
					for object in pairs(hidden) do object:Show() end
					wipe(hidden)
					if content and fullHeight then content:SetHeight(fullHeight) end
					if content then content:SetAlpha(1) end
					parts.partTable:Show()
				end
				bisectUndo = ShowAgain
				local emptyTall, found
				local function Name(object)
					local okType, kind = pcall(object.GetObjectType, object)
					local ok, name = pcall(object.GetDebugName, object)
					local text = object.GetText and select(2, pcall(object.GetText, object))
					return ("%s %s%s"):format(okType and kind or "?", ok and tostring(name):sub(-24) or "?",
						type(text) == "string" and text ~= "" and (" \"" .. text:sub(1, 30) .. "\"") or "")
				end
				-- (Hidden parts something showed again during a window: named.)
				local function Reshown(set)
					local back = {}
					for _, object in ipairs(set) do
						if object:IsShown() then back[#back + 1] = Name(object) end
					end
					return back
				end
				-- (q6db3/q7189: h shrunk +0.78 and f table hidden + fitted +0.68: not
				-- the height. Since q7189 the redraw is paused for the windows below:
				-- 7 of 29 hidden parts came back during e, which spoiled e and
				-- q73be's bisect.)
				if content and fullHeight then
					ns.profilerPagePaused = true
					local pool = {}
					for _, child in ipairs({ content:GetChildren() }) do
						if child:IsShown() then pool[#pool + 1] = child end
					end
					for _, region in ipairs({ content:GetRegions() }) do
						if region:IsShown() then pool[#pool + 1] = region end
					end
					for _, object in ipairs(pool) do object:Hide() hidden[object] = true end
					-- (q6db3: e still cost +0.59 where the content hidden cost 0. What's
					-- still visible under the content then, by kind, and the first few.)
					local visible, kinds, names = 0, {}, {}
					local function Walk(frame, depth)
						if depth > 30 then return end
						for _, region in ipairs({ frame:GetRegions() }) do
							if region:IsVisible() then
								visible = visible + 1
								local kind = region:GetObjectType()
								kinds[kind] = (kinds[kind] or 0) + 1
							end
						end
						for _, child in ipairs({ frame:GetChildren() }) do
							if child:IsVisible() then
								visible = visible + 1
								local kind = child:GetObjectType()
								kinds[kind] = (kinds[kind] or 0) + 1
								if #names < 8 then
									local ok, name = pcall(child.GetDebugName, child)
									names[#names + 1] = ok and tostring(name):sub(-60) or "?"
								end
							end
							Walk(child, depth + 1)
						end
					end
					Walk(content, 0)
					local kindText = {}
					for kind, n in pairs(kinds) do kindText[#kindText + 1] = kind .. " " .. n end
					r:Log(("    still visible under the content with every part hidden: %d (%s); %s"):format(visible,
						table.concat(kindText, ", "), table.concat(names, "; ")))
					emptyTall = Window("e every part hidden, redraw paused, content shown", 5)
					local back = Reshown(pool)
					r:Log(("    parts hidden %d, shown again during e: %d (%s)"):format(#pool, #back,
						table.concat(back, "; ")))
					ShowAgain()
					-- Halves, each hidden on its own (redraw paused): the half whose
					-- hiding takes the most off is kept. Two windows a round, so no
					-- "neither" guess (q73be's flaw).
					local base = still.net
					local round = 0
					while #pool > 1 and round < 4 and base do
						round = round + 1
						local half = math.ceil(#pool / 2)
						local first, second = {}, {}
						for i, object in ipairs(pool) do
							if i <= half then first[#first + 1] = object else second[#second + 1] = object end
						end
						local costs = {}
						for side, set in ipairs({ first, second }) do
							for _, object in ipairs(set) do object:Hide() hidden[object] = true end
							local w = Window(("x%d%s %d of %d hidden"):format(round, side == 1 and "a" or "b", #set, #pool), 5)
							local again = Reshown(set)
							if #again > 0 then r:Log("    shown again: " .. table.concat(again, "; ")) end
							ShowAgain()
							costs[side] = w.net and base - w.net or 0 -- (what hiding it took off)
						end
						pool = costs[1] >= costs[2] and first or second
						local names = {}
						for i, object in ipairs(pool) do
							if i > 8 then names[#names + 1] = "..." break end
							names[#names + 1] = Name(object)
						end
						r:Log(("    round %d: hiding the first half took %+.4f, the second %+.4f; kept %d: %s"):format(round,
							-costs[1], -costs[2], #pool, table.concat(names, "; ")))
					end
					found = pool
					for _, object in ipairs(pool) do
						local kids = object.GetChildren and select("#", object:GetChildren()) or 0
						local regions = object.GetRegions and select("#", object:GetRegions()) or 0
						local okH, height = pcall(object.GetHeight, object)
						r:Log(("    left: %s, %d children, %d regions, %.0f px tall"):format(Name(object), kids, regions,
							okH and height or -1))
					end
					ns.profilerPagePaused = nil
				end
				bisectUndo = nil
				local again = Window("p2 the Profiler page again, last")
				r:Log("ANSWER against another page (b), ms a frame:")
				for _, w in ipairs({ old, new, noGraph, noTable, still, unseen, noContent, emptyTall, again }) do
					if w then r:Log("    " .. w.label .. ": " .. Delta(w)) end
				end
				r:Log(("ANSWER new against old redraw (p - o): the game %s ms a frame, %.1f KB a second"):format(
					new.net and old.net and ("%+.4f"):format(new.net - old.net) or "?", new.kb - old.kb))
				-- Each redraw alone x 20, new and old: ms and KB a call.
				local function Each(name, fn)
					local line, msBy = {}, {}
					for _, oldWay in ipairs({ false, true }) do
						ns.perfOld.profilerPage = oldWay or nil
						fn() -- (once first: the old way's anchors set back)
						local kb0, t0 = collectgarbage("count"), clock()
						for _ = 1, 20 do fn() end
						local ms, kb = (clock() - t0) / 20, (collectgarbage("count") - kb0) / 20
						line[#line + 1] = ("%s %.3f ms %.2f KB"):format(oldWay and "old" or "new", ms, math.max(kb, 0))
						msBy[oldWay and "old" or "new"] = ms
					end
					ns.perfOld.profilerPage = nil
					fn()
					r:Log(("    a call: %s: %s"):format(name, table.concat(line, ", ")))
					return msBy
				end
				r:Log("ANSWER each redraw alone, a call:")
				local graphMs = Each("DrawGraph", parts.DrawGraph)
				Each("DrawAddons", parts.DrawAddons)
				Each("ReadAddons", parts.ReadAddons)
				Each("DrawRecording", parts.DrawRecording)
				local numAddons = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns or function() return -1 end)()
				r:Log(("addons the game lists: %d"):format(numAddons))
				Undo()
				ns.perfProfilerPageUndo = nil
				ns.TestKit.CloseSettings()
				r:Sleep(1)
				r:Verdict(new.frames > 100 and old.frames > 100 and still.frames > 100, "every window read the game's figure")
				r:Verdict(not (SettingsPanel and SettingsPanel:IsShown()), "the settings window closed again")
				-- (A call each, not the windows: q12c3's windows moved 0.26 ms a frame
				-- with the order they ran in, the redraw's own share under 0.01.)
				r:Verdict(graphMs.new ~= nil and graphMs.old ~= nil and graphMs.new < graphMs.old,
					("the graph's redraw cheaper than its old one: new %.3f, old %.3f ms a call"):format(
					graphMs.new or -1, graphMs.old or -1))
				-- (e is the empty page it says: with the redraw paused nothing came
				-- back, so its figure is the content frame alone.)
				r:Verdict(emptyTall ~= nil and emptyTall.frames > 100, "window e read the game's figure")
				r:Verdict(found ~= nil and #found >= 1, ("the halving kept %d part(s)"):format(found and #found or 0))
				local client, build = Client()
				Save({ step = "profilerpage", label = "the Profiler page's own cost", at = time(), client = client,
					build = build, new = new.net and other.net and new.net - other.net,
					old = old.net and other.net and old.net - other.net,
					still = still.net and other.net and still.net - other.net })
			end },
		-- The mouse's hover path in CineMode, 2026-12-03 (Frames.lua ns.HoverProbe,
		-- Core.lua ns.Pace and framesPass.MouseProbe), each against its old code
		-- (ns.perfOld.hover). The test can't move the real cursor: the cursor
		-- (ns.CursorPosition) and the frame under it (ns.MouseFocus) are stood in,
		-- walking a path over the world and onto a faded frame. a The old probe
		-- split by what each frame's answer goes by (ms a round, each kind), over
		-- the world and over the faded frame. b The probe alone x 60, old and new,
		-- the cursor moving a little each call (ms and KB a call; the new one's
		-- asks, boxes and kept answers). c Windows of the mouse walking, old and
		-- new: ticks a second (on the world part too), cursor reads a second,
		-- probes and frames passes a second, our ms a frame, and how long after
		-- the cursor reached the faded frame its hover was seen (at most 0.06 s
		-- and a frame, as before). (Game calls that go by the real cursor
		-- (IsMouseOver: chat, buffs, the tracker) still see where it rests.)
		{ key = "hoverprobe", title = "the mouse's hover path in CineMode, against its old code (cursor stood in)",
			seconds = 50, handsOff = true, say = "Stand still in CineMode, hands off the mouse; about 45 s.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if not (ns.hoverProbeState and ns.CursorReads and ns.HoverProbeKind) then
					return r:Skip("the new probe isn't loaded (/reload)")
				end
				r:Set("mouseover", true)
				-- The faded frame: a bar (or any) faded, shown, with a rect, hovered
				-- with itself under the mouse.
				local target
				for _, entry in ipairs(ns.managed) do
					local kind = ns.HoverProbeKind(entry)
					local frame = entry.frame
					if (kind == "bars" or kind == "focus") and (entry.alpha or 1) < 0.5 and not entry.removed
						and ns.Flag(frame:IsVisible()) then
						local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
						local scale = frame:GetEffectiveScale()
						if ok and left and not (issecretvalue and (issecretvalue(left) or issecretvalue(scale)))
							and width > 8 and height > 8 then
							if not target or (kind == "bars" and target.kind ~= "bars") then
								target = { entry = entry, kind = kind, left = left * scale, right = (left + width) * scale,
									bottom = bottom * scale, top = (bottom + height) * scale }
							end
						end
					end
				end
				if not target then return r:Skip("no faded frame with a rect on the screen (CineMode's fade not done?)") end
				r:Log(("faded frames %d (managed %d); the target: %s (%s), %.0f..%.0f x %.0f..%.0f px"):format(
					ns.FadedEntryCount and ns.FadedEntryCount() or -1, #ns.managed, tostring(target.entry.name),
					target.kind, target.left, target.right, target.bottom, target.top))
				-- (What turns the boxes off: run q9305 measured none in 60 calls.)
				r:Log(("boxes trusted: Frames follow you moving %s, Edit Mode %s, Shoulder Cam frames option %s"):format(
					tostring(ns.FramesFollowing and ns.FramesFollowing()), tostring(ns.EditModeActive and ns.EditModeActive()),
					tostring(ns.db.shoulderCamFrames)))
				-- The stand-ins: the cursor at (sx, sy), the target under it when inside.
				local realCursor, realFocus = ns.CursorPosition, ns.MouseFocus
				local stub = { x = 5, y = 5, at = -1, reads = 0 }
				local function Inside(x, y) return x >= target.left and x <= target.right and y >= target.bottom and y <= target.top end
				ns.CursorPosition = function()
					local now = GetTime()
					if now ~= stub.at then stub.at, stub.reads = now, stub.reads + 1 end
					return stub.x, stub.y
				end
				ns.MouseFocus = function() return Inside(stub.x, stub.y) and target.entry.frame or nil end
				ns.perfHoverStubs = function()
					ns.CursorPosition, ns.MouseFocus, ns.perfHoverStubs = realCursor, realFocus, nil
				end
				local width = (UIParent:GetWidth() or 1000) * UIParent:GetEffectiveScale()
				local height = (UIParent:GetHeight() or 700) * UIParent:GetEffectiveScale()
				-- (A world spot: high in the middle, away from the target.)
				local wx, wy = width * 0.5, height * 0.62
				if Inside(wx, wy) then wy = height * 0.4 end
				local tx, ty = (target.left + target.right) / 2, (target.bottom + target.top) / 2
				-- a: the old probe's parts, a round over every frame by kind.
				local kinds = {}
				local function Split(label)
					wipe(kinds)
					local rounds = 0
					for _ = 1, 20 do
						local focus = ns.MouseFocus()
						for _, entry in ipairs(ns.managed) do
							local kind = ns.HoverProbeKind(entry)
							local t0 = debugprofilestop()
							ns.FrameEntryHovered(entry, focus)
							local k = kinds[kind] or { ms = 0, n = 0 }
							kinds[kind] = k
							k.ms, k.n = k.ms + debugprofilestop() - t0, k.n + 1
						end
						rounds = rounds + 1
						r:Sleep(0)
					end
					local parts = {}
					for kind, k in pairs(kinds) do
						parts[#parts + 1] = ("%s %d frames %.3f ms"):format(kind, k.n / rounds, k.ms / rounds)
					end
					table.sort(parts)
					r:Log(("a the old probe's round by kind, %s: %s"):format(label, table.concat(parts, ", ")))
				end
				stub.x, stub.y = wx, wy
				Split("over the world")
				stub.x, stub.y = tx, ty
				Split("over the faded frame")
				-- b: the probe alone, old and new, the cursor moving a few px a call.
				local function ProbeBench(label, x, y, old)
					local counts = { asked = 0, boxed = 0, kept = 0, measured = 0 }
					local state = ns.hoverProbeState()
					state.counts = not old and counts or nil
					local result = Bench(r, "hover-" .. label:gsub("[^%w]+", "-"), "HoverProbe " .. label, function()
						ns.HoverProbe()
					end, { before = function(i)
						ns.perfOld = old and { hover = true } or nil
						stub.x, stub.y = x + (i % 5), y + (i % 3)
					end })
					ns.perfOld, state.counts = nil, nil
					if result and not old then
						r:Log(("    new: a call asks %.1f frames, %.1f answered by a box, %.1f left as they were; %d boxes "
							.. "measured in %d calls"):format(counts.asked / result.calls, counts.boxed / result.calls,
							counts.kept / result.calls, counts.measured, result.calls))
						result.asked, result.boxed = counts.asked / result.calls, counts.boxed / result.calls
					end
					return result
				end
				local worldOld = ProbeBench("over the world, old", wx, wy, true)
				local worldNew = ProbeBench("over the world, new", wx, wy, false)
				local overOld = ProbeBench("over the faded frame, old", tx, ty, true)
				local overNew = ProbeBench("over the faded frame, new", tx, ty, false)
				-- c: the mouse walking: world 1.5 s, onto the target by 2.5 s, about on
				-- it to 3 s, off to the world till 4 s. The faded frame let fade first.
				local metric = C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric and Enum.AddOnProfilerMetric
					and Enum.AddOnProfilerMetric.LastTime
				local function Path(t)
					if t < 1.5 then return width * (0.1 + 0.3 * t / 1.5), wy end
					if t < 2.5 then
						local k = t - 1.5
						return width * 0.4 + (tx - width * 0.4) * k, wy + (ty - wy) * k
					end
					if t < 3 then return tx + (t * 400 % 7) - 3, ty + (t * 300 % 5) - 2 end
					return tx + (wx - tx) * (t - 3), ty + (wy - ty) * (t - 3)
				end
				local function FadedOut()
					return Within(r, 6, function() return (target.entry.alpha or 1) < 0.05 and not target.entry.hoverWas end)
				end
				local function Window(label, old)
					stub.x, stub.y = wx, wy
					r:Sleep(0.3)
					local faded = FadedOut()
					local ticks, worldTicks, passes, probes, sum, frames = 0, 0, 0, 0, 0, 0
					local wanted, update, probe = ns.FramesPassWanted, ns.UpdateFrames, ns.HoverProbe
					local startAt, enterAt, seenAt, fadeAt = GetTime(), nil, nil, nil
					local alpha0 = target.entry.alpha or 0
					ns.FramesPassWanted = function(...)
						ticks = ticks + 1
						if GetTime() - startAt < 1.5 then worldTicks = worldTicks + 1 end
						return wanted(...)
					end
					ns.UpdateFrames = function(...) passes = passes + 1 return update(...) end
					ns.HoverProbe = function(...) probes = probes + 1 return probe(...) end
					local reads0 = stub.reads -- (a frame's first ask: a GetCursorPosition read, as the real one)
					local reader = CreateFrame("Frame")
					reader:SetScript("OnUpdate", function()
						local t = GetTime() - startAt
						stub.x, stub.y = Path(math.min(t, 4))
						if not enterAt and Inside(stub.x, stub.y) then enterAt = GetTime() end
						if enterAt and not seenAt and target.entry.hoverWas then seenAt = GetTime() end
						if enterAt and not fadeAt and (target.entry.alpha or 0) > alpha0 + 0.001 then fadeAt = GetTime() end
						if metric then
							local ok, value = pcall(C_AddOnProfiler.GetAddOnMetric, ns.ADDON_NAME or addonName, metric)
							if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
								sum, frames = sum + value, frames + 1
							end
						end
					end)
					ns.perfOld = old
					r:Sleep(4)
					ns.perfOld = nil
					reader:SetScript("OnUpdate", nil)
					ns.FramesPassWanted, ns.UpdateFrames, ns.HoverProbe = wanted, update, probe
					local result = { label = label, ticks = ticks / 4, worldTicks = worldTicks / 1.5,
						reads = (stub.reads - reads0) / 4,
						passes = passes / 4, probes = probes / 4, ms = frames > 0 and sum / frames or nil,
						fps = GetFramerate(), faded = faded and true or false,
						seen = enterAt and seenAt and seenAt - enterAt or nil, fade = enterAt and fadeAt and fadeAt - enterAt or nil }
					r:Log(("c %s: %.1f ticks a second (over the world %.1f), %.1f cursor reads a second, "
						.. "%.1f probes and %.1f frames passes a second, us %s ms a frame at %.0f fps; on the frame: hover seen "
						.. "%s s, fading in %s s after (faded first %s)"):format(label, result.ticks, result.worldTicks,
						result.reads, result.probes, result.passes,
						result.ms and ("%.3f"):format(result.ms) or "?", result.fps,
						result.seen and ("%.3f"):format(result.seen) or "never", result.fade and ("%.3f"):format(result.fade) or "never",
						tostring(result.faded)))
					return result
				end
				local windows = {}
				for round = 1, 2 do
					windows[#windows + 1] = Window(("old %d"):format(round), { hover = true })
					windows[#windows + 1] = Window(("new %d"):format(round), nil)
				end
				ns.perfHoverStubs()
				local function Mean(from, key)
					local total, n = 0, 0
					for i = from, #windows, 2 do
						if windows[i][key] then total, n = total + windows[i][key], n + 1 end
					end
					return n > 0 and total / n or nil
				end
				local old = { ticks = Mean(1, "ticks"), worldTicks = Mean(1, "worldTicks"), reads = Mean(1, "reads"),
					ms = Mean(1, "ms"), probes = Mean(1, "probes"), passes = Mean(1, "passes"), seen = Mean(1, "seen") }
				local new = { ticks = Mean(2, "ticks"), worldTicks = Mean(2, "worldTicks"), reads = Mean(2, "reads"),
					ms = Mean(2, "ms"), probes = Mean(2, "probes"), passes = Mean(2, "passes"), seen = Mean(2, "seen") }
				local client, build = Client()
				Save({ step = "hoverprobe", label = "the mouse's hover path in CineMode", at = time(), client = client,
					build = build, windows = windows, probe = { worldOld = worldOld and worldOld.avg,
					worldNew = worldNew and worldNew.avg, overOld = overOld and overOld.avg, overNew = overNew and overNew.avg } })
				local function Ms(v) return v and ("%.3f"):format(v) or "?" end
				r:Log(("ANSWER b the probe a call: over the world %s ms (old %s), over the faded frame %s ms (old %s)"):format(
					Ms(worldNew and worldNew.avg), Ms(worldOld and worldOld.avg), Ms(overNew and overNew.avg),
					Ms(overOld and overOld.avg)))
				r:Log(("ANSWER c the mouse walking: %.1f ticks a second (old %.1f), over the world %.1f (old %.1f), %.1f "
					.. "cursor reads a second (old %.1f), %.1f probes (old %.1f), %.1f frames passes (old %.1f), %s ms a frame "
					.. "(old %s); hover seen %s s after reaching the frame (old %s)"):format(new.ticks or 0, old.ticks or 0,
					new.worldTicks or 0, old.worldTicks or 0, new.reads or 0, old.reads or 0, new.probes or 0, old.probes or 0,
					new.passes or 0, old.passes or 0, Ms(new.ms), Ms(old.ms), Ms(new.seen), Ms(old.seen)))
				-- (The tick not running (offline, no frames, a coarse clock): nothing to judge.)
				if (old.ticks or 0) > 0 then
					if worldOld and worldNew then
						r:Verdict(worldNew.avg < worldOld.avg, ("the probe over the world cheaper: %.3f ms (old %.3f)"):format(
							worldNew.avg, worldOld.avg))
						-- (Over the world most frames go by where the cursor is: a box answers them.
						-- Run q9305: none did, 79 asked a call.)
						r:Verdict((worldNew.boxed or 0) > (worldNew.asked or 0), ("over the world, boxes answer more frames than "
							.. "are asked: %.1f boxed, %.1f asked a call"):format(worldNew.boxed or 0, worldNew.asked or 0))
					end
					r:Verdict((new.worldTicks or 99) < (old.worldTicks or 0) * 0.7, ("fewer ticks moving over the world: %.1f "
						.. "a second (old %.1f)"):format(new.worldTicks or 0, old.worldTicks or 0))
					r:Verdict((new.reads or 99) < (old.reads or 0) * 0.7, ("fewer cursor reads: %.1f a second (old %.1f)")
						:format(new.reads or 0, old.reads or 0))
					for _, w in ipairs(windows) do
						local fps = w.fps and w.fps > 0 and w.fps or 30
						r:Verdict(w.seen ~= nil and w.seen <= 0.06 + 1.5 / fps, ("%s: the hover seen %s s after reaching the "
							.. "frame (0.06 s and a frame at most)"):format(w.label, w.seen and ("%.3f"):format(w.seen) or "never"))
					end
				end
			end },
		-- Standing still with a target of target (2026-12-03 idle keepers, recording
		-- forever-1796311446: keepers and hooks running with nothing to do). Four
		-- fixes, each with its old way under ns.perfOld, timed old then new, 8 s
		-- each: the Plate keeper (a plate's unit frame given back to the game's
		-- pool kept), the Plate parts keeper (your own plate's parts held at a
		-- share), the target of target's hooks and its dress every 0.2 s, the
		-- raid frame dress on each health color set, the camera script watcher's
		-- second run per decision. And what's held, to name the frames.
		{ key = "idlekeepers", title = "idle keepers: plate keepers, target of target hooks, raid dress, "
			.. "script watcher, old against new (stand still)", seconds = 25, handsOff = true,
			run = function(r)
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then
					r:Set("enabled", true)
					r:Set("fadeUI", true)
					if not Within(r, 8, function() return ns.lastCinematic end) then
						r:WaitFor("Stand still a moment: CineMode comes on", { handsOff = true,
							check = function() return ns.lastCinematic end })
					end
				end
				-- (Run q6e6e: in Stormwind with 40 plates up and Unit Frames style at the
				-- game's look, nothing measured idled: the keepers had plates, the target
				-- of target's hooks never ran. Now both are set up here: a look of ours on
				-- the unit frames (the kit puts it back), and asked to stand away from plates.)
				r:Set("styleGeneral", true)
				r:Set("ufStyle", true)
				local up, steps = ns.PageSwitchOf and ns.PageSwitchOf("ufStyle"), 0
				while up and steps < 10 do r:Set(up, true) up, steps = ns.PageSwitchOf(up), steps + 1 end
				r:Set("ufNameColor", "class")
				if ns.BumpSettings then ns.BumpSettings() end
				ns.RefreshUnitStyle()
				-- (No target needed, run qe314: "idk what this test wants". With no target
				-- of target up, the game's every-frame sets on its bars (TargetOfTargetMixin's
				-- OnUpdate: UnitFrame_Update, the same fill, color, range and value each
				-- frame) are made here, on the hidden frame, the same values each time. Our
				-- hooks on those bars run as they would. With one up, the game's own.)
				local tot = _G.TargetFrameToT
				local driver = ns.perfToTDriver or CreateFrame("Frame")
				ns.perfToTDriver = driver
				local function Same(bar)
					if not bar then return nil end
					local fill = bar:GetStatusBarTexture()
					local art = fill and (fill.GetAtlas and fill:GetAtlas() or fill:GetTexture())
					local r1, g1, b1 = bar:GetStatusBarColor()
					local low, high = bar:GetMinMaxValues()
					return { bar = bar, art = art, r = r1, g = g1, b = b1, low = low, high = high, value = bar:GetValue() }
				end
				local sets = { Same(tot and tot.manabar), Same(tot and tot.healthbar) }
				local made = tot ~= nil and not tot:IsShown()
				if made then
					driver:SetScript("OnUpdate", function()
						for _, s in ipairs(sets) do
							if s.art then s.bar:SetStatusBarTexture(s.art) end
							if s.bar == tot.manabar then s.bar:SetStatusBarColor(s.r, s.g, s.b) end
							s.bar:SetMinMaxValues(s.low, s.high)
							s.bar:SetValue(s.value)
						end
					end)
				end
				r:Log(("target of target: %s"):format(made and "none up, its bars' sets made here each frame"
					or "up, the game's own sets"))
				r:Sleep(2) -- (the dress done)
				r:Log(("unit frames style live %s, raid style on %s"):format(tostring(ns.UnitStyleLive and ns.UnitStyleLive()),
					tostring(ns.Setting("rfStyle"))))
				local function Listed()
					local ok, plates = pcall(C_NamePlate.GetNamePlates)
					return ok and type(plates) == "table" and #plates or -1
				end
				local own = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
				local ownListed = false
				for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
					if plate == own then ownListed = true end
				end
				r:Log(("ANSWER state: CineMode %s, in combat %s, %d plates listed, your own plate %s (listed %s, "
					.. "nameplateShowSelf %s), target of target %s, group %s"):format(tostring(ns.lastCinematic),
					tostring(InCombatLockdown()), Listed(), own and "up" or "none", tostring(ownListed),
					tostring(GetCVar("nameplateShowSelf")), tostring(UnitName("targettarget")),
					IsInGroup() and "yes" or "solo"))
				local NAMES = { "Plate keeper", "Plate parts keeper", "Unit frame dress", "Unit frame game set",
					"Unit power color hook", "Unit power keep", "Unit health color", "Unit portrait dress", "Raid frame dress",
					"Camera script watcher", "ns.DecideScene" }
				local function Window(seconds, oldWay)
					ns.perfOld = oldWay and { plateKeeperGone = true, personalParts = true, totIdle = true, raidIdle = true,
						scriptWatcher = true, totOurs = true } or nil
					if ns.BumpSettings then ns.BumpSettings() end
					r:Sleep(1)
					local before = ns.lastProfile
					ns.StartProfile(seconds + 5, true, false)
					r:Sleep(seconds)
					local summary = StopQuiet(before) or {}
					ns.perfOld = nil
					local fps, out = summary.fps or 0, { calls = {}, ms = {}, counts = {} }
					out.fps = fps
					local function Add(row)
						out.calls[row.name] = (out.calls[row.name] or 0) + (row.calls or 0) * fps
						out.ms[row.name] = (out.ms[row.name] or 0) + (row.ms or 0)
					end
					for _, row in ipairs(summary.sections or {}) do
						Add(row)
						for _, child in ipairs(row.children or {}) do Add(child) end
					end
					for name, perFrame in pairs(summary.counts or {}) do out.counts[name] = perFrame * fps end
					return out
				end
				local old = Window(8, true)
				local heldOld, describeOld = ns.platesKeeper.Describe()
				local partsOld, partsDescribeOld = ns.platePartsKept.Describe()
				local new = Window(8, false)
				driver:SetScript("OnUpdate", nil)
				local held, describe = ns.platesKeeper.Describe()
				local parts, partsDescribe = ns.platePartsKept.Describe()
				r:Log(("ANSWER plate keeper held: old %d [%s] | new %d [%s]"):format(heldOld, describeOld, held, describe))
				r:Log(("ANSWER plate parts held: old %d [%s] | new %d [%s]"):format(partsOld, partsDescribeOld, parts,
					partsDescribe))
				for _, name in ipairs(NAMES) do
					r:Log(("ANSWER %s: %.1f a second, %.4f ms a frame (old %.1f, %.4f)"):format(name, new.calls[name] or 0,
						new.ms[name] or 0, old.calls[name] or 0, old.ms[name] or 0))
				end
				-- (Every count the keepers and hooks gave, both ways: the let go reasons name the frames.)
				local seen = {}
				for _, w in ipairs({ old, new }) do
					for name in pairs(w.counts) do
						if (name:find("^plate keeper") or name:find("^plate parts") or name:find("^raid frame dress by")
							or name:find("^Unit frame:"))
							and not seen[name] then
							seen[name] = true
							r:Log(("ANSWER count %s: %.1f a second (old %.1f)"):format(name, new.counts[name] or 0,
								old.counts[name] or 0))
						end
					end
				end
				local plates = Listed()
				if plates == 0 then
					r:Verdict(held == 0 or describe:find("personal=true", 1, true) ~= nil,
						("0 plates listed: the plate keeper holds no frame but your own plate's (%d held: %s)"):format(held,
							describe))
					r:Verdict(parts == 0, ("0 plates listed: the plate parts keeper holds nothing (%d: %s)"):format(parts,
						partsDescribe))
					r:Verdict((new.calls["Plate parts keeper"] or 0) < 2, ("the plate parts keeper asleep: %.1f runs a "
						.. "second (old %.1f)"):format(new.calls["Plate parts keeper"] or 0, old.calls["Plate parts keeper"] or 0))
				else
					r:Log(("%d plates listed: the 0-plates verdicts skipped"):format(plates))
				end
				-- (Each against the old way's own work: none there means nothing was
				-- measured, a FAIL, not a PASS of 0 against 0 as in run q6e6e.)
				local function Old(name) return old.calls[name] or 0 end
				r:Verdict(Old("Unit frame game set") > 0, ("measured: the old way's game sets on the target of target's "
					.. "bars %.1f a second (0: its hooks never ran)"):format(Old("Unit frame game set")))
				r:Verdict(Old("Unit frame dress") > 1 and (new.calls["Unit frame dress"] or 0) <= 1, ("the target of "
					.. "target not dressed again and again: %.1f dresses a second (old %.1f)"):format(
						new.calls["Unit frame dress"] or 0, Old("Unit frame dress")))
				-- (Run qb8e2: with a look of ours on the bars each game set still reaches
				-- the hook (it puts that one bar's look back), so judged by its time: the
				-- whole frame's dress was in it. At the game's look, by its count.)
				local plainSets = (new.counts["Unit frame: one bar's look back"] or 0) < 1
				local setMs, setMsOld = new.ms["Unit frame game set"] or 0, old.ms["Unit frame game set"] or 0
				r:Log(("ANSWER bars: %s"):format(plainSets and "the game's look (sets skipped)"
					or "a look of ours (one bar's look put back each set)"))
				-- (By time either way, run qf596: at the game's look each set still reaches
				-- the timed hook, which finds it the same (191.7 a second, 0.0135 ms a
				-- frame against the old way's 0.5949). Its count isn't the cost.)
				r:Verdict(setMsOld > 0 and setMs < setMsOld / 3, ("the game's same sets on its bars (%s): %.4f ms a "
					.. "frame (old %.4f), %.1f a second, one bar put back %.1f a second"):format(plainSets and "the game's look"
						or "our look", setMs, setMsOld, new.calls["Unit frame game set"] or 0,
						new.counts["Unit frame: one bar's look back"] or 0))
				r:Verdict(Old("Unit power keep") > 0 and (new.calls["Unit power keep"] or 0) < Old("Unit power keep") / 4 + 3,
					("the power keep check: %.1f a second (old %.1f)"):format(new.calls["Unit power keep"] or 0,
						Old("Unit power keep")))
				r:Verdict((new.calls["Raid frame dress"] or 0) <= (old.calls["Raid frame dress"] or 0),
					("raid frame dress: %.1f a second (old %.1f)"):format(new.calls["Raid frame dress"] or 0,
						old.calls["Raid frame dress"] or 0))
				local decisions = new.calls["ns.DecideScene"] or 0
				local runs = new.calls["Camera script watcher"] or 0
				-- (Run qf596: 82 runs a second, old way 86, for 4 decisions: something
				-- held it on both ways. What, named here. A raised zoom max held runs it
				-- every frame: found 2026-12-03, a follow-up, not this step's fix.)
				local why = ns.CameraWatcherWhy and ns.CameraWatcherWhy() or "?"
				r:Log(("ANSWER camera script watcher on for: %s"):format(why))
				local line = ("camera script watcher: %.1f runs a second for %.1f decisions (old %.1f for %.1f)"):format(runs,
					decisions, old.calls["Camera script watcher"] or 0, old.calls["ns.DecideScene"] or 0)
				if why:find("zoom max held", 1, true) then
					r:Log("KNOWN (not this fix, a follow-up): " .. line .. ", a raised zoom max held")
				else
					r:Verdict(runs <= decisions * 1.2 + 0.5, line)
				end
				r:Shot("the target of target frame, our look on it", { behind = tot })
			end },
		-- The Plate keeper's net (Effects.lua), 2026-12-03. At rest in Westfall
		-- (/perf forever-2026-12-03-2013) it put back a faded plate's alpha "late"
		-- 0.003 times a frame, 3x as often as the hooked game calls, while WoW
		-- Forever's own UI code sets that alpha in one place only (the range
		-- fade, hooked). Now a timer every 0.25 s, and a read within a step of
		-- ours left (a frame's alpha may read back rounded). What moved it is
		-- logged on every put-back, with the exact values: 20 s the old pace
		-- (ns.perfOld.plateKeeperPace: every frame, equal only), 20 s the new.
		-- A plate's alpha read back after a set, on a frame of ours and on a
		-- held plate, says whether the "late" ones were only rounding.
		{ key = "platekeep", title = "plate keeper: what moves a faded plate's alpha; its net old (every frame) "
			.. "vs new (0.25 s)", seconds = 55,
			say = "Stand still out of a fight with mobs' nameplates in view, CineMode on (it asks you to walk there if "
				.. "none are faded); then hands off, about 50 s.",
			run = function(r)
				if not Within(r, 20, function() return not InCombatLockdown() end) then
					return r:Skip("in a fight: out of one first")
				end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local keeper = ns.platesKeeper
				if not (keeper and keeper.Net) then return r:Skip("no timer net in this copy") end
				r:Set("handlePlates", true)
				if not ns.lastCinematic then
					r:Set("enabled", true)
					r:Set("fadeUI", true)
					if not Within(r, 8, function() return ns.lastCinematic end) then
						r:WaitFor("Stand still a moment: CineMode comes on", { handsOff = true,
							check = function() return ns.lastCinematic end })
					end
				end
				local function Held() return (keeper.Describe()) end
				local function Listed()
					local ok, plates = pcall(C_NamePlate.GetNamePlates)
					return ok and type(plates) == "table" and #plates or 0
				end
				if Held() == 0 then
					local answer = r:WaitFor("Walk till mobs' nameplates are in view (no fight), then stand still.",
						{ seconds = 120, check = function() if Held() > 0 then return "in view" end end })
					if answer ~= "in view" then return r:Skip("no faded plate held: none came into view") end
					r:Sleep(2)
				end
				local function N(v)
					if v == nil then return "nil" end
					if issecretvalue and issecretvalue(v) then return "secret" end
					if type(v) == "number" then return ("%.17g"):format(v) end
					return tostring(v)
				end
				-- a: rounding. A value set, read back at once: a frame of ours, and a
				-- held plate's unit frame (ours put back on it the same frame).
				local VALUES = { 0, 0.94, 0.4, 0.37, 0.5, 1 / 3, 0.25, 0.537 }
				local mine = CreateFrame("Frame")
				local roundsMine = 0
				for _, v in ipairs(VALUES) do
					mine:SetAlpha(v)
					local back = mine:GetAlpha()
					if back ~= v then roundsMine = roundsMine + 1 end
					r:Log(("ANSWER rounding, a frame of ours: set %s, read %s"):format(N(v), N(back)))
				end
				local heldFrame
				for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
					local f = plate.UnitFrame
					if f and f.cinematicAlpha and ns.Reachable(plate) then heldFrame = f break end
				end
				local roundsPlate = 0
				if heldFrame then
					local ours = heldFrame.cinematicAlpha
					for _, v in ipairs(VALUES) do
						heldFrame:SetAlpha(v)
						local back = heldFrame:GetAlpha()
						if back ~= v then roundsPlate = roundsPlate + 1 end
						r:Log(("ANSWER rounding, a held plate's unit frame: set %s, read %s"):format(N(v), N(back)))
					end
					heldFrame:SetAlpha(ours)
				end
				r:Log(("ANSWER rounding: a frame of ours read %d of %d values back unequal, a plate %s"):format(roundsMine,
					#VALUES, heldFrame and (roundsPlate .. " of " .. #VALUES) or "(none held)"))
				-- b: what moved a plate, on each put-back and each read left within a
				-- step: the unit, the values, how long since we set it, since the
				-- game's range fade ran on it (hooked here too, test only), since its
				-- plate came; its unit's fight, threat and range, the plate's alpha.
				local probe = { on = false, lastSet = setmetatable({}, { __mode = "k" }),
					lastFade = setmetatable({}, { __mode = "k" }), addedAt = {}, lines = 0, counts = {} }
				ns.plateKeepProbe = probe
				if not ns.plateKeepProbeHooked then
					ns.plateKeepProbeHooked = true
					hooksecurefunc("CompactUnitFrame_UpdateCenterStatusIcon", function(f)
						local p = ns.plateKeepProbe
						if p and p.on and f then p.lastFade[f] = GetTime() end
					end)
					local realSet = ns.SetPlateAlpha
					ns.SetPlateAlpha = function(plate, alpha, ...)
						local p = ns.plateKeepProbe
						if p and p.on and plate and plate.UnitFrame then p.lastSet[plate.UnitFrame] = GetTime() end
						return realSet(plate, alpha, ...)
					end
				end
				local events = CreateFrame("Frame")
				events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
				events:SetScript("OnEvent", function(_, _, unit) if unit then probe.addedAt[unit] = GetTime() end end)
				local function Since(t) return t and ("%.2fs"):format(GetTime() - t) or "never" end
				local function Note(kind, frame, alpha, wanted, byHook)
					if not probe.on then return end
					local key = probe.window .. " " .. kind .. (byHook and " (hook)" or " (net)")
					probe.counts[key] = (probe.counts[key] or 0) + 1
					if probe.lines >= 60 then return end
					probe.lines = probe.lines + 1
					local unit = frame.unit
					local name = unit and UnitName(unit)
					local plate = frame:GetParent()
					local okThreat, threat = pcall(UnitThreatSituation, "player", unit)
					local diff = (type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)))
						and ("%.6f"):format(alpha - wanted) or "?"
					r:Log(("PROBE %s %s: %s (%s) found %s ours %s diff %s | we set it %s ago, range fade ran %s ago, plate "
						.. "came %s ago | unit fight %s, threat %s, outOfRange %s, inDistance %s, fadeOutOfRange %s | plate "
						.. "alpha %s, shown %s, in combat %s"):format(probe.window, key, N(name), tostring(unit), N(alpha),
						N(wanted), diff, Since(probe.lastSet[frame]), Since(probe.lastFade[frame]),
						Since(unit and probe.addedAt[unit]), N(unit and UnitAffectingCombat(unit)),
						okThreat and N(threat) or "err", N(frame.outOfRange), N(frame.inDistance),
						N(frame.optionTable and frame.optionTable.fadeOutOfRange), N(plate and plate.GetAlpha and plate:GetAlpha()),
						N(frame:IsShown()), tostring(InCombatLockdown())))
				end
				local watchWas = ns.plateWatch
				ns.plateWatch = {
					PutBack = function(frame, alpha, wanted, byHook) Note("put back", frame, alpha, wanted, byHook) end,
					Near = function(frame, alpha, wanted, byHook) Note("within a step, left", frame, alpha, wanted, byHook) end,
				}
				local function Window(label, old, seconds)
					ns.perfOld = old
					probe.window = label
					keeper.Arm() -- (the pace switched now, not at its next look)
					r:Sleep(1)
					local before = ns.lastProfile
					probe.on = true
					ns.StartProfile(seconds + 5, true, false)
					-- (The most held at any second: run qb379 read 0 at each window's
					-- end, after its plates had faded out and been let go.)
					local most = Held()
					for _ = 1, seconds do
						r:Sleep(1)
						most = math.max(most, Held())
					end
					local summary = StopQuiet(before) or {}
					probe.on = false
					ns.perfOld = nil
					local fps, out = summary.fps or 0, { calls = 0, ms = 0, counts = {}, held = most, listed = Listed() }
					out.fps = fps
					for _, row in ipairs(summary.sections or {}) do
						if row.name == "Plate keeper" then
							out.calls, out.ms = out.calls + (row.calls or 0) * fps, out.ms + (row.ms or 0)
						end
						for _, child in ipairs(row.children or {}) do
							if child.name == "Plate keeper" then
								out.calls, out.ms = out.calls + (child.calls or 0) * fps, out.ms + (child.ms or 0)
							end
						end
					end
					for name, perFrame in pairs(summary.counts or {}) do
						if name:find("^plate keeper") then out.counts[name] = perFrame * fps end
					end
					r:Log(("ANSWER %s: Plate keeper %.1f runs a second, %.4f ms a frame, %.0f fps; %d plates held, %d listed")
						:format(label, out.calls, out.ms, fps, out.held, out.listed))
					for name, perSecond in pairs(out.counts) do
						r:Log(("ANSWER %s count %s: %.2f a second (%.0f in %d s)"):format(label, name, perSecond,
							perSecond * seconds, seconds))
					end
					return out
				end
				local old = Window("old", { plateKeeperPace = true }, 20)
				local new = Window("new", nil, 20)
				ns.plateWatch = watchWas
				ns.plateKeepProbe = nil
				events:UnregisterAllEvents()
				keeper.Arm()
				for key, n in pairs(probe.counts) do r:Log(("ANSWER probe %s: %d"):format(key, n)) end
				local LATE = "plate keeper: put back late (found by the check in turn)"
				local HOOK = "plate keeper: put back at once (the game's call, hooked)"
				r:Log(("ANSWER put back late: old %.2f a second, new %.2f; at once by the hook: old %.2f, new %.2f")
					:format(old.counts[LATE] or 0, new.counts[LATE] or 0, old.counts[HOOK] or 0, new.counts[HOOK] or 0))
				r:Verdict(old.held > 0 and new.held > 0, ("faded plates held to measure, the most at once: old %d, new %d")
					:format(old.held, new.held))
				r:Verdict(new.calls <= 5, ("the net at its timer's pace: %.1f runs a second (old %.1f)"):format(new.calls,
					old.calls))
				r:Verdict(new.ms < old.ms or old.ms == 0, ("Plate keeper: %.4f ms a frame (old %.4f)"):format(new.ms, old.ms))
				r:Verdict((new.counts[LATE] or 0) == 0, ("no plate put back late by the net: %.2f a second (old %.2f; "
					.. "PROBE lines say what moved them)"):format(new.counts[LATE] or 0, old.counts[LATE] or 0))
			end },
		-- Real play, a normal recording (as /cine profiler 120), 2026-12-03 spike
		-- hunt: 40 s standing still, 40 s walking with the mouse moving, 40 s in
		-- a fight, in a city with plates and CineMode on. Its frames over 5 ms by
		-- owner (Profiler.lua NoteFrameEnd) go in the log; the recording is kept
		-- as the Profiler page's last (saved on the reload: analyze.py --all).
		-- (q689f: the fight in the same 2 minutes meant leaving the city mid-run,
		-- "hard to go from city to a fight": the fight is its own step, playfight.)
		{ key = "play", title = "real play in a city recorded 80 s: standing, walking; frames over 5 ms by owner",
			seconds = 85,
			say = "In a city with nameplates around: stand still 40 s, then walk about moving the mouse 40 s.",
			run = function(r)
				local since = GetTime() - (ns.profilerLoadedAt or 0)
				if since < 30 then
					r:Prompt("Hands off: waiting for the UI's first 30 s to pass (its builds left out).", nil, 30 - since, nil, true)
					r:Sleep(30 - since)
				end
				PlayRecording(r, 80, function()
					r:Prompt("Hands off: stand still (1 of 2).", nil, 40, nil, true)
					r:Sleep(40)
					r:Prompt("Your turn: walk about and move the mouse around (2 of 2).", nil, 40)
					r:Sleep(40)
				end)
			end },
		-- A fight anywhere, its own recording (60 s from the fight's start).
		-- The settings pages still waiting are made before it (as the recording
		-- would), so their builds don't land in the fight.
		-- (The same with the 12-03 spike fixes turned back, ns.perfOld: the ring's
		-- tooltips all at a fight's end, CVar writes of the same value, the unit
		-- frame parts at once, enemy names off as the fight ends: FIGHT_FIXES.
		-- Before playfight, so the new code's recording is the
		-- one kept as the Profiler page's last.)
		{ key = "playfightold", title = "real play in a fight recorded 60 s, the spike fixes turned back (old code)",
			seconds = 65,
			say = "Go anywhere with mobs; start a fight and fight a few one after another for a minute.",
			run = function(r)
				ns.perfOld = ns.perfOld or {}
				for _, key in ipairs(FIGHT_FIXES) do ns.perfOld[key] = true end
				r:Log("OLD CODE: ns.perfOld " .. table.concat(FIGHT_FIXES, ", "))
				FightRecording(r)
				for _, key in ipairs(FIGHT_FIXES) do ns.perfOld[key] = nil end
			end },
		{ key = "playfight", title = "real play in a fight recorded 60 s, wherever you are; frames over 5 ms by owner",
			seconds = 65,
			say = "Go anywhere with mobs; start a fight and fight a few one after another for a minute.",
			run = function(r)
				if ns.perfOld then for _, key in ipairs(FIGHT_FIXES) do ns.perfOld[key] = nil end end
				FightRecording(r)
			end },
		-- (/perf 2026-12-04, recording qeb73.) The minimap's dot sweep (Nearby
		-- Dots, Forever) took 18.5 ms in one frame, unnamed. Standing still 20 s,
		-- the sweep every 4 s: its pieces' times (begin, known spots, a dot's
		-- name, a quest's?, end, marked) and its frames over 5 ms.
		{ key = "sweepframe", title = "the minimap dot sweep's pieces timed, standing still 20 s", seconds = 40,
			say = "Out of a fight, in the open world (not a city or dungeon), with Find Herbs or Find Minerals tracking on. Hands off: mouse and keys still.",
			run = function(r)
				if not (ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap()) then
					return r:Skip("no cursor sweep on this client")
				end
				if InCombatLockdown() then return r:Skip("in a fight: the sweep stops in fights") end
				r:Set("minimapNodesByCursor", true)
				-- (A sweep seen before recording: in a city (its Show in row: Open
				-- world) none runs, and run q385c in Stormwind recorded 20 s of nothing.)
				local swept = Within(r, 10, function()
					local busy, job = ns.MinimapSweepBusy()
					return busy or job
				end)
				if not swept then
					-- (The sweep's own reason only: run q7d66's was tracking off, not the city.)
					return r:Skip("no dot sweep in 10 s; the sweep says: " .. tostring(ns.CursorSweepNoted
						and ns.CursorSweepNoted()))
				end
				local made = false
				if ns.MakeLazyPagesSoon and ns.MakeLazyPagesSoon("a CPU recording", nil, function() made = true end) then
					r:Prompt("Hands off: the settings pages still waiting are being made first.", nil, 20, nil, true)
					Within(r, 90, function() return made end)
				end
				local p = PlayRecording(r, 20, function()
					r:Prompt("Hands off: mouse and keys still for 20 s.", nil, 20, nil, true)
				end)
				if not p then return end
				local pieces, spikes = 0, 0
				for _, line in ipairs(p.lines or {}) do
					if line:find("Minimap sweep", 1, true) then
						r:Log(line)
						pieces = pieces + 1
						-- (A frame over 5 ms owned by the sweep: its slowest-first line.)
						if line:find("^%s+at [%d.]+ s: ours") and line:find("owner loop NodeSweep", 1, true) then
							spikes = spikes + 1
						end
					elseif line:find("count minimap", 1, true) then
						r:Log(line)
					end
				end
				r:Verdict(pieces > 0, ("the sweep's pieces in the recording: %d line(s)"):format(pieces))
				-- (The start spread over frames, cursor.BEGIN_MS, after qd592's four 5.5-7.1 ms frames.)
				r:Verdict(spikes == 0, ("no frame over 5 ms owned by the sweep: %d"):format(spikes))
				r:Log(("ANSWER sweep lines %d, its frames over 5 ms %d"):format(pieces, spikes))
			end },
		-- (/perf 2026-12-04, the two left open.) (1) The session's worst frame
		-- (the user's screenshot: PeakTime 63.6 ms) read first thing, with how
		-- long since the UI loaded: high already, with nothing done since the
		-- /reload, it's the load (the Addon startup profiling session's). (2)
		-- A fight's start and end frames, the recording running BEFORE the pull
		-- (FightRecording starts with it and missed the pull's own frame,
		-- 15.5 ms in recording 12:06): the frames over 5 ms with their parts
		-- under 0.5 ms and collections, the fight start's names and other
		-- settings, and each CVar written by name.
		{ key = "pullframe", title = "the session's worst frame since load, then one pull and its end, recorded",
			seconds = 50,
			say = "Stand near one mob you can kill on your own. When asked, pull it and kill it, then stand still.",
			run = function(r)
				local M = Enum and Enum.AddOnProfilerMetric
				local P = C_AddOnProfiler
				local since = GetTime() - (ns.profilerLoadedAt or 0)
				if M and P and P.GetAddOnMetric then
					local parts = {}
					for _, key in ipairs({ "PeakTime", "SessionAverageTime", "CountTimeOver5Ms", "CountTimeOver10Ms",
						"CountTimeOver50Ms", "CountTimeOver100Ms" }) do
						if M[key] then
							local ok, value = pcall(P.GetAddOnMetric, addonName, M[key])
							parts[#parts + 1] = ("%s %s"):format(key, ok and tostring(value) or "?")
						end
					end
					r:Log(("ANSWER peak since load (%.0f s since the UI loaded): %s"):format(since, table.concat(parts, ", ")))
				else
					r:Log("peak: the game's profiler isn't on this client")
				end
				local made = false
				if ns.MakeLazyPagesSoon and ns.MakeLazyPagesSoon("a CPU recording", nil, function() made = true end) then
					r:Prompt("Hands off: the settings pages still waiting are being made first.", nil, 20, nil, true)
					Within(r, 90, function() return made end)
				end
				if InCombatLockdown() then return r:Skip("already in a fight: the pull's frame can't be caught") end
				local startAt, pulledAt, endedAt
				local p = PlayRecording(r, 45, function()
					startAt = GetTime()
					-- (By what woke it: the lock comes on after PLAYER_REGEN_DISABLED, so
					-- InCombatLockdown() read false right then and the pull went unseen,
					-- qe8a8 2026-12-04.)
					local woke = r:WaitFor("Your turn: pull one mob and kill it, then stand still. The recording is running.",
						{ events = { "PLAYER_REGEN_DISABLED" }, seconds = 25,
							check = function() return GetTime() - startAt > 25 and "no pull" end })
					if woke ~= "PLAYER_REGEN_DISABLED" then return end
					r:Sleep(0.5) -- (the lock on, before the fight's end is looked for)
					pulledAt = GetTime()
					while ns.IsProfiling() and InCombatLockdown() do r:Sleep(0.25) end
					endedAt = not InCombatLockdown() and GetTime() or nil
					r:Prompt("Hands off: stand still till the recording ends.", nil, 10, nil, true)
				end)
				if not p then return end
				if not pulledAt then return r:Fail("no pull in the recording's first 25 s") end
				r:Log(("pull at %.1f s of the recording, its end %s"):format(pulledAt - startAt,
					endedAt and ("%.1f s after"):format(endedAt - pulledAt) or "not in it"))
				local counts, starts = 0, 0
				for _, line in ipairs(p.lines or {}) do
					if line:find("CVar written: ", 1, true) then
						r:Log(line)
						counts = counts + 1
					elseif line:find("fight start", 1, true) then
						r:Log(line)
						starts = starts + 1
					end
				end
				r:Verdict(starts > 0, "the fight start's parts in the recording")
				r:Log(("ANSWER CVar write lines %d, fight start lines %d"):format(counts, starts))
			end },
		-- Walking for real against standing still (the user, 2026-12-05: "How
		-- can the addon be 5-6% CPU when im just walking around?"; the readout
		-- 0.1-0.25 ms a frame standing, 0.4-0.7 in the stretches with walking).
		-- otherloops stands a walk in (ns.playerMoving), which brings no plates
		-- or minimap dots in and out; this one has you walk, and puts two plain
		-- recordings side by side: every timed part and count, by how much it
		-- grew walking. Offline: Tools/offline/perftest.lua.
		-- (2026-12-17, B77: a player's 88 frames of ~41 ms, each fade step asking every
		-- taken part ~10 game calls. A scratch frame of 600 parts that ignore its
		-- alpha, faded in steps: one SyncDetached step timed, old (every step in
		-- full, ns.perfOld.detachedEvery) and new, the same alphas both. Offline:
		-- Tools/offline/detachedstep.lua.)
		{ key = "fadestep", title = "one fade step of a frame holding 600 parts that ignore its alpha, old and new",
			seconds = 20,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not (ns.SyncDetached and ns.OnIgnoreParentAlpha) then return r:Skip("no detached parts code") end
				local root = CreateFrame("Frame", nil, UIParent)
				root:SetSize(10, 10)
				root:Show()
				local parts = {}
				for i = 1, 600 do
					local part = CreateFrame("Frame", nil, root)
					part:SetIgnoreParentAlpha(true)
					if ns.DetachedNotOurs then ns.DetachedNotOurs(part) end
					parts[i] = part
				end
				local alpha = 0.6
				local function Step() alpha = alpha > 0.1 and alpha - 0.01 or 0.6 root:SetAlpha(alpha) ns.SyncDetached(root) end
				root:SetAlpha(1)
				ns.SyncDetached(root)
				root:SetAlpha(alpha)
				ns.SyncDetached(root)
				r:Sleep(0.2)
				local function Alphas()
					local out = {}
					for i = 1, 600, 100 do out[#out + 1] = ("%.3f"):format(parts[i]:GetAlpha()) end
					return table.concat(out, " ")
				end
				ns.perfOld = { detachedEvery = true }
				alpha = 0.5
				Step()
				local oldAlphas = Alphas()
				local old = Bench(r, "fadestep-old", "one fade step, 600 parts, old", Step)
				ns.perfOld = nil
				alpha = 0.5
				Step()
				local newAlphas = Alphas()
				local new = Bench(r, "fadestep", "one fade step, 600 parts, new", Step)
				r:Log(("part alphas after one step at 0.49: old %s | new %s"):format(oldAlphas, newAlphas))
				r:Verdict(oldAlphas == newAlphas, "the same part alphas old and new")
				-- (The first run's parts all stayed 1.000: ours, never taken. Fading means below 1.)
				r:Verdict(parts[1]:GetAlpha() < 0.99, ("the parts were taken and faded: %.3f"):format(parts[1]:GetAlpha()))
				if old and new then
					r:Log(("  fade step: %.3f -> %.3f ms a step"):format(old.avg, new.avg))
					if old.avg > 0.05 then
						r:Verdict(new.avg < old.avg * 0.7, ("a fade step at least 30%% cheaper: %.3f -> %.3f ms"):format(old.avg, new.avg))
					end
				end
				root:SetAlpha(1)
				ns.SyncDetached(root)
				root:Hide()
			end },
		-- (2026-12-17 /perf, fix cards 2026-12-17-cooldown-bar-layout-hook and
		-- 2026-12-17-unit-parts-skip-absent: a target change applied every unit frame's
		-- parts from scratch (1.1 to 3.1 ms) and each of the three cooldown bars' Layout
		-- hooks placed all three bars. Each timed old (ns.perfOld) and new, the same
		-- end state both. Offline: Tools/offline/unitpartsskip.lua, cdmlayouthook.lua.)
		{ key = "targetparts", title = "applying every unit frame's parts (a target change), old and new",
			seconds = 20,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not (ns.ApplyUnitFrameParts and ns.unitPartsHidden) then return r:Skip("no unit frame parts code") end
				local function Hidden()
					local list = {}
					for region, value in pairs(ns.unitPartsHidden) do list[#list + 1] = tostring(region) .. "=" .. tostring(value) end
					table.sort(list)
					return #list, table.concat(list, ",")
				end
				ns.ApplyUnitFrameParts()
				ns.perfOld = { partsAll = true }
				ns.ApplyUnitFrameParts()
				local oldCount, oldState = Hidden()
				local old = Bench(r, "targetparts-old", "apply every unit frame's parts, old", ns.ApplyUnitFrameParts)
				ns.perfOld = nil
				ns.ApplyUnitFrameParts()
				local newCount, newState = Hidden()
				local new = Bench(r, "targetparts", "apply every unit frame's parts, new", ns.ApplyUnitFrameParts)
				r:Log(("parts hidden after an apply: old %d, new %d"):format(oldCount, newCount))
				r:Verdict(oldState == newState, "the same parts hidden old and new")
				if old and new then
					r:Log(("  unit frame parts apply: %.3f -> %.3f ms a call, %.2f -> %.2f KB"):format(old.avg, new.avg,
						old.kbCall, new.kbCall))
					if old.avg > 0.05 then
						r:Verdict(new.avg < old.avg * 0.95, ("an apply at least 5%% cheaper: %.3f -> %.3f ms"):format(old.avg, new.avg))
					end
				end
			end },
		{ key = "cdmlayouts", title = "a target change's three cooldown bar Layout hooks, old (a full pass each) and new (the bar's own)",
			seconds = 20,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if not (ns.CenterCooldownIcons and ns.COOLDOWN_CENTER_BARS and ns.EachCooldownIcon) then
					return r:Skip("no cooldown centering code")
				end
				local bars = {}
				for name in pairs(ns.COOLDOWN_CENTER_BARS) do
					if _G[name] and _G[name].IsShown and _G[name]:IsShown() then bars[#bars + 1] = name end
				end
				table.sort(bars)
				if #bars < 2 then return r:Skip("fewer than two Cooldown Manager bars shown: turn on two in Edit Mode") end
				if ns.FeatureYieldedTo and ns.FeatureYieldedTo("cooldownCenter") then
					return r:Skip("another addon lays the cooldown bars out")
				end
				-- (Close the gaps on for the run, each bar's own setting put back after.)
				local defaults = ns.db.cooldownGroupDefaults
				local saved = {}
				for _, group in pairs(ns.COOLDOWN_CENTER_BARS) do
					local set = defaults[group]
					saved[group] = { had = set ~= nil, center = set and set.center }
					defaults[group] = set or {}
					defaults[group].center = true
				end
				local function Restore()
					for group, was in pairs(saved) do
						if not was.had then defaults[group] = nil else defaults[group].center = was.center end
					end
					ns.CenterCooldownIcons()
				end
				local function Places()
					local out = {}
					ns.EachCooldownIcon(function(icon, _, bar)
						local ok, _, _, _, x, y = pcall(icon.GetPoint, icon, 1)
						out[#out + 1] = bar:sub(1, 3) .. (ok and ("%.1f,%.1f"):format(tonumber(x) or 0, tonumber(y) or 0) or "?")
					end, true)
					table.sort(out)
					return #out, table.concat(out, " ")
				end
				local function AllFull() for _ = 1, #bars do ns.CenterCooldownIcons() end end
				local function EachOwn() for _, name in ipairs(bars) do ns.CenterCooldownIcons(name) end end
				local ok, err = pcall(function()
					ns.CenterCooldownIcons()
					AllFull()
					local oldCount, oldPlaces = Places()
					local old = Bench(r, "cdmlayouts-old", "three bar hooks, a full pass each", AllFull)
					ns.CenterCooldownIcons()
					EachOwn()
					local newCount, newPlaces = Places()
					local new = Bench(r, "cdmlayouts", "three bar hooks, each its own bar", EachOwn)
					r:Log(("%d icons in %d bars; places the same: %s"):format(oldCount, #bars, tostring(oldPlaces == newPlaces)))
					r:Verdict(oldCount == newCount and oldPlaces == newPlaces, "the same icon places old and new")
					if old and new then
						r:Log(("  bar hooks: %.3f -> %.3f ms a target change, %.2f -> %.2f KB"):format(old.avg, new.avg,
							old.kbCall, new.kbCall))
						if old.avg > 0.05 then
							r:Verdict(new.avg < old.avg * 0.7, ("bar hooks at least 30%% cheaper: %.3f -> %.3f ms"):format(old.avg, new.avg))
						end
					end
				end)
				Restore()
				if not ok then r:Fail("cdmlayouts errored: " .. tostring(err)) end
			end },
		{ key = "walkreal", title = "walking for real against standing still: every timed part, by how much it grows",
			seconds = 30,
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				local SECONDS = 10
				-- (q3c55: the minimap's fade walked its parts twice, ~4.5 ms in one
				-- frame. The parts there, and one whole walk timed, each root.)
				if ns.DetachedWalkBench then
					for _, name in ipairs({ "MinimapCluster", "Minimap" }) do
						local root = _G[name]
						if root then
							-- (qe6ae: 1543 parts, 4.4 ms. Old, the whole walk at once; new, the
							-- walk as split now, timed whole here: in play at most 1.5 ms a frame.)
							local start = debugprofilestop()
							local visited, found = ns.DetachedWalkBench(root)
							local oldMs = debugprofilestop() - start
							start = debugprofilestop()
							local newVisited, newFound = ns.DetachedWalkBench(root, true)
							r:Log(("detached parts walk of %s: %d parts visited, %d ignore its alpha, %.2f ms; "
								.. "split walk: %d visited, %d found, %.2f ms in all"):format(name, visited, found, oldMs,
								newVisited, newFound, debugprofilestop() - start))
						end
					end
				end
				-- One plain recording; the frames you moved in counted by a watch
				-- frame (kept for putBack: a step cut short stops it).
				local function Measure(label)
					local frames, moved = 0, 0
					local watch = CreateFrame("Frame")
					ns.perfWalkWatch = watch
					watch:SetScript("OnUpdate", function()
						frames = frames + 1
						if IsPlayerMoving() then moved = moved + 1 end
					end)
					local before = ns.lastProfile
					ns.StartProfile(SECONDS + 5, true, false)
					r:Sleep(SECONDS)
					local summary = StopQuiet(before) or {}
					watch:SetScript("OnUpdate", nil)
					ns.perfWalkWatch = nil
					local game = summary.game
					local fps = summary.fps or 0
					-- Each part by name: a section's row, and each part inside a section
					-- (parts summed over the sections they ran in).
					local parts = {}
					local function Add(name, row, section)
						local part = parts[name]
						if not part then
							part = { name = name, ms = 0, perSecond = 0, kb = 0, worst = 0, section = section }
							parts[name] = part
						end
						part.ms = part.ms + (row.ms or 0)
						part.perSecond = part.perSecond + (row.calls or 0) * fps
						part.kb = part.kb + (row.kb or 0)
						part.worst = math.max(part.worst, row.worst or 0)
					end
					for _, row in ipairs(summary.sections or {}) do
						Add(row.name, row, true)
						for _, child in ipairs(row.children or {}) do Add("  > " .. child.name, child, false) end
					end
					local counts = {}
					for name, n in pairs(summary.counts or {}) do counts[name] = n * fps end
					local result = { label = label, fps = fps, frames = frames, moved = frames > 0 and moved / frames or 0,
						us = game and game.addon or nil, all = game and game.overall or nil, frameMs = game and game.app or nil,
						total = summary.total or 0, kb = summary.kb or 0, parts = parts, counts = counts,
						startState = summary.startState, endState = summary.endState }
					r:Log(("%s %.0f s at %.0f fps: the game's profiler, us %s ms a frame, all addons %s, the frame %s ms; "
						.. "measured by us %.3f ms a frame (untimed %s), %.1f KB a second; moving %.0f%% of frames; at the "
						.. "start: %s; at the end: %s"):format(label, SECONDS, fps,
						result.us and ("%.3f"):format(result.us) or "?", result.all and ("%.3f"):format(result.all) or "?",
						result.frameMs and ("%.2f"):format(result.frameMs) or "?", result.total,
						result.us and ("%.3f"):format(result.us - result.total) or "?", result.kb, result.moved * 100,
						tostring(result.startState), tostring(result.endState)))
					return result
				end
				r:Prompt("Hands off: stand still 10 s.", nil, SECONDS + 2, nil, true)
				r:Sleep(1)
				local still = Measure("a standing still")
				r:Prompt("Your turn: walk (hold W or autorun) past mobs or NPCs, their nameplates coming and going, and keep "
					.. "walking till this box says stop (about 12 s). No targeting, no fights.", nil, SECONDS + 15)
				local started = Within(r, 60, IsPlayerMoving)
				if not started then
					r:Log("no walk started in 60 s: the walking window left out")
					return r:Verdict(false, "you walked (IsPlayerMoving) within 60 s")
				end
				r:Sleep(1) -- (the walk's start, its wakes, left out)
				local walk = Measure("b walking")
				r:Prompt("Stop: done. Thanks.", nil, 3, nil, true)
				-- (No frames counted (offline, no frames run): nothing to judge.)
				if walk.frames > 0 then
					r:Verdict(walk.moved >= 0.8, ("you walked through the window (%.0f%% of frames moving)")
						:format(walk.moved * 100))
					r:Verdict(still.moved <= 0.1, ("you stood still through the first window (%.0f%% of frames moving)")
						:format(still.moved * 100))
				end
				-- What grew: every part and count, walking less standing.
				local function Fmt(v, f) return v and (f or "%.3f"):format(v) or "?" end
				r:Log(("ANSWER us (the game's profiler): standing %s -> walking %s ms a frame (%s); measured %.3f -> %.3f; "
					.. "untimed %s -> %s; KB a second %.1f -> %.1f; fps %.0f -> %.0f"):format(Fmt(still.us), Fmt(walk.us),
					(still.us and walk.us) and ("%+.3f"):format(walk.us - still.us) or "?", still.total, walk.total,
					still.us and Fmt(still.us - still.total) or "?", walk.us and Fmt(walk.us - walk.total) or "?",
					still.kb, walk.kb, still.fps, walk.fps))
				local rows = {}
				local names = {}
				for name in pairs(still.parts) do names[name] = true end
				for name in pairs(walk.parts) do names[name] = true end
				for name in pairs(names) do
					local a = still.parts[name] or { ms = 0, perSecond = 0, kb = 0, worst = 0 }
					local b = walk.parts[name] or { ms = 0, perSecond = 0, kb = 0, worst = 0 }
					rows[#rows + 1] = { name = name, a = a, b = b, grew = b.ms - a.ms,
						section = (still.parts[name] or walk.parts[name]).section }
				end
				table.sort(rows, function(x, y) return x.grew > y.grew end)
				r:Log("ANSWER parts by how much they grew (ms a frame standing -> walking; runs a second; KB a second; "
					.. "worst ms walking). Sections add up to us; '  >' parts are inside a section")
				local shown = 0
				for _, row in ipairs(rows) do
					if shown >= 40 or row.grew < 0.0005 then break end
					shown = shown + 1
					r:Log(("ANSWER %s: %.4f -> %.4f (%+.4f); %.1f -> %.1f a second; %.1f -> %.1f KB/s; worst %.2f"):format(
						row.name, row.a.ms, row.b.ms, row.grew, row.a.perSecond, row.b.perSecond, row.a.kb, row.b.kb,
						row.b.worst))
				end
				local sectionsGrew = 0
				for _, row in ipairs(rows) do if row.section then sectionsGrew = sectionsGrew + row.grew end end
				r:Log(("ANSWER sections in all grew %+.4f ms a frame"):format(sectionsGrew))
				-- (qcdb4, 2026-12-05: standing cost more than walking, and the growth
				-- list alone hid what made it. The biggest parts in either window, and
				-- the most garbage, logged too.)
				local function Biggest(title, key, cap, least)
					table.sort(rows, function(x, y) return math.max(x.a[key], x.b[key]) > math.max(y.a[key], y.b[key]) end)
					r:Log("ANSWER " .. title .. " (standing -> walking: ms a frame; KB a second; runs a second)")
					for i, row in ipairs(rows) do
						if i > cap or math.max(row.a[key], row.b[key]) < least then break end
						r:Log(("ANSWER big %s: %.4f -> %.4f ms; %.1f -> %.1f KB/s; %.1f -> %.1f a second"):format(row.name,
							row.a.ms, row.b.ms, row.a.kb, row.b.kb, row.a.perSecond, row.b.perSecond))
					end
				end
				Biggest("the biggest parts in either window", "ms", 20, 0.002)
				Biggest("the most garbage in either window", "kb", 12, 2)
				table.sort(rows, function(x, y) return x.grew > y.grew end)
				local countRows = {}
				local countNames = {}
				for name in pairs(still.counts) do countNames[name] = true end
				for name in pairs(walk.counts) do countNames[name] = true end
				for name in pairs(countNames) do
					local a, b = still.counts[name] or 0, walk.counts[name] or 0
					countRows[#countRows + 1] = { name = name, a = a, b = b }
				end
				table.sort(countRows, function(x, y) return (x.b - x.a) > (y.b - y.a) end)
				r:Log("ANSWER counts that grew (a second, standing -> walking)")
				for i, row in ipairs(countRows) do
					if i > 30 or row.b - row.a < 0.05 then break end
					r:Log(("ANSWER count %s: %.1f -> %.1f"):format(row.name, row.a, row.b))
				end
				local client, build = Client()
				local function Slim(window)
					local copy = {}
					for k, v in pairs(window) do if k ~= "parts" and k ~= "counts" then copy[k] = v end end
					return copy
				end
				local top = {}
				for i = 1, math.min(#rows, 40) do
					local row = rows[i]
					top[i] = { name = row.name, still = row.a.ms, walk = row.b.ms, grew = row.grew,
						stillRate = row.a.perSecond, walkRate = row.b.perSecond, walkKb = row.b.kb }
				end
				Save({ step = "walkreal", label = "walking for real against standing still", at = time(), client = client,
					build = build, still = Slim(still), walk = Slim(walk), top = top })
			end },
		-- The Profiler's on-screen readout (ProfilerPage.lua, Show on screen),
		-- in CineMode: shown, the game's figures (All addons = overall / app,
		-- as the AddOn list's Current CPU; Cinematic = addon / app), hidden
		-- again by its switch. Offline: Tools/offline/profilerreadout.lua.
		-- Settings answers kept (2026-12-28, Tools/perf/ledger.md): Vitals' look (ns.perfOld.vitalsLook), and the
		-- plates' ns.QuestMobsShowKept and ns.StyleOnKept (questKept, styleKept). Offline: keptanswers.lua (the
		-- answers), the three replays (every call into the game the same). No fight: the quick look holds the edges.
		{ key = "keptanswers", title = "settings answers kept: Vitals' edges and the plates' switches, old vs new",
			proven = "perf run q91f9, 2026-12-28: edges 0.283 -> 0.164 ms a frame, a switch 2.46 -> 0.35 us",
			seconds = 32, handsOff = true, say = "Hands off: stand still, the screen's edges close in for about 25 s.",
			run = function(r)
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if ns.SettingsWindowOpen() then return r:Skip("our settings window is open: nothing is kept then") end
				-- The plates' switches: right 30 times over 2 s (the plates' own passes ask in between), then timed.
				local wrong
				for _ = 1, 30 do
					for _, what in ipairs({ "plate", "name", "mark" }) do
						if (ns.QuestMobsShowKept(what) and true) ~= (ns.QuestMobsShow(what) and true) then wrong = "quest " .. what end
					end
					for _, switch in ipairs({ "plateLayout", "handlePlateStyle", "plateCastStyle" }) do
						if (ns.StyleOnKept(switch) and true) ~= (ns.StyleOn(switch) and true) then wrong = "style " .. switch end
					end
					r:Sleep(0.07)
				end
				r:Verdict(not wrong, "the kept switches are the live ones, 30 looks" .. (wrong and (" (" .. wrong .. ")") or ""))
				local function Timed(old, fn, key)
					ns.perfOld = old
					fn(key)
					local from = debugprofilestop()
					for _ = 1, 4000 do fn(key) end
					local us = (debugprofilestop() - from) / 4
					ns.perfOld = nil
					return us
				end
				for _, row in ipairs({ { "Quest Vision's switch", "questKept", ns.QuestMobsShowKept, "mark" },
					{ "Style's switch", "styleKept", ns.StyleOnKept, "plateLayout" } }) do
					local old = Timed({ [row[2]] = true }, row[3], row[4])
					r:Sleep(0.2)
					local new = Timed(nil, row[3], row[4])
					r:Verdict(new > 0 and new < old, ("%s: %.2f us a call the old way, %.2f kept"):format(row[1], old, new))
				end
				-- Vitals: its edges held at 10% health, 4 s recorded a window, old, new, new, old.
				r:Set("lowHealth", true)
				ns.RefreshLowHealth()
				ns.FlashVitals(40)
				r:Sleep(3)
				if not Within(r, 5, function() return ns.VitalsTestShare() end) then return r:Fail("the quick look did not start") end
				local function Window(old)
					ns.perfOld = old and { vitalsLook = true } or nil
					r:Sleep(0.5)
					local before = ns.lastProfile
					ns.StartProfile(10, true, false)
					r:Sleep(4)
					local summary = StopQuiet(before) or {}
					ns.perfOld = nil
					local ms = 0
					for _, part in ipairs(summary.sections or {}) do
						if part.name == "Vitals" then ms = part.ms or 0 end -- (its parts are in it)
					end
					r:Log(("Vitals %s: %.4f ms a frame, %.0f fps, up %s"):format(old and "old" or "new", ms, summary.fps or 0,
						tostring(ns.VitalsTestShare() ~= nil)))
					return ms, ns.VitalsTestShare() ~= nil
				end
				local a, up1 = Window(true)
				local b, up2 = Window(false)
				local c, up3 = Window(false)
				local d, up4 = Window(true)
				r:Shot("Vitals' edges, the new way")
				ns.StopVitalsFlash()
				local old, new = (a + d) / 2, (b + c) / 2
				r:Verdict(up1 and up2 and up3 and up4 and new > 0 and new < old,
					("Vitals' edges drawing: %.4f ms a frame the old way, %.4f kept (%.0f%% less)"):format(old, new,
						old > 0 and 100 * (1 - new / old) or 0))
			end },
		{ key = "readout", title = "the Profiler's CPU readout on screen, in CineMode", seconds = 12, handsOff = true,
			run = function(r)
				local metric = ns.ProfileGameMetric
				if not (metric and metric("app", "RecentAverageTime")) then
					return r:Skip("the game's profiler isn't on this client")
				end
				if not ns.ProfilerReadoutShow then return r:Fail("no ns.ProfilerReadoutShow (ProfilerPage.lua)") end
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("enabled", true)
				r:Set("fadeUI", true)
				r:Set("profilerPage", true)
				r:Set("profilerReadout", true)
				r:Set("profilerReadoutAt", false)
				ns.ProfilerReadoutShow()
				local readout = _G.CinematicCPUReadout
				r:Verdict(readout and readout:IsShown(), "shown at once when its switch goes on")
				local cine = Within(r, 8, function() return ns.lastCinematic end)
				r:Log(("in CineMode %s"):format(tostring(cine)))
				local function Figures()
					local text = readout and readout.text:GetText() or ""
					return tonumber(text:match("All addons |cffffd100([%d%.]+)%%")),
						tonumber(text:match("Cinematic |cffffd100([%d%.]+)%%")), text
				end
				-- (The game's figures read the moment the readout writes, in the
				-- same frame: run 1, q72a0, read them 1.2 s later just after
				-- CineMode came on, the figures climbing, and Cinematic 11.6%
				-- against 16.63% failed a right readout.)
				local gameAll, gameOurs, app
				local hooked = readout and readout.text
				if hooked then
					hooksecurefunc(hooked, "SetText", function()
						if not r.readoutWatch then return end
						app = metric("app", "RecentAverageTime") or 0
						gameAll = app > 0 and (metric("overall", "RecentAverageTime") or 0) * 100 / app or 0
						gameOurs = app > 0 and (metric("addon", "RecentAverageTime") or 0) * 100 / app or 0
					end)
				end
				r.readoutWatch = true
				Within(r, 4, function() return gameAll ~= nil and Figures() ~= nil end)
				r.readoutWatch = nil
				local all, ours, text = Figures()
				r:Log(("readout %q; the game as it wrote: all addons %s%%, Cinematic %s%%, frame %s ms"):format(text,
					tostring(gameAll), tostring(gameOurs), tostring(app)))
				r:Verdict(all ~= nil and ours ~= nil, "it shows both figures")
				-- (Shown to one decimal: within 0.06 of the game's.)
				r:Verdict(all and gameAll and math.abs(all - gameAll) <= 0.06,
					("All addons %s%% is the game's Current CPU (%s%%)"):format(tostring(all), tostring(gameAll)))
				r:Verdict(ours and gameOurs and math.abs(ours - gameOurs) <= 0.06,
					("Cinematic %s%% is its share of the frame (%s%%)"):format(tostring(ours), tostring(gameOurs)))
				local alpha = readout and readout:GetEffectiveAlpha() or 0
				r:Verdict(readout and readout:IsVisible() and alpha > 0.9,
					("seen on screen (visible %s, alpha %.2f, CineMode %s)"):format(tostring(readout and
					readout:IsVisible()), alpha, tostring(ns.lastCinematic)))
				r:Shot("the CPU readout, top middle")
				-- Its switch on the page: on the title's row (beside the page
				-- switch's knob), left of Clear all data, over nothing. (Run 2's
				-- build put it alone under the title: the user's shot, 2026-12-05.)
				pcall(ns.OpenOptions, "Profiler")
				-- (r:Set writes the setting, not the page's boxes: run 3's shot,
				-- q0366, showed Show on screen unticked with the readout up.)
				if ns.RefreshOptions then ns.RefreshOptions() end
				r:Sleep(1)
				local found = {}
				local function Walk(frame)
					for _, child in ipairs({ frame:GetChildren() }) do
						-- (The page switch shows as the header's knob toggle; its box
						-- hides: Options.lua RegisterPageSwitch.)
						if child.knob and child.key == "profilerPage" and child:IsVisible() then
							found.profilerPage = child
						elseif child.settingKey == "profilerReadout" then
							if child:IsVisible() then found.profilerReadout = child end
						elseif child.GetText and child:IsVisible() and child:GetText() == ns.L["Clear all data"] then
							found.clear = child
						end
						Walk(child)
					end
				end
				if SettingsPanel then Walk(SettingsPanel) end
				local box, page, clear = found.profilerReadout, found.profilerPage, found.clear
				r:Log(("on the page: Show on screen %s, page switch %s, Clear all data %s"):format(tostring(box ~= nil),
					tostring(page ~= nil), tostring(clear ~= nil)))
				if box and page and clear then
					local _, boxY = box:GetCenter()
					local _, pageY = page:GetCenter()
					local _, clearY = clear:GetCenter()
					local label = box.Text or box.text
					local labelRight = label and label:GetRight() or box:GetRight()
					r:Verdict(math.abs(boxY - pageY) <= 8 and math.abs(boxY - clearY) <= 8,
						("Show on screen on the title's row (y %.0f, page switch %.0f, Clear all data %.0f)"):format(boxY,
						pageY, clearY))
					r:Verdict(labelRight <= clear:GetLeft() and box:GetLeft() > page:GetRight(),
						("between the switch and Clear all data (its label ends %.0f, Clear starts %.0f)"):format(
						labelRight, clear:GetLeft()))
					r:Verdict(box:GetChecked() and true or false, "Show on screen ticked, as the setting is (on)")
					local hits = r:Overlaps(box, SettingsPanel, { label })
					r:Verdict(#hits == 0, "Show on screen overlaps nothing" .. (#hits > 0 and (": " ..
						table.concat(hits, "; ")) or ""))
				else
					r:Verdict(false, "Show on screen, the page switch and Clear all data found on the Profiler page")
				end
				r:Shot("the Profiler page's top row", { behind = SettingsPanel })
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("profilerReadout", false)
				ns.ProfilerReadoutShow()
				r:Verdict(not readout:IsShown(), "hidden at once when its switch goes off")
			end },
		-- The 2026-12-06 city fixes (Tools/perf/ledger.md row 57; the user's
		-- recording 08:52: readout 1.3% standing, 3-5% moving, jumping and
		-- turning in a city). The test turns the camera itself in short bursts
		-- among a crowd of plates (the kit's crowd setup), new code against
		-- the old ways (ns.perfOld, CITY_FIXES) window by window, alternated
		-- so drift shows; then the same with pretend steps (ns.playerMoving
		-- flipped every 0.3 s: the moving fact's stamp). Counts what each fix
		-- cuts: the near fade's whole plate list read, the main tick woken by
		-- a plate, the name settings re-decided, the facts stamp moved. Then
		-- the Profiler's marks: a turning second marked turning, and your one
		-- action (a step and a jump) marked moving and jumping.
		{ key = "city1206", title = "the 12-06 city fixes: turning among plates old vs new, and the Profiler's moving marks "
			.. "(in a city; at the end you walk a step and jump once)",
			seconds = 45, say = "The test sets every kind of nameplate on (yours back after) and turns the camera by itself "
				.. "in short bursts, about 25 s. Hands off till it asks you to walk a step and jump once.",
			run = function(r)
				if InCombatLockdown() then return r:Skip("in a fight: out of one first") end
				if ns.IsProfiling and ns.IsProfiling() then return r:Skip("a CPU recording is running: stop it first") end
				if not ns.lastCinematic then return r:Skip("CineMode not on") end
				if not (ns.plates and ns.plates.NearSync and ns.plates.WakeFor and ns.ProfilerDoing and ns.cvarsSeen) then
					return r:Fail("the 12-06 code isn't loaded (ns.plates.NearSync / WakeFor, ns.ProfilerDoing, ns.cvarsSeen)")
				end
				r:Set("profilerPage", true) -- (the per-second sampler, and its doing marks)
				local held = r:PlateSetup("crowd")
				if not held then return r:Skip("the crowd plate setup didn't take (logged above)") end
				turn.setup = "crowd"
				local SPEED, SETTLE, MEASURE = 0.75, 0.8, 2.5
				-- (Round 2, 2026-12-06 later: the tick's fades stepped alone, Duel Vision's and the elite words'
				-- plate wakes, one plate list for the quest icon looks, a new plate's reads, the fight read
				-- once a tick. The old ways' windows take both rounds.)
				local CITY_FIXES = { nearEvents = true, plateTickWake = true, hoverMoved = true, movingFact = true,
					cvarsSlow = true, fadeStep = true, duelWake = true, eliteWake = true, questLooksApart = true,
					plateReads = true, fightOnce = true }
				local used = ns.factsUsed or {}
				local movingRule = used.moving or used.rpwalk or used.autorun or false
				r:Log(("place %s (%s), plates up %d, fps %.0f, a rule names moving/auto-run/RP walk %s, slow checks %s"):format(
					tostring(ns.GetPlaceType and ns.GetPlaceType()), GetSubZoneText() or "?",
					C_NamePlate and #C_NamePlate.GetNamePlates() or 0, GetFramerate(), tostring(movingRule),
					tostring(ns.SlowChecks and ns.SlowChecks())))
				-- The counters, wrapped for a window (put back by putBack if cut short).
				local function Count()
					local c = { list = 0, tickPlate = 0, decides = 0, facts = 0, gen0 = ns.factsGen or 0, at = GetTime(),
						near = ns.plates.NearSync, note = ns.NoteLoopWake, cvars = ns.UpdateCVars, ruleFacts = ns.RuleFacts,
						plateWakes = 0, bodies = 0, steps = 0, wakeNow = ns.plates.WakeForNow, tint = ns.UpdateTint,
						fading = ns.UpdateFadingFrames, passes = 0, farStep = ns.plates.FarStepChanged, why = {} }
					-- (Round 2's counts: the plates pass's whole runs (FarStepChanged, asked once in each, as
					-- Tools/offline/simturnchurn.lua counts them), plates passes woken by a plate
					-- (ns.plates.WakeForNow's yes) with what said yes, the tick's whole body (its tint step,
					-- once a run) and the frames' fade steps. The wakes alone don't judge: in the old ways each
					-- wake ran the pass at once, which put the duel scan and elite words off for the next
					-- plates, so fewer plates found them due (run qe640: 3.33 new vs 0.80 old woken, fewer
					-- whole passes not known then).)
					ns.plates.FarStepChanged = function(...)
						c.passes = c.passes + 1
						return c.farStep(...)
					end
					local function Why(name)
						if type(name) == "string" and name:find("^plates woken by: ") then
							local key = name:sub(18)
							c.why[key] = (c.why[key] or 0) + 1
						end
					end
					ns.plates.WakeForNow = function(event, unit)
						local plateEvent = event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED"
						local profiling, count = ns.profiling, ns.ProfileCount
						if plateEvent and not profiling then ns.profiling, ns.ProfileCount = true, Why end
						local yes = c.wakeNow(event, unit)
						if plateEvent and not profiling then ns.profiling, ns.ProfileCount = profiling, count end
						if yes and plateEvent then
							c.plateWakes = c.plateWakes + 1
						end
						return yes
					end
					ns.UpdateTint = function(...) c.bodies = c.bodies + 1 return c.tint(...) end
					ns.UpdateFadingFrames = function(...) c.steps = c.steps + 1 return c.fading(...) end
					turn.city = c
					-- (How often the rule facts were worked out: run 1 (q042f) saw the
					-- stamp still both ways, so a window with none can't judge the moving fact.)
					ns.RuleFacts = function(...) c.facts = c.facts + 1 return c.ruleFacts(...) end
					ns.plates.NearSync = function(...) c.list = c.list + 1 return c.near(...) end
					ns.NoteLoopWake = function(label, why)
						if label == "Update tick" and (why == "NAME_PLATE_UNIT_ADDED" or why == "NAME_PLATE_UNIT_REMOVED") then
							c.tickPlate = c.tickPlate + 1
						end
						return c.note(label, why)
					end
					ns.UpdateCVars = function(...)
						local was = ns.cvarsSeen.at
						c.cvars(...)
						if ns.cvarsSeen.at ~= was then c.decides = c.decides + 1 end
					end
					return c
				end
				local function Uncount(c)
					ns.plates.NearSync, ns.NoteLoopWake, ns.UpdateCVars, ns.RuleFacts = c.near, c.note, c.cvars, c.ruleFacts
					ns.plates.WakeForNow, ns.UpdateTint, ns.UpdateFadingFrames = c.wakeNow, c.tint, c.fading
					ns.plates.FarStepChanged = c.farStep
					turn.city = nil
					local seconds = math.max(0.1, GetTime() - c.at)
					c.plateWakes, c.bodies, c.steps = c.plateWakes / seconds, c.bodies / seconds, c.steps / seconds
					c.passes = c.passes / seconds
					local why = {}
					for key, n in pairs(c.why) do why[#why + 1] = ("%s %.2f"):format(key, n / seconds) end
					table.sort(why)
					c.whyText = #why > 0 and table.concat(why, ", ") or "none"
					c.list, c.tickPlate, c.decides = c.list / seconds, c.tickPlate / seconds, c.decides / seconds
					c.gen = ((ns.factsGen or 0) - c.gen0) / seconds
					c.facts = c.facts / seconds
				end
				local way = "left"
				local results = {}
				local function Window(label, old, opts)
					opts = opts or {}
					if InCombatLockdown() then return nil end
					ns.perfOld = old
					held = r:PlateLine("before " .. label) and held
					if not opts.still then
						TurnCamera(way, SPEED)
						way = way == "left" and "right" or "left"
					end
					r:Sleep(SETTLE)
					local c = Count()
					TurnStart()
					local stop = GetTime() + MEASURE
					local stepped = false
					while GetTime() < stop do
						if opts.steps then
							stepped = not stepped
							ns.playerMoving = stepped
							if ns.WakeTick then ns.WakeTick(stepped and "PLAYER_STARTED_MOVING" or "PLAYER_STOPPED_MOVING") end
							r:Sleep(0.3)
						else
							r:Sleep(MEASURE)
						end
					end
					local f = TurnStop(r, label)
					Uncount(c)
					if opts.steps then ns.playerMoving = false end
					local _, doing = ns.ProfilerDoing(1)
					TurnCamera(nil)
					ns.perfOld = nil
					held = r:PlateLine("after " .. label) and held
					r:Log(("%s: the near fade's whole plate list read %.2f a second; the main tick woken by a plate %.2f a "
						.. "second; the name settings re-decided %.2f a second; the facts stamp moved %.2f a second (the facts worked out %.2f "
						.. "a second); the Profiler's newest second marked %s; the plates pass woken by a plate %.2f a second; the "
						.. "tick's whole body %.1f a second, the frames' fade steps %.1f; the plates pass's whole runs %.2f "
						.. "a second; what said wake (a second): %s"):format(label, c.list, c.tickPlate,
						c.decides, c.gen, c.facts, tostring(doing), c.plateWakes, c.bodies, c.steps, c.passes, c.whyText))
					if f then
						f.list, f.tickPlate, f.decides, f.gen, f.facts, f.doing = c.list, c.tickPlate, c.decides, c.gen,
							c.facts, doing
						f.plateWakes, f.bodies, f.steps, f.passes = c.plateWakes, c.bodies, c.steps, c.passes
						results[#results + 1] = f
					end
					r:Sleep(0.6) -- (the turn's ease out)
					return f
				end
				local still = Window("a still (control)", nil, { still = true })
				local new1 = Window("b turning, new", nil)
				local old1 = Window("c turning, old ways", CITY_FIXES)
				local new2 = Window("d turning, new (again)", nil)
				local old2 = Window("e turning, old ways (again)", CITY_FIXES)
				local newSteps = Window("f turning with pretend steps, new", nil, { steps = true })
				local oldSteps = Window("g turning with pretend steps, old ways", CITY_FIXES, { steps = true })
				TurnCamera(nil)
				if not (still and new1 and old1 and new2 and old2 and newSteps and oldSteps) then
					r:PlateSetupEnd()
					turn.setup = nil
					return r:Skip("a fight cut the windows short")
				end
				local function Two(a, b, key) return (a[key] + b[key]) / 2 end
				local newOurs, oldOurs = Two(new1, new2, "ours"), Two(old1, old2, "ours")
				r:Log(("ANSWER turning among plates: us %.3f ms a frame new vs %.3f old ways (%+.3f; still %.3f); frame p95 "
					.. "%.1f / %.1f new vs %.1f / %.1f old; our worst %.2f / %.2f new vs %.2f / %.2f old; garbage (every "
					.. "addon) %.0f / %.0f KB a second new vs %.0f / %.0f old; plates come or gone %.1f a second"):format(
					newOurs, oldOurs, newOurs - oldOurs, still.ours, new1.p95, new2.p95, old1.p95, old2.p95, new1.oursWorst,
					new2.oursWorst, old1.oursWorst, old2.oursWorst, new1.kbs, new2.kbs, old1.kbs, old2.kbs,
					Two(new1, new2, "plates")))
				r:Log(("ANSWER with pretend steps: us %.3f new vs %.3f old ways; facts stamp moved %.2f vs %.2f a second; "
					.. "our worst %.2f vs %.2f"):format(newSteps.ours, oldSteps.ours, newSteps.gen, oldSteps.gen,
					newSteps.oursWorst, oldSteps.oursWorst))
				-- (Plates must have come and gone, or nothing here was asked.)
				local churn = Two(new1, new2, "plates") + Two(old1, old2, "plates")
				if churn < 2 then
					r:Log("too few plates came and went while turning (under 1 a second): the counts can't judge the fixes")
					r:Verdict(false, ("plates came and went while turning (%.1f a second; a busier street?)"):format(churn / 2))
				else
					r:Verdict(Two(new1, new2, "list") < 1 and Two(old1, old2, "list") > Two(new1, new2, "list") * 3,
						("near fade: the whole plate list read %.2f a second new vs %.2f old ways"):format(
						Two(new1, new2, "list"), Two(old1, old2, "list")))
					r:Verdict(Two(new1, new2, "tickPlate") < Two(old1, old2, "tickPlate"),
						("main tick: woken by a plate %.2f a second new vs %.2f old ways"):format(
						Two(new1, new2, "tickPlate"), Two(old1, old2, "tickPlate")))
				end
				if churn >= 2 then
					-- (Judged on the pass's whole runs, what costs; the wakes are logged per window.)
					r:Verdict(Two(new1, new2, "passes") < Two(old1, old2, "passes"),
						("plates pass: whole runs %.2f a second new vs %.2f old ways (woken by a plate %.2f vs %.2f: "
						.. "Duel Vision, elite words)"):format(Two(new1, new2, "passes"), Two(old1, old2, "passes"),
						Two(new1, new2, "plateWakes"), Two(old1, old2, "plateWakes")))
				end
				r:Log(("tick: its whole body %.1f / %.1f a second new vs %.1f / %.1f old ways; the frames' fade steps %.1f / "
					.. "%.1f new vs %.1f / %.1f old (a fade-only stretch steps without the body)"):format(new1.bodies,
					new2.bodies, old1.bodies, old2.bodies, new1.steps, new2.steps, old1.steps, old2.steps))
				r:Verdict(Two(new1, new2, "decides") <= Two(old1, old2, "decides"),
					("name settings: re-decided %.2f a second new vs %.2f old ways"):format(Two(new1, new2, "decides"),
					Two(old1, old2, "decides")))
				if movingRule then
					r:Skip("a rule of yours names moving, auto-run or RP walk: the moving fact is read either way")
				elseif oldSteps.facts < 1 or oldSteps.gen <= 0 then
					-- (Nothing here worked the facts out while stepping, or the old way
					-- moved no stamp: the window can't judge it. Proven offline:
					-- Tools/offline/movingfact.lua.)
					r:Log(("moving fact not judged: the facts worked out %.2f a second, the stamp moved %.2f, the old "
						.. "way (offline: movingfact.lua proves it)"):format(oldSteps.facts, oldSteps.gen))
				else
					-- (The old way moved it 0.77 a second in run qe640, the new 0: "old > new + 1" asked more
					-- than a 2.5 s window holds.)
					r:Verdict(newSteps.gen < 0.3 and oldSteps.gen >= 0.3,
						("moving fact: the facts stamp moved %.2f a second with steps new vs %.2f old ways"):format(
						newSteps.gen, oldSteps.gen))
				end
				r:Verdict(new1.doing and new1.doing % 4 >= 2,
					("the Profiler marked a turning second turning (newest mark %s)"):format(tostring(new1.doing)))
				r:Verdict(still.doing ~= nil and still.doing % 4 < 2,
					("the Profiler marked a still second not turning (mark %s)"):format(tostring(still.doing)))
				r:PlateSetupEnd()
				turn.setup = nil
				-- Your one action: a step and a jump, as the Profiler marks them.
				turn.jumpedAt, turn.movedAt = nil, nil
				if not turn.jumpWatch then -- (once a session: a hook can't be taken off; a flag write each jump)
					turn.jumpWatch = CreateFrame("Frame")
					turn.jumpWatch:SetScript("OnEvent", function() turn.movedAt = GetTime() end)
					hooksecurefunc("JumpOrAscendStart", function() turn.jumpedAt = GetTime() end)
				end
				turn.jumpWatch:RegisterEvent("PLAYER_STARTED_MOVING")
				local since = GetTime()
				r:WaitFor("Your turn: walk a step and jump once.", { check = function()
					return turn.jumpedAt and turn.jumpedAt >= since and turn.movedAt and turn.movedAt >= since
				end })
				turn.jumpWatch:UnregisterEvent("PLAYER_STARTED_MOVING")
				r:Sleep(2.2) -- (the sampler's next second, and one more)
				local marks = {}
				local jumped, moved = false, false
				for i = 1, 4 do
					local _, doing = ns.ProfilerDoing(i)
					marks[i] = tostring(doing)
					if doing and doing >= 4 then jumped = true end
					if doing and doing % 2 == 1 then moved = true end
				end
				r:Log("the Profiler's last 4 seconds' marks (newest first; moved 1, turned 2, jumped 4): " .. table.concat(marks, ", "))
				r:Verdict(jumped, "your jump marked jumping in the Profiler's seconds")
				r:Verdict(moved, "your step marked moving in the Profiler's seconds")
				local client, build = Client()
				local function Slim(list)
					local out = {}
					for i, f in ipairs(list) do
						out[i] = { label = f.label, ours = f.ours, p95 = f.p95, oursWorst = f.oursWorst, kbs = f.kbs,
							plates = f.plates, list = f.list, tickPlate = f.tickPlate, decides = f.decides, gen = f.gen,
							facts = f.facts, plateWakes = f.plateWakes, bodies = f.bodies, steps = f.steps, passes = f.passes,
							doing = f.doing, fps = f.fps }
					end
					return out
				end
				Save({ step = "city1206", label = "the 12-06 city fixes, turning among plates", at = time(), client = client,
					build = build, windows = Slim(results), plates = C_NamePlate and #C_NamePlate.GetNamePlates() or 0,
					zone = GetSubZoneText(), movingRule = movingRule })
				r:Verdict(held, "plate setup crowd held the whole run (logged before and after each window)")
			end },
	},
	putBack = function()
		if turn.city then -- (city1206 cut short mid-window: its counters off)
			local c = turn.city
			ns.plates.NearSync, ns.NoteLoopWake, ns.UpdateCVars, ns.RuleFacts = c.near, c.note, c.cvars, c.ruleFacts
			ns.plates.WakeForNow, ns.UpdateTint, ns.UpdateFadingFrames = c.wakeNow, c.tint, c.fading
			ns.plates.FarStepChanged = c.farStep
			turn.city = nil
			ns.playerMoving = false
		end
		if turn.jumpWatch then turn.jumpWatch:UnregisterEvent("PLAYER_STARTED_MOVING") end
		ns.perfOld = nil
		ns.plateCastProbe = nil -- (the fightcost step cut short)
		if ns.perfToTDriver then ns.perfToTDriver:SetScript("OnUpdate", nil) end -- (idlekeepers cut short)
		if ns.perfHoverStubs then ns.perfHoverStubs() end -- (the hoverprobe step cut short: the real cursor back)
		if ns.perfSplitUndo then ns.perfSplitUndo() ns.perfSplitUndo = nil end -- (untimedsplit cut short)
		if ns.perfSettingsUndo then ns.perfSettingsUndo() ns.perfSettingsUndo = nil end -- (settingsopen cut short)
		if ns.perfProfilerPageUndo then ns.perfProfilerPageUndo() ns.perfProfilerPageUndo = nil end -- (profilerpage cut short)
		-- (The otherloops step cut short: its reader stopped, the audit off, the walk's stub gone.)
		if ns.perfLoopsReader then
			ns.perfLoopsReader:SetScript("OnUpdate", nil)
			ns.perfLoopsReader, ns.loopAudit = nil, nil
		end
		if ns.perfCameraTesting then ns.cameraTesting, ns.perfCameraTesting = false, nil end -- (orbitguard cut short)
		if ns.perfAutoRunning then ns.IsAutoRunning, ns.perfAutoRunning = ns.perfAutoRunning, nil end
		if ns.perfWalkWatch then -- (walkreal cut short: its watch stopped)
			ns.perfWalkWatch:SetScript("OnUpdate", nil)
			ns.perfWalkWatch = nil
		end
		if ns.perfPaceOrig then ns.Pace, ns.perfPaceOrig = ns.perfPaceOrig, nil end -- (guardsplit cut short)
		if ns.settleCheckSnoozed and ns.Unsnooze then -- (the settlecheck step cut short with CineMode off)
			ns.settleCheckSnoozed = nil
			ns.Unsnooze()
		end
		-- (The inert step's Style settings are back by now (the kit puts settings back first): drawn so.)
		if ns.BumpSettings then ns.BumpSettings() end
		if ns.RefreshAllStyles then pcall(ns.RefreshAllStyles) end
		-- (Step 18 cut short while it had us paused: running again.)
		if turn.paused and ns.IsSuspended and ns.IsSuspended() then
			turn.paused = nil
			ns.suspendQuiet = true
			ns.Resume()
			ns.suspendQuiet = nil
		end
		turn.meter:Hide()
		turn.m = nil
		if turn.turning then
			TurnCamera(nil)
			return "turning stopped"
		end
		pcall(MoveViewLeftStop)
		pcall(MoveViewRightStop)
		return "nothing to put back"
	end,
})

-- /cine debug eventdirector (gamepad UI off) and eventdirectorpad (on), 2026-12-09: the camera director
-- with no step for nothing (Camera/Director.lua: no timer steps standing still, walking, in a fight or
-- beside the orbit; the gamepad's stick rouses it). Each window first the old way (every ns.perfOld flag
-- of the change: a step a second, awake every frame with a gamepad on), then as it is now, a CPU
-- recording each. Steps:
--   still  hands off, 2 x 6 s standing still: the guard's runs, timer steps and decisions a second; from
--          the recording "director: camera changed on a tick" and the guard's ms a frame. PASS: no camera
--          changed on a tick in either window, and fewer guard runs a second now.
--   walk   ONE action: walk with a movement key (or the left stick) about 7 s, then stop. 3 s the old way,
--          3 s now, the same measures. PASS as above.
--   questtalk (2026-12-10) ONE action: talk to a quest giver with a quest for you and leave its window open,
--          hands off, about 8 s. PASS: the Quest row's script starts while the window's still up, with no
--          quest window event in the last 0.5 s before it (the director's own slow step, not a window,
--          started it). Before the fix ns.QuestCamBusy was defined twice in QuestCam.lua and the director
--          rested through the wait: the script started only at the next window, or never (Sapo-Druid,
--          22:05:56: 9 s open, nothing).
do
	local questWindows -- (questtalk's watch of the quest giver's window events: made once)
	local OLD = { directorRestPoll = true, directorWalkTimer = true, directorFightTimer = true,
		directorOrbitBackup = true, directorPadAwake = true }
	local TICK_COUNT = "director: camera changed on a tick"
	-- One window: the director's own counts, and a CPU recording's.
	local function Window(r, label, old, seconds)
		ns.perfOld = old
		if ns.DirectorRouse then ns.DirectorRouse("test: flags") end -- (resting with no timer: the flags taken now)
		r:Sleep(0.5)
		local stats = ns.directorStats
		local rest = stats.rest
		local b = { runs = rest.runs, timer = rest.timerSteps, decides = stats.decides, ticks = stats.tickChanges,
			timerless = rest.timerless or 0 }
		local before = ns.lastProfile
		ns.StartProfile(seconds + 5, true, false)
		r:Sleep(seconds)
		local profile = StopQuiet(before) or {}
		ns.perfOld = nil
		if ns.DirectorRouse then ns.DirectorRouse("test: flags") end
		local m = { runs = (rest.runs - b.runs) / seconds, timer = (rest.timerSteps - b.timer) / seconds,
			decides = (stats.decides - b.decides) / seconds, ticks = stats.tickChanges - b.ticks,
			timerless = (rest.timerless or 0) - b.timerless, tickCounted = 0, guardMs = 0, guardRuns = 0 }
		local fps = profile.fps or 0
		for name, perFrame in pairs(profile.counts or {}) do
			if name:find(TICK_COUNT, 1, true) then m.tickCounted = m.tickCounted + perFrame * fps * seconds end
		end
		for _, row in ipairs(profile.sections or {}) do
			if row.name == "Camera director guard" then m.guardMs, m.guardRuns = row.ms or 0, (row.calls or 0) * fps end
		end
		r:Log(("%s, %d s: the guard %.2f runs a second (recorded %.2f, %.4f ms a frame), timer steps %.2f a second, "
			.. "decisions %.2f a second, rests with no timer %d; camera changed on a tick: %d (recorded %.0f)"):format(label,
			seconds, m.runs, m.guardRuns, m.guardMs, m.timer, m.decides, m.timerless, m.ticks, m.tickCounted))
		return m
	end
	local function Verdicts(r, what, old, new)
		r:Verdict(old.ticks == 0 and new.ticks == 0 and new.tickCounted == 0,
			("%s: no camera changed on a tick (old way %d, now %d, recorded %.0f)"):format(what, old.ticks, new.ticks,
			new.tickCounted))
		r:Verdict(new.runs < old.runs, ("%s: the guard runs less often now: %.2f a second (old way %.2f)"):format(what,
			new.runs, old.runs))
		r:Log(("ANSWER %s: the guard %.4f -> %.4f ms a frame, %.2f -> %.2f runs a second, decisions %.2f -> %.2f a "
			.. "second"):format(what, old.guardMs, new.guardMs, old.runs, new.runs, old.decides, new.decides))
	end
	local function Ready(r)
		if not Within(r, 20, function() return not InCombatLockdown() end) then return "in a fight: out of one first" end
		if ns.IsProfiling and ns.IsProfiling() then return "a CPU recording is running: stop it first" end
		if not (ns.directorStats and ns.directorStats.rest and ns.DirectorLive and ns.DirectorRouse) then
			return "the director's rest counts aren't here (Cameras left out, or an older copy)"
		end
		if not ns.DirectorLive() then return "the director is asleep: no camera picked (Enable Cameras)" end
	end
	local function Steps(pad)
		return {
			{ key = "still", title = "standing still: the old way, then now", seconds = 16, handsOff = true,
				say = "Stand still out of a fight, hands off the mouse, keys" .. (pad and " and sticks" or "") .. "; about 15 s.",
				run = function(r)
					local why = Ready(r)
					if why then return r:Skip(why) end
					r:Log(("director live %s; gamepad in use %s; idleOrbitDelay %s; CineMode %s"):format(
						tostring(ns.DirectorLive()), tostring(ns.PadCameraLive and ns.PadCameraLive()),
						tostring(ns.db.idleOrbitDelay), tostring(ns.lastCinematic)))
					r:Prompt("Hands off: standing still about 15 s.", nil, 16, nil, true)
					r:Sleep(1)
					-- (The 16 looks the orbit runs every frame while one of our cameras moves the view, left as they
					-- are: their cost. A change the timing's first look took is decided right after: woken.)
					local look = ns.DirectorLooksCost and ns.DirectorLooksCost(2000)
					ns.WakeDirector("test: looks timed")
					if look then
						r:Log(("ANSWER the director's 16 looks: %.5f ms a call, %.4f ms a frame at %.0f fps with the orbit awake"):format(
							look, look, GetFramerate()))
					end
					local old = Window(r, "standing still, the old way", OLD, 6)
					local new = Window(r, "standing still, now", nil, 6)
					Verdicts(r, "standing still", old, new)
				end },
			{ key = "walk", title = "walking: the old way, then now",
				say = "Walk forward with " .. (pad and "the left stick" or "your movement key") .. " about 7 s, then stop.",
				run = function(r)
					local why = Ready(r)
					if why then return r:Skip(why) end
					r:WaitFor("Walk forward with " .. (pad and "the left stick" or "your movement key")
						.. " for about 7 seconds, then stop.", { check = function() return ns.playerMoving end })
					local old = Window(r, "walking, the old way", OLD, 3)
					local new = Window(r, "walking, now", nil, 3)
					local still = ns.playerMoving
					r:Log("still walking at the end of both windows: " .. tostring(still))
					if not still then
						r:Log("you stopped before the windows were over: their figures cover some standing too")
					end
					Verdicts(r, "walking", old, new)
					r:WaitFor(nil, { handsOff = true, check = function() return not ns.playerMoving end })
				end },
			{ key = "questtalk", title = "a quest giver's window left open: its script starts on its own",
				say = "Talk to a quest giver with a quest for you (to take or hand in); leave its window open, hands off, about 8 s.",
				run = function(r)
					local why = Ready(r)
					if why then return r:Skip(why) end
					local camera = ns.TriggerSetting and ns.TriggerSetting("Quest", "camera")
					r:Log(("Quest row camera %s, questCamDelay %s, questCamGossipDelay %s, Calm Timer over %s"):format(
						tostring(camera), tostring(ns.db.questCamDelay), tostring(ns.db.questCamGossipDelay),
						tostring(ns.CombatWaitOver and ns.CombatWaitOver("quest", GetTime()))))
					if not (ns.IsScriptCamera and ns.IsScriptCamera(camera)) then
						return r:Skip("the Quest row doesn't play a script here (" .. tostring(camera) .. ")")
					end
					-- (Every quest giver window event, timed: a start right after one was a window's wake.)
					questWindows = questWindows or CreateFrame("Frame")
					local seen = { n = 0, at = -math.huge }
					for _, event in ipairs({ "GOSSIP_SHOW", "GOSSIP_CLOSED", "QUEST_GREETING", "QUEST_DETAIL",
						"QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED" }) do
						questWindows:RegisterEvent(event)
					end
					questWindows:SetScript("OnEvent", function(_, event)
						seen.n, seen.at, seen.last = seen.n + 1, GetTime(), event
					end)
					local function WindowUp()
						local gossip, quest = _G.GossipFrame, _G.QuestFrame
						return (gossip and gossip:IsShown()) or (quest and quest:IsShown()) or false
					end
					r:WaitFor("Talk to a quest giver with a quest for you (to take or hand in). Leave its window open, "
						.. "hands off, about 8 seconds.", { check = function()
							return ns.QuestTalkBusy ~= nil and ns.QuestTalkBusy() and WindowUp()
						end })
					local openAt = GetTime()
					r:Prompt("Hands off: leave the window open about 8 s.", nil, 8, nil, true)
					local startedAt, windowAtStart, whyAtStart, lastEventGap, upAtStart
					while GetTime() - openAt < 8 and not startedAt do
						r:Sleep(0.05)
						if ns.CameraScriptRunning("Quest") then
							startedAt, upAtStart = GetTime(), WindowUp()
							windowAtStart, lastEventGap = seen.last, GetTime() - seen.at
							whyAtStart = ns.directorStats and ns.directorStats.lastWhy
						end
					end
					questWindows:UnregisterAllEvents()
					r:Log(("window events %d (last %s); script started %s after the window opened; window up then %s; "
						.. "last window event %s before; the director's decision for %s"):format(seen.n,
						tostring(windowAtStart or seen.last), startedAt and ("%.2f s"):format(startedAt - openAt) or "never",
						tostring(upAtStart), lastEventGap and ("%.2f s"):format(lastEventGap) or "-", tostring(whyAtStart)))
					r:Verdict(startedAt ~= nil and upAtStart == true,
						"the Quest script started with the quest giver's window still open")
					r:Verdict(startedAt ~= nil and lastEventGap ~= nil and lastEventGap >= 0.5,
						"no window event in the 0.5 s before it: the director's own step started it")
					r:WaitFor("Done: close the window (or take the quest).", { check = function() return not WindowUp() end })
				end },
		}
	end
	local function PutBack()
		ns.perfOld = nil
		if ns.IsProfiling and ns.IsProfiling() then StopQuiet(ns.lastProfile) end
		if ns.DirectorRouse then ns.DirectorRouse("test over") end
		return "the director's old-way flags cleared"
	end
	local function Context()
		local client, build = Client()
		return ("client %s %s, CineMode %s, gamepad in use %s, fps %.0f"):format(client, tostring(build),
			tostring(ns.lastCinematic), tostring(ns.PadCameraLive and ns.PadCameraLive()), GetFramerate())
	end
	local ABOUT = "the camera director standing still and walking, its old timer steps against now, recorded"
	-- (Each written out: the test queue and Tools/kit-names.py read the names from the file.)
	ns.TestKit.Define({
		name = "eventdirector",
		key = "eventDirectorTest",
		title = "Camera director, no step for nothing",
		about = ABOUT,
		gamepad = false,
		cineMode = true,
		settings = { "enabled" },
		context = Context,
		steps = Steps(false),
		putBack = PutBack,
	})
	ns.TestKit.Define({
		name = "eventdirectorpad",
		key = "eventDirectorPadTest",
		title = "Camera director, no step for nothing (gamepad)",
		about = ABOUT,
		gamepad = true,
		cineMode = true,
		settings = { "enabled" },
		context = Context,
		steps = Steps(true),
		putBack = PutBack,
	})
end
