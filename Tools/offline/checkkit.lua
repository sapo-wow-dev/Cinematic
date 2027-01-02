-- The offline checks' shared helpers (the in-game tests have Dev/TestKit.lua
-- and Dev/TestSteps.lua; these are for Tools/offline): the PASS / FAIL lines
-- and the end, game time and its timers, a click, finding a control. Take
-- them, never write your own: checklint.py refuses a new copy at the commit.
--
--   local Kit = dofile("Tools/offline/checkkit.lua")
--   local clock = Kit.Clock()
--   local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", clock.Install)
--   Kit.Click(Kit.FindSetting(wow.frames, "shoulderCam"))
--   clock.Advance(2)
--   Kit.Is("the click turns it on", ns.db.shoulderCam, true)
--   Kit.Done()
--
-- Lines:   Kit.Check(name, ok, detail) ; Kit.Is(name, got, want)
--          Kit.Near(name, got, want, within) ; Kit.Done() last, always
-- Time:    Kit.Clock(start): clock.now, .Install, .Advance(seconds, opts), .RunWaiting(rounds)
-- Frames:  Kit.Click(button, which) ; Kit.Visible(frame) ; Kit.Update(frame, elapsed)
--          Kit.FindSetting(root, key) ; Kit.FindText(root, text)
--          Kit.Refuse(frame): it errors when measured, as what hangs on a nameplate does
-- Looking: Kit.Has(lines, text) ; Kit.Count(lines, text) ; Kit.Upvalue(fn, name)
--
-- States that combine (a setting, CineMode, the client...) go on matrix.lua,
-- which prints its own lines; the clock and the finders work there too.
-- Its own check: checkkitcheck.lua.
-- luacheck: push ignore 111 112 113 121 122

local Kit = { tried = 0, fails = 0 }

-- The stand-in answers anything it doesn't know with its stub, a table: true
-- in an `if`, so a check on one passes without having checked anything.
local function IsStub(value)
	return type(value) == "table" and getmetatable(value) ~= nil and tostring(value) == "stub"
end

local function Show(value)
	if type(value) == "string" then return ("%q"):format(value) end
	return tostring(value)
end

function Kit.Check(name, ok, detail)
	if type(name) ~= "string" then error("Kit.Check(name, ok, detail): the name comes first", 2) end
	Kit.tried = Kit.tried + 1
	if IsStub(ok) then
		ok, detail = false, "the stand-in's stub, not an answer: give wow.lua or the check a real one"
	end
	if not ok then Kit.fails = Kit.fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	return ok and true or false
end

-- The same value; a FAIL says both.
function Kit.Is(name, got, want)
	local ok = got == want
	return Kit.Check(name, ok, not ok and ("got %s, want %s"):format(Show(got), Show(want)) or nil)
end

-- Numbers within 0.001, or as given.
function Kit.Near(name, got, want, within)
	local ok = type(got) == "number" and math.abs(got - want) <= (within or 0.001)
	return Kit.Check(name, ok, not ok and ("got %s, want %s"):format(Show(got), Show(want)) or nil)
end

-- The last line, and the exit code. A check that tried nothing fails.
function Kit.Done()
	if Kit.tried == 0 then
		print("FAIL nothing was checked")
		os.exit(1)
	end
	print(Kit.fails == 0 and "ALL PASS" or ("%d of %d FAILED"):format(Kit.fails, Kit.tried))
	os.exit(Kit.fails == 0 and 0 or 1)
end

-- ---------------------------------------------------------------------------
-- Time
-- ---------------------------------------------------------------------------

-- Game time that only moves when told. clock.Install puts GetTime and C_Timer
-- in place: as load.lua's third argument (the files' own timers at load are
-- kept too), or called after it.
--   clock.Advance(seconds, { step = 0.05, frames = {...}, each = fn })
--     a frame (step) at a time, to exactly now + seconds: the timers that came
--     due, soonest first; the OnUpdate of the visible ones among frames; each(step).
--     As in the game, a timer asked for by a timer waits for the next frame.
--   clock.RunWaiting(rounds)
--     every timer waiting now, whatever its delay, time standing still; again
--     for those it asked for, rounds times (1).
-- An error in a timer is a FAIL line. For a check about errors: clock.keepErrors
-- = true, then read clock.errors.
function Kit.Clock(start)
	local clock = { now = start or 100, errors = {}, waiting = {} }
	local order = 0

	local function Add(seconds, fn, every, left)
		if type(fn) ~= "function" then error("C_Timer: no function given", 3) end
		order = order + 1
		local timer = { at = clock.now + (tonumber(seconds) or 0), order = order, fn = fn, every = every, left = left }
		function timer.Cancel() timer.cancelled = true end
		function timer.IsCancelled() return timer.cancelled == true end
		clock.waiting[#clock.waiting + 1] = timer
		return timer
	end

	local function Call(what, fn, ...)
		local ok, err = pcall(fn, ...)
		if ok then return end
		clock.errors[#clock.errors + 1] = tostring(err)
		if not clock.keepErrors then Kit.Check(what .. " runs without an error", false, err) end
	end

	-- Takes the timers `Due` names off the list, then runs them soonest first.
	local function Run(Due)
		local due, rest = {}, {}
		for _, timer in ipairs(clock.waiting) do
			if not timer.cancelled then
				local list = Due(timer) and due or rest
				list[#list + 1] = timer
			end
		end
		clock.waiting = rest
		table.sort(due, function(a, b)
			if a.at ~= b.at then return a.at < b.at end
			return a.order < b.order
		end)
		for _, timer in ipairs(due) do
			if not timer.cancelled then -- (one before it may have cancelled it)
				if timer.left then timer.left = timer.left - 1 end
				if timer.every and timer.left ~= 0 then
					timer.at = math.max(timer.at, clock.now - timer.every) + timer.every
					clock.waiting[#clock.waiting + 1] = timer
				else
					timer.cancelled = true
				end
				Call("a timer", timer.fn, timer)
			end
		end
		return #due
	end

	function clock.Install()
		GetTime = function() return clock.now end
		-- (Its fields set, not the table swapped, so a copy a file took still works.)
		C_Timer = type(C_Timer) == "table" and not IsStub(C_Timer) and C_Timer or {}
		C_Timer.After = function(seconds, fn) Add(seconds, fn) end
		C_Timer.NewTimer = function(seconds, fn) return Add(seconds, fn) end
		C_Timer.NewTicker = function(seconds, fn, count) return Add(seconds, fn, tonumber(seconds) or 0, count) end
	end

	function clock.Advance(seconds, opts)
		opts = opts or {}
		local step = opts.step or 0.05
		if step <= 0 then error("clock.Advance: step is over 0", 2) end
		local from = clock.now
		-- (From the start each time: adding steps up drifts off the due times.)
		for i = 1, math.ceil(seconds / step - 1e-9) do
			local before = clock.now
			clock.now = from + math.min(i * step, seconds)
			local elapsed = clock.now - before
			Run(function(timer) return timer.at <= clock.now + 1e-9 end)
			for _, frame in ipairs(opts.frames or {}) do
				if Kit.Visible(frame) then
					local update = frame:GetScript("OnUpdate")
					if update then Call("an OnUpdate", update, frame, elapsed) end
				end
			end
			if opts.each then opts.each(elapsed) end
		end
	end

	function clock.RunWaiting(rounds)
		local ran = 0
		for _ = 1, rounds or 1 do
			local n = Run(function() return true end)
			if n == 0 then break end
			ran = ran + n
		end
		return ran
	end

	return clock
end

-- ---------------------------------------------------------------------------
-- Frames
-- ---------------------------------------------------------------------------

-- Shown, and every parent too (the stand-in's IsVisible reads the frame alone).
function Kit.Visible(frame)
	local depth = 0
	while type(frame) == "table" and not IsStub(frame) and depth < 100 do
		if not frame:IsShown() then return false end
		frame, depth = frame:GetParent(), depth + 1
	end
	return depth > 0
end

-- A frame the game won't measure ("Can't measure restricted regions": a nameplate's parts, and anything
-- anchored to one, rule all.plate.position-unreadable): shown, its size told, and every read of its place an
-- error. Put one among the frames a feature walks (refusingframe.lua does, for the main ones).
Kit.PLACE_READS = { "IsMouseOver", "GetRect", "GetScaledRect", "GetBoundsRect", "GetCenter", "GetLeft", "GetRight",
	"GetTop", "GetBottom", "GetPoint" }
function Kit.Refuse(frame)
	for _, method in ipairs(Kit.PLACE_READS) do
		rawset(frame, method, function()
			error(("Frame:%s(): Action[FrameMeasurement] failed because[Can't measure restricted regions]"):format(method), 2)
		end)
	end
	rawset(frame, "IsVisible", function() return true end)
	rawset(frame, "IsShown", function() return true end)
	return frame
end

-- One OnUpdate, when the frame is visible. Whether it ran.
function Kit.Update(frame, elapsed)
	local update = Kit.Visible(frame) and frame:GetScript("OnUpdate")
	if not update then return false end
	update(frame, elapsed or 0.05)
	return true
end

-- A click as the game makes it: a check box turns first, a disabled button
-- does nothing (false). No button, or nothing on its click, is an error: a
-- click that did nothing must not pass for one.
function Kit.Click(button, which)
	if type(button) ~= "table" or IsStub(button) then error("Kit.Click: no button (" .. tostring(button) .. ")", 2) end
	local onClick = button:GetScript("OnClick")
	if type(onClick) ~= "function" then error("Kit.Click: this one has no OnClick", 2) end
	if button:IsEnabled() == false then return false end
	if button:GetObjectType() == "CheckButton" then button:SetChecked(not button:GetChecked()) end
	onClick(button, which or "LeftButton", false)
	return true
end

-- The first thing Match(it) likes under root (a frame, or a list such as
-- wow.frames), root too, nearest the root first.
local function Search(root, Match)
	if type(root) ~= "table" or IsStub(root) then error("Kit.Find: no frame to look in", 3) end
	local queue, seen, at = {}, {}, 1
	local function Add(it)
		if type(it) == "table" and not seen[it] and rawget(it, "_children") then
			seen[it] = true
			queue[#queue + 1] = it
		end
	end
	if rawget(root, "_children") then Add(root) else for _, it in ipairs(root) do Add(it) end end
	while queue[at] do
		local it = queue[at]
		at = at + 1
		if Match(it) then return it end
		for _, child in ipairs(rawget(it, "_children")) do Add(child) end
		for _, region in ipairs(rawget(it, "_regions") or {}) do Add(region) end
	end
	return nil
end

-- A setting's control on the page, by the setting's own key; nil when there is none.
function Kit.FindSetting(root, key)
	return Search(root, function(it) return rawget(it, "settingKey") == key end)
end

-- The button or font string reading exactly this; nil when there is none.
function Kit.FindText(root, text)
	return Search(root, function(it) return it:GetText() == text end)
end

-- ---------------------------------------------------------------------------
-- Looking into things
-- ---------------------------------------------------------------------------

-- The first line holding text (as written, no pattern); how many do.
function Kit.Has(lines, text)
	for _, line in ipairs(lines or {}) do
		if tostring(line):find(text, 1, true) then return line end
	end
	return nil
end
function Kit.Count(lines, text)
	local n = 0
	for _, line in ipairs(lines or {}) do
		if tostring(line):find(text, 1, true) then n = n + 1 end
	end
	return n
end

-- A function's own upvalue by name: its value, then true when it has one (a
-- nil value and no such name are told apart). Only its own: a deeper one of
-- the same name can be another file's. The profiler's wrapper (Modules.lua)
-- is looked through.
function Kit.Upvalue(fn, name)
	for _ = 1, 4 do
		if type(fn) ~= "function" then return nil, false end
		local inner
		for i = 1, 255 do
			local key, value = debug.getupvalue(fn, i)
			if not key then break end
			if key == name then return value, true end
			if key == "fn" and type(value) == "function" then inner = value end
		end
		fn = inner
	end
	return nil, false
end
-- luacheck: pop

return Kit
