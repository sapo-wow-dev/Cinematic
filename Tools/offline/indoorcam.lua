-- The Indoors camera (Camera/IndoorCam.lua) through doorways, on the camera sim's stand-in (Tools/camera-sim/world.lua):
--   python -I Tools/offline/run.py Tools/offline/indoorcam.lua [forever|retail] < /dev/null
-- In: it zooms to its distance; out: back to yours, exactly, whatever else moved the zoom meanwhile (a scene, a quest
-- giver's held zoom, a flight, /reload); your own scroll wins; off, it does nothing at all.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local bad, count = 0, 0
local function Ok(name, ok, why)
	count = count + 1
	if not ok then bad = bad + 1 end
	print((ok and "ok   " or "FAIL ") .. name .. (ok and "" or ": " .. tostring(why)))
end

local HOME, IN = 15, 4
-- A world with the camera on (not with on == false), you standing outside, 15 yards out, a while after login.
local function World(on, saved)
	local W = dofile("Tools/camera-sim/world.lua")(client, { frames = { "IndoorCam" }, saved = saved })
	local ns, cam, me = W.ns, W.cam, W.me
	if not saved then
		ns.db.cameraModes = true
		ns.db.sceneOffIndoors = on == false
		ns.db.outsideCineCameras = true -- (CineMode is off here: "fights and CineMode" checks that gate)
		cam.zoom, cam.goal = HOME, HOME
	end
	ns.CameraRowsChanged()
	ns.SyncFeatureLoops()
	function W.Go(indoors, secs)
		me.indoors = indoors
		W.Run(secs or 5)
	end
	local wheel = W.Scroll
	function W.Scroll(yards)
		wheel(yards)
		W.Run(1.5)
	end
	function W.Sends() return cam.byWho.indoor or 0 end
	-- (Nobody keeps moving the zoom, and nothing of ours raised an error.)
	function W.Done(name)
		local errors = {}
		for _, key in ipairs(W.errors) do
			if key:find("IndoorCam") or key:find("CameraScripts") or key:find("QuestCam") then errors[#errors + 1] = key end
		end
		Ok(name .. ": no errors", #errors == 0, table.concat(errors, " / "))
	end
	if not saved then W.Run(4) end
	return W, ns, cam, me
end
local function At(name, cam, yards, slack)
	Ok(name, math.abs(cam.zoom - yards) <= (slack or 0.35), ("at %.2f, not %.2f"):format(cam.zoom, yards))
end

local SCENES = {}
local function Scene(name, fn) SCENES[#SCENES + 1] = { name = name, fn = fn } end

Scene("off to start with", function()
	local W, ns, cam = World(false)
	Ok("off by default", ns.DEFAULTS.sceneOffIndoors == true and ns.DEFAULTS.indoorCamera == "indoor", "defaults")
	W.Go(true)
	At("off: indoors changes nothing", cam, HOME, 0)
	Ok("off: never asks", W.Sends() == 0, W.Sends())
	W.Done("off")
end)

Scene("in and out", function()
	local W, ns, cam = World()
	At("outside: nothing", cam, HOME, 0)
	Ok("the row's on", ns.TriggerSetting("Indoors", "camera") == "indoor", tostring(ns.TriggerSetting("Indoors", "camera")))
	local low, high, last, back = cam.zoom, cam.zoom, cam.zoom, 0
	W.AfterTick = function()
		if cam.zoom > last + 1e-6 then back = back + 1 end
		low, high, last = math.min(low, cam.zoom), math.max(high, cam.zoom), cam.zoom
	end
	W.Go(true)
	At("in: zoomed in", cam, IN)
	Ok("in: one way, no overshoot", back == 0 and low > IN - 0.35 and high <= HOME, ("%d back, %.2f to %.2f"):format(back, low, high))
	W.AfterTick = nil
	local sent = W.Sends()
	W.Run(20)
	Ok("inside: then still", W.Sends() == sent, W.Sends() - sent)
	W.Go(false)
	At("out: your distance back", cam, HOME)
	for _ = 1, 5 do W.Go(true) W.Go(false) end
	At("five more times: no creep", cam, HOME)
	W.Done("in and out")
end)

Scene("doorways", function()
	local W, _, cam = World()
	W.Go(true, 0.3)
	W.Go(false, 4)
	At("a doorway brushed past: nothing", cam, HOME, 0)
	W.Go(true, 1.6) -- (mid zoom in)
	Ok("cut mid zoom", cam.zoom < HOME - 1 and cam.zoom > IN + 1, cam.zoom)
	W.Go(false, 5)
	At("out again mid zoom: home, not where it was cut", cam, HOME)
	W.Go(true, 5)
	W.Go(false, 1.6) -- (mid zoom out)
	W.Go(true, 5)
	At("back in mid zoom out: in", cam, IN)
	W.Go(false, 5)
	At("...and home after", cam, HOME)
	W.Done("doorways")
end)

Scene("already closer", function()
	local W, _, cam = World()
	W.Scroll(-13)
	W.Go(true)
	At("closer than its distance: left alone", cam, 2, 0.01)
	W.Go(false)
	At("...and out", cam, 2, 0.01)
	W.Done("closer")
end)

Scene("your scroll", function()
	local W, _, cam = World()
	W.Go(true)
	W.Scroll(4)
	W.Run(4)
	At("scrolled inside: stays yours", cam, IN + 4)
	W.Go(false)
	At("...and out: no zoom back", cam, IN + 4)
	W.Go(true)
	At("next room: in again", cam, IN)
	W.Go(false)
	At("...and back to the distance you picked", cam, IN + 4)
	W.Go(true, 1.4)
	W.Scroll(3)
	local mine = cam.zoom
	W.Run(5)
	At("scrolled mid zoom: it stops", cam, mine, 0.01)
	W.Done("scroll")
end)

Scene("steering", function()
	local W, _, cam = World()
	W.Move(true)
	W.Press("right", 20)
	W.Go(true)
	At("steering with the mouse through the door: in", cam, IN)
	W.Go(false)
	At("...and out", cam, HOME)
	W.Done("steering")
end)

Scene("fights and CineMode", function()
	local W, ns, cam = World()
	W.Fight(true)
	W.Go(true)
	At("in a fight: doesn't start", cam, HOME, 0)
	W.Fight(false)
	W.Run(15)
	At("the fight over: in", cam, IN)
	W.Fight(true)
	W.Run(5)
	At("a fight inside: stays in", cam, IN)
	W.Go(false)
	At("out in a fight: home", cam, HOME)
	W.Fight(false)
	W.Run(15)
	ns.db.outsideCineCameras = false
	ns.lastCinematic = false
	local held = ns.SceneHeldToCine("Indoors")
	if held then
		W.Go(true)
		At("CineMode off, cameras kept to it: doesn't start", cam, HOME, 0)
	else
		Ok("CineMode off, cameras kept to it: held", false, "not held")
	end
	W.Done("fights")
end)

Scene("a flight", function()
	local W, _, cam = World()
	W.Go(true)
	W.Taxi(true)
	W.Run(3)
	W.Go(true, 6)
	W.Go(false, 6)
	W.Taxi(false)
	W.Run(12)
	At("a flight taken from indoors: home after landing", cam, HOME, 0.6)
	local sent = W.Sends()
	W.Taxi(true)
	W.Run(2)
	W.Go(true, 8)
	Ok("indoors on a flight: nothing", W.Sends() == sent, W.Sends() - sent)
	W.Done("flight")
end)

-- In the air, not only after landing (Stormwind's flight master is indoors: a player flew zoomed in, 2026-12-29).
for _, slow in ipairs({ true, false }) do
	local name = slow and "taking off, slow zoom on" or "taking off, slow zoom off"
	Scene(name, function()
		local W, ns, cam = World()
		ns.db.taxiZoom = slow
		W.Go(true)
		At(name .. ": in at the flight master", cam, IN)
		W.Taxi(true)
		W.Run(4)
		Ok(name .. ": the flight camera plays", ns.PlayingCameraScript() ~= nil and ns.activeCam == "flight", ns.activeCam)
		At(name .. ": your distance 4 s into the flight", cam, HOME)
		W.Go(false, 20)
		if slow then
			Ok(name .. ": then its slow zoom, from your distance", cam.zoom > HOME + 1, cam.zoom)
		else
			At(name .. ": and it stays there", cam, HOME)
		end
		W.Taxi(false)
		W.Run(12)
		At(name .. ": landed at your distance", cam, HOME, 0.6)
		W.Done(name)
	end)
end
Scene("taking off, then your camera", function()
	local W, ns, cam = World()
	ns.db.taxiZoom = false
	W.Go(true)
	W.Taxi(true)
	W.Run(8)
	W.Press("right", 1)
	W.Go(false, 20)
	At("you turn the camera in the air: still your distance", cam, HOME)
	W.Done("flight, your camera")
end)
Scene("taking off after your scroll", function()
	local W, ns, cam = World()
	ns.db.taxiZoom = false
	W.Go(true)
	W.Scroll(4)
	W.Run(4)
	W.Taxi(true)
	W.Run(6)
	At("scrolled at the flight master: that distance in the air", cam, IN + 4)
	W.Done("flight, your scroll")
end)

local function Script(ns, steps)
	return ns.PlayCameraScript({ name = "check", steps = steps, ending = { { k = "putback", secs = 1, zoom = "yes" } } })
end
Scene("a scene inside", function()
	local W, ns, cam = World()
	W.Go(true)
	Script(ns, { { k = "zoom", to = 8, secs = 1 }, { k = "wait", secs = 2 } })
	W.Run(8)
	At("a scene inside: back to the indoors distance", cam, IN)
	W.Go(false)
	At("...and out: home", cam, HOME)
	Script(ns, { { k = "zoom", to = 8, secs = 1 }, { k = "wait", secs = 4 } })
	W.Run(2)
	W.Go(true, 2)
	At("in while a scene plays: waits its turn", cam, 8)
	W.Run(8)
	At("...then in", cam, IN)
	Script(ns, { { k = "zoom", to = 8, secs = 1 }, { k = "wait", secs = 4 } })
	W.Run(2)
	W.Go(false, 10)
	At("out while a scene plays: home once it's over", cam, HOME)
	W.Go(true, 1.4) -- (a scene starting mid zoom in)
	Script(ns, { { k = "zoom", to = 10, secs = 1 }, { k = "wait", secs = 1 } })
	W.Run(8)
	At("a scene cutting the zoom in short: in after it", cam, IN)
	W.Go(false)
	At("...and home, not where it was cut", cam, HOME)
	W.Done("scenes")
end)

for _, on in ipairs({ "walk", "run" }) do
	Scene("the " .. on .. " camera", function()
		local W, ns, cam, me = World()
		me.walkMode = on == "walk"
		W.AutoRun(true)
		ns.PlayCameraScript(ns.FindCameraScript(on))
		W.Run(3)
		Ok(on .. ": playing", ns.PlayingCameraScript() ~= nil, "not playing")
		if not ns.PlayingCameraScript() then return end
		W.Go(true, 8)
		-- (Their own zoom drifts about your distance: up to 4 yards in and 8 out, 1 out at most inside.)
		local far = 0
		W.AfterTick = function() far = math.max(far, cam.zoom) end
		W.Run(30)
		W.AfterTick = nil
		Ok(on .. ": in, while you keep going", far <= IN + 1.35 and cam.zoom >= 0.7, far)
		W.Go(false, 8)
		Ok(on .. ": out, while you keep going", cam.zoom >= HOME - 4.35 and cam.zoom <= HOME + 8.35, cam.zoom)
		W.Go(true, 8)
		ns.EndCameraScript() -- (as its trigger ending does: When it ends plays)
		W.AutoRun(false)
		W.Run(8)
		At(on .. ": stopped inside: in", cam, IN)
		W.Go(false, 8)
		At(on .. ": and home", cam, HOME)
		W.Done(on)
	end)
end

Scene("a quest giver", function()
	local W, ns, cam = World()
	W.Go(true)
	ns.CameraCall("quest", "CameraZoomIn", 2) -- (the talk's own close-up: not you)
	W.Run(1)
	At("the talk's close-up", cam, IN - 2)
	ns.QuestCamHoldZoomOut(IN, 3)
	W.Run(1)
	W.Move(true)
	W.Go(false, 10)
	At("a held zoom back out, then outside: home", cam, HOME)
	W.Done("quest")
end)

-- (The talk outside; you walk in while its zoom back out is still on its way: that's where home is, not where it was passing.)
Scene("a quest giver, then in mid zoom out", function()
	local W, ns, cam = World()
	ns.CameraCall("quest", "CameraZoomIn", HOME - 3)
	W.Run(2)
	ns.QuestCamHoldZoomOut(HOME, 1)
	W.Move(true)
	for _ = 1, 100 do
		if cam.zoom > 5 then break end
		W.Run(0.1)
	end
	Ok("its zoom back out on its way", ns.QuestCamZoomingBack() and cam.zoom < HOME - 2, cam.zoom)
	W.Go(true, 15)
	At("in all the same", cam, IN)
	W.Go(false, 8)
	At("out: home, not where it was passing", cam, HOME)
	W.Done("quest mid zoom out")
end)

Scene("its settings", function()
	local W, ns, cam = World()
	ns.db.indoorCamDistance, ns.db.indoorCamTime, ns.db.indoorCamWait = 7, 5, 0
	W.Go(true, 2.5)
	Ok("a slower zoom takes longer", cam.zoom > 8.5, cam.zoom)
	W.Run(4)
	At("its distance", cam, 7)
	ns.db.indoorCamDistance = 10
	W.Run(7)
	At("its slider moved inside: follows", cam, 10)
	ns.db.sceneOffIndoors = true
	ns.CameraRowsChanged()
	W.Run(8)
	At("switched off inside: home", cam, HOME)
	W.Done("settings")
end)

Scene("loading screens", function()
	local W, ns, cam, me = World()
	W.Go(true)
	W.Fire("PLAYER_LOGOUT")
	local saved = CinematicDB
	local kept = ns.db.indoorZoomBack
	Ok("logged out inside: home kept", kept and math.abs(kept.to - HOME) < 0.35 and kept.inside, "nothing kept")
	local was = cam.zoom
	local W2, ns2, cam2, me2 = World(true, saved)
	cam2.zoom, cam2.goal, me2.indoors = was, was, true
	W2.Run(8)
	At("/reload inside: still in", cam2, IN)
	Ok("/reload: kept once", ns2.db.indoorZoomBack == nil, "still there")
	W2.Go(false)
	At("...and out: home", cam2, HOME)
	W2.Done("reload")
	me.indoors = false
end)

Scene("into a dungeon", function()
	local W, ns, cam = World()
	W.Go(true)
	IsInInstance = function() return true, "party" end
	GetInstanceInfo = function() return "Deadmines", "party", 1, "", 5, 0, false, 36, 5 end
	W.Fire("PLAYER_ENTERING_WORLD", false, false)
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	W.Run(9)
	Ok("dungeons are off", ns.TriggerSetting("Indoors", "camera") ~= "indoor", "on")
	At("from a cave into a dungeon: home", cam, HOME)
	W.Done("dungeon")
end)

local only = arg and arg[2]
for _, scene in ipairs(SCENES) do
	if not only or scene.name:find(only, 1, true) then
		local ok, err = pcall(scene.fn)
		if not ok then Ok(scene.name, false, err) end
	end
end
print(("%s: %d checks, %d failed"):format(client, count, bad))
if bad > 0 then os.exit(1) end
