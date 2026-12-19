-- A camera script's zoom lands where it was asked when the game's zoom asks
-- come up short (rule forever.camera.zoom-ask-fiftieths: 0.05 went 0.04,
-- 0.15 went 0.14), so going out and back doesn't leave the camera farther out
-- each time (Quick Cams, runs q603d and q2b43: +0.1 to 0.2 a long zoom).
--   python -I Tools/offline/run.py Tools/offline/zoomland.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local fails = 0

for _, smooth in ipairs({ false, true }) do
	local W = dofile("Tools/camera-sim/world.lua")(client)
	local ns, cam = W.ns, W.cam
	ns.db.cameraModes = true
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	cam.zoom, cam.goal = 7, 7
	ns.SmoothZoomOn = function() return smooth end
	local call = ns.CameraCall
	ns.CameraCall = function(who, name, amount, ...)
		if name == "CameraZoomIn" or name == "CameraZoomOut" then
			-- (Every ask that isn't a whole fiftieth loses up to the next one down.)
			amount = math.floor(amount / 0.02 + 1e-6) * 0.02
		end
		return call(who, name, amount, ...)
	end
	local function Play(to, secs)
		assert(ns.PlayCameraScript({ name = "land", steps = { { k = "zoom", to = to, secs = secs } } }))
		W.Run(secs + 6)
	end
	for _, leg in ipairs({ { 39, 1.5 }, { 7, 1 }, { 39, 6 }, { 7, 1.5 } }) do
		Play(leg[1], leg[2])
		local off = cam.zoom - leg[1]
		local ok = math.abs(off) < 0.025
		if not ok then fails = fails + 1 end
		print(("%s smooth %s: to %d in %s s, ends %.3f (%+.3f)"):format(ok and "PASS" or "FAIL",
			smooth and "on" or "off", leg[1], tostring(leg[2]), cam.zoom, off))
	end
end

if fails > 0 then print(fails .. " check(s) failed") os.exit(1) end
print("ALL PASS")
