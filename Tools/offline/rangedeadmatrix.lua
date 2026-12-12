-- Range Vision while you're dead (the user, 2026-12-12: "range vision should
-- not work while you are dead"), every part and moment (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-range-vision-dead.md):
--   python -I Tools/offline/run.py Tools/offline/rangedeadmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangedeadmatrix.lua forever --base <ref>
--
-- range-dead: an enemy out of range, your target all along. part: each row's
--   look, the camera's two, a sound as you cross, a press too far, a click.
--   you: what happened to you before the part is looked at: alive; died with
--   it up; died, the game's own read a moment late (dead only 0.3 s after
--   PLAYER_DEAD); released (a ghost); a new enemy targeted as a ghost; turned
--   on as a ghost; feigning death (a hunter: not dead); back alive, by a
--   resurrection or at your corpse.
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, RH, RL, Answer, Run, wow = env.ns, env.RH, env.RL, env.Answer, env.Run, env.wow
ns.IsCineModeOn = function() return false end
env.EventMode()

-- luacheck: push ignore 111 112 113 121 122
-- (Atlases with a size, as the game's: March draws them.)
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
local dead, feign, zoom, sounds = false, false, 10, 0
UnitIsDeadOrGhost = function(unit)
	if unit == "player" then return dead or feign end
	return unit == "target" and env.target.dead or false
end
UnitIsFeignDeath = function(unit) return unit == "player" and feign end
GetCameraZoom = function() return zoom end
CameraZoomOut = function(n) zoom = math.min(39, zoom + n) end
CameraZoomIn = function(n) zoom = math.max(0, zoom - n) end
local getCVar = GetCVar
GetCVar = function(name) if name == "cameraDistanceMaxZoomFactor" then return "2.6" end return getCVar(name) end
if ns.GAME_ZOOM then ns.GAME_ZOOM.CameraZoomIn, ns.GAME_ZOOM.CameraZoomOut = CameraZoomIn, CameraZoomOut end
IsMouselooking = function() return false end
IsMouseButtonDown = function() return false end
-- luacheck: pop
ns.PlayOwnSound = function() sounds = sounds + 1 return true end
env.cvars.findYourselfAnywhere = "0" -- (a client with the game's Self Highlight)

local LOOKS = { you = { "rangeLookMarch", "You" }, plate = { "rangeLookBrackets", "Plate" }, edge = { "rangeLookLetterbox", "Edge" },
	self = { "rangeLookSelfHighlight", "Self" }, breathe = { "rangeLookBreathe" }, lean = { "rangeLookLean" },
	press = { "rangeLookBrackets" }, click = { "rangeLookClickLine:tracer" } }

-- The moments. The waits let a look ease away.
local function Die() dead = true wow.Fire("PLAYER_DEAD") Run(3) end
local function Release() Die() wow.Fire("PLAYER_ALIVE") Run(3) end -- (still dead: a ghost)
local YOU = {
	alive = function() Run(3) end,
	died = Die,
	diedlate = function() wow.Fire("PLAYER_DEAD") Run(0.3) dead = true Run(3) end,
	ghost = Release,
	newtarget = function() Release() env.Target(false) Run(1) env.Target(true) Run(3) end,
	turnedon = function()
		ns.db.handleRangeHint = false
		ns.RangeHintRefresh()
		Release()
		ns.db.handleRangeHint = true
		ns.RangeHintRefresh()
		Run(3)
	end,
	feign = function() feign = true Run(3) end,
	resurrected = function() Die() dead = false wow.Fire("PLAYER_ALIVE") Run(3) end,
	corpse = function() Release() dead = false wow.Fire("PLAYER_UNGHOST") Run(3) end,
}
Matrix.Run({
	name = "range-dead", fixed = { client = client },
	dims = { { "part", { "you", "plate", "edge", "self", "breathe", "lean", "sound", "press", "click" } },
		{ "you", { "alive", "died", "diedlate", "ghost", "newtarget", "turnedon", "feign", "resurrected", "corpse" } } },
	cell = function(c)
		dead, feign, zoom = false, false, 10
		ns.db.handleRangeHint = true
		ns.db.rangePlaceWhenPlate = c.part == "press" and "pressout" or "out"
		ns.db.rangeSoundIn, ns.db.rangeSoundOut = 0, 0
		env.Target(false)
		local look = LOOKS[c.part]
		if look then env.Only(look[1]) else env.Only() end
		if c.part == "sound" then ns.db.rangeSoundIn, ns.db.rangeSoundOut = 206593, 206823 end
		ns.RangeHintPickSpell(116)
		ns.RangeHintRefresh()
		Run(3)
		Answer(116, false, true)
		Answer(133, false, true)
		env.Target(true)
		Run(1)
		YOU[c.you]()
		if c.part == "breathe" then return zoom > 10.1 and "out" or "yours" end
		if c.part == "lean" then
			-- (Straight at no strength: it keeps the setting ready between targets.)
			return env.cvars.test_cameraTargetFocusEnemyEnable == "1"
				and tonumber(env.cvars.test_cameraTargetFocusEnemyStrengthYaw) > 0 and "leaning" or "straight"
		end
		if c.part == "sound" then
			sounds = 0
			Answer(133, true)
			Run(0.3)
			return sounds > 0 and "played" or "silent"
		end
		if c.part == "press" then
			wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 116)
			Run(0.1)
			return RH.Places().Plate.show and "shown" or "nothing"
		end
		if c.part == "click" then
			env.target.exists = false
			wow.Fire("PLAYER_TARGET_CHANGED")
			wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
			env.target.exists = true
			wow.Fire("PLAYER_TARGET_CHANGED")
			return ns.rangeClickProbe.drawn and "drawn" or "no line"
		end
		return RL.State().targetOf[look[2]] > 0 and "shown" or "nothing"
	end,
	expect = function(c)
		local live = c.you == "alive" or c.you == "feign" or c.you == "resurrected" or c.you == "corpse"
		if c.part == "breathe" then return live and "out" or "yours" end
		if c.part == "lean" then return live and "leaning" or "straight" end
		if c.part == "sound" then return live and "played" or "silent" end
		if c.part == "click" then return live and "drawn" or "no line" end
		return live and "shown" or "nothing"
	end,
})
