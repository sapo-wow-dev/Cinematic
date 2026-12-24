-- Cinematic: the game's Stopwatch (/stopwatch) and its Countdown numbers, rows on the
-- Timers page (Frames.lua: stopwatch, countdown). 2026-12-24, Discord "Hide/Fade Blizzard
-- StopwatchFrame".
--
--  * The stopwatch's window is made when the game loads Blizzard_TimeManager (the first
--    /stopwatch, or its clock); the frames scan hooks it then.
--  * The CQL word "stopwatch" is true while it's counting (Stopwatch_IsPlaying), so the row's
--    rule "stopwatch" shows it only while running. The frames pass reads it when a rule names it.
--  * Opening it any way (/stopwatch, its clock, a countdown typed) brings it up for REVEAL
--    seconds, faded or not (the stopwatchReveal setting, on to start with), so you see where
--    it is: ns.KEEP_UP, the same hold the whisper icon has.
-- Cost: three hooks and one function call, on a click or a command. A rule naming "stopwatch"
-- asks Stopwatch_IsPlaying once a look. Nothing per frame, nothing made.
local _, ns = ...
local _, hooksecurefunc = ns.TimedFile("GameTimers.lua")
local L = ns.L

local REVEAL = 4 -- seconds the stopwatch stays up after it's opened
local revealUntil = 0

-- true while the stopwatch is counting (up or down); false with none made yet
function ns.StopwatchRunning()
	local playing = _G.Stopwatch_IsPlaying
	if type(playing) ~= "function" then return false end
	return playing() and true or false
end

function ns.StopwatchReveal()
	if not ns.db.stopwatchReveal then return end
	revealUntil = GetTime() + REVEAL
	ns.WakeFramesPass("stopwatch opened")
	ns.WakeFramesAt(revealUntil + 0.05, "end: stopwatch reveal")
end
function ns.StopwatchRevealLeft() return math.max(0, revealUntil - GetTime()) end

-- Asked on each frames pass while it would be faded, so only reads.
local OPENED = L["You just opened the stopwatch"]
ns.KEEP_UP.StopwatchFrame = function()
	if GetTime() < revealUntil then return OPENED, "Timers", "stopwatchReveal" end
end

-- (Made when the game loads Blizzard_TimeManager, on its first use: the frames scan looks
-- until it's there, once. Not ns.WhenAddonLoads: that lists a Blizzard addon as supported.)
local hookedShow, hookedFns = false, {}
function ns.GameTimersFind()
	-- (Their rows only fade frames on the list: the numbers' holder is there from the start, the stopwatch's window once the game makes it. A seen frame is skipped.)
	local numbers = _G.TimerTracker
	if numbers and ns.AddFoundFrame then ns.AddFoundFrame(numbers, "countdown") end
	local frame = _G.StopwatchFrame
	if not frame then return end
	if ns.AddFoundFrame then ns.AddFoundFrame(frame, "stopwatch") end
	if not hookedShow then
		hookedShow = true
		hooksecurefunc(frame, "Show", ns.StopwatchReveal)
	end
	-- (Counting or not changed: the "stopwatch" word's rows look again. Each once, as it's there.)
	for _, name in ipairs({ "Stopwatch_Play", "Stopwatch_Pause", "Stopwatch_Clear" }) do
		if not hookedFns[name] and type(_G[name]) == "function" then
			hookedFns[name] = true
			hooksecurefunc(name, function() ns.WakeFramesPass("stopwatch state") end)
		end
	end
end
ns.AddScanner(ns.GameTimersFind)
