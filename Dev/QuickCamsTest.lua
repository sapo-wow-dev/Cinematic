-- /cine debug quickcams: Quick Cams (Camera/QuickCams.lua) in game. Stand still
-- out of a fight. One thing for you: drag an icon to your bar. Steps:
--   1 moves  each cam tapped and left: it ends by itself, the zoom comes back
--            (a shot mid-move); Portrait and Reveal never too close
--   2 over   Spin and Turnaround do nothing over Zoom out; a scroll ends it
--   3 wheel  the wheel up (a shot), closed again
--   4 layout the wheel's icons and names on the game's spots
--   5 spots  a removed move leaves its place empty on the wheel
--   6 page   Camera > Quick Cams with each cam picked (shots)
--   7 drag   the page's icon dragged to your bar (the macro it made is deleted)
--   8 hold   F9 held on Look back: down and up both reach the button
-- Into CinematicDB.quickCamsTestLog. Dev copy only.
-- luacheck: globals CameraZoomIn CameraZoomOut
-- /cine debug quickcamspad (controller UI on): the action bar macros. Made,
-- put on your bar by you, pressed; the wheel aimed with the right stick.
-- Into CinematicDB.quickCamsPadTestLog.
local _, ns = ...
-- luacheck: globals GetMacroIndexByName DeleteMacro PickupAction

local function Zoom() return GetCameraZoom and GetCameraZoom() or 0 end

local function Ended(r, seconds)
	local untilAt = GetTime() + seconds
	while ns.QuickCamPlaying() and GetTime() < untilAt do r:Sleep(0.25) end
	return not ns.QuickCamPlaying()
end

-- One move, tapped and left alone: seen mid-way, it ends by itself. least:
-- the closest the camera may come (nil: no check).
local function Run(r, id, mid, least)
	local before, from = Zoom(), GetTime()
	local function On() return ns.QuickCamPlaying() == id end
	ns.QuickCam(id, true, true)
	local played = On() and true or false
	local low, high, shot = before, before, false
	while On() and GetTime() - from < 40 do
		r:Sleep(0.2)
		low, high = math.min(low, Zoom()), math.max(high, Zoom())
		if not shot and GetTime() - from >= mid then
			shot = true
			r:Shot(id .. " mid-move")
		end
	end
	local ended, took = not On(), GetTime() - from
	r:Sleep(1)
	r:Verdict(played and ended and math.abs(Zoom() - before) < 0.05,
		("%s: played %s, ended by itself %s after %.1f sec, zoom %.2f before and %.2f after (%.1f to %.1f)"):format(
			id, tostring(played), tostring(ended), took, before, Zoom(), low, high))
	-- (Quick: none is to run on.)
	-- (The two that go all the way round, or there and back slowly, get longer.)
	local most = id == "hero" and 22 or id == "flyby" and 14 or 10
	r:Verdict(ended and took <= most, ("%s: quick, over in %.1f sec (%d at most)"):format(id, took, most))
	if least then
		r:Verdict(low >= least - 0.05, ("%s: never closer than %.1f (got %.2f)"):format(id, least, low))
	end
	return took
end

local function ZoomTo(r, yards)
	local by = Zoom() - yards
	if by > 0 then CameraZoomIn(by) elseif by < 0 then CameraZoomOut(-by) end
	r:Sleep(1.5)
end

-- One zoom there (to `to` yards, over secs) and, `hold` sec on, back. cut: at
-- that many sec, "end" sends it back, "stop" leaves it. Read every frame.
-- (A zoom asked once was tried instead: it cut there in one frame, run qaa1a.)
local function Trip(r, to, secs, hold, cut, how)
	local function Step(kind, fields)
		local step = ns.NewCameraScriptStep(kind)
		for key, value in pairs(fields) do step[key] = value end
		return step
	end
	local t = { from = Zoom() }
	t.low, t.high = t.from, t.from
	local reader = ns.quickCamsTestReader or CreateFrame("Frame")
	ns.quickCamsTestReader = reader
	reader:SetScript("OnUpdate", function()
		t.low, t.high = math.min(t.low, Zoom()), math.max(t.high, Zoom())
	end)
	ns.PlayCameraScript({ id = "quicktest_zoom", name = "Zoom trip", quick = true,
		steps = { Step("zoom", { of = "yards", to = to, secs = secs, past = "yes" }),
			Step("wait", { what = "time", secs = hold }) },
		ending = { Step("putback", { secs = secs, zoom = "yes" }) },
		rules = { camera = "stop", fight = "stop", walk = "ignore", zoom = "ignore", ends = "stop" } })
	if cut then
		r:Sleep(cut)
		if how == "end" then ns.EndCameraScript() else ns.StopCameraScript() end
	else
		r:Sleep(secs + hold - 0.3)
		t.held = Zoom()
		r:Shot(("zoom to %d, held"):format(to))
	end
	local untilAt = GetTime() + 30
	while ns.PlayingCameraScript() and GetTime() < untilAt do r:Sleep(0.25) end
	r:Sleep(4) -- (whatever was asked has run by now: this is where it is)
	reader:SetScript("OnUpdate", nil)
	t.after = Zoom()
	r:Log(("zoom %.1f to %d%s: held %s, lowest %.2f, highest %.2f, after %.2f"):format(t.from, to, cut and (", " .. how .. " at " .. cut) or "", t.held and ("%.2f"):format(t.held) or "-", t.low, t.high,
		t.after))
	return t
end

ns.TestKit.Define({
	name = "quickcams",
	key = "quickCamsTest",
	title = "Quick Cams",
	about = "every quick camera move, the wheel, the page, and one held key",
	needs = "Stand still out of a fight, camera zoomed about halfway, a free bar spot and a free macro slot",
	gamepad = false,
	files = { "Camera/QuickCams.lua", "Camera/CameraScripts.lua" },
	settings = { "cameraModes", "quickCams", "quickBackKey", "quickSlot_spin", "quickSlot_back", "quickSlot_out",
		"quickSlot_flyby", "quickSlot_hero", "quickSlot_reveal", "quickSlot_side", "quickSlot_portrait",
		"quickEmote_portrait", "quickEmote_side", "quickHud", "quickHudOpacity", "quickHudSize", "quickHudSpot" },
	cvars = { "cameraDistanceMaxZoomFactor", "cameraSmoothStyle", "cameraYawMoveSpeed" },
	putBack = function(extra)
		if extra and extra.zoomSpeed then SetCVar("cameraZoomSpeed", extra.zoomSpeed) end
		if ns.quickCamsTestKeys then ClearOverrideBindings(ns.quickCamsTestKeys) end
		if ns.StopCameraScript then ns.StopCameraScript() end
		-- (Only a macro this run made: the drag step's.)
		if extra and extra.dragMade and not InCombatLockdown() and (GetMacroIndexByName(extra.dragMade) or 0) > 0 then
			DeleteMacro(extra.dragMade)
		end
	end,
	steps = {
		{ key = "moves", title = "each cam ends by itself", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded (Modules)") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			r:Set("quickBackKey", "both")
			r:Sleep(0.5)
			Run(r, "spin", 1.5)
			Run(r, "back", 1.5)
			Run(r, "side", 2)
			Run(r, "flyby", 4)
			Run(r, "out", 2.5)
			-- (Run qab24: an old saved value under a reused key made the circle 5 sec.)
			local took = Run(r, "hero", 5)
			r:Verdict(took >= 12, ("hero: its circle isn't cut short, %.1f sec (12 at least)"):format(took))
			Run(r, "portrait", 3, math.min(Zoom(), 5))
			Run(r, "reveal", 8, math.min(Zoom(), 8))
			-- (From close by: it pulls out, never further in.)
			local was = Zoom()
			ZoomTo(r, 4)
			Run(r, "reveal", 3, Zoom())
			ZoomTo(r, was)
		end },
		{ key = "zoom", title = "zooms there and back", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			r:Set("cameraModes", true)
			local was = Zoom()
			local function Good(name, t, to)
				r:Verdict(math.abs(t.held - to) < 0.5 and t.low >= math.min(t.from, to) - 0.3
					and t.high <= math.max(t.from, to) + 0.3 and math.abs(t.after - t.from) < 0.3,
					("%s: held %.2f (asked %d), %.2f to %.2f, back at %.2f from %.2f"):format(name, t.held, to, t.low, t.high,
						t.after, t.from))
			end
			ZoomTo(r, 8)
			Good("far", Trip(r, 38, 1.5, 3), 38)
			ZoomTo(r, 4)
			Good("small", Trip(r, 6, 2, 6), 6)
			ZoomTo(r, 8)
			local t = Trip(r, 38, 1.5, 3, 0.6, "end")
			r:Verdict(math.abs(t.after - t.from) < 0.3 and t.low >= t.from - 0.3,
				("sent back mid-zoom: lowest %.2f, back at %.2f from %.2f"):format(t.low, t.after, t.from))
			ZoomTo(r, 8)
			t = Trip(r, 38, 1.5, 3, 0.6, "stop")
			r:Verdict(t.high <= 38.3 and t.low >= t.from - 0.3,
				("stopped mid-zoom: %.2f to %.2f, left at %.2f"):format(t.low, t.high, t.after))
			ZoomTo(r, was)
		end },
		-- (Run q9012's zooms broke with the character running; q0d6a stood still.)
		{ key = "run", title = "the zooms while you run", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local function Moving() return (GetUnitSpeed("player") or 0) > 0 end
			r:WaitFor("Face flat open ground and turn auto-run on (about 40 sec of running)",
				{ check = Moving, seconds = 60 })
			if not Moving() then r:Skip("not running") return end
			local was = Zoom()
			ZoomTo(r, 8)
			local t = Trip(r, 38, 1.5, 1.5)
			r:Verdict(math.abs(t.held - 38) < 0.5 and t.low >= t.from - 0.3 and math.abs(t.after - t.from) < 0.3,
				("running, far: held %.2f (asked 38), lowest %.2f, back at %.2f from %.2f, still running %s"):format(
					t.held, t.low, t.after, t.from, tostring(Moving())))
			Run(r, "out", 2.5)
			Run(r, "reveal", 3, math.min(Zoom(), 8))
			Run(r, "hero", 3)
			r:Verdict(Moving(), "still running at the end: every zoom above was made on the move")
			ZoomTo(r, was)
			r:WaitFor("Turn auto-run off", { check = function() return not Moving() end, seconds = 20 })
		end },
		{ key = "flyby", title = "Turnaround, and its drift", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			r:Sleep(1)
			local yaw = tonumber(GetCVar("cameraYawMoveSpeed"))
			r:Shot("before Turnaround")
			ns.QuickCam("flyby", true, true)
			r:Sleep(1)
			r:Verdict(ns.QuickCamPlaying() == "flyby" and tonumber(GetCVar("cameraYawMoveSpeed")) ~= yaw,
				("turning 1 sec after the press: playing %s, turn speed %s"):format(tostring(ns.QuickCamPlaying()),
					GetCVar("cameraYawMoveSpeed")))
			r:Sleep(3.5) -- (round after 3.5 sec: in its hold, which drifts)
			local speed = tonumber(GetCVar("cameraYawMoveSpeed"))
			r:Verdict(ns.QuickCamPlaying() == "flyby" and speed ~= yaw,
				("drifting in its hold: turn speed %s (yours %s)"):format(tostring(speed), tostring(yaw)))
			r:Shot("Turnaround drifting")
			local stopped = ns.StopQuickCam()
			local ended = Ended(r, 10)
			r:Sleep(1)
			r:Verdict(stopped and ended and tonumber(GetCVar("cameraYawMoveSpeed")) == yaw,
				("Stop ends it: turn speed back at %s"):format(GetCVar("cameraYawMoveSpeed")))
		end },
		{ key = "stop", title = "the wheel's Stop", run = function(r)
			if not ns.StopQuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local function Up(name, red)
				ns.QuickWheel(true)
				ns.QuickWheel(false) -- (a tap: it stays up)
				r:Sleep(0.3)
				local frame = _G.CinematicQuickWheelFrame
				local stop = frame and frame.stop
				local shows = stop and stop:IsShown() and true or false
				r:Verdict(shows and stop.live == red, ("%s: Stop button shown %s, red %s"):format(name, tostring(shows),
					tostring(stop and stop.live)))
				r:Shot(name, { behind = frame and (frame:GetChildren()) })
				ns.QuickWheel(true) -- (its key again closes it)
			end
			Up("wheel with nothing running", false)
			local before = Zoom()
			ns.QuickCam("out", true)
			r:Sleep(2)
			Up("wheel during Zoom out", true)
			local stopped = ns.StopQuickCam()
			local gone, at = not ns.QuickCamPlaying(), Zoom()
			r:Sleep(1.5)
			r:Verdict(stopped and gone and math.abs(Zoom() - at) < 0.3,
				("Stop stops at once: over %s, zoom %.2f then %.2f 1.5 sec on"):format(tostring(gone), at, Zoom()))
			ZoomTo(r, before)
			-- (The held key let go on the lit Stop, the cursor not moved.)
			ns.QuickCam("spin", true, true)
			r:Sleep(1)
			ns.QuickWheel(true)
			r:Sleep(0.6)
			local stop = _G.CinematicQuickWheelFrame.stop
			local onStop = stop:IsShown() and stop:IsMouseOver()
			ns.QuickWheel(false)
			if onStop then
				r:Verdict(not ns.QuickCamPlaying(), "the wheel key held and let go on Stop stops Spin")
			else
				r:Log("held key: cursor not on Stop (near a screen edge), not judged")
				ns.StopCameraScript()
			end
			ns.OpenOptions("Quick Cams")
			r:Sleep(0.5)
			ns.quickCamsUI.select("stop")
			r:Sleep(0.4)
			local over = r:Overlaps(ns.quickCamsUI.hub, SettingsPanel)
			r:Verdict(#over == 0, "nothing under the page's Stop button " .. table.concat(over, ", "))
			r:Shot("page with Wheel and Stop picked", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "over", title = "one cam at a time, your scroll wins", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local before = Zoom()
			ns.QuickCam("out", true, true)
			r:Sleep(2.5)
			ns.QuickCam("spin", true, true)
			ns.QuickCam("flyby", true, true)
			r:Verdict(ns.QuickCamPlaying() == "out",
				("Spin and Turnaround over Zoom out: playing %s"):format(tostring(ns.QuickCamPlaying())))
			CameraZoomIn(5) -- (as your scroll)
			r:Sleep(1)
			r:Verdict(not ns.QuickCamPlaying(), ("a scroll ends it, camera left at %.1f"):format(Zoom()))
			ZoomTo(r, before)
		end },
		{ key = "wheel", title = "the wheel", proven = "quickcams qd440: a tap leaves it up, its key closes it, the art draws",
			run = function(r)
			if not ns.QuickWheel then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.QuickWheel(true)
			r:Sleep(0.1)
			ns.QuickWheel(false) -- (a tap: it stays up)
			local frame = _G.CinematicQuickWheelFrame
			r:Verdict(frame ~= nil and frame:IsShown(), "a tap leaves the wheel up")
			-- (Run q490a: it was up after its key, cause unknown. Whatever hides
			-- it is logged with its path. The backing goes behind the wheel's
			-- face: the frame itself is the whole screen, and the shot was black.)
			local live = true
			if frame then
				frame:HookScript("OnHide", function()
					if live then r:Log("wheel hidden by: " .. (debugstack and debugstack(2, 6, 0) or "?"):gsub("\n", " | ")) end
				end)
			end
			r:Shot("the wheel", { behind = frame and (frame:GetChildren()) })
			r:Verdict(frame ~= nil and frame:IsShown(), "still up after the shot")
			ns.QuickWheel(true)
			live = false
			r:Verdict(frame ~= nil and not frame:IsShown(), "its key again closes it")
		end },
		{ key = "onscreen", title = "the wheel on your screen", run = function(r)
			if not ns.QuickHudApply then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			r:Set("quickHud", false)
			ns.QuickHudApply()
			local hud = ns.quickHud
			r:Verdict(not (hud.frame and hud.frame:IsShown()), "off: nothing on screen")
			r:Set("quickHudOpacity", 45)
			r:Set("quickHudSize", 40)
			r:Set("quickHudSpot", false)
			r:Set("quickHud", true)
			ns.QuickHudApply()
			r:Sleep(1.5) -- (it eases to its opacity)
			local f = hud.frame
			r:Verdict(f ~= nil and f:IsShown(), "on: it shows")
			r:Verdict(f ~= nil and math.abs(f:GetScale() - 0.4) < 0.01, ("size 40%%: scale %.2f"):format(f and f:GetScale() or 0))
			local placed = 0
			for i = 1, 8 do if hud.shown[i] then placed = placed + 1 end end
			r:Verdict(placed == 8, "all eight cams on it: " .. placed)
			if hud.over then
				r:Log("the mouse is on it: opacity not read")
			else
				r:Verdict(math.abs(f:GetAlpha() - 0.45) < 0.02, ("rests at 45%%: %.2f"):format(f:GetAlpha()))
			end
			r:Shot("the wheel on screen, resting")
			-- (The click, by the slice its pointer reading names: the mouse isn't ours.)
			hud.hot = 1
			f:GetScript("OnMouseUp")(f, "LeftButton")
			r:Sleep(0.5)
			r:Verdict(ns.QuickCamPlaying() == hud.shown[1].id, "a click on a slice plays its cam: " .. tostring(ns.QuickCamPlaying()))
			r:Sleep(0.6)
			r:Verdict(hud.running == true, "running: the hub is the live Stop")
			-- (The mouse isn't ours: if it's on the wheel, the opacity isn't read.)
			if hud.over then
				r:Log("the mouse is on it: opacity not read while running")
			else
				r:Verdict(math.abs(f:GetAlpha() - 0.45) < 0.02, ("running, mouse off: still 45%%: %.2f"):format(f:GetAlpha()))
			end
			r:Shot("a cam running on the screen wheel")
			ns.StopCameraScript()
			ns.QuickHudPlace()
			r:Sleep(0.3)
			r:Verdict(hud.placing == true and hud.handle:IsShown() and hud.bar:IsShown(), "Move: the dot and Done are up")
			r:Shot("placing")
			ns.QuickHudEndPlace()
			r:Verdict(not hud.placing and not hud.handle:IsShown(), "Done: they go")
			r:Verdict(type(ns.db.quickHudSpot) == "table", "where it is, kept")
			r:Set("quickHud", false)
			ns.QuickHudApply()
			r:Verdict(not f:IsShown(), "off again: it hides")
			-- (The page last: it covers the screen the shots above look at.)
			ns.OpenOptions("Quick Cams")
			r:Sleep(1)
			local ui = ns.quickCamsUI
			ui.select("wheel")
			ui.draw()
			local rows = ui.hud
			r:Verdict(not (rows.opacity:IsVisible() or rows.size:IsVisible() or rows.move:IsVisible()), "off: the page has no opacity, size or Move")
			r:Shot("the page, On screen hidden")
			r:Set("quickHud", true)
			ui.draw()
			r:Sleep(0.3)
			r:Verdict(rows.opacity:IsVisible() and rows.size:IsVisible() and rows.move:IsVisible(), "on: opacity, size and Move are on the page")
			r:Shot("the page, On screen shown")
			r:Set("quickHud", false)
			ui.draw()
		end },
		{ key = "layout", title = "the wheel's icons and names", run = function(r)
			if not ns.QuickWheel then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			ns.QuickWheel(true)
			ns.QuickWheel(false) -- (a tap: it stays up)
			r:Sleep(0.3)
			local frame = _G.CinematicQuickWheelFrame
			local face = frame and frame:GetChildren()
			if not face or not frame:IsShown() then r:Fail("the wheel didn't stay up") return end
			local cx, cy = face:GetCenter()
			r:Log(("face %.0f x %.0f"):format(face:GetWidth(), face:GetHeight()))
			local names, off, cut, out = {}, 0, 0, 0
			for _, slot in ipairs({ face:GetChildren() }) do
				if slot.name and slot:IsShown() then
					local x, y = slot:GetCenter()
					x, y = x - cx, y - cy
					local nx, ny = slot.name:GetCenter()
					local far = math.sqrt((nx - cx) ^ 2 + (ny - cy) ^ 2)
					r:Log(("%s: icon %.1f, %.1f; name %.1f, %.1f, %.0f wide"):format(slot.name:GetText(),
						x, y, nx - cx, ny - cy, slot.name:GetStringWidth()))
					local d = math.sqrt(x * x + y * y)
					if d < 126 or d > 137 then off = off + 1 end
					if slot.name:IsTruncated() then cut = cut + 1 end
					if far < d - 1 then out = out + 1 end
					names[#names + 1] = slot.name
				end
			end
			r:Verdict(#names == 8 and off == 0, ("%d icons, %d away from the game's spots"):format(#names, off))
			r:Verdict(cut == 0 and out == 0, ("names: %d cut off, %d nearer the middle than their icon"):format(cut, out))
			r:Shot("wheel layout", { behind = face })
			ns.QuickWheel(true)
		end },
		{ key = "spots", title = "a removed move's place", run = function(r)
			if not ns.RemoveQuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			ns.RemoveQuickCam("back")
			ns.QuickCam("back", true)
			r:Verdict(not ns.QuickCamPlaying(), "a removed move doesn't play")
			ns.QuickWheel(true)
			ns.QuickWheel(false)
			r:Sleep(0.3)
			local frame = _G.CinematicQuickWheelFrame
			local face = frame and frame:GetChildren()
			local count = 0
			for _, slot in ipairs(face and { face:GetChildren() } or {}) do
				if slot.name and slot:IsShown() then count = count + 1 end
			end
			r:Verdict(count == 7, ("%d icons on the wheel"):format(count))
			r:Shot("wheel with a gap", { behind = face })
			ns.QuickWheel(true)
			ns.ResetQuickCams()
		end },
		{ key = "page", title = "the menu page", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			ns.OpenOptions("Quick Cams")
			r:Sleep(1)
			local ui = ns.quickCamsUI
			if not ui then r:Fail("the page wasn't made") return end
			local function Look(name, id)
				ui.select(id)
				r:Sleep(0.4)
				-- (Run q8449: a scrollbar on the page opened the second time, cause unknown.)
				local scroll = ui.panel:GetParent():GetParent():GetParent()
				r:Log(("%s: scroll range %.0f"):format(name, scroll:GetVerticalScrollRange()))
				r:Verdict(scroll:GetVerticalScrollRange() < 1, name .. ": the page fits, no scrolling")
				r:Shot(name, { behind = SettingsPanel })
			end
			Look("spin picked", "spin")
			Look("side view picked", "side")
			Look("hero shot picked", "hero")
			Look("wheel picked", "wheel")
			ns.RemoveQuickCam("back")
			ns.RemoveQuickCam("hero")
			Look("two removed", "wheel")
			ui.select("add", 2)
			r:Sleep(0.4)
			r:Shot("adding a cam", { behind = SettingsPanel })
			ns.ResetQuickCams()
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			ns.OpenOptions("Quick Cams")
			r:Sleep(0.5)
			Look("opened again, zoom out picked", "out")
			ns.TestKit.CloseSettings()
		end },
		-- (New: whether the game lets a cam fire an emote, and that Sit brings no
		-- camera of its own over it.)
		{ key = "emote", title = "a cam's emote", run = function(r)
			if not ns.QuickEmoteToken then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			r:Set("quickEmote_portrait", "WAVE")
			r:Set("quickEmote_side", "SIT")
			local heard, live = {}, true
			local listen = CreateFrame("Frame")
			listen:RegisterEvent("CHAT_MSG_TEXT_EMOTE")
			listen:SetScript("OnEvent", function(_, _, text) if live then heard[#heard + 1] = text end end)
			ns.QuickCam("portrait", true, true)
			r:Sleep(0.3)
			r:Verdict(#heard == 0, "Portrait: no emote before the camera is there")
			r:Sleep(2)
			r:Verdict(#heard > 0, "Portrait: waved once there: " .. tostring(heard[1]))
			r:Shot("portrait wave")
			Ended(r, 8)
			r:Sleep(1)
			ns.QuickCam("side", true, true)
			r:Sleep(2)
			r:Verdict(ns.QuickCamPlaying() == "side" and not ns.IsSitting(),
				("sitting in the cam: playing %s, Cinematic counts you sitting %s"):format(
					tostring(ns.QuickCamPlaying()), tostring(ns.IsSitting())))
			r:Shot("side view sitting")
			Ended(r, 8)
			r:Sleep(1.5)
			live = false
			listen:UnregisterAllEvents()
			r:Shot("after the sit cam")
			local _, said = r:WaitFor("Did your character stand back up as Side view ended?", { buttons = { "Yes", "No" } })
			r:Verdict(said == "Yes", "stood up as the cam ended")
			ns.OpenOptions("Quick Cams")
			r:Sleep(0.5)
			ns.quickCamsUI.select("portrait")
			for _, row in ipairs(ns.quickCamsUI.emoteRows) do
				if row.id == "portrait" then row.pill:GetScript("OnClick")(row.pill) end
			end
			r:Sleep(0.4)
			r:Shot("the emote list", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "greyed", title = "the wheel while a cam runs", run = function(r)
			if not ns.QuickWheel then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			ns.QuickCam("out", true, true)
			r:Sleep(0.5)
			ns.QuickWheel(true)
			ns.QuickWheel(false) -- (a tap: it stays up)
			r:Sleep(0.3)
			local frame = _G.CinematicQuickWheelFrame
			local grey = 0
			for _, slot in pairs(frame and frame.slots or {}) do
				if slot:IsShown() and slot.off then grey = grey + 1 end
			end
			r:Verdict(grey == 7, ("%d of the 8 greyed during Zoom out"):format(grey))
			local glowing = {}
			for _, slot in pairs(frame and frame.slots or {}) do
				if slot:IsShown() and slot.glow:IsShown() then glowing[#glowing + 1] = slot.name:GetText() end
			end
			r:Verdict(table.concat(glowing, " ") == "Zoom out", "glowing: " .. table.concat(glowing, ", "))
			r:Shot("wheel greyed", { behind = frame and (frame:GetChildren()) })
			ns.QuickWheel(true)
			ns.StopCameraScript()
		end },
		-- (The user: "a weird pause" in Spin. Every stop of the turn and the next
		-- start are timed, from the game's own calls.)
		{ key = "smooth", title = "no pause in a cam's turn", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local live, stoppedAt, longest, gaps = false, nil, 0, {}
			local function Stopped() if live then stoppedAt = stoppedAt or GetTime() end end
			local function Started()
				if not (live and stoppedAt) then return end
				local gap = GetTime() - stoppedAt
				stoppedAt = nil
				if gap > 0.05 then gaps[#gaps + 1] = ("%.2f"):format(gap) end
				longest = math.max(longest, gap)
			end
			for _, way in ipairs({ "Left", "Right" }) do
				hooksecurefunc("MoveView" .. way .. "Start", Started)
				hooksecurefunc("MoveView" .. way .. "Stop", Stopped)
			end
			for _, id in ipairs({ "spin", "back", "flyby", "hero", "portrait" }) do
				stoppedAt, longest, gaps, live = nil, 0, {}, true
				ns.QuickCam(id, true, true)
				local ended = Ended(r, 30)
				live = false
				-- (Spin and Hero shot go one way: nothing to wait for. The rest turn back once.)
				local most = (id == "spin" or id == "hero") and 0.1 or 0.55
				r:Verdict(ended and longest <= most, ("%s: longest still %.2f sec (%.2f at most); gaps %s"):format(
					id, longest, most, #gaps > 0 and table.concat(gaps, " ") or "none"))
				r:Sleep(1)
			end
		end },
		-- (The page's wheel, with your own mouse: a slice clicks away from its
		-- icon, and the highlight goes where you point.)
		{ key = "pagehover", title = "the page wheel follows the mouse", run = function(r)
			if not ns.OpenOptions or not ns.QuickCamSpots then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			ns.OpenOptions("Quick Cams")
			r:Sleep(0.5)
			local ui = ns.quickCamsUI
			ui.select("spin")
			local followed, onIcon, dimmed = false, false, false
			local got = r:WaitFor("Move the mouse round the wheel, then click the NAME 'Reveal' (not its icon)",
				{ buttons = { "Nothing happened" }, check = function()
					if ui.hover:IsShown() then
						followed = true
						-- (Seen while the mouse is moving: it may be anywhere afterwards.)
						if ui.mark:GetAlpha() < 1 then dimmed = true end
					end
					for _, spot in ipairs(ui.spots) do
						if spot.move and spot.move.id == "reveal" and spot:IsMouseOver() then onIcon = true end
					end
					return ui.selected() == "reveal"
				end })
			r:Verdict(followed, "the highlight showed under the mouse")
			r:Verdict(got ~= "button" and ui.selected() == "reveal",
				("a click on the slice picks it: picked %s (mouse went over its icon: %s)"):format(
					tostring(ui.selected()), tostring(onIcon)))
			r:Verdict(dimmed, "pointing at another slice dimmed the picked one")
			-- (The click plays it, for showing it off from the menu.)
			r:Sleep(0.5)
			local reveal
			for _, spot in ipairs(ui.spots) do
				if spot.move and spot.move.id == "reveal" then reveal = spot end
			end
			r:Verdict(ns.QuickCamPlaying() == "reveal", "the click plays it: " .. tostring(ns.QuickCamPlaying()))
			r:Verdict(reveal.glow:IsShown() and ui.hub.live, "it glows on the page and the middle is Stop")
			r:Shot("page wheel while Reveal plays", { behind = SettingsPanel })
			ui.hub:Click()
			r:Sleep(0.3)
			r:Verdict(not ns.QuickCamPlaying() and not ui.hub.live, "the middle stops it")
			ns.TestKit.CloseSettings()
		end },
		-- (The user: "i adjusted something just to have the auto cam move". Your
		-- own drag ends a cam at once, and nothing zooms back as you walk off.)
		{ key = "adjust", title = "your drag ends a cam, and it stays ended", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local was = Zoom()
			ZoomTo(r, 10)
			local live, downAt, held = true, nil, {}
			for _, name in ipairs({ "CameraOrSelectOrMove", "TurnOrAction" }) do
				hooksecurefunc(name .. "Start", function() if live then downAt = GetTime() end end)
				hooksecurefunc(name .. "Stop", function()
					if live and downAt then held[#held + 1] = ("%.2f"):format(GetTime() - downAt) end
				end)
			end
			ns.QuickCam("out", true, true)
			r:Sleep(1.2)
			r:WaitFor("Give the camera one SHORT drag with the mouse (a quick nudge)", { buttons = { "Nothing happened" },
				check = function() return not ns.QuickCamPlaying() end })
			r:Verdict(not ns.QuickCamPlaying(), "the drag ended Zoom out")
			r:Sleep(1)
			live = false
			r:Log("mouse held, seconds: " .. (#held > 0 and table.concat(held, " ") or "none"))
			local at = Zoom()
			local moving = function() return (GetUnitSpeed("player") or 0) > 0 end
			r:WaitFor("Now walk a few steps and stop (don't touch the camera)", { seconds = 30, check = moving })
			local walked = moving()
			r:WaitFor("Stop walking", { seconds = 30, check = function() return not moving() end })
			r:Sleep(6)
			-- (Run qdde6 passed this at 0.00 and 0.00: first person.)
			r:Verdict(walked and at > 5 and math.abs(Zoom() - at) < 0.5,
				("walking off left your zoom: walked %s, %.2f then %.2f"):format(tostring(walked), at, Zoom()))
			-- (Measured, not judged: how long a scroll taken mid-cam glides on.)
			ZoomTo(r, 10)
			ns.QuickCam("out", true, true)
			r:Sleep(1.2)
			local from, started = Zoom(), GetTime()
			local last, movedAt = from, started
			CameraZoomIn(4) -- (as your scroll)
			while GetTime() - started < 10 do
				r:Sleep(0.1)
				if math.abs(Zoom() - last) > 0.02 then movedAt = GetTime() end
				last = Zoom()
			end
			r:Log(("scroll of 4 yards mid-cam: zoom %.2f to %.2f, still after %.1f sec"):format(from, Zoom(),
				movedAt - started))
			ZoomTo(r, was)
		end },
		-- (Run qdde6: a cam cut off as it zoomed back ran on to first person, the
		-- cause not in the log. Every ask, speed and zoom after the cut, three
		-- ways: as now; the zoom speed kept where it was; that, and the rest of
		-- the glide asked back.)
		{ key = "cut", title = "the zoom after a cam is cut off", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local was = Zoom()
			local live, asked, since = false, 0, 0
			local lines = {}
			local function Say(text) lines[#lines + 1] = ("%.2f %s"):format(GetTime() - since, text) end
			for _, name in ipairs({ "CameraZoomIn", "CameraZoomOut" }) do
				hooksecurefunc(name, function(yards)
					local by = (name == "CameraZoomIn" and -1 or 1) * (yards or 0)
					asked = asked + by
					if live then Say(("ask %+.2f"):format(by)) end
				end)
			end
			local reader = ns.quickCamsTestReader or CreateFrame("Frame")
			ns.quickCamsTestReader = reader
			for _, how in ipairs({ "as now", "speed kept", "speed kept, rest asked back" }) do
				for _, after in ipairs({ 0.3, 1 }) do
					ZoomTo(r, 10)
					asked = 0
					ns.QuickCam("out", true, true)
					r:Sleep(3.5)
					local out = Zoom()
					asked = 0 -- (from here: what's been asked of the way back)
					since, lines = GetTime(), {}
					live = true
					ns.EndCameraScript()
					r:Sleep(after)
					local speed, cut = tonumber(GetCVar("cameraZoomSpeed")), Zoom()
					if how ~= "as now" then ns.SetHeldSpeed("Quick cam probe", "cameraZoomSpeed", speed) end
					Say(("CUT: zoom %.2f, speed %.2f, asked so far %+.2f from %.2f"):format(cut, speed, asked, out))
					ns.StopCameraScript()
					if how == "speed kept, rest asked back" then
						local back = Zoom() - (out + asked)
						if back > 0 then CameraZoomOut(back) elseif back < 0 then CameraZoomIn(-back) end
					end
					local last, lastSpeed, low = nil, nil, Zoom()
					reader:SetScript("OnUpdate", function()
						local zoom, now = Zoom(), GetCVar("cameraZoomSpeed")
						low = math.min(low, zoom)
						if now ~= lastSpeed then Say("speed " .. tostring(now)) lastSpeed = now end
						if not last or math.abs(zoom - last) > 0.3 then Say(("zoom %.2f"):format(zoom)) last = zoom end
					end)
					r:Sleep(4)
					reader:SetScript("OnUpdate", nil)
					live = false
					ns.ReleaseSpeed("Quick cam probe", "cameraZoomSpeed")
					for _, line in ipairs(lines) do r:Log("  " .. line) end
					r:Verdict(low > 5 and math.abs(Zoom() - cut) < 1.5,
						("%s, cut %.1f s into the way back: zoom %.2f at the cut, %.2f after (lowest %.2f)"):format(
							how, after, cut, Zoom(), low))
					r:Sleep(1)
				end
			end
			ZoomTo(r, was)
		end },
		-- (Run qef7b: six cuts from code, none ran on. So the real drag, with who
		-- asked every zoom, and your wheel apart from it.)
		{ key = "dragback", title = "your drag on a cam's way back", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local was = Zoom()
			ZoomTo(r, 10)
			local live, since, lines = true, GetTime(), {}
			local function Say(text)
				if live and #lines < 150 then lines[#lines + 1] = ("%.2f %s"):format(GetTime() - since, text) end
			end
			for _, name in ipairs({ "CameraZoomIn", "CameraZoomOut" }) do
				hooksecurefunc(name, function(yards)
					if not live then return end
					local from = debugstack and (debugstack(3, 2, 0) or ""):gsub("%s*\n%s*", " < ") or "?"
					Say(("%s %.2f from %s"):format(name, yards or 0, from:sub(1, 160)))
				end)
			end
			for _, name in ipairs({ "CameraOrSelectOrMove", "TurnOrAction" }) do
				hooksecurefunc(name .. "Start", function() Say(name .. " down") end)
				hooksecurefunc(name .. "Stop", function() Say(name .. " up") end)
			end
			local reader = ns.quickCamsTestReader or CreateFrame("Frame")
			ns.quickCamsTestReader = reader
			local last
			reader:SetScript("OnUpdate", function()
				local zoom = Zoom()
				if not last or math.abs(zoom - last) > 1 then
					Say(("zoom %.2f, speed %s"):format(zoom, GetCVar("cameraZoomSpeed")))
					last = zoom
				end
			end)
			ns.QuickCam("out", true, true)
			r:WaitFor("Wait. As the camera starts zooming back IN, give it one SHORT drag",
				{ buttons = { "Nothing happened" }, check = function() return not ns.QuickCamPlaying() end })
			local at = Zoom()
			Say(("CAM OVER at %.2f"):format(at))
			r:Sleep(3)
			live = false
			reader:SetScript("OnUpdate", nil)
			for _, line in ipairs(lines) do r:Log("  " .. line) end
			r:Verdict(Zoom() > 5 and math.abs(Zoom() - at) < 1.5,
				("the camera stayed where you caught it: %.2f then %.2f"):format(at, Zoom()))
			local _, said = r:WaitFor("Did you turn the mouse wheel at all during that?", { buttons = { "Yes", "No" } })
			r:Log("wheel turned: " .. tostring(said))
			ZoomTo(r, was)
		end },
		{ key = "drag", title = "an icon dragged to your bar", run = function(r)
			if not ns.PickupQuickMacro then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			local name = "QCam Zoom out"
			if (GetMacroIndexByName(name) or 0) == 0 then r:Keep("dragMade", name) end
			ns.OpenOptions("Quick Cams")
			r:Sleep(0.5)
			ns.quickCamsUI.select("out")
			local function OnBar()
				for slot = 1, 180 do
					if GetActionInfo(slot) == "macro" and GetActionText(slot) == name then return slot end
				end
			end
			local had = OnBar()
			local got = r:WaitFor("Drag the big icon under 'Zoom out' onto a free spot on your action bar",
				{ buttons = { "Can't" }, check = function() return not had and OnBar() or false end })
			r:Log(("macro %s, on the bar at %s (before: %s)"):format(tostring(GetMacroIndexByName(name)),
				tostring(OnBar()), tostring(had)))
			r:Shot("dragged to the bar")
			r:Verdict(got ~= "button" and OnBar() ~= nil, "the dragged icon lands on the bar")
			local slot = OnBar()
			if slot and not had and not InCombatLockdown() then
				PickupAction(slot)
				ClearCursor()
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "hold", title = "a held key", proven = "quickcams q603d: down 1, up 1, returns", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			local button = _G.CinematicQuickBack
			local owner = ns.quickCamsTestKeys or CreateFrame("Frame")
			ns.quickCamsTestKeys = owner
			SetOverrideBindingClick(owner, true, "F9", "CinematicQuickBack")
			local downs, ups = 0, 0
			local live = true
			button:HookScript("OnClick", function(_, _, down)
				if not live then return end
				if down then downs = downs + 1 else ups = ups + 1 end
			end)
			r:WaitFor("Hold F9 for 2 seconds, then let go", { check = function() return ups > 0 end })
			live = false
			r:Verdict(downs == 1 and ups == 1, ("the key reached the button down %d, up %d"):format(downs, ups))
			r:Verdict(Ended(r, 6), "letting go sent the camera back")
			ClearOverrideBindings(owner)
		end },
	},
})

-- The action bar macros, with the controller UI on ------------------------------
-- luacheck: push ignore 113 (the game's macro calls)

-- The bar slot holding the macro called name (nil: none).
local function SlotOf(name)
	local function Is(slot) return GetActionInfo(slot) == "macro" and GetActionText(slot) == name end
	for slot = 1, 180 do
		if Is(slot) then return slot end
	end
	-- (The controller bar keeps its own slots, far past the others: run q7058.)
	local pad = _G.C_GamepadUI
	if not (pad and pad.GetFirstGamepadActionStorageSlotIndex) then return nil end
	local first = pad.GetFirstGamepadActionStorageSlotIndex()
	for slot = first, first + 600 do
		if pad.IsValidGamepadActionStorageSlotIndex(slot) and Is(slot) then return slot end
	end
end

local MADE = { back = "QCam Look back", wheel = "QCam Wheel" }

ns.TestKit.Define({
	name = "quickcamspad",
	key = "quickCamsPadTest",
	title = "Quick Cams on a controller",
	about = "action bar icons for the quick cams, pressed with the controller",
	needs = "Controller in hand, standing still out of a fight, two free spots on your bar and two free macro slots",
	gamepad = true,
	files = { "Camera/QuickCams.lua" },
	settings = { "cameraModes", "quickCams", "quickSlot_spin", "quickSlot_back" },
	putBack = function(extra)
		if ns.StopCameraScript then ns.StopCameraScript() end
		for _, name in ipairs(extra and extra.made or {}) do
			if not InCombatLockdown() and (GetMacroIndexByName(name) or 0) > 0 then DeleteMacro(name) end
		end
	end,
	steps = {
		{ key = "make", title = "the icons made", run = function(r)
			if not ns.MakeQuickMacro then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams" }) do r:Set(key, true) end
			ns.ResetQuickCams()
			-- (Only the ones this run makes are deleted after it.)
			local made = {}
			for _, name in pairs(MADE) do
				if (GetMacroIndexByName(name) or 0) == 0 then made[#made + 1] = name end
			end
			r:Keep("made", made)
			for id, name in pairs(MADE) do
				local ok, why = ns.MakeQuickMacro(id)
				local index = GetMacroIndexByName(name) or 0
				local _, icon, body = GetMacroInfo(index)
				r:Verdict(ok and index > 0 and icon ~= 134400, ("%s: made %s %s, icon %s, body %q"):format(name,
					tostring(ok), tostring(why), tostring(icon), tostring(body)))
			end
		end },
		{ key = "bar", title = "put on the bar", run = function(r)
			if not ns.MakeQuickMacro then r:Skip("Cameras isn't loaded") return end
			local got = r:WaitFor("With the game's bar editor, put the macro QCam Wheel on your bar",
				{ buttons = { "Can't" }, check = function() return SlotOf(MADE.wheel) end })
			r:Verdict(got ~= "button", ("on the bar: Wheel slot %s"):format(tostring(SlotOf(MADE.wheel))))
		end },
		{ key = "press", title = "an icon pressed", proven = "quickcamspad q7058: Look back plays and returns", run = function(r)
			if not ns.QuickCamPlaying then r:Skip("Cameras isn't loaded") return end
			local got = r:WaitFor("Press Look back on your controller bar", { buttons = { "Nothing happened" },
				check = function() return ns.QuickCamPlaying() == "back" end })
			r:Verdict(got ~= "button", "the icon plays Look back")
			if got == "button" then return end
			r:Sleep(1.5)
			r:Shot("look back from the bar")
			got = r:WaitFor("Press it again", { buttons = { "Nothing happened" },
				check = function() return not ns.QuickCamPlaying() end })
			r:Verdict(got ~= "button", "pressing again returns")
		end },
		{ key = "wheel", title = "the wheel with the stick",
			proven = "quickcamspad q4ac2: let go plays, camera held, the stick's click cancels", run = function(r)
			if not ns.QuickCamPlaying then r:Skip("Cameras isn't loaded") return end
			local frame
			local got = r:WaitFor("Press the Wheel icon", { buttons = { "Nothing happened" }, check = function()
				frame = _G.CinematicQuickWheelFrame
				return frame and frame:IsShown()
			end })
			r:Verdict(got ~= "button", "the icon opens the wheel")
			if got == "button" then return end
			for _, art in ipairs({ "gamepad-radial-menu-wheelbg", "gamepad-radial-menu-selected" }) do
				local info = C_Texture.GetAtlasInfo(art)
				r:Log(("art %s: %s"):format(art, info and (info.width .. " x " .. info.height) or "none"))
			end
			-- (A push made by hand, so a shot has the highlight: up and right. The
			-- pad's own events held off meanwhile: its rest would count as letting
			-- go and play the move, as in run qf578. Then opened afresh.)
			local onStick = frame:GetScript("OnGamePadStick")
			frame:SetScript("OnGamePadStick", nil)
			onStick(frame, "Camera", 0.7, 0.7)
			r:Shot("the wheel, Look back picked")
			r:Verdict(frame:IsShown(), "still up for the shot")
			frame:Hide()
			frame:SetScript("OnGamePadStick", onStick)
			if ns.QuickCamPlaying() then ns.StopCameraScript() end
			ns.QuickWheel(true)
			-- (What each stick is called, and how far the right one went.)
			local names, live, last, clicked = {}, true
			local cancel = _G.CinematicQuickWheelCancel
			if cancel then cancel:HookScript("OnClick", function() if live then clicked = true end end) end
			frame:HookScript("OnGamePadStick", function(_, stick, x, y)
				if not live then return end
				names[stick] = true
				if stick == "Camera" and x * x + y * y > 0.25 then last = ("%.2f,%.2f"):format(x, y) end
			end)
			got = r:WaitFor("Push the RIGHT stick straight up, watch the camera, then let go",
				{ buttons = { "Can't" }, check = function() return not frame:IsShown() end })
			local heard = {}
			for name in pairs(names) do heard[#heard + 1] = name end
			r:Log(("sticks heard: %s; last push %s"):format(table.concat(heard, " "), tostring(last)))
			r:Sleep(0.3)
			r:Verdict(got ~= "button" and ns.QuickCamPlaying() == "spin",
				("up and let go plays the top move: playing %s"):format(tostring(ns.QuickCamPlaying())))
			local _, said = r:WaitFor("Did the camera stay still while you were pushing the stick?",
				{ buttons = { "Yes", "No" } })
			r:Verdict(said == "Yes", "the camera holds still while the stick aims")
			if ns.QuickCamPlaying() then ns.StopCameraScript() end
			got = r:WaitFor("Press the Wheel icon again", { buttons = { "Nothing happened" },
				check = function() return frame:IsShown() end })
			if got == "button" then r:Fail("the icon doesn't open it a second time") return end
			last, clicked = nil, false
			got = r:WaitFor("Click the right stick in (straight down, like a button)", { buttons = { "Nothing happened" },
				check = function() return not frame:IsShown() end })
			r:Sleep(0.3)
			r:Log(("cancel: our override clicked %s, stick pushed to %s, playing %s"):format(
				tostring(clicked), tostring(last), tostring(ns.QuickCamPlaying())))
			live = false
			r:Verdict(got ~= "button" and not ns.QuickCamPlaying(), "the stick's click closes it, nothing played")
		end },
	},
})
-- luacheck: pop
