-- Follow Turns' frame loop failing over and over (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-25-follow-turns-breaker.md):
--   python -I Tools/offline/run.py Tools/offline/followturnsbreakermatrix.lua [forever|retail] < /dev/null
-- B159: its loop was set raw, so an error in it went to the game every frame. Each cell: a glide under way, then an
-- error in the loop never, once or every frame; how many of the next 10 seconds' frames reached the game as errors,
-- and what's left after: the view off behind you, the game's own follow held off, the loop running.
local client = arg and arg[1] or "forever"
local now, facing, key, failing = 1000, 0, false, false
local follower
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	GetPlayerFacing = function() return math.rad(facing % 360) end
	FlipCameraYaw = function() end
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
ns.CallCameraFunction = function() end
ns.IsSuspended = function() return false end
ns.Suspend = nil -- (an error repeating stops all of Cinematic too: not asked here)
ns.OnTaxi = function() return false end
ns.LastCameraDrag = function() return 0 end
ns.IsMouseOnCamera = function()
	if failing then
		if failing == "once" then failing = false end
		error("a pretend error")
	end
	return false
end
ns.MoveFollowQuiet = function() return false end
ns.MoveFollowKeepsReady = function() return false end
ns.MoveFollowUnknown = function() end
ns.CameraHolder = function() end
ns.activeCam, ns.lastCinematic = nil, true
local errors
local function Run(seconds, turn)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		now = now + 1 / 60
		if turn then facing = facing + turn / 60 end
		local update = follower:GetScript("OnUpdate")
		if update and follower:IsShown() and not pcall(update, follower, 1 / 60) then errors = errors + 1 end
	end
end
dofile("Tools/offline/matrix.lua").Run({
	name = "follow-turns-breaker",
	fixed = { client = client },
	dims = { { "error", { "none", "once", "always" } } }, -- (always last: its loop stays off, as after any breaker)
	cell = function(c)
		failing, errors, now = false, 0, now + 100
		follower:GetScript("OnEvent")(follower, "PLAYER_ENTERING_WORLD")
		key = true
		ns.FollowTurnsKey()
		Run(0.5, 180)
		key = false
		failing = c.error ~= "none" and c.error
		Run(10)
		failing = false
		local off, _, held = ns.FollowTurnsState()
		return ("%s errors, %s%s, loop %s"):format(errors == 0 and "no" or errors == 1 and "1" or "endless",
			math.abs(off) < 0.1 and "nothing left" or "count left", held and ", game follow held off" or "",
			follower:GetScript("OnUpdate") and follower:IsShown() and "running" or "off")
	end,
	pins = { { "", "no errors, nothing left, loop off" } },
})
