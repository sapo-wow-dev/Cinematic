-- The note over Nameplates > Target's Nameplates row: which of your game
-- options hold your target's plate back (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/targetnote.lua [forever|retail] < /dev/null
-- Every mix of the game's options and the three Respect boxes: what the note
-- names is what follow.HoldsTarget holds, no more and no less, and nothing
-- held says nothing. Says PASS or FAIL.
local client = arg and arg[1] or "forever"
local cvars = setmetatable({}, { __index = function() return "1" end })
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name) return cvars[name] end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = GetCVar
	-- luacheck: pop
end)
ns.SettingIds() -- (builds every page)
ns.db.savedCVars, ns.db.cvarsBefore = {}, {}
local follow, note = ns.follow, ns.follow.targetNote
local cells, fails = 0, 0
local function Check(name, ok, detail)
	cells = cells + 1
	if not ok then
		fails = fails + 1
		print("FAIL " .. name .. ": " .. tostring(detail))
	end
end
Check("the note is built", note ~= nil)
local SIDES = {
	{ box = "followEnemyPlates", cvars = { "nameplateShowEnemies" }, name = "Enemy nameplates", kind = "EnemyNPCs" },
	{ box = "followFriendlyPlates", cvars = { "nameplateShowFriends", "nameplateShowFriendlyPlayers" },
		name = "Friendly players", kind = "Friends" },
	{ box = "followFriendlyNPCs", cvars = { "nameplateShowFriendlyNPCs" }, name = "Friendly NPCs", kind = "FriendlyNPCs" },
}
local function Bit(n, i) return math.floor(n / 2 ^ i) % 2 == 1 end
for n = 0, note and 127 or -1 do
	local always = Bit(n, 6)
	cvars.nameplateShowAll = always and "1" or "0"
	local want, fights = {}, false
	for i, side in ipairs(SIDES) do
		local box, on = Bit(n, i - 1), Bit(n, i + 2)
		ns.db[side.box] = box
		for _, cvar in ipairs(side.cvars) do cvars[cvar] = on and "1" or "0" end
		want[side.name] = box and not on
		fights = fights or (box and on and not always)
	end
	want["Always show nameplates"] = fights
	follow.Changed()
	note:Refresh()
	local text, any = note:GetText() or "", false
	for name, held in pairs(want) do
		any = any or held
		Check(("mix %d, %s"):format(n, name), (text:find(name .. ":", 1, true) ~= nil) == held, text)
	end
	Check(("mix %d, empty or not"):format(n), (text ~= "") == any, text)
	for i, side in ipairs(SIDES) do
		Check(("mix %d, %s as HoldsTarget"):format(n, side.name),
			(follow.HoldsTarget(side.kind, true) and true or false) == (Bit(n, i - 1) and not Bit(n, i + 2)))
	end
end
print(("targetnote %s: %d cells, %d FAIL"):format(client, cells, fails))
os.exit(fails == 0 and 0 or 1)
