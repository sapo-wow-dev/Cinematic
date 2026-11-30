-- The log's trim (Diagnostics.lua ns.Log), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/logtrim.lua [forever|retail]
-- Past its cap (500 lines, 5000 with verbose logging) plus 50, the oldest go:
-- the newest kept in order, the same table (in place, 2026-11-30: a new table
-- each trim was ~5 KB of garbage a line averaged out at 5000 lines). Checked
-- at both caps: lines kept, their order, the garbage per 1000 lines.
-- PASS or FAIL.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Run(verbose, cap, lines)
	ns.db.verboseLog = verbose
	ns.db.log = {}
	local held = ns.db.log
	for i = 1, cap do ns.Log("test", "warm " .. i) end
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for i = 1, lines do ns.Log("test", "line " .. i) end
	local kb = collectgarbage("count") - before
	collectgarbage("restart")
	local log = ns.db.log
	local n = #log
	local inOrder = log[n]:find("line " .. lines .. "$") ~= nil
	for i = 2, n do
		local a, b = log[i - 1]:match("(%d+)$"), log[i]:match("(%d+)$")
		local wa, wb = log[i - 1]:find("warm"), log[i]:find("warm")
		if not wa and not wb and tonumber(b) ~= tonumber(a) + 1 then inOrder = false end
	end
	local label = verbose and "verbose" or "plain"
	Check(n >= cap and n <= cap + 50, ("%s: %d lines kept (cap %d, +50 before a trim)"):format(label, n, cap))
	Check(inOrder, label .. ": the newest kept, in order, the last line last")
	Check(log == held, label .. ": the same table, trimmed in place")
	-- (Each line's own text is ~0.1-0.2 KB; a table copied each 50 lines added
	-- ~5 KB a line averaged at 5000.)
	Check(kb / lines < 0.6, ("%s: %.2f KB a line logged"):format(label, kb / lines))
end
Run(false, 500, 1000)
Run(true, 5000, 1000)
print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
