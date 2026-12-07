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
ns.framesSettled = false -- (its frames fading out)
Step(settle - 0.3)
Check(not Step().quiet, "CineMode came on, its frames fading: full pace")
ns.framesSettled = true
-- (Let go like a hard wake's once nothing moves, 2026-12-03: it held the
-- whole fade time + 0.5 s. Tools/audits/2026-12-03-settle-hold-whole.md.)
Check(Step().quiet, "CineMode came on, nothing moving any more: quiet before the hold's end")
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
-- its end.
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
-- A hard wake within CineMode's hold: every hold lets go alike since
-- 2026-12-03 (settle-hold-whole.md), so nothing to keep whole. (It was OPEN
-- here: busyHard from the latest change only broke the whole hold promised.)
Step(settle + 0.1)
idle.Note(now, false, false, nil)
Step(settle + 0.1)
now = now + 0.01
idle.Note(now, true, false, nil) -- (CineMode came on)
Step(0.05)
Wake("UNIT_SPELLCAST_STOP") -- (a cast ending a moment after)
Step(grace)
Check(Step().quiet, "CineMode came on, a cast ended 0.06 s after, nothing moving at 0.3 s: quiet (every hold alike)")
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
-- (Walking: ns.playerMoving. Standing still it sleeps since 2026-12-03, below.)
ns.playerMoving = true
-- (Since 2026-12-07 the second half runs on changes, not a clock: walking
-- with nothing changed and nothing of its own moving, none at all once the
-- last change's follow (REST_FOLLOW) is out. ns.perfOld.restEvent: its
-- 0.1 s as before.)
Second() -- (the last change's follow out)
local runs = Second()
Check(runs == 0, ("walking, nothing changed, nothing moving: %d runs a second (0; the old clock 10)"):format(runs))
ns.perfOld = { restEvent = true }
local longest
runs, longest = Second()
ns.perfOld = nil
Check(runs >= 9 and runs <= 11, ("ns.perfOld.restEvent: walking, its 0.1 s as before: %d runs a second (10)"):format(runs))
Check(longest > 0.09 and longest <= idle.MAX_STEP, ("its elapsed the time held: %.3f s (0.1, MAX_STEP %.2f at most)")
	:format(longest, idle.MAX_STEP))
-- A part's own time (ns.RestAt): one run at it, no follow after; its slot
-- let go once taken. Two slots: the nearer first, the far one kept.
Second()
idle.restDue = idle.restDue or {}
local atRuns = {}
ns.RestAt(now + 0.25, "test: near")
ns.RestAt(now + 0.6, "test: far")
for i = 1, 30 do
	now = now + 1 / 30
	if idle.RestDue(now, false, true, 1 / 30) then atRuns[#atRuns + 1] = i end
end
Check(#atRuns == 2 and atRuns[1] >= 7 and atRuns[1] <= 9 and atRuns[2] >= 18 and atRuns[2] <= 20,
	("ns.RestAt: one run at each time, no follow (frames %s; 8 and 19)"):format(table.concat(atRuns, ",")))
Check(idle.restDue["test: near"] == nil and idle.restDue["test: far"] == nil and idle.rest.dueAt == nil,
	"ns.RestAt: each slot let go once taken")
ns.RestAt(now + 0.2, "test: gone")
ns.RestAt(nil, "test: gone")
Check(idle.rest.dueAt == nil and Second() == 0, "ns.RestAt(nil): the time let go, no run")
Check(idle.rest.changed == false or idle.rest.changed == nil, "a timed run isn't a change (the rows not asked again)")
ns.RestDirty("test")
Check(idle.RestDue(now + 0.11, false, true, 0.11) and idle.rest.changed == true,
	"ns.RestDirty: the next run, taken as a change")
now = now + 0.11
Second()
ns.RestAt(now + 0.05, "calm timer end")
local calmRan = false
for _ = 1, 3 do
	now = now + 1 / 30
	if idle.RestDue(now, false, true, 1 / 30) then calmRan = idle.rest.changed == true end
end
Check(calmRan, "the Calm Timer running out (no event): its run taken as a change (the rows asked)")
Second()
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
-- Standing still (2026-12-03, the rest sleep): with nothing changed, once
-- REST_SAFE (1 s); a change (dirty) at once, then every CINE for
-- REST_FOLLOW; the plates' timed roll every CINE till it's done.
ns.playerMoving = false
local slowChecks = ns.SlowChecks
ns.SlowChecks = function() return true end
Second() -- (the last runs' follow window out)
local stillRuns = Second()
Check(stillRuns == 0, ("standing still, nothing changed: %d runs a second (0; the old clock 1)"):format(stillRuns))
ns.perfOld = { restEvent = true }
Second()
stillRuns = Second()
ns.perfOld = nil
Check(stillRuns >= 1 and stillRuns <= 2, ("ns.perfOld.restEvent: standing still, once a second as before: %d (1)")
	:format(stillRuns))
-- (Our settings window open: a setting can change with no bump, so once
-- REST_SAFE as before.)
local settingsOpen = ns.SettingsWindowOpen
ns.SettingsWindowOpen = function() return true end
Second()
stillRuns = Second()
ns.SettingsWindowOpen = settingsOpen
Check(stillRuns >= 1 and stillRuns <= 2, ("settings window open: once a second as before: %d (1)"):format(stillRuns))
Second()
idle.RestDirty()
local dirtyAfter
for i = 1, 4 do
	now = now + 1 / 30
	if idle.RestDue(now, false, true, 1 / 30) then dirtyAfter = i break end
end
Check(dirtyAfter ~= nil, ("standing still, something changed (dirty): within CINE (0.1 s), as awake: frame %s")
	:format(tostring(dirtyAfter)))
local follow = Second()
Check(follow >= 5 and follow <= 8, ("then every 0.1 s for REST_FOLLOW: %d runs that second (6 or 7)"):format(follow))
Second()
ns.plates.rollOnly, ns.plates.quiet = true, false
local rollStill = Second()
Check(rollStill >= 9 and rollStill <= 11, ("standing still, plates rolling: %d a second (10)"):format(rollStill))
ns.plates.rollOnly, ns.plates.quiet = false, true
ns.SlowChecks = slowChecks
ns.playerMoving = true
-- (A fight, nothing of its own moving: its 0.1 s too since 2026-12-03, as
-- walking; it ran every tick the whole fight. Its start: the frame after
-- the fight's first, 2026-12-05, below.)
Check(not idle.RestDue(now + 0.001, true, true, 0.001), "a fight's first frame: waits a frame")
Check(idle.RestDue(now + 0.002, true, true, 0.001), "a fight's start: the next frame")
now = now + 0.002
Second(true) -- (the fight start's follow out)
local fightRuns = Second(true)
Check(fightRuns == 0, ("a fight, nothing changed, nothing moving: %d runs a second (0; the old clock 10)")
	:format(fightRuns))
ns.perfOld = { restEvent = true }
fightRuns = Second(true)
ns.perfOld = nil
Check(fightRuns >= 9 and fightRuns <= 11, ("ns.perfOld.restEvent: a fight, its 0.1 s as before: %d (10)"):format(fightRuns))
ns.tintPace.busy = true
Check(Second(true) == 30, "a fight with a tint blend: every tick")
ns.tintPace.busy = false
ns.perfOld = { fight = true }
Check(Second(true) == 30, "ns.perfOld.fight (the bench's old code): every tick in a fight, as before")
ns.perfOld = nil
-- (Its end: the frame after the end's first too, 2026-12-05, below.)
Check(not idle.RestDue(now + 0.001, false, true, 0.001), "the fight's end frame: waits a frame")
Check(idle.RestDue(now + 0.002, false, true, 0.001), "the fight's end: the next frame")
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

-- Plates only (2026-12-04): the plates' fade step the one thing moving (your
-- target's plate fading in, ns.plates.fadeOnly), the second half runs every
-- tick for it, but its other parts only every CINE; their elapsed time
-- carried to their next run, the plates' to theirs. Another part moving, a
-- wake or ns.perfOld.restPlatesOnly: every part, as before.
do
	local t = now + 1
	idle.rest.ranAt, idle.rest.dirty, idle.rest.hard = t, false, false
	idle.restFight = false
	ns.lastCinematic = true
	ns.plates.seen.at = t
	ns.plates.quiet, ns.plates.rollOnly, ns.plates.fadeOnly = false, false, true
	local onlies, wholes, platesSum, othersSum = 0, 0, 0, 0
	for i = 1, 30 do
		local run, elapsed, platesElapsed, platesOnly = idle.RestDue(t + i / 30, false, true, 1 / 30)
		if run and platesOnly then onlies = onlies + 1 elseif run then wholes = wholes + 1 end
		if run then
			platesSum = platesSum + (platesElapsed or 0)
			if not platesOnly then othersSum = othersSum + elapsed end
		end
	end
	Check(onlies + wholes == 30, ("plates fading alone: the plates every tick (%d of 30)"):format(onlies + wholes))
	Check(wholes >= 9 and wholes <= 11, ("plates fading alone: the other parts every 0.1 s (%d a second)"):format(wholes))
	Check(math.abs(platesSum - 1) < 1e-6, ("plates fading alone: the plates' time all given (%.4f s of 1)"):format(platesSum))
	Check(othersSum > 0.85 and othersSum <= 1 + 1e-6,
		("plates fading alone: the others' time carried to their runs (%.4f s of 1)"):format(othersSum))
	t = t + 2
	idle.rest.ranAt = t
	ns.tintPace.busy = true
	local _, _, _, tintOnly = idle.RestDue(t + 0.03, false, true, 1 / 30)
	Check(not tintOnly, "plates and the tint fading: every part")
	ns.tintPace.busy = false
	idle.rest.dirty = true
	local _, _, _, dirtyOnly = idle.RestDue(t + 0.06, false, true, 1 / 30)
	Check(not dirtyOnly, "plates fading, something changed (dirty): every part")
	idle.rest.ranAt = t + 0.06
	ns.plates.fadeOnly = false
	local _, _, _, wholeOnly = idle.RestDue(t + 0.09, false, true, 1 / 30)
	Check(not wholeOnly, "plates moving, not just their fade step: every part")
	ns.plates.fadeOnly = true
	idle.rest.ranAt = t + 0.09
	ns.perfOld = { restPlatesOnly = true }
	local _, _, _, oldOnly = idle.RestDue(t + 0.12, false, true, 1 / 30)
	Check(not oldOnly, "ns.perfOld.restPlatesOnly: every part, as before")
	ns.perfOld = nil
	ns.plates.quiet, ns.plates.fadeOnly = true, false
	now = t + 1
end

-- Tooltip only (/perf 2026-12-05): a tooltip's first second (TOOLTIP_HOLD)
-- runs only its checks each tick, every part only every CINE; their time
-- carried. Another part moving, something changed, a demo or
-- ns.perfOld.restTooltipOnly: every part each tick, as before.
do
	local t = now + 1
	idle.rest.ranAt, idle.rest.dirty, idle.rest.hard = t, false, false
	idle.restFight = false
	ns.lastCinematic = true
	ns.plates.seen.at = t
	ns.plates.quiet, ns.plates.rollOnly, ns.plates.fadeOnly = true, false, false
	ns.db.handleTooltips, tooltipShown, ns.tooltipShownAt = true, true, t
	Check(idle.TooltipHolds(), "a tooltip just shown: its hold")
	local onlies, wholes, othersSum = 0, 0, 0
	for i = 1, 30 do
		local run, elapsed, _, platesOnly, tooltipOnly = idle.RestDue(t + i / 30, false, true, 1 / 30)
		if run and tooltipOnly then onlies = onlies + 1 elseif run and not platesOnly then wholes = wholes + 1 end
		if run and not tooltipOnly then othersSum = othersSum + elapsed end
	end
	Check(onlies + wholes == 30, ("a tooltip's hold: its checks every tick (%d of 30)"):format(onlies + wholes))
	Check(wholes >= 9 and wholes <= 11, ("a tooltip's hold: the other parts every 0.1 s (%d a second)"):format(wholes))
	Check(othersSum > 0.85 and othersSum <= 1 + 1e-6,
		("a tooltip's hold: the others' time carried to their runs (%.4f s of 1)"):format(othersSum))
	t = t + 2
	ns.tooltipShownAt = t
	idle.rest.ranAt = t
	ns.tintPace.busy = true
	local _, _, _, _, tintOnly = idle.RestDue(t + 0.03, false, true, 1 / 30)
	Check(not tintOnly, "a tooltip's hold, the tint fading: every part")
	ns.tintPace.busy = false
	idle.rest.dirty = true
	local _, _, _, _, dirtyOnly = idle.RestDue(t + 0.06, false, true, 1 / 30)
	Check(not dirtyOnly, "a tooltip's hold, something changed (dirty): every part")
	idle.rest.ranAt = t + 0.06
	ns.fadeDemo = true
	local _, _, _, _, demoOnly = idle.RestDue(t + 0.09, false, true, 1 / 30)
	Check(not demoOnly, "a tooltip's hold, a demo up: every part")
	ns.fadeDemo = nil
	idle.rest.ranAt = t + 0.09
	ns.perfOld = { restTooltipOnly = true }
	local _, _, _, _, oldOnly = idle.RestDue(t + 0.12, false, true, 1 / 30)
	Check(not oldOnly, "ns.perfOld.restTooltipOnly: every part, as before")
	ns.perfOld = nil
	ns.db.handleTooltips, tooltipShown = false, false
	now = t + 1
end

-- The mouse (2026-12-03): ns.Pace reads the cursor only while it can bring
-- something up (CineMode, a unit frame part hidden, a preview or demo), every
-- idleTick.MOUSE_EVERY seconds (the hover probe's own pace), and a move no
-- longer holds the full pace: the tick runs for it only when the probe says
-- something changed (Core.lua's framesPass.MouseProbe). It read the cursor
-- every frame, and held the tick at ~33 a second for a probe answering ~16.
-- ns.perfOld.hover: as before. A second at 80 fps, the mouse moving every
-- frame: the reads, frames busy, and the ticks as Core.lua's OnUpdate runs
-- them (probeSays: what the probe answers each move).
local mouse = { x = 100, y = 100, reads = 0 }
ns.CursorPosition = function() mouse.reads = mouse.reads + 1 return mouse.x, mouse.y end
local function MouseSecond(moving, probeSays)
	mouse.reads = 0
	local busy, ticks, acc, moved = 0, 0, 0, 0
	local firstMove
	for frame = 1, 80 do
		now = now + 1 / 80
		acc = acc + 1 / 80
		if moving then mouse.x = mouse.x + 1 end
		local p = ns.Pace()
		if not p.quiet then busy = busy + 1 end
		if p.mouseMoved then
			moved = moved + 1
			firstMove = firstMove or frame
		end
		local mouseTick = p.mouseMoved and not (ns.perfOld and ns.perfOld.hover) and probeSays
		if p.fightStarted or mouseTick or (acc >= 0.03 and acc >= math.max(0.03, p.wait)) then
			ticks, acc = ticks + 1, 0
		end
	end
	return { reads = mouse.reads, busy = busy, ticks = ticks, moved = moved, firstMove = firstMove }
end
ns.lastCinematic = true
Step(settle + 0.1)
local s = MouseSecond(false)
Check(s.busy == 0 and s.reads <= 18, ("CineMode, the mouse still: quiet, %d reads a second (every %.2f s)")
	:format(s.reads, idle.MOUSE_EVERY))
s = MouseSecond(true, false)
Check(s.reads <= 18 and s.reads >= 14, ("CineMode, the mouse moving: %d cursor reads a second (old: every frame, 80)")
	:format(s.reads))
Check(s.busy == 0 and s.ticks <= 11, ("CineMode, moving over nothing (the probe: no change): quiet, %d ticks a second "
	.. "(old ~33)"):format(s.ticks))
Check(s.moved >= 14, ("...the probe asked at each read: %d moves a second seen"):format(s.moved))
s = MouseSecond(true, true)
Check(s.ticks >= 14 and s.ticks <= 30, ("CineMode, moving over faded frames (the probe: changed each time): %d ticks a "
	.. "second, one each read"):format(s.ticks))
-- (A move seen within MOUSE_EVERY and a frame: the hover's delay as before.)
Step(1)
mouse.x = mouse.x + 5
local seenAfter
for frame = 1, 10 do
	if ns.Pace().mouseMoved then seenAfter = frame break end
	now = now + 1 / 80
end
Check(seenAfter and (seenAfter - 1) / 80 <= idle.MOUSE_EVERY + 1 / 80, ("a move seen %s s after it (at most %.2f s "
	.. "and a frame)"):format(seenAfter and ("%.3f"):format((seenAfter - 1) / 80) or "never", idle.MOUSE_EVERY))
ns.perfOld = { hover = true }
s = MouseSecond(true, false)
Check(s.reads >= 79 and s.busy >= 79, ("ns.perfOld.hover (the bench's old code): %d reads, %d frames busy a second, "
	.. "as before"):format(s.reads, s.busy))
ns.perfOld = nil
-- A tooltip shown with the Tooltips page on: a moving mouse keeps the full
-- pace for its checks, as before.
ns.db.handleTooltips, tooltipShown, ns.tooltipShownAt = true, true, now - 5
s = MouseSecond(true, false)
Check(not ns.TooltipsHandled() or s.busy >= 10, ("a tooltip up (Tooltips page on), the mouse moving: busy at each "
	.. "read (%d frames)"):format(s.busy))
ns.db.handleTooltips, tooltipShown = false, false
-- Out of CineMode, no unit frame part hidden: never read.
ns.lastCinematic = false
Step(settle + 0.1)
s = MouseSecond(true, false)
Check(s.reads == 0 and s.busy == 0, ("out of CineMode, nothing hidden, the mouse moving: %d cursor reads, %d frames "
	.. "busy (none)"):format(s.reads, s.busy))
-- With a unit frame part hidden: read at the probe's pace, each move a tick.
ns.AnyUnitPartHidden = function() return true end
s = MouseSecond(true, true)
Check(s.reads <= 18 and s.reads >= 14 and s.ticks >= 14, ("out of CineMode, a unit frame part hidden: %d reads, %d "
	.. "ticks a second (each move a tick: the pass decides)"):format(s.reads, s.ticks))
ns.AnyUnitPartHidden = function() return false end
ns.lastCinematic = true

-- A fight's start (2026-12-05, q0b0c: its cooldown icons, plates pass and
-- combat rows' warm-up sat in the fight's first frame): the second half not
-- in the frame the fight is first seen, the next one; that frame's time
-- carried to it. Old (ns.perfOld.restFightNow): in that frame, as before.
local function FightStart(old)
	ns.perfOld = old and { restFightNow = true } or nil
	local t = now + 10
	idle.rest.ranAt, idle.rest.dirty, idle.rest.hard, idle.rest.held = t, false, false, 0
	idle.rest.fightSeenAt, idle.rest.fightSeenFor = nil, nil
	idle.restFight = false
	ns.tintPace.busy = false
	-- (Out of a fight a moment: settled, nothing to run.)
	idle.RestDue(t + 0.2, false, true, 0.02)
	local first = idle.RestDue(t + 0.3, true, true, 0.02)
	local second, elapsed = idle.RestDue(t + 0.32, true, true, 0.02)
	local third = idle.RestDue(t + 0.34, true, true, 0.02)
	ns.perfOld = nil
	now = t + 0.4
	return first, second, elapsed, third
end
local first, second, elapsed, third = FightStart(false)
Check(not first, "a fight's first frame: the second half waits a frame")
Check(second and elapsed and elapsed >= 0.039, ("the next frame: it runs, with the first frame's time too (%s)")
	:format(tostring(elapsed)))
Check(not third, "...then its own pace again")
local oldFirst = FightStart(true)
Check(oldFirst, "ns.perfOld.restFightNow: in the fight's first frame, as before")
-- A fight's end (2026-12-05, qf05a: combat rows' warm-up 0.7 ms and ready
-- icons 0.7 in the end frame): the same, the frame after. Old
-- (ns.perfOld.restFightEndNow): in that frame, as before.
local function FightEnd(old)
	ns.perfOld = old and { restFightEndNow = true } or nil
	local t = now + 10
	idle.rest.ranAt, idle.rest.dirty, idle.rest.hard, idle.rest.held = t, false, false, 0
	idle.rest.fightSeenAt, idle.rest.fightSeenFor = nil, nil
	idle.restFight = true
	local endFirst = idle.RestDue(t + 0.3, false, true, 0.02)
	local endSecond, endElapsed = idle.RestDue(t + 0.32, false, true, 0.02)
	ns.perfOld = nil
	now = t + 0.4
	return endFirst, endSecond, endElapsed
end
local endFirst, endSecond, endElapsed = FightEnd(false)
Check(not endFirst, "a fight's end frame: the second half waits a frame")
Check(endSecond and endElapsed and endElapsed >= 0.039,
	("the next frame: it runs, with the end frame's time too (%s)"):format(tostring(endElapsed)))
Check(FightEnd(true), "ns.perfOld.restFightEndNow: in the fight's end frame, as before")
-- (A fight seen, gone before a run, then a new one: the new one waits its
-- frame too, not cut short by the first one's mark.)
do
	local t = now + 10
	idle.rest.ranAt, idle.rest.dirty, idle.rest.hard, idle.rest.held = t, false, false, 0
	idle.rest.fightSeenAt, idle.rest.fightSeenFor = nil, nil
	idle.restFight = false
	local seen = idle.RestDue(t + 0.3, true, true, 0.02)
	idle.RestDue(t + 0.32, false, true, 0.02)
	local again = idle.RestDue(t + 0.9, true, true, 0.02)
	Check(not seen and not again, ("a fight off and on before a run: the new one waits its frame too (%s, %s)")
		:format(tostring(seen), tostring(again)))
	now = t + 1
end

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
