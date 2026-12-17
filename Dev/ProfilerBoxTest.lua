-- /cine debug profilerbox: /cine profiler right after a /reload, while the
-- settings pages are still waiting to be made, shows a box (Getting ready to
-- record + the chat's line), then the Recording CPU countdown once they're
-- made (ProfilerPage.lua ShowProfileWaiting; offline Tools/offline/profilerpages.lua).
-- Steps: 1 reload (your click), 2 box (hands off: the command, the box up, the
-- countdown after, two shots). Skips step 2 when the pages were all made already.
local _, ns = ...
if not ns.TestKit then return end

local function Waiting()
	local n = 0
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if not entry.made then n = n + 1 end
	end
	return n
end

ns.TestKit.Define({
	name = "profilerbox",
	key = "profilerBoxTest",
	title = "Profiler waiting box",
	about = "/cine profiler with the settings pages still waiting: the box says so, then counts down",
	needs = "One Reload click (the pages must be unmade: step 2 starts right after it)",
	gamepad = false,
	files = { "ProfilerPage.lua" },
	context = function() return ("pages waiting at the start: %d"):format(Waiting()) end,
	steps = {
		{ key = "reload", title = "reload so the pages are waiting", run = function(r)
			r:WaitFor("Reload, so the settings pages are waiting again", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "box", title = "the box while they're made, then the countdown", run = function(r)
			if not ns.ProfileTimerParts then return r:Fail("ns.ProfileTimerParts is missing: the box can't be read") end
			local box, title, note = ns.ProfileTimerParts() -- (not behind an "and": it would keep one value)
			local before = Waiting()
			if before == 0 then return r:Skip("the pages were all made already (0 waiting): nothing to wait for") end
			r:Log(("pages waiting: %d"):format(before))
			local t0 = GetTime()
			ns.ProfilerCommand("5")
			r:Verdict(not ns.IsProfiling(), "not recording at once: the pages come first")
			r:Verdict(box:IsShown(), "the box is up")
			r:Verdict(title:GetText() == "Getting ready to record", "title: " .. tostring(title:GetText()))
			local text = note:GetText() or ""
			r:Verdict(text:find("settings pages still waiting", 1, true) ~= nil, "it carries the chat's line")
			-- (the note must sit inside the box, wrapped, not run out of it)
			local Steps = ns.TestSteps
			local noteBottom, boxBottom = Steps.Num(note:GetBottom()), Steps.Num(box:GetBottom())
			r:Log(("note bottom %s, box bottom %s, box height %s"):format(Steps.Show(noteBottom), Steps.Show(boxBottom),
				Steps.Show(Steps.Num(box:GetHeight()))))
			r:Verdict(noteBottom and boxBottom and noteBottom >= boxBottom, "the note sits inside the box")
			r:Shot("the waiting box", { behind = box })
			r:WaitFor("Waiting for the pages to be made, then the recording", { handsOff = true,
				check = function() return ns.IsProfiling() and "recording" end })
			r:Log(("the recording started %.1f s after the command, %d pages waiting"):format(GetTime() - t0, Waiting()))
			r:Sleep(1.5) -- (the countdown's own update sets its text)
			r:Verdict(box:IsShown(), "the box stays up for the countdown")
			r:Verdict((title:GetText() or ""):find("Recording CPU", 1, true) ~= nil, "now reads: " .. tostring(title:GetText()))
			local height = Steps.Num(box:GetHeight()) -- (a float in game: 75.99996 at the wait, run q358d)
			r:Verdict(height and math.abs(height - 50) < 0.1, "its usual height again: " .. Steps.Show(height))
			r:Shot("the countdown", { behind = box })
			ns.StopProfile()
		end },
	},
})
