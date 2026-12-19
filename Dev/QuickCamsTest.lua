-- /cine debug quickcams: Quick Cams (Dev/QuickCams.lua) in game. Stand still
-- out of a fight. One thing for you, at the end: hold F9 and let go. Steps:
--   1 moves  each move played, then sent back: it plays, it ends, the zoom
--            comes back where it was (PASS/FAIL, a shot mid-move and after:
--            the turn can't be read, the shots say where the camera ended)
--   2 over   Zoom out, then Spin over it: one move, and the zoom comes back
--   3 wheel  the wheel up (a shot), closed again
--   4 page   both tabs of Camera > Quick Cams (shots)
--   5 hold   F9 held on Look back: down and up both reach the button, and
--            letting go returns
-- Into CinematicDB.quickCamsTestLog. Dev copy only.
local _, ns = ...

local function Zoom() return GetCameraZoom and GetCameraZoom() or 0 end

local function Ended(r, seconds)
	local untilAt = GetTime() + seconds
	while ns.QuickCamPlaying() and GetTime() < untilAt do r:Sleep(0.25) end
	return not ns.QuickCamPlaying()
end

-- One move: played, seen mid-way, sent back, its end waited for.
local function Run(r, id, mid)
	local before = Zoom()
	ns.QuickCam(id, true)
	local played = ns.QuickCamPlaying() == id
	r:Sleep(mid)
	r:Shot(id .. " mid-move")
	r:Log(("%s: playing %s, zoom %.1f -> %.1f"):format(id, tostring(ns.QuickCamPlaying()), before, Zoom()))
	if ns.QuickCamPlaying() == id then ns.QuickCam(id, true) end
	local ended = Ended(r, 10)
	r:Sleep(1)
	r:Shot(id .. " after")
	r:Verdict(played and ended and math.abs(Zoom() - before) < 0.05,
		("%s: played %s, ended %s, zoom %.2f before and %.2f after"):format(id, tostring(played), tostring(ended),
			before, Zoom()))
end

ns.TestKit.Define({
	name = "quickcams",
	key = "quickCamsTest",
	title = "Quick Cams",
	about = "every quick camera move, the wheel, the page, and one held key",
	needs = "Stand still out of a fight, camera zoomed about halfway; at the end you hold F9",
	gamepad = false,
	files = { "Dev/QuickCams.lua", "Camera/CameraScripts.lua" },
	settings = { "cameraModes", "quickCams", "quickWheelOn", "quickMovesOn", "quickBackKey", "quickWheel_spin" },
	cvars = { "cameraDistanceMaxZoomFactor", "cameraSmoothStyle", "cameraYawMoveSpeed" },
	putBack = function(extra)
		if extra and extra.zoomSpeed then SetCVar("cameraZoomSpeed", extra.zoomSpeed) end
		if ns.quickCamsTestKeys then ClearOverrideBindings(ns.quickCamsTestKeys) end
		if ns.StopCameraScript then ns.StopCameraScript() end
	end,
	steps = {
		{ key = "moves", title = "each move, there and back", proven = "quickcams q646d: every move returns within 0.05 yd", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded (Modules)") return end
			for _, key in ipairs({ "cameraModes", "quickCams", "quickWheelOn", "quickMovesOn" }) do r:Set(key, true) end
			r:Set("quickBackKey", "both")
			r:Sleep(0.5)
			Run(r, "spin", 1.5)
			Run(r, "back", 1.5)
			Run(r, "side", 2)
			Run(r, "out", 2.5)
			Run(r, "hero", 5)
			Run(r, "reveal", 4)
			ns.QuickCam("flyby", true)
			r:Sleep(3)
			r:Shot("flyby mid-move")
			r:Log("flyby turning: " .. tostring(ns.FlyByTurning and ns.FlyByTurning()))
			r:Verdict(ns.FlyByTurning and ns.FlyByTurning() and true or false, "Fly-by is turning")
			ns.QuickCam("flyby", true) -- (again: it stops)
			r:Sleep(6)
		end },
		{ key = "over", title = "one move over another", proven = "quickcams q646d: returns within 0.05 yd, 50 is the zoom speed top", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			-- (Is 50 the game's top? Rule forever.zoom.speed-top-50.)
			local was = GetCVar("cameraZoomSpeed")
			r:Keep("zoomSpeed", was)
			SetCVar("cameraZoomSpeed", 50)
			local at50 = tonumber(GetCVar("cameraZoomSpeed"))
			SetCVar("cameraZoomSpeed", 56)
			local at56 = tonumber(GetCVar("cameraZoomSpeed"))
			SetCVar("cameraZoomSpeed", was)
			r:Verdict(at50 == 50 and at56 == 50, ("zoom speed: asked 50 reads %s, asked 56 reads %s"):format(
				tostring(at50), tostring(at56)))
			local before = Zoom()
			ns.QuickCam("out", true)
			r:Sleep(2.5)
			ns.QuickCam("spin", true)
			local swapped = ns.QuickCamPlaying() == "spin"
			local ended = Ended(r, 15)
			r:Sleep(1)
			r:Shot("after spin over zoom out")
			r:Verdict(swapped and ended and math.abs(Zoom() - before) < 0.05,
				("swapped %s, ended %s, zoom %.2f before and %.2f after"):format(tostring(swapped), tostring(ended),
					before, Zoom()))
		end },
		{ key = "wheel", title = "the wheel", proven = "quickcams q603d: opens, stays on a tap, closes", run = function(r)
			if not ns.QuickWheel then r:Skip("Cameras isn't loaded") return end
			ns.QuickWheel(true)
			r:Sleep(0.1)
			ns.QuickWheel(false) -- (a tap: it stays up)
			local frame = _G.CinematicQuickWheelFrame
			r:Verdict(frame ~= nil and frame:IsShown(), "a tap leaves the wheel up")
			r:Shot("the wheel")
			ns.QuickWheel(true)
			r:Verdict(frame ~= nil and not frame:IsShown(), "its key again closes it")
		end },
		{ key = "page", title = "the menu page", proven = "quickcams q603d: both tabs draw right", run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			ns.OpenOptions("Quick Cams")
			r:Sleep(1)
			for i, name in ipairs({ "Wheel tab", "Moves tab" }) do
				local tab = ns.quickCamsTabs and ns.quickCamsTabs[i]
				if tab then tab:Click() end
				r:Sleep(0.5)
				r:Verdict(tab ~= nil, name .. " opened")
				r:Shot(name, { behind = SettingsPanel })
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
