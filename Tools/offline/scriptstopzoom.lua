-- A camera script's Stop puts the zoom back (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/scriptstopzoom.lua < /dev/null
-- The user, 2026-12-24: a fight (or your camera, or your walking) stopping a
-- script left the zoom out; it should go back to where the script began, at
-- once, unless you scrolled since it started. Quest and Chat scenes keep
-- their held zoom. PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local cvars = { cameraDistanceMaxZoomFactor = "1.9" }
local zoomNow, inFight = 10, false
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCameraZoom = function() return zoomNow end
	UnitAffectingCombat = function() return inFight end
	IsIndoors = function() return false end
	MoveViewLeftStart = function() end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", Install)
ns.db.enabled = true

local function From(fn, file, depth)
	if type(fn) ~= "function" or depth > 3 then return false end
	local info = debug.getinfo(fn, "S")
	if info and info.source and info.source:find(file, 1, true) then return true end
	for i = 1, 20 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if From(value, file, depth + 1) then return true end
	end
	return false
end
local function Tick(times)
	for _ = 1, times do
		for _, frame in ipairs(wow.frames) do
			local update = frame._scripts and frame._scripts.OnUpdate
			if update and From(update, "CameraScripts.lua", 0) then
				local ok, err = pcall(update, frame, 0.05)
				if not ok then print("tick: " .. tostring(err)) end
			end
		end
	end
end
local function Count(text)
	local n = 0
	for _, line in ipairs(ns.db.log or {}) do
		if tostring(line):find(text, 1, true) then n = n + 1 end
	end
	return n
end

local function Script(name, rules)
	local zoom = ns.NewCameraScriptStep("zoom")
	zoom.to, zoom.secs = 30, 20
	local back = ns.NewCameraScriptStep("zoom")
	back.to, back.secs, back.of = 0, 2, "yours"
	return { id = name, name = name, steps = { zoom }, ending = { back }, rules = rules }
end

-- 1. A fight stops it, you never scrolled: the zoom goes back to 10, at once.
zoomNow, inFight = 10, false
local A = Script("StopA", { fight = "stop", camera = "stop", walk = "stop", zoom = "ignore", ends = "putback" })
Check("A plays", ns.PlayCameraScript(A) == true)
Tick(2)
zoomNow = 20 -- (the script zoomed out)
inFight = true
Tick(2)
Check("A ended by the fight", Count("camera script StopA ended (fight)") == 1)
Check("A's zoom goes back to where it began, at once", Count("zoom back out to 10.0 yards at once") == 1)

-- 2. The same, but you scrolled since it began: yours, nothing goes back.
inFight, zoomNow = false, 10
local before = Count("at once")
local B = Script("StopB", { fight = "stop", camera = "stop", walk = "stop", zoom = "ignore", ends = "putback" })
Check("B plays", ns.PlayCameraScript(B) == true)
Tick(2)
zoomNow = 20
local realTime = GetTime
-- luacheck: push ignore 121
GetTime = function() return realTime() + 10 end
ns.lastPlayerZoomAt = GetTime() -- (your scroll, after it began)
inFight = true
Tick(2)
GetTime = realTime
-- luacheck: pop
Check("B ended by the fight", Count("camera script StopB ended (fight)") == 1)
Check("you scrolled: no zoom back", Count("at once") == before)

-- 3. Close to where it began: nothing to put back.
inFight, zoomNow, ns.lastPlayerZoomAt = false, 10, nil
before = Count("at once")
local C = Script("StopC", { fight = "stop", camera = "stop", walk = "stop", zoom = "ignore", ends = "putback" })
Check("C plays", ns.PlayCameraScript(C) == true)
Tick(2)
zoomNow = 10.3
inFight = true
Tick(2)
Check("C ended by the fight", Count("camera script StopC ended (fight)") == 1)
Check("0.3 yards off: nothing to put back", Count("at once") == before)

-- 4. A rule on Run When it ends is untouched: no held or at-once zoom of its own.
inFight, zoomNow = false, 10
before = Count("at once")
local D = Script("StopD", { fight = "putback", camera = "stop", walk = "stop", zoom = "ignore", ends = "putback" })
Check("D plays", ns.PlayCameraScript(D) == true)
Tick(2)
zoomNow = 20
inFight = true
Tick(2)
Check("D's fight runs its ending, no stop zoom", Count("at once") == before)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
