-- /cine debug perf (Dev/PerfTest.lua) on the stand-in (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/perftest.lua < /dev/null
-- The kit's mechanics, both clients, with pretend time: every step runs (the
-- frames pass and the quest walk stood in for: the real pass doesn't return
-- on the stand-in), each result is saved (CinematicDB.perfResults and
-- perfHistory) with its parts read back from the profiler, the Profiler
-- page's last recording (ns.lastProfile) is left as it was, the test's own
-- profiles write nothing to the log, and the quest walk's live step answers
-- from the probe's counts. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

-- Verdicts only the game can answer, by step and words: what they read isn't on the stand-in (the game's own
-- frame figure, its settings window, a recording, the run camera, rows timed over real frames), or they compare
-- two costs the stand-in's empty calls make alike. Any other FAIL verdict fails the check, and any Lua error.
-- (Steps added since the last green run: the plain run starts them all, 2026-12-12.)
local GAME_ONLY = {
	{ "flashpin", "new [%d.]+ ms against old" }, { "hover1204", "costs no more" }, { "hover1204", "costs less" },
	{ "restpace", "frames watched" }, { "otherloops", "fixed loops cost less" }, { "fightcost", "in a fight, the" },
	{ "guardsplit", "the guard less ns%.Pace" }, { "camwrites", "didn't play the run camera" },
	{ "untimed", "the new labels name rows" }, { "untimed", "a section of its own" },
	{ "untimedsplit", "the test box stayed up" }, { "untimedsplit", "read the game's figure" },
	{ "untimedsplit", "the burst's row and the sections" }, { "settingsopen", "opened at a page of ours" },
	{ "settingsopen", "read the game's figure" }, { "settingsopen", "split frames by the window" },
	{ "settingsopen", "its open side's not timed" }, { "profilerpage", "the Profiler page opened" },
	{ "play", "the recording didn't start" }, { "pullframe", "the recording didn't start" },
	-- (The stand-in's parts have no alpha to fade, and its calls cost alike: fadestep, B77.)
	{ "fadestep", "the parts were taken and faded" }, { "fadestep", "a fade step at least" },
	-- (Its old and new cost alike on the stand-in: targetparts, cdmlayouts, 2026-12-17 /perf.)
	{ "targetparts", "an apply at least" }, { "cdmlayouts", "bar hooks at least" },
	-- (The stand-in's frames take no clicks, so the walk finds none to turn off: clickswalk, 7d5d761e.)
	{ "clickswalk", "the walk turned" },
	-- (The stand-in draws no frames, so its recording has no Vitals row: keptanswers, 2026-12-28.)
	{ "keptanswers", "edges drawing: 0%.0000 ms" },
	-- (Its passes and calls stood in for cost and count alike: fightsavings, 2026-12-28.)
	{ "fightsavings", "fewer whole frames passes" }, { "fightsavings", "cheaper" }, { "fightsavings", "less garbage" },
	-- (No pass to save on the stand-in, only the clock's noise: fewerpasses, 2026-12-29.)
	{ "fewerpasses", "cost less" },
}
local function GameOnly(line)
	for _, each in ipairs(GAME_ONLY) do
		if line:find("verdict FAIL " .. each[1] .. ": ", 1, true) and line:find(each[2]) then return true end
	end
end

local function RunClient(client)
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		-- (run.py's fine clock: os.clock counts whole ms on Windows, so two benches of under 0.1 ms a call
		-- came out the same or either way round: flashpin, "new 0.067 ms against old 0.067".)
		local clock = rawget(_G, "CINE_CLOCK") or os.clock
		debugprofilestop = function() return clock() * 1000 end
		-- (Settings kept, as the game keeps them: the plate setup writes and reads
		-- them back. Unknown ones read "0", as the stand-in's.)
		local store = {}
		GetCVar = function(name) local v = store[tostring(name):lower()] return v == nil and "0" or v end
		SetCVar = function(name, value) store[tostring(name):lower()] = tostring(value) end
		C_CVar = C_CVar or {}
		C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
		-- (The minimap's tracking menu: none, as a number. The stub answered a
		-- table, and Quest Vision's low-level quests read errored on it.)
		C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end, GetTrackingInfo = function() end },
			{ __index = C_Minimap })
	end)
	local now = 100
	local timers = {}
	GetTime = function() return now end
	GetFramerate = function() return 60 end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	-- (A step's fight (fightpace, otherloops, any step that asks): from its
	-- "Start a fight" ask to that step's end, as the player would; out of one
	-- otherwise. Ended by fightpace's and otherloops' names only, a later
	-- step's fight ran on into otherloops, which skipped "in a fight".)
	-- (Every line since the last look, in order: a step's end and the next
	-- step's start can come in one look, and the last line alone missed the end.)
	-- (Read as it's asked too: a step's end and the next step's first ask
	-- came in one timer run, so the next step saw the fight still on and
	-- skipped, "in a fight".)
	local fighting, seenLines = false, 0
	local FightStandIn
	InCombatLockdown = function() FightStandIn() return fighting end
	function FightStandIn()
		local log = CinematicDB and CinematicDB.perfTestLog
		if type(log) ~= "table" then return end
		if #log < seenLines then seenLines = 0 end
		for i = seenLines + 1, #log do
			local line = log[i]
			if type(line) == "string" then
				if line:find("Start a fight", 1, true) then fighting = true
				elseif fighting and line:find("step [%w_]+ end:") then fighting = false end
			end
		end
		seenLines = #log
	end
	-- (What only a player can do: a wait nobody answers for a minute (Enter in chat, "walk till plates are in
	-- view"), and settlecheck's Tab-target part, whose target fades the stand-in doesn't run: their Skip step
	-- button clicked, as a player would. Till 2026-12-12 the run stood at its first such wait and never ended.)
	local waitSeen, waitSince, skipped = nil, 0, {}
	local tabAsk = 0
	local function PlayerStandIn()
		local run = ns.TestKit and ns.TestKit.Running and ns.TestKit.Running()
		if not run or run.stopped or not run.step then return end
		local log = CinematicDB and CinematicDB.perfTestLog
		if run.step.key == "settlecheck" and type(log) == "table" and tabAsk < #log then
			for i = tabAsk + 1, #log do
				if tostring(log[i]):find("Tab-target (and Esc)", 1, true) then
					tabAsk = #log
					skipped[#skipped + 1] = run.step.key
					run:SkipStep()
					return
				end
			end
			tabAsk = #log
		end
		if run.waiting ~= waitSeen then waitSeen, waitSince = run.waiting, now end
		if waitSeen and now - waitSince > 60 then
			skipped[#skipped + 1] = run.step.key
			waitSeen = nil
			run:SkipStep()
		end
	end
	local directorRuns, loopErrors = 0, {}
	-- (The standing step's recording: a timed row of ours, as the game's frames pass makes.)
	local standingPart = ns.Profiled("frames pass", function() end)
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.05
			FightStandIn()
			PlayerStandIn()
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
			-- (The frames pass in the game calls the quest walk every pass.)
			if ns.QuestFocusTick then ns.QuestFocusTick() end
			-- (Step 16's meter, a frame each step while it measures.)
			local meter = ns.perfTurnMeter
			if meter and meter:IsShown() and meter:GetScript("OnUpdate") then meter:GetScript("OnUpdate")(meter, 0.05) end
			-- (The otherloops step's reader a frame each step, and the camera
			-- director's script after it, as the game runs them. The director set
			-- awake through its file's timed SetScript (Modules.lua) when asleep:
			-- q82ba froze the game, the step's wrap calling itself every frame.)
			local reader = ns.perfLoopsReader
			local read = reader and reader:GetScript("OnUpdate")
			if read then
				local director = ns.directorFrame
				if director and not director:GetScript("OnUpdate") then
					director:SetScript("OnUpdate", function() end)
				end
				-- (Counted whichever script it is, the stand-in or the director's own
				-- awake one: a wrap calling itself errors, a stack overflow.)
				local ok, err = pcall(read, reader, 0.05)
				if ok then
					local script = director and director:GetScript("OnUpdate")
					if script then
						ok, err = pcall(script, director, 0.05)
						if ok then directorRuns = directorRuns + 1 end
					end
				end
				if not ok then loopErrors[#loopErrors + 1] = tostring(err):sub(1, 120) end
			end
			-- (The standing step's reader a frame each step, 2026-12-07.)
			local standing = ns.perfStandingReader
			local standingRead = standing and standing:GetScript("OnUpdate")
			if standingRead then standingRead(standing, 0.05) end
			if ns.perfStandingRecording and ns.profiling then standingPart() end
			-- (The minute after load: its watcher a frame each step, an event now and then.)
			local watch = ns.perfLoadWatch
			local onUpdate = watch and watch:GetScript("OnUpdate")
			if onUpdate then
				onUpdate(watch, 0.05)
				watch:GetScript("OnEvent")(watch, "BENCH_EVENT")
			end
		end
	end
	-- (Loaded now, as far as the minute after load goes: the deep window waits to 13 s.)
	if ns.perfLoadLine then ns.perfLoadLine.at = now end
	-- (The Profiles page's choices worked out after login, on this bench's timers:
	-- the load's own call went to the stand-in's C_Timer.)
	local blank = ns.OnBlankSlate
	ns.OnBlankSlate = function() return false end
	ns.WarmPartValues()
	ns.OnBlankSlate = blank
	-- (The login deep-profiled for a queued perf run with the turn step: the
	-- login's events again, a queue entry waiting.)
	-- (By the turn step's key, as the queue keeps it since 2026-12-03.)
	ns.TestQueueList = { { id = "qbench", test = "perf", args = "1 turn" } }
	local login = ns.perfLoginProfile
	login:GetScript("OnEvent")(login, "PLAYER_LOGIN")
	login:GetScript("OnEvent")(login, "LOADING_SCREEN_DISABLED")
	Advance(5) -- (its 4 s over before the run, as the queued run's step 18 alone waits)
	Screenshot = function() end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	ns.IsCineModeOn = function() return true end
	ns.lastCinematic = true
	-- (The CineMode key: no tick runs here to take it, so it flips at once.)
	Cinematic_ToggleCineMode = function() ns.lastCinematic = not ns.lastCinematic end
	-- (Nor after a resume, which in the game brings CineMode back on its next tick.)
	local resume = ns.Resume
	ns.Resume = function(...)
		local back = resume(...)
		ns.lastCinematic = true
		return back
	end

	-- Stand-ins: the frames pass (one timed part), the tracker and its walk.
	local passes, walks = 0, 0
	ns.UpdateFrames = function()
		passes = passes + 1
		if ns.profiling then ns.ProfileAdd("frames pass: targets", 0.25) end
	end
	_G.ObjectiveTrackerFrame = CreateFrame("Frame")
	ns.managed = ns.managed or {}
	table.insert(ns.managed, { frame = _G.ObjectiveTrackerFrame, alpha = 0, group = "quests", name = "ObjectiveTrackerFrame" })
	ns.PerfQuestReveal = function() return 4242 end
	ns.PerfQuestFocusState = function() return true, 0 end
	ns.QuestFocusTick = function()
		walks = walks + 1
		if ns.profiling then
			ns.ProfileCount("quest focus walks: a quest shown alone")
			ns.ProfileCount("quest focus walks: settled")
			ns.ProfileCount("quest tracker walk: already so", 3)
			-- (Settled: skipped but for the once a second walk.)
			ns.ProfileCount(walks % 20 == 0 and "quest focus: walked" or "quest focus: walk skipped")
			if walks % 20 == 0 then ns.ProfileCount("quest focus: walked for the once a second walk") end
		end
	end

	local sentinel = { lines = { "the Profiler page's last recording" }, sections = {} }
	ns.lastProfile = sentinel
	local function CpuLines()
		local n = 0
		for _, line in ipairs(CinematicDB.log or {}) do
			if type(line) == "string" and line:find(" cpu: ", 1, true) then n = n + 1 end
		end
		return n
	end
	local cpuBefore = CpuLines()
	CinematicDB.perfResults, CinematicDB.perfHistory = nil, nil
	-- (The standing step: the game's figure stood in at 0.2 ms a frame, and a
	-- like run kept before it here at 0.19, so its compare runs: no FAIL, the
	-- last run's figure and its part's change named. An unlike one (other zone)
	-- after it in the list, newer, must be passed over.)
	ns.perfStandingMetric = function() return 0.2 end
	CinematicDB.perfHistory = {
		{ step = "standing", client = ns.CLIENT or (ns.isRetail and "retail" or "forever"), zone = "Elwynn Forest",
			inCine = true, plates = 1, managed = 1, avg = 0.19, at = 1000, version = "old",
			parts = { { name = "frames pass", average = 0.001 } } },
		{ step = "standing", client = ns.CLIENT or (ns.isRetail and "retail" or "forever"), zone = "Stormwind City",
			inCine = true, plates = 1, managed = 1, avg = 0.05, at = 2000, version = "other zone" },
	}

	local shoulderWas = ns.db.shoulderCam
	-- (The player's own plates as a mage's: friendly players off, 41 yards.
	-- The turn step's crowd setup holds its own and puts these back exactly.)
	SetCVar("nameplateShowFriendlyPlayers", "0")
	SetCVar("nameplateMaxDistance", "41")
	SetCVar("nameplateShowEnemyMinions", "0")
	local plateBefore = ns.TestKit.PlateSnapshot()
	ns.HandleSlash("debug perf")
	Advance(4000) -- (1300 till 2026-12-12: perf1205's six benches ~20 s; fightpace adds ~30 s, walkpace ~40 s, otherloops ~60 s, guardsplit ~20 s, untimed ~70 s; the idle step stands still 20 s in CineMode and 20 s out; steps 14 and 15 add their benches)
	local log = CinematicDB.perfTestLog
	local done = Has(log, "DONE: ")
	Check("finished DONE", done ~= nil, done)
	-- (B77, 2026-12-17: the fade step's old and new on 600 parts, the same alphas.)
	Check("fadestep ran and its part alphas match old and new", Has(log, "part alphas after one step") ~= nil
		and Has(log, "verdict FAIL: the same part alphas") == nil, Has(log, "part alphas after one step"))
	-- (2026-12-17 /perf: the unit parts apply and the cooldown bar hooks, old and new. The stand-in
	-- has no Cooldown Manager bars: that step says so and skips.)
	Check("targetparts ran and the same parts are hidden old and new", Has(log, "parts hidden after an apply") ~= nil
		and Has(log, "verdict FAIL targetparts: the same parts hidden") == nil, Has(log, "parts hidden after an apply"))
	Check("cdmlayouts ran, or said why it skipped, and no place differs",
		(Has(log, "cdmlayouts") ~= nil or Has(log, "Cooldown Manager bars") ~= nil)
		and Has(log, "verdict FAIL cdmlayouts: the same icon places") == nil, Has(log, "cdmlayouts") or Has(log, "Cooldown Manager bars"))
	print("  (skipped, a player's part: " .. (#skipped > 0 and table.concat(skipped, ", ") or "none") .. ")")
	-- (Not finished: the log's last lines say which step it stood in, 2026-12-04.)
	if not done then
		for i = math.max(1, #(log or {}) - 12), #(log or {}) do print("  log: " .. tostring(log[i])) end
	end
	-- (Standing still: our share as the game's AddOns list counts it, logged.)
	Check("idle step: the share logged in CineMode", Has(log, "in CineMode, standing still 20 s") ~= nil,
		Has(log, "standing still") or Has(log, "idle"))
	local failed, gameOnly = nil, 0
	for _, line in ipairs(log or {}) do
		if line:find("verdict FAIL", 1, true) then
			if GameOnly(line) then gameOnly = gameOnly + 1 else failed = failed or line end
		end
	end
	Check("no FAIL verdict but the game's own (" .. gameOnly .. " only the game can answer)", failed == nil, failed)
	-- (Standing as you are, 2026-12-07: where, the game's figure, the parts, and
	-- a saved result with its zone for the next run here to compare with.)
	Check("standing: where it stood logged", Has(log, "where: .-, CineMode .-, %d+ plates") ~= nil, Has(log, "where: "))
	Check("standing: the game's figure read, 0.200 ms a frame",
		Has(log, "the game's figure, our profiler off, 12 s: 0%.200 ms a frame") ~= nil,
		Has(log, "the game's figure, our profiler off") or Has(log, "standing"))
	Check("standing: compared with the like run here (0.190, version old), not the other zone's",
		Has(log, "verdict PASS standing: standing still in Elwynn Forest: 0%.200 ms a frame now, 0%.190 on .- %(version old%)")
		~= nil, Has(log, "verdict %u+ standing") or Has(log, "standing"))
	local partLine = Has(log, "recorded 12 s at ")
	for i, line in ipairs(log or {}) do
		if line == partLine then partLine = tostring(log[i + 1]) break end
	end
	Check("standing: a part named against its last figure", Has(log, "frames pass: .-; last time 0%.0010") ~= nil,
		partLine)
	local standing
	for _, result in ipairs(CinematicDB.perfHistory or {}) do
		if result.step == "standing" then standing = result end
	end
	Check("standing: saved with its zone, CineMode and parts", standing ~= nil and standing.at ~= 2000
		and standing.zone == "Elwynn Forest" and standing.inCine == true and type(standing.parts) == "table",
		standing and ("zone %s, avg %s"):format(tostring(standing.zone), tostring(standing.avg)))
	ns.perfStandingMetric = nil
	-- (garbage2, 2026-12-04: the second garbage cut's old against new, and the
	-- open leads' counts said before it asks for a fight.)
	Check("garbage2: the list round old against new", Has(log, "verdict PASS garbage2: listround: ") ~= nil,
		Has(log, "garbage2: listround"))
	Check("garbage2: the rule facts old against new", Has(log, "verdict PASS garbage2: rulefacts: ") ~= nil,
		Has(log, "garbage2: rulefacts"))
	Check("garbage2: the counts out of a fight said", Has(log, "ANSWER hands off out of a fight, a second: range spell reads")
		~= nil)
	-- (Cut 3, 2026-12-04: the plate walk's kept list old against new, and the
	-- icons' spells checked against the Cooldown Manager's.)
	Check("garbage2: the plate walk's list old against new", Has(log, "verdict PASS garbage2: markplates: ") ~= nil,
		Has(log, "markplates"))
	Check("garbage2: the plate walk's plates are the game's", Has(log, "verdict PASS garbage2: plate marks walk: the kept units'")
		~= nil, Has(log, "plate marks walk"))
	Check("garbage2: the icons' spells checked", Has(log, "verdict PASS garbage2: out of a fight: %d+ Cooldown Manager icons'") ~= nil,
		Has(log, "Cooldown Manager icons'"))
	-- (otherloops, 2026-12-03: the director's own script still ran through the
	-- step's wrap, never the wrap calling itself, and its row was measured.)
	Check("otherloops: the director's script ran inside the wrap, no error", directorRuns > 0 and #loopErrors == 0,
		("%d runs; %s"):format(directorRuns, loopErrors[1] or "no error"))
	Check("otherloops: the director's row logged", Has(log, "Director%.lua camera director guard %(raw%): ") ~= nil)
	local results = CinematicDB.perfResults or {}
	for _, step in ipairs({ "frames", "listfull", "listkept", "plates", "friendrows", "questwalk", "questlive" }) do
		Check("result saved: " .. step, results[step] ~= nil and results[step].client == client,
			results[step] and results[step].label)
	end
	-- (Four times since 2026-12-03: with its parts, then bare, the profiler
	-- off; then both again with the mouse's answers let go before each pass.)
	-- (And the dirty set's four: new and old, hover kept and afresh.)
	-- (And hover1204's two, 2026-12-04: hover answers aged, old and new.)
	local all60 = true
	for _, key in ipairs({ "frames", "framesbare", "framesfresh", "framesfreshbare", "framesdirtynew", "framesdirtyold",
		"framesdirtyoldfresh", "framesdirtynewfresh", "hoveraged-old", "hoveraged", "hoveraged-boxes",
		"hoveraged-boxeskept" }) do
		if (results[key] or {}).calls ~= 60 then all60 = false end
	end
	Check("the frames pass timed one a frame, 60 times, in each of its 12 benches", passes == 720 and all60, passes)
	Check("hover1204: the boxes' split answer line", Has(log, "ANSWER: hover aged split: ") ~= nil, Has(log, "split"))
	-- (hover1204: both answer lines, and the cast bar's widths the same old and new.)
	Check("hover1204: the hover aged answer line", Has(log, "ANSWER: hover aged: ") ~= nil, Has(log, "hover aged"))
	Check("hover1204: the cast bar answer line", Has(log, "ANSWER: cast bar sized: ") ~= nil, Has(log, "cast bar"))
	Check("hover1204: the cast bar's widths the same", Has(log, "verdict PASS hover1204: the cast bar's pieces the same widths")
		~= nil, Has(log, "same widths"))
	Check("the hover-afresh answer line", Has(log, "ANSWER: hover asked afresh") ~= nil, Has(log, "afresh"))
	Check("the dirty set: why passes were whole, logged", Has(log, "whole passes, why: ") ~= nil,
		Has(log, "whole passes, why: "))
	Check("the dirty set's answer line: old against new, frames left standing",
		Has(log, "ANSWER: dirty set: .- ms a pass") ~= nil, Has(log, "dirty set"))
	local part = results.frames and results.frames.parts and results.frames.parts[1]
	Check("its part read back from the profiler (frames pass: targets)", part and part.name == "frames pass: targets",
		part and part.name)
	Check("its parts with their KB a call", part and part.kbCall ~= nil, part and tostring(part.kbCall))
	Check("the frames step's answer line: bare against timed", Has(log, "a pass .- ms bare, .- timed") ~= nil,
		Has(log, "ms bare"))
	Check("a result has avg, p95, worst and KB a call", results.listfull and results.listfull.avg
		and results.listfull.p95 and results.listfull.worst and results.listfull.kbCall ~= nil)
	-- (Those seven steps' results: later steps save their own too, step 14's eight.)
	local seven, kept = { frames = true, listfull = true, listkept = true, plates = true, friendrows = true,
		questwalk = true, questlive = true }, 0
	for _, result in ipairs(CinematicDB.perfHistory or {}) do
		if seven[result.step] then kept = kept + 1 end
	end
	Check("history kept every result (7)", kept == 7, kept)
	-- (The idle loops step: three loops' runs a second read off its own quiet profile.)
	Check("idle loops: the three loops' rates read and judged",
		Has(log, "standing still %d+ fps: camera script watcher [%d.]+ a second") ~= nil
		and Has(log, "Enemies in yd fade: [%d.]+ runs a second") ~= nil, Has(log, "standing still"))
	Check("the Profiler page's last recording left as it was", ns.lastProfile == sentinel)
	Check("the test's profiles wrote no report to the log", CpuLines() == cpuBefore, CpuLines() - cpuBefore)
	local live = results.questlive or {}
	Check("live step: the walks counted", (live.walks or 0) > 0 and walks > 60, ("%s walks, %d calls"):format(
		tostring(live.walks), walks))
	Check("live step: the answer given", Has(log, "ANSWER: in .* walks %(of .* passes%) the game never put") ~= nil,
		Has(log, "ANSWER"))
	Check("no profiler left running", not (ns.IsProfiling and ns.IsProfiling()))
	-- (Step 16, turning: each window logged, the comparison given, the day's
	-- changes back as they are and the camera stopped after.)
	Check("turn step: a window measured as is", Has(log, "turning, as is: %d+ frames") ~= nil, Has(log, "turning"))
	Check("turn step: the changes turned back measured", Has(log, "turning, the day's changes turned back: ") ~= nil)
	Check("turn step: the answer given", Has(log, "ANSWER: turning, frame p95") ~= nil, Has(log, "ANSWER: turning"))
	Check("turn step: the day's changes as they are after (ns.perfOld nil)", ns.perfOld == nil, tostring(ns.perfOld))
	-- (Step 18, the frame without us: paused and back, the answer given.)
	Check("floor step: a window with Cinematic paused", Has(log, "still, Cinematic paused: %d+ frames") ~= nil,
		Has(log, "Cinematic paused"))
	Check("floor step: the answer given", Has(log, "ANSWER: still, frame [%d.]+ ms as is vs") ~= nil, Has(log, "ANSWER: still"))
	Check("floor step: Cinematic running again after", not ns.IsSuspended())
	-- (The plate setup, 2026-12-03: crowd held through every window, logged
	-- before and after each, in each window's line, saved with the result,
	-- and the player's own back exactly after.)
	Check("turn step: plate setup crowd set, max distance asked and kept logged",
		Has(log, "plate setup crowd set: .*nameplateShowFriendlyPlayers 1") ~= nil
		and Has(log, "nameplateMaxDistance asked 100, the game kept") ~= nil, Has(log, "plate setup crowd"))
	Check("turn step: the setup logged before and after a window",
		Has(log, "plate setup crowd before turning, as is: ") ~= nil and Has(log, "plate setup crowd after turning, as is: ") ~= nil)
	Check("turn step: every window line names the setup", Has(log, "turning, as is: %d+ frames.*; plate setup crowd$") ~= nil,
		Has(log, "turning, as is: "))
	Check("turn step: never NOT AS SET", not Has(log, "NOT AS SET"), Has(log, "NOT AS SET"))
	Check("turn step: held verdict PASS", Has(log, "verdict PASS turn: plate setup crowd held the whole run") ~= nil)
	Check("turn step: the player's own back verdict PASS",
		Has(log, "verdict PASS turn: plate setup crowd: the player's own back exactly") ~= nil,
		Has(log, "the player's own back"))
	local diff = ns.TestKit.PlateSnapshotDiff(plateBefore, ns.TestKit.PlateSnapshot())
	Check("after the run: plates as the player had them", #diff == 0, table.concat(diff, "; "))
	Check("after the run: no test reason left", ns.plates.testCrowd == nil and ns.TestKit.PlateSetupMode == nil)
	-- (The burst after load, 2026-12-03: a deep-profiled still window before the
	-- setup, its garbage rows, and the minute after load a line a second.)
	Check("turn step: a profiled window's most garbage said",
		Has(log, "most garbage %(KB a second%): ") ~= nil, Has(log, "most garbage"))
	Check("turn step: the login deep-profiled for the queued run, logged",
		Has(log, "the login, deep%-profiled for run qbench: from [%d.]+ s after load to [%d.]+ s") ~= nil
		and Has(log, "the login, deep%-profiled: [%d.]+ ms a frame") ~= nil, Has(log, "the login"))
	Check("turn step: our slow frames after load listed", Has(log, "our frames over 15 ms after load: ") ~= nil)
	Check("turn step: the choices' warm said, done",
		Has(log, "the choices' warm: started [%d.]+ s after load, done at") ~= nil, Has(log, "choices' warm"))
	Check("turn step: the choices' warm's own work judged",
		Has(log, "verdict PASS turn: the choices' warm: [%d.]+ ms of work in all") ~= nil, Has(log, "ms of work in all"))
	Check("turn step: the seconds the warm ran judged (no 4 MB second)",
		Has(log, "verdict PASS turn: while the warm ran, no second made 4 MB or more") ~= nil,
		Has(log, "while the warm ran"))
	Check("turn step: the minute after load logged a line a second",
		Has(log, "the minute after load %(a line a second") ~= nil
		and Has(log, "^[%d:]+%s+%d+ s: %d+ frames, us [%d.]+ ms a frame, %d+ KB made, %d+ collections, %d+ events") ~= nil,
		Has(log, "the minute after load"))
	Check("turn step: the first window profiled on its own",
		Has(log, "turning, first window, profiled: [%d.]+ ms a frame") ~= nil, Has(log, "first window"))
	local turnSaved = results.turn or {}
	Check("turn step: the result saved with its setup and settings", turnSaved.plateSetup == "crowd"
		and type(turnSaved.plateSettings) == "string" and turnSaved.plateSettings:find("nameplateShowFriendlyPlayers 1") ~= nil,
		tostring(turnSaved.plateSetup))
	Check("turn step: Shoulder Cam set back as it was", ns.db.shoulderCam == shoulderWas,
		("%s, was %s"):format(tostring(ns.db.shoulderCam), tostring(shoulderWas)))
end

RunClient("forever")
RunClient("retail")
-- luacheck: pop
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
