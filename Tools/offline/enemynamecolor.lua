-- An enemy player's name keeps the game's own color: yellow for one who is PvP flagged while you aren't (you can
-- attack them, they can't attack you), red when both can. An unflagged one has no nameplate on Forever, so no name of
-- ours (rule forever.plate.unflagged-enemy-none). The Cinematic name theme: its own soft red and yellow. A change here once made the yellow red (B224, 2026-12-27, undone).
--   python -I Tools/offline/run.py Tools/offline/enemynamecolor.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", plateNameFriendsV2 = true }
local ns, wow = dofile("Tools/offline/load.lua")(client)
local db = ns.db
local SECRET = {}
issecretvalue = function(value) return value == SECRET end

-- guid, player, friend, can attack, reaction, flagged, the game's color
local RED, YELLOW, GREEN, BLUE = { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 0, 1 }
local UNITS = {
	foeflagged = { "Player-1-1", true, false, true, 2, true, RED },
	foeflaggedonly = { "Player-1-2", true, false, true, 2, true, YELLOW, nil, false }, -- (you aren't)
	foesecret = { "Player-1-3", true, false, true, 2, true, RED, nil, SECRET }, -- (the game won't say)
	friend = { "Player-1-7", true, true, false, 5, false, BLUE },
	friendflagged = { "Player-1-8", true, true, false, 5, true, GREEN },
}
local now
local function Of(i) return function(unit) if unit == "player" then return nil end return now[i] end end
UnitGUID, UnitIsPlayer, UnitReaction, UnitIsPVP = Of(1), Of(2), Of(5), Of(6)
UnitIsFriend = function(_, unit) return Of(3)(unit) end
UnitCanAttack = function(a, b)
	if a == "player" then return now[4] end
	assert(b == "player", "asked the wrong way round")
	if now[9] ~= nil then return now[9] end -- (whether they can attack you)
	return now[4]
end
UnitIsPVPFreeForAll = function() return false end
UnitPlayerControlled = function() return now[8] or now[1]:find("^Player") ~= nil end
UnitSelectionColor = function() return now[7][1], now[7][2], now[7][3] end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitIsUnit = function() return false end
UnitPlayerOrPetInParty, UnitPlayerOrPetInRaid = UnitIsUnit, UnitIsUnit
if C_RecentAllies then C_RecentAllies.IsRecentAllyByGUID = function() return false end end
RAID_CLASS_COLORS = RAID_CLASS_COLORS or {}
RAID_CLASS_COLORS.WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }

-- DrawName itself, out of the function that hands it on.
local DrawName
for i = 1, 60 do
	local name, value = debug.getupvalue(ns.platePartsDrawLines, i)
	if name == "DrawName" then DrawName = value end
end
assert(DrawName, "no DrawName in ns.platePartsDrawLines")
local plate = CreateFrame("Frame", nil, UIParent)
local unitFrame = CreateFrame("Frame", nil, plate)
local name = unitFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
unitFrame.name, plate.UnitFrame = name, unitFrame
rawset(name, "GetTextColor", function() return 1, 1, 1, 1 end) -- (the plate's own: white)
local text = unitFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
text.size, text.y, text.plate = 1, 0, plate
local color
rawset(text, "SetTextColor", function(_, r, g, b) color = { r, g, b } end)
rawset(text, "GetTextColor", function() return color[1], color[2], color[3], 1 end)

local WORDS = { { "red", RED }, { "yellow", YELLOW }, { "green", GREEN }, { "gameblue", BLUE }, { "blue", { 0.4, 0.4, 1 } },
	{ "softred", { 1, 0.42, 0.369 } }, { "softyellow", { 1, 0.851, 0.467 } } }
local function Word()
	for _, each in ipairs(WORDS) do
		local c = each[2]
		if math.abs(c[1] - color[1]) + math.abs(c[2] - color[2]) + math.abs(c[3] - color[3]) < 0.01 then return each[1] end
	end
	return ("%.2f/%.2f/%.2f"):format(color[1], color[2], color[3])
end

local fails = 0
local function Check(who, theme, want)
	now = UNITS[who]
	db.plateNameColour, db.nameTheme = true, theme
	ns.NameRowsChanged()
	color = { 9, 9, 9 }
	text.dirty = true
	DrawName(text, name, "nameplate1")
	local got = Word()
	if got ~= want then fails = fails + 1 end
	print(("%s %s, theme %s: %s, wanted %s"):format(got == want and "PASS" or "FAIL", who, theme, got, want))
end
Check("foeflagged", "game", "red")
Check("foeflaggedonly", "game", "yellow")
Check("foeflagged", "cinematic", "softred")
Check("foeflaggedonly", "cinematic", "softyellow")
Check("foesecret", "cinematic", "softred")
-- A Hostile color you picked goes for both.
local PICK = { 0.1, 0.2, 0.3 }
WORDS[#WORDS + 1] = { "yours", PICK }
for _, row in ipairs({ "Enemies", "all" }) do
	local keys = {}
	for i, part in ipairs({ "", "R", "G", "B" }) do keys[i] = ns.NameLookKey(row, "Hostile" .. part) end
	local was = {}
	for i, key in ipairs(keys) do was[i] = db[key] db[key] = i == 1 and "custom" or PICK[i - 1] end
	Check("foeflagged", "cinematic", "yours")
	Check("foeflaggedonly", "cinematic", "yours")
	for i, key in ipairs(keys) do db[key] = was[i] end
end
Check("foeflaggedonly", "cinematic", "softyellow")
Check("friendflagged", "game", "green")
-- A flag turning with the plate up: yours redraws every plate's name, theirs that one's, another unit's none.
local drawn = 0
local plates, forUnit = C_NamePlate.GetNamePlates, C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlates = function() drawn = drawn + 1 return {} end
C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "nameplate1" and plate or nil end
plate.namePlateUnitToken = "nameplate1"
now = UNITS.foeflaggedonly
db.nameTheme = "cinematic"
ns.NameRowsChanged()
ns.SetPlateBody(plate, 0, 1)
ns.GameOwnsObjectPlate = function() return false end -- (a player's, no chest's)
local function Turned(unit)
	drawn, color = 0, nil
	local paint = ns.NameFoeColor
	local painted = 0
	ns.NameFoeColor = function(...) painted = painted + 1 return paint(...) end
	wow.Fire("UNIT_FACTION", unit)
	ns.NameFoeColor = paint
	return drawn, painted
end
local function Say(ok, what, got) if not ok then fails = fails + 1 end print((ok and "PASS " or "FAIL ") .. what .. ": " .. tostring(got)) end
local all = Turned("player")
Say(all >= 1, "your flag: every plate gone over", all)
local _, own = Turned("nameplate1")
Say(own >= 1, "theirs: their name painted again", own)
all, own = Turned("party1")
Say(all == 0 and own == 0, "another unit's: nothing", all .. "/" .. own)
C_NamePlate.GetNamePlates, C_NamePlate.GetNamePlateForUnit = plates, forUnit

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
