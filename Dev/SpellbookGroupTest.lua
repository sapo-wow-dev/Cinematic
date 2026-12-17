-- /cine debug bookgroup (dev copy only): Show while the spellbook is open
-- (Action bars tab, barsWithSpellbook) brings up the action bars' whole
-- Mouseover group, as hovering the bars does: the buttons, the bar art,
-- micro menu, bags and XP bar. (The user, 2026-12-10: on their own Edit
-- Mode layout only the bare buttons came up with the macros window.)
-- Offline: Tools/offline/spellbookgroupmatrix.lua.
--
-- A kit test (Dev/TestKit.lua), CineMode on for its steps. Steps:
--   1 mouse  put the mouse in the middle of the screen (your one action)
--   2 open   setting on: macros window shut, then open, then shut again;
--            each row's seen alpha (PASS: every row down shut comes up open)
--   3 off    setting off: the window open again, the group stays down
--            (the buttons too, as before)
--   4 page   a group's own Stays after mouseover (2026-12-12): its slider in
--            the opened Quest tracker group, dragged to 8 and to Default;
--            what it covers, in that group and beside Hover reach
--   5 stay   the mouse on your quest tracker 15 s without moving (up the
--            whole time: Blu on Discord said it fades), then off it: the
--            tracker and micro menu (a group on 8 sec) and the bags (a group
--            with the tracker on the page's 3) each go on their own time
--            No quest tracked: the step tracks your first one for the run; an
--            empty quest log: the micro menu in its place (q673f skipped).
-- Offline for 5: Tools/offline/hoverstaymatrix.lua.
-- Each read: per row, the highest GetEffectiveAlpha of its shown frames.

local _, ns = ...

-- The rows read: the action bars' default group's own, and the bar art (its
-- frames go with the main bar's row).
local ROWS = { "mainbar", "barart", "micro", "bags", "xp", "rep" }
local ROW_OF = { mainbar = true, micro = true, bags = true, xp = true, rep = true }

local function Read()
	local best = {}
	for _, entry in ipairs(ns.managed or {}) do
		local row = entry.group == "barart" and "barart" or (ROW_OF[entry.row or ns.HoverRowFor(entry)] and (entry.row or ns.HoverRowFor(entry)))
		local f = entry.frame
		if row and f and f.IsShown then
			local ok, shown = pcall(f.IsShown, f)
			local okA, alpha = pcall(f.GetEffectiveAlpha, f)
			if ok and shown and okA and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
				best[row] = math.max(best[row] or 0, alpha)
			end
		end
	end
	return best
end

local function Line(label, best)
	local parts = {}
	for _, row in ipairs(ROWS) do
		parts[#parts + 1] = ("%s %s"):format(row, best[row] and ("%.2f"):format(best[row]) or "-")
	end
	return label .. ": " .. table.concat(parts, ", ")
end

local function Macros()
	if not _G.MacroFrame then
		if _G.ShowMacroFrame then pcall(_G.ShowMacroFrame) end
	end
	return _G.MacroFrame
end

local function Open(r, open)
	local frame = Macros()
	if not frame then return false end
	if open then ShowUIPanel(frame) else HideUIPanel(frame) end
	r:Sleep(2) -- (the fade, and the pass after it)
	return frame:IsShown() == open
end

local function CineOn(r)
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r:Sleep(2)
	return ns.IsCineModeOn and ns.IsCineModeOn() or false
end

local function CineOff(r)
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r.cineAllowed = nil
end

local function Layout()
	if not (C_EditMode and C_EditMode.GetLayouts) then return "no Edit Mode" end
	local ok, info = pcall(C_EditMode.GetLayouts)
	if not ok or type(info) ~= "table" or not info.layouts then return "?" end
	local active = info.activeLayout
	-- (The first two are the game's presets, not in the list.)
	local layout = active and info.layouts[active - 2]
	return ("%s (#%s)"):format(layout and tostring(layout.layoutName) or "a preset", tostring(active))
end

-- The quest tracker's faded frame, or nil when it isn't on screen to hover.
local function TrackerEntry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == _G.ObjectiveTrackerFrame and entry.frame then
			return ns.Flag(entry.frame:IsVisible()) and entry or nil
		end
	end
end

-- The first quest in the log (not a header or hidden), to track for the run.
local function FirstLogQuest()
	local log = C_QuestLog
	if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.AddQuestWatch) then return nil end
	for i = 1, log.GetNumQuestLogEntries() or 0 do
		local info = log.GetInfo(i)
		if info and not info.isHeader and not info.isHidden and info.questID and info.questID > 0 then return info.questID end
	end
end

-- The highest alpha of a row's shown frames now.
local function RowAlpha(row)
	local best = 0
	for _, entry in ipairs(ns.managed or {}) do
		if (entry.row or ns.HoverRowFor(entry)) == row then
			local ok, shown = pcall(entry.frame.IsShown, entry.frame)
			local okA, alpha = pcall(entry.frame.GetEffectiveAlpha, entry.frame)
			if ok and shown and okA and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
				best = math.max(best, alpha)
			end
		end
	end
	return best
end

-- A Hover Groups page slider by the group it's for and the field only it has.
local function GroupSlider(root, preset, stay)
	for _, child in ipairs({ root:GetChildren() }) do
		if child.index and child.WidestValue and child:IsVisible() and (child.widest ~= nil) == stay then
			local group = ns.GetHoverGroups()[child.index]
			if group and group.preset == preset then return child end
		end
		local found = GroupSlider(child, preset, stay)
		if found then return found end
	end
end

local PAGE, OPEN_IDS = "Mouseover groups", { "Mouseover groups/preset:quests", "Mouseover groups/preset:bars" }

ns.TestKit.Define({
	name = "bookgroup",
	key = "bookGroupTest",
	title = "Spellbook: the bars' whole group",
	about = "Show while the spellbook is open brings up the action bars' whole Mouseover group",
	needs = "Out of a fight, CineMode off to start (the test turns it on)",
	gamepad = false,
	settings = { "barsWithSpellbook", "mouseover", "mouseoverHold", "hoverGroups" },
	files = { "Frames.lua", "UI/Why.lua", "Options.lua" },
	context = function() return "Edit Mode layout " .. Layout() end,
	putBack = function(extra)
		if _G.MacroFrame and _G.MacroFrame:IsShown() then HideUIPanel(_G.MacroFrame) end
		if extra and type(extra.open) == "table" and ns.db.sectionsOpen then
			for _, id in ipairs(OPEN_IDS) do ns.db.sectionsOpen[id] = extra.open[id] end
		end
		if extra and tonumber(extra.tracked) then pcall(C_QuestLog.RemoveQuestWatch, tonumber(extra.tracked)) end
		return "the macros window shut, the page's groups as they were"
	end,
	steps = {
		{ key = "mouse", title = "the mouse off the bars", run = function(r)
			-- (seconds alone is only the box's countdown, it never ends the wait:
			-- q9620 sat on this ask till Skip. The check ends it.)
			local endAt = GetTime() + 6
			r:WaitFor("Put the mouse in the middle of the screen, off every bar, and leave it there.",
				{ seconds = 6, check = function() return GetTime() >= endAt end })
			r:Log("Edit Mode layout " .. Layout())
		end },
		{ key = "open", title = "setting on: the macros window brings the group", handsOff = true, run = function(r)
			r:Set("barsWithSpellbook", true)
			r:Set("mouseover", true)
			if not CineOn(r) then CineOff(r) return r:Skip("CineMode didn't come on") end
			Open(r, false)
			local shut = Read()
			r:Log(Line("shut", shut))
			if not Open(r, true) then CineOff(r) return r:Fail("the macros window didn't open") end
			local open = Read()
			r:Log(Line("open", open))
			r:Log("/cine why micro up for the window: " .. tostring(ns.SpellbookRowUp("micro", false)))
			r:Shot("macros window open, setting on: the whole bar group up")
			Open(r, false)
			local again = Read()
			r:Log(Line("shut again", again))
			r:Shot("macros window shut: the group faded again")
			CineOff(r)
			local bad, checked = {}, 0
			for _, row in ipairs(ROWS) do
				if shut[row] and shut[row] < 0.5 then
					checked = checked + 1
					if not (open[row] and open[row] >= 0.9) then bad[#bad + 1] = row .. " stayed down open" end
					if not (again[row] and again[row] < 0.5) then bad[#bad + 1] = row .. " stayed up shut again" end
				end
			end
			r:Verdict(checked >= 3 and #bad == 0, ("%d rows faded shut; %s"):format(checked,
				#bad == 0 and "all came up with the window and went down after" or table.concat(bad, ", ")))
		end },
		{ key = "off", title = "setting off: the group stays down", handsOff = true, run = function(r)
			r:Set("barsWithSpellbook", false)
			if not CineOn(r) then CineOff(r) return r:Skip("CineMode didn't come on") end
			Open(r, false)
			local shut = Read()
			if not Open(r, true) then CineOff(r) return r:Fail("the macros window didn't open") end
			local open = Read()
			r:Log(Line("shut", shut))
			r:Log(Line("open, setting off", open))
			Open(r, false)
			CineOff(r)
			local bad = {}
			for _, row in ipairs(ROWS) do
				if shut[row] and shut[row] < 0.5 and open[row] and open[row] >= 0.5 then bad[#bad + 1] = row end
			end
			r:Verdict(#bad == 0, #bad == 0 and "nothing came up with the setting off"
				or "came up anyway: " .. table.concat(bad, ", "))
		end },
		{ key = "page", title = "a group's own stay time: its slider", handsOff = true,
			proven = "bookgroup q673f (Forever, 2026-12-12): saves, its words, covers nothing, both shots seen", run = function(r)
			r:Set("mouseover", true)
			r:Set("mouseoverHold", 3)
			r:Set("hoverGroups", nil) -- (the default groups, till the drag makes them yours)
			ns.db.sectionsOpen = ns.db.sectionsOpen or {}
			local was = {}
			for _, id in ipairs(OPEN_IDS) do
				was[id] = ns.db.sectionsOpen[id]
			end
			r:Keep("open", was)
			for _, id in ipairs(OPEN_IDS) do ns.db.sectionsOpen[id] = true end
			ns.OpenOptions(PAGE)
			r:Sleep(1.5)
			local canvas = ns.settingsCanvases and ns.settingsCanvases[PAGE]
			if not canvas then return r:Fail("no Hover Groups page") end
			for _, preset in ipairs({ "quests", "bars" }) do
				local slider = GroupSlider(canvas, preset, true)
				if not slider then
					r:Fail(preset .. ": no Stays after mouseover slider in the opened group")
				else
					local scroll = canvas.scroll
					if scroll and scroll:GetTop() and slider:GetTop() then
						scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0,
							scroll:GetVerticalScroll() + scroll:GetTop() - slider:GetTop() - 200)))
					end
					r:Sleep(0.5)
					local first = tostring(slider.title:GetText())
					r:Verdict(first:find("(", 1, true) and first:find("3", 1, true), preset .. " starts on Default: " .. first)
					local hits = r:Overlaps(slider, canvas, { slider.title })
					r:Verdict(#hits == 0, preset .. " covers " .. (#hits == 0 and "nothing" or table.concat(hits, "; ")))
					if preset == "bars" then
						r:Verdict(GroupSlider(canvas, preset, false) ~= nil, "bars: Hover reach is there too")
					end
					-- (A drag: the slider runs from 0, -1 moved up one, Options.lua's Slider.)
					slider:SetValue(8 + 1)
					local group = ns.GetHoverGroups()[slider.index]
					r:Verdict(group.preset == preset and group.stay == 8 and tostring(slider.title:GetText()):find("8", 1, true),
						("%s dragged to 8: saved %s, says %s"):format(preset, tostring(group.stay), tostring(slider.title:GetText())))
					r:Shot(preset .. ": its stay time at 8", { behind = SettingsPanel })
					slider:SetValue(0)
					group = ns.GetHoverGroups()[slider.index]
					r:Verdict(group.stay == nil, preset .. " all the way left: saved " .. tostring(group.stay))
				end
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "stay", title = "each group goes on its own time",
			proven = "bookgroup q6ba2 (retail, 2026-12-12): tracker and micro menu 7.8 s of 8, bags 2.8 of 3, up 13 s under a still mouse", run = function(r)
			if not TrackerEntry() then
				local quest = FirstLogQuest()
				r:Log(("no tracker on screen (frame %s); first quest in the log: %s"):format(
					tostring(_G.ObjectiveTrackerFrame ~= nil), tostring(quest)))
				if quest then
					r:Keep("tracked", quest)
					pcall(C_QuestLog.AddQuestWatch, quest)
					r:Sleep(2)
				end
			end
			-- (The row the mouse goes on, and the one on 8 sec with it.)
			local main, other, name = "quests", "micro", "quest tracker"
			if not TrackerEntry() then main, other, name = "micro", "xp", "micro menu" end
			r:Log("the mouse goes on: " .. name)
			r:Set("mouseover", true)
			r:Set("mouseoverHold", 3)
			r:Set("hoverGroups", {
				{ name = "Stay 8", members = { main, other }, triggers = {}, stay = 8 },
				{ name = "Stay default", members = { main, "bags" }, triggers = {} },
			})
			if not CineOn(r) then CineOff(r) return r:Skip("CineMode didn't come on") end
			r:Sleep(4)
			local WANT, down = { [main] = 8, [other] = 8, bags = 3 }, {}
			for row in pairs(WANT) do
				local alpha = RowAlpha(row)
				down[row] = alpha < 0.05
				r:Log(("before: %s %.2f%s"):format(row, alpha, down[row] and "" or " (up already: not judged)"))
			end
			local function On()
				for _, entry in ipairs(ns.managed) do
					if (entry.row or ns.HoverRowFor(entry)) == main and ns.IsEntryHovered(entry) then return true end
				end
				return false
			end
			r:WaitFor(main == "quests" and "Put the mouse on a quest in your quest tracker and leave it there."
				or "Put the mouse on a button of your micro menu and leave it there.", { check = On })
			-- (Read each 0.2 s by the wait's own check: the first 2 s are its fade in.)
			local start, lowest, off = GetTime(), 1, 0
			r:WaitFor("Leave the mouse where it is.", { seconds = 15, handsOff = true, check = function()
				local at = GetTime() - start
				if at >= 2 then
					if On() then lowest = math.min(lowest, RowAlpha(main)) else off = off + 1 end
				end
				return at >= 15
			end })
			r:Log(("resting 13 s: the %s's lowest alpha %.2f, %d reads not over it"):format(name, lowest, off))
			r:Verdict(off == 0 and lowest >= 0.9, "the " .. name .. " stays up under a resting mouse")
			r:Shot("the mouse resting on the " .. name .. ": its groups up")
			-- (Slipped off already: no moment to time from.)
			if not On() then CineOff(r) return r:Fail("the mouse wasn't on the " .. name .. " to leave it: Requeue") end
			-- (Timed every frame, the waits' checks come 0.2 s apart: when the mouse
			-- left, when each row began to fade and when it was gone.)
			local left, fades, last, back, over = nil, {}, {}, 0, true
			local timing = CreateFrame("Frame")
			timing:SetScript("OnUpdate", function()
				local now, on = GetTime(), On()
				if over and not on then left, fades, last = now, {}, {} end
				if on and not over then back = back + 1 end
				over = on
				for row in pairs(left and WANT or {}) do
					local alpha = RowAlpha(row)
					if alpha < 0.99 and not fades[row] then fades[row] = now - left end
					if alpha >= 0.02 then last[row] = now - left end
				end
			end)
			r:WaitFor("Now move the mouse to the middle of the screen and leave it there.",
				{ check = function() return left ~= nil and not over end })
			local start2 = GetTime()
			r:WaitFor("Leave the mouse in the middle.", { seconds = 12, handsOff = true,
				check = function() return GetTime() - start2 >= 12 end })
			timing:SetScript("OnUpdate", nil)
			CineOff(r)
			r:Log(("the mouse back on the %s %d time(s); fade out time %.2f"):format(name, back, ns.FadeOutTime()))
			for row, want in pairs(WANT) do
				if down[row] then
					r:Verdict(last[row] ~= nil and math.abs(last[row] - want) <= 0.5,
						("%s gone %.2f s after the mouse left (meant: %d), its fade begun at %.2f"):format(row, last[row] or 0, want,
							fades[row] or -1))
				end
			end
			r:Verdict(down[main] and (down[other] or down.bags), "enough rows were down to judge")
		end },
		-- A group turned Off: the mouse on its frame brings nothing up (audit
		-- 2026-12-17, a player's report: the Quest tracker group Off, the tracker
		-- still came up).
		{ key = "groupoff", title = "a group turned Off: the mouse on its frame brings nothing up",
			run = function(r)
			local main, name = "quests", "quest tracker"
			if not TrackerEntry() then main, name = "micro", "micro menu" end
			r:Set("mouseover", true)
			r:Set("mouseoverHold", 3)
			r:Set("hoverGroups", { { name = "Test Off", members = { main }, triggers = {}, off = true } })
			if not CineOn(r) then CineOff(r) return r:Skip("CineMode didn't come on") end
			r:Sleep(4)
			if RowAlpha(main) >= 0.05 then CineOff(r) return r:Skip("the " .. name .. " was up already: not judged") end
			local function On()
				for _, entry in ipairs(ns.managed) do
					if (entry.row or ns.HoverRowFor(entry)) == main and ns.IsEntryHovered(entry) then return true end
				end
				return false
			end
			r:WaitFor(main == "quests" and "Put the mouse on a quest in your quest tracker and leave it there."
				or "Put the mouse on a button of your micro menu and leave it there.", { check = On })
			local start, highest = GetTime(), 0
			r:WaitFor("Leave the mouse where it is.", { seconds = 6, handsOff = true, check = function()
				highest = math.max(highest, RowAlpha(main))
				return GetTime() - start >= 6
			end })
			r:Verdict(On(), "the mouse stayed on the " .. name)
			r:Verdict(highest < 0.05, ("the %s stays down under the mouse, its group Off (highest alpha %.2f)"):format(name, highest))
			r:Shot("the mouse on the " .. name .. ", its group Off")
			CineOff(r)
		end },
		-- The Hover Groups page's cards in the game (2026-12-17): a group open
		-- brings its frames up with the rest of the UI faded (ns.previewRows),
		-- and shutting it lets them go; the page left lets go too. The shot is
		-- the cards (a rounded box a group: arrow, icon, name, frames as chips,
		-- On/Off; the open one its settings and Delete): Test A open, Test Off
		-- shut with its Off line.
		{ key = "stagepage", title = "the Hover Groups page: an open group shows its frames", handsOff = true,
			run = function(r)
			r:Set("mouseover", true)
			r:Set("hoverGroups", { { name = "Test A", members = { "quests", "buffs" }, triggers = {} },
				{ name = "Test Off", members = { "minimap" }, triggers = {}, off = true } })
			ns.db.sectionsOpen = ns.db.sectionsOpen or {}
			r:Keep("open", { ["Mouseover groups/name:Test A"] = ns.db.sectionsOpen["Mouseover groups/name:Test A"] })
			ns.previewRows = nil
			ns.db.sectionsOpen["Mouseover groups/name:Test A"] = true
			ns.OpenOptions("Mouseover groups")
			r:Sleep(2)
			local rows = ns.previewRows
			-- (The mouse is wherever it was left: a card it's on holds its frames up
			-- too, by design, so the minimap is expected exactly when it's on Test
			-- Off's card. ns.hoverPagePointed: the card's number, nil for none.)
			local pointed = ns.hoverPagePointed
			local pointedGroup = pointed and ns.db.hoverGroups[pointed]
			local pointedName = pointedGroup and pointedGroup.name
			r:Log(("preview rows with Test A open: quests %s, buffs %s, minimap %s; the mouse is on card %s"):format(
				tostring(rows and rows.quests), tostring(rows and rows.buffs), tostring(rows and rows.minimap),
				tostring(pointedName)))
			r:Verdict(rows and rows.quests and rows.buffs and (rows.minimap and true or false) == (pointedName == "Test Off"),
				"an open group's frames are up (the rest faded), no other group's unless the mouse is on its card")
			r:Sleep(1)
			r:Shot("the Hover Groups page: Test A open, its frames up, the rest faded")
			ns.db.sectionsOpen["Mouseover groups/name:Test A"] = nil
			local window = _G.SettingsPanel
			if window and window:IsShown() and HideUIPanel then pcall(HideUIPanel, window) end
			r:Sleep(1)
			r:Verdict(ns.previewRows == nil, "the page left: the frames are let go")
		end },
	},
})
