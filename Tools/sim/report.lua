-- The replay bench's reports (Tools/sim-plan.md part 4): every recorded
-- scenario (Tools/sim/scenarios/*.lua, from Tools/sim/convert.py) played
-- through Cinematic in each profile, its report written to
-- Tools/sim/baselines/<scenario>-<profile>.txt. Committed: a change to the
-- addon shows as a diff in them. From the repo root:
--   python -I Tools/offline/run.py Tools/sim/report.lua                 (every scenario)
--   python -I Tools/offline/run.py Tools/sim/report.lua city-still-forever ...
--   ... --profiles Balanced,Cinema       (default: Balanced, Cinema, Subtle)
--   ... --fps 60                         (default: the recording's own average)
-- Synthetic scenarios (Tools/sim/synthetic.lua) are never written here: their
-- numbers aren't findings.
-- luacheck: push ignore 111 112 113
local args = arg or {}
local names, profiles, fps = {}, { "Balanced", "Cinema", "Subtle" }, nil
local DIR, OUT = "Tools/sim/scenarios", "Tools/sim/baselines"
local i = 1
while args[i] do
	local a = args[i]
	if a == "--dir" then -- (somewhere else: the offline proof's)
		DIR = args[i + 1]
		i = i + 1
	elseif a == "--out" then
		OUT = args[i + 1]
		i = i + 1
	elseif a == "--profiles" then
		profiles = {}
		for p in tostring(args[i + 1]):gmatch("[^,]+") do profiles[#profiles + 1] = p end
		i = i + 1
	elseif a == "--fps" then
		fps = tonumber(args[i + 1])
		i = i + 1
	else
		names[#names + 1] = a
	end
	i = i + 1
end

if #names == 0 then
	local list = io.popen('dir /b "' .. DIR:gsub("/", "\\") .. '\\*.lua" 2>nul')
	for line in (list and list:lines() or function() end) do
		local name = line:gsub("\r", ""):match("^(.-)%.lua$")
		-- (The calibration's minutes, recorded with Cinematic on: for
		-- Tools/sim/calibrate.lua, not the baselines. By name still.)
		if name and not name:find("^calibrate%-") then names[#names + 1] = name end
	end
	if list then list:close() end
end
if #names == 0 then
	print("no scenarios in " .. DIR .. " (record with /simrec, then python -I Tools/sim/convert.py)")
	os.exit(1)
end
table.sort(names)
os.execute('mkdir "' .. OUT:gsub("/", "\\") .. '" 2>nul')

local Bench = dofile("Tools/sim/bench.lua")
local failed = 0
for _, name in ipairs(names) do
	local scenario = dofile(DIR .. "/" .. name .. ".lua")
	local h = scenario.header or {}
	if h.synthetic then
		print("skipped " .. name .. ": synthetic")
	else
		local client = h.client or name:match("%-(%a[%a_]*)$") or "forever"
		local rate = fps or math.floor((tonumber(h.fps) or 60) + 0.5)
		for _, profile in ipairs(profiles) do
			local bench = Bench.New({ client = client, fps = rate, frameMap = (Bench.FrameMap(scenario, client)),
				plateMap = scenario.plateMap })
			bench:Play(scenario, { profile = profile })
			local text = bench:Report()
			local path = ("%s/%s-%s.txt"):format(OUT, name, profile)
			local f = assert(io.open(path, "w"))
			f:write(text, "\n")
			f:close()
			local errors = 0
			for _, n in pairs(bench.count.errors) do errors = errors + n end
			if errors > 0 then failed = failed + 1 end
			local jobs, frameJobs = 0, 0
			for _, job in pairs(bench.jobs) do
				if job.runs > 0 then
					jobs = jobs + 1
					if job.via["every frame"] then frameJobs = frameJobs + 1 end
				end
			end
			print(("%s %s: %s s at %d fps, %d jobs (%d on the frame loop), %d errors -> %s"):format(name, profile,
				tostring(h.length), rate, jobs, frameJobs, errors, path))
		end
	end
end
if failed > 0 then
	print(failed .. " report(s) with errors: a loop that errors on the stand-in counts wrong (fix the bench or the scenario)")
	os.exit(1)
end
-- luacheck: pop
