-- The jump watch (Dev/JumpWatch.lua) is on by itself in the dev copy
-- (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/jumpwatchon.lua
-- A fresh dev copy logs in watching; "off" keeps it off. Says PASS or FAIL per check.
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local db = _G.CinematicDB
local log = db and db.jumpWatchLog or {}
Check(log[#log] and log[#log]:find("login: watching", 1, true) ~= nil, "a fresh login watches jumps (" .. tostring(log[#log]) .. ")")
Check(ns.TestKit.Has("jumpwatch") ~= nil, "a kit test")
ns.TestKitRun("jumpwatch off")
Check(db.jumpWatchOn == false, "off is kept")
Check((db.jumpWatchLog[#db.jumpWatchLog] or ""):find("watch off", 1, true) ~= nil, "its log says off")

local ns2 = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	_G.CinematicDB = { jumpWatchOn = false }
end)
local log2 = _G.CinematicDB.jumpWatchLog or {}
Check(not (log2[#log2] or ""):find("login: watching", 1, true), "a login with it off doesn't watch")
Check(ns2 ~= nil, "loads")

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
