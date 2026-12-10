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

ns.TestKit.Define({
	name = "bookgroup",
	key = "bookGroupTest",
	title = "Spellbook: the bars' whole group",
	about = "Show while the spellbook is open brings up the action bars' whole Mouseover group",
	needs = "Out of a fight, CineMode off to start (the test turns it on)",
	gamepad = false,
	settings = { "barsWithSpellbook", "mouseover" },
	files = { "Frames.lua", "UI/Why.lua" },
	context = function() return "Edit Mode layout " .. Layout() end,
	putBack = function()
		if _G.MacroFrame and _G.MacroFrame:IsShown() then HideUIPanel(_G.MacroFrame) end
		return "the macros window shut"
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
	},
})
