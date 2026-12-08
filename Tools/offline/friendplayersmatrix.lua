-- Friendly player plates held on out of CineMode (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-group-plates-names.md):
--   python -I Tools/offline/run.py Tools/offline/friendplayersmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/friendplayersmatrix.lua forever --base <ref>
-- The Group members or Friends row's Names column ticked (Always) or not, its
-- Nameplates column ticked or not, you in a group or not. Every other
-- friendly player row off. Seen: friendly player plates held here
-- (FriendPlayersHere, CineMode on or off), and in CineMode (FriendWants' players).
-- Place: the open world, or a dungeon (Dungeons & raids tab on, the Friends
-- row's hidden dungeons column ticked as its default is) with Friendly plates
-- in dungeons and raids' Friendly players Hidden or shown. 2026-12-08: out of
-- CineMode in a dungeon that hidden column held them on, Hidden or not.
local client = arg and arg[1] or "forever"
local grouped = false
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	IsInGroup = function() return grouped end
	InCombatLockdown = function() return false end
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
local db = ns.db
db.handlePlates = true
local rows = {}
for _, list in pairs(ns.plates.FRIEND_ROWS) do
	for _, row in ipairs(list) do rows[row] = true end
end
local function AllOff()
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^plate") or key:find("^name")) then
			for row in pairs(rows) do
				if key:sub(-#row) == row and #key > #row and db[key] == true then db[key] = false end
			end
		end
	end
end
-- (The place: Effects.lua's local placeSuffix, FriendPlayersHere's upvalue.)
local placeIndex
for i = 1, 60 do
	local name = debug.getupvalue(ns.plates.FriendPlayersHere, i)
	if name == nil then break end
	if name == "placeSuffix" then placeIndex = i break end
end
assert(placeIndex, "FriendPlayersHere has no placeSuffix upvalue")
Matrix.Run({
	name = "friend-players",
	fixed = { client = client },
	dims = {
		{ "place", { "open", "instances" } },
		{ "cine", { "off", "on" } },
		{ "dungeonfriends", { "hide", "shown" } },
		{ "row", { "group", "friends" } },
		{ "names", { "ticked", "off" } },
		{ "plates", { "ticked", "off" } },
		{ "grouped", { "yes", "no" } },
	},
	cell = function(c)
		AllOff()
		local row = c.row == "friends" and "Friends" or "GroupMembers"
		db["nameAlways" .. row] = c.names == "ticked"
		db["plateAlways" .. row] = c.plates == "ticked"
		db.plateInstanceFriends = c.dungeonfriends == "hide" and "hide" or "target"
		db["tabOn:Nameplates:Instances"] = nil
		local instances = c.place == "instances"
		if instances then db.plateInInstancesFriends = true end
		grouped = c.grouped == "yes"
		if ns.BumpSettings then ns.BumpSettings() end
		debug.setupvalue(ns.plates.FriendPlayersHere, placeIndex, instances and "Instances" or nil)
		ns.plates.friendWants.at = -math.huge
		local here = ns.plates.FriendPlayersHere(c.cine == "on") and "on" or "off"
		debug.setupvalue(ns.plates.FriendPlayersHere, placeIndex, nil)
		if instances then return "here=" .. here end
		ns.plates.friendWants.at = -math.huge
		local _, _, cine = ns.plates.FriendWants("Always")
		return ("here=%s cine=%s"):format(here, cine and "on" or "off")
	end,
	pins = {
		-- (The open world: as before, CineMode on or off, Hidden or not.)
		{ "place=open", "here=off cine=off" },
		-- (In a group with the row's names: CineMode holds the plates for them.)
		{ "place=open names=ticked grouped=yes", "here=off cine=on" },
		-- (Its Nameplates column, grouped: on out of CineMode too.)
		{ "place=open plates=ticked grouped=yes", "here=on cine=on" },
		-- (The Friends row: grouped or not. Its names: CineMode only.)
		{ "place=open row=friends names=ticked", "here=off cine=on" },
		{ "place=open row=friends plates=ticked", "here=on cine=on" },
		-- (Dungeons and raids: out of CineMode never, your game setting decides;
		-- in CineMode as Friendly plates in dungeons and raids says.)
		{ "place=instances", "here=off" },
		{ "place=instances cine=on dungeonfriends=shown", "here=on" },
	},
})
