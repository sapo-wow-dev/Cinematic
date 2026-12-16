-- The test box's timers (Frames.lua ns.PadTestBoxClock, the test kit's
-- Kit.Clock): time on the step, the run, what's left, then "took" at the end
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/testboxclock.lua < /dev/null
-- The user, 2026-11-21: "i want timers". Says PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121
local F = dofile("Tools/style-lab/frames.lua")
local now = 100
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w) F.Install(w) end)
GetTime = function() return now end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
Check("minutes and seconds", ns.PadTestTime(65) == "1:05" and ns.PadTestTime(0) == "0:00", ns.PadTestTime(65))
local Kit = ns.TestKit
Check("the kit's clock is there", Kit and type(Kit.Clock) == "function")
-- (Timers set before the box is made: shown once it is.)
local run = { began = 100, stepBegan = 100 }
ns.PadTestBoxClock(function() return Kit.Clock(run) end)
ns.PadTestBox("Step 1: hands off", "")
local box = ns.padTestBox
local function Tick(seconds)
	now = now + seconds
	local update = box:GetScript("OnUpdate")
	update(box, 0.3)
	return box.clock:GetText()
end
Check("step and run time", Tick(5) == "step 0:05    run 0:05", box.clock:GetText())
run.stepBegan, run.expectEnd = now, now + 30
Check("a countdown on a step of known length", Tick(10) == "step 0:10    run 0:15    about 0:20 left", box.clock:GetText())
Check("past its length: any moment now", Tick(25):find("any moment now$") ~= nil, box.clock:GetText())
Check("the box grows for its timer line", box:GetHeight() > box.text:GetStringHeight() + box.sub:GetStringHeight() + 48,
	box:GetHeight())
ns.PadTestBoxClock(function() return "took 0:50" end)
Check("the run's time at the end", Tick(1) == "took 0:50", box.clock:GetText())
ns.PadTestBoxClock(nil)
Check("off again", (box.clock:GetText() or "") == "", box.clock:GetText())
-- (Every test's mid-screen prompt on a dark panel too: bare text couldn't be
-- read over rough ground.)
ns.TestPrompt("Target yourself", 4)
local prompt
-- (On UIParent while it's shown, so windows don't hide it; WorldFrame while
-- the UI is hidden: either.)
for _, parent in ipairs({ UIParent, WorldFrame }) do
	for _, child in ipairs({ parent:GetChildren() }) do if child.text and child.panel then prompt = child end end
end
Check("a test prompt has its dark panel", prompt ~= nil and prompt.panel:IsShown())
if prompt then
	Check("the panel around the words", prompt.panel:GetWidth() > prompt.text:GetWidth()
		and prompt.panel:GetHeight() > prompt.text:GetStringHeight(), ("%.0fx%.0f"):format(prompt.panel:GetWidth(), prompt.panel:GetHeight()))
end
-- (The banner sits under the kit's box and big buttons, never over Reload: the
-- SOLO banner covered both, the user, 2026-12-16. The stand-in has no real
-- geometry: the box's bottom and the banner frame's top are set here.)
if prompt then
	local function Y() local _, _, _, _, y = prompt.text:GetPoint(1) return y end
	local boxBottom, promptTop, promptHeight, promptScale = rawget(box, "GetBottom"), rawget(prompt, "GetTop"), rawget(prompt, "GetHeight"), rawget(prompt, "GetEffectiveScale")
	rawset(box, "GetBottom", function() return 500 end)
	rawset(box, "GetEffectiveScale", function() return 1 end)
	rawset(box, "IsShown", function() return true end)
	rawset(prompt, "GetTop", function() return 1000 end)
	rawset(prompt, "GetHeight", function() return 1000 end)
	rawset(prompt, "GetEffectiveScale", function() return 1 end)
	prompt.placedY = nil
	ns.TestPromptPlace()
	Check("banner: under the box's bottom (500 - 1000 - 24), not 20% down over it", Y() == -524, tostring(Y()))
	rawset(box, "GetBottom", function() return 900 end)
	ns.TestPromptPlace()
	Check("banner: a box higher up leaves it at its own 20% spot", Y() == -200, tostring(Y()))
	rawset(box, "IsShown", function() return false end)
	rawset(box, "GetBottom", function() return 100 end)
	ns.TestPromptPlace()
	Check("banner: a hidden box doesn't push it", Y() == -200, tostring(Y()))
	rawset(box, "GetBottom", boxBottom)
	rawset(prompt, "GetTop", promptTop)
	rawset(prompt, "GetHeight", promptHeight)
	rawset(prompt, "GetEffectiveScale", promptScale)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
