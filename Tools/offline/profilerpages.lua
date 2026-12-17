-- A CPU recording started with the settings pages still waiting to be made
-- (ProfilerPage.lua StartRecording), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/profilerpages.lua [forever|retail] < /dev/null
-- After a /reload the pages are made in the background a step a frame; a
-- recording started then counted them. /cine profiler makes them first, a
-- little a frame (all at once was a ~1 s freeze, 975 ms in game 2026-11-30),
-- then records. On a clock that moves 1 ms a read, every frame's update loop
-- run as the game would. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local clock = 0
debugprofilestop = function() clock = clock + 1 return clock end
-- luacheck: pop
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
-- (A frame: the two update loops this path runs on, as the game runs them:
-- the page builder's stepper and MakeLazyPagesSoon's frame, Options.lua.)
local function Up(fn, wanted)
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end
local soon, lazyPages = Up(ns.MakeLazyPagesSoon, "soon"), Up(ns.MakeLazyPagesSoon, "lazyPages")
local function Frame()
	for _, frame in ipairs({ lazyPages and lazyPages.stepper or false, soon and soon.frame or false }) do
		local update = frame and frame._scripts and frame._scripts.OnUpdate
		if update then pcall(update, frame, 1 / 60) end
	end
end
local before = Waiting()
Check(before > 0, ("pages waiting after loading: %d"):format(before))
-- (the box on screen: ProfilerPage.lua's timer frame and its two lines)
local box, boxTitle, boxNote = Up(ns.ShowProfileWaiting, "timer"), Up(ns.ShowProfileWaiting, "timerText"),
	Up(ns.ShowProfileWaiting, "timerNote")
Check(box and boxTitle and boxNote, "the waiting box's frame and lines are found")
local lastHeight -- (the mock's GetHeight is a stub: watch what is set)
if box then
	local set = box.SetHeight
	box.SetHeight = function(self, h) lastHeight = h return set(self, h) end
end
ns.ProfilerCommand("30")
Check(not (ns.IsProfiling and ns.IsProfiling()), "not recording at once: the pages come first")
Check(box and box:IsShown(), "the box is up while the pages are made (not just a chat line)")
Check(boxTitle and boxTitle:GetText() == "Getting ready to record", "the box's title says it is getting ready")
Check(boxNote and (boxNote:GetText() or ""):find("pages still waiting", 1, true), "the box carries the chat's message")
local frames, mostAFrame, last = 0, 0, before
while Waiting() > 0 and frames < 5000 do
	Frame()
	frames = frames + 1
	local now = Waiting()
	mostAFrame = math.max(mostAFrame, last - now)
	last = now
end
-- (The last page's build finishes its job a few frames after it reads made.)
local after = 0
while not (ns.IsProfiling and ns.IsProfiling()) and after < 3000 do
	Frame()
	after = after + 1
end
print(("(the recording started %d frames after the last page read made)"):format(after))
Check(Waiting() == 0, ("pages waiting once done: %d (was %d)"):format(Waiting(), before))
Check(frames > before, ("made over %d frames, not in one (at most %d pages finished in a frame)"):format(frames,
	mostAFrame))
Check(ns.IsProfiling and ns.IsProfiling(), "the recording started once they were made")
-- (the countdown's own frame update, as the game runs it)
local tick = box and box._scripts and box._scripts.OnUpdate
if tick then pcall(tick, box, 1 / 60) end
Check(box and box:IsShown(), "the box stays up as the recording's countdown")
Check(boxTitle and (boxTitle:GetText() or ""):find("Recording CPU", 1, true), "the box now reads Recording CPU")
Check(lastHeight == 50, "the box is its usual size again (last height set " .. tostring(lastHeight) .. ")")
ns.ProfilerCommand("30")
Check(ns.IsProfiling and ns.IsProfiling(), "asked again while recording: still the one recording")
if ns.StopProfile then ns.StopProfile() end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
