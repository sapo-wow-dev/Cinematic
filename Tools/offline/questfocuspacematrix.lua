-- The other quests fading back as Just that quest ends, whatever else goes on
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-26-quest-focus-settled.md), on the replay bench with the
-- addon's real tick, as questfocuspace.lua:
--   python -I Tools/offline/run.py Tools/offline/questfocuspacematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questfocuspacematrix.lua retail --base <ref>
-- The frames pass worked out whether it was settled before the quest tracker's
-- tick could say its others were fading: with no other frame fading the tick
-- then idled a second between steps of that fade.
-- focus: ending (the others fade back in) or on (just that quest, held).
-- beside: the action bars fading too, or nothing. fight: in one or not.
-- Each cell: the others back "in time" (the fade's own time), "late", or "held"
-- (focus on: never back), and the whole frames passes run meanwhile: "few"
-- in the first second (the steps in between carry the fade) or "many".
local client = arg and arg[1] or "forever"
local SCENARIO = "Tools/sim/scenarios/calibrate-quest-" .. client .. ".lua"
local f = io.open(SCENARIO)
if f then f:close() else SCENARIO = "Tools/sim/scenarios/calibrate-quest-forever.lua" end
local Bench = dofile("Tools/sim/bench.lua")
local scenario = dofile(SCENARIO)
local bench = Bench.New({ client = client, fps = 30, frameMap = Bench.FrameMap(scenario, client),
	plateMap = scenario.plateMap })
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
local function Quiet(seconds) for _ = 1, seconds * 30 do bench:Step(1 / 30) end end
if bench.state.player.combat then
	bench.state.player.combat = false
	bench:Fire("PLAYER_REGEN_ENABLED")
end
local db = ns.db
db.handleQuests, db.questRevealOnProgress, db.questRevealOnlyThat = true, true, true
-- (A fresh install's profile has the interface off. Never the player's saved
-- settings: a profile picked in game changed the answers, 2026-12-26.)
db.handleFrames, db.showInQuests = true, true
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
if not (tracker and Tracker()) then return print("FAIL the tracker isn't faded by the bench") end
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
ns.FrameForcedTarget = function(entry)
	if entry.frame == tracker then
		return hideTracker and 0 or 1
	elseif forced and entry.group == "bars" then return forced end
	-- (Every other frame held down, or one fading beside hides the bug.)
	return 0
end
local function Others() return tonumber(ns.QuestFocusDrawn():match("others=([%d.]+)")) end
local passes, UpdateFrames = 0, ns.UpdateFrames
ns.UpdateFrames = function(...)
	passes = passes + 1
	return UpdateFrames(...)
end
local function Fight(on)
	if bench.state.player.combat == on then return end
	bench.state.player.combat = on
	bench:Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-focus-pace",
	fixed = { client = client },
	dims = {
		{ "focus", { "ending", "on" } },
		{ "beside", { "no", "yes" } },
		{ "fight", { "no", "yes" } },
	},
	cell = function(c)
		db.questRevealOnlyThat = true
		Fight(false)
		forced, hideTracker, ns.frameForceOn, ns.framesWake = 0, true, true, "test"
		ns.BumpSettings()
		Quiet(12)
		hideTracker = false
		ns.TestQuestReveal(4242)
		Quiet(4)
		if Others() ~= 0 then return ("no focus: others %.2f"):format(Others()) end
		-- (The In combat rows up in a fight show the whole tracker: the focus ends there too.)
		if c.fight == "yes" then
			Fight(true)
			Quiet(4)
			if Others() ~= 0 then return ("focus lost in the fight: others %.2f"):format(Others()) end
		end
		local fade = ns.FadeInTime()
		-- (The party's status icons ask no key: their fade as the settings change hid the bug.)
		ns.RemoveGroupFrames("partystatus")
		if c.focus == "ending" then
			db.questRevealOnlyThat = false
			ns.BumpSettings()
		end
		if c.beside == "yes" then forced = 1 end
		ns.framesWake = "test"
		passes = 0
		local took, early
		for i = 1, 150 do
			bench:Step(1 / 30)
			if i == 30 then early = passes end -- (the first second: every cell's fades still going)
			if not took and Others() == 1 then took = i / 30 end
			if took and early then break end
		end
		return (took and (took <= fade + 0.4 and "in time" or "late") or c.focus == "on" and "held" or "never")
			.. ", " .. (early <= 10 and "few" or "many")
	end,
	pins = {
		{ "focus=ending", "in time, few" },
		{ "focus=on", "held, few" },
	},
})
forced, ns.frameForceOn, ns.FrameForcedTarget = nil, forceOn, forcedTarget
for text, n in pairs(bench.count.errors) do print("FAIL an error in the tick: " .. n .. "x " .. text) end
