-- The idle tick's pace after a wake (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/idletick.lua <forever|retail>
-- In CineMode, standing still, the update tick slows to 10 a second
-- (ns.Pace's quiet). Every wake but a few held it at the full 0.03 s pace for
-- the longest fade: in a city, chat lines and peeks kept it at 26 a second
-- (Tools/perf/ledger.md 2026-11-22). Now only wakes that start fades of their
-- own outside the frames' pass hold it (idleTick.HARD_WAKE); the pass's own
-- fades still keep the full pace (ns.framesSettled). Pretend time. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local now = 1000
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
GetTime = function() return now end
local inFight = false
InCombatLockdown = function() return inFight end
UnitAffectingCombat = function() return inFight end
UnitIsDeadOrGhost = function() return false end
IsModifierKeyDown = function() return false end
local tooltipShown = false
GameTooltip = GameTooltip or {}
GameTooltip.IsShown = function() return tooltipShown end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local idle = ns.idleTick
Check(idle and idle.Note and ns.Pace, "idleTick and ns.Pace found")
if not (idle and idle.Note) then return print("1 FAILED") end

-- Standing still in CineMode, every frame settled.
ns.lastCinematic = true
ns.framesSettled, ns.framesFadeOnly, ns.framesWake = true, nil, nil
ns.playerMoving, ns.stopWhileGliding = nil, nil
ns.previewRows, ns.layoutFadeUntil, ns.fadeDemo, ns.effectsDemo, ns.plateDemo = nil, nil, nil, nil, nil
ns.OnTaxi = function() return false end
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
local settle = idle.Settle()
local function Step(dt)
	now = now + (dt or 0.05)
	return ns.Pace()
end
local function Wake(event)
	now = now + 0.01
	idle.Note(now, true, false, event)
end

-- (Each part of the tick's second half at rest, as its last run leaves it:
-- idleTick.RestMoving nil. A hard wake's hold ends on that, below.)
local function SettleParts()
	for _ = 1, 3 do
		pcall(ns.UpdateTint, false, 1, false, false)
		pcall(ns.UpdateLetterbox, false, 1)
	end
	ns.plates.quiet, ns.plates.rollOnly, ns.plates.seen.at = true, false, now
	ns.musicPace.busy, ns.readyPace.moving, ns.taxiBusy = false, false, false
end
SettleParts()

Wake(nil) -- (CineMode came on: the full pace for the fades)
Check(not Step().quiet, "CineMode just came on: full pace")
Step(settle - 0.3)
Check(not Step().quiet, "CineMode came on, nothing moving yet: still the whole hold (not a hard wake's)")
Step(0.5)
Check(Step().quiet, ("after %.1f s settled: quiet (slow tick)"):format(settle))

for _, event in ipairs({ "chat message", "debuff peek", "quest reveal", "UPDATE_MOUSEOVER_UNIT", "UNIT_AURA",
	"MINIMAP_PING", "frame links" }) do
	Wake(event)
	Check(Step().quiet, "a wake by " .. event .. " doesn't hold the full pace")
end

-- A hard wake: the full pace while what it started fades (here plates,
-- the second half's), let go once nothing is moving, SETTLE_GRACE after it at
-- the soonest. It held the whole fade time + 0.5 s fading or not (2026-12-03).
local grace = idle.SETTLE_GRACE or 0
Check(grace > 0 and grace < 0.5, ("idleTick.SETTLE_GRACE %.2f s"):format(grace))
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "group changed",
	"PLAYER_MOUNT_DISPLAY_CHANGED" }) do
	Wake(event)
	local busy = not Step(0.02).quiet
	Step(grace)
	local quietSoon = Step().quiet
	Check(busy and quietSoon, ("%s, nothing fading: full pace for its grace, quiet %.2f s after (not %.1f s)")
		:format(event, grace + 0.07, settle))
	Wake(event)
	ns.plates.quiet = false -- (its plates fading)
	Step(grace)
	local held = not Step().quiet
	Step(settle - grace - 0.4)
	local stillHeld = not Step().quiet
	ns.plates.quiet = true
	local quietAfter = Step().quiet
	Check(held and stillHeld and quietAfter, ("%s, plates fading: full pace till they're done, then quiet"):format(event))
end
Wake("PLAYER_TARGET_CHANGED")
ns.framesSettled = false -- (a frame fading for it)
Step(grace)
Check(not Step().quiet, "a target change with a frame fading: full pace")
ns.framesSettled = true
Check(Step().quiet, "...and quiet once it's done")
Wake("PLAYER_TARGET_CHANGED")
ns.perfOld = { settle = true }
Step(settle - 0.3)
Check(not Step().quiet, "ns.perfOld.settle (the bench's old code): the whole hold, nothing fading")
ns.perfOld = nil
Step(0.5)
Check(Step().quiet, "...then quiet")

-- The settle hold's audit (2026-12-03; in game: /cine debug perf settlecheck, run qa630):
-- a fade of the tick's second half starting after the hold let go, but
-- within the old hold (fade time + 0.5 s after the wake). Nothing else keeps
-- the full pace for it: ns.Pace reads RestMoving only through the hold, so it
-- stepped 10 times a second. Since 2026-12-03 (Tools/audits/2026-12-03-settle-
-- hold-end.md, idleTick.Held) a hold let go comes back while one moves before
-- its end. OPEN: what's right, failing today, not counted (each becomes a
-- Check with its fix, on the user's OK).
local open = 0
local function Open(ok, text)
	print((ok and "PASS " or "OPEN ") .. text)
	if not ok then open = open + 1 end
end
local function LateFade(event, part, at, Up, Down)
	Step(settle + 0.1)
	assert(idle.RestMoving() == nil, part .. ": nothing moving before the wake")
	Wake(event)
	Step(grace)
	local letGo = Step().quiet
	Step(at - grace - 0.05)
	Up()
	local full = not Step(0.02).quiet -- (read now: ns.Pace hands back the same table each frame)
	Down()
	Step(settle)
	return letGo, full
end
local letGo, full = LateFade("PLAYER_TARGET_CHANGED", "plates", 0.5,
	function() ns.plates.quiet = false end, function() ns.plates.quiet = true end)
Check(letGo, "a target change, nothing moving at its grace: let go (7bd34667)")
Check(full, "...its plate's fade starting 0.5 s after (the plate added a moment later): full pace (old: full)")
-- (A new place's bars, 0.5 s after ZONE_CHANGED_NEW_AREA or on the game's
-- Discovered line, and the letterbox key: effectWanted.letterbox changes, and
-- NoteEffects holds again, the bars moving at once in that same run. Kept.)
letGo, full = LateFade("ZONE_CHANGED_NEW_AREA", "letterbox", 1, function()
	local wanted = {}
	for key, value in pairs(idle.effects) do wanted[key] = value end
	wanted.letterbox = not idle.effects.letterbox
	idle.NoteEffects(now, wanted)
	ns.letterboxMoving = true
end, function() ns.letterboxMoving = false end)
Check(letGo and full, "a new place's bars 1 s after the zone change (its letterbox wanted changing): full pace")
-- (The zone's tint: no zone event marks it, it looks every tintPace.every
-- while idle, so it may see the new zone after the grace.)
letGo, full = LateFade("ZONE_CHANGED", "tint", 0.3,
	function() ns.tintPace.busy = true end, function() ns.tintPace.busy = false end)
Check(letGo and full, ("a zone change: its tint blend seen 0.3 s after (it looks every %.1f s): full pace (old: full)")
	:format(ns.tintPace.every or -1))
letGo, full = LateFade("PLAYER_MOUNT_DISPLAY_CHANGED", "music", 0.6,
	function() ns.musicPace.busy = true end, function() ns.musicPace.busy = false end)
Check(letGo and full, "a mount: music fading in 0.6 s after (a camera of ours starting on it): full pace (old: full)")
-- (The old code, ns.perfOld.settle: the whole hold, so those late fades at full pace.)
ns.perfOld = { settle = true }
letGo, full = LateFade("PLAYER_TARGET_CHANGED", "plates", 0.5,
	function() ns.plates.quiet = false end, function() ns.plates.quiet = true end)
Check(not letGo and full, "old code: a target's plate fading 0.5 s after at full pace (the whole hold)")
ns.perfOld = nil
-- A hard wake within CineMode's whole hold makes it a hard wake's: the
-- whole hold the comments promise isn't kept (idleTick.Note sets busyHard
-- from the latest change only).
Step(settle + 0.1)
idle.Note(now, false, false, nil)
Step(settle + 0.1)
now = now + 0.01
idle.Note(now, true, false, nil) -- (CineMode came on)
Step(0.05)
Wake("UNIT_SPELLCAST_STOP") -- (a cast ending a moment after)
Step(grace)
Open(not Step().quiet, "CineMode came on, a cast ended 0.06 s after, nothing flagged moving at 0.3 s: still CineMode's "
	.. "whole hold")
Step(settle + 0.1)

-- Walking: quiet for the tick, every CINE seconds (not OFF out of CineMode);
-- pace.moving for the camera director. It held the full pace the whole
-- walk, 72% of frames in a city run (2026-12-03).
ns.playerMoving = true
local p = Step()
Check(p.quiet and p.wait == idle.CINE and p.moving, ("walking in CineMode, nothing else: quiet, wait %.2f s, moving %s")
	:format(p.wait, tostring(p.moving)))
ns.lastCinematic = false
p = Step()
Check(p.quiet and p.wait == idle.CINE, ("walking out of CineMode: wait %.2f s (CINE, not OFF %.1f)"):format(p.wait,
	idle.OFF))
ns.lastCinematic = true
ns.perfOld = { walk = true }
Check(not Step().quiet, "ns.perfOld.walk (the bench's old code): full pace walking")
ns.perfOld = nil
ns.playerMoving, ns.stopWhileGliding = nil, true
p = Step()
Check(p.quiet and p.moving, "a stop mid-glide (still flying): quiet, moving")
ns.stopWhileGliding = nil
p = Step()
Check(p.quiet and not p.moving, "stood still: quiet, not moving")

-- The frames' pass's own fades still keep the full pace.
Wake("chat message")
ns.framesSettled = false
Check(not Step().quiet, "a frame fading in for the chat peek: full pace while it fades")
ns.framesSettled = true
Check(Step().quiet, "the fade done: quiet")

-- A fight: its start runs every loop that frame (fightStarted) and holds the
-- full pace for its fade in; after, with nothing moving, quiet at CINE, in
-- CineMode or out (it held the full pace the whole fight, 53% of frames in
-- the 12-03 10:24 open world run). A frame fading in it: full pace.
Step(settle + 0.1)
Check(Step().quiet, "before the fight: quiet")
inFight = true
p = Step(0.01)
Check(p.fightStarted and not p.quiet and p.wait == 0, ("a fight's start: busy that frame (fightStarted %s, quiet %s)")
	:format(tostring(p.fightStarted), tostring(p.quiet)))
idle.Note(now, true, true, nil) -- (the tick that frame: the fight changed)
p = Step()
Check(not p.fightStarted and not p.quiet, "...and its fade in held at the full pace after (the fight changed)")
Step(settle + 0.1)
p = Step()
Check(p.quiet and p.fight and p.wait == idle.CINE, ("a fight, nothing moving: quiet, wait %.2f s (CINE)"):format(p.wait))
ns.lastCinematic = false
p = Step()
Check(p.quiet and p.wait == idle.CINE, ("a fight out of CineMode: wait %.2f s (CINE, not OFF %.1f)"):format(p.wait,
	idle.OFF))
ns.lastCinematic = true
ns.framesSettled = false
Check(not Step().quiet, "a frame fading in a fight: full pace")
ns.framesSettled, ns.framesFadeOnly = true, true
Check(not Step().quiet, "a frame's fade going on alone in a fight: full pace")
ns.framesFadeOnly = nil
Check(Step().quiet, "...quiet once done")
ns.perfOld = { fight = true }
Check(not Step().quiet and not Step(1).quiet, "ns.perfOld.fight (the bench's old code): full pace the whole fight")
ns.perfOld = nil
-- A fight's end: full pace.
inFight = false
now = now + 0.01
idle.Note(now, true, false, nil)
Check(not Step().quiet, "a fight's end: full pace")
Step(settle + 0.1)
Check(Step().quiet, "settled again")

-- A shown tooltip: the full pace only while the Tooltips page handles them
-- (its checks run on the tick). Off, the default: quiet (it held the full
-- pace on 56% of frames in a city, 2026-11-22).
Check(ns.TooltipsHandled ~= nil, "ns.TooltipsHandled found")
tooltipShown = true
ns.db.handleTooltips = false
Check(Step().quiet, "a tooltip shown, Tooltips page off: quiet")
ns.db.enabled, ns.db.handleTooltips = true, true
-- (and every switch it's under on, as a player using the page has them)
local master, steps = ns.PageSwitchOf and ns.PageSwitchOf("handleTooltips"), 0
while master and steps < 10 do
	ns.db[master] = true
	master, steps = ns.PageSwitchOf(master), steps + 1
end
local handled = ns.TooltipsHandled and ns.TooltipsHandled()
-- (Full pace only for TOOLTIP_HOLD after it shows: a tooltip left up under a
-- still mouse in a city held it 48% of frames, run q2b27 2026-12-02.)
ns.tooltipShownAt = now
Check(handled and not Step().quiet, "a tooltip just shown, Tooltips page on: full pace for its checks")
Step(1.1)
Check(Step().quiet, "a tooltip left up past its hold, mouse still: quiet")
ns.tooltipShownAt = now
-- (A slow question while quiet: asked again within CINE, as a flight's start.)
Check(not Step(0.11).quiet, "the tooltip shown again (a new unit under it): full pace again within 0.1 s")
tooltipShown = false
Check(Step().quiet, "the tooltip gone, Tooltips page on: quiet")
ns.db.handleTooltips = false

-- The slower answers (a flight, death, chat typing, a tooltip, Chat Cam)
-- asked again only every CINE seconds while quiet, not every frame
-- (2026-12-02: most of the pace's 0.03 ms a frame standing still); a flight
-- starting still ends the quiet within CINE.
Step(settle + 0.1)
local asked = 0
ns.OnTaxi = function() asked = asked + 1 return false end
for _ = 1, 60 do Step(1 / 60) end -- (a second of frames, quiet)
Check(asked <= 12, ("quiet: the slow answers asked %d times in 60 frames (every %.1f s: about 10)"):format(asked,
	idle.CINE))
ns.OnTaxi = function() return true end
local busyAfter
for i = 1, 12 do
	if not Step(1 / 60).quiet then busyAfter = i break end
end
Check(busyAfter ~= nil, ("a flight starting: full pace within %s frames (CINE %.1f s)"):format(tostring(busyAfter), idle.CINE))
ns.OnTaxi = function() return false end

-- The tick's second half (effects, tint, letterbox, CVars, music, plates,
-- ready icons, tooltip, taxi) has its own pace since 2026-12-03: ~0.53 ms a
-- run, it ran with every busy tick, 28 a second walking with nothing of its
-- own moving (/perf). Walking (the tick at full pace), nothing of its own
-- moving: 10 runs a second; one of its parts moving, a hard wake's tick,
-- plates woken, CineMode changing or a fight: every tick.
Check(idle.RestDue and idle.rest, "idleTick.RestDue found")
ns.lastCinematic = true
SettleParts() -- (each part's own state settled, as its last run leaves it)
Check(idle.RestMoving() == nil, "nothing of its own moving once each part ran: " .. tostring(idle.RestMoving()))
idle.restFight = false
local function Second(fight, each)
	local runs, longest = 0, 0
	for _ = 1, 30 do
		now = now + 1 / 30
		if each then each() end
		local due, elapsed = idle.RestDue(now, fight or false, true, 1 / 30)
		if due then
			runs = runs + 1
			longest = math.max(longest, elapsed)
		end
	end
	return runs, longest
end
local runs, longest = Second()
Check(runs >= 9 and runs <= 11, ("walking, nothing moving: %d runs a second (10)"):format(runs))
Check(longest > 0.09 and longest <= idle.MAX_STEP, ("its elapsed the time held: %.3f s (0.1, MAX_STEP %.2f at most)")
	:format(longest, idle.MAX_STEP))
ns.tintPace.busy = true
Check(Second() == 30, "a tint blend: every tick")
ns.tintPace.busy = false
ns.plates.quiet = false
Check(Second() == 30, "plates fading (not quiet): every tick")
ns.plates.quiet = true
ns.plates.rollOnly, ns.plates.quiet = true, false
local roll = Second()
Check(roll >= 9 and roll <= 11, ("plates only rolling their timed refresh: %d a second (10)"):format(roll))
ns.plates.rollOnly, ns.plates.quiet = false, true
ns.letterboxMoving = true
Check(Second() == 30, "the letterbox moving: every tick")
ns.letterboxMoving = false
ns.musicPace.busy = true
Check(Second() == 30, "a music fade: every tick")
ns.musicPace.busy = false
ns.readyPace.moving = true
Check(Second() == 30, "a ready icon fading or sliding: every tick")
ns.readyPace.moving = false
-- (A fight, nothing of its own moving: its 0.1 s too since 2026-12-03, as
-- walking; it ran every tick the whole fight. Its start: at once.)
Check(idle.RestDue(now + 0.001, true, true, 0.001), "a fight's start: at once")
now = now + 0.001
local fightRuns = Second(true)
Check(fightRuns >= 9 and fightRuns <= 11, ("a fight, nothing moving: %d runs a second (10)"):format(fightRuns))
ns.tintPace.busy = true
Check(Second(true) == 30, "a fight with a tint blend: every tick")
ns.tintPace.busy = false
ns.perfOld = { fight = true }
Check(Second(true) == 30, "ns.perfOld.fight (the bench's old code): every tick in a fight, as before")
ns.perfOld = nil
local afterFight = idle.RestDue(now + 0.001, false, true, 0.001)
Check(afterFight, "the fight's end: at once")
now = now + 0.01
idle.Note(now, true, false, "PLAYER_TARGET_CHANGED")
Check(idle.RestDue(now, false, true, 0.01), "a target wake (a hard wake): at once")
Check(not idle.RestDue(now + 0.01, false, true, 0.01), "...then its 0.1 s again")
idle.Note(now + 0.02, true, false, "chat message")
Check(not idle.RestDue(now + 0.02, false, true, 0.01), "a soft wake (a chat line): not at once")
ns.plates.seen.at = nil
Check(idle.RestDue(now + 0.03, false, true, 0.01), "plates woken (an event for them): at once")
ns.plates.seen.at = now
Check(idle.RestDue(now + 0.04, false, false, 0.01), "CineMode changing: at once")
ns.lastCinematic = false
Check(not idle.RestDue(now + 0.05, false, false, 0.01), "...then its 0.1 s again")
ns.plateDemo = true
Check(idle.RestDue(now + 0.06, false, false, 0.01), "a demo: every tick")
ns.plateDemo = nil
ns.perfOld = { rest = true }
Check(Second() == 30, "ns.perfOld.rest (the bench's old code): every tick, as before")
ns.perfOld = nil

if open > 0 then print(open .. " OPEN (the settle hold's audit: right but failing today, not counted)") end
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
