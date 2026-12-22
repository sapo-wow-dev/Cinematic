-- A friendly player's name is the game's own color for them (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/partyfriendcolor.lua < /dev/null
-- 2026-12-22 (B121, run q9eb1): the game draws a party member's head name 0.667, 0.667, 1 and another
-- friendly player's 0.376, 0.376, 1 (UnitSelectionColor with the extended colors); we painted both
-- 0.4, 0.4, 1, so a party member went from lavender to plain blue once our name drew. ns.PaintGameFriend
-- takes the game's color for a player's name (the Friends blue); a pet, a secret read, retail, or a
-- missing API leave it to the old blue. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", plateNameFriendsV2 = true }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local UNITS = {
	party = { "Player-1-0001", 0.667, 0.667, 1 },
	other = { "Player-1-0002", 0.376, 0.376, 1 },
	pvp = { "Player-1-0003", 0, 1, 0 },
	pet = { "Pet-0-1-2-3-4", 0, 0, 1 },
}
local extended
UnitGUID = function(unit) return UNITS[unit] and UNITS[unit][1] end
UnitSelectionColor = function(unit, ext)
	extended = ext
	local u = UNITS[unit]
	if not u then return 1, 1, 1 end
	return u[2], u[3], u[4]
end
-- luacheck: pop

local text = { SetTextColor = function(self, r, g, b) self.c = { r, g, b } end }
local function Paint(unit)
	text.c = { 0.5, 0.5, 0.5 }
	extended = nil
	local did = ns.PaintGameFriend(text, unit)
	local r, g, b = text.c[1], text.c[2], text.c[3]
	return did, r, g, b
end
local function Near(a, b) return a and math.abs(a - b) < 0.01 end

local did, r, g, b = Paint("party")
Check("a party member: the game's lavender", did and Near(r, 0.667) and Near(g, 0.667) and Near(b, 1), r)
Check("...read with the extended colors", extended == true, extended)
did, r, g, b = Paint("other")
Check("another friendly player: the game's 0.376 blue", did and Near(r, 0.376) and Near(g, 0.376) and Near(b, 1), r)
did, r, g, b = Paint("pvp")
Check("a PvP flagged player: the game's green", did and Near(r, 0) and Near(g, 1) and Near(b, 0), g)
did = Paint("pet")
Check("a pet: left to the old blue (not painted here)", did == false, tostring(did))

-- A secret color read is not painted.
-- luacheck: push ignore 121 122
local real = UnitSelectionColor
issecretvalue = function(v) return v == "secret" end
UnitSelectionColor = function() return "secret", "secret", "secret" end
did = Paint("party")
Check("a secret color: left to the old blue", did == false, tostring(did))
UnitSelectionColor = real
issecretvalue = nil
-- luacheck: pop

-- Retail keeps the old blue.
local wasForever = ns.isForever
ns.isRetail, ns.isForever = true, false
did = Paint("party")
Check("retail: not painted here", did == false, tostring(did))
ns.isRetail, ns.isForever = false, wasForever

-- PaintName's own row: Friends "blue" now paints through it, "white" and "custom" don't.
ns.db.plateNameFriends = "white"
did = Paint("party")
Check("the helper itself ignores the row (PaintName gates it on blue)", did == true, tostring(did))
ns.db.plateNameFriends = nil

print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end
