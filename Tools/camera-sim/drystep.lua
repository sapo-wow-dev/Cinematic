-- A Follow Turns test step played before it's queued (dev tool, offline): the step's own code (Dev/FollowTurnsTest.lua) and
-- the real camera code on world.lua, with a pretend player who does what the boxes ask. Catches a step that errors, hangs
-- or measures nothing before it costs a game run.
--
--   python -I Tools/offline/run.py Tools/camera-sim/drystep.lua [client] [letgo]
--
-- letgo: "late" (lets go when asked, default) or "early" (lets go of a held key too soon).
-- luacheck: ignore 111 112 113 121 122
local client, letgo = ...
client, letgo = client or "forever", letgo or "late"
local W = dofile("Tools/camera-sim/world.lua")(client, { tick = 1 / 60, frames = { "FollowTurnsTest" } })
local ns, me = W.ns, W.me
W.cvars.TurnSpeed, W.cvars.cameraSmoothTimeMin = "180", "0.1"
W.gameFollow = true
ns.db.cameraModes, ns.db.outsideCineCameras = true, true
ns.db.runOrbit, ns.db.walkOrbit, ns.db.idleOrbit, ns.db.cozyOrbit = false, false, false, false
if ns.CameraRowsChanged then ns.CameraRowsChanged() end

local step
for _, s in ipairs(ns.TestKit.Has("followturns").steps) do if s.key == "cancel" then step = s end end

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
function r.Sub(_, line) sub = line end
function r.Verdict(_, ok, text) verdicts = verdicts + 1 if not ok then fails = fails + 1 end print((ok and "PASS " or "FAIL ") .. text) end
function r.Fail(_, text) r.Verdict(r, false, text) end
function r.Sleep(_, secs) W.Run(secs) end
function r.WaitFor(_, text, opts)
	asks = asks + 1
	print("ASK  " .. text)
	if opts.buttons then return "button", opts.buttons[1] end
	assert(not opts.check(), "its check is already true as it asks: the kit would wait for ever")
	local began, tapAt = W.now, nil
	while W.now - began < 90 do
		local for_ = W.now - began
		if text:find("small line says TAP") then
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
