-- The table of which game option each Nameplates and Names row follows has no gaps (Plates/FollowGame.lua):
--   python -I Tools/offline/run.py Tools/offline/followgametable.lua [forever|retail] < /dev/null
-- Every row of both pages has its line, and every line its row; every
-- Nameplates row goes by its own tab's box alone; every
-- game option for showing nameplates or names is in a line or in LOOKS. A new
-- row, or a new option in the game's own list (Tools/engine/api, exported per
-- client and not in the repo), fails here till the table says what it does.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local follow, fails = ns.follow, 0
local function Check(text, missing)
	local ok = #missing == 0
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text .. (ok and "" or ": " .. table.concat(missing, ", ")))
end
local function Compare(what, rows, lines)
	local noLine, noRow = {}, {}
	for row in pairs(rows) do if not lines[row] then noLine[#noLine + 1] = row end end
	for row in pairs(lines) do if not rows[row] then noRow[#noRow + 1] = row end end
	Check(what .. ": every row has a line in the table", noLine)
	Check(what .. ": every line is a row", noRow)
end
local plates, names = {}, {}
for _, list in ipairs({ ns.PLATE_KINDS, ns.PLATE_UNIT_ROWS }) do
	for _, row in ipairs(list) do if row ~= "QuestMobs" then plates[row] = true end end -- (Quest Vision's own)
end
for _, group in ipairs(ns.NAME_GROUPS) do
	for _, row in ipairs(group.keys) do names[row] = true end
end
for _, row in ipairs({ "TRP3Players", "RecentAllies" }) do -- (only with the addon, only on one client: as Names' below)
	plates[row] = follow.PLATES[row] and true or nil
end
Compare("Nameplates", plates, follow.PLATES)
names.AllNames = true -- (the All names row, over the tabs)
for _, row in ipairs({ "TRP3Players", "RecentAllies" }) do -- (only with the addon, only on one client)
	names[row] = follow.NAMES[row] and true or nil
end
Compare("Names", names, follow.NAMES)

-- Each row by its own tab's box: ticked alone, with every option off, its rows are held back and no other's.
local ENEMY = { NearbyEnemies = true, Enemies = true, EnemyMinions = true, EnemyNPCs = true, EnemyMinor = true,
	NeutralNPCs = true, NeutralMinor = true }
local real = GetCVar
GetCVar = function(name) if follow.watched[name:lower()] then return "0" end return real(name) end
follow.Changed()
-- (The Friendly NPCs tab's rows have their own box, followFriendlyNPCs.)
local NPC = { FriendlyNPCs = true }
local TARGET_BOX = { EnemyNPCs = "followEnemyPlates", EnemyMinor = "followEnemyPlates", Enemies = "followEnemyPlates",
	Friends = "followFriendlyPlates", FriendlyNPCs = "followFriendlyNPCs" }
for _, box in ipairs({ "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs" }) do
	ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs =
		box == "followEnemyPlates", box == "followFriendlyPlates", box == "followFriendlyNPCs"
	local wrong = {}
	for row in pairs(plates) do
		local mine = NPC[row] and "followFriendlyNPCs" or ENEMY[row] and "followEnemyPlates" or "followFriendlyPlates"
		local want = mine == box
		-- (Service NPCs are friendly or neutral: held back only with both. Your
		-- target by its own side, the mouse's never: as rows, neither.)
		if row == "ServiceNPCs" or row == "YourTarget" or row == "YourMouseover" then want = false end
		if follow.HoldsPlate(row, true) ~= want then wrong[#wrong + 1] = row end
	end
	for kind, own in pairs(TARGET_BOX) do
		if follow.HoldsTarget(kind, true) ~= (own == box) then wrong[#wrong + 1] = "target " .. kind end
	end
	Check(box .. " alone: its tab's rows and targets, no other's", wrong)
end
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs = true, true, true
Check("all: Service NPCs too", follow.HoldsPlate("ServiceNPCs", true) and {} or { "ServiceNPCs" })
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs = true, true, false
Check("Friendly NPCs' box off: Service NPCs not held (its kinds: Friendly NPCs by its box, Neutral NPCs by Enemy's)",
	follow.HoldsPlate("ServiceNPCs", true) and { "ServiceNPCs" } or {})
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs = true, true, true
GetCVar = real

-- The Names page's rows the same way, by its own boxes: Target, the mouse's, All names and Guild names by none.
local NAME_BOX = { Enemies = "followEnemyNames", EnemyMinions = "followEnemyNames", HostileNPCs = "followEnemyNames",
	NeutralNPCs = "followEnemyNames", Critters = "followEnemyNames", FriendlyNPCs = "followFriendlyNPCNames",
	ServiceNPCs = "followFriendlyNPCNames", YourTarget = "none", YourMouseover = "none", AllNames = "none", Guild = "none" }
local realGet = GetCVar
GetCVar = function(name) if name:lower():find("^unitname") then return "0" end return realGet(name) end
follow.Changed()
for _, box in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do
	for _, each in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do ns.db[each] = each == box end
	local wrong = {}
	for row in pairs(names) do
		if follow.HoldsName(row) ~= ((NAME_BOX[row] or "followFriendlyNames") == box) then wrong[#wrong + 1] = row end
	end
	Check(box .. " alone: its tab's rows, no other's", wrong)
end
GetCVar = realGet
-- Every setting a Names row writes goes by its tab's box (Guild names' by none).
local loose = {}
for _, each in ipairs({ "followEnemyNames", "followFriendlyNames", "followFriendlyNPCNames" }) do ns.db[each] = true end
for _, group in ipairs(ns.NAME_GROUPS) do
	for _, cvar in ipairs(group.cvars) do
		if follow.KeepsName(cvar) ~= (group.key ~= "Guild") then loose[#loose + 1] = cvar end
	end
end
Check("every box ticked: no name setting is ours to write, Guild names' aside", loose)

-- Every kind with plate options has name options too (follow.Shows reads both sides).
local oneSided = {}
for row, line in pairs(follow.PLATES) do
	if line.all and not line.name then oneSided[#oneSided + 1] = row end
end
table.sort(oneSided)
Check("every kind has a plate side and a name side", oneSided)

-- The game's own options.
local looks = {}
for cvar in pairs(follow.LOOKS) do looks[cvar:lower()] = true end
local both = {}
for cvar in pairs(follow.LOOKS) do if follow.watched[cvar:lower()] then both[#both + 1] = cvar end end
Check("no option is both followed and left alone", both)
local path = "Tools/engine/api/" .. client .. "-cvars.txt"
-- (In a worktree under .claude/worktrees: the main folder's.)
local file = io.open(path) or io.open("../../../" .. path)
if not file then
	print("note: the game's own list of options isn't here for " .. client .. " (" .. path .. "), so new ones aren't looked for")
else
	local unknown, seen = {}, 0
	for line in file:lines() do
		local cvar = line:match("^cvar\t([^\t]+)")
		local low = cvar and cvar:lower()
		if low and (low:find("^nameplateshow") or low:find("^unitname")) then
			seen = seen + 1
			if not looks[low] and not follow.watched[low] then unknown[#unknown + 1] = cvar end
		end
	end
	file:close()
	if seen < 20 then unknown[#unknown + 1] = "only " .. seen .. " read" end
	Check("every game option for showing nameplates or names is in the table (" .. seen .. ")", unknown)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
-- luacheck: pop
