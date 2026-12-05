-- A fight's start timed in parts while profiling (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/fightstarttimers.lua [forever|retail] < /dev/null
-- /perf 2026-12-04: a pull's frame reached 15.5 ms; "fight start: camera and
-- settings" held 1.5 ms of our own unnamed and two SetCVar writes, ~1 ms each,
-- with no name. Now ns.UpdateCVars at a fight's start times the names apart
-- from the other settings, and each CVar written is counted by its name.
-- Checked: both parts listed under the section the pull ran in, with no more
-- time than it; a written CVar counted by name; and not profiling, no part
-- timed and no count.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
debugprofilestop = function() return os.clock() * 1000 end
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local locked = false
InCombatLockdown = function() return locked end
UnitAffectingCombat = function() return locked end
-- luacheck: pop

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

-- (Every ProfileAdd's name, and the counts.)
local added, counted = {}, {}
local ProfileAdd, ProfileCount = ns.ProfileAdd, ns.ProfileCount
ns.ProfileAdd = function(name, ...) added[name] = (added[name] or 0) + 1 return ProfileAdd(name, ...) end
ns.ProfileCount = function(name, ...) counted[name] = (counted[name] or 0) + 1 return ProfileCount(name, ...) end

-- Not profiling: a fight's start times nothing.
ns.UpdateCVars(true, true)
Check(next(added) == nil and next(counted) == nil, "not profiling: nothing timed or counted")

-- Profiling: the pull, as Core.lua's PLAYER_REGEN_DISABLED runs it, inside a section.
Check(ns.StartProfile and ns.StartProfile(30, true, false), "a recording started")
ns.Profiled("Core events", function() ns.UpdateCVarsForFight() end)()
Check(added["fight start: names"] == 1, "the names timed at a fight's start", added["fight start: names"])
-- (Each names set's write timed apart from the rows' choices, qe8a8 2026-12-04.)
Check((added["fight start: names written"] or 0) >= 1, "each names set's write timed apart",
	added["fight start: names written"])
Check(added["fight start: other settings"] == 1, "the other settings timed at a fight's start",
	added["fight start: other settings"])
-- (Not at an ordinary pass: only a fight's start.)
added = {}
ns.Profiled("Core events", function() ns.UpdateCVars(true, false) end)()
Check(not added["fight start: names"] and not added["fight start: other settings"]
	and not added["fight start: names written"],
	"an ordinary settings pass: no fight start parts")

-- A CVar written: counted by its name.
-- luacheck: push ignore 121 122
local set = ns.CVarSet("fight start timers test", "offline", { values = { cinematicTestCVar = "1" } })
local GetCVarWas = GetCVar
GetCVar = function(name) if name == "cinematicTestCVar" then return "0" end return GetCVarWas(name) end
ns.ApplyCVarSet(set, true)
Check(counted["CVar written: cinematicTestCVar"] == 1, "a CVar written: counted by its name",
	counted["CVar written: cinematicTestCVar"])
ns.ApplyCVarSet(set, false)
GetCVar = GetCVarWas
-- luacheck: pop
ns.StopProfile()

local sections = ns.lastProfile and ns.lastProfile.sections or {}
local core, parts = nil, {}
for _, row in ipairs(sections) do
	if row.name == "Core events" then core = row end
end
for _, child in ipairs(core and core.children or {}) do parts[child.name] = child end
Check(parts["fight start: names"] ~= nil and parts["fight start: other settings"] ~= nil,
	"both listed under the section the pull ran in")
local sum = (parts["fight start: names"] and parts["fight start: names"].ms or 0)
	+ (parts["fight start: other settings"] and parts["fight start: other settings"].ms or 0)
-- (os.clock here ticks in whole ms: each timed part can round up a tick.)
Check(core and sum <= core.ms * 1.05 + 2, ("the parts no more than the section (%.4f of %.4f ms a frame)"):format(sum,
	core and core.ms or 0))

-- Recording over: nothing timed again.
added, counted = {}, {}
ns.UpdateCVars(true, true)
Check(next(added) == nil, "recording over: nothing timed")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
