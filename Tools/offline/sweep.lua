-- The settings sweep (Dev/Sweep.lua, /cine debug sweep) run outside the game,
-- on the stand-in (wow.lua): every page opened, every setting changed and
-- put back. The stand-in's stubs make some FAIL lines of their own (a slider
-- that reads 0-1, a size that's always 0), so the FAIL lines are compared
-- with the last saved ones (sweep-baseline-<client>.txt) and only new ones
-- count. Exit 1 on a new one, on a known one that no longer comes up (take it
-- off with --update), when the sweep doesn't finish, or on any WARN of its
-- switch-tree check (TreeCheck: shown, no baseline). A FAIL line added to
-- the baseline is an expectation change (Tools/audit.py since/guard): the
-- user's OK.
--
--   lua5.1 Tools/offline/sweep.lua <client> [--update]
--   python -I Tools/offline/run.py Tools/offline/sweep.lua forever
--
-- --update saves this run's FAIL lines as the baseline (after a change
-- that's meant, or to take a fixed one off the list).
local client, flag = ...
assert(client == "forever" or client == "retail", "usage: sweep.lua <forever|retail> [--update]")
local update = flag == "--update"
local BASELINE = ("Tools/offline/sweep-baseline-%s.txt"):format(client)
local MAX_TICKS = 400000

local now = 0
-- (A clock that moves, in place before the files keep their own copy of
-- GetTime: the sweep waits between its steps.)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- (Every part loaded, so every page is swept: a fresh install with Load
	-- Quality of Life ticked, as check.lua. A new install starts without it
	-- since 2026-12-09, Modules.lua's OFF_FOR_NEW.)
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	rawset(_G, "GetTime", function() return now end)
	rawset(_G, "GetFramerate", function() return 60 end)
	-- (Numbers the stand-in's stubs don't give: the tint's clock.)
	rawset(_G, "GetClockTime", function() return 12, 0 end)
	rawset(_G, "GetGameTime", function() return 12, 0 end)
end)

-- The sweep's driver runs from ns.SetOnUpdate: catch it and call it ourselves.
-- (Only its own frame, the last one set as it starts: the pages it opens set
-- and clear OnUpdates of their own.)
local driver, driverFrame, starting
local setOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn)
	if starting and fn then driverFrame = frame end
	if frame == driverFrame then driver = fn end
	return setOnUpdate(frame, fn)
end

if not ns.SettingsSweep then
	print("sweep: no ns.SettingsSweep (Dev/Sweep.lua not in CinematicDev.toc?)")
	os.exit(1)
end
starting = true
ns.SettingsSweep("seed 1") -- (the same dropdown choices every run)
starting = false
if not driver then
	print("sweep: didn't start: " .. table.concat(CinematicDB.sweepLog or {}, " | "))
	os.exit(1)
end
local ticks = 0
while driver and ticks < MAX_TICKS do
	now = now + 1 / 60
	ticks = ticks + 1
	local fn = driver
	local ok, err = pcall(fn, nil, 1 / 60)
	if not ok then
		print("sweep: its driver errored: " .. tostring(err))
		os.exit(1)
	end
	-- (Finish takes the driver off: ns.SetOnUpdate(driver, nil).)
end

local log = CinematicDB.sweepLog or {}
if (os.getenv("SWEEP_DEBUG") or "") ~= "" then
	local shown = {}
	for _, line in ipairs(log) do
		local at = line:match("FAIL .-: Lua error[^:]*: ([%w/]+%.lua:%d+)")
		if at and not shown[at] then shown[at] = true print(line) end
	end
end
local summary
local fails, seen = {}, {}
for _, line in ipairs(log) do
	local text = line:gsub("^[%d%.]+ ", "")
	if text:find("^done: ") or text:find("^stopped: ") then summary = text end
	if text:find("^FAIL ") then
		-- (Numbers and the value tried out: the same fail on another run reads the same.)
		local key = text:gsub('setting ".-":', "setting:"):gsub("%-?%d+%.?%d*", "#")
		if not seen[key] then
			seen[key] = true
			fails[#fails + 1] = key
		end
	end
end
table.sort(fails)
print(("sweep %s: %s"):format(client, summary or "no summary (didn't finish)"))
-- The switch tree (Dev/Sweep.lua's TreeCheck, the user's rule "no exceptions"):
-- its count shown, and any WARN of it fails the run (2026-12-11: they went
-- only to the saved log, so a look left out of the tree never showed here).
local treeWarns, treeSaid = 0, false
for _, line in ipairs(log) do
	local text = line:gsub("^[%d%.]+ ", "")
	if text:find("^WARN tree ") then
		treeWarns = treeWarns + 1
		print("  TREE " .. text)
	elseif text:find("^%s*tree: %d+ icon tabs") then
		treeSaid = true
		print(("sweep %s: %s"):format(client, (text:gsub("^%s+", ""))))
	end
end
if not treeSaid then print(("sweep %s: the switch tree wasn't checked"):format(client)) end

if update then
	local out = assert(io.open(BASELINE, "w"))
	for _, key in ipairs(fails) do out:write(key, "\n") end
	out:close()
	print(("sweep %s: %d FAIL lines saved as the baseline (%s)"):format(client, #fails, BASELINE))
	os.exit(summary and summary:find("^done") and 0 or 1)
end

local known = {}
local file = io.open(BASELINE, "r")
if file then
	for line in file:lines() do known[(line:gsub("\r", ""))] = true end
	file:close()
end
local new = {}
for _, key in ipairs(fails) do
	if not known[key] then new[#new + 1] = key end
	known[key] = nil
end
-- (A known line that no longer comes up FAILs too: left on the list, the
-- same error coming back is never seen. 120 of the 152 first saved stayed
-- on the list for days that way, prerelease audit 2026-11-23. --update
-- takes them off; it's run on a fixed tree, so nothing new is taken on.)
local goneKeys = {}
for key in pairs(known) do goneKeys[#goneKeys + 1] = key end
table.sort(goneKeys)
local gone = #goneKeys
for _, key in ipairs(new) do print("  NEW " .. key) end
for i = 1, math.min(gone, 5) do print("  GONE " .. goneKeys[i]) end
if gone > 0 then
	print(("  %d baseline FAIL lines didn't come up this time: fixed, take them off with --update"):format(gone))
end
print(("sweep %s: %d new FAIL lines, %d gone (%d known)"):format(client, #new, gone, #fails - #new))
local finished = summary and summary:find("^done")
os.exit((finished and #new == 0 and gone == 0 and treeSaid and treeWarns == 0) and 0 or 1)
