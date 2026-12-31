-- Taking off with a Flight camera script of yours, the Indoors camera on (Camera/CameraScripts.lua's ns.CameraScriptHome; the
-- audit kit's matrix, card Tools/audits/2026-12-31-flight-script-zoom.md):
--   python -I Tools/offline/run.py Tools/offline/flightscriptzoommatrix.lua [forever|retail] < /dev/null
-- from: an indoor flight master (zoomed in to 4 yards) or one outside. script: opens with a zoom to a set distance, with one from
-- your distance, or has none. Each cell: the camera's distance 6 seconds into the flight, 10 more on, and landed.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local HOME = 15
local FIRST = { set = { k = "zoom", to = 22, secs = 1 }, yours = { k = "zoom", to = 5, secs = 1, of = "yours" } }
dofile("Tools/offline/matrix.lua").Run({
	name = "flight-script-zoom",
	fixed = { client = client },
	dims = { { "from", { "inside", "outside" } }, { "script", { "set", "yours", "nozoom" } } },
	cell = function(c)
		local W = dofile("Tools/camera-sim/world.lua")(client, { frames = { "IndoorCam" } })
		local ns, cam, me = W.ns, W.cam, W.me
		ns.db.cameraModes, ns.db.sceneOffIndoors, ns.db.outsideCineCameras = true, false, true
		ns.db.cameraAuto, ns.db.cameraScriptsPage, ns.db.cameraRows["Flight.always"] = true, true, true -- (yours play at all)
		cam.zoom, cam.goal = HOME, HOME
		local steps = { { k = "wait", secs = 60 } }
		if FIRST[c.script] then table.insert(steps, 1, FIRST[c.script]) end
		local script = ns.AddCameraScript({ name = "check", steps = steps,
			ending = { { k = "putback", secs = 1, zoom = "yes" } } }, "My flight")
		ns.SetCameraRowValue("Flight", "camera", "script:" .. script.id)
		ns.CameraRowsChanged()
		ns.SyncFeatureLoops()
		W.Run(4)
		me.indoors = c.from == "inside"
		W.Run(5)
		W.Taxi(true)
		W.Run(6)
		local playing = ns.PlayingCameraScript()
		if not (playing and playing.name == "My flight") then return "your script isn't playing" end
		local out = { math.floor(cam.zoom + 0.5) }
		me.indoors = false
		W.Run(10)
		out[2] = math.floor(cam.zoom + 0.5)
		W.Taxi(false)
		W.Run(12)
		out[3] = math.floor(cam.zoom + 0.5)
		return table.concat(out, ", ")
	end,
	pins = { { "script=set", "22, 22, 15" }, { "script=yours", "20, 20, 15" }, { "script=nozoom", "15, 15, 15" } },
})
