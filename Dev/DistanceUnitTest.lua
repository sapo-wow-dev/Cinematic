-- /cine debug distanceunit: Settings > More > Distance unit (Locales/meters.lua) in game. English only.
--   1 pick    the row is under Language, on screen, nothing on the page colliding; a click on Meters saves it and asks to
--             reload (the popup is closed again); then the box's Reload
--   2 meters  after it: the AFK camera's Movement sliders, Range Vision's spells (turned on for it) and the row itself say meters, and no line on
--             screen says yards; a shot of each. Yards is put back at the end (it shows from the next /reload).
-- Into CinematicDB.distanceUnitTestLog. Dev copy only.
local _, ns = ...

-- Every line of text on screen under a frame.
local function Lines(root, out)
	out = out or {}
	for _, region in ipairs({ root:GetRegions() }) do
		if region:GetObjectType() == "FontString" and region:IsVisible() then
			local text = region:GetText()
			if type(text) == "string" and text ~= "" then out[#out + 1] = text end
		end
	end
	for _, child in ipairs({ root:GetChildren() }) do
		if not child:IsForbidden() and child:IsVisible() then Lines(child, out) end
	end
	return out
end
local function Count(r, where)
	local yards, meters = 0, 0
	for _, text in ipairs(Lines(_G.SettingsPanel)) do
		local low = text:lower()
		if low:find("%f[%a]yards?%f[%A]") or low:find("%d yd%f[%A]") then
			-- (The row's own choice says Yards.)
			if text ~= "Yards" then yards = yards + 1 r:Log(where .. " still says: " .. text:sub(1, 80)) end
		elseif low:find("%d m%f[%A]") or low:find("%f[%a]meters?%f[%A]") then
			meters = meters + 1
			if meters <= 6 then r:Log(where .. " says: " .. text:sub(1, 80)) end
		end
	end
	r:Log(("%s: %d lines in meters, %d in yards"):format(where, meters, yards))
	return yards, meters
end
local function Row(root)
	for _, child in ipairs({ root:GetChildren() }) do
		if not child:IsForbidden() then
			if child.label == "Distance unit" and child.picks then return child end
			local found = Row(child)
			if found then return found end
		end
	end
end
-- (By a setting in the same More, two lines under it.)
local function OpenRow(r)
	ns.OpenSettingByKey("menuBacking")
	r:Sleep(2)
	return _G.SettingsPanel and Row(_G.SettingsPanel)
end

ns.TestKit.Define({
	name = "distanceunit",
	key = "distanceUnitTest",
	title = "Distances in meters",
	about = "Settings > More > Distance unit: the row, its popup, and pages in meters after a reload",
	settings = { "distanceUnit", "handleRangeHint" },
	files = { "Locales/Locales.lua", "Locales/meters.lua", "UI/SettingsPage.lua" },
	gamepad = false,
	context = function() return ("locale %s, unit in use %s"):format(tostring(ns.locale), tostring(ns.distanceUnit)) end,
	steps = {
		{ key = "pick", title = "pick Meters", run = function(r)
			if not ns.distanceUnit then return r:Fail("no distance unit: Cinematic isn't in English (" .. tostring(ns.locale) .. ")") end
			if ns.distanceUnit == "meters" then return r:Pass("in meters already") end
			r:Set("distanceUnit", nil)
			local row = OpenRow(r)
			if not r:Verdict(row ~= nil and row:IsVisible(), "the row is on screen") then return end
			local lines, n = ns.TestSteps.Collisions(row:GetParent())
			for i = 1, math.min(#lines, 6) do r:Log("  page: " .. lines[i]) end
			r:Verdict(n > 0 and #lines == 0, ("the page: %d things looked at, %d collide"):format(n, #lines))
			r:Shot("the row, in yards", { behind = _G.SettingsPanel })
			row.picks.buttons[2]:Click()
			r:Sleep(0.5)
			r:Verdict(CinematicDB.distanceUnit == "meters", "Meters is saved")
			r:Verdict(StaticPopup_Visible("CINEMATIC_DISTANCE_RELOAD") ~= nil, "it asks to reload")
			r:Shot("the popup", { behind = _G.SettingsPanel })
			StaticPopup_Hide("CINEMATIC_DISTANCE_RELOAD")
			r:WaitFor("Reload, to put Cinematic in meters (put back at the end)",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "meters", title = "pages in meters", handsOff = true, seconds = 15, run = function(r)
			if ns.distanceUnit ~= "meters" then return r:Fail("not in meters after the reload: " .. tostring(ns.distanceUnit)) end
			ns.OpenOptions("Camera/Cameras")
			r:Sleep(1.5)
			local A = ns.autoCams
			if not (A and A.Moves.afk) then return r:Fail("no AFK camera page") end
			A.Show("camera", "afk")
			A.P.Open(A.Moves.afk, true) -- (its distance slider is under Movement)
			r:Sleep(1)
			local yards, meters = Count(r, "Auto Cams")
			r:Verdict(yards == 0 and meters > 0, "Auto Cams is in meters")
			r:Shot("Auto Cams", { behind = _G.SettingsPanel })
			r:Set("handleRangeHint", true) -- (off, its page is empty)
			ns.OpenOptions("Range Vision")
			r:Sleep(1.5)
			if not ns.rangePage then return r:Fail("no Range Vision page") end
			ns.rangePage.Go("You", nil, "Spell") -- (its Range slider and its spells, each with how far it reaches)
			r:Sleep(1)
			yards, meters = Count(r, "Range Vision")
			r:Verdict(yards == 0 and meters > 0, "Range Vision is in meters")
			r:Shot("Range Vision", { behind = _G.SettingsPanel })
			local row = OpenRow(r)
			yards = Count(r, "Settings")
			r:Verdict(row ~= nil and yards == 0, "the row, and Settings says no yards")
			r:Shot("the row, in meters", { behind = _G.SettingsPanel })
		end },
	},
})
