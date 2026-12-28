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

-- More lost on the way than the yard it asks again (Forever, run q6c4c 2026-12-26: 37.24 back to 8.03 ended at 9.68 and gave
-- up there): the way in goes on to its goal, eased, never past it. The way out as before: nothing more asked.
for _, smooth in ipairs({ false, true }) do
	for _, case in ipairs({ { 39, 8, 1.7 }, { 39, 8, 5 }, { 8, 39, 1.7 } }) do
		local from, to, lost = case[1], case[2], case[3]
		local W = dofile("Tools/camera-sim/world.lua")(client)
		local ns, cam = W.ns, W.cam
		ns.db.cameraModes = true
		if ns.CameraRowsChanged then ns.CameraRowsChanged() end
		cam.zoom, cam.goal = from, from
		ns.SmoothZoomOn = function() return smooth end
		local call, left, asked = ns.CameraCall, lost, 0
		ns.CameraCall = function(who, name, amount, ...)
			if name == "CameraZoomIn" or name == "CameraZoomOut" then
				if asked > 10 and left > 0 then -- (mid-way: this much of what's asked goes nowhere)
					local gone = math.min(left, amount)
					left, amount = left - gone, amount - gone
				end
				asked = asked + amount
				if amount <= 0 then return true end
			end
			return call(who, name, amount, ...)
		end
		assert(ns.PlayCameraScript({ name = "land", steps = { { k = "zoom", to = to, secs = 1.5 } } }))
		local past = 0
		for _ = 1, 80 do
			W.Run(0.1)
			past = math.max(past, to < from and to - cam.zoom or cam.zoom - to)
		end
		local off = cam.zoom - to
		local ok = past < 0.1 and (to > from or math.abs(off) < 0.06)
		if not ok then fails = fails + 1 end
		print(("%s smooth %s, %.1f yd lost: %d to %d ends %+.3f, past it by %.3f at most"):format(ok and "PASS" or "FAIL",
			smooth and "on" or "off", lost, from, to, off, past))
	end
end

-- Many small asks each losing a little (Forever, run qcb4b 2026-12-27: 154 asks, one a frame, came 1.9 yards short of 33.8: it
-- stood still at 6.1 for half a second, then went on, and the way back out ended 1.4 short). In and out at any frame rate: there
-- by the path's end, never standing still on the way, never past it.
-- (And a share of what's asked, as run q7deb the same day: 0.2 to 0.26 yards a tenth of a second at full speed, 6 to 8 in a
-- hundred, evenly or in bursts. More than the fixed step above, it was taken for a camera lagging and left out.)
for _, case in ipairs({ { 38, 4.2 }, { 15, 4.2 }, { 4.2, 38 }, { 4.2, 15 }, { 38, 4.2, "share" }, { 4.2, 38, "share" },
	{ 38, 4.2, "bursts" }, { 4.2, 38, "bursts" } }) do
	for _, fps in ipairs(case[3] and { 80, 144 } or { 30, 60, 144 }) do
		local from, to, kind = case[1], case[2], case[3]
		local W = dofile("Tools/camera-sim/world.lua")(client, { tick = 1 / fps })
		local ns, cam = W.ns, W.cam
		ns.db.cameraModes = true
		if ns.CameraRowsChanged then ns.CameraRowsChanged() end
		cam.zoom, cam.goal = from, from
		local call, n = ns.CameraCall, 0
		ns.CameraCall = function(who, name, amount, ...)
			if name == "CameraZoomIn" or name == "CameraZoomOut" then
				n = n + 1
				if kind == "share" then
					amount = amount * 0.935
				elseif kind == "bursts" then
					amount = math.floor(W.now * 10) % 2 == 0 and amount * 0.88 or amount
				elseif n % 5 < 3 and amount > 0.03 then
					amount = amount - 0.02 -- (three in five land a fiftieth short)
				end
			end
			return call(who, name, amount, ...)
		end
		assert(ns.PlayCameraScript({ name = "land", steps = { { k = "zoom", to = to, secs = 1.5 } } }))
		local start, past, still, stood, last, atEnd = W.now, 0, 0, 0, cam.zoom, nil
		while W.now - start < 6 do
			W.Tick()
			past = math.max(past, to < from and to - cam.zoom or cam.zoom - to)
			local gone = math.abs(cam.zoom - from) / math.abs(to - from)
			still = (math.abs(cam.zoom - last) < 0.001 and gone > 0.05 and math.abs(cam.zoom - to) > 0.1) and still + 1 / fps or 0
			stood, last = math.max(stood, still), cam.zoom
			if not atEnd and W.now - start >= 1.8 then atEnd = cam.zoom - to end
		end
		local off = cam.zoom - to
		local ok = math.abs(off) < 0.06 and past < 0.1 and stood < 0.15 and math.abs(atEnd) < 0.1 -- (1.8 s: the path and its last looks over)
		if not ok then fails = fails + 1 end
		print(("%s asks landing short%s, %d fps, %.1f to %.1f: ends %+.2f, %+.2f at 1.8 s, stood still %.2f s, past it by %.2f"):format(
			ok and "PASS" or "FAIL", kind and " (" .. kind .. ")" or "", fps, from, to, off, atEnd, stood, past))
	end
end

-- Cinematic turned off mid-scene, on a way in from past where it began: back where it began, and left there (the look after
-- a zoom in, ZoomGuard.lua's WatchZoomIn, asked it back out to the scene's goal 2 seconds later. Release audit 2026-12-27).
do
	local W = dofile("Tools/camera-sim/world.lua")(client)
	local ns, cam = W.ns, W.cam
	ns.db.cameraModes = true
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	cam.zoom, cam.goal = 10, 10
	assert(ns.PlayCameraScript({ name = "off", steps = { { k = "zoom", to = 30, secs = 1 }, { k = "zoom", to = 20, secs = 3 },
		{ k = "wait", what = "time", secs = 60 } }, ending = { { k = "putback", secs = 1, zoom = "yes" } } }))
	W.Run(3.2)
	local midway = cam.zoom
	ns.db.enabled = false
	W.Run(6)
	local ok = midway > 20.5 and math.abs(cam.zoom - 10) < 0.1
	if not ok then fails = fails + 1 end
	print(("%s Cinematic off mid-scene at %.1f: 6 s on at %.2f, began at 10"):format(ok and "PASS" or "FAIL", midway, cam.zoom))
end

if fails > 0 then print(fails .. " check(s) failed") os.exit(1) end
print("ALL PASS")
