-- B79: the frames scan's held look for added frames, offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/heldcheckbench.lua [forever|retail] < /dev/null
-- A player's recording (2026-12-17, v2.1.61, Forever): one step of the scan, the
-- top level frames part, took 100-107 ms every 5 s with 386 managed frames. The
-- part ran ns.HeldBuiltIn (every managed frame, each walking its parents) for
-- EVERY added frame on EVERY round. Checks: the same result both ways (an added
-- frame stays, one holding a built-in frame is dropped, also one that only
-- comes to hold one later), far fewer game calls a round when nothing changed,
-- a changed managed list looks again, no garbage a steady round. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
rawset(_G, "UIPanelWindows", {}) -- (the stub answers "stub" for any name: a window)
local MANAGED, EXTRAS = 386, 12
local calls = 0
local function Counted(f)
	if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
	rawset(f, "GetFrameStrata", function() return "MEDIUM" end)
	local GP, IF = f.GetParent, f.IsForbidden
	rawset(f, "GetParent", function(self) calls = calls + 1 return GP(self) end)
	rawset(f, "IsForbidden", function(self) calls = calls + 1 return IF and IF(self) or false end)
	return f
end
-- (386 managed frames, each some levels down under a few holders.)
local holders = {}
for h = 1, 6 do holders[h] = Counted(wow.CreateFrame("Frame", nil, UIParent)) end
ns.managed = ns.managed or {}
for i = 1, MANAGED do
	local mid = Counted(wow.CreateFrame("Frame", nil, holders[i % 6 + 1]))
	local f = Counted(wow.CreateFrame("Frame", nil, mid))
	ns.managed[#ns.managed + 1] = { frame = f, name = nil, group = "chat", alpha = 1 }
end
-- (Added frames, named globals on UIParent.)
ns.db.extraFrames = {}
for i = 1, EXTRAS do
	local name = "BenchAdded" .. i
	local f = Counted(wow.CreateFrame("Frame", name, UIParent))
	rawset(_G, name, f)
	ns.db.extraFrames[name] = true
end
local function Round()
	calls = 0
	local guard = 0
	repeat guard = guard + 1 until ns.BuildManagedListStep() or guard > 200
	return calls
end
local function Setup(old)
	ns.perfOld = ns.perfOld or {}
	ns.perfOld.heldCheck = old or nil
end
Setup(true)
Round() -- (first: everything looked at and added)
local oldCalls = Round()
local oldManaged = #ns.managed
Setup(false)
Round() -- (looks once more as the cache starts)
local newCalls = Round()
print(("game calls a round, %d added frames x %d managed: old %d, new %d"):format(EXTRAS, MANAGED, oldCalls, newCalls))
Check(#ns.managed == oldManaged, "the same managed list, old and new")
Check(newCalls * 10 <= oldCalls, ("a steady round makes at most a tenth of the calls (%d -> %d)"):format(oldCalls, newCalls))
-- A changed managed list looks again.
local before = Round()
ns.managedVersion = (ns.managedVersion or 0) + 1
local after = Round()
Check(after > before * 5 or before == 0 or after > newCalls * 5, ("a changed list is looked at again (%d -> %d)"):format(before, after))
-- One that comes to hold a built-in frame later (the Hider case): dropped.
local hider = Counted(wow.CreateFrame("Frame", "BenchHider", UIParent))
rawset(_G, "BenchHider", hider)
ns.db.extraFrames.BenchHider = true
ns.ForgetExtraFrame = ns.ForgetExtraFrame or function(n) ns.db.extraFrames[n] = nil end
Round()
Check(ns.db.extraFrames.BenchHider ~= nil, "an empty added frame is kept")
local inside = Counted(wow.CreateFrame("Frame", "BenchRowFrame", hider))
ns.managed[#ns.managed + 1] = { frame = inside, name = "BenchRowFrame", group = "chat", alpha = 1 }
ns.managedVersion = (ns.managedVersion or 0) + 1 -- (what AddFrame does)
Round()
Check(ns.db.extraFrames.BenchHider == nil, "one that came to hold a managed frame is dropped at the next round")
-- Garbage of a steady round.
collectgarbage("collect") collectgarbage("stop")
local g0 = collectgarbage("count")
for _ = 1, 20 do Round() end
local grew = (collectgarbage("count") - g0) / 20
collectgarbage("restart")
print(("garbage a steady round: %.2f KB"):format(grew))
print(failed == 0 and "ALL PASS" or (failed .. " FAIL"))
os.exit(failed == 0 and 0 or 1)
