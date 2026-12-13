-- Cinematic's code changed since a recording's game loaded it: the game ran
-- the code of its last /reload, the bench runs today's, so a job whose file
-- was saved after that can't be weighed against the minute (2026-12-03, the
-- user: "our simulator and fixes are getting out of sync": RangeHint.lua saved
-- 06:29, its loop "96% low" on a minute recorded 06:23). calibrate.lua and
-- garbage.lua mark those rows CHANGED, and simgarbage skips their checks.
--
--   local changes = dofile("Tools/sim/codechange.lua").Load(scenario.header)
--   local path, when = changes.For("loop RangeHint.lua:949")
--
-- A job's file: the "<file>.lua:<line>" in its name, or the file with its
-- ns.Profiled("<name>"), timed part or function on ns of that name
-- (Tools/sim/codechange.py lists them). Only its own
-- file: a job whose callers or data changed elsewhere isn't marked (each
-- report lists every changed file in its header for that).
-- luacheck: push ignore 111 112 113
local M = {}

-- (since: "YYYY-MM-DD HH:MM:SS", local; lines: the helper's output, for tests.)
function M.FromLines(since, basis, lines)
	local changes = { since = since, basis = basis, files = {}, byBase = {}, names = {} }
	for line in lines do
		local kind, a, b = line:gsub("\r", ""):match("^(%u)\t([^\t]+)\t([^\t]+)$")
		if kind == "F" then
			changes.files[#changes.files + 1] = { path = a, when = b }
			changes.byBase[a:match("([^/]+)$")] = { path = a, when = b }
		elseif kind == "N" then
			-- (More than one file, a function on ns set in each: any of them.)
			changes.names[a] = changes.names[a] or {}
			table.insert(changes.names[a], b)
		end
	end
	table.sort(changes.files, function(x, y) return x.path < y.path end)
	local changedPath = {}
	for _, f in ipairs(changes.files) do changedPath[f.path] = f end
	-- The changed file a job's code is in, and when it was saved; nil if none.
	function changes.For(jobName)
		jobName = tostring(jobName)
		for base in jobName:gmatch("([%w_%-]+%.lua):%d+") do
			local f = changes.byBase[base]
			if f then return f.path, f.when end
		end
		local name = jobName:gsub(" %(under .-%)$", "")
		for _, path in ipairs(changes.names[name] or changes.names[name:match("^ns%.([%w_]+)$") or ""] or {}) do
			local f = changedPath[path]
			if f then return f.path, f.when end
		end
		return nil
	end
	-- One line for a report's header.
	function changes.Summary()
		local from = changes.basis == "loaded" and ("since the game loaded it (%s)"):format(changes.since)
			or ("since the minute was recorded (%s; when the game loaded it wasn't saved: an older recording)")
				:format(changes.since)
		if #changes.files == 0 then
			return ("code: none of Cinematic's files changed %s"):format(from)
		end
		local list = {}
		for _, f in ipairs(changes.files) do list[#list + 1] = ("%s %s"):format(f.path, f.when:sub(12, 16)) end
		return ("code: %d of Cinematic's files changed %s, their rows CHANGED, not weighed (record the minute again "
			.. "on this code): %s"):format(#changes.files, from, table.concat(list, ", "))
	end
	return changes
end

-- From a scenario's header: when its game loaded the UI (uiLoaded), or, for an
-- older recording without it, when it was recorded. Nil with no date at all.
function M.Load(header)
	header = header or {}
	local since, basis = header.uiLoaded, "loaded"
	if type(since) ~= "string" then since, basis = header.date, "recorded" end
	if type(since) ~= "string" or not since:match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$") then return nil end
	local pipe = io.popen(('python -I Tools/sim/codechange.py --since "%s" 2>&1'):format(since))
	if not pipe then return nil end
	local text = pipe:read("*a")
	pipe:close()
	return M.FromLines(since, basis, text:gmatch("[^\n]+"))
end

return M
-- luacheck: pop
