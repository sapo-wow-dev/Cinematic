-- /cine debug profilerbox: /cine profiler right after a /reload, while the
-- settings pages are still waiting to be made, shows a box (Getting ready to
-- record + the chat's line), then the Recording CPU countdown once they're
-- made (ProfilerPage.lua ShowProfileWaiting; offline Tools/offline/profilerpages.lua).
-- Steps: 1 reload (your click), 2 box (hands off: the command, the box up, the
-- countdown after, two shots). Skips step 2 when the pages were all made already.
-- 3 scroll (hands off, works alone): a recording ends with the page open: scrolled to its
-- end, the last row is in view (fix card 2026-12-27-profiler-page-fit). Its height put
-- back as it was for a moment, how far the page would have scrolled without the fix.
local _, ns = ...
if not ns.TestKit then return end

local function Waiting()
	local n = 0
	for _, entry in ipairs(ns.lazySettingsPages or {}) do
		if not entry.made then n = n + 1 end
	end
	return n
end

-- (The scroll step's: the last recording, taken away for it and put back.)
local kept = {}
local function KeptBack()
	if kept.on then ns.lastProfile, kept.on, kept.last = kept.last, nil, nil end
end
-- The page's Record button (Stop while one runs): by its word, wherever it sits.
local function ButtonSaying(frame, words)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.GetText and child:IsShown() and words[child:GetText() or ""] then return child end
		local found = ButtonSaying(child, words)
		if found then return found end
	end
end
-- (How far a is above b, with its sign: Steps.Gap gives the distance only. nil when either can't be read.)
local function Above(a, b)
	a, b = ns.TestSteps.Num(a), ns.TestSteps.Num(b)
	return a and b and a - b
end
local function LastRow(parts)
	local last
	for _, row in ipairs(parts.partTable.rows) do if row:IsShown() then last = row end end
	return last
end

ns.TestKit.Define({
	name = "profilerbox",
	key = "profilerBoxTest",
	title = "Profiler waiting box",
	about = "/cine profiler with the settings pages still waiting: the box says so, then counts down",
	needs = "One Reload click (the pages must be unmade: step 2 starts right after it)",
	gamepad = false,
	files = { "ProfilerPage.lua" },
	putBack = function()
		if ns.IsProfiling() then ns.StopProfile() end
		KeptBack()
		return "the last recording back"
	end,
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
		{ key = "scroll", title = "the page scrolls to a new recording's last row", handsOff = true,
			proven = "profilerbox run 1 (qa72e, Forever, 2026-12-27): the last row in view at the page's end", run = function(r)
			local Steps = ns.TestSteps
			if InCombatLockdown() then return r:Skip("in a fight: the settings can't open on a page") end
			-- (The player's way: the page on, Start now ticked, no recording listed yet.)
			r:Set("profilerPage", true)
			r:Set("profilerNow", true)
			r:Set("profilerDetailed", false)
			r:Set("profilerSeconds", 30)
			kept.on, kept.last = true, ns.lastProfile
			ns.lastProfile = nil
			ns.OpenOptions("Profiler")
			local canvas = ns.settingsCanvases and ns.settingsCanvases.Profiler
			local up = r:WaitStable(function()
				return ns.profilerPageParts and canvas:IsVisible() and (Steps.Num(canvas.content:GetEffectiveAlpha()) or 0) > 0.9
			end, 0.3, 6, 0.1)
			if not r:Verdict(up, "the Profiler page is up") then return end
			local parts, scroll, content = ns.profilerPageParts, canvas.scroll, canvas.content
			parts.DrawRecording() -- (the page open already, with the old recording's rows: gone too)
			parts.PickTab(1)
			scroll:SetVerticalScroll(0)
			r:Sleep(1.5)
			local before = Steps.Num(content:GetHeight())
			r:Log(("before: page height %s, scrolls by %s, view %s"):format(Steps.Show(before),
				Steps.Show(scroll:GetVerticalScrollRange()), Steps.Show(scroll:GetHeight())))
			if not r:Verdict(LastRow(parts) == nil, "no recorded rows yet") then return end
			local record = ButtonSaying(canvas, { [ns.L["Record"]] = true })
			if not r:Verdict(record, "the Record button is there") then return end
			record:Click()
			r:WaitFor("Waiting for the recording to start", { handsOff = true,
				check = function() return ns.IsProfiling() and "recording" end })
			r:Sleep(6)
			local stop = ButtonSaying(canvas, { [ns.L["Stop"]] = true })
			if not r:Verdict(stop, "the button reads Stop while it records") then return end
			stop:Click()
			r:Sleep(3) -- (the page looks once a second, then fits again a frame later)
			local box = ns.ProfileTimerParts()
			box:Hide() -- (its "done" line would lie over the shot)
			local row = LastRow(parts)
			if not r:Verdict(row, "the recording's rows are listed") then return end
			local after, range = Steps.Num(content:GetHeight()), Steps.Num(scroll:GetVerticalScrollRange())
			local depth = Above(content:GetTop(), row:GetBottom())
			r:Log(("after: page height %s, scrolls by %s, last row %s ends %s down"):format(Steps.Show(after), Steps.Show(range),
				tostring(row.data and row.data.name), Steps.Show(depth)))
			r:Verdict(before and depth and depth > before,
				"the rows end below the page's old height (or this run proves nothing)")
			r:Verdict(after and depth and after >= depth, "the page's height takes the last row in")
			scroll:SetVerticalScroll(range or 0)
			r:Sleep(0.5)
			local under, over = Above(row:GetBottom(), scroll:GetBottom()), Above(scroll:GetTop(), row:GetTop())
			r:Verdict(under and over and under >= -0.5 and over >= -0.5,
				("scrolled to the end, the last row is in view: %s above the view's bottom, %s below its top"):format(
					Steps.Show(under), Steps.Show(over)))
			r:Shot("the page at its end", { behind = _G.SettingsPanel })
			-- (Without the fix: does the game's own range take the rows in anyway? Rule
			-- forever.scrollframe.range-counts-clipped. A line, no verdict: both answers are fine.)
			if before then
				content:SetHeight(before)
				r:Sleep(0.5)
				local old = Steps.Num(scroll:GetVerticalScrollRange())
				r:Log(("without the fix (height %s): scrolls by %s, the last row needs %s"):format(Steps.Show(before),
					Steps.Show(old), Steps.Show(depth and depth - (Steps.Num(scroll:GetHeight()) or 0))))
			end
			KeptBack()
			parts.DrawRecording()
			parts.PickTab(1) -- (its height and rows as they were)
			if _G.SettingsPanel and not InCombatLockdown() then HideUIPanel(_G.SettingsPanel) end
		end },
	},
})
