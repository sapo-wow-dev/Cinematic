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
	line = line:gsub("\r", "")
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
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") and Read((line:gsub("\\", "/"))):find('ns.Profiled("Combat text"', 1, true) then
		plainCombatText[#plainCombatText + 1] = line
	end
end
Check(#plainCombatText == 0, "no handler left under the shared \"Combat text\" label: " .. table.concat(plainCombatText, ", "))
local ring = Read("UI/CooldownRing.lua")
Check(ring:find('watcher.Update = ns.Profiled("Drain ring watcher", Update)', 1, true) ~= nil
	and select(2, ring:gsub("watcher%.Update%(%)", "")) == 2,
	"Drain ring watcher times each look, from the watch and from the events")
Check(Read("FadeDetached.lua"):find("local drain = walker.timedDrain or Drain", 1, true) ~= nil,
	"Detached parts walk times the first walk too, run inline from ns.SyncDetached")
local diagnostics = Read("Diagnostics.lua")
Check(select(2, diagnostics:gsub("[^%w%.]SyncFeatureLoop%(", "")) == 1 and type(ns.featureGate) == "table",
	"every feature loop gate goes through ns.featureGate.Sync (the sweep and the wakes), timed")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
