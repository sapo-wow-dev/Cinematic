-- A Follow Turns test step played before it's queued (dev tool, offline): the step's own code (Dev/FollowTurnsTest.lua) and
-- the real camera code on world.lua, with a pretend player who does what the boxes ask. Catches a step that errors, hangs
-- or measures nothing before it costs a game run.
--
--   python -I Tools/offline/run.py Tools/camera-sim/drystep.lua [client] [letgo] [step]
--
-- letgo: "late" (lets go when asked, default) or "early" (lets go of a held key too soon).
-- luacheck: ignore 111 112 113 121 122
local client, letgo, stepKey = ...
client, letgo, stepKey = client or "forever", letgo or "late", stepKey or "cancel" -- (step: cancel, fight, fightwalk, lostWalk, lostCut, steer, steered, midDrag, hold or keys)
local W = dofile("Tools/camera-sim/world.lua")(client, { tick = 1 / 60, frames = { "FollowTurnsTest" } })
local ns, me = W.ns, W.me
W.cvars.TurnSpeed, W.cvars.cameraSmoothTimeMin = "180", "0.1"
W.gameFollow = true
W.dragSwings = stepKey == "midDrag" or stepKey == "hold" -- (as the user reports it, 2026-12-27: a drag let go in mid run is swung back)
GetBindingKey = function(what) return what == "TURNLEFT" and "A" or nil end
ns.db.cameraModes, ns.db.outsideCineCameras = true, true
ns.db.runOrbit, ns.db.walkOrbit, ns.db.idleOrbit, ns.db.cozyOrbit = false, false, false, false
if ns.CameraRowsChanged then ns.CameraRowsChanged() end

local step
for _, s in ipairs(ns.TestKit.Has("followturns").steps) do if s.key == stepKey then step = s end end

-- The player: a key held turns them at TurnSpeed, from the frame after the press.
local key, plays, sub = nil, {}, ""
W.AfterTick = function()
	if key then me.facing = me.facing + 180 * W.TICK end
end
local function Down() if not key then key = true W.Key("TurnLeftStart") end end
local function Up() if key then key = nil W.Key("TurnLeftStop") end end
local fails, verdicts, asks = 0, 0, 0
local r = {}
function r.Log(_, text) print("  " .. text) end
function r.Set(_, k, v) ns.db[k] = v if ns.BumpSettings then ns.BumpSettings() end end
function r.Keep() end
function r.Proven() return true end
function r.Sub(_, line) sub = line end
function r.Verdict(_, ok, text) verdicts = verdicts + 1 if not ok then fails = fails + 1 end print((ok and "PASS " or "FAIL ") .. text) end
function r.Shot(_, label) print(("SHOT %s (the view %.0f deg off)"):format(label, (W.cam.yaw + 180) % 360 - 180)) W.Run(0.2) end
function r.Skip(_, text) r.Verdict(r, false, "skipped: " .. text) end
function r.Fail(_, text) r.Verdict(r, false, text) end
function r.Sleep(_, secs) W.Run(secs) end
function r.WaitFor(_, text, opts)
	asks = asks + 1
	print("ASK  " .. text)
	if opts.buttons and not text:find("^Finish") and not text:find("^Now hit") then
		if text:find("swing round behind your") then
			print(("     the view is %.0f deg off"):format(W.cam.yaw))
			return "button", math.abs(W.cam.yaw) < 5 and "Yes" or "No"
		end
		print("     " .. opts.buttons[1]) return "button", opts.buttons[1] end
	assert(not opts.check(), "its check is already true as it asks: the kit would wait for ever")
	local began, tapAt = W.now, nil
	while W.now - began < 90 do
		local for_ = W.now - began
		if text:find("^Run forward and keep") or text:find("^No mouse now") then -- (steered; early: the first turn comes too late)
			if for_ > 0.3 and not plays["s" .. asks] then
				plays["s" .. asks] = true
				local late = letgo == "early" and not plays.late
				plays.late = true
				W.Move(true) W.Run(1)
				if text:find("^Run forward and keep") then
					W.Press("right", 60) W.Run(1) W.Let("right") W.Run(late and 2.6 or 0.4)
					if letgo == "early" then W.Press("left", 0) W.Run(0.5) W.Let("left") W.Run(0.1) Down() W.Run(0.5) Up() W.Run(1) W.Press("right", 60) W.Run(1) W.Let("right") W.Run(late and 2.6 or 0.4) end -- (the mouse for the key, q1c9b)
				end
				Down() W.Run(0.5) Up()
			end
		elseif text:find("keep running straight. No mouse yet", 1, true) or text:find("Once more: HOLD", 1, true)
			or text:find("and run straight", 1, true) then -- (midDrag, keys)
			if for_ > 0.3 then W.Move(true) end
		elseif text:find("Keep running. With the LEFT", 1, true) then
			if for_ > 0.5 and not plays["d" .. asks] then
				plays["d" .. asks] = true
				W.Press("left", 100) W.Run(0.9) W.Let("left") print(("     dragged to %.0f deg"):format(W.cam.yaw))
			end
		elseif text:find("Keep running, hands off", 1, true) then
			if letgo == "early" and not plays.short then plays.short = true W.Move(false) end
		elseif text:find("to your character's side", 1, true) then -- (lostWalk)
			if for_ > 0.3 then W.Press("left", 100) W.Run(0.8) W.Let("left") print(("     dragged to %.0f deg"):format(W.cam.yaw)) end
		elseif text:find("^Two things") then -- (steer: early, the button right after the key)
			if for_ > 0.3 and not plays.steer then
				plays.steer = true
				Down() W.Run(0.5) Up() W.Run(letgo == "early" and 0.05 or 0.8)
				W.Press("right", 0) W.Run(0.2) W.Move(true)
			end
		elseif text:find("^Let go of everything") then W.Let("right") W.Move(false)
		elseif text:find("HOLD %S+ for half a second") then -- (lostCut, lostWalk)
			if for_ > 0.3 then Down() W.Run(0.5) Up() end
		elseif text:find("^Stand still%.$") or text:find("^Stop running") then W.Move(false)
		elseif text:find("Now tap") then
			if for_ > 0.3 then Down() W.Run(letgo == "early" and 1 / 60 or 0.2) Up() end
		elseif text:find("Stand still. Hold") then
			if for_ > 0.3 then
				W.Move(false) W.Run(0.1) W.Press("left", 100) W.Run(0.7) W.Let("left") W.Run(0.1)
				print(("     dragged to %.0f deg"):format(W.cam.yaw))
			end
		elseif text:find("Now walk straight") then
			if letgo == "early" and not plays.bad then plays.bad = true W.Move(true) Down() W.Run(0.1) Up() -- (a turn key: not clean)
			elseif for_ > 0.2 then W.Move(true) end
		elseif text:find("^Now hit") then W.Move(false) W.Fight(true)
		elseif text:find("^Fight any") then -- (the small line says what's next: done as told)
			if sub:find("^Hit") and not me.combat then W.Fight(true)
			elseif sub:find("^Stand") and not plays.f then plays.f = true Down() W.Run(0.5) Up()
				if letgo == "early" then W.Run(0.2) W.Fight(false) W.Run(1) end -- (the mob dies early)
			elseif sub:find("^Drag") then W.Press("left", 100) W.Run(0.7) W.Let("left") W.Run(0.3)
			elseif sub:find("^Let go") then W.Move(true) end
		elseif text:find("^Finish") then
			if for_ > 1 then W.Move(false) W.Fight(false) end
		elseif text:find("small line says TAP") then
			if sub:find("^TAP") and not tapAt then tapAt = W.now + 0.4 plays.n = (plays.n or 0) + 1 end
			if tapAt and W.now >= tapAt then
				Down()
				W.Run(plays.n % 3 == 0 and 1 / 60 or 4 / 60)
				Up()
				tapAt, sub = nil, ""
			end
		elseif text:find("^HOLD") then
			if for_ > 0.5 and not plays.held then plays.held = true Down() end
			if letgo == "early" and for_ > 1.2 then Up() end
		elseif text:find("^Once more") then
			if for_ > 0.5 and not plays.again then plays.again = true Down() end
		elseif text:find("^Walk") then
			if for_ > 0.5 and not me.moving and not plays["w" .. asks] then plays["w" .. asks] = true W.Move(true) end
			if letgo == "early" and for_ > 1.2 and not plays.walked then plays.walked = true W.Move(false) end
		elseif text:find("^LET GO") and for_ > 0.3 then
			Up()
			W.Move(false)
		end
		for _ = 1, 12 do W.Tick() end -- (the kit looks every 0.2 s)
		local got = opts.check()
		if got then return got end
	end
	error("waited 90 s: " .. text)
end
W.Run(3)
local co = coroutine.create(function() step.run(r) end)
local ok, err = coroutine.resume(co)
if not ok then fails = fails + 1 print("FAIL error: " .. tostring(err)) end
for _, k in ipairs(W.errors) do -- (other files' errors are the stand-in's gaps)
	if k:find("Camera") or k:find("FollowTurns") then fails = fails + 1 print("FAIL Lua error: " .. k) end
end
if W.cam.yawRate ~= 0 then fails = fails + 1 print("FAIL the view is still turning at the end") end
print(("%s, %s: %d verdicts, %d asks, %d failed"):format(client, letgo, verdicts, asks, fails))
