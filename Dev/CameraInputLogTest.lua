-- /cine debug camerainputlog: the Why window's Log button and the camera input
-- lines (user, 2026-12-22: "its not working", after a player's scenes all ended
-- "(camera)" with the cause unseen). One run, one hold of the right mouse button:
--   1 loaded   the new code is the code running: ns.CameraInputWhy, its short
--              words, the Log's name in the game's language, the pad setup
--   2 button   the Why window's button reads Log (not Frame log), opens the Log
--              docked, whose title reads Log; every button's label logged
--   3 input    a camera script plays, YOU hold the right mouse button on the world
--              for a moment and let go: the Log has "Camera input started (...)"
--              and "Camera input stopped", and /cine log's line for the script
--              ends "(camera) - last input: ..." with what counted
-- Every state is logged either way (what IsMouseOnCamera said, each frame of the
-- hold, the Log's lines, the saved log's lines), so a FAIL says where it broke.
-- Into CinematicDB.cameraInputLogTestLog. Dev copy only.
local _, ns = ...

local function FindButton(frame, words)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.GetText and child:IsVisible() and child:GetText() == words then return child end
		local found = FindButton(child, words)
		if found then return found end
	end
end
local function ButtonLabels(frame, out)
	for _, child in ipairs({ frame:GetChildren() }) do
		local text = child.GetText and child:IsVisible() and child:GetText()
		if type(text) == "string" and text ~= "" and #out < 40 then out[#out + 1] = text end
		ButtonLabels(child, out)
	end
	return out
end
local function Said()
	local out = {}
	local lines = ns.ChangeLog()
	for i = 1, #(lines or {}) do out[#out + 1] = tostring(lines[i].text) end
	return table.concat(out, " | ")
end

ns.TestKit.Define({
	name = "camerainputlog",
	key = "cameraInputLogTest",
	title = "Camera input in the Log",
	about = "the Why window's Log button, and the Log's camera input lines with their cause: you hold the right mouse button once",
	needs = "Standing in the open world, not in a fight; hold the right mouse button on the world once",
	files = { "UI/WhyChanges.lua", "UI/WhyPanel.lua", "Camera/Camera.lua", "Camera/CameraScripts.lua" },
	context = function()
		return ("GamePadEnable %s, gamepad UI %s"):format(tostring(GetCVar("GamePadEnable")), tostring(ns.IsGamePadOn and ns.IsGamePadOn()))
	end,
	steps = {
		{ key = "loaded", proven = "camerainputlog run q02e6: passed in game", title = "the new code is what runs", handsOff = true, run = function(r)
			r:Verdict(type(ns.CameraInputWhy) == "function", "ns.CameraInputWhy exists (the new Camera.lua is loaded)")
			r:Verdict(type(ns.IsMouseOnCamera) == "function", "ns.IsMouseOnCamera exists (Cameras loaded)")
			if ns.CameraInputWhy then
				r:Log("short words now: " .. tostring(ns.CameraInputWhy(true)))
				r:Log("long words now: " .. tostring(ns.CameraInputWhy()))
			end
			r:Log("IsMouseOnCamera now: " .. tostring(ns.IsMouseOnCamera and ns.IsMouseOnCamera()))
			r:Log(("L[Log]=%s, L[Frame log]=%s"):format(tostring(ns.L["Log"]), tostring(ns.L["Frame log"])))
			r:Verdict(ns.L["Log"] == "Log" or GetLocale() ~= "enUS", "the Log's name reads Log in English")
			r:Log("version " .. tostring(ns.Version and ns.Version()))
		end },
		{ key = "button", proven = "camerainputlog run q02e6: passed in game", title = "the Why window's Log button", handsOff = true, run = function(r)
			ns.ShowWhyWindow()
			r:Sleep(0.8)
			local window = _G.CinematicWhyWindow
			if not window then return r:Fail("the Why window did not open") end
			r:Log("window buttons: " .. table.concat(ButtonLabels(window, {}), " / "))
			local button = FindButton(window, ns.L["Log"])
			r:Verdict(button ~= nil, "the window has a button reading " .. tostring(ns.L["Log"]))
			r:Verdict(FindButton(window, "Frame log") == nil, "and none still reading Frame log")
			if not button then return end
			button:Click()
			r:Sleep(0.8)
			local _, _, _, panel, w = ns.ChangeLog()
			r:Verdict(w and w.all and panel and panel:IsShown(), "the Log is up on every row's frame")
			local title = panel and panel.title and panel.title:GetText()
			r:Verdict(title == ns.L["Log"], "its title reads " .. tostring(title))
			r:Shot("the Why window and the Log", { behind = { window, panel } })
		end },
		{ key = "input", proven = "camerainputlog run q02e6: passed in game", title = "camera input lines (hold the right mouse button once)", run = function(r)
			local _, _, _, panel, w = ns.ChangeLog()
			if not (w and w.all and panel and panel:IsShown()) then return r:Skip("the Log is not up (step 2 failed)") end
			if InCombatLockdown() then return r:Skip("in a fight") end
			if panel.pause and w.paused then return r:Skip("the Log is paused") end
			-- (Run qc068: you were walking as it played and its Walk rule ended it, "(walk)", before the hold:
			-- stand still first, and Walk ignored, so only your camera input can end it.)
			r:WaitFor("Stand still for a moment", { handsOff = true, check = function()
				return not ns.playerMoving end })
			-- A script to be ended by your input: a long zoom, its rule for the camera the default (stop).
			local zoom = ns.NewCameraScriptStep("zoom")
			zoom.to, zoom.secs = 14, 300 -- (run qdc33: 30 s ran out ("done") while you took 32 s to hold the button)
			local name = "Input test"
			local played = ns.PlayCameraScript({ id = "inputLogTest", name = name, steps = { zoom }, ending = {}, rules = { walk = "ignore" } })
			r:Log("script played: " .. tostring(played))
			r:Sleep(1)
			local before = Said()
			local shortAt, longAt, onAt
			r:WaitFor("Hold the RIGHT mouse button on the world for a second, then let go", {
				check = function()
					if not IsMouseButtonDown("RightButton") then return false end
					onAt = onAt or GetTime()
					shortAt, longAt = ns.CameraInputWhy and ns.CameraInputWhy(true), ns.CameraInputWhy and ns.CameraInputWhy()
					return GetTime() - onAt > 0.6
				end })
			r:Log("held: short = " .. tostring(shortAt) .. " | long = " .. tostring(longAt))
			r:Log("IsMouseOnCamera while held: " .. tostring(ns.IsMouseOnCamera and ns.IsMouseOnCamera()))
			r:WaitFor("Let go of the button", { check = function() return not IsMouseButtonDown("RightButton") end })
			r:Sleep(1.2)
			local after = Said()
			r:Log("Log lines before: " .. before)
			r:Log("Log lines after: " .. after)
			r:Verdict(after:find("Camera input started (", 1, true) ~= nil, "the Log has Camera input started (...)")
			r:Verdict(after:find("Camera input stopped", 1, true) ~= nil, "the Log has Camera input stopped")
			local ended
			for _, line in ipairs(ns.db.log or {}) do
				local text = tostring(line)
				if text:find("camera script " .. name .. " ended", 1, true) then ended = text end
			end
			r:Log("the script's line in /cine log: " .. tostring(ended))
			r:Verdict(ended ~= nil, "the script ended")
			r:Verdict(ended and ended:find("ended (camera) - last input: ", 1, true) ~= nil,
				"its line names what counted as input")
			r:Shot("the Log after the hold", { behind = { panel } })
			if ns.StopCameraScript then pcall(ns.StopCameraScript) end
		end },
		{ key = "walk", title = "walking and jumping lines (walk a few steps and jump once)", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			ns.ShowChanges(nil, true, true) -- (the Why window's Log button's call: the Log up on every frame)
			r:Sleep(0.8)
			local _, _, _, panel, w = ns.ChangeLog()
			if not (w and w.all and panel and panel:IsShown()) then return r:Fail("the Log did not open") end
			if w.paused then return r:Skip("the Log is paused") end
			r:WaitFor("Stand still for a moment", { handsOff = true, check = function() return not ns.playerMoving end })
			r:Sleep(1)
			local before = Said()
			local moved, jumped = false, false
			r:WaitFor("Walk a few steps, jump once, then stand still", { check = function()
				if ns.playerMoving then moved = true end
				if IsFalling and IsFalling() then jumped = true end
				return moved and jumped and not ns.playerMoving and not (IsFalling and IsFalling())
			end })
			r:Sleep(1.2)
			local after = Said()
			r:Log("Log lines before: " .. before)
			r:Log("Log lines after: " .. after)
			r:Verdict(after:find("You started moving", 1, true) ~= nil, "the Log has You started moving")
			r:Verdict(after:find("You stopped moving", 1, true) ~= nil, "the Log has You stopped moving")
			r:Verdict(after:find("You left the ground", 1, true) ~= nil, "the Log has You left the ground")
			r:Verdict(after:find("You landed", 1, true) ~= nil, "the Log has You landed")
			r:Shot("the Log after walking and a jump", { behind = { panel } })
		end },
	},
})
