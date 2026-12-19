-- Show just that quest's others fading back at the fade's own pace, on the replay
-- bench with the addon's real tick (Core.lua), also while other frames fade
-- beside them:
--   python -I Tools/offline/run.py Tools/offline/questfocuspace.lua [forever|retail] < /dev/null
-- With other frames fading, each able to go on alone (ns.framesFadeOnly), the
-- whole frames pass waits (seconds) and only ns.UpdateFadingFrames runs: the
-- tracker, at its own alpha, wasn't among them, so the other quests stopped
-- part way until the next whole pass. (questfocusfadematrix.lua drives only
-- ns.QuestFocusTick, so it can't see this.) Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local SCENARIO = "Tools/sim/scenarios/calibrate-quest-" .. client .. ".lua"
local f = io.open(SCENARIO)
if f then f:close() else SCENARIO = "Tools/sim/scenarios/calibrate-quest-forever.lua" end
local Bench = dofile("Tools/sim/bench.lua")
-- (Your saved settings, as Tools/sim/calibrate.lua finds them: a fresh install fades
-- nothing until its welcome window is done.)
local function SavedFile()
	local folder = client == "retail" and "_retail_" or "_forever_"
	local list = io.popen('dir /b /s "C:\\Program Files (x86)\\World of Warcraft\\' .. folder
		.. '\\WTF\\Account\\CinematicDev.lua" 2>nul')
	local found
	for line in (list and list:lines() or function() end) do
		line = line:gsub("\r", "")
		if line:find("\\Account\\[^\\]+\\SavedVariables\\CinematicDev%.lua$") then found = line end
	end
	if list then list:close() end
	return found
end
local scenario = dofile(SCENARIO)
local bench = Bench.New({ client = client, fps = 30, frameMap = Bench.FrameMap(scenario, client),
	plateMap = scenario.plateMap, saved = SavedFile() })
local ns = bench.ns
bench:Play(scenario)
-- (The bench's stand-in action buttons answer GetRect with half a rect, which
-- the mouse-over box can't add up: an error that stopped the frames pass. None.)
for _, bar in ipairs({ "Action", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
	"MultiBar5", "MultiBar6", "MultiBar7", "PetAction", "Stance", "MainMenuBar", "MainActionBar", "PetActionBar",
	"StanceBar" }) do
	for i = 1, 12 do
		local button = _G[bar .. "Button" .. i]
		if button and type((button:GetRect())) ~= "number" then button.GetRect = function() end end
	end
end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Quiet(seconds) for _ = 1, seconds * 30 do bench:Step(1 / 30) end end
if bench.state.player.combat then
	bench.state.player.combat = false
	bench:Fire("PLAYER_REGEN_ENABLED")
end
local db = ns.db
db.handleQuests, db.questRevealOnProgress, db.questRevealOnlyThat = true, true, true
db.questRevealTime = 600
if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
ns.BumpSettings()
Quiet(10)

local tracker = _G.ObjectiveTrackerFrame
local function Tracker()
	for _, entry in ipairs(ns.managed) do
		if entry.frame == tracker and entry.group == "quests" then return entry end
	end
end
Check("the tracker is faded by the bench", tracker ~= nil and Tracker() ~= nil)
if not (tracker and Tracker()) then return print(fails .. " FAIL") end
-- (A stand-in tracker's insides, as questfocusfadematrix.lua's: two quests.)
local function Part()
	local p = { alpha = 1 }
	p.GetAlpha = function(self) return self.alpha end
	p.SetAlpha = function(self, a) self.alpha = a end
	p.GetChildren = function() end
	return p
end
local reachable = ns.Reachable
ns.Reachable = function(frame) return type(frame) == "table" or reachable(frame) end
tracker.modules = { { usedBlocks = { quests = { [4242] = Part(), [4343] = Part() } } } }

-- The action bars made to go down or up, as their keys would (Keybinds page):
-- as the kit test's step does (Dev/QuestFocusTest.lua, pace).
local forced, hideTracker
local forcedTarget, forceOn = ns.FrameForcedTarget, ns.frameForceOn
ns.FrameForcedTarget = function(entry, target)
	if entry.frame == tracker then
		if hideTracker then return 0 end
	elseif forced and entry.group == "bars" then return forced end
	return forcedTarget(entry, target)
end
local function Others() return tonumber(ns.QuestFocusDrawn():match("others=([%d.]+)")) end
local fade = ns.FadeInTime()

for _, case in ipairs({ { "nothing else fading", false }, { "other frames fading beside them", true } }) do
	local name, beside = case[1], case[2]
	db.questRevealOnlyThat = true
	forced, hideTracker, ns.frameForceOn, ns.framesWake = 0, true, true, "test"
	ns.BumpSettings()
	Quiet(20)
	hideTracker = false
	-- (A quest shown alone: the reveal from a hidden tracker, the others at once at 0.)
	ns.TestQuestReveal(4242)
	Quiet(5)
	Check(name .. ": one quest shown alone", Tracker().alpha == 1 and Others() == 0,
		("tracker %.2f, others %.2f"):format(Tracker().alpha or -1, Others() or -1))
	-- (The focus ending, the tracker staying up: the others fade back in.)
	db.questRevealOnlyThat = false
	ns.BumpSettings()
	if beside then forced = 1 end
	ns.framesWake = "test"
	local took
	for i = 1, 300 do
		bench:Step(1 / 30)
		if Others() == 1 then took = i / 30 break end
	end
	Check(name .. ": the others back within the fade's time", took ~= nil and took <= fade + 0.4,
		("%s, fade %.2f s"):format(took and ("%.2f s"):format(took) or ("others %.2f after 10 s"):format(Others()), fade))
end
forced, ns.frameForceOn, ns.FrameForcedTarget = nil, forceOn, forcedTarget
for text, n in pairs(bench.count.errors) do Check("no error in the tick", false, n .. "x " .. text) end
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
