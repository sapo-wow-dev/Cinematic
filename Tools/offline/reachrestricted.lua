-- ns.Reachable (Checks.lua) while the game limits addons with no fight on: a PvP
-- match, an encounter, a Mythic+ run (and a forced Combat restriction). Offline,
-- Lua 5.1 via Tools/offline/run.py:
--   python -I Tools/offline/run.py Tools/offline/reachrestricted.lua <forever|retail> < /dev/null
-- A player's FadeDetached.lua:58 "calling 'IsIgnoringParentAlpha' on bad self"
-- (Forever, PvP match, out of a fight, 2026-12-15, run qc879: with PvPMatch,
-- Encounter, ChallengeMode or Combat forced on and no fight, 15780 of 103726
-- parts refused and CanBeAccessedInContext() was false on exactly those; Map
-- left them all reachable). Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212

local client = ... or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local fight = false
InCombatLockdown = function() return fight end
Enum = Enum or {}
Enum.AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, Map = 3, PvPMatch = 4, Chat = 5 }
local on = {}
local asked = 0
C_RestrictedActions = { IsAddOnRestrictionActive = function(kind) asked = asked + 1; return on[kind] == true end }
local timers = {}
C_Timer = C_Timer or {}
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end

-- A part the game refuses to addons while restricted: not forbidden, but
-- CanBeAccessedInContext() is false then.
local function Part()
	local part = { IsForbidden = function() return false end }
	function part:CanBeAccessedInContext() return not self.refuse end
	return part
end
local function Restrict(kind, value)
	on[Enum.AddOnRestrictionType[kind]] = value
	wow.Fire("ADDON_RESTRICTION_STATE_CHANGED", Enum.AddOnRestrictionType[kind], value and 1 or 0)
end

local part = Part()
part.refuse = true
Check("nothing limited: reachable (no fight, no restriction)", ns.Reachable(part) == true)

Restrict("PvPMatch", true)
Check("PvP match on, no fight: a refusing part isn't reachable", ns.Reachable(part) == false)
local ok = Part()
Check("PvP match on: a part that doesn't refuse still is", ns.Reachable(ok) == true)
Restrict("PvPMatch", false)
for _, fn in ipairs(timers) do fn() end
Check("PvP match over: reachable again", ns.Reachable(part) == true)

for _, kind in ipairs({ "Encounter", "ChallengeMode", "Combat" }) do
	Restrict(kind, true)
	Check(kind .. " on, no fight: a refusing part isn't reachable", ns.Reachable(part) == false)
	Restrict(kind, false)
	for _, fn in ipairs(timers) do fn() end
end

Restrict("Map", true)
Check("Map on (a dungeon's names): left alone, as tested: reachable", ns.Reachable(part) == true)
Restrict("Map", false)

-- Asked once a change, not a call: the answer is kept.
for _, fn in ipairs(timers) do fn() end
asked = 0
for _ = 1, 1000 do ns.Reachable(part) end
Check("the restriction is asked at most once a change, not per call", asked <= #({ "Combat", "Encounter", "ChallengeMode", "PvPMatch" }), asked)

-- The game answers false while its own event is dispatched: asked again a frame on.
timers = {}
on = {}
local early = true
C_RestrictedActions.IsAddOnRestrictionActive = function(kind)
	return not early and kind == Enum.AddOnRestrictionType.PvPMatch
end
wow.Fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 1)
Check("an answer taken inside the event isn't kept", ns.Reachable(part) == true) -- (still false then: asked now, early)
early = false
for _, fn in ipairs(timers) do fn() end
Check("asked again the next frame: now limited", ns.Reachable(part) == false)

-- (A real fight: InCombatLockdown is captured at load in Checks.lua, so the stand-in can't flip it;
-- the game run covers it: reachfight's fight step, run qc879, 0 refusals past ns.Reachable.)
timers = {}
on = {}
C_RestrictedActions.IsAddOnRestrictionActive = function() return false end
wow.Fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 0)
for _, fn in ipairs(timers) do fn() end

-- A client with no C_RestrictedActions behaves as before.
C_RestrictedActions = nil
wow.Fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 0)
for _, fn in ipairs(timers) do fn() end
Check("no C_RestrictedActions: reachable out of a fight, no error", ns.Reachable(part) == true)

-- luacheck: pop
print(fails == 0 and "ALL PASS" or ("FAILED: " .. fails))
os.exit(fails == 0 and 0 or 1)
