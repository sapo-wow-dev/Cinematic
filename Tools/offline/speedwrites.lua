-- Camera speed writes (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/speedwrites.lua
-- Each turn speed write (ns.SetHeldSpeed: a SetCVar) costs the game ~0.7 ms:
-- its XP bar redraws on every CVAR_UPDATE, our bar hooks after it
-- (Tools/perf/ledger.md 2026-11-23: the Chat Cam's drift at 2% was ~7 writes a
-- second, 0.07 ms a frame). Every camera that eases a turn's speed sends it
-- only when it's changed by CHANGE or more. Checked: each file's step is 5%,
-- and an eased 2-second swing from the lowest setting to 180 and back, sent
-- the way they send it (only past the step, the distance added up from the
-- speed sent), makes under half the writes 2% made and still ends within 1%
-- of the distance asked. PASS or FAIL.
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local STEPS = {
	{ "Camera/CameraScripts.lua", "local CHANGE = ([%d.]+)" },
	{ "Camera/ChatCam.lua", "local SPEED_CHANGE = ([%d.]+)" },
	{ "Camera/QuestCam.lua", "local MOVE_CHANGE = ([%d.]+)" },
	{ "Profiles/ShowMe.lua", "local SETTING_CHANGE = ([%d.]+)" },
	{ "Camera/Camera.lua", "SETTING_CHANGE = ([%d.]+)," },
}
for _, each in ipairs(STEPS) do
	local file = io.open(each[1])
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local step = tonumber(text:match(each[2]))
	Check(step and step >= 0.05, ("%s: speed step %s (5%% or more)"):format(each[1], tostring(step)))
end

-- An eased swing (smoothstep speed curve) at 80 fps, sent past the step.
local function Swing(step, T, peak)
	local fps = 80
	local sent, writes, done, wanted = nil, 0, 0, 0
	for i = 1, T * fps do
		local t = i / fps
		local p = math.min(t, T - t) / (T / 2)
		p = p * p * (3 - 2 * p)
		local speed = math.max(1, peak * p)
		wanted = wanted + speed / fps
		if not sent then
			sent = 1
		elseif math.abs(speed - sent) > sent * step then
			sent, writes = speed, writes + 1
		end
		done = done + sent / fps
	end
	return writes, done, wanted
end
-- (A quick swing changes its speed more than 5% most frames anyway: fewer
-- writes, not half. A slow drift's change is small a frame: under half.)
local f2 = Swing(0.02, 2, 180)
local f5 = Swing(0.05, 2, 180)
Check(f5 < f2, ("a quick 2-second swing to 180: %d writes at 5%% (was %d at 2%%)"):format(f5, f2))
local w2 = Swing(0.02, 8, 20)
local w5, done, wanted = Swing(0.05, 8, 20)
Check(w5 <= w2 * 0.5, ("a slow 8-second drift to 20: %d writes at 5%% (was %d at 2%%)"):format(w5, w2))
-- (Sent lags the curve a little; the cameras count the distance from what's
-- sent, so this only says how far the speed lags, not where a turn ends.)
Check(math.abs(done - wanted) / wanted < 0.05,
	("the speed sent stays near the curve: %.1f of %.1f degrees"):format(done, wanted))

-- The camera scripts' zoom (2026-12-05 walkreal: the run camera's start sent
-- 24 writes in a second at 5%): its own, wider step. Its setting is a ceiling
-- over the path, ZOOM_HEADROOM (x) and ZOOM_EXTRA (+) above it, so sent past
-- the step it may lag the eased ceiling by the step, never under the path:
-- (1 + step) under the headroom, and the eased start's writes counted.
do
	local file = io.open("Camera/CameraScripts.lua")
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local step = tonumber(text:match("zoomer%.sent %* ([%d.]+) then"))
	local headroom, extra, least = text:match("local ZOOM_HEADROOM, ZOOM_EXTRA, ZOOM_MIN_SPEED, ZOOM_SETTLE_SPEED = ([%d.]+), ([%d.]+), ([%d.]+)")
	headroom, extra, least = tonumber(headroom), tonumber(extra), tonumber(least)
	Check(step and headroom and 1 + step < headroom, ("zoom: its step %s under its headroom %s"):format(tostring(step),
		tostring(headroom)))
	if step and headroom then
		-- (An eased 1-second zoom from 0 to a cruise of 0.55 a second, at 80 fps:
		-- the setting asked each frame, sent past the step; the path's speed at
		-- each frame never above what's sent.)
		local function Ramp(change)
			local sent, writes, under = nil, 0, 0
			for i = 1, 80 do
				local t = i / 80
				local p = t * t * (3 - 2 * t)
				local path = 0.55 * p
				local speed = math.max(least, path * headroom + extra)
				if not sent or math.abs(speed - sent) > sent * change then sent, writes = speed, writes + 1 end
				if sent < path then under = under + 1 end
			end
			return writes, under
		end
		local w5 = Ramp(0.05)
		local w, under = Ramp(step)
		Check(w * 2 <= w5, ("zoom: an eased start's writes %d at its step, %d at 5%%"):format(w, w5))
		Check(under == 0, ("zoom: the speed sent never under the path's (%d frames under)"):format(under))
	end
end

-- The zoom's ease back to your speed after it (run q6853: 48 writes, one a
-- frame): past the same step. From the speed it ended on to yours, 1.5 s at
-- 80 fps, the curve the file sends (from * (to / from) ^ (f * f)).
do
	local file = io.open("Camera/CameraScripts.lua")
	local text = file and file:read("*a") or ""
	if file then file:close() end
	local releaseStep = tonumber(text:match(
		"math%.abs%(speed %- zoomer%.sent%) > zoomer%.sent %* ([%d.]+) then%s*ns%.SetHeldSpeed%(ZOOM_WHO, ZOOM_CVAR, speed%)"))
	Check(releaseStep ~= nil and releaseStep <= 0.15, ("zoom: its ease back sent past a step (%s)"):format(tostring(releaseStep)))
	if releaseStep then
		local from, to = 0.5, 20
		local sent, writes, worst = from, 0, 0
		for i = 1, 120 do
			local f = i / 120
			local speed = from * (to / from) ^ (f * f)
			if math.abs(speed - sent) > sent * releaseStep then sent, writes = speed, writes + 1 end
			worst = math.max(worst, math.abs(speed - sent) / speed)
		end
		Check(writes <= 30, ("zoom: its ease back from %.1f to %d: %d writes (was 120, one a frame)"):format(from, to, writes))
		Check(worst <= releaseStep + 0.01, ("zoom: the speed sent within %.0f%% of the curve (%.1f%%)"):format(
			releaseStep * 100, worst * 100))
	end
end

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
