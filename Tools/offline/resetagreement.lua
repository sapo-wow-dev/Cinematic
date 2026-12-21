-- The Shoulder Cam's agreement (db.shoulderCamNoticed) through the two
-- resets, offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/resetagreement.lua [forever|retail] < /dev/null
-- Reset Settings keeps the yes (an agreement, not a setting); Reset
-- Everything forgets it, so the question comes again. Never given, neither
-- reset makes one up.
-- luacheck: ignore 111 112 113
local client = arg and arg[1] or "forever"
local failed = 0

for _, case in ipairs({
	{ reset = "Reset Settings", settingsOnly = true, agreed = true, want = true },
	{ reset = "Reset Settings", settingsOnly = true },
	{ reset = "Reset Everything", agreed = true },
}) do
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		_G.CinematicDB, _G.CinematicCharDB = nil, nil
	end)
	ns.ResetLayouts = function() return true end
	ns.Reload = function() end
	ns.db.shoulderCamNoticed = case.agreed
	ns.ResetAddon(case.settingsOnly)
	local got = CinematicDB and CinematicDB.shoulderCamNoticed
	local ok = got == case.want
	if not ok then failed = failed + 1 end
	print(("%s %s, agreed %s: kept %s"):format(ok and "PASS" or "FAIL", case.reset,
		tostring(case.agreed or false), tostring(got or false)))
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
