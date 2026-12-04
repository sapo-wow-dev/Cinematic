-- The update tick's hold after a cast or target change in a fight (Core.lua
-- idleTick.Note / SettleDone, FIGHT_WAKE), offline (Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/fightwakehold.lua [forever|retail] < /dev/null
-- 2026-12-03 (run q9f9c: each cast start and stop held the full pace 0.2 s,
-- ~half of a fight's frames, 70 ticks a second). In a fight such a wake holds
-- the full pace only till the tick's second half has run once after it, then
-- lets go while nothing moves; something of the second half moving takes the
-- pace back within the hold; a frame fading keeps it full. Out of a fight, or
-- a zone change in one, or the old code (ns.perfOld.castHold): the whole
-- SETTLE_GRACE as before. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 1000
local fighting = true
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk, err = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, runErr = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(runErr)) end
		else
			wow.Warn(line .. ": " .. tostring(err))
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
GetTime = function() return now end
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
UnitIsDeadOrGhost = function() return false end
IsModifierKeyDown = function() return false end
GameTooltip = GameTooltip or {}
GameTooltip.IsShown = function() return false end
-- luacheck: pop
ns.lastCinematic = true
ns.previewRows, ns.layoutFadeUntil, ns.fadeDemo, ns.effectsDemo, ns.plateDemo = nil, nil, nil, nil, nil
ns.playerMoving, ns.stopWhileGliding, ns.framesWake = nil, nil, nil
ns.OnTaxi = function() return false end
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local idle = ns.idleTick
local grace = idle.SETTLE_GRACE or 0.2
local function Still()
	ns.framesSettled, ns.framesFadeOnly = true, nil
	ns.tintPace.busy, ns.letterboxMoving, ns.letterboxDirty = false, false, false
	if ns.tintPace.fading ~= nil then ns.tintPace.fading = false end
	ns.plates.quiet, ns.plates.rollOnly, ns.plates.seen.at = true, false, now
	ns.musicPace.busy, ns.readyPace.moving, ns.taxiBusy = false, false, false
	idle.restFading = nil
end
local function Pace(at)
	now = at
	return ns.Pace().quiet and "quiet" or "full"
end
-- A wake at t0 (the tick's end), in a fight or not, the second half's run
-- after it at t0 + ranAfter (nil: not yet), then the pace at t0 + at.
local function Case(event, fight, at, ranAfter, moving, old)
	fighting = fight
	ns.perfOld = old and { castHold = true } or nil
	Still()
	now = now + 100
	idle.Note(now, true, fight, "PLAYER_TARGET_CHANGED") -- (the fight as it is: no fight change below)
	now = now + 100
	idle.rest.ranAt = now
	Pace(now)
	local t0 = now + 0.01
	idle.Note(t0, true, fight, event)
	if ranAfter then idle.rest.ranAt = t0 + ranAfter end
	if moving == "plates" then ns.plates.quiet = false end
	if moving == "frames" then ns.framesSettled = false end
	local out = Pace(t0 + at)
	Still()
	ns.perfOld = nil
	return out
end

local frame = 1 / 60
-- In a fight, a cast's start: full till the second half ran, then quiet.
Check("fight, cast start, the second half not run yet: full", Case("UNIT_SPELLCAST_START", true, frame, nil) == "full")
Check("fight, cast start, the second half ran the frame after: quiet two frames on",
	Case("UNIT_SPELLCAST_START", true, 2 * frame, frame) == "quiet")
Check("fight, cast stop: quiet once the second half ran", Case("UNIT_SPELLCAST_STOP", true, 2 * frame, frame) == "quiet")
Check("fight, target change: quiet once the second half ran", Case("PLAYER_TARGET_CHANGED", true, 2 * frame, frame) == "quiet")
-- (Something it started moving: the pace back.)
Check("fight, target change, a plate fading: full", Case("PLAYER_TARGET_CHANGED", true, 2 * frame, frame, "plates") == "full")
Check("fight, cast start, a frame fading: full", Case("UNIT_SPELLCAST_START", true, 2 * frame, frame, "frames") == "full")
-- As before: the whole grace.
Check("fight, old code: full within the grace", Case("UNIT_SPELLCAST_START", true, 2 * frame, frame, nil, true) == "full")
Check("fight, old code: quiet after the grace", Case("UNIT_SPELLCAST_START", true, grace + 0.05, frame, nil, true) == "quiet")
Check("out of a fight, a cast: full within the grace", Case("UNIT_SPELLCAST_START", false, 2 * frame, frame) == "full")
Check("out of a fight, a target change: full within the grace", Case("PLAYER_TARGET_CHANGED", false, 2 * frame, frame) == "full")
Check("fight, a zone change: full within the grace", Case("ZONE_CHANGED", true, 2 * frame, frame) == "full")
-- Ticks a second over a cast every 0.75 s (start and stop) for 6 s at 100 fps,
-- the second half run the frame after each wake: frames held, old and new.
local function Held(old)
	fighting = true
	ns.perfOld = old and { castHold = true } or nil
	Still()
	now = now + 100
	idle.Note(now, true, true, "PLAYER_TARGET_CHANGED")
	now = now + 100
	local held, frames = 0, 600
	local t0 = now
	local nextWake = t0
	local ranDue
	for i = 1, frames do
		local t = t0 + i * 0.01
		if ranDue and t >= ranDue then idle.rest.ranAt, ranDue = t, nil end
		if Pace(t) == "full" then held = held + 1 end
		if t >= nextWake then
			idle.Note(t, true, true, (math.floor((t - t0) / 0.75) % 2 == 0) and "UNIT_SPELLCAST_START" or "UNIT_SPELLCAST_STOP")
			ranDue = t + 0.01
			nextWake = nextWake + 0.75
		end
	end
	ns.perfOld = nil
	return held / frames
end
local oldShare, newShare = Held(true), Held(false)
Check("a cast every 0.75 s: far fewer frames at full pace", newShare < oldShare * 0.4,
	("%.0f%% of frames, old %.0f%%"):format(newShare * 100, oldShare * 100))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
