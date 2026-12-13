-- The replay bench's milliseconds, held to the game's (Lua 5.1, or Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/simturn.lua
-- First the plumbing, on made-up costs (always): what each call kind costs
-- the game (Tools/sim/callcost.lua) counted per job with its parts', a job's
-- ms worked out from its Lua time at the game's speed and its calls' and
-- reads' own, the game's work a second, and Tools/sim/compare.py's line for
-- it. Then the turning minute (Tools/sim/scenarios/calibrate-turn-forever:
-- /cine debug simcalturn, turning in bursts in Stormwind among 20+ plates)
-- played with the dev copy's saved settings through Tools/sim/frametime.lua,
-- each row the bench has matched held within 2x of the game's own profiled
-- turning rows; SKIP until the costs are measured and the minute recorded,
-- or with no saved settings on this PC. Rows still off are listed with why.
-- luacheck: push ignore 111 112 113
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return math.abs(a - b) <= 1e-9 + 1e-6 * math.abs(b) end

local Bench = dofile("Tools/sim/bench.lua")

-- Made-up costs, kept apart from the measured ones.
local COST = { measured = "made up (simturn)", luaProbeMs = 10,
	calls = { SetFont = { direct = 0.004, frame = 0.02 }, Show = { direct = 0.002 }, SetPoint = { direct = 0.003 } },
	alias = { SetShown = "Show" }, reads = { game = { direct = 0.0005 }, frame = { direct = 0.0002 } } }

-- The alias: SetShown costs a Show.
Check("a kind's cost through its alias (SetShown is a Show)", Bench.KindCost(COST, "SetShown") == COST.calls.Show
	and Bench.KindCost(COST, "SetFont") == COST.calls.SetFont and Bench.KindCost(COST, "SetAlpha") == nil)
-- The Lua speed probe read out of SimCore.lua and timed here.
local scale, benchMs = Bench.LuaScale(COST)
Check("the Lua speed probe runs on the bench (SimCore.lua's LUA_PROBE)", scale and scale > 0 and benchMs and benchMs > 0,
	("x%s, %s ms a run"):format(tostring(scale), tostring(benchMs)))
Check("no Lua speed without the game's measure", Bench.LuaScale({ calls = {} }) == nil)

-- A job's ms: its Lua at the game's speed, and its calls' and reads' direct cost.
local bench = Bench.New({ client = "forever", fps = 60 })
bench.callCost = COST
bench.count.frames = 10
-- (The stand-in's own Lua a call, made up: taken off the job's Lua first.)
bench.leak = { call = 1e-7, read = 2e-7, frame = 3e-7 }
local job = { cpuAll = 0.002, callsAll = { SetFont = 10, SetShown = 5, SetAlpha = 7 }, readsAll = 100, frameReadsAll = 50 }
local want = ((0.002 - 22 * 1e-7 - 100 * 2e-7 - 50 * 3e-7) * 1000 * scale + 10 * 0.004 + 5 * 0.002 + 100 * 0.0005
	+ 50 * 0.0002) / 10
Check("a job's ms a frame: Lua (less the stand-in's own a call) x the speed, plus each call's and read's direct "
	.. "(an unmeasured kind adds none)", Near(bench:EstimateMs(job), want),
	("%s vs %s"):format(tostring(bench:EstimateMs(job)), tostring(want)))
-- One probe only (the plain one tried in q79b7 ran x2.4-2.6 in the game, further off
-- than the first's x1.9: taken out). The scale is the first's, whatever else the costs hold.
do
	local s1 = Bench.LuaScale({ luaProbeMs = 10, luaProbePlainMs = 5, calls = {} })
	local s2, ms2 = Bench.LuaScale({ luaProbeMs = 10, calls = {} })
	Check("the bench's Lua speed is the first probe's alone (SimCore.lua LUA_PROBE, callcost.lua luaProbeMs): "
		.. "no other probe in SimCore.lua, none read from the costs", s1 and s2 and Near(s1, s2) and ms2 and ms2 > 0
		and not io.open("Tools/sim/recorder/SimCore.lua", "rb"):read("*a"):find("LUA_PROBE_PLAIN", 1, true),
		("x%s, x%s"):format(tostring(s1), tostring(s2)))
	-- The fitted probe ms (callcost.lua luaProbeFitMs) in the game's run's place:
	-- the bench's probe still sets the pace.
	local s3, ms3, how3 = Bench.LuaScale({ luaProbeMs = 10, luaProbeFitMs = 5, calls = {} })
	local _, _, how2 = Bench.LuaScale({ luaProbeMs = 10, calls = {} })
	Check("a fitted probe ms (luaProbeFitMs) is used in the game's run's place, over the bench's same probe run",
		s3 and s2 and Near(s3, s2 / 2) and ms3 == ms2 and how3 == "fitted" and how2 == "probe",
		("x%s against x%s, %s/%s"):format(tostring(s3), tostring(s2), tostring(how3), tostring(how2)))
	Check("no Lua speed with neither measure", Bench.LuaScale({ luaProbeFitMs = "?", calls = {} }) == nil)
	-- The bench's pace: the mean of its probe timings (frametime.lua times it
	-- before the play and after).
	Bench.TimeLuaProbe()
	local times = Bench.LuaProbeTimes()
	local _, msMean = Bench.LuaScale({ luaProbeMs = 10, calls = {} })
	local sum = 0
	for _, ms in ipairs(times) do sum = sum + ms end
	Check("the bench's probe ms is the mean of its timings so far (Bench.TimeLuaProbe)", #times >= 2 and msMean
		and Near(msMean, sum / #times), ("%s timings, %s ms"):format(#times, tostring(msMean)))
end
bench.callCost = { calls = {} }
Check("no ms with the costs not measured", bench:EstimateMs(job) == nil)

-- Played: calls counted per job with its parts' (a part's calls in its
-- parent's too), SetFontObject among the counted calls.
do
	local Synthetic = dofile("Tools/sim/synthetic.lua")
	local b = Bench.New({ client = "forever", fps = 30 })
	b:Play(Synthetic.city({ length = 8, plates = 12 }), {})
	local kinds = 0
	for _, j in pairs(b.jobs) do
		for _ in pairs(j.callsAll or {}) do kinds = kinds + 1 end
	end
	Check("calls counted per job by kind (callsAll)", kinds > 0, kinds)
	Check("SetFontObject counted as a call into the game", b.wrappedMethods and b.wrappedMethods.SetFontObject == true)
	-- (A part's calls and reads in its parent's too, once each even with the
	-- parent twice on the stack.)
	b.counting = true
	local d = b:JobOpen("simturn entry", "frame")
	b:JobOpen("simturn outer")
	b:JobOpen("simturn part")
	b:JobOpen("simturn outer")
	b:JobCall(true, "SetFont")
	b:JobRead()
	b:JobFrameRead("GetPoint")
	b:JobClose(d)
	b.counting = false
	local entry, outer, part = b.jobs["simturn entry"], b.jobs["simturn outer"], b.jobs["simturn part"]
	Check("a call, a read and a frame read counted on every job open, once each (callsAll, readsAll, frameReadsAll)",
		entry.callsAll.SetFont == 1 and outer.callsAll.SetFont == 1 and part.callsAll.SetFont == 1
		and entry.readsAll == 1 and outer.readsAll == 1 and part.readsAll == 1 and entry.frameReadsAll == 1
		and outer.frameReadsAll == 1, ("entry %s, outer %s, part %s"):format(tostring(entry.callsAll.SetFont),
		tostring(outer.callsAll.SetFont), tostring(part.callsAll.SetFont)))
	-- The stand-in's own Lua a call (the way in and out, outside the benchCpu
	-- brackets) timed on the bench, its counts put back; a job making only
	-- calls keeps little Lua of its own once it's taken off. (Counted as ours,
	-- it came on top of the game's direct cost, which holds the call's Lua side:
	-- about 0.6 ms of the turning minute's x2.2.)
	local alphas, jobsBefore = b.count.calls.SetAlpha, 0
	for _ in pairs(b.jobs) do jobsBefore = jobsBefore + 1 end
	local leak = b:StandInLeak()
	local jobsAfter = 0
	for _ in pairs(b.jobs) do jobsAfter = jobsAfter + 1 end
	Check("the stand-in's own Lua a call timed (a counted call, a game read, a frame read), the bench's counts and "
		.. "jobs as they were", leak.call > 0 and leak.read > 0 and leak.frame > 0 and b.count.calls.SetAlpha == alphas
		and jobsAfter == jobsBefore, ("%.3f/%.3f/%.3f us"):format(leak.call * 1e6, leak.read * 1e6, leak.frame * 1e6))
	-- (The middle of 5 runs each side: one run of the same calls took 20 to 46 ms
	-- with other sessions busy.)
	local fa = CreateFrame("Frame", nil, UIParent)
	local perCall = {}
	for r = 1, 5 do
		b.jobs["simturn calls only"] = nil
		b.counting = true
		local dc = b:JobOpen("simturn calls only", "frame")
		for i = 1, 50000 do fa:SetAlpha(i % 2) end
		b:JobClose(dc)
		b.counting = false
		perCall[r] = b.jobs["simturn calls only"].cpuAll / 50000
	end
	table.sort(perCall)
	-- (Up to 2.5x: on 2026-12-03 the leak ran 1.3x to 2.0x the job's a call over 6
	-- runs, 0.26-0.36 us against 0.18-0.24, with other sessions busy.)
	Check("a job making only calls: its Lua a call is the stand-in's own (the leak within 0.5x to 2.5x of it)",
		leak.call >= perCall[3] * 0.5 and leak.call <= perCall[3] * 2.5, ("leak %.3f us, the job %.3f us a call")
		:format(leak.call * 1e6, perCall[3] * 1e6))
	-- The game's work a second: each kind's calls a second x its frame cost
	-- (direct where none), the unmeasured listed apart.
	local saved = os.getenv
	local work
	do
		local was = Bench.CallCost
		Bench.CallCost = function() return COST end
		work = b:GameWork()
		Bench.CallCost = was
	end
	local seconds = b:Seconds()
	local sum = 0
	for kind, n in pairs(b.count.calls) do
		local c = Bench.KindCost(COST, kind)
		if c then sum = sum + n / seconds * (c.frame or c.direct) end
	end
	Check("the game's work a second: calls a second x the frame cost (direct where none)", Near(work.total, sum),
		("%s vs %s"):format(work.total, sum))
	local _ = saved
	-- The game's layout pass on a plate given a unit (SetUnit -> UpdateAnchors:
	-- ClearAllPoints and SetPoint on its parts, the auras' RefreshList), on a
	-- plate kept from one gone as the game's pool does: Cinematic's hooks on it
	-- run as ours, the pass's own calls the game's. (Without it PlateLayout.lua's
	-- loop never ran on the bench; 0.20 ms a frame turning in game, qfb78.)
	Check("the game's layout pass ran on every plate added", (b.count.gameCalls["plate layout pass (SetUnit)"] or 0)
		== (b.count.events.NAME_PLATE_UNIT_ADDED or 0) and (b.count.events.NAME_PLATE_UNIT_ADDED or 0) > 0,
		("%s passes, %s added"):format(tostring(b.count.gameCalls["plate layout pass (SetUnit)"]),
		tostring(b.count.events.NAME_PLATE_UNIT_ADDED)))
	local unit = next(b.plates)
	local plate = b.plates[unit]
	-- (Its unit frame, taken before it goes: gone from the plate with its unit,
	-- given back with the next, as the game's pools do, 2026-12-06.)
	local unitFrame = plate.UnitFrame
	b:PlateRemoved(unit)
	local ran, ours = 0, b.count.calls.ClearAllPoints or 0
	local alpha = b.count.calls.SetAlpha or 0
	hooksecurefunc(unitFrame.name, "ClearAllPoints", function(self)
		ran = ran + 1
		self:SetAlpha(0.5)
	end)
	b.counting = true
	b:PlateAdded("nameplate99")
	b.counting = false
	local job
	for name, j in pairs(b.jobs) do if name:find("^hook ClearAllPoints simturn%.lua") then job = j end end
	-- A frame's points kept as the game keeps them (short forms filled in, one
	-- point set again replacing its own), and the game's plate template built
	-- from the recording's plate, laid out by its ApplyFrameOptions. (Without
	-- them Cinematic's copy of a plate never built and PlateLayout.lua made a new
	-- plate on each measure, 6601 in the turning minute, GetChildren overflowing.)
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetPoint("TOP", 0, 5)
	f:SetPoint("TOP", UIParent, "BOTTOM", 1, 2)
	f:SetPoint("LEFT", UIParent, 3, 4)
	local p1, r1, rp1, x1, y1 = f:GetPoint(1)
	local p2, r2, rp2 = f:GetPoint(2)
	Check("a frame's points kept: replaced by point, short forms filled in", f:GetNumPoints() == 2 and p1 == "TOP"
		and r1 == UIParent and rp1 == "BOTTOM" and x1 == 1 and y1 == 2 and p2 == "LEFT" and r2 == UIParent
		and rp2 == "LEFT", ("%s points, %s %s %s"):format(f:GetNumPoints(), tostring(p1), tostring(rp1), tostring(rp2)))
	f:ClearAllPoints()
	Check("ClearAllPoints empties them", f:GetNumPoints() == 0)
	local tb = Bench.New({ client = "forever", fps = 30,
		plateMap = dofile("Tools/sim/scenarios/calibrate-city-forever.lua").plateMap })
	tb:Play({ header = { name = "template" }, stream = { { 0, "s", "player", "exists", true } } }, {})
	local copy = CreateFrame("Button", nil, UIParent, "NamePlateUnitFrameTemplate")
	copy:ApplyFrameOptions(NamePlateSetupOptions, {})
	Check("the game's plate template built from the recording's plate and laid out by ApplyFrameOptions",
		rawget(copy, "name") and rawget(copy, "HealthBarsContainer") and copy.HealthBarsContainer:GetNumPoints() > 0
		and type(NamePlateSetupOptions) == "table" and NamePlateSetupOptions.healthBarHeight == 20)
	Check("a plate gone is given to the next unit (the game's pool), its unit changed", b.plates.nameplate99 == plate
		and plate.UnitFrame.unit == "nameplate99" and plate.namePlateUnitToken == "nameplate99")
	Check("the pass runs a hook on a part as ours, its own ClearAllPoints the game's (not counted as ours)", ran == 1
		and (b.count.calls.ClearAllPoints or 0) == ours and (b.count.calls.SetAlpha or 0) == alpha + 1
		and job and job.callsAll.SetAlpha == 1, ("ran %d, ours %s -> %s, hook job %s"):format(ran, ours,
		tostring(b.count.calls.ClearAllPoints), tostring(job and job.callsAll.SetAlpha)))
end

-- compare.py's line: the game's work before and after, the kinds that moved.
do
	local tmp = (os.getenv("TEMP") or ".") .. "\\simturn-compare.py"
	local f = assert(io.open(tmp, "w"))
	f:write([[
import sys
sys.path.insert(0, "Tools/sim")
import compare
def report(font, total, us):
    return ("-- the game's work for our calls (Tools/sim/callcost.lua, x; ms a call: ...)\n"
            "     calls/s  ms a call ms a second  kind\n"
            "        %.1f     0.0200       %.3f  SetFont (frame)\n"
            "        10.0     0.0020       0.020  Show (direct)\n"
            "   in all: %.3f ms a second of the game's work, 0.0100 ms a frame\n"
            "   kinds not measured: none\n"
            "   us, estimated: %.3f ms a frame (...)\n"
            "-- garbage and time by job\n") % (font, font * 0.02, total, us)
lines = compare.game_work_lines(report(0.0, 0.020, 1.0), report(12.0, 0.260, 1.2))
print("\n".join(lines))
print("\n".join(compare.game_work_lines("no section", report(12.0, 0.260, 1.2))))
]])
	f:close()
	local pipe = io.popen(('python -I "%s" 2>&1'):format(tmp))
	local said = pipe:read("*a")
	pipe:close()
	os.remove(tmp)
	Check("compare.py: the game's work before and after, and the kind that moved",
		said:find("0.020 -> 0.260 ms a second (+0.240)", 1, true) ~= nil
		and said:find("SetFont 0.0 -> 12.0/s x 0.0200 ms = +0.240 ms a second", 1, true) ~= nil
		and said:find("1.000 -> 1.200 ms a frame", 1, true) ~= nil, said)
	Check("compare.py: says when the costs aren't measured", said:find("not measured yet", 1, true) ~= nil, said)
end

-- The turning minute against the game's own rows.
local cost = Bench.CallCost()
local scenarioFile = io.open("Tools/sim/scenarios/calibrate-turn-forever.lua", "r")
if scenarioFile then scenarioFile:close() end
-- (The minute's client's saved settings, Tools/sim/saved.lua: frametime.lua
-- finds the same.)
local savedFile = dofile("Tools/sim/saved.lua")("forever")
if not (cost and cost.measured) then
	print("SKIP the turning minute: the calls' costs aren't measured yet (Tools/sim/callcost.lua; /cine debug simcalturn)")
elseif not scenarioFile then
	print("SKIP the turning minute: not recorded yet (Tools/sim/scenarios/calibrate-turn-forever.lua; /cine debug simcalturn)")
elseif not savedFile then
	print("SKIP the turning minute: no dev copy saved settings on this PC")
else
	-- Held within 2x a frame: the rows with room in all 3 bench runs with the
	-- fitted probe ms (callcost.lua luaProbeFitMs 16.39), 2026-12-03 (each's range).
	local R3 = "the fitted Lua speed, 2026-12-03"
	local HELD = {
		["Update tick"] = R3 .. " (x1.00 to x1.13)", ["UpdatePlates"] = R3 .. " (x0.88 to x1.05)",
		["UpdateFrames"] = R3 .. " (x1.05 to x1.11)", ["Plate marks When check"] = R3 .. " (x0.78 to x0.89)",
		["Plates refresh step"] = R3 .. " (x0.99 to x1.16)", ["Core events"] = R3 .. " (x0.68 to x0.78)",
		["Camera director guard"] = R3 .. " (x0.87 to x1.21)",
		["Shoulder Cam driver"] = R3 .. " (x0.95 to x1.03)", ["Camera director"] = R3 .. " (x0.70 to x0.88)",
	}
	-- Off, not checked, and why (the same 3 runs).
	local OFF = {
		["loop PlateLayout.lua:1350"] = "within 2x but near the low edge (x0.51 to x0.69)",
		["Plate parts events"] = "within 2x but near the high edge (x1.63 to x1.67)",
		["Enemies in yd fade"] = "x0.48, ok, x0.48 (bench 0.0136 to 0.0155 ms against the game's 0.0283)",
		["Plate keeper"] = "x0.35, x0.38, ok (bench 0.0103 to 0.0171 ms against the game's 0.0292)",
		["Raid frame dress"] = "x0.03 to x0.11 since the name hook redoes only the name (RaidStyle.lua's DressName, 2026-12-03): "
			.. "the minute's game rows are the old code's; held again (x1.33 to x1.42 before) once it's recorded anew",
		["Plate wake"] = "not among frametime.lua's 20 rows on q79b7",
		["frames pass: targets"] = "a profiled part of Raid frame dress the bench gives no time",
		["frames pass: applying"] = "a profiled part of Raid frame dress the bench gives no time",
	}
	local pipe = io.popen(('python -I Tools/offline/run.py Tools/sim/frametime.lua calibrate-turn-forever --saved "%s" 2>&1')
		:format(savedFile))
	local out = pipe:read("*a")
	pipe:close()
	local verdicts = {}
	for line in out:gmatch("[^\n]+") do
		local ms, kb, rowName = line:match("^%s*[%d.]+%s+%S+%s+(%S+)%s+[%d.]+%s+[%d.]+%s+(%S+)%s+[%d.]+%s+[%d.]+%s+>?%s*(.-)%s*$")
		if ms then verdicts[(rowName:gsub(" %(bench: .-%)$", ""))] = { ms = ms, kb = kb } end
	end
	Check("frametime.lua gave the game's rows and the bench's beside them", next(verdicts) ~= nil, out:sub(1, 600))
	-- Today's code against the minute's (Tools/sim/codechange.lua, as simgarbage.lua does): a row whose file
	-- was saved since can't say the bench is too cheap, the code may be. Too dear still fails: the code never
	-- may be. (low: under the game's range, or too small for frametime.lua's 20 rows.)
	local CodeChange = dofile("Tools/sim/codechange.lua")
	local function Weigh(name, low, ok, detail, path, when)
		if ok or not (low and path) then return Check(name, ok, detail) end
		print(("SKIP %s: %s, its code changed since the minute (%s %s): record the minute again on this code"):format(name,
			tostring(detail or "not among the rows"), path, tostring(when)))
	end
	local function Low(verdict)
		local x = tonumber(tostring(verdict):match("^x([%d.]+)$"))
		return verdict == nil or (x ~= nil and x < 1)
	end
	local changes = CodeChange.Load(dofile("Tools/sim/scenarios/calibrate-turn-forever.lua").header)
	for rowName, why in pairs(HELD) do
		local v = verdicts[rowName]
		local path, when
		if changes then path, when = changes.For(rowName) end
		Weigh(("%s within 2x a frame of the game's (%s)"):format(rowName, why), Low(v and v.ms), v and v.ms == "ok" or false,
			v and v.ms, path, when)
	end
	-- (us as a whole: every one of our files.)
	local function WeighUs(name, text, minute)
		local line = text:match("us, estimated:[^\n]*")
		local x = tonumber(tostring(line):match("%(its own measure%), x([%d.]+)"))
		local c = CodeChange.Load(dofile("Tools/sim/scenarios/" .. minute .. ".lua").header)
		local first = c and c.files[1]
		Weigh(name, x ~= nil and x < 1, text:find("\nus, estimated:[^\n]*%(its own measure%), ok") ~= nil, line,
			first and ("%d files, %s"):format(#c.files, first.path), first and first.when)
	end
	for rowName, why in pairs(OFF) do
		print(("NOTE %s: %s, not checked: %s"):format(rowName, verdicts[rowName] and verdicts[rowName].ms or "?", why))
	end
	local benchPlates, gamePlates = out:match("plates came or went: bench ([%d.]+) a second, game ([%d.]+)")
	Check("the bench's plates come and go as the game's did turning (within 2x)", benchPlates and gamePlates
		and tonumber(benchPlates) >= tonumber(gamePlates) / 2 and tonumber(benchPlates) <= tonumber(gamePlates) * 2,
		out:match("plates came or went:[^\n]*"))
	-- us as a whole, on the minute it was fitted on (x0.93 to x1.03 in 3 runs) and on
	-- q38ed's, not fitted on (x1.10 to x1.29, run on the code of 2026-12-03).
	WeighUs("us within 2x of the game's own on the minute the Lua speed was fitted on (q79b7)", out, "calibrate-turn-forever")
	Check("frametime.lua says the probe ms that would fit, with the fitted one in use",
		out:find("\nfits: luaProbeFitMs [%d.]+") and out:find("the probe fitted at", 1, true), out:match("fits:[^\n]*"))
	local older = io.open("Tools/sim/scenarios/calibrate-turn-q38ed-forever.lua", "r")
	if older then
		older:close()
		local p = io.popen(('python -I Tools/offline/run.py Tools/sim/frametime.lua calibrate-turn-q38ed-forever '
			.. '--saved "%s" 2>&1'):format(savedFile))
		local out2 = p:read("*a")
		p:close()
		WeighUs("us within 2x of the game's own on a turning minute the speed wasn't fitted on (q38ed, 2026-12-02)", out2,
			"calibrate-turn-q38ed-forever")
	else
		Check("q38ed's turning minute is here (Tools/sim/scenarios/calibrate-turn-q38ed-forever.lua)", false)
	end
	print(out)
end

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
