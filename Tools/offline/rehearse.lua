-- A kit test played outside the game before it is queued (Tools/rehearse.py runs this, one process a run):
-- the real Dev/TestKit.lua and the real test, on the Menu Lab's stand-in (real layout, the settings window),
-- with the player's saved settings and a pretend clock.
--   python -I Tools/offline/run.py Tools/offline/rehearse.lua <client> <test> <steps, comma apart, or -> [saved file or -]
-- Prints one line per thing found, tab apart: R, step key, kind, words. Kinds:
--   PASS FAIL SKIP   the test's own verdicts
--   CRASH            a Lua error in the step (the steps after it are played too, in a new run)
--   WAIT             a wait only the player or the game can end: the step's rest is for the game
--   STUCK            the step ran past its pretend minutes with no wait of the kit's
-- Can't show: what only the game draws or answers (secret values, protected calls, real text, the camera).
-- luacheck: ignore 111 112 113 121 122 143
local client, test, words, savedPath = ...
client, words = client or "forever", (words and words ~= "-") and words:gsub(",", " ") or ""

local TICK = 0.1 -- (pretend seconds a round)
local PLAYER_WAIT, GAME_WAIT = 3, 45 -- (pretend seconds a wait gets: one that asks you, a hands-off one)
local STEP_MAX = 240 -- (a step's pretend seconds in all)
local WALL = tonumber(os.getenv("CINE_REHEARSE_SECONDS") or "") or 40 -- (real seconds for the run)

local function Out(step, kind, text)
	print(("R\t%s\t%s\t%s"):format(tostring(step), kind, (tostring(text):gsub("[\t\r\n]+", " "))))
end

-- The saved settings, without the tests' own logs and leftovers (a cut-off run's undo would be put back first).
if savedPath and savedPath ~= "-" then
	local chunk = loadfile(savedPath)
	local env = {}
	if chunk and pcall(setfenv(chunk, env)) and type(env.CinematicDB) == "table" then
		local db = env.CinematicDB
		for key in pairs(db) do
			if type(key) == "string" and (key == "log" or key:find("Log$") or key:find("Undo$") or key:find("Resume$")
				or key:find("^testQueue") or key:find("^testKit")) then db[key] = nil end
		end
		MENU_DUMP_DB = db
		Out("run", "NOTE", "saved settings: yours")
	else
		Out("run", "NOTE", "saved settings: couldn't be read, a new install's used")
	end
end

-- The pretend clock's timers.
local now, timers = 0, {}
local function Timer(delay, fn, times)
	local handle = { at = now + math.max(tonumber(delay) or 0, 0.01), every = tonumber(delay) or 0.1, fn = fn, times = times or 1 }
	function handle.Cancel(self) (self or handle).cancelled = true end
	function handle.IsCancelled() return handle.cancelled == true end
	timers[#timers + 1] = handle
	return handle
end

MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	MENU_DUMP_TIMERS = Timer
	now = GetTime()
	local Kit = ns.TestKit
	local def = Kit and Kit.Has(test)
	if not def then return Out("run", "NOTEST", test) end
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	InputUtil = { IsGamepadUIEnabled = function() return def.gamepad == true end }
	for _, name in ipairs({ "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown", "IsMouseButtonDown" }) do rawset(_G, name, function() return false end) end -- (hands off)
	date = date or os.date
	-- (Both ways to a game setting read the same one.)
	C_CVar = setmetatable({ GetCVar = function(name) return GetCVar(name) end,
		SetCVar = function(name, value) SetCVar(name, value) return true end,
		GetCVarBool = function(name) return GetCVar(name) == "1" end }, { __index = C_CVar })
	GetCVarBool = C_CVar.GetCVarBool
	-- (The box's own look isn't what's tried here.)
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	local addons = type(def.addons) == "table" and def.addons or nil
	if addons then
		-- (Another addon's frames can't be stood in: its steps are the game's.)
		return Out("run", "GAMEONLY", "needs addons: " .. table.concat(addons, ", "))
	end
	for _, step in ipairs(def.steps) do
		if step.key == "solo" then return Out("run", "GAMEONLY", "an addon's test (it has a solo step)") end
		if step.gameOnly then
			local why = tostring(step.gameOnly)
			step.say = nil
			step.run = function() Out(step.key, "GAMEONLY", why) end
		end
	end

	local clock = CINE_CLOCK or os.clock
	-- (A frame the stand-in hasn't has no parent: UI/Chat.lua's walk up to the screen never ended on the stub's.)
	rawset(wow.Stub, "GetParent", function() end)
	local began = clock()
	local function Late() return clock() - began > WALL end
	local logKey = def.key .. "Log"

	-- One call of ours that never comes back (a loop over a stand-in's answer) ends with its place, not the whole tryout.
	local HANG = 4 -- (real seconds)
	local guardAt, hung
	local function Guard()
		if not hung and guardAt and clock() - guardAt > HANG then
			hung = true
			local at = debug.traceback("", 2):gsub("%s+", " ")
			error("no end after " .. HANG .. " s: " .. at:sub(1, 400), 0)
		end
	end
	local function Guarded(fn, ...)
		guardAt, hung = clock(), nil
		return fn(...)
	end
	local create = coroutine.create
	coroutine.create = function(fn) -- (a hook is per coroutine in Lua 5.1)
		local co = create(fn)
		debug.sethook(co, Guard, "", 100000)
		return co
	end
	debug.sethook(Guard, "", 100000)

	-- The frames not under the screen (the addon's own main tick has no parent): Flush ticks only UIParent's.
	local loose, counted = {}, 0
	local function TickLoose()
		local frames = wow.frames
		for i = counted + 1, #frames do
			local top = frames[i]
			while type(top) == "table" and rawget(top, "_parent") do top = top._parent end
			if top ~= UIParent then loose[#loose + 1] = frames[i] end
		end
		counted = #frames
		for _, f in ipairs(loose) do
			local fn = f._scripts and f._scripts.OnUpdate
			if fn then
				local up = f
				while type(up) == "table" and rawget(up, "_shown") ~= false do up = rawget(up, "_parent") end
				if up == nil then
					local ok, err = pcall(Guarded, fn, f, TICK)
					if not ok then wow.Warn("OnUpdate: " .. tostring(err)) end
				end
			end
		end
	end

	-- What a wait asks: hands off (the game's to end) or yours.
	local waitText, waitMine = nil, false
	local function Round()
		Guarded(Flush, UIParent, TICK)
		TickLoose()
		now = math.max(now + TICK, GetTime())
		local due, keep = {}, {}
		for _, t in ipairs(timers) do
			if not t.cancelled then
				if t.at <= now then due[#due + 1] = t else keep[#keep + 1] = t end
			end
		end
		timers = keep
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, t in ipairs(due) do
			if not t.cancelled then
				t.times = t.times - 1
				if t.times > 0 then
					t.at = now + t.every
					timers[#timers + 1] = t
				end
				local ok, err = pcall(Guarded, t.fn, t)
				if not ok then wow.Warn("timer: " .. tostring(err)) end
			end
		end
	end

	local seen
	local function Read(step)
		local log = CinematicDB[logKey] or {}
		for i = seen + 1, #log do
			local kind, key, text = tostring(log[i]):match("verdict (%u+) ([^:]+): (.*)$")
			if tostring(log[i]):find("verdict FAIL Lua error in the test", 1, true) then
				Out(step or "setup", "CRASH", tostring(log[i]):match("in the test: (.*)$"))
			elseif kind and not (kind == "SKIP" and text:find("^skipped by you")) then
				Out(key, kind, text)
			end
		end
		seen = #log
	end

	-- One run of the kit over the steps left; returns the steps a crash or a stop left unplayed.
	local function Play(arg)
		seen = 0
		Guarded(ns.HandleSlash, "debug " .. test .. (arg ~= "" and (" " .. arg) or ""))
		local run = Kit.Running()
		if not run then
			-- (Nothing left to do ends as it starts: every step proven.)
			Read("run")
			return Out("run", "GAMEONLY", "nothing played: every step it would run is proven")
		end
		seen = 0
		local WaitFor = run.WaitFor
		function run.WaitFor(self, text, opts)
			waitText, waitMine = text or "(no words)", not (opts and opts.handsOff) and text ~= nil
			local out = { WaitFor(self, text, opts) }
			waitText = nil
			return unpack(out)
		end
		local stepAt, waitAt, index = now, nil, run.index
		while Kit.Running() == run and not run.stopped do
			if Late() then
				Read(run.step and run.step.key)
				Out(run.step and run.step.key or "setup", "LATE", "the rest not tried, past " .. WALL .. " s")
				return
			end
			Round()
			Read(run.step and run.step.key)
			if run.index ~= index then index, stepAt, waitAt, waitText = run.index, now, nil, nil end
			waitAt = run.waiting and (waitAt or now) or nil
			local key = run.step and run.step.key or "setup"
			local limit = waitMine and PLAYER_WAIT or GAME_WAIT
			local stuck = now - stepAt > STEP_MAX
			if stuck or (waitAt and now - waitAt > limit) then
				Out(key, waitAt and "WAIT" or "STUCK", waitAt and (waitText or "?") or "over " .. STEP_MAX .. " s")
				if not run.step then return end
				waitAt, waitText = nil, nil
				run:SkipStep()
			end
		end
		Read(run.step and run.step.key)
		local rest = {}
		for i = (run.index or 0) + 1, #run.steps do rest[#rest + 1] = run.steps[i].number end
		return rest
	end
	local arg = words
	for _ = 1, 40 do
		local rest = Play(arg)
		if not rest or #rest == 0 then break end
		arg = table.concat(rest, " ")
	end
	local told = {}
	for _, line in ipairs(wow.warnings) do
		line = tostring(line)
		if line:find("no end after", 1, true) and not told[line] then told[line] = true Out("run", "HANG", line) end
	end
	Out("run", "TOOK", ("%.1f s real, %.0f s pretend"):format(clock() - began, now))
end

local out = os.tmpname()
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=no such page")
os.remove(out)
