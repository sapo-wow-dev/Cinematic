-- A game clock for the rest-sleep matrices (2026-12-03): GetTime, C_Timer
-- (After, NewTimer, NewTicker) and hooksecurefunc as the game's, and time
-- moved on a frame at a time, running the timers that come due and the
-- update loops of the files watched. Counts what each watched file ran:
-- update loop calls and timer calls, by file (the loop's or timer's own
-- function, found through the wrappers: Diagnostics.lua's, the profiler's).
--   local clock = dofile("Tools/offline/restclock.lua")
--   local ns, wow = dofile("Tools/offline/load.lua")(client, toc, clock.Install)
--   clock.Watch(wow, { "UI/CooldownRing.lua" })
--   clock.Advance(5) ; clock.runs["UI/CooldownRing.lua"]
local M = { now = 100, timers = {}, runs = {}, watched = {}, fileOf = setmetatable({}, { __mode = "k" }) }

-- luacheck: push ignore 111 112 113 121 122
function M.Install()
	GetTime = function() return M.now end
	local function Add(seconds, fn, every, count)
		local handle = { at = M.now + (seconds or 0), fn = fn, every = every, left = count }
		function handle.Cancel() handle.cancelled = true end
		function handle.IsCancelled() return handle.cancelled == true end
		M.timers[#M.timers + 1] = handle
		return handle
	end
	C_Timer = {
		After = function(seconds, fn) Add(seconds, fn) end,
		NewTimer = function(seconds, fn) return Add(seconds, fn) end,
		NewTicker = function(seconds, fn, count) return Add(seconds, fn, seconds, count) end,
	}
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		if type(old) ~= "function" then return end
		target[name] = function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end
	end
end
-- luacheck: pop

-- The watched file a function comes from (through upvalues, a few deep), or false.
local function FileOf(fn)
	local known = M.fileOf[fn]
	if known ~= nil then return known end
	local seen = {}
	local function Walk(f, depth)
		if depth > 7 or seen[f] or type(f) ~= "function" then return nil end
		seen[f] = true
		local info = debug.getinfo(f, "S")
		local source = info and info.source or ""
		for _, file in ipairs(M.watched) do
			if source:find(file, 1, true) then return file end
		end
		for i = 1, 80 do
			local name, value = debug.getupvalue(f, i)
			if not name then break end
			local found = Walk(value, depth + 1)
			if not found and type(value) == "table" then
				found = Walk(rawget(value, "run"), depth + 1) or Walk(rawget(value, "fn"), depth + 1)
			end
			if found then return found end
		end
		return nil
	end
	local file = Walk(fn, 0) or false
	M.fileOf[fn] = file
	return file
end
M.FileOf = FileOf

function M.Watch(wow, files)
	M.wow = wow
	for _, file in ipairs(files) do M.watched[#M.watched + 1] = file end
end
function M.Count(file) return M.runs[file] or 0 end
function M.Reset() M.runs = {} end
local function Note(fn)
	local file = FileOf(fn)
	if file then M.runs[file] = (M.runs[file] or 0) + 1 end
end

-- Due timers, oldest first (one may add others, run in turn if due).
local function RunTimers()
	local ran = true
	while ran do
		ran = false
		local best, bestAt
		for i, handle in ipairs(M.timers) do
			if not handle.cancelled and handle.at <= M.now + 1e-9 and (not bestAt or handle.at < M.timers[bestAt].at) then
				best, bestAt = handle, i
			end
		end
		if best then
			ran = true
			if best.every and (best.left == nil or best.left > 1) then
				best.at = best.at + best.every
				if best.left then best.left = best.left - 1 end
			else
				table.remove(M.timers, bestAt)
			end
			Note(best.fn)
			local ok, err = pcall(best.fn, best)
			if not ok then M.errors = (M.errors or 0) + 1 M.lastError = err end
		end
	end
	-- (Cancelled ones dropped.)
	for i = #M.timers, 1, -1 do
		if M.timers[i].cancelled then table.remove(M.timers, i) end
	end
end

-- Time moved on by seconds, a frame (dt) at a time: timers, then the
-- watched files' update loops on shown frames.
function M.Advance(seconds, dt)
	dt = dt or 1 / 30
	local steps = math.max(1, math.floor(seconds / dt + 0.5))
	for _ = 1, steps do
		M.now = M.now + dt
		RunTimers()
		for _, frame in ipairs(M.wow.frames) do
			local update = rawget(frame, "_scripts") and frame._scripts.OnUpdate
			if update and frame._shown and FileOf(update) then
				Note(update)
				local ok, err = pcall(update, frame, dt)
				if not ok then M.errors = (M.errors or 0) + 1 M.lastError = err end
			end
		end
	end
end
-- One frame on (the next frame's timers: a look asked for "on the next frame").
function M.Frame() M.Advance(1 / 30) end

-- A sub-run's results, for M.Compare: what shows after a wake path, and
-- what a file ran in a stretch.
function M.Obs(name, value) print(("OBS %s = %s"):format(name, tostring(value))) end
function M.Runs(label, file) print(("RUNS %s %d"):format(label, M.Count(file))) end

-- The parent: the script run with "old" (ns.perfOld's flags) and "new",
-- each in its own process, one after the other. Every OBS line the old
-- gave must read the same in the new (the new asleep where the old acted:
-- FAIL). Gives each run's RUNS counts.
function M.Compare(script, client)
	local LUA = os.getenv("CINE_LUA") or "lua5.1"
	local function Run(which)
		local pipe = io.popen(("%s %s %s %s 2>&1"):format(LUA, script, client, which))
		local out = pipe:read("*a")
		pipe:close()
		local obs, order, runs = {}, {}, {}
		for line in out:gmatch("[^\r\n]+") do
			local name, value = line:match("^OBS (.-) = (.*)$")
			if name then
				obs[name] = value
				order[#order + 1] = name
			end
			local label, n = line:match("^RUNS (.-) (%d+)$")
			if label then runs[label] = tonumber(n) end
			if line:find("^FAIL ") then
				M.fails = M.fails + 1
				print(which .. ": " .. line)
			elseif line:find("^PASS ") then
				print(which .. ": " .. line)
			end
		end
		return obs, order, runs, out
	end
	local oldObs, oldOrder, oldRuns, oldOut = Run("old")
	local newObs, _, newRuns, newOut = Run("new")
	M.Check("old run gave its results", #oldOrder > 0, #oldOrder == 0 and oldOut:sub(-600) or nil)
	M.Check("new run gave its results", next(newObs) ~= nil, next(newObs) == nil and newOut:sub(-600) or nil)
	for _, name in ipairs(oldOrder) do
		M.Check("same as the old after: " .. name, oldObs[name] == newObs[name],
			("old %s, new %s"):format(oldObs[name], tostring(newObs[name])))
	end
	return oldRuns, newRuns
end
-- At rest: the new ran at most most times, the old at least least (the
-- stretch measured is the same in both).
function M.RestCheck(label, oldRuns, newRuns, most, least)
	local old, new = oldRuns[label], newRuns[label]
	M.Check(("at rest, %s: new ran %s times (at most %d), old %s (at least %d)"):format(label, tostring(new), most,
		tostring(old), least), new ~= nil and old ~= nil and new <= most and old >= least)
end

-- PASS / FAIL lines, counted.
M.fails = 0
function M.Check(name, ok, detail)
	if not ok then M.fails = M.fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
function M.Done()
	print(M.fails == 0 and "ALL PASS" or (M.fails .. " FAILED"))
end

return M
