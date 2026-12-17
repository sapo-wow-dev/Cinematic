-- Performance mode (PerfMode.lua, the Profiler page's third tab):
--   python -I Tools/offline/run.py Tools/offline/perfmode.lua [forever|retail] < /dev/null
-- The levers' settings start off (nothing changes for a player until they turn one on); a
-- paced loop with its lever off is the loop itself, every frame with its own elapsed; on, it
-- runs at most every 25 ms with the skipped frames' time added (a fade's length is kept);
-- the stretch is 1 off and 2 on; each lever's cost part names a part the By feature roll-up
-- files under the lever's feature; and the places that ask the levers do (PlateParts,
-- ShoulderCam, Frames: found in the source, so a lever left unwired fails here).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }), DEFAULTS = {} }
assert(loadfile("PerfMode.lua"))("Cinematic", ns)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

Check(#ns.PERF_LEVERS == 3, "three levers")
for _, lever in ipairs(ns.PERF_LEVERS) do
	Check(ns.DEFAULTS[lever.key] == false, lever.key .. " starts off")
	Check(type(lever.name) == "string" and type(lever.what) == "string" and type(lever.effect) == "string"
		and type(lever.part) == "string", lever.key .. " has its words and the part it costs")
end

-- A paced loop: what it was given, and how often it ran.
local function Drive(key, frames, step)
	local calls, total = 0, 0
	local paced = ns.PerfPaced(function(self, elapsed) calls = calls + 1 total = total + elapsed end, key)
	for _ = 1, frames do paced(nil, step) end
	return calls, total
end
ns.db = {}
local calls, total = Drive("perfPlateNames", 100, 0.014)
Check(calls == 100 and math.abs(total - 1.4) < 1e-9, "lever off: every frame, its own elapsed (" .. calls .. " calls)")
ns.db = { perfPlateNames = true }
calls, total = Drive("perfPlateNames", 100, 0.014)
Check(calls == 50 and math.abs(total - 1.4) < 1e-9, "on at 72 fps: every other frame, the same time in all (" .. calls .. " calls, " .. total .. " s)")
calls, total = Drive("perfPlateNames", 100, 0.05)
Check(calls == 100 and math.abs(total - 5) < 1e-9, "on at 20 fps: every frame (a frame is longer than the step)")
calls = Drive("perfPlateNames", 100, 0.004)
Check(calls == 14, "on at 250 fps: every 7th frame, 28 ms, the first time past 25 (" .. calls .. " calls)")
ns.db = { perfPlateNames = true }
local seen = {}
local paced = ns.PerfPaced(function(self, elapsed, extra) seen[#seen + 1] = { self, elapsed, extra } end, "perfPlateNames")
paced("frame", 0.03, "x")
Check(seen[1] and seen[1][1] == "frame" and seen[1][3] == "x", "the frame and the extra arguments pass through")
ns.db = nil
calls = Drive("perfPlateNames", 5, 0.014)
Check(calls == 5, "no settings loaded yet: the loop runs")
-- The lever turned off while time is held: the next call is the loop's own elapsed.
ns.db = { perfPlateNames = true }
local got
local p2 = ns.PerfPaced(function(_, e) got = e end, "perfPlateNames")
p2(nil, 0.01)
ns.db.perfPlateNames = false
p2(nil, 0.014)
Check(got == 0.014, "off again: no held time handed to the loop")

ns.db = {}
Check(ns.PerfStretch("perfShoulderCam") == 1, "stretch 1 with its lever off")
ns.db = { perfShoulderCam = true }
Check(ns.PerfStretch("perfShoulderCam") == 2 and ns.PerfStretch("perfReadyIcons") == 1, "stretch 2 for the lever that's on only")
ns.db = nil
Check(ns.PerfStretch("perfShoulderCam") == 1, "stretch 1 before settings load")

-- Each lever's key asked where its loop paces.
local function Source(path)
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	return text
end
local wired = {
	perfPlateNames = { "Plates/PlateParts.lua", 'ns.PerfPaced(ns.Profiled("Plate names"' },
	perfShoulderCam = { "Camera/ShoulderCam.lua", 'ns.PerfStretch("perfShoulderCam")' },
	perfReadyIcons = { "Frames.lua", 'ns.PerfStretch("perfReadyIcons")' },
}
for _, lever in ipairs(ns.PERF_LEVERS) do
	local where = wired[lever.key]
	Check(where and Source(where[1]):find(where[2], 1, true) ~= nil, lever.key .. " is asked in " .. tostring(where and where[1]))
end
-- Where the Shoulder Cam asks it: every place its rest waits are read (four reads and the wake).
local _, shoulderAsks = Source("Camera/ShoulderCam.lua"):gsub('ns%.PerfStretch%("perfShoulderCam"%)', "")
Check(shoulderAsks == 5, "the Shoulder Cam's five rest waits are stretched (" .. shoulderAsks .. ")")
local _, readyAsks = Source("Frames.lua"):gsub('ns%.PerfStretch%("perfReadyIcons"%)', "")
Check(readyAsks == 1, "the cooldown icons' wait is read once a call (" .. readyAsks .. ")")
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
