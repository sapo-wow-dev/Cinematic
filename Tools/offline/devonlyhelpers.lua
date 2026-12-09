-- Test helpers made only in the dev copy (the checkup 2026-12-09), offline
-- (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/devonlyhelpers.lua [forever|retail] < /dev/null
-- The player copy (Cinematic.toc) makes no ns.DirectorLooksCost
-- (Camera/Director.lua) or ns.DescribeDoneQuests (Visions/QuestMobs.lua) and
-- keeps no ns.endCapRechecks list (Profiles/Layouts.lua: it was never
-- emptied); the dev copy (CinematicDev.toc) has all three, for its tests
-- (Dev/PerfTest.lua, Dev/TooltipNoWaitTest.lua, Dev/WelcomeWinTest.lua).
-- PASS or FAIL lines.
local client = arg and arg[1] or "forever"
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. text)
	if not ok then failed = failed + 1 end
end

for _, toc in ipairs({ "Cinematic.toc", "CinematicDev.toc" }) do
	local ns = dofile("Tools/offline/load.lua")(client, toc)
	local dev = toc == "CinematicDev.toc"
	local which = dev and "dev copy" or "player copy"
	Check((ns.DirectorLooksCost ~= nil) == dev, which .. ": DirectorLooksCost " .. (dev and "made" or "not made"))
	Check((ns.DescribeDoneQuests ~= nil) == dev, which .. ": DescribeDoneQuests " .. (dev and "made" or "not made"))
	-- (A gryphon the recheck shows again: listed in the dev copy only.)
	local shown = false
	local cap = {
		IsShown = function() return shown end,
		UpdateVisibility = function() shown = true end,
	}
	local had = _G.MainActionBar
	_G.MainActionBar = { EndCaps = { LeftEndCap = cap } }
	local before = #ns.endCapRechecks
	ns.RecheckEndCaps()
	_G.MainActionBar = had
	Check(shown, which .. ": the recheck ran (the gryphon shown)")
	Check((#ns.endCapRechecks - before) == (dev and 1 or 0),
		which .. ": endCapRechecks " .. (dev and "gets the change" or "stays empty") .. " (" .. (#ns.endCapRechecks - before) .. ")")
end

print(failed == 0 and "ALL PASS" or (failed .. " FAIL"))
os.exit(failed == 0 and 0 or 1)
