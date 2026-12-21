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
--   6 row    the icons on screen: unseen, seen under your mouse, a click on
--            Look back plays it and another returns
-- Into CinematicDB.quickCamsTestLog. Dev copy only.
-- /cine debug quickcamspad (controller UI on): the action bar macros. Made,
-- put on your bar by you, pressed; the wheel aimed with the right stick.
-- Into CinematicDB.quickCamsPadTestLog.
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
	settings = { "cameraModes", "quickCams", "quickWheelOn", "quickMovesOn", "quickBackKey", "quickWheel_spin",
		"quickRowOn", "quickRowDrag", "quickRowSize", "quickRowWay", "quickRow_back" },
	cvars = { "cameraDistanceMaxZoomFactor", "cameraSmoothStyle", "cameraYawMoveSpeed" },
	putBack = function(extra)
		if extra and extra.zoomSpeed then SetCVar("cameraZoomSpeed", extra.zoomSpeed) end
		if ns.quickCamsTestKeys then ClearOverrideBindings(ns.quickCamsTestKeys) end
		if ns.StopCameraScript then ns.StopCameraScript() end
		-- (The settings are back by now: the row as they say.)
		if ns.UpdateQuickRow then ns.UpdateQuickRow() end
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
		{ key = "wheel", title = "the wheel", proven = "quickcams qd440: a tap leaves it up, its key closes it, the art draws",
			run = function(r)
			if not ns.QuickWheel then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams", "quickWheelOn" }) do r:Set(key, true) end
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
		{ key = "layout", title = "the wheel's icons and names",
			proven = "quickcams qbf01: 7 on the game's spots, names uncut and outside, shot", run = function(r)
			if not ns.QuickWheel then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams", "quickWheelOn" }) do r:Set(key, true) end
			for _, move in ipairs(ns.QUICK_CAMS) do r:Set("quickWheel_" .. move.id, true) end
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
			r:Verdict(#names == 7 and off == 0, ("%d icons, %d away from the game's spots"):format(#names, off))
			r:Verdict(cut == 0 and out == 0, ("names: %d cut off, %d nearer the middle than their icon"):format(cut, out))
			r:Shot("wheel layout", { behind = face })
			ns.QuickWheel(true)
		end },
		{ key = "page", title = "the menu page", proven = "quickcams qc9d6: the four tabs draw, nothing under the buttons",
			run = function(r)
			if not ns.QuickCam then r:Skip("Cameras isn't loaded") return end
			ns.OpenOptions("Quick Cams")
			r:Sleep(1)
			for i, name in ipairs({ "Wheel tab", "Moves tab", "Action bar tab", "On screen tab" }) do
				local tab = ns.quickCamsTabs and ns.quickCamsTabs[i]
				if tab then tab:Click() end
				r:Sleep(0.5)
				r:Verdict(tab ~= nil, name .. " opened")
				if i == 3 then
					local over = 0
					for _, button in ipairs(ns.quickCamsMakers or {}) do
						local hits = r:Overlaps(button, SettingsPanel)
						if #hits > 0 then over = over + 1 r:Log("make button covers: " .. table.concat(hits, ", ")) end
					end
					r:Verdict(#(ns.quickCamsMakers or {}) == 8 and over == 0, "8 Make buttons, nothing under them")
				end
				r:Shot(name, { behind = SettingsPanel })
			end
			ns.TestKit.CloseSettings()
		end },
		{ key = "row", title = "the icons on screen", proven = "quickcams qc9d6: hidden, found by the mouse, two clicks",
			run = function(r)
			if not ns.UpdateQuickRow then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams", "quickRowOn", "quickRow_back" }) do r:Set(key, true) end
			r:Set("quickRowDrag", false)
			r:Set("quickRowSize", 1)
			r:Set("quickRowWay", "across")
			ns.UpdateQuickRow()
			local row = _G.CinematicQuickRow
			r:Verdict(row ~= nil and row:IsShown(), "the row is up")
			if not row then return end
			r:Log(("row left %s bottom %s width %s"):format(tostring(row:GetLeft()), tostring(row:GetBottom()),
				tostring(row:GetWidth())))
			local function Seen() return (row:GetAlpha() or 0) > 0.9 end
			if not row:IsMouseOver() then
				r:Verdict(not Seen(), "unseen with the mouse away")
				r:Shot("row hidden")
			end
			r:WaitFor("Move your mouse just above the bottom middle of the screen, onto the hidden icons",
				{ check = Seen })
			r:Shot("row under the mouse")
			r:WaitFor("Click the second icon (Look back), a quick click",
				{ check = function() return ns.QuickCamPlaying() == "back" end })
			r:Sleep(1)
			r:Verdict(ns.QuickCamPlaying() == "back", "a click plays it and it stays")
			r:WaitFor("Click it again", { check = function() return not ns.QuickCamPlaying() end })
			r:Pass("the second click sent the camera back")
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
	files = { "Dev/QuickCams.lua" },
	settings = { "cameraModes", "quickCams", "quickWheelOn", "quickWheel_spin" },
	putBack = function(extra)
		if ns.StopCameraScript then ns.StopCameraScript() end
		for _, name in ipairs(extra and extra.made or {}) do
			if not InCombatLockdown() and (GetMacroIndexByName(name) or 0) > 0 then DeleteMacro(name) end
		end
	end,
	steps = {
		{ key = "make", title = "the icons made", run = function(r)
			if not ns.MakeQuickMacro then r:Skip("Cameras isn't loaded") return end
			for _, key in ipairs({ "cameraModes", "quickCams", "quickWheelOn", "quickWheel_spin" }) do r:Set(key, true) end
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
