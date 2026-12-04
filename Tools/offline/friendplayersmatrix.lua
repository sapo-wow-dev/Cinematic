-- Friendly player plates held on out of CineMode (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-03-group-plates-names.md):
--   python -I Tools/offline/run.py Tools/offline/friendplayersmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/friendplayersmatrix.lua forever --base <ref>
-- The Group members or Friends row's Names column ticked (Always) or not, its
-- Nameplates column ticked or not, you in a group or not. Every other
-- friendly player row off. Seen: friendly player plates held on out of
-- CineMode (FriendPlayersHere), and in CineMode (FriendWants' players).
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
Matrix.Run({
	name = "friend-players",
	fixed = { client = client },
	dims = {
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
		grouped = c.grouped == "yes"
		if ns.BumpSettings then ns.BumpSettings() end
		ns.plates.friendWants.at = -math.huge
		local out = ns.plates.FriendPlayersHere(false) and "on" or "off"
		ns.plates.friendWants.at = -math.huge
		local _, _, cine = ns.plates.FriendWants("Always")
		return ("out=%s cine=%s"):format(out, cine and "on" or "off")
	end,
	pins = {
		{ "", "out=off cine=off" },
		-- (In a group with the row's names: CineMode holds the plates for them.)
		{ "names=ticked grouped=yes", "out=off cine=on" },
		-- (Its Nameplates column, grouped: on out of CineMode too.)
		{ "plates=ticked grouped=yes", "out=on cine=on" },
		-- (The Friends row: grouped or not. Its names: CineMode only.)
		{ "row=friends names=ticked", "out=off cine=on" },
		{ "row=friends plates=ticked", "out=on cine=on" },
	},
})
