-- /cine debug indoorcam: the Indoors camera (Camera/IndoorCam.lua) in the real game: one walk into a building and back
-- out. Offline (Tools/offline/indoorcam.lua) has its rules; this has what only the game knows: when it calls you
-- indoors, and whether the zoom lands where it's asked. Steps:
--   1 page    its page on Auto Cams, and the list with its row: shots (hands off)
--   2 in      you walk into a building: it zooms in to 4 yards, one way; every zoom ask and the path
--   3 inside  (hands off) its distance slider moved: it follows; a scene of ours played: back to the indoors distance
--   4 out     you walk out: back to the distance you had
--   5 flight  you take a flight from an indoor flight master (Stormwind): back to your distance in the air (B317)
-- Into CinematicDB.indoorCamTestLog. Dev copy only.
local _, ns = ...
local HOME, IN = 12, 4

local function Zoom() return GetCameraZoom and GetCameraZoom() or 0 end
local function Indoors() return ns.Flag(IsIndoors()) and true or false end

-- Every zoom ask, whoever made it, while watch is on.
local watch
for _, name in ipairs({ "CameraZoomIn", "CameraZoomOut" }) do
	if _G[name] then
		hooksecurefunc(name, function(amount)
			if not watch then return end
			watch.count = watch.count + 1
			if #watch.asks < 40 then
				watch.asks[#watch.asks + 1] = ("%s%.2f@%.2f"):format(name == "CameraZoomIn" and "in " or "out ",
					tonumber(amount) or -1, Zoom())
			end
		end)
	end
end
local reader = CreateFrame("Frame")
-- way: -1 in, 1 out. back: the most it went the other way in one go.
local function Watch(way)
	watch = { asks = {}, trace = {}, count = 0, at = GetTime(), next = 0, back = 0, far = Zoom(), from = Zoom(), flips = {},
		indoors = Indoors() }
	reader:SetScript("OnUpdate", function()
		local w, zoom, now = watch, Zoom(), GetTime()
		if not w then return end
		if way < 0 then w.far = math.min(w.far, zoom) else w.far = math.max(w.far, zoom) end
		w.back = math.max(w.back, (w.far - zoom) * way)
		local inside = Indoors()
		if inside ~= w.indoors and #w.flips < 20 then
			w.indoors = inside
			w.flips[#w.flips + 1] = ("%s at %.1f s"):format(inside and "in" or "out", now - w.at)
		end
		if now - w.at >= w.next and #w.trace < 80 then
			w.next = now - w.at + 0.25
			w.trace[#w.trace + 1] = ("%.2f"):format(zoom)
		end
	end)
end
local function Watched(r, what)
	reader:SetScript("OnUpdate", nil)
	local w = watch
	watch = nil
	if not w then return { back = 0, count = 0 } end
	r:Log(("%s: from %.2f, now %.2f, %d zoom asks, most the wrong way %.2f; indoors: %s"):format(what, w.from, Zoom(), w.count,
		w.back, #w.flips > 0 and table.concat(w.flips, ", ") or "no change"))
	r:Log(what .. " asks: " .. (#w.asks > 0 and table.concat(w.asks, ", ") or "none"))
	r:Log(what .. " path every 0.25 s: " .. table.concat(w.trace, " "))
	return w
end
local function State(r, label)
	local me, glide = ns.IndoorCamState()
	r:Log(("%s: indoors %s, zoom %.2f, camera inside %s, home %s, goal %s, let go %s, zooming %s, row %s, held to CineMode %s"):format(label,
		tostring(Indoors()), Zoom(), tostring(me.inside), tostring(me.home), tostring(me.goal), tostring(me.let),
		tostring(glide.on), tostring(ns.TriggerSetting("Indoors", "camera")), tostring(ns.SceneHeldToCine("Indoors"))))
end
local function Settled(r)
	local _, glide = ns.IndoorCamState()
	local till = GetTime() + 8
	r:Sleep(1.5)
	while (glide.on or ns.IndoorCamHeading()) and GetTime() < till do r:Sleep(0.25) end
	r:Sleep(1)
end
local function Near(r, yards, what)
	r:Verdict(math.abs(Zoom() - yards) < 0.35, ("%s: at %.2f yards, expected %.2f"):format(what, Zoom(), yards))
end
local home -- your distance before the door

-- The settings every step needs, whatever yours are (each step sets its own: a focused run may start at any).
local function Setup(r)
	if not (ns.IndoorCamState and ns.CameraRowsChanged) then r:Skip("Cameras isn't loaded") return false end
	for _, key in ipairs({ "cameraModes", "cameraAuto", "cameraScenes", "outsideCineCameras" }) do r:Set(key, true) end
	-- (Yours that could start meanwhile, and move the zoom themselves.)
	for _, key in ipairs({ "Walk", "Run", "Still", "AFK", "Quest", "QuestGossip", "ChatNearby", "Chat" }) do
		if ns.DEFAULTS["sceneOff" .. key] ~= nil then r:Set("sceneOff" .. key, true) end
	end
	r:Set("indoorCamDistance", IN)
	r:Set("indoorCamWait", 0.5)
	r:Set("indoorCamTime", 2)
	return true
end
local function On(r)
	r:Set("sceneOffIndoors", false)
	ns.CameraRowsChanged()
	ns.SyncFeatureLoops()
	local plays = ns.TriggerSetting("Indoors", "camera") == "indoor" and not ns.SceneHeldToCine("Indoors")
	State(r, "switched on")
	r:Verdict(plays, "the row may play here (its places, CineMode)")
	return plays
end

ns.TestKit.Define({
	name = "indoorcam",
	key = "indoorCamTest",
	title = "Indoors camera",
	about = "zooms in as you walk into a building, back out as you leave",
	needs = "Stand near an inn or any building you can walk into, not in a fight or a dungeon",
	gamepad = false,
	files = { "Camera/IndoorCam.lua", "Camera/CameraScripts.lua", "Camera/CameraRows.lua", "Camera/AutoCamsPage.lua" },
	cvars = { "cameraZoomSpeed", "cameraDistanceMaxZoomFactor" },
	putBack = function()
		reader:SetScript("OnUpdate", nil)
		watch = nil
		if ns.StopCameraScript then ns.StopCameraScript() end
		if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	end,
	steps = {
		{ key = "page", title = "its page", run = function(r)
			if not Setup(r) then return end
			ns.ShowAutoCam("indoor")
			r:Sleep(1)
			local view, cam = ns.autoCams.State()
			r:Verdict(view == "camera" and cam == "indoor", ("its page is open (%s, %s)"):format(tostring(view), tostring(cam)))
			r:Verdict(ns.autoCams.P.PictureNow() == "indoor", "its picture plays")
			local move = ns.autoCams.Moves.indoor
			r:Verdict(move and move:IsVisible() and move:GetEffectiveAlpha() > 0.4, "its Movement line shows")
			r:Shot("Indoors page", { behind = SettingsPanel })
			ns.autoCams.Show("home")
			r:Sleep(1)
			local row = ns.autoCams.Rows.indoor
			r:Verdict(row and row:IsVisible(), "its row is on the list")
			r:Shot("Auto Cams list", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "in", proven = "run 1 (q1417): 11.99 to 4.01, one way", title = "into a building", run = function(r)
			if not Setup(r) then return end
			if Indoors() then
				r:Log("started indoors")
				r:Set("sceneOffIndoors", true)
			end
			local by = Zoom() - HOME
			if by > 0 then CameraZoomIn(by) elseif by < 0 then CameraZoomOut(-by) end
			r:Sleep(3)
			home = Zoom()
			r:Log(("your distance: %.2f"):format(home))
			Watch(-1)
			if not On(r) then return Watched(r, "in") and nil end
			if not Indoors() then
				r:WaitFor("Walk into the building and stop inside. Don't scroll.",
					{ check = function() local me = ns.IndoorCamState() return me.inside and "inside" end })
			end
			Settled(r)
			State(r, "inside")
			local w = Watched(r, "in")
			Near(r, IN, "zoomed in")
			r:Verdict(w.back < 0.15, ("one way, no bounce (%.2f back)"):format(w.back))
			r:Shot("zoomed in inside")
		end },
		{ key = "inside", proven = "run 1 (q1417): slider 6.01, back 4.01, after a scene 4.02", title = "while you're inside", run = function(r)
			if not Setup(r) or not On(r) then return end
			local me = ns.IndoorCamState()
			if not me.home then r:Skip("not zoomed in indoors: run the step before") return end
			r:Set("indoorCamDistance", 6)
			Settled(r)
			Near(r, 6, "the slider at 6 yards: it follows")
			r:Set("indoorCamDistance", IN)
			Settled(r)
			Near(r, IN, "back at 4")
			local function Step(kind, fields)
				local step = ns.NewCameraScriptStep(kind)
				for key, value in pairs(fields) do step[key] = value end
				return step
			end
			local ok, why = ns.PlayCameraScript({ id = "indoorcam_test", name = "Indoors test",
				steps = { Step("zoom", { of = "yards", to = 8, secs = 2 }), Step("wait", { what = "time", secs = 1 }) },
				ending = { Step("putback", { secs = 2, zoom = "yes" }) },
				rules = { camera = "ignore", fight = "stop", walk = "ignore", zoom = "ignore", ends = "stop" } })
			r:Verdict(ok, "a scene of ours plays (" .. tostring(why) .. ")")
			r:Sleep(2.7)
			r:Log(("the scene: at %.2f"):format(Zoom()))
			local till = GetTime() + 12
			while ns.PlayingCameraScript() and GetTime() < till do r:Sleep(0.25) end
			Settled(r)
			Near(r, IN, "the scene over: back to the indoors distance")
			State(r, "after the scene")
		end },
		{ key = "out", proven = "run 1 (q1417): 4.02 to 11.98 of 11.99, one way", title = "back outside", run = function(r)
			if not Setup(r) or not On(r) then return end
			local me = ns.IndoorCamState()
			if not me.home then r:Skip("not zoomed in indoors: run the steps before") return end
			local want = me.home
			Watch(1)
			r:WaitFor("Walk back out of the building and stop outside. Don't scroll.",
				{ check = function() return not ns.IndoorCamState().inside and "outside" end })
			Settled(r)
			State(r, "outside")
			local w = Watched(r, "out")
			Near(r, want, "back at your distance")
			if home then Near(r, home, "the one you had before the door") end
			r:Verdict(w.back < 0.15, ("one way, no bounce (%.2f back)"):format(w.back))
		end },
		-- (The flight's own slow zoom off: with it on, it pulls back by itself later, and hides a zoom that never came.)
		{ key = "flight", proven = "run 2 (q08bc): 3.99 to 11.98 in the air, one way", title = "a flight from indoors", run = function(r)
			if not Setup(r) then return end
			r:Set("sceneOffIndoors", true)
			r:Set("sceneOffFlight", false)
			r:Set("taxiZoom", false)
			ns.CameraRowsChanged()
			r:Sleep(1)
			local by = Zoom() - HOME
			if by > 0 then CameraZoomIn(by) elseif by < 0 then CameraZoomOut(-by) end
			r:Sleep(3)
			local want = Zoom()
			r:Log(("your distance: %.2f"):format(want))
			if not On(r) then return end
			local me = ns.IndoorCamState()
			if not me.home then
				r:WaitFor("Go to Stormwind's flight master, inside, and stop there. Don't scroll.",
					{ check = function() return ns.IndoorCamState().home and "zoomed in" end })
			end
			Settled(r)
			Near(r, IN, "zoomed in at the flight master")
			State(r, "at the flight master")
			r:WaitFor("Talk to the flight master and take any flight. Don't scroll or turn the camera after.",
				{ check = function() return ns.OnTaxi() and "took off" end })
			local since = GetTime()
			Watch(1)
			r:Sleep(5)
			State(r, "5 s into the flight")
			local w = Watched(r, "flight")
			if ns.PlayerZoomedSince(since) or ns.FlightTakenOver() then
				r:Skip("you moved the camera: the flight camera stood down")
				return
			end
			r:Verdict(ns.activeCam == "flight" and ns.PlayingCameraScript() ~= nil,
				("the flight camera plays (%s)"):format(tostring(ns.activeCam)))
			r:Verdict(math.abs(Zoom() - want) < 0.5,
				("back at your distance in the air: %.2f, yours %.2f"):format(Zoom(), want))
			r:Verdict(w.back < 0.15, ("one way, no bounce (%.2f back)"):format(w.back))
			r:Shot("in the air")
		end },
	},
})
