-- The zones added to the Tint zone moods 2026-12-18 (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/newzonemoods.lua <forever|retail> < /dev/null
-- Riverglades, Shen'dralas and Zephras Isle (area IDs from in-game run qbe92)
-- each get a built-in mood by name, and a name no table has still gets none.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local AREAS = { [16591] = "Riverglades", [16651] = "Shen'dralas", [16593] = "Zephras Isle" }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local C = rawget(_G, "C_Map")
	if type(C) ~= "table" then C = {} rawset(_G, "C_Map", C) end
	C.GetAreaInfo = function(id) return AREAS[id] end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

local moods = {}
for _, z in ipairs(ns.GetMoodZones()) do moods[z.name] = z.mood end
Check("Riverglades has a mood", moods["Riverglades"] == "swamp", moods["Riverglades"])
Check("Shen'dralas has a mood", moods["Shen'dralas"] == "moonlit", moods["Shen'dralas"])
Check("Zephras Isle has a mood", moods["Zephras Isle"] == "summer", moods["Zephras Isle"])
Check("a zone not in the table has none", moods["Nowhere"] == nil)

os.exit(fails == 0 and 0 or 1)
