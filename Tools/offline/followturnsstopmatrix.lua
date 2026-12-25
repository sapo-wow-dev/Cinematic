-- Follow Turns (Camera/CameraFollower.lua) stopped by /cine panic, and through two fights close together (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-25-follow-turns-stops.md):
--   python -I Tools/offline/run.py Tools/offline/followturnsstopmatrix.lua [forever|retail] < /dev/null
-- follow-turns-panic (B157): a turn key pressed, or a glide under way, or the drift back after a fight waiting, with
-- Cinematic stopped or not: does the view move, is the game's own follow held off after.
-- follow-turns-two-fights (B158): the view left off behind you by a fight Follow Turns may not run in; the next fight
-- begins before or after its drift back is due, or none does; you move in it or not. Outcome: where the view ends.
local client = arg and arg[1] or "forever"
local now, fight, facing, key, paused, flipped = 1000, false, 0, false, false, 0 -- (flipped: degrees the view was moved, either way)
local timers = {}
local follower
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	GetPlayerFacing = function() return math.rad(facing % 360) end
	FlipCameraYaw = function(by) flipped = flipped + math.abs(by) end
	C_Timer = C_Timer or {}
	C_Timer.After = function(secs, fn) timers[#timers + 1] = { at = now + secs, fn = fn } end
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		local source = debug.getinfo(2, "S")
		local up = debug.getinfo(3, "S")
		if not follower and (source and tostring(source.source):find("CameraFollower", 1, true)
			or up and tostring(up.source):find("CameraFollower", 1, true)) then follower = frame end
		return frame
	end
end)
-- luacheck: pop
if not follower then error("Follow Turns' frame not found") end
local allowed = true
ns.FollowAnywhereOn = function() return allowed and not (fight and ns.keptOut) end
ns.TurnKeyHeld = function() return key end
ns.CallCameraFunction = function(_, by) flipped = flipped + math.abs(by) end
ns.IsSuspended = function() return paused end
ns.OnTaxi = function() return false end
ns.LastCameraDrag = function() return 0 end
ns.IsMouseOnCamera = function() return false end
ns.MoveFollowQuiet = function() return false end
ns.MoveFollowKeepsReady = function() return false end
ns.MoveFollowUnknown = function() end
ns.CameraHolder = function() end
ns.YourFollowStyle = function() return "0" end
ns.FollowTurnsAsk = function() end
ns.activeCam, ns.playerMoving = nil, false
ns.lastCinematic = true

local function Run(seconds, turn)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		now = now + 1 / 60
		if turn then facing = facing + turn / 60 end
		for i = #timers, 1, -1 do
			if timers[i].at <= now then table.remove(timers, i).fn() end
		end
		local update = follower:GetScript("OnUpdate")
		if update and follower:IsShown() then update(follower, 1 / 60) end
	end
end
local function Event(event)
	follower:GetScript("OnEvent")(follower, event)
end
local function Fresh()
	fight, key, paused, ns.keptOut, ns.playerMoving, timers = false, false, false, false, false, {}
	Event("PLAYER_ENTERING_WORLD")
	now = now + 100
end
local function Turn(degrees)
	key = true
	ns.FollowTurnsKey()
	Run(0.5, degrees / 0.5)
	key = false
end
local function Where()
	local off, _, held = ns.FollowTurnsState()
	return (math.abs(off) < 0.1 and "behind you" or "left off behind you") .. (held and ", game follow off" or "")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "follow-turns-panic",
	fixed = { client = client },
	dims = { { "stopped", { "no", "yes" } }, { "when", { "key", "gliding", "waiting", "fight" } } },
	cell = function(c)
		Fresh()
		local function Panic()
			if c.stopped ~= "yes" then return end
			paused = true
			for _, set in ipairs(ns.cvarSets) do if set.active then ns.ApplyCVarSet(set, false) end end
		end
		if c.when == "key" then
			Panic()
			flipped = 0
			Turn(90)
		elseif c.when == "gliding" then
			Turn(90)
			Panic()
			flipped = 0
		else
			ns.keptOut = true
			Turn(90)
			fight = true
			Event("PLAYER_REGEN_DISABLED")
			Run(0.5)
			if c.when == "fight" then Panic() end
			fight = false
			Event("PLAYER_REGEN_ENABLED")
			if c.when == "waiting" then Panic() end
			flipped = 0
		end
		Run(12)
		return (flipped > 0.01 and "view moved" or "view left alone")
			.. (select(3, ns.FollowTurnsState()) and ", game follow off" or "")
	end,
	pins = { { "stopped=no", "view moved" }, { "stopped=yes", "view left alone" } },
})
Matrix.Run({
	name = "follow-turns-two-fights",
	fixed = { client = client },
	dims = { { "keptout", { "yes", "no" } }, { "next", { "none", "soon", "late" } }, { "moved", { "no", "yes" } },
		{ "style", { "yours", "never" } } },
	cell = function(c)
		Fresh()
		ns.keptOut = c.keptout == "yes"
		ns.YourFollowStyle = function() return c.style == "never" and "0" or "1" end
		Turn(90)
		local function Fight(move)
			fight = true
			Event("PLAYER_REGEN_DISABLED")
			Run(2)
			if move then Event("PLAYER_STARTED_MOVING") end
			Run(2)
			fight = false
			Event("PLAYER_REGEN_ENABLED")
		end
		Fight(false)
		if c.next ~= "none" then
			Run(c.next == "soon" and 1 or 12)
			Fight(c.moved == "yes")
		end
		Run(12)
		return Where()
	end,
	pins = { { "", "behind you" } },
})
