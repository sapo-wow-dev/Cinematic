-- /cine debug zoomfloor: how close a camera script's Zoom step can go, and whether
-- it can reach first person (the floor is 0.5 yd today, CameraScripts.lua ZoomGoal;
-- a player making a Stargazing cam wants first person). Stand still out of a fight
-- with the camera out a few yards. Nothing to do: it plays scripts and takes shots.
-- Steps:
--   1 today   zoom steps to 2, 0.5, 0.2 and 0 yd from 6: 2 holds at 2; 0.5 and under land in
--             FIRST PERSON (0.00), run q9322 (Forever): the 0.5 floor still goes in
--   1b ladder zoom steps to 0.5, 0.6, 0.7, 0.8, 1 and 1.5 yd from 6: where each lands, every
--             zoom ask sent, the path; where the snap into first person starts (measures only)
--   2 far     a zoom from 15 yd to 0 lands once, no bounce
--   3 out     out of first person: a zoom step from 0 to 6 yd lands on 6
--   4 putback a script that zooms to 0 and ends with Put back: the zoom returns to its start
--   5 stopback a script zooms out to 20 yd; you hit a mob once; the fight Stops it and the zoom goes back (2 s)
-- Into CinematicDB.zoomFloorTestLog. Dev copy only.
local _, ns = ...

local function Zoom() return GetCameraZoom and GetCameraZoom() or 0 end

local function Step(kind, fields)
	local step = ns.NewCameraScriptStep(kind)
	for key, value in pairs(fields) do step[key] = value end
	return step
end

-- The camera moved straight to `yards` (not a script: the way the game does it).
local function Place(r, yards)
	local by = Zoom() - yards
	if by > 0 then CameraZoomIn(by) elseif by < 0 then CameraZoomOut(-by) end
	r:Sleep(2)
end

-- (Seen by the game's own zoom calls, whoever makes them: only logged while a trip runs.)
for _, name in ipairs({ "CameraZoomIn", "CameraZoomOut" }) do
	if _G[name] and not ns["zoomFloorHook" .. name] then
		ns["zoomFloorHook" .. name] = true
		hooksecurefunc(name, function(amount)
			local asks = ns.zoomFloorAsks
			if asks and #asks < 60 then
				asks[#asks + 1] = ("%s%.2f@%.2f"):format(name == "CameraZoomIn" and "in " or "out ", tonumber(amount) or -1, Zoom())
			end
		end)
	end
end

local function Wait(r, seconds)
	local untilAt = GetTime() + seconds
	while ns.PlayingCameraScript() and GetTime() < untilAt do r:Sleep(0.25) end
end

-- One script: Zoom to `to` yards over secs, held `hold` sec, then (back) Put back or nothing.
-- Reads the zoom every frame. shot: a screenshot label while held. Returns what it saw.
local function Trip(r, to, secs, hold, back, shot)
	local t = { from = Zoom() }
	t.low, t.high = t.from, t.from
	local reader = ns.zoomFloorTestReader or CreateFrame("Frame")
	ns.zoomFloorTestReader = reader
	-- (Every CameraZoomIn/Out ask made while this trip runs, with the zoom read as it was sent,
	-- and the zoom every 0.25 s: the ladder step reads them to see where the snap starts.)
	t.asks, t.trace, t.next = {}, {}, 0
	local started = GetTime()
	ns.zoomFloorAsks = t.asks
	reader:SetScript("OnUpdate", function()
		local z = Zoom()
		t.low, t.high = math.min(t.low, z), math.max(t.high, z)
		if GetTime() - started >= t.next then
			t.next = t.next + 0.25
			if #t.trace < 40 then t.trace[#t.trace + 1] = ("%.2f"):format(z) end
		end
	end)
	local ok, why = ns.PlayCameraScript({ id = "zoomfloor_test", name = "Zoom floor",
		steps = { Step("zoom", { of = "yards", to = to, secs = secs }), Step("wait", { what = "time", secs = hold }) },
		ending = back and { Step("putback", { secs = secs, zoom = "yes" }) } or {},
		rules = { camera = "stop", fight = "stop", walk = "ignore", zoom = "ignore", ends = "stop" } })
	t.played, t.why = ok, why
	r:Sleep(secs + 0.5)
	t.arrived = Zoom()
	r:Sleep(hold - 1)
	t.held = Zoom()
	if shot then r:Shot(shot) end
	r:Sleep(0.6)
	Wait(r, secs + hold + 12)
	r:Sleep(2.5)
	reader:SetScript("OnUpdate", nil)
	ns.zoomFloorAsks = nil
	t.after = Zoom()
	t.ended = not ns.PlayingCameraScript()
	r:Log(("zoom %.2f to %.2f over %d s, held %d s%s: played %s, arrived %.2f, held %.2f, lowest %.2f, highest %.2f, 2.5 s after the end %.2f, ended %s%s"):format(
		t.from, to, secs, hold, back and ", Put back" or "", tostring(ok), t.arrived, t.held, t.low, t.high, t.after,
		tostring(t.ended), why and (" (" .. tostring(why) .. ")") or ""))
	return t
end

ns.TestKit.Define({
	name = "zoomfloor",
	key = "zoomFloorTest",
	title = "Script zoom floor",
	about = "a camera script's Zoom step to 2, 0.5, 0.2 and 0 yards, first person, and back out",
	needs = "Stand still out of a fight with the camera out a few yards",
	gamepad = false,
	files = { "Camera/CameraScripts.lua", "Camera/QuestCam.lua" },
	cvars = { "cameraZoomSpeed", "cameraDistanceMaxZoomFactor" },
	putBack = function()
		if ns.StopCameraScript then ns.StopCameraScript() end
		if ns.zoomFloorTestReader then ns.zoomFloorTestReader:SetScript("OnUpdate", nil) end
	end,
	steps = {
		{ key = "today", proven = "zoomfloor run q9322: 2 holds 2.01; 0.5, 0.2, 0 land 0.00", title = "the floor as shipped", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			r:Verdict(ns.db.enabled and not ns.IsSuspended(), "Cinematic is on and not stopped (a script plays)")
			for _, to in ipairs({ 2, 0.5, 0.2, 0 }) do
				Place(r, 6)
				local t = Trip(r, to, 3, 3, false, to <= 0.5 and ("today: asked %.1f"):format(to) or nil)
				r:Verdict(t.played and t.ended, ("asked %.1f: the script played and ended"):format(to))
				-- (Run q9322: 0.5 and under hold 0.00, first person; 2 holds 2.01.)
				local want = to > 0.5 and to or 0
				r:Verdict(math.abs(t.held - want) < 0.15,
					("asked %.1f: held %.2f, expected %.2f"):format(to, t.held, want))
			end
		end },
		-- Where the snap into first person starts: 0.5 to 1.5 yd from 6, what lands, every ask the
		-- zoomer sent and the zoom path. A shot of each close landing. (No verdict on where: it measures.)
		{ key = "ladder", proven = "zoomfloor run q8edc: 0.5-0.7 land 0.00, 0.8 0.80, 1 1.01, 1.5 1.51", title = "where it snaps into first person", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			local lines = {}
			for _, to in ipairs({ 0.5, 0.6, 0.7, 0.8, 1, 1.5 }) do
				Place(r, 6)
				local t = Trip(r, to, 3, 3, false, ("ladder: asked %.1f"):format(to))
				r:Verdict(t.played and t.ended, ("asked %.1f: the script played and ended"):format(to))
				r:Log(("ladder %.1f: held %.2f (%s), lowest %.2f; asks: %s"):format(to, t.held,
					t.held < 0.1 and "FIRST PERSON" or "third person", t.low,
					#t.asks > 0 and table.concat(t.asks, ", ") or "none seen"))
				r:Log(("ladder %.1f path every 0.25 s: %s"):format(to, table.concat(t.trace, " ")))
				lines[#lines + 1] = ("%.1f -> %.2f"):format(to, t.held)
			end
			r:Log("ladder summary: " .. table.concat(lines, ", "))
		end },
		-- The shipped rule (ZoomGoal, ZOOM_FIRST_PERSON 0.75): under it a goal is 0, with no out/in
		-- flips (an "out" ask means the zoomer came back out of first person); 0.8 still holds.
		{ key = "firstperson", proven = "zoomfloor run qe357: 0.3, 0.5, 0.7 land 0.00 with no out asks; 0.8 holds 0.81", title = "under 0.75 yd means first person", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			for _, to in ipairs({ 0.3, 0.5, 0.7, 0.8 }) do
				Place(r, 6)
				local t = Trip(r, to, 3, 3, false, to < 0.75 and ("first person: asked %.1f"):format(to) or nil)
				local outs = 0
				for _, ask in ipairs(t.asks) do if ask:find("^out") then outs = outs + 1 end end
				if to < 0.75 then
					r:Verdict(t.played and t.ended and t.held < 0.05 and t.after < 0.05,
						("asked %.1f: first person, held %.2f, later %.2f"):format(to, t.held, t.after))
					r:Verdict(outs == 0, ("asked %.1f: no ask back out of first person (%d)"):format(to, outs))
				else
					r:Verdict(t.played and t.ended and math.abs(t.held - to) < 0.1,
						("asked %.1f: still third person, held %.2f"):format(to, t.held))
				end
				r:Log(("firstperson %.1f asks: %s"):format(to, #t.asks > 0 and table.concat(t.asks, ", ") or "none seen"))
			end
		end },
		{ key = "far", proven = "zoomfloor run q9322: 15 yd to 0 held 0.00, no bounce", title = "a long way in, once", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			Place(r, 15)
			local far = Trip(r, 0, 6, 3, false)
			r:Verdict(far.played and far.ended and far.held < 0.15 and far.after < 0.15 and far.high <= far.from + 0.3,
				("15 yd to 0 over 6 s: held %.2f, later %.2f, highest %.2f (none past %.2f)"):format(
					far.held, far.after, far.high, far.from + 0.3))
		end },
		{ key = "out", proven = "zoomfloor run q9322: 0.00 to 6 lands 5.99", title = "out of first person", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			Place(r, 0)
			r:Log(("placed in first person: zoom reads %.2f"):format(Zoom()))
			local t = Trip(r, 6, 3, 3, false, "out of first person")
			r:Verdict(t.played and t.ended and math.abs(t.held - 6) < 0.3,
				("from first person to 6 yd: started %.2f, held %.2f, later %.2f"):format(t.from, t.held, t.after))
		end },
		{ key = "putback", proven = "zoomfloor run q9322: to 0 and Put back 6.01 -> 6.00", title = "Put back from first person", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			Place(r, 6)
			local t = Trip(r, 0, 3, 3, true)
			r:Verdict(t.played and t.ended and math.abs(t.after - t.from) < 0.3,
				("to 0 and Put back: began %.2f, held %.2f, back at %.2f"):format(t.from, t.held, t.after))
		end },
		-- A script (the auto-run camera's rules: a fight Stops it) zooms out to 20 yd; you start a fight
		-- (the one real action: hit any mob); its Stop puts the zoom back at once, over about 2 s.
		{ key = "stopback", title = "a fight Stops a script: the zoom goes back", run = function(r)
			if not ns.PlayCameraScript then r:Skip("Cameras isn't loaded") return end
			if InCombatLockdown() then r:Skip("in a fight") return end
			Place(r, 6)
			local from = Zoom()
			local ok, why = ns.PlayCameraScript({ id = "zoomfloor_stopback", name = "Stop back",
				steps = { Step("zoom", { of = "yards", to = 20, secs = 3 }), Step("wait", { what = "time", secs = 170 }) },
				ending = { Step("putback", { secs = 2, zoom = "yes" }) },
				-- (camera Pause, never Stop (Ignore isn't allowed for it, the rule falls back to Stop): turning to the mob is camera input and Stopped it before the fight, q2d24, q4561)
				rules = { camera = "pause", cameraSecs = 1, fight = "stop", walk = "ignore", zoom = "ignore", ends = "stop" } })
			if not ok then r:Verdict(false, "the script didn't play: " .. tostring(why)) return end
			r:Sleep(4)
			local out = Zoom()
			r:Log(("stopback: began %.2f, zoomed out to %.2f"):format(from, out))
			if not ns.TestSteps.Need(r, "fight", { ask = "Hit any mob once. Do not scroll. The camera is zoomed out; the fight should bring it back in." }) then
				r:Skip("no fight") return
			end
			local startedAt, endedAt = GetTime(), nil
			while GetTime() - startedAt < 4 do
				if not endedAt and not ns.PlayingCameraScript() then endedAt = GetTime() - startedAt end
				r:Sleep(0.25)
			end
			local after = Zoom()
			r:Log(("stopback: script ended after %s s, zoom 4 s after the fight %.2f (began %.2f)"):format(
				endedAt and ("%.2f"):format(endedAt) or "never", after, from))
			r:Verdict(out > from + 5 and endedAt ~= nil and math.abs(after - from) < 0.6,
				("out to %.2f, a fight stopped it, 4 s later %.2f (began %.2f)"):format(out, after, from))
		end },
	},
})
