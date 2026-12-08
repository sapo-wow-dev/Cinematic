-- One setting changed vs a profile switch (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/onesettingsnap.lua <forever|retail>
-- The user 2026-12-08: a Vision's switch in the welcome window faded the
-- minimap out and back. ns.SettingsChanged snapped every managed frame to
-- hidden on the next CineMode tick (Core.lua's switchedProfile snap), the ones
-- that stay shown too. Now ns.SettingsChanged(true) (one setting: the welcome
-- window's switches, a Show me tile) snaps none; a plain one (a profile
-- switch) still does. Core.lua's tick run with pretend time; a snap marks
-- each entry's snapRound. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever")
local now = 1000
GetTime = function() return now end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

ns.db.enabled, ns.db.fadeUI, ns.db.handleFrames = true, true, true
ns.ProfileChosen = function() return true end
ns.MarkChatHolders = function() end -- (the stand-in's chat parents never end: partyflicker.lua)
-- Two stand-in frames on the party row: CineMode hides them.
for _, name in ipairs({ "SnapTestFrameA", "SnapTestFrameB" }) do CreateFrame("Frame", name, UIParent) end
ns.FadeWithRow("party", "party", { "SnapTestFrameA", "SnapTestFrameB" }, true, true)
local ok, err = pcall(ns.BuildManagedList)
if not ok then print("note: the frame scan errored on the stand-in: " .. tostring(err)) end
Check(ns.managed ~= nil and #ns.managed > 0, "frames managed (" .. tostring(ns.managed and #ns.managed) .. ")")

-- Core.lua's own OnUpdate scripts only (its tick), not every addon frame's.
local ticks = {}
for _, frame in pairs(wow.frames) do
	local fn = type(frame) == "table" and frame._scripts and frame._scripts.OnUpdate
	if fn and debug.getinfo(fn, "S").source:find("Core%.lua$") then ticks[#ticks + 1] = { frame = frame, fn = fn } end
end
Check(#ticks > 0, "Core.lua's tick found (" .. #ticks .. ")")
local errors = 0
local function Run(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		for _, t in ipairs(ticks) do
			local fine, why = pcall(t.fn, t.frame, 0.05)
			if not fine then
				errors = errors + 1
				if errors <= 3 then print("note: tick error: " .. tostring(why)) end
			end
		end
	end
end
-- Past the login's own snap window (5 s) into CineMode.
Run(8)
Check(ns.lastCinematic == true, "CineMode on (" .. tostring(ns.cineOffWhy) .. ")")

local function Rounds()
	local marks = {}
	for i, entry in ipairs(ns.managed) do marks[i] = entry.snapRound end
	return marks
end
local function Snapped(before)
	local n = 0
	for i, entry in ipairs(ns.managed) do
		if entry.snapRound ~= before[i] then n = n + 1 end
	end
	return n
end

local before = Rounds()
pcall(ns.SettingsChanged, true) -- (RestartTimers is its 3rd line; the stand-in's Edit Mode errors later)
Run(1)
local one = Snapped(before)
Check(one == 0, ("one setting (SettingsChanged(true)): no frame snapped (%d)"):format(one))

before = Rounds()
pcall(ns.ShowMeSwitched)
Run(1)
local tile = Snapped(before)
Check(tile == 0, ("a Show me tile (ShowMeSwitched): no frame snapped (%d)"):format(tile))

before = Rounds()
pcall(ns.SettingsChanged)
Run(1)
local whole = Snapped(before)
Check(whole > 0, ("a profile's full refresh (SettingsChanged()): every frame snapped (%d of %d)"):format(
	whole, #ns.managed))
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
