-- /cine debug exitrow: Settings > Turns off in: its switches in two columns,
-- and your own rule beside them (the row cine:exit, counting while exitByRow
-- is on). Nothing to do: it runs and says DONE. Steps:
--   1 live    the row on with its Always ticked: CineMode goes off for it
--             (cineOffCode "row", the Why window's words); Always unticked:
--             CineMode back by itself (PASS/FAIL)
--   2 layout  the settings open on Turns off in: the second column beside
--             the first, Moving's waits under the switches, the rule last;
--             "+ Your own rule" with none, its words and an x with one, the
--             switches live either way; a screenshot each way
-- Settings put back after. Offline: Tools/offline/exitrow.lua.
-- Into CinematicDB.exitRowTestLog. Dev copy only.
local _, ns = ...

local function Find(root, key)
	local function Walk(frame, depth)
		if depth > 30 then return nil end
		if frame.settingKey == key then return frame end
		for _, child in ipairs({ frame:GetChildren() }) do
			local hit = Walk(child, depth + 1)
			if hit then return hit end
		end
	end
	return Walk(root, 0)
end
local function FindRow(root)
	local function Walk(frame, depth)
		if depth > 30 then return nil end
		if frame.RowId and frame.RowId() == ns.EXIT_ROW then return frame end
		for _, child in ipairs({ frame:GetChildren() }) do
			local hit = Walk(child, depth + 1)
			if hit then return hit end
		end
	end
	return Walk(root, 0)
end

-- Waits up to seconds for check() (polled), giving its last answer.
local function Within(r, seconds, check)
	local untilAt = GetTime() + seconds
	local answer = check()
	while not answer and GetTime() < untilAt do
		r:Sleep(0.25)
		answer = check()
	end
	return answer
end

ns.TestKit.Define({
	name = "exitrow",
	key = "exitRowTest",
	title = "Turns off in: switches and your rule",
	about = "Settings' Turns off in and your own rule, nothing to do",
	cineMode = true,
	gamepad = false, -- (the mouse's settings window)
	settings = { "exitByRow", "cineExitAlways", "fadeUI", "enabled", "offWhileMoving", "frameRules" },
	context = function()
		return ("exitByRow %s, stayInCombat %s, offWhileMoving %s, in CineMode %s"):format(
			tostring(ns.db.exitByRow), tostring(ns.db.stayInCombat), tostring(ns.db.offWhileMoving),
			tostring(ns.lastCinematic))
	end,
	steps = {
		{ key = "live", title = "the row takes CineMode off and lets it back", run = function(r)
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Set("enabled", true)
			r:Set("fadeUI", true)
			r:Set("cineExitAlways", true)
			r:Set("exitByRow", true)
			local off = Within(r, 6, function() return ns.cineOffCode == "row" and not ns.lastCinematic end)
			r:Verdict(off, ("row Always: CineMode off for the row (code %s, why %s, in CineMode %s)"):format(
				tostring(ns.cineOffCode), tostring(ns.cineOffWhy), tostring(ns.lastCinematic)))
			r:Probe("Why window's words", ns.CineOffReason)
			r:Set("cineExitAlways", false)
			local back = Within(r, 10, function() return ns.lastCinematic end)
			r:Verdict(back, ("row nothing ticked: CineMode back by itself (code %s, why %s)"):format(
				tostring(ns.cineOffCode), tostring(ns.cineOffWhy)))
		end },
		{ key = "layout", title = "Settings > Turns off in", run = function(r)
			r:Set("exitByRow", false)
			r:Set("cineExitAlways", false)
			r:Set("offWhileMoving", true)
			ns.OpenSettingByKey("offInRaids")
			r:Sleep(1.5)
			local tab = ns.settingsTab and ns.settingsTab.views.home
			if not (tab and tab:IsVisible()) then return r:Fail("Settings' first view isn't on screen") end
			local box = {}
			for _, key in ipairs({ "stayInCombat", "offInParty", "offInBGs", "offWhileMoving", "movingBackAfter" }) do
				box[key] = Find(tab, key)
				if not (box[key] and box[key]:IsVisible()) then return r:Fail("not on screen: " .. key) end
			end
			local row = FindRow(tab)
			if not (row and row:IsVisible()) then return r:Fail("your own rule's row isn't on screen") end
			local function X(f) return math.floor((f:GetLeft() or 0) + 0.5) end
			local function Y(f) return math.floor((f:GetTop() or 0) + 0.5) end
			r:Verdict(X(box.offInParty) > X(box.stayInCombat) + 150 and math.abs(Y(box.offInParty) - Y(box.stayInCombat)) < 3,
				"second column beside the first, level with it")
			r:Verdict(Y(box.movingBackAfter) < Y(box.offInBGs) and Y(row) < Y(box.movingBackAfter),
				"Moving's waits under the switches, the rule last")
			r:Verdict(row.add:IsVisible() and not row.rule:IsShown(), "no rule: + Your own rule")
			local lines, n = ns.TestSteps.Collisions(tab.P.cards[1].frame)
			for i = 1, math.min(#lines, 6) do r:Log("  card: " .. lines[i]) end
			r:Verdict(n > 0 and #lines == 0, ("the card: %d things looked at, %d collide"):format(n, #lines))
			r:Shot("Turns off in, no rule", { behind = tab })
			r:Sleep(1)
			r:Set("cineExitAlways", true)
			r:Set("exitByRow", true)
			ns.lowHealthKit.Refresh()
			tab.P.Layout()
			r:Sleep(0.3)
			r:Verdict(row.rule:IsVisible() and not row.add:IsShown() and row.clear:IsVisible(), "a rule: its words and an x")
			r:Verdict(box.stayInCombat:IsEnabled() and box.offInParty:IsEnabled(), "the switches live beside it")
			r:Shot("Turns off in, with a rule", { behind = tab })
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
