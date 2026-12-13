-- A shared profile's lists of the wrong shape (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/shareshape.lua < /dev/null
-- Audit 2026-11-22: a shared string's list settings were taken as any table.
-- A Mouseover group that isn't a table errored where its preset is read.
-- Checks: the shapes taken and refused (ns.KnownProfileSetting). The old
-- Follow HUD pick's record isn't a profile's any more (2026-12-13): never
-- taken (followhud.lua has what becomes of a saved one). PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local Known = ns.KnownProfileSetting

-- 1: the old Follow HUD pick's record.
Check("1 a good one refused", not Known("followHud", { picks = {}, undo = {
	{ key = "mouseover", old = false, new = true } } }))
Check("1 an account setting's refused (enabled)", not Known("followHud", { undo = { { key = "enabled", old = false } } }))

-- 2: Mouseover groups.
Check("2 groups as tables taken", Known("hoverGroups", { { preset = "x", members = { "player" } } }))
Check("2 a group that's a number refused", not Known("hoverGroups", { 5 }))
Check("2 members that aren't a list refused", not Known("hoverGroups", { { members = "player" } }))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
