-- A CPU recording started with the settings pages still waiting to be made
-- (ProfilerPage.lua StartRecording), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/profilerpages.lua [forever|retail] < /dev/null
-- After a /reload the pages are made in the background a step a frame; a
-- recording started then counted them. Now /cine profiler makes them first,
-- then records. PASS or FAIL.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Waiting()
	local n = 0
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if not entry.made then n = n + 1 end
	end
	return n
end
local before = Waiting()
Check(before > 0, ("pages waiting after loading: %d"):format(before))
ns.ProfilerCommand("30")
Check(ns.IsProfiling and ns.IsProfiling(), "the recording started")
Check(Waiting() == 0, ("pages waiting once it started: %d (was %d)"):format(Waiting(), before))
if ns.StopProfile then ns.StopProfile() end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
