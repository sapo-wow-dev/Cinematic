-- The letterbox sliding out as a fight starts (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/letterboxfightout.lua
-- The user, 2026-12-09: "i have letterbox to go away in combat. there used to
-- be a letterbox transition but now its instant". The tick's second half
-- runs on changes only since 2026-12-07 (b091cb5f), so its first run in a
-- fight carried the whole wait since its last run, up to MAX_STEP (0.25 s),
-- and the bars' way out in a fight takes the Fade in time in fights (0.2 s):
-- gone in that one step. A part starting from rest now steps by the frame's
-- own time (idleTick.StartStep). PASS or FAIL.
-- luacheck: ignore 121 122
local fails = 0
local function Check(client, name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

local FRAME = 1 / 60
local function RunClient(client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local idle = ns.idleTick
	if not (ns.UpdateLetterbox and idle and idle.StartStep) then
		Check(client, "Atmosphere and idleTick.StartStep loaded", false)
		return
	end
	if not ns.letterbox then ns.CreateLetterbox() end
	local fight = false
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	UIParent.GetHeight = function() return 768 end
	UIParent.GetWidth = function() return 1835 end
	local db = ns.db
	db.letterbox, db.letterboxWorld, db.letterboxOffInCombat = true, false, true
	db.combatFadeInTime, db.fadeInTime = 0.2, 1.5
	local look = ns.LetterboxLook()
	look.letterboxTime = 0 -- (the player's: the bars follow the fade times)

	-- In: the bars up and settled, nothing moving.
	for _ = 1, 400 do ns.UpdateLetterbox(true, FRAME) end
	ns.UpdateLetterbox(true, FRAME)
	Check(client, "bars up and still before the fight", ns.letterbox:IsShown() and not ns.letterboxMoving)

	-- The fight's first run after a long quiet wait (held 0.25 s, the cap).
	fight = true
	Check(client, "the way out in a fight takes the fight's Fade in time", ns.LetterboxTime(look, false) == 0.2,
		ns.LetterboxTime(look, false))
	local step = idle.StartStep(ns.letterboxMoving, 0.25, FRAME)
	Check(client, "from rest: this frame's own step, not the held wait", step == FRAME, step)
	ns.UpdateLetterbox(false, step)
	Check(client, "first run in the fight: the bars still there, sliding", ns.letterbox:IsShown() and ns.letterboxMoving)
	local frames = 1
	while ns.letterbox:IsShown() and frames < 200 do
		ns.UpdateLetterbox(false, idle.StartStep(ns.letterboxMoving, FRAME, FRAME))
		frames = frames + 1
	end
	Check(client, "slid out over the 0.2 s (about 12 frames)", frames >= 10 and frames <= 14, frames .. " frames")

	-- Moving: the held time is real (a tick that skipped frames mid-slide).
	Check(client, "moving: the held time kept", idle.StartStep(true, 0.1, FRAME) == 0.1)
	Check(client, "a frame longer than the held time: the held time", idle.StartStep(false, 0.01, FRAME) == 0.01)

	-- The cause pinned: the held wait as the step takes them out at once.
	fight = false
	for _ = 1, 400 do ns.UpdateLetterbox(true, FRAME) end
	fight = true
	ns.UpdateLetterbox(false, 0.25)
	Check(client, "(the cause) a 0.25 s step: gone in one run", not ns.letterbox:IsShown())
end

RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
