-- The rules' moving fact read only when a rule goes by it (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/movingfact.lua [forever|retail] < /dev/null
-- Frames.lua's ns.RuleFacts read ns.playerMoving every working out, rule or
-- not: each step or stop moved the facts stamp (ns.factsGen), so the combat
-- list was worked out again (~1 ms) and the names rows asked again, turning
-- and jumping in a city (/perf 2026-12-06). Now only with a rule naming
-- moving, auto-run or RP walk, or all asked (the editor, Inspect).
-- Walks and stops ten times each way: no rule, the stamp stays; a moving
-- rule, it moves each time and the fact is right; all asked, the same;
-- ns.perfOld.movingFact, the old way, it moves with no rule. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 1000
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
-- luacheck: pop
ns.OnTaxi = function() return false end -- (the stand-in's answers a stub: on a flight path, moving off)
ns.GetPlayerSpeed = function() return 7 end -- (running: the RP walk word asks it)
local failed = 0
local function Check(ok, text, detail)
	if not ok then failed = failed + 1 end
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- Ten walks and stops, each worked out afresh (past the facts' hold): how
-- often the stamp moved, and whether the fact matched each time.
local function Walks(used, all, old)
	ns.perfOld = old and { movingFact = true } or nil
	ns.factsUsed = used
	ns.factsEvery = all or nil
	ns.playerMoving = false
	now = now + 5
	ns.RuleFacts(false)
	local moved, right = 0, 0
	for i = 1, 20 do
		ns.playerMoving = i % 2 == 1
		now = now + 5
		local gen = ns.factsGen
		local facts = ns.RuleFacts(false)
		if ns.factsGen ~= gen then moved = moved + 1 end
		if facts.moving == ns.playerMoving then right = right + 1 end
	end
	ns.perfOld, ns.factsEvery, ns.playerMoving = nil, nil, false
	return moved, right
end

local moved = Walks({})
Check(moved == 0, "no rule names moving: walking and stopping leave the facts stamp alone", ("%d of 20 moved it"):format(moved))
local right
moved, right = Walks({ moving = true })
Check(moved == 20 and right == 20, "a rule names moving: the stamp moves each step or stop, the fact right",
	("%d moved, %d right of 20"):format(moved, right))
moved = Walks({ autorun = true })
Check(moved == 20, "a rule names auto-run: moving still read (auto-run goes by it)", ("%d of 20"):format(moved))
moved, right = Walks({}, true)
Check(moved == 20 and right == 20, "all asked (the rule editor, Inspect): read, the fact right",
	("%d moved, %d right of 20"):format(moved, right))
moved = Walks({}, false, true)
Check(moved == 20, "the old way (ns.perfOld.movingFact): read with no rule", ("%d of 20"):format(moved))

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
