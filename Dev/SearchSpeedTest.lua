-- /cine debug searchspeed: the settings search with pages not made yet
-- (2026-12-11: "calm" showed "Searching..." for 9 s, 96 pages made at 3 ms a
-- frame over 560 frames, nothing shown meanwhile; the user's log). Since:
-- what's made searched at once, "Searching N more pages..." under it, the rest
-- made at 12 ms a frame and as many pages as fit, the Style editor's rows
-- (Nameplate Quick, Nameplate Auras, Cast Bar Style: 108-151 ms in one frame)
-- stopping between them. Offline: Tools/offline/lazysearch.lua. Hands off.
--   1 search  the settings opened, "calm" put in the main search box: when
--             the first matches show, the frames and seconds till every page
--             is made, each page's longest frame from the log, the best match
--             (PASS/FAIL), two shots of the list
-- Into CinematicDB.searchSpeedTestLog. Dev copy only.
local _, ns = ...
if not ns.TestKit then return end

local QUERY = "calm"
-- (Before, the user's log 2026-12-11 17:18: 9.0 s, 560 frames, 3.1 s of building.)
local MAX_FRAMES, MAX_STEP_MS = 300, 40
-- (Their Style editor's frame: 90-120 ms in q8474, Nameplate Style too.)
local SLOW_PAGES = { ["Nameplate Quick"] = true, ["Nameplate Auras"] = true, ["Cast Bar Style"] = true,
	["Nameplate Style"] = true }

ns.TestKit.Define({
	name = "searchspeed",
	key = "searchSpeedTest",
	title = "Settings search speed",
	about = "the settings search with pages not made yet: matches at once, the rest made faster; nothing to do",
	gamepad = false, -- (the gamepad UI builds pages off its watch, lazyPages.OffNav: another cost)
	context = function()
		return ("pages not made yet: %d"):format(ns.LazyPagesWaiting and ns.LazyPagesWaiting() or -1)
	end,
	steps = {
		{ key = "search", title = "search with pages not made yet", seconds = 15, handsOff = true, run = function(r)
			local waiting = ns.LazyPagesWaiting and ns.LazyPagesWaiting() or 0
			r:Log(("pages not made yet: %d (made ahead since login: the rest)"):format(waiting))
			if waiting < 10 then
				r:Skip(("only %d pages left to make: they were made ahead since login, nothing to time"):format(waiting))
				return
			end
			ns.OpenOptions()
			-- (Read as it waits: the box is made with its page, on first open; read before it, nil for good,
			-- run qe876 hung 7 minutes here. 10 s at most, then on.)
			local openBy = GetTime() + 10
			r:WaitFor(nil, { check = function()
				local each = ns.mainSearchBox
				return each ~= nil or GetTime() >= openBy or nil -- (made: opened below, hidden till then)
			end })
			local box = ns.mainSearchBox
			r:Require(box and box.SearchState ~= nil, "the main search box is made, with its state to read")
			-- (The box hides behind the search icon till it's clicked: the icon's own click, as the player.
			-- Set while hidden, its text started no search, run qa073.)
			local canvas = ns.settingsCanvases and ns.settingsCanvases.CineMode
			local bar = canvas and canvas.pageBar
			if not box:IsVisible() and bar and bar.OpenSearch then bar.OpenSearch() end
			r:Sleep(0.2)
			r:Log(("main search box: shown %s (opened by the search icon's click: %s)"):format(
				tostring(box:IsVisible()), tostring(bar ~= nil and bar.OpenSearch ~= nil)))
			r:Require(box:IsVisible(), "the main search box is open, as after a click on the search icon")
			-- (The log's lines from now, by their time: the log is trimmed in batches as it grows, so a count
			-- taken now points elsewhere later; run q8474 found 14 of the 101 pages made.)
			local logFrom = date("%H:%M:%S")
			-- (Each frame from the text set: searching, matches, pages left.)
			local frames, firstMatchFrame, sawLeft, started = 0, nil, 0, debugprofilestop()
			local doneAt, doneFrames
			-- (Whether the box's OnTextChanged runs for the test's SetText, and when: run q3982 read "not
			-- searching" straight after it. Counted by a hook of the test's own, beside the search's.)
			local changed, changedFrame = 0, nil
			box:HookScript("OnTextChanged", function()
				if not started then return end
				changed = changed + 1
				changedFrame = changedFrame or frames
			end)
			-- (Done: searching seen, then not. Every frame till then.)
			local seenSearching = false
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function()
				frames = frames + 1
				local searching, count, left = box.SearchState()
				if searching then seenSearching = true end
				if count > 0 and not firstMatchFrame then firstMatchFrame = frames end
				if left > sawLeft then sawLeft = left end
				if seenSearching and not searching and not doneAt then
					doneAt, doneFrames = debugprofilestop(), frames
					watch:SetScript("OnUpdate", nil)
				end
			end)
			box:SetText(QUERY)
			local searchingAtOnce, countAtOnce, leftAtOnce = box.SearchState()
			r:Log(("right after typing: searching %s, %d matches, %d pages left, OnTextChanged %d time(s)"):format(
				tostring(searchingAtOnce), countAtOnce, leftAtOnce, changed))
			r:Sleep(0.4)
			local searchingLater, countLater, leftLater = box.SearchState()
			r:Log(("0.4 s later (frame %d): searching %s, %d matches, %d pages left; OnTextChanged %d time(s), first on frame %s"):format(
				frames, tostring(searchingLater), countLater, leftLater, changed, tostring(changedFrame)))
			-- (No OnTextChanged from SetText: typed the way a key does, Insert, and read again.)
			if changed == 0 then
				box:SetText("")
				box:Insert(QUERY)
				r:Sleep(0.4)
				searchingLater, countLater, leftLater = box.SearchState()
				r:Log(("after Insert instead: searching %s, %d matches, %d pages left; OnTextChanged %d time(s)"):format(
					tostring(searchingLater), countLater, leftLater, changed))
			end
			if not seenSearching and countLater == 0 then
				watch:SetScript("OnUpdate", nil)
				started = nil
				box:SetText("")
				return r:Fail(("typing started no search: OnTextChanged ran %d time(s), the search never made pages"):format(changed))
			end
			if countAtOnce == 0 then countAtOnce, leftAtOnce = countLater, leftLater end
			local _, _, _, _, list = box.SearchState()
			-- (The shot's own time left out of the seconds: the game stalls taking it, q8474's 6.10 s had one.)
			local shotFrom = debugprofilestop()
			r:Shot("the list while pages are made", { behind = list })
			local shotMs = debugprofilestop() - shotFrom
			r:Log(("the shot took %.0f ms, its pacing included (in the seconds below)"):format(shotMs))
			-- (60 s at most: never made in that time is a FAIL with what's left, not a hang.)
			local doneBy = GetTime() + 60
			r:WaitFor(nil, { check = function() return (doneAt or GetTime() >= doneBy) and true or nil end })
			if not doneAt then
				watch:SetScript("OnUpdate", nil)
				local _, count, left = box.SearchState()
				box:SetText("")
				return r:Fail(("still making pages after 60 s: %d left, %d matches, %d frames"):format(left, count, frames))
			end
			local seconds = (doneAt - started) / 1000 -- (the shot's time in it: pages go on being made meanwhile)
			local searching, count, _, best = box.SearchState()
			r:Log(("all made: %.2f s over %d frames; first matches on frame %s; most pages left shown %d"):format(
				seconds, doneFrames, tostring(firstMatchFrame), sawLeft))
			r:Verdict(firstMatchFrame ~= nil and firstMatchFrame <= 3 and countAtOnce > 0,
				("matches shown at once while pages are made (frame %s, %d matches, %d pages left)"):format(
					tostring(firstMatchFrame), countAtOnce, leftAtOnce))
			r:Verdict(sawLeft > 0, ("Searching N more pages shown (up to %d)"):format(sawLeft))
			-- (Seconds include a screenshot mid-way (the kit's, paced): logged, the frames judged. q8474: 6.10 s,
			-- 180 frames.)
			r:Log(("every page made in %.2f s, a screenshot included (9.0 s before, none then)"):format(seconds))
			r:Verdict(doneFrames <= MAX_FRAMES, ("over %d frames (at most %d; 560 before)"):format(doneFrames, MAX_FRAMES))
			r:Verdict(not searching and count > 0 and tostring(best):lower():find("calm", 1, true) ~= nil,
				("then every match: %d, the best %q"):format(count, tostring(best)))
			-- Each page's made line: its work, frames and longest frame.
			local pages, work, longest, over, slow = 0, 0, 0, {}, {}
			for _, line in ipairs(ns.db.log or {}) do
				local name, ms, steps, long = tostring(line):match(
					"settings page (.-) made when first needed %(search%) in (%d+) ms over (%d+) frames.-, longest ([%d%.]+) ms")
				if name and tostring(line):sub(1, 8) < logFrom then name = nil end
				if name then
					pages, work = pages + 1, work + tonumber(ms)
					long = tonumber(long)
					if long > longest then longest = long end
					if long > MAX_STEP_MS then
						over[#over + 1] = ("%s %.0f ms"):format(name, long)
						-- (Where, for each: the longest frame's ends and its slowest marked stretch. qa8f3 had
						-- them only for the four named pages: Self Text, Tooltip Style needed another run.)
						r:Log(("over %d ms: %s %.1f ms (%s); slowest marked stretch %s"):format(MAX_STEP_MS, name, long,
							tostring(line):match("longest [%d%.]+ ms %((.-)%)") or "?",
							tostring(line):match("slowest marked stretch (.-%))") or "no marks"))
					end
					if SLOW_PAGES[name] then
						-- (Its slowest stretch between the editor's named spots, ns.PageBuildMark; where the
						-- longest frame went from and to.)
						local stretch = tostring(line):match("slowest marked stretch (.-%))") or "no marks"
						local where = tostring(line):match("longest [%d%.]+ ms %((.-)%)") or "?"
						slow[#slow + 1] = ("%s %.1f ms over %s frames (%s); slowest marked stretch %s"):format(
							name, long, steps, where, stretch)
					end
				end
			end
			r:Log(("%d pages made for it, %d ms of work, longest frame %.1f ms"):format(pages, work, longest))
			table.sort(slow)
			r:Log("the Style editor pages: " .. (#slow > 0 and table.concat(slow, "; ") or "none made here"))
			r:Verdict(#over == 0, ("no page's frame over %d ms (%s)"):format(MAX_STEP_MS,
				#over > 0 and table.concat(over, ", ") or "none"))
			r:Shot("every match", { behind = list })
			box:SetText("")
			box:ClearFocus()
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
