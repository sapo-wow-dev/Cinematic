-- Name Style's Color by default: How they see you, for everyone
-- (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/namecolourdefault.lua < /dev/null
-- Color by with nothing above it setting one is How they see you (true): hostile
-- red, neutral yellow, friendly green, friendly players blue, enemy players by
-- reaction. v2.1.59 started new installs and Reset on The game's, and a dev copy
-- after it on Class, by a setting since gone (plateNameColourDefault). Each save
-- here is loaded on its own: from before it, the "see" its update wrote, v2.1.59's
-- "game", the dev copy's "class", and a new install. Every row but Recent allies
-- (its own light blue) must read How they see you, with no row saved; a Color by
-- set by hand, The game's too, must stay. Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function Load(start, more)
	local db = { profile = "Cinema", liveProfile = "Cinema", plateNameFriendsV2 = true, plateNameColour = "inherit",
		nameTheme = "game", plateNameColourDefault = start, nameColourDefaultV1 = start and true or nil }
	for key, value in pairs(more or {}) do db[key] = value end
	CinematicDB = db -- luacheck: ignore 111
	return dofile("Tools/offline/load.lua")("forever", arg and arg[1])
end

-- Every row's Color by, and what it colors each kind with.
local function CheckRows(ns, label)
	local wrong = {}
	for _, row in ipairs(ns.NAME_ROWS) do
		if row.key ~= "RecentAllies" then
			local value = ns.NameLookValue(row.key, "Colour")
			if value ~= true then wrong[#wrong + 1] = row.key .. "=" .. tostring(value) end
		end
	end
	Check(label .. ": every row reads How they see you", #wrong == 0, #wrong > 0 and table.concat(wrong, ", ") or nil)
	Check(label .. ": friendly players blue, enemy players by reaction",
		ns.NameLookValue("Friends", "Friends") == "blue" and ns.NameLookValue("Enemies", "Enemies") == "react",
		tostring((ns.NameLookValue("Friends", "Friends"))) .. ", " .. tostring((ns.NameLookValue("Enemies", "Enemies"))))
	Check(label .. ": All names still saved as nothing set", ns.db.plateNameColour == "inherit", tostring(ns.db.plateNameColour))
end

for _, case in ipairs({ { nil, "player from before" }, { "see", "player updated to v2.1.59" },
	{ "game", "new in v2.1.59" }, { "class", "new in the dev copy after" } }) do
	local ns = Load(case[1])
	Check(case[2] .. ": not taken for a new install", ns.newInstall ~= true, tostring(ns.newInstall))
	CheckRows(ns, case[2])
end

-- Set by hand: stays.
for _, value in ipairs({ "game", "class", "one", false }) do
	-- (Set after the load, as by hand: an update of 2026-11 clears "one" from a save this old.)
	local ns = Load("game")
	ns.db.plateNameColour = value
	Check("All names set by hand to " .. tostring(value) .. ": stays", ns.NameLookValue("Friends", "Colour") == value,
		tostring((ns.NameLookValue("Friends", "Colour"))))
end
local ns = Load("see", { nameLookFriendsColour = "class" })
Check("a kind's row set by hand: stays", ns.NameLookValue("Friends", "Colour") == "class")
Check("...and no other row with it", ns.NameLookValue("Enemies", "Colour") == true)

-- A new install: nothing saved.
CinematicDB = nil -- luacheck: ignore 111
local fresh = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
Check("a new install is taken as one", fresh.newInstall == true, tostring(fresh.newInstall))
CheckRows(fresh, "new install")
Check("the old setting has no default", fresh.DEFAULTS.plateNameColourDefault == nil,
	tostring(fresh.DEFAULTS.plateNameColourDefault))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
