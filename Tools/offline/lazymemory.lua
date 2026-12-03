-- Every settings page made on first open (Options.lua's lazyPages), one at a
-- time on the stand-in: none errors, none runs away with memory. A runaway
-- is stopped at STOP_MB (a page caught in a loop, 2026-12-03: Card Styles'
-- preview split a stub zone name into letters for ever, 16 GB, the user's PC
-- frozen), and the page and its stack are named.
--
--   python -I Tools/offline/run.py Tools/offline/lazymemory.lua [forever|retail]
-- Exit 1 on any problem.
-- luacheck: push ignore 111 112 113 212
local STOP_MB, PAGE_MB = 600, 40
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local current, stopped
debug.sethook(function()
	if stopped or collectgarbage("count") < STOP_MB * 1024 then return end
	stopped = debug.traceback(("past %d MB making %s"):format(STOP_MB, tostring(current)), 2)
	error(stopped, 0)
end, "", 100000)

local pages, worst, worstName = 0, 0, "?"
collectgarbage("collect")
local last = collectgarbage("count")
for _, entry in ipairs(ns.lazySettingsPages or {}) do
	if not entry.made then
		current = entry.name
		local ok, err = pcall(entry.Make, "lazymemory test")
		if stopped then break end
		pages = pages + 1
		collectgarbage("collect")
		local now = collectgarbage("count")
		local grew = (now - last) / 1024
		if grew > worst then worst, worstName = grew, entry.name end
		Check(("%s made"):format(tostring(entry.name)), ok and grew < PAGE_MB,
			not ok and tostring(err):sub(1, 300) or grew >= PAGE_MB and ("+%.1f MB"):format(grew) or nil)
		last = now
	end
end
debug.sethook()
Check("no page ran away with memory", stopped == nil, stopped and stopped:sub(1, 1500))
Check("pages were waiting to be made", pages > 50, pages)
print(("lazymemory %s: %d pages, %.0f MB after, biggest %s +%.1f MB"):format(client, pages,
	collectgarbage("count") / 1024, worstName, worst))
print(fails == 0 and "lazymemory offline: all passed" or ("lazymemory offline: " .. fails .. " failed"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
