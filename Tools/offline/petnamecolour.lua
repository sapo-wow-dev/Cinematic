-- A friendly player's pet takes its owner's name colour on plates (offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/petnamecolour.lua < /dev/null
-- 2026-12-07, /cine debug petname run q0509: a hunter's pet's name ("GreenTony")
-- was drawn in the game's UnitSelectionColor, pure blue (0, 0, 1), no outline,
-- over a dark street. Since then PlateParts.lua's TintUnit gives a friendly
-- unit a player controls the row's Friends colour, as a friendly player's;
-- an enemy's pet and NPCs keep the game's (true), and Friends "class" keeps
-- the game's for a pet (a pet's class isn't its owner's). Read through
-- ns.DescribePlateName's "tint unit=". Says PASS or FAIL per check.
-- (Optional first argument: another .toc, for older code.)
-- luacheck: push ignore 111 112 113 121 122
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", plateNameFriendsV2 = true }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The units: guid, player controlled, attackable.
local UNITS = {
	friendpet = { "Pet-0-1-2-3-4", true, false },
	enemypet = { "Pet-0-1-2-3-5", true, true },
	npc = { "Creature-0-1-2-3-6", false, false },
	friend = { "Player-1-0001", true, false },
}
UnitGUID = function(unit) return UNITS[unit] and UNITS[unit][1] end
UnitPlayerControlled = function(unit) return UNITS[unit] and UNITS[unit][2] end
UnitCanAttack = function(_, unit) return UNITS[unit] and UNITS[unit][3] end
-- luacheck: pop

local plate = CreateFrame("Frame", nil, UIParent)
local unitFrame = CreateFrame("Frame", nil, plate)
unitFrame.name = unitFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
unitFrame.name:SetText("GreenTony")

local function Tint(unit)
	unitFrame.unit = unit
	local line = ns.DescribePlateName(unitFrame) or ""
	return line:match("tint unit=(%S+)"), line
end

local tint, line = Tint("friendpet")
Check("a friendly player's pet: the Friends colour (blue to start)", tint == "blue", line)
Check("...and blue is the friendly blue, not the pure blue",
	ns.PLATE_FRIEND_COLOURS.blue[1] > 0.3 and ns.PLATE_FRIEND_COLOURS.blue[2] > 0.3, ns.PLATE_FRIEND_COLOURS.blue[1])
tint, line = Tint("friend")
Check("a friendly player: the same", tint == "blue", line)
tint, line = Tint("enemypet")
Check("an enemy's pet: the game's colour, as before", tint == "true", line)
tint, line = Tint("npc")
Check("an NPC: the game's colour, as before", tint == "true", line)

ns.db.plateNameFriends = "white"
tint, line = Tint("friendpet")
Check("Friends white: the pet white too", tint == "white", line)
ns.db.plateNameFriends = "class"
tint, line = Tint("friendpet")
Check("Friends class: the pet keeps the game's colour", tint == "true", line)
ns.db.plateNameFriends = nil

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
