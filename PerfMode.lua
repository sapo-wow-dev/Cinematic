-- Performance mode (2026-12-17; the Profiler page's third tab). Three levers, each
-- what the Profiler's By feature tab measured as the biggest of the addon's own
-- parts standing in a city (Dev/PerfTest.lua ownfeatures, run qa5fc): the plate
-- names loop (0.029 ms a frame), the Shoulder Cam's resting timer (0.025) and the
-- ready icons' pass (0.012). Each is one setting, off to start with (a player's
-- game plays as it did), that makes its loop run half as often. The levers'
-- own code asks its setting where it paces (PlateParts.lua, ShoulderCam.lua,
-- Frames.lua's UpdateReadyOnly); what a lever does is said here, for the tab.
-- The idle checks Light would have slowed already run slowed (ns.SlowChecks,
-- Core.lua): they were not worth a lever.
local _, ns = ...
local L = ns.L

-- The levers, in the order the tab lists them. key: the setting (off to start with).
-- feature: its row on the By feature tab. what / effect: the tab's words.
ns.PERF_LEVERS = {
	{
		key = "perfPlateNames", feature = "Nameplates", part = "Plate names",
		name = L["Plate names"],
		what = L["Plate names fade and look at distance up to 40 times a second, not every frame."],
		effect = L["A name fades in or out a frame or two later; how long it takes is the same."],
	},
	{
		key = "perfShoulderCam", feature = "Shoulder Cam", part = "Camera/ShoulderCam.lua timer",
		name = L["Shoulder Cam, standing still"],
		what = L["The settled Shoulder Cam looks again every second, not twice a second (your model's size every 2 s)."],
		effect = L["A change made by another addon is put right up to a second later. Moving, turning and zooming are the same."],
	},
	{
		key = "perfReadyIcons", feature = "Cooldown icons", part = "UpdateReadyOnly",
		name = L["Cooldown icons"],
		what = L["Cooldown icons are looked at half as often: every 0.2 s in a fight, every 0.6 s or 2 s out of one."],
		effect = L["An icon set to come up when ready can come up to 0.1 s later in a fight."],
	},
}
for _, lever in ipairs(ns.PERF_LEVERS) do
	ns.DEFAULTS[lever.key] = false -- (nothing changes for a player until they turn one on)
end

-- A loop's OnUpdate, run at most every STEP seconds while its lever is on, with
-- the time of the frames it skipped added to its elapsed (a fade's length stays
-- the same, it just steps less often). The lever off: the call itself, plus the
-- setting's read (two table reads a frame, no garbage). A skipped frame costs
-- the same; the loop's own work, the part worth saving, is what isn't run.
local STEP = 0.025
ns.PERF_STEP = STEP
function ns.PerfPaced(fn, key)
	local held = 0
	return function(self, elapsed, ...)
		local db = ns.db
		if db and db[key] then
			held = held + elapsed
			if held < STEP then return end
			elapsed, held = held, 0
		else
			held = 0
		end
		return fn(self, elapsed, ...)
	end
end

-- 1 normally, 2 with the lever on: the wait a loop that already sleeps between
-- looks is stretched by.
function ns.PerfStretch(key)
	local db = ns.db
	return db and db[key] and 2 or 1
end
