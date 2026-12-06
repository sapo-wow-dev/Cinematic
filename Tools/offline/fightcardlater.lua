-- Entering combat's card drawn the frame after the fight starts (/perf
-- 2026-12-05: drawn in it, ~0.8-0.9 ms of that frame's 7-9 ms):
--   python -I Tools/offline/run.py Tools/offline/fightcardlater.lua [forever|retail] < /dev/null
-- PLAYER_REGEN_DISABLED, against a mob and an enemy player: no card fired in
-- that frame, the same card (combatIn / combatPvp) the next; the fight over
-- before that frame: none; old (ns.perfOld.fightCardNow): in that frame.
-- PASS or FAIL.
local client = arg and arg[1] or "forever"
local units, timers = {}, {}
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	IsInInstance = function() return false, "none" end
	UnitExists = function(unit)
		local base = unit:match("^(.-)target$")
		if base and base ~= "" then return false end
		return units[unit] ~= nil
	end
	UnitGUID = function(unit) return units[unit] and units[unit].guid or nil end
	UnitIsPlayer = function(unit) return units[unit] and units[unit].player or false end
	UnitCanAttack = function(_, unit) return units[unit] and units[unit].enemy or false end
	UnitIsUnit = function() return false end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
-- (The next frame: the timers set so far run.)
local function NextFrame()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
end

local fired = {}
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, ...)
	-- (Only one that plays: Fire's own return counts waits too, so its row's
	-- answer, as Tools/offline/pvpcardmatrix.lua.)
	if (id == "combatIn" or id == "combatPvp") and ns.CardAllowed(id, "enter") then fired[#fired + 1] = id end
	if id == "combatOut" and ns.CardAllowed(id, "leave") then fired[#fired + 1] = id end
	return Fire(id, card, ...)
end
ns.db.cards, ns.db.combatOnEnter, ns.db.cardCombatPvpOn = true, true, true

local function Fight(foe, old, endFirst)
	ns.perfOld = old and { fightCardNow = true } or nil
	for k in pairs(units) do units[k] = nil end
	units.target = foe == "player" and { guid = "Player-1-0001", player = true, enemy = true }
		or { guid = "Creature-0-1-2-3-4-5", player = false, enemy = true }
	NextFrame()
	for k in pairs(fired) do fired[k] = nil end
	wow.Fire("PLAYER_REGEN_DISABLED")
	local inFrame = fired[1]
	if endFirst then wow.Fire("PLAYER_REGEN_ENABLED") end
	-- (The target gone by then: the card picked in the fight's frame stays.)
	units.target = nil
	NextFrame()
	local after = fired[1]
	if ns.Cards.Stop then pcall(ns.Cards.Stop) end
	if not endFirst then wow.Fire("PLAYER_REGEN_ENABLED") end
	NextFrame()
	ns.perfOld = nil
	return inFrame, after, #fired
end

for _, foe in ipairs({ "mob", "player" }) do
	local want = foe == "player" and "combatPvp" or "combatIn"
	local inFrame, after, count = Fight(foe, false)
	Check(inFrame == nil and after == want and count == 1, ("%s: none in the fight's frame, %s the next (%s, %s, %d)")
		:format(foe, want, tostring(inFrame), tostring(after), count))
	local oldIn, _, oldCount = Fight(foe, true)
	Check(oldIn == want and oldCount == 1, ("%s, old: %s in the fight's frame (%s, %d)")
		:format(foe, want, tostring(oldIn), oldCount))
	local _, endedAfter, endedCount = Fight(foe, false, true)
	Check(endedAfter == nil and endedCount == 0 and ns.CardFightPending() == nil,
		("%s: the fight over before the card's frame: none (%s, %d)"):format(foe, tostring(endedAfter), endedCount))
end
ns.db.combatOnEnter = false
local inFrame, after = Fight("mob", false)
Check(inFrame == nil and after == nil, "Entering combat off: no card either frame")

-- Leaving combat's card the frame after the fight ends too (/perf 2026-12-05
-- qf05a: drawn in it, 0.64 ms of that frame's 6 ms); old
-- (ns.perfOld.fightCardEndNow): in that frame; a new fight before its frame:
-- none. (combatMinFight 0: the fights here take no time.)
ns.db.combatOnLeave, ns.db.combatMinFight = true, 0
local function Leave(old, again)
	ns.perfOld = old and { fightCardEndNow = true } or nil
	wow.Fire("PLAYER_REGEN_DISABLED")
	NextFrame()
	if ns.Cards.Stop then pcall(ns.Cards.Stop) end
	for k in pairs(fired) do fired[k] = nil end
	wow.Fire("PLAYER_REGEN_ENABLED")
	local leaveIn = fired[1]
	if again then wow.Fire("PLAYER_REGEN_DISABLED") end
	NextFrame()
	local leaveAfter, leaveCount = fired[1], #fired
	if ns.Cards.Stop then pcall(ns.Cards.Stop) end
	if again then
		wow.Fire("PLAYER_REGEN_ENABLED")
		NextFrame()
		if ns.Cards.Stop then pcall(ns.Cards.Stop) end
	end
	ns.perfOld = nil
	return leaveIn, leaveAfter, leaveCount
end
local leaveIn, leaveAfter, leaveCount = Leave(false)
Check(leaveIn == nil and leaveAfter == "combatOut" and leaveCount == 1,
	("Leaving combat: none in the end frame, its card the next (%s, %s, %d)")
	:format(tostring(leaveIn), tostring(leaveAfter), leaveCount))
local oldLeave, _, oldLeaveCount = Leave(true)
Check(oldLeave == "combatOut" and oldLeaveCount == 1, ("Leaving combat, old: in the end frame (%s, %d)")
	:format(tostring(oldLeave), oldLeaveCount))
local _, againAfter, againCount = Leave(false, true)
Check(againAfter == nil and againCount == 0,
	("a new fight before its frame: no Leaving combat card (%s, %d)"):format(tostring(againAfter), againCount))
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
