-- The camera director asleep through a fight's end: when the Calm Timer's
-- cameras may start (Camera/Camera.lua ns.DecideScene's fight stamp,
-- Camera/Director.lua's sleep), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-director-fight-end.md):
--   python -I Tools/offline/run.py Tools/offline/directorfightmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/directorfightmatrix.lua forever --base <ref>
-- Nothing picked on the Cameras page (the director sleeps unless a camera
-- runs by hand); a camera started by hand keeps it awake. A fight starts
-- (PLAYER_REGEN_DISABLED) with it awake; in the fight the hand camera ends
-- (asleep) or not (awake); the fight lasts 20 s and ends (PLAYER_REGEN_ENABLED);
-- a camera is started by hand again 2 s or 30 s later (woken), and the
-- director decides. Calm Timer 10 s; the camera asked waits for it.
-- Each cell: whether that camera may start ("free") or how long it still
-- waits ("waits <n>s", whole seconds).
-- The rule (the checkup 2026-12-09): the wait counts from the fight's end,
-- whether the director slept through it or not.
local client = arg and arg[1] or "forever"
local T = { now = 1000, fight = false }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local timers = {}
-- luacheck: push ignore 111 112 113 121 122
GetTime = function() return T.now end
InCombatLockdown = function() return T.fight end
UnitAffectingCombat = function() return T.fight end
UnitIsDeadOrGhost = function() return false end
UnitOnTaxi = function() return false end
-- (The stand-in's C_Timer.After does nothing: run on the next frame here.)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
-- luacheck: pop
local function Frames(seconds)
	local stop = T.now + seconds
	repeat
		T.now = T.now + 0.1
		local due = timers
		timers = {}
		for _, fn in ipairs(due) do pcall(fn) end
		-- (Its own frame's step, only while awake: asleep, nothing steps it (the
		-- orbit sleeps too with nothing picked, Camera.lua's UpdateOrbit).)
		if ns.DirectorLive() then pcall(ns.DirectorStep) end
	until T.now >= stop
end
-- Nothing picked on the Cameras page: the director sleeps but for a hand camera.
local pageOn = ns.PageOn
ns.PageOn = function(page, ...)
	if page == "cameraModes" then return false end
	return pageOn(page, ...)
end
ns.AnyCameraWantedAgain()
ns.CameraWaitsForCalm = function() return true end
local db = ns.db
db.calmTime = 10
ns.SetDirectorRunning(true)
local function Hand(on)
	ns.manualCam = on and "run" or nil
	ns.SyncDirector()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "director-fight",
	fixed = { client = client },
	dims = {
		{ "inFight", { "asleep", "awake" } },
		{ "woken", { "2s", "30s" } },
	},
	cell = function(c)
		T.fight = false
		Hand(true)
		Frames(15) -- (out of the last cell's Calm Timer)
		T.fight = true
		wow.Fire("PLAYER_REGEN_DISABLED")
		Frames(5)
		if c.inFight == "asleep" then Hand(false) end
		Frames(15)
		T.fight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		Frames(c.woken == "2s" and 2 or 30)
		Hand(true)
		Frames(0.1)
		local live = ns.DirectorLive() and "" or " (asleep!)"
		if ns.CombatWaitOver("run", T.now) then return "free" .. live end
		-- (Whole seconds left of the Calm Timer, counted back from when it lets go.)
		local left = 0
		while not ns.CombatWaitOver("run", T.now + left) and left < 60 do left = left + 1 end
		return ("waits %ds"):format(left) .. live
	end,
	pins = {
		{ "woken=2s", "waits 8s" },
		{ "woken=30s", "free" },
	},
})
