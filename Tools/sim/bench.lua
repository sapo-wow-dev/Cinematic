-- The replay bench (Tools/sim-plan.md part 3): Cinematic run on the offline
-- stand-in (Tools/offline/wow.lua) through a scenario, frame by frame, and
-- counted: which loops run each frame and who set them, which events reach
-- which handlers, timers, reads of the game, calls into it, what's blocked,
-- and what Cinematic asked that the bench doesn't model. It counts work; it
-- doesn't time it (the stand-in isn't the game: real milliseconds come from
-- the in-game profiler).
--
-- What the game does comes from the repo's own records (Tools/sim/gamedata.lua):
-- the engine rules, each client's API docs and console settings. Every
-- behaviour below that follows one names it (RULES), and the report says
-- how far each is tested. A behaviour with no rule yet is an assumption, and
-- the report lists it with the probe that will settle it.
--
--   local Bench = dofile("Tools/sim/bench.lua")
--   local bench = Bench.New({ client = "forever" })   -- toc, fps, profile too
--   bench:Play(scenario)                               -- Tools/sim-plan.md's format
--   print(bench:Report())
-- luacheck: push ignore 111 112 113 121 122 142 143 212 431
local Bench = {}
Bench.__index = Bench
-- (The real collector and clock, kept: Cinematic is given a collectgarbage
-- whose "count" leaves out the bench's own garbage (Install), so the parts
-- its code weighs itself (the frames pass's, ns.ProfileAdd) are its alone.)
-- (Kept in a global too: this file loaded again in the same Lua would take
-- the wrapper for the real one.)
local collectgarbage, clock = rawget(_G, "BENCH_REAL_COLLECTGARBAGE") or collectgarbage, os.clock
rawset(_G, "BENCH_REAL_COLLECTGARBAGE", collectgarbage)

-- The behaviours that follow an engine rule (id), and the ones that are
-- assumptions for now (no rule says, or it's unknown), with what settles them.
local RULES = {
	visible = "all.frame.onupdate-visible-only",
	order = "all.frame.in-frame-order",
	cleu = "forever.combatlog.cleu-forbidden",
	softTarget = "forever.softtarget.cvars-protected-combat",
	secret = "forever.unitpower.mana-secret",
	cvarUpdate = "forever.cvar.cvar-update-on-change",
	cvarCase = "forever.cvar.names-any-case",
	cvarAbsent = "forever.cvar.absent-names",
	secureFlag = "forever.cvar.secure-flag",
}
-- (Done on every client whatever the rule's clients: the frame driver has no
-- other way to run frames.)
local ALWAYS = { visible = true, order = true }
local ASSUMPTIONS = {
	"retail, Classic Era: CVAR_UPDATE on every SetCVar, setting names as written, every name there (Forever's rules "
		.. "forever.cvar.* not run on them)",
	"retail, Classic Era: the frame order as Forever's (rule all.frame.in-frame-order run on Forever only)",
	"an event reaches the frames registered for it in the order they were made (no rule); the game's events "
		.. "all at the frame's start (the rule saw some at its end too)",
	"a setting written in a fight with a new value: blocked as the same value is (rule forever.cvar.secure-flag "
		.. "ran same-value writes only)",
	"Edit Mode: two preset layouts (Modern, Classic), the first active, none saved, 5 a type at most",
	"the quest log, auras (you, target, focus, pet) and your map (place, its quests, the minimap's radius) as the "
		.. "recording took them at its start, unchanged after, you not moving on it (Tools/sim/questsauras.lua); a "
		.. "recording from before 2026-12-02 has none: no quests, no auras, no map",
	"a unit's cursor (SetUnitCursorTexture) as its snapshots read it; an older recording's: none",
	"the Cooldown Manager's icons and their spells (cooldown, charges, costs, usable) as the recording took them "
		.. "at its start, unchanged after (a cooldown runs out on the bench's clock); a recording from before "
		.. "2026-12-02 has none. The action bars aren't recorded (GetActionInfo and kin: the stub, listed as asked)",
	"garbage: the stand-in's own answers and plumbing are the bench's (the game's are C); a table the game "
		.. "makes new each call is the caller's (questsauras.lua, GetNamePlates, GetMouseFoci); any other the game "
		.. "makes that the stand-in doesn't is missing",
	"time: os.clock on the bench, a ranking; a game call's own cost (C in the game) left out",
	"a game yes/no question the bench doesn't model (Is*, Has*, UnitIs*, Can*): no",
	"stand-in values: every frame not in the game's frame map at 0,0 100x20 (GetRect), the minimap at zoom 0 of "
		.. "5, the tracking menu the recording's (none in one from before 2026-12-02), your realm \"Realm\"",
	"the game's own frames: stand-ins from the frame map (the recording's, else the last calibration's), "
		.. "running none of the game's code; what that code did to them comes from the recording (shown changes, "
		.. "status bar values and colors, alpha, the global functions Cinematic hooks), so a recording without "
		.. "those lines has frames that never change",
	"calls whose caller the game wouldn't say (a secret stack, rule forever.debugstack.secret-in-hook; \"u\" "
		.. "lines): replayed as the game's; any that were Cinematic's run twice (the report counts them)",
	"Edit Mode closed all through (the recordings never open it; not recorded)",
	"a unit's friend, can-attack, player-controlled, classification and tapped-by-others: the recording's, "
		.. "else from its reaction (friend 5 and up, attackable 4 and down, enemy 3 and down) and GUID "
		.. "(Player- or Pet-: controlled), normal, not tapped",
	"frames the game made after the map was taken (a raid joined mid-recording): not stood in for",
	"nameplates: every plate built from the recording's first plate (its plateMap), at that plate's place; "
		.. "a recording without one has bare plates (a unit frame and its name text, no other parts)",
	"chat filters: run by each chat window registered for the event (the map's); with no map, by the first window",
	"IsMouseOver: the frame's rect widened by its offsets (top, bottom, left, right), the cursor divided by its "
		.. "effective scale (as Cinematic's own calls use it; no rule)",
	"a frame's Is.../Has... question the stand-in has no answer for: no (a stub answered yes: a menu never closed)",
}

local SECRET = setmetatable({}, {
	__tostring = function() return "secret" end,
	-- (Arithmetic and joining on a secret error in the game: rule forever.unitpower.mana-secret.)
	__add = function() error("attempt to perform arithmetic on a secret value", 2) end,
	__sub = function() error("attempt to perform arithmetic on a secret value", 2) end,
	__mul = function() error("attempt to perform arithmetic on a secret value", 2) end,
	__div = function() error("attempt to perform arithmetic on a secret value", 2) end,
	__concat = function() error("attempt to concatenate a secret value", 2) end,
	__lt = function() error("attempt to compare a secret value", 2) end,
	__le = function() error("attempt to compare a secret value", 2) end,
})
Bench.SECRET = SECRET

local HAS_SECRETS = { forever = true, retail = true }

-- The first place in the stack that isn't the bench, the stand-in or
-- Diagnostics.lua's loop helpers: "Frames.lua:13855".
local SKIP_SOURCE = { ["wow.lua"] = true, ["bench.lua"] = true, ["Diagnostics.lua"] = true, ["load.lua"] = true }
local function Caller()
	for level = 3, 14 do
		local info = debug.getinfo(level, "Sl")
		if not info then break end
		local file = (info.source or ""):match("([^/\\@]+)$") or "?"
		-- (A tail call's frame names no place, "=(tail call):-1": the one under it does. 2026-12-03: every
		-- ticker and NewTimer was one "timer =(tail call)" row, which hid which costs what.)
		if not SKIP_SOURCE[file] and info.what ~= "C" and info.what ~= "tail" then
			local path = (info.source or ""):gsub("^@", "")
			return path .. ":" .. tostring(info.currentline)
		end
	end
	return "?"
end

local function Add(t, key, n)
	t[key] = (t[key] or 0) + (n or 1)
end

local function ByIndex(a, b) return a._simIndex < b._simIndex end

local function Top(t, n)
	local list = {}
	for k, v in pairs(t) do list[#list + 1] = { k, v } end
	table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return tostring(a[1]) < tostring(b[1]) end)
	local out = {}
	for i = 1, math.min(n or #list, #list) do out[i] = list[i] end
	return out, #list
end

-- Game methods counted as calls into the game (a frame's look and place).
local COUNTED_METHODS = { "SetAlpha", "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetText",
	"SetFormattedText", "SetTexture", "SetAtlas", "SetVertexColor", "SetTextColor", "SetScale", "SetSize", "SetWidth",
	"SetHeight", "SetFont", "SetDesaturated", "SetIgnoreParentAlpha", "SetFontObject" }
-- A frame's reads, counted per job (not changes; the stand-in's own answers).
local FRAME_READS = { "GetPoint", "GetNumPoints", "GetCenter", "GetRect", "GetLeft", "GetRight", "GetTop",
	"GetBottom", "GetWidth", "GetHeight", "GetSize", "GetScale", "GetEffectiveScale", "GetAlpha", "GetEffectiveAlpha",
	"IsShown", "IsVisible", "IsProtected", "GetName", "GetParent", "GetObjectType", "IsObjectType", "GetRegions",
	"GetChildren", "GetNumChildren", "IsMouseOver", "GetStatusBarColor", "GetStatusBarTexture", "GetVertexColor",
	"GetTextColor", "GetText", "GetFont", "GetValue", "GetMinMaxValues", "GetTexture", "GetAtlas",
	"IsIgnoringParentAlpha", "IsForbidden", "GetFrameLevel", "GetFrameStrata" }

-- The globals as they were before the first bench in this Lua: each bench
-- after it starts from them, as the game's /reload starts from none of the
-- last session's. A bench before left its named frames in _G (GameMenuFrame,
-- the plates, Cinematic's own), and the next one's addon found those: their
-- methods counted for the bench before, not this one (determinism check,
-- 2026-12-02: MenuWindowOpen's reads 50 then 0, InCombatLockdown asked less).
local pristine
local function FreshGlobals()
	if not pristine then
		pristine = { meta = getmetatable(_G), values = {} }
		for k, v in pairs(_G) do pristine.values[k] = v end
		return
	end
	local extra = {}
	for k in pairs(_G) do
		if pristine.values[k] == nil then extra[#extra + 1] = k end
	end
	for _, k in ipairs(extra) do rawset(_G, k, nil) end
	for k, v in pairs(pristine.values) do rawset(_G, k, v) end
	setmetatable(_G, pristine.meta)
end

function Bench.New(opts)
	opts = opts or {}
	FreshGlobals()
	local self = setmetatable({}, Bench)
	self.client = opts.client or "forever"
	self.toc = opts.toc or "Cinematic.toc"
	self.fps = opts.fps or 60
	self.data = dofile("Tools/sim/gamedata.lua")(self.client)
	self.now = 1000
	self.timers, self.timerSeq = {}, 0
	self.state = { player = { combat = false, speed = 0, mounted = false }, units = {}, cursor = { 0, 0 } }
	self.plates = {}
	self.count = { onupdate = {}, onupdateFrames = 0, frames = 0, events = {}, handlers = {}, timersMade = {},
		timersFired = 0, calls = {}, reads = {}, blocked = {}, asked = {}, errors = {}, cineFrames = 0, stops = {},
		cineOff = {}, eventFrames = {}, docsLack = {}, profileCounts = {}, gameCalls = {}, gameCallsUnsure = {}, gameUnmapped = {},
		frameReads = {} }
	-- (The bench's own garbage while counting (its counts, Changes' texts):
	-- taken off each job's, which is Cinematic's alone. KB, a running total.)
	self.benchKb = 0
	-- (Its own time likewise, os.clock seconds: its counting, and the
	-- stand-in answering, which in the game is the client's C code.)
	self.benchCpu = 0
	-- Jobs (the engine map): every run of a profiled section (ns.Profiled's
	-- name) and of each entry the bench makes (a frame's OnUpdate, an event's
	-- handler, a timer), with the game calls made in it and whether they
	-- changed anything. jobs[name] = { runs, useful, calls, changes, reads,
	-- via = { [how it was set off] = runs }, frames = n, eventsBefore = { [event] = useful runs } }.
	self.jobs = {}
	self.stacks = {} -- [coroutine or "main"] = { { name, changed, via }, ... }
	self.curEvents, self.prevEvents = {}, {}
	self.counting = false
	-- (A fresh install each time: a bench before this one in the same Lua
	-- left its saved settings in the globals, and the next "login" wasn't
	-- fresh. Chance and the date fixed too: the same input, the same report.)
	rawset(_G, "CinematicDB", nil)
	rawset(_G, "CinematicCharDB", nil)
	-- opts.saved: a SavedVariables file (the dev copy's CinematicDev.lua): its
	-- CinematicDB as the saved settings instead of a fresh install, so the
	-- bench runs with the player's own (calibration: memory sim-with-saved-settings).
	-- opts.savedChar: the character's file, for CinematicCharDB.
	for _, pair in ipairs({ { opts.saved, "CinematicDB" }, { opts.savedChar, "CinematicCharDB" } }) do
		if pair[1] then
			local chunk = assert(loadfile(pair[1]))
			local env = {}
			setfenv(chunk, env)
			chunk()
			rawset(_G, pair[2], env[pair[2]])
		end
	end
	self.saved = opts.saved
	self.opts = opts
	math.randomseed(1)
	self:Install()
	return self
end

-- Jobs ---------------------------------------------------------------------------
-- A stack per coroutine (a page build yields mid-job: its jobs stay on its
-- own stack). An entry (OnUpdate, handler, timer) opens a job and closes
-- everything above it after its pcall, so an error can't leave one open.
local function Stack(self)
	local key = coroutine.running() or "main"
	local stack = self.stacks[key]
	if not stack then
		stack = {}
		self.stacks[key] = stack
	end
	return stack
end

local function Job(self, name)
	local job = self.jobs[name]
	if not job then
		-- (kbAll, cpuAll: with its parts', as the game's profiler gives a row;
		-- kb, cpu: its own. cpu in seconds of os.clock, the bench's own
		-- counting left out: a share, not the game's milliseconds.)
		job = { runs = 0, useful = 0, calls = 0, changes = 0, reads = 0, frameReads = 0, kb = 0, kbAll = 0, cpu = 0,
			cpuAll = 0, via = {}, frames = 0, lastFrame = -1, eventsBefore = {} }
		self.jobs[name] = job
	end
	return job
end

-- Opens a job; gives the depth to close back to.
-- (An entry: the bench's own frame, event or timer job. A profiled section
-- run straight from an entry is a job of its own; one run inside another
-- section is part of that one.)
function Bench:JobOpen(name, via)
	local kb0, c0 = collectgarbage("count"), clock()
	local stack = Stack(self)
	local depth = #stack
	local below = stack[depth]
	-- (Every field made here: one set after the memory was read grew the
	-- table past its first size, 0.156 KB a run counted as the job's own:
	-- every frame loop read 12 KB a second it never made, 2026-12-02.)
	local run = { name = name, changed = false, via = via or (below and below.via) or "?", entry = via ~= nil,
		parent = false, child = false, kb0 = 0, bench0 = 0, childKb = 0, c0 = 0, cpu0 = 0, childCpu = 0 }
	-- (An entry is never a part: a handler set off by a job's own SetCVar is
	-- its event's job, though its changes count for the job too.)
	if below and not run.entry then
		run.parent = (not below.entry) and below.name or nil
		if below.entry then below.child = true end
	end
	stack[depth + 1] = run
	-- (Its garbage from here: the memory now and the bench's own so far, both
	-- taken off at its close. The collector's paused while counting, Play.)
	run.kb0 = collectgarbage("count")
	self.benchKb = self.benchKb + (run.kb0 - kb0)
	run.bench0, run.childKb = self.benchKb, 0
	run.c0 = clock()
	self.benchCpu = self.benchCpu + (run.c0 - c0)
	run.cpu0 = self.benchCpu
	return depth
end

-- Closes every job above depth, each counted as one run.
function Bench:JobClose(depth)
	local kbNow, cNow = collectgarbage("count"), clock()
	local stack = Stack(self)
	for k = #stack, depth + 1, -1 do
		local run = stack[k]
		stack[k] = nil
		-- (Cinematic's garbage in it: all made while it was open, less the
		-- bench's own and its parts' (their own rows); its whole given up to
		-- the one below, as a part's. Its time likewise.)
		local whole = math.max(0, (kbNow - (run.kb0 or kbNow)) - (self.benchKb - (run.bench0 or self.benchKb)))
		local wholeCpu = math.max(0, (cNow - (run.c0 or cNow)) - (self.benchCpu - (run.cpu0 or self.benchCpu)))
		local below = stack[k - 1]
		if below then
			below.childKb = (below.childKb or 0) + whole
			below.childCpu = (below.childCpu or 0) + wholeCpu
		end
		if self.counting then
			local job = Job(self, run.name)
			job.kb = job.kb + math.max(0, whole - (run.childKb or 0))
			job.kbAll = job.kbAll + whole
			job.cpu = job.cpu + math.max(0, wholeCpu - (run.childCpu or 0))
			job.cpuAll = job.cpuAll + wholeCpu
			job.runs = job.runs + 1
			job.via[run.via] = (job.via[run.via] or 0) + 1
			job.entry = run.entry
			if run.child then job.withChild = (job.withChild or 0) + 1 end
			if run.parent then
				job.parents = job.parents or {}
				job.parents[run.parent] = (job.parents[run.parent] or 0) + 1
			end
			if job.lastFrame ~= self.count.frames then
				job.lastFrame = self.count.frames
				job.frames = job.frames + 1
			end
			if run.changed then
				job.useful = job.useful + 1
				-- (Streaks: changing in frame after frame, as a fade does, or
				-- once now and then.)
				local frame = self.count.frames
				if job.lastUseful ~= frame then
					if job.lastUseful ~= frame - 1 then job.streaks = (job.streaks or 0) + 1 end
					job.lastUseful = frame
					job.usefulFrames = (job.usefulFrames or 0) + 1
				end
				-- (What came just before a run that changed something: the
				-- events of this frame and the one before.)
				for event in pairs(self.curEvents) do job.eventsBefore[event] = (job.eventsBefore[event] or 0) + 1 end
				for event in pairs(self.prevEvents) do
					if not self.curEvents[event] then job.eventsBefore[event] = (job.eventsBefore[event] or 0) + 1 end
				end
			end
		end
	end
	-- (Its own counting: the bench's, not the jobs below's.)
	self.benchKb = self.benchKb + (collectgarbage("count") - kbNow)
	self.benchCpu = self.benchCpu + (clock() - cNow)
end

-- A call into the game made now: counted on the job running, and a change
-- marks every job open (the change is theirs too).
-- (kind: the method, SetFont...: counted on every job open, each once, as
-- callsAll[kind], for the game's cost of it inside each row (the game's
-- profiler times a row with its parts' and the C calls made in it:
-- Tools/sim/callcost.lua, Bench:JobRows estMs).)
local function CreditAll(self, stack, field, kind)
	local seen = self.creditSeen or {}
	self.creditSeen = seen
	for k = 1, #stack do
		local name = stack[k].name
		if not seen[name] then
			seen[name] = true
			local job = Job(self, name)
			if kind then
				local t = job[field]
				if not t then
					t = {}
					job[field] = t
				end
				t[kind] = (t[kind] or 0) + 1
			else
				job[field] = (job[field] or 0) + 1
			end
		end
	end
	for k = 1, #stack do seen[stack[k].name] = nil end
end
Bench.CreditAll = CreditAll

function Bench:JobCall(changed, kind)
	if not self.counting then return end
	local stack = Stack(self)
	local top = stack[#stack]
	if not top then return end
	local job = Job(self, top.name)
	job.calls = job.calls + 1
	if kind then CreditAll(self, stack, "callsAll", kind) end
	if changed then
		job.changes = job.changes + 1
		for k = 1, #stack do stack[k].changed = true end
	end
end

-- One of Cinematic's hooks run after the function it's on (hooksecurefunc):
-- a job of its own, "hook <method> <file>:<line>". Set off by the game's own
-- call (via: "game call <name>", replayed, Bench:GameCall) it's an entry of
-- its own; by Cinematic's own call, a part of the job making it. Untimed
-- hooks did their work unseen, outside every job (2026-12-02: 0.23 ms a
-- frame the game counted that no row of ours showed).
function Bench:RunPost(h, post, via, ...)
	if not self.counting or (not via and self.wrapped and self.wrapped[post]) then return post(...) end
	local depth = self:JobOpen(h.labels[post] or ("hook " .. tostring(h.name)), via)
	local ok, err = pcall(post, ...)
	self:JobClose(depth)
	if not ok then error(err, 0) end
end

-- A frame's own read (its points, place, size, alpha, shown...): counted on
-- the job running, apart from the game's functions (reads). The Shoulder Cam
-- follower's anchor reads were all it did standing still, and the bench
-- couldn't see them (2026-12-02).
function Bench:JobFrameRead(name)
	if not self.counting or self.gameCall then return end
	local stack = Stack(self)
	local top = stack[#stack]
	if not top then return end
	local kb0, c0 = collectgarbage("count"), clock()
	Add(self.count.frameReads, name)
	local job = Job(self, top.name)
	job.frameReads = job.frameReads + 1
	CreditAll(self, stack, "frameReadsAll")
	self.benchKb = self.benchKb + (collectgarbage("count") - kb0)
	self.benchCpu = self.benchCpu + (clock() - c0)
end

-- One run of a part timed by the code itself (ns.ProfileAdd(name, ms, kb)):
-- counted under its name, set off as the job running it was; no change of
-- its own known. Its garbage the code's own measure where it gives one (the
-- frames pass's parts: collectgarbage("count") around each, the bench's own
-- left out, Install), else none; it stays in its job's too, as in the game.
function Bench:JobCount(name, kb)
	local kb0, c0 = collectgarbage("count"), clock()
	local stack = Stack(self)
	local top = stack[#stack]
	local job = Job(self, name)
	local via = top and top.via or "?"
	if type(kb) == "number" and kb > 0 then
		job.kb = job.kb + kb
		job.kbAll = job.kbAll + kb
		job.codeKb = true
	end
	job.runs = job.runs + 1
	job.via[via] = (job.via[via] or 0) + 1
	if job.lastFrame ~= self.count.frames then
		job.lastFrame = self.count.frames
		job.frames = job.frames + 1
	end
	if top and not top.entry then
		job.parents = job.parents or {}
		job.parents[top.name] = (job.parents[top.name] or 0) + 1
	end
	self.benchKb = self.benchKb + (collectgarbage("count") - kb0)
	self.benchCpu = self.benchCpu + (clock() - c0)
end

function Bench:JobRead()
	if not self.counting then return end
	local stack = Stack(self)
	local top = stack[#stack]
	if top then
		local job = Job(self, top.name)
		job.reads = job.reads + 1
		CreditAll(self, stack, "readsAll")
	end
end

-- Does this call change what the frame shows? Its value against the last one
-- set by the same call (Show, Hide and SetShown are one "shown"; a SetPoint
-- after ClearAllPoints putting back the same point changes nothing).
local function Text(v)
	if type(v) == "number" then return ("%.3f"):format(v) end
	return tostring(v)
end
local function Changes(f, method, ...)
	local set = rawget(f, "_simSet")
	if not set then
		set = {}
		rawset(f, "_simSet", set)
	end
	local key, value
	if method == "Show" or method == "Hide" or method == "SetShown" then
		key = "shown"
		if method == "SetShown" then value = tostring(not not (...)) else value = tostring(method == "Show") end
	elseif method == "ClearAllPoints" then
		local cleared = {}
		for k, v in pairs(set) do
			if k:find("^SetPoint:") then
				cleared[k], set[k] = v, nil
			end
		end
		rawset(f, "_simCleared", cleared)
		return false -- (a change only if what's set after differs)
	else
		local parts = {}
		for i = 1, select("#", ...) do parts[i] = Text((select(i, ...))) end
		if method == "SetPoint" then
			key = "SetPoint:" .. tostring((...))
		else
			key = method
		end
		value = table.concat(parts, ",")
	end
	local was = set[key]
	if was == nil then
		local cleared = rawget(f, "_simCleared")
		was = cleared and cleared[key]
	end
	set[key] = value
	return was ~= value
end
Bench.Changes = Changes

-- Everything the game gives, put in place before Cinematic's files load (they
-- keep their own copies: local GetTime = GetTime).
function Bench:Install()
	local bench = self
	local data = self.data
	local count = self.count
	local frameIndex = 0
	local byEvent = {} -- event -> { frame -> true }
	local allEvents = {} -- frame -> true (RegisterAllEvents)
	local onUpdates = {} -- frame -> true
	local sorted = {} -- (cached sorted lists, dropped on a change)
	self.byEvent, self.allEvents, self.onUpdates, self.sorted = byEvent, allEvents, onUpdates, sorted

	-- (A modelled game function's own garbage answering is the bench's too,
	-- and its time: the game answers in its C code.)
	local function Own(kb0, c0, ...)
		bench.benchKb = bench.benchKb + (collectgarbage("count") - kb0)
		bench.benchCpu = bench.benchCpu + (clock() - c0)
		return ...
	end
	-- (Its time only: a fresh table the game hands back is the caller's
	-- garbage, as in the game.)
	local function OwnTime(c0, ...)
		bench.benchCpu = bench.benchCpu + (clock() - c0)
		return ...
	end
	bench.Own, bench.OwnTime = Own, OwnTime
	-- fresh: the game's answer is a new table each call (C_QuestLog.GetInfo,
	-- C_NamePlate.GetNamePlates, an aura's data): the stand-in's copy, made
	-- the same, counted as the caller's garbage. The bench took every answer
	-- as its own, and Cinematic's garbage from them never showed (2026-12-02).
	local function Read(name, fn, fresh)
		return function(...)
			if not bench.counting then return fn(...) end
			local kb0, c0 = collectgarbage("count"), clock()
			Add(count.reads, name)
			bench:JobRead()
			bench.benchKb = bench.benchKb + (collectgarbage("count") - kb0)
			if fresh then return OwnTime(c0, fn(...)) end
			return Own(collectgarbage("count"), c0, fn(...))
		end
	end
	bench.Read = Read
	-- The Stub audit (opts.stubAudit; Tools/sim/coverage.lua --stubs): where
	-- the stand-in's catch-all stub, a table and so truthy, answered while
	-- counting, by name, with the code that asked. Each answer is a named
	-- copy of the stub ("C_X.Foo().bar"), acting as the stub does, so reads
	-- and calls made on it are noted down the chain. The bench's blanket "no"
	-- to a yes/no question (Is*, Has*, Can*) is noted too ("UnitIsAFK() -> no"):
	-- a guess as well. 2026-12-03: GetRaidTargetIndex had no stand-in, the
	-- stub answered "marked" for every unit and Plates refresh step ran 33x
	-- the game's; no list said so.
	-- stubAudit = { counts = { [path] = n }, sites = { [path] = { [file:line] = n } }, proxies, isProxy }
	if bench.opts.stubAudit then
		bench.stubAudit = { counts = {}, sites = {}, proxies = {}, isProxy = setmetatable({}, { __mode = "k" }) }
	end
	local audit = bench.stubAudit
	local function Note(path)
		if not bench.counting then return end
		local n = (audit.counts[path] or 0) + 1
		audit.counts[path] = n
		-- (The asking code's place: the first few answers only, its cost.)
		if n <= 40 then
			local sites = audit.sites[path]
			if not sites then sites = {} audit.sites[path] = sites end
			local site = Caller()
			sites[site] = (sites[site] or 0) + 1
		end
	end
	local function Named(path, depth)
		local proxy = audit.proxies[path]
		if proxy then return proxy end
		local Stub = bench.wow.Stub
		local meta = {}
		for k, v in pairs(getmetatable(Stub)) do meta[k] = v end
		meta.__index = function(_, field)
			-- (The stand-in's own plain answers on the stub: IsShown false, GetLeft 0.)
			local own = rawget(Stub, field)
			if own then return own end
			local sub = path .. "." .. tostring(field)
			Note(sub)
			if type(field) ~= "string" or depth >= 5 then return Stub end
			return Named(sub, depth + 1)
		end
		meta.__call = function()
			local sub = path .. "()"
			Note(sub)
			if depth >= 5 then return Stub end
			return Named(sub, depth + 1)
		end
		proxy = setmetatable({}, meta)
		audit.proxies[path] = proxy
		audit.isProxy[proxy] = true
		return proxy
	end
	-- The stub for a name asked (a global, "C_X.Foo"): itself, or with the
	-- audit on, its named copy, noted (quiet: only what's done with it, as
	-- for a frame's method the stand-in lacks, read only to be called).
	function bench.StubFor(path, quiet)
		if not audit then return bench.wow.Stub end
		if not quiet then Note(path) end
		return Named(path, 1)
	end
	-- The bench's "no" for a yes/no question, noted with the audit on.
	local noNamed = {}
	function bench.NoFor(path, no)
		if not audit then return no end
		local fn = noNamed[path]
		if not fn then
			fn = function()
				Note(path .. "() -> no")
				return false
			end
			noNamed[path] = fn
		end
		return fn
	end
	-- Whether a value is the stub (or a named copy of it).
	function bench.IsStub(v)
		return v == bench.wow.Stub or (audit ~= nil and audit.isProxy[v] == true)
	end
	-- A game table modelled in part: the rest answered by the stand-in's
	-- stub, and listed as asked, not modelled ("C_EditMode.ConvertStringToLayoutInfo").
	local function Partial(name, t)
		return setmetatable(t, { __index = function(_, key)
			if bench.counting then Add(count.asked, name .. "." .. tostring(key)) end
			local stub = bench.StubFor(name .. "." .. tostring(key)) -- (not a tail call: the asker's place kept)
			return stub
		end })
	end
	local function Value(v)
		if v == "?" then return SECRET end
		return v
	end
	local function Unit(unit)
		return type(unit) == "string" and bench.state.units[unit] or nil
	end

	local onInstall = function(wow, ns)
		bench.wow = wow
		-- (A buff row's anchors, a number as the game's: the stub's table broke Style/UnitAuraLift.lua's compare once the
		-- saved settings had a Class theme on, 2026-12-30.)
		rawset(wow.Stub, "GetNumPoints", function() return 0 end)
		-- (Nil on a frame without them, as in the game; the stub said yes: a
		-- plate just gone kept a unit frame, and every faded frame had Status
		-- Bars' drift function, 9.69 calls a frame. 2026-12-12.)
		wow.absent = { UnitFrame = true, CinematicDrift = true }
		-- Every ns.Profiled section a job of its own: caught as Profiler.lua
		-- makes ns.Profiled (the metatable goes once loaded, below).
		if type(ns) == "table" then
			bench.localNames = {}
			bench.wrapped = setmetatable({}, { __mode = "k" })
			setmetatable(ns, { __newindex = function(t, key, value)
				-- (ns.ProfileName(fn, name): the names the profiler gives local
				-- functions run as tick steps; kept for the steps' jobs.)
				if key == "ProfileName" and type(value) == "function" then
					local realName = value
					value = function(fn, name)
						bench.localNames[fn] = name
						return realName(fn, name)
					end
				end
				if key == "Profiled" and type(value) == "function" then
					local real = value
					value = function(name, fn)
						local wrapped = real(name, fn)
						-- (Closed by a function made once: a closure made each call was
						-- garbage counted as the section's own.)
						local label = tostring(name)
						local function Close(depth, ...)
							bench:JobClose(depth)
							return ...
						end
						local mine = function(...)
							if not bench.counting then return wrapped(...) end
							return Close(bench:JobOpen(label), wrapped(...))
						end
						bench.wrapped[mine] = label -- (a hook's job is then named by it)
						return mine
					end
				end
				rawset(t, key, value)
			end })
		end
		local M = wow.Methods
		-- (A frame the stand-in doesn't have is its stub, whose parent was the
		-- stub again: a walk up the parents never ended. In the game it ends.)
		rawset(wow.Stub, "GetParent", function() return nil end)
		-- (A game frame the stand-in doesn't model, TargetFrame's parts say,
		-- answered its place and scale with the stub itself, a table: Shoulder
		-- Cam's format of them errored till the safety stop, calibration
		-- 2026-12-01. Numbers now, as the stand-in's own frames give: listed
		-- with the stand-in values in ASSUMPTIONS.)
		for _, name in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom", "GetWidth", "GetHeight" }) do
			rawset(wow.Stub, name, function() return 0 end)
		end
		for _, name in ipairs({ "GetScale", "GetEffectiveScale", "GetAlpha", "GetEffectiveAlpha" }) do
			rawset(wow.Stub, name, function() return 1 end)
		end
		-- The game's bit library (32-bit, as WoW's): the stand-in has none and
		-- combat text's school masks errored on every UNIT_COMBAT (calibration
		-- 2026-12-01, quest minute).
		if rawget(_G, "bit") == nil then
			local function Op(a, b, f)
				a, b = (tonumber(a) or 0) % 4294967296, (tonumber(b) or 0) % 4294967296
				local r, p = 0, 1
				for _ = 1, 32 do
					local x, y = a % 2, b % 2
					if f(x, y) then r = r + p end
					a, b, p = (a - x) / 2, (b - y) / 2, p * 2
				end
				return r
			end
			rawset(_G, "bit", {
				band = function(a, b, ...)
					local r = Op(a, b, function(x, y) return x == 1 and y == 1 end)
					if ... then return _G.bit.band(r, ...) end
					return r
				end,
				bor = function(a, b, ...)
					local r = Op(a, b, function(x, y) return x == 1 or y == 1 end)
					if ... then return _G.bit.bor(r, ...) end
					return r
				end,
				bxor = function(a, b) return Op(a, b, function(x, y) return x ~= y end) end,
				bnot = function(a) return 4294967295 - (tonumber(a) or 0) % 4294967296 end,
				lshift = function(a, n) return ((tonumber(a) or 0) * 2 ^ n) % 4294967296 end,
				rshift = function(a, n) return math.floor(((tonumber(a) or 0) % 4294967296) / 2 ^ n) end,
			})
		end
		-- Frames: where each was made, in order.
		local create = _G.CreateFrame
		_G.CreateFrame = function(...)
			local frame = create(...)
			frameIndex = frameIndex + 1
			rawset(frame, "_simIndex", frameIndex)
			rawset(frame, "_simMade", Caller())
			-- (The game's plate template, made by Cinematic for its own copy of a
			-- plate: its parts from the recording's plate, the game's layout
			-- methods. Without them the copy never built, and PlateLayout.lua made
			-- a new one on each measure: 6601 frames in the turning minute.)
			local template = select(4, ...)
			if type(template) == "string" and template:find("NamePlateUnitFrameTemplate", 1, true) then
				if bench:BuildPlate(frame, nil, "UnitFrame") then bench:GivePlateMethods(frame) end
			end
			return frame
		end
		-- Scripts: OnUpdate frames tracked.
		local setScript, hookScript = M.SetScript, M.HookScript
		M.SetScript = function(f, script, fn)
			setScript(f, script, fn)
			if script == "OnUpdate" then
				onUpdates[f] = fn and true or nil
				sorted.onUpdate = nil
			end
		end
		M.HookScript = function(f, script, fn)
			hookScript(f, script, fn)
			if script == "OnUpdate" then
				onUpdates[f] = true
				sorted.onUpdate = nil
			end
		end
		-- Events: by name, with unit filters, all events; the combat log on
		-- Forever forbidden (rule forever.combatlog.cleu-forbidden).
		local function Unregister(f, event)
			if byEvent[event] then byEvent[event][f] = nil end
			sorted[event] = nil
		end
		local function Register(f, event, filter)
			if event == "COMBAT_LOG_EVENT_UNFILTERED" and data.Rule(RULES.cleu) then
				Add(count.blocked, RULES.cleu .. " (RegisterEvent COMBAT_LOG_EVENT_UNFILTERED, " .. Caller() .. ")")
				return
			end
			if data.HasEvent(event) == false then
				error(("Attempt to register unknown event \"%s\""):format(tostring(event)), 3)
			end
			byEvent[event] = byEvent[event] or {}
			byEvent[event][f] = filter or true
			f._events[event] = filter or true
			sorted[event] = nil
			-- (Where it was asked for, for Tools/sim/inert.lua: who keeps an event.)
			local at = rawget(f, "_simRegAt")
			if not at then
				at = {}
				rawset(f, "_simRegAt", at)
			end
			at[event] = Caller()
		end
		M.RegisterEvent = function(f, event) Register(f, event) end
		M.RegisterUnitEvent = function(f, event, ...)
			local units = {}
			for i = 1, select("#", ...) do
				local unit = select(i, ...)
				if unit then units[unit] = true end
			end
			Register(f, event, next(units) and units or nil)
		end
		M.UnregisterEvent = function(f, event)
			f._events[event] = nil
			Unregister(f, event)
		end
		M.UnregisterAllEvents = function(f)
			for event in pairs(f._events) do Unregister(f, event) end
			f._events = {}
			allEvents[f] = nil
			sorted.all = nil
		end
		M.RegisterAllEvents = function(f)
			allEvents[f] = true
			sorted.all = nil
		end
		M.IsEventRegistered = function(f, event) return f._events[event] ~= nil or allEvents[f] == true end
		-- A frame's alpha, kept, and the place and scale the game's frames had
		-- (their map's rect): the stand-in had none, every frame read alpha 1
		-- and sat at 0,0, so a faded frame read as put back by something else
		-- on every pass and no hover could land.
		M.SetAlpha = function(f, alpha)
			if alpha ~= SECRET then alpha = tonumber(alpha) or 1 end
			rawset(f, "_alpha", alpha)
		end
		M.GetAlpha = function(f)
			local alpha = rawget(f, "_alpha")
			if alpha == nil then return 1 end
			return alpha
		end
		M.GetEffectiveAlpha = function(f)
			local alpha = 1
			while type(f) == "table" and rawget(f, "_children") do
				local own = rawget(f, "_alpha")
				if own == SECRET then return SECRET end
				alpha = alpha * (own or 1)
				f = rawget(f, "_parent")
			end
			return alpha
		end
		local function Rect(f)
			return rawget(f, "_rect")
		end
		M.GetRect = function(f)
			local r = Rect(f)
			if r then return r[1], r[2], r[3], r[4] end
			return 0, 0, 100, 20
		end
		M.GetLeft = function(f) local r = Rect(f) return r and r[1] or 0 end
		M.GetBottom = function(f) local r = Rect(f) return r and r[2] or 0 end
		M.GetRight = function(f) local r = Rect(f) return r and r[1] + r[3] or 100 end
		M.GetTop = function(f) local r = Rect(f) return r and r[2] + r[4] or 20 end
		M.GetWidth = function(f) local r = Rect(f) return r and r[3] or 100 end
		M.GetHeight = function(f) local r = Rect(f) return r and r[4] or 20 end
		M.GetSize = function(f) return M.GetWidth(f), M.GetHeight(f) end
		M.GetCenter = function(f)
			local r = Rect(f)
			if r then return r[1] + r[3] / 2, r[2] + r[4] / 2 end
			return 50, 10
		end
		M.GetEffectiveScale = function(f) return rawget(f, "_scale") or 1 end
		-- A status bar's color and range, kept (the game's bars start from the
		-- map's): the stand-in had none, its stub tables came back and
		-- Cinematic's bar hooks failed comparing them (Style/UnitStyle.lua
		-- DressFrame's power color). A bar never colored reads white, as a new
		-- one does in the game (no rule: not checked).
		M.SetStatusBarColor = function(f, r, g, b, a)
			rawset(f, "_barColor", { r, g, b, a == nil and 1 or a })
		end
		M.GetStatusBarColor = function(f)
			local c = rawget(f, "_barColor")
			if c then return c[1], c[2], c[3], c[4] end
			return 1, 1, 1, 1
		end
		-- A game status bar's fill texture (engine rule secrets-combat, the
		-- clip on bar:GetStatusBarTexture(): the game's bars have one). The
		-- stand-in had none: the stub came back, its GetVertexColor read no
		-- color and Style/UnitStyle.lua's bar dress stopped where the game's
		-- goes on (Stub audit, 2026-12-03, 4.4 a frame on the quest minute).
		-- Cinematic's own bars get one once given a texture; before that the
		-- stub as before (not known).
		M.SetStatusBarTexture = function(f)
			if not rawget(f, "_barTexture") then rawset(f, "_barTexture", M.CreateTexture(f)) end
		end
		M.GetStatusBarTexture = function(f)
			local t = rawget(f, "_barTexture")
			if t then return t end
			if rawget(f, "_kind") == "StatusBar" and rawget(f, "_gamePath") then
				M.SetStatusBarTexture(f)
				return rawget(f, "_barTexture")
			end
			return bench.StubFor("frame:GetStatusBarTexture()", true)
		end
		-- (Whether a frame ignores its parent's alpha, kept as set: the
		-- stand-in had no IsIgnoringParentAlpha, and the bench's blanket no
		-- answered false after Cinematic set it true (Effects.lua's kept
		-- marker, Frames.lua; 0.8 a frame on the turning minute, Stub audit
		-- 2026-12-03). Unset: false, a new frame's.)
		M.SetIgnoreParentAlpha = function(f, on) rawset(f, "_ignoreParentAlpha", on and true or false) end
		M.IsIgnoringParentAlpha = function(f) return rawget(f, "_ignoreParentAlpha") == true end
		-- (A region's color, kept as set and read back. Unset: white, the
		-- stand-in's as before.)
		M.SetVertexColor = function(f, r, g, b, a)
			rawset(f, "_vertex", { r, g, b, a == nil and 1 or a })
		end
		M.GetVertexColor = function(f)
			local c = rawget(f, "_vertex")
			if c then return c[1], c[2], c[3], c[4] end
			return 1, 1, 1, 1
		end
		-- (A message frame's fade, kept: the stub's GetFadeDuration turned
		-- UI/Chat.lua's copy end time into 0, every lines-only copy over the
		-- moment it showed, qb5c4. Unset: 3 s fade, 10 s visible, not
		-- checked against the game's.)
		M.SetFadeDuration = function(f, seconds) rawset(f, "_fadeDuration", seconds) end
		M.GetFadeDuration = function(f) return rawget(f, "_fadeDuration") or 3 end
		M.SetTimeVisible = function(f, seconds) rawset(f, "_timeVisible", seconds) end
		M.GetTimeVisible = function(f) return rawget(f, "_timeVisible") or 10 end
		M.SetMinMaxValues = function(f, low, high) rawset(f, "_range", { low, high }) end
		M.GetMinMaxValues = function(f)
			local r = rawget(f, "_range")
			if r then return r[1], r[2] end
			return 0, 1
		end
		M.IsMouseEnabled = function(f) return rawget(f, "_mouse") == true end
		-- (Motion as the recorded mouse state: the recording keeps IsMouseEnabled only. Frames.lua
		-- IsIconNear asks motion first since 986808b0, 100+ times a frame in a recording.)
		M.IsMouseMotionEnabled = function(f) return rawget(f, "_mouse") == true end
		-- (The mouse over its rect, offsets widening it as the game's do:
		-- top, bottom, left, right. The cursor is in screen units: divided by
		-- the frame's effective scale.)
		M.IsMouseOver = function(f, top, bottom, left, right)
			local r = Rect(f)
			if not r then return false end
			local scale = rawget(f, "_scale") or 1
			local x, y = bench.state.cursor[1] or 0, bench.state.cursor[2] or 0
			x, y = (tonumber(x) or 0) / scale, (tonumber(y) or 0) / scale
			return x >= r[1] + (left or 0) and x <= r[1] + r[3] + (right or 0)
				and y >= r[2] + (bottom or 0) and y <= r[2] + r[4] + (top or 0)
		end
		-- A texture's file and atlas, kept: the stand-in's GetTexture said nil
		-- and its GetAtlas was the stub, so what SetUnitCursorTexture puts on
		-- a texture (the quest giver look, Visions/QuestGlow.lua) never read
		-- back. SetTexture(nil) clears both; a file set drops the atlas.
		M.SetTexture = function(f, file)
			rawset(f, "_texture", file)
			rawset(f, "_atlas", nil)
		end
		M.GetTexture = function(f) return rawget(f, "_texture") end
		M.SetAtlas = function(f, atlas)
			rawset(f, "_atlas", atlas)
			rawset(f, "_texture", nil)
		end
		M.GetAtlas = function(f) return rawget(f, "_atlas") end
		-- A frame's points, kept as the game keeps them (the stand-in had none:
		-- GetNumPoints 0 always, so Cinematic's copy of a plate never counted as
		-- laid out and its anchor reads never read). SetPoint's short forms filled
		-- in as the game does: no relative frame = the parent, no relative point
		-- = the same point. A point set again replaces its own.
		local function Points(f)
			local list = rawget(f, "_simPoints")
			if not list then
				list = {}
				rawset(f, "_simPoints", list)
			end
			return list
		end
		M.SetPoint = function(f, point, a, b, c, d)
			local rel, relPoint, x, y
			if type(a) == "number" or a == nil then
				rel, relPoint, x, y = rawget(f, "_parent"), point, a or 0, b or 0
			elseif type(b) == "number" or b == nil then
				rel, relPoint, x, y = a, point, b or 0, c or 0
			else
				rel, relPoint, x, y = a, b, c or 0, d or 0
			end
			if type(rel) == "string" then rel = _G[rel] end
			local list = Points(f)
			local at
			for i = 1, #list do if list[i][1] == point then at = list[i] break end end
			if not at then
				at = {}
				list[#list + 1] = at
			end
			at[1], at[2], at[3], at[4], at[5] = point, rel, relPoint, x, y
		end
		M.ClearAllPoints = function(f)
			local list = rawget(f, "_simPoints")
			if list then for i = #list, 1, -1 do list[i] = nil end end
		end
		M.SetAllPoints = function(f, rel)
			M.ClearAllPoints(f)
			M.SetPoint(f, "TOPLEFT", rel or rawget(f, "_parent"), "TOPLEFT", 0, 0)
			M.SetPoint(f, "BOTTOMRIGHT", rel or rawget(f, "_parent"), "BOTTOMRIGHT", 0, 0)
		end
		M.GetNumPoints = function(f)
			local list = rawget(f, "_simPoints")
			return list and #list or 0
		end
		M.GetPoint = function(f, i)
			local list = rawget(f, "_simPoints")
			local at = list and list[i or 1]
			if at then return at[1], at[2], at[3], at[4], at[5] end
		end
		-- Calls into the game, counted while playing. (Not the game's own,
		-- replayed from the recording: bench.gameCall.)
		-- (The stand-in's own work doing it is the bench's: the game's is C.)
		for _, name in ipairs(COUNTED_METHODS) do
			local was = rawget(M, name)
			M[name] = function(f, ...)
				if not bench.counting or bench.gameCall then
					if was then return was(f, ...) end
					return
				end
				local kb0, c0 = collectgarbage("count"), clock()
				Add(count.calls, name)
				bench:JobCall(Changes(f, name, ...), name)
				bench.benchKb = bench.benchKb + (collectgarbage("count") - kb0)
				bench.benchCpu = bench.benchCpu + (clock() - c0)
				if was then return Own(collectgarbage("count"), clock(), was(f, ...)) end
			end
		end
		bench.wrappedMethods = {}
		for _, name in ipairs(COUNTED_METHODS) do bench.wrappedMethods[name] = true end
		-- A frame's own reads, counted per job (Bench:JobFrameRead).
		-- (The stand-in's own garbage answering (its tables for GetChildren,
		-- GetRegions, points...) is the bench's: the game's answers make none
		-- of Cinematic's. Plate parts keeper read 10x the game's garbage.)
		for _, name in ipairs(FRAME_READS) do
			local was = rawget(M, name)
			if was then
				bench.wrappedMethods[name] = true
				M[name] = function(f, ...)
					if not bench.counting then return was(f, ...) end
					bench:JobFrameRead(name)
					return Own(collectgarbage("count"), clock(), was(f, ...))
				end
			end
		end
		-- What Cinematic asks that the bench doesn't model: the stand-in's stub.
		local mt = getmetatable(_G)
		local index = mt.__index
		-- (A yes/no question of the game's the bench doesn't model, UnitIsAFK,
		-- IsMounted's kin: no, as for frames below. The stub counted as yes:
		-- UnitIsAFK started the AFK camera the moment a replay began and held
		-- the director stepping every frame, calibration 2026-12-01.)
		local no = function() return false end
		mt.__index = function(t, key)
			local v = index(t, key)
			-- (Cinematic's own globals (CinematicRuleEditor, made as the rule
			-- editor first opens, UI/RuleEditor.lua): none till its code makes
			-- them, as in the game. The stub was every one, 12.9 a frame on the
			-- turning minute: Stub audit, 2026-12-03.)
			if v == wow.Stub and type(key) == "string" and key:find("^Cinematic") then return nil end
			if v == wow.Stub then
				if bench.counting then Add(count.asked, key) end
				if type(key) == "string" and (key:find("^Is%u") or key:find("^Has%u") or key:find("^UnitIs%u")
					or key:find("^UnitHas%u") or key:find("^Can%u") or key:find("^UnitCan%u")) then
					return bench.NoFor(key, no)
				end
				local stub = bench.StubFor(key) -- (not a tail call: the asker's place kept)
				return stub
			end
			return v
		end

		-- (The game's stack text, for the error handlers: without it an
		-- error inside one became "error in error handling" and the real one was lost.)
		_G.debugstack = function(level) return debug.traceback("", (level or 1) + 1) end

		-- The clock and timers.
		-- The game's Enum tables, from this client's API docs (the stand-in has
		-- none: Enum was its stub, and a loop over Enum.PlayerInteractionType
		-- errored on number keys, quest-solo 2026-12-01).
		if data.docs and next(data.docs.enums) then
			local enum = {}
			for name, values in pairs(data.docs.enums) do enum[name] = values end
			rawset(_G, "Enum", enum)
		end
		-- The quest log, auras and unit cursors: the recording's
		-- (Tools/sim/questsauras.lua); none in an older one.
		dofile("Tools/sim/questsauras.lua")(bench, Read, Partial)
		-- In the world (a replay is always after login).
		_G.IsLoggedIn = function() return true end
		_G.GetTime = function() return bench.now end
		_G.GetTimePreciseSec = function() return bench.now end
		_G.debugprofilestop = function() return bench.now * 1000 end
		_G.time = function() return 1764000000 + math.floor(bench.now) end
		_G.date = function(fmt, t) return os.date(fmt, t or (1764000000 + math.floor(bench.now))) end
		local function Timer(delay, fn, every, times)
			bench.timerSeq = bench.timerSeq + 1
			local t = { at = bench.now + math.max(delay or 0, 0), fn = fn, every = every, times = times,
				seq = bench.timerSeq, made = Caller() }
			function t.Cancel(timer) timer.cancelled = true end
			function t.IsCancelled(timer) return timer.cancelled == true end
			bench.timers[#bench.timers + 1] = t
			if bench.counting then Add(count.timersMade, (every and "ticker " or "timer ") .. t.made) end
			return t
		end
		-- (The game's C_Timer is C (its API docs): the stand-in's timer, its
		-- closures and the caller lookup are the bench's garbage, not the
		-- caller's. Counted as Cinematic's, Enemies in yd fade read 1.35 KB a
		-- call against the game's 0.47, its C_Timer.After every look, 2026-12-02.)
		local function Quiet(fn)
			return function(...)
				if not bench.counting then
					local made = fn(...) -- (not a tail call: Caller sees who asked)
					return made
				end
				return Own(collectgarbage("count"), clock(), fn(...))
			end
		end
		_G.C_Timer = {
			After = Quiet(function(delay, fn) Timer(delay, fn) end),
			-- (Not tail calls: Caller names who made the timer.)
			NewTimer = Quiet(function(delay, fn)
				local t = Timer(delay, fn)
				return t
			end),
			NewTicker = Quiet(function(every, fn, times)
				local t = Timer(every, fn, every, times)
				return t
			end),
		}

		-- Game settings: a store over the console's defaults (Tools/engine/api/<client>-cvars.txt),
		-- names in any case (RULES.cvarCase); a setting the client's list doesn't
		-- have reads nil and takes nothing (RULES.cvarAbsent); CVAR_UPDATE only
		-- when the value changes (RULES.cvarUpdate). With no list: every name is
		-- there, "0" by default (said missing in the report).
		local cvars = {}
		bench.cvars = cvars
		-- (opts.cvars: the player's own values, { name = value }, over the
		-- console's defaults: the calibration's, from the game's saved settings
		-- files. Cinematic reads dozens; with defaults, Vitals ran every frame
		-- where the game, with doNotFlashLowHealthWarning 1, kept it off.)
		for name, value in pairs(bench.opts.cvars or {}) do
			cvars[(data.Rule(RULES.cvarCase) and tostring(name):lower() or tostring(name))] = tostring(value)
		end
		local function Key(name)
			return data.Rule(RULES.cvarCase) and tostring(name):lower() or tostring(name)
		end
		local function Absent(name)
			return data.HasCVar(name) == false and data.Rule(RULES.cvarAbsent) ~= nil
		end
		local function GetValue(name)
			if Absent(name) then return nil end
			local key = Key(name)
			if cvars[key] ~= nil then return cvars[key] end
			return data.CVarDefault(name) or "0"
		end
		local function SetValue(name, value)
			if bench.counting then Add(count.calls, "SetCVar") end
			if Absent(name) then
				if bench.counting then Add(count.asked, "SetCVar on a setting this client doesn't have: " .. tostring(name)) end
				return false
			end
			-- In a fight: with the console's list, its secure flag is what's
			-- blocked (RULES.secureFlag); with none (no list on this PC), every
			-- SoftTarget* one (RULES.softTarget, the older, wider rule).
			local fight = bench.state.player.combat
			local secure = data.CVarSecure(name)
			if fight and secure == nil and tostring(name):lower():find("^softtarget") and data.Rule(RULES.softTarget) then
				Add(count.blocked, RULES.softTarget .. " (SetCVar " .. tostring(name) .. ", " .. Caller() .. ")")
				return false
			end
			if fight and secure then
				Add(count.blocked, RULES.secureFlag .. ": secure in a fight (SetCVar " .. tostring(name) .. ", " .. Caller() .. ")")
				return false
			end
			local was = GetValue(name)
			-- (A setting given a new value changes how the game shows or moves
			-- things: a change for the job; the same value, a no-op.)
			if bench.counting then bench:JobCall(was ~= tostring(value)) end
			cvars[Key(name)] = tostring(value)
			if not (data.Rule(RULES.cvarUpdate) and was == tostring(value)) then
				bench:Fire("CVAR_UPDATE", name, tostring(value))
			end
			return true
		end
		_G.GetCVar = Read("GetCVar", GetValue)
		_G.SetCVar = SetValue
		_G.GetCVarBool = Read("GetCVarBool", function(name) return GetValue(name) == "1" end)
		_G.GetCVarDefault = function(name) return data.CVarDefault(name) end
		_G.C_CVar = Partial("C_CVar", { GetCVar = _G.GetCVar, SetCVar = SetValue, GetCVarBool = _G.GetCVarBool,
			GetCVarDefault = _G.GetCVarDefault })

		-- The world: you and the units, from the scenario's snapshots.
		if HAS_SECRETS[bench.client] then
			_G.issecretvalue = function(v) return v == SECRET end
		else
			_G.issecretvalue = nil
		end
		local P = bench.state.player
		-- (A boolean, as the game's: a recording's combat fact can be nil, and
		-- Frames.lua keys a table by it.)
		_G.InCombatLockdown = Read("InCombatLockdown", function() return P.combat == true end)
		_G.UnitAffectingCombat = Read("UnitAffectingCombat", function(unit)
			if unit == "player" then return P.combat end
			local u = Unit(unit)
			return u and Value(u.combat) or false
		end)
		_G.UnitExists = Read("UnitExists", function(unit)
			if unit == "player" then return true end
			local u = Unit(unit)
			return u ~= nil and u.exists == true
		end)
		local function Field(name, field, default)
			return Read(name, function(unit)
				local u = unit == "player" and P or Unit(unit)
				if not u or (unit ~= "player" and not u.exists) then return nil end
				local v = u[field]
				if v == nil then return default end
				return Value(v)
			end)
		end
		_G.UnitGUID = Field("UnitGUID", "guid", nil)
		-- (Whether a unit is in your party or raid: no one, out of a group (the
		-- API docs: UnitInParty a bool, UnitInRaid an index or nil). The stub
		-- answered yes for every player: Visions/EmoteVision.lua's Known took
		-- each as a party member, ns.Flag(stub) true; Stub audit, 2026-12-03.
		-- In a group, which units: not recorded, the stub as before.)
		_G.UnitInParty = Read("UnitInParty", function(unit)
			if not IsInGroup() then return false end
			local stub = bench.StubFor("UnitInParty()")
			return stub
		end)
		_G.UnitInRaid = Read("UnitInRaid", function(unit)
			if not IsInRaid() then return nil end
			local stub = bench.StubFor("UnitInRaid()")
			return stub
		end)
		-- (A GUID's unit token: one the recording has for that GUID, else none
		-- (the API docs: a token or nil). Which one when several have it isn't
		-- known: you, then your target, then any. The stub answered a token
		-- for every GUID, 2.2 a frame on the turning minute: Stub audit.)
		_G.UnitTokenFromGUID = Read("UnitTokenFromGUID", function(guid)
			if guid == nil then return nil end
			if P.guid ~= nil and P.guid == guid then return "player" end
			local units = bench.state.units
			local t = units.target
			if t and t.exists and t.guid == guid then return "target" end
			for token, u in pairs(units) do
				if u.exists and u.guid == guid then return token end
			end
			return nil
		end)
		-- (A unit's raid marker: the recording's raidTarget (SimCore.lua
		-- READS, recordings from 2026-12-03 on), none in an older one. The
		-- stub answered one for every unit, and
		-- Effects.lua's KeepRaidMarker made a kept marker on every plate:
		-- "Plates refresh step" read 1.89 KB a call against the game's 0.057,
		-- here-1203-0524, 2026-12-03.)
		_G.GetRaidTargetIndex = Field("GetRaidTargetIndex", "raidTarget", nil)
		-- (A unit's tooltip: its name and the recording's line 2, tipLine2
		-- (SimCore.lua TipLine2: "" none, nil no tooltip data), a new table
		-- each call as the game's. Plates/PlateGuild.lua NPCTitle reads an
		-- NPC's title from it. An older recording has none: no data, as the
		-- stub's empty answer was.)
		-- (Not on a client whose docs say it has none: Classic Era reads the
		-- title off a tooltip of its own.)
		-- (The game's LEVEL string, enUS as the recordings are: NPCTitle drops a
		-- "Level 90" line by it. Without it every untitled NPC read as titled
		-- "<Level 90>" and the service kinds were worked out for it on each
		-- plate refresh: "Plates refresh step" 0.271 KB a call against the
		-- game's under 0.096, here-1203-0629.)
		if rawget(_G, "LEVEL") == nil then rawset(_G, "LEVEL", "Level") end
		if data.HasNamespace("C_TooltipInfo") ~= false then
			_G.C_TooltipInfo = Partial("C_TooltipInfo", { GetUnit = Read("C_TooltipInfo.GetUnit", function(unit)
				local u = unit ~= "player" and Unit(unit) or nil
				local line2 = u and u.exists and u.tipLine2 or nil
				if line2 == nil then return nil end
				local lines = { { leftText = Value(u.name) } }
				if line2 ~= "" then lines[2] = { leftText = Value(line2) } end
				return { lines = lines, guid = Value(u.guid) }
			end, true) })
		end
		-- (You always have a name in the game: "You", as the converter names
		-- you, when the recording has none (a synthetic one). And a realm, as
		-- text: the stub answered a table and a chat filter's "name-realm" errored.)
		local unitName = Field("UnitName", "name", nil)
		_G.UnitName = function(unit)
			local name, realm = unitName(unit)
			if name == nil and unit == "player" then return "You" end
			return name, realm
		end
		_G.GetRealmName = function() return "Realm" end
		_G.GetNormalizedRealmName = function() return "Realm" end
		_G.UnitHealth = Field("UnitHealth", "hp", 100)
		_G.UnitHealthMax = Field("UnitHealthMax", "hpmax", 100)
		_G.UnitPower = Field("UnitPower", "power", 100)
		_G.UnitPowerMax = Field("UnitPowerMax", "powermax", 100)
		_G.UnitLevel = Field("UnitLevel", "level", 60)
		_G.UnitIsDeadOrGhost = Field("UnitIsDeadOrGhost", "dead", false)
		_G.UnitIsDead = _G.UnitIsDeadOrGhost
		_G.UnitIsPlayer = Field("UnitIsPlayer", "isplayer", false)
		_G.UnitCastingInfo = Field("UnitCastingInfo", "cast", nil)
		_G.UnitChannelInfo = Field("UnitChannelInfo", "chan", nil)
		-- (The other one's reaction to you, whichever order it's asked in: the
		-- recording reads UnitReaction("player", unit), Cinematic asks
		-- UnitReaction(unit, "player") too, and that read your own: none.)
		local function Other(a, b)
			if a == "player" then return Unit(b) end
			if b == "player" then return Unit(a) end
			return Unit(b) or Unit(a)
		end
		_G.UnitReaction = Read("UnitReaction", function(a, b)
			local u = Other(a, b)
			return u and u.exists and Value(u.reaction) or nil
		end)
		-- How a unit stands to you: the recording's own reads (friend,
		-- controlled, canattack, classification, tapdenied), else worked out
		-- from its reaction and GUID (an older recording: an assumption).
		-- The stub said yes to each, and every mob read as a friendly
		-- player's minion on the bench (qc9ec).
		local function Reaction(u)
			return u and type(u.reaction) == "number" and u.reaction or nil
		end
		_G.UnitIsFriend = Read("UnitIsFriend", function(a, b)
			local u = Other(a, b)
			if not u or not u.exists then return false end
			if u.friend ~= nil then return Value(u.friend) end
			local r = Reaction(u)
			return r ~= nil and r >= 5
		end)
		_G.UnitIsEnemy = Read("UnitIsEnemy", function(a, b)
			local r = Reaction(Other(a, b))
			return r ~= nil and r <= 3
		end)
		_G.UnitCanAttack = Read("UnitCanAttack", function(a, b)
			local u = Other(a, b)
			if not u or not u.exists then return false end
			if u.canattack ~= nil then return Value(u.canattack) end
			local r = Reaction(u)
			return r ~= nil and r <= 4
		end)
		_G.UnitPlayerControlled = Read("UnitPlayerControlled", function(unit)
			local u = unit == "player" and P or Unit(unit)
			if unit == "player" then return true end
			if not u or not u.exists then return false end
			if u.controlled ~= nil then return Value(u.controlled) end
			local guid = type(u.guid) == "string" and u.guid or ""
			return guid:find("^Player%-") ~= nil or guid:find("^Pet%-") ~= nil
		end)
		_G.UnitClassification = Read("UnitClassification", function(unit)
			local u = Unit(unit)
			if u and u.classification ~= nil then return Value(u.classification) end
			return u and u.exists and "normal" or nil
		end)
		_G.UnitIsTapDenied = Read("UnitIsTapDenied", function(unit)
			local u = Unit(unit)
			if u and u.tapdenied ~= nil then return Value(u.tapdenied) end
			return false
		end)
		_G.UnitIsUnit = Read("UnitIsUnit", function(a, b)
			if a == b then return true end
			local x, y = a == "player" and P or Unit(a), b == "player" and P or Unit(b)
			return x ~= nil and y ~= nil and x.guid ~= nil and x.guid == y.guid
		end)
		_G.IsMounted = Read("IsMounted", function() return P.mounted end)
		_G.GetUnitSpeed = Read("GetUnitSpeed", function() return P.speed, 7, 7, 4.7 end)
		-- (Moving by the recorded speed. Without it the stand-in's catch-all said no, and Core.lua's
		-- ns.IsAutoRunning, seeing the game say you stand, put ns.playerMoving back to false: every walk
		-- played as standing, Cinematic's walking work never ran (streetwalk, run q3275). 2026-12-04.)
		_G.IsPlayerMoving = Read("IsPlayerMoving", function() return (tonumber(P.speed) or 0) > 0 end)
		_G.GetCursorPosition = Read("GetCursorPosition", function() return bench.state.cursor[1], bench.state.cursor[2] end)
		-- You: movement, input, the clock (the scenario's player fields).
		local function Flag(name, field)
			_G[name] = Read(name, function() return P[field] or false end)
		end
		Flag("IsMouselooking", "mouselook")
		Flag("IsFalling", "falling")
		Flag("IsFlying", "flying")
		Flag("IsSwimming", "swimming")
		Flag("IsResting", "resting")
		Flag("IsIndoors", "indoors")
		Flag("IsStealthed", "stealthed")
		_G.UnitOnTaxi = Read("UnitOnTaxi", function(unit) return unit == "player" and (P.taxi or false) or false end)
		_G.GetPlayerFacing = Read("GetPlayerFacing", function() return P.facing or 0 end)
		_G.IsMouseButtonDown = Read("IsMouseButtonDown", function() return false end)
		-- (Modifier keys from the recording's MODIFIER_STATE_CHANGED events,
		-- "LALT", 1 down and 0 up, bench.mods: the game's frames pass ran
		-- 10.91 times a second for one held while questing, qb238; the
		-- bench's answered never.)
		bench.mods = {}
		local function Down(a, b)
			return bench.mods["L" .. a] or bench.mods["R" .. a] or (b and (bench.mods["L" .. b] or bench.mods["R" .. b]))
				or false
		end
		_G.IsShiftKeyDown = Read("IsShiftKeyDown", function() return Down("SHIFT") end)
		_G.IsControlKeyDown = Read("IsControlKeyDown", function() return Down("CTRL") end)
		_G.IsAltKeyDown = Read("IsAltKeyDown", function() return Down("ALT") end)
		_G.IsModifierKeyDown = Read("IsModifierKeyDown", function() return Down("SHIFT", "CTRL") or Down("ALT") end)
		_G.C_PlayerInfo = Partial("C_PlayerInfo", { GetGlidingInfo = Read("C_PlayerInfo.GetGlidingInfo", function()
			return P.gliding or false, P.gliding or false, P.gliding and (P.speed or 0) or 0
		end) })
		-- (Your guild and your Recent Allies: no recording has them, so nobody's
		-- in either. The stub answered yes, every player on a plate a recent ally
		-- and a guild member: Emote Vision's greeting path ran for each plate
		-- added, ~1,200 reads a second walking a city street, 2026-12-06.)
		_G.C_RecentAllies = Partial("C_RecentAllies", { IsRecentAllyByGUID = Read("C_RecentAllies.IsRecentAllyByGUID",
			function() return false end) })
		_G.UnitIsInMyGuild = Read("UnitIsInMyGuild", function() return false end)
		-- (The chat input box: open when the recording says so, P.chat.)
		_G.ChatEdit_GetActiveWindow = Read("ChatEdit_GetActiveWindow", function()
			return P.chat and (bench.chatFrames and bench.chatFrames[1] or true) or nil
		end)
		_G.GetBindingKey = Read("GetBindingKey", function() return nil end)
		_G.GetGameTime = Read("GetGameTime", function() return P.hour or 12, P.minute or 0 end)
		_G.GetFramerate = function() return bench.fps end
		for _, name in ipairs({ "GetZoneText", "GetRealZoneText", "GetSubZoneText", "GetMinimapZoneText" }) do
			local field = name == "GetSubZoneText" and "subzone" or "zone"
			_G[name] = Read(name, function() return P[field] or "" end)
		end

		-- The chat windows: each keeps its lines (a chat event adds one to
		-- the first window, as the game's default chat tab shows them all).
		_G.NUM_CHAT_WINDOWS = 10
		bench.chatFrames = {}
		for i = 1, 10 do
			local f = wow.CreateFrame("ScrollingMessageFrame", "ChatFrame" .. i, _G.UIParent)
			rawset(f, "_lines", {})
			f.GetNumMessages = function(frame) return #frame._lines end
			f.GetMessageInfo = function(frame, index) return frame._lines[index] end
			f.AddMessage = function(frame, text) table.insert(frame._lines, text) end
			if i > 1 then f:Hide() end
			bench.chatFrames[i] = f
		end
		_G.DEFAULT_CHAT_FRAME, _G.SELECTED_CHAT_FRAME = _G.ChatFrame1, _G.ChatFrame1
		-- (The game's tooltip is hidden till something's hovered; the
		-- stand-in's was shown, and with hooks running the tooltip watch kept
		-- the tick busy all the city minute, which the game's profiler never saw.)
		if type(_G.GameTooltip) == "table" then rawset(_G.GameTooltip, "_shown", false) end

		-- The camera's distance: zooms move it, counted as calls into the game.
		_G.GetCameraZoom = Read("GetCameraZoom", function() return P.zoom or 15 end)
		local function Zoom(name, sign)
			_G[name] = function(amount)
				if bench.counting then
					Add(count.calls, name)
					bench:JobCall(true) -- (the view moves: a change)
				end
				P.zoom = math.max(0, math.min(39, (P.zoom or 15) + sign * (tonumber(amount) or 1)))
			end
		end
		Zoom("CameraZoomIn", -1)
		Zoom("CameraZoomOut", 1)
		for _, name in ipairs({ "MoveViewLeftStart", "MoveViewLeftStop", "MoveViewRightStart", "MoveViewRightStop",
			"MoveViewUpStart", "MoveViewUpStop", "MoveViewDownStart", "MoveViewDownStop", "SetView", "SaveView" }) do
			_G[name] = function()
				if bench.counting then
					Add(count.calls, name)
					bench:JobCall(name ~= "SaveView") -- (the view starts or stops moving: a change)
				end
			end
		end

		-- A frame's yes/no question the stand-in can't answer: no. (The stub
		-- counts as yes: a dropdown's IsMenuOpen kept a wait going for good.)
		setmetatable(M, { __index = function(_, key)
			if type(key) == "string" and (key:find("^Is%u") or key:find("^Has%u")) then
				if bench.counting then Add(count.asked, "frame:" .. key) end
				return bench.NoFor("frame:" .. key, no)
			end
		end })
		-- (The audit: a frame's method the stand-in lacks answers the stub too.)
		if bench.stubAudit then
			local frameMeta = getmetatable(UIParent)
			local frameGet = frameMeta.__index
			frameMeta.__index = function(f, key)
				local v = frameGet(f, key)
				if v == wow.Stub then return bench.StubFor("frame:" .. tostring(key), true) end
				return v
			end
		end

		-- Plain values where the stand-in had none (a stub can't be compared or counted).
		M.GetZoom = function() return 0 end
		M.GetZoomLevels = function() return 5 end
		-- The game's widget sets and the prey quest: the recording's "widgets"
		-- facts (Tools/sim/recorder/SimCore.lua LookWidgets), each set's
		-- widgets a new table each call (fresh), as the game's
		-- GetAllWidgetsBySetID gives them. An older recording has none: no
		-- sets, no prey quest (as the stub answered). UI/Tracking.lua's prey
		-- check walks them once a second, inside the frames pass's "death and
		-- minimap" part: 5.07 KB a call in the game, 0 on the bench before,
		-- here-1203-0524. (The prey types into Enum: Bench:WidgetEnum.)
		local widgetParsed = {}
		local function WidgetSet(call)
			local w = Unit("widgets")
			local text = w and w[call]
			if text == "?" then return SECRET end
			if type(text) ~= "string" then return nil end
			local parsed = widgetParsed[text]
			if not parsed then
				parsed = { id = tonumber(text:match("^(%-?%d+):")), list = {} }
				for entry in (text:match(":(.*)$") or ""):gmatch("[^,]+") do
					local id, kind, shown = entry:match("^([^/]*)/([^/]*)/?(.*)$")
					parsed.list[#parsed.list + 1] = { id = tonumber(id), kind = kind == "?" and SECRET or tonumber(kind),
						shown = shown == "?" and SECRET or tonumber(shown) }
				end
				widgetParsed[text] = parsed
			end
			return parsed
		end
		local widgets = {}
		for _, call in ipairs({ "GetTopCenterWidgetSetID", "GetPowerBarWidgetSetID", "GetBelowMinimapWidgetSetID",
			"GetObjectiveTrackerWidgetSetID" }) do
			widgets[call] = Read("C_UIWidgetManager." .. call, function()
				local set = WidgetSet(call)
				if set == SECRET then return SECRET end
				return set and set.id or nil
			end)
		end
		local function FindSet(setID)
			for call in pairs(widgets) do
				local set = WidgetSet(call)
				if type(set) == "table" and set.id == setID then return set end
			end
		end
		widgets.GetAllWidgetsBySetID = Read("C_UIWidgetManager.GetAllWidgetsBySetID", function(setID)
			local set, out = FindSet(setID), {}
			for i, w in ipairs(set and set.list or out) do
				out[i] = { widgetID = w.id, widgetSetID = setID, widgetType = w.kind }
			end
			return out
		end, true)
		-- (A prey type's own info call, GetPreyHuntProgressWidgetVisualizationInfo:
		-- its shownState as recorded. Made for each name the recording's
		-- preyTypes gives, Bench:WidgetEnum.)
		bench.widgetInfo = function(widgetID)
			for call in pairs(widgets) do
				local set = WidgetSet(call)
				for _, w in ipairs(type(set) == "table" and set.list or {}) do
					if w.id == widgetID and w.shown ~= nil then return { shownState = w.shown } end
				end
			end
			return nil
		end
		_G.C_UIWidgetManager = Partial("C_UIWidgetManager", widgets)
		bench.widgetManager = widgets
		-- (C_QuestLog is questsauras.lua's, set up above.)
		if type(rawget(_G, "C_QuestLog")) == "table" then
			rawset(_G.C_QuestLog, "GetActivePreyQuest", Read("C_QuestLog.GetActivePreyQuest", function()
				local w = Unit("widgets")
				return w and Value(w.preyQuest) or nil
			end))
		end

		-- (The recording's tracking menu and view radius, Tools/sim/questsauras.lua;
		-- none recorded, none.)
		_G.C_Minimap = Partial("C_Minimap", {
			GetNumTrackingTypes = Read("C_Minimap.GetNumTrackingTypes", function() return bench.TrackingTypes() end),
			GetTrackingInfo = Read("C_Minimap.GetTrackingInfo", function(i) return bench.TrackingInfo(i) end, true),
			GetViewRadius = Read("C_Minimap.GetViewRadius", function() return bench.MapViewRadius() end) })
		_G.Constants = Partial("Constants", { EditModeConsts = { EditModeMaxLayoutsPerType = 5 } })

		-- Edit Mode, as far as profiles read it (an assumption: no rule).
		_G.C_EditMode = Partial("C_EditMode", {
			GetLayouts = function() return { activeLayout = 1, layouts = {} } end,
			SetActiveLayout = function() end, SaveLayouts = function() end,
		})
		_G.EditModePresetLayoutManager = Partial("EditModePresetLayoutManager", {
			GetCopyOfPresetLayouts = function() return { { layoutName = "Modern" }, { layoutName = "Classic" } } end,
		})
		-- The game's plate setup options (Blizzard_NamePlateFrameOptions.lua, Forever
		-- 71139), filled as the game starts. Without them Cinematic's game-plate copy
		-- was never ready, and PlateLayout.lua's MeasurePlate made a new plate on each
		-- call: 6601 in the 41 s turning minute, till GetChildren overflowed.
		if bench.client ~= "retail" then
			_G.NamePlateSetupOptions = {
				castBarBorderHeight = 16, castBarBorderWidth = 128, castBarFontHeight = 12, castBarHeight = 16,
				castBarShieldHeight = 12, castBarShieldWidth = 10, castBarToHealthBarSpacing = 2, castIconHeight = 12,
				castIconWidth = 12, classificationScale = 1.0, healthBarBorderHeight = 16, healthBarBorderWidth = 128,
				healthBarFontHeight = 16, healthBarHeight = 20, healthBarToNameAboveSpacing = 2,
				healthTextInsideBarWhenNameAboveHealthBar = false, hideIconWhenNotInterruptible = true,
				horizontalScale = 1.0, insetWidth = 12, nameJustificationWhenAboveHealthBar = "LEFT",
				levelFontHeight = 10, levelIconHeight = 15, levelIconWidth = 15, showLevel = false,
				spellNameInsideCastBar = false, useOutlinedFontWhenAboveHealthBar = false, useClassicCastBar = false,
				-- (The level box's, set by the driver: Blizzard_NamePlates.lua, LEVEL_INDICATOR_WIDTH
				-- and the level indicator's height, both 28, times the classification scale, 1 here.)
				useClassicHealthBar = false, verticalScale = 1.0, playerLevelDiffWidth = 28, playerLevelDiffHeight = 28,
			}
		end
		_G.C_NamePlate = Partial("C_NamePlate", {
			-- (Any unit token, as the game's: "target" gives your target's
			-- plate, the one showing the same unit (its GUID). By nameplateN
			-- alone, no plate was ever your target's: Target colors never ran
			-- on the bench, 58 a second in the game, qc9ec.)
			GetNamePlateForUnit = Read("C_NamePlate.GetNamePlateForUnit", function(unit)
				if bench.plates[unit] then return bench.plates[unit] end
				local u = type(unit) == "string" and (unit == "player" and P or Unit(unit))
				local guid = u and u.exists ~= false and u.guid
				if not guid then return nil end
				for token, plate in pairs(bench.plates) do
					local other = Unit(token)
					if other and other.guid == guid then return plate end
				end
				return nil
			end),
			-- (A new list each call, as the game's: the caller's garbage.)
			GetNamePlates = Read("C_NamePlate.GetNamePlates", function()
				local list = {}
				for _, plate in pairs(bench.plates) do list[#list + 1] = plate end
				table.sort(list, ByIndex)
				return list
			end, true),
		})

		-- hooksecurefunc for real: a hook runs after the function or method
		-- it's on, as in the game (the stand-in's did nothing, and none of
		-- Cinematic's hooks ever ran on the bench). Kept per object and name,
		-- so the game's own calls (Bench:GameCall) run the original apart.
		-- Not on the stand-in's shared stub (a frame it doesn't have).
		bench.hooks = setmetatable({}, { __mode = "k" })
		_G.hooksecurefunc = function(a, b, c)
			local target, name, post
			if type(a) == "string" then target, name, post = _G, a, b else target, name, post = a, b, c end
			if type(target) ~= "table" or bench.IsStub(target) or type(name) ~= "string" or type(post) ~= "function" then
				return
			end
			local byName = bench.hooks[target]
			if not byName then
				byName = {}
				bench.hooks[target] = byName
			end
			local h = byName[name]
			if not h then
				h = { orig = target[name], posts = {}, labels = {}, name = name }
				-- (The function hooked: Cinematic's own (a file of the addon's),
				-- or the game's, a stand-in's or the bench's.)
				local info = type(h.orig) == "function" and debug.getinfo(h.orig, "S")
				h.cine = info and info.what == "Lua" and not tostring(info.source):find("Tools[/\\]") or false
				byName[name] = h
				rawset(target, name, function(...)
					local n, results = 0, nil
					-- (The original and the hook's own list of its answers: the
					-- bench's, as the game's is C; Cinematic's own function
					-- hooked, its garbage stays its own. The list counted as
					-- the caller's 2.6 KB a run of the plate parts keeper.)
					local kb0, c0 = bench.counting and not h.cine and collectgarbage("count"), clock()
					if h.orig ~= nil then
						results = { h.orig(...) }
						n = table.maxn(results)
					end
					if kb0 then
						bench.benchKb = bench.benchKb + (collectgarbage("count") - kb0)
						bench.benchCpu = bench.benchCpu + (clock() - c0)
					end
					for _, fn in ipairs(h.posts) do bench:RunPost(h, fn, nil, ...) end
					if results then return unpack(results, 1, n) end
				end)
			end
			table.insert(h.posts, post)
			-- (Its job's name: the method and where the hook was set, its
			-- function's own line: "hook SetPoint ShoulderCam.lua:3495".)
			-- (A profiled section's own name for one ns.Profiled made: "hook
			-- SetValue Unit power keep", not the bench's wrapper's line.)
			local section = bench.wrapped and bench.wrapped[post]
			local where
			if type(section) == "string" then
				where = section
			else
				local info = debug.getinfo(post, "S")
				where = info and info.short_src and (info.short_src:match("([^/\\]+)$") or info.short_src) .. ":"
					.. tostring(info.linedefined) or "?"
			end
			h.labels[post] = ("hook %s %s"):format(name, where)
		end
		-- OnShow and OnHide as frames come into view and go (the game runs
		-- them; the stand-in's Show only set a flag), IsVisible through the
		-- parents, and where each hook is set, for Tools/sim/coverage.lua.
		dofile("Tools/sim/blizzard/scripts.lua")(bench, M, wow)

		-- The frame under the mouse: the recording's (state.focus: nil over
		-- nothing, "world", or a game frame's path), as both of the game's
		-- calls give it.
		local function Focus()
			local focus = bench.state.focus
			if focus == nil or focus == "none" or focus == "?" then return nil end
			if focus == "world" then return _G.WorldFrame end
			return bench:GameFrame(focus)
		end
		_G.GetMouseFocus = Read("GetMouseFocus", Focus)
		_G.GetMouseFoci = Read("GetMouseFoci", function() return { Focus() } end, true)

		-- The chat windows' message filters: run by each window registered
		-- for the event, as the game's chat handler does (Bench:Apply).
		bench.chatFilters = {}
		_G.ChatFrame_AddMessageEventFilter = function(event, fn)
			bench.chatFilters[event] = bench.chatFilters[event] or {}
			table.insert(bench.chatFilters[event], fn)
		end
		_G.ChatFrame_RemoveMessageEventFilter = function(event, fn)
			for i, have in ipairs(bench.chatFilters[event] or {}) do
				if have == fn then table.remove(bench.chatFilters[event], i) break end
			end
		end

		bench:MakeGameFunctions()
		-- (A frame's ID: a chat window's is its number, ChatFrame4's 4.)
		M.GetID = function(f) return rawget(f, "_id") or 0 end
		M.SetID = function(f, id) rawset(f, "_id", id) end
		-- The chat windows as the recording's header has them (chatWindows:
		-- "id=name,shown,docked|..."): Cinematic finds its live log's tab by
		-- name, and wrote 812 lines a minute into it in the game, none on the
		-- bench (qb5c4). None recorded: no window, as before.
		_G.GetChatWindowInfo = function(id)
			local text = bench.scenario and bench.scenario.header and bench.scenario.header.chatWindows
			for entry in tostring(text or ""):gmatch("[^|]+") do
				local n, name, shown, docked = entry:match("^(%d+)=(.-),(%d),(%d)$")
				if tonumber(n) == id then
					return name, 14, 1, 1, 1, 1, shown == "1", false, docked == "1", false
				end
			end
			return nil
		end
		-- (The settings window: closed, as in every recording. As the stub it
		-- counted as open, and the arrows painted while it shows ran every
		-- frame; the game's own count of that loop is 0, calibrate-city.)
		if not rawget(_G, "SettingsPanel") then CreateFrame("Frame", "SettingsPanel", UIParent):Hide() end
		bench:MakeGameFrames(M)
		-- Edit Mode closed: the stand-in's stub answered IsEditModeActive with
		-- a table, read as open (Core.lua ns.EditModeActive), and the frames
		-- pass shows every frame in Edit Mode: nothing ever faded on the
		-- bench (SetEntryAlpha 0 runs against the game's 125 a second).
		local manager = rawget(_G, "EditModeManagerFrame")
		if type(manager) ~= "table" then
			manager = CreateFrame("Frame", "EditModeManagerFrame", _G.UIParent)
		end
		rawset(manager, "IsEditModeActive", function() return false end)
		-- The chat bubbles' font object, as the game's: a file and a size. The
		-- stand-in knows GameFont* and SystemFont* only; its stub gave no size
		-- and UI/Speech.lua's speech text errored on a CHAT_MSG_TEXT_EMOTE
		-- (Plates/PlateParts.lua SetNameFont, qb238's city minute).
		if type(rawget(_G, "ChatBubbleFont")) ~= "table" then
			rawset(_G, "ChatBubbleFont", setmetatable({ GetFont = function() return "font", 13, "" end },
				{ __index = function() return function() end end }))
		end
		-- Every other stand-in frame method's own work is the bench's too (its
		-- garbage and time): the game does it in C. Creating a frame or a
		-- region stays the caller's (the game makes a table for it too).
		for name, fn in pairs(M) do
			if type(fn) == "function" and not bench.wrappedMethods[name] and not name:find("^Create") then
				M[name] = function(f, ...)
					if not bench.counting then return fn(f, ...) end
					return Own(collectgarbage("count"), clock(), fn(f, ...))
				end
			end
		end
		-- Cinematic's collectgarbage: "count" without the bench's own garbage
		-- while counting, so what its code weighs itself (the frames pass's
		-- parts, ns.ProfileAdd's KB) is its own, as in the game. A collection
		-- asked for while counting does nothing: the bench's paused collector
		-- is how each job's garbage is read.
		_G.collectgarbage = function(opt, ...)
			if bench.counting then
				if opt == "count" then return collectgarbage("count") - bench.benchKb end
				if opt == nil or opt == "collect" or opt == "stop" or opt == "restart" or opt == "step" then return 0 end
			end
			return collectgarbage(opt, ...)
		end
	end

	-- Hooks on Cinematic's loop helpers once Diagnostics.lua has run: each
	-- loop's frame named by who asked for it (not Diagnostics.lua itself).
	local realLoadfile = loadfile
	loadfile = function(path)
		local chunk, err = realLoadfile(path)
		if chunk and path:find("Diagnostics%.lua$") then
			return function(name, ns, ...)
				chunk(name, ns, ...)
				for _, fn in ipairs({ "SetOnUpdate", "FeatureLoop", "HookOnUpdate" }) do
					local was = ns[fn]
					ns[fn] = function(frame, ...)
						if type(frame) == "table" and rawget(frame, "_simLoop") == nil then
							rawset(frame, "_simLoop", fn .. " " .. Caller())
						end
						return was(frame, ...)
					end
				end
			end
		end
		return chunk, err
	end
	local ns, wow = dofile("Tools/offline/load.lua")(self.client, self.toc, onInstall)
	loadfile = realLoadfile
	setmetatable(ns, nil) -- (ns.Profiled caught; Slash.lua sets its own on ns for a debug watch)
	self.ns, self.wow = ns, wow
	-- The profiler's other jobs: Core.lua's tick steps (ns.ProfileMark, then
	-- ns.ProfileStep with the step's function, named as the profiler names
	-- them: its key on ns, or ns.ProfileName's), and the parts code times
	-- itself (ns.ProfileAdd). Step calls them only while ns.profiling, so the
	-- bench plays with it on (Play), as the game was during calibration; with
	-- no profile run under way the profiler records nothing itself.
	ns.ProfileMark = function()
		if not bench.counting then return nil end
		return bench:JobOpen("(step)"), 0
	end
	ns.ProfileStep = function(fn, depth)
		local stack = Stack(bench)
		local run = stack[depth + 1]
		if run and run.name == "(step)" then
			if bench.wrapped[fn] then
				-- (A step that is a profiled section: its own job already counted.)
				for k = #stack, depth + 1, -1 do stack[k] = nil end
				return
			end
			run.name = (bench.stepNames and bench.stepNames[fn]) or bench.localNames[fn] or "(step)"
		end
		bench:JobClose(depth)
	end
	-- (ns.ProfileAdd(name, ms, kb, start): kb the code's own measure.)
	ns.ProfileAdd = function(name, _, kb)
		if bench.counting then bench:JobCount(tostring(name), kb) end
	end
	-- (The profiler's counts, "frames pass ran: <why>"...: kept for the
	-- calibration to set against the game's.)
	ns.ProfileCount = function(name, n)
		if bench.counting then Add(count.profileCounts, tostring(name), n or 1) end
	end
	-- (Frames made before the counter, the stand-in's own: numbered too, in
	-- order, so every list is in one order each run.)
	for i, f in ipairs(wow.frames) do
		if rawget(f, "_simIndex") == nil then rawset(f, "_simIndex", i - #wow.frames - 1) end
	end
	-- Errors and safety stops, counted.
	local report = ns.ReportError
	ns.ReportError = function(message, ...)
		Add(count.errors, tostring(message):match("^[^\n]*"):sub(1, 160))
		return report(message, ...)
	end
	local suspend = ns.Suspend
	ns.Suspend = function(reason, ...)
		Add(count.stops, tostring(reason))
		return suspend(reason, ...)
	end
end

-- The game's own frames ------------------------------------------------------------
-- Stand-ins for the frames Cinematic fades (opts.frameMap: the recording's
-- map, or Bench.FrameMap's fallback), made before Cinematic loads: by name
-- as globals, by parent key on their parent, with the place, scale, alpha
-- and shown state the game had, its events registered (so a hook on their
-- OnEvent runs as often), and an OnUpdate where the game's had one (so a
-- hook on it runs each frame they're shown). They run none of the game's
-- code: what the game's code did to them comes from the recording (shown
-- changes, Bench:GameCall).
local GAME_ONUPDATE = function() end
local ADDRESS = "^%x%x%x%x%x%x%x%x+$"

-- A scenario's frame map, or this client's fallback (Tools/sim/blizzard/
-- <client>.lua, from the last calibration), or nil.
function Bench.FrameMap(scenario, client)
	if type(scenario) == "table" and type(scenario.frameMap) == "table" and next(scenario.frameMap) then
		return scenario.frameMap, "the recording's"
	end
	local chunk = loadfile(("Tools/sim/blizzard/%s.lua"):format(client or "forever"))
	if chunk then return chunk(), "the last calibration's (Tools/sim/blizzard)" end
	return nil, "none"
end

-- A stand-in given the facts its map entry has: shown, alpha, scale, mouse,
-- rect, an OnUpdate where the game's had one, a bar's color, value and range
-- (a secret one, "?", comes as one), and its events (unit is a nameplate's
-- token, put for the template's own).
local function GameFacts(f, info, M, data, unit)
	rawset(f, "_shown", info.shown ~= "false")
	rawset(f, "_alpha", tonumber(info.alpha) or 1)
	rawset(f, "_scale", tonumber(info.scale) or 1)
	rawset(f, "_mouse", info.mouse == "true")
	-- (A unit frame's unit, a plate's its own token.)
	if type(info.unit) == "string" then
		rawset(f, "unit", (unit and info.unit:find("^nameplate%d+$")) and unit or info.unit)
	end
	local l, b, w, h = tostring(info.rect or ""):match("^([^,]+),([^,]+),([^,]+),([^,]+)$")
	if tonumber(l) and tonumber(b) and tonumber(w) and tonumber(h) then
		rawset(f, "_rect", { tonumber(l), tonumber(b), tonumber(w), tonumber(h) })
	end
	if info.onUpdate == "true" then
		M.SetScript(f, "OnUpdate", GAME_ONUPDATE)
	end
	local function Value(v)
		if v == "?" then return SECRET end
		return tonumber(v)
	end
	local cr, cg, cb, ca = tostring(info.color or ""):match("^([^,]+),([^,]+),([^,]+),([^,]+)$")
	if cr and Value(cr) and Value(cg) and Value(cb) then
		rawset(f, "_barColor", { Value(cr), Value(cg), Value(cb), Value(ca) or 1 })
	end
	if Value(info.value) then rawset(f, "_value", Value(info.value)) end
	local low, high = tostring(info.range or ""):match("^([^,]+),([^,]+)$")
	if Value(low) and Value(high) then rawset(f, "_range", { Value(low), Value(high) }) end
	-- (A Cooldown Manager icon: its cooldown ID, the Cooldown Manager's info
	-- for it and its spell as the recording read them, answered by the
	-- game's own methods' plain reads (its icon mixin's GetCooldownID,
	-- GetCooldownInfo, GetSpellID: fields, no garbage).)
	if tonumber(info.cooldownID) then
		rawset(f, "cooldownID", tonumber(info.cooldownID))
		rawset(f, "cooldownInfo", type(info.cooldownInfo) == "table" and info.cooldownInfo or nil)
		rawset(f, "_simSpell", tonumber(info.spellID))
		if info.fromAura ~= nil then rawset(f, "wasSetFromAura", info.fromAura == "true") end
		-- (Its other plain fields as recorded: "icon_<field>"; its aura data.)
		for key, v in pairs(info) do
			local field = type(key) == "string" and key:match("^icon_(.+)$")
			if field then rawset(f, field, v == "?" and SECRET or v) end
		end
		if type(info.auraDataCached) == "table" then rawset(f, "auraDataCached", info.auraDataCached) end
		rawset(f, "GetCooldownID", function(icon) return rawget(icon, "cooldownID") end)
		rawset(f, "GetCooldownInfo", function(icon) return rawget(icon, "cooldownInfo") end)
		rawset(f, "GetSpellID", function(icon) return rawget(icon, "_simSpell") end)
		-- (Its RefreshData, the game's call as its cooldown or aura changes:
		-- Cinematic hooks it (the flash on ready); a recording since 2026-12-02
		-- replays the game's calls to it. Without one every icon was polled.)
		rawset(f, "RefreshData", function() end)
	end
	for token in tostring(info.events or ""):gmatch("%S+") do
		local event, units = token:match("^([^:]+):?(.*)$")
		if data.HasEvent(event) ~= false then
			if units ~= "" then
				local list = {}
				for u in units:gmatch("[^,]+") do
					list[#list + 1] = (unit and u:find("^nameplate%d+$")) and unit or u
				end
				M.RegisterUnitEvent(f, event, unpack(list))
			else
				M.RegisterEvent(f, event)
			end
		end
	end
end

-- A nameplate's parts from the recording's template (opts.plateMap, Core.
-- MapPlate: "." the plate, "UnitFrame.healthBar" a part): each plate built
-- alike, parent keys and shortcut fields set, events for its own token. With
-- no template, the bare plate and unit frame as before.
-- (root: only that part's subtree, built on plate as its root: the game's
-- NamePlateUnitFrameTemplate is the template's "UnitFrame".)
function Bench:BuildPlate(plate, unit, root)
	local full, M = self.opts.plateMap, self.methods
	if type(full) ~= "table" or not next(full) or not M then return false end
	local template = full
	if root then
		template = {}
		local function Strip(rel)
			if rel == root then return "." end
			local rest = type(rel) == "string" and rel:sub(1, #root + 1) == root .. "." and rel:sub(#root + 2)
			return rest or nil
		end
		for rel, info in pairs(full) do
			local own = Strip(rel)
			if own then
				local copy = {}
				for k, v in pairs(info) do copy[k] = v end
				copy.parent = info.parent and Strip(info.parent) or nil
				local keys = {}
				for pair in tostring(info.keys or ""):gmatch("[^|]+") do
					local key, target = pair:match("^([^=]+)=(.+)$")
					local to = target and Strip(target)
					if to then keys[#keys + 1] = key .. "=" .. to end
				end
				copy.keys = table.concat(keys, "|")
				template[own] = copy
			end
		end
		if not template["."] then return false end
	end
	local paths = {}
	for rel in pairs(template) do
		if rel ~= "." then paths[#paths + 1] = rel end
	end
	-- (Parents first: fewer steps first.)
	table.sort(paths, function(a, b)
		local x, y = select(2, a:gsub("%.", "")), select(2, b:gsub("%.", ""))
		if x ~= y then return x < y end
		return a < b
	end)
	local made = { ["."] = plate }
	for _, rel in ipairs(paths) do
		local info = template[rel]
		local parent = made[info.parent or "."] or plate
		local kind = info.kind and info.kind ~= "nil" and info.kind or "Frame"
		local f
		if kind == "Texture" then
			f = M.CreateTexture(parent)
		elseif kind == "FontString" then
			f = M.CreateFontString(parent)
		else
			f = CreateFrame(kind, nil, parent)
		end
		local key = rel:match("([^.]+)$")
		if not key:find(ADDRESS) and rawget(parent, key) == nil then rawset(parent, key, f) end
		rawset(f, "_gamePath", "plate:" .. rel)
		GameFacts(f, info, M, self.data, unit)
		made[rel] = f
	end
	local parts = {}
	for _, f in pairs(made) do parts[#parts + 1] = f end
	rawset(plate, "_simParts", parts)
	for _, rel in ipairs(paths) do
		local f = made[rel]
		for pair in tostring(template[rel].keys or ""):gmatch("[^|]+") do
			local key, target = pair:match("^([^=]+)=(.+)$")
			local value = target and made[target]
			if value and rawget(f, key) == nil then rawset(f, key, value) end
		end
	end
	if template["."] then
		for pair in tostring(template["."].keys or ""):gmatch("[^|]+") do
			local key, target = pair:match("^([^=]+)=(.+)$")
			local value = target and made[target]
			if value and rawget(plate, key) == nil then rawset(plate, key, value) end
		end
	end
	return true
end

function Bench:MakeGameFrames(M)
	self.methods = M
	self.gameFrames = {}
	local map = self.opts.frameMap
	if type(map) ~= "table" then return end
	local data = self.data
	local made = {}
	local function Make(path)
		if made[path] ~= nil then return made[path] or nil end
		local info = map[path]
		if not info then return nil end
		made[path] = false -- (a loop in the parents stops here)
		local parent = info.parent and Make(info.parent) or _G.UIParent
		local name = info.name
		local f = name and rawget(_G, name)
		local kind = info.kind and info.kind ~= "nil" and info.kind or "Frame"
		if kind == "Texture" or kind == "FontString" then
			-- (A part a shortcut field points at, the portrait or the name:
			-- made as its parent's region.)
			f = kind == "Texture" and M.CreateTexture(parent) or M.CreateFontString(parent)
			if name then rawset(_G, name, f) end
		elseif type(f) ~= "table" or not rawget(f, "_children") then
			f = CreateFrame(kind, name, parent)
		elseif f == parent or f == _G.UIParent then
			-- (The screen's own frame in a map: kept as it is, never its own
			-- parent; a walk up the parents would never end.)
			made[path] = f
			return f
		elseif f:GetParent() ~= parent and parent then
			f:SetParent(parent)
		end
		local key = path:match("([^.]+)$")
		if path:find(".", 1, true) and not key:find(ADDRESS) and rawget(parent, key) == nil then
			rawset(parent, key, f)
		end
		rawset(f, "_gamePath", path)
		GameFacts(f, info, M, data)
		local chatId = name and name:match("^ChatFrame(%d+)$")
		if chatId then rawset(f, "_id", tonumber(chatId)) end
		made[path] = f
		self.gameFrames[path] = f
		return f
	end
	local paths = {}
	for path in pairs(map) do paths[#paths + 1] = path end
	table.sort(paths)
	for _, path in ipairs(paths) do Make(path) end
	-- The Cooldown Manager bars' pools: each bar's active icons as the
	-- recording's pool listed them (activeIn), walked as the game's
	-- itemFramePool:EnumerateActive. The game's is its secure pool behind a
	-- proxy (CreateFramePool = CreateSecureFramePool): each walk of a pool
	-- makes a new iterator closure and the proxy's call state, 0.75 KB a walk
	-- of the four bars, measured (perf step 13 cdmwalk, q28c9, 2026-12-02;
	-- the same walk without the pools, 0). Made here as a closure and a
	-- small table a walk, so a walk of a pool costs its caller about as much.
	local function Enumerate(pool)
		local state = { pool.activeObjects, false, false, false }
		local function Iterator(_, key)
			return next(state[1], key)
		end
		return Iterator, nil, nil
	end
	-- (Its GetNextActive as the game's: the proxy's plain call to
	-- securecallfunction(next, ...), nothing made.)
	local function GetNextActive(pool, current)
		return next(pool.activeObjects, current)
	end
	local pools = {}
	for _, path in ipairs(paths) do
		local bar = map[path].activeIn
		if bar and made[path] and made[bar] then
			pools[bar] = pools[bar] or {}
			pools[bar][made[path]] = true
		end
	end
	for bar, set in pairs(pools) do
		rawset(made[bar], "itemFramePool", { activeObjects = set, EnumerateActive = Enumerate,
			GetNextActive = GetNextActive })
	end
	-- The shortcut fields ("healthbar=<path>|portrait=<path>"): set on the
	-- stand-in as the game set them, so Cinematic finds the parts as it does
	-- in the game (Style/UnitStyle.lua Parts). One the stand-in already has
	-- (a parent key) is left.
	for _, path in ipairs(paths) do
		local f = made[path]
		for pair in tostring(map[path].keys or ""):gmatch("[^|]+") do
			local key, target = pair:match("^([^=]+)=(.+)$")
			local value = target and made[target]
			if f and value and rawget(f, key) == nil then rawset(f, key, value) end
		end
	end
end

-- The game's global functions the recorder hooks (SimCore.lua's
-- Core.HOOKED_FUNCTIONS, read from its text: one list for both): each one the
-- stand-in lacks made a function doing nothing, before Cinematic loads. The
-- stand-in gives an unknown global as its stub table, and Cinematic hooks one
-- only when it's a function (Style/UnitStyle.lua's UnitFramePortrait_Update):
-- with none, a replayed call reached no hook.
function Bench:MakeGameFunctions()
	local file = io.open("Tools/sim/recorder/SimCore.lua", "r")
	if not file then return end
	local text = file:read("*a")
	file:close()
	local list = text:match("Core%.HOOKED_FUNCTIONS = (%b{})") or ""
	self.gameFunctions = {}
	for name in list:gmatch('"([%w_]+)"') do
		if type(rawget(_G, name)) ~= "function" then
			rawset(_G, name, function() end)
			self.gameFunctions[#self.gameFunctions + 1] = name
		end
	end
end

-- A game frame by its path: the stand-in, or (one the map doesn't have: the
-- mouse over something else, a call's argument) a bare frame of its own.
function Bench:GameFrame(path)
	local f = self.gameFrames and self.gameFrames[path]
	if f then return f end
	self.gameFrames = self.gameFrames or {}
	f = CreateFrame("Frame", nil, _G.UIParent)
	rawset(f, "_gamePath", path)
	self.gameFrames[path] = f
	if self.counting then Add(self.count.gameUnmapped, path) end
	return f
end

-- One of the game's own calls from the recording: a global function, or
-- "F:<path>:<method>" on a game frame. The game's original runs as the
-- game's (not counted as Cinematic's calls into it), then Cinematic's hooks
-- on it, as in the game.
function Bench:GameCall(target, ...)
	local obj, name
	local path, method = target:match("^F:(.+):([%w_]+)$")
	if path then
		obj, name = self:GameFrame(path), method
	else
		obj, name = _G, target
	end
	if self.counting then Add(self.count.gameCalls, target) end
	local h = self.hooks[obj] and self.hooks[obj][name]
	local orig
	if h then orig = h.orig else orig = obj[name] end
	self.gameCall = true
	if orig ~= nil then
		if path then pcall(orig, obj, ...) else pcall(orig, ...) end
	end
	self.gameCall = false
	if h then
		local via = "game call " .. name
		for _, post in ipairs(h.posts) do
			local ok, err
			if path then ok, err = pcall(self.RunPost, self, h, post, via, obj, ...)
			else ok, err = pcall(self.RunPost, self, h, post, via, ...) end
			if not ok then Add(self.count.errors, ("hook %s: %s"):format(target, tostring(err):sub(1, 140))) end
		end
	end
end

-- The game's layout pass on a plate given a unit (Blizzard_NamePlateBase.lua
-- SetUnit -> ApplyFrameOptions -> the unit frame's ApplyFrameOptions ->
-- UpdateAnchors: ClearAllPoints and SetPoint on every part, the cast bar's
-- ApplyStyleAndAnchoring; then OnUnitSet, its auras' full refresh: RefreshList
-- on each of the three rows). Not in the recording (the game's own Lua, no
-- event): the bench's stand-in plates never made it, so Plates/PlateLayout.lua's
-- loop, woken by those calls, never ran on the bench (0.20 ms a frame and 180
-- KB a second turning in Stormwind in game, run qfb78).
-- (Two points a part, as the game's: left and right edges.)
local PASS_POINTS = { "BOTTOMLEFT", "BOTTOMRIGHT" }
local function PlateParts(unitFrame)
	local hb = rawget(unitFrame, "HealthBarsContainer")
	local bar = hb and rawget(hb, "healthBar")
	local cb = rawget(unitFrame, "CastBarsContainer")
	-- (Only the parts the plate has: a list with holes has no length to walk.)
	local list = {}
	local function Put(f) if f then list[#list + 1] = f end end
	Put(cb)
	Put(hb)
	Put(bar)
	Put(rawget(unitFrame, "name"))
	if bar then
		for _, key in ipairs({ "TextString", "LeftText", "RightText", "bgTexture" }) do Put(rawget(bar, key)) end
	end
	Put(rawget(unitFrame, "overAbsorbGlow") or (bar and rawget(bar, "overAbsorbGlow")))
	return list, cb and rawget(cb, "castBar")
end
-- The unit frame's own layout methods (the game's mixin's), given a stand-in
-- once; hooked by Cinematic like the game's. Called inside a game call (the
-- pass), their calls are the game's; called by Cinematic (ApplyFrameOptions on
-- its own copy of a plate), the game's Lua runs in Cinematic's call, so ours.
function Bench:GivePlateMethods(unitFrame)
	if rawget(unitFrame, "UpdateAnchors") ~= nil then return end
	local bench = self
	local function Call(obj, name, ...)
		if bench.gameCall then return bench:GameMethod(obj, name, ...) end
		local fn = obj[name]
		if type(fn) == "function" then return fn(obj, ...) end
	end
	rawset(unitFrame, "UpdateAnchors", function(uf)
		local parts, castBar = PlateParts(uf)
		for i = 1, #parts do
			local part = parts[i]
			Call(part, "ClearAllPoints")
			for _, point in ipairs(PASS_POINTS) do Call(part, "SetPoint", point, uf, point, 0, 0) end
			if i == 1 and castBar then Call(castBar, "ApplyStyleAndAnchoring") end
		end
		-- (The game's UpdateAnchors calls UpdateControlAnchors inside itself, its only caller (Forever's
		-- Blizzard_NamePlateUnitFrame.lua): without it here Cinematic's hook on it never ran on the bench,
		-- and its second apply a pass, 0.13 ms a frame walking in run q3275, never showed. 2026-12-04.)
		Call(uf, "UpdateControlAnchors", 0)
	end)
	rawset(unitFrame, "UpdateControlAnchors", function() end)
	rawset(unitFrame, "ApplyFrameOptions", function(uf) Call(uf, "UpdateAnchors") end)
	local castBar = select(2, PlateParts(unitFrame))
	if castBar and rawget(castBar, "ApplyStyleAndAnchoring") == nil then
		rawset(castBar, "ApplyStyleAndAnchoring", function() end)
	end
	local auras = rawget(unitFrame, "AurasFrame")
	if auras and rawget(auras, "RefreshList") == nil then rawset(auras, "RefreshList", function() end) end
end

function Bench:PlateLayoutPass(plate)
	local unitFrame = rawget(plate, "UnitFrame")
	if not unitFrame then return end
	self:GivePlateMethods(unitFrame)
	if self.counting then Add(self.count.gameCalls, "plate layout pass (SetUnit)") end
	self:GameMethod(unitFrame, "UpdateAnchors")
	local auras = rawget(unitFrame, "AurasFrame")
	if auras then
		for _, key in ipairs({ "DebuffListFrame", "BuffListFrame", "CrowdControlListFrame" }) do
			self:GameMethod(auras, "RefreshList", rawget(auras, key))
		end
	end
end

-- Frames in the order they were made.
local function Sorted(set)
	local list = {}
	for f in pairs(set) do list[#list + 1] = f end
	table.sort(list, function(a, b) return (rawget(a, "_simIndex") or 0) < (rawget(b, "_simIndex") or 0) end)
	return list
end

local function Visible(frame)
	while type(frame) == "table" do
		if rawget(frame, "_shown") == false then return false end
		frame = rawget(frame, "_parent")
	end
	return true
end

local function Name(frame)
	return rawget(frame, "_simLoop") or rawget(frame, "_name") or rawget(frame, "_gamePath") or ("frame made at " .. tostring(rawget(frame, "_simMade")))
end

-- Sends an event to every frame registered for it (unit filters kept), then
-- every frame that asked for all events.
function Bench:Fire(event, ...)
	local count = self.count
	if self.counting then
		Add(count.events, event)
		-- (What sets jobs off: the game's events only. One fired while a job
		-- runs is Cinematic's own doing, a CVAR_UPDATE from its SetCVar.)
		if #Stack(self) == 0 then self.curEvents[event] = true end
	end
	local list = self.sorted[event]
	if not list then
		list = Sorted(self.byEvent[event] or {})
		self.sorted[event] = list
	end
	local all = self.sorted.all
	if not all then
		all = Sorted(self.allEvents)
		self.sorted.all = all
	end
	local unit = ...
	for _, group in ipairs({ list, all }) do
		for _, f in ipairs(group) do
			local filter = group == list and f._events[event] or true
			if filter == true or (type(filter) == "table" and filter[unit]) then
				local handler = f._scripts.OnEvent
				if handler then
					if self.counting then Add(count.handlers, Name(f) .. " <- " .. event) end
					local depth = self:JobOpen(("event %s: %s"):format(event, Name(f)), "event " .. event)
					local ok, err = pcall(handler, f, event, ...)
					self:JobClose(depth)
					if not ok then Add(count.errors, ("OnEvent %s: %s"):format(event, tostring(err):sub(1, 140))) end
				end
			end
		end
	end
end

-- A nameplate comes or goes: its frame made first, as the game does.
function Bench:PlateAdded(unit, poolTake)
	local u = self.state.units[unit] or {}
	self.state.units[unit] = u
	u.exists = true
	local plate = self.plates[unit]
	-- (The game's faded pool frame this plate took, as recorded: "platePool"
	-- took, Bench:FadedPool.)
	local taken = not plate and poolTake and self.fadedPoolPlates and self.fadedPoolPlates[poolTake]
	if taken then self.fadedPoolPlates[poolTake] = nil end
	-- (A plate gone is kept and given to the next unit, as the game's pool does:
	-- Cinematic's hooks on it stay, and the game's layout pass runs through them.)
	if taken or (not plate and self.platePool and #self.platePool > 0) then
		plate = taken or table.remove(self.platePool)
		local kept = rawget(plate, "_simUnitFrame")
		if kept then -- (its unit frame back from the pool, shown: Bench:PlateRemoved)
			rawset(plate, "UnitFrame", kept)
			rawset(plate, "_simUnitFrame", nil)
			self:GameMethod(kept, "Show")
		end
		plate.namePlateUnitToken = unit
		plate.UnitFrame.unit = unit
		for _, f in ipairs(rawget(plate, "_simParts") or {}) do
			local was = rawget(f, "unit")
			if type(was) == "string" and was:find("^nameplate%d+$") then rawset(f, "unit", unit) end
		end
		self.plates[unit] = plate
	end
	if not plate then
		plate = CreateFrame("Frame", nil, WorldFrame)
		-- (Built from the recording's plate template where it has one.)
		if not self:BuildPlate(plate, unit) or not rawget(plate, "UnitFrame") then
			plate.UnitFrame = CreateFrame("Button", nil, plate)
			-- (Its name text, as every game plate has: without it the stub stood
			-- in, its GetFont gave no size and Plates/PlateParts.lua's name font
			-- errored on the bench, qb238.)
			if self.methods then plate.UnitFrame.name = self.methods.CreateFontString(plate.UnitFrame) end
		end
		plate.namePlateUnitToken = unit
		plate.UnitFrame.unit = unit
		self.plates[unit] = plate
	end
	plate:Show()
	-- (The game's driver lays it out in its own handler, before Cinematic's.)
	self:PlateLayoutPass(plate)
	self:Fire("NAME_PLATE_UNIT_ADDED", unit)
end
function Bench:PlateRemoved(unit)
	local plate = self.plates[unit]
	-- (Forever's plate driver, made before any addon, takes the event first:
	-- ClearUnit (the unit frame's unit nil, CompactUnitFrame_SetUnit) and
	-- ReleaseUnitFrame (back to its pool, hidden; plate.UnitFrame nil), so
	-- Cinematic's handlers find no unit frame on the plate
	-- (Blizzard_NamePlates.lua OnNamePlateRemoved, Blizzard_NamePlateBase.lua).
	-- The bench fired it with both still set: the removal ran its unit frame
	-- branch, ~0.04 ms a plate the game never pays (2026-12-06). The frame is
	-- kept with its plate and given back when that plate is next taken: both
	-- the game's pools are stacks, so the same order.)
	local unitFrame = plate and rawget(plate, "UnitFrame")
	if unitFrame and not (self.client == "retail" or self.client == "classic_era") then
		rawset(unitFrame, "unit", nil)
		self:GameMethod(unitFrame, "Hide")
		rawset(plate, "_simUnitFrame", unitFrame)
		rawset(plate, "UnitFrame", nil)
	end
	self:Fire("NAME_PLATE_UNIT_REMOVED", unit)
	if plate then
		plate:Hide()
		self.platePool = self.platePool or {}
		self.platePool[#self.platePool + 1] = plate
	end
	self.plates[unit] = nil
	if self.state.units[unit] then self.state.units[unit].exists = false end
end

-- The game's released plate unit frames Cinematic still held faded as the
-- recording started ("platePool" alphas, SimCore.lua Core.LookPlatePool): as
-- many hidden plates faded through Cinematic's own call, as the play before
-- the minute left them in the game's pool. Its plate keeper checks each one
-- every frame in a fight: about 8 a frame in qff5e's game, 5 plates up at
-- most; the bench's pool started empty. Before counting starts.
-- Each stays held until a plate up takes it as the recording says ("platePool"
-- took "nameplate3:2": that plate's add took the 2nd, SimCore.lua
-- Core.PoolTook): the game's pool is a stack (Pools.lua PopInactiveObject)
-- holding frames no addon can list, so when one comes back out can't be
-- worked out. Put in the bench's own pool instead, the next plate up took
-- each at once: the keeper ran 5.04/s against the game's 47.73 on q77f9;
-- kept out of it with nothing to take them, it ran every frame (82.41/s).
function Bench:FadedPool(stream)
	local alphas
	for _, entry in ipairs(stream) do
		if entry[2] == "s" and entry[3] == "platePool" and entry[4] == "alphas" then
			alphas = entry[5]
			break
		end
	end
	if alphas == nil then return 0 end
	-- (Each "took" marks the add of its plate before it: the recorder can see
	-- the frame only once the game's handler gave it, a moment after.)
	for i, entry in ipairs(stream) do
		if entry[2] == "s" and entry[3] == "platePool" and entry[4] == "took" then
			local unit, k = tostring(entry[5]):match("^(.+):(%d+)$")
			for j = i, 1, -1 do
				local e = stream[j]
				if e[2] == "e" and e[3] == "NAME_PLATE_UNIT_ADDED" and e[4] == unit then
					if entry[1] - e[1] <= 0.5 then e.poolTake = tonumber(k) end
					break
				end
			end
		end
	end
	self.fadedPoolPlates = {}
	local made, k = 0, 0
	for text in tostring(alphas):gmatch("[^|]+") do
		local alpha = tonumber(text)
		k = k + 1
		if alpha and alpha < 1 then
			local plate = CreateFrame("Frame", nil, WorldFrame)
			if not self:BuildPlate(plate, nil) or not rawget(plate, "UnitFrame") then
				plate.UnitFrame = CreateFrame("Button", nil, plate)
			end
			local ok, err = pcall(self.ns.SetPlateAlpha, plate, alpha)
			if not ok then Add(self.count.errors, ("faded pool plate: %s"):format(tostring(err):sub(1, 140))) end
			plate:Hide()
			plate.UnitFrame:Hide()
			self.fadedPoolPlates[k] = plate
			made = made + 1
		end
	end
	self.fadedPool = made
	return made
end

-- One scenario entry: { t, "e", event, args... } or { t, "s", unit, field, value }.
function Bench:Apply(entry)
	local kind = entry[2]
	if kind == "s" then
		local unit, field, value = entry[3], entry[4], entry[5]
		if unit == "player" then
			self.state.player[field] = value
		elseif unit == "cursor" then
			if field == "focus" then
				self.state.focus = value
			else
				self.state.cursor = value
			end
		elseif unit:find("^frame:") then
			-- (A game frame shown or hidden by the game's code: its Show or
			-- Hide, Cinematic's hooks on them run.)
			if field == "shown" then self:GameCall("F:" .. unit:sub(7) .. ":" .. (value and "Show" or "Hide")) end
			-- (A Cooldown Manager icon's cooldown as the game's refresh left it,
			-- just before the refresh's call: put on the icon, its start on the
			-- bench's clock. Cinematic's flash on ready reads them in its hook.)
			local iconField = type(field) == "string" and field:match("^icon_(.+)$")
			if iconField then
				local f = self:GameFrame(unit:sub(7))
				if value == "?" then value = SECRET end
				if iconField == "cooldownStartIn" then
					iconField = "cooldownStartTime"
					if type(value) == "number" then value = self.now + value end
				end
				if f then rawset(f, iconField, value) end
			end
		else
			local u = self.state.units[unit] or {}
			self.state.units[unit] = u
			u[field] = value
		end
	elseif kind == "e" then
		local event = entry[3]
		if event == "NAME_PLATE_UNIT_ADDED" then
			self:PlateAdded(entry[4], entry.poolTake)
		elseif event == "NAME_PLATE_UNIT_REMOVED" then
			self:PlateRemoved(entry[4])
		else
			-- (Its key down or up before the event goes out, as in the game.)
			if event == "MODIFIER_STATE_CHANGED" and self.mods and type(entry[4]) == "string" then
				self.mods[entry[4]] = tonumber(entry[5]) == 1 or nil
			end
			-- (A chat message's line goes into its window after the event, as
			-- the game's window adds it in its own handler: ChatFilters below,
			-- or the recording's AddMessage. Put in before, Cinematic's lines-
			-- only peek saw no new line and never showed a copy, qb5c4.)
			-- (The game sent it, so the client has it: one the docs lack means
			-- the docs are older than the client, not an error.)
			if self.data.HasEvent(event) == false then Add(self.count.docsLack, event) end
			-- (An argument recorded as a secret, "?", comes as one; inside a
			-- table too, UNIT_AURA's updateInfo, given as a fresh copy.)
			local function Arg(v)
				if v == "?" then return SECRET end
				if type(v) ~= "table" then return v end
				local copy = {}
				for k, x in pairs(v) do copy[k] = Arg(x) end
				return copy
			end
			local args, n = {}, 0
			for i = 4, table.maxn(entry) do
				n = n + 1
				args[n] = Arg(entry[i])
			end
			self:Fire(event, unpack(args, 1, n))
			if event:find("^CHAT_MSG_") then self:ChatFilters(event, unpack(args, 1, n)) end
		end
	elseif kind == "h" or kind == "u" then
		-- ("u": its caller not said, a secret stack: replayed as the game's,
		-- counted apart so the report says how many might be Cinematic's.)
		if kind == "u" and self.counting then Add(self.count.gameCallsUnsure, entry[3]) end
		local args, n = {}, 0
		for i = 4, table.maxn(entry) do
			n = n + 1
			local v = entry[i]
			if v == "?" then
				v = SECRET
			elseif type(v) == "string" and v:find("^F:") then
				v = self:GameFrame(v:sub(3))
			end
			args[n] = v
		end
		self:GameCall(entry[3], unpack(args, 1, n))
	end
end

-- A chat event's message filters (ChatFrame_AddMessageEventFilter), run by
-- each chat window registered for it, as the game's chat handler does; with
-- no map of the windows' events, by the first window alone (an assumption).
-- Then the message added to each window that kept it: the window's
-- AddMessage as the game's call, Cinematic's hooks on it run (its chat
-- history and line copies: "Chat line copies" ran 11 a second in the game's
-- city minute, never on the bench, qb238). The line is the message's text,
-- not the game's formatted one (an assumption). A recording with the game's
-- own lines (AddMessage calls, since 2026-12-01) replays those instead.
function Bench:ChatFilters(event, ...)
	local filters = self.chatFilters and self.chatFilters[event] or {}
	local mapped = false
	for _, f in ipairs(self.chatFrames or {}) do
		if rawget(f, "_gamePath") then mapped = true end
	end
	local text = ...
	for i, f in ipairs(self.chatFrames or {}) do
		if (mapped and f._events[event] ~= nil) or (not mapped and i == 1) then
			local kept = true
			for _, fn in ipairs(filters) do
				local ok, err = pcall(fn, f, event, ...)
				if not ok then Add(self.count.errors, ("chat filter %s: %s"):format(event, tostring(err):sub(1, 140))) end
				if ok and err == true then kept = false break end -- (filtered out: the rest don't see it)
			end
			if kept and type(text) == "string" and not self.chatLinesRecorded then
				self:GameMethod(f, "AddMessage", text)
			end
		end
	end
end

-- One of the game's own method calls on an object: its original as the
-- game's (not counted as Cinematic's), then Cinematic's hooks on it. Nests
-- (the plate layout pass's calls inside its UpdateAnchors): the outer call
-- stays the game's after an inner one's hooks ran; its errors counted.
function Bench:GameMethod(obj, name, ...)
	local h = self.hooks[obj] and self.hooks[obj][name]
	local orig = h and h.orig or obj[name]
	local was = self.gameCall
	self.gameCall = true
	if type(orig) == "function" then
		local ok, err = pcall(orig, obj, ...)
		if not ok then Add(self.count.errors, ("game call %s: %s"):format(name, tostring(err):sub(1, 140))) end
	end
	self.gameCall = false
	if h then
		local via = "game call " .. name
		for _, post in ipairs(h.posts) do
			local ok, err = pcall(self.RunPost, self, h, post, via, obj, ...)
			if not ok then Add(self.count.errors, ("hook %s: %s"):format(name, tostring(err):sub(1, 140))) end
		end
	end
	self.gameCall = was
end

-- One frame: the scenario's entries due (the game's events at the frame's
-- start), the timers due (by time, then the order asked), then every
-- visible frame's OnUpdate, the newest frame first (rule
-- all.frame.in-frame-order, Forever tested 2026-12-01).
function Bench:Step(dt)
	-- (Between frames, no job open: the paused collector's heap emptied once
	-- it's grown 200 MB past what was live after the last collection. A fixed
	-- limit collected every frame where other benches in the same Lua kept more
	-- than it live: simbench ran on for half an hour.)
	if self.counting and collectgarbage("count") > (self.gcLimit or math.huge) then
		collectgarbage("collect")
		collectgarbage("stop")
		self.gcLimit = collectgarbage("count") + 200000
	end
	self.now = self.now + dt
	local count = self.count
	self.prevEvents, self.curEvents = self.curEvents, {}
	local stream, i = self.stream, self.next
	while stream and stream[i] and stream[i][1] + self.start <= self.now do
		self:Apply(stream[i])
		i = i + 1
	end
	self.next = i
	local due = {}
	for k = #self.timers, 1, -1 do
		local t = self.timers[k]
		if t.cancelled then
			table.remove(self.timers, k)
		elseif t.at <= self.now then
			due[#due + 1] = t
		end
	end
	table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
	for _, t in ipairs(due) do
		if not t.cancelled then
			if self.counting then count.timersFired = count.timersFired + 1 end
			local depth = self:JobOpen("timer " .. t.made, t.every and "ticker" or "timer")
			local ok, err = pcall(t.fn, t)
			self:JobClose(depth)
			if not ok then Add(count.errors, ("timer %s: %s"):format(t.made, tostring(err):sub(1, 140))) end
			if t.every and not t.cancelled then
				t.times = t.times and t.times - 1
				if t.times == nil or t.times > 0 then
					t.at = t.at + math.max(t.every, dt)
				else
					t.cancelled = true
				end
			else
				t.cancelled = true
			end
		end
	end
	-- (Newest frame first: rule all.frame.in-frame-order.)
	local list = self.sorted.onUpdate
	if not list then
		local made = Sorted(self.onUpdates)
		list = {}
		for k = #made, 1, -1 do list[#list + 1] = made[k] end
		self.sorted.onUpdate = list
	end
	local ran = 0
	for _, f in ipairs(list) do
		local fn = self.onUpdates[f] and f._scripts.OnUpdate
		-- (A game frame's own OnUpdate, nothing of Cinematic's on it: the
		-- game's code, not run here.)
		if fn == GAME_ONUPDATE then fn = nil end
		if fn and Visible(f) then
			ran = ran + 1
			if self.counting then Add(count.onupdate, Name(f)) end
			local depth = self:JobOpen("frame: " .. Name(f), "every frame")
			local ok, err = pcall(fn, f, dt)
			self:JobClose(depth)
			if not ok then Add(count.errors, ("OnUpdate %s: %s"):format(Name(f), tostring(err):sub(1, 140))) end
		end
	end
	if self.counting then
		count.frames = count.frames + 1
		count.time = (count.time or 0) + dt -- (seconds played: frames vary in length)
		count.onupdateFrames = count.onupdateFrames + ran
		-- (Frames with the event this frame or the one before: the same
		-- window a changing run's events are taken from.)
		for event in pairs(self.curEvents) do Add(count.eventFrames, event) end
		for event in pairs(self.prevEvents) do
			if not self.curEvents[event] then Add(count.eventFrames, event) end
		end
		if self.ns.lastCinematic then
			count.cineFrames = count.cineFrames + 1
		else
			Add(count.cineOff, tostring(self.ns.cineOffWhy))
		end
	end
end

-- Logs in (a profile picked, as a player's first choice), settles, then
-- plays the scenario counting everything.
-- UIParent's children up to the game's total (scenario.topLevel, SimCore.lua
-- Core.TopLevel), from the ones the recording listed that the map doesn't
-- have: each a bare frame of its kind with its name (one already there left
-- out), shown or not, with as many bare children and regions as it had.
-- After Cinematic has loaded, so its own frames (in the game's total) count.
-- Cinematic's frame scan walks UIParent's children twice a round: with the
-- map's alone it was a quarter of the game's garbage (q844a, 2026-12-02).
function Bench:PadTopLevel(scenario)
	local top = type(scenario) == "table" and scenario.topLevel
	local total = type(top) == "table" and tonumber(top.total)
	local parent, M = rawget(_G, "UIParent"), self.methods
	if not (total and type(parent) == "table" and M) then return 0 end
	local made = 0
	local OBJECTS = { Texture = true, FontString = true, Line = true, MaskTexture = true }
	for _, entry in ipairs(top.frames or {}) do
		if #rawget(parent, "_children") >= total then break end
		local name = type(entry.name) == "string" and entry.name or nil
		if not (name and rawget(_G, name) ~= nil) then
			local kind = type(entry.kind) == "string" and not OBJECTS[entry.kind] and entry.kind or "Frame"
			local f = CreateFrame(kind, name, parent)
			rawset(f, "_gamePath", "top:" .. (name or "unnamed"))
			if entry.shown == false then rawset(f, "_shown", false) end
			for _ = 1, math.min(tonumber(entry.kids) or 0, 200) do CreateFrame("Frame", nil, f) end
			for _ = 1, math.min(tonumber(entry.regions) or 0, 200) do
				-- (A region, not a child: the stand-in lists a new texture among
				-- its parent's children too.)
				local region = M.CreateTexture(f)
				local kids = rawget(f, "_children")
				if kids[#kids] == region then kids[#kids] = nil end
			end
			made = made + 1
		end
	end
	self.paddedTopLevel = made
	return made
end

-- The prey widget types the recording's "widgets" preyTypes fact names
-- ("PreyHuntProgress=31,..."), put into Enum.UIWidgetVisualizationType before
-- the replay starts (UI/Tracking.lua reads them once, at its first prey
-- check, which comes in the settle before the stream's first fact), with
-- each type's info call on the bench's C_UIWidgetManager. Retail has no API
-- docs here, so its Enum was the stub, with no prey types: the prey check
-- stopped at once. Gives the number of types put in.
function Bench:WidgetEnum(scenario)
	local text
	for _, entry in ipairs(scenario.stream or {}) do
		if entry[2] == "s" and entry[3] == "widgets" and entry[4] == "preyTypes" then
			text = entry[5]
			break
		end
	end
	if type(text) ~= "string" or text == "" or not self.widgetManager then return 0 end
	local enum = rawget(_G, "Enum")
	if type(enum) ~= "table" or enum == self.wow.Stub then
		-- (Any other Enum table still the stub, as before.)
		local stub = self.wow.Stub
		enum = setmetatable({}, { __index = function() return stub end })
		rawset(_G, "Enum", enum)
	end
	local kinds = rawget(enum, "UIWidgetVisualizationType")
	if type(kinds) ~= "table" then
		kinds = {}
		rawset(enum, "UIWidgetVisualizationType", kinds)
	end
	if type(rawget(enum, "WidgetShownState")) ~= "table" then
		rawset(enum, "WidgetShownState", { Hidden = 0, Shown = 1 })
	end
	local n = 0
	for name, value in text:gmatch("([%w_]+)=(%-?%d+)") do
		kinds[name] = tonumber(value)
		self.widgetManager["Get" .. name .. "WidgetVisualizationInfo"] = self.Read("C_UIWidgetManager.Get" .. name
			.. "WidgetVisualizationInfo", self.widgetInfo, true)
		n = n + 1
	end
	return n
end

function Bench:Play(scenario, opts)
	opts = opts or {}
	self.scenario = scenario
	self:PadTopLevel(scenario)
	self:WidgetEnum(scenario)
	local ns = self.ns
	-- (With the player's saved settings, their own setup stands: no profile picked.)
	if ns.SetProfile and not (self.saved and not opts.profile) then ns.SetProfile(opts.profile or ns.DEFAULT_PROFILE) end
	self.profile = ns.ActiveProfile and ns.ActiveProfile()
	local dt = 1 / self.fps
	self:Fire("PLAYER_ENTERING_WORLD", true, false)
	self:Fire("LOADING_SCREEN_DISABLED")
	-- (A fight that ended header.sinceFight seconds before the recording, as
	-- the game had: Cinematic's calm timer runs on into the minute. The city
	-- minute after the questing one had it running, AllFaded and
	-- IsPlayerRecovering 12 to 14 a second in the game, never on the bench,
	-- qb238. Not counted.)
	-- (Counting starts as long after the login as the recording did
	-- (header.sinceLogin, 2 minutes at most), so work a login starts later,
	-- the profiles' warm-up 15 s in, falls where it did; 3 s without one.)
	local sinceLogin = tonumber(scenario.header and scenario.header.sinceLogin)
	local settle = opts.settle or (sinceLogin and math.min(120, math.max(3, sinceLogin))) or 3
	local sinceFight = tonumber(scenario.header and scenario.header.sinceFight)
	if sinceFight and sinceFight >= 0 and sinceFight < 300 then
		self.state.player.combat = true
		self:Fire("PLAYER_REGEN_DISABLED")
		for _ = 1, self.fps do self:Step(dt) end
		self.state.player.combat = false
		self:Fire("PLAYER_REGEN_ENABLED")
		-- (The settle below is part of that time: counting starts sinceFight after.)
		for _ = 1, math.floor(math.max(0, sinceFight - settle) * self.fps) do self:Step(dt) end
		if sinceFight < settle then settle = sinceFight end
	end
	for _ = 1, math.floor(settle * self.fps) do self:Step(dt) end
	-- (By time, entries with one time kept in their order: a recording writes a
	-- unit's changes just before the event about it, at the same time, and
	-- table.sort alone isn't stable.)
	local stream = {}
	for i, entry in ipairs(scenario.stream or {}) do stream[i] = { entry = entry, i = i } end
	table.sort(stream, function(a, b)
		if a.entry[1] ~= b.entry[1] then return a.entry[1] < b.entry[1] end
		return a.i < b.i
	end)
	for i, s in ipairs(stream) do stream[i] = s.entry end
	-- (A plate up when the recording started: its unit's facts at the start,
	-- no NAME_PLATE_UNIT_ADDED (the game sent that before), only its removal
	-- later. Added right after its start facts, as the game had it up: the
	-- flash minute's first plate came to the bench 13.8 s late, q219d.)
	do
		local first = stream[1] and stream[1][1]
		local added, startUp = {}, {}
		for _, entry in ipairs(stream) do
			if entry[1] ~= first then break end
			if entry[2] == "e" and entry[3] == "NAME_PLATE_UNIT_ADDED" then added[entry[4]] = true end
		end
		-- (After its last start fact: its GUID, reaction and the rest first.)
		local last = {}
		for i, entry in ipairs(stream) do
			if entry[1] ~= first then break end
			local unit = entry[3]
			if entry[2] == "s" and type(unit) == "string" and unit:find("^nameplate%d+$") and not added[unit] then
				if entry[4] == "exists" then startUp[unit] = entry[5] == true end
				last[unit] = i
			end
		end
		local at = {}
		for unit, i in pairs(last) do
			if startUp[unit] then at[#at + 1] = { i = i, unit = unit } end
		end
		table.sort(at, function(a, b) return a.i > b.i end)
		for _, put in ipairs(at) do
			table.insert(stream, put.i + 1, { first, "e", "NAME_PLATE_UNIT_ADDED", put.unit })
		end
		-- (Already moving when it started (its speed at the start over 0, no start event in its first
		-- moment): the PLAYER_STARTED_MOVING the game sent before, after that speed. The bench's login
		-- check ran before the speed was set, so the walk minute (streetwalk, run q3275) played as
		-- standing: Cinematic's walking work never ran. 2026-12-04.)
		local speedAt, started
		for i, entry in ipairs(stream) do
			if entry[1] ~= first then break end
			if entry[2] == "s" and entry[3] == "player" and entry[4] == "speed" then
				speedAt = (tonumber(entry[5]) or 0) > 0 and i or nil
			end
			if entry[2] == "e" and entry[3] == "PLAYER_STARTED_MOVING" then started = true end
		end
		if speedAt and not started then
			table.insert(stream, speedAt + 1, { first, "e", "PLAYER_STARTED_MOVING" })
		end
	end
	self:FadedPool(stream)
	-- (A chat event's window lines come just before it in a recording, at the
	-- same time: the game's chat window handles the event, its filters (and
	-- Cinematic's lines-only peek, noting where the window is up to) then
	-- AddMessage, before the recorder's own handler writes the event. Put
	-- after it here, so the peek finds its new line, as in the game: before
	-- it, no copy ever showed on the bench, qb5c4.)
	for i = 2, #stream do
		local entry = stream[i]
		if entry[2] == "e" and type(entry[3]) == "string" and entry[3]:find("^CHAT_MSG_") then
			local j = i - 1
			while j >= 1 and stream[j][1] == entry[1] and (stream[j][2] == "h" or stream[j][2] == "u")
				and type(stream[j][3]) == "string" and stream[j][3]:find(":AddMessage$") do
				j = j - 1
			end
			if j < i - 1 then
				local lines = {}
				for k = j + 1, i - 1 do lines[#lines + 1] = stream[k] end
				stream[j + 1] = entry
				for k, line in ipairs(lines) do stream[j + 1 + k] = line end
			end
		end
	end
	self.stream = stream
	-- (The game's own chat window lines recorded: replayed as they came, and
	-- the bench's own from chat events left out, or each would add twice.)
	self.chatLinesRecorded = false
	for _, entry in ipairs(stream) do
		if (entry[2] == "h" or entry[2] == "u") and type(entry[3]) == "string" and entry[3]:find(":AddMessage$") then
			self.chatLinesRecorded = true
			break
		end
	end
	self.next, self.start = 1, self.now
	-- (The tick steps' names, as ns.StartProfile takes them: each function's
	-- key on ns. Profiling on for the steps to be reported: see Install.)
	self.stepNames = {}
	for key, value in pairs(ns) do
		if type(value) == "function" then self.stepNames[value] = key end
	end
	-- (opts.plain: Cinematic's own profiling left off, as players run it: its
	-- profiling builds texts of its own (ProfileCount's) that count as garbage
	-- and work. The calibration keeps it on, as its game recording had it.)
	ns.profiling = not opts.plain
	self.plain = opts.plain and true or false
	-- (The collector paused while counting, so each job's memory growth is
	-- its garbage; a full collection between frames when it's grown big.)
	collectgarbage("collect")
	collectgarbage("stop")
	self.gcLimit = collectgarbage("count") + 200000 -- (200 MB over what's live now)
	self.counting = true
	-- Each recorded frame's own length (ms), as the game ran them: code that
	-- runs when enough time has built up (the update tick's steps) runs as
	-- often as it did. A fixed length made the tick's steps run 19% too
	-- seldom, calibration 2026-12-01. opts.fixed (or a scenario with no
	-- frame lengths): every frame 1/fps.
	local lengths = not opts.fixed and type(scenario.frames) == "table" and #scenario.frames > 0 and scenario.frames
	if lengths then
		self.frameLengths = true
		for _, ms in ipairs(lengths) do
			local step = (tonumber(ms) or 0) / 1000
			if step > 0 then self:Step(step) end
		end
	else
		local frames = math.floor((scenario.header.length or 10) * self.fps)
		for _ = 1, frames do self:Step(dt) end
	end
	ns.profiling = false
	self.counting = false
	collectgarbage("restart")
	return self.count
end

-- The engine map's thresholds: choices for proposing, not game facts.
local MAP = {
	everyFrame = 0.5, -- runs in at least half the frames: a frame job
	keep = 0.8,       -- changes something in at least this share of its runs: keep it where it is
	idle = 0.2,       -- changes something in under this share: it mostly runs for nothing
	busy = 10,        -- an event job run this many times a second or more: busy
	lift = 2,         -- an event counts as what sets a job off if it comes before its changing runs
	                  -- this many times more often than before any frame
	streak = 3,       -- changing in streaks this many frames long on average: something animating
}
Bench.MAP = MAP

-- Each job: where it runs now, how often, how often it changes anything, and
-- the cheapest engine its numbers point to. Lines for the report.
function Bench:EngineMap()
	local out = {}
	local function Say(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
	local c = self.count
	local frames = math.max(c.frames, 1)
	local seconds = self:Seconds()
	-- (Left out: an entry whose runs nearly all ran a named job, which stands
	-- for it. A section run mostly inside another is listed as part of it.)
	local list, parts, hidden = {}, {}, 0
	for name, job in pairs(self.jobs) do
		if job.runs > 0 then
			local nested = 0
			for _, n in pairs(job.parents or {}) do nested = nested + n end
			if job.entry and (job.withChild or 0) >= 0.9 * job.runs then
				hidden = hidden + 1
			elseif nested > job.runs / 2 then
				local top, topN = nil, 0
				for parent, n in pairs(job.parents) do
					if n > topN or (n == topN and parent < top) then top, topN = parent, n end
				end
				parts[top] = parts[top] or {}
				table.insert(parts[top], name)
			else
				list[#list + 1] = { name = name, job = job }
			end
		end
	end
	table.sort(list, function(a, b)
		if a.job.runs ~= b.job.runs then return a.job.runs > b.job.runs end
		return a.name < b.name
	end)
	Say("-- engine map: every job, where it runs, how often it changes anything (%d jobs; %d bench entries left"
		.. " out, each standing for the named job it ran)", #list, hidden)
	Say("   (a change: a frame call or game setting given something other than it last had, or the view moved:")
	Say("    MoveView*, zoom, SetView. Reads aren't changes. Proposals follow the thresholds below: for weighing,")
	Say("    not decided. Not calibrated against the game's profiler yet: plan step 6.)")
	Say("   thresholds: a frame job runs in >= %d%% of frames; keep >= %d%% of runs changing; idle < %d%%;"
		.. " busy event >= %d runs/s; set off by: an event %dx likelier before a changing run; animating: streaks of"
		.. " >= %d frames", MAP.everyFrame * 100, MAP.keep * 100, MAP.idle * 100, MAP.busy, MAP.lift, MAP.streak)
	-- (frame reads: a frame's own getters, GetPoint and the like; KB/s: the
	-- garbage Cinematic made in it, its parts' apart, the bench's own left out.)
	local totalKb = 0
	-- (A part the code weighs itself, codeKb, is in its job's too: not added twice.)
	for _, job in pairs(self.jobs) do
		if not job.codeKb then totalKb = totalKb + (job.kb or 0) end
	end
	-- (self.hideGarbage: left out, "-": two benches in one Lua differ in it,
	-- the second finding the first's strings made; one process each agree.)
	Say("   garbage: %s KB a second in all%s", self.hideGarbage and "-" or ("%.1f"):format(totalKb / seconds),
		self.plain and " (Cinematic's profiling off, as players run it)" or " (Cinematic's profiling on: its own texts count)")
	Say("   %8s %7s %8s %9s %9s %8s %8s %7s  %s", "runs/s", "frames", "changing", "changes/s", "no-op/s", "reads/s",
		"fread/s", "KB/s", "job: where now -> proposal")
	for _, row in ipairs(list) do
		local job = row.job
		local share = job.frames / frames
		local useful = job.useful / job.runs
		local vias = {}
		for via, n in pairs(job.via) do vias[#vias + 1] = { via, n } end
		table.sort(vias, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
		local main = vias[1] and vias[1][1] or "?"
		local where = {}
		for k = 1, math.min(#vias, 3) do where[k] = vias[k][1] end
		-- What sets it off: events likelier before its changing runs than before any frame.
		local lifts = {}
		for event, n in pairs(job.eventsBefore) do
			local base = (c.eventFrames[event] or 0) / frames
			local here = n / math.max(job.useful, 1)
			if n >= 3 and base > 0 and here >= 0.5 and here / base >= MAP.lift then
				lifts[#lifts + 1] = { event, here / base }
			end
		end
		table.sort(lifts, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
		local by = {}
		for k = 1, math.min(#lifts, 3) do by[k] = lifts[k][1] end
		local proposal
		if main == "every frame" or share >= MAP.everyFrame then
			if useful >= MAP.keep then
				proposal = "keep on the frame loop: changes something most frames"
			elseif useful < MAP.idle then
				local streak = (job.usefulFrames or 0) / math.max(job.streaks or 1, 1)
				if streak >= MAP.streak then
					proposal = ("frame loop only while changing (changes in streaks of %.0f frames, idle between)"):format(streak)
						.. (#by > 0 and (", woken by " .. table.concat(by, ", ")) or "")
				elseif #by > 0 then
					proposal = "off the frame loop: on " .. table.concat(by, ", ")
				elseif job.useful > 1 then
					proposal = ("off the frame loop: a timer (changes about every %.1f s)"):format(seconds / job.useful)
				else
					proposal = job.useful == 1 and "off the frame loop: changed something once only"
						or "off the frame loop: changed nothing here"
				end
			else
				proposal = "frame loop only while changing (asleep when idle)"
					.. (#by > 0 and (", woken by " .. table.concat(by, ", ")) or "")
			end
		elseif main:find("^event ") then
			local perSecond = job.runs / seconds
			if perSecond >= MAP.busy then
				proposal = ("busy event (%.0f/s): a cooldown, once a frame or every X s, with a trailing run"):format(perSecond)
			elseif useful < MAP.idle then
				proposal = "on its event, but mostly changes nothing: check before working"
			else
				proposal = "fine on its event"
			end
		elseif main == "timer" or main == "ticker" then
			proposal = useful < MAP.idle and (#by > 0 and ("timer mostly idle: on " .. table.concat(by, ", ") .. " instead")
				or "timer mostly idle: slower") or "fine on its timer"
		else
			proposal = "-"
		end
		Say("   %8.1f %6.0f%% %7.0f%% %9.1f %9.1f %8.1f %8.1f %7s  %s: %s -> %s", job.runs / seconds, share * 100,
			useful * 100, job.changes / seconds, (job.calls - job.changes) / seconds, job.reads / seconds,
			job.frameReads / seconds, self.hideGarbage and "-" or ("%.1f"):format(job.kb / seconds), row.name,
			table.concat(where, ", "), proposal)
		if parts[row.name] then
			table.sort(parts[row.name])
			-- (Each part's own reads and garbage, where it has any.)
			local named = {}
			for _, part in ipairs(parts[row.name]) do
				local pj = self.jobs[part]
				local extra = pj and (pj.reads + pj.frameReads > 0 or (pj.kb > 0 and not self.hideGarbage))
					and (" (%.0f reads/s, %.0f fread/s, %s KB/s)"):format(pj.reads / seconds, pj.frameReads / seconds,
						self.hideGarbage and "-" or ("%.1f"):format(pj.kb / seconds)) or ""
				named[#named + 1] = part .. extra
			end
			Say("   %64s   its parts: %s", "", table.concat(named, ", "))
		end
	end
	return out
end

-- Every job as the game's profiler gives a row: its garbage and time with its
-- parts' (kbAll, cpuAll), runs a frame, and its share of the bench's time.
-- Sorted by garbage. Time is os.clock on the bench (Lua on the stand-in, the
-- bench's own counting and the stand-in's answers left out): not the game's
-- milliseconds, a ranking. { name, kbs, kbCall, perFrame, ms, share, parent, codeKb }.
function Bench:JobRows()
	local seconds, frames = self:Seconds(), math.max(self.count.frames, 1)
	local total = 0
	for _, job in pairs(self.jobs) do
		-- (The bench's entries only: every other job runs inside one.)
		if job.runs > 0 and job.entry then total = total + job.cpuAll end
	end
	local rows = {}
	for name, job in pairs(self.jobs) do
		if job.runs > 0 then
			local parent
			for p in pairs(job.parents or {}) do parent = parent and (parent .. ", " .. p) or p end
			rows[#rows + 1] = { name = name, kbs = job.kbAll / seconds, kbCall = job.kbAll / job.runs,
				perFrame = job.runs / frames, ms = job.cpuAll / frames * 1000,
				share = total > 0 and job.cpuAll / total or 0, parent = parent, codeKb = job.codeKb, runs = job.runs,
				estMs = self:EstimateMs(job), entry = job.entry }
		end
	end
	table.sort(rows, function(a, b)
		if a.kbs ~= b.kbs then return a.kbs > b.kbs end
		return a.name < b.name
	end)
	return rows
end

-- What the game's calls cost the game (Tools/sim/callcost.lua, measured in
-- the game by /cine debug simcalturn): the table, or nil when it can't load.
-- (CINE_CALLCOST: another table's file, for the offline checks' made-up costs.)
function Bench.CallCost(path)
	local env = os.getenv and os.getenv("CINE_CALLCOST")
	local ok, t = pcall(dofile, path or (env ~= "" and env) or "Tools/sim/callcost.lua")
	if ok and type(t) == "table" and type(t.calls) == "table" then return t end
	return nil
end
-- A call kind's cost ({ direct, frame, under }), through the aliases (SetShown is a Show).
function Bench.KindCost(cost, kind)
	if not cost then return nil end
	return cost.calls[kind] or (cost.alias and cost.alias[kind] and cost.calls[cost.alias[kind]]) or nil
end
-- The game's ms for the bench's one: the Lua speed probe (SimCore.lua's
-- LUA_PROBE) timed here, the game's ms over it. The game's ms: callcost.lua's
-- luaProbeFitMs where it has one (fitted on a recording's own profiled rows:
-- the probe ms a run that makes the bench's us the game's, frametime.lua's
-- "fits" line), else the game's own run of the probe (luaProbeMs). nil when
-- neither is there. The bench's probe ms: the mean of its timings so far
-- (Bench.TimeLuaProbe, about 0.8 s each; timed once here if none yet).
-- Gives the scale, the bench's probe ms a run, and how ("fitted" or "probe").
-- (frametime.lua times it before the play and after: once after only, a
-- play whose Lua ran 1.6x slow with other work on the PC came out x2.05
-- the game's on q38ed's minute, x1.13 and x1.34 the other runs, 2026-12-03.)
-- (The probe's own game ms made every row about 2x heavy: the game ran it
-- 30.36 ms, the fit came to 14.3 to 16.5 on the same minute, q79b7. The
-- probe stays as the bench's pace: with other sessions busy the bench's Lua
-- a frame swung 1.29 to 1.99 ms over 3 runs and its probe 15.25 to 23.25
-- with it, the scaled us 2.86 to 3.25. A second probe making nothing was
-- tried: the game ran it x2.4 to x2.6, further off. Taken out.)
local luaProbeTimes = {}
-- One timing of the bench's probe, its ms a run (nil if the probe can't be
-- read), kept for LuaScale's mean.
function Bench.TimeLuaProbe()
	local f = io.open("Tools/sim/recorder/SimCore.lua", "rb")
	if not f then return nil end
	local src = f:read("*a")
	f:close()
	local text = src:match("Core%.LUA_PROBE = %[==%[\r?\n(.-)%]==%]")
	local n = tonumber(src:match("Core%.LUA_PROBE_N = (%d+)"))
	local fn = text and n and loadstring(text)
	if not fn then return nil end
	-- (The fastest of the runs in 0.8 s, as the game's is the fastest of 7:
	-- other work on the PC only ever slows a run, and the bench's mean
	-- swung 18 to 31 ms run to run with other sessions busy.)
	collectgarbage("collect")
	local best, t0 = math.huge, clock()
	repeat
		collectgarbage("stop")
		local a = clock()
		fn(n * 4) -- (four runs' worth at once: os.clock ticks a millisecond)
		best = math.min(best, clock() - a)
		collectgarbage("restart")
		collectgarbage("collect")
	until clock() - t0 >= 0.8
	local ms = best * 1000 / 4
	luaProbeTimes[#luaProbeTimes + 1] = ms
	return ms
end
-- The probe's timings so far, ms each (a copy).
function Bench.LuaProbeTimes()
	local copy = {}
	for i, ms in ipairs(luaProbeTimes) do copy[i] = ms end
	return copy
end
function Bench.LuaScale(cost)
	cost = cost or Bench.CallCost()
	local fitted = cost and tonumber(cost.luaProbeFitMs)
	local gameMs = fitted or (cost and tonumber(cost.luaProbeMs))
	if not gameMs then return nil end
	if #luaProbeTimes == 0 and not Bench.TimeLuaProbe() then return nil end
	local sum = 0
	for _, ms in ipairs(luaProbeTimes) do sum = sum + ms end
	local benchMs = sum / #luaProbeTimes
	return gameMs / benchMs, benchMs, fitted and "fitted" or "probe"
end

-- The stand-in's own Lua a call leaves in the job's time, in os.clock seconds
-- a call: { call = a counted call (SetAlpha), read = a game read (UnitExists),
-- frame = a frame read (GetNumPoints) }. The way into the stand-in and out
-- (the method looked up, the wrapper, its clock and memory reads) is outside
-- the benchCpu brackets, but the game's direct cost a call already holds the
-- call's Lua side (Dev/SimCalibrateTest.lua: a call's loop against an empty
-- one), so the bench takes these off its jobs. (Turning, q38ed's minute: 0.12
-- to 0.5 us a call, about 1,200 calls a frame: 0.33 ms a frame of the bench's
-- Lua counted as ours.) Timed once a bench, after it played: its counts and
-- jobs put back as they were.
local LEAK_N = 50000
function Bench:StandInLeak()
	if self.leak then return self.leak end
	local none = { call = 0, read = 0, frame = 0 }
	local stack = Stack(self)
	local make, unitExists = rawget(_G, "CreateFrame"), rawget(_G, "UnitExists")
	if #stack > 0 or self.gameCall or type(make) ~= "function" or type(unitExists) ~= "function" then return none end
	local f = make("Frame", nil, rawget(_G, "UIParent"))
	f:SetPoint("CENTER")
	local keep = {}
	for k, v in pairs(self.count) do
		if type(v) == "table" then
			local copy = {}
			for k2, v2 in pairs(v) do copy[k2] = v2 end
			keep[k] = copy
		else
			keep[k] = v
		end
	end
	local was = { counting = self.counting, benchCpu = self.benchCpu, benchKb = self.benchKb, creditSeen = self.creditSeen }
	local NAME = "(the stand-in's leak, timed)"
	-- (The middle of 5 runs, not the fastest: a job runs once, slowed as the PC
	-- is, and the fastest left a third of a calls-only job's time in it with
	-- other sessions busy.)
	local function Per(body)
		local runs = {}
		for i = 1, 5 do
			self.jobs[NAME] = nil
			self.counting = true
			local d = self:JobOpen(NAME, "timed")
			body(LEAK_N)
			self:JobClose(d)
			self.counting = false
			runs[i] = self.jobs[NAME].cpu
		end
		table.sort(runs)
		return runs[3] / LEAK_N
	end
	local ok, empty, call, read, frame = pcall(function()
		return Per(function(n) for _ = 1, n do end end),
			Per(function(n) for i = 1, n do f:SetAlpha(i % 2) end end),
			Per(function(n) for _ = 1, n do unitExists("target") end end),
			Per(function(n) for _ = 1, n do f:GetNumPoints() end end)
	end)
	self.jobs[NAME] = nil
	for k, v in pairs(keep) do
		local now = self.count[k]
		if type(v) == "table" and type(now) == "table" then
			for k2 in pairs(now) do now[k2] = nil end
			for k2, v2 in pairs(v) do now[k2] = v2 end
		else
			self.count[k] = v
		end
	end
	self.counting, self.benchCpu, self.benchKb, self.creditSeen = was.counting, was.benchCpu, was.benchKb, was.creditSeen
	f:Hide()
	if not ok then return none end
	self.leak = { call = math.max(0, call - empty), read = math.max(0, read - empty), frame = math.max(0, frame - empty) }
	return self.leak
end

-- A job's ms a frame as the game's profiler would give its row: its Lua (with
-- its parts', less the stand-in's own a call: Bench:StandInLeak) at the game's
-- speed, and the game's own time in the calls and reads it made (their direct
-- cost). nil when the costs aren't measured.
function Bench:EstimateMs(job)
	local cost = self.callCost
	if cost == nil then
		cost = Bench.CallCost() or false
		self.callCost = cost
	end
	local scale = cost and cost.measured and Bench.LuaScale(cost)
	if not scale then return nil end
	local leak = self:StandInLeak()
	local ms, calls = 0, 0
	for kind, n in pairs(job.callsAll or {}) do
		calls = calls + n
		local c = Bench.KindCost(cost, kind)
		if c and tonumber(c.direct) then ms = ms + n * c.direct end
	end
	local lua = (job.cpuAll or 0) - calls * leak.call - (job.readsAll or 0) * leak.read
		- (job.frameReadsAll or 0) * leak.frame
	ms = ms + math.max(0, lua) * 1000 * scale
	local reads = cost.reads or {}
	ms = ms + (job.readsAll or 0) * (tonumber(reads.game and reads.game.direct) or 0)
		+ (job.frameReadsAll or 0) * (tonumber(reads.frame and reads.frame.direct) or 0)
	return ms / math.max(self.count.frames, 1)
end

-- The game's work for Cinematic's calls, a second: each counted kind's calls
-- a second and its frame cost (direct where the frame's wasn't told apart).
-- { measured, kinds = { { kind, perSecond, msCall, msSecond, how } }, total, unmeasured = { { kind, perSecond } } }
function Bench:GameWork()
	local cost = Bench.CallCost()
	local seconds = math.max(self:Seconds(), 1e-6)
	local out = { measured = cost and cost.measured, kinds = {}, unmeasured = {}, total = 0 }
	for kind, n in pairs(self.count.calls) do
		local c = cost and cost.measured and Bench.KindCost(cost, kind)
		local perSecond = n / seconds
		local msCall, how = c and tonumber(c.frame), "frame"
		if c and not msCall then msCall, how = tonumber(c.direct), "direct" end
		if msCall then
			out.kinds[#out.kinds + 1] = { kind, perSecond, msCall, perSecond * msCall, how }
			out.total = out.total + perSecond * msCall
		else
			out.unmeasured[#out.unmeasured + 1] = { kind, perSecond }
		end
	end
	table.sort(out.kinds, function(a, b) if a[4] ~= b[4] then return a[4] > b[4] end return a[1] < b[1] end)
	table.sort(out.unmeasured, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
	return out
end

-- Seconds played while counting (each frame's own length added up).
function Bench:Seconds()
	local c = self.count
	return (c.time and c.time > 0) and c.time or c.frames / self.fps
end

function Bench:Report()
	local c, data, h = self.count, self.data, self.scenario and self.scenario.header or {}
	local out = {}
	local function Say(fmt, ...) out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
	local seconds = self:Seconds()
	Say("== %s | %s | %s | profile %s | %s | %.0f s | %d frames", h.name or "?", self.client, self.toc,
		tostring(self.profile), self.frameLengths and "the recording's own frame lengths" or (self.fps .. " fps"),
		seconds, c.frames)
	if h.synthetic then Say("SYNTHETIC: made up to test the bench, not a recording of the game. Its numbers aren't findings.") end
	Say("in CineMode %d%% of the frames", c.frames > 0 and math.floor(c.cineFrames / c.frames * 100 + 0.5) or 0)
	for _, e in ipairs((Top(c.cineOff, 3))) do Say("  off %d%%: %s", math.floor(e[2] / c.frames * 100 + 0.5), e[1]) end
	Say("")
	Say("-- game data used")
	local rules = 0
	for _ in pairs(data.rules) do rules = rules + 1 end
	Say("engine rules: %d", rules)
	Say("API docs: %s", data.docs and (data.docs.count .. " functions and events") or "missing")
	Say("console settings: %s", data.cvars and (data.cvars.count .. " (" .. tostring(data.cvars.header) .. ")") or "missing")
	for _, m in ipairs(data.missing) do Say("  missing: %s", m) end
	Say("behaviours from engine rules:")
	for what, id in pairs(RULES) do
		local rule = data.rules[id]
		local here = data.Rule(id)
		Say("  %-10s %s: %s%s", what, id, rule and rule.status or "NO SUCH RULE",
			rule and not here and (ALWAYS[what] and (" (not run on " .. self.client .. ": done here too, an assumption)")
				or (" (not for " .. self.client .. ": not applied)")) or "")
	end
	Say("assumptions (no rule yet):")
	for _, a in ipairs(ASSUMPTIONS) do Say("  %s", a) end
	Say("")
	Say("-- loops (OnUpdate)")
	Say("%.1f OnUpdates run a frame on average", c.frames > 0 and c.onupdateFrames / c.frames or 0)
	local top, n = Top(c.onupdate, 25)
	for _, e in ipairs(top) do Say("  %5.1f%% of frames  %s", e[2] / math.max(c.frames, 1) * 100, e[1]) end
	if n > #top then Say("  (%d more)", n - #top) end
	Say("")
	Say("-- events (sent, and handler calls)")
	local events, en = Top(c.events, 20)
	for _, e in ipairs(events) do Say("  %6.1f/s  %s", e[2] / math.max(seconds, 1e-6), e[1]) end
	if en > #events then Say("  (%d more kinds)", en - #events) end
	local handlers, hn = Top(c.handlers, 20)
	for _, e in ipairs(handlers) do Say("  %6.1f/s  %s", e[2] / math.max(seconds, 1e-6), e[1]) end
	if hn > #handlers then Say("  (%d more)", hn - #handlers) end
	Say("")
	Say("-- timers: %d fired", c.timersFired)
	local timers, tn = Top(c.timersMade, 15)
	for _, e in ipairs(timers) do Say("  %6d made  %s", e[2], e[1]) end
	if tn > #timers then Say("  (%d more)", tn - #timers) end
	Say("")
	-- (The profiler's counts ("tick busy: ...", "tick rest ran: ..."), as a
	-- share of frames like the game's recording reads them: why a loop woke.
	-- Profiled runs only; a plain run makes none. 2026-12-04.)
	local pcounts, pn = Top(c.profileCounts, 40)
	if #pcounts > 0 then
		Say("-- the profiler's counts (a frame: the game's recording's measure; top 40)")
		for _, e in ipairs(pcounts) do Say("  %7.3f  %s", e[2] / math.max(c.frames, 1), e[1]) end
		if pn > #pcounts then Say("  (%d more)", pn - #pcounts) end
		-- (The camera director's own counts, however small, past the top 40:
		-- "director: camera changed on a tick (fight)" says whether a fight's
		-- timer steps ever change the camera, 2026-12-07.)
		local shown = {}
		for _, e in ipairs(pcounts) do shown[e[1]] = true end
		for name, n in pairs(c.profileCounts) do
			if not shown[name] and tostring(name):find("^director") then
				Say("  %7.3f  %s (%d in all)", n / math.max(c.frames, 1), name, n)
			end
		end
		Say("")
	end
	Say("-- reads of the game (a second)")
	local reads = Top(c.reads, 20)
	for _, e in ipairs(reads) do Say("  %8.1f  %s", e[2] / math.max(seconds, 1e-6), e[1]) end
	Say("-- calls into the game (a second)")
	local calls = Top(c.calls, 20)
	for _, e in ipairs(calls) do Say("  %8.1f  %s", e[2] / math.max(seconds, 1e-6), e[1]) end
	Say("")
	Say("-- blocked")
	local blocked = Top(c.blocked)
	if #blocked == 0 then Say("  none") end
	for _, e in ipairs(blocked) do Say("  x%d %s", e[2], e[1]) end
	-- (A game frame's name or a function's: the docs say which when they're
	-- here; else by the name's ending.)
	local frames, functions = {}, {}
	for name, n in pairs(c.asked) do
		local isFunction = data.HasFunction(name)
		if isFunction == nil then
			isFunction = not (name:find("Frame%d*$") or name:find("ButtonFrame$") or name:find("Panel$")
				or name:find("Bar$") or name:find("Button%d*$") or name:find("Tooltip$") or name:find("List$")
				or name:find("Manager$") or name:find("Mixin$") or name:find("^C_"))
		end
		if isFunction then functions[name] = n else frames[name] = n end
	end
	for _, group in ipairs({ { "functions", functions }, { "game frames and tables", frames } }) do
		Say("-- asked, not modelled: %s (the stand-in's stub answered)", group[1])
		local asked, an = Top(group[2], 25)
		if #asked == 0 then Say("  none") end
		for _, e in ipairs(asked) do
			-- (The docs list functions, events and C_ namespaces' functions, never
			-- frames: a frame gets no docs note.)
			local has
			if group[2] == functions then
				has = data.HasFunction(e[1])
			elseif e[1]:find("^C_") then
				has = data.HasNamespace(e[1])
			end
			Say("  x%-6d %s%s", e[2], e[1], has == nil and "" or (has and "  (in this client's docs)"
				or "  (NOT in this client's docs)"))
		end
		if an > #asked then Say("  (%d more)", an - #asked) end
	end
	for _, line in ipairs(self:EngineMap()) do Say("%s", line) end
	local lack = Top(c.docsLack, 20)
	if #lack > 0 then
		Say("-- events the game sent that its API docs lack (the docs are older than the client: export them again)")
		for _, e in ipairs(lack) do Say("  x%d %s", e[2], e[1]) end
	end
	Say("-- errors (a loop that errors on the stand-in counts wrong: fix the bench or the scenario)")
	local errors = Top(c.errors, 15)
	if #errors == 0 then Say("  none") end
	for _, e in ipairs(errors) do Say("  x%d %s", e[2], e[1]) end
	for reason, n in pairs(c.stops) do Say("  Cinematic stopped itself x%d: %s", n, reason) end
	-- (What our calls cost the game, from the costs measured in the game
	-- (Tools/sim/callcost.lua); Tools/sim/compare.py sets two of these side
	-- by side. Its lines: calls a second, ms a call, ms a second, the kind.)
	local work = self:GameWork()
	if work.measured then
		Say("-- the game's work for our calls (Tools/sim/callcost.lua, %s; ms a call: the frame's, or direct where the"
			.. " frame's was under its spread)", tostring(work.measured))
		Say("   %9s %10s %11s  %s", "calls/s", "ms a call", "ms a second", "kind")
		for _, k in ipairs(work.kinds) do Say("   %9.1f %10.4f %11.3f  %s (%s)", k[2], k[3], k[4], k[1], k[5]) end
		Say("   in all: %.3f ms a second of the game's work, %.4f ms a frame", work.total,
			work.total / math.max(c.frames, 1) * seconds)
		local list = {}
		for _, k in ipairs(work.unmeasured) do list[#list + 1] = ("%s %.1f/s"):format(k[1], k[2]) end
		Say("   kinds not measured: %s", #list > 0 and table.concat(list, ", ") or "none")
		local us, lua = 0, 0
		for _, job in pairs(self.jobs) do
			if job.runs > 0 and job.entry then
				us = us + (self:EstimateMs(job) or 0)
				lua = lua + job.cpuAll
			end
		end
		local scale, benchMs, how = Bench.LuaScale()
		-- (Timed, so it differs run to run: left out with the garbage when two plays
		-- are set side by side (simbench's determinism check failed on it).)
		if self.hideGarbage then
			Say("   us, estimated: - (timed: left out)")
		else
			Say("   us, estimated: %.3f ms a frame (our Lua %.3f at the game's speed: the bench's x%.2f, its probe %.2f ms"
				.. " here, %.2f %s; and the calls' and reads' own)", us,
				lua * 1000 * (scale or 0) / math.max(c.frames, 1), scale or 0, benchMs or 0,
				tonumber(self.callCost and (self.callCost.luaProbeFitMs or self.callCost.luaProbeMs)) or 0,
				how == "fitted" and "fitted on a recording's rows" or "in the game")
		end
	else
		Say("-- the game's work for our calls: not measured yet (Tools/sim/callcost.lua; /cine debug simcalturn)")
	end
	-- (As the game's "garbage by row" (/cine debug perf, collection paused):
	-- each with its parts'. Tools/sim/garbage.lua sets them against a game
	-- log. Last, after the errors: Tools/sim/compare.py reads the engine map
	-- up to them.)
	if not self.hideGarbage then
		Say("-- garbage and time by job, each with its parts' (top 25; time: the bench's os.clock, a ranking, NOT"
			.. " calibrated to the game's ms)")
		Say("   %8s %9s %8s %9s %6s  %s", "KB/s", "KB/call", "calls/fr", "bench ms", "time%", "job")
		for k, row in ipairs(self:JobRows()) do
			if k > 25 then break end
			Say("   %8.2f %9.3f %8.2f %9.4f %5.1f%%  %s%s%s", row.kbs, row.kbCall, row.perFrame, row.ms, row.share * 100,
				row.name, row.parent and (" (under " .. row.parent .. ")") or "", row.codeKb and " [its code's measure]" or "")
		end
	end
	-- (CINE_BENCH_BYTIME=N: the top N jobs by the game's ms estimated, for
	-- "where does the time go", which the garbage order above hides. Last, so
	-- compare.py's reading is unchanged. 2026-12-04, still vs moving.)
	local byTime = tonumber(os.getenv and os.getenv("CINE_BENCH_BYTIME") or "")
	if byTime and byTime > 0 then
		local rows = self:JobRows()
		table.sort(rows, function(a, b)
			local x, y = a.estMs or a.ms, b.estMs or b.ms
			if x ~= y then return x > y end
			return a.name < b.name
		end)
		Say("-- time by job (top %d; est ms a frame: the game's, estimated as above; bench ms: os.clock)", byTime)
		Say("   %8s %9s %8s %8s  %s", "est ms", "bench ms", "calls/fr", "KB/s", "job")
		for k, row in ipairs(rows) do
			if k > byTime then break end
			Say("   %8.4f %9.4f %8.2f %8.2f  %s%s", row.estMs or 0, row.ms, row.perFrame, row.kbs, row.name,
				row.parent and (" (under " .. row.parent .. ")") or "")
		end
	end
	return table.concat(out, "\n")
end

-- luacheck: pop
return Bench
