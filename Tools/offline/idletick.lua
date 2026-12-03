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
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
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

Wake(nil) -- (CineMode came on: the full pace for the fades)
Check(not Step().quiet, "CineMode just came on: full pace")
Step(settle + 0.1)
Check(Step().quiet, ("after %.1f s settled: quiet (slow tick)"):format(settle))

for _, event in ipairs({ "chat message", "debuff peek", "quest reveal", "UPDATE_MOUSEOVER_UNIT", "UNIT_AURA",
	"MINIMAP_PING", "frame links" }) do
	Wake(event)
	Check(Step().quiet, "a wake by " .. event .. " doesn't hold the full pace")
end

for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "group changed",
	"PLAYER_MOUNT_DISPLAY_CHANGED" }) do
	Wake(event)
	local busy = not Step().quiet
	Step(settle - 0.3)
	local stillBusy = not Step().quiet
	Step(0.5)
	local quietAfter = Step().quiet
	Check(busy and stillBusy and quietAfter, ("%s: full pace for its fades (%.1f s), then quiet"):format(event, settle))
end

-- The frames' pass's own fades still keep the full pace.
Wake("chat message")
ns.framesSettled = false
Check(not Step().quiet, "a frame fading in for the chat peek: full pace while it fades")
ns.framesSettled = true
Check(Step().quiet, "the fade done: quiet")

-- A fight's start or end: full pace.
now = now + 0.01
idle.Note(now, true, true, nil)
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
-- (Each part's own state settled, as its last run leaves it.)
for _ = 1, 3 do
	pcall(ns.UpdateTint, false, 1, false, false)
	pcall(ns.UpdateLetterbox, false, 1)
end
ns.plates.quiet, ns.plates.rollOnly, ns.plates.seen.at = true, false, now
ns.musicPace.busy, ns.readyPace.moving, ns.taxiBusy = false, false, false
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
Check(Second(true) == 30, "a fight: every tick")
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

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
