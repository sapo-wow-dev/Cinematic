-- The frames pass's safety timer and what wakes the pass in its place (offline,
-- Lua 5.1 via run.py, the real update tick on pretend time):
--   python -I Tools/offline/run.py Tools/offline/passwake.lua [forever|retail] < /dev/null
-- Since 2026-12-03 the pass waits framesPass.SAFE (5 s) in CineMode with
-- nothing changing, not 0.25 / 1 s (run q0083: its timer passes changed no
-- frame and no rule word). What the timer was there for wakes it instead:
-- a known end time (ns.WakeFramesAt: a hold, a peek, the Calm Timer), the
-- watch (Frames.lua's ns.FramesWatch: a rule word in use, a frame group's own
-- check), a settings change; and the faded frames whose alpha the game
-- changes are put back by the watch alone. ns.perfOld.passTimer: as before.
-- Frames fade as in CineMode here by the welcome window's demo (ns.fadeDemo).
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local swimming, indoors = false, false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	IsModifierKeyDown = function() return false end
	IsSwimming = function() return swimming end
	IsIndoors = function() return indoors end
	IsFalling = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
Minimap.GetZoom = function() return 0 end -- (numbers: the stand-in's own are stubs)
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
ns.EditModeActive = function() return false end
ns.OnTaxi = function() return false end
-- (Gear damaged, as the game says it: since 6668a330 Frames.lua asks on its
-- durability events and wakes the pass itself (tickTables.WatchWake), no
-- longer through the watch; so the game's answer, not ns.HasDurabilityAlert.)
local durability = false
GetInventoryAlertStatus = function(slot) return (durability and slot == 1) and 1 or 0 end -- luacheck: ignore 121
-- (What woke the tick: an evented word's WatchWake says it through ns.WakeTick.)
local wakeTick, wokeFor = ns.WakeTick, {}
ns.WakeTick = function(why, ...)
	wokeFor[#wokeFor + 1] = why
	if wakeTick then return wakeTick(why, ...) end
end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES or {}) do db[key] = true end
if ns.BumpSettings then ns.BumpSettings() end

-- The update tick: Core.lua's frame with PLAYER_STARTED_MOVING and
-- PLAYER_LEVEL_UP (its OnEvent is the profiler's wrapper), its loop.
local ticker
for _, frame in ipairs(wow.frames) do
	if frame._events and frame._events.PLAYER_STARTED_MOVING and frame._events.PLAYER_LEVEL_UP
		and frame._events.NAME_PLATE_UNIT_ADDED then
		ticker = frame
	end
end
Check(ticker ~= nil, "Core.lua's tick frame found")
if not ticker then return print("1 FAILED") end
if not (ticker._scripts.OnUpdate) then wow.Fire("PLAYER_ENTERING_WORLD", true, false) end
local Tick = ticker._scripts.OnUpdate
Check(Tick ~= nil and ns.WakeFramesAt ~= nil and ns.FramesWatch ~= nil, "the tick, ns.WakeFramesAt and ns.FramesWatch")
if not Tick then return print((failed) .. " FAILED") end

-- Each whole pass's time, and what the watch woke it for (its answer).
local passes, watchSaw = {}, {}
local update, watch = ns.UpdateFrames, ns.FramesWatch
ns.UpdateFrames = function(...)
	passes[#passes + 1] = now
	return update(...)
end
ns.FramesWatch = function(...)
	local saw = watch(...)
	if saw then watchSaw[#watchSaw + 1] = saw end
	return saw
end
local function Run(seconds)
	local from = #passes + 1
	for _ = 1, math.floor(seconds * 30 + 0.5) do
		now = now + 1 / 30
		pcall(Tick, ticker, 1 / 30)
	end
	return #passes - from + 1
end
-- Up to just after a whole pass (so the 5 s timer is far off).
local function Sync()
	local n = #passes
	for _ = 1, 30 * 7 do
		now = now + 1 / 30
		pcall(Tick, ticker, 1 / 30)
		if #passes > n then return true end
	end
	return false
end
-- The delay from now to the next whole pass (nil: none within seconds).
local function NextPass(seconds)
	local at, n = now, #passes
	for _ = 1, math.floor(seconds * 30 + 0.5) do
		now = now + 1 / 30
		pcall(Tick, ticker, 1 / 30)
		if #passes > n then return passes[n + 1] - at end
	end
	return nil
end
local function Fmt(d) return d and ("%.2f s"):format(d) or "none" end
local function Saw(word)
	for _, w in ipairs(watchSaw) do if w == word then return true end end
	return false
end

ns.fadeDemo = true -- (frames as in CineMode)
Run(4) -- (its fades done, everything settled)

-- 1: nothing changing: the timer's passes only, every SAFE seconds.
local n = Run(12)
Check(n <= 3, ("12 s with nothing changing: %d whole passes (the timer 5 s; old: every 0.25-1 s)"):format(n))
ns.perfOld = { passTimer = true }
Run(1)
n = Run(6)
Check(n >= 5, ("ns.perfOld.passTimer (the bench's old code): %d whole passes in 6 s, as before"):format(n))
ns.perfOld = nil

-- 2: a known end time: the pass at it.
Sync()
ns.WakeFramesAt(now + 1)
local d = NextPass(3)
Check(d and d >= 0.95 and d <= 1.15, "an end time 1 s ahead: the next pass at " .. Fmt(d))

-- 3: the Calm Timer's end after a fight (the fight's end itself runs one).
db.calmTime = 3
Sync()
wow.Fire("PLAYER_REGEN_ENABLED")
Run(0.2)
d = NextPass(4)
Check(d and d >= 2.6 and d <= 3.0, ("the Calm Timer's end (%d s after the fight): the next pass at %s after 0.2 s"):format(
	db.calmTime, Fmt(d)))

-- 4: a rule word in use, changing with no event: the watch wakes the pass.
ns.CompileRule("swimming")
Run(1)
Sync()
-- (Since 2026-12-07 a position word (Frames.lua's WORD_MOVING) is looked at
-- only while moving or falling and MOVED_LOOK after: water is entered by
-- moving or falling. Standing still it isn't read at all.)
local sawBefore = #watchSaw
Run(1)
Check(not Saw("swimming") or #watchSaw == sawBefore, "standing still, nothing changed: the swimming word not looked at")
wow.Fire("PLAYER_STARTED_MOVING")
ns.playerMoving = true
swimming = true
d = NextPass(3)
Check(d and d <= 0.6 and Saw("swimming"), "a rule naming swimming, swimming starting as you move: the next pass at "
	.. Fmt(d))
swimming = false
Run(1)
wow.Fire("PLAYER_STOPPED_MOVING")
ns.playerMoving = false
Run(1)

-- 5: a frame group's own check (a durability alert, Durability row), and
-- indoors (Keep minimap open indoors).
Sync()
durability = true
wow.Fire("UPDATE_INVENTORY_DURABILITY")
local woke = false
for _, why in ipairs(wokeFor) do if why == "durability" then woke = true end end
d = NextPass(3)
Check(d and d <= 0.6 and woke, "a durability alert coming (its event): the next pass at " .. Fmt(d))
Sync()
indoors = true
d = NextPass(3)
Check(d and d <= 0.6 and Saw("indoors"), "going indoors: the next pass at " .. Fmt(d))

-- 6: a settings change: at once. (ns.BumpSettings, Core.lua: with the inert
-- plan's settings gate; SKIP on a tree without it.)
if ns.BumpSettings then
	Sync()
	ns.BumpSettings()
	d = NextPass(3)
	Check(d and d <= 0.2, "a setting changed: the next pass at " .. Fmt(d))
else
	print("SKIP a setting changed: no ns.BumpSettings here")
end

-- ...and the old code: none of it (the old timer's pace only).
ns.perfOld = { passTimer = true }
Run(1)
local seen = #watchSaw
swimming = true
Run(1)
Check(#watchSaw == seen, "ns.perfOld.passTimer: the watch doesn't run")
swimming = false
ns.perfOld = nil
Run(1)

-- 6b: the Why window open at rest (a player's report 2026-12-06: every row
-- "CAN'T TELL, isn't fading frames (off or paused)" in CineMode, the pass 5 s
-- apart and a reason trusted for 1 s). Explain asks for a pass once a note is
-- NOTE_REFRESH old: asked 4 times a second (the card's pace), each answer
-- after the first fresh, and no more than ~2 passes a second for it.
local why = ns.why
local whyEntry, whyOrder, whyFirst
if why and why.RowEntries then
	whyOrder, whyFirst = why.RowEntries()
	for _, key in ipairs(whyOrder) do
		local e = whyFirst[key].entry
		if not (e.group == "prd" or e.group == "prdpower" or e.group == "prdmana") then whyEntry = e break end
	end
end
if not whyEntry then
	Check(false, "the Why window at rest: no frame row to explain (ns.why.RowEntries)")
else
	Sync()
	Run(1.5) -- (any note from before now stale)
	why.LookAtRows(whyOrder, whyFirst)
	local from, unknown, statuses = #passes, 0, {}
	for i = 1, 20 do
		local ok, _, status = pcall(why.Explain, whyEntry)
		status = ok and status or ("error " .. tostring(_))
		statuses[#statuses + 1] = tostring(status)
		if i > 1 and (status == "unknown" or not ok) then unknown = unknown + 1 end
		Run(0.25)
	end
	local ran = #passes - from
	why.LookAway()
	Check(unknown == 0, ("the Why window at rest, %s explained 4 times a second for 5 s: %d answers after the first " ..
		"can't tell (%s)"):format(tostring(whyEntry.name or whyEntry.group), unknown, table.concat(statuses, " ")))
	Check(ran >= 5 and ran <= 14, ("...%d whole passes for it in 5 s (wanted ~2 a second, NOTE_REFRESH %.2f s)"):format(
		ran, why.NOTE_REFRESH or -1))
	Run(1)
	from = #passes
	Run(6)
	Check(#passes - from <= 3, ("...closed: %d whole passes in 6 s, the timer's again"):format(#passes - from))
end

-- 7: a faded frame whose alpha the game puts back: the watch puts it back
-- again, no whole pass.
local frame = CreateFrame("Frame", "PassWakeTestFrame", UIParent)
local alpha = 0
frame.SetAlpha = function(_, a) alpha = a end
frame.GetAlpha = function() return alpha end
local entry = { frame = frame, name = "PassWakeTestFrame", group = "bars", alpha = 0, applied = 0 }
ns.framesResetWatch[entry] = true
Run(6)
Sync()
alpha = 1 -- (the game)
local from = #passes
Run(0.5)
Check(alpha == 0 and #passes == from, ("a faded frame the game set to 1: back to 0 by the watch (%s), %d whole passes"):format(
	tostring(alpha), #passes - from))
entry.alpha = 1 -- (no longer faded: let go)
Run(0.5)
Check(ns.framesResetWatch[entry] == nil, "...let go once it isn't faded")

-- 8: out of CineMode: the timer OFF_SAFE (2 s), a wake no sooner than 0.5 s
-- after the last pass (the old IDLE_PASS).
ns.fadeDemo = nil
Run(4)
n = Run(10)
Check(n >= 4 and n <= 6, ("out of CineMode, nothing changing: %d whole passes in 10 s (every 2 s)"):format(n))

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
