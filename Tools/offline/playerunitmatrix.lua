-- Who counts as a player where the game hides a unit's ID (bug B363; card Tools/audits/2027-01-02-player-unit-hidden-id.md):
--   python -I Tools/offline/run.py Tools/offline/playerunitmatrix.lua [forever|retail] < /dev/null
-- Each place that asks "is this a player?", for each kind of unit, its ID (UnitGUID) readable, hidden (secret),
-- or hidden with every other answer hidden too ("nothing"). A hidden ID was taken as "not a player".
-- Units answer as the rules say: a friend just buffed says no to UnitIsPlayer and UnitIsFriend, reaction 5
-- (forever.unit.unitisplayer-false); the rest of a hidden unit's answers are plain (forever.tooltip.unit-secret-in-instance).
-- LIMIT: a just-buffed friend's PET saying no to UnitIsFriend as well is not known from the game: UnitIsOtherPlayersPet tells it here.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() Secret.Install() end)

local Kit = dofile("Tools/offline/checkkit.lua")
local function Up(fn, wanted) return (Kit.Upvalue(fn, wanted)) end
-- (A file's local, found through the functions that reach it.)
local function Find(root, wanted, depth, seen)
	seen = seen or {}
	if seen[root] then return nil end
	seen[root] = true
	local direct = Up(root, wanted)
	if type(direct) == "function" then return direct end
	if depth == 0 then return nil end
	for i = 1, 80 do
		local name, value = debug.getupvalue(root, i)
		if not name then break end
		if type(value) == "function" then
			local found = Find(value, wanted, depth - 1, seen)
			if found then return found end
		end
	end
end
local TintUnit = assert(Find(ns.DescribePlateName, "TintUnit", 3), "TintUnit")
local ColourBy = assert(Up(ns.TargetPlateColour, "ColourBy"), "ColourBy")
local GuildPlayer
do
	local LineText = assert(Find(ns.SetPlateGuild, "LineText", 4), "LineText")
	GuildPlayer = Up(LineText, "IsPlayer") or function(unit) return ns.IsPlayerUnit(unit) == true end
end
local TooltipPlayer = assert(Up(ns.TooltipLinesToCut, "IsPlayerUnit"), "tooltip IsPlayerUnit")

-- guid, UnitIsPlayer, UnitIsFriend, UnitCanAttack, UnitReaction, UnitPlayerControlled, UnitIsOtherPlayersPet
local UNITS = {
	enemyplayer = { "Player-1-0001", true, false, true, 2, true, false },
	friend = { "Player-1-0002", true, true, false, 5, true, false },
	buffedfriend = { "Player-1-0003", false, false, false, 5, true, false },
	enemypet = { "Pet-0-1-2-3-4", false, false, true, 2, true, true },
	friendpet = { "Pet-0-1-2-3-5", false, true, false, 5, true, true },
	hostile = { "Creature-0-1-2-3-6", false, false, true, 2, false, false },
	neutral = { "Creature-0-1-2-3-7", false, false, true, 4, false, false },
	friendly = { "Creature-0-1-2-3-8", false, true, false, 5, false, false },
}
local now, id
local function Answer(i, kind)
	return function()
		if id == "nothing" then return Secret.New(kind) end
		return now[i]
	end
end
UnitGUID = function()
	if id ~= "readable" then return Secret.New("string") end
	return now[1]
end
UnitIsPlayer, UnitIsFriend, UnitCanAttack = Answer(2, "boolean"), Answer(3, "boolean"), Answer(4, "boolean")
UnitReaction, UnitPlayerControlled = Answer(5, "number"), Answer(6, "boolean")
UnitIsOtherPlayersPet = Answer(7, "boolean")
UnitIsTapDenied = function() return false end
UnitClassification = function() return "normal" end
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.5, b = 0.75 } }
UnitSelectionColor = function() return 0.5, 0.5, 1 end
-- (Names colored by class for both sides: a player's name is then left to its class color, false.)
ns.NameLookValue = function(_, setting) if setting == "Colour" then return true end return "class" end

local notes = 0
ns.NoteSecretSkip = function() notes = notes + 1 end

local PLACES = {
	kindcolor = function() return ns.PlateKinds.Unit("nameplate1") end,
	rows = function() return tostring(ns.PlateKindOf("nameplate1")) end,
	nametint = function() return tostring(TintUnit("nameplate1", nil)) end,
	classcolor = function() return ColourBy("class", "nameplate1") == 0.25 and "class" or "reaction" end,
	gamefriend = function() return ns.PaintGameFriend({ SetTextColor = function() end }, "nameplate1") and "painted" or "no" end,
	guildline = function() return GuildPlayer("nameplate1") and "player" or "npc" end,
	tooltip = function()
		notes = 0
		local is = TooltipPlayer("mouseover")
		return (is and "player" or "not") .. (notes > 0 and "+note" or "")
	end,
}
-- What's right, by what the unit is (readable or hidden alike).
local IS_PLAYER = { enemyplayer = true, friend = true, buffedfriend = true }
local RIGHT = {
	kindcolor = { enemyplayer = "enemyPlayers", friend = "friendlyPlayers", buffedfriend = "friendlyPlayers", enemypet = "hostileNpcs",
		friendpet = "friendlyNpcs", hostile = "hostileNpcs", neutral = "neutralNpcs", friendly = "friendlyNpcs" },
	rows = { enemyplayer = "Enemies", friend = "Friends", buffedfriend = "Friends", enemypet = "EnemyMinions", friendpet = "FriendlyMinions",
		hostile = "EnemyNPCs", neutral = "NeutralNPCs", friendly = "FriendlyNPCs" },
}
-- Nothing readable: no way to tell, each place as it was (a hostile NPC's color, no row, and the tooltip says so once).
local UNKNOWN = { kindcolor = "hostileNpcs", rows = "nil", nametint = "true", classcolor = "reaction", gamefriend = "no",
	guildline = "npc", tooltip = "not+note" }
local function Expect(c)
	if c.id == "nothing" then return UNKNOWN[c.place] end
	if RIGHT[c.place] then return RIGHT[c.place][c.unit] end
	local player = IS_PLAYER[c.unit]
	if c.place == "nametint" then return player and "false" or "true" end
	if c.place == "classcolor" then return player and "class" or "reaction" end
	if c.place == "gamefriend" then
		-- (Forever's alone; asked for friends only, TintUnit's "blue".)
		return client == "forever" and player and "painted" or "no"
	end
	return c.place == "guildline" and (player and "player" or "npc") or (player and "player" or "not")
end

Matrix.Run({
	name = "playerunit",
	fixed = { client = client },
	dims = {
		{ "place", { "kindcolor", "rows", "nametint", "classcolor", "gamefriend", "guildline", "tooltip" } },
		{ "id", { "readable", "hidden", "nothing" } },
		{ "unit", { "enemyplayer", "friend", "buffedfriend", "enemypet", "friendpet", "hostile", "neutral", "friendly" } },
	},
	cell = function(c)
		now, id = UNITS[c.unit], c.id
		return PLACES[c.place]()
	end,
	expect = Expect,
})
