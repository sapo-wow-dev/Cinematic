-- The Auto Cams demo's camera (Profiles/ShowMe.lua: StartOrbit, OrbitStep, StopOrbit):
-- where the zoom is left by how and when the demo stops (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-showme-zoom-back.md):
--   python -I Tools/offline/run.py Tools/offline/showmezoombackmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/showmezoombackmatrix.lua forever --base <ref>
-- The demo turns round you and goes 4 yd out and back in over its 6 seconds. It stops:
-- at its end, by its Stop (the window's button, the window closed: ns.StopShowMe), or by
-- your own camera input (ns.PlayerTookCamera); early, in the middle or late in the turn.
-- The game's zoom stand-in moves toward where the commands sent have it, 20 yd a second.
-- What's right: back where it began once the demo is stopped or over; where you took it
-- when you did (nothing fights your input). (Checkup 2026-12-09, 9d4906c1: stopped
-- partway, it stayed up to 4 yd out.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 1000
local zoom, target = 8, 8
local step
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouselooking = function() return false end
	GetCameraZoom = function() return zoom end
	CameraZoomOut = function(n) target = target + (n or 1) end
	CameraZoomIn = function(n) target = math.max(0, target - (n or 1)) end
	MoveViewRightStart = function() end
	MoveViewRightStop = function() end
	C_Timer.After = function(_, fn) fn() end
end)
local setOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...)
	step = fn
	return setOnUpdate(frame, fn, ...)
end
ns.IsMouseOnCamera = function() return false end
local FRAME = 1 / 60
local function Pump(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + FRAME
		local gap = target - zoom
		local move = math.min(math.abs(gap), 20 * FRAME)
		zoom = zoom + (gap > 0 and move or -move)
		if step then step() end
	end
end
local AT = { early = 1.5, middle = 3, late = 5.1 }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "showme-zoom-back",
	fixed = { client = client },
	dims = {
		{ "stop", { "end", "button", "yours" } },
		{ "at", { "early", "middle", "late" } },
	},
	cell = function(c)
		now = now + 10 -- (past every hold of the camera lock)
		zoom, target, step = 8, 8, nil
		if not ns.ShowMe("camera", nil, true) then return "didn't start" end
		if c.stop == "end" then
			Pump(6.2)
			ns.StopShowMe()
		else
			Pump(AT[c.at])
			if c.stop == "button" then
				ns.StopShowMe()
			else
				ns.PlayerTookCamera("zoom")
				ns.StopShowMe()
			end
		end
		local left = zoom
		Pump(2)
		step = nil
		local off = zoom - 8
		if math.abs(off) < 0.3 then return "back" end
		-- (Yours: still where you took it, not pushed after.)
		if c.stop == "yours" and math.abs(zoom - left) < 0.05 then return "left where you took it" end
		return ("%+.1f yd"):format(off)
	end,
	pins = {
		{ "", "back" },
		{ "stop=yours", "left where you took it" },
	},
})
-- luacheck: pop
