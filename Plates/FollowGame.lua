-- The Nameplates and Names pages respecting the player's own game options:
-- Respect Blizzard setting, a box on the Enemy tab (followEnemyPlates), one on
-- the Friendly tab (followFriendlyPlates), one on the Friendly NPCs tab
-- (followFriendlyNPCs) and one for the Names page (followGameNames). Ticked: the game's option says whether a row can show at
-- all, the row's own boxes when. With enemy nameplates off in the game,
-- CineMode shows no enemy bars (till 2026-12-13 its default rows put them on
-- for everyone). Unticked: the rows alone. Your target goes by the side it's
-- on. It only ever holds a row back: it never adds a plate and never pushes
-- one another row shows down.
-- Live: the options window, the console or the game's nameplate keys
-- (KeyPressed, below) change it at once, in CineMode too.
-- On for everyone, players from before too (the user, 2026-12-15).
--
-- THE TABLE, below, is the one place that says which of the game's options
-- each row goes by: one line a row. Tools/offline/followgametable.lua fails on
-- a row with no line, and on a game option for showing nameplates or names
-- that is neither in a line nor in LOOKS. Tools/offline/followgamematrix.lua
-- makes its cells from it.
--
-- Cost: ~25 settings read each time one changes, or every 5 s of plate
-- passes; a row's answer is then two or three table reads, no game call and
-- nothing made.
local _, ns = ...

local follow = {}
ns.follow = follow

local ENEMIES = { "nameplateShowEnemies" }
local PLAYERS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers" }
local NPC_NAMES = { "UnitNameInteractiveNPC", "UnitNameFriendlySpecialNPCName", "UnitNameNPC" }
local FRIEND_NAMES = { "UnitNameFriendlyPlayerName" }
local FRIEND_MINION_NAMES = { "UnitNameFriendlyMinionName", "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName",
	"UnitNameFriendlyTotemName" }
local ENEMY_MINION_NAMES = { "UnitNameEnemyMinionName", "UnitNameEnemyPetName", "UnitNameEnemyGuardianName",
	"UnitNameEnemyTotemName" }

-- "Always show nameplates": off, plates show in fights alone. For every plates row.
follow.ALWAYS = "nameplateShowAll"
-- Friendly players' plates as just their name.
follow.NAME_ONLY = "nameplateShowOnlyNameForFriendlyPlayerUnits"

-- The Nameplates page's rows. A kind of unit: all = options that must all be
-- on, any = one of these has to be too (one a client hasn't got is left out;
-- none of them there: on). name: the options that have the game write its
-- name over its head, for a kind with no bar (follow.Shows). A row for
-- particular units: kinds = the kinds it can show, each by that kind's line.
-- always: never held back.
follow.PLATES = {
	Enemies = { enemy = true, all = { "nameplateShowEnemies", "nameplateShowEnemyPlayers" },
		name = { "UnitNameEnemyPlayerName" } },
	EnemyNPCs = { enemy = true, all = ENEMIES, name = { "UnitNameHostleNPC", "UnitNameNPC" } },
	NeutralNPCs = { enemy = true, all = ENEMIES, name = { "UnitNameNPC" } },
	-- (The Minions rows go by the one setting the game's options window has a box
	-- for, as its Minions box shows it: not the pets, guardians and totems
	-- beside it, which our rows turn on by themselves. The user, 2026-12-15.)
	EnemyMinions = { enemy = true, all = ENEMIES, name = ENEMY_MINION_NAMES, any = { "nameplateShowEnemyMinions" } },
	EnemyMinor = { enemy = true, all = { "nameplateShowEnemies", "nameplateShowEnemyMinus" },
		name = { "UnitNameHostleNPC", "UnitNameNPC" } },
	NeutralMinor = { enemy = true, all = { "nameplateShowEnemies", "nameplateShowEnemyMinus" },
		name = { "UnitNameNPC" } },
	Friends = { all = PLAYERS, name = FRIEND_NAMES },
	FriendlyMinions = { all = PLAYERS, name = FRIEND_MINION_NAMES,
		any = { "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyMinions" } },
	FriendlyNPCs = { all = { "nameplateShowFriendlyNPCs" }, name = NPC_NAMES },
	MyPet = { kinds = { "FriendlyMinions" } },
	GroupMembers = { kinds = { "Friends" } },
	GroupMinions = { kinds = { "FriendlyMinions" } },
	-- (The Recent allies and TRP3 players rows: friendly players, as Group members.)
	RecentAllies = { kinds = { "Friends" } },
	TRP3Players = { kinds = { "Friends" } },
	NearbyEnemies = { kinds = { "EnemyNPCs", "Enemies" } },
	ServiceNPCs = { kinds = { "FriendlyNPCs", "NeutralNPCs" } },
	-- (Your target by its own kind, a minion or minor one by its kind's
	-- parent: ns.follow.HoldsTarget. Its row alone is never held back, so it
	-- still holds a plate down as before where it's unticked.)
	YourTarget = { target = true },
	YourMouseover = { always = true }, -- (off to start: only ever on by choice)
}
-- A minion's or minor unit's main kind, for your target.
follow.TARGET_KIND = { EnemyMinions = "Enemies", EnemyMinor = "EnemyNPCs", NeutralMinor = "NeutralNPCs",
	FriendlyMinions = "Friends" }

-- The Names page's rows: any = one of these has to be on.
follow.NAMES = {
	Self = { any = { "UnitNameOwn" } },
	HostileNPCs = { any = { "UnitNameHostleNPC", "UnitNameNPC" } },
	NeutralNPCs = { any = { "UnitNameNPC" } },
	FriendlyNPCs = { any = NPC_NAMES },
	ServiceNPCs = { any = { "UnitNameInteractiveNPC", "UnitNameNPC" } },
	Critters = { any = { "UnitNameNonCombatCreatureName" } },
	Friends = { any = FRIEND_NAMES },
	GroupMembers = { any = FRIEND_NAMES },
	RecentAllies = { any = FRIEND_NAMES },
	TRP3Players = { any = FRIEND_NAMES },
	FriendlyMinions = { any = FRIEND_MINION_NAMES },
	GroupMinions = { any = FRIEND_MINION_NAMES },
	Enemies = { any = { "UnitNameEnemyPlayerName" } },
	EnemyMinions = { any = ENEMY_MINION_NAMES },
	Guild = { any = { "UnitNamePlayerGuild" } },
	-- (Your target's name goes by its kind's: follow.TargetNameHeld.)
	YourTarget = { always = true },
	YourMouseover = { always = true }, -- (off to start: only ever on by choice)
	AllNames = { always = true }, -- (over the other rows: shows none itself)
}

-- The game's other options called nameplateShow... or UnitName...: how a
-- plate or name looks, not whether it shows. Left alone.
follow.LOOKS = {
	nameplateShowAllPersonalAuras = true, nameplateShowCastBars = true, nameplateShowClassColor = true,
	nameplateShowDebuffsOnFriendly = true, nameplateShowFriendlyClassColor = true,
	nameplateShowFriendlyRealmName = true, nameplateShowOffscreen = true,
	nameplateShowSelf = true, -- (the personal resource display: its own rows)
	UnitNameFocused = true, -- (the FOCUS unit's name, not your target's: run qce15, 2026-12-15)
	UnitNameForceHideMinus = true, UnitNameGuildTitle = true, UnitNamePlayerPVPTitle = true,
	-- (The pets, guardians and totems beside the Minions boxes: the game's options window has no box for
	-- them, and our rows turn them on themselves, so the Minions rows go by the Minions box alone. 2026-12-15.)
	nameplateShowEnemyPets = true, nameplateShowEnemyGuardians = true, nameplateShowEnemyTotems = true,
	nameplateShowFriendlyPets = true, nameplateShowFriendlyGuardians = true, nameplateShowFriendlyTotems = true,
	nameplateShowFriendlyPlayerPets = true, nameplateShowFriendlyPlayerGuardians = true,
	nameplateShowFriendlyPlayerTotems = true,
}

-- The player's own value for a setting. Ours while a row of theirs has it
-- written (chardb.cvarsOurs): then what it was before (db.cvarsBefore), or
-- a value of ours would open a row the game's options hold back. Changed since we wrote
-- it: theirs again.
function follow.Own(cvar)
	local db = ns.db
	local now = db.savedCVars and db.savedCVars[cvar]
	if now == nil then now = GetCVar(cvar) end
	local ours = (ns.chardb or db).cvarsOurs
	local before = db.cvarsBefore and db.cvarsBefore[cvar]
	if before ~= nil and ours and ours[cvar] ~= nil and tostring(ours[cvar]) == tostring(now) then return before end
	return now
end
local function IsOn(value) return value ~= "0" and value ~= 0 end
local function AllOn(cvars)
	for _, cvar in ipairs(cvars) do
		local value = follow.Own(cvar)
		if value ~= nil and not IsOn(value) then return false end
	end
	return true
end
local function AnyOn(cvars)
	local known = false
	for _, cvar in ipairs(cvars) do
		local value = follow.Own(cvar)
		if value ~= nil then
			if IsOn(value) then return true end
			known = true
		end
	end
	return not known
end

-- Every line's answer, kept: plates[row] (its options on), names[row], over
-- heads[kind] (the game writes its name), always (ALWAYS on), nameOnly.
local plates, names, heads = {}, {}, {}
follow.plates, follow.names, follow.heads = plates, names, heads -- (the tests read them)
follow.always, follow.nameOnly = true, false
local dirty, at, differs = true, -math.huge, false
local function Put(list, key, value)
	if list[key] ~= value then
		list[key] = value
		differs = true
	end
end
local function Work()
	dirty, at, differs = false, GetTime(), false
	for row, line in pairs(follow.PLATES) do
		if line.all then
			Put(plates, row, AllOn(line.all) and (not line.any or AnyOn(line.any)))
			if line.name then Put(heads, row, AnyOn(line.name)) end
		end
	end
	for row, line in pairs(follow.NAMES) do
		if line.any then Put(names, row, AnyOn(line.any)) end
	end
	local always, nameOnly = AllOn({ follow.ALWAYS }), follow.Own(follow.NAME_ONLY) == "1"
	if follow.always ~= always or follow.nameOnly ~= nameOnly then
		follow.always, follow.nameOnly, differs = always, nameOnly, true
	end
	if differs and ns.plates then
		-- (What goes by them, kept elsewhere: the plate pass's skip, the
		-- friendly plates' wants (10 s), the names' settings.)
		if ns.plates.seen then ns.plates.seen.at = nil end
		if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
		if ns.cvarsSeen then ns.cvarsSeen.settings = nil end
	end
end
-- A setting of the table's changed, or whose value is whose did.
local refreshing = false
local function RefreshPage()
	refreshing = false
	if ns.RefreshOptions then ns.RefreshOptions() end
end
function follow.Changed()
	-- (The Nameplates page up: what it says of the game's options said again. follow.page: Options.lua's.)
	if not refreshing and follow.page and follow.page:IsVisible() then
		refreshing = true
		C_Timer.After(0, RefreshPage)
	end
	if dirty then return end
	dirty = true
	if ns.plates and ns.plates.seen then ns.plates.seen.at = nil end -- (the next plate pass runs, and looks)
	if ns.cvarsSeen then ns.cvarsSeen.settings = nil end
end
-- From each whole plate pass: worked out again if one changed, or after 5 s
-- for one that changed with no word of it.
function follow.Look()
	if dirty or GetTime() - at >= 5 then Work() end
end

-- Each row's box: the Enemy tab's or the Friendly tab's.
local ENEMY_BOX, FRIENDLY_BOX, NPC_BOX = "followEnemyPlates", "followFriendlyPlates", "followFriendlyNPCs"
local boxOf = { QuestMobs = ENEMY_BOX } -- (Quest Vision's row: no line, never held back, but it writes no setting either)
for row, line in pairs(follow.PLATES) do
	boxOf[row] = (line.enemy or row == "NearbyEnemies") and ENEMY_BOX or FRIENDLY_BOX
end
-- The Friendly NPCs tab's rows go by its own box (split from the Friendly tab's).
boxOf.FriendlyNPCs, boxOf.ServiceNPCs = NPC_BOX, NPC_BOX
-- Whether a row goes by the game's options: its tab's box ticked. (Your
-- target's: the Friendly tab's, all it's asked for here being friendly
-- players' plates. HoldsTarget goes by the target's own side.)
function follow.Plates(row)
	local box = boxOf[row]
	return box ~= nil and ns.db[box] == true
end
function follow.Names()
	return ns.db.followGameNames == true
end
-- Whether a Nameplates row is held back: its options are off (fight false: or
-- "Always show nameplates" is, plates in fights alone). A row for particular
-- units: every kind it can show is. false for a row with no line (a plate's
-- parts, the raid marker) and one never held back.
function follow.HoldsPlate(row, fight)
	local line = follow.PLATES[row]
	if not line then return false end
	if line.kinds then
		for _, kind in ipairs(line.kinds) do
			if not follow.HoldsPlate(kind, fight) then return false end
		end
		return true
	end
	if not line.all or not follow.Plates(row) then return false end
	if dirty then Work() end
	return plates[row] == false or (not fight and not follow.always)
end
-- And for one unit of a row for particular units, by the unit's kind.
function follow.HoldsUnit(row, kind)
	local line = follow.PLATES[row]
	if not (line and line.kinds and follow.Plates(kind)) then return false end
	if dirty then Work() end
	return plates[kind] == false
end
-- Your target's row, for a target of this kind.
function follow.HoldsTarget(kind, fight)
	kind = follow.TARGET_KIND[kind] or kind
	if not follow.Plates(kind) then return false end
	if dirty then Work() end
	return plates[kind] == false or (not fight and not follow.always)
end
function follow.HoldsName(row)
	if not follow.Names() then return false end
	if dirty then Work() end
	return names[row] == false
end
-- What the game's own options let a kind show, from the plate option and the
-- name option together: "plate" (the bar, and its name as our rows say),
-- "name" (no bar, the name alone) or "none". A tab with its box unticked
-- shows "plate" (the rows alone); the Names box unticked counts a kind's name
-- option as on. Run qce15 (2026-12-15): with the plate off and the name on the
-- game draws the name alone. Table reads only, the three answers constants.
function follow.Shows(kind)
	local line = follow.PLATES[kind]
	if not (line and line.all) or not follow.Plates(kind) then return "plate" end
	if dirty then Work() end
	if plates[kind] then return "plate" end
	if not follow.Names() or heads[kind] then return "name" end
	return "none"
end
-- Whether a kind's plate is held back and its name alone stands in for the
-- bar (a unit with a plate, even faded out, gets none from the game).
function follow.NameForBar(kind)
	return follow.Shows(kind) == "name"
end
-- Your target's name: held only where its kind shows nothing at all.
function follow.TargetNameHeld(kind)
	return follow.Shows(follow.TARGET_KIND[kind] or kind) == "none"
end
-- Whether no enemy's plate can show by any row: each held back.
function follow.EnemiesHeld()
	for row, line in pairs(follow.PLATES) do
		if (line.enemy or row == "NearbyEnemies") and not follow.HoldsPlate(row, true) then return false end
	end
	return follow.HoldsTarget("EnemyNPCs", true) and follow.HoldsTarget("Enemies", true)
end

-- The gamepad's soft target: the game gives it a plate with enemy plates off
-- (SoftTargetNameplateEnemy, on as shipped), so ours shows it too.
function follow.SoftEnemy(unit)
	if not follow.HoldsPlate("EnemyNPCs", true) then return false end
	local ok, there = pcall(UnitExists, "softenemy")
	if not ok or (issecretvalue and issecretvalue(there)) or not there then return false end
	local same
	ok, same = pcall(UnitIsUnit, unit, "softenemy")
	if not ok or (issecretvalue and issecretvalue(same)) or not same then return false end
	return GetCVar("SoftTargetNameplateEnemy") == "1"
end

-- A box ticked or not: what's kept elsewhere asked again.
function follow.Switched()
	if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
	if ns.plates.seen then ns.plates.seen.at = nil end
	ns.BumpSettings()
end
-- A box on its page ticked: what the rows wrote to its options goes back to
-- the player's own. Unticked: the rows write theirs, as the page's own
-- switch has them do.
function follow.SetBox(key, value)
	ns.GetDB()[key] = value and true or false
	if value then
		ns.plates.GiveBackRows()
	elseif key ~= "followGameNames" then
		ns.EnsurePlateRows()
	end
	follow.Switched()
end
-- Whether the row can't show now, for its greying on its page. Your
-- target's: whatever side it's on.
function follow.RowOff(head, row)
	if head == "name" then
		if row == "YourTarget" then
			return follow.TargetNameHeld("EnemyNPCs") and follow.TargetNameHeld("Friends")
				and follow.TargetNameHeld("FriendlyNPCs")
		end
		return follow.HoldsName(row)
	end
	if row == "YourTarget" then
		return follow.HoldsTarget("EnemyNPCs", true) and follow.HoldsTarget("Friends", true)
			and follow.HoldsTarget("FriendlyNPCs", true)
	end
	return follow.HoldsPlate(row, true)
end
-- A kind's option as the game's own options window has it, for the line by
-- the boxes: "on", "fights" (Always show nameplates off) or "off".
local function Shown(cvar)
	local saved = ns.db.savedCVars and ns.db.savedCVars[cvar]
	if saved ~= nil then return saved end
	return GetCVar(cvar)
end
function follow.State(kind)
	for _, cvar in ipairs(follow.PLATES[kind].all) do
		local value = Shown(cvar)
		if value ~= nil and not IsOn(value) then return "off" end
	end
	local always = Shown(follow.ALWAYS)
	return (always == nil or IsOn(always)) and "on" or "fights"
end
-- Whether a Minions or Minor kind's own option is off in the game's options
-- (the line by the boxes names it under its parent's). A kind's options a
-- client hasn't got are left out; none of them there: not off. Reads the
-- settings only when the line refreshes (follow.Changed): no garbage.
-- It goes by the one setting the game's options window has a box for
-- (Blizzard_SettingsDefinitions_Frame/Nameplates.lua), as the window shows it:
-- not the pets, guardians and totems beside it, which our rows turn on by
-- themselves (the user, 2026-12-15: Minions unticked in the game, the line
-- named only Minor). The first of a kind's settings this client has.
local SUB_CVARS = { EnemyMinions = { "nameplateShowEnemyMinions" }, EnemyMinor = { "nameplateShowEnemyMinus" },
	FriendlyMinions = { "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyMinions" } }
function follow.SubOff(kind)
	for _, cvar in ipairs(SUB_CVARS[kind]) do
		local value = Shown(cvar)
		if value ~= nil then return not IsOn(value) end
	end
	return false
end

-- The game's nameplate keys in CineMode (Core.lua's settings check tells of
-- one, whatever it's bound to). CineMode holds the settings on, so a key only
-- ever finds them on and says off: with the box ticked it turns the player's
-- own over instead, as the key would out of CineMode: the enemies', the
-- friendly players', or both (both on: off, else on). Done once a press (All
-- nameplates writes two), the next frame, after the game's own message: where
-- that said the wrong thing, the right one. A tab with its box unticked
-- keeps its setting as it was.
-- cvar, now: the setting the key changed and to what; held: whether ours was
-- on it (else it's the player's own that changed). true if the press is taken.
local ENEMY_CVAR = "nameplateShowEnemies"
local KEY_WORD = { NAMEPLATES = "ENEMY", FRIENDNAMEPLATES = "FRIENDLY", ALLNAMEPLATES = "ALL" }
local pressed = {}
local function FriendCVar()
	return GetCVar("nameplateShowFriendlyPlayers") ~= nil and "nameplateShowFriendlyPlayers" or "nameplateShowFriends"
end
local function Settle()
	local key, on = pressed.key, pressed.on
	pressed.key = nil
	local value = on and "1" or "0"
	if key ~= "FRIENDNAMEPLATES" and ns.db[ENEMY_BOX] then ns.SetYoursInCine(ENEMY_CVAR, value) end
	if key ~= "NAMEPLATES" and ns.db[FRIENDLY_BOX] then ns.SetYoursInCine(FriendCVar(), value) end
	follow.Changed()
	if pressed.said ~= on and UIErrorsFrame then
		local always = Shown(follow.ALWAYS)
		local words = _G["NAMEPLATES_MESSAGE_" .. KEY_WORD[key] .. (not on and "_OFF"
			or (always == nil or IsOn(always)) and "_ON" or "_ON_AUTO")]
		if words then
			pcall(UIErrorsFrame.Clear, UIErrorsFrame) -- (the wrong one goes)
			UIErrorsFrame:AddMessage(words, 1, 1, 0)
		end
	end
end
function follow.KeyPressed(key, cvar, now, held)
	local enemies, friends = ns.db[ENEMY_BOX] == true, ns.db[FRIENDLY_BOX] == true
	if not ns.db.handlePlates or not (key ~= "FRIENDNAMEPLATES" and enemies or key ~= "NAMEPLATES" and friends) then
		return false
	end
	if pressed.key then return true end
	-- (Yours before the press: one not held has changed already.)
	local function Was(each)
		if not held and each:lower() == cvar:lower() then return not IsOn(now) end
		return IsOn(follow.Own(each))
	end
	pressed.key, pressed.said = key, IsOn(now)
	-- (In a fight, where the game won't have ours back till it's over, the
	-- key's own value stays till then: yours goes the way it says.)
	if held and ns.CVarFightStops(cvar) then pressed.on = pressed.said
	elseif key == "NAMEPLATES" then pressed.on = not Was(ENEMY_CVAR)
	elseif key == "FRIENDNAMEPLATES" then pressed.on = not Was(FriendCVar())
	else
		-- (By the ticked sides: one unticked doesn't change, so it can't keep the other from going off.)
		pressed.on = not ((not enemies or Was(ENEMY_CVAR)) and (not friends or Was(FriendCVar())))
	end
	C_Timer.After(0, Settle)
	return true
end
-- The settings the table names: a change of one has it read again.
local watched = { [follow.ALWAYS:lower()] = true, [follow.NAME_ONLY:lower()] = true }
for _, lines in ipairs({ follow.PLATES, follow.NAMES }) do
	for _, line in pairs(lines) do
		for _, list in ipairs({ line.all or false, line.any or false, line.name or false }) do
			for _, cvar in ipairs(list or {}) do watched[cvar:lower()] = true end
		end
	end
end
follow.watched = watched -- (Tools/offline/followgametable.lua)
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("CVAR_UPDATE")
watcher:SetScript("OnEvent", function(_, _, name)
	if type(name) ~= "string" then return end
	local key = name:lower()
	if not watched[key] then return end
	-- (All nameplates writes two: one not held by CineMode is the only one it
	-- changes if the other, held, reads on already: Core.lua's PlateKeyUnheld tells, and asks KeyPressed.)
	follow.Changed()
end)
