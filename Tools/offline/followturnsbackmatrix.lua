-- Follow Turns (Camera/CameraFollower.lua) taking back what it flipped as you walk off (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-27-follow-turns-back.md):
--   python -I Tools/offline/run.py Tools/offline/followturnsbackmatrix.lua [forever|retail] < /dev/null
-- follow-turns-back-stopped (B157): /cine panic in mid take-back, or as the walk ends. Outcome: does the view still move, and
-- again once you walk on with Cinematic running (nothing left waiting from before).
-- follow-turns-back-click (B217): a quick right click (0.15 s, no steering) at some point of it. Outcome: the fastest the
-- view then moves, against the even pace it began with, and whether all of it is taken back.
local client = arg and arg[1] or "forever"
local now, facing, key, paused = 1000, 0, false, false
local flips, hooks, follower = {}, {}, nil
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	GetPlayerFacing = function() return math.rad(facing % 360) end
	FlipCameraYaw = function() end
	IsMouselooking = function() return hooks.down == true end
	TurnOrActionStart, TurnOrActionStop = function() end, function() end
	hooksecurefunc = function(name, fn)
		if name == "TurnOrActionStart" or name == "TurnOrActionStop" then
			hooks[name] = hooks[name] or {}
			table.insert(hooks[name], fn)
		end
	end
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		local source, up = debug.getinfo(2, "S"), debug.getinfo(3, "S")
		if not follower and (source and tostring(source.source):find("CameraFollower", 1, true)
			or up and tostring(up.source):find("CameraFollower", 1, true)) then follower = frame end
		return frame
	end
end)
-- luacheck: pop
if not follower then error("Follow Turns' frame not found") end
ns.FollowAnywhereOn = function() return true end
ns.TurnKeyHeld = function() return key end
ns.CallCameraFunction = function(_, by) flips[#flips + 1] = { at = now, by = by } end
ns.IsSuspended = function() return paused end
ns.OnTaxi = function() return false end
ns.LastCameraDrag = function() return 0 end
ns.IsMouseOnCamera = function() return false end
ns.MoveFollowQuiet = function() return false end
ns.MoveFollowKeepsReady = function() return false end
ns.MoveFollowUnknown = function() end
ns.CameraHolder = function() end
ns.YourFollowStyle = function() return "1" end
ns.activeCam, ns.playerMoving = nil, false
ns.lastCinematic = true

local function Run(seconds, turn)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		now = now + 1 / 60
		if turn then facing = facing + turn / 60 end
		local update = follower:GetScript("OnUpdate")
		if update and follower:IsShown() then update(follower, 1 / 60) end
	end
end
local function Button(name) for _, fn in ipairs(hooks[name] or {}) do pcall(fn) end end
local function Sum()
	local sum = 0
	for _, flip in ipairs(flips) do sum = sum + flip.by end
	return (sum + 180) % 360 - 180
end
local function Moved(since)
	local moved = 0
	for _, flip in ipairs(flips) do if flip.at > since then moved = moved + math.abs(flip.by) end end
	return moved
end
-- A turn key's turn left in the view, then the first step of a walk: the take-back begins.
local function WalkOff()
	key, paused, ns.playerMoving, hooks.down = false, false, false, false
	follower:GetScript("OnEvent")(follower, "PLAYER_ENTERING_WORLD")
	now, flips = now + 100, {}
	key = true
	ns.FollowTurnsKey()
	Run(0.6, 120 / 0.6)
	key = false
	ns.playerMoving = true
	ns.FollowTurnsHandOver()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "follow-turns-back-stopped",
	fixed = { client = client },
	dims = { { "stopped", { "no", "yes" } }, { "walk", { "goes-on", "ends" } } },
	cell = function(c)
		WalkOff()
		Run(0.3)
		local at = now
		if c.stopped == "yes" then paused = true end
		if c.walk == "ends" then ns.playerMoving = false end
		Run(5)
		local first = Moved(at) > 0.01 and "view moved" or "view left alone"
		paused, ns.playerMoving, at = false, true, now
		Run(5)
		return first .. (Moved(at) > 0.01 and ", moved by itself later" or "")
	end,
	pins = { { "", "view left alone" }, { "stopped=no walk=goes-on", "view moved" } },
})
Matrix.Run({
	name = "follow-turns-back-click",
	fixed = { client = client },
	dims = { { "click", { "none", "early", "middle", "late" } } },
	cell = function(c)
		WalkOff()
		local began, whole = now, math.abs(Sum())
		Run(0.2)
		local pace = Moved(began) / 0.2
		local left = whole / pace - 0.2 -- (the seconds it would still take)
		local from = now
		if c.click ~= "none" then
			Run(c.click == "early" and 0.05 or c.click == "middle" and left / 2 or left - 0.1)
			hooks.down = true
			Button("TurnOrActionStart")
			Run(0.15)
			hooks.down = false
			Button("TurnOrActionStop")
		end
		Run(8)
		local most = 0
		for _, flip in ipairs(flips) do if flip.at > from then most = math.max(most, math.abs(flip.by) * 60 / pace) end end
		return (most < 1.05 and "even" or most < 3 and "faster" or "snaps") .. (math.abs(Sum()) < 0.1 and ", all of it back" or ", some left")
	end,
	pins = { { "", "even, all of it back" } },
})
