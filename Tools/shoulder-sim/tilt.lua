-- Shoulder Cam simulator's tilt (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
-- the game's Vertical offset tilt (test_cameraDynamicPitch with its
-- test_cameraDynamicPitchBaseFovPad) as the engine rules measured it on
-- Forever, so the sim gives your height on screen next to the sideways
-- position; a smoothness check (stutter, jump) over a stretch of it; and two
-- runs of its own that sim.lua hands over to:
--
--   python -I Tools/offline/run.py Tools/shoulder-sim/sim.lua camstart <out.json> [ShoulderCam.lua]
--   python -I Tools/offline/run.py Tools/shoulder-sim/sim.lua replay <out.json> <log> [<log>...]
--   python -I Tools/offline/run.py Tools/shoulder-sim/sim.lua camall[-retail][:<camera>] <out.json>
--
-- camall: every camera world.lua can play (M.CAMERAS), each in a fresh world
-- at Vertical offset 100%, 25% and 0, its whole movement and way back: jitter
-- (M.Jitter: turns, stops, roughness) with the tilt against without; fails a
-- camera whose tilt adds more than M.TILT_ROUGH / M.TILT_TURNS or a jump.
-- camstart[-retail][+hundredths]: the real ShoulderCam.lua and the real
-- camera scripts on Tools/camera-sim/world.lua's stand-in game (forever
-- unless -retail): a fresh turn-on, the idle camera (the Stand still
-- trigger's script:afk, CineMode on, as Dev/ShoulderCamTest.lua's camera step
-- plays it) starting and ending, a flight path's pause. +hundredths: the pad
-- written in hundredths, as runs q5c34 and qbef3 had it (the current file
-- with drive.tilt.Pad's * 1000 put back to * 100). A third argument: that
-- ShoulderCam.lua in place of the repo's (git show HEAD:Camera/ShoulderCam.lua).
-- replay: the pad and offset a test log read each frame (the camera step's
-- "(t:pitch/pad/offset/share)" lines) played through the same model.
--
-- The model (rules in Tools/engine/rules/camera-movement.lua):
--   forever.dynamicpitch.write-glide: a write moves nothing the frame it's
--   written, then glides. Fitted to run qf653's frames (pad 0.4 -> 0.2 at 8
--   yards: 37/72/88% at 0.10/0.20/0.30 s; the model 37/72/88%): the shown pad
--   chases the written one at 1/GLIDE_TAU a second, no faster than GLIDE_CAP
--   pad a second (its first 0.15 s ran at a steady ~0.0065 of half the screen
--   a frame). The tilt on/off: 90% by 0.33 s on, 0.20 s off.
--   forever.dynamicpitch.pad-curve: where each pad sits you against the tilt
--   off, per zoom (4, 8, 15 yards), straight lines between, held past the ends.
--   forever.dynamicpitch.zoom-snap: the tilt's part goes by where the zoom is
--   going (the goal) at once; the tilt-off height by where the camera is.
--   forever.dynamicpitch.zoom: the tilt-off height per zoom (pad-curve's "off").
-- Height: share of half the screen's height, + up (the rules' unit).
-- Sideways: share of half the screen's width, as sim.lua's YouOnScreen.
-- NOT modelled: the camera's own pitch (rule forever.dynamicpitch.follows-
-- pitch). It does move you, more or the other way with the tilt on, but runs
-- qdaeb and q89ff (2026-12-11) gave no fit: a plain pitch start jumps in its
-- first frame with the tilt OFF too (up to 1.1 of half the screen at 5 yd),
-- the size doesn't follow the angle, and a move and its way back don't land
-- in the same place. Eased starts, as our cameras start, move ~0.1-0.14 per
-- ~10 deg at 5 yd (tilt off -0.124, pad 0.2 +0.143) and ~0.01-0.04 at 15 yd,
-- one sample each. A turn (yaw) never moved your height (18 traces, tilt off
-- and on, 5 and 15 yd): the sim's no-term is right for turns. Model sizes
-- (Night Elf and Human measured; the pad-curve's tables are theirs), mounts,
-- retail (no rule measured there: the Forever numbers are used), anything
-- the screen does around you (the world turning, CineMode's fade).
-- luacheck: ignore 111 112 113 121 122
local M = {}

M.TICK = 0.02
-- The user's screen in the runs (3440x1440): pixels per half the screen.
M.SCREEN = { w = 3440, h = 1440 }
M.GLIDE_TAU, M.GLIDE_CAP = 0.12, 0.85
-- (The tilt on and off, the same way: qf653's "tilt on" ran at most 0.008 of
-- a 0.137 move a frame (4.7 a second), 90% by 0.33 s; "tilt off" at most
-- 0.014 of 0.140 (8 a second), 90% by 0.20 s. The model: 0.34 s and 0.21 s.)
M.ON_TAU, M.OFF_TAU, M.ON_CAP, M.OFF_CAP = 0.12, 0.08, 4.7, 8
-- forever.dynamicpitch.pad-curve: off height per zoom; drop (hundredths of
-- half the screen, + lower) per zoom and pad.
M.OFF_HEIGHT = { { 4, 0.509 }, { 8, 0.279 }, { 15, 0.180 } }
M.PADS = { 0.1, 0.15, 0.2, 0.3, 0.4, 0.7 }
M.DROP = { { 4, 10.7, 7.1, 3.9, -2.9, -9.5, -12.4 }, { 8, 31.9, 28.7, 25.6, 19.1, 12.5, -5.3 },
	{ 15, 44.6, 41.2, 37.7, 31.1, 24.4, 5.5 } }
-- The checks' numbers. JUMP: a one-tick (0.02 s) move past it is a jump: the
-- smooth split zoom's biggest frame was 0.017 (~0.027 a tick at its frame
-- rate), a whole notch's, which the user called a ladder, 0.109 a frame
-- (forever.dynamicpitch.split-zoom-smooth). STILL: under it (pixels a second
-- on the 1440 screen) a tick counts as not moving; a stop longer than STOP
-- seconds in an ease, with a move of a pixel or more after it, is a stutter.
M.JUMP, M.STILL, M.STOP, M.PIXEL = 0.04, 3, 0.15, 1
-- camall's check: what the tilt may add to Vertical offset 0's height
-- jitter, per camera, during and on the way back. (2026-12-10, after our
-- cameras' zooms were asked every frame and the pad written each frame: at
-- most +4.6 px/s (the Hearthstone's fast zoom in), +3 turns; before, the idle
-- camera's way back +28 px/s and +43 turns.)
M.TILT_ROUGH, M.TILT_TURNS = 5, 3

local function Lerp(rows, x, col)
	col = col or 2
	if x <= rows[1][1] then return rows[1][col] end
	for i = 2, #rows do
		local a, b = rows[i - 1], rows[i]
		if x <= b[1] then return a[col] + (b[col] - a[col]) * (x - a[1]) / (b[1] - a[1]) end
	end
	return rows[#rows][col]
end
function M.OffHeight(zoom) return Lerp(M.OFF_HEIGHT, zoom) end
-- How much lower the pad sits you than the tilt off (share of half the screen).
-- (Past 0.7, the 0.4-0.7 line carried on, as ShoulderCam.lua's drive.tilt.OFF
-- was worked out (0.787 at 15 yards): held flat, the tilt-off pad left a 6 px
-- step as the tilt went off at 12 yards, 2026-12-10.)
function M.Drop(zoom, pad)
	local PADS = M.PADS
	pad = math.max(PADS[1], math.min(1, pad))
	local i = 1
	while i < #PADS - 1 and pad > PADS[i + 1] do i = i + 1 end
	local a = Lerp(M.DROP, zoom, i + 1)
	local b = Lerp(M.DROP, zoom, i + 2)
	return (a + (b - a) * (pad - PADS[i]) / (PADS[i + 1] - PADS[i])) / 100
end

-- One camera's tilt: Step each tick with what's written; returns the height.
function M.New(pad, on)
	return { pad = pad or 0.4, on = on and 1 or 0, wantPad = pad or 0.4, wantOn = on and 1 or 0 }
end
function M.Step(s, dt, pad, on, goal, zoom)
	-- (The glide starts the tick after the write: what was read last tick.
	-- With the tilt all the way off the pad is taken as written, no glide:
	-- run qdaeb/q80c4, the tilt on with a new pad in one frame moved you just
	-- as with that pad there first, both 90% by 0.31 s (rule forever.
	-- dynamicpitch.tilt-and-pad-one-frame; the model glided it from the old
	-- one before, 2026-12-10, and showed a dip the game hasn't).)
	if s.on == 0 then s.pad = s.wantPad end
	local d = s.wantPad - s.pad
	local v = math.max(-M.GLIDE_CAP, math.min(M.GLIDE_CAP, d / M.GLIDE_TAU))
	s.pad = math.abs(v * dt) >= math.abs(d) and s.wantPad or s.pad + v * dt
	local up = s.wantOn > s.on
	local tau, cap = up and M.ON_TAU or M.OFF_TAU, up and M.ON_CAP or M.OFF_CAP
	local dOn = s.wantOn - s.on
	local vOn = math.max(-cap, math.min(cap, dOn / tau))
	s.on = math.abs(vOn * dt) >= math.abs(dOn) and s.wantOn or s.on + vOn * dt
	if math.abs(s.on - s.wantOn) < 1e-4 then s.on = s.wantOn end
	s.wantPad, s.wantOn = pad or s.wantPad, on and 1 or 0
	return M.OffHeight(zoom) - M.Drop(goal, s.pad) * s.on
end
-- The model against run qf653's four measured glides at a still 8 yards
-- (rule forever.dynamicpitch.write-glide): each one's 90% time, measured and
-- the model's; ok within 0.03 s.
M.GLIDES = { { "pad 0.4 -> 0.2", 0.4, true, 0.2, true, 0.32 }, { "pad 0.2 -> 0.4", 0.2, true, 0.4, true, 0.33 },
	{ "tilt off", 0.4, true, 0.4, false, 0.20 }, { "tilt on", 0.4, false, 0.4, true, 0.33 },
	-- (Run q80c4 at 8 yards: the tilt on with pad 0.616 written in the same
	-- frame, from 0.4; and with 0.616 there first.)
	{ "on + pad 1 frame", 0.4, false, 0.616, true, 0.31, "q80c4" }, { "on, pad there", 0.616, false, 0.616, true, 0.31, "q80c4" } }
function M.GlideCheck()
	local out = {}
	for _, g in ipairs(M.GLIDES) do
		local dt = 0.0125 -- (the run's frames)
		local s = M.New(g[2], g[3])
		local y0 = M.Step(s, dt, g[2], g[3], 8, 8)
		local ys = {}
		for i = 1, 120 do ys[i] = M.Step(s, dt, g[4], g[5], 8, 8) end
		local y1 = ys[#ys]
		local at90
		for i, y in ipairs(ys) do
			if not at90 and math.abs(y - y0) >= 0.9 * math.abs(y1 - y0) then at90 = i * dt end
		end
		out[#out + 1] = { name = g[1], measured = g[6], model = at90, ok = at90 and math.abs(at90 - g[6]) <= 0.03,
			run = g[7] or "qf653" }
	end
	return out
end
function M.PrintGlides(out)
	local all = true
	for _, g in ipairs(M.GlideCheck()) do
		all = all and g.ok
		print(("  %s glide %-16s 90%% by %.2f s, the game's %.2f s (run %s)"):format(g.ok and "ok  " or "FAIL", g.name,
			g.model or -1, g.measured, g.run))
		if out then out.checks[#out.checks + 1] = { name = "glide " .. g.name, ok = g.ok,
			detail = ("90%% by %.2f s, the game's %.2f"):format(g.model or -1, g.measured) } end
	end
	return all
end
-- Sideways (sim.lua's YouOnScreen at the user's screen): + right.
function M.Across(offset, zoom, fov)
	local width = math.tan(math.rad((fov or 90) / 2)) * (M.SCREEN.w / M.SCREEN.h) / (16 / 9)
	return offset / (math.max(1.5, zoom) * width)
end

-- The check over rows { t, x, y } from t0 to t1: per axis, the biggest
-- one-tick move (jump), and the stops inside its ease (stutter).
-- (Scan: the biggest tick, the travel, and the first and last moving tick.)
local function Scan(rows, i0, i1, key, half, still)
	local stillPerTick = still / half
	local out = { biggest = 0, biggestAt = nil, stops = 0, longest = 0, longestAt = nil, travel = 0, moves = 0 }
	for i = i0 + 1, i1 do
		local d = math.abs(rows[i][key] - rows[i - 1][key])
		local dt = rows[i].t - rows[i - 1].t
		if d > out.biggest then out.biggest, out.biggestAt = d, rows[i].t end
		out.travel = out.travel + d
		-- (seen: where it's moved a pixel in all: the ease starts there, not
		-- at a first creep under a pixel, run qc39d's pad 0.201.)
		if not out.seen and out.travel * half >= M.PIXEL then out.seen = i end
		if dt > 0 and d / dt >= stillPerTick then
			out.first = out.first or i
			out.last = i
		end
	end
	return out
end
-- Still runs in the ease (first to last, either axis's moves: the sideways
-- slide going while your height waits counts), each followed by a move of
-- a pixel or more of this axis.
local function Axis(rows, out, first, last, key, half, still)
	local stillPerTick = still / half
	out.turns = 0
	-- Turns: the way it moves reversing, a pixel or more each side (the
	-- turn-on's dip and back; a pause's way out turning into its way back).
	if out.first then
		local sign, run, prevRun = 0, 0, 0
		for i = out.first, out.last do
			local d = rows[i][key] - rows[i - 1][key]
			if math.abs(d) * half > 1e-3 then
				local s = d > 0 and 1 or -1
				if s ~= sign then
					if sign ~= 0 then prevRun = run * half >= M.PIXEL and run or 0 end
					if sign ~= 0 then run = 0 end
					sign = s
				end
				run = run + math.abs(d)
				if prevRun > 0 and run * half >= M.PIXEL then
					out.turns, out.turnAt, prevRun = out.turns + 1, out.turnAt or rows[i].t, 0
				end
			end
		end
	end
	if not out.first then return out end
	local i = first
	local lastSign = 0
	while i <= last do
		local d = math.abs(rows[i][key] - rows[i - 1][key])
		local dt = rows[i].t - rows[i - 1].t
		if dt > 0 and d / dt < stillPerTick then
			local from = rows[i - 1].t
			local j = i
			while j <= last and math.abs(rows[j][key] - rows[j - 1][key]) / math.max(1e-9, rows[j].t - rows[j - 1].t) < stillPerTick do
				j = j + 1
			end
			local gap = rows[j - 1].t - from
			-- (The move after it: till the next still tick.)
			local k, moved, after = j, 0, 0
			while k <= last and math.abs(rows[k][key] - rows[k - 1][key]) / math.max(1e-9, rows[k].t - rows[k - 1].t) >= stillPerTick do
				moved = moved + math.abs(rows[k][key] - rows[k - 1][key])
				after = rows[k][key] - rows[k - 1][key]
				k = k + 1
			end
			-- (A stop where it turns round, out and back in, isn't a stutter: a turn.)
			local turning = lastSign ~= 0 and after ~= 0 and (after > 0 and 1 or -1) ~= lastSign
			if gap > out.longest then out.longest, out.longestAt = gap, from end
			if gap > M.STOP and moved * half >= M.PIXEL and not turning then out.stops = out.stops + 1 end
			i = j
		else
			local signed = rows[i][key] - rows[i - 1][key]
			if signed ~= 0 then lastSign = signed > 0 and 1 or -1 end
			out.moves = out.moves + 1
			i = i + 1
		end
	end
	out.from, out.to = rows[first - 1].t, rows[last].t
	return out
end
function M.Smoothness(rows, t0, t1, still)
	local i0, i1
	for i, row in ipairs(rows) do
		if row.t >= t0 and not i0 then i0 = i end
		if row.t <= t1 then i1 = i end
	end
	if not i0 or not i1 or i1 <= i0 then return nil end
	still = still or M.STILL
	local hx, hy = M.SCREEN.w / 2, M.SCREEN.h / 2
	local x, y = Scan(rows, i0, i1, "x", hx, still), Scan(rows, i0, i1, "y", hy, still)
	local first = math.min(x.seen or math.huge, y.seen or math.huge)
	local last = math.max(x.last or -math.huge, y.last or -math.huge)
	if first ~= math.huge then
		Axis(rows, x, first, last, "x", hx, still)
		Axis(rows, y, first, last, "y", hy, still)
	end
	return { x = x, y = y, jump = x.biggest > M.JUMP or y.biggest > M.JUMP, stutter = y.stops > 0 or x.stops > 0 }
end
function M.Describe(r)
	if not r then return "no rows" end
	local function One(a, half)
		return ("biggest tick %.4f (%.1f px), %d stop(s) over %.2f s, longest still %.2f s%s, %d turn(s)%s, moved %.1f px"):format(
			a.biggest, a.biggest * half, a.stops, M.STOP, a.longest, a.longestAt and (" at %.2f"):format(a.longestAt) or "",
			a.turns or 0, a.turnAt and (" at %.2f"):format(a.turnAt) or "", a.travel * half)
	end
	return ("height: %s | sideways: %s"):format(One(r.y, M.SCREEN.h / 2), One(r.x, M.SCREEN.w / 2))
end

-- JSON, as sim.lua's.
local function Encode(v)
	local kind = type(v)
	if kind == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return (("%.5f"):format(v):gsub("0+$", ""):gsub("%.$", ""))
	elseif kind == "string" then
		return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub("[%c]", " ") .. '"'
	elseif kind == "boolean" then
		return tostring(v)
	elseif kind == "table" then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for i = 1, #v do parts[i] = Encode(v[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, val in pairs(v) do parts[#parts + 1] = Encode(tostring(k)) .. ":" .. Encode(val) end
		table.sort(parts)
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end
M.Encode = Encode

-- Prints and keeps one stretch's check. expect: "smooth", "stutter", "jump"
-- or nil (shown only).
local function Report(out, label, r, expect)
	local verdict = not r and "none" or r.jump and "JUMP" or r.stutter and "STUTTER" or "smooth"
	local ok = expect == nil or (expect == "smooth" and verdict == "smooth") or (expect == "stutter" and r and r.stutter)
		or (expect == "jump" and r and r.jump)
	out.checks[#out.checks + 1] = { name = label, verdict = verdict, expect = expect, ok = ok, detail = M.Describe(r) }
	print(("  %s %-34s %-8s %s"):format(expect == nil and "    " or ok and "ok  " or "FAIL", label, verdict, M.Describe(r)))
	return r
end
-- The stop threshold's reach: the longest still gap and stops at 2, 3 and 5 px/s.
local function Reach(rows, t0, t1)
	local parts = {}
	for _, still in ipairs({ 2, 3, 5 }) do
		local r = M.Smoothness(rows, t0, t1, still)
		if r then parts[#parts + 1] = ("%d px/s: %d stop(s), longest %.2f s"):format(still, r.y.stops, r.y.longest) end
	end
	return table.concat(parts, "; ")
end

-- REPLAY: a test log's rows, through the model.
local function OffPadZoom(offPad)
	-- (ShoulderCam.lua's drive.tilt.OFF, read backwards: the zoom that pad was worked out for.)
	local OFF = { { 4, 0.298 }, { 8, 0.616 }, { 15, 0.787 } }
	local rows = {}
	for i, r in ipairs(OFF) do rows[i] = { r[2], r[1] } end
	return Lerp(rows, offPad)
end
local function ParseRows(text)
	local rows = {}
	for t, pitch, pad, offset, share, zoom in text:gmatch("([%d%.%-]+):(%d)/([%d%.]+)/([%d%.%-]+)/([%d%.%-]+)/?z?([%d%.]*)") do
		rows[#rows + 1] = { t = tonumber(t), pitch = pitch == "1", pad = tonumber(pad), offset = tonumber(offset),
			share = tonumber(share), zoom = tonumber(zoom) }
	end
	return rows
end
local function PlayRows(samples, zoom, from)
	-- The written values held from each sample till the next, ticked at TICK.
	local s = M.New(samples[1].pad, samples[1].pitch)
	local offShown = samples[1].offset
	local rows, i = {}, 1
	local t = samples[1].t
	local last = samples[#samples].t + 1.0
	while t <= last do
		while samples[i + 1] and samples[i + 1].t <= t do i = i + 1 end
		local row = samples[i]
		local z = row.zoom or zoom
		local y = M.Step(s, M.TICK, row.pad, row.pitch, z, z)
		offShown = offShown + (row.offset - offShown) * math.min(1, M.TICK * 12)
		rows[#rows + 1] = { t = t - from, x = M.Across(offShown, z), y = y, pad = row.pad, shown = s.pad }
		t = t + M.TICK
	end
	return rows
end
function M.Replay(outPath, logs)
	local out = { variant = "replay", checks = {}, runs = {} }
	M.PrintGlides(out)
	for _, path in ipairs(logs) do
		local f = assert(io.open(path, "rb"))
		local text = f:read("*a")
		f:close()
		local id = path:match("testQueue_(q%x+)") or path
		local n = 0
		for line in text:gmatch("[^\n]+") do
			local startAt = line:match("the idle camera from ([%d%.]+) s")
			local done = line:find("camera done %(t:")
			if startAt or done then
				local samples = ParseRows(line:match("%(t:[^)]*%): (.*)$") or "")
				if #samples > 2 then
					n = n + 1
					-- (The zoom: the rows' own (/z), else the one the verdict's off pad was worked out for.)
					local offPad = tonumber(text:match("off pad ([%d%.]+)")) or 0.616
					local zoom = samples[1].zoom or OffPadZoom(offPad)
					local from = startAt and tonumber(startAt) or 0
					local rows = PlayRows(samples, zoom, from)
					local label = ("%s %s #%d (zoom %.2f)"):format(id, startAt and "start" or "end", n, zoom)
					local r = M.Smoothness(rows, 0, rows[#rows].t)
					-- (What the runs say: the hundredths' start was "small steps"
					-- (qbef3); the thousandths' start had no stutter to find.)
					local fine = (line:match("%(t:[^)]*%): (.*)$") or ""):find("/0%.%d%d%d/") ~= nil
					Report(out, label, r, startAt and (fine and "smooth" or "stutter") or nil)
					print("       stop threshold: " .. Reach(rows, 0, rows[#rows].t))
					-- (The pad's writes: how far apart and how big.)
					local writes, prev = {}, samples[1].pad
					for _, smp in ipairs(samples) do
						if smp.pad ~= prev then
							writes[#writes + 1] = ("%.2f:%+.3f"):format(smp.t - from, smp.pad - prev)
							prev = smp.pad
						end
					end
					print("       pad writes seen (t:step): " .. table.concat(writes, " "))
					out.runs[#out.runs + 1] = { label = label, check = out.checks[#out.checks], rows = rows }
				end
			end
		end
	end
	local file = assert(io.open(outPath, "wb"))
	file:write(Encode(out))
	file:close()
end

-- CAMSTART: the real cameras on world.lua's stand-in.
-- A world.lua stand-in game with the Shoulder Cam on (Vertical offset at
-- height), recording your place on screen each tick: ctx.rows.
function M.World(client, hundredths, swapFile, height)
	local W = dofile("Tools/camera-sim/world.lua")(client, swapFile and { files = { ["Camera/ShoulderCam.lua"] = swapFile } } or nil)
	local ns, cam, cvars = W.ns, W.cam, W.cvars
	-- (Yours before Shoulder Cam: the game's defaults, as run q5c34's start read them.)
	cvars.test_cameraOverShoulder, cvars.test_cameraDynamicPitch = "0.000000", "0"
	cvars.test_cameraDynamicPitchBaseFovPad, cvars.CameraKeepCharacterCentered = "0.400000", "1"
	cvars.CameraReduceUnexpectedMovement, cvars.cameraFov = "1", "90"
	GameEvent = GameEvent or { UnregisterInternalEvent = function() end }
	-- (world.lua's stub said yes to UnitIsUnit("target", "player"): Shoulder Cam paused "yourself".)
	UnitIsUnit = function(a, b) return a == b end
	local db = ns.db
	db.cameraModes = true
	db.shoulderCamNoticed = true
	-- (On out of CineMode too, as the runs had it: the test's turn-on is out of CineMode.)
	db.outsideCineShoulder, db.outsideCineCameras = true, true
	db.shoulderCamAlways = true
	db.shoulderCamHeight = height or 1
	db.shoulderCamAllowAFK = false
	db.idleOrbitDelay = 120
	db.eventStillCamera = "none"
	if hundredths then
		local tilt = assert(ns.ShoulderTilt, "no ns.ShoulderTilt")
		local words = {}
		tilt.Pad = function(vertical, k, zoom)
			local want = 0.4 - 0.2 * math.min(1, vertical)
			local off = tilt.OffPad(zoom)
			local n = math.floor((off + (want - off) * math.max(0, math.min(1, k))) * 100 + 0.5)
			words[n] = words[n] or ("%.2f"):format(n / 100)
			return words[n]
		end
	end
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	-- (The runs' zoom: run q942a read 8.71.)
	cam.zoom, cam.goal = 8.71, 8.71

	local s = M.New(0.4, false)
	local offShown = 0
	local rows, parts = {}, {}
	local t0 = W.now
	local function Part(label) parts[#parts + 1] = { t = W.now - t0, label = label } print(("%6.2f %s"):format(W.now - t0, label)) end
	W.AfterTick = function()
		local pad = tonumber(cvars.test_cameraDynamicPitchBaseFovPad) or 0.4
		local on = (tonumber(cvars.test_cameraDynamicPitch) or 0) ~= 0
		local y = M.Step(s, W.TICK, pad, on, cam.goal, cam.zoom)
		local want = tonumber(cvars.test_cameraOverShoulder) or 0
		if cvars.CameraKeepCharacterCentered == "1" or cvars.CameraReduceUnexpectedMovement == "1" then want = 0 end
		offShown = offShown + (want - offShown) * math.min(1, W.TICK * 12)
		local camera
		if ns.ActiveEvent then camera = select(2, ns.ActiveEvent()) end
		rows[#rows + 1] = { t = W.now - t0, x = M.Across(offShown, cam.zoom), y = y, pad = pad, on = on and 1 or 0,
			shownPad = s.pad, offset = tonumber(cvars.test_cameraOverShoulder) or 0, zoom = cam.zoom, goal = cam.goal,
			yaw = cam.yawRate * (tonumber(cvars.cameraYawMoveSpeed) or 0),
			pitch = cam.pitchRate * (tonumber(cvars.cameraPitchMoveSpeed) or 0),
			share = ns.ShoulderBlendShare and ns.ShoulderBlendShare() or -1, camera = camera }
	end
	local function Apply() if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end end
	return { W = W, ns = ns, cam = cam, cvars = cvars, db = db, rows = rows, parts = parts, Part = Part, Apply = Apply,
		t0 = t0 }
end

-- Jitter over a stretch: Smoothness's numbers (biggest tick, stops, turns)
-- and roughness: per axis, how much the per-tick move changes, summed, in
-- pixels a second (a steady slide or stillness 0; each stop-start, notch or
-- reversal adds to it).
function M.Jitter(rows, t0, t1)
	local r = M.Smoothness(rows, t0, t1)
	if not r then return nil end
	for _, axis in ipairs({ { "x", M.SCREEN.w / 2 }, { "y", M.SCREEN.h / 2 } }) do
		local key, half = axis[1], axis[2]
		local rough, prev, n = 0, nil, 0
		for i = 2, #rows do
			if rows[i].t >= t0 and rows[i].t <= t1 then
				local d = rows[i][key] - rows[i - 1][key]
				if prev then rough = rough + math.abs(d - prev) * half end
				prev, n = d, n + 1
			end
		end
		r[key].rough = rough / math.max(1e-9, t1 - t0)
	end
	return r
end
local function JitterLine(r)
	if not r then return "no rows" end
	local function One(a, half)
		return ("biggest %4.1f px, %d turn(s), %d stop(s), rough %5.1f px/s"):format(a.biggest * half, a.turns or 0, a.stops,
			a.rough or 0)
	end
	return ("height %s | sideways %s"):format(One(r.y, M.SCREEN.h / 2), One(r.x, M.SCREEN.w / 2))
end

-- CAMALL: each camera world.lua can play (camera-sim's triggers), its whole
-- movement and the way back, at Vertical offset 100%, 25% (the default) and
-- 0, so a difference is the tilt's. Your sideways place doesn't depend on
-- the camera's turn or tilt here (an orbit round you); your height follows
-- its zoom (the tilt's part at once, by the goal). Not modelled: how the
-- camera's own pitch moves you (no fit yet, see the top); a turn doesn't.
M.CAMERAS = {
	{ name = "AFK", log = "AFK camera", secs = 30, start = function(W) W.AFK(true) end, stop = function(W) W.AFK(false) end },
	{ name = "Vista (/sit)", log = "Vista camera", secs = 25, start = function(W) W.Emote("SIT") end,
		stop = function(W) W.Move(true) W.Run(0.3) W.Move(false) end },
	{ name = "Fish", log = "Fish camera", secs = 15, start = function(W) W.Cast(7620, 20, true) end,
		-- (A cast's end keeps it, for the recast: walking off ends it.)
		stop = function(W) W.CastEnd("stop") W.Move(true) W.Run(0.3) W.Move(false) end },
	{ name = "Tele (Hearthstone)", log = "Tele camera", secs = 10, start = function(W) W.Cast(8690, 10) end,
		stop = function(W) W.CastEnd("done") end },
	{ name = "Flight", log = "Flight camera", secs = 40, start = function(W) W.Taxi(true) end,
		stop = function(W) W.Taxi(false) end },
	{ name = "Quest", log = "Quest camera", secs = 10, start = function(W) W.Quest("QUEST_DETAIL") end,
		stop = function(W) W.Quest("accept") end },
	{ name = "Death (cuts by design)", log = "Death camera", secs = 20, cuts = true,
		start = function(W) W.me.dead = true W.Fire("PLAYER_DEAD") end,
		stop = function(W) W.me.dead = false W.Fire("PLAYER_ALIVE") W.Fire("PLAYER_UNGHOST") end },
}
function M.Camall(variant, outPath)
	local client = variant:find("%-retail") and "retail" or "forever"
	local only = variant:match(":(.+)$")
	local out = { variant = variant, client = client, checks = {}, cameras = {} }
	M.PrintGlides(out)
	local HEIGHTS = { 1, 0.25, 0 }
	local results = {}
	-- (A fresh world for each camera at each height: one that doesn't end
	-- as asked can't spill into the next.)
	for _, c in ipairs(M.CAMERAS) do
		if not only or c.name:lower():find(only:lower(), 1, true) then
			for _, height in ipairs(HEIGHTS) do
				local ctx = M.World(client, false, nil, height)
				local W, db, rows, Part = ctx.W, ctx.db, ctx.rows, ctx.Part
				db.questCamNotDaily = false -- (as camera-sim: the stand-in can't say what's a daily)
				if ctx.ns.CameraRowsChanged then ctx.ns.CameraRowsChanged() end
				db.shoulderCam = true
				ctx.Apply()
				W.Run(6)
				local seen = 0
				for _, line in ipairs(W.log) do if line.text:find("camera script " .. c.log .. " started", 1, true) then seen = seen + 1 end end
				Part(c.name)
				local asked = rows[#rows].t
				c.start(W)
				local startAt
				for _ = 1, math.floor(10 / W.TICK) do
					W.Tick()
					local n = 0
					for _, line in ipairs(W.log) do if line.text:find("camera script " .. c.log .. " started", 1, true) then n = n + 1 end end
					if n > seen then startAt = rows[#rows].t break end
				end
				W.Run(c.secs)
				local endAt = rows[#rows].t
				c.stop(W)
				W.Run(8)
				local key = c.name
				results[key] = results[key] or {}
				-- (Still playing when the 8 s back were over: its end wasn't seen.)
				local still = W.ns.PlayingCameraScript and W.ns.PlayingCameraScript()
				results[key][height] = { started = startAt and (startAt - asked) or nil, ended = not still,
					during = M.Jitter(rows, startAt or asked, endAt), back = M.Jitter(rows, endAt, endAt + 8) }
				-- (Our zoom asked only in fiftieths with the tilt on: the game lands
				-- others off (rule forever.camera.zoom-ask-fiftieths, run qdaeb).)
				if height > 0 then
					local off = W.cam.offGrid or 0
					local name = ("Zoom asked in fiftieths: %s at %d%%"):format(c.name, height * 100)
					out.checks[#out.checks + 1] = { name = name, ok = off == 0, detail = ("%d ask(s) off them"):format(off) }
					if off > 0 then print(("  FAIL %s: %d ask(s) off them"):format(name, off)) end
				end
				-- (One camera picked (camall:<name>): its rows kept, per height, every tick.)
				if only then
					local kept = {}
					for _, r in ipairs(rows) do
						kept[#kept + 1] = { r.t, r.x, r.y, r.pad, r.on, r.shownPad, r.offset, r.zoom, r.goal, r.yaw, r.pitch, r.share }
					end
					out["rows" .. tostring(height)] = kept
					out.parts = ctx.parts
				end
				for _, e in ipairs(W.errors) do
					if e:find("Camera") or e:find("Shoulder") or e:find("Director") then
						out.checks[#out.checks + 1] = { name = "No errors in the camera files", ok = false, detail = e }
						print("  error: " .. e)
					end
				end
			end
		end
	end
	-- The table: each camera, each height.
	for _, c in ipairs(M.CAMERAS) do
		local per = results[c.name]
		if per then
			print(("%s%s"):format(c.name, per[1] and per[1].started and (" (started %.1f s after its trigger)"):format(per[1].started)
				or " (never started: the numbers are the trigger's stretch)"))
			local cam = { name = c.name }
			for _, height in ipairs(HEIGHTS) do
				local p = per[height]
				print(("  %3d%% during: %s"):format(height * 100, JitterLine(p.during)))
				print(("       back:   %s%s"):format(JitterLine(p.back), p.ended and "" or " (still playing: its end not seen)"))
				cam[tostring(height)] = { started = p.started, during = p.during, back = p.back }
			end
			-- (More jitter with the tilt on: the height's roughness, turns or
			-- stops past the 0's, by more than noise: 0.5 px/s, or any.)
			local on, off = per[1] and per[1].during, per[0] and per[0].during
			if on and off then
				local more = on.y.rough > off.y.rough + 0.5 or (on.y.turns or 0) > (off.y.turns or 0) or on.y.stops > off.y.stops
				cam.tiltAddsJitter = more
				print(("  -> with the tilt (100%%) vs none: height rough %.1f vs %.1f px/s, turns %d vs %d, stops %d vs %d: %s"):format(
					on.y.rough, off.y.rough, on.y.turns or 0, off.y.turns or 0, on.y.stops, off.y.stops,
					more and "MORE jitter with the tilt" or "no more jitter"))
			end
			-- The check: the tilt adds at most TILT_ROUGH px/s of the height's
			-- roughness and TILT_TURNS reversals to the 0's, and no tick past
			-- JUMP (the death camera's cut aside, by design), during and back.
			for _, height in ipairs({ 1, 0.25 }) do
				for _, part in ipairs({ "during", "back" }) do
					local a, b = per[height] and per[height][part], per[0] and per[0][part]
					if a and b and (part == "during" or per[height].ended) then
						local half = M.SCREEN.h / 2
						local ok = a.y.rough <= b.y.rough + M.TILT_ROUGH and (a.y.turns or 0) <= (b.y.turns or 0) + M.TILT_TURNS
							and (a.y.biggest <= M.JUMP or (c.cuts and part == "during"))
						local detail = ("rough %.1f vs %.1f px/s, turns %d vs %d, biggest %.1f vs %.1f px"):format(a.y.rough,
							b.y.rough, a.y.turns or 0, b.y.turns or 0, a.y.biggest * half, b.y.biggest * half)
						local name = ("Tilt adds no jitter: %s %s at %d%%"):format(c.name, part, height * 100)
						out.checks[#out.checks + 1] = { name = name, ok = ok, detail = detail }
						print(("  %s %s: %s"):format(ok and "ok  " or "FAIL", name, detail))
					end
				end
			end
			out.cameras[#out.cameras + 1] = cam
		end
	end
	local file = assert(io.open(outPath or ("shoulder-sim-" .. variant .. ".json"), "wb"))
	file:write(Encode(out))
	file:close()
end

function M.Camstart(variant, outPath, swapFile)
	local client = variant:find("%-retail") and "retail" or "forever"
	local hundredths = variant:find("%+hundredths") ~= nil
	local ctx = M.World(client, hundredths, swapFile, 1)
	local W, ns, db, rows, parts, Part, Apply, t0 = ctx.W, ctx.ns, ctx.db, ctx.rows, ctx.parts, ctx.Part, ctx.Apply, ctx.t0

	-- A fresh turn-on.
	db.shoulderCam = false
	Apply()
	W.Run(1)
	local onAt = W.now - t0
	Part("Turned on")
	db.shoulderCam = true
	Apply()
	W.Run(6)
	-- The idle camera: CineMode on, the Stand still trigger's camera, 3 s still.
	Part("Stand still's idle camera set (3 s), CineMode on")
	db.idleOrbitDelay = 3
	db.eventStillCamera = "afk"
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	if ns.DirectorSettingsChanged then ns.DirectorSettingsChanged() end
	local startAt
	for _ = 1, math.floor(15 / W.TICK) do
		W.Tick()
		if rows[#rows].camera then startAt = rows[#rows].t break end
	end
	if startAt then Part("The idle camera starts (" .. tostring(rows[#rows].camera) .. ")") else Part("The idle camera never started") end
	W.Run(5)
	-- Its end, as the camera step ends it: CineMode off, the script stopped.
	local endAt = W.now - t0
	Part("The idle camera ends (CineMode off, stopped)")
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	if ns.StopCameraScript then ns.StopCameraScript() end
	db.eventStillCamera = "none"
	db.idleOrbitDelay = 120
	if ns.CameraRowsChanged then ns.CameraRowsChanged() end
	W.Run(6)
	-- A flight path.
	local flyAt = W.now - t0
	Part("Flight path")
	W.Taxi(true)
	W.Run(5)
	local landAt = W.now - t0
	Part("Landed")
	W.Taxi(false)
	W.Run(6)

	print(("camstart (%s%s%s): %d rows"):format(client, hundredths and ", pad in hundredths" or "",
		swapFile and (", " .. swapFile) or "", #rows))
	local out = { variant = variant, client = client, hundredths = hundredths, parts = parts, checks = {},
		errors = W.errors, columns = { "t", "x", "y", "pad", "on", "shownPad", "offset", "zoom", "goal", "yaw", "pitch", "share" } }
	M.PrintGlides(out)
	-- Where the idle camera's own moves start: the first turn, tilt and zoom sent.
	if startAt then
		local firstYaw, firstPitch, firstZoom
		for _, row in ipairs(rows) do
			if row.t >= startAt - 0.5 then
				if not firstYaw and row.yaw ~= 0 then firstYaw = row.t end
				if not firstPitch and row.pitch ~= 0 then firstPitch = row.t end
				if not firstZoom and math.abs(row.goal - 8.71) > 1e-3 then firstZoom = row.t end
			end
		end
		local function Rel(v) return v and ("%+.2f s"):format(v - startAt) or "none" end
		print(("  the idle camera's own moves after it starts: turn %s, tilt %s, zoom asked %s"):format(Rel(firstYaw),
			Rel(firstPitch), Rel(firstZoom)))
		out.cameraMoves = { yaw = firstYaw, pitch = firstPitch, zoom = firstZoom, start = startAt }
	end
	-- What each version should show (the runs' word for it): the current file
	-- smooth; the pad in hundredths "small steps" (qbef3) at the start, and
	-- the replays' stops at the end too; another file (HEAD's cut, which the
	-- user called "not smooth" as a camera started): shown only.
	local expect = swapFile and {} or hundredths and { start = "stutter", ending = "stutter" }
		or { start = "smooth", ending = "smooth" }
	Report(out, "turn-on", M.Smoothness(rows, onAt, onAt + 6), "smooth")
	if startAt then
		local r = Report(out, "the idle camera's start", M.Smoothness(rows, startAt - 0.3, endAt), expect.start)
		print("       stop threshold: " .. Reach(rows, startAt - 0.3, endAt))
		out.start = r
	else
		out.checks[#out.checks + 1] = { name = "the idle camera's start", ok = false, detail = "never started" }
		print("  FAIL the idle camera never started")
	end
	Report(out, "the idle camera's end", M.Smoothness(rows, endAt, endAt + 6), expect.ending)
	print("       stop threshold: " .. Reach(rows, endAt, endAt + 6))
	Report(out, "flight path pause", M.Smoothness(rows, flyAt, landAt), nil)
	Report(out, "flight path back in", M.Smoothness(rows, landAt, landAt + 6), nil)
	-- (Errors in the camera files fail the run; others are world.lua's
	-- stand-in falling short for a file it doesn't play, listed only:
	-- Layouts.lua and TimeOfDay.lua's timers, 2026-12-10.)
	local errors = 0
	for _, key in ipairs(W.errors) do
		local ours = key:find("Camera") or key:find("Shoulder") or key:find("Director") or key:find("^OnUpdate")
		if ours then errors = errors + 1 end
		print(("  %s: %s"):format(ours and "error" or "stand-in error (not counted)", key))
	end
	out.checks[#out.checks + 1] = { name = "No errors in the camera files", ok = errors == 0, detail = errors .. " kinds" }
	-- (The rows, every second one: 0.04 s apart.)
	local kept = {}
	for i = 1, #rows, 2 do
		local r = rows[i]
		kept[#kept + 1] = { r.t, r.x, r.y, r.pad, r.on, r.shownPad, r.offset, r.zoom, r.goal, r.yaw, r.pitch, r.share }
	end
	out.samples = kept
	local file = assert(io.open(outPath or ("shoulder-sim-" .. variant .. ".json"), "wb"))
	file:write(Encode(out))
	file:close()
	local failed = 0
	for _, c in ipairs(out.checks) do if c.ok == false then failed = failed + 1 end end
	print(("%d check(s) failed"):format(failed))
end

return M
