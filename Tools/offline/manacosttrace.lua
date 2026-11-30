-- The personal mana cost's trace lines (Style/PersonalManaCost.lua), offline,
-- Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/manacosttrace.lua [forever|retail] < /dev/null
-- A cast, then power ticks within the 2 s it traces. Trace logging off (a
-- player's copy): nothing logged, and the lines not built (2026-11-30: built
-- first, ~150 B a tick); on (logDetail, as /cine debug record or the dev
-- copy): logged as before. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	UnitPower = function() return math.floor(now * 100) end -- (changing, as in play: a new line each tick)
	UnitCastingInfo = function() return nil end
end)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local logged = 0
local Log = ns.Log
ns.Log = function(category, ...) if category == "manacost" then logged = logged + 1 end return Log(category, ...) end
local function Ticks(n)
	wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 133)
	for _ = 1, n do
		now = now + 0.01
		wow.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
	end
end
ns.db.logDetail, ns.db.verboseLog = false, false
Ticks(10)
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
logged = 0
for _ = 1, 50 do Ticks(20) end
local kb = collectgarbage("count") - before
collectgarbage("restart")
print(("KB %.2f per 1000 power ticks, trace off"):format(kb))
Check(logged == 0, ("trace off: nothing logged (%d)"):format(logged))
Check(kb < 230, ("trace off: %.2f KB per 1000 ticks (the lines not built)"):format(kb))
ns.db.logDetail = true
logged = 0
Ticks(5)
Check(logged == 6, ("trace on: the cast and its 5 ticks logged (%d)"):format(logged))
ns.db.logDetail = false
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
