-- Respect Blizzard setting (Plates/FollowGame.lua) after the update, in a shared code and on its pages:
--   python -I Tools/offline/run.py Tools/offline/followgameupdate.lua [forever|retail] < /dev/null
-- Everyone has it on (the user, 2026-12-15): someone from before on every
-- profile, a built-in picked later too, and unticking it lasts; a new player
-- too, and still at the next login. A code imports as its maker had it. The page (Nameplates & Names, one since bda94b27,
-- 2026-12-26: was a box on each tab with a line beside it, its rows dimmed): a switch in each section's two gold boxes,
-- what the game's options have off on the section's heading and in + More, live; a line held back says Off in game with
-- its ticks as they were; ticking a box gives back what the rows wrote, unticking it has them write again.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(text, ok)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local function Load(db)
	local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function() rawset(_G, "CinematicDB", db) end)
	return ns
end
local function Both(settings, value) return settings.followEnemyPlates == value
	and settings.followFriendlyPlates == value and settings.followFriendlyNPCs == value
	and settings.followEnemyNames == value and settings.followFriendlyNames == value
	and settings.followFriendlyNPCNames == value end

-- From before: an account with settings, a saved profile and no mark.
local old = Load({ handlePlates = true, plateCombatEnemyNPCs = true, profile = "Mine", profiles = { Mine = { handlePlates = true } } })
Check("from before: on too (the user, 2026-12-15)", Both(old.db, true))
Check("from before: its own ticks as they were", old.db.plateCombatEnemyNPCs == true)
local on = true
for _, p in ipairs(old.BUILTIN_PROFILES or {}) do if not Both(old.RawProfileBase(p.name), true) then on = false end end
Check("from before: on in every built-in picked later", on)
Check("from before: their saved profile reads it on", old.db.profiles.Mine.followEnemyPlates ~= false)
old.db.followEnemyPlates = false
local again = Load(old.db)
Check("from before: unticked, still unticked after a reload", again.db.followEnemyPlates == false
	and again.db.followFriendlyPlates == true and again.db.followEnemyNames == true)

-- The Friendly NPCs tab's own switch (2026-12-15): a player who had the Friendly tab off had its NPC rows
-- off with it, so the new tab starts off too (account and saved profile); one with it on keeps it on.
local TAB, NPC_TAB = "tabOn:Nameplates:Friendly", "tabOn:Nameplates:FriendlyNPCs"
local off = Load({ handlePlates = true, [TAB] = false, profile = "Mine", profiles = { Mine = { [TAB] = false } } })
Check("tab off from before: the Friendly NPCs tab off too, account and profile",
	off.db[NPC_TAB] == false and off.db.profiles.Mine[NPC_TAB] == false)
local tabOn = Load({ handlePlates = true, profile = "Mine", profiles = { Mine = { handlePlates = true } } })
Check("tab on from before: the Friendly NPCs tab not off", tabOn.db[NPC_TAB] ~= false and tabOn.db.profiles.Mine[NPC_TAB] ~= false)
off.db[NPC_TAB] = true
Check("switched back on: still on at the next login", Load(off.db).db[NPC_TAB] == true)

-- A new player, and the next login (a saved file by then).
local new = Load(nil)
Check("new: on", Both(new.db, true))
local next1 = Load(new.db)
Check("new: still on at the next login", Both(next1.db, true))

-- Shared codes.
local ns = next1
local function Import(since, settings)
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings })).settings
end
local from = Import(20261214, { handlePlates = true })
Check("a code from before: nothing turned off (reads the default, on)", from.followEnemyPlates ~= false
	and from.followFriendlyPlates ~= false and from.followFriendlyNPCs ~= false and from.followEnemyNames ~= false
	and from.followFriendlyNames ~= false and from.followFriendlyNPCNames ~= false
	and ns.DEFAULTS.followEnemyPlates == true and ns.DEFAULTS.followFriendlyNPCs == true)
local code = ns.ExportProfile(ns.ActiveProfile(), true)
local read = ns.ReadSharedProfile(code)
Check("a new player's code: says it's on", read and Both(read.settings, true))
ns.db.offUntilPicked = nil -- (a profile picked: changes are saved)
ns.db.followFriendlyPlates = false
read = ns.ReadSharedProfile(ns.ExportProfile(ns.ActiveProfile(), true))
Check("a code keeps each box as its maker had it", read and read.settings.followEnemyPlates == true
	and read.settings.followFriendlyPlates == false and read.settings.followFriendlyNPCs == true)
ns.db.followFriendlyPlates = true
ns.db.followFriendlyNPCs = false
read = ns.ReadSharedProfile(ns.ExportProfile(ns.ActiveProfile(), true))
Check("a code keeps the Friendly NPCs box on its own", read and read.settings.followFriendlyNPCs == false
	and read.settings.followFriendlyPlates == true)
ns.db.followFriendlyNPCs = true

-- (The stand-in keeps no settings of the game's: here it does.)
local cvars, gameGet = {}, GetCVar
GetCVar = function(name) local v = cvars[name:lower()] if v ~= nil then return v end return gameGet(name) end
SetCVar = function(name, value) cvars[name:lower()] = tostring(value) return true end
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
-- Another addon switched off enemy plates you had on: back on, as yours (no value of ours noted).
ns.db.handlePlates = true
SetCVar("nameplateShowEnemies", "1")
ns.follow.Changed()
SetCVar("nameplateShowEnemies", "0")
local written = {}
for _, cvar in ipairs({ "nameplateShowEnemies", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowFriendlyPlayerMinions", "nameplateShowEnemyMinus" }) do SetCVar(cvar, "0") end
ns.EnsurePlateRows()
for cvar, value in pairs(cvars) do if cvar:find("^nameplateshow") and value ~= "0" then written[#written + 1] = cvar end end
Check("a following row never writes the game's settings " .. table.concat(written, ", "), #written == 0)
ns.EnsurePlateRows({ nameplateshowenemies = true })
Check("switched off by an addon: put back on, as yours", GetCVar("nameplateShowEnemies") == "1"
	and not ((ns.chardb or ns.db).cvarsOurs or {}).nameplateShowEnemies)
-- The pages.
for _, cvar in ipairs({ "nameplateShowEnemies", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs", "UnitNameHostleNPC",
	"UnitNameNPC" }) do SetCVar(cvar, "0") end
SetCVar("nameplateShowAll", "1")
ns.follow.Changed()
ns.db.handlePlates, ns.db.handleNames = true, true
ns.MakeLazyPages("followgameupdate")
local P = ns.showPages and ns.showPages.Nameplates
-- (Each section's two buttons, "plates|Enemy": over its heading, there only while something's off, and in + More, always.)
local heads, mores = {}, {}
local function Walk(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		if rawget(child, "buttons") and rawget(child, "boxes") then
			for side, each in pairs(child.boxes) do
				local id, more = each.id:gsub("^more:", "")
				local list = more > 0 and mores or heads
				list[id] = { button = child.buttons[side], line = child, side = side }
			end
		end
		Walk(child)
	end
end
if P then Walk(P.content) end
local KEYS = { ["plates|Enemy"] = "followEnemyPlates", ["plates|Friendly"] = "followFriendlyPlates", ["plates|NPCs"] = "followFriendlyNPCs",
	["names|Enemy"] = "followEnemyNames", ["names|Friendly"] = "followFriendlyNames", ["names|NPCs"] = "followFriendlyNPCNames" }
-- A section's gold box, opened: its lines by their names.
local function Box(id)
	if P.gameOpen ~= id then P.OpenGame(id) end
	local lines = {}
	for _, line in ipairs(heads[id].line.boxes[heads[id].side].box.lines) do if line:IsShown() then lines[line.label] = line end end
	return lines
end
local RESPECT = "Respect Blizzard setting"
local enemyBox, friendBox, npcBox = "plates|Enemy", "plates|Friendly", "plates|NPCs"
local nameBox, friendNames, npcNames = "names|Enemy", "names|Friendly", "names|NPCs"
local found, six = P and ns.FindableIds() or {}, P ~= nil
for id, key in pairs(KEYS) do
	six = six and heads[id] and mores[id] and found[key] and true or false
	local line = six and Box(id)[RESPECT]
	six = six and line and line.switch.settingKey == key and true or false
end
Check("a Respect switch in each section's two boxes, each found by its id", six and not found.followGameNames)
if six then
	local function PaintPage() P.Layout() P.kit.Refresh() P.Paint() end
	local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	-- What + More says of a section; its heading the same while something's off, else nothing.
	local sameSaid = true
	local function Says(id)
		if P.gameOpen then P.OpenGame(P.gameOpen) end -- (shut: an open one's heading stays)
		P.moreOpen = true
		PaintPage()
		local text, head = Plain(mores[id].button.words:GetText()), heads[id].button
		local over = head:IsShown() and Plain(head.words:GetText()) or ""
		local off = text:find("^Off in game") or text:find("^NPC names")
		if over ~= (off and text or "") then sameSaid = false print("  heading " .. id .. ": " .. over .. " / " .. text) end
		return text
	end
	-- The Nameplate answers held back; each one drawn says so in red, and no other does.
	local redRight = true
	local function Dimmed()
		PaintPage()
		local count = 0
		for _, line in ipairs(P.page.persons) do
			local cell = line.cells.plates
			if cell then
				local held = cell.row.heldOff() and true or false
				if held then count = count + 1 end
				if line:IsShown() and (cell.full == "|cffff5a4aOff in game|r") ~= held then redRight = false end
			end
		end
		return count
	end
	local function Ticked(id) return Box(id)[RESPECT].switch.On() and true or false end
	local function Click(id, value)
		local switch = Box(id)[RESPECT].switch
		if (switch.On() and true or false) ~= value then switch:GetScript("OnClick")(switch) end
	end
	local function Ticks()
		local out = {}
		for key, value in pairs(ns.db) do
			if type(key) == "string" and (key:find("^plate") or key:find("^name")) and type(value) == "boolean" then out[key] = value end
		end
		return out
	end
	for _, line in ipairs(P.page.persons) do -- (every section unfolded)
		if line.group.key ~= "" and not line:IsShown() and not line.group.unfolded then
			line.group.unfolded = true
			local fold = heads["plates|" .. line.group.key].line.fold
			fold:GetScript("OnClick")(fold)
		end
	end
	local before = Ticks()
	PaintPage()
	Check("every box ticked", Ticked(enemyBox) and Ticked(friendBox) and Ticked(npcBox) and Ticked(nameBox))
	Check("the game's options all off, said on each section", Says(enemyBox) == "Off in game: Enemy nameplates"
		and Says(friendBox) == "Off in game: Friendly players" and Says(npcBox) == "Off in game: Friendly NPCs")
	-- (Friendly NPCs' box is its own: unticked, its rows decide while the Friendly tab's still hold theirs back.)
	Click(npcBox, false)
	Check("the Friendly NPCs box off: its rows decide, Friendly players' still held back",
		not ns.follow.HoldsPlate("FriendlyNPCs", true) and not ns.follow.HoldsPlate("ServiceNPCs", true)
		and ns.follow.HoldsPlate("Friends", true))
	Click(npcBox, true)
	Click(friendBox, false)
	Check("the Friendly box off: Friendly NPCs still held back by its own",
		ns.follow.HoldsPlate("FriendlyNPCs", true) and not ns.follow.HoldsPlate("Friends", true))
	Click(friendBox, true)
	SetCVar("nameplateShowFriendlyNPCs", "1")
	ns.follow.Changed()
	Check("the game's Friendly NPCs turned on: said on its own section alone", Says(npcBox) == "On"
		and Says(friendBox) == "Off in game: Friendly players")
	SetCVar("nameplateShowFriendlyNPCs", "0")
	ns.follow.Changed()
	local all = Dimmed()
	Check("every nameplate option off: their answers say so (" .. all .. ")", all >= 14)
	SetCVar("nameplateShowEnemies", "1")
	-- (Minions and Minor on too: off, the line names them; their lines are checked below.)
	for _, cvar in ipairs({ "nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians",
		"nameplateShowEnemyTotems", "nameplateShowEnemyMinus" }) do SetCVar(cvar, "1") end
	ns.follow.Changed()
	local fewer = Dimmed()
	Check("the enemies' turned on: said so, their rows back (" .. fewer .. ")", Says(enemyBox) == "On" and fewer < all)
	SetCVar("nameplateShowAll", "0")
	Check("Always Show Nameplates off: in fights only, no row held for it", Says(enemyBox) == "On, in fights only"
		and Dimmed() == fewer)
	SetCVar("nameplateShowAll", "1")
	-- (Held on by CineMode: the line says your own.)
	ns.db.savedCVars.nameplateShowEnemies = "0"
	Check("held on by CineMode: your own is said", Says(enemyBox) == "Off in game: Enemy nameplates")
	ns.db.savedCVars.nameplateShowEnemies = nil
	SetCVar("nameplateShowEnemies", "0")
	ns.follow.Changed()
	-- Unticked: the rows write the game's options, none held; ticked again: given back.
	Click(enemyBox, false)
	Check("the Enemy box off: its rows decide, their options written on", not ns.follow.HoldsPlate("EnemyNPCs", true)
		and ns.follow.HoldsPlate("Friends", true) and GetCVar("nameplateShowEnemies") == "1" and Dimmed() < all)
	Click(enemyBox, true)
	Check("ticked again: your own option back, the rows held", GetCVar("nameplateShowEnemies") == "0" and Dimmed() == all
		and ns.follow.HoldsPlate("EnemyNPCs", true) and not ((ns.chardb or ns.db).cvarsOurs or {}).nameplateShowEnemies)
	Click(enemyBox, false)
	SetCVar("nameplateShowEnemies", "0") -- (since turned off by hand: yours)
	Click(enemyBox, true)
	Check("turned off by hand in between: left off", GetCVar("nameplateShowEnemies") == "0")
	local same = true
	for key, value in pairs(Ticks()) do if before[key] ~= value then same = false end end
	Check("no tick of yours changed by any of it", same)
	-- (Run qce15, 2026-12-15: UnitNameFocused is the focus unit's name, not your target's: the Target row's Names
	-- row goes by its kinds' name options, not held with that at 0 and a kind's name on.)
	for _, cvar in ipairs({ "UnitNameHostleNPC", "UnitNameNPC", "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName",
		"UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName" }) do SetCVar(cvar, "0") end
	SetCVar("UnitNameFocused", "0")
	ns.follow.Changed()
	Check("every kind's name off: the Target row's Names row held", ns.follow.RowOff("name", "YourTarget") == true)
	SetCVar("UnitNameHostleNPC", "1")
	ns.follow.Changed()
	Check("a kind's name on, UnitNameFocused 0: the Target row's Names row not held", ns.follow.RowOff("name", "YourTarget") == false)
	SetCVar("UnitNameHostleNPC", "0")
	SetCVar("UnitNameFocused", "1")
	ns.follow.Changed()
	Check("UnitNameFocused alone on: still held (it isn't the target's)", ns.follow.RowOff("name", "YourTarget") == true)
	-- What's said of the Enemy and Friendly sections names a Minions or Minor option that is off (2026-12-15),
	-- and just On when all are on, the main one alone when that is off.
	local Line = Says
	local function Set(map) for cvar, v in pairs(map) do SetCVar(cvar, v) end ns.follow.Changed() end
	local ENEMY_ALL = { nameplateShowEnemies = "1", nameplateShowEnemyMinions = "1", nameplateShowEnemyPets = "1",
		nameplateShowEnemyGuardians = "1", nameplateShowEnemyTotems = "1", nameplateShowEnemyMinus = "1" }
	Set(ENEMY_ALL)
	Check("Enemy line, all on: " .. Line(enemyBox), Line(enemyBox) == "On")
	-- (The game's Minions box is nameplateShowEnemyMinions alone: the pets, guardians and totems our rows turn on
	-- stay on beside it, and the user's screenshot of it unticked, 2026-12-15, named only Minor.)
	Set({ nameplateShowEnemyPets = "0", nameplateShowEnemyGuardians = "0", nameplateShowEnemyTotems = "0" })
	Check("Enemy line, pets, guardians and totems off but the Minions box on: not named: " .. Line(enemyBox),
		Line(enemyBox) == "On")
	Set({ nameplateShowEnemyMinions = "0", nameplateShowEnemyPets = "1", nameplateShowEnemyGuardians = "1", nameplateShowEnemyTotems = "1" })
	Check("Enemy line, the Minions box off, pets, guardians and totems on: " .. Line(enemyBox), Line(enemyBox) == "Off in game: Minions")
	Check("the Minions row follows the game's Minions box: off, pets etc. on: held back",
		ns.follow.HoldsPlate("EnemyMinions", true) == true)
	Set({ nameplateShowEnemyMinions = "1", nameplateShowEnemyPets = "0", nameplateShowEnemyGuardians = "0", nameplateShowEnemyTotems = "0" })
	Check("the Minions row follows the game's Minions box: on, pets etc. off: not held back",
		ns.follow.HoldsPlate("EnemyMinions", true) == false)
	Set({ nameplateShowEnemyMinions = "0", nameplateShowEnemyPets = "1", nameplateShowEnemyGuardians = "1", nameplateShowEnemyTotems = "1" })
	Set({ nameplateShowEnemyMinus = "0" })
	Check("Enemy line, both off: " .. Line(enemyBox), Line(enemyBox) == "Off in game: Minions, Minor")
	Set({ nameplateShowEnemyMinions = "1" })
	Check("Enemy line, Minor off alone: " .. Line(enemyBox), Line(enemyBox) == "Off in game: Minor")
	Set({ nameplateShowEnemies = "0" })
	Check("Enemy line, main off: it alone: " .. Line(enemyBox), Line(enemyBox) == "Off in game: Enemy nameplates")
	local FRIEND = { "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyMinions", "nameplateShowFriendlyPets",
		"nameplateShowFriendlyGuardians", "nameplateShowFriendlyTotems", "nameplateShowFriendlyPlayerPets",
		"nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" }
	local friendOn = { nameplateShowFriendlyPlayers = "1", nameplateShowFriends = "1" }
	for _, cvar in ipairs(FRIEND) do friendOn[cvar] = "1" end
	Set(friendOn)
	Check("Friendly line, all on: " .. Line(friendBox), Line(friendBox) == "On")
	Set({ nameplateShowFriendlyPlayerMinions = "0", nameplateShowFriendlyMinions = "0" }) -- (the box alone: its pets etc. stay on)
	Check("Friendly line, Minions off: " .. Line(friendBox), Line(friendBox) == "Off in game: Minions")
	Set({ nameplateShowFriendlyPlayers = "0" })
	Check("Friendly line, main off: it alone: " .. Line(friendBox), Line(friendBox) == "Off in game: Friendly players")
	-- The Names column's (2026-12-15): what's off, else the NPC Names dropdown's choice while it leaves some of the
	-- section's NPCs out; the dropdown in the box always its choice, as the game's own window has it. How much of the
	-- section's NPC rows it lets show (enemy, friendly): on all, some, or off none.
	Set({ UnitNameEnemyPlayerName = "1", UnitNameEnemyMinionName = "1", UnitNameNonCombatCreatureName = "1",
		UnitNameFriendlyPlayerName = "1", UnitNameFriendlyMinionName = "1", UnitNameOwn = "1" })
	local CHOICES = { { "1000", "Quest NPCs", "off", "some" }, { "1100", "Hostile and Quest NPCs", "some", "some" },
		{ "1110", "Hostile, Quest, and Interactive NPCs", "some", "some" }, { "0001", "All NPCs", "on", "on" },
		{ "0000", "None", "off", "off" }, { "0110", "Custom", "some", "some" }, { "0100", "Custom", "some", "off" } }
	for _, each in ipairs(CHOICES) do
		local map = {}
		for i, cvar in ipairs({ "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameNPC" }) do
			map[cvar] = each[1]:sub(i, i)
		end
		Set(map)
		for i, id in ipairs({ nameBox, npcNames }) do
			local want = each[2] == "None" and "Off in game: NPC names" or each[i + 2] == "on" and "On" or "NPC names: " .. each[2]
			local says, menu = Line(id), Box(id)["NPC names"].menu.words:GetText()
			Check(("%s, %s: %s, its dropdown %s"):format(id, each[2], says, tostring(menu)), says == want and menu == each[2]
				and select(2, ns.follow.NPCChoice(i == 1)) == each[i + 2])
		end
	end
	Check("Names Friendly line, all on: " .. Line(friendNames), Line(friendNames) == "On")
	-- (The Minions boxes alone: pets, guardians and totems still on beside them.)
	Set({ UnitNameEnemyMinionName = "0", UnitNameFriendlyMinionName = "0", UnitNameEnemyPetName = "1", UnitNameFriendlyPetName = "1",
		UnitNameOwn = "0", UnitNameNonCombatCreatureName = "0" })
	Check("Names Friendly line, Minions and My name off: " .. Line(friendNames),
		Line(friendNames) == "Off in game: Minions, My name")
	Check("Names Enemy line, Minions and Critters off: " .. Line(nameBox),
		Line(nameBox) == "Off in game: Minions, Critters and pets" and Box(nameBox)["NPC names"].menu.words:GetText() == "Custom")
	Check("the Minions rows follow the game's Minions boxes, pets still on: held back",
		ns.follow.HoldsName("EnemyMinions") and ns.follow.HoldsName("FriendlyMinions") and ns.follow.HoldsName("GroupMinions"))
	Set({ UnitNamePlayerGuild = "0" })
	Check("Guild names never held back (the game's window has no box for them)", not ns.follow.HoldsName("Guild")
		and not ns.follow.RowOff("name", "Guild"))
	Click(friendNames, false)
	Click(npcNames, false)
	Click(nameBox, false)
	Click(friendBox, false)
	Click(npcBox, false)
	StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, ns.follow.page)
	Check("the page's Reset: every box as it started", Both(ns.db, true))
	Check("every heading said what + More did while something was off, else nothing", sameSaid)
	Check("Off in game in red on each held answer drawn, and no other", redRight)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122
-- luacheck: pop
