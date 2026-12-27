-- The one follower (Follow Turns, FollowTurns.lua's tab; Tools/follow-camera-audit.md, 2026-12-24): where no camera of
-- ours has the view, your turns don't drag it along. One number says how far the view is off behind you; every frame
-- what you turned is taken back out of the view, and a spring eases it round behind you, starting and stopping softly.
-- A tap, a corner and a 180 are the same motion.
--   The view is moved with FlipCameraYaw (rule forever.camera.flipcamerayaw, filmed: any angle, shown in the frame it is
-- asked, + the way a left turn takes the view). Never with MoveViewLeft: started in mid turn it once threw the view back
-- 145 degrees (forever.moveview.start-mid-key-turn-jumps).
--   During the RP walk and auto-run cameras too (the user, 2026-12-25: their own Follow your turns went): it runs along
-- with their script (ns.CameraScriptRides), whose sway waits while you turn and while it glides; their zoom and tilt go
-- on. Any other camera of ours has the view to itself, and so has the rest of a turn a script's own Follow step left
-- behind (Camera.lua, orbit.finishing).
--   The tab has one slider, Smoothness: Speed (followAnySpeed: how soft the spring is, and its top), shown as the seconds
-- a 180 takes to come round. The rest had controls till 2026-12-24 and are fixed for anyone who never changed them: Wait
-- (how long it holds after a turn), Follow while turning (how far off before it follows with the key still down; Off: it
-- holds till you stop), Quicker after a big turn (a higher top once the key is up), Quicker while steering a lot (a
-- tighter spring), Drift back (after a fight). A value saved then still counts; Reset page puts it back.
--   A fight changes nothing (the user, 2026-12-24: it stayed out of fights before): the Show in row decides there too. Only
-- where that row, or CineMode ending for the fight, keeps it out does the count wait for the fight's end (Drift back).
--   What ends the count (the view stays where it is, and the next walk's swing of the game's brings it round,
-- Camera.lua's Follow while moving): a real drag of yours, you steering with the mouse, a camera of ours taking the view,
-- the tab going off. What doesn't: a click (shorter than ns.CAMERA_CLICK_SECS), starting or ending a walk.
--   The angle can be lost: the game never says where the view points. A drag leaves it anywhere, and every glide would end
-- at that same wrong angle. So with the view dragged, a turn on the spot leaves it where it is, and your next walk's swing
-- brings it round (the user, 2026-12-25; the game's saved view does it standing still, but in under half a second and
-- nothing slows it: too fast). A glide cut short because Follow Turns went off here (CineMode ended) is another matter:
-- its angle is known, kept, and your next turn key glides it home at your Speed.
--   The game's own swing keeps what FlipCameraYaw turned: it ends off behind you by all we flipped and never flipped back
-- (run q6341: a tap held, 12 degrees off after the walk; a cut-short glide of 64 stayed 64 off through every walk till a
-- reload). So it's summed, and taken back evenly as a walk's swing runs.
--   The right button keeps it too: it turns you to the view but for what we flipped, so you ran at that angle for as long
-- as you held it (run q10dc; a player, 2026-12-26: "it runs at 40 degrees left", B216). So while you steer, what we flipped
-- is what the view is off by, whatever was counted before, and the spring brings it round (Steer).
-- Cost of that: a compare or two per mouse press and turn key; one more a frame while awake; no garbage but a log line.
-- Cost: nothing at rest (its frame hidden: no OnUpdate). While a turn key is down or the view is off: one facing read, a few compares, the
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
local BACK_RATE, BACK_LEAST, BACK_MOST = 60, 1, 2.4 -- what we flipped, taken back in a walk's swing: degrees a second, seconds (the swing's own: 2.5)

-- off: how far the view is from behind you (degrees, left positive; past a half turn while you spin on).
-- v: how fast the spring moves it (degrees a second). since: when this count began (a drag after it ends it).
-- turn1 to turn3: when your last three turns began. resumeAt: the drift back after a fight is due then (0: none).
-- held: a fight it may not run in has the count waiting.
local f = { off = 0, v = 0, facing = nil, following = false, turnedAt = LONG_AGO, since = 0, awake = false, resumeAt = 0,
	held = false, movedInFight = false, wasTurning = false, turn1 = LONG_AGO, turn2 = LONG_AGO, turn3 = LONG_AGO,
	-- lost: why nobody knows the view's angle (nil: known). judgedAt: when that was last worked out. told: the log has it.
	-- kept: the angle a glide was cut short at. stay: a turn on the spot with the angle lost, the view left where it is.
	lost = nil, judgedAt = LONG_AGO, told = false, kept = nil, stay = false,
	-- sent: all our FlipCameraYaw since the world loaded, summed (0: all of it flipped back). backUntil: it is being taken back till then (0: not).
	sent = 0, backUntil = 0,
	-- steering: you steer with the mouse, and the view is off by sent alone.
	steering = false }
-- Your mouse on the camera: when each button went down, your facing as the right one did (the hooks below).
-- behind: the view was behind you then. both: the right one was let go first, the view behind you, the left one still down.
-- look: mouselook started by a call (Mouse Look), not stopped yet.
local mouse = { left = nil, right = nil, facing = nil, behind = false, both = false, look = false }
local frame = CreateFrame("Frame") -- (shown only while awake: its loop is set once, below, and runs only then)
frame:Hide()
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

ns.FacingDegrees = Facing -- (Follow Turns' picture turns with you)

local function Wake()
	if f.awake then return end
	f.awake = true
	f.facing = Facing() -- (read as the key goes down, so the turn's very first frame counts)
	frame:Show()
end
local function Sleep()
	if not f.awake then return end
	f.awake, f.facing, f.wasTurning, f.steering, f.backUntil = false, nil, false, false, 0
	frame:Hide()
	ns.CameraScriptTurnsWait(false)
end
local function Clear()
	f.off, f.v, f.following, f.resumeAt, f.held, f.stay = 0, 0, false, 0, false, false
	HoldStyle(false)
	ns.CameraScriptTurnsWait(false)
end
-- The view's angle isn't known from here on, or it is again.
local function Lose(why) f.lost, f.judgedAt, f.kept, f.told = why, GetTime(), nil, false end
local function Known() f.lost, f.judgedAt, f.kept = nil, GetTime(), nil end
ns.FollowTurnsKnown = Known -- (Camera.lua: a walk's swing brought it all the way round)
-- The count given up with the view off behind you: nobody knows its angle from here on. keep: nothing but you turning moves
-- the view meanwhile, and it goes along with that, so the angle is kept for your next turn key.
local function Drop(why, keep)
	if f.off ~= 0 then
		ns.Log("state", ("follow turns let go %.0f deg off behind you: %s"):format(f.off, why))
		ns.MoveFollowUnknown()
		keep = keep and not f.lost and ns.LastCameraDrag() <= f.since
		Lose(why)
		if keep then f.kept = (f.off + 180) % 360 - 180 end
	end
	Clear()
end
-- A camera of ours has the view, or a walk's swing of your own follow style: a kept angle is no longer true.
function ns.FollowTurnsForget() f.kept = nil end

local function Flip(by)
	f.sent = (f.sent + by + 180) % 360 - 180
	if math.abs(f.sent) < 0.01 then f.sent = 0 end
	ns.CallCameraFunction("FlipCameraYaw", by)
end
-- The game's swing begins: what we flipped is taken back during it.
local function TakeBack()
	if f.sent == 0 then return end
	f.backUntil = GetTime() + math.max(BACK_LEAST, math.min(BACK_MOST, math.abs(f.sent) / BACK_RATE))
	Wake()
end

-- A camera of ours with the view to itself: any but the RP walk and auto-run cameras, which this runs along with
-- (ns.CameraScriptRides; their name also lingers in ns.activeCam a moment before and after their script plays).
local function StaysOut()
	if ns.OnTaxi() then return true end
	local cam = ns.activeCam
	if cam == nil or ns.CameraScriptRides() then return false end
	return not ((cam == "run" or cam == "walk") and ns.PlayingCameraScript() == nil)
end
ns.FollowTurnsStaysOut = StaysOut -- (the tab's picture)
-- A camera of ours is moving the view (their lock). (Your own hold is asked apart: a click doesn't end this.)
-- (Not a script this runs along with, nor what one leaves behind it: its zoom speed easing back to yours.)
local function Taken()
	local holder = ns.CameraHolder("turns", true)
	if holder == nil or holder == "you" then return false end
	-- (A zoom back to your distance turns nothing: a fight ending the auto-run camera left the view hanging 4 s.)
	if holder == "quest" and ns.QuestCamOnlyZooms() then return false end
	return holder ~= "script" or not ns.CameraScriptRides() and ns.PlayingCameraScript() ~= nil
end
-- (Along with one of those scripts it holds nothing: the zoom and the tilt go on through a glide.)
ns.RegisterCamera("turns", function() return f.v ~= 0 and not ns.CameraScriptRides() end)

local function Allowed()
	return type(_G.FlipCameraYaw) == "function" and not ns.IsSuspended() and ns.FollowAnywhereOn and ns.FollowAnywhereOn()
		and (ns.lastCinematic or ns.db.outsideCineCameras ~= false)
end

-- One frame of a critically damped spring, no faster than top. Worked out exactly, so one long frame lands where many
-- short ones would. Returns how far the view moves.
-- (s: the count, its off and v; f, or the settings page's picture's own.)
local function Spring(s, dt, smooth, top)
	local w = 2 / smooth
	local reach = top * smooth
	local pull = math.max(-reach, math.min(reach, s.off))
	local fade = math.exp(-w * dt)
	local step = (s.v + w * pull) * dt
	s.v = (s.v - w * step) * fade
	return (pull + step) * fade - pull
end

-- A pretend 180 by the turn key, for the tab's picture and its Smoothness: the glide's own sums as a new player has it
-- (following from 30 degrees, quicker after a big turn), at a Speed (1 at the default). s: { off, v, left, way }, left the
-- degrees still to turn, way 1 to your left and -1 to your right. A frame of it; true once the view is back behind you. No tables made.
local TRY_RATE, TRY_CHASE, TRY_NEAR = 180, 30, 10 -- degrees a second (the game's TurnSpeed), degrees, degrees
function ns.FollowTurnsTry(s, dt, speed)
	local turning = s.left > 0
	local turned = math.min(s.left, TRY_RATE * dt)
	s.left = s.left - turned
	s.off = s.off - turned * s.way
	if not turning or math.abs(s.off) >= TRY_CHASE or s.v ~= 0 then
		s.off = s.off + Spring(s, dt, SMOOTH / speed, math.min((turning and TOP_KEY or TOP_BIG) * speed, TOP_CAP))
	end
	return not turning and math.abs(s.off) < DONE_DEG and math.abs(s.v) < DONE_SPEED
end
-- Smoothness: the seconds the view takes to come round (within 10 degrees) once you let go after a 180, at a Speed.
local try = { off = 0, v = 0, left = 0, way = 1 }
local function TrySeconds(speed)
	try.off, try.v, try.left = 0, 0, 180
	local seconds = 0
	for _ = 1, 1200 do -- (10 seconds after a second of turning is the slowest Speed there is)
		local turning = try.left > 0
		ns.FollowTurnsTry(try, 1 / 60, speed)
		if not turning then
			seconds = seconds + 1 / 60
			if math.abs(try.off) <= TRY_NEAR then break end
		end
	end
	return seconds
end
-- (Asked as the page refreshes and its slider moves: worked out again only for another Speed.)
local known = { speed = nil, seconds = 0 }
function ns.FollowTurnsSeconds(speed)
	if known.speed ~= speed then known.speed, known.seconds = speed, TrySeconds(speed) end
	return known.seconds
end
-- The Speed (a multiple of the default) that takes these seconds, between least and most. (16 tries: under 0.01 s off.)
function ns.FollowTurnsSpeedFor(seconds, least, most)
	for _ = 1, 16 do
		local middle = (least + most) / 2
		if TrySeconds(middle) > seconds then least = middle else most = middle end
	end
	return (least + most) / 2
end

-- Three turns begun within the last few seconds: steering a lot.
local function Steering(now, turning)
	if turning and not f.wasTurning then
		f.turn3, f.turn2, f.turn1 = f.turn2, f.turn1, now
	end
	f.wasTurning = turning
	return now - f.turn3 <= STEER_WINDOW and ns.FollowTurnsSteer()
end

-- You steer with the mouse: the right button held (longer than a click, or it turned you), or Mouse Look.
local function Steers(now, key, turned)
	if not (IsMouselooking and IsMouselooking()) or ns.IsSuspended() or ns.OnTaxi() then return false end
	if ns.MouseLookOn and ns.MouseLookOn() then return true end
	return mouse.right ~= nil and (now - mouse.right >= ns.CAMERA_CLICK_SECS or turned ~= 0 and not key)
end
-- A frame of it: the view brought round by what we flipped, at your Smoothness. (Follow Turns off by now, or not in this
-- fight: all the same, the angle is of its making.)
local function Steer(now, dt)
	if not f.steering then
		f.steering, f.following = true, true
		f.held, f.resumeAt, f.backUntil, f.stay = false, 0, 0, false
		f.off = f.sent
		Known()
		ns.Log("state", ("follow turns: you steer, %.0f deg of ours brought round"):format(f.off))
	end
	f.since = now
	local speed = ns.FollowTurnsSpeed()
	Flip(Spring(f, dt, SMOOTH / speed, math.min((ns.FollowTurnsCorners() and TOP_BIG or TOP) * speed, TOP_CAP)))
	f.off = f.sent
	if math.abs(f.off) < DONE_DEG and math.abs(f.v) < DONE_SPEED then
		Flip(-f.off)
		Clear()
	end
end

local function Step(_, dt)
	local now, key = GetTime(), ns.TurnKeyHeld()
	local facing, turned = Facing(), 0
	if facing and f.facing then turned = (facing - f.facing + 180) % 360 - 180 end
	f.facing = facing
	if f.sent ~= 0 then
		if Steers(now, key, turned) then Steer(now, dt) return end
		-- (The right button just went down: a click, or steering?)
		if mouse.right and not key and now - mouse.right <= ns.CAMERA_CLICK_SECS + 0.1 then
			f.v = 0
			if f.backUntil ~= 0 then f.backUntil = f.backUntil + dt end -- (the time a click takes isn't made up after it, B217)
			return
		end
	end
	f.steering = false
	if f.backUntil ~= 0 then
		-- (You stopped, or have the camera: the rest at the next walk. /cine panic: it stops here, B157.)
		if not ns.playerMoving or ns.IsMouseOnCamera() or ns.IsSuspended() then
			f.backUntil = 0
		else
			local left = f.backUntil - now
			Flip(left > dt and -f.sent * dt / left or -f.sent)
			if f.sent == 0 then f.backUntil = 0 end
			return
		end
	end
	if not Allowed() then
		if ns.IsSuspended() then -- (/cine panic: nothing waits for the fight's end)
			Drop("Cinematic is stopped")
		elseif InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) then -- (not in this fight: the count waits for its end)
			f.v, f.held = 0, f.off ~= 0
			HoldStyle(false)
		else
			Drop("Follow Turns is off here", true)
		end
		Sleep()
		return
	end
	f.held = false
	if StaysOut() then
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
	local steering = pressed and IsMouselooking and IsMouselooking()
	-- (Mouselook that turned you: the view is behind you now, however short the press, so the count is no longer true.)
	if steering and turned ~= 0 and not key then
		if f.off ~= 0 then Drop("you steered with the mouse") end
		if f.lost then Known() end
	end
	if ns.MoveFollowQuiet(now) or ns.orbit.finishing or ns.orbit.finishPending or Taken()
		or pressed and (f.off == 0 or steering) then
		f.v = 0
		return
	end

	local turning = key or dt > 0 and math.abs(turned) / dt > TURN_RATE
	local often = Steering(now, turning)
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
	-- (The angle lost, a turn on the spot: the view stays where it is, your next walk's swing brings all of it round. Only
	-- where that swing comes: Follow while moving on. Else, and in mid walk, the turn is glided back as ever.)
	if f.lost and ns.MoveFollowSwung() then Known() end
	f.stay = f.lost ~= nil and facing ~= nil and (turning or f.stay) and ns.MoveFollowKeepsReady()
	if f.stay then
		f.following = false
		if not turning and f.v == 0 then Clear() Sleep() return end
	elseif turning and chase <= 0 then
		f.following = false
	elseif not f.following then
		if turning then
			f.following = math.abs(f.off) >= chase
		else
			local wait = ns.FollowAnywhereWait()
			if often then wait = math.min(wait, STEER_WAIT) end
			f.following = now - f.turnedAt >= wait
		end
	end
	local moved
	if f.following and not pressed then
		local speed = ns.FollowTurnsSpeed()
		local smooth, top = SMOOTH / speed, TOP
		if ns.FollowTurnsCorners() then top = turning and TOP_KEY or TOP_BIG end
		if often then smooth = smooth / STEER_TIGHTER end
		moved = Spring(f, dt, smooth,math.min(top * speed, TOP_CAP))
	else
		f.v = math.abs(f.v) > DONE_SPEED and f.v * math.exp(-dt / BRAKE) or 0
		moved = f.v * dt
	end
	f.off = f.off + moved
	if not turning and math.abs(f.off) < DONE_DEG and math.abs(f.v) < DONE_SPEED then
		moved = moved - f.off
		f.off, f.v, f.following = 0, 0, false
	end
	if moved ~= turned then Flip(moved - turned) end
	HoldStyle(f.off ~= 0 and not ns.MoveFollowKeepsReady())
	ns.CameraScriptTurnsWait(turning or f.off ~= 0) -- (the RP walk and auto-run cameras' sway waits, then carries on)
end

-- (An error in it, over and over: turned off, as every loop of ours, and the count and the hold on the game's follow let
-- go. The same on a safety stop. Set once: a wrapper made at each turn key would be garbage. B159.)
ns.SetOnUpdate(frame, Step, function()
	Drop("Follow Turns stopped")
	Sleep()
end)

-- A turn key went down (Camera.lua's hook on the game's own key functions).
function ns.FollowTurnsKey()
	if not Allowed() then return end
	if f.off == 0 then
		-- (A view moved by nothing the buttons below saw: your camera keys, the gamepad's stick. The slack: the same press
		-- noted a frame later.)
		if ns.MoveFollowSwung() then
			Known()
		elseif ns.LastCameraDrag() > f.judgedAt + 0.1 and not (IsMouselooking and IsMouselooking()) then
			Lose("you moved the camera")
		end
		if f.kept and Facing() then
			ns.Log("state", ("follow turns: taking up the %.0f deg a glide was cut short at"):format(f.kept))
			f.off, f.since = f.kept, GetTime()
			Known()
			ns.MoveFollowKnown()
		elseif f.lost then
			ns.MoveFollowUnknown() -- (your next walk: the game's swing brings all of it round)
			if not f.told then
				f.told = true
				ns.Log("state", "follow turns: the view's angle is lost, your next walk brings it round: " .. f.lost)
			end
		end
	end
	if not f.awake then Wake() end
end

-- Your mouse on the camera. The left button alone turns the view off you; the right one turns you to the view, so it is
-- behind you again (your facing says it did), but for what we flipped (Steer). Neither counts for a click.
local function LeftAlone(now)
	if mouse.left and not mouse.right and now - mouse.left >= ns.CAMERA_CLICK_SECS then Lose("you moved the camera") end
end
local function Hook(name, fn) if _G[name] then hooksecurefunc(name, fn) end end
-- You let go of steering with nothing of ours left in the view: it is behind you, and your next turn is followed at once
-- (Camera.lua, ns.MoveFollowSteered: no wait for a swing of the game's, as after a drag).
local function Steered()
	if f.off == 0 and f.sent == 0 then ns.MoveFollowSteered() end
end
Hook("CameraOrSelectOrMoveStart", function()
	LeftAlone(GetTime()) -- (still down for all we know: its let-go got lost)
	mouse.left, mouse.both = GetTime(), false
end)
Hook("CameraOrSelectOrMoveStop", function()
	LeftAlone(GetTime())
	-- (Running with both buttons, the right one let go just before this one.)
	if mouse.both and mouse.left and GetTime() - mouse.left < ns.CAMERA_CLICK_SECS then Steered() end
	mouse.left, mouse.both = nil, false
end)
Hook("TurnOrActionStart", function()
	LeftAlone(GetTime())
	mouse.right, mouse.facing = GetTime(), Facing()
	mouse.behind = not f.lost and ns.MoveFollowBehind()
	if f.sent ~= 0 then Wake() end
end)
Hook("TurnOrActionStop", function()
	local now, facing = GetTime(), Facing()
	if mouse.right then
		local by = facing and mouse.facing and math.abs((facing - mouse.facing + 180) % 360 - 180) or 0
		if by > 0.5 and f.off == 0 then Known() else f.judgedAt = math.max(f.judgedAt, now) end
		-- (Held without turning, straight ahead: behind you if it was before. A click as a turn key turns you: that was the key.)
		if mouse.behind or by > 0.5 and (now - mouse.right >= ns.CAMERA_CLICK_SECS or not ns.TurnKeyHeld()) then
			if mouse.left then mouse.both = true else Steered() end
		end
	end
	mouse.right = nil
	if f.steering then -- (let go partway: no drag of yours, and your last frame's turn no key's: the rest is glided on)
		f.since, f.facing = now, facing
		if mouse.left then Drop("you moved the camera") end -- (the left one drags on: the rest at your next walk or steering)
	end
	if mouse.left then mouse.left = now end -- (from here the left one has it alone)
end)
-- (Mouse Look, MouseLook.lua.)
Hook("MouselookStart", function()
	mouse.look = true
	if f.sent ~= 0 then Wake() end
end)
Hook("MouselookStop", function()
	if ns.MouseLookWanted and f.off == 0 then Known() end
	if mouse.look then mouse.look = false Steered() end -- (a stop with nothing begun says nothing of the view)
	if f.steering then f.since, f.facing = GetTime(), Facing() end
end)
-- The game's swing is about to bring the view round, all of it (Follow while moving, as you start walking).
function ns.FollowTurnsHandOver()
	f.kept = nil
	if f.steering then return end -- (you set off with the right button held: Steer has it)
	Clear()
	TakeBack()
end
-- A turn another follow of ours had to stop counting, with a fight's start: glided on from here, or kept for the fight's
-- end where this may not run in it. Whether it was taken.
function ns.FollowTurnsTake(off)
	local now = Allowed()
	if not now and (ns.IsSuspended() or ns.FollowTurnsDrift() <= 0) then return false end
	f.off, f.v, f.following, f.since, f.held = off, 0, false, GetTime(), not now
	if now then Wake() end
	return true
end
-- Where the view is and how fast it moves (the tab's picture, ns.GetTurnOffset; tests, ns.GetTurnDebug).
function ns.FollowTurnsState() return f.off, f.v, STYLE.active or false end
-- Why the view's angle is lost (nil: known), the angle kept from a glide cut short, what we flipped in all,
-- whether that is being taken back in a walk, and whether while you steer (tests).
function ns.FollowTurnsLost() return f.lost, f.kept, f.sent, f.backUntil ~= 0, f.steering end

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
		if f.off == 0 and (f.kept or f.sent ~= 0) and GetCVar("cameraSmoothStyle") ~= "0" then -- (the game's follow swings the view: yours, or ours held ready)
			f.kept = nil
			TakeBack()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		f.movedInFight = ns.playerMoving
		ns.FollowTurnsAsk() -- (the row's rule may say otherwise in a fight: read again at the next frame)
		-- (The drift back after the last fight still to come: it waits for this one's end instead. Its timer does nothing
		-- in a fight, so the view stayed off behind you till the next turn key. B158.)
		if f.resumeAt ~= 0 and f.off ~= 0 then
			f.resumeAt, f.held = 0, true
			HoldStyle(false)
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		ns.FollowTurnsAsk()
		if f.off == 0 or not f.held then return end
		f.held = false
		if ns.IsSuspended() then
			Drop("Cinematic is stopped")
		elseif ns.LastCameraDrag() > f.since then
			Drop("you moved the camera in the fight")
		elseif f.movedInFight and ns.YourFollowStyle() ~= "0" then
			Clear() -- (your own Camera Following Style brought the view round as you moved)
		else
			DriftSoon()
		end
	else -- (a loading screen: counted afresh)
		Clear()
		Sleep()
		Known() -- (the world loaded puts the view behind you: run q7f9e, side-on before a /reload, from behind after it;
		-- another loading screen is taken alike, not checked)
		f.sent, f.backUntil = 0, 0
	end
end)
end) -- (ns.Module "cameras")
