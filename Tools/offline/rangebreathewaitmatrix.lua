-- Range Vision's Camera breathes while its way back is refused: what it costs
-- and where the camera ends (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-12-range-breathe-wait.md):
--   python -I Tools/offline/run.py Tools/offline/rangebreathewaitmatrix.lua [forever|retail] < /dev/null
-- by: nothing, another camera of ours, or the zoom guard (our zooms held, up
-- to a minute) for 5 seconds from when you come into range. end: then let go,
-- the look turned off meanwhile, or the enemy gone meanwhile. Each cell: the
-- looks drawn every frame meanwhile or not, the view taken for nothing
-- meanwhile, and where the camera ended (10 yards: yours).
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Answer, Run = env.ns, env.Answer, env.Run
ns.IsCineModeOn = function() return false end
env.EventMode()
-- luacheck: push ignore 111 112 113 121 122
local zoom = 10
GetCameraZoom = function() return zoom end
CameraZoomOut = function(n) zoom = math.min(39, zoom + n) if ns.OnPlayerZoom then ns.OnPlayerZoom() end end
CameraZoomIn = function(n) zoom = math.max(0, zoom - n) if ns.OnPlayerZoom then ns.OnPlayerZoom() end end
local getCVar = GetCVar
GetCVar = function(name) if name == "cameraDistanceMaxZoomFactor" then return "2.6" end return getCVar(name) end
if ns.GAME_ZOOM then ns.GAME_ZOOM.CameraZoomIn, ns.GAME_ZOOM.CameraZoomOut = CameraZoomIn, CameraZoomOut end
IsMouselooking = function() return false end
IsMouseButtonDown = function() return false end
-- luacheck: pop
local holding, guard, claims = false, false, 0
ns.RegisterCamera("test", function() return holding end)
-- (The guard: our own zooms refused, as Camera/ZoomGuard.lua's.)
ns.ZoomGuardHolds = function() return guard end
local cameraCall = ns.CameraCall
ns.CameraCall = function(who, ...)
	if guard then return false end
	return cameraCall(who, ...)
end
local claim = ns.ClaimCamera
ns.ClaimCamera = function(who, ...)
	if guard and who == "range" then claims = claims + 1 end
	return claim(who, ...)
end

Matrix.Run({
	name = "range-breathe-wait", fixed = { client = client },
	dims = { { "by", { "nothing", "camera", "guard" } }, { "end", { "letgo", "lookoff", "enemygone" } } },
	cell = function(c)
		holding, guard, zoom = false, false, 10
		env.Target(false)
		env.Only("rangeLookBreathe")
		ns.RangeHintPickSpell(116)
		ns.RangeHintRefresh()
		Run(3)
		Answer(116, false, true)
		env.Target(true)
		Run(2)
		local out = zoom
		holding, guard, claims = c.by == "camera", c.by == "guard", 0
		Answer(116, true)
		Run(1.5) -- (the step back in eased: its own frames)
		if c["end"] == "lookoff" then env.Only() elseif c["end"] == "enemygone" then env.Target(false) end
		Run(0.5)
		local before = env.RL.State().drawn
		Run(3)
		local frames = env.RL.State().drawn - before
		holding, guard = false, false
		Run(2)
		return ("out to %.1f, %s, %s, ended %.1f"):format(out, frames > 30 and "drawn every frame" or "at rest",
			claims > 0 and "view taken" or "view left", zoom)
	end,
	expect = function() return "out to 11.5, at rest, view left, ended 10.0" end,
})
