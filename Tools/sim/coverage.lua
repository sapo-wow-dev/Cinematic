-- What of the game's own UI work the replay bench plays, per hook Cinematic
-- sets on it (2026-12-02, "Simulator: bench first"). Each scenario is played
-- (as players run it, Cinematic's profiling off) and every hook Cinematic set
-- is listed: on what (a game function, a game frame's method or script, or
-- its own), where it was set, and how often it ran on the bench, with how
-- often the recording had the game make the call. A hook on the game's work
-- that never ran in any scenario is a gap: the bench can't say what
-- Cinematic does when the game does that (the list in Tools/sim/coverage.md
-- says which are worth a stand-in). Hooks the bench never saw set (code it
-- never reached: an addon not loaded, a page never opened) are listed from
-- the source too.
-- From the repo root:
--   python -I Tools/offline/run.py Tools/sim/coverage.lua [scenario ...] [--toc CinematicDev.toc] [--all]
-- Default scenarios: every Forever one under Tools/sim/scenarios. --all: every
-- hook, not only the game's.
-- luacheck: push ignore 111 112 113 211 212 213
local args = arg or {}
local names, toc, all = {}, nil, false
local i = 1
while args[i] do
	if args[i] == "--toc" then toc, i = args[i + 1], i + 1
	elseif args[i] == "--all" then all = true
	-- (The offline check's: a short synthetic city, no recording needed.)
	elseif args[i] == "--synthetic-check" then names[#names + 1] = "(synthetic city)"
	else names[#names + 1] = args[i] end
	i = i + 1
end
local DIR = "Tools/sim/scenarios"
if #names == 0 then
	local list = io.popen('dir /b "' .. DIR:gsub("/", "\\") .. '\\*-forever.lua" 2>nul')
	for line in (list and list:lines() or function() end) do
		local name = line:gsub("\r", ""):match("^(.-)%.lua$")
		if name then names[#names + 1] = name end
	end
	if list then list:close() end
	table.sort(names)
end

-- What a hook is on: "global Name", "C_X.Name", "frame <path>:Method",
-- "frame <path> OnShow"; game = the game's (not Cinematic's own).
local function Describe(bench, target, name, kind, site)
	if target == _G then return "global " .. name, true end
	-- (The stand-in's shared stub: an object the bench doesn't have at all.)
	if bench.wow and target == bench.wow.Stub then
		return ("absent %s (at %s)"):format(name, tostring(site):gsub("^.*[/\\]", "")), true
	end
	for k, v in pairs(_G) do
		if v == target and type(k) == "string" and type(v) == "table" and not rawget(v, "_kind") then
			return k .. "." .. name, k ~= "ns"
		end
	end
	if type(target) ~= "table" then return "? " .. name, false end
	local path = rawget(target, "_gamePath")
	local made = tostring(rawget(target, "_simMade") or "")
	local own = made ~= "" and made ~= "nil" and not made:find("Tools[/\\]") and not made:find("^%?")
	local label = path or rawget(target, "_name") or (own and ("made at " .. made:gsub("^.*[/\\]", ""))) or "unnamed"
	local sep = kind == "script" and " " or ":"
	-- (The game's: a stand-in from the frame map, a named game global the
	-- stand-in made, or a plate's part. Cinematic's: made in its files.)
	return "frame " .. label .. sep .. name, not own
end

local function Short(site)
	return (site or "?"):gsub("^%./", "")
end

local Bench = dofile("Tools/sim/bench.lua")
local rows = {} -- key -> { what, game, sites = {}, runs = { [scenario] = n }, calls = { [scenario] = n } }
local order = {}
local played = {}
for _, name in ipairs(names) do
	local scenario
	if name == "(synthetic city)" then
		scenario = dofile("Tools/sim/synthetic.lua").city({ length = 8, plates = 12 })
	else
		scenario = dofile(DIR .. "/" .. name .. ".lua")
	end
	local client = scenario.header and scenario.header.client or "forever"
	local frameMap = scenario.header and Bench.FrameMap(scenario, client) or nil
	local bench = Bench.New({ client = client, frameMap = frameMap, plateMap = scenario.plateMap, toc = toc })
	bench:Play(scenario, { plain = true })
	played[#played + 1] = name
	for _, rec in ipairs(bench.hookSites or {}) do
		local what, game = Describe(bench, rec.target, rec.name, rec.kind, rec.site)
		if all or game then
			local key = what
			local row = rows[key]
			if not row then
				row = { what = what, kind = rec.kind, sites = {}, runs = {}, calls = {} }
				rows[key] = row
				order[#order + 1] = key
			end
			row.sites[Short(rec.site)] = true
			local n
			if rec.kind == "script" then
				n = rec.fires
			else
				n = bench.postRuns and bench.postRuns[rec.post] or 0
			end
			row.runs[name] = (row.runs[name] or 0) + n
			-- (The recording's own calls of it: "F:<path>:<method>" or the name.)
			local path = rawget(rec.target, "_gamePath")
			local callKey = rec.target == _G and rec.name or (path and ("F:" .. path .. ":" .. rec.name))
			if callKey then row.calls[name] = bench.count.gameCalls[callKey] or 0 end
		end
	end
	collectgarbage("collect")
end

-- Hooks in the source the bench never saw set.
local seen = {}
for _, row in pairs(rows) do
	for site in pairs(row.sites) do seen[site] = true end
end
local function TocFiles(file)
	local list = {}
	local f = io.open(file, "r")
	for line in (f and f:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("%.lua$") and not line:find("^#") then list[#list + 1] = line:gsub("\\", "/") end
	end
	if f then f:close() end
	return list
end
local unseen = {}
for _, file in ipairs(TocFiles(toc or "Cinematic.toc")) do
	local f = io.open(file, "r")
	if f then
		local n = 0
		for line in f:lines() do
			n = n + 1
			local kind = line:find("hooksecurefunc%(") and "func" or line:find(":HookScript%(") and "script"
			if kind and not line:find("^%s*%-%-") then
				local site = file .. ":" .. n
				if not seen[site] then
					local hint = line:match('hooksecurefunc%(%s*"([%w_]+)"')
						or line:match('hooksecurefunc%(([%w_%.]+%s*,%s*"[%w_]+")')
					if not hint and kind == "script" then
						local obj, script = line:match('([%w_%.%[%]"]+):HookScript%(%s*"(On%w+)"')
						if obj then hint = obj .. " " .. script end
					end
					hint = hint or line:match("^%s*(.-)%s*$"):sub(1, 70)
					unseen[#unseen + 1] = { site = site, hint = tostring(hint):gsub("%s+", " ") }
				end
			end
		end
		f:close()
	end
end

-- The report.
table.sort(order, function(a, b)
	local ra, rb = rows[a], rows[b]
	local na, nb = 0, 0
	for _, n in pairs(ra.runs) do na = na + n end
	for _, n in pairs(rb.runs) do nb = nb + n end
	if (na == 0) ~= (nb == 0) then return na == 0 end
	return a < b
end)
print(("-- hooks on the game's work, played in: %s"):format(table.concat(played, ", ")))
print("-- runs on the bench per scenario (the recording's own calls of it in brackets); NEVER = no scenario ran it")
local never, ran = 0, 0
for _, key in ipairs(order) do
	local row = rows[key]
	local parts, total = {}, 0
	for _, name in ipairs(played) do
		local n = row.runs[name] or 0
		total = total + n
		local c = row.calls[name]
		parts[#parts + 1] = c and c > 0 and ("%d(%d)"):format(n, c) or tostring(n)
	end
	local sites = {}
	for s in pairs(row.sites) do sites[#sites + 1] = s end
	table.sort(sites)
	if total == 0 then never = never + 1 else ran = ran + 1 end
	print(("%-6s %-58s %s  set at %s"):format(total == 0 and "NEVER" or "ran", row.what:sub(1, 58),
		table.concat(parts, " "), table.concat(sites, ", "):sub(1, 120)))
end
print(("-- %d hooks ran in some scenario, %d never"):format(ran, never))
print(("-- %d hook lines in the source never set on the bench (code it never reached):"):format(#unseen))
for _, u in ipairs(unseen) do print(("unset  %-60s %s"):format(u.hint:sub(1, 60), u.site)) end
-- luacheck: pop
