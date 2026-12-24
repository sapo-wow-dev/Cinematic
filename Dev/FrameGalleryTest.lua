-- /cine debug framegallery: a picture of every game frame that Tools/uncovered.py
-- skips as a "window" by its strata or hidden + toplevel alone (the guess that
-- hid the Stopwatch, 2026-12-24), so a person can see what each one IS and say
-- fade it, leave it, or ask for it. Nothing to do: each step shows one frame the
-- way the game does where that is simple (the Stopwatch, the countdown timer),
-- otherwise just Show() with whatever it holds, logs its size and place, takes
-- a shot behind it, and puts it back. A frame that isn't there on this client,
-- or shows nothing without a real event (a deadly debuff, a quest choice), says
-- so in a SKIP/log line instead of faking it. Into CinematicDB.frameGalleryTestLog.
-- Dev copy only.
local _, ns = ...

-- name = the game's frame; how = what it is, in game words; show = the game's own
-- way to put it up (optional, else Show()); undo = the game's own way to take it down.
local FRAMES = {
	{ name = "StopwatchFrame", what = "the /stopwatch timer window",
		show = function(f) f:Show() end },
	{ name = "TimerTracker", what = "the big countdown numbers and bar (pull timer, battleground start)",
		show = function(f)
			local go = _G.TimerTracker_OnEvent
			if go then go(f, "START_TIMER", 1, 12, 12) end
		end },
	{ name = "UIWidgetCenterDisplayFrame", what = "the center-screen widget (scenario and event banners)" },
	{ name = "DeadlyDebuffFrame", what = "the big warning icon for a deadly debuff on you (empty without one)" },
	{ name = "PlayerChoiceTimeRemaining", what = "the countdown on a quest choice window" },
	{ name = "TicketStatusFrame", what = "the 'you have an open help ticket' button" },
	{ name = "StreamingIcon", what = "the little icon while the game downloads files" },
	{ name = "PingFrame", what = "the ping wheel (hold the ping key)" },
	{ name = "EventToastManagerFrame", what = "the level-up and event toasts", nofake = true },
	{ name = "GamepadRadial", what = "the gamepad radial menu", nofake = true },
	{ name = "StackSplitFrame", what = "the box that asks how many of a stack to split" },
}

local steps = {}
for i, e in ipairs(FRAMES) do
	steps[#steps + 1] = { key = "f" .. i, title = e.name, run = function(r)
		local f = _G[e.name]
		r:Log(("%s: %s"):format(e.name, e.what))
		if not f then
			r:Skip(e.name .. " doesn't exist on this client")
			return
		end
		if f.IsForbidden and f:IsForbidden() then
			-- (A secure frame: our code can't even ask if it's shown. Read it from Blizzard's code.)
			r:Skip(e.name .. " is forbidden to addons: read from Blizzard's code instead")
			return
		end
		if e.nofake then
			-- (Shown by a real event only, and our Show() on it is blocked or half drawn.)
			r:Skip(e.name .. " needs the real event; read from Blizzard's code instead")
			return
		end
		local was = f:IsShown()
		local okShow, err = pcall(e.show or f.Show, f)
		if not okShow then r:Log("show error: " .. tostring(err)) end
		r:Sleep(0.5)
		local l, b, w, h = f:GetRect()
		r:Log(("%s: shown=%s size=%s x %s at %s,%s alpha=%s strata=%s"):format(e.name, tostring(f:IsShown()),
			tostring(w and math.floor(w)), tostring(h and math.floor(h)), tostring(l and math.floor(l)),
			tostring(b and math.floor(b)), tostring(f:GetAlpha()), tostring(f:GetFrameStrata())))
		if f:IsShown() and w and w > 1 and h and h > 1 then
			-- (TimerTracker is a screen-sized holder: a backing would cover the world.)
			r:Shot(e.name .. ": " .. e.what, e.name ~= "TimerTracker" and { behind = f } or nil)
			r:Pass(e.name .. " drawn, " .. math.floor(w) .. "x" .. math.floor(h))
		else
			r:Skip(e.name .. " draws nothing without a real event")
		end
		if not was and f:IsShown() then
			if e.name == "TimerTracker" then
				-- (The game's own stop for the timer type we started: it kept counting
				-- into the next shots in run qeb43.)
				local go = _G.TimerTracker_OnEvent
				if go then go(f, "STOP_TIMER_OF_TYPE", 1) end
			else
				f:Hide()
			end
		end
	end }
end

ns.TestKit.Define({
	name = "framegallery",
	key = "frameGalleryTest",
	title = "Frame gallery",
	about = "a picture of each game frame our finder skipped as a window: what it is, to decide fade or leave",
	files = {},
	context = function() return "frame gallery: no setup needed" end,
	steps = steps,
})
