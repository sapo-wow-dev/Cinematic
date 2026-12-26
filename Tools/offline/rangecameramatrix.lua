-- Range Vision's camera looks and its click line, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-range-vision-looks.md):
--   python -I Tools/offline/run.py Tools/offline/rangecameramatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangecameramatrix.lua forever --base <ref>
--
-- range-breathe: the camera from 10 yards (or first person, 0), an enemy out
--   of range, then in range. you: nothing, you zoom in 4 or out 4 yards
--   meanwhile. other: another camera of ours has the view as it goes out, or
--   as it comes back (let go a second later). Each cell: where it went, where
--   it ended, and whether our own zoom read as yours.
-- range-lean: the game's enemy focus settings (on, turn) with an enemy in
--   range from the start, and whether the game's warning was kept quiet
--   before the first write. shoulder: Shoulder Cam on or off, turn: its Turn
--   to your target ticked or not.
-- range-clickoff: a click's line flying, Range Vision (or every look) turned
--   off: anything of it left on screen.
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, RL, Answer, Run = env.ns, env.RL, env.Answer, env.Run
ns.IsCineModeOn = function() return false end
env.EventMode()

-- luacheck: push ignore 111 112 113 121 122
local zoom, ours = 10, 0
GetCameraZoom = function() return zoom end
CameraZoomOut = function(n) zoom = math.min(39, zoom + n) if ns.OnPlayerZoom then ns.OnPlayerZoom() end end
CameraZoomIn = function(n) zoom = math.max(0, zoom - n) if ns.OnPlayerZoom then ns.OnPlayerZoom() end end
local getCVar = GetCVar
GetCVar = function(name) if name == "cameraDistanceMaxZoomFactor" then return "2.6" end return getCVar(name) end
-- (The game's own calls, as our camera system makes them.)
if ns.GAME_ZOOM then ns.GAME_ZOOM.CameraZoomIn, ns.GAME_ZOOM.CameraZoomOut = CameraZoomIn, CameraZoomOut end
IsMouselooking = function() return false end
IsMouseButtonDown = function() return false end
-- luacheck: pop
local holding = false
if ns.RegisterCamera then ns.RegisterCamera("test", function() return holding end) end

local function Fresh(...)
	env.Target(false)
	env.Only(...)
	ns.RangeHintPickSpell(116)
	ns.RangeHintRefresh()
	Run(3)
end
Matrix.Run({
	name = "range-breathe", fixed = { client = client },
	dims = { { "from", { "10", "firstperson" } }, { "you", { "nothing", "zoomin", "zoomout" } },
		{ "other", { "none", "asout", "asback" } } },
	cell = function(c)
		holding, zoom = false, c.from == "10" and 10 or 0
		Fresh("rangeLookBreathe")
		Answer(116, false, true)
		holding, ours = c.other == "asout", ns.lastPlayerZoomAt or 0
		env.Target(true)
		Run(1)
		local went = zoom
		local asYours = (ns.lastPlayerZoomAt or 0) ~= ours
		holding = false
		if c.you == "zoomin" then CameraZoomIn(4) elseif c.you == "zoomout" then CameraZoomOut(4) end
		Run(2)
		holding = c.other == "asback"
		Answer(116, true)
		Run(1)
		holding = false
		Run(2)
		return ("went %.1f, ended %.1f%s"):format(went, zoom, asYours and ", read as your zoom" or "")
	end,
	expect = function(c)
		local from = c.from == "10" and 10 or 0
		local went = (from == 10 and c.other ~= "asout") and 11.5 or from
		local yours = c.you == "zoomin" and -4 or c.you == "zoomout" and 4 or 0
		local ended = yours == 0 and from or math.max(0, went + yours)
		return ("went %.1f, ended %.1f"):format(went, ended)
	end,
})

local writes, quiet = {}, false
-- luacheck: push ignore 111 112 113 121 122
local setCVar = SetCVar
SetCVar = function(name, value)
	if tostring(name):find("^test_cameraTargetFocusEnemy") then writes[#writes + 1] = { name, tostring(value), quiet } end
	return setCVar(name, value)
end
GameEvent = { UnregisterInternalEvent = function(event) if event == "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED" then quiet = true end end }
-- luacheck: pop
Matrix.Run({
	name = "range-lean", fixed = { client = client },
	dims = { { "shoulder", { "off", "on" } }, { "turn", { "off", "on" } } },
	cell = function(c)
		ns.ResetShoulderSession()
		quiet, writes = false, {}
		for name, value in pairs({ Enable = "0", StrengthYaw = "0.7", StrengthPitch = "0.3" }) do
			env.cvars["test_cameraTargetFocusEnemy" .. name] = value
		end
		ns.db.cameraModes = true
		ns.db.outsideCineCameras = true -- (the Cameras heading starts on CineMode since 5bfd869d: this cell is about Shoulder Cam on)
		ns.db.shoulderCam, ns.db.shoulderCamTargetTurn = c.shoulder == "on", c.turn == "on"
		ns.db[ns.TURNING_TAB_KEY], ns.db.cameraControls = true, true -- (its part and its page are off to start since 2026-12-25)
		ns.db.shoulderCamNoticed = true -- (its one-time notice said Agree to: the Controls page asks it since then)
		Fresh("rangeLookLean")
		writes = {}
		Answer(116, true, true)
		env.Target(true)
		Run(2)
		local inYaw = tonumber(env.cvars.test_cameraTargetFocusEnemyStrengthYaw)
		local on = env.cvars.test_cameraTargetFocusEnemyEnable == "1"
		Answer(116, false)
		Run(3)
		local out = tonumber(env.cvars.test_cameraTargetFocusEnemyStrengthYaw) or 0
		local turned = env.cvars.test_cameraTargetFocusEnemyEnable == "1" and out > 0
		env.Only()
		ns.RangeHintRefresh()
		Run(3)
		ns.db.shoulderCam, ns.db.shoulderCamTargetTurn = false, false
		ns.ApplyShoulderCam() -- (as its switch does)
		Run(3)
		local back = env.cvars.test_cameraTargetFocusEnemyStrengthYaw == "0.7"
			and env.cvars.test_cameraTargetFocusEnemyEnable == "0"
		return ("%s in range, %s out of range, warning %s, yours %s"):format(on and inYaw > 0 and "turned" or "straight",
			turned and "leans" or "stays", quiet and "quiet" or "could show", back and "back" or "lost")
	end,
	expect = function(c)
		-- (Its turn to your target has the settings: Range Vision writes none. With the Shoulder Cam off too since
		-- 2026-12-22, and the turning keeps the warning quiet itself: till then "could show". OK'd by the user 2026-12-26.)
		if c.turn == "on" then
			return "straight in range, stays out of range, warning quiet, yours back"
		end
		return "straight in range, leans out of range, warning quiet, yours back"
	end,
})

-- (A real screen: the line's flight is timed by its length in screen heights.)
local layer = RL.frames.clickLayer
layer.GetWidth, layer.GetHeight = function() return 1365 end, function() return 768 end
layer.GetLeft, layer.GetBottom = function() return 0 end, function() return 0 end
layer.GetEffectiveScale = function() return 1 end
Matrix.Run({
	name = "range-clickoff", fixed = { client = client },
	dims = { { "look", { "tracer", "bolt", "lightning" } }, { "off", { "page", "looks", "on" } } },
	cell = function(c)
		ns.db.handleRangeHint = true
		Fresh("rangeLookClickLine:" .. c.look)
		Answer(116, false, true)
		env.Target(true)
		Run(0.5)
		RL.Click(900, 600, false)
		Run(0.15)
		local F = RL.frames
		local function Up()
			local lit = (rawget(F.clickRing or {}, "_a") or 0) > 0.001
			for _, seg in ipairs(F.clickBeams or {}) do
				if (rawget(seg.core, "_a") or 0) > 0.001 or (rawget(seg.glow, "_a") or 0) > 0.001 then lit = true end
			end
			return lit
		end
		local flying = RL.ClickState() ~= nil and Up()
		if c.off == "page" then ns.db.handleRangeHint = false elseif c.off == "looks" then env.Only() end
		ns.BumpSettings()
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
		Run(3)
		local left = Up()
		ns.db.handleRangeHint = true
		return ("%s, then %s"):format(flying and "flew" or "no line", left and "left on screen" or "gone")
	end,
	pins = { { "", "flew, then gone" } },
})
