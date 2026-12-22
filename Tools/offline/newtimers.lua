-- The profiler's timers on 2026-11-23's untimed code (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/newtimers.lua <forever|retail>
-- A normal recording had 0.39-0.56 ms a frame no timer named ("not wrapped",
-- Tools/perf/ledger.md 2026-11-23): code new that day ran in loops, tickers
-- and hooks of its own. Each now has a timer. Checked: the ones made at load
-- are made (ns.Profiled with their labels), the ones made later are in their
-- files, and each label is used once. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local made = {}
local ns = setmetatable({}, { __newindex = function(t, k, v)
	if k == "Profiled" then
		rawset(t, k, function(name, fn) made[name] = (made[name] or 0) + 1 return v(name, fn) end)
	else
		rawset(t, k, v)
	end
end })
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic") -- (Style and Atmosphere load as parts: ns.Module)
wow.Fire("PLAYER_LOGIN")
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
for _, name in ipairs({ "Unit frame dress", "Cooldown Missing pass", "Drain ring watcher", "Plate mouseover watch",
	"Mana Vision events", "Feature loop gates" }) do
	Check(made[name] == 1, ("timer at load: %s (%s)"):format(name, tostring(made[name])))
end
local function Read(path)
	local file = io.open(path)
	local text = file and file:read("*a") or ""
	if file then file:close() end
	return text
end
for path, name in pairs({ ["Style/UnitStyle.lua"] = "Unit power keep", ["UI/CooldownMissing.lua"] = "Cooldown Missing show",
	["FadeDetached.lua"] = "Detached parts walk" }) do
	Check(Read(path):find('ns.Profiled("' .. name .. '"', 1, true) ~= nil, ("timer made later: %s, in %s"):format(name, path))
end
Check(ns.SyncFeatureLoops ~= nil, "ns.SyncFeatureLoops still there, wrapped")

-- 2026-11-28 profiler audit (C1, D): timers moved to where the time is, and
-- one label per handler.
Check(made["Unit frame game set"] == 1, ("timer at load: Unit frame game set (%s)"):format(tostring(made["Unit frame game set"])))
local unitStyle = Read("Style/UnitStyle.lua")
Check(unitStyle:find('DressFrame = ns.Profiled("Unit frame dress", DressFrame)', 1, true) ~= nil
	and not unitStyle:find('Dress = ns.Profiled("Unit frame dress", Dress)', 1, true),
	"Unit frame dress times DressFrame: the bar hooks' Dress and ns.RefreshUnitStyle's passes both")
for path, name in pairs({ ["Style/UnitStyle.lua"] = { "Unit health color", "Unit portrait dress" },
	["Style/CombatTextStyle.lua"] = { "Combat text: totem casts", "Combat text: your hits", "Combat text: target hits" } }) do
	for _, label in ipairs(name) do
		Check(Read(path):find('ns.Profiled("' .. label .. '"', 1, true) ~= nil, ("timer: %s, in %s"):format(label, path))
	end
end
local plainCombatText = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") and Read((line:gsub("\\", "/"))):find('ns.Profiled("Combat text"', 1, true) then
		plainCombatText[#plainCombatText + 1] = line
	end
end
Check(#plainCombatText == 0, "no handler left under the shared \"Combat text\" label: " .. table.concat(plainCombatText, ", "))
local ring = Read("UI/CooldownRing.lua")
-- (Four looks since 2026-12-03, the rest sleep: the old way's 1 s watch, the
-- next-frame look the bar hooks and UNIT_AURA ask for, the size retry, and
-- the events' own; each through the timed watcher.Update. Before: 2.)
Check(ring:find('watcher.Update = ns.Profiled("Drain ring watcher", Update)', 1, true) ~= nil
	and select(2, ring:gsub("watcher%.Update%(%)", "")) == 4,
	"Drain ring watcher times each look, from the watch and from the events")
Check(Read("FadeDetached.lua"):find("local drain = walker.timedDrain or Drain", 1, true) ~= nil,
	"Detached parts walk times the first walk too, run inline from ns.SyncDetached")
local diagnostics = Read("Diagnostics.lua")
Check(select(2, diagnostics:gsub("[^%w%.]SyncFeatureLoop%(", "")) == 1 and type(ns.featureGate) == "table",
	"every feature loop gate goes through ns.featureGate.Sync (the sweep and the wakes), timed")

-- 2026-11-28 profiler audit (C2-C9): timers on hot code that had none. Each
-- label made once, at load where its file makes it then, or in its file.
local HOT = {
	["Camera/CameraScripts.lua"] = { "Camera script watcher" },
	["Camera/ShoulderCam.lua"] = { "Shoulder Cam driver", "Shoulder Cam follower" }, -- (driver: the poller's and follower's loops as one, 2026-12-02)
	["UI/CooldownStacks.lua"] = { "Cooldown stacks", "Cooldown stacks events" },
	["Frames.lua"] = { "Cooldown keybinds", "Cooldown numbers", "Unit frame parts events", "Unit frame parts loop" },
	["Style/RaidStyle.lua"] = { "Raid frame dress", "Raid health color", "Raid frame name" },
	["Plates/PlateParts.lua"] = { "Plate parts easer", "Plate marks When check", "Plate parts mouseover watch",
		"Plate parts events" },
	["Core.lua"] = { "Camera speed watch" },
	["Camera/Director.lua"] = { "Camera director guard" },
	["Style/PersonalMana.lua"] = { "Personal mana events" },
	["Style/PersonalManaCost.lua"] = { "Personal mana cost events" },
	["Visions/CardMoments.lua"] = { "Card moments events" },
	["Visions/HealVisionFrames.lua"] = { "Heal Vision loop", "Heal Vision plates tick" },
	["FadeDetached.lua"] = { "Detached part SetAlpha hook", "Detached part SetAlphaFromBoolean hook",
		"SetIgnoreParentAlpha hook" },
}
-- 2026-12-03 /perf: hooks the game sets off outside our tick, untimed (0.39 ms
-- a frame no timer named; the game's frames over 5 ms 109, ours 12).
local HOOKS_1203 = {
	["Frames.lua"] = { "Cooldown icon placed by the game (hook)", "Cooldown buff icon shown (hook)",
		"Cooldown bar laid out (hook)", "Cooldown flash: bar laid out (hook)", "Cooldown flash: icon refreshed (hook)",
		"Cooldown no-buff: tooltip set (hook)", "Cooldown no-buff: icon art or swipe set (hook)",
		"Unit frame part kept hidden (hook)", "Unit frame part given alpha (hook)", "Unit frame auras drawn (hook)",
		"Unit frame parts hidden again (hook)", "Unit cast bar event hook" },
	["Style/UnitStyle.lua"] = { "Unit art kept clear (hook)", "Unit text lifted (hook)", "Unit name strip tint (hook)",
		"Unit art kept pale (hook)", "Unit power color hook" },
	["Plates/PlateLayout.lua"] = { "Plate auras refreshed (hook)" },
	["Style/CombatTextStyle.lua"] = { "Combat text: hit after its frame (timer)" },
}
for path, labels in pairs(HOOKS_1203) do HOT[path] = HOT[path] or {} for _, l in ipairs(labels) do table.insert(HOT[path], l) end end
-- ("Combat text: lines decided (timer)": made once at either of its two
-- places, so written twice.)
Check(select(2, Read("Style/CombatTextStyle.lua"):gsub('ns%.Profiled%("Combat text: lines decided %(timer%)"', "")) == 2,
	"timer: Combat text: lines decided (timer), at its two places, one wrapper (shield.ResolveTimed)")
-- (ns.Guard without a table and closure where xpcall passes arguments on,
-- the game's; offline (plain Lua 5.1) the old way, and both run fn(...).)
do
	local got
	ns.Guard(function(a, b, c) got = tostring(a) .. tostring(b) .. tostring(c) end, 1, nil, 3)
	Check(got == "1nil3", "ns.Guard runs fn with its arguments, a nil among them (" .. tostring(got) .. ")")
	Check(Read("Diagnostics.lua"):find("xpcall(fn, LoopHandler, ...)", 1, true) ~= nil,
		"ns.Guard passes arguments through xpcall where the game's takes them")
end
-- (The profiler counts frames the game's figure says are mostly untimed.)
Check(Read("Profiler.lua"):find('counts["not timed: frames with over 1 ms"]', 1, true) ~= nil
	and Read("Profiler.lua"):find("not timed in one frame", 1, true) ~= nil,
	"profiler: frames with untimed time counted, the worst said")
local allLabels = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		for label in Read((line:gsub("\\", "/"))):gmatch('ns%.Profiled%("([^"]+)"') do
			allLabels[label] = (allLabels[label] or 0) + 1
		end
	end
end
for path, labels in pairs(HOT) do
	local text = Read(path)
	for _, label in ipairs(labels) do
		local found = select(2, text:gsub('ns%.Profiled%("' .. label:gsub("%p", "%%%0") .. '"', ""))
		Check(found == 1 and allLabels[label] == 1 and (made[label] or 0) <= 1,
			("timer: %s, once, in %s (made at load: %s)"):format(label, path, tostring(made[label] or 0)))
	end
end
-- The hook on every widget's SetIgnoreParentAlpha, hooked before Profiler.lua
-- loads: a wrapper only while recording.
Check(Read("FadeDetached.lua"):find("if ns.profiling then\n\t\ttimedHooks.ignore", 1, true) ~= nil
	or Read("FadeDetached.lua"):find("if ns.profiling then\r\n\t\ttimedHooks.ignore", 1, true) ~= nil,
	"SetIgnoreParentAlpha hook: timed only while recording")
-- The frames pass: why it ran and which groups held it, counted while
-- recording (/perf 2026-11-30: why ~6 passes a second in fights).
Check(Read("Core.lua"):find('if ns.profiling then ns.ProfileCount("frames pass ran: " .. why) end', 1, true) ~= nil,
	"frames pass: why it ran, counted while recording")
Check(Read("Frames.lua"):find('ns.ProfileCount("frames pass held by: " .. who)', 1, true) ~= nil
	and Read("Frames.lua"):find('ns.ProfileCount("frames pass held, stuck: " .. who)', 1, true) ~= nil,
	"frames pass: the frames holding it, and the stuck ones, counted while recording")
Check(Read("Frames.lua"):find('ns.ProfileCount("frames pass up: " .. tostring(entry.group)', 1, true) ~= nil
	and Read("Frames.lua"):find('ns.ProfileCount("frames pass down: " .. tostring(entry.group))', 1, true) ~= nil,
	"frames pass: what brought a frame up, or that it went down, counted while recording")
-- "applying" in its parts (/perf 2026-12-03: the fight's end pass, 4-5 ms of
-- it unnamed), each reset at the pass's start and summed over the frames.
-- (The bench run's fightend driver showed all five with times, 2026-12-03.)
do
	local frames = Read("Frames.lua")
	local parts = { aKept = "kept faded (put back, clicks)", aFade = "fading", aCurve = "secret curve",
		aChat = "chat background", aRows = "resource rows" }
	local reset = frames:find("t.kb3, t.aKept, t.aFade, t.aCurve, t.aChat, t.aRows = collectgarbage(\"count\"), 0, 0, 0, 0, 0",
		1, true) ~= nil
	local missing = {}
	for field, label in pairs(parts) do
		if not frames:find('ns.ProfileAdd("frames pass: applying: ' .. label .. '", t.' .. field .. ")", 1, true)
			or not frames:find("= t." .. field .. " + ", 1, true) then
			missing[#missing + 1] = label
		end
	end
	Check(reset and #missing == 0, "frames pass: applying's five parts reset, summed and reported" ..
		(#missing > 0 and (" (missing: " .. table.concat(missing, ", ") .. ")") or ""))
end
-- Not recording: a wrapper passes the call and its values through, nothing recorded.
local calls = 0
local wrapped = ns.Profiled("(not recording check)", function(a, b) calls = calls + 1 return b, a end)
local x, y = wrapped(1, 2)
local recorded = false
if ns.StartProfile and ns.StartProfile(9999, true, false) then
	ns.StopProfile()
	for _, s in ipairs(ns.lastProfile and ns.lastProfile.sections or {}) do
		if s.name == "(not recording check)" then recorded = true end
	end
end
Check(calls == 1 and x == 2 and y == 1 and not ns.profiling and not recorded,
	"not recording: a timed call runs once, its values through, nothing recorded")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
