-- The one follower (Follow Turns, FollowTurns.lua's tab; Tools/follow-camera-audit.md, 2026-12-24): where no camera of
-- ours has the view, your turns don't drag it along. One number says how far the view is off behind you; every frame
-- what you turned is taken back out of the view, and a spring eases it round behind you, starting and stopping softly.
-- A tap, a corner and a 180 are the same motion.
--   The view is moved with FlipCameraYaw (rule forever.camera.flipcamerayaw, filmed: any angle, shown in the frame it is
-- asked, + the way a left turn takes the view). Never with MoveViewLeft: started in mid turn it once threw the view back
-- 145 degrees (forever.moveview.start-mid-key-turn-jumps).
--   The Auto-run Cam and the RP Walk Cam keep their own (CameraScripts.lua), and so does the rest of a turn one of them
-- left behind (Camera.lua, orbit.finishing): this stays out while they run.
--   The tab's settings: Wait (how long it holds after a turn), Speed (how soft the spring is, and its top), Follow while
-- turning (how far off before it follows with the key still down; Off: it holds till you stop), Quicker after a big turn
-- (a higher top once the key is up), Quicker while steering a lot (a tighter spring), Drift back (after a fight).
--   What ends the count (the view stays where it is, and the next walk's swing of the game's brings it round,
-- Camera.lua's Follow while moving): a real drag of yours, a camera of ours taking the view, the tab going off.
-- What doesn't: a click (shorter than ns.CAMERA_CLICK_SECS), a fight (it waits, then goes on), starting or ending a walk.
-- Cost: nothing at rest (no OnUpdate). While a turn key is down or the view is off: one facing read, a few compares, the
-- cameras' lock asked (as the old glide did) and one FlipCameraYaw (0.021 ms in game) a frame. No tables or strings made.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Camera/CameraFollower.lua")
ns.Module("cameras", function() -- (only with Cameras loaded, Modules.lua)

local SMOOTH = 0.7      -- the spring at Speed 40: about how many seconds behind it runs (bigger is softer)
local TOP = 55          -- degrees a second at Speed 40, at most
local TOP_KEY, TOP_BIG = 75, 140 -- ...with Quicker after a big turn: the key still down (faster read as whirling), and up
local TOP_CAP = 180     -- ...whatever Speed says
local STEER_TIGHTER, STEER_WAIT = 1.4, 0.3 -- steering a lot: the spring's time over this; the Wait at most this
local STEER_WINDOW = 4  -- three turns begun within this many seconds are steering a lot
local BRAKE = 0.08      -- seconds: a glide told to hold still slows down over about this
local TURN_RATE = 20    -- degrees a second: faster is you turning (a key held counts whatever the rate)
local DONE_DEG, DONE_SPEED = 0.05, 0.5 -- there: closer and slower than this
local LONG_AGO = -math.huge

-- off: how far the view is from behind you (degrees, left positive; past a half turn while you spin on).
-- v: how fast the spring moves it (degrees a second). since: when this count began (a drag after it ends it).
-- turn1 to turn3: when your last three turns began. resumeAt: the drift back after a fight is due then (0: none).
local f = { off = 0, v = 0, facing = nil, following = false, turnedAt = LONG_AGO, since = 0, awake = false, resumeAt = 0,
	movedInFight = false, wasTurning = false, turn1 = LONG_AGO, turn2 = LONG_AGO, turn3 = LONG_AGO }
local frame = CreateFrame("Frame")
-- The game's own follow is off while the view is away from behind you, so the two don't pull against each other.
local STYLE = ns.CVarSet("Follow off: Follow Turns", "camera follow off while the view glides behind you",
	{ values = { cameraSmoothStyle = "0" } })

local function HoldStyle(on)
	if (STYLE.active or false) ~= on then ns.ApplyCVarSet(STYLE, on) end
end
-- (Follow while moving just took the setting: ours goes over it again. Camera.lua's MoveFollowCheck.)
function ns.FollowTurnsStyleAgain()
	if STYLE.active then
		ns.ApplyCVarSet(STYLE, false)
		ns.ApplyCVarSet(STYLE, true)
	end
end

local function Facing()
	local ok, facing = pcall(GetPlayerFacing)
	if ok and type(facing) == "number" and not (issecretvalue and issecretvalue(facing)) then return math.deg(facing) end
end

local Step
local function Wake()
	if f.awake then return end
	f.awake = true
	f.facing = Facing() -- (read as the key goes down, so the turn's very first frame counts)
	frame:SetScript("OnUpdate", Step)
end
local function Sleep()
	if not f.awake then return end
	f.awake, f.facing, f.wasTurning = false, nil, false
	frame:SetScript("OnUpdate", nil)
end
local function Clear()
	f.off, f.v, f.following, f.resumeAt = 0, 0, false, 0
	HoldStyle(false)
end
-- The count given up with the view off behind you: nobody knows its angle from here on.
local function Drop(why)
	if f.off ~= 0 then
		ns.Log("state", ("follow turns let go %.0f deg off behind you: %s"):format(f.off, why))
		ns.MoveFollowUnknown()
	end
	Clear()
end

-- A camera of ours is moving the view (their lock). (Your own hold is asked apart: a click doesn't end this.)
local function Taken()
	local holder = ns.CameraHolder("turns", true)
	return holder ~= nil and holder ~= "you"
end
ns.RegisterCamera("turns", function() return f.v ~= 0 end)

local function Allowed()
	return type(_G.FlipCameraYaw) == "function" and ns.FollowAnywhereOn and ns.FollowAnywhereOn()
		and (ns.lastCinematic or ns.db.outsideCineCameras ~= false)
end

-- One frame of a critically damped spring, no faster than top. Worked out exactly, so one long frame lands where many
-- short ones would. Returns how far the view moves.
local function Spring(dt, smooth, top)
	local w = 2 / smooth
	local reach = top * smooth
	local pull = math.max(-reach, math.min(reach, f.off))
	local fade = math.exp(-w * dt)
	local step = (f.v + w * pull) * dt
	f.v = (f.v - w * step) * fade
	return (pull + step) * fade - pull
end

-- Three turns begun within the last few seconds: steering a lot.
local function Steering(now, turning)
	if turning and not f.wasTurning then
		f.turn3, f.turn2, f.turn1 = f.turn2, f.turn1, now
	end
	f.wasTurning = turning
	return now - f.turn3 <= STEER_WINDOW and ns.FollowTurnsSteer("any")
end

function Step(_, dt)
	local now, key = GetTime(), ns.TurnKeyHeld()
	local facing, turned = Facing(), 0
	if facing and f.facing then turned = (facing - f.facing + 180) % 360 - 180 end
	f.facing = facing
	if InCombatLockdown() then f.v = 0 HoldStyle(false) Sleep() return end -- (the count waits for the fight's end)
	if not Allowed() then Drop("Follow Turns is off here") Sleep() return end
	if ns.activeCam ~= nil or ns.OnTaxi() then
		Drop("a camera of ours has the view")
		if not key then Sleep() end
		return
	end
	if f.off ~= 0 and ns.LastCameraDrag() > f.since then Drop("you moved the camera") end
	if f.off == 0 and not key then f.v = 0 Sleep() return end
	-- (After a fight, till the drift back is due: the timer wakes it, or a turn of yours takes it up now.)
	if f.resumeAt ~= 0 then
		if not key then Sleep() return end
		f.resumeAt = 0
	end
	-- Out for now, the count kept: the view goes along with you, so it stays as far off as it is. The game's swing is
	-- bringing it round, another camera is still easing out, or your mouse is on the camera.
	local pressed = ns.IsMouseOnCamera()
	if ns.MoveFollowQuiet(now) or ns.orbit.finishing or ns.orbit.finishPending or Taken()
		or pressed and (f.off == 0 or IsMouselooking and IsMouselooking()) then
		f.v = 0
		return
	end

	local turning = key or dt > 0 and math.abs(turned) / dt > TURN_RATE
	local steering = Steering(now, turning)
	if turning then f.turnedAt = now end
	if f.off == 0 and turned ~= 0 then f.since = now end
	local before = f.off
	f.off = before - turned
	-- (A full spin leaves the view where it began: the short way round, once you no longer turn further from it.)
	if math.abs(f.off) > 180 and not (turning and math.abs(f.off) >= math.abs(before)) then
		f.off = (f.off + 180) % 360 - 180
	end

	-- Follow, or hold the view where it is?
	local chase = ns.FollowTurnsChase()
	if turning and chase <= 0 then
		f.following = false
	elseif not f.following then
		if turning then
			f.following = math.abs(f.off) >= chase
		else
			local wait = ns.FollowAnywhereWait()
			if steering then wait = math.min(wait, STEER_WAIT) end
			f.following = now - f.turnedAt >= wait
		end
	end
	local moved
	if f.following and not pressed then
		local speed = ns.FollowTurnsSpeed("any")
		local smooth, top = SMOOTH / speed, TOP
		if ns.FollowTurnsCorners("any") then top = turning and TOP_KEY or TOP_BIG end
		if steering then smooth = smooth / STEER_TIGHTER end
		moved = Spring(dt, smooth, math.min(top * speed, TOP_CAP))
	else
		f.v = math.abs(f.v) > DONE_SPEED and f.v * math.exp(-dt / BRAKE) or 0
		moved = f.v * dt
	end
	f.off = f.off + moved
	if not turning and math.abs(f.off) < DONE_DEG and math.abs(f.v) < DONE_SPEED then
		moved = moved - f.off
		f.off, f.v, f.following = 0, 0, false
	end
	if moved ~= turned then ns.CallCameraFunction("FlipCameraYaw", moved - turned) end
	HoldStyle(f.off ~= 0 and not ns.MoveFollowKeepsReady())
end

-- A turn key went down (Camera.lua's hook on the game's own key functions).
function ns.FollowTurnsKey()
	if not f.awake and not InCombatLockdown() and Allowed() then Wake() end
end
-- The game's swing is about to bring the view round, all of it (Follow while moving, as you start walking).
function ns.FollowTurnsHandOver() Clear() end
-- A turn another follow of ours had to stop counting, with a fight's start: kept here for its end.
function ns.FollowTurnsTake(off)
	f.off, f.v, f.following, f.since = off, 0, false, GetTime()
end
-- Where the view is and how fast it moves (the tab's picture, ns.GetTurnOffset; tests, ns.GetTurnDebug).
function ns.FollowTurnsState() return f.off, f.v, STYLE.active or false end

-- After a fight, the view still off behind you: it glides back once Drift back's seconds are over, standing or walking.
local function Resume()
	if f.resumeAt == 0 or f.off == 0 or InCombatLockdown() or GetTime() < f.resumeAt - 0.05 then return end
	ns.Log("state", ("drift back: gliding %.0f deg round behind you"):format(f.off))
	f.resumeAt, f.following = 0, true
	Wake()
end
local function DriftSoon()
	local drift = ns.FollowTurnsDrift()
	if drift <= 0 then Drop("Drift back is off") return end
	f.resumeAt, f.v, f.following = GetTime() + drift, 0, false
	HoldStyle(not ns.MoveFollowKeepsReady()) -- (a walk begun meanwhile: no swing of the game's over the glide to come)
	C_Timer.After(drift, Resume)
end
-- (Dev/FollowTurnsTest.lua: the state a fight leaves, without the fight.)
function ns.TurnDriftTest()
	if f.off == 0 then return false end
	DriftSoon()
	Sleep()
	return true
end

frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_STARTED_MOVING")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event) -- (a compare or two each, at rest)
	if event == "PLAYER_STARTED_MOVING" then
		f.movedInFight = true
	elseif event == "PLAYER_REGEN_DISABLED" then
		f.movedInFight, f.v = ns.playerMoving, 0
		HoldStyle(false)
		Sleep()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if f.off == 0 then return end
		if ns.LastCameraDrag() > f.since then
			Drop("you moved the camera in the fight")
		elseif f.movedInFight and ns.YourFollowStyle() ~= "0" then
			Clear() -- (your own Camera Following Style brought the view round as you moved)
		else
			DriftSoon()
		end
	else -- (a loading screen: counted afresh)
		Clear()
		Sleep()
	end
end)
end) -- (ns.Module "cameras")
