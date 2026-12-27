-- Cinematic: /cine debug cpu, a profiler for finding what the addon spends its
-- time on. The busy parts (every-frame updates, the update tick and its steps,
-- frequent events and hooks) are wrapped with ns.Profiled; while it isn't
-- running, a wrapped call costs one extra function call and a check.
--
-- A wrapped part that runs on its own (an OnUpdate, an event, a hook) is a
-- section, and the sections add up to the addon's measured time. Wrapped parts
-- called from inside one (the tick's steps, the event camera lookup) are listed
-- under it too: their times are part of its time, and may overlap each other.
-- Memory is how much Lua memory grew over each call, roughly the garbage it
-- made (a collection step running in the middle can hide some).
-- The full report goes in the log (/cine log) and opens in its window to copy;
-- chat gets the top of it.
local ADDON_NAME, ns = ...

local DEFAULT_SECONDS = 30
local CHAT_ROWS = 6     -- sections printed to chat (all of them go in the log)
local CHILD_ROWS = 12   -- parts listed under each section in the log
local DEEP_CHILD_ROWS = 40 -- ...in a deep profile (every ns function timed)
local CALIBRATE_CALLS = 2000

local clock = debugprofilestop
-- (When this UI session loaded: a recording says how soon after it started, sinceLogin.)
local loadedAt = GetTime()
ns.profilerLoadedAt = loadedAt -- (the perf test's untimed step: login builds left out)
local function Memory()
	return collectgarbage("count")
end

ns.profiling = false

local sections = {}  -- [name] = { time, calls, kb, max, children = { [name] = stat } }
local counts = {}    -- [name] = how many times (see ns.ProfileCount)
local current        -- the section running now (parts called meanwhile go under it)
local open = {}      -- [name] = true while a call of that label runs (see ns.Profiled)
local run            -- the profile under way
local stepNames = {} -- [function] = name, for the tick's steps (see ns.ProfileStep)
-- Wrapped calls made while profiling, so far: a row's "nested" is how many ran
-- inside its calls, whose wrappers' cost is in its time (the analyzer takes
-- it out: Tools/perf/analyze.py net_ms). markCalls: the count at each
-- ProfileMark, for its ProfileStep.
local wrappedCalls, markCalls = 0, {}
local localNames = {} -- names for local functions run as steps (ns.ProfileName)

-- Each timed part's OWN time, the part of its time no part inside it covers
-- (2026-12-17, the Profiler page's By feature tab: the parts are listed flat under
-- their section at any depth, so adding them up counts a nested one twice, and
-- the section's rows add up to more than its time). The parts open now are a
-- stack (kidDepth, by thread: not in a coroutine, a page build that stops across
-- frames): kidMs[d] is what the parts closed inside the part at depth d took,
-- taken off its time as it closes. A part reported by ns.ProfileAdd with its start
-- (Frames.lua's batch, "tick: calm checks"...) covers the closed parts inside its
-- stretch: they are its parts, not the one open part's, so it takes only the rest.
-- closedStart/closedMs: the closed parts of the open ones, each open part's from
-- closedBase[d] up (a part closing drops its own and adds itself). Profiling only;
-- the arrays are reused, no table per call.
local kidMs, kidDepth, markDepths = {}, 0, {}
local closedStart, closedMs, closedBase, closedTop = {}, {}, {}, 0
local COVER_EDGE = 0.005 -- (ms: a stretch's start read a call before or after the part's)

local function OpenKids(depth)
	kidDepth = depth
	kidMs[depth] = 0
	closedBase[depth] = closedTop
end

-- The part at depth closed (started, ms): its own time, and itself among its parent's.
-- Returns its own time.
local function CloseKids(depth, started, ms)
	local own = ms - (kidMs[depth] or 0)
	if own < 0 then own = 0 end
	closedTop = closedBase[depth] or 0
	kidDepth = depth - 1
	if depth > 1 then
		kidMs[depth - 1] = (kidMs[depth - 1] or 0) + ms
		closedTop = closedTop + 1
		closedStart[closedTop], closedMs[closedTop] = started, ms
	else
		closedTop = 0
	end
	return own
end

local function Stat(list, name)
	local stat = list[name]
	if not stat then
		stat = { time = 0, calls = 0, kb = 0, max = 0, own = 0 }
		list[name] = stat
	end
	return stat
end

-- (parentName: the section it ran under, taken when it started: a call that
-- stops across frames, a settings page made ahead, ends after its section did.)
-- The slow calls (a section over SLOW_MS): when, what of it took the time,
-- and how long after a fight's start or end, for the hitches (2026-11-21: up
-- to 86 ms frames around fights, with only each part's worst to go by).
-- Each part's start and end are kept, so what holds what is known (parts are
-- listed flat under their section at any depth): "own" is each one's time
-- that no part over 0.5 ms in it covers, the section's too (2026-11-28 audit
-- A5: the analyzer had guessed every part sat under the biggest).
local SLOW_MS, SLOW_KEEP, SLOW_PARTS = 8, 12, 5
local KID_MS = 0.5
local EDGE = 0.005 -- (ms: a part's start read a call before or after its caller's)
-- (A part ns.ProfileAdd was given no start for, kid.point: often a sum of
-- pieces, reported later: where its time lay isn't known. It sits in what was
-- still running as it was reported, holds no part, and has no own time of its
-- own to name. 2026-11-30: taken as ending as reported, Frames.lua's parts
-- added up at the end of a pass came out holding the wrong ones.)
-- (Each one's own time, biggest first: { {name, ms}, ... }, the section's too.)
local function OwnList(name, ms)
	local kids = run.kids
	for i, kid in ipairs(kids) do
		-- (its parent: the smallest other part around it; ties to the one that ended first)
		local parent
		for j, other in ipairs(kids) do
			local around
			if j == i or other.point then
				around = false
			elseif kid.point then
				-- (still running as it was reported: ended after, started before)
				around = j > i and other[3] <= kid[3] + EDGE and kid[3] <= other[4] + EDGE
			else
				around = other[3] <= kid[3] + EDGE and kid[4] <= other[4] + EDGE and other[2] >= kid[2]
					and (other[2] > kid[2] or j > i)
			end
			if around and (not parent or other[2] < parent[2]) then
				parent = other
			end
		end
		kid.parent = parent
	end
	local sectionOwn = ms
	for _, kid in ipairs(kids) do
		kid.own = kid[2]
	end
	for _, kid in ipairs(kids) do
		if kid.parent then
			kid.parent.own = kid.parent.own - kid[2]
		else
			sectionOwn = sectionOwn - kid[2]
		end
	end
	local list = { { name, sectionOwn } }
	for _, kid in ipairs(kids) do
		if not kid.point then list[#list + 1] = { kid[1], kid.own } end
	end
	table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	return list
end
local function SlowOwn(name, ms)
	local list = OwnList(name, ms)
	local out = {}
	for _, item in ipairs(list) do
		if item[2] < KID_MS or #out >= SLOW_PARTS then break end
		out[#out + 1] = ("%s %.1f"):format(item[1], item[2])
	end
	return #out > 0 and (" ; own: " .. table.concat(out, ", ")) or ""
end
local function NoteSlow(name, ms, kb)
	local kids = run.kids
	local own = SlowOwn(name, ms)
	table.sort(kids, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	local parts = {}
	for i = 1, math.min(#kids, SLOW_PARTS) do
		parts[i] = ("%s %.1f"):format(kids[i][1], kids[i][2])
	end
	local now = GetTime()
	local fight = run.fightAt and ("%s %.1f s before"):format(run.fightWhat, now - run.fightAt) or "no fight change yet"
	local slow = run.slow
	slow[#slow + 1] = { ms = ms, text = ("at %.1f s: %s %.1f ms, %s, %s (fight %s)%s: %s%s"):format(now - run.startedAt,
		name, ms, InCombatLockdown() and "in combat" or "out of combat", ns.lastCinematic and "CineMode" or "normal UI",
		fight, kb < 0 and (", memory %.0f KB: a collection ran in it"):format(kb) or "",
		#parts > 0 and table.concat(parts, ", ") or "(no timed parts)", own) }
	table.sort(slow, function(a, b) return a.ms > b.ms end)
	slow[SLOW_KEEP + 1] = nil
end

-- Who owns each frame over 5 ms (2026-12-03: the slow calls named only
-- sections over 8 ms, and a frame over 5 is often several smaller ones, or
-- time the game counted and no timer of ours did). Each section over
-- FRAME_PART_MS that ran in the frame is kept (two frames' worth: the game's
-- figure is for the frame before), with, from OWN_MS, the part whose own time
-- was biggest. A frame's owner is its biggest section > that part. Profiling
-- only: nothing runs here otherwise.
local FRAME_PART_MS, OWN_MS, SPIKE_MS, SPIKE_KEEP, FRAME_ROWS = 0.3, 1, 5, 25, 6
local NOT_TIMED = "(not timed: the game counted it, no timer of ours did)"
-- (Its parts under KID_MS, not kept as parts: their count, time, and the
-- three biggest by name, as text. /perf 2026-12-04: ~3.7 ms of the update
-- tick's 5.7 ms frames had no name, all of it in parts under 0.5 ms.)
local function SmallText(small)
	if small.n == 0 then return nil end
	local names = {}
	for name in pairs(small.byName) do names[#names + 1] = name end
	table.sort(names, function(a, b) return small.byName[a] > small.byName[b] or (small.byName[a] == small.byName[b] and a < b) end)
	local top = {}
	for i = 1, math.min(3, #names) do top[i] = ("%s %.2f"):format(names[i], small.byName[names[i]]) end
	return ("%d parts under %.1f ms, %.1f ms in all (some inside the parts above): %s"):format(small.n, KID_MS, small.ms,
		table.concat(top, ", "))
end
local function NoteFramePart(name, ms, kb)
	local list = run.frameNow
	local n = list.n + 1
	local entry = list[n]
	if not entry then
		entry = {}
		list[n] = entry
	end
	list.n = n
	entry.name, entry.ms, entry.part, entry.own, entry.kb, entry.small = name, ms, nil, nil, kb, nil
	if ms >= OWN_MS and #run.kids > 0 then
		local own = OwnList(name, ms)
		entry.own = own
		if own[1] and own[1][1] ~= name then entry.part = own[1][1] end
	end
	if ms >= OWN_MS then entry.small = SmallText(run.small) end
end
local function FrameOwner(list)
	local best
	for i = 1, list.n do
		if not best or list[i].ms > best.ms then best = list[i] end
	end
	if not best then return "(no section over 0.3 ms)" end
	return best.part and (best.name .. " > " .. best.part) or best.name
end
local function Tally(owners, owner, ms)
	local o = owners[owner]
	if not o then
		o = { n = 0, ms = 0, worst = 0, over16 = 0 }
		owners[owner] = o
	end
	o.n, o.ms = o.n + 1, o.ms + ms
	if ms > o.worst then o.worst = ms end
	if ms > 16 then o.over16 = o.over16 + 1 end
end
-- (A frame over 5 ms kept to list: its sections, biggest first, each with its
-- parts' own time. Only the SPIKE_KEEP worst.)
local function NoteSpikeFrame(list, ms, game, owner)
	local frames = run.spikeFrames
	local worst = math.max(ms, game or 0)
	if #frames >= SPIKE_KEEP and worst <= frames[#frames].ms then return end
	local rows = {}
	for i = 1, list.n do rows[i] = list[i] end
	table.sort(rows, function(a, b) return a.ms > b.ms end)
	local parts = {}
	local collected = 0
	for i = 1, list.n do
		if list[i].kb and list[i].kb < 0 then collected = collected + list[i].kb end
	end
	for i = 1, math.min(#rows, FRAME_ROWS) do
		local row = rows[i]
		local text = ("%s %.1f"):format(row.name, row.ms)
		if row.own then
			local own = {}
			for _, item in ipairs(row.own) do
				if item[2] < KID_MS or #own >= 3 then break end
				own[#own + 1] = ("%s %.1f"):format(item[1], item[2])
			end
			if #own > 0 then text = text .. " (own: " .. table.concat(own, ", ") .. ")" end
		end
		if row.small then text = text .. " [" .. row.small .. "]" end
		parts[#parts + 1] = text
	end
	-- (A collection step in it: its memory went down. 2026-12-04: only the
	-- 8 ms slow calls said so, so a 5-6 ms frame's could not be seen.)
	frames[#frames + 1] = { ms = worst, text = ("at %.1f s: ours %.1f ms, the game's %s, %s, %s%s, owner %s: %s"):format(
		GetTime() - run.startedAt, ms, game and ("%.1f ms"):format(game) or "?",
		InCombatLockdown() and "in combat" or "out of combat", ns.lastCinematic and "CineMode" or "normal UI",
		collected < 0 and (", memory %.0f KB: a collection ran in it"):format(collected) or "", owner,
		#parts > 0 and table.concat(parts, ", ") or "(no section over 0.3 ms)") }
	table.sort(frames, function(a, b) return a.ms > b.ms end)
	frames[SPIKE_KEEP + 1] = nil
end
-- The frame just ended (ours: ms) and the game's figure for the one before
-- (game, covered: the bigger of our two windows), then the lists turned over.
local function NoteFrameEnd(ms, game, covered)
	local now, prev = run.frameNow, run.framePrev
	local ownerNow
	if ms > SPIKE_MS then
		ownerNow = FrameOwner(now)
		Tally(run.owners, ownerNow, ms)
	end
	local gameOwner
	if game and game > SPIKE_MS then
		local list = (run.prevMs0 or 0) > ms and prev or now
		gameOwner = (game - covered > 2.5) and NOT_TIMED or FrameOwner(list)
		Tally(run.gameOwners, gameOwner, game)
		if (run.prevMs0 or 0) > ms then
			-- (the frame before: kept already when it was over 5 by our count)
			if (run.prevMs0 or 0) <= SPIKE_MS then NoteSpikeFrame(prev, run.prevMs0, game, gameOwner) end
		elseif ms <= SPIKE_MS then
			NoteSpikeFrame(now, ms, game, gameOwner)
		end
	end
	if ownerNow then NoteSpikeFrame(now, ms, game, ownerNow) end
	run.prevMs0 = ms
	run.frameNow, run.framePrev = prev, now
	prev.n = 0
end
local function Record(name, isSection, ms, kb, parentName, nested, started, point, own)
	local stat
	if isSection then
		stat = Stat(sections, name)
		run.frameMs = run.frameMs + ms
		-- (before NoteSlow: it sorts the parts, and OwnList reads their order)
		if ms >= FRAME_PART_MS then NoteFramePart(name, ms, kb) end
		if ms >= SLOW_MS then NoteSlow(name, ms, kb) end
		wipe(run.kids)
		local small = run.small
		small.n, small.ms = 0, 0
		wipe(small.byName)
	else
		if parentName == nil then return end
		if ms >= KID_MS then
			-- (A point: started is when it was reported.)
			run.kids[#run.kids + 1] = { name, ms, started or 0, (started or 0) + (point and 0 or ms), point = point }
		else
			local small = run.small
			small.n, small.ms = small.n + 1, small.ms + ms
			small.byName[name] = (small.byName[name] or 0) + ms
		end
		local parent = Stat(sections, parentName)
		parent.children = parent.children or {}
		stat = Stat(parent.children, name)
	end
	stat.time = stat.time + ms
	stat.own = stat.own + (own or ms) -- (own: what no part inside it covers, see kidMs)
	stat.calls = stat.calls + 1
	if nested then
		stat.nested = (stat.nested or 0) + nested
	end
	if kb > 0 then
		stat.kb = stat.kb + kb
	end
	if ms > stat.max then
		stat.max = ms
	end
end

-- (A settings page made ahead stops between frames inside timed calls: the
-- time and garbage while stopped, ns.pageBuildPause, aren't theirs. Options.lua.)
local noPause = { ms = 0, kb = 0 }
local function Finish(name, isSection, parentName, started, memory, pausedMs, pausedKb, before, depth, ...)
	-- (Only a call inside the build can span a stop: the stepper's own time,
	-- out on the main thread, is all its own.)
	local pause = coroutine.running() and ns.pageBuildPause or noPause
	local ms = clock() - started - (pause.ms - pausedMs)
	local kb = Memory() - memory - (pause.kb - pausedKb)
	open[name] = nil
	if isSection and current == name then
		current = nil
		wipe(open) -- (a part that errored never closed)
	end
	-- (depth: where it sat among the open parts, nil in a coroutine; a section ends them all.)
	local own = ms
	if depth then own = CloseKids(depth, started, ms) end
	if ns.profiling and run then
		Record(name, isSection, ms, kb, parentName, wrappedCalls - before, started, nil, own)
	end
	return ...
end

-- A section run protected (see ns.Profiled): its time recorded, then its
-- error passed on as it was.
local function FinishSection(name, started, memory, pausedMs, pausedKb, before, depth, ok, ...)
	Finish(name, true, nil, started, memory, pausedMs, pausedKb, before, depth)
	if not ok then
		error((...), 0)
	end
	return ...
end

-- The functions ns.Profiled made, and ns.TimedFile's (Modules.lua, which makes
-- the set: it loads first).
local wrappers = ns.timedWrappers or setmetatable({}, { __mode = "k" })
-- (Whether fn is one of those: Diagnostics.lua names a loop set without one
-- by where it was set, ns.ProfiledLoop.)
function ns.IsProfiledWrapper(fn)
	return wrappers[fn] == true
end
-- (Diagnostics.lua loads before this file: its once-a-second check of every
-- feature loop's want is timed here, wrapped below once ns.Profiled exists.)

-- fn wrapped to be timed as `name` while profiling. Return values pass through.
-- While profiling, a section (a wrapped call not inside another) runs through
-- pcall: one that errored had left `current` set, so every section after it
-- that frame was filed as its part and left out of the frame's time
-- (2026-11-28 audit B2). Its error goes on unchanged (the message; the stack
-- below the wrapper isn't in a game error's trace then). Not in a coroutine:
-- pcall can't be yielded across in Lua 5.1 (the frame's end clears it there).
-- fn(...) timed as `name`, while profiling: the wrappers' body (ns.Profiled's,
-- and ns.TimedFile's, Modules.lua, whose names are made as they run).
local function Run(name, fn, ...)
	-- (A label run again inside itself, a hook it sets off calling it: in
	-- its time already, not a part of its own, nor its time twice in its
	-- row. "Unit power keep" listed itself, 2026-11-28 audit.)
	if open[name] then
		return fn(...)
	end
	open[name] = true
	local parentName = current
	local thread = coroutine.running()
	local pause = thread and ns.pageBuildPause or noPause
	wrappedCalls = wrappedCalls + 1
	-- (Its place among the open parts: a section is the first, whatever was left open by an error.)
	local depth
	if not thread then
		depth = parentName == nil and 1 or kidDepth + 1
		OpenKids(depth)
	end
	if parentName == nil and not thread then
		current = name
		return FinishSection(name, clock(), Memory(), pause.ms, pause.kb, wrappedCalls, depth, pcall(fn, ...))
	end
	if parentName == nil then
		current = name
	end
	return Finish(name, parentName == nil, parentName, clock(), Memory(), pause.ms, pause.kb, wrappedCalls, depth, fn(...))
end
ns.ProfileRun = Run

function ns.Profiled(name, fn)
	local wrapped = function(...)
		if not ns.profiling then
			return fn(...)
		end
		return Run(name, fn, ...)
	end
	wrappers[wrapped] = true
	if ns.timedNames then ns.timedNames[wrapped] = name end -- (restloops' probe, Modules.lua)
	return wrapped
end

-- A deep profile (the Profiler page's): every function on ns is wrapped too
-- while it runs, as "ns.<name>", and put back after. (Ones held elsewhere
-- under another name aren't, nor local functions.) Left out: the profiler's
-- own, the log's, tiny ones called so often the wrapping would swamp them, and
-- SweepMinimap: it waits across frames in a coroutine, so its timer would count
-- the frames between (and their garbage) as its own. "Minimap sweep" times it.
-- (FindFoundFrames and FindNamedFrames likewise, in the background look's
-- coroutine, FrameGuess.lua.)
local DEEP_SKIP = { SweepMinimap = true, FindFoundFrames = true, FindNamedFrames = true, Profiled = true, ProfileMark = true, ProfileStep = true, ProfileName = true, ProfileAdd = true,
	ProfileCount = true, StartProfile = true, StopProfile = true, IsProfiling = true, ProfileGameMetric = true,
	ProfileTimeLeft = true, ShowProfileTimer = true, ProfileRun = true, TimedFile = true, IsProfiledWrapper = true,
	Print = true, Log = true, LogDetail = true, Verbose = true, Flag = true, Approach = true, GetDB = true }
local deepOriginals = {} -- [key] = the function before it was wrapped
local deepWrapped = {}   -- [key] = its wrapper

local function WrapAll()
	for key, value in pairs(ns) do
		if type(value) == "function" and not DEEP_SKIP[key] and not wrappers[value] then
			deepOriginals[key] = value
		end
	end
	for key, original in pairs(deepOriginals) do
		local wrapped = ns.Profiled("ns." .. key, original)
		deepWrapped[key] = wrapped
		ns[key] = wrapped
	end
end

local function UnwrapAll()
	for key, original in pairs(deepOriginals) do
		-- (Only if it's still ours: something may have set its own since.)
		if ns[key] == deepWrapped[key] then
			ns[key] = original
		end
	end
	wipe(deepOriginals)
	wipe(deepWrapped)
end

-- For code that times itself (Core.lua's Step): the start, then the end.
-- (The wrapped-call count is kept here, not handed back: Step passes on
-- only the two. Steps run one after another, so a stack pairs them.)
function ns.ProfileMark()
	markCalls[#markCalls + 1] = wrappedCalls
	-- (Core's Step runs on the main thread, one open part more.)
	local depth = current == nil and 1 or kidDepth + 1
	OpenKids(depth)
	markDepths[#markDepths + 1] = depth
	return clock(), Memory()
end

function ns.ProfileStep(fn, started, memory)
	local ms = clock() - started
	local kb = Memory() - memory
	local before = markCalls[#markCalls]
	markCalls[#markCalls] = nil
	local depth = markDepths[#markDepths]
	markDepths[#markDepths] = nil
	-- (A step handed over wrapped, by ns.Profiled or a deep run, is timed by
	-- its wrapper: recorded here too, it was listed twice, or in the same row
	-- twice (SetEntryAlpha). 2026-11-28 audit B3. Its wrapper's time is the
	-- step's, kept among its parent's parts as the wrapper closed it.)
	if wrappers[fn] then
		if depth then
			kidDepth = depth - 1
			-- (what its wrapper took goes up to the part above, its closed entry stays there)
			if depth > 1 then kidMs[depth - 1] = (kidMs[depth - 1] or 0) + (kidMs[depth] or 0) end
		end
		return
	end
	local own = ms
	if depth then own = CloseKids(depth, started, ms) end
	if ns.profiling then
		Record(stepNames[fn] or localNames[fn] or "(step)", current == nil, ms, kb, current,
			before and wrappedCalls - before, started, nil, own)
	end
end

-- A part of the section running now, timed by the code itself (ms, kb):
-- listed under the section like a wrapped call, and named in its slow call
-- lines from 0.5 ms. For the parts of a long function that are loops or
-- branches, not functions (the frames' pass, its combat list: 2026-11-22).
-- Callers check ns.profiling first. Outside a section: not recorded.
-- started (optional): its debugprofilestop() at the start, when it's one
-- stretch: its slow call lines then know what it holds and what holds it.
-- Without it (a sum of pieces, say): it sits in what was running as it's
-- reported, holds nothing, and its own time isn't named (see SlowOwn).
function ns.ProfileAdd(name, ms, kb, started)
	if ns.profiling and run and current ~= nil then
		if started then
			-- (Its own time, for By feature (see kidMs): 0, it is a split of what was
			-- running, whose own time holds it; except the update tick's "tick: ..."
			-- stretches, one after another straight in the tick: the part of one the
			-- closed parts inside it don't cover is its own, and the tick's no more.)
			local own = 0
			local top = kidDepth
			if top > 0 and name:sub(1, 5) == "tick:" then -- utf8: ascii (a prefix test)
				local covered, stop = 0, started + ms + COVER_EDGE
				for i = (closedBase[top] or 0) + 1, closedTop do
					local s, m = closedStart[i], closedMs[i]
					if s >= started - COVER_EDGE and s + m <= stop then covered = covered + m end
				end
				own = ms - covered
				if own < 0 then own = 0 end
				kidMs[top] = (kidMs[top] or 0) + own
			end
			Record(name, false, ms, kb or 0, current, nil, started, nil, own)
		else
			Record(name, false, ms, kb or 0, current, nil, clock(), true, 0)
		end
	end
end

-- A name for a local function that runs as a step (functions on ns are named
-- by their key).
function ns.ProfileName(fn, name)
	localNames[fn] = name
end

-- Counts something (n times, default 1) while profiling: shown a frame.
-- Callers check ns.profiling first.
function ns.ProfileCount(name, n)
	counts[name] = (counts[name] or 0) + (n or 1)
end

-- The game's own addon profiler (retail), where there is one.
local function GameMetric(kind, metric)
	local profiler = C_AddOnProfiler
	local metrics = Enum and Enum.AddOnProfilerMetric
	local id = metrics and metrics[metric]
	if not (profiler and id) then
		return nil
	end
	local ok, value
	if kind == "addon" and profiler.GetAddOnMetric then
		ok, value = pcall(profiler.GetAddOnMetric, ADDON_NAME, id)
	elseif kind == "overall" and profiler.GetOverallMetric then
		ok, value = pcall(profiler.GetOverallMetric, id)
	elseif kind == "app" and profiler.GetApplicationMetric then
		ok, value = pcall(profiler.GetApplicationMetric, id)
	end
	if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then
		return value
	end
	return nil
end

ns.ProfileGameMetric = GameMetric -- (ProfilerPage.lua's graph)

local GAME_KINDS = { "addon", "overall", "app" }
local GAME_SPIKES = { "CountTimeOver1Ms", "CountTimeOver5Ms", "CountTimeOver10Ms" }

local function State()
	local group = IsInRaid() and "raid" or (IsInGroup() and "party" or "solo")
	local plates = C_NamePlate and C_NamePlate.GetNamePlates and #C_NamePlate.GetNamePlates() or 0
	return ("%s, camera %s, %s, %s, %s, %d faded frames, %d nameplates"):format(
		ns.lastCinematic and "CineMode" or "normal UI", tostring(ns.activeCam or "none"),
		InCombatLockdown() and "in combat" or "out of combat", group,
		ns.EffectPlace and ns.EffectPlace() or "?", #(ns.managed or {}), plates)
end

-- What one wrapped call costs the profiler itself, in ms; and the part of it
-- inside the call's own time (the rest is in whatever row it ran under, or,
-- for a section, in no row: Tools/perf/analyze.py). Timed as parts inside a
-- section, as most wrapped calls are (a section's own pcall isn't in it).
local function Calibrate()
	local noop = ns.Profiled("(calibration)", function() end)
	local perCall
	ns.Profiled("(calibration section)", function()
		local started = clock()
		for _ = 1, CALIBRATE_CALLS do
			noop()
		end
		perCall = (clock() - started) / CALIBRATE_CALLS
	end)()
	local section = sections["(calibration section)"]
	local part = section and section.children and section.children["(calibration)"]
	local inside = part and part.time / CALIBRATE_CALLS
	wipe(sections)
	return perCall, inside
end

local watcher = CreateFrame("Frame")
watcher:Hide()
-- (A fight's start and end, for the slow calls' lines.)
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function(_, event)
	if run then
		run.fightAt, run.fightWhat = GetTime(), event == "PLAYER_REGEN_DISABLED" and "started" or "ended"
	end
end)

local function Sorted(list)
	local names = {}
	for name in pairs(list) do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b) return list[a].time > list[b].time end)
	return names
end

local function BuildReport()
	local lines = {}
	local function Add(text, ...)
		lines[#lines + 1] = text:format(...)
	end
	local seconds = math.max(run.elapsed, 0.001)
	local frames = math.max(run.frames, 1)
	local total, calls, kb = 0, 0, 0
	for _, stat in pairs(sections) do
		total, calls, kb = total + stat.time, calls + stat.calls, kb + stat.kb
		for _, child in pairs(stat.children or {}) do
			calls = calls + child.calls
		end
	end
	Add("cpu profile%s: %.1f sec, %d frames (%.0f fps, %.2f ms a frame)", run.deep and " (deep)" or "", seconds,
		frames, frames / seconds, seconds * 1000 / frames)
	Add("at the start: %s", run.startState)
	Add("at the end: %s", State())
	Add("measured: %.3f ms a frame (%.2f%% of the frame time), %.1f ms a second; memory made %.0f KB a second",
		total / frames, total / (seconds * 10), total / seconds, kb / seconds)
	Add("frames with measured work over 1 / 5 / 16 ms: %d / %d / %d, the worst %.2f ms",
		run.spikes[1], run.spikes[5], run.spikes[16], run.worst)
	if run.gameFrames > 0 then
		local addon, overall, app = run.game.addon / run.gameFrames, run.game.overall / run.gameFrames,
			run.game.app / run.gameFrames
		Add("game's profiler: this addon %.3f ms a frame; all addons %.3f; the whole frame %.2f "
			.. "(not wrapped here, so missing above: %.3f ms a frame)", addon, overall, app, addon - total / frames)
		local spikes = {}
		for _, metric in ipairs(GAME_SPIKES) do
			local now = GameMetric("addon", metric)
			if now and run.gameSpikes[metric] then
				spikes[#spikes + 1] = ("%s %d"):format((metric:gsub("CountTime", "")), now - run.gameSpikes[metric])
			end
		end
		if #spikes > 0 then
			Add("game's profiler, this addon's frames: %s", table.concat(spikes, ", "))
		end
		local open, closed = run.settingsOpen, run.settingsClosed
		if open.frames > 0 then
			local function Side(s)
				return ("the game %.3f ms a frame, ours %.3f, not timed %.3f"):format(s.game / s.frames, s.ours / s.frames,
					(s.game - s.ours) / s.frames)
			end
			Add("our settings window open %d of %d frames: open %s; closed %s", open.frames, open.frames + closed.frames,
				Side(open), closed.frames > 0 and Side(closed) or "(no frame)")
		else
			Add("our settings window closed all through")
		end
		Add("not timed in one frame (the game's figure less ours): the worst %.2f ms", run.worstGap)
	elseif GameMetric("addon", "RecentAverageTime") then
		Add("game's profiler (its recent average): this addon %.3f ms a frame; all addons %.3f; the whole frame %.2f",
			GameMetric("addon", "RecentAverageTime"), GameMetric("overall", "RecentAverageTime") or 0,
			GameMetric("app", "RecentAverageTime") or 0)
	else
		Add("game's profiler: not available on this client")
	end
	Add("profiler's own cost: about %.2f microseconds a wrapped call, %.3f ms a frame of the above",
		run.overhead * 1000, run.overhead * calls / frames)
	Add("section: ms a frame, share of measured, calls a frame, average ms, worst ms, KB a second")
	for _, name in ipairs(Sorted(sections)) do
		local stat = sections[name]
		Add("%s: %.3f, %.0f%%, %.2f, %.4f, %.2f, %.1f", name, stat.time / frames,
			total > 0 and stat.time * 100 / total or 0, stat.calls / frames, stat.time / stat.calls, stat.max,
			stat.kb / seconds)
		if stat.children then
			for i, childName in ipairs(Sorted(stat.children)) do
				if i > (run.deep and DEEP_CHILD_ROWS or CHILD_ROWS) then
					break
				end
				local child = stat.children[childName]
				Add("    > %s: %.3f, -, %.2f, %.4f, %.2f, %.1f", childName, child.time / frames, child.calls / frames,
					child.time / child.calls, child.max, child.kb / seconds)
			end
		end
	end
	if #run.slow > 0 then
		Add("slow calls (over %d ms), slowest first; the fight's last start or end before it:", SLOW_MS)
		for _, slow in ipairs(run.slow) do
			Add("    %s", slow.text)
		end
	end
	-- (Frames over 5 ms by owner: Tools/perf/analyze.py reads these lines.)
	for _, which in ipairs({ { run.owners, "ours" }, { run.gameOwners, "the game's" } }) do
		local owners, names = which[1], {}
		for owner in pairs(owners) do names[#names + 1] = owner end
		if #names > 0 then
			table.sort(names, function(a, b)
				return owners[a].ms > owners[b].ms or (owners[a].ms == owners[b].ms and a < b)
			end)
			Add("frames over %d ms by owner, %s figure (the frame's biggest section > its part with the most own time):",
				SPIKE_MS, which[2])
			for _, owner in ipairs(names) do
				local o = owners[owner]
				Add("    %s: %d frames (%d over 16 ms), average %.1f ms, worst %.1f ms", owner, o.n, o.over16,
					o.ms / o.n, o.worst)
			end
		end
	end
	if #run.spikeFrames > 0 then
		Add("frames over %d ms, slowest first (sections over 0.3 ms, own time of their parts):", SPIKE_MS)
		for _, frame in ipairs(run.spikeFrames) do
			Add("    %s", frame.text)
		end
	end
	local countNames = {}
	for name in pairs(counts) do
		countNames[#countNames + 1] = name
	end
	table.sort(countNames)
	for _, name in ipairs(countNames) do
		-- (With the total: a rare count, under 0.0005 a frame, read 0.000.)
		Add("count %s: %.3f a frame (%d in all)", name, counts[name] / frames, counts[name])
	end
	return lines
end

-- The finished profile as figures, for the Profiler page (ProfilerPage.lua):
-- each section a frame, biggest first, its parts under it.
local function Summary(lines)
	local seconds = math.max(run.elapsed, 0.001)
	local frames = math.max(run.frames, 1)
	local function Row(name, stat)
		-- (own: the time no part inside it covers, so the rows add up: By feature, ProfilerFeatures.lua)
		return { name = name, ms = stat.time / frames, calls = stat.calls / frames, average = stat.time / stat.calls,
			worst = stat.max, kb = stat.kb / seconds, nested = stat.nested and stat.nested / frames,
			own = stat.own / frames }
	end
	local summary = { lines = lines, seconds = seconds, fps = frames / seconds, frameMs = seconds * 1000 / frames,
		startState = run.startState, endState = State(), worst = run.worst, spikes = run.spikes,
		sinceLogin = run.sinceLogin, atLogin = run.atLogin and true or nil,
		overhead = run.overhead, overheadIn = run.overheadIn, sections = {}, total = 0, kb = 0, finished = time(),
		deep = run.deep, counts = {}, spikeOwners = { ours = run.owners, game = run.gameOwners } }
	-- (The counts a frame too, ns.ProfileCount: the perf test's idle step logs
	-- what kept the tick busy from them.)
	for name, n in pairs(counts) do summary.counts[name] = n / frames end
	for _, name in ipairs(Sorted(sections)) do
		local stat = sections[name]
		local row = Row(name, stat)
		row.children = {}
		for _, childName in ipairs(stat.children and Sorted(stat.children) or {}) do
			row.children[#row.children + 1] = Row(childName, stat.children[childName])
		end
		summary.sections[#summary.sections + 1] = row
		summary.total, summary.kb = summary.total + row.ms, summary.kb + row.kb
	end
	if run.gameFrames > 0 then
		summary.game = { addon = run.game.addon / run.gameFrames, overall = run.game.overall / run.gameFrames,
			app = run.game.app / run.gameFrames }
		-- (Each side's frames and ms a frame: the game's figure and ours. The
		-- analyzer's untimed line splits by it.)
		summary.settings = {}
		for key, s in pairs({ open = run.settingsOpen, closed = run.settingsClosed }) do
			summary.settings[key] = { frames = s.frames, game = s.frames > 0 and s.game / s.frames or nil,
				ours = s.frames > 0 and s.ours / s.frames or nil }
		end
	end
	return summary
end

-- Each Performance mode lever on (Lighter) or not, now: { [key] = true or false }.
local function LeverPaces()
	local paces = {}
	for _, lever in ipairs(ns.PERF_LEVERS or {}) do
		paces[lever.key] = ns.db and ns.db[lever.key] and true or false
	end
	return paces
end

function ns.StopProfile()
	if not run then
		return false
	end
	ns.profiling = false
	current = nil
	wipe(open)
	watcher:Hide()
	UnwrapAll()
	local lines = BuildReport()
	for _, line in ipairs(lines) do
		ns.Log("cpu", line)
	end
	ns.lastProfile = Summary(lines)
	-- (The pace each lever's loop was recorded at, "changed" when switched on the way: its card,
	-- ProfilerPage.lua DrawPerf, halved a cost already measured at Lighter. 2026-12-27.)
	local paces = LeverPaces()
	for key, lighter in pairs(paces) do
		if lighter ~= run.lighter[key] then paces[key] = "changed" end
	end
	ns.lastProfile.lighter = paces
	-- (Chat up through CineMode for a while, so the line saying it's done is seen.)
	if ns.PeekChat then ns.PeekChat(DEFAULT_CHAT_FRAME, 15) end
	if run.quiet then
		-- (Started from the Profiler page: the results are there.)
		-- (with a link to the page: ProfilerPage.lua's SetItemRef hook)
		ns.Print(ns.L["CPU recording done (%.3f ms a frame measured): see the %s page."]:format(
			ns.lastProfile.total, "|cff71d5ff|Hgarrmission:cinematic:profiler|h[" .. ns.L["Profiler"] .. "]|h|r"))
		run = nil
		return true
	end
	-- Chat: the summary, then the biggest sections.
	-- (Sub-parts and counts: the log only.)
	local inSections, rows = false, 0
	for i, line in ipairs(lines) do
		if line:find("^section: ") then
			inSections = true
		end
		local detail = line:find("^    > ") or line:find("^count ")
		if not inSections or (not detail and rows <= CHAT_ROWS) then
			print((i == 1 and "|cffe0b050Cinematic:|r " or "  ") .. line)
			if inSections then
				rows = rows + 1
			end
		end
	end
	ns.Print("the full report is open to copy, and in /cine log")
	ns.ShowText("/cine debug cpu: press Ctrl+C to copy",
		("/cine debug cpu (Cinematic %s)\n%s"):format(ns.Version(), table.concat(lines, "\n")))
	run = nil
	return true
end

-- (quiet: no report in chat or its window at the end, just ns.lastProfile;
-- deep: every ns function timed too, see WrapAll; atLogin: started by the load
-- itself, /cine profiler login: its seconds count from the first frame, not
-- from the loading screen)
function ns.StartProfile(seconds, quiet, deep, atLogin)
	if run then
		return false
	end
	wipe(sections)
	wipe(counts)
	wipe(stepNames)
	kidDepth, closedTop = 0, 0 -- (no part open yet: see kidMs)
	wipe(markDepths)
	for key, value in pairs(ns) do
		if type(value) == "function" then
			stepNames[value] = key
		end
	end
	run = {
		frames = 0, elapsed = 0, frameMs = 0, worst = 0, spikes = { [1] = 0, [5] = 0, [16] = 0 },
		game = { addon = 0, overall = 0, app = 0 }, gameFrames = 0, gameSpikes = {}, worstGap = 0,
		startState = State(), quiet = quiet, deep = deep, lighter = LeverPaces(),
		kids = {}, slow = {}, startedAt = GetTime(), sinceLogin = GetTime() - loadedAt,
		frameNow = { n = 0 }, framePrev = { n = 0 }, owners = {}, gameOwners = {}, spikeFrames = {},
		small = { n = 0, ms = 0, byName = {} },
		settingsOpen = { frames = 0, game = 0, ours = 0 }, settingsClosed = { frames = 0, game = 0, ours = 0 },
	}
	if deep then
		WrapAll()
	end
	ns.profiling = true
	run.overhead, run.overheadIn = Calibrate()
	for _, metric in ipairs(GAME_SPIKES) do
		run.gameSpikes[metric] = GameMetric("addon", metric)
	end
	run.endsAt = GetTime() + (seconds or DEFAULT_SECONDS)
	run.atLogin = atLogin and (seconds or DEFAULT_SECONDS) or nil
	run.first = true
	watcher:Show()
	if ns.ShowProfileTimer then ns.ShowProfileTimer() end -- (the dev copy's countdown: ProfilerPage.lua)
	return true
end

function ns.IsProfiling()
	return run ~= nil
end

-- Seconds left in the profile under way (nil: none), and whether it's deep.
function ns.ProfileTimeLeft()
	if not run then
		return nil
	end
	return math.max(0, run.endsAt - GetTime()), run.deep
end

ns.SetOnUpdate(watcher, function(_, elapsed)
	current = nil -- (a wrapped call that errored never finished)
	wipe(open)
	if run.first then
		-- (The first update only starts the count: the frame before was partly unmeasured.)
		run.first, run.frameMs = false, 0
		run.frameNow.n = 0
		if run.atLogin then run.endsAt = GetTime() + run.atLogin end
		return
	end
	-- The work measured since the last update: one frame's worth.
	local ms = run.frameMs
	run.frameMs = 0
	run.frames = run.frames + 1
	run.elapsed = run.elapsed + elapsed
	if ms > run.worst then
		run.worst = ms
	end
	for limit in pairs(run.spikes) do
		if ms > limit then
			run.spikes[limit] = run.spikes[limit] + 1
		end
	end
	-- The game's figures for the frame before.
	local addon = GameMetric("addon", "LastTime")
	if addon then
		-- (What no timer of ours covers in that frame: the game's figure less
		-- our measured work. Which of our windows the game's frame lines up
		-- with isn't known, so the bigger of this one and the last: a frame
		-- counted untimed only if neither covers it. The 12-03 run: the game
		-- saw 109 frames over 5 ms, our timers 12; 0.39 ms a frame untimed.)
		local covered = math.max(ms, run.prevMs or 0)
		local gap = addon - covered
		run.prevMs = ms
		if gap > 1 then
			counts["not timed: frames with over 1 ms"] = (counts["not timed: frames with over 1 ms"] or 0) + 1
			if gap > 3 then
				counts["not timed: frames with over 3 ms"] = (counts["not timed: frames with over 3 ms"] or 0) + 1
			end
			if gap > run.worstGap then run.worstGap = gap end
		end
		NoteFrameEnd(ms, addon, covered)
		-- (With our settings window open or closed, apart: open, the game
		-- counts ~0.3 ms a frame no timer can, most of it drawing our page.
		-- /cine debug perf settingsopen, runs qd880 and qc9cb, 2026-12-07.)
		local canvases = ns.shownSettingsCanvases
		local side = canvases and next(canvases) ~= nil and run.settingsOpen or run.settingsClosed
		side.frames, side.game, side.ours = side.frames + 1, side.game + addon, side.ours + ms
		if addon > 5 then
			local why = covered > 5 and "game's frame over 5 ms: ours over 5 too"
				or gap > 2.5 and "game's frame over 5 ms: half or more not timed" or "game's frame over 5 ms: ours a part"
			counts[why] = (counts[why] or 0) + 1
		end
		run.gameFrames = run.gameFrames + 1
		for _, kind in ipairs(GAME_KINDS) do
			run.game[kind] = run.game[kind] + (GameMetric(kind, "LastTime") or 0)
		end
	end
	if not addon then NoteFrameEnd(ms) end
	if GetTime() >= run.endsAt then
		ns.StopProfile()
	end
end)

-- (See wrappers: Diagnostics.lua loads first.)
-- (Each gate, as the once-a-second sweep and every wake run it: the wakes, from
-- events, were untimed. 2026-11-28 audit.)
if ns.featureGate then ns.featureGate.Sync = ns.Profiled("Feature loop gates", ns.featureGate.Sync) end
